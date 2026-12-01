#!/bin/bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
config="$HOME/.config/omarchy/shell.json"
plugins="$HOME/.config/omarchy/plugins"
defaults="$OMARCHY_PATH/config/omarchy/shell.json"
activity_id="stappmus.activity-monitor"
activity_dir="$plugins/$activity_id"
activity_url="https://github.com/stappmus/omarchy-activity-monitor.git"

install_activity_monitor() (
  local stage
  if [[ ! -e "$activity_dir" && ! -L "$activity_dir" ]]; then
    stage=$(mktemp -d "$plugins/.activity-monitor.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    GIT_TERMINAL_PROMPT=0 git clone --depth 1 -- "$activity_url" "$stage/plugin"
    omarchy plugin validate "$stage/plugin"
    jq -e --arg id "$activity_id" '.id == $id and (.kinds | index("bar-widget") != null)' \
      "$stage/plugin/manifest.json" >/dev/null
    mv -T -- "$stage/plugin" "$activity_dir"
    echo "Installed $activity_id."
  else
    jq -e --arg id "$activity_id" '.id == $id and (.kinds | index("bar-widget") != null)' \
      "$activity_dir/manifest.json" >/dev/null
  fi
)

install_activity_monitor

if [[ -L "$config" ]]; then
  config=$(realpath -e -- "$config")
fi
source_file="$config"
[[ -e "$source_file" ]] || source_file="$defaults"
if ! current=$(jq -ces 'select(length == 1) | .[0] | select(type == "object" and .version == 1)' "$source_file"); then
  echo "Could not load a version 1 Omarchy shell config from $source_file." >&2
  exit 1
fi
updated=$(jq -c --slurpfile defaults "$defaults" -f "$script_dir/omarchy-shell.jq" <<<"$current")

if [[ "$current" != "$updated" ]]; then
  temporary=$(mktemp -- "$config.XXXXXXXX")
  trap 'rm -f -- "$temporary"' EXIT
  jq . <<<"$updated" >"$temporary"
  if [[ -f "$config" ]]; then
    chmod --reference="$config" "$temporary"
    backup=$(mktemp -- "$config.backup.XXXXXXXX")
    cp -p -- "$config" "$backup"
    echo "Backed up the Omarchy shell config to $backup."
  fi
  mv -fT -- "$temporary" "$config"
  echo "Applied Omarchy shell preferences."
fi

if omarchy-shell shell ping >/dev/null 2>&1; then
  omarchy-shell shell rescanPlugins >/dev/null
  if [[ "$current" != "$updated" ]]; then
    omarchy-shell shell reloadConfig >/dev/null
  fi
fi
