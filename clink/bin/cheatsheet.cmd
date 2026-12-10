@echo off
rem Print or filter clink/cheatsheet.md.  Bound to the "?" alias.
rem   ?           whole cheatsheet, bat-rendered markdown
rem   ? rg        only lines matching "rg" (+/- 1 line of context)
setlocal EnableExtensions
set "CS=%XDG_CONFIG_HOME%\clink\cheatsheet.md"
if not exist "%CS%" (
  echo cheatsheet: missing "%CS%"
  exit /b 1
)
if "%~1"=="" (
  bat --style=plain --paging=never --language=markdown --color=always "%CS%"
  exit /b 0
)
rg -F -i --no-heading --no-line-number --color=always -B1 -A1 -e "%~1" -- "%CS%"
if errorlevel 1 echo   no match: %~1
