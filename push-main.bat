@echo off
setlocal EnableExtensions DisableDelayedExpansion

set "TAG=xxx"
set "NOTE="
set "DRYRUN=0"
set "NOPAUSE=0"

set "LAUNCHED_BY_EXPLORER=0"
echo %cmdcmdline% | findstr /i /c:"%~nx0" >nul && set "LAUNCHED_BY_EXPLORER=1"
for %%a in (%*) do if /i "%%~a"=="-NoPause" set "NOPAUSE=1"

:parse_args
if "%~1"=="" goto args_done
if /i "%~1"=="-Tag" (
    set "TAG=%~2"
    shift
    shift
    goto parse_args
)
if /i "%~1"=="-Note" (
    set "NOTE=%~2"
    shift
    shift
    goto parse_args
)
if /i "%~1"=="-DryRun" (
    set "DRYRUN=1"
    shift
    goto parse_args
)
if /i "%~1"=="-NoPause" (
    set "NOPAUSE=1"
    shift
    goto parse_args
)
if /i "%~1"=="-h" goto usage
if /i "%~1"=="-Help" goto usage
if "%~1"=="/?" goto usage
set "BAD_ARG=%~1"
setlocal EnableDelayedExpansion
echo [ERROR] Unknown argument: !BAD_ARG!
endlocal
call :print_usage
goto fail

:args_done
if "%TAG%"=="" set "TAG=xxx"

cd /d "%~dp0" || (echo [ERROR] Failed to open script directory. & goto fail)

where git >nul 2>&1 || (echo [ERROR] Git is not installed or not in PATH. & goto fail)
git rev-parse --is-inside-work-tree >nul 2>&1 || (echo [ERROR] Not a Git repository. & goto fail)

set "BRANCH="
for /f "delims=" %%b in ('git branch --show-current 2^>nul') do set "BRANCH=%%b"
if not defined BRANCH (echo [ERROR] Failed to detect current Git branch. & goto fail)
if /i not "%BRANCH%"=="main" (echo [ERROR] Current branch is '%BRANCH%'. Please switch to 'main' first. & goto fail)

set "TIMESTAMP="
for /f "delims=" %%t in ('powershell -NoProfile -Command "Get-Date -Format 'HH:mm:ss dd-MM-yyyy'"') do set "TIMESTAMP=%%t"
if not defined TIMESTAMP (echo [ERROR] Failed to get current date/time. & goto fail)

set "COMMIT_MSG=[%TAG%] Release %TIMESTAMP%"
if defined NOTE set "COMMIT_MSG=[%TAG%] Release %NOTE% %TIMESTAMP%"

set "CHANGES=0"
for /f %%c in ('git status --porcelain ^| find /c /v ""') do set "CHANGES=%%c"
if not "%CHANGES%"=="0" goto has_changes

set "AHEAD=0"
for /f %%a in ('git rev-list --count origin/main..HEAD 2^>nul') do set "AHEAD=%%a"
if "%AHEAD%"=="0" (echo Nothing to commit or push. & goto done)

echo No new file changes. Pushing %AHEAD% local commit(s) to origin/main...
if "%DRYRUN%"=="1" (echo [DryRun] Would run: git push -u origin main & goto done)
call :push || goto fail
goto done

:has_changes
setlocal EnableDelayedExpansion
echo Branch : main
echo Commit : !COMMIT_MSG!
endlocal

if "%DRYRUN%"=="1" (
    echo [DryRun] Files that would be staged:
    git status --short
    goto done
)

git add -A || (echo [ERROR] git add failed. & goto fail)
git commit -m "%COMMIT_MSG%" || (echo [ERROR] git commit failed. & goto fail)
call :push || goto fail
goto done

:push
git push -u origin main
if errorlevel 1 (
    echo [ERROR] git push failed.
    exit /b 1
)
echo Successfully pushed to origin/main.
exit /b 0

:usage
call :print_usage
goto done

:print_usage
echo.
echo Usage: %~nx0 [-Tag ^<tag^>] [-Note ^<text^>] [-DryRun] [-NoPause]
echo.
echo   -Tag     Tag inside brackets (default: xxx)
echo   -Note    Extra text after "Release"
echo   -DryRun  Preview commit message and files without committing/pushing
echo   -NoPause Do not pause at the end when launched by double-click
echo.
echo Commit message format: [xxx] Release HH:mm:ss dd-MM-yyyy
exit /b 0

:maybe_pause
if "%NOPAUSE%"=="1" exit /b 0
if "%LAUNCHED_BY_EXPLORER%"=="1" pause
exit /b 0

:done
call :maybe_pause
endlocal
exit /b 0

:fail
call :maybe_pause
endlocal
exit /b 1
