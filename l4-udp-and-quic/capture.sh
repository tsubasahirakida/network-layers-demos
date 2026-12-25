#!/bin/bash
# lo0 をキャプチャしながら、3200 番（server.ts）と、誰も待っていない 3299 番へ UDP で 1 回ずつ送り、
# capture.pcap を作る。
# 実行: ./capture.sh （sudo は付けない。途中で1回だけパスワードを聞かれる）
set -euo pipefail
cd "$(dirname "$0")"

FILTER='udp port 3200 or udp port 3299 or (icmp and host 127.0.0.1)'
TCPDUMP_ARGS=(-i lo0 -n -U -w capture.pcap "$FILTER")
PATTERN='tcpdump -i lo0 -n -U -w capture.pcap'
SERVER_PID=''
LOG="$(mktemp)"

# 別のプロセスがポートを使っていると、結果が変わるので止める
for port in 3200 3299; do
  if lsof -nP -iUDP:"$port" >/dev/null 2>&1; then
    echo "UDP の $port 番ポートを使っているプロセスがあります。止めてから実行してください。" >&2
    lsof -nP -iUDP:"$port" >&2
    exit 1
  fi
done

sudo -v

cleanup() {
  sudo -n pkill -TERM -f "$PATTERN" 2>/dev/null || true
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  rm -f "$LOG"
}
trap cleanup EXIT

node server.ts &
SERVER_PID=$!
for _ in $(seq 50); do
  if lsof -nP -a -p "$SERVER_PID" -iUDP:3200 >/dev/null 2>&1; then
    break
  fi
  sleep 0.1
done

sudo -n tcpdump "${TCPDUMP_ARGS[@]}" 2>"$LOG" &
TCPDUMP_JOB=$!
for _ in $(seq 50); do
  if grep -q 'listening on' "$LOG"; then
    break
  fi
  sleep 0.1
done
if ! grep -q 'listening on' "$LOG"; then
  echo 'tcpdump を開始できませんでした。' >&2
  cat "$LOG" >&2
  exit 1
fi

(echo hello; sleep 1) | nc -u -w 1 127.0.0.1 3200
(echo hello; sleep 1) | nc -u -w 1 127.0.0.1 3299 || true

# 取りこぼさないように少し待ってから tcpdump を止める
sleep 2
sudo -n pkill -TERM -f "$PATTERN"
wait "$TCPDUMP_JOB" || true

sudo -n chown "$(id -u):$(id -g)" capture.pcap

echo '--- capture.pcap ---'
tcpdump -r capture.pcap -n
