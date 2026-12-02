@echo off
setlocal
set "destination=%~dp0..\..\..\res\TEXT"
if not "%~1"=="" set "destination=%~f1"
if not exist "%destination%\" mkdir "%destination%" || exit /b 1
pushd "%~dp0" || exit /b 1
.\gxt.exe -i ".\txt\russian_utf-8-BOM.txt" -o "%destination%\russian.gxt" -t ".\tables\vc_table_rus_1c.txt" || goto fail
.\gxt.exe -i ".\txt\ukrainian_pc_andrulko_utf-8-BOM.txt" -o "%destination%\ukrainian.gxt" -t ".\tables\vc_table_pc_ukr_andrulko.txt" || goto fail
popd
exit /b 0

:fail
popd
exit /b 1
