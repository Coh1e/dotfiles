@echo off

rem Console UTF-8: fd/fzf/rg emit UTF-8, and file previews must not mojibake
chcp 65001 >nul

rem XDG / Clink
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
set "FZF_CTRL_T_OPTS=--preview "%XDG_CONFIG_HOME%\clink\bin\preview.cmd {}""
set "FZF_ALT_C_OPTS=--preview "%XDG_CONFIG_HOME%\clink\bin\preview.cmd {}""

rem helper scripts callable by name in recipes (preview.cmd, cheatsheet.cmd)
set "PATH=%PATH%;%XDG_CONFIG_HOME%\clink\bin"

rem bat: same palette as nvim
set "BAT_THEME=gruvbox-dark"

rem Aliases (doskey macros in aliases.txt): ls, cat, ?
rem ? prints clink/cheatsheet.md; Ctrl+T / Alt+C get preview.cmd via FZF_*_OPTS above.
doskey /macrofile="%XDG_CONFIG_HOME%\clink\aliases.txt"

rem fastfetch
fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"

rem Clink
clink inject --quiet --profile "%CLINK_PROFILE%" --scripts "%XDG_CONFIG_HOME%\clink\scripts"
