@echo off
rem ===========================================================================
rem  Rebuild directory junctions (junctions need no admin rights).
rem  Usage:  scripts\link.cmd
rem  Safe to re-run: existing links are reported, missing ones are created.
rem  Remove a link with:  rmdir "C:\Users\Neo\.config\clink"
rem  (rmdir on a junction deletes the link only, never the repo contents.)
rem ===========================================================================
setlocal enabledelayedexpansion
chcp 65001 >nul

for %%I in ("%~dp0..") do set "DOTFILES=%%~fI"
if not defined XDG_CONFIG_HOME set "XDG_CONFIG_HOME=%USERPROFILE%\.config"

call :link "%DOTFILES%\clink"     "%XDG_CONFIG_HOME%\clink"
call :link "%DOTFILES%\fastfetch" "%XDG_CONFIG_HOME%\fastfetch"
call :link "%DOTFILES%\nvim"      "%XDG_CONFIG_HOME%\nvim"
call :link "%DOTFILES%\emacs.d"   "%USERPROFILE%\.emacs.d"
rem helper scripts on PATH (preview.cmd); %USERPROFILE%\.local\bin is already
rem in PATH on a stock Windows user profile, so start.cmd does not touch PATH.
call :link "%DOTFILES%\local\bin" "%USERPROFILE%\.local\bin"

echo.
echo Done.
exit /b 0

:link
rem %1 = source inside the repo, %2 = link location
set "SRC=%~1"
set "DST=%~2"
if not exist "%DST%\" (
    mklink /J "%DST%" "%SRC%" >nul
    if errorlevel 1 (
        echo [fail] %DST%  - mklink failed.
    ) else (
        echo [new]  %DST%  -^> %SRC%
    )
    exit /b 0
)
set "ATTR="
for %%A in ("%DST%") do set "ATTR=%%~aA"
if not "!ATTR:l=!"=="!ATTR!" (
    echo [ok]   %DST%  is already a junction.
    exit /b 0
)
rem Not a junction.  An empty plain directory is safe to replace (this is how
rem a fresh %USERPROFILE%\.local\bin gets taken over by the repo).
set "EMPTY=1"
for /f "delims=" %%F in ('dir /b /a "%DST%" 2^>nul') do set "EMPTY="
if not defined EMPTY (
    echo [skip] %DST%  exists, is not a junction, and is not empty - inspect it manually.
    exit /b 0
)
rd "%DST%" 2>nul
mklink /J "%DST%" "%SRC%" >nul
if errorlevel 1 (
    echo [fail] %DST%  - replacing the empty directory failed.
) else (
    echo [new]  %DST%  -^> %SRC%  (replaced empty dir^)
)
exit /b 0
