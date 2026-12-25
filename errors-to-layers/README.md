# errors-to-layers

第21章「エラーを層に対応づける」のデモです。同じ失敗を、直接つないだ場合と中継を通した場合で比べます。

Node.js 26、curl 8.7.1、macOS 26.2 で確認しました。

| ファイル | 役割 |
|---|---|
| `app.ts` | 後ろ（アプリの役）。`127.0.0.1:3100`。`/slow` は返事をせず、`/close` は何も返さず接続を閉じる |
| `relay.ts` | 中継（ロードバランサーの役）。`127.0.0.1:3101`。本文のない GET だけを扱う |
| `fetch.ts` | 同じ失敗を Node.js の `fetch` で起こし、`cause.code` を出す |

## 実行の順番

1つ目のターミナルで後ろ、2つ目で中継を起動します。

```bash
node app.ts
```

```bash
node relay.ts
```

3つ目のターミナルで、直接つなぐ場合。

```bash
curl -sS -m 5 http://127.0.0.1:3999/
curl -sS -m 5 http://127.0.0.1:3100/close
curl -sS -m 5 http://192.0.2.1/
curl -sS -m 5 http://127.0.0.1:3100/slow
```

中継を通す場合。

```bash
curl -s -o /dev/null -w '%{url} %{http_code} %{time_total}\n' http://127.0.0.1:3101/empty http://127.0.0.1:3101/down http://127.0.0.1:3101/app/close http://127.0.0.1:3101/blackhole http://127.0.0.1:3101/app/slow
```

中継のターミナルには、中継が見た原因が出ます。

`fetch.ts` の `https://127.0.0.1:3443/` の行は、第4章のサーバー（`../tls-between-layers/server.ts`）も起動しておきます。

```bash
node fetch.ts
```

## 見る所

- 直接なら refused や接続の打ち切りになる失敗が、中継を通すと 502 になる
- 直接なら timeout になる失敗が、中継を通すと 504 になる
- `Server` ヘッダーで、中継（`demo-relay`）と後ろ（`demo-app`）のどちらが返したかが分かる
