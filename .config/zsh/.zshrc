if [ -z "${ZSH_VERSION:-}" ]; then
  echo ".zshrc is zsh-only; start zsh before sourcing it." >&2
  return 0 2>/dev/null || exit 0
fi

# Enable colors and change prompt:
autoload -U colors && colors

# Enable local overrides for zsh configuration
if [[ -s $ZDOTDIR/.zshrc.local ]]; then
  source $ZDOTDIR/.zshrc.local
fi

# BUG: Not working
# Add all files in ~/.zsh as autoloaded functions fpath=($ZDOTDIR $fpath)
# autoload $(ls $ZDOTDIR)

# Different useful things making Zsh more powerful
autoload -U zmv

setopt extended_glob
# extended_glob makes # a glob operator, which breaks flake refs like nixpkgs#hello
alias nix='noglob nix'

# The following lines were added by compinstall
zstyle ':completion:*' completer _complete _ignored
zstyle ':completion:*' list-colors ''
zstyle ':completion:*' list-prompt '%SAt %p: Hit TAB for more, or the character to insert%s'
zstyle ':completion:*' matcher-list 'r:|[._-]=* r:|=*'
zstyle ':completion:*' menu select=1
zstyle ':completion:*' select-prompt '%SScrolling active: current selection at %p%s'
zstyle :compinstall filename '$ZDOTDIR/.zshrc'
fpath=(/usr/local/share/zsh-completions $fpath)
# macOS: Homebrew's completions, like /usr/share/zsh/site-functions on Linux
[[ -n $HOMEBREW_PREFIX ]] && fpath=($HOMEBREW_PREFIX/share/zsh/site-functions $fpath)
# Completions for the flake's tools (gh, kubectl, az...), both OSes
fpath=($HOME/.nix-profile/share/zsh/site-functions $fpath)
# asdf completions go in before the single compinit; a second compinit with a
# different fpath rewrites the dump on every shell start
fpath=(${ASDF_DATA_DIR:-$HOME/.asdf}/completions $fpath)

autoload -Uz compinit
compinit -u
# End of lines added by compinstall

# Support TAB/TAB/TAB for repeated autocompletion
zmodload zsh/complist
bindkey -M menuselect '^I' accept-and-infer-next-history

