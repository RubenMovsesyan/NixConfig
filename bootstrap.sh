#!/usr/bin/env bash
# Set up a machine with this configuration. Run as the user who will use
# it (not root), any of:
#   curl -fsSL https://raw.githubusercontent.com/RubenMovsesyan/NixConfig/main/bootstrap.sh | bash
#   nix --extra-experimental-features 'nix-command flakes' run --accept-flake-config github:RubenMovsesyan/NixConfig#bootstrap
#   ~/.local/share/nixconfig/bootstrap.sh      (from a clone)
#
# It finds out which kind of machine this is and sets it up for that:
#   NixOS (/etc/NIXOS, after a normal install, any user name): the whole
#     system. Answers in /etc/nixos/settings.nix, a hardware report in
#     /etc/nixos/facter.json next to the installer's
#     hardware-configuration.nix, then the system is built as the next
#     boot (Limine, Hyprland, everything). Reboot afterwards.
#   macOS (with Nix installed): Home Manager only (flake.nix, mkMac):
#     my dotfiles, the tools they configure and project environments.
#   Any other Linux (Ubuntu, ...): Home Manager only (flake.nix, mkLinux;
#     NOTES.md, "Other Linux distros"): the terminal environment, without
#     touching the distro or other users. Installs Nix first if it's
#     missing (multi-user, needs sudo), lets this user use Nix's binary
#     caches, then switches my home over (my old dotfiles are kept as
#     *.hm-backup). Bash stays the login shell and hands over to Nix's zsh.
# Without NixOS the answers go in ~/.config/nixconfig-machine/settings.nix
# (no sudo for that).
#
# Every question comes first; after "Go ahead?" it runs without asking.
# It clones the repo to ~/.local/share/nixconfig (where the config expects
# it: my.dotfiles.repo) if it isn't running from a clone, and at the end
# makes the clone pushable: fetching stays HTTPS (no login needed),
# pushing goes over SSH; it makes an SSH key if there is none and shows the
# public key to add to GitHub. Safe to run again: it keeps files that
# already exist, and asks before replacing settings.nix.
#
# Adding a per-machine choice: add a question in the QUESTIONS section below
# (ask_choice / ask_yes_no / ask) that appends its line to `settings`.
#
# For testing: NIXCONFIG_URL, NIXCONFIG_REPO and NIXCONFIG_MACHINE change
# where the repo comes from, where it goes and the machine folder;
# BOOTSTRAP_ACTION=dry-build builds nothing (and changes nothing outside
# the machine folder); NIX_INSTALL_URL changes Nix's installer.
set -euo pipefail

url=${NIXCONFIG_URL:-https://github.com/RubenMovsesyan/NixConfig}
repo=${NIXCONFIG_REPO:-$HOME/.local/share/nixconfig}
push_url=git@github.com:RubenMovsesyan/NixConfig.git
action=${BOOTSTRAP_ACTION:-boot}
nix_installer=${NIX_INSTALL_URL:-https://nixos.org/nix/install}

# Flakes are still "experimental" on a fresh install: switch them on for
# every nix command this script runs (sudo drops this variable, so the
# commands run with sudo pass it as an option).
export NIX_CONFIG="extra-experimental-features = nix-command flakes"

# ---------------------------------------------------- which kind of machine
# macOS's own bash is old (3.2): the parts the Mac runs avoid newer
# features (mapfile, find -printf).
if [ "$(uname)" = Darwin ]; then kind=mac
elif [ -e /etc/NIXOS ]; then kind=nixos
elif [ "$(uname)" = Linux ]; then kind=linux
else
  echo "bootstrap: $(uname) isn't supported (NixOS, macOS or another Linux)." >&2
  exit 1
fi

# Nix's own setup puts it on PATH for new shells; this one may have started
# before Nix was installed (or without that setup): load it.
load_nix() {
  local f
  command -v nix > /dev/null && return 0
  for f in /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh \
    "$HOME/.nix-profile/etc/profile.d/nix.sh"; do
    # shellcheck disable=SC1090
    if [ -e "$f" ]; then . "$f"; break; fi
  done
  command -v nix > /dev/null
}

# install_nix: Nix's official installer, multi-user ("daemon": the store
# belongs to root, a background service builds for every user; other users
# can use it too, or ignore it). It asks for sudo itself.
install_nix() {
  echo "installing Nix (multi-user, from $nix_installer; asks for sudo)..."
  curl --proto '=https' --tlsv1.2 -sSfL "$nix_installer" | sh -s -- --daemon --yes
  load_nix || { echo "Nix was installed, but isn't found: open a new shell and run this again." >&2; exit 1; }
}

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
    if command -v git > /dev/null; then
      git clone "$url" "$repo"
    elif load_nix; then
      # A fresh NixOS has no git: borrow it from nixpkgs for this command.
      nix shell nixpkgs#git -c git clone "$url" "$repo"
    elif [ "$kind" = linux ]; then
      # Neither git nor Nix: Nix first (it would be installed anyway).
      echo "No git and no Nix here: Nix gets installed first, to fetch the repo."
      read -r -p "Install Nix now? (y/n) [y]: " answer < /dev/tty
      case ${answer:-y} in y | Y | yes) install_nix ;; *) exit 1 ;; esac
      nix shell nixpkgs#git -c git clone "$url" "$repo"
    else
      echo "Install Nix first (https://nixos.org/download), then run this again." >&2
      exit 1
    fi
  fi
  exec bash "$repo/bootstrap.sh" "$@" < /dev/tty
