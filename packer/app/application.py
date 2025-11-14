from flask import Flask
app = Flask(__name__)

#アプリが軽い場合は/helth→200を作らなくても問題なし
@app.route("/")
def hello():
    return "Hello from Packer-built AMI!"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)