@echo off
rem fzf preview dispatcher.  Usage: preview.cmd <path> [line]
rem   directory -> fd listing
rem   image     -> chafa (truecolor half blocks, works in Windows Terminal)
rem   archive   -> 7z listing
rem   otherwise -> bat (with the matching line highlighted when [line] is given)
rem
rem fzf exports FZF_PREVIEW_COLUMNS / FZF_PREVIEW_LINES to the preview process,
rem so the image size always fits the preview pane.
setlocal EnableExtensions DisableDelayedExpansion
set "f=%~1"
if not defined f exit /b 0

rem fd marks directories with a trailing slash; normalize so exist/attributes work.
if "%f:~-1%"=="/" set "f=%f:~0,-1%"
if "%f:~-1%"=="\" set "f=%f:~0,-1%"
if "%f:~-1%"==":" set "f=%f%/"
if not defined f exit /b 0

if not exist "%f%" (
  echo %f%
  echo [missing]
  exit /b 0
)

rem %%~aa is the attribute string: the first character is "d" for directories.
for %%a in ("%f%") do set "attr=%%~aa"
if /i "%attr:~0,1%"=="d" (
  fd --max-depth 1 --hidden --exclude .git --color=always . "%f%"
  exit /b 0
)

for %%e in (.png .jpg .jpeg .gif .bmp .webp .svg .ico .tif .tiff .avif .qoi) do if /i "%~x1"=="%%e" goto :image
for %%e in (.zip .7z .rar .tar .gz .tgz .bz2 .xz .zst .whl .jar .nupkg) do if /i "%~x1"=="%%e" goto :archive
goto :text

:image
where chafa >nul 2>nul || goto :text
set "w=%FZF_PREVIEW_COLUMNS%"
set "h=%FZF_PREVIEW_LINES%"
if not defined w set "w=60"
if not defined h set "h=30"
chafa --format=symbols --colors=full --animate=off --size=%w%x%h% -- "%f%"
exit /b 0

:archive
where 7z >nul 2>nul || goto :text
7z l -ba "%f%"
exit /b 0

:text
if "%~2"=="" (
  bat --decorations=always --style=numbers --paging=never --color=always --line-range=1:400 -- "%f%"
  exit /b 0
)
set /a s=%~2-12
if %s% lss 1 set "s=1"
set /a e=%~2+12
bat --decorations=always --style=numbers --paging=never --color=always --highlight-line=%~2 --line-range=%s%:%e% -- "%f%"
