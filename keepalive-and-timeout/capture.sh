#!/bin/bash
# lo0 の 3100 番をキャプチャしながら、中継（3101）へ 5 秒あけて 2 回リクエストを送り、capture.pcap を作る。
# 実行: ./capture.sh （sudo は付けない。途中で1回だけパスワードを聞かれる）
set -euo pipefail
cd "$(dirname "$0")"

TCPDUMP_ARGS=(-i lo0 -n -U -w capture.pcap 'tcp port 3100')
PATTERN='tcpdump -i lo0 -n -U -w capture.pcap'
SERVER_PID=''
PROXY_PID=''
LOG="$(mktemp)"

# 別のプロセスがポートを使っていると、結果が変わるので止める
for port in 3100 3101; do
  if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "$port 番ポートを使っているプロセスがあります。止めてから実行してください。" >&2
    lsof -nP -iTCP:"$port" -sTCP:LISTEN >&2
    exit 1
  fi
done

sudo -v

cleanup() {
  sudo -n pkill -TERM -f "$PATTERN" 2>/dev/null || true
  for pid in "$SERVER_PID" "$PROXY_PID"; do
    if [ -n "$pid" ]; then
      kill "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
    fi
  done
  rm -f "$LOG"
}
trap cleanup EXIT

node server.ts &
SERVER_PID=$!
node proxy.ts &
PROXY_PID=$!

for _ in $(seq 50); do
  if lsof -nP -a -p "$SERVER_PID" -iTCP:3100 -sTCP:LISTEN >/dev/null 2>&1 &&
    lsof -nP -a -p "$PROXY_PID" -iTCP:3101 -sTCP:LISTEN >/dev/null 2>&1; then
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

curl --noproxy '*' http://127.0.0.1:3101/
sleep 5
curl --noproxy '*' http://127.0.0.1:3101/

# 取りこぼさないように少し待ってから tcpdump を止める
sleep 2
sudo -n pkill -TERM -f "$PATTERN"
wait "$TCPDUMP_JOB" || true

sudo -n chown "$(id -u):$(id -g)" capture.pcap

echo '--- capture.pcap ---'
tcpdump -r capture.pcap -n
