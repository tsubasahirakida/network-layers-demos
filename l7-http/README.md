# 第3章 L7：HTTP。アプリ開発者がいる層

IP アドレスもポート番号も同じサーバーが、`Host` ヘッダーとパスで応答を変える様子を見ます。

macOS 26.2 と Node.js 26 で確認しています。Node.js 22.18 以上が必要です。

## 実行する

1. このフォルダでサーバーを起動する

   ```bash
   node server.ts
   ```

2. 別のターミナルで、`Host` だけを変えてリクエストを送る

   ```bash
   curl -sv -H 'Host: a.example.test' http://127.0.0.1:3100/
   curl -sv -H 'Host: b.example.test' http://127.0.0.1:3100/
   ```

3. パスを変える。知らない `Host` と、`Host` のないリクエストも送ってみる

   ```bash
   curl -i -H 'Host: a.example.test' http://127.0.0.1:3100/api/users
   curl -i http://127.0.0.1:3100/
   curl -i -H 'Host:' http://127.0.0.1:3100/
   ```

## 見る所

- 2 の2回で、接続先（`127.0.0.1:3100`）は同じ。違うのは `> Host:` の行と本文
- `/api` で始まるパスは JSON が返る
- 知らない `Host` は 404、`Host` のない HTTP/1.1 のリクエストは 400。400 のときはサーバーのログに何も出ない（Node.js がアプリに渡す前に返す）

## パケットで見る

`sudo` が必要です。先に 1 のサーバーを止めてから実行してください。

```bash
./capture.sh
```

2つのリクエストを `capture.pcap` に記録して、中身を表示します。
