#!/usr/bin/env bash
# Switch a freshly installed NixOS machine to this configuration.
#
# After a normal NixOS install (graphical installer, any user name), run as
# that user (not root), any of:
#   curl -fsSL https://raw.githubusercontent.com/RubenMovsesyan/NixConfig/main/bootstrap.sh | bash
#   nix --extra-experimental-features 'nix-command flakes' run --accept-flake-config github:RubenMovsesyan/NixConfig#bootstrap
#   ~/.local/share/nixconfig/bootstrap.sh      (from a clone)
#
# It clones the repo to ~/.local/share/nixconfig (where the config expects
# it: my.dotfiles.repo) if it isn't running from a clone, asks a few
# questions, then:
#   1. writes the answers to /etc/nixos/settings.nix (this machine's own
#      choices: the user it runs as, full name, hostname, kernel, theme,
#      git email)
#   2. writes a hardware report to /etc/nixos/facter.json (nixos-facter:
#      drivers, NVIDIA, ...), next to the installer's
#      hardware-configuration.nix (disks)
#   3. builds this config with that folder as the next boot (Limine,
#      Hyprland, everything)
#   4. makes the clone pushable: fetching stays HTTPS (no login needed),
#      pushing goes over SSH; it makes an SSH key if there is none and shows
#      the public key to add to GitHub
# Then reboot. The machine's files stay in /etc/nixos, not in the repo.
# Safe to run again: it keeps files that already exist, and asks before
# replacing settings.nix.
#
# On a Mac (with Nix installed) the same commands set up Home Manager only
# (flake.nix, mkMac): fewer questions (full name, theme, git email),
# answers in ~/.config/nixconfig-machine/settings.nix, no sudo, no reboot.
#
# Adding a per-machine choice: add a question in the QUESTIONS section below
# (ask_choice / ask_yes_no / ask) that appends its line to `settings`.
#
# For testing: NIXCONFIG_URL, NIXCONFIG_REPO and NIXCONFIG_MACHINE change
# where the repo comes from, where it goes and the machine folder;
# BOOTSTRAP_ACTION=dry-build builds nothing.
set -euo pipefail

url=${NIXCONFIG_URL:-https://github.com/RubenMovsesyan/NixConfig}
repo=${NIXCONFIG_REPO:-$HOME/.local/share/nixconfig}
push_url=git@github.com:RubenMovsesyan/NixConfig.git
machine=${NIXCONFIG_MACHINE:-/etc/nixos}
action=${BOOTSTRAP_ACTION:-boot}

# Flakes are still "experimental" on a fresh install: switch them on for
# every nix command this script runs (sudo drops this variable, so the
# commands run with sudo pass it as an option).
export NIX_CONFIG="extra-experimental-features = nix-command flakes"

# ------------------------------------------------------------ the repo
# Run from a clone, or fetch one. Piped from curl there is no script file
# (BASH_SOURCE is empty); from `nix run` it's a copy in the read-only Nix
# store. Both clone the repo and start its bootstrap.sh, with the keyboard
# as input (piped from curl, the input is the script itself).
self=${BASH_SOURCE[0]:-}
if [ -z "$self" ] || [ ! -d "$(dirname "$self")/.git" ]; then
  if [ ! -d "$repo/.git" ]; then
    echo "cloning $url to $repo"
    mkdir -p "$(dirname "$repo")"
    # A fresh install has no git: borrow it from nixpkgs for this one command.
    nix shell nixpkgs#git -c git clone "$url" "$repo"
  fi
  exec bash "$repo/bootstrap.sh" "$@" < /dev/tty
fi
cd "$(dirname "$self")"

# The account this runs as becomes the machine's main user (my.user.name):
# its home gets the repo, the desktop and the dotfiles. Not root.
if [ "$(id -u)" -eq 0 ]; then
  echo "Run this as the user who will use the machine, not as root (it asks for sudo when needed)." >&2
  exit 1
fi
user=$(id -un)

# ---------------------------------------------------------------- helpers
# nix_string <text>: the text as a Nix string literal: "..." with \ " and
# ${ escaped (in Nix, ${ inside quotes would start interpolation).
nix_string() {
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//\$\{/\\\$\{}
  printf '"%s"' "$s"
}

# ask <prompt> <default>: prints the answer (the default on empty input).
ask() {
  local answer
  read -r -p "$1 [$2]: " answer
  echo "${answer:-$2}"
}

# ask_choice <prompt> <default> <choice>...: asks until the answer is one of
# the choices.
ask_choice() {
  local prompt="$1" default="$2" answer
  shift 2
  while true; do
    answer=$(ask "$prompt ($*)" "$default")
    for choice in "$@"; do
      if [ "$answer" = "$choice" ]; then echo "$answer"; return; fi
    done
    echo "  choose one of: $*" >&2
  done
}

# ask_yes_no <prompt> <y|n>: prints true or false.
ask_yes_no() {
  local answer
  while true; do
    answer=$(ask "$1 (y/n)" "$2")
    case "$answer" in
      y | Y | yes) echo true; return ;;
      n | N | no) echo false; return ;;
    esac
  done
}

