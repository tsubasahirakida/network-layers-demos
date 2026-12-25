# 第5章 L4：TCP。ポート番号と、接続という状態

ポート番号と4つの組、refused と timeout の違いを見ます。

macOS 26.2 と Node.js 26 で確認しています。Node.js 22.18 以上が必要です。

## sudo なしで見る

このフォルダでサーバーを起動します。

```bash
node server.ts
```

別のターミナルで実行します。

1. 接続元と接続先の組を2回表示する

   ```bash
   curl -s -o /dev/null -w '%{local_ip}:%{local_port} -> %{remote_ip}:%{remote_port}\n' http://127.0.0.1:3100/
   ```

2. 接続を2本開いたままにして、一覧を見る（8秒で閉じます）

   ```bash
   sleep 8 | nc 127.0.0.1 3100 &
   sleep 8 | nc 127.0.0.1 3100 &
   sleep 1
   lsof -nP -iTCP:3100
   ```

3. 誰も待っていないポートと、返事のない宛先に接続する

   ```bash
   nc -vz 127.0.0.1 3999
   nc -vz -G 3 192.0.2.1 443
   ```

## パケットで見る

`sudo` が必要です。先にサーバーを止めてから実行してください。

```bash
./capture.sh
```

- `capture.pcap`：`curl` 2回と、3999 番への接続。`lo0` の通信だけです
- `192.0.2.1` への接続は、外向きのインターフェイスで取って画面に表示するだけで、ファイルは残しません。自分の IP アドレスが出るので、そのまま公開しないでください

ファイルを読むだけなら `sudo` は要りません。

```bash
tcpdump -r capture.pcap -n
```