# Workaround for zsh 5.2 release
autoload +X VCS_INFO_nvcsformats
functions[VCS_INFO_nvcsformats]=${functions[VCS_INFO_nvcsformats]/local -a msgs/}
# # Lines for vcs_info prompt configuration
zstyle ':vcs_info:*' check-for-changes true
zstyle ':vcs_info:*' stagedstr '%{%F{#7dcfff}%B%}●%{%b%f%}'
zstyle ':vcs_info:*' unstagedstr '%{%F{#f7768e}%B%}●%{%b%f%}'
zstyle ':vcs_info:*' formats '%{%F{cyan}%}%45<…<%R%<</%{%f%}%{%F{#9d7cd8}%}(%25>…>%b%<<)%{%f%}%{%F{cyan}%}%S%{%f%}%c%u'
zstyle ':vcs_info:*' actionformats '%{%F{cyan}%}%45<…<%R%<</%{%f%}%{%F{red}%}(%a|%m)%{%f%}%{%F{cyan}%}%S%{%f%}%c%u'
zstyle ':vcs_info:*' nvcsformats '%{%F{cyan}%}%~%{%f%}'
zstyle ':vcs_info:git:*' patch-format '%10>…>%p%<< (%n applied)'
zstyle ':vcs_info:*+set-message:*' hooks home-path
function +vi-home-path() {
  # Replace $HOME with ~
  hook_com[base]="$(echo ${hook_com[base]} | sed "s/${HOME:gs/\//\\\//}/~/")"
}
zstyle ':vcs_info:git+post-backend:*' hooks git-remote-staged
function +vi-git-remote-staged() {
  # Show "unstaged" when changes are not staged or not committed
  # Show "staged" when last committed is not pushed
  #
  # See original VCS_INFO_get_data_git for implementation details

  # Set "unstaged" when git reports either staged or unstaged changes
  if ((gitstaged || gitunstaged)); then
    gitunstaged=1
  fi

  # Set "staged" when current HEAD is not present in the remote branch
  if ((querystaged)) &&
    [[ "$(${vcs_comm[cmd]} rev-parse --is-inside-work-tree 2>/dev/null)" == 'true' ]]; then
    # Default: off - these are potentially expensive on big repositories
    if ${vcs_comm[cmd]} rev-parse --quiet --verify HEAD &>/dev/null; then
      gitstaged=1
      if ${vcs_comm[cmd]} status --branch --short | head -n1 | grep -v ahead >/dev/null; then
        gitstaged=
      fi
    fi
  fi

  hook_com[staged]=$gitstaged
  hook_com[unstaged]=$gitunstaged
}
autoload -Uz vcs_info
function precmd() { vcs_info; }
# `nix develop` / `nix shell` open zsh instead of plain bash
(( $+commands[nix-your-shell] )) && source <(nix-your-shell zsh)
setopt prompt_subst
# Prompt colours, used by the normal prompt and the nix one below.
# Keep one palette uncommented. Hex colours are Tokyo Night Storm (the
# terminal theme); plain names use the terminal's own 16 colours.
#   user/host: user@host   frame: ╭─[ ]─ lines (nix only)
#   accent: λ              tag: nix sign + flake name (nix only)
# λ is always purple (Tokyo Night #bb9af7); user and host always differ.
# Default: terminal's own blue user, red host
# c_user=blue c_host=red c_frame=default c_accent='#bb9af7' c_tag=blue c_err=red
# A) Blue user@host (white @), grey frame
c_user='#7aa2f7' c_host='#7aa2f7' c_frame='#565f89' c_accent='#bb9af7' c_tag='#7aa2f7' c_err='#f7768e'
# B) Cyan user, blue host, grey frame
# c_user='#7dcfff' c_host='#7aa2f7' c_frame='#565f89' c_accent='#bb9af7' c_tag='#7aa2f7' c_err='#f7768e'
# C) Deep purple user, blue host, grey frame
# c_user='#9d7cd8' c_host='#7aa2f7' c_frame='#565f89' c_accent='#bb9af7' c_tag='#7aa2f7' c_err='#f7768e'

# Normal prompt: the nix layout 2 frame without the nix tag
#   ╭─[user@host]─[~/path (branch)]
#   ╰─λ
PROMPT='%(?..%F{$c_err}%?%f )%F{$c_frame}╭─[%f%F{$c_user}%n%f@%F{$c_host}%m%F{$c_frame}]─[%f${vcs_info_msg_0_}%F{$c_frame}]%f'$'\n''%F{$c_frame}╰─%f%F{$c_accent}%Bλ%b%f '
# Old one-line prompt:  user@host:~/path (branch) λ>
# PROMPT='%(?..%F{$c_err}%?%f )%F{$c_user}%n%f@%F{$c_host}%m%f:${vcs_info_msg_0_}%B %F{$c_accent}λ%(!.#.>)%b%f%E '

# Inside `nix develop` or `nix shell` (its packages put /nix/store on PATH)
# the prompt switches to one of these layouts. Keep one uncommented.
if [[ -n $IN_NIX_SHELL || $PATH == */nix/store/* ]]; then
  # Name beside the nix sign: the dev shell's name (mkShell { name = ...; }),
  # else the folder `nix develop` ran in; `nix shell` has no flake, so "shell"
  _nix_name=${name%-env}
  [[ -z $_nix_name || $_nix_name == nix-shell ]] && _nix_name=${PWD:t}
  [[ -z $IN_NIX_SHELL ]] && _nix_name=shell

  # 1) Powerline blocks:   nix · name  ~/path (branch)  λ
  # PROMPT='%(?..%F{$c_err}%?%f )%K{$c_tag}%F{black}%B  nix${_nix_name:+ · $_nix_name} %b%f%k%F{$c_tag}%K{236}%f ${vcs_info_msg_0_} %k%F{236}%f %F{$c_accent}%Bλ%b%f '

  # 2) Two-line frame:  ╭─[ nix · name]─[user@host]─[~/path (branch)]
  #                     ╰─λ
  PROMPT='%(?..%F{$c_err}%?%f )%F{$c_frame}╭─[%f%F{$c_tag}%B nix${_nix_name:+ · $_nix_name}%b%F{$c_frame}]─[%f%F{$c_user}%n%f@%F{$c_host}%m%F{$c_frame}]─[%f${vcs_info_msg_0_}%F{$c_frame}]%f'$'\n''%F{$c_frame}╰─%f%F{$c_accent}%Bλ%b%f '

  # 3) One line + tag:  [ nix · name] user@host ~/path (branch) ❯
  # PROMPT='%(?..%F{$c_err}%?%f )%F{$c_tag}%B[ nix${_nix_name:+ · $_nix_name}]%b%f %F{$c_user}%n%f@%F{$c_host}%m%f ${vcs_info_msg_0_} %F{$c_accent}%B❯%b%f '

  # 4) Minimal snowflake:  ❄ nix · name ~/path (branch) ❯
  # PROMPT='%(?..%F{$c_err}%?%f )%F{$c_tag}%B❄ nix${_nix_name:+ · $_nix_name}%b%f ${vcs_info_msg_0_} %F{$c_accent}%B❯%b%f '
fi
# End of lines for vcs_info prompt configuration

autoload -U edit-command-line
zle -N edit-command-line
bindkey '^Xe' edit-command-line
bindkey '^ ' edit-command-line

# History in cache directory:
HISTSIZE=1000000
SAVEHIST=1000000
HISTFILE=~/.cache/zsh/history

# Basic auto/tab complete (compinit already run above):
zstyle ':completion:*' menu select
_comp_options+=(globdots) # Include hidden files.

# vi mode
bindkey -v
export KEYTIMEOUT=1

# Use vim keys in tab complete menu:
bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -v '^?' backward-delete-char

# Change cursor shape for different vi modes.
function zle-keymap-select {
  if [[ ${KEYMAP} == vicmd ]] ||
    [[ $1 == 'block' ]]; then
    echo -ne '\e[1 q'
  elif [[ ${KEYMAP} == main ]] ||
    [[ ${KEYMAP} == viins ]] ||
    [[ ${KEYMAP} == '' ]] ||
    [[ $1 == 'beam' ]]; then
    echo -ne '\e[5 q'
  fi
}

zle -N zle-keymap-select
zle-line-init() {
  zle -K viins # initiate `vi insert` as keymap (can be removed if `bindkey -V` has been set elsewhere)
  echo -ne "\e[5 q"
}
zle -N zle-line-init
echo -ne '\e[5 q'                # Use beam shape cursor on startup.
preexec() { echo -ne '\e[5 q'; } # Use beam shape cursor for each new prompt.

# Use lf to switch directories and bind it to ctrl-o
# lfcd () {
#     tmp="$(mktemp)"
#     lf -last-dir-path="$tmp" "$@"
#     if [ -f "$tmp" ]; then
#         dir="$(cat "$tmp")"
#         rm -f "$tmp"
#         [ -d "$dir" ] && [ "$dir" != "$(pwd)" ] && cd "$dir"
#     fi
# }
# bindkey -s '^o' 'lfcd\n'

# Edit line in vim with ctrl-e:
autoload edit-command-line
zle -N edit-command-line
bindkey '^e' edit-command-line

# Load aliases and shortcuts if existent.
# [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/shortcutrc" ] && source "${XDG_CONFIG_HOME:-$HOME/.config}/shortcutrc"
[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/aliasrc" ] && source "${XDG_CONFIG_HOME:-$HOME/.config}/aliasrc"
# [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/zshnameddirrc" ] && source "${XDG_CONFIG_HOME:-$HOME/.config}/zshnameddirrc"

[ -f $HOME/dotfiles/functions.sh ] && . $HOME/dotfiles/functions.sh
# Tokens/keys: kept in $HOME, outside the public dotfiles repo
[ -f "$HOME/.secrets.zsh" ] && . "$HOME/.secrets.zsh"

# export DOTNET_ROOT="$HOME/.dotnet"
# export PATH="$DOTNET_ROOT:$PATH"

# Enabling cache for the completions for zsh
zstyle ':completion::complete:*' use-cache 1

bindkey "^r" history-incremental-search-backward

export GTK_IM_MODULE=ibus
export XMODIFIERS=@im=ibus
export QT_IM_MODULE=ibus
# ibus-daemon -drx

[[ $OSTYPE == darwin* ]] || export GOPASS_CLIPBOARD_COPY_CMD="$HOME/.local/bin/xclip"
[ -f "${GHCUP_INSTALL_BASE_PREFIX:=$HOME}/.ghcup/env" ] && source "${GHCUP_INSTALL_BASE_PREFIX:=$HOME}/.ghcup/env"

# Custom unstable & env specific alias
[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/custom_alias" ] && source "${XDG_CONFIG_HOME:-$HOME/.config}/custom_alias"

# zpm: use an existing ~/.zpm install, otherwise clone into XDG_DATA_HOME
zpm_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins/@zpm"
[[ -r "$HOME/.zpm/zpm.zsh" ]] && zpm_dir="$HOME/.zpm"
if [[ ! -r "$zpm_dir/zpm.zsh" ]]; then
  git clone --recursive https://github.com/zpm-zsh/zpm "$zpm_dir"
fi

if [[ -r "$zpm_dir/zpm.zsh" ]]; then
  source "$zpm_dir/zpm.zsh"
  # Or source our zshrc
  # source "$zpm_dir/zshrc"
  # zpm plugins
  zpm load zpm-zsh/bookmarks
  zpm load zpm-zsh/ls
fi
unset zpm_dir

# THIS MUST BE AT THE END OF THE FILE FOR SDKMAN TO WORK!!!
export SDKMAN_DIR="$HOME/.sdkman"
[[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && source "$HOME/.sdkman/bin/sdkman-init.sh"

# enable completion for kubectl
[[ -f "$HOME/.config/zsh/kubectl_complete" ]] && source "$HOME/.config/zsh/kubectl_complete"

# bash-style completions below (terraform, aws) need bashcompinit
autoload -Uz bashcompinit && bashcompinit

# Terraform autocompletion
command -v terraform >/dev/null 2>&1 && complete -o nospace -C "$(command -v terraform)" terraform

# aws autocompletion
command -v aws_completer >/dev/null 2>&1 && complete -C "$(command -v aws_completer)" aws

# asdf
if command -v asdf >/dev/null 2>&1; then
  export ASDF_DATA_DIR="$HOME/.asdf"
  export PATH="$ASDF_DATA_DIR/shims:$PATH"
  # completions: added to fpath before compinit at the top
fi

# Send a command to the running ASF service through its IPC API
asfc() { curl -s -X POST http://localhost:1242/Api/Command -H 'Content-Type: application/json' -d "{\"Command\":\"$*\"}" | jq -r .Result; }
# Farm only the given Steam app ID: clear the ASF queue, add it, resume
asffarm() {
  local q=$(asfc fq main | sed 's/^<main> //')
  [[ $q == *empty* ]] || asfc fqrm main "${q// /}"
  asfc fqadd main "$1" && asfc resume main
}

# Syntax highlighting goes last so it wraps every widget defined above
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[path]='fg=cyan,bold'
ZSH_HIGHLIGHT_STYLES[path_prefix]='fg=cyan'
ZSH_HIGHLIGHT_STYLES[redirection]='fg=cyan,bold'
ZSH_HIGHLIGHT_STYLES[dollar-double-quoted-argument]='fg=magenta,bold'
for f in /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  ${HOMEBREW_PREFIX:-/opt/homebrew}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
  [[ -r $f ]] && {
    source "$f"
    break
  }
done
unset f

# opencode
export PATH=/home/angron/.opencode/bin:$PATH
