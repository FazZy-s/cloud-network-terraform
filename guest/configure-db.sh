#!/usr/bin/env bash
set -euo pipefail
if [[ $(id -u) != 0 ]]; then exec sudo -n bash "$0" "$@"; fi
ip -4 addr show | grep -qw '10.0.21.7' || { echo "Unexpected DB IP" >&2; exit 1; }
if ! rpm -q mariadb105-server >/dev/null; then
  dnf -y install mariadb105-server
fi
cat >/etc/my.cnf.d/90-cloud-network-lab.cnf <<'EOF'
[mysqld]
bind-address=10.0.21.7
port=3306
local_infile=0
EOF
systemctl enable mariadb
systemctl restart mariadb
mariadb --protocol=socket -N -B -e 'SELECT 1;'
# Permit the two named hosts to negotiate the MySQL protocol. These users
# have no schema privileges and their random passwords are never exported.
for source in 10.0.11.205 10.0.12.106; do
    password=$(openssl rand -hex 32)
    printf "CREATE USER IF NOT EXISTS 'lab_probe'@'%s' IDENTIFIED BY '%s';\n" "$source" "$password" | mariadb --protocol=socket
done
unset password
ss -ltn | grep ':3306 '
