# 第11章 ネームサーバーとは何か：答えを持つサーバーと、聞いて回るサーバー

権威サーバーとフルサービスリゾルバーの答え方の違いを、`dig` で見ます。コードはありません。

macOS 26.2 の dig 9.10.6 で確認しています（2026年12月25日）。公開のサーバーに聞くので、手で数回だけ実行してください。IP アドレス、TTL、サーバーの名前は変わることがあります。

## 1. フルサービスリゾルバーに聞く

```bash
dig @1.1.1.1 example.com
```

見る所：`flags` に `ra` があり、`aa` がないこと。`ANSWER SECTION` の TTL。

## 2. 権威サーバーに直接聞く

```bash
dig @1.1.1.1 example.com NS +short
```

出てきた名前の1つを `@` の後ろに指定します。

```bash
dig @hera.ns.cloudflare.com example.com +norecurse
```

見る所：`flags` に `aa` が付き、`ra` がないこと。

## 3. 担当外の名前を聞く

```bash
dig @hera.ns.cloudflare.com wikipedia.org +norecurse
```

見る所：`status`。確認時は `REFUSED` でした。

## 4. TTL を比べる

```bash
dig @1.1.1.1 example.com +noall +answer
sleep 5
dig @1.1.1.1 example.com +noall +answer
```

```bash
dig @hera.ns.cloudflare.com example.com +norecurse +noall +answer
sleep 5
dig @hera.ns.cloudflare.com example.com +norecurse +noall +answer
```

見る所：リゾルバーの TTL は設定値より小さい残り時間で、権威サーバーの TTL は毎回同じです。リゾルバーの残り時間は経過秒数どおりに減るとは限らず、増えることもあります（裏で別のサーバーが答えたと考えると説明がつきます）。
