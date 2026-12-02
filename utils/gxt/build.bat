@echo off
setlocal
set "destination=%~dp0..\..\res\TEXT"
if not "%~1"=="" set "destination=%~f1"
if not exist "%destination%\" mkdir "%destination%" || exit /b 1
pushd "%~dp0" || exit /b 1
for %%L in (american french german italian spanish) do (
    .\gxt.exe -g VC -i "%%L.txt" -o "%destination%\%%L.gxt" || goto fail
)
call "%~dp0rus_ukr\build.bat" "%destination%" || goto fail
popd
exit /b 0

:fail
popd
exit /b 1
