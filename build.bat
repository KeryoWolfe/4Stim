@echo off
rem Builds 4Stim.dll from the latest code: pulls from GitHub, updates the
rem submodules, then rebuilds with xmake. xmake copies the DLL and its .pdb
rem into the 4Stim Core mod by itself (FOURSTIM_DEPLOY, see xmake.lua).
rem
rem   build.bat            pull, then rebuild everything (xmake build -r)
rem   build.bat nopull     rebuild without pulling
rem   build.bat quick      pull, then build only what changed (xmake build)

setlocal
cd /d "%~dp0"

if /i "%~1"=="nopull" goto build

echo === git pull
git pull --ff-only
if errorlevel 1 (
    echo.
    echo git pull failed: local changes or a diverged branch? Nothing was built.
    goto fail
)

echo.
echo === git submodule update
git submodule update --init --recursive
if errorlevel 1 (
    echo.
    echo Updating the submodules failed. Nothing was built.
    goto fail
)

:build
echo.
if /i "%~1"=="quick" (
    echo === xmake build
    xmake build
) else (
    echo === xmake build -r
    xmake build -r
)
if errorlevel 1 (
    echo.
    echo The build failed: the error is above.
    goto fail
)

echo.
echo === Done. Last commit:
git log -1 --format="%%h %%s"
echo If the game was running, the DLL wasn't copied ("not deployed" above): close it and run this again.
goto end

:fail
endlocal
pause
exit /b 1

:end
endlocal
pause
