# ALB と NLB（第17章）

EC2 を2台（`web` と `api`）作り、ALB でパスによる振り分けをして、502・503・504 をわざと出します。そのあと NLB を足して、見え方を比べます。

**AWS の料金がかかります。** ALB と NLB は存在している時間と使った量に、EC2 とパブリック IPv4 アドレスは使っている時間に課金されます。確かめ終わったら、必ず `terraform destroy` を実行してください。料金は [ELB](https://aws.amazon.com/elasticloadbalancing/pricing/)、[EC2](https://aws.amazon.com/ec2/pricing/)、[VPC](https://aws.amazon.com/vpc/pricing/) の料金ページを見てください。

## 前提

- Terraform 1.17 以上、AWS CLI
- `main.tf` の `profile = "personal"` を、自分のプロファイル名に変える。以下の `aws` コマンドの `--profile` も同じ名前にする
- 自分の外向きの IP アドレスは、ファイルに書かずに `-var` で渡す

## 実行する順番

```bash
terraform init
terraform apply -var "my_ip=<my-ip>/32"
```

ターゲットが healthy になるまで数分待ちます。

```bash
curl -i http://<alb-dns-name>/
curl -i http://<alb-dns-name>/api/hello
```

以下、ステータスとかかった時間は次で取ります。

```bash
curl -sS -o /dev/null -w '%{http_code} %{time_total}\n' http://<alb-dns-name>/
```

| 出すもの | 操作 | 戻し方 |
| --- | --- | --- |
| 503 | `apply` に `-var register_api=false` を足し、`/api/hello` を叩く | 指定を外して `apply` |
| 502 | `web` のインスタンスで `systemctl stop app`（`aws ssm send-command`）して `/` を叩く | `systemd-run --unit=app python3 /srv/app/server.py` |
| 504（応答が遅い） | `/slow` を叩く（サーバーが70秒待つ） | 不要 |
| 504（接続できない） | `apply` に `-var allow_alb=false` を足す | 指定を外して `apply` |
| NLB を足す | `apply` に `-var enable_nlb=true` を足す | そのまま `destroy` |

502 の操作は、次のコマンドです。`<web-instance-id>` は、`terraform output instance_ids` で表示される `web` の値に置き換えます。

```bash
# サーバーを止める
aws ssm send-command --profile personal --region ap-northeast-1 --document-name AWS-RunShellScript --instance-ids <web-instance-id> --parameters 'commands=["systemctl stop app"]'

# 戻す
aws ssm send-command --profile personal --region ap-northeast-1 --document-name AWS-RunShellScript --instance-ids <web-instance-id> --parameters 'commands=["systemd-run --unit=app python3 /srv/app/server.py"]'
```

`app` は `systemd-run` で作った一時的なユニットで、止めると定義も消えます。そのため、戻すときは `systemctl start` ではなく `systemd-run` を使います。

`user_data.sh` のサーバーは、`X-Forwarded-For` があるリクエスト（ALB 経由）では、応答のたびに接続を閉じます。ALB がターゲットとの接続を使い回すと、セキュリティグループを変えても、すぐには 504 にならないことがあるためです。

## 片付け

NLB を作った場合は、`enable_nlb` も渡します。

```bash
terraform destroy -var "my_ip=<my-ip>/32" -var enable_nlb=true
```
