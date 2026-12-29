# 🛠️ Dotfiles Setup

`setup.sh` is an orchestrator that runs each executable script in `runs/` (in
filename order) and then symlinks the dotfiles into your home directory with `stow`.

Every step is idempotent — rerunning the setup updates or skips anything that is
already installed instead of failing.

**Looking for a command or a keybinding?** See the [cheatsheet](cheatsheet.md). This file
explains why things are set up the way they are.

## What gets installed

On macOS, `Brewfile` is the source of truth for CLI tools and GUI apps (AeroSpace, Ghostty,
Spotify, Proton Mail). No fonts: Ghostty renders in the Nerd Font-patched
JetBrains Mono it bundles, which is the only place a font matters here. After installing
new things, refresh it
with the `brewdump` alias (or run `scripts/update-brewfile.sh`), then review the diff and
commit.

**Not in the Brewfile on purpose:** Chrome, Firefox, Slack, Cursor and Docker Desktop are deployed
by Jamf and owned by `root` in `/Applications`. Homebrew had _adopted_ them (see
`HOMEBREW_CASK_OPTS=--adopt` in `runs/05-brew-bundle.sh`) but could never upgrade them —
`brew upgrade --cask` fails on a root-owned bundle and leaves a multi-GB staging copy
behind. Worse, brew compares against its own install receipt, so once Keystone or Jamf
updates an app in the background `brew bundle check` reports drift forever. They're left to
IT. Raycast is also left out: `brewup` kept breaking it, so it's installed and updated
manually from raycast.com. Stats is out for a similar reason: it updates itself, which left
Homebrew's install record empty. Don't re-add any of them: this note is here rather than in the
`Brewfile` because `brewdump` rewrites that file from scratch.

