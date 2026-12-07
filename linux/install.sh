#!/bin/bash

# linux/install.sh - Linux/WSL counterpart to `brew bundle --global`.
# Called by setup.sh on Linux. Safe to re-run: each step skips what is
# already installed.
#
# System packages come from apt (needs sudo). Tools that are missing or too
# old in apt are installed per-user under ~/.local, without sudo.

set -e

LOCAL_BIN="$HOME/.local/bin"
LOCAL_OPT="$HOME/.local/opt"
mkdir -p "$LOCAL_BIN" "$LOCAL_OPT"
export PATH="$LOCAL_BIN:$HOME/.local/go/bin:$PATH"

case "$(uname -m)" in
    x86_64)  ARCH=x86_64; GOARCH=amd64 ;;
    aarch64) ARCH=arm64;  GOARCH=arm64 ;;
    *) echo "Unsupported architecture: $(uname -m)"; exit 1 ;;
esac

# --- apt packages ---

APT_PACKAGES=(
    zsh build-essential curl git unzip jq ripgrep fzf tree universal-ctags
    silversearcher-ag gnupg tmux perl
)

missing=()
for pkg in "${APT_PACKAGES[@]}"; do
    dpkg -s "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done

# gitconfig uses merge.conflictStyle=zdiff3, which needs git 2.35+; older
# distros (e.g. Ubuntu 20.04 ships 2.25) get it from the git-core PPA.
git_ppa=false
if ! printf '2.35\n%s\n' "$(git --version 2>/dev/null | awk '{print $3}')" | sort -V -C; then
    git_ppa=true
    missing+=(git)
fi

if [ ${#missing[@]} -gt 0 ]; then
    apt_cmd="sudo apt-get update && sudo apt-get install -y ${missing[*]}"
    $git_ppa && apt_cmd="sudo apt-get install -y software-properties-common && sudo add-apt-repository -y ppa:git-core/ppa && $apt_cmd"
    if sudo -n true 2>/dev/null || [ -t 0 ]; then
        echo "Installing apt packages: ${missing[*]}"
        bash -c "$apt_cmd"
    else
        echo "Missing apt packages (no sudo here). Run:"
        echo "  $apt_cmd"
    fi
fi

# --- Neovim (config needs 0.12+, apt's is far older) ---

nvim_ok() {
    command -v nvim >/dev/null 2>&1 || return 1
    nvim --headless -c 'lua io.write(vim.fn.has("nvim-0.12"))' -c 'qa!' 2>/dev/null | grep -q 1
}

if ! nvim_ok; then
    # Official builds need glibc 2.34+; neovim-releases targets older glibc
    # (e.g. Ubuntu 20.04).
    glibc_minor=$(ldd --version 2>/dev/null | head -1 | grep -oE '2\.[0-9]+$' | cut -d. -f2)
    repo="neovim/neovim"
    [ -n "$glibc_minor" ] && [ "$glibc_minor" -lt 34 ] && repo="neovim/neovim-releases"
    echo "Installing Neovim from $repo..."
    tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/nvim.tar.gz" \
        "https://github.com/$repo/releases/latest/download/nvim-linux-$ARCH.tar.gz"
    rm -rf "$LOCAL_OPT/nvim"
    mkdir -p "$LOCAL_OPT/nvim"
    tar xzf "$tmp/nvim.tar.gz" -C "$LOCAL_OPT/nvim" --strip-components=1
    ln -sf "$LOCAL_OPT/nvim/bin/nvim" "$LOCAL_BIN/nvim"
    rm -rf "$tmp"
fi

# --- git pagers: delta and diff-so-fancy (used by gitconfig) ---

if ! command -v delta >/dev/null 2>&1; then
    echo "Installing delta..."
    # The /releases/latest redirect ends in the tag; avoids needing jq yet.
    tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/dandavison/delta/releases/latest)
    tag=${tag##*/}
    case "$ARCH" in
        x86_64) target=x86_64-unknown-linux-musl ;;
        arm64)  target=aarch64-unknown-linux-gnu ;;
    esac
    tmp=$(mktemp -d)
    curl -fsSL "https://github.com/dandavison/delta/releases/download/$tag/delta-$tag-$target.tar.gz" \
        | tar xz -C "$tmp" --strip-components=1
    install -m 755 "$tmp/delta" "$LOCAL_BIN/delta"
    rm -rf "$tmp"
fi

if ! command -v diff-so-fancy >/dev/null 2>&1; then
    echo "Installing diff-so-fancy..."
    curl -fsSL -o "$LOCAL_BIN/diff-so-fancy" \
        https://github.com/so-fancy/diff-so-fancy/releases/latest/download/diff-so-fancy
    chmod +x "$LOCAL_BIN/diff-so-fancy"
fi

# --- Go (gopls via Mason; apt's Go is too old) ---

if ! command -v go >/dev/null 2>&1 && [ ! -x "$HOME/.local/go/bin/go" ]; then
    version=$(curl -fsSL 'https://go.dev/VERSION?m=text' | head -1)
    echo "Installing $version..."
    curl -fsSL "https://go.dev/dl/$version.linux-$GOARCH.tar.gz" | tar xz -C "$HOME/.local"
fi

# --- nvm + Node LTS (Mason's pyright/jsonls/html servers, Copilot) ---

export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
    echo "Installing nvm..."
    git clone -q https://github.com/nvm-sh/nvm.git "$NVM_DIR"
    git -C "$NVM_DIR" checkout -q "$(git -C "$NVM_DIR" describe --abbrev=0 --tags)"
fi
# shellcheck disable=SC1091
if ! (. "$NVM_DIR/nvm.sh" && nvm ls default >/dev/null 2>&1); then
    echo "Installing Node LTS..."
    bash -c '. "$NVM_DIR/nvm.sh" && nvm install --lts && nvm alias default "lts/*"'
fi

echo "Linux packages done."
