#!/bin/bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
source_dir="$OMARCHY_PATH/shell/plugins/notifications"
plugin="omarchy/.config/omarchy/plugins/kellen.notifications"
target="$repo_root/$plugin"

if [[ ! -f "$source_dir/manifest.json" ]]; then
  echo "Omarchy's built-in notification plugin was not found at $source_dir." >&2
  exit 1
fi
changes=$(git -C "$repo_root" status --porcelain -- "$plugin")
if [[ -n "$changes" ]]; then
  echo "Commit or stash the local notification plugin edits before refreshing it." >&2
  exit 1
fi

stage=$(mktemp -d "$repo_root/.notifications-refresh.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
mkdir "$stage/plugin"
cp -aL -- "$source_dir/." "$stage/plugin/"
cp -- "$target/LICENSE" "$stage/plugin/LICENSE"

if ! patch --batch --forward --fuzz=0 --no-backup-if-mismatch \
    --directory="$stage/plugin" -p1 <"$script_dir/omarchy-notifications.patch"; then
  echo "The layout patch needs updating for this Omarchy release. The tracked clone is intact." >&2
  exit 1
fi
jq -e '
  select(.id == "omarchy.notifications" and .entryPoints.service == "Service.qml") |
  .id = "kellen.notifications" |
  .name = "My Notifications" |
  .omarchy.clonedFrom = "omarchy.notifications" |
  del(.omarchy.clonePaths)
' "$stage/plugin/manifest.json" >"$stage/manifest.json"
mv -f -- "$stage/manifest.json" "$stage/plugin/manifest.json"
omarchy plugin validate "$stage/plugin"

if diff -qr -- "$target" "$stage/plugin" >/dev/null; then
  echo "The tracked notification plugin already matches this Omarchy release."
  exit 0
else
  status=$?
  [[ "$status" == 1 ]] || exit "$status"
fi

mv --exchange --no-copy -T -- "$stage/plugin" "$target"
echo "Refreshed the tracked notification plugin. Review the diff, then restow and restart the shell."
