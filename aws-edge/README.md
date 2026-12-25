# aws-edge

CloudFront（TLS の終端とキャッシュ）と AWS WAF（パスと送信元 IP の検査）を確かめるデモです。オリジンは公開しない S3 バケットで、OAC で CloudFront からだけ読めます。

**課金が発生することがあります。** 確かめたら必ず `terraform destroy` してください。料金は CloudFront、AWS WAF、S3 の料金ページを確認してください。

## 前提

- Terraform、AWS CLI
- `main.tf` の `profile = "personal"` は、自分のプロファイル名に書き換える（2か所）

## 実行の順番

```bash
terraform init
terraform apply -var "my_ip=$(curl -4 -s https://checkip.amazonaws.com)/32"
DOMAIN=$(terraform output -raw domain_name)
curl -sI https://$DOMAIN/
curl -sI http://$DOMAIN/
curl -sv -o /dev/null https://$DOMAIN/
dig @1.1.1.1 $DOMAIN
curl -si https://$DOMAIN/admin/index.html
curl -si https://$DOMAIN/nothing
```

許可する IP アドレスを文書用の値に変えて、同じページを取りに行きます。

```bash
terraform apply -var "my_ip=192.0.2.1/32"
curl -si https://$DOMAIN/admin/index.html
```

## 後片付け

CloudFront の削除には時間がかかります。

```bash
terraform destroy -var "my_ip=192.0.2.1/32"
aws cloudfront list-distributions --profile personal --query "DistributionList.Items[].Id"
aws wafv2 list-web-acls --scope CLOUDFRONT --region us-east-1 --profile personal
aws s3api list-buckets --profile personal --query "Buckets[].Name"
```

## 見る所

- `x-cache`、`server`、`age` のヘッダーで、キャッシュ、S3、CloudFront のどれが返したかが分かる（WAF が止めたかどうかは、ヘッダーだけでは決められない）
- 証明書の名前は `*.cloudfront.net`
- 同じ条件の接続でも、パスが `/admin` だと WAF が `403` を返す
- 存在しないパスの `403` は S3 が返す（`server: AmazonS3`）
