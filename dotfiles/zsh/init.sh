#!/usr/bin/env zsh
# Source this file from Zsh only, after any plugins that set key bindings.

if [[ $OSTYPE == darwin* ]]; then
    () {
        local prefix=${HOMEBREW_PREFIX:-}
        [[ -n $prefix ]] || prefix=$(command brew --prefix) || return 1
        local gnubin=$prefix/opt/coreutils/libexec/gnubin
        if [[ -x $gnubin/cp ]]; then
            path=("$gnubin" "${(@)path:#$gnubin}")
        else
            print -u2 'GNU coreutils missing. Install coreutils via Homebrew.'
        fi
    }
fi

alias trash='command send2trash'
function emacs {
    (( $# )) || set -- .
    command emacs "$@"
}

export BAT_THEME=ansi
export FZF_DEFAULT_OPTS='--height=70% --layout=reverse --border=rounded --info=inline --cycle --preview-window=right,55%,border-left,wrap --bind=ctrl-/:toggle-preview'
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git --exclude node_modules'
export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git --exclude node_modules'

# Resolve once at source time. The preview shell expands the quoted path after cd.
export WORKSTATION_PREVIEW=${${(%):-%x}:A:h}/preview.sh
export FZF_ALT_C_OPTS='--preview "sh \"$WORKSTATION_PREVIEW\" {}"'
# Prevent accepting a stale file while a directory list is loading.
export FZF_CTRL_T_OPTS="$FZF_ALT_C_OPTS --prompt 'file/ '
--bind 'enter:accept,double-click:accept,load:rebind(enter,double-click)'
--bind 'alt-d:unbind(enter,double-click)+clear-query+clear-multi+change-multi(0)+change-prompt(dir/ )+reload($FZF_ALT_C_COMMAND --path-separator /)'
--bind 'alt-z:unbind(enter,double-click)+clear-query+clear-multi+change-multi(0)+change-prompt(z/ )+reload(zoxide query -l)'"

source <(fzf --zsh)
eval "$(zoxide init zsh)"
