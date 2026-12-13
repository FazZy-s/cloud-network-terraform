#!/usr/bin/env bash
set -euo pipefail
if [[ $(id -u) != 0 ]]; then exec sudo -n bash "$0" "$@"; fi
iface=$(ip -4 route show default | awk '$1=="default" {print $5; exit}')
[[ "$iface" =~ ^[[:alnum:]_.:-]+$ ]] || { echo "Default NIC not found" >&2; exit 1; }
path=/etc/cloud-network-lab
install -d -m 0755 "$path"
cat > "$path/nat.nft" <<EOF
table ip cloud_network_lab_nat {
  chain postrouting {
    type nat hook postrouting priority srcnat; policy accept;
    ip saddr { 10.0.11.0/24, 10.0.12.0/24, 10.0.21.0/24, 10.0.22.0/24 } ip daddr != 10.0.0.0/16 oifname "$iface" tcp dport { 80, 443 } masquerade
  }
}
EOF
/usr/sbin/nft -c -f "$path/nat.nft"
cat > /etc/systemd/system/cloud-network-lab-nat.service <<'EOF'
[Unit]
Description=Cloud Network Lab NAT for the existing Bastion
Wants=network-online.target
After=network-online.target
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/nft -f /etc/cloud-network-lab/nat.nft
ExecStop=/usr/sbin/nft delete table ip cloud_network_lab_nat
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable cloud-network-lab-nat.service
systemctl restart cloud-network-lab-nat.service
printf 'net.ipv4.ip_forward = 1\n' >/etc/sysctl.d/90-cloud-network-lab-nat.conf
sysctl -p /etc/sysctl.d/90-cloud-network-lab-nat.conf
nft list table ip cloud_network_lab_nat
