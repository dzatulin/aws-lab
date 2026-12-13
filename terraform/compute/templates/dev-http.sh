
#!/bin/bash
set -euo pipefail

mkdir -p /opt/aws-lab-http

cat > /opt/aws-lab-http/server.py <<'PYTHON'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        payload = (
            "AWS Lab DEV VPC OK\n"
            f"source_ip={self.client_address[0]}\n"
        ).encode("utf-8")

        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
PYTHON

cat > /etc/systemd/system/aws-lab-http.service <<'EOF'
[Unit]
Description=AWS Lab HTTP Source IP Test
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/python3 -u /opt/aws-lab-http/server.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now aws-lab-http
