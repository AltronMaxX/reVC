@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem reVC.exe starts the bundled PE32 payload only with the explicit switch.
for %%I in ("%~dp0.") do set "root=%%~fI"

if not "%~2"=="" goto usage
if not "%~1"=="" if not "%~1"=="--check" goto usage
for %%F in (reVC.exe reVC-legacy-runner.bin reVC-legacy-bootstrap.bin reVC-core.dll legacy-asi\enabled.ini) do (
    if not exist "%root%\%%F" goto bad_runtime
    if exist "%root%\%%F\" goto bad_runtime
)

if "%~1"=="--check" (
    echo Bundled legacy runtime files found in the game root. No code run.
    exit /b 0
)

for %%D in (anim Audio data models TEXT txd) do (
    if not exist "%root%\%%D\" (
        echo Missing game directory "%%D". Extract the complete build into your Vice City directory. >&2
        exit /b 1
    )
)

if not exist "%root%\models\gta3.img" goto missing_game
if exist "%root%\models\gta3.img\" goto missing_game
if not exist "%root%\data\gta_vc.dat" goto missing_game
if exist "%root%\data\gta_vc.dat\" goto missing_game

pushd "%root%" || exit /b 1
"%root%\reVC.exe" --legacy-asi
set "game_status=%errorlevel%"
popd
exit /b %game_status%

:usage
echo Usage: Launch-Legacy-ASI.cmd [--check] >&2
exit /b 2

:bad_runtime
echo Missing or invalid Legacy ASI files next to this launcher. Extract the complete matching reVC package. >&2
exit /b 1

:missing_game
echo Missing "models\gta3.img" or "data\gta_vc.dat". Extract this build into your Vice City directory. >&2
exit /b 1
