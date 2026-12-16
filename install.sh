#!/bin/bash
# =====================================================================
# install.sh - Tu dong cai het: cong cu + Docker + Wazuh (SIEM)
# Chay tren Ubuntu 24.04 (arm64 hoac amd64):
#   sudo -i
#   chmod +x ./install.sh
#   bash ./install.sh
# =====================================================================
set -e

if [ "$(id -u)" -ne 0 ]; then
  echo "Hay chay bang quyen root: sudo -i roi bash ./install.sh"
  exit 1
fi

echo "=== 0. Kiem tra cau hinh may (Wazuh can >= 4GB RAM, 2 CPU) ==="
RAM_KB=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
CPUS=$(nproc)
echo "RAM: $((RAM_KB/1024)) MB | CPU: $CPUS nhan"
if [ "$RAM_KB" -lt 3700000 ] || [ "$CPUS" -lt 2 ]; then
  echo "LOI: May ao chua du 4GB RAM va 2 CPU. Tang trong UTM (Edit > System) roi chay lai."
  exit 1
fi

echo "=== 1. Kiem tra mang ==="
if ! curl -sI -m 10 https://download.docker.com >/dev/null; then
  echo "LOI: Khong ra duoc internet. Kiem tra OPNsense va DNS roi chay lai."
  exit 1
fi

echo "=== 2. Cap nhat he thong va cai cong cu ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl gnupg ufw nmap openssl iproute2

echo "=== 3. Thiet lap khoa GPG va kho APT cua Docker (Ubuntu 24.04 noble) ==="
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

echo "=== 4. Cai Docker Engine, containerd, Buildx va Compose plugin ==="
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

echo "=== 5. Bat dich vu va kiem tra phien ban ==="
systemctl enable --now docker
docker --version
docker compose version

echo "=== 6. Mo cong tuong lua (chi khi ufw dang bat) ==="
if ufw status | grep -q "Status: active"; then
  ufw allow 22/tcp
  ufw allow 443/tcp
  ufw allow 1514/tcp
  ufw allow 1515/tcp
  ufw allow 55000/tcp
fi

echo "=== 7. Cai Wazuh all-in-one (mat khoang 10-20 phut) ==="
sysctl -w vm.max_map_count=262144
cd /root
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
chmod +x wazuh-install.sh
bash ./wazuh-install.sh -a 2>&1 | tee /root/wazuh-install-output.log

echo ""
echo "=== XONG ==="
IP=$(ip -4 -o addr show scope global | awk '{print $4}' | cut -d/ -f1 | head -n 1)
echo "Giao dien Wazuh: https://$IP  (user: admin)"
echo "Mat khau admin nam trong file: /root/wazuh-install-output.log"
echo "Xem lai mat khau bang lenh:"
echo "  tar -O -xvf /root/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt"
