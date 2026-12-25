# 第20章 つながらないとき：名前、経路、ポート、TLS、HTTP の順に確かめる

段ごとにわざと失敗させて、`curl`、`dig`、`nc`、`openssl` の表示を見比べます。`sudo` は使いません。

macOS 26.2、curl 8.7.1、`/usr/bin/openssl`（LibreSSL 3.3.6）、Node.js 26 で確認しています。Node.js 22.18 以上が必要です。

## サーバーを2つ起動する

1つ目のターミナル（このフォルダ）。`/` は 200、`/error` は 500、`/slow` は返事なし、ほかは 404 を返します。

```bash
node server.ts
```

2つ目のターミナル（`../tls-between-layers` フォルダ）。自己署名の証明書の HTTPS サーバーです。

```bash
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 30 -subj /CN=127.0.0.1
node server.ts
```

## 失敗させる

3つ目のターミナルで1行ずつ実行し、直後に `echo $?` で終了コードを見ます。

```bash
curl -sS https://no-such-host.invalid/
curl -sS -m 5 http://192.0.2.1/
curl -sS http://127.0.0.1:3999/
curl -sS https://127.0.0.1:3100/
curl -sS https://127.0.0.1:3443/
curl -sS -m 3 http://127.0.0.1:3100/slow
curl -sS http://127.0.0.1:3443/
curl -sS -f http://127.0.0.1:3100/nothing
```

順に 6、28、7、35、60、28、52、22 になります。

## check.sh

ホスト名とポートを渡すと、5つの段を順に確かめ、止まった所で終わります。

```bash
./check.sh 127.0.0.1 3100
./check.sh 127.0.0.1 3443
./check.sh 127.0.0.1 3999
```

- 終了コードは、0 がすべて通過、1〜5 が止まった段の番号、64 が引数の不足です
- 証明書の名前の不一致は、⑤の `curl` で分かりますが、4（TLS）で終わります
- 名前は `1.1.1.1` に聞きます。`RESOLVER=10.0.0.2 ./check.sh ...` のように変えられます（社内だけの名前などを調べるとき）
- ポートが 443 と 3443 のときは https、それ以外は http です。`SCHEME=https` で変えられます
- IPv4 だけを扱います。HTTP プロキシは使いません
- 公開されているサーバーに向けて、くり返し実行しないでください
