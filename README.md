# Terraform AWS Infrastructure (EC2 + ALB + VPC + Packer)

## 構成概要
- VPC（Public / Private × 2AZ構成）
- ALB（Application Load Balancer）
- EC2 × 2台（PackerでFlaskアプリをビルドしたAMIを使用）
- Security Group（ALB / EC2分離）
- systemdによるFlaskアプリ自動起動
- Terraform + Packer による完全IaC構成

## デプロイ方法
```bash
# AMIのビルド
cd packer
packer init .
packer build flask.pkr.hcl

# インフラ構築
cd ../terraform
terraform init
terraform plan
terraform apply
```

## ディレクトリ構成
```text
├── packer/
│   ├── flask.pkr.hcl
│   └── app/
│       └── application.py
├── terraform/
│   └── main.tf
└── README.md
```