fi
cd "$(dirname "$self")"

# The account this runs as becomes the machine's main user (my.user.name):
# its home gets the repo, the dotfiles (and on NixOS the desktop). Not root.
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

# old_path_dirs: folders my old shell files add to PATH (an installer's
# `export PATH="$HOME/.devin/bin:$PATH"` and the like), one per line,
# without the system's and Nix's own. Home Manager replaces those files
# on another distro (outside_programs offers what is in them).
old_path_dirs() {
  local f
  for f in "$HOME/.bashrc" "$HOME/.profile" "$HOME/.bash_profile" "$HOME/.zshrc" \
    "$HOME/.zprofile" "$HOME/.zshenv"; do
    # Only real files: links are Home Manager's own (a second run).
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    # PATH=... and export PATH=... lines; their parts, split at ':'.
    grep -E '^[[:space:]]*(export[[:space:]]+)?PATH=' "$f" 2>/dev/null |
      sed -E 's/^[[:space:]]*(export[[:space:]]+)?PATH=//; s/["'\'']//g; s/[[:space:]]*(#.*)?$//' |
      tr ':' '\n'
  done | grep -vE '^\$\{?PATH\}?$|^$|^/usr/|^/opt/homebrew/|^/bin$|^/sbin$|^/snap/|^/nix/|\.nix-profile' |
    awk '!seen[$0]++' # each once, in order
}

