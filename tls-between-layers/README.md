# 第4章 TLS：層の番号がないもの。どこで解くかが設計になる

同じ `hello` を HTTPS で返すサーバーを立て、外から何が読めて何が読めないかを見ます。

macOS 26.2 と Node.js 26 で確認しています。Node.js 22.18 以上が必要です。

## 証明書を作ってサーバーを起動する

このフォルダで実行します。`key.pem` と `cert.pem` は手元だけで使う自己署名の証明書で、リポジトリには入れていません。

```bash
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 30 -subj /CN=127.0.0.1
node server.ts
```

別のターミナルからリクエストを送ります。自己署名なので `-k`（証明書の検証をしない）が必要です。手元の確認以外では使わないでください。

```bash
curl -kv https://127.0.0.1:3443/
```

## ClientHello の中の名前を見る（sudo は不要）

1つ目のターミナルで、届いたバイトをそのままファイルに書く受け口を開きます。

```bash
nc -l 127.0.0.1 3444 > client-hello.bin
```

2つ目のターミナルから接続します。返事がないので、curl はエラーで終わります。

```bash
curl -k -m 2 --resolve secret.example.test:3444:127.0.0.1 https://secret.example.test:3444/
xxd client-hello.bin
```

## パケットで見る

`sudo` が必要です。先にサーバーを止めてから実行してください。

```bash
./capture.sh
```

`tls.pcap` が作られます。第1章の `capture.pcap`（平文）と並べて比べます。

```bash
tcpdump -r ../layers-in-one-packet/capture.pcap -n -X
tcpdump -r tls.pcap -n -X
```
