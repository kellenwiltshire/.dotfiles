#!/bin/bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
source "$script_dir/../scripts/lib.sh"

packages=(shared)
omarchy_path="${OMARCHY_PATH:-/usr/share/omarchy}"
if [[ "$(detect_os)" == "macos" ]]; then
  packages+=(macos)
else
  packages+=(linux)
  if [[ "$(detect_distro)" != "debian" &&
        -f "$omarchy_path/shell/plugins/notifications/manifest.json" ]]; then
    packages+=(omarchy)
  fi
fi

cd "$repo_root"

resolve_link() {
  local path="$1"
  if command -v realpath >/dev/null 2>&1; then
    realpath "$path" 2>/dev/null || true
  else
    readlink "$path" 2>/dev/null || true
  fi
}

repo_name=$(basename "$repo_root")

# stow --restow only knows about files the package still contains, so deleting or
# renaming one leaves a dangling symlink in $HOME forever. Clear those out first.
prune_orphans() {
  local package="$1"
  local entry target link dest

  while IFS= read -r entry; do
    if [[ "$(detect_distro)" == "debian" && "$package" == "linux" && "$entry" == "linux/.config" ]]; then
      continue
    fi

    target="$HOME/$(basename "$entry")"
    [[ -e "$target" || -L "$target" ]] || continue

    while IFS= read -r link; do
      dest=$(readlink "$link")

      case "$dest" in
        "$repo_root"/* | *"/$repo_name/$package/"*) ;;
        *) continue ;;
      esac

      [[ -e "$link" ]] && continue

      echo "🧹 Removing orphaned symlink $link"
      rm -f "$link"
    done < <(find "$target" -type l 2>/dev/null)
  done < <(find "$package" -mindepth 1 -maxdepth 1)
}

backup_conflicts() {
  local package="$1"
  while IFS= read -r src; do
    if [[ "$(detect_distro)" == "debian" && "$src" == "linux/.config/hypr/"* ]]; then
      continue
    fi

    local rel="${src#"$package"/}"
    local target="$HOME/$rel"
    local src_abs="$repo_root/$src"

    if [[ -L "$target" && "$(resolve_link "$target")" == "$src_abs" ]]; then
      continue
    fi

    if [[ -e "$target" || -L "$target" ]]; then
      local backup="$target.backup"
      if [[ -e "$backup" || -L "$backup" ]]; then
        backup="$target.backup.$(date +%Y%m%d%H%M%S)"
      fi
      echo "📦 Backing up $target -> $backup"
      mkdir -p "$(dirname "$backup")"
      mv "$target" "$backup"
    fi
  done < <(find "$package" -type f)
}

enable_omarchy_notifications() {
  local -x OMARCHY_PATH="$omarchy_path"
  local id="kellen.notifications" builtin="omarchy.notifications"
  local plugins attempt

  if omarchy-shell shell ping >/dev/null 2>&1; then
    omarchy-shell shell rescanPlugins >/dev/null
    for ((attempt = 0; attempt < 40; attempt++)); do
      plugins=$(omarchy plugin list --json)
      if jq -e --arg id "$id" 'any(.[]; .id == $id)' <<<"$plugins" >/dev/null; then
        if ! jq -e --arg id "$id" --arg builtin "$builtin" '
          any(.[]; .id == $id and .enabled) and
          any(.[]; .id == $builtin and (.enabled | not))
        ' <<<"$plugins" >/dev/null; then
          omarchy plugin enable "$id"
        fi
        return
      fi
      sleep 0.05
    done
    echo "Omarchy did not discover $id after stowing it." >&2
    return 1
  fi

  # Without shell IPC, persist the same plugin selection for the next login.
  local config="$HOME/.config/omarchy/shell.json"
  local source current updated temporary
  if [[ -L "$config" ]]; then
    config=$(realpath -e -- "$config")
  fi
  source="$config"
  [[ -e "$source" ]] || source="$omarchy_path/config/omarchy/shell.json"
  if ! current=$(jq -ces 'select(length == 1) | .[0] | select(type == "object" and .version == 1)' "$source"); then
    echo "Could not load a version 1 Omarchy shell config from $source." >&2
    return 1
  fi
  updated=$(jq -c --arg id "$id" --arg builtin "$builtin" '
    .plugins //= [] |
    if any(.plugins[]; .id? == $id) then . else .plugins += [{id: $id}] end |
    .disabledPlugins = ((.disabledPlugins // []) - [$id]) |
    if .disabledPlugins | index($builtin) then .
    else
      .disabledPlugins += [$builtin] |
      .cloneSourceRestores = (((.cloneSourceRestores // []) - [$id]) + [$id])
    end
  ' <<<"$current")
  [[ "$current" != "$updated" ]] || return 0

  temporary=$(mktemp -- "$config.XXXXXXXX")
  if ! jq . <<<"$updated" >"$temporary" || ! mv -f -- "$temporary" "$config"; then
    rm -f -- "$temporary"
    return 1
  fi
  echo "Enabled $id for the next Omarchy session."
}

for package in "${packages[@]}"; do
  echo "🔗 Stowing $package dotfiles..."
  prune_orphans "$package"
  backup_conflicts "$package"
  if [[ "$(detect_distro)" == "debian" && "$package" == "linux" ]]; then
    stow --target="$HOME" --no-folding --restow --verbose --ignore='^\.config/hypr' "$package"
  else
    stow --target="$HOME" --no-folding --restow --verbose "$package"
  fi
  if [[ "$package" == "omarchy" ]]; then
    enable_omarchy_notifications
  fi
done
