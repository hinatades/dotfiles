export PATH=/usr/local/bin:$PATH

# Nix
# macOS upgrades overwrite /etc/zshrc and drop the nix-daemon block,
# so source it here to survive OS updates.
if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
  . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
fi

# Zsh History Configuration
# History file location (synced via Dropbox)
HISTFILE=$HOME/.zsh_history
# Number of commands to keep in memory
HISTSIZE=10000
# Number of commands to save to file
SAVEHIST=10000
# Share history across all sessions
setopt share_history
# Append to history file incrementally
setopt inc_append_history
# Remove older duplicates first when trimming history
setopt hist_expire_dups_first
# Don't save duplicate commands
setopt hist_ignore_dups
# Don't save commands that start with a space
setopt hist_ignore_space
# Remove extra whitespace from commands before saving
setopt hist_reduce_blanks

# Starship prompt (oh-my-zsh simple theme replica)
eval "$(starship init zsh)"

# Language runtimes (managed by mise)
eval "$(mise activate zsh)"
export GOPATH=$HOME/.go
export PATH=$GOPATH/bin:$PATH
# Poetry
export PATH="$HOME/.local/bin:$PATH"

# Claude
# export AWS_REGION=ap-northeast-1
# export CLAUDE_CODE_USE_BEDROCK=1
# export ANTHROPIC_MODEL='global.anthropic.claude-sonnet-4-5-20250929-v1:0'

# Editor
export EDITOR="nvim"
export VISUAL="nvim"

# Github CLI
export GITHUB_EDITOR="nvim"

# Kubenetes
autoload -Uz compinit
compinit
source <(kubectl completion zsh)  # setup autocomplete in zsh into the current shell

# gwq (Git Worktree Manager)
if command -v gwq &> /dev/null; then
    source <(gwq completion zsh)
fi

