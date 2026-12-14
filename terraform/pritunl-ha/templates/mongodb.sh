cat >/etc/yum.repos.d/mongo.repo <<'REPO'
[mongodb-org-8.0]
name=MongoDB
baseurl=https://repo.mongodb.org/yum/redhat/9/mongodb-org/8.0/x86_64/
gpgcheck=1
enabled=1
gpgkey=https://pgp.mongodb.com/server-8.0.asc
REPO
dnf -y install mongodb-org
umask 077
openssl req -x509 -newkey rsa:3072 -nodes -days 730 -subj /CN=LabMongoCA -keyout ca.key -out ca.pem
openssl req -newkey rsa:3072 -nodes -subj /CN=ha-mongo -keyout server.key -out server.csr
echo 'subjectAltName=IP:10.10.31.10,IP:127.0.0.1,DNS:localhost' > extensions
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 365 -extfile extensions -out server.crt
cat server.key server.crt >/etc/mongod.pem
install -m 644 ca.pem /etc/mongo-ca.pem
chown mongod:mongod /etc/mongod.pem
cat >/etc/mongod.conf <<'CONF'
storage:
  dbPath: /var/lib/mongo
systemLog:
  destination: file
  path: /var/log/mongodb/mongod.log
  logAppend: true
net:
  bindIp: 127.0.0.1,10.10.31.10
  tls:
    mode: requireTLS
    certificateKeyFile: /etc/mongod.pem
    CAFile: /etc/mongo-ca.pem
    allowConnectionsWithoutCertificates: true
security:
  authorization: enabled
CONF
chmod 644 /etc/mongod.conf
systemctl enable --now mongod
mongo=(mongosh --quiet --host 127.0.0.1 --tls --tlsCAFile ca.pem)
for i in {1..30}; do "${mongo[@]}" --eval 'db.runCommand({ping:1})' && break; sleep 2; done
openssl rand -hex 32 >admin.pass
openssl rand -hex 32 >app.pass
"${mongo[@]}" --eval '
const admin=db.getSiblingDB("admin"), pw=require("fs").readFileSync("admin.pass","utf8").trim()
admin.createUser({user:"haAdmin",pwd:pw,roles:["root"]})
admin.auth("haAdmin",pw)
db.getSiblingDB("pritunl").createUser({user:"pritunl",pwd:require("fs").readFileSync("app.pass","utf8").trim(),roles:["dbOwner"]})'
python3 - <<'PY'
import json,pathlib
p=pathlib.Path
p('/run/ha-param').write_text(json.dumps(dict(Name='/pritunl-ha/v1/connection',Type='SecureString',Value=json.dumps(dict(ca=p('ca.pem').read_text(),password=p('app.pass').read_text().strip())))))
PY
aws ssm put-parameter --cli-input-json file:///run/ha-param
rm -f /run/ha-param app.pass
