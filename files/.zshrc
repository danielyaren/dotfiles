typeset -U path PATH

export PATH="$HOME/.rd/bin:$PATH"
export PATH="$HOME/.local/bin:$PATH"

export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac

export EDITOR='emacsclient -t -a ""'
export VISUAL='emacsclient -c -a ""'

HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt SHARE_HISTORY

zstyle ':completion:*' menu no
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate zsh)"
fi

if command -v sheldon >/dev/null 2>&1; then
  eval "$(sheldon source)"
fi

if command -v fzf >/dev/null 2>&1; then
  source <(fzf --zsh)
fi

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

alias ls='ls -1AG'

dired() {
  emacsclient -n -c -a "" "${1:-.}"
}

magit() {
  local dir="${${1:-$PWD}:a}"
  emacsclient -n -c -u -a "" -e "(magit-status \"${${dir//\\/\\\\}//\"/\\\"}\")"
}

[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
