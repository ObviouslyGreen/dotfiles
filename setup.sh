#!/bin/bash

# setup.sh - Dotfiles setup script

set -e  # Exit on error

echo "Starting dotfiles setup..."

# Get the absolute path to the dotfiles directory
DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
echo "Dotfiles directory: $DOTFILES_DIR"

OS="$(uname -s)"
IS_MAC=false; IS_LINUX=false; IS_WSL=false
case "$OS" in
    Darwin) IS_MAC=true ;;
    Linux)
        IS_LINUX=true
        grep -qi microsoft /proc/version 2>/dev/null && IS_WSL=true
        ;;
esac
echo "Platform: $OS (wsl=$IS_WSL)"

# --- Helper Functions ---

backup_file() {
    local file="$1"
    if [ -f "$file" ] || [ -d "$file" ]; then
        if [ ! -L "$file" ]; then  # Check if it's NOT a symlink
            # Never overwrite an earlier backup: on re-runs that would replace
            # the original file with a copy from a previous run.
            local backup="${file}.backup"
            [ -e "$backup" ] && backup="${file}.backup.$(date +%Y%m%d%H%M%S)"
            echo "Backing up $file to $backup..."
            mv "$file" "$backup"
        else
            echo "Removing existing symlink $file..."
            rm "$file"
        fi
    fi
}

copy_file() {
    local src="$1"
    local dest="$2"
    # Already up to date (e.g. a re-run): nothing to copy or back up.
    if [ -e "$dest" ] && [ ! -L "$dest" ] && diff -rq "$src" "$dest" >/dev/null 2>&1; then
        echo "Up to date: $dest"
        return 0
    fi
    backup_file "$dest"
    echo "Copying $src -> $dest"
    cp -R "$src" "$dest"
}

# --- Home Directory Dotfiles ---

echo "Setting up home directory dotfiles..."
copy_file "$DOTFILES_DIR/zshrc" "$HOME/.zshrc"
copy_file "$DOTFILES_DIR/zprofile" "$HOME/.zprofile"
copy_file "$DOTFILES_DIR/gitconfig" "$HOME/.gitconfig"
copy_file "$DOTFILES_DIR/gitignore_global" "$HOME/.gitignore_global"
if [ ! -f "$HOME/.gitconfig.local" ]; then
    printf '# Machine-specific git settings, included last by ~/.gitconfig.\n# e.g. [user] signingkey = <this machine'"'"'s GPG key id>\n' > "$HOME/.gitconfig.local"
fi
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
copy_file "$DOTFILES_DIR/ssh_config" "$HOME/.ssh/config"
copy_file "$DOTFILES_DIR/vimrc" "$HOME/.vimrc"
copy_file "$DOTFILES_DIR/p10k.zsh" "$HOME/.p10k.zsh"
$IS_MAC && copy_file "$DOTFILES_DIR/Brewfile" "$HOME/.Brewfile"

# --- Configuration Directories ---

echo "Setting up .config directories..."
mkdir -p "$HOME/.config"

# Copy directories inside config/ to ~/.config/
for config_dir in "$DOTFILES_DIR/config"/*; do
    dirname=$(basename "$config_dir")
    # On WSL, Rex runs on Windows and reads %AppData%\rex (see Rex Setup below).
    [ "$dirname" = rex ] && $IS_WSL && continue
    copy_file "$config_dir" "$HOME/.config/$dirname"
done

# --- Cursor Setup (macOS) ---
# On WSL, Cursor runs on Windows and keeps its settings there.

if $IS_MAC; then
    echo "Setting up Cursor..."
    CURSOR_USER_DIR="$HOME/Library/Application Support/Cursor/User"
    mkdir -p "$CURSOR_USER_DIR"
    copy_file "$DOTFILES_DIR/cursor/settings.json" "$CURSOR_USER_DIR/settings.json"
    copy_file "$DOTFILES_DIR/cursor/keybindings.json" "$CURSOR_USER_DIR/keybindings.json"

    if command -v cursor >/dev/null 2>&1; then
        echo "Installing Cursor extensions..."
        cat "$DOTFILES_DIR/cursor/extensions.txt" | while read -r extension; do
            cursor --install-extension "$extension" --force
        done
    else
        echo "Cursor command not found. Skipping extension installation."
    fi
fi

# --- Claude Code Setup ---

echo "Setting up Claude Code..."
mkdir -p "$HOME/.claude"
copy_file "$DOTFILES_DIR/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
copy_file "$DOTFILES_DIR/claude/settings.json" "$HOME/.claude/settings.json"
copy_file "$DOTFILES_DIR/claude/statusline-command.sh" "$HOME/.claude/statusline-command.sh"
chmod +x "$HOME/.claude/statusline-command.sh"
mkdir -p "$HOME/.claude/agents"
for agent_file in "$DOTFILES_DIR/claude/agents"/*.md; do
    copy_file "$agent_file" "$HOME/.claude/agents/$(basename "$agent_file")"
done
mkdir -p "$HOME/.claude/commands"
for cmd_file in "$DOTFILES_DIR/claude/commands"/*.md; do
    copy_file "$cmd_file" "$HOME/.claude/commands/$(basename "$cmd_file")"
done
mkdir -p "$HOME/.claude/skills"
for skill_dir in "$DOTFILES_DIR/claude/skills"/*/; do
    skill_name=$(basename "$skill_dir")
    copy_file "${skill_dir%/}" "$HOME/.claude/skills/$skill_name"
