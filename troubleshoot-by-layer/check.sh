#!/bin/sh
# 使い方: ./check.sh ホスト名 ポート [パス]
# 名前、経路、ポート、TLS、HTTP の順に確かめ、止まった段の番号を終了コードにする。
# ポートが 443 と 3443 のときは https、それ以外は http。SCHEME=https で変えられる。
# 名前を聞くリゾルバーは RESOLVER（既定は 1.1.1.1）で変えられる。IPv4 だけを扱う。

if [ $# -lt 2 ]; then
  echo "usage: $0 HOST PORT [PATH]" >&2
  exit 64
fi

host=$1
port=$2
path=${3:-/}
resolver=${RESOLVER:-1.1.1.1}
case $port in
  443 | 3443) scheme=https ;;
  *) scheme=http ;;
esac
scheme=${SCHEME:-$scheme}

# 1. 名前
if echo "$host" | grep -Eq '^([0-9]+\.){3}[0-9]+$'; then
  ip=$host
  echo "1 名前: 省略（IP アドレスを指定した）"
else
  if ! out=$(dig @"$resolver" +short +time=3 +tries=1 "$host" A); then
    echo "1 名前: NG（リゾルバー ${resolver} から返事がない）"
    exit 1
  fi
  ip=$(echo "$out" | grep -E '^([0-9]+\.){3}[0-9]+$' | head -n 1)
  if [ -z "$ip" ]; then
    echo "1 名前: NG（${resolver} に聞いても IPv4 アドレスがない）"
    exit 1
  fi
  echo "1 名前: OK（${ip}）"
fi

# 2. 経路。ping の返事がなくても先へ進む
iface=$(route -n get "$ip" 2>/dev/null | awk '$1 == "interface:" { print $2 }')
if [ -z "$iface" ]; then
  echo "2 経路: NG（${ip} への経路がない）"
  exit 2
fi
if ping -c 1 -t 2 "$ip" >/dev/null 2>&1; then reply=あり; else reply=なし; fi
echo "2 経路: OK（${iface} から出す。ping の返事は${reply}）"

# 3. ポート
if ! out=$(nc -vz -G 5 "$ip" "$port" 2>&1); then
  echo "3 ポート: NG（${out}）"
  exit 3
fi
echo "3 ポート: OK（${port} 番に接続できた）"

# 4. TLS
if [ "$scheme" = https ]; then
  sni=
  if [ "$ip" != "$host" ]; then sni="-servername $host"; fi
  # s_client には待ち時間の指定がないので、10秒で打ち切る
  out=$(perl -e 'alarm 10; exec @ARGV' \
    /usr/bin/openssl s_client -connect "$ip:$port" $sni </dev/null 2>/dev/null)
  if [ -z "$out" ] || echo "$out" | grep -q 'Cipher is (NONE)'; then
    echo "4 TLS: NG（ハンドシェイクが終わらない）"
    exit 4
  fi
  verify=$(echo "$out" | awk -F': ' '/Verify return code/ { print $2; exit }')
  if [ "$verify" != "0 (ok)" ]; then
    echo "4 TLS: NG（証明書の検証 ${verify}）"
    exit 4
  fi
  echo "4 TLS: OK（証明書の検証 ${verify}。名前の一致は次の curl で確かめる）"
else
  echo "4 TLS: 省略（http）"
fi

# 5. HTTP。1 で調べた IP アドレスに、指定した名前でつなぐ
code=$(curl -sS -o /dev/null -m 10 --noproxy '*' \
  --resolve "$host:$port:$ip" -w '%{http_code}' "$scheme://$host:$port$path")
status=$?
# 35 と 60 は TLS の失敗。名前の不一致はここで分かる
if [ "$status" -eq 35 ] || [ "$status" -eq 60 ]; then
  echo "4 TLS: NG（curl で確かめ直した結果。終了コード ${status}。証明書の名前など）"
  exit 4
fi
if [ "$status" -ne 0 ]; then
  echo "5 HTTP: NG（curl の終了コード ${status}）"
  exit 5
fi
if [ "$code" -ge 400 ]; then
  echo "5 HTTP: NG（ステータス ${code}。HTTP の返事は届いている）"
  exit 5
fi
echo "5 HTTP: OK（ステータス ${code}）"
