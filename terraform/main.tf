# Terraform AWS Infrastructure Example
# 構築構成：VPC、EC2、ALB（個人学習環境用）
# 構築内容概要：
# - VPC + 2AZ構成（Public/Private）
# - ALB + EC2(2台) 構成
# - packer構築含む

#プロバイダーブロック
provider "aws" {
	#東京リージョン
	region = "ap-northeast-1"
}

#VPC
resource "aws_vpc" "Terra_VPC"{
	cidr_block="10.0.0.0/16"
	#VPCエンドポイント⇔Lambda等で使用
	#両者はAWSサービス内の通信なのでパブリックIPは不要
	#名前解決を有効にして、お互いをDNSで特定→通信
	#AWSのDNS=AWSリソースをホスト名⇔プライベートIPに変換
	#VPC内でDNS解決を有効化
    enable_dns_support   = true
	#各ENIやインスタンスに内部ホスト名を割り当て
    enable_dns_hostnames = true
	tags={
		Name="aws_VPC"
		project="terraform-PackerPro"
	}
}

#インターネットゲートウェイ
resource "aws_internet_gateway" "Terra_IGW"{
	#どのVPCに関連しているのかを指定
	vpc_id=aws_vpc.Terra_VPC.id
	tags={
		Name="aws_IGW"
		project="terraform-PackerPro"
	}
}

#pubルートテーブル
resource "aws_route_table" "Terra_Pub_RouteTable"{
	#どのVPCに関連しているのかを指定
	#他サービスの呼び出し方は原則、サービス名.Terraform上の名前.id
	vpc_id=aws_vpc.Terra_VPC.id
	route{
		cidr_block="0.0.0.0/0"
		gateway_id = aws_internet_gateway.Terra_IGW.id
	}
	tags={
		project="terraform-PackerPro"
	}
}

#priルートテーブル
resource "aws_route_table" "Terra_Pri_RouteTable"{
	#どのVPCに関連しているのかを指定
	#他サービスの呼び出し方は原則、サービス名.Terraform上の名前.id
	vpc_id=aws_vpc.Terra_VPC.id
	tags={
		project="terraform-PackerPro"
	}
}

#Publicサブネット-1a
resource "aws_subnet" "Terra_Pub_Subnet"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.10.0/24"
	availability_zone = "ap-northeast-1a"
	#EC2起動時に自動でPublicIPを所有
	map_public_ip_on_launch = true 
	tags={
		project="terraform-PackerPro"
	}
}

#Privateサブネット-1a
resource "aws_subnet" "Terra_Pri_Subnet"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.20.0/24"
	availability_zone = "ap-northeast-1a"

	tags={
		project="terraform-PackerPro"
	}

}

#Publicサブネット-1c
resource "aws_subnet" "Terra_Pub_Subnet2"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.30.0/24"
	availability_zone = "ap-northeast-1c"
	#EC2起動時に自動でPublicIPを所有
	map_public_ip_on_launch = true 
	tags={
		project="terraform-PackerPro"
	}
}

#Privateサブネット-1c
resource "aws_subnet" "Terra_Pri_Subnet2"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.40.0/24"
	availability_zone = "ap-northeast-1c"
	tags={
		project="terraform-PackerPro"
		}

}

#pubルートテーブルとPublicサブネット1aを関連付け
resource "aws_route_table_association" "attatch_pub_1a"{
	subnet_id = aws_subnet.Terra_Pub_Subnet.id
	route_table_id = aws_route_table.Terra_Pub_RouteTable.id
}

#pubルートテーブルとPublicサブネット1aを関連付け
resource "aws_route_table_association" "attatch_pub_1c"{
	subnet_id = aws_subnet.Terra_Pub_Subnet2.id
	route_table_id = aws_route_table.Terra_Pub_RouteTable.id
}

#ルートテーブルとPrivateサブネット1aを関連付け
resource "aws_route_table_association" "attatch_pri_1a"{
	subnet_id = aws_subnet.Terra_Pri_Subnet.id
	route_table_id = aws_route_table.Terra_Pri_RouteTable.id
}

#ルートテーブルとPrivateサブネット1cを関連付け
resource "aws_route_table_association" "attatch_pri_1c"{
	subnet_id = aws_subnet.Terra_Pri_Subnet2.id
	route_table_id = aws_route_table.Terra_Pri_RouteTable.id
}

#ALBのセキュリティグループを作成
resource "aws_security_group" "Terra_ALB_SG" {
  	name   = "aws_ALB_SG"
  	vpc_id = aws_vpc.Terra_VPC.id

  	#インバウンドルール
  	#HTTPをすべて許可
	ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  	}

  	#アウトバウンドルール
  	#レスポンスをすべて許可。デフォルト
  	egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  	}

  	tags = {
		project="terraform-PackerPro"
	}
}

