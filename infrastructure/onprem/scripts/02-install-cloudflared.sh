#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Run as the Ubuntu user; the script will use sudo where needed." >&2
  exit 1
fi
if [[ ! -d /run/systemd/system ]]; then
  echo "WSL systemd is not running. Enable systemd in /etc/wsl.conf, run 'wsl --shutdown' from Windows, then reopen Ubuntu." >&2
  exit 1
fi

sudo install -d -m 0755 /usr/share/keyrings
curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
echo 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' | sudo tee /etc/apt/sources.list.d/cloudflared.list >/dev/null
sudo apt-get update
sudo apt-get install -y cloudflared

read -r -s -p "Paste the onprem tunnel connector token: " TUNNEL_TOKEN
echo
if [[ -z "$TUNNEL_TOKEN" ]]; then
  echo "Tunnel token cannot be empty." >&2
  exit 1
fi
sudo install -d -m 0700 /etc/cloudflared
printf '%s' "$TUNNEL_TOKEN" | sudo tee /etc/cloudflared/tunnel-token >/dev/null
unset TUNNEL_TOKEN
sudo chmod 0600 /etc/cloudflared/tunnel-token

sudo tee /etc/systemd/system/cloudflared.service >/dev/null <<'EOF'
[Unit]
Description=Cloudflare Tunnel connector
Wants=network-online.target
After=network-online.target

[Service]
Type=simple
ExecStart=/usr/bin/cloudflared tunnel --no-autoupdate run --token-file /etc/cloudflared/tunnel-token
Restart=on-failure
RestartSec=5s
User=root
NoNewPrivileges=true
ProtectHome=true
ProtectSystem=strict
ReadOnlyPaths=/etc/cloudflared/tunnel-token

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now cloudflared
sudo systemctl --no-pager --full status cloudflared
