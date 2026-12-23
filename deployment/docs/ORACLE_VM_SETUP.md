# Oracle Cloud VM Setup (Always Free)

## 1. Create VM
- OCI Console -> Compute -> Instances -> Create Instance
- Name: `matrimony-prod`
- Image: **Ubuntu 24.04 LTS** (aarch64/Arm)
- Shape: **VM.Standard.A1.Flex** (Ampere) ? 2 OCPU, 12 GB RAM
- Networking: VCN with public subnet, assign public IPv4
- Add your SSH public key (ed25519 recommended)
- Boot volume: default (within Always Free)

## 2. Networking / Security List (OCI)
Ingress rules:
- TCP 22 (SSH) ? restrict to your admin IP/CIDR
- TCP 80 (HTTP) ? 0.0.0.0/0 (Caddy ACME HTTP challenge / redirect)
- TCP 443 (HTTPS) ? 0.0.0.0/0
Egress: allow all (for GHCR pulls, ACME, package updates). No other inbound ports.

## 3. OS setup
```bash
ssh ubuntu@<VM_PUBLIC_IP>
sudo apt-get update && sudo apt-get -y install git
# copy repo/deployment folder to VM or git clone
sudo bash /opt/matrimony/scripts/initial-server-setup.sh deploy
```
Script installs Docker (arm64), configures UFW (22/80/443), log rotation, creates `/opt/matrimony`.

## 4. Copy deployment bundle
From local machine (PowerShell):
```powershell
scp -r deployment ubuntu@<VM_PUBLIC_IP>:/tmp/deployment
ssh ubuntu@<VM_PUBLIC_IP> "sudo rsync -a /tmp/deployment/ /opt/matrimony/ && sudo chown -R deploy:deploy /opt/matrimony"
```

## 5. Configure secrets
```bash
sudo -u deploy cp /opt/matrimony/env/.env.example /opt/matrimony/env/.env
sudo -u deploy chmod 600 /opt/matrimony/env/.env
sudo -u deploy nano /opt/matrimony/env/.env
```
Set real values: `IMAGE_TAG`, `SUPER_ADMIN_DOMAIN`, `ACME_EMAIL`, DB passwords, JWT/OTP/internal secrets.

## 6. GHCR login (for private images)
```bash
sudo -u deploy docker login ghcr.io -u <github-username> -p <PAT_packages_read>
```
PAT needs `read:packages` only. Store minimally; prefer fine-grained token.

## 7. DNS
Create A records to VM public IP:
- `admin.platform.example.com` -> `<VM_PUBLIC_IP>` (Super Admin)
- tenant domains (e.g. `matrimony-example.com`, `abc.example.com`) -> `<VM_PUBLIC_IP>`
Wait for DNS propagation before first TLS issuance.

## 8. First deploy
```bash
cd /opt/matrimony
sudo -u deploy bash scripts/deploy.sh --tag <sha-tag> --service all --migrate
sudo -u deploy bash scripts/health-check.sh all
```
