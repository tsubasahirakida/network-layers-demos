# 第6章 keep-alive とタイムアウト

接続の使い回しと、後ろが先に接続を閉じると 502 になる様子を見ます。

macOS 26.2 と Node.js 26 で確認しています。Node.js 22.19 以上が必要です。

| ファイル | 役割 |
| --- | --- |
| `server.ts` | `127.0.0.1:3100`。使っていない接続を閉じる時間は `DEMO_KEEP_ALIVE_MS`（ミリ秒、既定 2000） |
| `proxy.ts` | `127.0.0.1:3101`。後ろへの接続を1本使い回す学習用の中継。8秒使わないと閉じる |

## 1. 使い回しを見る

```bash
node server.ts
```

別のターミナルで実行します。

```bash
curl -sv http://127.0.0.1:3100/ http://127.0.0.1:3100/
```

## 2. 後ろが先に閉じるのを見る

```bash
(printf 'GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n'; sleep 15) | (time nc 127.0.0.1 3100)
```

約3秒（`keepAliveTimeout` の 2 秒＋`keepAliveTimeoutBuffer` の 1 秒）で `nc` が終わります。

## 3. 502 を出す

`server.ts` を動かしたまま、別のターミナルで `node proxy.ts` を起動します。3つ目のターミナルで実行します。

```bash
curl -i http://127.0.0.1:3101/; sleep 5; curl -i http://127.0.0.1:3101/
```

2回目が `502 Bad Gateway` になります。

## 4. 直す

`server.ts` を Ctrl+C で止め、中継のアイドル時間（8秒）より長くして起動し直します。

```bash
DEMO_KEEP_ALIVE_MS=10000 node server.ts
```

3 と同じコマンドで、2回目も `200 OK` になります。

## パケットで見る

`sudo` が必要です。先に `server.ts` と `proxy.ts` を止めてから実行してください。

```bash
./capture.sh
```

`capture.pcap` は、3 のときの `lo0` の 3100 番の通信です。
