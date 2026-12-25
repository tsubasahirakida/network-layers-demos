#!/bin/bash
# HTTPS のサーバーを起動し、lo0 をキャプチャしながら curl を2回打って tls.pcap を作る。
# 1回目は 127.0.0.1 宛て、2回目は secret.example.test という名前を付けて接続する。
# 実行: ./capture.sh （sudo は付けない。途中で1回だけパスワードを聞かれる）
set -euo pipefail
cd "$(dirname "$0")"

TCPDUMP_ARGS=(-i lo0 -n -U -w tls.pcap 'tcp port 3443')
PATTERN='tcpdump -i lo0 -n -U -w tls.pcap'
SERVER_PID=''
LOG="$(mktemp)"

# 別のプロセスが 3443 番を使っていると、その通信までファイルに入るので止める
if lsof -nP -iTCP:3443 -sTCP:LISTEN >/dev/null 2>&1; then
  echo '3443 番ポートを使っているプロセスがあります。止めてから実行してください。' >&2
  lsof -nP -iTCP:3443 -sTCP:LISTEN >&2
  exit 1
fi

# 自己署名の証明書と鍵がなければ作る（リポジトリには入れない）
if [ ! -f key.pem ] || [ ! -f cert.pem ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 30 -subj /CN=127.0.0.1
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
  if lsof -nP -a -p "$SERVER_PID" -iTCP:3443 -sTCP:LISTEN >/dev/null 2>&1; then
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

curl --noproxy '*' -k https://127.0.0.1:3443/
curl --noproxy '*' -k --resolve secret.example.test:3443:127.0.0.1 https://secret.example.test:3443/

# 取りこぼさないように少し待ってから tcpdump を止める
sleep 2
sudo -n pkill -TERM -f "$PATTERN"
wait "$TCPDUMP_JOB" || true

sudo -n chown "$(id -u):$(id -g)" tls.pcap

tcpdump -r tls.pcap -n
tcpdump -r tls.pcap -n -X
