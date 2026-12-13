#!/bin/bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/../scripts/lib.sh"

if [[ "$(detect_os)" != "linux" || "$(detect_distro)" != "debian" ]]; then
  exit 0
fi

if (( EUID == 0 )); then
  echo "Run Rex setup as the user who will own the Rex sessions." >&2
  exit 1
fi

if ! dpkg-query -W -f='${Status}' rex-archive-keyring 2>/dev/null |
  grep -qx 'install ok installed' || [[ ! -x /usr/bin/rex ]]; then
  install_package curl
  curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh
fi

if [[ ! -d /run/systemd/system ]]; then
  echo "Rex installed. Run setup again on a booted systemd host to enable its service."
  exit 0
fi

drop_in="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/rex.service.d"
mkdir -p "$drop_in"
cat > "$drop_in/50-dotfiles-tailscale.conf" <<'UNIT'
[Service]
ExecStart=
ExecStart=/usr/bin/rex server run --log-format text --tailscale
UNIT

if [[ "$(loginctl show-user "$(id -un)" --property=Linger --value)" != "yes" ]]; then
  run_as_root loginctl enable-linger "$(id -un)"
fi

systemctl --user daemon-reload
# Start at boot even if no local client has connected to Rex's socket.
systemctl --user enable rex.service
if systemctl --user is-active --quiet rex.service; then
  # Enable Tailscale on the live server without interrupting its sessions.
  env -u REX_SERVER /usr/bin/rex server tailscale on
else
  systemctl --user start rex.service
fi

echo "Rex starts at boot. For first-time Tailscale sign-in, run: rex server tailscale login"