done

# --- Local bin scripts ---

echo "Setting up ~/bin scripts..."
mkdir -p "$HOME/bin"
for bin_file in "$DOTFILES_DIR/bin"/*; do
    [ -e "$bin_file" ] || continue
    dest="$HOME/bin/$(basename "$bin_file")"
    copy_file "$bin_file" "$dest"
    chmod +x "$dest"
done

# --- Rex Setup ---

# Re-run after the copies above: they replace ~/.ssh/config and ~/.config/rex,
# which drops the ssh guard that keeps xterm-rex from reaching remote hosts.
if $IS_WSL; then
    # Rex runs on Windows: push the config to %AppData%\rex through the Windows
    # rex.exe CLI. `rex cp` paths after ":" are relative to the Windows home.
    REX_BIN=$(command -v rex.exe || command -v rex || true)
    if [ -n "$REX_BIN" ]; then
        echo "Copying Rex config to Windows %AppData%\\rex..."
        "$REX_BIN" cp -r "$DOTFILES_DIR/config/rex" :AppData/Roaming/
        "$REX_BIN" config reload
        echo "Copying YASB config to Windows ~/.config/yasb..."
        "$REX_BIN" cp "$DOTFILES_DIR/yasb/config.yaml" "$DOTFILES_DIR/yasb/styles.css" :.config/yasb/
    else
        echo "Windows rex.exe not on PATH. Skipping Rex setup."
    fi
else
    REX_BIN="/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
    if [ -x "$REX_BIN" ]; then
        echo "Setting up Rex terminfo and agent skill..."
        "$REX_BIN" terminfo setup
        "$REX_BIN" skill setup
    else
        echo "Rex not found. Skipping Rex setup."
    fi
fi

# --- Packages ---

if $IS_MAC; then
    if command -v brew >/dev/null 2>&1; then
        echo "Restoring Homebrew bundle..."
        brew bundle --global
    else
        echo "Homebrew not found. Please install Homebrew first."
    fi
elif $IS_LINUX; then
    "$DOTFILES_DIR/linux/install.sh"
fi

# --- Shell plugins (oh-my-zsh, Powerlevel10k, zsh-nvm) ---

ZSH_DIR="$HOME/.oh-my-zsh"
ZSH_CUSTOM_DIR="$ZSH_DIR/custom"
if [ ! -d "$ZSH_DIR" ]; then
    echo "Installing oh-my-zsh..."
    git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$ZSH_DIR"
fi
if [ ! -d "$ZSH_CUSTOM_DIR/themes/powerlevel10k" ]; then
    echo "Installing Powerlevel10k..."
    git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM_DIR/themes/powerlevel10k"
fi
if [ ! -d "$ZSH_CUSTOM_DIR/plugins/zsh-nvm" ]; then
    echo "Installing zsh-nvm..."
    git clone --depth=1 https://github.com/lukechilds/zsh-nvm.git "$ZSH_CUSTOM_DIR/plugins/zsh-nvm"
fi

echo "Setup complete! Please restart your shell."

