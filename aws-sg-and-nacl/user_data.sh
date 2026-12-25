#!/bin/bash
# 80番で待つ小さな HTTP サーバーを立てる。tcpdump はインスタンス側の確認に使う
dnf install -y tcpdump
mkdir -p /srv/www
echo 'hello from ch16' > /srv/www/index.html
systemd-run --unit=web --working-directory=/srv/www python3 -m http.server 80
