# 第12章 ゾーンと委任：ドメインを買って、ネームサーバーを設定すると何が起きるか

委任が `dig` の出力のどこに現れるかを見ます。コードはありません。

macOS 26.2 の dig 9.10.6 で確認しています（2026年12月25日）。公開のサーバーに聞くので、手で数回だけ実行してください。IP アドレス、TTL、サーバーの名前は変わることがあります。

## 1. ルートからたどる

```bash
dig @1.1.1.1 +trace example.com
```

見る所：`Received ... from` の行。ルート、`com`、`example.com` の順にサーバーが変わります。

## 2. 親に聞く

```bash
dig @a.gtld-servers.net example.com NS +norecurse
```

見る所：`flags` に `aa` がなく、NS が `AUTHORITY SECTION` にあること。

## 3. 子に聞く

```bash
dig @1.1.1.1 example.com NS +short
```

```bash
dig @hera.ns.cloudflare.com example.com NS +norecurse
```

見る所：`aa` が付き、NS が `ANSWER SECTION` にあること。親の返事と名前が同じで、TTL が違うこと。

## 4. SOA とルート

```bash
dig @1.1.1.1 example.com SOA
dig @1.1.1.1 . NS +short
```

## 自分のドメインを調べる

```bash
dig @1.1.1.1 +trace <ドメイン> NS
```

親（`com.` など）のサーバーが返した NS の行を見ます。その名前が、DNS ホスティングの管理画面にある権威サーバーの名前と一致するかを比べます。
