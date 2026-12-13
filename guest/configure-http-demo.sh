#!/usr/bin/env bash
set -euo pipefail
if [[ $(id -u) != 0 ]]; then exec sudo -n bash "$0" "$@"; fi
role=${1:-}
name=${2:-}
case "$role:$name" in
  app:AppServer-A|app:AppServer-B) port=8080 ;;
  web:WebServer-A|web:WebServer-B) port=80 ;;
  *) echo "Unexpected role/name" >&2; exit 1 ;;
esac
test -x /usr/bin/python3
install -d -m 0755 /opt/cloud-network-lab
cat >/opt/cloud-network-lab/http_service.py <<'PY'
import itertools
import json
import os
from pathlib import Path
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.request import ProxyHandler, build_opener

ROLE = os.environ["LAB_ROLE"]
NAME = os.environ["LAB_NAME"]
PORT = int(os.environ["LAB_PORT"])
APPS = ("10.0.11.205", "10.0.12.106")
NEXT = itertools.cycle(range(len(APPS)))
DB = "10.0.21.7"
OPENER = build_opener(ProxyHandler({}))
HEALTH_LOCK = threading.Lock()
HEALTH_UNTIL = 0.0
HEALTH_RESULT = "unreachable"

def check_db():
    global HEALTH_UNTIL, HEALTH_RESULT
    with HEALTH_LOCK:
        stamp = time.monotonic()
        if stamp < HEALTH_UNTIL:
            return HEALTH_RESULT
        result = "unreachable"
        creds = os.environ.get("CREDENTIALS_DIRECTORY")
        if creds:
            try:
                run = subprocess.run(
                    ["/usr/bin/mariadb", "--defaults-extra-file=" + str(Path(creds, "db-client.cnf")),
                     "--connect-timeout=1", "--batch", "--skip-column-names", "--execute=SELECT 1"],
                    stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=1.35,
                )
                if run.returncode == 0 and run.stdout.strip() == "1":
                    result = "mysql_handshake_ok"
            except (OSError, subprocess.TimeoutExpired):
                pass
        HEALTH_RESULT, HEALTH_UNTIL = result, time.monotonic()+1.0
        return result


class Demo(BaseHTTPRequestHandler):
    def do_GET(self):
        if ROLE == "web" and self.path == "/" and Path("/opt/cloud-network-lab/load-balancer.html").is_file():
            data = Path("/opt/cloud-network-lab/load-balancer.html").read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("Content-Security-Policy", "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if self.path not in ("/", "/health", "/route") or (self.path == "/route" and ROLE != "web"):
            self.send_error(404)
            return
        response = {"server": NAME}
        status = 200
        if ROLE == "app":
            response["database"] = check_db()
            response["database_probe"] = "authenticated_select_1"
        elif self.path == "/route":
            first = next(NEXT)
            status = 503
            for host in APPS[first:] + APPS[:first]:
                try:
                    with OPENER.open(f"http://{host}:8080/health", timeout=1.5) as upstream:
                        result = json.loads(upstream.read(4096))
                    if result.get("database") == "mysql_handshake_ok":
                        response["upstream"] = result
                        status = 200
                        break
                except (OSError, ValueError, KeyError):
                    continue
            if status == 503:
                response["error"] = "no healthy application path"
        else:
            response["apps"] = {}
            for host, label in zip(APPS, ("AppServer-A", "AppServer-B")):
                try:
                    with OPENER.open(f"http://{host}:8080/health", timeout=2.5) as app:
                        result = json.loads(app.read(4096))
                    response["apps"][result["server"]] = result["database"]
                except (OSError, ValueError, KeyError):
                    response["apps"][label] = "unreachable"
        data = (json.dumps(response, sort_keys=True) + "\n").encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

ThreadingHTTPServer(("0.0.0.0", PORT), Demo).serve_forever()
PY
cap=
cred=
if [[ "$port" == 8080 ]]; then
  test -x /usr/bin/mariadb
  test -s /etc/cloud-network-lab/mariadb-health.cnf
  cred='LoadCredential=db-client.cnf:/etc/cloud-network-lab/mariadb-health.cnf'
fi
if [[ "$port" == 80 ]]; then
  if [[ -f "${3:-}" ]]; then install -m 0644 "$3" /opt/cloud-network-lab/load-balancer.html; fi
  cap=$'AmbientCapabilities=CAP_NET_BIND_SERVICE\nCapabilityBoundingSet=CAP_NET_BIND_SERVICE'
fi
cat > /etc/systemd/system/cloud-network-lab-http.service <<EOF
[Unit]
Description=Cloud Network Lab $name demonstration endpoint
After=network-online.target
Wants=network-online.target
[Service]
Type=simple
DynamicUser=yes
Environment=LAB_ROLE=$role
Environment=LAB_NAME=$name
Environment=LAB_PORT=$port
ExecStart=/usr/bin/python3 /opt/cloud-network-lab/http_service.py
Restart=on-failure
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
$cap
$cred
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable cloud-network-lab-http.service
systemctl restart cloud-network-lab-http.service
curl --noproxy '*' -fsS --retry 3 --retry-connrefused --max-time 8 "http://127.0.0.1:$port/health"
