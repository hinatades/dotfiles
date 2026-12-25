# dotfiles

macOS dotfiles managed by a [Nix Home Manager](https://github.com/nix-community/home-manager) flake.

> [!NOTE]
> Nix is required. The flake manages symlinks declaratively; CLI tools and casks are installed separately via Homebrew.

## Features

- **Shell**: Zsh with [Starship](https://starship.rs/) prompt (oh-my-zsh simple theme replica)
- **Terminal**: [WezTerm](https://wezfurlong.org/wezterm/) with tmux-style keybindings for pane management
- **Editor**: [Neovim](https://neovim.io/) with [LazyVim](https://www.lazyvim.org/)
- **Multiplexer**: WezTerm built-in (tmux configuration also available if preferred)
- **Fuzzy Finder**: fzf integration for history, repository navigation, and file search
- **Window Manager**: [Hammerspoon](https://www.hammerspoon.org/) for window management
- **AI Assistant**: [Claude Code](https://claude.com/claude-code) global settings (permissions, instructions, skills)

## Configuration Files

- `.zshrc` - Zsh configuration with custom functions and keybindings
- `.tmux.conf` - tmux configuration (optional, for those who prefer tmux over WezTerm's built-in multiplexer)
- `nvim/` - Neovim/LazyVim configuration
- `starship.toml` - Starship prompt configuration
- `wezterm/` - WezTerm terminal configuration with tmux-style keybindings
- `hammerspoon/` - Hammerspoon window management configuration
- `claude/` - Claude Code global settings (symlinked to `~/.claude/`)
- `flake.nix` / `home.nix` / `flake.lock` - Home Manager flake managing symlinks declaratively

## Dropbox Sync

`.zsh_history` and `.gitconfig` are synced across machines via Dropbox. These files are not managed by the flake — set them up manually after applying the flake:

```sh
ln -s ~/Dropbox/.zsh_history ~/.zsh_history
ln -s ~/Dropbox/.gitconfig ~/.gitconfig
```

## Installation

### 1. Install Nix

Recommended: [Determinate Nix Installer](https://github.com/DeterminateSystems/nix-installer).

```sh
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

If using the upstream installer instead, enable flakes manually:

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
```

### 2. Clone the repository

```sh
ghq get https://github.com/hinatades/dotfiles.git
cd $(ghq root)/github.com/hinatades/dotfiles
```

### 3. Apply the flake

```sh
nix run home-manager/master -- switch --flake .#hinatades -b backup
```

`-b backup` renames any pre-existing conflicting files (e.g. `~/.zshrc`) to `<name>.backup` instead of failing.

The flake uses `mkOutOfStoreSymlink`, so symlinks point at the live repo — edits take effect without rebuild.

### 4. Install remaining tools (Homebrew)

Most CLI tools are managed by the flake (`home.packages` in `home.nix`). Homebrew is still used for:

- **Casks** (GUI apps, fonts): WezTerm, Hammerspoon, fonts
- **Services**: `postgresql@14`, `redis`
- **Custom taps** not in nixpkgs: `d-kuro/tap/gwq`, `argoproj/tap/kubectl-argo-rollouts`
- **Broken in nixpkgs**: `jp2a`

```sh
brew install --cask wezterm hammerspoon
brew install d-kuro/tap/gwq jp2a
```

Language runtimes (Go / Python / Node.js / Terraform) are managed by [mise](https://mise.jdx.dev/) — see `mise/config.toml`.

### Adding another machine

Add an entry under `homeConfigurations` in `flake.nix`:

```nix
"yourname" = mkHome {
  system = "aarch64-darwin";    # or "x86_64-linux", etc.
  username = "yourname";
  homeDirectory = "/Users/yourname";
  # optional: dotfilesPath = "/absolute/path/to/dotfiles";
};
```

Then `nix run home-manager/master -- switch --flake .#yourname -b backup`.

## Language Runtimes

Managed declaratively via [mise](https://mise.jdx.dev/) (`mise/config.toml` → `~/.config/mise/config.toml`):

- **Golang**, **Python**, **Node.js**, **Terraform**

Override per project with `mise.toml` or `.tool-versions` in the project root.

## Key Features

### Zsh Functions

- `fzf-src` (Ctrl+Esc): Fuzzy find and navigate to repositories managed by ghq
- `fzf-src-hub` (Ctrl+]): Fuzzy find and open repository in browser with gh
- `fzf-select-history` (Ctrl+Space): Fuzzy search command history
- `fzf-gwq` (Ctrl+\): Fuzzy find and navigate to git worktrees managed by gwq
- `fzf-claude-session` (Ctrl+O): Fuzzy find Claude Code sessions across all repositories; jump to the WezTerm pane if the session is open (marked ●), otherwise cd into its directory and resume it
- `fvim`: Fuzzy find and open git-tracked files in Neovim
- `ide`: Split tmux window into 3-pane layout (requires tmux)

### Neovim

- `-`: Open oil.nvim file explorer (edit like a buffer: `o` to add file, `:w` to save)
- `:Fzf`: Fuzzy file finder (Telescope)
- `:Rg`: Ripgrep search in files (Telescope)

### WezTerm Keybindings

Leader key: `Ctrl+b` (tmux-style)

- `Leader + |`: Split pane horizontally
- `Leader + -`: Split pane vertically
- `Leader + h/j/k/l`: Navigate panes
- `Leader + H/J/K/L`: Resize panes (expand current pane in direction)
- `Leader + [`: Enter copy mode (for scrolling with `Ctrl+f/b/d/u`, exit with `q`)
- `Leader + 3`: Create 3-pane preset layout
- `Leader + c`: Create a new tab
- `Leader + n/p`: Next / previous tab
- `Cmd+1`..`Cmd+9`: Jump to tab by number

> [!NOTE]
> The included `.tmux.conf` uses the same `Ctrl+b` leader key and similar keybindings, so you can switch between WezTerm and tmux with minimal adjustment.

### Parallel Coding Agents

One worktree per task, one WezTerm tab per worktree:

```sh
gwq add -b feat/aaa          # create a worktree for the task
Leader + c                   # open a new tab
Ctrl+\                       # pick the worktree with fzf and cd into it
claude                       # start the agent
```

Repeat for each task, then switch between them with `Cmd+1`..`Cmd+9` or `Leader + n/p`.

Each tab shows the state of the Claude Code session running in it, so you can tell
at a glance which one needs you without visiting every tab:

| Indicator | State |
| --- | --- |
| `◐` yellow | Working |
| `◉` red | Waiting for your approval |
| `✔` green | Finished |

The status bar shows the counts across all windows (e.g. `◉ 1  ◐ 2`). State is
reported by Claude Code hooks (`claude/hooks/wezterm-agent-state.sh`) — no extra
process or binary. Tabs are hidden when only one is open, so the indicator needs
two or more tabs to be visible.

### Hammerspoon

Window management with simple keybindings:

- `Cmd+Shift+h`: Move window to left half
- `Cmd+Shift+l`: Move window to right half
- `Cmd+Shift+j`: Maximize window
- `Cmd+Shift+k`: Center window (80% size)
- `Ctrl+Return`: Toggle WezTerm visibility

### Starship Prompt

Configured to replicate the oh-my-zsh "simple" theme with a clean, minimalist look.
