# 第7章 L4：UDP と QUIC

接続を張らない通信と、TCP との見え方の違いを見ます。

macOS 26.2 と Node.js 26 で確認しています。Node.js 22.18 以上が必要です。

| ファイル | 役割 |
| --- | --- |
| `server.ts` | `127.0.0.1:3200`（UDP）。届いた内容をそのまま返す |
| `send.ts` | 指定のポートへ UDP で2回送り、エラーの出方を表示する |

## sudo なしで見る

このフォルダでサーバーを起動します。

```bash
node server.ts
```

別のターミナルで実行します。

1. 送って、返ってくるのを見る

   ```bash
   (echo hello; sleep 1) | nc -u -w 1 127.0.0.1 3200
   ```

2. 誰も待っていない 3299 番へ送る

   ```bash
   (echo hello; sleep 1) | nc -u -w 1 127.0.0.1 3299
   nc -u -vz 127.0.0.1 3299
   node send.ts 3299
   node send.ts 3299 --connect
   ```

3. `dig` が UDP で聞くことを、手元のサーバーで確かめる

   ```bash
   dig @127.0.0.1 -p 3200 +tries=1 +time=1 example.com
   dig @127.0.0.1 -p 3200 +tries=1 +time=1 +tcp example.com
   ```

4. HTTP/3 の案内を見る

   ```bash
   curl -sI https://example.com/
   ```

## パケットで見る

`sudo` が必要です。先に `server.ts` を止めてから実行してください。

```bash
./capture.sh
```

`capture.sh` は、3200 番（`server.ts`）へ送ったあと、誰も待っていない 3299 番へも送り、ICMP も記録します。`capture.pcap` は `lo0` の通信だけです。分けて読むときは次のようにします。

```bash
tcpdump -r capture.pcap -n 'udp port 3200'
tcpdump -r capture.pcap -n 'udp port 3299 or icmp'
```
