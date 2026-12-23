#!/usr/bin/env bash
set -euo pipefail

# Oracle Ubuntu 24.04 ARM64 (Ampere A1) initial hardening + Docker install.
# Run as a sudo-capable user: sudo bash deployment/scripts/initial-server-setup.sh <deploy_user>

DEPLOY_USER="${1:-deploy}"
APP_DIR="/opt/matrimony"

if [[ $EUID -ne 0 ]]; then echo "Run as root (sudo)."; exit 1; fi

echo "[1/7] System update"
apt-get update
apt-get -y upgrade
apt-get -y install ca-certificates curl gnupg lsb-release ufw fail2ban jq postgresql-client

echo "[2/7] Install Docker (official repo, ARM64)"
install -m 0755 -d /etc/apt/keyrings
if [[ ! -f /etc/apt/keyrings/docker.gpg ]]; then
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg
fi
ARCH=$(dpkg --print-architecture) # arm64 on A1
. /etc/os-release
echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get -y install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

echo "[3/7] Create deploy user + directories"
if ! id -u "$DEPLOY_USER" >/dev/null 2>&1; then
  adduser --disabled-password --gecos "" "$DEPLOY_USER"
fi
usermod -aG docker "$DEPLOY_USER"
mkdir -p "$APP_DIR"/{compose,caddy,postgres/init,env,scripts,backups,logs}
chown -R "$DEPLOY_USER":"$DEPLOY_USER" "$APP_DIR"
chmod 750 "$APP_DIR" "$APP_DIR/env" "$APP_DIR/backups"

echo "[4/7] Docker daemon log rotation"
mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<'JSON'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" },
  "live-restore": true
}
JSON
systemctl enable docker
systemctl restart docker

echo "[5/7] UFW firewall (public 80/443 only; SSH limited)"
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp comment 'SSH (restrict source CIDR in production)'
ufw allow 80/tcp comment 'HTTP'
ufw allow 443/tcp comment 'HTTPS'
ufw --force enable

echo "[6/7] SSH hardening reminder"
echo "  - Ensure key-based SSH works for $DEPLOY_USER before disabling passwords."
echo "  - Then set PasswordAuthentication no in /etc/ssh/sshd_config and restart ssh."

echo "[7/7] Kernel/sysctl sanity for containers"
cat > /etc/sysctl.d/99-matrimony.conf <<'SYS'
vm.max_map_count=262144
net.core.somaxconn=1024
SYS
sysctl --system >/dev/null || true

echo "Done. Next: copy deployment/ to $APP_DIR, create $APP_DIR/env/.env, login to GHCR, run deploy.sh"
