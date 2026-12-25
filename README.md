# network-layers-demos

Zenn の本「ネットワークを「パケットの入れ子」から学ぶ」のデモです。章ごとに独立したフォルダになっています。各フォルダの `README.md` に、実行の順番と見る所を書いています。

## 章の一覧

| 章 | フォルダ | 内容 |
|---|---|---|
| 第1章 層とは何か | [layers-in-one-packet](./layers-in-one-packet) | HTTP のパケットを開いて、入れ子を見る |
| 第3章 L7：HTTP | [l7-http](./l7-http) | `Host` とパスで応答を変える |
| 第4章 TLS | [tls-between-layers](./tls-between-layers) | HTTPS にすると何が読めなくなるかを見る |
| 第5章 L4：TCP | [l4-tcp](./l4-tcp) | ポート番号と、refused と timeout の違い |

ほかの章のフォルダは、章を書くのに合わせて追加します。`figures/` は本の図の元ファイルです。
