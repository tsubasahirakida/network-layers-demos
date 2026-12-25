# aws-route53

Route 53 のパブリックホストゾーン（権威サーバー）、apex のエイリアスレコード、プライベートホストゾーンと VPC Resolver を確かめるデモです。

**課金が発生します。** 確かめたら必ず `terraform destroy` してください。ホストゾーンは作成から12時間以内に消すと料金がかかりません（公開ゾーンへの問い合わせ料金はかかります）。料金は https://aws.amazon.com/route53/pricing/ を確認してください。

## 前提

- Terraform、AWS CLI
- `main.tf` の `profile = "personal"` は、自分のプロファイル名に書き換える

## 実行の順番

```bash
terraform init
terraform apply
aws route53 get-hosted-zone --profile personal \
  --id "$(terraform output -raw zone_id)" \
  --query "DelegationSet.NameServers"
```

自動で作られた NS と SOA を含むレコードの一覧を見ます。

```bash
aws route53 list-resource-record-sets --profile personal \
  --hosted-zone-id "$(terraform output -raw zone_id)" \
  --query "ResourceRecordSets[].[Name,Type,TTL,ResourceRecords[0].Value,AliasTarget.DNSName]" \
  --output text
```

apex の CNAME が拒否されることを確かめます（`InvalidChangeBatch` のエラーになります）。

```bash
aws route53 change-resource-record-sets --profile personal \
  --hosted-zone-id "$(terraform output -raw zone_id)" \
  --change-batch '{"Changes":[{"Action":"CREATE","ResourceRecordSet":{"Name":"network-layers-book.example","Type":"CNAME","TTL":300,"ResourceRecords":[{"Value":"www.network-layers-book.example"}]}}]}'
```

最初の `get-hosted-zone` で表示されたネームサーバーの1つを `<ネームサーバー>` に入れます。

```bash
dig @<ネームサーバー> www.network-layers-book.example +norecurse
dig @1.1.1.1 www.network-layers-book.example
dig @<ネームサーバー> network-layers-book.example +norecurse
dig @<ネームサーバー> nothing.network-layers-book.example +norecurse
```

VPC の中から名前を引きます。

```bash
aws ssm send-command --profile personal --region ap-northeast-1 \
  --instance-ids "$(terraform output -raw instance_id)" \
  --document-name AWS-RunShellScript \
  --parameters '{"commands":["cat /etc/resolv.conf","dig db.internal.network-layers-book.example"]}' \
  --query Command.CommandId --output text

aws ssm get-command-invocation --profile personal --region ap-northeast-1 \
  --command-id <コマンドID> \
  --instance-id "$(terraform output -raw instance_id)" \
  --query StandardOutputContent --output text
```

## 後片付け

```bash
terraform destroy
aws route53 list-hosted-zones --profile personal --query "HostedZones[].Name"
```

## 見る所

- 権威サーバーに直接聞くと `aa` 付きで答え、`1.1.1.1` では `NXDOMAIN` になる
- apex のエイリアスレコードは、`dig` では A レコードに見える
- インスタンスの中の問い合わせ先は `10.18.0.2`
