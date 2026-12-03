@echo off
chcp 65001 >nul
REM Une las partes descargadas en un solo archivo aurora-26.04-amd64.iso y comprueba que está bien.
REM Pon este archivo en la MISMA carpeta que las partes y haz doble clic.
cd /d "%~dp0"
echo.
echo   Uniendo las partes de la ISO de Aurora (tarda 1-3 minutos)...
set LISTA=
for %%f in (aurora-26.04-amd64.iso.parte*) do call :anadir "%%f"
if "%LISTA%"=="" (
  echo   No encuentro las partes. Pon este archivo en la carpeta donde estan aurora-26.04-amd64.iso.parte00, parte01...
  pause & exit /b 1
)
copy /b %LISTA:~1% aurora-26.04-amd64.iso >nul
echo   Comprobando que la ISO esta completa y sin errores...
for /f "tokens=*" %%h in ('certutil -hashfile aurora-26.04-amd64.iso SHA256 ^| findstr /v ":"') do set CALC=%%h
set CALC=%CALC: =%
set /p ESPERADA=<aurora-26.04-amd64.iso.sha256
set ESPERADA=%ESPERADA:~0,64%
if /i "%CALC%"=="%ESPERADA%" (
  echo.
  echo   LISTO: aurora-26.04-amd64.iso esta bien. Ya puedes borrar las partes.
) else (
  echo.
  echo   ERROR: la ISO no coincide. Vuelve a descargar las partes y repite.
)
echo.
pause
exit /b 0
:anadir
set LISTA=%LISTA%+%1
exit /b 0
