#!/bin/bash
# サーバーを起動し、lo0 をキャプチャしながら Host を変えて curl を2回打ち、capture.pcap を作る。
# 実行: ./capture.sh （sudo は付けない。途中で1回だけパスワードを聞かれる）
set -euo pipefail
cd "$(dirname "$0")"

TCPDUMP_ARGS=(-i lo0 -n -U -w capture.pcap 'tcp port 3100')
PATTERN='tcpdump -i lo0 -n -U -w capture.pcap'
SERVER_PID=''
LOG="$(mktemp)"

# 別の開発サーバーが 3100 番を使っていると、その通信までファイルに入るので止める
if lsof -nP -iTCP:3100 -sTCP:LISTEN >/dev/null 2>&1; then
  echo '3100 番ポートを使っているプロセスがあります。止めてから実行してください。' >&2
  lsof -nP -iTCP:3100 -sTCP:LISTEN >&2
  exit 1
fi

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
  if lsof -nP -a -p "$SERVER_PID" -iTCP:3100 -sTCP:LISTEN >/dev/null 2>&1; then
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

curl --noproxy '*' -H 'Host: a.example.test' http://127.0.0.1:3100/
curl --noproxy '*' -H 'Host: b.example.test' http://127.0.0.1:3100/

# 取りこぼさないように少し待ってから tcpdump を止める
sleep 2
sudo -n pkill -TERM -f "$PATTERN"
wait "$TCPDUMP_JOB" || true

sudo -n chown "$(id -u):$(id -g)" capture.pcap

tcpdump -r capture.pcap -n -X