#ALB作成
#ALBのnameには小文字のみ指定可能
resource "aws_lb" "Terra_ALB" {
	name               = "aws-alb-packer"
  	#パブリック用（インターネット用）＝false
  	#プライベート用＝true
  	internal           = false
  	#ELBの種類を指定（ALB、NLB等）
  	load_balancer_type = "application"
  	#ALBにアタッチするセキュリティグループを指定
  	#原則ALB用のセキュリティグループを作成して指定
  	security_groups    = [aws_security_group.Terra_ALB_SG.id]
  	#関連するサブネットを指定
  	subnets            = [
    	aws_subnet.Terra_Pub_Subnet.id,
    	aws_subnet.Terra_Pub_Subnet2.id
  	]
	tags = {
		project="terraform-PackerPro"
	}
}

#ALBのターゲットグループを作成
resource "aws_lb_target_group" "Terra_ALB_TG" {
	name     = "aws-tg-packer"
	#ALBがリクエストを転送する先
	#EC2のアプリケーションが8080でリッスン
  	port     = 8080
  	protocol = "HTTP"
  	vpc_id   = aws_vpc.Terra_VPC.id

	#ターゲットへのヘルスチェックの設定
  	health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  	}

  	tags = {
		project="terraform-PackerPro"
	}
}

#ALBにターゲットグループ（EC2①）をアタッチ
resource "aws_lb_target_group_attachment" "attach_ec2_1a" {
	target_group_arn = aws_lb_target_group.Terra_ALB_TG.arn
	target_id        = aws_instance.Terra_EC2_1a.id
	#ALBがリクエストを転送する先
	#EC2のアプリケーションが8080でリッスン
	port             = 8080
}

#ALBにターゲットグループ（EC2②）をアタッチ
resource "aws_lb_target_group_attachment" "attach_ec2_1c" {
	target_group_arn = aws_lb_target_group.Terra_ALB_TG.arn
	target_id        = aws_instance.Terra_EC2_1c.id
	#ALBがリクエストを転送する先
	#EC2のアプリケーションが8080でリッスン
	port             = 8080
}

#リスナーの作成
#ALBへのリクエスト処理
resource "aws_lb_listener" "Terra_Listener" {
	#同リスナーの所属するALBを指定
	load_balancer_arn = aws_lb.Terra_ALB.arn
	#ALBがHTTPリクエストに対して動作
	port              = "80"
	protocol          = "HTTP"
	#デフォルトの挙動を指定。以下のターゲットにリクエスト送信
	default_action {
		type             = "forward"
		target_group_arn = aws_lb_target_group.Terra_ALB_TG.arn
	}
}

#priサーバー用セキュリティグループ
#セキュリティグループはEC2で指定する必要があるのでterraform上は必ず先に作る
resource "aws_security_group" "Terra_SG" {
	name   = "aws_SG"
  	vpc_id = aws_vpc.Terra_VPC.id

	#インバウンドルール
	#HTTPリクエストはALBからのみ許可
	ingress {
		from_port   = 8080
		to_port     = 8080
		protocol    = "tcp"
		security_groups = [aws_security_group.Terra_ALB_SG.id]
	}

	#アウトバウンドルール
	#すべてのHTTPアクセスへのレスポンスを許可
	egress {
		from_port   = 0
		to_port     = 0
		protocol    = "-1"
		cidr_blocks = ["0.0.0.0/0"]
	}
	tags = { 
		project="terraform-PackerPro"
	}

}

#EC2（1a）
resource "aws_instance" "Terra_EC2_1a" {
	#packerで作ったAMIを指定
	ami                    = "ami-064c887b4810a3134"
  	instance_type          = "t3.micro"
  	subnet_id              = aws_subnet.Terra_Pri_Subnet.id
  	vpc_security_group_ids = [aws_security_group.Terra_SG.id]
	#packerでサーバー内を構築するため不要
	#また.pemではなくAWS上の名前を記載するだけでOK
	#key_name               = 
  	associate_public_ip_address = false
	private_ip    = "10.0.20.10"
	tags = {
		project="terraform-PackerPro"
	}
}

#EC2（1c）
resource "aws_instance" "Terra_EC2_1c" {
	#packerで作ったAMIを指定
	ami                    = "ami-064c887b4810a3134"
	instance_type          = "t3.micro"
	subnet_id              = aws_subnet.Terra_Pri_Subnet2.id
	vpc_security_group_ids = [aws_security_group.Terra_SG.id]
	#packerでサーバー内を構築するため不要
	#また.pemではなくAWS上の名前を記載するだけでOK
	#key_name               = 
	associate_public_ip_address = false
	private_ip    = "10.0.40.10"
	tags = {
		project="terraform-PackerPro"
	}
}