# zsh-autosuggestions (nix home-manager)
if [ -f "$HOME/.nix-profile/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$HOME/.nix-profile/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=5'
fi

alias vim=nvim
alias ls='ls -G'
alias grep='grep --color=auto'
alias diff='diff --color=auto'
alias tree='tree -C'
alias a="./a.out"
alias A="c++ A.cpp -std=c++17"
alias B="c++ B.cpp -std=c++17"
alias C="c++ C.cpp -std=c++17"
alias D="c++ D.cpp -std=c++17"
alias E="c++ E.cpp -std=c++17"
alias F="c++ F.cpp -std=c++17"
alias k=kubectl
compdef k=kubectl

# fzf history
function fzf-select-history() {
  local history selected

  history=$(history -nr 1 | awk '!a[$0]++')
  [[ -z "$history" ]] && return 0

  selected=$(print -r -- "$history" | fzf --tiebreak=index --query "$LBUFFER")
  if [[ -n "$selected" ]]; then
    BUFFER="${selected//\\n/$'\n'}"
    CURSOR=$#BUFFER
  fi
  zle reset-prompt
}
zle -N fzf-select-history
bindkey '^@' fzf-select-history


# fzf + ghq
function fzf-src() {
  local list selected_dir

  list=$(ghq list -p)
  [[ -z "$list" ]] && return 0

  selected_dir=$(print -r -- "$list" | fzf --query "$LBUFFER")
  [[ -n "$selected_dir" ]] && {
    BUFFER="cd ${selected_dir}"
    zle accept-line
  }
  zle clear-screen
}
zle -N fzf-src
bindkey '^[' fzf-src


# fzf + ghq + hub
function fzf-src-hub() {
  local list selected_dir

  list=$(ghq list)
  [[ -z "$list" ]] && return 0

  selected_dir=$(print -r -- "$list" | fzf --query "$LBUFFER" | cut -d "/" -f 2,3)
  [[ -n "$selected_dir" ]] && {
    BUFFER="gh repo view --web ${selected_dir}"
    zle accept-line
  }
  zle clear-screen
}
zle -N fzf-src-hub
bindkey '^]' fzf-src-hub


# fzf + git branch (ブランチ選択してcheckout)
function fzf-git-branch() {
  local branches selected

  branches=$(git branch --format='%(refname:short)' 2>/dev/null)
  [[ -z "$branches" ]] && return 0

  selected=$(print -r -- "$branches" | fzf --query "$LBUFFER")
  [[ -n "$selected" ]] && {
    BUFFER="git checkout ${selected}"
    zle accept-line
  }
  zle clear-screen
}
zle -N fzf-git-branch
bindkey '^g' fzf-git-branch


# fzf + git branch delete (ブランチ選択して削除、Tab複数選択可)
function fzf-git-branch-delete() {
  local branches selected

  branches=$(git branch --format='%(refname:short)' 2>/dev/null)
  [[ -z "$branches" ]] && return 0

  selected=$(print -r -- "$branches" | fzf -m --query "$LBUFFER" | tr '\n' ' ')
  [[ -n "$selected" ]] && {
    BUFFER="git branch -d ${selected}"
    zle accept-line
  }
  zle clear-screen
}
zle -N fzf-git-branch-delete
bindkey '^x' fzf-git-branch-delete


# fzf + gwq (worktree選択してcd)
function fzf-gwq() {
  local list selected

  # パスに/worktrees/が含まれないものがghqで管理している元リポジトリ
  list=$(gwq list --json | jq -r '.[] | (if (.path | contains("/worktrees/")) then "  " else "● " end) + .branch + "\t" + .path')
  [[ -z "$list" ]] && return 0

  selected=$(print -r -- "$list" | fzf --query "$LBUFFER" --with-nth=1 --delimiter='\t')
  [[ -n "$selected" ]] && {
    local selected_dir=$(echo "$selected" | cut -f2)
    BUFFER="cd ${selected_dir}"
    zle accept-line
  }
  zle clear-screen
}
zle -N fzf-gwq
bindkey '^\' fzf-gwq


# fzf + Claude Code session
# 開いているセッション(●)はそのWezTermペインへ移動、閉じたセッションはそのディレクトリで再開
function fzf-claude-session() {
  local f j cwd title list selected pid sid tty pane panes mark
  local -A pane_of
  zmodload -F zsh/stat b:zstat
  zmodload zsh/datetime

  # 起動中のセッション: ~/.claude/sessions/<pid>.json の pid → tty → WezTerm のペイン
  panes=$(wezterm cli list --format json 2>/dev/null)
  for j in ~/.claude/sessions/*.json(N); do
    read pid sid <<< "$(jq -r '"\(.pid) \(.sessionId)"' "$j")"
    tty=${$(ps -o tty= -p "$pid" 2>/dev/null)// /}
    [[ -z "$tty" ]] && continue
    pane=$(jq -r --arg t "/dev/$tty" '.[] | select(.tty_name == $t) | .pane_id' <<< "$panes" 2>/dev/null)
    [[ -n "$pane" ]] && pane_of[$sid]=$pane
  done

  # 新しい順。表示列: 印 日時 リポジトリ タイトル / 隠し列: cwd セッションID ファイル ペインID
  for f in ~/.claude/projects/*/*.jsonl(N.om); do
    cwd=$(grep -m1 -o '"cwd":"[^"]*"' "$f" | cut -d'"' -f4)
    [[ -d "$cwd" ]] || continue
    title=$(rg -F '"type":"ai-title"' "$f" | tail -1 | jq -r '.aiTitle')
    [[ -z "$title" ]] && title=$(rg -F '"type":"last-prompt"' "$f" | tail -1 | jq -r '.lastPrompt' | head -1)
    [[ -z "$title" ]] && continue
    pane=${pane_of[${f:t:r}]}
    [[ -n "$pane" ]] && mark="●" || mark=" "
    list+="${mark} $(strftime '%m/%d %H:%M' $(zstat +mtime "$f"))  ${cwd:t}  ${title}"$'\t'"${cwd}"$'\t'"${f:t:r}"$'\t'"${f}"$'\t'"${pane}"$'\n'
  done
  [[ -z "$list" ]] && return 0

  selected=$(print -rn -- "$list" | fzf --query "$LBUFFER" --with-nth=1 --delimiter='\t' \
    --preview "jq -r 'select(.type==\"user\" and (.message.content|type)==\"string\" and (.isMeta|not)) | \"> \" + .message.content' {4} | grep -v '^> <'" \
    --preview-window=down:50%:wrap)
  [[ -z "$selected" ]] && { zle reset-prompt; return 0 }

  pane=$(echo "$selected" | cut -f5)
  if [[ -n "$pane" ]]; then
    wezterm cli activate-pane --pane-id "$pane"
    zle reset-prompt
  else
    BUFFER="cd ${(q)$(echo "$selected" | cut -f2)} && claude --resume $(echo "$selected" | cut -f3)"
    zle accept-line
    zle clear-screen
  fi
}
zle -N fzf-claude-session
bindkey '^o' fzf-claude-session


[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
export FZF_DEFAULT_COMMAND='rg --files --hidden --glob "!.git"'
export FZF_DEFAULT_OPTS='--height 40% --reverse --border'

fvim() {
  files=$(git ls-files) &&
  selected_files=$(echo "$files" | fzf -m --preview 'head -100 {}') &&
  vim $selected_files
}

function ide() {
    tmux send-keys -R
    tmux split-window -v -p 15
    tmux select-pane -U
    tmux split-window -h
    tmux select-pane -R
}
alias ide=ide
alias e=exit

# tmux auto-start disabled
# if [ $SHLVL = 1 ]; then
#   tmux
# fi
export XDG_CONFIG_HOME=$HOME/.config

# LM Studio CLI
export PATH="$PATH:$HOME/.lmstudio/bin"

# The next line updates PATH for the Google Cloud SDK.
if [ -f "$HOME/Downloads/google-cloud-sdk/path.zsh.inc" ]; then . "$HOME/Downloads/google-cloud-sdk/path.zsh.inc"; fi

# The next line enables shell command completion for gcloud.
if [ -f "$HOME/Downloads/google-cloud-sdk/completion.zsh.inc" ]; then . "$HOME/Downloads/google-cloud-sdk/completion.zsh.inc"; fi
