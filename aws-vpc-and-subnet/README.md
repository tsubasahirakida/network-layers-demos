# VPC とサブネット（第15章）

VPC、パブリックサブネット、プライベートサブネット、Internet Gateway、NAT Gateway、EC2 を2台作り、ルートテーブルの違いと、インスタンスの中から見える値を確かめます。

**AWS の料金がかかります。** NAT Gateway とパブリック IPv4 アドレスは、存在している時間に課金されます。EC2 インスタンスとそのディスクにも料金がかかります。確かめ終わったら、必ず `terraform destroy` を実行してください。料金は [VPC](https://aws.amazon.com/vpc/pricing/) と [EC2](https://aws.amazon.com/ec2/pricing/) の料金ページを見てください。

## 前提

- Terraform 1.17 以上、AWS CLI
- `main.tf` の `profile = "personal"` を、自分のプロファイル名に変える。以下の `aws` コマンドの `--profile` も同じ名前にする

## 実行する順番

```bash
terraform init
terraform apply
```

2つのルートテーブルを出します。違うのは `0.0.0.0/0` の送り先だけです。

```bash
aws ec2 describe-route-tables --profile personal --region ap-northeast-1 --filters Name=tag:Chapter,Values=15 --query "RouteTables[].{Name:Tags[?Key=='Name']|[0].Value,Routes:Routes[].[DestinationCidrBlock, GatewayId || NatGatewayId]}"
```

インスタンスが Systems Manager に登録されるのを1〜2分待ってから、中でコマンドを実行します。インスタンス ID は `terraform output` で確かめます。

```bash
aws ssm send-command --profile personal --region ap-northeast-1 --document-name AWS-RunShellScript --instance-ids <public> <private> --parameters 'commands=["ip -4 addr","ip route","cat /etc/resolv.conf","curl -s https://checkip.amazonaws.com"]' --query Command.CommandId --output text
aws ssm get-command-invocation --profile personal --region ap-northeast-1 --command-id <command-id> --instance-id <instance-id> --query StandardOutputContent --output text
```

## NAT Gateway への行を消す

行を消すと、プライベート側のインスタンスは Systems Manager にも届かなくなります。先に、90秒後に `curl` して結果をファイルに書くコマンドを送ります。次の内容を、`delayed-curl.json` という名前で保存します。

```json
{
  "commands": [
    "setsid nohup bash -c 'sleep 90; { echo \"$ ip route\"; ip route; echo \"$ curl -sS -m 10 https://checkip.amazonaws.com\"; curl -sS -m 10 https://checkip.amazonaws.com; echo \"exit=$?\"; } > /tmp/noroute.log 2>&1' > /dev/null 2>&1 &"
  ]
}
```

コマンドを送ったら、90秒以内に行を消します。

```bash
aws ssm send-command --profile personal --region ap-northeast-1 --document-name AWS-RunShellScript --instance-ids <private> --parameters file://delayed-curl.json
terraform apply -var enable_nat_route=false
```

2〜3分待ってから行を戻し、インスタンスが再びオンラインになったら `/tmp/noroute.log` を読みます。

```bash
terraform apply
aws ssm send-command --profile personal --region ap-northeast-1 --document-name AWS-RunShellScript --instance-ids <private> --parameters 'commands=cat /tmp/noroute.log'
```

## 片付け

```bash
terraform destroy
```

終わったら、コンソールで `ch15-nat` の NAT Gateway の状態が Deleted になり、`ch15-nat` の Elastic IP が一覧にないことを確かめます。削除した NAT Gateway は、1時間ほど一覧に残ります。
