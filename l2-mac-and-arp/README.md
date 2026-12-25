# 第10章 L2：MAC アドレスと ARP

手元の MAC アドレス、ARP で覚えた対応、MTU を見ます。

macOS 26.2 で確認しています。`en0` 以外を使っている場合は読み替えてください。

## sudo なしで見る

このフォルダで実行します。

1. MAC アドレス（`ether`）、IP アドレス、MTU を見る

   ```bash
   ifconfig en0
   ```

2. ARP で覚えた対応と、外へ出るときの次の相手を比べる

   ```bash
   arp -an
   route -n get 1.1.1.1
   ```

3. `lo0` の MTU と、第1章のキャプチャの MSS を比べる

   ```bash
   ifconfig lo0
   tcpdump -r ../layers-in-one-packet/capture.pcap -n -c 1
   ```

4. 分割を禁じて、大きさを変えて送る。通る大きさは経路によって変わります

   ```bash
   ping -D -s 1473 -c 1 1.1.1.1
   ping -D -s 1472 -c 1 1.1.1.1
   ping -D -s 1252 -c 1 1.1.1.1
   ```

## パケットで見る

`sudo` が必要です。VPN を使っている場合は切ってから実行してください。

```bash
./capture.sh
```

`en0` などの外向きのインターフェイスで `ping` のパケットを取り、MAC アドレス付きで画面に表示します。ファイルは残しません。

出力には自分の MAC アドレスと IP アドレスが含まれます。そのまま公開しないでください。