# A Mac gets Home Manager only (flake.nix, mkMac; NOTES.md, "macOS"): no
# system to build, no sudo. Its own files go in my home,
# ~/.config/nixconfig-machine, and there are fewer questions (no machine
# name, no kernel). macOS's own bash is old (3.2): the parts the Mac runs
# avoid newer features (mapfile, find -printf).
mac=false
[ "$(uname)" = Darwin ] && mac=true

if [ "$mac" = true ]; then
  machine=${NIXCONFIG_MACHINE:-$HOME/.config/nixconfig-machine}
  # write <file>: what comes in becomes the file.
  write() { cat > "$1"; }
  mkdir -p "$machine/local/home"
else
  # /etc/nixos belongs to root: files there are written through sudo.
  write() { sudo tee "$1" > /dev/null; }
  sudo mkdir -p "$machine"
fi
settings_file="$machine/settings.nix"

# --------------------------------------------------------------- QUESTIONS
# Each question adds lines to `settings`, written to settings.nix.
# Defaults match the modules' defaults.
ask_questions=true
if [ -e "$settings_file" ]; then
  echo "$settings_file already exists:"
  sed 's/^/  /' "$settings_file"
  [ "$(ask_yes_no "Keep it" y)" = true ] && ask_questions=false
fi
# A kept file from before my.user.name existed would build the default
# user ("user") instead of this account: stop and say so.
if [ "$ask_questions" = false ] && ! grep -q 'my\.user\.name' "$settings_file"; then
  echo "$settings_file has no my.user.name: add  my.user.name = \"$user\";  to it, or answer n to write a new one." >&2
  exit 1
fi

