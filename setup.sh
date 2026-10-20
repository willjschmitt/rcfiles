#!/usr/bin/env bash
# Symlinks dotfiles from this repo into $HOME, backing up anything already
# there that isn't already the correct symlink.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Packages the dotfiles depend on. jq is required by tmux-assistant-resurrect,
# which silently skips installing its Claude hooks without it.
# tmux is needed for .tmux.conf and its plugins.
packages=(
  jq
  tmux
)

for pkg in "${packages[@]}"; do
  if command -v "$pkg" >/dev/null 2>&1; then
    echo "ok   $pkg: already installed"
  elif command -v apt-get >/dev/null 2>&1; then
    sudo apt-get install -y "$pkg"
    echo "inst $pkg: installed with apt-get"
  elif command -v brew >/dev/null 2>&1; then
    brew install "$pkg"
    echo "inst $pkg: installed with brew"
  else
    echo "skip $pkg: no supported package manager, install it manually" >&2
  fi
done

files=(
  .bashrc
  .bash_aliases
  .ssh/rc
  .tmux.conf
)

for file in "${files[@]}"; do
  src="$repo_dir/$file"
  dest="$HOME/$file"

  if [ ! -e "$src" ]; then
    echo "skip $file: not found in repo" >&2
    continue
  fi

  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "ok   $file: already linked"
    continue
  fi

  if [ -e "$dest" ] || [ -L "$dest" ]; then
    backup="$dest.bak.$(date +%Y%m%d%H%M%S)"
    mv "$dest" "$backup"
    echo "back $file: existing file moved to $backup"
  fi

  # Parent dirs like ~/.ssh may not exist yet; sshd requires ~/.ssh be 700.
  mkdir -p -m 700 "$(dirname "$dest")"
  ln -s "$src" "$dest"
  echo "link $file: $dest -> $src"
done

confirm() {
  local prompt="$1"
  local reply
  read -r -p "$prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

tpm_dir="$HOME/.tmux/plugins/tpm"
if [ -d "$tpm_dir" ]; then
  echo "ok   tpm: already installed"
elif confirm "tpm not found. Install to $tpm_dir via git clone?"; then
  git clone https://github.com/tmux-plugins/tpm "$tpm_dir"
else
  echo "skip tpm: not installed"
fi
