#!/bin/bash
# ping 1.1.1.1 のパケットを、イーサネットのヘッダー（MAC アドレス）付きで画面に表示する。
# ファイルは残さない。出力には自分の MAC アドレスと IP アドレスが出るので、そのまま公開しないこと。
# 実行: ./capture.sh （sudo は付けない。途中で1回だけパスワードを聞かれる）
set -euo pipefail

HOST='1.1.1.1'
IFACE="$(route -n get "$HOST" | awk '/interface:/ {print $2}')"
OUT=''
LOG=''
TCPDUMP_JOB=''

# VPN を経由する設定だと出口が utun になり、MAC アドレスが付かない
case "$IFACE" in
  en*) ;;
  *)
    echo "$HOST への出口が $IFACE です。VPN を切ってから実行してください。" >&2
    exit 1
    ;;
esac

sudo -v

PATTERN="tcpdump -i $IFACE -e -n -l -c 5 icmp and host $HOST"
OUT="$(mktemp)"
LOG="$(mktemp)"

cleanup() {
  if [ -n "$TCPDUMP_JOB" ]; then
    sudo -n pkill -TERM -f "$PATTERN" 2>/dev/null || true
  fi
  rm -f "$OUT" "$LOG"
}
trap cleanup EXIT

sudo -n tcpdump -i "$IFACE" -e -n -l -c 5 "icmp and host $HOST" >"$OUT" 2>"$LOG" &
TCPDUMP_JOB=$!

ready=''
for _ in $(seq 50); do
  if grep -q 'listening on' "$LOG"; then
    ready='yes'
    break
  fi
  sleep 0.1
done
if [ -z "$ready" ]; then
  echo 'tcpdump を開始できませんでした。' >&2
  cat "$LOG" >&2
  exit 1
fi

ping -c 3 "$HOST" || true

# 5つ取れれば tcpdump は自分で終わる。取れなかった場合は2秒で止める
sleep 2
sudo -n pkill -TERM -f "$PATTERN" 2>/dev/null || true
wait "$TCPDUMP_JOB" || true
TCPDUMP_JOB=''

echo "--- $IFACE で取ったパケット（そのまま公開しないでください） ---"
cat "$OUT"
