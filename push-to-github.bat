@echo off
setlocal
REM Pushes the MRL Survivors project to https://github.com/Phobandit/mrl-survivors
REM Double-click this file, or run it from a terminal. It works from its own folder.

cd /d "%~dp0"
set "REMOTE=https://github.com/Phobandit/mrl-survivors.git"

where git >nul 2>nul
if errorlevel 1 (
    echo Git is not installed or not on PATH. Install it from https://git-scm.com and try again.
    goto :end
)

REM Git needs a name and email for commits.
git config user.name >nul 2>nul
if errorlevel 1 (
    echo Git doesn't know your name yet. Run these once, then run this file again:
    echo   git config --global user.name "Your Name"
    echo   git config --global user.email "you@example.com"
    goto :end
)

REM If .gitignore is empty, add Godot's standard ignores so the .godot cache isn't uploaded.
for %%F in (.gitignore) do if %%~zF==0 (
    echo Adding Godot defaults to the empty .gitignore...
    > .gitignore echo # Godot 4+ specific ignores
    >> .gitignore echo .godot/
    >> .gitignore echo /android/
)

if not exist ".git" (
    echo Initializing git repository...
    git init
)

git add .
git commit -m "Initial commit"

git branch -M main

git remote get-url origin >nul 2>nul
if errorlevel 1 (
    git remote add origin %REMOTE%
) else (
    git remote set-url origin %REMOTE%
)

echo Pushing to GitHub...
git push -u origin main
if errorlevel 1 (
    echo.
    echo The push failed. If it asked you to sign in, use the browser window that opens
    echo or run "gh auth login" first - GitHub doesn't accept your account password here.
) else (
    echo.
    echo Done! See it at https://github.com/Phobandit/mrl-survivors
)

:end
echo.
pause
