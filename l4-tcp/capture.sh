#!/bin/bash
# 1. lo0 をキャプチャしながら、curl を2回打ち、誰も待っていない 3999 番に接続して capture.pcap を作る。
# 2. 応答のない宛先（192.0.2.1）への接続を、ファイルに残さず画面に表示する。
# 実行: ./capture.sh （sudo は付けない。途中で1回だけパスワードを聞かれる）
set -euo pipefail
cd "$(dirname "$0")"

FILTER='tcp port 3100 or tcp port 3999'
TCPDUMP_ARGS=(-i lo0 -n -U -w capture.pcap "$FILTER")
PATTERN='tcpdump -i lo0 -n -U -w capture.pcap'
SERVER_PID=''
LOG="$(mktemp)"
EXT_PCAP="$(mktemp)"

# 別のプロセスが 3100 番や 3999 番を使っていると、結果が変わるので止める
for port in 3100 3999; do
  if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "$port 番ポートを使っているプロセスがあります。止めてから実行してください。" >&2
    lsof -nP -iTCP:"$port" -sTCP:LISTEN >&2
    exit 1
  fi
done

sudo -v

cleanup() {
  sudo -n pkill -TERM -f "$PATTERN" 2>/dev/null || true
  sudo -n pkill -TERM -f "tcpdump .* -w $EXT_PCAP" 2>/dev/null || true
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  rm -f "$LOG"
  sudo -n rm -f "$EXT_PCAP" 2>/dev/null || rm -f "$EXT_PCAP"
}
trap cleanup EXIT

wait_for_tcpdump() {
  for _ in $(seq 50); do
    if grep -q 'listening on' "$LOG"; then
      return 0
    fi
    sleep 0.1
  done
  echo 'tcpdump を開始できませんでした。' >&2
  cat "$LOG" >&2
  exit 1
}

node server.ts &
SERVER_PID=$!

for _ in $(seq 50); do
  if lsof -nP -a -p "$SERVER_PID" -iTCP:3100 -sTCP:LISTEN >/dev/null 2>&1; then
    break
  fi
  sleep 0.1
done

sudo -n tcpdump "${TCPDUMP_ARGS[@]}" 2>"$LOG" &
TCPDUMP_JOB=$!
wait_for_tcpdump

curl --noproxy '*' http://127.0.0.1:3100/
curl --noproxy '*' http://127.0.0.1:3100/
nc -vz 127.0.0.1 3999 || true

# 取りこぼさないように少し待ってから tcpdump を止める
sleep 2
sudo -n pkill -TERM -f "$PATTERN"
wait "$TCPDUMP_JOB" || true

sudo -n chown "$(id -u):$(id -g)" capture.pcap

echo '--- capture.pcap ---'
tcpdump -r capture.pcap -n

# 192.0.2.1 は文書用のアドレス。外へ向かうインターフェイスで取る
IFACE="$(route -n get 192.0.2.1 | awk '/interface:/ {print $2}')"
: >"$LOG"
sudo -n tcpdump -i "$IFACE" -n -U -w "$EXT_PCAP" 'tcp and host 192.0.2.1' 2>"$LOG" &
TCPDUMP_JOB=$!
wait_for_tcpdump

nc -vz -G 10 192.0.2.1 443 || true

sleep 1
sudo -n pkill -TERM -f "tcpdump .* -w $EXT_PCAP"
wait "$TCPDUMP_JOB" || true

echo "--- 192.0.2.1 への接続（$IFACE。自分の IP アドレスが出るので、そのまま公開しないでください） ---"
sudo -n tcpdump -r "$EXT_PCAP" -n
