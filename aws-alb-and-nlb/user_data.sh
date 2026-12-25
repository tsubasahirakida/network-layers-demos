#!/bin/bash
# 80番で待つ小さな HTTP サーバー。自分の名前、接続元、受け取ったヘッダーを返す
mkdir -p /srv/app
cat > /srv/app/server.py <<'PY'
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

NAME = '${name}'


class Handler(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_GET(self):
        if self.path == '/slow':
            time.sleep(70)
        lines = [
            f'name: {NAME}',
            f'path: {self.path}',
            f'client: {self.client_address[0]}',
        ]
        lines += [f'{k}: {v}' for k, v in self.headers.items()]
        body = ('\n'.join(lines) + '\n').encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain')
        self.send_header('Content-Length', str(len(body)))
        # ALB 経由（X-Forwarded-For がある）のときは、応答のたびに接続を閉じる。
        # 使い回しの接続が残ると、セキュリティグループを変えても、すぐには 504 にならないことがあるため
        if self.headers.get('X-Forwarded-For'):
            self.send_header('Connection', 'close')
        self.end_headers()
        self.wfile.write(body)


ThreadingHTTPServer(('0.0.0.0', 80), Handler).serve_forever()
PY
systemd-run --unit=app python3 /srv/app/server.py