On Arch/Omarchy, `packages/arch-packages.txt` plays the same role for your _added_
packages — see [Arch/Omarchy packages](#archomarchy-packages). Debian uses `apt` where
the package is current and installs newer release binaries under `~/.local` when stable's
package is missing or too old.

- `zsh` + [Oh My Zsh](https://ohmyz.sh/) and plugins (autosuggestions, syntax-highlighting, zsh-bat, you-should-use, fzf-tab)
- [Oh My Posh](https://ohmyposh.dev/) prompt — the [Zen](https://github.com/dreamsofautonomy/zen-omp) theme in `shared/.config/oh-my-posh/config.omp.toml`;
  AUR-only on Arch, so `yay` in `runs/05-arch-packages.sh` is what installs it there
- `zoxide` (smarter `cd`), `fzf` (with `Ctrl-R`/`Ctrl-T`/`Alt-C` keybindings), `direnv`
- [carapace](https://carapace.sh/) argument completion — see [Completions](#completions)
- Modern CLI tools: `bat`, `eza`, `fd`, `ripgrep`, `jq`, `git-delta`, `lazygit`, `tealdeer` (`tldr`), `btop`
- [nvm](https://github.com/nvm-sh/nvm) + Node LTS — see [Node & Yarn versions](#node--yarn-versions)
- Docker tooling: CLI, `buildx`, `compose`
- `lazydocker`
- [Ghostty](https://ghostty.org/) terminal (set as default on desktop Linux; skipped on Debian)
- `tmux` — config and session picker are [below](#tmux)
- `bun`
- `go`
- [Posting](https://posting.sh/) (`posting`) — terminal API client; a formula on macOS, AUR-only
  on Arch, so `yay` in `runs/05-arch-packages.sh` is what installs it there
- [Cursor CLI](https://cursor.com/docs/cli) (`cursor-agent`) — macOS only. Cursor's own
  installer puts it in `~/.local/bin` and it updates itself. Not the `cursor-cli` cask:
  `brewup` and the self-updater both manage the same install, and the cask copy ended up
  missing its bundled `node`
- [Neovim](https://neovim.io/) — config layout is [below](#neovim)

On Linux these modern CLI tools are installed by `runs/00-install-packages.sh` for parity, so
the shared `zsh`/`git` config never points at a missing binary. Debian also gets `tmux`,
`direnv`, `gh`, Carapace, and Oh My Posh there instead of relying on an Omarchy base install.

## Updating

Re-running `./setup.sh brew-bundle` does **not** upgrade anything — it runs with
`--no-upgrade` and only installs what's missing. Use the `brewup` alias to actually update
everything Homebrew installed.

`brew upgrade` skips casks that update themselves (Cursor, Docker, Chrome, …). Add
`--greedy` to force those too, though it's rarely needed.

`shared/.zshrc` also nudges you once a week (at most) on shell start if you haven't run
`brewup` recently — it's a time-based reminder, so it never hits the network or slows
startup. Running `brewup` resets the timer.

The `Brewfile` also stays in sync automatically: `shared/.zshrc` wraps `brew` so that after
a successful `install`, `uninstall`, `tap`, or `untap` it re-runs `brewdump`. The refreshed
`Brewfile` is left **uncommitted** so you can review the diff and commit it yourself.

## Arch/Omarchy packages

The Linux equivalent of the `Brewfile` is `packages/arch-packages.txt`. It tracks only the
packages **you added on top of Omarchy's defaults**, not Omarchy's full base set.

`pacdump` computes that by taking your explicitly-installed packages (`pacman -Qqe`) and
subtracting Omarchy's canonical manifests (`omarchy-base.packages` and
`omarchy-other.packages`, found under `$OMARCHY_PATH/install`, normally
`/usr/share/omarchy/install`).

On a new Omarchy machine, install Omarchy first (which restores the base set), then
`setup.sh` runs `runs/05-arch-packages.sh`, which installs everything in the list with
`yay -S --needed` (works for both official-repo and AUR packages). Re-running is safe —
`--needed` skips anything already present.

Notes:

- Version pinning isn't used; you get whatever the current mirrors/AUR serve.
- Run this on a real Omarchy box — the manifests only exist there. Off Omarchy (e.g. plain
  Arch) `pacdump` falls back to listing all explicit packages, since there's no baseline.
- The `omarchy*` meta packages are subtracted too. Omarchy marks them explicit but doesn't
  list them in the manifests, so they'd otherwise look like something you added — and
  reinstalling the OS from a dotfiles restore is not the goal.

## Usage

Clone the repo, `cd` into it, and run `./setup.sh`. Debian is detected from
`/etc/os-release`; `./setup.sh --debian` is available as an explicit override. When it
finishes, refresh `~/.zshrc`.

A filter argument runs only the steps whose path matches it, and
`--macos`/`--linux`/`--debian` override detection — see the
[cheatsheet](cheatsheet.md#dotfiles-maintenance). Each step picks the right package manager
automatically (`brew`, `apt`, `dnf`, or `pacman`).

## Manual steps after setup

`setup.sh` handles system defaults, the login shell, tools, and symlinks. A few things
still need a human:

### Both OSes

- Reload your shell (`refresh`) or log out/in — some changes (login shell, macOS key
  repeat) only apply after that.
- Generate an SSH key (`ssh-keygen -t ed25519 -C "you@example.com"`) — **required**, since
  commit signing is on and commits fail without it. Add it to GitHub/GHE as an
  **authentication** key, and again as a **signing** key for the Verified badge. Then re-run
  `./setup.sh ssh-allowed-signers` so local verification picks it up.
- Sign in to apps and browsers.

### macOS

- Grant **AeroSpace** Accessibility permission (System Settings → Privacy & Security →
  Accessibility), or it can't move windows.
- Set Ghostty as the default terminal (Ghostty → Settings) — there's no clean CLI for it.
- For work tooling: run `hs-dotfiles-init` to auth the private Homebrew tap, then
  `./setup.sh brew-bundle` to finish installing those formulae.
- If setup warned that `~/Library/LaunchAgents` isn't writable, get admin from Self Service,
  run `sudo chown "$USER":staff ~/Library/LaunchAgents`, then `./setup.sh prwatch`.
- Sign `gh` in to GHE (`gh auth login --hostname hootsuite.ghe.com`) — [PR Watch](#pr-watch)
  polls and merges through it.
- Run `terminal-notifier -message test` once, then turn on its notifications in System Settings →
  Notifications. macOS switches them off without asking, and [PR Watch](#pr-watch) notifies
  through it.

### Linux (Omarchy)

- Log out/in for the `zsh` login-shell change to take effect.
- Relaunch Hyprland (Super+Esc → Relaunch) to apply the stowed config.
- Edit `linux/.config/hypr/monitors.lua` if the machine's hardware differs. NVIDIA no longer
  needs anything here: Omarchy 4.0 detects the GPU and sets the env vars in
  `default/hypr/nvidia.lua`.

### Debian

- Log out/in for the `zsh` login-shell change and Docker group membership to take effect.
- Hyprland and Ghostty are skipped; only the shared terminal config and Linux Git identity
  are stowed.
- Setup installs Rex from Superlogical's stable APT repository and starts your personal
  Rex server at boot with built-in Tailscale. To run just this step, use
  `./setup.sh --debian install-rex` as your regular user.
- For first-time enrollment, run `rex server tailscale login` and open the sign-in link.
  Enable MagicDNS and HTTPS certificates on your tailnet, then use the HTTPS address
  shown by `rex server status` to connect from your phone.

## Window management

[AeroSpace](https://github.com/nikitabobko/AeroSpace) (macOS) and Hyprland (Omarchy) share
navigation habits. `macos/.aerospace.toml` assigns:

| WS  | Apps                   |
| --- | ---------------------- |
| 1   | Terminal (Rex)         |
| 2   | Chat (Slack, Messages) |
| 3   | Mail (Proton Mail)     |
| 4   | Music (Spotify)        |

Nothing claims 5. Browsers are unassigned on purpose, and so is the editor — Neovim runs
inside tmux on workspace 1. Linux mirrors only the workspace 1 rule (`o.window` at the
bottom of `linux/.config/hypr/hyprland.lua`); everything else opens wherever you launch it,
per Omarchy's stock defaults — see [Hyprland config](#hyprland-config).

Within a workspace, AeroSpace uses `alt`+`h`/`j`/`k`/`l` to focus and
`alt`+`shift`+`h`/`j`/`k`/`l` to move windows — the mirror of Hyprland's arrow-key navigation
(`alt` on macOS ≈ `super` on Linux). Workspace switching uses `cmd`+number on macOS and
`super`+number on Linux.

Ghostty's own splits sit one level down on `ctrl`+`shift`: `d` to split, `w` to close, `e` to
equalize, and `h`/`j`/`k`/`l` to move between them. They avoid `cmd`/`super` and bare `ctrl`
on purpose. Ghostty reads `cmd` as `super`, and on Omarchy Hyprland grabs `super` combos
compositor-side before the focused app sees them (`super`+`w` closes the window,
`super`+`v` pastes from history), so anything on `super` works on the Mac and silently dies
on Omarchy.
Bare `ctrl`+`a`/`d`/`e`/`l`/`x` are readline keys (start of line, EOF, end of line, clear,
emacs prefix) and Ghostty swallows any key it has bound before the shell sees it.
`ctrl`+`shift` is untouched by both, and is Ghostty's own default modifier on Linux.

### Terminal on workspace 1

A terminal is started at login on both machines — `after-startup-command` in
`.aerospace.toml`, `o.launch_on_start` in `hypr/autostart.lua` — and the window rules above
put it on workspace 1. tmux is not started for you: attach with `ctrl`+`f`
(the [session picker](#session-picker)) or plain `tmux`.

`cmd`+`Return` gets you back to it on macOS, mirroring Omarchy's stock `super`+`Return`,
which needs no override. The two behave slightly differently: `super`+`Return` opens another
Ghostty window, while `cmd`+`Return` runs `open -a Rex.app`, which activates the running
one — and AeroSpace follows the focus to workspace 1. On macOS, Rex has replaced Ghostty as
the workspace 1 terminal; Ghostty still tiles if you open it, but isn't pinned anywhere.

macOS has no equivalent of `ghostty -e <command>`, which is why the terminal starts bare
there. `open -na Ghostty.app --args -e …` is the documented substitute, but `-n` forks a
second Ghostty instance and reliably leaves a stray shell window behind it.

### Ghostty font size

`shared/.config/ghostty/config` ends with `config-file = ?config-local`, and
`macos/.config/ghostty/config-local` raises `font-size` from 12 to 14 so the Mac's retina
panel matches the apparent size of the Omarchy laptop. Includes are loaded after the file
that references them, so the override wins wherever it sits, and the leading `?` keeps
Ghostty quiet on Linux where that file is never stowed.

### Night Owl in Slack

Slack has no config file — themes live in your account — so the palette is recorded here instead:

```
#011627,#82AAFF,#7FDBCA,#EF5350
```

Four slots, in the order the current dialog lists them: System Navigation, Selected Items,
Presence Indication, Notifications. Every value is already somewhere else in this repo — the
Ghostty `background`, the `#82AAFF` the active tmux tab and pane border use, the `#7FDBCA` of the
session badge, and the `#EF5350` of the bell style — so a selected channel reads like a selected
window. Slack derives the sidebar text and hover shades itself.

Paste it into Preferences → Appearance → Custom theme, or into any message and click the "Apply
Slack theme" button that appears. Set the base appearance to Dark first: a custom theme only
colours the sidebar, so over the light base you get a white message pane beside a navy rail.
Mobile ignores custom palettes and follows the system setting.

Older Slack builds ask for eight colours instead of four, taking the hover and text shades
explicitly. The equivalent string for those, and for the Import theme path, is
`#011627,#1D3B53,#82AAFF,#011627,#1D3B53,#D6DEEB,#7FDBCA,#EF5350`.

## Completions

[carapace](https://carapace.sh/) supplies argument completion — flags, subcommands, and their
values — for a few thousand CLIs (`carapace --list`), and is set up in the completion block of
`shared/.zshrc`.
It is `brew "carapace"` on macOS and `carapace-bin` on Arch, where it lives only in the AUR: the
`pacman`-only fallback in `runs/05-arch-packages.sh` silently skips it, so that machine needs
`yay`.

Two things about that block are easy to undo by accident.

The `zstyle ':completion:*' format` line looks decorative and is not. fzf-tab reads group headers
out of that format string, and with no format set it renders carapace's results as one
undifferentiated list. It also applies to every completion in the shell, not just carapace's,
which is why it sits with the other `':completion:*'` styles rather than next to the
`source <(carapace _carapace)`.

Carapace `compdef`s itself over zsh's native completer for every command it knows, `git` and
`docker` included — the latter over the `~/.docker/completions` entry that `fpath` picks up at the
top of the file. That is deliberate, but if one of its completers is ever worse than the built-in,
`CARAPACE_EXCLUDES=git,docker` hands those names back without disturbing the rest.

`CARAPACE_BRIDGES` covers what carapace has no spec for by delegating to whichever of zsh, fish,
bash or inshellisense already has a completer, so adding a tool never drops you back to bare
filename completion. Carapace caches which commands it can serve so startup stays free of the
lookup; run `carapace --clear-cache` if a newly installed tool does not complete.

## tmux

`shared/.config/tmux/tmux.conf` is used on both machines. It starts from the `tmux.conf`
Omarchy ships — which is well tuned, and worth diffing against
`$OMARCHY_PATH/config/tmux/tmux.conf` after an Omarchy update — and layers
[ThePrimeagen's](https://github.com/ThePrimeagen/.dotfiles) prefix and pane keys on top.

Deliberately **not** taken from his config: `xclip` for yanking (X11-only, so it is dead on
both Wayland and macOS — Omarchy's `set-clipboard on` uses OSC 52 and works on both),
`screen-256color` (loses true colour and undercurl in Neovim), and his bindings into his own
repos.

### Session picker

[tmux-sessionx](https://github.com/omerxx/tmux-sessionx) is the one "go somewhere" key, on
`prefix` + `s` and on `C-f` from the shell. It lists running sessions with their git branches,
most recent first, then the `~/code` projects that are not open yet. `?` opens a preview of
whatever is highlighted — either the session's live screen or the directory's contents — which
starts hidden so the common case is a plain list. Renaming, killing and window-level jumps all
happen inside the picker rather than as separate bindings — see the
[cheatsheet](cheatsheet.md#inside-the-picker).

This replaced a hand-written picker that did the switching half of the same job. The plugin wins
on the half that was never going to get written: zoxide as a fallback for anything outside
`~/code`, kill and rename in place, and a window list. Two portability bugs in a hundred lines of
status-bar bash, both found the hard way, were the other half of the argument.

`runs/93-tmux-plugins.sh` clones it and `tmux.conf` sources `sessionx.tmux` directly. No TPM: one
plugin does not earn a plugin manager, and `clone_or_update` is already how every other
third-party checkout here works. It runs after stowing because `stow --no-folding` leaves
`~/.config/tmux` a real directory of symlinks, which is what lets `plugins/` sit inside it
untouched.

Three things about the configuration are not obvious from the plugin's README:

- `sessionx.tmux` reads every `@sessionx-*` option once, at load, and stores the finished `fzf`
  argument list back on the tmux server. Changing an option means `prefix` + `q` to reload the
  config, not just reopening the picker.
- `@sessionx-custom-paths` is word-split straight into `find`, where a tilde stays literal, and
  `$HOME` differs between the two machines. It is set from a `run-shell` so a shell expands it.
  `run-shell` without `-b` blocks tmux's command queue, which is what puts it before the load.
- `@sessionx-fzf-builtin-tmux` uses `fzf --tmux`, added in fzf 0.53. Older versions fall back to
  the `fzf-tmux` script, which is packaged separately from fzf and is on neither machine, so the
  picker would open on nothing. The install script warns rather than letting that happen quietly.

`~/.dotfiles` is deliberately not in the custom paths: including it would mean listing its
subdirectories too, since that setting is global. `cd` is zoxide, so typing `dot` finds it.

`shared/.local/bin/tmux-sessionx` is the `C-f` wrapper, and exists for the case sessionx refuses
to handle. Inside tmux it hands straight over to the plugin. Outside there is no client to switch
and nothing to list, so it attaches to the last session instead — the same key then opens the real
picker.

### Status bar

`shared/.local/bin/tmux-status` prints everything right of the window list — CPU, load, memory,
free disk, network rate and battery pinned to the edge, with the clock centred — in a single fork
per `status-interval`, currently two seconds, which is also the window the network rate is
averaged over. It reads `/proc` on Linux and `sysctl`, `vm_stat`, `netstat` and `pmset` on
macOS, so no plugin manager is involved. Segments drop out as the client narrows; see the
[cheatsheet](cheatsheet.md#status-bar) for the order and the colour thresholds.

CPU and network are cumulative counters, so a percentage or a rate only exists relative to the
previous sample. That sample lives in `$TMPDIR/tmux-status.$UID.<width>`, keyed by width because
tmux runs one job per distinct command string — two clients of different sizes would otherwise
overwrite each other's baseline, and a run inside the same second has nothing to divide by.
Battery, disk and the choice of network interface cost the most forks and move the slowest, so
they refresh every 30 seconds and are replayed from the state file in between.

Two platform notes. macOS has no `/proc/stat`, so utilisation there is the delta of every
process's cumulative CPU time over the wall-clock delta across all cores, which reads slightly low
when short-lived processes churn. And the default route on the Mac is usually a VPN tunnel whose
bytes are counted again on the interface underneath, so the script picks the busiest physical link
rather than following the route.

Two portability traps cost a debugging session each, both invisible on macOS. Arch's `awk` is
gawk, which refuses `-v load=` because `load` is one of its builtins, where BSD awk is happy to
take it. And `read` reports failure when its input ends without a newline — so an `awk` ending in
`printf` rather than `print` returns non-zero, which under `set -e` kills the script after the
variables were already assigned correctly. Both are commented at the point they bite. Verify
changes to the Linux branch in a container rather than by eye:
`docker run --rm -v "$PWD/shared/.local/bin:/b:ro" fedora bash -c 'cp /b/tmux-status /tmp/s; chmod +x /tmp/s; /tmp/s 200 test'`.

The clock is centred with `#[align=absolute-centre]`, which pins it to the middle of the line
whatever surrounds it. Plain `#[align=centre]` shares out the gap left over after the metrics
instead, which on the ultrawide put the clock at 39% across rather than 50%; the script falls back
to it only when the metrics are wide enough relative to the client that true centre would be
overwritten. Every metric is padded to its widest form for the same reason — an unpadded value
gaining a digit shifts the block, and the clock with it.

The script also owns the clock badge rather than leaving it to `tmux.conf`. The Nerd Font half
circles that cap it, U+E0B6 and U+E0B4, are Private Use Area codepoints that some editors and
agents strip on write; `printf` puts them out of reach of that.

### Keys that moved

Two of Omarchy's prefix keys had to move to make room for Prime's `h`/`j`/`k`/`l` pane
navigation: `prefix` + `h` was a split and `prefix` + `k` was kill-window, so kill-window is
now `prefix` + `X` and the splits moved to `|` and `-`. Everything else Omarchy bound is
untouched, including the no-prefix `M-Enter` splits, `C-M-arrows`, and `M-1`…`M-9`.

Several keys leave the shell as a result. The `C-a` prefix takes readline's start-of-line and
`C-f` becomes the session picker instead of `forward-char`. `C-h`, `C-j`, `C-k` and `C-l` go to pane
navigation, taking backward-delete, accept-line, kill-line and clear-screen with them. Every one
of those is still reachable as `prefix` + the same key, which sends the literal through. `C-b` is
unbound entirely.

### Neovim navigation

`C-h`/`j`/`k`/`l` moves between Neovim splits and tmux panes without caring which is which.
The tmux half is four `if -F` bindings; the Neovim half is `mrjones2014/smart-splits.nvim` in
`shared/.config/nvim/lua/plugins/tmux.lua`.

It was picked over the better-known `vim-tmux-navigator` for how the two halves agree on what is
running. smart-splits sets a `@pane-is-vim` option on its own tmux pane, so tmux answers the
question by reading a format. The traditional approach runs `ps` against the pane's tty on every
single press of those four keys and pattern-matches the process name.

## Hyprland config

Omarchy 4.0 moved Hyprland config from `.conf` to Lua. The Stow links point to
`linux/.config/hypr/`, and the main config loads Omarchy's defaults before applying
the local overrides.

- `monitors.lua` pins the Samsung ultrawide on `DP-1` to 5120×1440 at 120 Hz and uses
  preferred mode and automatic scaling for other displays.
- `hyprland.lua` places Ghostty on workspace 1, and `autostart.lua` launches it at login.
- `bindings.lua` unbinds `Super+G`, Omarchy's window-grouping shortcut.

`omarchy refresh hyprland` copies stock templates through the Stow symlinks and backs up
the old files. Review `git diff -- linux/.config/hypr` and restore the overrides above
if you run it. Omarchy's monitor-scaling shortcut, `Super+/`, updates the tracked
`monitors.lua` through its symlink, so scale changes show up in Git.

## Omarchy shell

On Omarchy, `./setup.sh` and `./setup.sh stow-home` link and enable the top-center
notification plugin, keep automatic idle locking off, and restore the clock format,
world-clock cities, and Activity Monitor in its expanded view. Setup installs Activity Monitor
from its upstream repository if needed. Setup backs up an existing `shell.json` before
writing changes.

The `omarchy/` Stow package contains the notification service from Omarchy 4.5.0-3.
After an Omarchy update, run `./scripts/refresh-omarchy-notifications.sh` to stage the
installed service, apply the top-center patch, and validate it before updating the
tracked copy. If the patch fails, update `scripts/omarchy-notifications.patch` for the
new release. After a successful refresh, review the diff, run `./setup.sh stow-home`,
and restart with `omarchy restart shell`.

Rerun `./setup.sh stow-home` after a shell config reset to restore these preferences.

## Neovim

The config lives in `shared/`, so the two machines are identical and nothing depends on
Omarchy — which matters because Omarchy ships its own `neovim` and `omarchy-nvim` (a
pre-warmed LazyVim), and either can change upstream without warning.

Built on the [LazyVim](https://lazyvim.org) starter. The repo tracks only the user layer —
`init.lua`, `lua/config/`, `lua/plugins/` — because LazyVim itself is a _plugin_ that
`lazy.nvim` fetches into `~/.local/share/nvim`. Two generated files are tracked alongside it:
`lazy-lock.json` pins every plugin to an exact commit, and `lazyvim.json` records which
[Extras](https://www.lazyvim.org/extras) are enabled, which is the only reason a fresh machine
gets the Go, TypeScript, Markdown and other language layers.

`:Lazy update` and `:LazyExtras` write those files through the `stow` symlink straight into
this repo and leave them **uncommitted**, the same review-then-commit loop `brewdump` uses for
the `Brewfile`. `runs/92-nvim-bootstrap.sh` replays them so a fresh machine lands on the
identical set without a manual first launch. It runs after `90-stow-home.sh` because it needs
the config symlinked first.

**On a new machine** the bootstrap runs in two phases, because `Lazy! restore` only covers
plugins. Language servers, linters and formatters come from Mason, and treesitter parsers are
compiled locally; neither is in the lockfile. `scripts/nvim-install-tools.lua` reads the tool
list out of the resolved LazyVim config and installs both, blocking until they finish. Without
it the first launch is a half-built editor that fills itself in per filetype as you open files.
Budget a few minutes for roughly 27 Mason packages and 36 parsers. Compiling parsers shells
out to the `tree-sitter` CLI, so that is a real system dependency — `tree-sitter-cli` in the
`Brewfile` and in `runs/00-install-packages.sh` — and the script refuses to start without it
rather than failing halfway. `Could not rename temp: ENOTEMPTY` errors in the first phase are
expected: `Lazy!` starts parser builds and `+qa` kills them partway through, so the second
phase retries whatever is missing and fails only if a parser is still absent afterwards.

Mason is the one place the two machines can drift. It has no lockfile, so plugins are pinned to
a commit while tool versions are whatever the registry served on the day.

Beyond the language layers, the enabled extras are `dap.core`, `test.core`, `ai.sidekick`,
`util.octo`, `coding.mini-surround`, `ui.treesitter-context` and `editor.inc-rename`. Two need
local overrides, which is all `lua/plugins/` holds besides the theme. `ai.lua` disables
Sidekick's Next Edit Suggestions, because those need a Copilot subscription and enabling them
also starts a `copilot` LSP client; the half that is used is the CLI terminal, which drives the
`cursor-agent` binary in `~/.local/bin`. `test.lua` adds the jest, vitest and
Playwright adapters, because `test.core` ships neotest with no JavaScript adapter at all.
Debugging needs no override — `lang.typescript` already registers the node and chrome adapters
and reads `.vscode/launch.json`, so existing launch configs work untouched.

Keybindings are all LazyVim defaults and live in the
[cheatsheet](cheatsheet.md#neovim), along with the health commands worth knowing when
something breaks. Note that `:LspInfo` no longer exists — it's `:checkhealth vim.lsp` now.

### Learning the motions

`:Tutor` is the thirty-minute interactive tutorial built into Neovim, and it is the right
starting point. The LazyVim starter disables it by listing `tutor` in
`performance.rtp.disabled_plugins`; that line has been removed here, so the command works.

The leverage isn't in memorising bindings, it's in the grammar: an **operator** (`c` change,
`d` delete, `y` yank, `v` select) takes a **selector** (`i` inner, `a` around) and a **text
object**. Fifteen or so keys therefore cover several hundred edits. `mini.ai` and
`nvim-treesitter-textobjects` add the syntax-aware objects, which is where most of the value is
for TypeScript — they're listed in the [cheatsheet](cheatsheet.md#text-objects).

`hardtime.nvim` handles the habit side. It is set to `restriction_mode = "hint"`, so pressing
`j` five times in a row prints the motion that would have been shorter rather than swallowing
the keypress; arrow keys and the mouse are deliberately left working, unlike its defaults.
`<leader>uH` toggles it and `:Hardtime report` shows what you've been leaning on.

`:h motion.txt` and `:h text-objects` are the real references once the shape makes sense.

The colourscheme is Night Owl, matching Ghostty and the VS Code extension. Note that
`night-owl.nvim` never sets `g:colors_name`, so that variable reads `nil` even when the
theme is applied — check a highlight group instead.

**On Omarchy**, `omarchy-nvim` owns `~/.config/nvim` and pre-warms `~/.local/share/nvim`
with plugins that won't match our lockfile. Stow backs up each config file it replaces, and
the bootstrap script moves the data directory aside once (guarded by a marker file) so
`lazy.nvim` rebuilds cleanly. Leave the `omarchy-nvim` package installed — it's in Omarchy's
base set. If an `omarchy-update` migration ever re-runs `omarchy-nvim-setup`, it prompts
before overwriting, and `./setup.sh stow-home` puts things back.

## Cloning repos

Setup creates `~/code`, and `shared/.zshrc` wraps `git` so a bare `git clone <url>` lands
there rather than in the current directory. Any invocation with an explicit target (or extra
flags) is passed straight through to `git`.

## Git identity & commit signing

Everything except the email address lives in `shared/.gitconfig-common`, which both OS
configs pull in with a git `[include]`. That makes `macos/.gitconfig` and `linux/.gitconfig`
four lines each — the include plus one email — so a setting can't drift between the two:

```ini
[include]
 path = ~/.gitconfig-common
[user]
 email = you@work-example.com   # macOS (work machine)
```

The Mac only ever holds work repos, so it uses the work identity everywhere with no
per-repo split; Omarchy uses the personal address. The two are never stowed together.

Both sign every commit with `~/.ssh/id_ed25519` (SSH signing, not GPG), so **each machine
needs that key or commits will fail outright** — `git commit` aborts with `failed to write
commit object` rather than falling back to unsigned. `runs/91-ssh-allowed-signers.sh` writes
`~/.ssh/allowed_signers` so `git log --show-signature` verifies locally, and warns loudly at
setup time if the key is missing. For a green "Verified" badge, upload the **same public key
again** as a _signing_ key — a separate entry from the authentication key — in GHE and/or
github.com under Settings → SSH and GPG keys.

## Node & Yarn versions

`nvm` handles Node per repo via `.nvmrc`, found by searching up from the current directory, so a
subdirectory of a repo gets the repo's version. `.node-version` files are not read. A `chpwd`
hook in `shared/.zshrc` switches on every `cd`, installs a missing version without asking, and
drops back to the default outside any repo. The hook skips nvm entirely when the requested
version hasn't changed, so moving around inside a repo stays fast; loading nvm adds about 160ms
to each shell start.

It replaced fnm because some workflows need nvm itself, not just `.nvmrc` support. It is
installed with nvm's official script into `~/.nvm` on every OS, at the release pinned in
`runs/40-install-node.sh`; Homebrew's `nvm` formula is unsupported upstream. The default is
pinned to a concrete version, not an alias: an `lts/*` default silently resolves to nothing once
a new LTS ships that isn't installed, and every shell falls through to Homebrew's `node`.

Yarn/pnpm are handled by [Corepack](https://github.com/nodejs/corepack). Node 25 stopped
bundling it, so it is installed once rather than per Node version: `npm "corepack"` in the
`Brewfile` on macOS, and `npm install -g corepack` plus `corepack enable --install-directory
~/.local/bin` on Linux. Either way the `yarn`/`pnpm` shims run under whichever Node is active.
In any repo that declares a `"packageManager"` field in `package.json`, `yarn` automatically
uses that exact version — no manual `yarn set version` needed.

## PR Watch

`prwatch` (`macos/.local/bin/prwatch`) watches pull requests for you. It shows them in a Rex tab,
sends a macOS notification when one is approved, merged, closed or starts failing CI, and can
merge a PR as soon as it is approved and mergeable. The tab is interactive: select a PR to open,
merge, update or unwatch it. The [cheatsheet](cheatsheet.md#pr-watch) has the commands and keys.

The checking is done by a launchd job, `local.prwatch`, which `runs/94-prwatch.sh` installs
with `prwatch install`. It runs `prwatch poll` at login and every two minutes after, so merging
keeps working with Rex and Cursor closed. A job inside Rex would stop whenever Rex quit, and a
loop in an agent's shell dies with the chat. The plist points at `~/.local/bin/prwatch` and lets
its `python3` shebang resolve on the job's `PATH`. Pinning the interpreter that ran `install`
breaks the job when Homebrew removes that Python version.

On this Jamf-managed Mac, `~/Library/LaunchAgents` came owned by `root`, so nothing could be
installed there. The setup step checks for that and prints the fix rather than failing the
whole run: get admin from Self Service, run
`sudo chown "$USER":staff ~/Library/LaunchAgents`, then `./setup.sh prwatch`. Bootstrapping
the plist from somewhere else would work around the device policy rather than with it.

Each poll reads every watched PR's author, review decision, CI rollup, merge state and draft
flag through `gh`, eight PRs at a time. A PR with automerge on is acted on once it is open,
approved and not a draft. Approved means GitHub's review decision, so a repo that doesn't require
reviews never automerges. A merge state of `CLEAN`, or `HAS_HOOKS` (mergeable, with pre-receive
hooks on the server), gets the PR merged: squash if the repo allows it, then a merge commit, then
rebase. `BEHIND` gets `gh pr update-branch`, and the merge follows on a later poll once checks
pass. Renovate PRs (author containing `renovate`) are left for Renovate to rebase instead, because
Renovate stops updating a branch once someone else has committed to it. Merges and updates are
made as you, through your `gh` login, and never use `--admin`, so branch rules still apply. Each
"approved but blocked", failed-merge or failed-update notice is sent only once, and is sent again
after new commits are pushed. Merged and closed PRs drop off 24 hours later.

Notifications go through `terminal-notifier` rather than `osascript`, so clicking one opens its
PR; clicking an AppleScript notification only opens Script Editor. macOS switches notifications
off for `terminal-notifier` without asking, so they need turning on once in System Settings →
Notifications. Until then every notification fails, and the PR that triggered it shows the
`terminal-notifier` error in place of its title.

The view groups PRs by the Rex session they were added from, using that session's _current_
name, so renaming a session renames its group. `prwatch add` reads the session from `REX_BLOCK`,
which is what makes it work for agents too: an agent running in a Rex pane files the PR under
its own session. `macos/.cursor/rules/prwatch.mdc` tells agents the tool exists, and that a
request for automerge counts as permission to merge. Within a group, PRs showing anything red
come first and merged or closed ones last. The header counts ready, failing, behind, conflicting
and merged PRs, and the view renames its tab with `rex window rename` to show the ready and
failing counts, putting `prwatch` back when it exits.

The view reads keys in cbreak mode, so each key acts without Enter and nothing typed lands on
the table. `m` has to be pressed twice because a merge can't be undone; `x` doesn't, since a PR
can be added back. The view restarts itself in place when the script file changes, so edits show
up without reopening the tab. Both the view and the poller run whatever is on disk, so a script
change saved in several separate writes can break a poll or a reload in between.

`shared/.config/rex/init.lua` opens the tab when Rex starts. It waits for the Rex server to
answer before running `prwatch rex-tab`, which does nothing if the view is already running and
replaces the tab if its view has died. `rex-tab` finds the old tab by its name, `prwatch` or
`prwatch · …`, since the view renames it. Rex's resume protocol isn't used for this, because a
restored tab would only ever be a stale copy of what `rex-tab` would start anyway.

State lives in `~/.local/state/prwatch/`: `watched.json` holds what you asked for and
`status.json` holds the last poll. Commands that write them take `lock`. A poll fetches without
it and takes it only to save, re-reading `watched.json` first, so nothing added, removed or
cleared mid-poll is lost and the tab's keys never wait out a poll. A PR added mid-poll is checked
before that poll exits, and `poll.lock` stops two polls from running at once. Look in
`~/Library/Logs/prwatch.log` when something doesn't update; launchd's own view of the job is
`launchctl print gui/$(id -u)/local.prwatch`.

## How it works

### Orchestrator

`setup.sh` resolves the OS, exports `DOTFILES_OS`, then executes every
executable file in `runs/` in order:

| Script                      | Purpose                                               |
| --------------------------- | ----------------------------------------------------- |
| `00-install-homebrew.sh`    | Bootstrap Homebrew (macOS only)                       |
| `00-install-packages.sh`    | Shared CLI tools and Debian release binaries           |
| `05-brew-bundle.sh`         | Install everything in `Brewfile` (macOS only)         |
| `05-arch-packages.sh`       | Install `packages/arch-packages.txt` (Arch only)      |
| `06-create-code-dir.sh`     | Ensure `~/code` exists                                |
| `10-install-oh-my-zsh.sh`   | Oh My Zsh (installs or updates)                       |
| `20-install-zsh-plugins.sh` | Zsh plugins                                           |
| `40-install-node.sh`        | `nvm`, Node LTS and Corepack                          |
| `50-install-docker.sh`      | Docker CLI, `buildx`, `compose`                       |
| `55-install-ghostty.sh`     | Ghostty terminal (skipped on Debian)                   |
| `60-install-bun.sh`         | `bun`                                                 |
| `61-dev-tools.sh`           | [Debian development tools](#debian-development-tools) |
| `70-install-go.sh`          | `go`                                                  |
| `80-install-lazydocker.sh`  | `lazydocker`                                          |
| `85-macos-defaults.sh`      | Apply macOS system defaults (macOS only)              |
| `88-set-default-shell.sh`   | Set `zsh` as the login shell (idempotent)             |
| `90-stow-home.sh`           | Symlink dotfiles with `stow`                          |
| `91-ssh-allowed-signers.sh` | Write `~/.ssh/allowed_signers` for SSH commit signing |
| `92-nvim-bootstrap.sh`      | Neovim plugins, Mason tools, treesitter parsers       |
| `93-tmux-plugins.sh`        | Clone tmux-sessionx, check fzf is new enough          |
| `94-prwatch.sh`             | Install the [PR Watch](#pr-watch) launchd job (macOS only) |
| `95-tmux-glyphs.sh`         | Restore the tab separator glyphs if they were stripped |

Shared helpers (package install, git clone/update, OS detection) live in
`scripts/lib.sh`. To add a step, drop an executable script in `runs/` named with the
position you want it to run.

### Symlinking dotfiles

Dotfiles are split into four `stow` packages:

| Package   | Contents                                                                                                           | Stowed on |
| --------- | ------------------------------------------------------------------------------------------------------------------ | --------- |
| `shared/` | `.zshrc`, `.gitconfig-common`, `.gitignore_global`, Ghostty, Rex, tmux, Neovim, Cursor hooks, `.local/bin`         | always    |
| `macos/`  | `.gitconfig` (work email), `.ssh/config`, `.aerospace.toml`, `.zshrc.local` (work aliases), Ghostty `config-local`, `prwatch` and its Cursor rule | macOS     |
| `linux/`  | `.gitconfig` (personal email), plus Hyprland on non-Debian Linux                                                 | Linux     |
| `omarchy/` | Top-center notification service                                                                                | Omarchy   |

`shared/.zshrc` sources `~/.zshrc.local` if present, so machine- or work-specific aliases
live in `macos/.zshrc.local` and are only stowed on macOS.

`.ssh/config` lives in `macos/` rather than `shared/` because it uses Apple's `UseKeychain`.

GUI editor settings are deliberately **not** tracked: Cursor is work-only on a single
machine. VS Code is gone entirely — the editor, its extension list and the `code` PATH entry
were all removed in favour of LazyVim, so `brewdump` passes `--no-vscode` to keep extensions
from creeping back into the `Brewfile`. Neovim is the exception — see [Neovim](#neovim).

The Stow step links `shared` and the packages for the detected OS. Before
linking, any existing real file that would be replaced is renamed to `<file>.backup`
(timestamped if a `.backup` already exists) so nothing is lost. Symlinks already
managed by this repo are left untouched, so reruns stay clean.

`PATH` entries for the installed tools (Bun, Go) live directly in `shared/.zshrc`.

## Debian development tools

Run `./setup.sh --debian` on a new Debian machine. On a machine with the base
setup already installed, run `./setup.sh --debian dev-tools` to repeat just
the development tools step. It installs CMake, GDB, pipx, uv, PostgreSQL and
Redis clients, SQLite, AWS CLI and Chromium with its Playwright system dependencies.
The package list
and Playwright version live in `scripts/debian-tools.sh`.

After signing back in for Docker group membership, run `dev-doctor` from any
directory. It checks local commands, Git identity, Docker and whether the newest cached
Chromium binary can print its version. Use `gh auth login` and configure your GitHub SSH key separately.
Run `dev-doctor --online` to include both GitHub checks. A failed check prints
`CHECK` and sets the exit status to 1.

Node defaults to LTS and Bun uses the existing installation or the latest
release. Select runtime versions and install dependencies in each checkout
according to its lockfile and version files. The machine setup leaves application
settings, migrations and builds to the project.

### Optional local PostgreSQL

From the dotfiles directory, create a private password file once and start
PostgreSQL 17 on loopback. Keep the file with the database volume.

```bash
db_env="$HOME/.config/dev-postgres.env"
mkdir -p "$HOME/.config"
if [ ! -e "$db_env" ]; then
  (umask 077 && printf 'DEV_DB_PASSWORD=%s\n' "$(openssl rand -hex 24)" > "$db_env")
fi
docker compose --env-file "$db_env" -f scripts/postgres.yml up -d --wait
docker compose --env-file "$db_env" -f scripts/postgres.yml exec db psql -U dev -d dev -c 'SELECT 1'
```

Connect with user and database `dev` at `127.0.0.1:5433`. Set `DEV_DB_PORT`
in the same file to change the host port. Use
`docker compose --env-file "$db_env" -f scripts/postgres.yml stop` to stop
the service and keep its data.
