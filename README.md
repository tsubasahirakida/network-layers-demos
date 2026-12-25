# network-layers-demos

Zenn の本「ネットワークを「パケットの入れ子」から学ぶ」のデモです。章ごとに独立したフォルダになっています。各フォルダの `README.md` に、実行の順番と見る所を書いています。

- 手元のデモは、macOS に付属のコマンドと Node.js で動かします
- `aws-` で始まるフォルダは Terraform で AWS にリソースを作ります。**料金がかかります**。確かめ終わったら、各フォルダの README の手順で `terraform destroy` を実行してください
- `tcpdump` でパケットを取るデモは `sudo` が要ります。取った結果（`*.pcap`）を置いている章は、`tcpdump -r` で `sudo` なしで読めます

## 章の一覧

| 章 | フォルダ | 内容 |
|---|---|---|
| 第1章 層とは何か | [layers-in-one-packet](./layers-in-one-packet) | HTTP のパケットを開いて、入れ子を見る |
| 第3章 L7：HTTP | [l7-http](./l7-http) | `Host` とパスで応答を変える |
| 第4章 TLS | [tls-between-layers](./tls-between-layers) | HTTPS にすると何が読めなくなるかを見る |
| 第5章 L4：TCP | [l4-tcp](./l4-tcp) | ポート番号と、refused と timeout の違い |
| 第6章 keep-alive とタイムアウト | [keepalive-and-timeout](./keepalive-and-timeout) | 接続の使い回しと、後ろが先に閉じたときの 502 |
| 第7章 L4：UDP と QUIC | [l4-udp-and-quic](./l4-udp-and-quic) | UDP の送り方と、閉じたポートへの返事 |
| 第8章 L3：IP とルーティング | [l3-ip-and-routing](./l3-ip-and-routing) | 経路表と、最長一致 |
| 第9章 NAT | [nat](./nat) | プライベートアドレスが外に出るときの書き換え |
| 第10章 L2：MAC アドレスと ARP | [l2-mac-and-arp](./l2-mac-and-arp) | ARP と MTU |
| 第11章 ネームサーバーとは何か | [dns-name-servers](./dns-name-servers) | 権威サーバーとフルサービスリゾルバー |
| 第12章 ゾーンと委任 | [dns-zone-and-delegation](./dns-zone-and-delegation) | ルートから順にたどる |
| 第13章 レコードと apex | [dns-records-and-apex](./dns-records-and-apex) | レコードの種類と、「ない」という答え |
| 第14章 DNS を止めずに切り替える | [dns-migration](./dns-migration) | TTL とキャッシュ |
| 第15章 VPC とサブネット | [aws-vpc-and-subnet](./aws-vpc-and-subnet) | ルートテーブルが、パブリックかどうかを決める（AWS） |
| 第16章 セキュリティグループと NACL | [aws-sg-and-nacl](./aws-sg-and-nacl) | 塞いだときの見え方と、戻りの通信（AWS） |
| 第17章 ALB と NLB | [aws-alb-and-nlb](./aws-alb-and-nlb) | パスでの振り分けと、502・503・504（AWS） |
| 第18章 Route 53 | [aws-route53](./aws-route53) | ホストゾーンと、VPC の中のリゾルバー（AWS） |
| 第19章 CloudFront・WAF・Shield・ACM | [aws-edge](./aws-edge) | 手前のサービスが見る層（AWS） |
| 第20章 つながらないとき | [troubleshoot-by-layer](./troubleshoot-by-layer) | 名前、経路、ポート、TLS、HTTP の順に確かめる |
| 第21章 エラーを層に対応づける | [errors-to-layers](./errors-to-layers) | 中継を通すと、失敗が 502・504 に変わる |

第2章と第22章にデモはありません。`figures/` は本の図の元ファイルです。
