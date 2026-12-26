# If you come from bash you might have to change your $PATH.
export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH

# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"
export ESLINT_USE_FLAT_CONFIG=false

export SWAY_SCREENSHOT_DIR=$HOME/Pictures/screenshots

ZSH_THEME="robbyrussell"

plugins=(git zsh-syntax-highlighting zsh-autosuggestions)

alias cls=clear
# alias vim=nvim
alias hx=helix
alias vim=nvim

# Bind widgets once, not before every prompt: re-binding delayed the prompt ~9ms after each
# command, long enough for kitty to draw a frame without it
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
source $ZSH/oh-my-zsh.sh

# git-account: pick which GitHub account git uses in this shell
source ~/.config/zsh/git-account.zsh
source ~/.config/zsh/git-extras.zsh

# Extra prompt bits: each one only shows up when it has something to say.
export VIRTUAL_ENV_DISABLE_PROMPT=1   # venv's activate won't prepend its own "(venv)"
prompt_ssh_info() {      # user@host, only when logged in over SSH
  [[ -n $SSH_CONNECTION ]] && echo "%{$fg_bold[yellow]%}%n@%m%{$reset_color%} "
}
prompt_venv_info() {     # active Python virtualenv
  [[ -n $VIRTUAL_ENV ]] && echo "%{$fg[blue]%}(${VIRTUAL_ENV:t})%{$reset_color%} "
}
prompt_jobs_info='%(1j.%{$fg[magenta]%}✦%j%{$reset_color%} .)'   # background/suspended jobs

PROMPT='$(prompt_ssh_info)%{$fg[cyan]%}%c%{$reset_color%} $(git_prompt_info)$(git_account_prompt_info)$(prompt_venv_info)'"$prompt_jobs_info"'
%(?:%{$fg_bold[green]%}❯ :%{$fg_bold[red]%}❯ )%{$reset_color%}'


source ~/.config/fzf/theme.sh


export PATH=$PATH:$HOME/.spicetify

export NVM_DIR="$HOME/.nvm"
# Put default node on PATH instantly (no nvm.sh load)
[ -s "$NVM_DIR/alias/default" ] && _nvm_default=$(ls -d "$NVM_DIR"/versions/node/v$(cat "$NVM_DIR/alias/default" 2>/dev/null)* 2>/dev/null | tail -1)
[ -n "$_nvm_default" ] && export PATH="$_nvm_default/bin:$PATH"
unset _nvm_default
# Load the real nvm only when you first run it
nvm() {
  unset -f nvm
  [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
  [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
  nvm "$@"
}

# man pages: open in neovim for syntax highlighting
export MANPAGER="nvim +Man!"

# trovedev (added by the trovedev installer)
[ -f "$HOME/.trovedev/env" ] && . "$HOME/.trovedev/env"

# Rosé Pine: Qt apps (Okular, ...) use the Kvantum theme in ~/.config/Kvantum.
# sway is started from this shell, so apps launched from sway inherit it.
export QT_STYLE_OVERRIDE=kvantum
# Qt apps take their font (and icons) from the GTK settings.
export QT_QPA_PLATFORMTHEME=gtk3

# Rosé Pine colors for the Linux TTY (https://github.com/rose-pine/linux-tty)
if [ "$TERM" = "linux" ]; then
  printf '\033]P0191724\033]P1eb6f92\033]P231748f\033]P3f6c177\033]P49ccfd8\033]P5c4a7e7\033]P6ebbcba\033]P7e0def4'
  printf '\033]P86e6a86\033]P9eb6f92\033]PA31748f\033]PBf6c177\033]PC9ccfd8\033]PDc4a7e7\033]PEebbcba\033]PFe0def4'
  clear
fi
