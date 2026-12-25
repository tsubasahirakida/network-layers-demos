# セキュリティグループと NACL（第16章）

EC2 を1台作り、セキュリティグループと NACL で通信を塞いで、手元の `nc` と `curl`、インスタンス側の `tcpdump` で違いを確かめます。

**AWS の料金がかかります。** 確かめ終わったら、必ず `terraform destroy` を実行してください。料金は [EC2](https://aws.amazon.com/ec2/pricing/) と [VPC](https://aws.amazon.com/vpc/pricing/) の料金ページを見てください。

## 前提

- Terraform 1.17 以上、AWS CLI
- `main.tf` の `profile = "personal"` を、自分のプロファイル名に変える。以下の `aws` コマンドの `--profile` も同じ名前にする
- 自分の外向きの IP アドレスは、ファイルに書かずに `-var` で渡す。以下の `<my-ip>` は `curl -s https://checkip.amazonaws.com` の結果

## 実行する順番

```bash
terraform init
terraform apply -var "my_ip=<my-ip>/32"
```

`terraform output` の `public_ip` に接続します。起動して HTTP サーバーが動くまで、1〜2分かかります。

```bash
nc -vz -G 5 <public-ip> 80
curl -sS -m 5 -i http://<public-ip>/
```

| 切り替える内容 | `apply` に足す指定 |
| --- | --- |
| 80 番の許可を外す | `-var allow_80=false` |
| 8080 番を許可する（誰も待っていない） | `-var allow_8080=true` |
| セキュリティグループのアウトバウンドを全部消す | `-var allow_egress=false` |
| NACL でアウトバウンドを全部拒否する | `-var nacl_mode=no_outbound` |
| アウトバウンドに 1024-65535 を許可する | `-var nacl_mode=ephemeral` |

指定しなかった変数は既定に戻ります。`my_ip` は毎回渡します。

## インスタンス側で tcpdump を取る

切り替える前に、次の内容を `capture.json` として保存し、`aws ssm send-command` で送ります。100秒間、80番の通信を記録します（8080 番を見るときは、ポート番号を変えます）。

```json
{
  "commands": [
    "setsid nohup timeout 100 tcpdump -l -n -i ens5 'tcp port 80 and host <my-ip>' > /tmp/capture.log 2>&1 < /dev/null &"
  ]
}
```

```bash
aws ssm send-command --profile personal --region ap-northeast-1 --document-name AWS-RunShellScript --instance-ids <instance-id> --parameters file://capture.json
```

記録が終わったら `cat /tmp/capture.log` を同じ方法で実行し、`aws ssm get-command-invocation` で結果を取り出します。NACL を切り替えている間と `allow_egress=false` の間は、Systems Manager が使えません。`default` に戻してから読みます。

## 片付け

```bash
terraform destroy -var "my_ip=<my-ip>/32"
```
