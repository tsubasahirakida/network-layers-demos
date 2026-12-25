# 第9章 NAT

手元のアドレスと、外から見えるアドレスが違うことを見ます。コードはありません。

macOS 26.2 と curl 8.7.1 で確認しています。`sudo` は要りません。

## 手順

1. 手元のアドレスを表示する。`en0` 以外を使っている場合は読み替える

   ```bash
   ipconfig getifaddr en0
   ```

2. 外から見えるアドレスと、この接続で使った手元のアドレスとポートを表示する

   ```bash
   curl -s -w '%{local_ip}:%{local_port} -> %{remote_ip}:%{remote_port}\n' https://checkip.amazonaws.com
   ```

3. 同じ Wi-Fi につないだ別の機器で `https://checkip.amazonaws.com` を開き、2 の1行目と比べる

ルーターの中の対応の表は、これらのコマンドでは見られません。

出力には、自宅から外へ出るときの IP アドレスが含まれます。そのまま公開しないでください。
