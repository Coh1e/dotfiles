@echo off
chcp 65001 >nul

set "CLINK_PROFILE=%XDG_STATE_HOME%\clink"
set "CLINK_SETTINGS=%XDG_CONFIG_HOME%\clink"
set "CLINK_INPUTRC=%CLINK_SETTINGS%"

fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"
clink inject --quiet --profile "%CLINK_PROFILE%" --scripts "%CLINK_SETTINGS%\scripts"
