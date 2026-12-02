@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem The ordinary game and the PE32 runtime must keep separate DLL/mod folders.
rem Only link fixed asset directories, never mods, DLLs, settings or saves.
for %%I in ("%~dp0.") do set "root=%%~fI"
set "runtime=%root%\legacy-runtime"
if not exist "%runtime%\" goto bad_runtime
for %%I in ("%runtime%") do set "runtime_attrs=%%~aI"
if not "%runtime_attrs:l=%"=="%runtime_attrs%" goto bad_runtime
for %%F in (reVC.exe reVC-game.exe reVC-core.dll legacy-asi\enabled.ini) do (
    if not exist "%runtime%\%%F" goto bad_runtime
    if exist "%runtime%\%%F\" goto bad_runtime
)

if "%~1"=="--check" (
    echo Bundled legacy runtime files found. No links created and no code run.
    exit /b 0
)
if not "%~1"=="" (
    echo Usage: Launch-Legacy-ASI.cmd [--check] >&2
    exit /b 2
)

for %%D in (anim Audio data models TEXT txd) do (
    call :check_directory %%D
    if errorlevel 1 exit /b 1
)
for %%D in (movies neo skins MP3) do (
    call :check_directory %%D optional
    if errorlevel 1 exit /b 1
)

set "models=%runtime%\models"
if not exist "%models%\" set "models=%root%\models"
set "data=%runtime%\data"
if not exist "%data%\" set "data=%root%\data"
if not exist "%models%\gta3.img" goto missing_game
if exist "%models%\gta3.img\" goto missing_game
if not exist "%data%\gta_vc.dat" goto missing_game
if exist "%data%\gta_vc.dat\" goto missing_game

for %%D in (anim Audio data models TEXT txd movies neo skins MP3) do (
    call :link_directory %%D
    if errorlevel 1 exit /b 1
)
pushd "%runtime%" || exit /b 1
"%runtime%\reVC.exe"
set "game_status=%errorlevel%"
popd
exit /b %game_status%

:check_directory
if exist "%runtime%\%~1\" exit /b 0
if exist "%runtime%\%~1" (
    echo Cannot use "legacy-runtime\%~1": this path is not a directory. >&2
    exit /b 1
)
if exist "%root%\%~1\" exit /b 0
if "%~2"=="optional" exit /b 0
echo Missing game directory "%~1". Extract the complete build into your Vice City directory. >&2
exit /b 1

:link_directory
if exist "%runtime%\%~1\" exit /b 0
if not exist "%root%\%~1\" exit /b 0
mklink /J "%runtime%\%~1" "%root%\%~1" >nul
if not errorlevel 1 exit /b 0
echo Could not share "%~1" with the legacy runtime. Use a writable local NTFS game directory. >&2
exit /b 1

:bad_runtime
echo Missing or invalid "legacy-runtime". Extract the complete matching reVC package. >&2
exit /b 1

:missing_game
echo Missing "models\gta3.img" or "data\gta_vc.dat". Extract this build into your Vice City directory. >&2
exit /b 1
