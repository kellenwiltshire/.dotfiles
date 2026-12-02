#!/bin/bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/../scripts/lib.sh"

if [[ "$(detect_os)" != "macos" ]]; then
  echo "⏭️  Skipping prwatch (not macOS)."
  exit 0
fi

echo "👀 Installing the prwatch poller..."

launch_agents="$HOME/Library/LaunchAgents"
if [[ -d "$launch_agents" && ! -w "$launch_agents" ]]; then
  echo "⚠️  $launch_agents is owned by $(stat -f %Su "$launch_agents"), so prwatch can't poll or merge."
  echo "   With admin from Self Service, run: sudo chown \"\$USER\":staff $launch_agents"
  echo "   Then rerun: ./setup.sh prwatch"
  exit 0
fi

prwatch install

echo "✅ prwatch complete."
