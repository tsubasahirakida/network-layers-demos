# 第13章 レコードと apex：CNAME を置けない場所と、「ない」という答えのキャッシュ

CNAME がたどられる様子、apex にあるレコード、ネガティブキャッシュを `dig` で見ます。コードはありません。

macOS 26.2 の dig 9.10.6 で確認しています（2026年12月25日）。公開のサーバーに聞くので、手で数回だけ実行してください。IP アドレスや TTL は変わることがあります。

## 1. CNAME と apex

```bash
dig @1.1.1.1 www.github.com
dig @1.1.1.1 github.com
```

見る所：`www.github.com` は CNAME と A の2行、`github.com` は A だけであること。

## 2. apex にあるレコード

```bash
dig @1.1.1.1 example.com SOA +noall +answer
dig @1.1.1.1 example.com NS +noall +answer
dig @1.1.1.1 example.com TXT +noall +answer
dig @1.1.1.1 example.com MX +noall +answer
```

## 3. 存在しない名前

```bash
dig @1.1.1.1 no-such-name-zenn-demo.iana.org
dig @1.1.1.1 no-such-name-zenn-demo.example.com
```

見る所：`status` と `AUTHORITY SECTION` の SOA。確認時は、前者が `NXDOMAIN`、後者が `ANSWER` 0 件の `NOERROR` でした。