# outside_programs: programs installed outside Nix that are on my PATH now:
# those in the folders my old shell files add, and in ~/.local/bin (where
# installers such as Devin's put theirs; it isn't on PATH with this config).
# One full path per line, ~/ for the home folder; Nix's own links (Home
# Manager's, this repo's scripts) left out. Offered for my.programs.
outside_programs() {
  local dir f target tilde="~" # (a literal ~: bash expands one written in place)
  { old_path_dirs; echo "$HOME/.local/bin"; } | while read -r dir; do
    dir=${dir/#\~/$HOME}
    dir=${dir//\$\{HOME\}/$HOME}
    dir=${dir//\$HOME/$HOME}
    [ -d "$dir" ] || continue
    for f in "$dir"/*; do
      [ -f "$f" ] && [ -x "$f" ] || continue
      target=$(readlink "$f" 2>/dev/null || true)
      case $target in /nix/store/* | */nixconfig/*) continue ;; esac
      echo "${f/#"$HOME"/$tilde}"
    done
  done | awk '!seen[$0]++'
}

# The machine's own folder: /etc/nixos on NixOS (root's: written through
# sudo), else in my home.
if [ "$kind" = nixos ]; then
  machine=${NIXCONFIG_MACHINE:-/etc/nixos}
  write() { sudo tee "$1" > /dev/null; }
  sudo mkdir -p "$machine"
else
  machine=${NIXCONFIG_MACHINE:-$HOME/.config/nixconfig-machine}
  write() { cat > "$1"; }
  mkdir -p "$machine/local/home"
fi
settings_file="$machine/settings.nix"

case $kind in
  nixos) echo "This is NixOS: setting up the whole system." ;;
  mac) echo "This is macOS: setting up Home Manager (my dotfiles and tools) only." ;;
  linux)
    distro=$( (. /etc/os-release && echo "$PRETTY_NAME") 2>/dev/null || echo Linux)
    echo "This is $distro (not NixOS): setting up Home Manager in $HOME only;"
    echo "the system, its packages and other users stay as they are."
    ;;
esac
echo

# --------------------------------------------------------------- QUESTIONS
# Each question adds lines to `settings`, written to settings.nix.
# Defaults match the modules' defaults. Everything is asked here, before
# anything changes.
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
  if [ "$kind" = mac ]; then gecos=$(id -F)
  else gecos=$(getent passwd "$user" | cut -d: -f5 | cut -d, -f1); fi
  fullname=$(ask "Your full name (empty: none)" "$gecos")
  [ -n "$fullname" ] && settings+=("my.user.fullName = $(nix_string "$fullname");")

  # Machine name and kernel: NixOS only (the others keep their own name).
  if [ "$kind" = nixos ]; then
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

  # Git email for commits made on this machine (home/git.nix): per
  # machine, so a work machine can use the work address.
  email=$(ask "Git email (empty: none)" "")
  [ -n "$email" ] && settings+=("my.git.email = $(nix_string "$email");")

  # The start of my iOS apps' bundle ids (home/my.nix): Macs only.
  if [ "$kind" = mac ]; then
    while true; do
      prefix=$(ask "Bundle id prefix for iOS apps, e.g. com.example (empty: none)" "")
      [[ -z "$prefix" || "$prefix" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*$ ]] && break
      echo "  letters, digits and - only, separated by dots" >&2
    done
    [ -n "$prefix" ] && settings+=("my.apple.bundlePrefix = $(nix_string "$prefix");")
  fi

  if [ "$kind" = linux ]; then
    # Home Manager assumes /home/<user>; some machines keep homes elsewhere.
    [ "$HOME" = "/home/$user" ] || settings+=("home.homeDirectory = $(nix_string "$HOME");")

    # Terminal only, or our desktop too (my.desktop.enable, home/my.nix).
    echo "Terminal: zsh, git, Neovim, tmux, direnv, ...; nothing a desktop session sees."
    echo "Desktop: our Hyprland desktop as well (not built for other distros yet:"
    echo "  the choice is recorded, and the terminal is set up)."
    setup=$(ask_choice "Set up" terminal terminal desktop)
    [ "$setup" = desktop ] && settings+=("my.desktop.enable = true;")
  fi

  settings_text=$(
    echo "# This machine's own choices, written by bootstrap.sh. Edit freely,"
    echo "# then run \`rebuild\`. Every my.* option is declared in modules/ or"
    echo "# home/ (see AGENTS.md in the repo). Stays on this machine: not in the repo."
    echo "{"
    for line in "${settings[@]}"; do echo "  $line"; done
    echo "}"
  )
fi

# Programs installed outside Nix (by their own installers, e.g. Devin's
# into ~/.local/bin): with this config only Nix's programs and the system's
# are on PATH, plus the ones listed by full path in my.programs (home/my.nix;
# not their whole folder). My own choice, so it goes in my own folder:
# ~/.nixos-local/home/programs.nix (the machine folder's local/), not
# settings.nix. Asked only while that file doesn't exist yet.
programs_file="$machine/local/home/programs.nix"
programs_text=""
if [ "$kind" != nixos ] && [ ! -e "$programs_file" ]; then
  found=$(outside_programs || true)
  if [ -n "$found" ]; then
    echo "Programs installed outside Nix that are on your PATH now:"
    echo "$found" | sed 's/^/  /'
    echo "Keep which on PATH? (full paths, space-separated; - for none;"
    echo "  later: ~/.nixos-local/home/programs.nix, then rebuild)"
    keep=$(ask " " "$(echo "$found" | tr '\n' ' ' | sed 's/ $//')")
    if [ "$keep" != - ] && [ -n "$keep" ]; then
      programs_text=$(
        echo "# Programs from outside Nix to put on PATH, each by its full path"
        echo "# (only these, not their folder): my.programs in home/my.nix."
        echo "# Written by bootstrap.sh; edit freely, then run \`rebuild\`."
        echo "{"
        echo "  my.programs = ["
        for prog in $keep; do echo "    $(nix_string "$prog")"; done
        echo "  ];"
        echo "}"
      )
    fi
  fi
fi

# Another Linux: what needs the system (sudo), asked now too.
if [ "$kind" = linux ]; then
  install_nix_now=false
  if ! load_nix; then
    echo "Nix isn't installed. It goes in /nix with a background service (multi-user);"
    echo "apt, the system and other users are left alone."
    [ "$(ask_yes_no "Install Nix (needs sudo)" y)" = true ] || { echo "Nothing changed." >&2; exit 1; }
    install_nix_now=true
  fi
  # Nix only lets "trusted users" use the binary caches this flake names
  # (flake.nix, nixConfig: else they'd be compiled here) and receive what
  # deploy.sh builds elsewhere. Flakes are switched on in the same file.
  trust=$(ask_yes_no "Let $user use this config's binary caches and deploy.sh (Nix trusted user; sudo)" y)
fi

echo
case $kind in
  nixos) echo "Next: write $settings_file, a hardware report, build the system (needs sudo)." ;;
  mac) echo "Next: build and switch to my Home Manager setup (no sudo)." ;;
  linux)
    [ "$install_nix_now" = true ] && echo "Next: install Nix (sudo)."
    [ "$trust" = true ] && echo "Next: make $user a trusted Nix user, flakes on (sudo, /etc/nix/nix.conf)."
    echo "Next: build and switch my home to Home Manager (old dotfiles kept as *.hm-backup);"
    echo "      SSH logins then start Nix's zsh."
    ;;
esac
[ "$(ask_yes_no "Go ahead" y)" = true ] || { echo "Nothing changed."; exit 0; }

# ------------------------------------------------------------ from here on
# No more questions. sudo asks for its password once, now (not on NixOS
# and the Mac, where it isn't needed yet or at all).
if [ "$kind" = linux ] && [ "$action" != dry-build ] &&
  { [ "$install_nix_now" = true ] || [ "$trust" = true ]; }; then
  sudo true
fi

if [ "$ask_questions" = true ]; then
  printf '%s\n' "$settings_text" | write "$settings_file"
  echo "wrote $settings_file"
fi
if [ -n "$programs_text" ]; then
  mkdir -p "$(dirname "$programs_file")"
  printf '%s\n' "$programs_text" > "$programs_file"
  echo "wrote $programs_file"
fi

if [ "$kind" = linux ] && [ "$action" != dry-build ]; then
  [ "$install_nix_now" = true ] && install_nix
  if [ "$trust" = true ]; then
    # Added once, marked; Nix reads the last value of a setting, so these
    # win over earlier lines (the extra- forms add to the defaults).
    if ! grep -q '^# nixconfig bootstrap' /etc/nix/nix.conf 2>/dev/null; then
      printf '\n# nixconfig bootstrap: flakes, and %s may use binary caches / receive deploys\nextra-experimental-features = nix-command flakes\nextra-trusted-users = %s\n' "$user" "$user" |
        sudo tee -a /etc/nix/nix.conf > /dev/null
      echo "added $user to Nix's trusted users (/etc/nix/nix.conf)"
      sudo systemctl restart nix-daemon.service 2>/dev/null ||
        echo "  (restart the Nix daemon for that to apply: sudo systemctl restart nix-daemon)"
    fi
  fi
fi

if [ "$kind" = mac ] || [ "$kind" = linux ]; then
  # ------------------------------------------------- build (Home Manager)
  # Home Manager's own generation, built from this flake (the same Home
  # Manager version as the config), then activated. HOME_MANAGER_BACKUP_EXT:
  # a file in the way of a link (the old dotfiles) is moved aside as
  # <file>.hm-backup. Afterwards `rebuild` does this (home-manager switch).
  echo "building (the first build downloads a lot)..."
  out=$(nix build --no-link --print-out-paths \
    --override-input machine "path:$machine" \
    --option accept-flake-config true \
    ".#homeConfigurations.$kind.activationPackage")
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
fi

if [ "$kind" = mac ]; then
  # Homebrew's copies of what Nix now provides (home/shell.nix, dev.nix,
  # git.nix) or replaces (chezmoi, stow, pyenv: NOTES.md, "macOS"), by
  # Homebrew's names. Two copies on PATH would mean two versions; Nix's
  # come first, so Homebrew's are only in the way. Keep this list in step
  # with the home modules' packages.
  brew_duplicates="tmux neovim starship eza bat fzf zoxide yazi btop fd ripgrep
    jq dust gh git git-lfs lazygit hunk direnv ffmpeg imagemagick poppler
    ffmpegthumbnailer sevenzip mediainfo exiftool zsh-autosuggestions
    zsh-syntax-highlighting zsh-history-substring-search chezmoi stow pyenv
    pyenv-virtualenv"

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
fi

if [ "$kind" = nixos ]; then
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
# git: the machine's own if it has one, else borrowed from nixpkgs (a
# fresh NixOS).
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

if [ "$action" != dry-build ]; then
  case $kind in
    mac)
      cat <<EOF

Done. Open a new terminal for the new shell. Change this Mac's settings in
$settings_file and run \`rebuild\`.
EOF
      ;;
    linux)
      cat <<EOF

Done. Log in again (a new SSH session) for the new shell: bash hands over
to Nix's zsh. For plain bash once: NIXCONFIG_BASH=1 bash -l. Your old
dotfiles are next to the new ones as *.hm-backup. Change this machine's
settings in $settings_file and run \`rebuild\` (or \`rebuild --pull\`).
EOF
      ;;
    nixos)
      cat <<EOF

Done. Reboot to start the new system:  sudo reboot
Afterwards, change this machine's settings in $settings_file and run
\`rebuild\`.
EOF
      ;;
  esac
fi
