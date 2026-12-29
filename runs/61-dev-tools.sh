#!/usr/bin/env bash
set -euo pipefail
scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)
source "$scripts/lib.sh"
[[ $(detect_distro) == debian ]] || exit 0
source "$scripts/debian-tools.sh"

for tool in "${dev_tools[@]}"; do
  install_package "${tool%%:*}" "${tool##*:}"
done
command -v uv >/dev/null || pipx install uv

mkdir -p "$HOME/.local/bin"
target="$HOME/.local/bin/dev-doctor"
if [[ ! -e $target && ! -L $target ]]; then
  ln -s "$scripts/dev-doctor" "$target"
elif [[ ! $target -ef "$scripts/dev-doctor" ]]; then
  echo "Keeping existing $target. Run $scripts/dev-doctor directly." >&2
fi

# The Node step runs in a separate shell on a fresh install.
if ! command -v npm >/dev/null; then
  export NVM_DIR="$HOME/.nvm"
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default
fi
npm exec --yes --package="playwright@$playwright_version" -- playwright install --with-deps chromium
