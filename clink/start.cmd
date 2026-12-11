@echo off

rem ===========================================================================
rem  Entry point:  cmd.exe /d /k "%USERPROFILE%\.config\clink\start.cmd"
rem
rem  KEEP THIS FILE PURE ASCII.  cmd.exe decodes a batch file with whatever
rem  console codepage is active at that moment, so the "chcp 65001" below plus
rem  a single non-ASCII byte (a Chinese comment, for example) desyncs the batch
rem  parser: it loses its line position and starts executing half lines, e.g.
rem      '?garbage' is not recognized as an internal or external command
rem  Write comments in English here; Chinese notes belong in README.md.
rem ===========================================================================

rem Console UTF-8: fd/fzf/rg emit UTF-8, and previews must not mojibake.
chcp 65001 >nul

rem XDG / Clink.  CLINK_SETTINGS and CLINK_INPUTRC are *directories*:
rem Clink looks for "clink_settings" resp. ".inputrc"/"_inputrc" inside them.
set "CLINK_PROFILE=%XDG_STATE_HOME%\clink"
set "CLINK_SETTINGS=%XDG_CONFIG_HOME%\clink"
set "CLINK_INPUTRC=%XDG_CONFIG_HOME%\clink"

rem zoxide
set "_ZO_DATA_DIR=%XDG_DATA_HOME%\zoxide"

rem fzf + fd
set "FZF_DEFAULT_OPTS=--height=70%% --layout=reverse --border=rounded --info=inline --cycle --preview-window=right,55%%,border-left,wrap --bind "ctrl-/:toggle-preview""
set "FZF_DEFAULT_COMMAND=fd --type f --hidden --exclude .git --exclude node_modules"
set "FZF_CTRL_T_COMMAND=fd --type f --hidden --exclude .git --exclude node_modules"
set "FZF_ALT_C_COMMAND=fd --type d --hidden --exclude .git --exclude node_modules"
set "FZF_CTRL_T_OPTS=--preview "preview.cmd {}""
set "FZF_ALT_C_OPTS=--preview "preview.cmd {}""

rem bat: use the terminal's own 16 colours so it matches nvim; pick a fixed
rem theme instead (bat --list-themes) if you ever want one.
set "BAT_THEME=ansi"

rem Aliases (doskey macros).  Everything else is an explicit command; the
rem helper scripts live in ~/.local/bin (local/bin in this repo), which is
rem already on PATH, so no PATH munging is needed here.
doskey ls=fd --max-depth 1 --color=always $*
doskey cat=type $*

rem fastfetch
fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"

rem Clink
clink inject --quiet --profile "%CLINK_PROFILE%" --scripts "%XDG_CONFIG_HOME%\clink\scripts"
