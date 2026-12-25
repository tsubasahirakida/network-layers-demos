# 第14章 DNS を止めずに切り替える：「浸透待ち」の正体は TTL

TTL の残り時間と、親と子の NS の TTL を `dig` で見ます。コードはありません。

macOS 26.2 の dig 9.10.6 で確認しています（2026年12月25日）。公開のサーバーに聞くので、手で数回だけ実行してください。IP アドレス、TTL、サーバーの名前は変わることがあります。

## 1. 残り時間を読む

```bash
dig @1.1.1.1 example.com +noall +answer
dig @8.8.8.8 example.com +noall +answer
dig @hera.ns.cloudflare.com example.com +norecurse +noall +answer
```

見る所：2列目の TTL。権威サーバーは設定値、リゾルバーはそれぞれの残り時間を返します。

## 2. 親と子の NS の TTL

```bash
dig @a.gtld-servers.net example.com NS +norecurse +noall +authority
dig @hera.ns.cloudflare.com example.com NS +norecurse +noall +answer
```

## 3. 移行の前に、新旧の権威サーバーの答えを比べる

```bash
dig @<古い権威サーバー> <名前> <種類> +norecurse +short
dig @<新しい権威サーバー> <名前> <種類> +norecurse +short
```