if [ "$ask_questions" = true ]; then
  settings=()

  # The main user: this account (see the top). Its full name (the account
  # description and git's user.name) defaults to the one the account has.
  settings+=("my.user.name = $(nix_string "$user");")
  echo "main user: $user (the account running this)"
  if [ "$mac" = true ]; then gecos=$(id -F)
  else gecos=$(getent passwd "$user" | cut -d: -f5 | cut -d, -f1); fi
  fullname=$(ask "Your full name (empty: none)" "$gecos")
  [ -n "$fullname" ] && settings+=("my.user.fullName = $(nix_string "$fullname");")

  # Machine name and kernel: NixOS only (a Mac keeps its own name).
  if [ "$mac" = false ]; then
    # The installer's default says nothing about the machine: no default
    # then.
    current=$(hostname)
    [ "$current" = "nixos" ] && current=""
    while true; do
      host=$(ask "Machine name (lowercase letters, digits, -)" "$current")
      [[ "$host" =~ ^[a-z0-9][a-z0-9-]*$ ]] && [ "$host" != "vm" ] && break
      echo "  not a valid name (and 'vm' is taken by the test VM)" >&2
    done
    settings+=("networking.hostName = \"$host\";")

    # Kernel: the default boot entry; the other two stay in the boot menu.
    kernel=$(ask_choice "Default kernel" lts lts latest zen)
    settings+=("my.kernel.default = \"$kernel\";")
  fi

  # Theme: one of the folders in themes/ (themes/load.nix). The list comes
  # from the folder, so a new theme shows up here by itself. (A pattern
  # ending in / matches only folders, already sorted.)
  themes=()
  for dir in themes/*/; do dir=${dir%/}; themes+=("${dir#themes/}"); done
  theme=$(ask_choice "Theme" dune "${themes[@]}")
  settings+=("my.theme = \"$theme\";")

  # Git email for commits made on this machine (modules/system/users.nix).
  email=$(ask "Git email (empty: none)" "")
  [ -n "$email" ] && settings+=("my.git.email = $(nix_string "$email");")

  {
    echo "# This machine's own choices, written by bootstrap.sh. Edit freely,"
    echo "# then run \`rebuild\`. Every my.* option is declared in modules/ or"
    echo "# home/ (see AGENTS.md in the repo). Stays on this machine: not in the repo."
    echo "{"
    for line in "${settings[@]}"; do echo "  $line"; done
    echo "}"
  } | write "$settings_file"
  echo "wrote $settings_file"
fi

if [ "$mac" = true ]; then
  # ---------------------------------------------------------- build (Mac)
  # Home Manager's own generation, built from this flake (the same Home
  # Manager version as the config), then activated. HOME_MANAGER_BACKUP_EXT:
  # a file in the way of a link (the old dotfiles) is moved aside as
  # <file>.hm-backup. Afterwards `rebuild` does this (home-manager switch).
  echo "building (the first build downloads a lot)..."
  out=$(nix build --no-link --print-out-paths \
    --override-input machine "path:$machine" \
    --option accept-flake-config true \
    ".#homeConfigurations.mac.activationPackage")
  # Old dotfiles Home Manager can't move aside by itself, moved aside as
  # <file>.hm-backup first (what came up on the first Mac):
  #   - links into a chezmoi checkout (Home Manager only moves real files)
  #   - ~/.tmux.conf: tmux reads only the first config it finds, and this
  #     one comes before ~/.config/tmux/tmux.conf
  #   - Ghostty's config.ghostty and themes/current: Ghostty reads
  #     config.ghostty as well as Home Manager's config, so the old theme
  #     would win
  # (sort -u: a file both searches find is listed once.)
  stale_dotfiles() {
    {
      # `|| true`: find fails on folders macOS keeps private (~/Library/
      # Mail, ~/.Trash, ...); with set -e and pipefail that would stop
      # the script.
      { find "$HOME" "$HOME/.config" -maxdepth 2 -type l 2>/dev/null || true; } | while read -r f; do
        case $(readlink "$f") in */.local/share/chezmoi/*) echo "$f" ;; esac
      done
      for f in "$HOME/.tmux.conf" "$HOME/.config/ghostty/config.ghostty" \
        "$HOME/.config/ghostty/themes/current"; do
        if [ -e "$f" ] || [ -L "$f" ]; then echo "$f"; fi
      done
    } | sort -u
  }

  # Homebrew's copies of what Nix now provides (home/shell.nix, dev.nix,
  # git.nix) or replaces (chezmoi, stow, pyenv: NOTES.md, "macOS"), by
  # Homebrew's names. Two copies on PATH would mean two versions; Nix's
  # come first, so Homebrew's are only in the way. Keep this list in step
  # with the home modules' packages.
  brew_duplicates="tmux neovim starship eza bat fzf zoxide yazi btop fd ripgrep
    jq dust gh git git-lfs lazygit direnv ffmpeg imagemagick poppler
    ffmpegthumbnailer sevenzip mediainfo exiftool zsh-autosuggestions
    zsh-syntax-highlighting zsh-history-substring-search chezmoi stow pyenv
    pyenv-virtualenv"

  if [ "$action" = dry-build ]; then
    echo "built $out (not activated: dry-build)"
    echo "would move aside:"; stale_dotfiles | sed 's/^/  /'
  else
    stale_dotfiles | while read -r f; do
      echo "moving old $f aside ($f.hm-backup)"
      mv "$f" "$f.hm-backup"
    done
    HOME_MANAGER_BACKUP_EXT=hm-backup "$out/activate"
  fi

  # Only after a successful switch (set -e stops the script otherwise):
  # the Homebrew copies that are installed, each removed on its own, so one
  # that another formula still needs is kept (Homebrew says which).
  # Homebrew may not be on PATH here (only the shell setup puts it there):
  # also look where its installer puts it (Apple Silicon, then Intel).
  brew=$(command -v brew || true)
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -z "$brew" ] && [ -x "$b" ]; then brew=$b; fi
  done
  if [ -z "$brew" ]; then
    echo "no Homebrew found: nothing to uninstall"
  else
    installed=$("$brew" list --formula -1)
    remove=""
    for f in $brew_duplicates; do
      echo "$installed" | grep -qx "$f" && remove="$remove $f"
    done
    if [ -z "$remove" ]; then
      echo "Homebrew has none of the tools Nix now provides: nothing to uninstall"
    else
      echo "Homebrew also has what Nix now provides:$remove"
      if [ "$action" = dry-build ]; then
        echo "(dry-build: not uninstalling)"
      elif [ "$(ask_yes_no "Uninstall Homebrew's copies" y)" = true ]; then
        for f in $remove; do "$brew" uninstall "$f" || echo "  kept $f" >&2; done
      fi
    fi
  fi
else
  # ------------------------------------------------ generated hardware files
  if [ -e "$machine/hardware-configuration.nix" ]; then
    echo "using the installer's $machine/hardware-configuration.nix (disks)"
  else
    echo "no $machine/hardware-configuration.nix: disks will be found by label"
  fi

  if [ ! -s "$machine/facter.json" ]; then
    echo "writing a hardware report to $machine/facter.json (needs sudo)..."
    sudo nix --extra-experimental-features 'nix-command flakes' \
      run nixpkgs#nixos-facter -- -o "$machine/facter.json"
  fi
  # Readable by my user: deploy.sh on another machine fetches it over SSH.
  sudo chmod 644 "$machine/facter.json"

  # ----------------------------------------------------------------- build
  # .#machine with this machine's folder in place of the repo's stand-in
  # (flake.nix, inputs.machine); afterwards `rebuild` does the same.
  echo "building (the first build downloads a lot)..."
  sudo nixos-rebuild "$action" --flake ".#machine" \
    --override-input machine "path:$machine" \
    --option extra-experimental-features 'nix-command flakes' \
    --option accept-flake-config true
fi

# ---------------------------------------------------- pushing from here
# Fetch over HTTPS (works for anyone), push over SSH (needs this machine's
# key on GitHub). pushurl only changes where `git push` goes.
# git: the machine's own if it has one (a Mac does; Home Manager has just
# installed one too), else borrowed from nixpkgs (a fresh NixOS).
if command -v git > /dev/null; then
  git config remote.origin.pushurl "$push_url"
else
  nix shell nixpkgs#git -c git config remote.origin.pushurl "$push_url"
fi
key=$HOME/.ssh/id_ed25519
if [ ! -e "$key" ]; then
  echo "making an SSH key for pushing to GitHub ($key)"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  ssh-keygen -t ed25519 -N "" -C "$(whoami)@$(hostname)" -f "$key" -q
fi
cat <<EOF

To push changes to GitHub from this machine, add this key at
https://github.com/settings/ssh/new (once per machine):

  $(cat "$key.pub")
EOF

if [ "$mac" = true ] && [ "$action" != dry-build ]; then
  cat <<EOF

Done. Open a new terminal for the new shell. Change this Mac's settings in
$settings_file and run \`rebuild\`.
EOF
elif [ "$action" = boot ]; then
  cat <<EOF

Done. Reboot to start the new system:  sudo reboot
Afterwards, change this machine's settings in $settings_file and run
\`rebuild\`.
EOF
fi
