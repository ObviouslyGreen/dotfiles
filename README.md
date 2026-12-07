# dotfiles

macOS and Linux/WSL development environment: zsh, Neovim, WezTerm, Rex, editors, Claude Code, and packages (Homebrew on macOS, apt plus per-user installs on Linux).

## Install

On macOS, requires [Homebrew](https://brew.sh) for the package step. On Linux/WSL, `linux/install.sh` handles packages (see below).

```bash
git clone git@github.com:ObviouslyGreen/dotfiles.git
cd dotfiles
./setup.sh
```

Re-run `./setup.sh` after pulling changes. It copies files (no symlinks), so edits made directly in `~` are overwritten on the next run. Any existing file at a destination that differs from the repo is first moved to `<file>.backup` (or `<file>.backup.<timestamp>` if that already exists); identical files are skipped.

## What `setup.sh` installs

| Source | Destination |
| --- | --- |
| `zshrc`, `zprofile`, `gitconfig`, `gitignore_global`, `vimrc`, `p10k.zsh`, `Brewfile` (macOS) | `~/.<name>` |
| (created empty if missing) | `~/.gitconfig.local`: per-machine git settings such as `user.signingkey`, included last by `gitconfig` |
| `ssh_config` | `~/.ssh/config` |
| `config/*` | `~/.config/*` |
| `cursor/settings.json`, `cursor/keybindings.json` (macOS) | `~/Library/Application Support/Cursor/User/` |
| `cursor/extensions.txt` (macOS) | installed via `cursor --install-extension` (if the CLI is on `PATH`) |
| `claude/CLAUDE.md`, `settings.json`, `statusline-command.sh`, `agents/`, `commands/`, `skills/` | `~/.claude/` |
| `bin/*` | `~/bin/` |
| Rex terminfo, ssh guard, agent skill | `rex terminfo setup` and `rex skill setup` (if Rex is installed) |
| `Brewfile` (macOS) | installed via `brew bundle --global` |
| `linux/install.sh` (Linux/WSL) | apt packages (zsh, jq, ripgrep, fzf, newer git from the git-core PPA when needed); Neovim 0.12+, delta, diff-so-fancy, and Go under `~/.local`; nvm and Node LTS |
| oh-my-zsh, Powerlevel10k, zsh-nvm | cloned into `~/.oh-my-zsh` if missing |

## Layout

- **Shell**: zsh with oh-my-zsh and Powerlevel10k. `zprofile` holds `PATH`, aliases, and env vars; `zshrc` holds oh-my-zsh plugin config.
- **`config/nvim/`**: Lua Neovim config using `vim.pack` and lz.n for lazy loading. See [`config/nvim/README.md`](config/nvim/README.md).
- **`config/wezterm/`**: WezTerm with GruvboxDark, FiraCode, and tmux-style keybindings (leader `CTRL+A`).
- **`config/zed/`**, **`config/coc/`**: Zed settings and Vim CoC (Pyright) settings.
- **`cursor/`**: Cursor settings, keybindings, and extension list.
- **`config/rex/`**: Rex keybindings (leader `CTRL+A`, resize mode) in `keys.lua`. `themes/gruvbox-dark-wezterm` matches the WezTerm colors; import it with Rex's Import Theme File. Run `rex config reload` after `./setup.sh`. On Windows (Rex hosting WSL), `setup.sh` copies it to `%AppData%\rex` through the Windows `rex.exe` and reloads it; Cmd bindings become Alt there and the Cmd text-editing keys are dropped.
- **`claude/`**: global Claude Code instructions, settings, status line, subagents, slash commands, and skills.
- **`linux/install.sh`**: Linux/WSL package step, run by `setup.sh`. apt needs sudo: when run without a terminal it prints the apt command instead. Neovim comes from `neovim/neovim-releases` when glibc is older than 2.34 (e.g. Ubuntu 20.04).
- **`bin/`**: helper scripts. `claude-notify.sh` and `claude-focus-pane.sh` back the Claude Code notification hook (macOS banner that focuses the Rex or WezTerm pane on click; silent in Rex, which plays its own sound).
- **`yasb/`**: Windows status bar (YASB) config. On WSL, `setup.sh` copies it to the Windows `~/.config/yasb` through `rex.exe`; YASB reloads it on change. Its terminal launcher opens Rex.
- **`profile`**, **`gruvbox_idea.icls`**: a bash profile and a Gruvbox IntelliJ color scheme. Not installed by `setup.sh`.

