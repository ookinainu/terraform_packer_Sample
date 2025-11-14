#本ファイルではAmazon Linux AMI+Flaskアプリを作成

#packer自体の設定
packer {
    #プロバイダー及びプラグインの指定
    #プラグイン=packer⇔AWS間の連携ツール
    required_plugins {
        #今回はAWSのため以下を指定
        amazon = {
        version = ">= 1.0.0"
        source  = "github.com/hashicorp/amazon"
        }
    }
}

#変数定義
variable "aws_region" {
    #AMIをビルドするリージョン（東京）
    default = "ap-northeast-1"
}

#変数定義
variable "ami_name" {
    #作成するAMIの名前
    default = "flask-app-ami"
}

#AMI作成
source "amazon-ebs" "flask" {
    #変数呼び出しでリージョンを設定
    #インスタンスタイプを設定
    #標準ユーザー=ec2-user
    #変数呼び出しでAMIの名前を設定
    region                  = var.aws_region
    instance_type           = "t3.micro"
    ssh_username            = "ec2-user"
    ami_name                = "${var.ami_name}-{{timestamp}}"

  #Amazon Linux2023の最新バージョンを取得
  source_ami_filter {
    filters = {
      name                = "al2023-ami-*-x86_64"
      architecture        = "x86_64"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    #最新のAMIを自動で選択
    most_recent = true
    owners      = ["amazon"]
  }
}

#サーバー内の構築
build {
    #ビルドジョブ名
    name    = "flask-ami-build"
    #AMI作成で定義した情報を参照
    sources = ["source.amazon-ebs.flask"]

    provisioner "shell" {
    #サーバー内にインストールしたいソフトウェア等を記入
    inline = [
        #root権限でパッケージ更新
        "sudo dnf update -y",

        #root権限でPython、pipをインストール
        "sudo dnf install -y python3 python3-pip",

        #root権限でFlaskをインストール
        "sudo pip3 install flask",

        #アプリ配置用ディレクトリを作成
        "sudo mkdir -p /opt/flask_app",
    ]
  }

    #ローカルのFlaskアプリをEC2にアップロード
    provisioner "file" {
        #ローカルのFlaskアプリのディレクトリ
        source      = "./app/"
        #EC2上の配置先   
        destination = "/opt/flask_app"
    }

    #systemdサービス化（自動起動・再起動）
    provisioner "shell" {
    inline = [
        #Flask systemdサービスファイルを作成
        #systemdサービス=Linuxに「このアプリをどう起動・管理するか」を教える設定ファイル
        #ヒアドキュメントの開始
        #ヒアドキュメント=コマンドに複数行のテキストを渡す構文
        "sudo tee /etc/systemd/system/flask.service > /dev/null <<'EOF'",
        #サービスの概要や依存関係を定義するブロック
        "[Unit]",
        #サービスの概要
        "Description=Flask App",
        #このサービスはネットワークが起動すると開始
        "After=network.target",
        "",
        #アプリの実行方法を定義するブロック
        "[Service]",
        #ユーザー定義
        "User=ec2-user",
        #Flaskアプリの配置ディレクトリ
        "WorkingDirectory=/opt/flask_app",
        #Flaskアプリの起動コマンド（実行ファイル）とそれを動かすソフトウェアを指定
        "ExecStart=/usr/bin/python3 /opt/flask_app/application.py",
        #アプリが落ちた場合に再起動
        "Restart=always",
        "",
        #このサービスをどのターゲットに紐づけて有効化するかを定義するブロック
        "[Install]",
        #通常のマルチユーザーモード（OS起動時）で有効化 
        "WantedBy=multi-user.target",
        #ヒアドキュメントの終了（flask.serviceへ書き込み完了）
        "EOF",
        "",
        
        #作成したサービスファイルをsystemdに認識させる
        "sudo systemctl daemon-reload",

        #自動起動を有効化
        #Flask.serviceのシンボリックリンク（ショートカット）を作成
        "sudo systemctl enable flask"


  ]
    }
}