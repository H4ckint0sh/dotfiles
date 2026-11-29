#!/usr/bin/env zsh

# ~/.zshrc - Optimized ZSH Configuration with Zinit
# ================================================

# Remember where the shell started, but never inside zinit's plugin folders
typeset -g ZSH_START_PWD="$PWD"
[[ $ZSH_START_PWD == ${XDG_DATA_HOME:-$HOME/.local/share}/zinit/* ]] && ZSH_START_PWD=$HOME

# ================================
# Performance Optimization
# ================================
# Enable profiling (uncomment to debug slow startup)
# zmodload zsh/zprof

# Compile zcompdump for faster startup
if [[ -f ~/.zcompdump && ! -f ~/.zcompdump.zwc ]]; then
  zcompile ~/.zcompdump
fi

# ================================
# Zinit Installation & Setup
# ================================
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

# Download Zinit, if it's not there yet
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

# Source/Load zinit
source "${ZINIT_HOME}/zinit.zsh"

# ================================
# ZSH Options & Settings
# ================================

# History Configuration
HISTFILE=~/.zsh_history
HISTSIZE=100000000000
SAVEHIST=$HISTSIZE
setopt EXTENDED_HISTORY APPEND_HISTORY HIST_EXPIRE_DUPS_FIRST
setopt HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_FIND_NO_DUPS
setopt HIST_IGNORE_SPACE HIST_SAVE_NO_DUPS HIST_REDUCE_BLANKS
setopt HIST_VERIFY SHARE_HISTORY INC_APPEND_HISTORY

# zsh equivalent of bash's HISTIGNORE
zshaddhistory() {
  local line=${1%%$'\n'}
  [[ $line == ('rm -rf'*|ls|echo|ll|gallery-dl|c) ]] && return 1
  return 0
}

# ================================
# Environment Variables
# ================================
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-nvim}"
export BAT_CONFIG_PATH="$HOME/.config/bat/config"
export BAT_THEME="Nord"
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"

# ================================
# PATH Configuration (Optimized)
# ================================

# Core paths
typeset -U path  # Keep PATH unique
path=(
    "$HOME/.local/bin"
    "$HOME/bin"
    "/opt/homebrew/bin"
    "/opt/homebrew/sbin"
    "/usr/local/bin"
    "$HOME/.node/bin"
    "$HOME/.dotnet/tools"
    "$HOME/.cargo/bin"
    "$HOME/.yarn/bin"
    "$HOME/.config/yarn/global/node_modules/.bin"
    "$HOME/Library/pnpm"
    $path
)

# Rex terminals: keep the matching `rex` command first on PATH
if [[ -n "$REX_BIN_DIR" ]]; then
    path=("$REX_BIN_DIR" $path)
fi
# Rex sets only REX_BLOCK in its terminals; look up the session for the
# hooks below and for scripts (update, rex-session-init, rex-cht).
if [[ -n "$REX_BLOCK" && -z "$REX_SESSION" ]] && (( $+commands[rex] )); then
    export REX_SESSION=$(rex block inspect "$REX_BLOCK" --json 2>/dev/null | jq -r '.session_id // empty')
    [[ -n "$REX_SESSION" ]] || unset REX_SESSION
fi

# Rex: name the session after its project folder (git root, else the
# directory), e.g. ~/projects/alijan -> "alijan". Only renames sessions that
# still have Rex's generated name (like "quiet-cedar") or are still named
# after $HOME, so names you set yourself are kept.
_rex_name_session() {
    [[ -n "$REX_SESSION" ]] && (( $+commands[rex] )) || return
    local mark="$HOME/.cache/rex/session-names/${REX_SESSION#session:}"
    local home=${HOME:t}
    [[ -f $mark && "$(<$mark)" != "$home" ]] && return  # already named after a project
    local label
    label=$(rex session inspect "$REX_SESSION" --json 2>/dev/null | jq -r '.label // empty') || return
    [[ -n $label ]] || return
    if [[ $label != "$home" && ! ( ! -f $mark && $label =~ '^[a-z]+-[a-z]+$' ) ]]; then
        return  # named by you, or by cmd+ctrl+n
    fi
    local dir name
    dir=$(git rev-parse --show-toplevel 2>/dev/null) || dir=$PWD
    name=${dir:t}
    [[ $dir == "$HOME" ]] && name=$home
    [[ $name == "$label" ]] || rex session rename "$REX_SESSION" "$name" >/dev/null 2>&1
    mkdir -p "${mark:h}" && print -r -- "$name" >| "$mark"
}
if [[ -n "$REX_SESSION" ]]; then
    autoload -Uz add-zsh-hook
    add-zsh-hook chpwd _rex_name_session
    _rex_name_session
fi

export PNPM_HOME="$HOME/Library/pnpm"

# ================================
# Homebrew Completion Setup
# ================================
if type brew &>/dev/null; then
    FPATH="$(brew --prefix)/share/zsh/site-functions:${FPATH}"
fi

# ================================
# Zinit Plugin Loading (Optimized)
# ================================

# Initialize completion system
autoload -Uz compinit

# Simple optimization: use cached completions if available
if [[ -f ~/.zcompdump ]]; then
    compinit -i -C
else
    compinit -i
fi

# Load zsh-vi-mode
zinit ice lucid depth=1
zinit light jeffreytse/zsh-vi-mode
bindkey -v  # Enable vi keybindings

# FZF Tab - Lazy load
zinit ice lucid wait"0"
zinit light Aloxaf/fzf-tab

# Oh My Posh
eval "$(oh-my-posh init zsh --config ~/.config/ohmyposh/config.toml)"

# FNM (switches on cd; prompts to install a missing .nvmrc version)
autoload -Uz add-zsh-hook
eval "$(fnm env --version-file-strategy=recursive --shell zsh)"
_fnm_autoload_hook() { fnm use --silent-if-unchanged }
add-zsh-hook chpwd _fnm_autoload_hook

# Syntax highlighting (deferred)
zinit ice lucid wait"0" atinit"zpcompinit; zpcdreplay"
zinit light zdharma-continuum/fast-syntax-highlighting
zle_highlight=('paste:none')

# FZF - Lazy load with precompiled resources
zinit ice as"command" from"gh-r" lucid \
    compile"shell/{completion,key-bindings}.zsh" wait"1"
zinit light junegunn/fzf

# Zoxide - Lazy load with precompiled initialization
zinit ice as"command" from"gh-r" lucid \
    atclone"./zoxide init --cmd cd zsh > init.zsh" src"init.zsh" compile"init.zsh" wait"1"
zinit light ajeetdsouza/zoxide

# Autosuggestions (deferred)
zinit ice lucid wait"2" atload"_zsh_autosuggest_start"
zinit light zsh-users/zsh-autosuggestions

# ================================
# Tool Configuration
# ================================

# FZF Configuration
export FZF_DEFAULT_OPTS="
    --height=40%
    --highlight-line
    --info=inline-right
    --ansi
    --layout=reverse
    --gutter ' '
    --color=fg:#616E88,fg+:#D8DEE9,bg:-1,bg+:-1
    --color=hl:#5E81AC,hl+:#81A1C1,info:#81A1C1
    --color=marker:#B48EAD,prompt:#B48EAD,spinner:#B48EAD
    --color=pointer:#D8DEE9,header:#D08770,border:#616E88
    --color=label:#D8DEE9,query:#E5E9F0"

# Autosuggestions configuration
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#616E88"
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# Vi-mode configuration
ZVM_VI_HIGHLIGHT_BACKGROUND="#3B4252"

# ================================
# Completion System Configuration
# ================================

# Completion styling
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path ~/.cache/zsh/completions

# FZF-tab styling
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:*' popup-min-size 80 10
zstyle ':fzf-tab:*' fzf-bindings 'tab:accept'
zstyle ':fzf-tab:*' fzf-flags --pointer '▶' --prompt ' ' --gutter ' ' --color=fg:#616E88,fg+:#D8DEE9,pointer:#D8DEE9,border:#616E88,prompt:#B48EAD,info:#D08770,hl:#5E81AC,hl+:#81A1C1,bg:-1,bg+:-1

# SSH completion
if [[ -r ~/.ssh/known_hosts ]]; then
    h=($(cat ~/.ssh/known_hosts | cut -f 1 -d ' ' | sed -e 's/,.*//g' | uniq))
    zstyle ':completion:*:(ssh|scp|rsync):*' hosts $h
fi

# ================================
# Key Bindings
# ================================
zvm_after_init() {
    # History search
    bindkey '^p' history-search-backward
    bindkey '^n' history-search-forward
    bindkey '^[w' kill-region
}

# ================================
# Useful Functions
# ================================

# 
fhf() {
  setopt localoptions extendedglob
  local selected
  selected=$(print -rl -- "${(@u)${(@Oa)${(@f)$(<~/.zsh_history)}#*: [0-9]##:[0-9]##;}}" | fzf --no-sort --query="$LBUFFER")
  if [[ -n "$selected" ]]; then
    LBUFFER="$selected"
  fi
  zle reset-prompt
}
zle -N fzf-history-file
bindkey '^R' fzf-history-file

# PR checkout function
prs() {
    GH_FORCE_TTY=100% gh pr list --limit 300 |
        fzf --ansi --preview 'GH_FORCE_TTY=100% gh pr view --comments {1}' \
            --preview-window 'down,70%' --header-lines 3 |
        awk '{print $1}' | xargs gh pr checkout
}

# spotDL: download URL/query from clipboard
spotdlclip() {
  local url
  url="$(pbpaste)"
  [[ -z "$url" ]] && { echo "Clipboard is empty"; return 1; }
  spotdl download "$url"
}

# ================================
# Load Custom Configuration
# ================================

# Load alias files
if [[ -d ~/.zsh-aliases ]]; then
    for config_file in ~/.zsh-aliases/*.zsh; do
        [[ -f "$config_file" ]] && source "$config_file"
    done
fi

# Local machine specific config
[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local

# ================================
# Compile Configuration for Speed
# ================================
# Compile .zshrc for faster loading
if [[ ! -f ~/.zshrc.zwc ]] || [[ ~/.zshrc -nt ~/.zshrc.zwc ]]; then
    zcompile ~/.zshrc &!
fi

# ================================
# Performance Optimization
# ================================
# Enable profiling (uncomment to debug slow startup)
# zprof

# ================================
# First Prompt: restore cwd + fnm
# ================================
# Restore the start directory, then let fnm pick (and offer to install)
# the version from .nvmrc. Runs before other prompt hooks so the first
# prompt already shows the right node version.
_restore_cwd_once() {
  add-zsh-hook -d precmd _restore_cwd_once
  if [[ $PWD != $ZSH_START_PWD ]]; then
    builtin cd -q "$ZSH_START_PWD" 2>/dev/null || builtin cd -q "$HOME"
  fi
  (( $+functions[_fnm_autoload_hook] )) && _fnm_autoload_hook
}
precmd_functions=(_restore_cwd_once $precmd_functions)

# pnpm
export PNPM_HOME='/Users/alijanadeli/Library/pnpm'
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

# Rex: a brand-new session (cmd+n) asks for a directory, then opens nvim there
# with a terminal split beside it.
# nvim for the editor pane of a Rex session layout: clear the screen and the
# scrollback first, so Rex has nothing to scroll and shows no scrollbar there.
# With no arguments it reopens the directory's nvim session if there is one
# (custom/session.lua saves it per directory as you work), so a project
# session you closed comes back as you left it.
nvim-pane() {
  printf '\e[H\e[2J\e[3J'
  local session="$HOME/.local/state/nvim/sessions/${PWD//\//%}.vim"
  if (( $# == 0 )) && [[ -r $session ]]; then
    nvim -S "${session//\%/\\%}"  # -S runs :source unescaped: % means the current file
  else
    nvim "$@"
  fi
}

# See ~/bin/rex-session-init.
if [[ -o interactive && -n "$REX_BLOCK" ]] && _rex_dir=$(rex-session-init); then
  ZSH_START_PWD="$_rex_dir"
  unset _rex_dir
  builtin cd -q "$ZSH_START_PWD" && nvim-pane
fi
