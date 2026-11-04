@echo off
rem ================================================================
rem  MUSIKALAN - instalador y lanzador todo-en-uno (antes Descargador de Musica)
rem  ----------------------------------------------------------------
rem  Este unico archivo .bat:
rem    [1] Comprueba si hay una version mas reciente en GitHub; si la hay,
rem        se descarga y se reemplaza a si mismo (conservando Python,
rem        FFmpeg, yt-dlp/mutagen y tus ajustes) y se reinicia solo
rem    [2] Restaura la aplicacion (script Python embebido en base64)
rem    [3] Comprueba Python 3.9+ con Tkinter; si falta, descarga un
rem        Python portatil COMPLETO dentro de la carpeta de datos
rem        %APPDATA%\MusikALAN\runtime (sin permisos de administrador;
rem        incluye la interfaz grafica)
rem    [4] Instala yt-dlp y mutagen con pip si no estan
rem    [5] Comprueba FFmpeg ; si falta, lo descarga de los espejos
rem        rapidos de GitHub (GyanD / BtbN) y de gyan.dev de reserva
rem    [6] Abre la ventana de descargas (YouTube Downloader)
rem  Requisitos: Windows 10 1803 o superior. Internet solo la primera vez.
rem  Desde la v2.4 todo se instala en %APPDATA%\MusikALAN aunque el .bat
rem  este en Descargas; una instalacion vieja junto al .bat se mueve sola.
rem  Desde la v2.10 el .bat se auto-actualiza solo al arrancar.
rem  Desde la v2.11 la aplicacion se restaura del instalador en CADA
rem  arranque, asi que basta con abrir un .bat nuevo para tener la app
rem  nueva (se conserva todo: Python, FFmpeg, yt-dlp y tus ajustes).
rem  Parametros opcionales:
rem     --reinstalar   fuerza a re-extraer descargador.py (ya no hace falta)
rem     --sin-buscar   se salta la comprobacion de actualizaciones
rem  NOTA: este archivo debe ser ASCII puro y CRLF (no tocar a mano).
rem ================================================================
setlocal EnableExtensions
title MusikALAN v2.16
rem  Marca de version: la busca este mismo archivo con findstr para
rem  compararse con la ultima release publicada en GitHub.
rem  NO cambiar el formato de la linea siguiente.
rem VERSION-BUSCABLE: 2.16
cd /d "%~dp0"
set "SELF=%~f0"
set "V_LOCAL=0"
for /f "tokens=3" %%V in ('findstr /b /c:"rem VERSION-BUSCABLE:" "%~f0"') do set "V_LOCAL=%%V"

rem --- carpeta de datos del programa: %APPDATA%\MusikALAN ---
rem Desde la v2.4 los componentes (script, Python, FFmpeg) se guardan en
rem AppData, NO junto al .bat, para no llenar la carpeta de Descargas.
set "APPDIR=%~dp0"
if defined APPDATA set "APPDIR=%APPDATA%\MusikALAN\"
if not exist "%APPDIR%" mkdir "%APPDIR%" 2>nul
if not exist "%APPDIR%" set "APPDIR=%~dp0"
set "RUNTIME=%APPDIR%runtime"
set "FFDIR=%APPDIR%ffmpeg"
set "SCRIPT=%APPDIR%descargador.py"
set "TMPDIR=%APPDIR%_instalacion_tmp"
set "PYEXE="
set "PYARGS="
set "GUIEXE="
set "GUIARGS="

rem --- arquitectura del equipo (para elegir la descarga correcta) ---
set "ARCH=%PROCESSOR_ARCHITECTURE%"
if defined PROCESSOR_ARCHITEW6432 set "ARCH=%PROCESSOR_ARCHITEW6432%"

if not exist "%TMPDIR%" mkdir "%TMPDIR%"

rem --- capturar el caracter ESC y activar colores ANSI (Windows 10+) ---
rem Si no se logra, las variables C_* quedan vacias y el texto sale
rem plano pero funcional (degradacion segura, nunca se corta el flujo).
set "ESC="
for /f "delims=" %%E in ('forfiles /m "%~nx0" /c "cmd /c echo 0x1B" 2^>nul') do set "ESC=%%E"
set "C_FIN="
set "C_TIT="
set "C_OK="
set "C_INFO="
set "C_AVI="
set "C_ERR="
set "C_GRI="
if defined ESC (
    set "C_FIN=%ESC%[0m"
    set "C_TIT=%ESC%[1;96m"
    set "C_OK=%ESC%[92m"
    set "C_INFO=%ESC%[96m"
    set "C_AVI=%ESC%[93m"
    set "C_ERR=%ESC%[1;91m"
    set "C_GRI=%ESC%[90m"
    color 0F
) else (
    color 0B
)
set "TINI=%time: =0%"

cls
echo.
echo  %C_TIT% __  __ _   _ ___ ___ _  __   _   _      _   _  _%C_FIN%
echo  %C_TIT%^|  \/  ^| ^| ^| / __^|_ _^| ^|/ /  /_\ ^| ^|    /_\ ^| \^| ^|%C_FIN%
echo  %C_TIT%^| ^|\/^| ^| ^|_^| \__ \^| ^|^| ' ^<  / _ \^| ^|__ / _ \^| .` ^|%C_FIN%
echo  %C_TIT%^|_^|  ^|_^|\___/^|___/___^|_^|\_\/_/ \_\____/_/ \_\_^|\_^|%C_FIN%
echo.
echo   %C_GRI%--------------------------------------------------------------------%C_FIN%
echo    %C_TIT%MusikALAN v2.16%C_FIN% - preparando el entorno
echo    Instalador portable: no pide permisos de administrador.
echo    Si falta algo (Python, yt-dlp, FFmpeg) se descarga e instala aqui.
echo   %C_GRI%--------------------------------------------------------------------%C_FIN%
echo    Sistema : Windows 10 o superior, %ARCH%
echo    Datos   : %APPDIR%
echo    Musica  : las canciones se guardan en tu carpeta de Musica
echo.

rem --- [1/6] comprobar si hay una version mas reciente en GitHub ---
rem  Si la hay, este archivo se reemplaza a si mismo conservando todo
rem  lo pesado (Python, FFmpeg, yt-dlp/mutagen) y se reinicia solo.
rem  Cualquier fallo aqui se ignora y se sigue con la version actual.
if /i "%~1"=="--sin-buscar" goto seguir_instalacion
echo  %C_INFO%[1/6]%C_FIN% %C_TIT%Buscando actualizaciones%C_FIN%...
call :comprobar_actualizacion
if "%UPD%"=="2" echo    %C_GRI%(ahora mismo no se pudo comprobar; se continua igual)%C_FIN%
if "%UPD%"=="0" echo    %C_OK%OK%C_FIN% tienes la version mas reciente (v%V_LOCAL%).
if "%UPD%"=="1" goto hay_actualizacion

:seguir_instalacion
rem --- migracion: si hay una instalacion antigua junto al .bat, se
rem     mueve a la carpeta de datos para no descargarla otra vez ---
if not exist "%SCRIPT%" if exist "%~dp0descargador.py" move /y "%~dp0descargador.py" "%SCRIPT%" >nul 2>nul
if not exist "%APPDIR%ajustes.json" if exist "%~dp0ajustes.json" move /y "%~dp0ajustes.json" "%APPDIR%ajustes.json" >nul 2>nul
if not exist "%RUNTIME%\python\python.exe" if exist "%~dp0runtime" call :migrar_carpeta "%~dp0runtime" "%RUNTIME%" "%RUNTIME%\python\python.exe"
if not exist "%FFDIR%\bin\ffmpeg.exe" if exist "%~dp0ffmpeg" call :migrar_carpeta "%~dp0ffmpeg" "%FFDIR%" "%FFDIR%\bin\ffmpeg.exe"
if exist "%~dp0_instalacion_tmp" rmdir /s /q "%~dp0_instalacion_tmp" 2>nul

echo  %C_INFO%[2/6]%C_FIN% %C_TIT%Preparando la aplicacion%C_FIN% (script embebido)...
if "%~1"=="--reinstalar" if exist "%SCRIPT%" del /q "%SCRIPT%"
rem  Desde la v2.11 el script se restaura SIEMPRE del instalador, sin
rem  mirar si ya existia una copia en la carpeta de datos. Antes se
rem  saltaba este paso si descargador.py ya estaba, y por eso quien
rem  tenia una version antigua de la app seguia viendola aunque bajara
rem  o recibiera el instalador nuevo.
for /f "tokens=1 delims=:" %%a in ('findstr /b /c:":::" "%~f0"') do >>"%TMPDIR%\payload.b64" echo(%%a
certutil -f -decode "%TMPDIR%\payload.b64" "%SCRIPT%" >nul 2>nul
if errorlevel 1 goto err_payload
del /q "%TMPDIR%\payload.b64" >nul 2>nul
echo    %C_OK%OK%C_FIN% aplicacion restaurada, version v%V_LOCAL% (la misma que este instalador).
goto script_listo

:err_payload
echo    %C_ERR%ERROR%C_FIN% no se pudo extraer el script embebido.
echo    Si la aplicacion esta abierta, cierrala y vuelve a ejecutar
echo    este archivo. Si aun asi falla, vuelve a descargar el archivo
echo    DescargadorMusica.bat completo (se pudo cortar al copiarlo).
goto fin_error

:script_listo
echo  %C_INFO%[3/6]%C_FIN% %C_TIT%Buscando Python%C_FIN% con soporte de interfaz grafica...
if exist "%RUNTIME%\python\python.exe" goto py_portatil
py -3 -c "import sys,tkinter;sys.exit(not sys.version_info>=(3,9))" >nul 2>nul
if not errorlevel 1 goto py_sys_py
python -c "import sys,tkinter;sys.exit(not sys.version_info>=(3,9))" >nul 2>nul
if not errorlevel 1 goto py_sys_plain
call :instalar_python
if errorlevel 1 goto fin_error
goto py_listo

:py_portatil
set "PYEXE=%RUNTIME%\python\python.exe"
set "PYARGS="
set "GUIEXE=%RUNTIME%\python\pythonw.exe"
set "GUIARGS="
echo    %C_OK%OK%C_FIN% Python portatil propio (carpeta runtime).
goto py_listo

:py_sys_py
set "PYEXE=py"
set "PYARGS=-3"
set "GUIEXE="
set "GUIARGS="
pyw -3 -c "import tkinter" >nul 2>nul
if errorlevel 1 goto py_sys_py_fin
set "GUIEXE=pyw"
set "GUIARGS=-3"
:py_sys_py_fin
echo    %C_OK%OK%C_FIN% Python del sistema encontrado (py launcher).
goto py_listo

:py_sys_plain
set "PYEXE=python"
set "PYARGS="
set "GUIEXE="
set "GUIARGS="
pythonw -c "import tkinter" >nul 2>nul
if errorlevel 1 goto py_plain_busca
set "GUIEXE=pythonw"
goto py_plain_fin
:py_plain_busca
set "PYSYS="
for /f "delims=" %%P in ('python -c "import sys, os; print(os.path.dirname(sys.executable))" 2^>nul') do set "PYSYS=%%P"
if defined PYSYS if exist "%PYSYS%\pythonw.exe" set "GUIEXE=%PYSYS%\pythonw.exe"
:py_plain_fin
echo    %C_OK%OK%C_FIN% Python del sistema encontrado.
goto py_listo

:py_listo
echo  %C_INFO%[4/6]%C_FIN% %C_TIT%Verificando yt-dlp y mutagen%C_FIN%...
"%PYEXE%" %PYARGS% -c "import pip" >nul 2>nul
if errorlevel 1 "%PYEXE%" %PYARGS% -m ensurepip --upgrade >nul 2>nul
"%PYEXE%" %PYARGS% -c "import yt_dlp, mutagen" >nul 2>nul
if not errorlevel 1 goto ytdlp_ok
echo    Instalando yt-dlp y mutagen (solo la primera vez, un momento)...
"%PYEXE%" %PYARGS% -m pip install --upgrade --no-warn-script-location yt-dlp mutagen
if not errorlevel 1 goto ytdlp_ok
echo    %C_AVI%Aviso%C_FIN% reintentando con instalacion por usuario...
"%PYEXE%" %PYARGS% -m pip install --upgrade --user --no-warn-script-location yt-dlp mutagen
if not errorlevel 1 goto ytdlp_ok
echo    %C_ERR%ERROR%C_FIN% no se pudo instalar yt-dlp. Revisa tu conexion a internet.
goto fin_error

:ytdlp_ok
echo    %C_OK%OK%C_FIN% yt-dlp y mutagen listos.

echo  %C_INFO%[5/6]%C_FIN% %C_TIT%Buscando FFmpeg%C_FIN%...
if exist "%FFDIR%\bin\ffmpeg.exe" goto ff_local
ffmpeg -version >nul 2>nul
if not errorlevel 1 goto ff_sistema
call :instalar_ffmpeg
if errorlevel 1 goto fin_error

:ff_local
set "PATH=%FFDIR%\bin;%PATH%"
echo    %C_OK%OK%C_FIN% FFmpeg listo (carpeta ffmpeg\bin).
goto ff_listo

:ff_sistema
echo    %C_OK%OK%C_FIN% FFmpeg del sistema encontrado.
:ff_listo

echo  %C_INFO%[6/6]%C_FIN% %C_TIT%Todo listo%C_FIN% - abriendo la aplicacion...
rmdir /s /q "%TMPDIR%" >nul 2>nul
set "TEND=%time: =0%"
set /a "ELA_I=((1%TINI:~0,2%-100)*360000)+((1%TINI:~3,2%-100)*6000)+((1%TINI:~6,2%-100)*100)+(1%TINI:~9,2%-100)" 2>nul
set /a "ELA_T=((1%TEND:~0,2%-100)*360000)+((1%TEND:~3,2%-100)*6000)+((1%TEND:~6,2%-100)*100)+(1%TEND:~9,2%-100)" 2>nul
if defined ELA_I if defined ELA_T set /a "SEG=(ELA_T-ELA_I)/100" 2>nul
set "SEG_TXT="
if defined SEG if %SEG% GTR 0 set "SEG_TXT=   (tardo %SEG% segundos)"
echo.
echo   %C_GRI%--------------------------------------------------------------------%C_FIN%
echo   %C_OK%Instalacion completada%C_FIN%%SEG_TXT%
echo   El programa vive en: %APPDIR%
echo   La musica se guarda en tu carpeta de Musica.
echo   La ventana de descargas se abre a continuacion.
echo   %C_GRI%--------------------------------------------------------------------%C_FIN%
echo.
title MusikALAN v2.16 - YouTube a AAC/MP3/FLAC/WAV/WMA/AVI
if defined GUIEXE goto lanzar_gui
echo    %C_AVI%Aviso%C_FIN% este equipo no ofrece ventana independiente;
echo    deja esta consola abierta mientras uses el programa.
"%PYEXE%" %PYARGS% "%SCRIPT%"
if errorlevel 1 goto fin_error_run
endlocal
exit /b 0

:lanzar_gui
start "" "%GUIEXE%" %GUIARGS% "%SCRIPT%"
endlocal
exit /b 0

:fin_error_run
echo.
echo  %C_ERR%El programa se cerro con un error.%C_FIN% Sugerencias:
echo    - Ejecuta este archivo de nuevo.
echo    - Revisa el archivo descargador_errores.log si existe.
echo    - Borra las carpetas "runtime" y "ffmpeg" que hay dentro de
echo      %APPDIR% y ejecuta este archivo de nuevo.
goto fin_pausa

:fin_error
echo.
echo  %C_ERR%La instalacion no se completo.%C_FIN% Ejecuta este archivo de nuevo
echo  y revisa tu conexion a internet.
:fin_pausa
echo.
pause
exit /b 1

rem ==================== SUBRUTINAS ====================

:instalar_python
echo    %C_AVI%Aviso%C_FIN% Python 3.9+ con Tkinter no encontrado en este PC.
set "PBSARCH=x86_64"
if /i "%ARCH%"=="X86" set "PBSARCH=i686"
if /i "%ARCH%"=="ARM64" goto ip_arm
echo    Descargando Python portatil completo, unos 42 MB, solo la primera vez...
call :Descargar "https://github.com/astral-sh/python-build-standalone/releases/download/20250517/cpython-3.12.10+20250517-%PBSARCH%-pc-windows-msvc-install_only.tar.gz" "%TMPDIR%\python.tar.gz"
if errorlevel 1 goto ip_err_desc
if not exist "%RUNTIME%" mkdir "%RUNTIME%"
echo    Descomprimiendo Python, un momento...
tar -xzf "%TMPDIR%\python.tar.gz" -C "%RUNTIME%"
if errorlevel 1 goto ip_err_tar
del /q "%TMPDIR%\python.tar.gz" >nul 2>nul
if not exist "%RUNTIME%\python\python.exe" goto ip_err_zip
set "PYEXE=%RUNTIME%\python\python.exe"
set "PYARGS="
set "GUIEXE=%RUNTIME%\python\pythonw.exe"
set "GUIARGS="
echo    %C_OK%OK%C_FIN% Python portatil instalado en la carpeta "runtime".
exit /b 0

:ip_arm
echo    Descargando Python ARM64 para Windows, unos 26 MB...
call :Descargar "https://www.python.org/ftp/python/3.12.10/python-3.12.10-arm64.exe" "%TMPDIR%\python-arm64.exe"
if errorlevel 1 goto ip_err_desc
echo    Instalando Python en silencio, un momento...
"%TMPDIR%\python-arm64.exe" /quiet InstallAllUsers=0 TargetDir="%RUNTIME%\python" Include_launcher=0 AssociateFiles=0 Shortcuts=0 PrependPath=0 Include_test=0 Include_doc=0
set "IPEC=%errorlevel%"
if "%IPEC%"=="3010" set "IPEC=0"
del /q "%TMPDIR%\python-arm64.exe" >nul 2>nul
if not "%IPEC%"=="0" goto ip_err_zip
if not exist "%RUNTIME%\python\python.exe" goto ip_err_zip
set "PYEXE=%RUNTIME%\python\python.exe"
set "PYARGS="
set "GUIEXE=%RUNTIME%\python\pythonw.exe"
set "GUIARGS="
echo    %C_OK%OK%C_FIN% Python ARM64 instalado en la carpeta "runtime".
exit /b 0

:ip_err_desc
echo    %C_ERR%ERROR%C_FIN% fallo la descarga. Revisa tu conexion e intentalo de nuevo.
exit /b 1

:ip_err_tar
echo    %C_ERR%ERROR%C_FIN% no se pudo descomprimir Python con tar.
echo    Se necesita Windows 10 version 1803 o mas nueva.
exit /b 1

:ip_err_zip
echo    %C_ERR%ERROR%C_FIN% la instalacion de Python no termino bien.
echo    Borra la carpeta "runtime" y ejecuta este archivo de nuevo.
exit /b 1

:instalar_ffmpeg
echo    %C_AVI%Aviso%C_FIN% FFmpeg no encontrado en este PC.
if /i "%ARCH%"=="ARM64" goto ff_url_arm
if /i "%ARCH%"=="X86" goto ff_url_x86
echo    Descargando FFmpeg 64-bit del espejo rapido de GitHub, unos 90 MB...
call :Descargar "https://github.com/GyanD/codexffmpeg/releases/download/9.0/ffmpeg-9.0-essentials_build.zip" "%TMPDIR%\ffmpeg.zip"
if not errorlevel 1 goto ff_extraer
echo    %C_AVI%Aviso%C_FIN% espejo 1 fallo, probando espejo 2 (GitHub BtbN)...
call :Descargar "https://github.com/BtbN/FFmpeg-Builds/releases/latest/download/ffmpeg-master-latest-win64-gpl.zip" "%TMPDIR%\ffmpeg.zip"
if not errorlevel 1 goto ff_extraer
echo    %C_AVI%Aviso%C_FIN% espejo 2 fallo, probando el servidor clasico (gyan.dev)...
call :Descargar "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip" "%TMPDIR%\ffmpeg.zip"
if errorlevel 1 goto ff_err_desc
goto ff_extraer

:ff_url_arm
echo    Descargando FFmpeg para Windows ARM64 (espejo de GitHub)...
call :Descargar "https://github.com/BtbN/FFmpeg-Builds/releases/latest/download/ffmpeg-master-latest-winarm64-gpl.zip" "%TMPDIR%\ffmpeg.zip"
if errorlevel 1 goto ff_err_desc
goto ff_extraer

:ff_url_x86
echo    Descargando FFmpeg para Windows 32-bit (espejo de GitHub)...
call :Descargar "https://github.com/BtbN/FFmpeg-Builds/releases/latest/download/ffmpeg-master-latest-win32-gpl.zip" "%TMPDIR%\ffmpeg.zip"
if errorlevel 1 goto ff_err_desc

:ff_extraer
echo    Descomprimiendo FFmpeg, solo unos segundos...
if exist "%TMPDIR%\ffx" rmdir /s /q "%TMPDIR%\ffx"
mkdir "%TMPDIR%\ffx"
call :Extraer "%TMPDIR%\ffmpeg.zip" "%TMPDIR%\ffx"
if errorlevel 1 goto ff_err_zip
if not exist "%FFDIR%" mkdir "%FFDIR%"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d=(Get-ChildItem -LiteralPath '%TMPDIR%\ffx' -Directory | Select-Object -First 1).FullName; Move-Item -LiteralPath (Join-Path $d 'bin') -Destination '%FFDIR%\bin' -Force"
if errorlevel 1 goto ff_err_zip
if not exist "%FFDIR%\bin\ffmpeg.exe" goto ff_err_zip
echo    %C_OK%OK%C_FIN% FFmpeg instalado en la carpeta "ffmpeg".
exit /b 0

:ff_err_desc
echo    %C_ERR%ERROR%C_FIN% fallo la descarga de FFmpeg. Revisa tu conexion.
exit /b 1

:ff_err_zip
echo    %C_ERR%ERROR%C_FIN% no se pudo descomprimir FFmpeg.
exit /b 1

:Descargar
rem  Uso: call :Descargar "URL" "archivo destino"
rem  Usa curl (incluido en Windows 10+) y cae a PowerShell si falta.
where curl >nul 2>nul
if errorlevel 1 goto Descargar_ps
curl -L -f --retry 3 --retry-delay 2 --connect-timeout 20 -o "%~2" "%~1"
if not errorlevel 1 exit /b 0
echo    %C_AVI%Aviso%C_FIN% curl fallo, probando con PowerShell...
:Descargar_ps
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; (New-Object Net.WebClient).DownloadFile('%~1','%~2')"
exit /b %errorlevel%

:Extraer
rem  Uso: call :Extraer "archivo.zip" "carpeta destino"
rem  Usa tar (incluido en Windows 10+) y cae a PowerShell si falta.
tar -xf "%~1" -C "%~2" >nul 2>nul
if not errorlevel 1 exit /b 0
powershell -NoProfile -ExecutionPolicy Bypass -Command "Expand-Archive -LiteralPath '%~1' -DestinationPath '%~2' -Force"
exit /b %errorlevel%

:migrar_carpeta
rem  Uso: call :migrar_carpeta "carpeta vieja" "destino nuevo" "archivo clave"
rem  Mueve una instalacion antigua (la que quedo junto al .bat) hacia la
rem  carpeta de datos de AppData. Si algo falla, el flujo normal la
rem  descargara de cero sin quejarse.
if exist "%~3" exit /b 0
if not exist "%~1" exit /b 0
echo    %C_INFO%Moviendo%C_FIN% la carpeta "%~nx1" a su nueva ubicacion...
if not exist "%~2" move "%~1" "%~2" >nul 2>nul
if exist "%~3" goto migrar_fin
robocopy "%~1" "%~2" /e /move /nfl /ndl /njh /njs >nul 2>nul
if not exist "%~3" exit /b 0
:migrar_fin
rmdir /s /q "%~1" >nul 2>nul
echo    %C_OK%OK%C_FIN% "%~nx1" ya esta en la carpeta de datos.
exit /b 0

:comprobar_actualizacion
rem  Consulta la ultima release publicada en GitHub (sin autenticar).
rem  Deja en UPD:   0 = estas al dia | 1 = hay version nueva (en V_NUEVA)
rem                 2 = no se pudo comprobar (sin internet, sin PowerShell...)
set "UPD=2"
set "V_NUEVA="
if not defined V_LOCAL exit /b 2
if not exist "%TMPDIR%" mkdir "%TMPDIR%" 2>nul
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; try{ $r=Invoke-RestMethod -Uri 'https://api.github.com/repos/CurifeosPP/MusikALAN/releases/latest' -TimeoutSec 8; $t=([string]$r.tag_name).TrimStart('v'); if($t -match '^[0-9]+(\.[0-9]+)?$'){ Set-Content -LiteralPath '%TMPDIR%\version_nueva.txt' -Value $t -Encoding Ascii; exit 0 } } catch { }; exit 2" >nul 2>nul
if errorlevel 1 exit /b 2
if exist "%TMPDIR%\version_nueva.txt" for /f "usebackq delims=" %%V in ("%TMPDIR%\version_nueva.txt") do set "V_NUEVA=%%V"
del /q "%TMPDIR%\version_nueva.txt" >nul 2>nul
if not defined V_NUEVA exit /b 2
call :comparar_versiones "%V_NUEVA%" "%V_LOCAL%"
set "UPD=%COMPARACION%"
exit /b 0

:hay_actualizacion
rem  Hay una version mas nueva publicada: descargarla, validarla y
rem  reemplazar este .bat conservando Python/FFmpeg/yt-dlp/ajustes.
echo    %C_INFO%Nueva version v%V_NUEVA%%C_FIN% disponible (tienes la v%V_LOCAL%).
echo    Descargando el instalador actualizado, un momento...
call :Descargar "https://github.com/CurifeosPP/MusikALAN/releases/latest/download/DescargadorMusica.bat" "%TMPDIR%\MusikALAN_nueva.bat"
if errorlevel 1 goto upd_err_desc
set "UPD_TAM="
for %%S in ("%TMPDIR%\MusikALAN_nueva.bat") do set "UPD_TAM=%%~zS"
if not defined UPD_TAM goto upd_err_validar
if %UPD_TAM% LSS 50000 goto upd_err_validar
findstr /b /c:":::" "%TMPDIR%\MusikALAN_nueva.bat" >nul 2>nul
if errorlevel 1 goto upd_err_validar
set "V_DESC="
for /f "tokens=3" %%V in ('findstr /b /c:"rem VERSION-BUSCABLE:" "%TMPDIR%\MusikALAN_nueva.bat"') do set "V_DESC=%%V"
if not defined V_DESC goto upd_err_validar
echo %V_DESC%| findstr /r "^[0-9][0-9.]*$" >nul 2>nul
if errorlevel 1 goto upd_err_validar
call :comparar_versiones "%V_DESC%" "%V_LOCAL%"
if "%COMPARACION%"=="0" goto upd_sin_cambio
rem  --- escribir el lanzador que hace el reemplazo al salir este .bat ---
rem  Borra el programa viejo (script) pero conserva runtime, ffmpeg,
rem  los paquetes pip y ajustes.json; el nuevo .bat, al arrancar, salta
rem  directo a abrir la ventana porque las dependencias ya estan.
> "%TMPDIR%\actualizar.cmd" (
    echo @echo off
    echo title MusikALAN - instalando v%V_DESC%
    echo ping -n 4 127.0.0.1 ^>nul
    echo del /q "%SCRIPT%" 2^>nul
    echo move /y "%TMPDIR%\MusikALAN_nueva.bat" "%SELF%" ^>nul
    echo if errorlevel 1 goto fallo_upd
    echo start "" "%SELF%"
    echo del /q "%%~f0" ^>nul 2^>nul
    echo exit /b 0
    echo :fallo_upd
    echo echo.
    echo echo  No se pudo reemplazar el archivo DescargadorMusica.bat
    echo echo  ^(algo lo tiene bloqueado^). El nuevo quedo en:
    echo echo    "%TMPDIR%\MusikALAN_nueva.bat"
    echo echo  Muevelo a mano encima del viejo y ejecutalo.
    echo pause
    echo exit /b 1
)
echo    %C_OK%OK%C_FIN% todo listo. El instalador se reinicia solo en unos segundos...
start "" cmd /c "%TMPDIR%\actualizar.cmd"
endlocal
exit /b 0

:upd_sin_cambio
del /q "%TMPDIR%\MusikALAN_nueva.bat" >nul 2>nul
goto seguir_instalacion

:upd_err_desc
del /q "%TMPDIR%\MusikALAN_nueva.bat" >nul 2>nul
echo    %C_GRI%(no se pudo descargar la actualizacion; se continua con la v%V_LOCAL%)%C_FIN%
goto seguir_instalacion

:upd_err_validar
del /q "%TMPDIR%\MusikALAN_nueva.bat" >nul 2>nul
echo    %C_GRI%(la descarga no paso la validacion; se continua con la v%V_LOCAL%)%C_FIN%
goto seguir_instalacion

:comparar_versiones
rem  Uso: call :comparar_versiones "candidata" "actual"
rem  Deja COMPARACION=1 si candidata es mas nueva que actual; 0 si no.
set "COMPARACION=0"
set "CV_A1=" & set "CV_A2=" & set "CV_A3=" & set "CV_B1=" & set "CV_B2=" & set "CV_B3="
for /f "tokens=1-3 delims=." %%A in ("%~1") do (set "CV_A1=%%A" & set "CV_A2=%%B" & set "CV_A3=%%C")
for /f "tokens=1-3 delims=." %%A in ("%~2") do (set "CV_B1=%%A" & set "CV_B2=%%B" & set "CV_B3=%%C")
if not defined CV_A1 goto cmp_fin
if not defined CV_B1 goto cmp_fin
if not defined CV_A2 set "CV_A2=0"
if not defined CV_B2 set "CV_B2=0"
if not defined CV_A3 set "CV_A3=0"
if not defined CV_B3 set "CV_B3=0"
if %CV_A1% GTR %CV_B1% (set "COMPARACION=1" & goto cmp_fin)
if %CV_A1% LSS %CV_B1% goto cmp_fin
if %CV_A2% GTR %CV_B2% (set "COMPARACION=1" & goto cmp_fin)
if %CV_A2% LSS %CV_B2% goto cmp_fin
if %CV_A3% GTR %CV_B3% set "COMPARACION=1"
:cmp_fin
exit /b 0

rem ============ SCRIPT PYTHON EMBEBIDO (generado; no editar) ============
:::IyEvdXNyL2Jpbi9lbnYgcHl0aG9uMwojIC0qLSBjb2Rpbmc6IHV0Zi04IC0qLQoi
:::IiIKTXVzaWtBTEFOIOKAlCBpbnRlcmZheiBncmFmaWNhIChUa2ludGVyKSBwYXJh
:::IHl0LWRscCArIEZGbXBlZwo9PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09
:::PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PQpBcHAgZGUg
:::ZXNjcml0b3JpbyBwYXJhIGRlc2NhcmdhciBtdXNpY2EgeSB2aWRlb3MgZGUgWW91
:::VHViZSBlbiBmb3JtYXRvcwphcHRvcyBwYXJhIHJlcHJvZHVjdG9yZXMgcG9ydGF0
:::aWxlcyBhbnRpZ3VvcyAodGlwbyAic2hlaWp1IiBNUDMgZGUgMS44IgpwdWxnYWRh
:::cyB5IHBhbnRhbGxhIDEyOHgxNjApOgoKICDCtyBBQUMgICgubTRhKSAgOTYgLyAx
:::Mjgga2JwcwogIMK3IE1QMyAgKC5tcDMpICA5NiAvIDEyOCAvIDE5MiAvIDI1NiAv
:::IDMyMCBrYnBzIChkZXNwbGVnYWJsZSAiQ2FsaWRhZCIpCiAgwrcgRkxBQyAoLmZs
:::YWMpIHNpbiBwZXJkaWRhCiAgwrcgV0FWICAoLndhdikgIHNpbiBwZXJkaWRhIChh
:::cmNoaXZvcyBncmFuZGVzKQogIMK3IFdNQSAgKC53bWEpICA5NiAvIDEyOCBrYnBz
:::IChjb2RpZmljYWRvciB3bWF2MiBkZSBGRm1wZWcsIGNvbiBjYXJhdHVsYQogICAg
:::ICAgICAgICAgICAgIHkgVVJMIGluY3J1c3RhZGFzIHZpYSBtdXRhZ2VuOiBXTS9Q
:::aWN0dXJlICsgV00vQXV0aG9yVVJMKQogIMK3IEFWSSAgKC5hdmkpICB2aWRlbyBy
:::ZWNvZGlmaWNhZG8gcGFyYSBlbCByZXByb2R1Y3RvciBzaGVpanUgMS44IgogICAg
:::ICAgICAgICAgICAgIDEyOHgxNjAsIGNvbiBsb3MgcGFyYW1ldHJvcyBvZmljaWFs
:::ZXMgZGVsIHJlcG9zaXRvcmlvCiAgICAgICAgICAgICAgICAgZ2l0aHViLmNvbS9m
:::ZGQ0cy9wb3J0YWJsZV9tcDNfcGxheWVyX3ZpZGVvX2NvbnZlcnRlcl90b29scwog
:::ICAgICAgICAgICAgICAgIChzY3JpcHQgdmlkZW8yc2hlbmp1MTguc2gpCgpMYSBp
:::bnN0YWxhY2lvbiBkZSBQeXRob24sIHl0LWRscCB5IEZGbXBlZyBsYSBoYWNlIGF1
:::dG9tYXRpY2FtZW50ZSBlbAphcmNoaXZvIERlc2NhcmdhZG9yTXVzaWNhLmJhdDsg
:::ZXN0ZSBzY3JpcHQgZXMgbGEgdmVudGFuYSBxdWUgc2UgdXNhIGEKZGlhcmlvICh0
:::ZW1hIG9zY3Vyby9jbGFybywgZXN0aW1hY2lvbiBkZSB0YW1hbm8geSBjb21wcm9i
:::YWRvciBkZQpjYWxpZGFkIGRlIGxhIGNhcnBldGEpLiBMYSBjYXJwZXRhIGRlIGd1
:::YXJkYWRvIHBvciBkZWZlY3RvIGVzIGxhCmNhcnBldGEgTXVzaWNhIGRlIFdpbmRv
:::d3MsIHkgbG9zIGFyY2hpdm9zIHZhbiBkaXJlY3RvcyBhIGVsbGEsIHNpbgpzdWJj
:::YXJwZXRhcyBwb3IgZm9ybWF0by4gVHJhcyBjYWRhIGRlc2NhcmdhIHNlIGVzY3Jp
:::YmVuIGxhcyBldGlxdWV0YXMKZGVsIGFyY2hpdm8gKGFydGlzdGEgc2luIGVsIHN1
:::ZmlqbyAiIC0gVG9waWMiLCBhbGJ1bSwgdGl0dWxvLCBhbm8sIFVSTCkKZW4gZWwg
:::TUlTTU8gZm9ybWF0byBiaW5hcmlvIHF1ZSB1c2EgRkZtcGVnIGVuIGxvcyBNUDMg
:::cXVlIGxvcwpyZXByb2R1Y3RvcmVzIGJhcmF0b3MgU0kgbGVlbiAoSUQzdjIuNCAr
:::IHRleHRvcyBVVEYtMTYgY29uIEJPTSwKdmVyaWZpY2FkbyBjb250cmEgdW4gTVAz
:::IHJlYWwgZGVzY2FyZ2FkbyBjb24gU25hcHR1YmUpLCB5IGxhIGNhcmF0dWxhClNJ
:::RU1QUkUgc2UgaW5jcnVzdGEgZW4gSlBFRzogbGEgbWluaWF0dXJhIGRlIFlvdVR1
:::YmUgdmllbmUgZW4gV2ViUCB5Cm11Y2hvcyByZXByb2R1Y3RvcmVzIHNvbG8gbGVl
:::biBKUEVHIChpZ3VhbCBxdWUgLS1jb252ZXJ0LXRodW1ibmFpbHMKanBnIGRlbCBj
:::b21hbmRvIGFudGlndW8sIHF1ZSBlcyBsbyBxdWUgc2kgZnVuY2lvbmFiYSkuCgpE
:::ZXNkZSBsYSB2Mi43IFRPRE9TIGxvcyBmb3JtYXRvcyBsbGV2YW4gbGFzIGV0aXF1
:::ZXRhcyBlbiBzdSBmb3JtYQplc3RhbmRhciB5IHZlcmlmaWNhZGE6IElEM3YyLjQg
:::KyBVVEYtMTYgZW4gLm1wMywgYXRvbW9zIE1QNCAowqluYW0sCsKpQVJULCDCqWFs
:::YiwgY292ci4uLikgZW4gLm00YSBjb21vIGlUdW5lcywgSUQzIGRlbnRybyBkZWwg
:::UklGRiBlbgoud2F2LCBWb3JiaXMgKyBQaWN0dXJlIGVuIC5mbGFjLCBBU0YgKFRp
:::dGxlL0F1dGhvci9XTS8qKSBlbiAud21hIHkKUklGRiBJTkZPIChJTkFNL0lBUlQv
:::SVBSRCkgZW4gLmF2aS4gTGEgY2FyYXR1bGEgc2UgZXNjcmliZSBTSUVNUFJFCmNv
:::biBtdXRhZ2VuLCBudW5jYSB2aWEgRW1iZWRUaHVtYm5haWwgZGUgeXQtZGxwOiBz
:::dXMgbWV0b2RvcwppbnRlcm5vcyBjYW1iaWFuIGVudHJlIHZlcnNpb25lcyB5IGZ1
:::ZXJvbiBsYSBmdWVudGUgZGUgcG9ydGFkYXMKUE5HL21hbCBjb252ZXJ0aWRhcyBx
:::dWUgaGFjaWFuIHF1ZSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9zCmRlc2NhcnRh
:::cmFuIHRhbWJpZW4gYXJ0aXN0YSB5IGFsYnVtLgoKRGVzZGUgbGEgdjIuMTYgbG9z
:::IC5tNGEgbGxldmFuIEFERU1BUyBlbCBNSVNNTyB0YWcgSUQzdjIuNCBkZWwgTVAz
:::CihhcnRpc3RhLCBhbGJ1bSwgdGl0dWxvLCBhbm8sIFVSTCB5IGNhcmF0dWxhIEpQ
:::RUcpIGRlbnRybyBkZSB1bmEgY2FqYQonZnJlZScgYWwgaW5pY2lvIGRlbCBhcmNo
:::aXZvLCBjb24gbGFzIHRhYmxhcyBzdGNvL2NvNjQgcmVhanVzdGFkYXM6CmVsIFNo
:::ZW5qdSBpZ25vcmEgbG9zIGF0b21vcyBNUDQgKHByb2JhZG8gZW4gdjIuNy92Mi44
:::KSBwZXJvIGxlZSBlbApJRDMgZGUgbG9zIE1QMywgeSB1bmEgY2FqYSAnZnJlZScg
:::dmFsaWRhIGRlbGFudGUgZGVsIGZ0eXAgbWFudGllbmUgZWwKYXJjaGl2byAxMDAl
:::IHJlcHJvZHVjaWJsZSAodW4gSUQzIGNydWRvIGFudGVzIGRlIGZ0eXAgZGFiYSAi
:::ZXJyb3IiIGVuCmVsIGZpcm13YXJlIHkgbm8gc2UgcmVwcm9kdWNpYSBuYWRhKS4K
:::ClVzbzogIHB5dGhvbiBkZXNjYXJnYWRvci5weSAgIChvIGRvYmxlIGNsaWMgZW4g
:::RGVzY2FyZ2Fkb3JNdXNpY2EuYmF0KQpTaSBsYSBVUkwgcGVydGVuZWNlIGEgdW5h
:::IGxpc3RhIGRlIHJlcHJvZHVjY2lvbiwgZWwgcHJvZ3JhbWEgcHJlZ3VudGEKc2kg
:::YmFqYXIgc29sbyBsYSBjYW5jaW9uIHBlZ2FkYSBvIGxhIHBsYXlsaXN0IGNvbXBs
:::ZXRhIChjb24gdW5hIHBhdXNhCmRlIDIgcyBlbnRyZSBjYW5jaW9uZXMgcGFyYSBu
:::byBzYXR1cmFyIGEgWW91VHViZSkuCiIiIgoKaW1wb3J0IGpzb24KaW1wb3J0IG9z
:::CmltcG9ydCBxdWV1ZQppbXBvcnQgcmUKaW1wb3J0IHNodXRpbAppbXBvcnQgc3Vi
:::cHJvY2VzcwppbXBvcnQgc3lzCmltcG9ydCB0ZW1wZmlsZQppbXBvcnQgdGhyZWFk
:::aW5nCmltcG9ydCB0aW1lCmltcG9ydCB0cmFjZWJhY2sKZnJvbSBwYXRobGliIGlt
:::cG9ydCBQYXRoCmZyb20gdXJsbGliLnBhcnNlIGltcG9ydCBwYXJzZV9xcywgdXJs
:::ZW5jb2RlLCB1cmxwYXJzZSwgdXJsdW5wYXJzZQpmcm9tIHVybGxpYi5yZXF1ZXN0
:::IGltcG9ydCB1cmxvcGVuCgpBUFBfViA9ICcyLjE2JwpBUFBfRElSID0gUGF0aChf
:::X2ZpbGVfXykucmVzb2x2ZSgpLnBhcmVudApSVVRBX0FKVVNURVMgPSBBUFBfRElS
:::IC8gJ2FqdXN0ZXMuanNvbicKTE9HX0VSUk9SRVMgPSBBUFBfRElSIC8gJ2Rlc2Nh
:::cmdhZG9yX2Vycm9yZXMubG9nJwoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHNhbGlkYQoj
:::IEFsIGVqZWN1dGFyc2UgY29uIHB5dGhvbncuZXhlIChzaW4gY29uc29sYSkgc3Rk
:::b3V0L3N0ZGVyciBzb24gTm9uZToKIyBjdWFscXVpZXIgcHJpbnQgZmFsbGFyaWEu
:::IExvcyByZWRpcmlnaW1vcyBhIHVuIHNpdGlvIHNlZ3Vyby4KdHJ5OgogICAgaWYg
:::c3lzLnN0ZG91dCBpcyBOb25lOgogICAgICAgIHN5cy5zdGRvdXQgPSBvcGVuKG9z
:::LmRldm51bGwsICd3JywgZW5jb2Rpbmc9J3V0Zi04JykKZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgIHBhc3MKdHJ5OgogICAgaWYgc3lzLnN0ZGVyciBpcyBOb25lOgogICAg
:::ICAgIHN5cy5zdGRlcnIgPSBvcGVuKExPR19FUlJPUkVTLCAnYScsIGVuY29kaW5n
:::PSd1dGYtOCcpCmV4Y2VwdCBFeGNlcHRpb246CiAgICBwYXNzCgoKZGVmIF9yZWNv
:::bmZpZ3VyYXJfc2FsaWRhKCk6CiAgICAiIiJFdml0YSBjcmFzaGVzIHBvciBjYXJh
:::Y3RlcmVzIHJhcm9zIHNpIGxhIHNhbGlkYSBzZSByZWRpcmlnZS4iIiIKICAgIGZv
:::ciBzIGluIChzeXMuc3Rkb3V0LCBzeXMuc3RkZXJyKToKICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgIGlmIHMgYW5kIGhhc2F0dHIocywgJ3JlY29uZmlndXJlJyk6CiAg
:::ICAgICAgICAgICAgICBzLnJlY29uZmlndXJlKGVycm9ycz0ncmVwbGFjZScpCiAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwoKCiMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSB0a2ludGVyCnRyeToKICAgIGltcG9ydCB0a2ludGVyIGFz
:::IHRrCiAgICBmcm9tIHRraW50ZXIgaW1wb3J0IGZpbGVkaWFsb2csIG1lc3NhZ2Vi
:::b3gsIHR0awogICAgZnJvbSB0a2ludGVyLnNjcm9sbGVkdGV4dCBpbXBvcnQgU2Ny
:::b2xsZWRUZXh0CiAgICBUS19PSyA9IFRydWUKZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::IFRLX09LID0gRmFsc2UKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gYWp1c3RlcwpkZWYg
:::X2NhcnBldGFfbXVzaWNhKCk6CiAgICAiIiJDYXJwZXRhICdNdXNpY2EnIHJlYWwg
:::ZGVsIHVzdWFyaW8gKEZPTERFUklEX011c2ljIGRlIFdpbmRvd3MpLiIiIgogICAg
:::aWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgIHRyeToKICAgICAgICAgICAgaW1w
:::b3J0IGN0eXBlcwoKICAgICAgICAgICAgY2xhc3MgX0dVSUQoY3R5cGVzLlN0cnVj
:::dHVyZSk6CiAgICAgICAgICAgICAgICBfZmllbGRzXyA9IFsoJ0QxJywgY3R5cGVz
:::LmNfdWxvbmcpLCAoJ0QyJywgY3R5cGVzLmNfdXNob3J0KSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICgnRDMnLCBjdHlwZXMuY191c2hvcnQpLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgKCdENCcsIGN0eXBlcy5jX3VieXRlICogOCld
:::CgogICAgICAgICAgICBtdXNpY2EgPSBfR1VJRCgweDRCRDhENTcxLCAweDZEMTks
:::IDB4NDhEMywKICAgICAgICAgICAgICAgICAgICAgICAgICAgKGN0eXBlcy5jX3Vi
:::eXRlICogOCkoMHhCRSwgMHg5NywgMHgwMywgMHgzOCwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgMHg1RiwgMHg3RiwgMHhD
:::NSwgMHhDRSkpCiAgICAgICAgICAgIHB0ciA9IGN0eXBlcy5jX3djaGFyX3AoKQog
:::ICAgICAgICAgICBpZiBjdHlwZXMud2luZGxsLnNoZWxsMzIuU0hHZXRLbm93bkZv
:::bGRlclBhdGgoCiAgICAgICAgICAgICAgICAgICAgY3R5cGVzLmJ5cmVmKG11c2lj
:::YSksIDAsIE5vbmUsCiAgICAgICAgICAgICAgICAgICAgY3R5cGVzLmJ5cmVmKHB0
:::cikpID09IDAgYW5kIHB0ci52YWx1ZToKICAgICAgICAgICAgICAgIHJ1dGEgPSBw
:::dHIudmFsdWUKICAgICAgICAgICAgICAgIGN0eXBlcy53aW5kbGwub2xlMzIuQ29U
:::YXNrTWVtRnJlZShwdHIpCiAgICAgICAgICAgICAgICByZXR1cm4gcnV0YQogICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKICAgIHJldHVy
:::biBzdHIoUGF0aC5ob21lKCkgLyAnTXVzaWMnKQoKCmRlZiBfZGVzdGlub19hcHBk
:::YXRhX3ZpZWpvKCk6CiAgICAiIiJDYXJwZXRhIGRlbCBwcm9ncmFtYSAoZXJhIGVs
:::IGRlc3Rpbm8gcG9yIGRlZmVjdG8gZW4gbGEgdjIuMikuIiIiCiAgICBiYXNlID0g
:::b3MuZW52aXJvbi5nZXQoJ0FQUERBVEEnKSBvciBzdHIoUGF0aC5ob21lKCkgLyAn
:::QXBwRGF0YScgLyAnUm9hbWluZycpCiAgICByZXR1cm4gc3RyKFBhdGgoYmFzZSkg
:::LyAnTXVzaWtBTEFOJykKCgpkZWYgX2Rlc3Rpbm9fcG9yX2RlZmVjdG8oKToKICAg
:::ICIiIkxvcyBhcmNoaXZvcyBzZSBndWFyZGFuIGVuIGxhIGNhcnBldGEgTXVzaWNh
:::IGRlbCB1c3VhcmlvLiIiIgogICAgcmV0dXJuIF9jYXJwZXRhX211c2ljYSgpCgoK
:::QUpVU1RFU19ERUZFQ1RPID0gewogICAgJ2Rlc3Rpbm8nOiBfZGVzdGlub19wb3Jf
:::ZGVmZWN0bygpLAogICAgJ3RlbWEnOiAnT3NjdXJvJywKICAgICdmb3JtYXRvJzog
:::J0FBQycsCiAgICAnY2FsaWRhZCc6ICcxMjhrJywKICAgICdlbWJlYmVyJzogVHJ1
:::ZSwKICAgICdjb29raWVzJzogJycsICAgICMgdjIuOTogbmF2ZWdhZG9yIGN1eWFz
:::IGNvb2tpZXMgdXNhciBzaSBZb3VUdWJlIGJsb3F1ZWEKfQoKCmRlZiBjYXJnYXJf
:::YWp1c3RlcygpOgogICAgYSA9IGRpY3QoQUpVU1RFU19ERUZFQ1RPKQogICAgdHJ5
:::OgogICAgICAgIGEudXBkYXRlKGpzb24ubG9hZHMoUlVUQV9BSlVTVEVTLnJlYWRf
:::dGV4dChlbmNvZGluZz0ndXRmLTgnKSkpCiAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgIHBhc3MKICAgIGEucG9wKCduYXZlZ2Fkb3InLCBOb25lKSAgIyB2Mi4y
:::IG8gYW50ZXJpb3I6IGxhIHNlY2Npb24gZGUgY29va2llcyB5YSBubyBleGlzdGUK
:::ICAgICMgbWlncmFjaW9uZXMgZGVsIGRlc3Rpbm8gZGUgZ3VhcmRhZG86CiAgICAj
:::ICDCtyB2Mi4wLzIuMSB1c2FiYSBNdXNpYy9ZVERvd25sb2FkZXIKICAgICMgIMK3
:::IHYyLjIgdXNhYmEgbGEgY2FycGV0YSBkZWwgcHJvZ3JhbWEgKEFwcERhdGFcUm9h
:::bWluZ1xNdXNpa0FMQU4pCiAgICAjIERlc2RlIGxhIHYyLjMgZWwgZGVzdGlubyBw
:::b3IgZGVmZWN0byBlcyBsYSBjYXJwZXRhIE11c2ljYSBkZWwgdXN1YXJpbywKICAg
:::ICMgYXNpIHF1ZSBzaSBlbCBhanVzdGUgYXB1bnRhIGEgY3VhbHF1aWVyYSBkZSBs
:::b3MgZG9zLCBzZSBhY3R1YWxpemEuCiAgICBkZXN0aW5vID0gc3RyKGEuZ2V0KCdk
:::ZXN0aW5vJykgb3IgJycpLnJlcGxhY2UoJ1xcJywgJy8nKS5yc3RyaXAoJy8nKS5s
:::b3dlcigpCiAgICBpZiAneXRkb3dubG9hZGVyJyBpbiBkZXN0aW5vOgogICAgICAg
:::IGFbJ2Rlc3Rpbm8nXSA9IEFKVVNURVNfREVGRUNUT1snZGVzdGlubyddCiAgICBl
:::bHNlOgogICAgICAgIHZpZWpvID0gX2Rlc3Rpbm9fYXBwZGF0YV92aWVqbygpLnJl
:::cGxhY2UoJ1xcJywgJy8nKS5yc3RyaXAoJy8nKS5sb3dlcigpCiAgICAgICAgaWYg
:::ZGVzdGlubyBhbmQgKGRlc3Rpbm8gPT0gdmllam8KICAgICAgICAgICAgICAgICAg
:::ICAgICAgb3IgZGVzdGluby5zdGFydHN3aXRoKHZpZWpvICsgJy8nKSk6CiAgICAg
:::ICAgICAgIGFbJ2Rlc3Rpbm8nXSA9IEFKVVNURVNfREVGRUNUT1snZGVzdGlubydd
:::CiAgICByZXR1cm4gYQoKCmRlZiBndWFyZGFyX2FqdXN0ZXMoKToKICAgIHRyeToK
:::ICAgICAgICBSVVRBX0FKVVNURVMud3JpdGVfdGV4dCgKICAgICAgICAgICAganNv
:::bi5kdW1wcyhBSlVTVEVTLCBlbnN1cmVfYXNjaWk9RmFsc2UsIGluZGVudD0yKSwK
:::ICAgICAgICAgICAgZW5jb2Rpbmc9J3V0Zi04JykKICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgcGFzcwoKCkFKVVNURVMgPSBjYXJnYXJfYWp1c3RlcygpCgoK
:::IyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tIHV0aWxzCmRlZiBmbXRfdGFtKG4pOgogICAgaWYg
:::bm90IG46CiAgICAgICAgcmV0dXJuICfigJQnCiAgICBuID0gZmxvYXQobikKICAg
:::IGZvciB1IGluICgnQicsICdLaUInLCAnTWlCJywgJ0dpQicpOgogICAgICAgIGlm
:::IG4gPCAxMDI0IG9yIHUgPT0gJ0dpQic6CiAgICAgICAgICAgIHJldHVybiBmJ3tp
:::bnQobil9IHt1fScgaWYgdSA9PSAnQicgZWxzZSBmJ3tuOi4xZn0ge3V9JwogICAg
:::ICAgIG4gLz0gMTAyNAoKCmRlZiBmbXRfdGllbShzKToKICAgIGlmIHMgaXMgTm9u
:::ZToKICAgICAgICByZXR1cm4gJ+KAlCcKICAgIHMgPSBpbnQocykKICAgIGgsIHIg
:::PSBkaXZtb2QocywgMzYwMCkKICAgIG0sIHggPSBkaXZtb2QociwgNjApCiAgICBy
:::ZXR1cm4gZid7aH06e206MDJkfTp7eDowMmR9JyBpZiBoIGVsc2UgZid7bTowMmR9
:::Ont4OjAyZH0nCgoKZGVmIGxpbXBpYXJfbm9tYnJlKHQpOgogICAgdCA9IHJlLnN1
:::YihyJ1s8PjoiL1xcfD8qXHgwMC1ceDFmXScsICdfJywgc3RyKHQpKS5zdHJpcCgn
:::IC4nKQogICAgcmV0dXJuIHRbOjE1MF0gb3IgJ3Npbl90aXR1bG8nCgoKZGVmIHNp
:::bl9wbGF5bGlzdCh1cmwpOgogICAgIiIiUXVpdGEgZWwgcGFyw6FtZXRybyBsaXN0
:::PSBkZSBsYSBVUkwgKG1vZG8gc29sbyB2aWRlbykuIiIiCiAgICB0cnk6CiAgICAg
:::ICAgcCA9IHVybHBhcnNlKHVybCkKICAgICAgICBxID0gcGFyc2VfcXMocC5xdWVy
:::eSkKICAgICAgICBpZiAnbGlzdCcgaW4gcToKICAgICAgICAgICAgZGVsIHFbJ2xp
:::c3QnXQogICAgICAgICAgICByZXR1cm4gdXJsdW5wYXJzZShwLl9yZXBsYWNlKHF1
:::ZXJ5PXVybGVuY29kZShxLCBkb3NlcT1UcnVlKSkpLCBUcnVlCiAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAgIHJldHVybiB1cmwsIEZhbHNlCgoK
:::ZGVmIGVzX3VybF9wbGF5bGlzdCh1cmwpOgogICAgIiIiVHJ1ZSBzaSBsYSBVUkwg
:::cGVydGVuZWNlIGEgdW5hIGxpc3RhIGRlIHJlcHJvZHVjY2nDs24gKGxsZXZhIGxp
:::c3Q9KS4iIiIKICAgIHRyeToKICAgICAgICByZXR1cm4gJ2xpc3QnIGluIHBhcnNl
:::X3FzKHVybHBhcnNlKHVybCkucXVlcnkpCiAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBlc19zb2xvX2xpc3RhKHVybCk6CiAg
:::ICAiIiJUcnVlIHNpIGxhIFVSTCBlcyB1bmEgcGxheWxpc3QgcHVyYSwgc2luIHZp
:::ZGVvIGluZGl2aWR1YWwgKHNpbiB2PSkuIiIiCiAgICB0cnk6CiAgICAgICAgcCA9
:::IHVybHBhcnNlKHVybCkKICAgICAgICBpZiAndicgaW4gcGFyc2VfcXMocC5xdWVy
:::eSkgb3IgJ3lvdXR1LmJlJyBpbiAocC5uZXRsb2Mgb3IgJycpOgogICAgICAgICAg
:::ICByZXR1cm4gRmFsc2UKICAgICAgICByZXR1cm4gKHAucGF0aCBvciAnJykucnN0
:::cmlwKCcvJykuZW5kc3dpdGgoJy9wbGF5bGlzdCcpCiAgICBleGNlcHQgRXhjZXB0
:::aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBhYnJpcl9jYXJwZXRhKHJ1
:::dGEpOgogICAgdHJ5OgogICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAg
:::ICAgICAgb3Muc3RhcnRmaWxlKHN0cihydXRhKSkgICMgbm9xYTogc29sbyBXaW5k
:::b3dzCiAgICAgICAgZWxzZToKICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3Blbihb
:::J3hkZy1vcGVuJywgc3RyKHJ1dGEpXSkKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAg
:::ICAgICAgcGFzcwoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBmZm1wZWcKZGVmIGJ1c2Nh
:::cl9mZm1wZWcoKToKICAgIGV4ZSA9IHNodXRpbC53aGljaCgnZmZtcGVnJykKICAg
:::IGlmIGV4ZToKICAgICAgICByZXR1cm4gUGF0aChleGUpCiAgICBjYW5kaWRhdG9z
:::ID0gWwogICAgICAgIEFQUF9ESVIgLyAnZmZtcGVnJyAvICdiaW4nIC8gJ2ZmbXBl
:::Zy5leGUnLAogICAgICAgIEFQUF9ESVIgLyAnZmZtcGVnJyAvICdiaW4nIC8gJ2Zm
:::bXBlZycsCiAgICAgICAgQVBQX0RJUiAvICdydW50aW1lJyAvICdmZm1wZWcuZXhl
:::JywKICAgIF0KICAgIGZvciBwIGluIGNhbmRpZGF0b3M6CiAgICAgICAgaWYgcC5l
:::eGlzdHMoKToKICAgICAgICAgICAgcmV0dXJuIHAKICAgIHJldHVybiBOb25lCgoK
:::ZGVmIGJ1c2Nhcl9mZnByb2JlKGZmbXBlZyk6CiAgICBpZiBmZm1wZWcgaXMgTm9u
:::ZToKICAgICAgICByZXR1cm4gc2h1dGlsLndoaWNoKCdmZnByb2JlJykKICAgIHAg
:::PSBmZm1wZWcud2l0aF9uYW1lKCdmZnByb2JlLmV4ZScgaWYgb3MubmFtZSA9PSAn
:::bnQnIGVsc2UgJ2ZmcHJvYmUnKQogICAgaWYgcC5leGlzdHMoKToKICAgICAgICBy
:::ZXR1cm4gcAogICAgcmV0dXJuIHNodXRpbC53aGljaCgnZmZwcm9iZScpCgoKWVRf
:::RExQID0gTm9uZSAgICMgbcOzZHVsbyB5dF9kbHA7IHNlIHJlbGxlbmEgZW4gY29t
:::cHJvYmFyX2VudG9ybm8oKQpGRk1QRUcgPSBOb25lICAgIyBydXRhIGRlIGZmbXBl
:::ZwpGRlBST0JFID0gTm9uZSAgIyBydXRhIGRlIGZmcHJvYmUKCgpkZWYgY29tcHJv
:::YmFyX2VudG9ybm8oKToKICAgIGdsb2JhbCBZVF9ETFAsIEZGTVBFRywgRkZQUk9C
:::RQogICAgdHJ5OgogICAgICAgIGltcG9ydCB5dF9kbHAgYXMgbW9kCiAgICAgICAg
:::WVRfRExQID0gbW9kCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MK
:::ICAgIEZGTVBFRyA9IGJ1c2Nhcl9mZm1wZWcoKQogICAgRkZQUk9CRSA9IGJ1c2Nh
:::cl9mZnByb2JlKEZGTVBFRykKCgpjbGFzcyBSZWdpc3RybzoKICAgICIiIkxvZ2dl
:::ciBwYXJhIHl0LWRscDogcmVlbnbDrWEgYXZpc29zL2Vycm9yZXMgYWwgcmVnaXN0
:::cm8gZGUgbGEgR1VJLiIiIgoKICAgIGRlZiBfX2luaXRfXyhzZWxmKToKICAgICAg
:::ICBzZWxmLmxvZyA9IE5vbmUgICMgbGEgR1VJIGxvIGNvbmVjdGE6IGxvZyhtZW5z
:::YWplLCBldGlxdWV0YSkKCiAgICBkZWYgZGVidWcoc2VsZiwgbSk6CiAgICAgICAg
:::cGFzcwoKICAgICMgQXZpc29zIGludGVybm9zIGRlIHl0LWRscCBxdWUgc29sbyBt
:::ZXRlbiBydWlkbyBlbiBlbCByZWdpc3Ryby4KICAgICMgdjIuMTM6IFlvdVR1YmUg
:::ZW1pdGUgdHJlcyBhdmlzb3MgSU5GT1JNQVRJVk9TIGVuIGNhc2kgdG9kYXMgbGFz
:::CiAgICAjIGRlc2NhcmdhcyAoZXhwZXJpbWVudG9zIFNBQlIgeSBkZWwgUE8gVG9r
:::ZW4pLiBObyBpbXBpZGVuIGJhamFyIGxhCiAgICAjIGNhbmNpb24gLS0gbG9zIGZv
:::cm1hdG9zIGRlIGFuZHJvaWQvaW9zIHNpZ3VlbiBmdW5jaW9uYW5kbyAtLSBwZXJv
:::CiAgICAjIGVzY3JpdG9zIGVuIGFtYXJpbGxvIGFzdXN0YW46IHBhcmVjZSBxdWUg
:::YWxnbyBzYWxpbyBtYWwgY3VhbmRvIGVuCiAgICAjIHJlYWxpZGFkIHRvZG8gZnVl
:::IGJpZW4uIFNlIHF1ZWRhbiBmdWVyYSBkZWwgcmVnaXN0cm86CiAgICBBVklTT1Nf
:::UlVJRE9TT1MgPSAoCiAgICAgICAgJ05vIHN1cHBvcnRlZCBKYXZhU2NyaXB0IHJ1
:::bnRpbWUnLCAnRUpTJywKICAgICAgICAjICIuLi4gWW91VHViZSBtYXkgaGF2ZSBl
:::bmFibGVkIHRoZSBTQUJSLW9ubHkgc3RyZWFtaW5nIGV4cGVyaW1lbnQuLi4iCiAg
:::ICAgICAgJ1NBQlInLAogICAgICAgICMgIlNvbWUgYW5kcm9pZC9pb3MvdHYgY2xp
:::ZW50IGh0dHBzIGZvcm1hdHMgaGF2ZSBiZWVuIHNraXBwZWQuLi4iCiAgICAgICAg
:::J2Zvcm1hdHMgaGF2ZSBiZWVuIHNraXBwZWQnLAogICAgICAgICMgIm13ZWIgY2xp
:::ZW50IGh0dHBzIGZvcm1hdHMgcmVxdWlyZSBhIEdWUyBQTyBUb2tlbi4uLiIKICAg
:::ICAgICAnUE8gVG9rZW4nLAogICAgKQoKICAgIGRlZiB3YXJuaW5nKHNlbGYsIG0p
:::OgogICAgICAgIG0gPSBzdHIobSkuc3RyaXAoKQogICAgICAgIGlmIG5vdCBtIG9y
:::IGFueSh4IGluIG0gZm9yIHggaW4gc2VsZi5BVklTT1NfUlVJRE9TT1MpOgogICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICBpZiBzZWxmLmxvZzoKICAgICAgICAgICAg
:::c2VsZi5sb2cobSwgJ2F2aXNvJykKCiAgICBkZWYgZXJyb3Ioc2VsZiwgbSk6CiAg
:::ICAgICAgbSA9IHN0cihtKS5zdHJpcCgpCiAgICAgICAgaWYgbSBhbmQgc2VsZi5s
:::b2c6CiAgICAgICAgICAgIHNlbGYubG9nKG0sICdlcnJvcicpCgoKUkVHSVNUUk8g
:::PSBSZWdpc3RybygpCgojIHYyLjEyOiBiaXRyYXRlIChrYnBzKSBkZWwgYXVkaW8g
:::cXVlIFlvdVR1YmUgZW50cmVnbyBlbiBsYSB1bHRpbWEKIyBkZXNjYXJnYSAobG8g
:::cmVsbGVuYSBlbCBob29rIGRlIHByb2dyZXNvIGFsIHRlcm1pbmFyIGRlIGJhamFy
:::KS4gU2lydmUKIyBwYXJhIGRlY2lyIGVuIGVsIG1lbnNhamUgZmluYWwgc2kgc2Ug
:::Y29uc2lndWlvIGxhIGNhbGlkYWQgcGVkaWRhIG8gc2kKIyBZb3VUdWJlIHNvbG8g
:::dGVuaWEgdW5hIGZ1ZW50ZSBhbGdvIG1hcyBiYWphLgpfRlVFTlRFID0geydhYnIn
:::OiBOb25lfQoKTk9NQlJFU19QUCA9IHsKICAgICdGRm1wZWdFeHRyYWN0QXVkaW8n
:::OiAnQ29udmlydGllbmRvIGVsIGF1ZGlvIGNvbiBGRm1wZWcnLAogICAgJ0V4dHJh
:::Y3RBdWRpbyc6ICdDb252aXJ0aWVuZG8gZWwgYXVkaW8nLAogICAgJ0ZGbXBlZ1Ro
:::dW1ibmFpbHNDb252ZXJ0b3InOiAnQ29udmlydGllbmRvIGxhIGNhcsOhdHVsYSBh
:::IEpQRycsCiAgICAnVGh1bWJuYWlsc0NvbnZlcnRvcic6ICdDb252aXJ0aWVuZG8g
:::bGEgY2Fyw6F0dWxhJywKICAgICdGRm1wZWdNZXRhZGF0YSc6ICdFc2NyaWJpZW5k
:::byBldGlxdWV0YXMgKHTDrXR1bG8vYXJ0aXN0YSknLAogICAgJ01ldGFkYXRhJzog
:::J0VzY3JpYmllbmRvIGV0aXF1ZXRhcycsCiAgICAnRW1iZWRUaHVtYm5haWwnOiAn
:::SW5jcnVzdGFuZG8gbGEgY2Fyw6F0dWxhJywKICAgICdNb3ZlRmlsZXMnOiAnT3Jn
:::YW5pemFuZG8gYXJjaGl2b3MnLAogICAgJ0ZGbXBlZ01lcmdlcic6ICdVbmllbmRv
:::IHBpc3RhcyBkZSB2aWRlbyB5IGF1ZGlvJywKICAgICdNZXJnZXInOiAnVW5pZW5k
:::byBwaXN0YXMnLAogICAgJ0ZGbXBlZ1ZpZGVvQ29udmVydG9yJzogJ0NvbnZpcnRp
:::ZW5kbyBlbCB2aWRlbycsCiAgICAnVmlkZW9Db252ZXJ0b3InOiAnQ29udmlydGll
:::bmRvIGVsIHZpZGVvJywKfQoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGZvcm1hdG9zCkZP
:::Uk1BVE9TID0gewogICAgJ0FBQyc6IGRpY3QodGV4dG89J0FBQyAoLm00YSknLCBl
:::eHQ9J200YScsCiAgICAgICAgICAgICAgICBjYWxpZGFkZXM9Wyc5NmsnLCAnMTI4
:::ayddLCBkZWZlY3RvPScxMjhrJyksCiAgICAnTVAzJzogZGljdCh0ZXh0bz0nTVAz
:::ICgubXAzKScsIGV4dD0nbXAzJywKICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1b
:::Jzk2aycsICcxMjhrJywgJzE5MmsnLCAnMjU2aycsICczMjBrJ10sCiAgICAgICAg
:::ICAgICAgICBkZWZlY3RvPSczMjBrJyksCiAgICAnRkxBQyc6IGRpY3QodGV4dG89
:::J0ZMQUMgKC5mbGFjKScsIGV4dD0nZmxhYycsCiAgICAgICAgICAgICAgICAgY2Fs
:::aWRhZGVzPVsnc2luIHBlcmRpZGEnXSwgZGVmZWN0bz0nc2luIHBlcmRpZGEnKSwK
:::ICAgICdXQVYnOiBkaWN0KHRleHRvPSdXQVYgKC53YXYpJywgZXh0PSd3YXYnLAog
:::ICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsnc2luIHBlcmRpZGEnXSwgZGVmZWN0
:::bz0nc2luIHBlcmRpZGEnKSwKICAgICdXTUEnOiBkaWN0KHRleHRvPSdXTUEgKC53
:::bWEpJywgZXh0PSd3bWEnLAogICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsnOTZr
:::JywgJzEyOGsnXSwgZGVmZWN0bz0nMTI4aycpLAogICAgJ0FWSSc6IGRpY3QodGV4
:::dG89J0FWSSAtIHNoZWlqdSAxLjgiICgxMjh4MTYwKScsIGV4dD0nYXZpJywKICAg
:::ICAgICAgICAgICAgIGNhbGlkYWRlcz1bJzEyOHgxNjAgwrcgMTYgZnBzJ10sIGRl
:::ZmVjdG89JzEyOHgxNjAgwrcgMTYgZnBzJyksCn0KCgojIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0gcHJvZ3Jlc28KZGVmIGhvb2tzX2d1aShjb2xhKToKICAgICIiIkNyZWEgbG9z
:::IGhvb2tzIGRlIHl0LWRscCBxdWUgcHVibGljYW4gZXZlbnRvcyBlbiBsYSBjb2xh
:::IGRlIGxhIEdVSS4iIiIKICAgIGVzdGFkbyA9IHsndGl0dWxvJzogRmFsc2UsICdw
:::cF91bHQnOiBOb25lfQoKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAg
:::IGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgZGVmIHByb2dyZXNvKGQpOgog
:::ICAgICAgIGlmIGRbJ3N0YXR1cyddID09ICdkb3dubG9hZGluZyc6CiAgICAgICAg
:::ICAgIGlmIG5vdCBlc3RhZG9bJ3RpdHVsbyddOgogICAgICAgICAgICAgICAgaW5m
:::byA9IGQuZ2V0KCdpbmZvX2RpY3QnKSBvciB7fQogICAgICAgICAgICAgICAgdCA9
:::IGluZm8uZ2V0KCd0aXRsZScpIG9yIFBhdGgoZC5nZXQoJ2ZpbGVuYW1lJykgb3Ig
:::JycpLnN0ZW0KICAgICAgICAgICAgICAgIGlmIHQ6CiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCfimaogJyArIHN0cih0KVs6OTBdLCAndGl0dWxvJykKICAgICAgICAg
:::ICAgICAgICAgICBlc3RhZG9bJ3RpdHVsbyddID0gVHJ1ZQogICAgICAgICAgICB0
:::b3RhbCA9IGQuZ2V0KCd0b3RhbF9ieXRlcycpIG9yIGQuZ2V0KCd0b3RhbF9ieXRl
:::c19lc3RpbWF0ZScpIG9yIDAKICAgICAgICAgICAgZG9uZSA9IGQuZ2V0KCdkb3du
:::bG9hZGVkX2J5dGVzJywgMCkKICAgICAgICAgICAgdmVsID0gZC5nZXQoJ3NwZWVk
:::JykKICAgICAgICAgICAgZXRhID0gZC5nZXQoJ2V0YScpCiAgICAgICAgICAgIGlm
:::IHRvdGFsOgogICAgICAgICAgICAgICAgcGN0ID0gZG9uZSAvIHRvdGFsICogMTAw
:::CiAgICAgICAgICAgICAgICB0ZXh0byA9IGYne3BjdDo1LjFmfSUgwrcge2ZtdF90
:::YW0oZG9uZSl9IC8ge2ZtdF90YW0odG90YWwpfScKICAgICAgICAgICAgICAgIGlm
:::IHZlbDoKICAgICAgICAgICAgICAgICAgICB0ZXh0byArPSBmJyDCtyB7Zm10X3Rh
:::bSh2ZWwpfS9zJwogICAgICAgICAgICAgICAgaWYgZXRhIGlzIG5vdCBOb25lOgog
:::ICAgICAgICAgICAgICAgICAgIHRleHRvICs9IGYnIMK3IHF1ZWRhbiB7Zm10X3Rp
:::ZW0oZXRhKX0nCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCBwY3Qs
:::IHRleHRvKSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHYgPSBm
:::J3tmbXRfdGFtKHZlbCl9L3MnIGlmIHZlbCBlbHNlICcnCiAgICAgICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ3Byb2cnLCBOb25lLCBmJ3tmbXRfdGFtKGRvbmUpfSDCtyB7
:::dn0nKSkKICAgICAgICBlbGlmIGRbJ3N0YXR1cyddID09ICdmaW5pc2hlZCc6CiAg
:::ICAgICAgICAgIGVzdGFkb1sncHBfdWx0J10gPSBOb25lCiAgICAgICAgICAgICMg
:::djIuMTI6IHJlY29yZGFyIGxhIGNhbGlkYWQgUkVBTCBxdWUgWW91VHViZSBlbnRy
:::ZWdvIChlbAogICAgICAgICAgICAjIGZvcm1hdG8gZWxlZ2lkbyBwdWVkZSBzZXIg
:::bWFzIGJham8gcXVlIGVsIHBlZGlkbykuIFNvbG8gc2UKICAgICAgICAgICAgIyBh
:::Y2VwdGEgc2kgdHJhZSBiaXRyYXRlOiBsYSBtaW5pYXR1cmEgbm8gbG8gdHJhZSB5
:::IG5vIGRlYmUKICAgICAgICAgICAgIyBtYWNoYWNhciBlbCB2YWxvci4KICAgICAg
:::ICAgICAgaW5mID0gZC5nZXQoJ2luZm9fZGljdCcpIG9yIHt9CiAgICAgICAgICAg
:::IGFiciA9IGluZi5nZXQoJ2FicicpIG9yIGluZi5nZXQoJ3RicicpCiAgICAgICAg
:::ICAgIGlmIGlzaW5zdGFuY2UoYWJyLCAoaW50LCBmbG9hdCkpIGFuZCBhYnIgPiAw
:::OgogICAgICAgICAgICAgICAgX0ZVRU5URVsnYWJyJ10gPSBmbG9hdChhYnIpCiAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgJ0Rlc2NhcmdhIHJlY2liaWRhLiBQ
:::cm9jZXNhbmRvLi4uJywgJ2dyaXMnKSkKICAgICAgICAgICAgY29sYS5wdXQoKCdw
:::cm9nJywgMCwgJ1Byb2Nlc2FuZG8uLi4nKSkKCiAgICBkZWYgcG9zdHByb2Nlc28o
:::ZCk6CiAgICAgICAgaWYgZFsnc3RhdHVzJ10gPT0gJ3N0YXJ0ZWQnOgogICAgICAg
:::ICAgICBub20gPSAoZC5nZXQoJ3Bvc3Rwcm9jZXNzb3JfbmFtZScpCiAgICAgICAg
:::ICAgICAgICAgICBvciBkLmdldCgncG9zdHByb2Nlc3NvcicpIG9yICdQb3N0cHJv
:::Y2VzbycpCiAgICAgICAgICAgIGlmIG5vbSA9PSBlc3RhZG9bJ3BwX3VsdCddOgog
:::ICAgICAgICAgICAgICAgcmV0dXJuICAjIHl0LWRscCBhIHZlY2VzIGFudW5jaWEg
:::ZWwgbWlzbW8gcGFzbyBkb3MgdmVjZXMKICAgICAgICAgICAgZXN0YWRvWydwcF91
:::bHQnXSA9IG5vbQogICAgICAgICAgICB0ZXh0byA9IE5PTUJSRVNfUFAuZ2V0KG5v
:::bSwgbm9tKSArICcuLi4nCiAgICAgICAgICAgICMgdjIuMTI6IGxvcyBwYXNvcyBp
:::bnRlcm5vcyBzb2xvIHNlIHZlbiBlbiBsYSBiYXJyYSBkZQogICAgICAgICAgICAj
:::IHByb2dyZXNvOyBlbCByZWdpc3RybyBzZSBxdWVkYSBjb24gbG8gaW1wb3J0YW50
:::ZQogICAgICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCBOb25lLCB0ZXh0bykpCgog
:::ICAgcmV0dXJuIHByb2dyZXNvLCBwb3N0cHJvY2VzbwoKCmRlZiB0ZXh0b19jYWxp
:::ZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyk6CiAgICAiIiJTdWZpam8gZGVsIG1lbnNh
:::amUgZmluYWw6IMK/c2UgY29uc2lndWlvIGxhIGNhbGlkYWQgcGVkaWRhPwogICAg
:::Q29tcGFyYSBlbCBiaXRyYXRlIGRlbCBmb3JtYXRvIHF1ZSBZb3VUdWJlIGVudHJl
:::Z28gKF9GVUVOVEUsIHF1ZQogICAgcmVsbGVuYSBlbCBob29rIGRlIHByb2dyZXNv
:::KSBjb24gbGEgY2FsaWRhZCBzZWxlY2Npb25hZGEuIFNvbG8KICAgIGFwbGljYSBh
:::IGxvcyBmb3JtYXRvcyBjb24gYml0cmF0ZTogRkxBQy9XQVYgbm8gdGllbmVuICdj
:::YWxpZGFkJwogICAgcXVlIGNvbXBhcmFyIHkgZWwgQVZJIGVzIHZpZGVvLiBTaSBu
:::byBzZSBwdWRvIHNhYmVyIGxhIGZ1ZW50ZSwKICAgIG5vIHNlIGFuYWRlIG5hZGEg
:::KG1lam9yIGNhbGxhciBxdWUgaW52ZW50YXIpLiIiIgogICAgZXN0YWRvLCBmdWVu
:::dGUsIHBlZGlkYSA9IF92ZXJlZGljdG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9h
:::cmcpCiAgICBpZiBlc3RhZG8gPT0gJ2JhamEnOgogICAgICAgIHJldHVybiAoJyAg
:::wrcgIGNhbGlkYWQgYWxnbyBtw6FzIGJhamE6IFlvdVR1YmUgc29sbyBvZnJlY8Ot
:::YSB+JwogICAgICAgICAgICAgICAgZid7aW50KHJvdW5kKGZ1ZW50ZSkpfWsgZGUg
:::e3BlZGlkYX1rJykKICAgIGlmIGVzdGFkbyA9PSAnb2snOgogICAgICAgIHJldHVy
:::biBmJyAgwrcgIHtjbGF2ZX0ge3BlZGlkYX1rIChjYWxpZGFkIHNlbGVjY2lvbmFk
:::YSknCiAgICByZXR1cm4gJycKCgpkZWYgX3ZlcmVkaWN0b19jYWxpZGFkKGNsYXZl
:::LCBjYWxpZGFkX2FyZyk6CiAgICAiIiJ2Mi4xNDogc2VwYXJhIGVsIGp1aWNpbyBk
:::ZWwgdGV4dG8uIERldnVlbHZlIChlc3RhZG8sIGZ1ZW50ZSwKICAgIHBlZGlkYSkg
:::Y29uIGVzdGFkbyBlbjoKICAgICAgJ29rJyAgIC0+IGxhIGZ1ZW50ZSBlbnRyZWdh
:::ZGEgYWxjYW56YSAobyBjYXNpKSBsYSBjYWxpZGFkIHBlZGlkYQogICAgICAnYmFq
:::YScgLT4gWW91VHViZSBzb2xvIG9mcmVjaW8gdW5hIGZ1ZW50ZSBjbGFyYW1lbnRl
:::IG1hcyBiYWphCiAgICAgICcnICAgICAtPiBubyBzZSBwdWVkZSBqdXpnYXIgKGZv
:::cm1hdG8gc2luIGJpdHJhdGUgbyBmYWx0YSBlbCBkYXRvKSIiIgogICAgaWYgY2xh
:::dmUgbm90IGluICgnQUFDJywgJ01QMycsICdXTUEnKToKICAgICAgICByZXR1cm4g
:::JycsIE5vbmUsIDAKICAgIHRyeToKICAgICAgICBwZWRpZGEgPSBpbnQocmUuc3Vi
:::KHInW14wLTldJywgJycsIHN0cihjYWxpZGFkX2FyZykpKQogICAgZXhjZXB0IFZh
:::bHVlRXJyb3I6CiAgICAgICAgcmV0dXJuICcnLCBOb25lLCAwCiAgICBpZiBwZWRp
:::ZGEgPD0gMDoKICAgICAgICByZXR1cm4gJycsIE5vbmUsIDAKICAgIGZ1ZW50ZSA9
:::IF9GVUVOVEUuZ2V0KCdhYnInKQogICAgaWYgbm90IGZ1ZW50ZToKICAgICAgICBy
:::ZXR1cm4gJycsIE5vbmUsIHBlZGlkYQogICAgaWYgZnVlbnRlIDwgcGVkaWRhICog
:::MC45OgogICAgICAgIHJldHVybiAnYmFqYScsIGZsb2F0KGZ1ZW50ZSksIHBlZGlk
:::YQogICAgcmV0dXJuICdvaycsIGZsb2F0KGZ1ZW50ZSksIHBlZGlkYQoKCmRlZiBf
:::cmVlbXBsYXphcl9hcmNoaXZvKHZpZWpvLCBudWV2bywgZmluYWwpOgogICAgIiIi
:::djIuMTQ6IHN1c3RpdHV5ZSBsYSBkZXNjYXJnYSB2aWVqYSBwb3IgbGEgZGVsIHJl
:::aW50ZW50by4gTnVuY2EKICAgIGxldmFudGE6IHNpIGFsZ28gZmFsbGEgc2UgY29u
:::c2VydmEgbGEgdmllamEgKG5vIHNlIHBpZXJkZSBuYWRhKS4KICAgIERldnVlbHZl
:::IFRydWUgc2kgZWwgcmVlbXBsYXpvIHNhbGlvICh1c2FyICdmaW5hbCcpLiIiIgog
:::ICAgdHJ5OgogICAgICAgIGlmIHZpZWpvLmV4aXN0cygpOgogICAgICAgICAgICB2
:::aWVqby51bmxpbmsoKQogICAgICAgIHNodXRpbC5tb3ZlKHN0cihudWV2byksIHN0
:::cihmaW5hbCkpCiAgICAgICAgcmV0dXJuIFRydWUKICAgIGV4Y2VwdCBPU0Vycm9y
:::OgogICAgICAgIHRyeToKICAgICAgICAgICAgaWYgbnVldm8uZXhpc3RzKCk6CiAg
:::ICAgICAgICAgICAgICBudWV2by51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBPU0Vy
:::cm9yOgogICAgICAgICAgICBwYXNzCiAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVm
:::IHJlaW50ZW50b19jYWxpZGFkKHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJn
:::LCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAgICAgYXJjaGl2
:::bywgY29sYSk6CiAgICAiIiJ2Mi4xNDogc2kgbGEgY2FuY2lvbiBxdWVkbyBjb24g
:::dW5hIGNhbGlkYWQgbWFzIGJhamEgcXVlIGxhCiAgICBzZWxlY2Npb25hZGEsIHBy
:::ZWd1bnRhIGFsIHVzdWFyaW8gcXVlIGhhY2VyOgogICAgICAtIFJlaW50ZW50YXI6
:::IGJhamEgb3RyYSB2ZXogcG9yIG90cmFzIHZpYXMgKGNvbWJvIGFuZHJvaWRfdnIv
:::CiAgICAgICAgYW5kcm9pZC9pb3MsIHF1ZSBhIHZlY2VzIHRpZW5lIG1lam9yZXMg
:::ZnVlbnRlcykgYSB1bmEgY2FycGV0YQogICAgICAgIHRlbXBvcmFsIHkgc2UgcXVl
:::ZGEgY29uIGxhIE1FSk9SIGRlIGxhcyBkb3MgZGVzY2FyZ2FzLiBTaSBlbAogICAg
:::ICAgIHJlaW50ZW50byBmYWxsYSwgbGEgcHJpbWVyYSBubyBzZSB0b2NhLgogICAg
:::ICAtIENvbnNlcnZhcjogZGVqYSBsYSBkZXNjYXJnYSB0YWwgY3VhbC4KICAgIERl
:::dnVlbHZlIGxhIHJ1dGEgZmluYWwgKGxhIG1pc21hIG8gbGEgbWVqb3JhZGEpLiIi
:::IgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCds
:::b2cnLCBtLCB0KSkKCiAgICBlc3RhZG8sIGZ1ZW50ZTEsIHBlZGlkYSA9IF92ZXJl
:::ZGljdG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpCiAgICBpZiBlc3RhZG8g
:::IT0gJ2JhamEnIG9yIG5vdCBhcmNoaXZvOgogICAgICAgIHJldHVybiBhcmNoaXZv
:::CiAgICByZXNwID0gcXVldWUuUXVldWUoKQogICAgY29sYS5wdXQoKCdwcmVndW50
:::YXInLCAnTXVzaWtBTEFOIOKAlCBjYWxpZGFkIG3DoXMgYmFqYScsCiAgICAgICAg
:::ICAgICAgZifCq3thcmNoaXZvLnN0ZW1bOjYwXX3CuyBzZSBkZXNjYXJnw7MgY29u
:::IHVuYSBmdWVudGUgZGUgJwogICAgICAgICAgICAgIGYnfntpbnQocm91bmQoZnVl
:::bnRlMSkpfWsgZW4gdmV6IGRlIGxvcyB7cGVkaWRhfWsgJwogICAgICAgICAgICAg
:::ICdzZWxlY2Npb25hZG9zLlxuXG4nCiAgICAgICAgICAgICAgJ8K/TG8gaW50ZW50
:::byBkZSBudWV2byBwb3Igc2kgYWhvcmEgWW91VHViZSBvZnJlY2UgbGEgJwogICAg
:::ICAgICAgICAgICdjYWxpZGFkIHNlbGVjY2lvbmFkYT9cblxuJwogICAgICAgICAg
:::ICAgICcgIFPDjSAg4oaSICByZWludGVudGFyIHkgcXVlZGFyc2UgY29uIGxhIG1l
:::am9yXG4nCiAgICAgICAgICAgICAgJyAgTk8gIOKGkiAgY29uc2VydmFyIGVzdGEg
:::ZGVzY2FyZ2EnLCByZXNwKSkKICAgIHRyeToKICAgICAgICBxdWllcmUgPSBib29s
:::KHJlc3AuZ2V0KHRpbWVvdXQ9NjAwKSkKICAgIGV4Y2VwdCBxdWV1ZS5FbXB0eToK
:::ICAgICAgICBxdWllcmUgPSBGYWxzZQogICAgaWYgbm90IHF1aWVyZToKICAgICAg
:::ICBsb2coJ1NlIGNvbnNlcnZhIGxhIGRlc2NhcmdhIGNvbiBsYSBjYWxpZGFkIGNv
:::bnNlZ3VpZGEuJywgJ2dyaXMnKQogICAgICAgIHJldHVybiBhcmNoaXZvCiAgICBs
:::b2coJ+KGuyBSZWludGVudGFuZG8gcG9yIG90cmFzIHbDrWFzIHBhcmEgYnVzY2Fy
:::IGxhIGNhbGlkYWQgJwogICAgICAgIGYnc2VsZWNjaW9uYWRhICh7cGVkaWRhfWsp
:::Li4uJywgJ2luZm8nKQogICAgdG1wID0gZGVzdGlubyAvICcubXVzaWthbGFuX3Jl
:::aW50ZW50bycKICAgIHRyeToKICAgICAgICB0bXAubWtkaXIocGFyZW50cz1UcnVl
:::LCBleGlzdF9vaz1UcnVlKQogICAgZXhjZXB0IE9TRXJyb3IgYXMgZToKICAgICAg
:::ICBsb2coJ05vIHNlIHB1ZG8gY3JlYXIgbGEgY2FycGV0YSB0ZW1wb3JhbCBkZWwg
:::cmVpbnRlbnRvOiAnCiAgICAgICAgICAgICsgc3RyKGUpLCAnYXZpc28nKQogICAg
:::ICAgIHJldHVybiBhcmNoaXZvCiAgICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAxICAg
:::ICMgYW5kcm9pZF92ci9hbmRyb2lkL2lvczogaW52ZW50YXJpbyBkaXN0aW50bwog
:::ICAgdHJ5OgogICAgICAgIHRyeToKICAgICAgICAgICAgYXJjaGl2bzIgPSBzZWxm
:::Ll9kZXNjYXJnYXJfdW5hKHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZW1iZWJlciwgdG1w
:::LCBjb2xhKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAg
:::ICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSk6CiAgICAgICAgICAgICAgICBs
:::b2coJ0VsIHJlaW50ZW50byBjaG9jw7MgY29uIGxhIHZlcmlmaWNhY2nDs24gYW50
:::aS1ib3QgZGUgJwogICAgICAgICAgICAgICAgICAgICdZb3VUdWJlLiBTZSBjb25z
:::ZXJ2YSBsYSBkZXNjYXJnYSBhbnRlcmlvci4nLCAnYXZpc28nKQogICAgICAgICAg
:::ICAgICAgbG9nKCdDb25zZWpvOiBlbiDCq1NpIFlvdVR1YmUgYmxvcXVlYTrCuyBl
:::bGlnZSBVc2FyICcKICAgICAgICAgICAgICAgICAgICAnY29va2llcyBkZSB0dSBu
:::YXZlZ2Fkb3IgeSB2dWVsdmUgYSBkZXNjYXJnYXI6IGNvbiAnCiAgICAgICAgICAg
:::ICAgICAgICAgJ3R1IHNlc2nDs24gYWJpZXJ0YSBzdWVsZSBkYXIgbGEgY2FsaWRh
:::ZCBidWVuYS4nLAogICAgICAgICAgICAgICAgICAgICdncmlzJykKICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZygnRWwgcmVpbnRlbnRvIGZhbGzD
:::szogJwogICAgICAgICAgICAgICAgICAgICsgc3RyKHNlbGYuX21zZ19lcnJvcihl
:::KSlbOjEyMF0sICdhdmlzbycpCiAgICAgICAgICAgICAgICBsb2coJ1NlIGNvbnNl
:::cnZhIGxhIGRlc2NhcmdhIGFudGVyaW9yLicsICdncmlzJykKICAgICAgICAgICAg
:::cmV0dXJuIGFyY2hpdm8KICAgICAgICBpZiBub3QgKGFyY2hpdm8yIGFuZCBQYXRo
:::KGFyY2hpdm8yKS5leGlzdHMoKSk6CiAgICAgICAgICAgIGxvZygnRWwgcmVpbnRl
:::bnRvIG5vIHByb2R1am8gYXJjaGl2bzsgc2UgY29uc2VydmEgbGEgJwogICAgICAg
:::ICAgICAgICAgJ2Rlc2NhcmdhIGFudGVyaW9yLicsICdhdmlzbycpCiAgICAgICAg
:::ICAgIHJldHVybiBhcmNoaXZvCiAgICAgICAgYXJjaGl2bzIgPSBQYXRoKGFyY2hp
:::dm8yKQogICAgICAgIGZ1ZW50ZTIgPSBfRlVFTlRFLmdldCgnYWJyJykgb3IgMC4w
:::CiAgICAgICAgZmluYWwgPSBkZXN0aW5vIC8gYXJjaGl2bzIubmFtZQogICAgICAg
:::IGlmIGZ1ZW50ZTIgPj0gcGVkaWRhICogMC45OgogICAgICAgICAgICBpZiBfcmVl
:::bXBsYXphcl9hcmNoaXZvKGFyY2hpdm8sIGFyY2hpdm8yLCBmaW5hbCk6CiAgICAg
:::ICAgICAgICAgICBsb2coZifinJQgwqFBaG9yYSBzw60hICB7ZmluYWwubmFtZX0n
:::CiAgICAgICAgICAgICAgICAgICAgZid7dGV4dG9fY2FsaWRhZChjbGF2ZSwgY2Fs
:::aWRhZF9hcmcpfScsICdvaycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICBsb2coJ05vIHNlIHB1ZG8gcmVlbXBsYXphciBlbCBhcmNoaXZvOyBzZSBj
:::b25zZXJ2YSBsYSAnCiAgICAgICAgICAgICAgICAgICAgJ2Rlc2NhcmdhIGFudGVy
:::aW9yLicsICdhdmlzbycpCiAgICAgICAgICAgIHJldHVybiBmaW5hbCBpZiBmaW5h
:::bC5leGlzdHMoKSBlbHNlIGFyY2hpdm8KICAgICAgICBpZiBmdWVudGUyID4gZnVl
:::bnRlMSAqIDEuMDU6CiAgICAgICAgICAgIGlmIF9yZWVtcGxhemFyX2FyY2hpdm8o
:::YXJjaGl2bywgYXJjaGl2bzIsIGZpbmFsKToKICAgICAgICAgICAgICAgIGxvZyhm
:::J+KclCBNZWpvcsOzIGEgfntpbnQocm91bmQoZnVlbnRlMikpfWssIHBlcm8gWW91
:::VHViZSAnCiAgICAgICAgICAgICAgICAgICAgZidubyB0aWVuZSB7cGVkaWRhfWsg
:::YWhvcmE7IHNlIHF1ZWTDsyBjb24gbGEgbWVqb3IuJywKICAgICAgICAgICAgICAg
:::ICAgICAnYXZpc28nKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAg
:::bG9nKCdObyBzZSBwdWRvIHJlZW1wbGF6YXIgZWwgYXJjaGl2bzsgc2UgY29uc2Vy
:::dmEgbGEgJwogICAgICAgICAgICAgICAgICAgICdkZXNjYXJnYSBhbnRlcmlvci4n
:::LCAnYXZpc28nKQogICAgICAgICAgICByZXR1cm4gZmluYWwgaWYgZmluYWwuZXhp
:::c3RzKCkgZWxzZSBhcmNoaXZvCiAgICAgICAgdHJ5OgogICAgICAgICAgICBhcmNo
:::aXZvMi51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgbG9nKGYnWW91VHViZSBzaWd1ZSBzaW4gb2ZyZWNlciB7
:::cGVkaWRhfWs7IHNlIGNvbnNlcnZhIGxhICcKICAgICAgICAgICAgZidkZXNjYXJn
:::YSAofntpbnQocm91bmQoZnVlbnRlMSkpfWspLicsICdncmlzJykKICAgICAgICBy
:::ZXR1cm4gYXJjaGl2bwogICAgZmluYWxseToKICAgICAgICBfQU5USV9CT1RbJ2Nv
:::bWJvJ10gPSAwCiAgICAgICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJv
:::cnM9VHJ1ZSkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0gYW50aS1ibG9xdWVvIGRlIFlvdVR1YmUgKHYyLjkpCiMgQ3VhbmRv
:::IFlvdVR1YmUgZGVzY29uZsOtYSBkZSB1bmEgcmVkICh3aWZpIGNvbXBhcnRpZG8s
:::IGRhdG9zIG3Ds3ZpbGVzLCBWUE4KIyBvIG11Y2hhcyBkZXNjYXJnYXMgc2VndWlk
:::YXMpIHJlc3BvbmRlIGEgbG9zIGNsaWVudGVzIHdlYiBjb24gIlNpZ24gaW4gdG8K
:::IyBjb25maXJtIHlvdSdyZSBub3QgYSBib3QiIG8gSFRUUCA0MjkuIERlZmVuc2Eg
:::ZW4gY2FwYXM6CiMgICAxKSBQb3IgZGVmZWN0byBsb3MgZm9ybWF0b3Mgc2UgcGlk
:::ZW4gY29uIGxvcyBjbGllbnRlcyBkZSBsYXMgQVBQUwojICAgICAgbcOzdmlsZXMg
:::KGFuZHJvaWQvaW9zL213ZWIpLCBxdWUgZW4gbGEgbWF5b3LDrWEgZGUgbGFzIHJl
:::ZGVzIG5vIHBhc2FuCiMgICAgICBwb3IgZXNlIGNoZXF1ZW8uCiMgICAyKSBTaSBh
:::dW4gYXPDrSBZb3VUdWJlIGluc2lzdGUsIGxhIGRlc2NhcmdhIHNlIHJlaW50ZW50
:::YSBVTkEgdmV6IHNvbGEKIyAgICAgIGNvbiBlbCBjb21ibyAyIChhbmRyb2lkX3Zy
:::L2FuZHJvaWQvaW9zLCBzaW4gY2xpZW50ZXMgd2ViKSB0cmFzIHVuYQojICAgICAg
:::cGVxdWXDsWEgcGF1c2EgcGFyYSBkZWphciBlbmZyaWFyIGVsIDQyOS4KIyAgIDMp
:::IMOabHRpbWEgbMOtbmVhOiBlbCBkZXNwbGVnYWJsZSAiU2kgWW91VHViZSBibG9x
:::dWVhOiIgcGVybWl0ZSB1c2FyIGxhcwojICAgICAgQ09PS0lFUyBkZWwgbmF2ZWdh
:::ZG9yIGRlbCB1c3VhcmlvIChjb24gc2VzacOzbiBhYmllcnRhIFlvdVR1YmUgbm8K
:::IyAgICAgIHBpZGUgdmVyaWZpY2FjacOzbikuIEVzIGxhIHbDrWEgb2ZpY2lhbCBy
:::ZWNvbWVuZGFkYSBwb3IgeXQtZGxwLgpDT01CT1NfQU5USV9CT1QgPSAoCiAgICAo
:::J2FuZHJvaWQnLCAnaW9zJywgJ213ZWInKSwKICAgICgnYW5kcm9pZF92cicsICdh
:::bmRyb2lkJywgJ2lvcycpLAopCk5BVkVHQURPUkVTX0NPT0tJRVMgPSAoJ2ZpcmVm
:::b3gnLCAnY2hyb21lJywgJ2VkZ2UnLCAnYnJhdmUnLCAnb3BlcmEnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICd2aXZhbGRpJykKX0FOVElfQk9UID0geydjb21ibyc6
:::IDB9ICAgICAgIyBjb21ibyBlbiBjdXJzbyAoZGljdCBtdXRhYmxlID0gZ2xvYmFs
:::KQoKCmRlZiBfYW50aV9ib3Qobyk6CiAgICAiIiJJbnllY3RhIGVuIGxhcyBvcGNp
:::b25lcyBkZSB5dC1kbHAgbGEgdsOtYSBhbnRpLWJsb3F1ZW8gZW4gY3Vyc28uIiIi
:::CiAgICBjb21ibyA9IF9BTlRJX0JPVFsnY29tYm8nXQogICAgaWYgY29tYm8gPj0g
:::MDoKICAgICAgICBvWydleHRyYWN0b3JfYXJncyddID0geyd5b3V0dWJlJzogeydw
:::bGF5ZXJfY2xpZW50JzoKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgbGlz
:::dChDT01CT1NfQU5USV9CT1RbY29tYm9dKX19CiAgICAgICAgb1snZm9yY2VpcHY0
:::J10gPSBUcnVlCiAgICAjIHYyLjE1OiBjb21ibyAtMSA9IHbDrWEgY2zDoXNpY2Eg
:::ZGUgbGEgdjIuODogY2xpZW50ZXMgcG9yIGRlZmVjdG8gZGUKICAgICMgeXQtZGxw
:::LCBzaW4gZm9yemFyIGNsaWVudGVzIG3Ds3ZpbGVzIG5pIElQdjQgKGxhcyBjb29r
:::aWVzLCBzaSBlbAogICAgIyB1c3VhcmlvIGxhcyBlbGlnacOzLCBzZSBzaWd1ZW4g
:::dXNhbmRvOiBzb24gZGVjaXNpw7NuIGV4cGzDrWNpdGEgc3V5YSkuCiAgICBuYXZl
:::Z2Fkb3IgPSBzdHIoQUpVU1RFUy5nZXQoJ2Nvb2tpZXMnLCAnJykgb3IgJycpLnN0
:::cmlwKCkubG93ZXIoKQogICAgaWYgbmF2ZWdhZG9yIGluIE5BVkVHQURPUkVTX0NP
:::T0tJRVM6CiAgICAgICAgb1snY29va2llc2Zyb21icm93c2VyJ10gPSAobmF2ZWdh
:::ZG9yLCkKICAgIHJldHVybiBvCgoKZGVmIF9lc19ibG9xdWVvX2JvdCh0ZXh0byk6
:::CiAgICAiIiJUcnVlIHNpIGVsIGVycm9yIGRlIHl0LWRscCBlcyBlbCBjaGVxdWVv
:::IGFudGktYm90IG8gdW4gNDI5LiIiIgogICAgdCA9ICh0ZXh0byBvciAnJykubG93
:::ZXIoKQogICAgcmV0dXJuICgnbm90IGEgYm90JyBpbiB0IG9yICdzaWduIGluIHRv
:::IGNvbmZpcm0nIGluIHQKICAgICAgICAgICAgb3IgJ3RvbyBtYW55IHJlcXVlc3Rz
:::JyBpbiB0IG9yICdodHRwIGVycm9yIDQyOScgaW4gdAogICAgICAgICAgICBvciAn
:::IGVycm9yIDQyOScgaW4gdCkKCgpkZWYgX2VzX3Jlc3RyaWNjaW9uX2VkYWQodGV4
:::dG8pOgogICAgIiIidjIuMTU6IFRydWUgc2kgZWwgZXJyb3IgaW5kaWNhIHF1ZSBl
:::bCB2aWRlbyB0aWVuZSByZXN0cmljY2nDs24gZGUKICAgIGVkYWQuIEVsIG1lbnNh
:::amUgZGUgWW91VHViZSBlcyBwYXJlY2lkbyBhbCBkZWwgY2hlcXVlbyBhbnRpLWJv
:::dAogICAgKCdTaWduIGluIHRvIGNvbmZpcm0geW91ciBhZ2UnKSwgcGVybyBsYSBz
:::b2x1Y2nDs24gZXMgZGlzdGludGE6CiAgICByZWludGVudGFyIHBvciBvdHJhcyB2
:::w61hcyBOTyBzaXJ2ZSAobmluZ3VuYSB2w61hIGFuw7NuaW1hIHBhc2EgZWwKICAg
:::IGNvbnRyb2wgZGUgZWRhZCk7IGhheSBxdWUgdXNhciBjb29raWVzIGNvbiBzZXNp
:::w7NuIGFiaWVydGEgbywgY29tbwogICAgcGlkZSBsYSBhcHAsIGJ1c2NhciBvdHJh
:::IHZlcnNpw7NuIGRlbCB2aWRlbyBzaW4gbGEgcmVzdHJpY2Npw7NuLiIiIgogICAg
:::dCA9ICh0ZXh0byBvciAnJykubG93ZXIoKQogICAgcmV0dXJuICgnY29uZmlybSB5
:::b3VyIGFnZScgaW4gdCBvciAnYWdlLXJlc3RyaWN0ZWQnIGluIHQKICAgICAgICAg
:::ICAgb3IgJ2FnZSByZXN0cmljdGVkJyBpbiB0CiAgICAgICAgICAgIG9yICdpbmFw
:::cHJvcHJpYXRlIGZvciBzb21lIHVzZXJzJyBpbiB0KQoKCiMgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBlc2NhbGVyYSBk
:::ZSByZWludGVudG9zCiMgdjIuMTU6IHNpIHVuYSBkZXNjYXJnYSBzdWVsdGEgZmFs
:::bGEsIHNlIHBydWViYSBhdXRvbcOhdGljYW1lbnRlIHBvcgojIHZhcmlhcyB2w61h
:::cyAoc2llbXByZSBwaWRpZW5kbyBsYSBjYWxpZGFkIHNlbGVjY2lvbmFkYSkgYW50
:::ZXMgZGUgZGFyIGVsCiMgZmFsbG8gcG9yIGRlZmluaXRpdm86CiMgICAxKSBsYSB2
:::w61hIGNsw6FzaWNhIGRlIGxhIHYyLjg6IGNsaWVudGVzIHBvciBkZWZlY3RvIGRl
:::IHl0LWRscAojICAgMikgbG9zIGNsaWVudGVzIG3Ds3ZpbGVzIGRlIGxhIHYyLjk6
:::IGFuZHJvaWQvaW9zL213ZWIKIyAgIDMpIGxhIHbDrWEgc2luIGNsaWVudGVzIHdl
:::YiBkZSBsYSB2Mi45OiBhbmRyb2lkX3ZyL2FuZHJvaWQvaW9zCiMgU2kgWW91VHVi
:::ZSBwaWRlIGNvbmZpcm1hY2nDs24gKGJvdC80MjkpIHNlIHBhc2EgYSBsYSB2w61h
:::IHNpZ3VpZW50ZS4gU2kKIyBlbCB2aWRlbyB0aWVuZSByZXN0cmljY2nDs24gZGUg
:::ZWRhZCwgbGEgZXNjYWxlcmEgc2UgY29ydGE6IG5pbmd1bmEgdsOtYQojIGFuw7Nu
:::aW1hIGxhIHBhc2EuCkVTQ0FMRVJBX1ZJQVMgPSAoCiAgICAoLTEsICdsYSB2w61h
:::IGNsw6FzaWNhIChjb21vIGxhIHYyLjgpJyksCiAgICAoMCwgJ2xvcyBjbGllbnRl
:::cyBtw7N2aWxlcyAoYW5kcm9pZC9pb3MpJyksCiAgICAoMSwgJ2xhIHbDrWEgaW50
:::ZXJuYSBhbHRlcm5hdGl2YSAoYW5kcm9pZF92ciknKSwKKQoKCmRlZiBkZXNjYXJn
:::YV9jb25fZXNjYWxlcmEoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVt
:::YmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgY29sYSk6
:::CiAgICAiIiJ2Mi4xNTogaW50ZW50YSBsYSBkZXNjYXJnYSBwb3IgbGFzIHbDrWFz
:::IGRlIEVTQ0FMRVJBX1ZJQVMgZW4gb3JkZW4KICAgIGhhc3RhIHF1ZSB1bmEgc2Fs
:::Z2EsIHNpZW1wcmUgcGlkaWVuZG8gbGEgY2FsaWRhZCBzZWxlY2Npb25hZGEuCiAg
:::ICBEZXZ1ZWx2ZSAoYXJjaGl2b3xOb25lLCBjbGFzZXxOb25lLCBtZW5zYWplKSBk
:::b25kZSBjbGFzZSBOb25lID0KICAgIMOpeGl0bywgJ2VkYWQnID0gcmVzdHJpY2Np
:::w7NuIGRlIGVkYWQsICdib3QnID0gWW91VHViZSBwaWRpw7MKICAgIHZlcmlmaWNh
:::Y2nDs24gcG9yIHRvZGFzIGxhcyB2w61hcywgJ290cm8nID0gZmFsbG8gbm9ybWFs
:::LiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQo
:::KCdsb2cnLCBtLCB0KSkKCiAgICB1bHRpbW8gPSAnJwogICAgdHJ5OgogICAgICAg
:::IGZvciBpLCAobW9kbywgbm9tYnJlKSBpbiBlbnVtZXJhdGUoRVNDQUxFUkFfVklB
:::Uyk6CiAgICAgICAgICAgIGlmIGk6CiAgICAgICAgICAgICAgICB0aW1lLnNsZWVw
:::KDMpICAgIyByZXNwaXJvIGVudHJlIHbDrWFzIChkZWphciBlbmZyaWFyIGVsIDQy
:::OSkKICAgICAgICAgICAgX0FOVElfQk9UWydjb21ibyddID0gbW9kbwogICAgICAg
:::ICAgICBzaWd1aWVudGUgPSAoRVNDQUxFUkFfVklBU1tpICsgMV1bMV0KICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGlmIGkgKyAxIDwgbGVuKEVTQ0FMRVJBX1ZJQVMp
:::IGVsc2UgTm9uZSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgYXJj
:::aGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEodXJsLCBjbGF2ZSwgY2FsaWRhZF9h
:::cmcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBlbWJlYmVyLCBkZXN0aW5vLCBjb2xhKQogICAgICAgICAgICAgICAgaWYgYXJj
:::aGl2byBhbmQgUGF0aChhcmNoaXZvKS5leGlzdHMoKToKICAgICAgICAgICAgICAg
:::ICAgICByZXR1cm4gYXJjaGl2bywgTm9uZSwgJycKICAgICAgICAgICAgICAgIHVs
:::dGltbyA9ICdlbCBhcmNoaXZvIGZpbmFsIG5vIGFwYXJlY2nDsyBkb25kZSBzZSBl
:::c3BlcmFiYScKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAg
:::ICAgICAgICAgICAgdWx0aW1vID0gc3RyKGUpLnN0cmlwKCkgb3IgdHlwZShlKS5f
:::X25hbWVfXwogICAgICAgICAgICAgICAgaWYgX2VzX3Jlc3RyaWNjaW9uX2VkYWQo
:::dWx0aW1vKToKICAgICAgICAgICAgICAgICAgICByZXR1cm4gTm9uZSwgJ2VkYWQn
:::LCB1bHRpbW8KICAgICAgICAgICAgICAgIGlmIHNpZ3VpZW50ZToKICAgICAgICAg
:::ICAgICAgICAgICBtb3Rpdm8gPSAoJ1lvdVR1YmUgcGlkacOzIGNvbmZpcm1hY2nD
:::s24nCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIF9lc19ibG9xdWVv
:::X2JvdCh1bHRpbW8pCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGVsc2Ug
:::J0ZhbGzDsyBwb3IgJyArIG5vbWJyZSkKICAgICAgICAgICAgICAgICAgICBsb2co
:::bW90aXZvICsgJzsgcHJvYmFuZG8gcG9yICcgKyBzaWd1aWVudGUgKyAnLi4uJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgIGlmIHNpZ3VpZW50ZToKICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ05vIHNhbGnDsyBwb3IgJyArIG5vbWJyZSArICc7IHByb2JhbmRv
:::IHBvciAnCiAgICAgICAgICAgICAgICAgICAgICAgICsgc2lndWllbnRlICsgJy4u
:::LicsICdhdmlzbycpCiAgICAgICAgcmV0dXJuIE5vbmUsICgnYm90JyBpZiBfZXNf
:::YmxvcXVlb19ib3QodWx0aW1vKSBlbHNlICdvdHJvJyksIHVsdGltbwogICAgZmlu
:::YWxseToKICAgICAgICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAwCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIG9wY2lvbmVzCmRlZiBvcHRzX2Jhc2UoY2FycGV0YSwgY29sYSk6
:::CiAgICBwcm9ncmVzbywgcG9zdHByb2Nlc28gPSBob29rc19ndWkoY29sYSkKICAg
:::IG8gPSB7CiAgICAgICAgJ291dHRtcGwnOiBzdHIoY2FycGV0YSAvICclKHRpdGxl
:::KXMuJShleHQpcycpLAogICAgICAgICdxdWlldCc6IFRydWUsCiAgICAgICAgJ25v
:::X3dhcm5pbmdzJzogVHJ1ZSwKICAgICAgICAnbm9wcm9ncmVzcyc6IFRydWUsCiAg
:::ICAgICAgJ25vcGxheWxpc3QnOiBUcnVlLAogICAgICAgICdpZ25vcmVlcnJvcnMn
:::OiBGYWxzZSwKICAgICAgICAncmV0cmllcyc6IDEwLAogICAgICAgICdmcmFnbWVu
:::dF9yZXRyaWVzJzogMTAsCiAgICAgICAgJ3NvY2tldF90aW1lb3V0JzogMzAsCiAg
:::ICAgICAgJ2NvbmN1cnJlbnRfZnJhZ21lbnRfZG93bmxvYWRzJzogNCwKICAgICAg
:::ICAnd2luZG93c2ZpbGVuYW1lcyc6IFRydWUsCiAgICAgICAgJ292ZXJ3cml0ZXMn
:::OiBGYWxzZSwKICAgICAgICAnbG9nZ2VyJzogUkVHSVNUUk8sCiAgICAgICAgJ3By
:::b2dyZXNzX2hvb2tzJzogW3Byb2dyZXNvXSwKICAgICAgICAncG9zdHByb2Nlc3Nv
:::cl9ob29rcyc6IFtwb3N0cHJvY2Vzb10sCiAgICB9CiAgICBpZiBGRk1QRUc6CiAg
:::ICAgICAgb1snZmZtcGVnX2xvY2F0aW9uJ10gPSBzdHIoRkZNUEVHLnBhcmVudCkK
:::ICAgIF9hbnRpX2JvdChvKQogICAgcmV0dXJuIG8KCgpkZWYgY29udmVydGlyX2Zm
:::bXBlZyhjbWQsIGV0aXF1ZXRhLCBjb2xhKToKICAgICIiIkVqZWN1dGEgRkZtcGVn
:::IChsaXN0YSBkZSBhcmd1bWVudG9zLCBzaW4gc2hlbGwpIGNvbiBtYXJxdWVlLiIi
:::IgogICAgY29sYS5wdXQoKCdwcm9nJywgTm9uZSwgZXRpcXVldGEpKQoKICAgIGRl
:::ZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwg
:::dCkpCgogICAgdHJ5OgogICAgICAgIHAgPSBzdWJwcm9jZXNzLnJ1bihjbWQsIHN0
:::ZG91dD1zdWJwcm9jZXNzLlBJUEUsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUsIHRleHQ9VHJ1ZSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdyZXBsYWNl
:::JykKICAgIGV4Y2VwdCBGaWxlTm90Rm91bmRFcnJvcjoKICAgICAgICBwID0gTm9u
:::ZQogICAgaWYgcCBpcyBOb25lIG9yIHAucmV0dXJuY29kZSAhPSAwOgogICAgICAg
:::IGxvZygn4pyWIEZGbXBlZyBkZXZvbHZpw7MgdW4gZXJyb3I6JywgJ2Vycm9yJykK
:::ICAgICAgICBpZiBwIGlzIG5vdCBOb25lOgogICAgICAgICAgICBmb3IgbG4gaW4g
:::KHAuc3RkZXJyIG9yICcnKS5zdHJpcCgpLnNwbGl0bGluZXMoKVstNDpdOgogICAg
:::ICAgICAgICAgICAgbG9nKCcgICAnICsgbG5bOjE4MF0sICdncmlzJykKICAgICAg
:::ICBjb2xhLnB1dCgoJ3Byb2cnLCAwLCAnJykpCiAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBhcmNoaXZvX2ZpbmFsKGluZm8sIGNhcnBl
:::dGEsIGV4dCk6CiAgICAiIiJMb2NhbGl6YSBlbCBhcmNoaXZvIHJlc3VsdGFudGUg
:::KHl0LWRscCBsbyByZXBvcnRhOyBmYWxsYmFjazogbcOhcyBudWV2bykuIiIiCiAg
:::ICB0cnk6CiAgICAgICAgZm9yIGQgaW4gKGluZm8uZ2V0KCdyZXF1ZXN0ZWRfZG93
:::bmxvYWRzJykgb3IgW10pOgogICAgICAgICAgICBmID0gZC5nZXQoJ2ZpbGVwYXRo
:::JykKICAgICAgICAgICAgaWYgZjoKICAgICAgICAgICAgICAgIHJldHVybiBQYXRo
:::KGYpCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAgIGNhbmQg
:::PSBzb3J0ZWQoY2FycGV0YS5nbG9iKCcqLicgKyBleHQpLAogICAgICAgICAgICAg
:::ICAgICBrZXk9bGFtYmRhIHA6IHAuc3RhdCgpLnN0X210aW1lLCByZXZlcnNlPVRy
:::dWUpCiAgICByZXR1cm4gY2FuZFswXSBpZiBjYW5kIGVsc2UgTm9uZQoKCmRlZiBs
:::aW1waWFyX21pbmlhdHVyYXMoY2FycGV0YSwgYXJjaGl2byk6CiAgICAiIiJCb3Jy
:::YSBtaW5pYXR1cmFzIHN1ZWx0YXMgcXVlIEVtYmVkVGh1bWJuYWlsIGRlamFyYSBz
:::aW4gaW5jcnVzdGFyLiIiIgogICAgZm9yIGV4dCBpbiAoJy53ZWJwJywgJy5qcGcn
:::LCAnLmpwZWcnLCAnLnBuZycpOgogICAgICAgIHQgPSBhcmNoaXZvLndpdGhfc3Vm
:::Zml4KGV4dCkKICAgICAgICBpZiB0LmV4aXN0cygpOgogICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICB0LnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBP
:::U0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwoKCmRlZiBfbWluaWF0dXJhX2J5
:::dGVzKGNhcnBldGEsIGFyY2hpdm8pOgogICAgIiIiTGVlIGxvcyBieXRlcyBkZSBs
:::YSBtaW5pYXR1cmEgcXVlIHl0LWRscCBkZWpvIGp1bnRvIGFsIGFyY2hpdm8gZmlu
:::YWwuIiIiCiAgICBpZiBub3QgYXJjaGl2bzoKICAgICAgICByZXR1cm4gTm9uZQog
:::ICAgZm9yIGV4dCBpbiAoJy5qcGcnLCAnLmpwZWcnLCAnLndlYnAnLCAnLnBuZycp
:::OgogICAgICAgIHQgPSBhcmNoaXZvLndpdGhfc3VmZml4KGV4dCkKICAgICAgICBp
:::ZiB0LmV4aXN0cygpOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4gdC5yZWFkX2J5dGVzKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6
:::CiAgICAgICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gTm9uZQoKCmRlZiBfZXNf
:::anBnKGRhdG9zKToKICAgIHJldHVybiBib29sKGRhdG9zKSBhbmQgZGF0b3NbOjNd
:::ID09IGInXHhmZlx4ZDhceGZmJwoKCmRlZiBfYV9qcGcoZGF0b3MpOgogICAgIiIi
:::Q29udmllcnRlIGxvcyBieXRlcyBkZSB1bmEgaW1hZ2VuICh3ZWJwL3BuZy8uLi4p
:::IGEgSlBFRyBjb24gRkZtcGVnLgoKICAgIExvcyByZXByb2R1Y3RvcmVzIGJhcmF0
:::b3MgKHRpcG8gc2hlaWp1KSBzdWVsZW4gbGVlciBzb2xvIEpQRUc6IGxhCiAgICBt
:::aW5pYXR1cmEgZGUgWW91VHViZSB2aWVuZSBlbiBXZWJQIHkgRW1iZWRUaHVtYm5h
:::aWwgZGUgeXQtZGxwIGxhCiAgICBjb252aWVydGUgYSBQTkcgKCJQTkcgaXMgcHJl
:::ZmVycmVkIHNpbmNlIEpQRUcgaXMgbG9zc3kiKSwgYXNpIHF1ZQogICAgYXF1aSBu
:::b3MgYXNlZ3VyYW1vcyBub3NvdHJvcyBkZSBxdWUgYWNhYmUgZW4gSlBFRy4iIiIK
:::ICAgIGlmIG5vdCBkYXRvcyBvciBub3QgRkZNUEVHOgogICAgICAgIHJldHVybiBO
:::b25lCiAgICBiYXNlID0gUGF0aCh0ZW1wZmlsZS5nZXR0ZW1wZGlyKCkpIC8gKCdt
:::dXNpa2FsYW5fY2FyYXR1bGFfJWQnICUgb3MuZ2V0cGlkKCkpCiAgICBvcmlnZW4s
:::IGRlc3Rpbm8gPSBiYXNlLndpdGhfc3VmZml4KCcub3JpZycpLCBiYXNlLndpdGhf
:::c3VmZml4KCcuanBnJykKICAgIHRyeToKICAgICAgICBvcmlnZW4ud3JpdGVfYnl0
:::ZXMoZGF0b3MpCiAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAg
:::ICBbc3RyKEZGTVBFRyksICcteScsICctbG9nbGV2ZWwnLCAnZXJyb3InLCAnLWkn
:::LCBzdHIob3JpZ2VuKSwKICAgICAgICAgICAgICctcTp2JywgJzInLCBzdHIoZGVz
:::dGlubyldLAogICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBz
:::dGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMKQogICAgICAgIGlmIHIucmV0dXJuY29k
:::ZSA9PSAwIGFuZCBkZXN0aW5vLmV4aXN0cygpOgogICAgICAgICAgICBqcGcgPSBk
:::ZXN0aW5vLnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBpZiBfZXNfanBnKGpwZyk6
:::CiAgICAgICAgICAgICAgICByZXR1cm4ganBnCiAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgIHBhc3MKICAgIGZpbmFsbHk6CiAgICAgICAgZm9yIGYgaW4gKG9y
:::aWdlbiwgZGVzdGlubyk6CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::IGYudW5saW5rKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAg
:::ICAgICAgICBwYXNzCiAgICByZXR1cm4gTm9uZQoKCmRlZiBfd21fcGljdHVyZShq
:::cGcsIGRlc2NyaXBjaW9uPScnKToKICAgICIiIkVtcGFxdWV0YSB1bm9zIGJ5dGVz
:::IEpQRUcgZW4gZWwgYXRyaWJ1dG8gV00vUGljdHVyZSBkZWwgY29udGVuZWRvcgog
:::ICAgQVNGICh0aXBvIDMgPSBwb3J0YWRhIGZyb250YWwpLCBjb21vIGhhY2lhIGVs
:::IHNjcmlwdCBhbnRpZ3VvLiIiIgogICAgZGVmIHUxNihzKToKICAgICAgICByZXR1
:::cm4gc3RyKHMpLmVuY29kZSgndXRmLTE2LWxlJykgKyBiJ1x4MDBceDAwJwoKICAg
:::IG1pbWUgPSB1MTYoJ2ltYWdlL2pwZWcnKQogICAgZGVzYyA9IHUxNihkZXNjcmlw
:::Y2lvbikKICAgIHJldHVybiAoYidceDAzJyArIGxlbihtaW1lKS50b19ieXRlcyg0
:::LCAnbGl0dGxlJykgKyBtaW1lCiAgICAgICAgICAgICsgbGVuKGRlc2MpLnRvX2J5
:::dGVzKDQsICdsaXR0bGUnKSArIGRlc2MgKyBqcGcpCgoKZGVmIF9tb292X3ByaW1l
:::cm8ocnV0YSk6CiAgICAiIiJUcnVlIHNpIGVsIGF0b21vICdtb292JyBlc3RhIEFO
:::VEVTIHF1ZSAnbWRhdCcgZW50cmUgbGFzIGNhamFzCiAgICB0b3AtbGV2ZWwgZGVs
:::IE1QNC9NNEEgKGVsIG9yZGVuICdmYXN0c3RhcnQnIGRlIGlUdW5lcykuIFNvbG8g
:::bGVlCiAgICBsYSBjYWJlY2VyYSAoNCBNQikgY29uIHVuIHBhc2UgZGUgdGFtYW5v
:::czogbm8gY2FyZ2EgZWwgYXJjaGl2by4iIiIKICAgIHRyeToKICAgICAgICB3aXRo
:::IG9wZW4ocnV0YSwgJ3JiJykgYXMgZmg6CiAgICAgICAgICAgIGNhYiA9IGZoLnJl
:::YWQoNCA8PCAyMCkKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBG
:::YWxzZQogICAgcG9zLCBmaW4gPSAwLCBsZW4oY2FiKQogICAgd2hpbGUgcG9zICsg
:::OCA8PSBmaW46CiAgICAgICAgdGlwbyA9IGNhYltwb3MgKyA0OnBvcyArIDhdCiAg
:::ICAgICAgaWYgdGlwbyBpbiAoYidtb292JywgYidtZGF0Jyk6CiAgICAgICAgICAg
:::IHJldHVybiB0aXBvID09IGInbW9vdicKICAgICAgICBzaXplID0gaW50LmZyb21f
:::Ynl0ZXMoY2FiW3Bvczpwb3MgKyA0XSwgJ2JpZycpCiAgICAgICAgaWYgc2l6ZSA9
:::PSAxOiAgICAgICAgICAgICAgICAgICAgICAgIyBsYXJnZXNpemUgZGUgNjQgYml0
:::cwogICAgICAgICAgICBpZiBwb3MgKyAxNiA+IGZpbjoKICAgICAgICAgICAgICAg
:::IHJldHVybiBGYWxzZQogICAgICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMo
:::Y2FiW3BvcyArIDg6cG9zICsgMTZdLCAnYmlnJykKICAgICAgICAgICAgaWYgc2l6
:::ZSA8IDE2OgogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgZWxp
:::ZiBzaXplIDwgODogICAgICAgICAgICAgICAgICAgICAgIyBjYWphIHJvdGEgbyBF
:::T0YKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgcG9zICs9IHNpemUK
:::ICAgIHJldHVybiBGYWxzZQoKCmRlZiBfbW9vdl9hbF9wcmluY2lwaW8ocCk6CiAg
:::ICAiIiJ2Mi44OiBkZWphIGVsIGF0b21vIG1vb3YgKHF1ZSBsbGV2YSBsYXMgZXRp
:::cXVldGFzKSBhbCBQUklOQ0lQSU8KICAgIGRlbCAubTRhLCBjb21vIGhhY2UgaVR1
:::bmVzICgnZmFzdHN0YXJ0JykuCgogICAgRkZtcGVnIGVzY3JpYmUgZWwgTTRBIGNv
:::biBtb292IEFMIEZJTkFMLCBkZXRyYXMgZGUgdG9kbyBlbCBhdWRpbwogICAgKG1k
:::YXQpLiBFbCBNUDMgZGUgcmVmZXJlbmNpYSBxdWUgZWwgcmVwcm9kdWN0b3IgZGVs
:::IHVzdWFyaW8gc2kgbGVlCiAgICBsbGV2YSBzdSBJRDN2MiBhbCBpbmljaW8gZGVs
:::IGFyY2hpdm8sIHkgbG9zIHJlcHJvZHVjdG9yZXMgYmFyYXRvcwogICAgc3VlbGVu
:::IGJ1c2NhciBsYXMgZXRpcXVldGFzIGVzY2FuZWFuZG8gc29sbyBsYSBjYWJlY2Vy
:::YSBkZWwKICAgIGFyY2hpdm86IHBvciBlc28gbW9zdHJhYmFuICd1bmtub3duJyBh
:::dW5xdWUgZWwgTTRBIGVzdHV2aWVyYQogICAgcGVyZmVjdGFtZW50ZSBldGlxdWV0
:::YWRvIChhdG9tcyBpbHN0IGVzdGFuZGFyLCB2ZXJpZmljYWRvIGVuCiAgICB2Mi43
:::KS4gQ29uIC1tb3ZmbGFncyArZmFzdHN0YXJ0IGVsIG1vb3YgZW50ZXJvICh5IGRl
:::bnRybwogICAgbW9vdi51ZHRhLm1ldGEuaWxzdCBjb24gdGl0dWxvL2FydGlzdGEv
:::YWxidW0vY292cikgcGFzYSBkZWxhbnRlCiAgICBkZWwgbWRhdCBTSU4gcmVjb2Rp
:::ZmljYXIgbmFkYSAoLWMgY29weSkuIFNpIGFsZ28gZmFsbGEgc2UgZGV2dWVsdmUK
:::ICAgIEZhbHNlIHkgZWwgYXJjaGl2byBxdWVkYSBjb21vIGVzdGFiYTogZXN0byBu
:::dW5jYSBkZWJlIHJvbXBlciBsYQogICAgZGVzY2FyZ2EgbmkgbGFzIGV0aXF1ZXRh
:::cyB5YSBlc2NyaXRhcy4iIiIKICAgIGlmIG5vdCBGRk1QRUcgb3IgX21vb3ZfcHJp
:::bWVybyhwKToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHRtcCA9IHAud2l0aF9u
:::YW1lKHAuc3RlbSArICcuZmFzdHN0YXJ0Lm00YScpCiAgICB0cnk6CiAgICAgICAg
:::ciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICBbc3RyKEZGTVBFRyksICct
:::eScsICctbG9nbGV2ZWwnLCAnZXJyb3InLCAnLWknLCBzdHIocCksCiAgICAgICAg
:::ICAgICAnLW1hcCcsICcwJywgJy1jJywgJ2NvcHknLCAnLW1vdmZsYWdzJywgJytm
:::YXN0c3RhcnQnLAogICAgICAgICAgICAgc3RyKHRtcCldLAogICAgICAgICAgICBz
:::dGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5ERVZO
:::VUxMKQogICAgICAgIGlmIChyLnJldHVybmNvZGUgPT0gMCBhbmQgdG1wLmV4aXN0
:::cygpCiAgICAgICAgICAgICAgICBhbmQgX21vb3ZfcHJpbWVybyh0bXApCiAgICAg
:::ICAgICAgICAgICBhbmQgdG1wLnN0YXQoKS5zdF9zaXplICogMTAwCiAgICAgICAg
:::ICAgICAgICA+PSBwLnN0YXQoKS5zdF9zaXplICogOTApOgogICAgICAgICAgICBv
:::cy5yZXBsYWNlKHRtcCwgcCkKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgIGV4
:::Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgZmluYWxseToKICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgIHRtcC51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBP
:::U0Vycm9yOgogICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gRmFsc2UKCgojIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSBJRDMgZGVudHJvIGRlbCBNNEEKIyB2Mi4xNjogZWwgU2hlbmp1IFlQMyBtdWVz
:::dHJhIGJpZW4gbGFzIGV0aXF1ZXRhcyBkZSBsb3MgTVAzIChJRDN2Mi40ICsKIyBV
:::VEYtMTYgY29uIEJPTSwgdmVyaWZpY2FkbyBjb24gZWwgTVAzIGRlIHJlZmVyZW5j
:::aWEgZGUgU25hcHR1YmUpLCBwZXJvCiMgaWdub3JhIGxvcyBhdG9tb3MgTVA0IGVz
:::dGFuZGFyIGRlbCAubTRhIChwcm9iYWRvIGVuIHYyLjcgY29uIGlsc3QKIyBjb3Jy
:::ZWN0b3MgeSBlbiB2Mi44IGNvbiBtb292IGFsIHByaW5jaXBpbzogc2VndWlhIG1v
:::c3RyYW5kbyAndW5rbm93bicpLgojIExhIHNvbHVjaW9uIHF1ZSBwaWRlIGVsIHVz
:::dWFyaW8gZXMgZ3VhcmRhciBsb3MgZGF0b3MgZGVsIE00QSBFWEFDVE8KIyBpZ3Vh
:::bCBxdWUgZW4gZWwgTVAzOiBlbCBtaXNtbyB0YWcgSUQzLiBVbiBJRDMgY3J1ZG8g
:::YW50ZXMgZGUgJ2Z0eXAnIG5vCiMgdmFsZSAocHJvYmFkbzogZWwgZmlybXdhcmUg
:::ZXhpZ2UgcXVlIGVsIGFyY2hpdm8gRU1QSUVDRSBjb24gdW5hIGNhamEKIyBNUDQg
:::dmFsaWRhIHkgZGFiYSAiZXJyb3IiIHNpbiByZXByb2R1Y2lyIG5hZGEpLCBhc2kg
:::cXVlIGVsIHRhZyB2YQojIERFTlRSTyBkZSB1bmEgY2FqYSAnZnJlZScgZGVsYW50
:::ZSBkZWwgYXJjaGl2bzogZnJlZShJRDMpIC0+IGZ0eXAgLT4KIyBtb292IC0+IG1k
:::YXQuIExhIGNhamEgJ2ZyZWUnIGxhIHNhbHRhIGN1YWxxdWllciBwYXJzZXIgTVA0
:::LCBlbCBhcmNoaXZvCiMgc2lndWUgc2llbmRvIDEwMCUgbGVnYWwsIHkgbG9zIGJ5
:::dGVzICdJRDMnIHF1ZWRhbiBkZXNkZSBlbCBvZmZzZXQgOCwKIyBwb3Igc2kgZWwg
:::ZmlybXdhcmUgYnVzY2EgZWwgdGFnIGVzY2FuZWFuZG8gbGEgY2FiZWNlcmEgY29t
:::byBoYWNlIGNvbgojIGxvcyBNUDMuIEFsIG1vdmVyIGJ5dGVzIGFsIHByaW5jaXBp
:::byBoYXkgcXVlIHJlYWp1c3RhciBsYXMgdGFibGFzCiMgc3Rjby9jbzY0IChvZmZz
:::ZXRzIGFic29sdXRvcyBkZSBsb3MgY2h1bmtzIGRlIGF1ZGlvKSBvIGVsIGF1ZGlv
:::IGRlamEKIyBkZSBlbmNvbnRyYXJzZS4KX0NPTlRFTkVET1JFU19NUDQgPSAoYidt
:::b292JywgYid0cmFrJywgYidtZGlhJywgYidtaW5mJywgYidzdGJsJykKCgpkZWYg
:::X3BhcmNoZWFyX29mZnNldHNfbXA0KGRhdG9zLCBiYXNlLCBmaW4sIGRlbHRhKToK
:::ICAgICIiIlN1bWEgYGRlbHRhYCBhIGNhZGEgb2Zmc2V0IGRlIGxhcyB0YWJsYXMg
:::c3Rjby9jbzY0IHF1ZSBjdWVsZ2FuIGRlbAogICAgcmFuZ28gW2Jhc2UsIGZpbikg
:::ZGUgdW4gTVA0L000QSBlbiBtZW1vcmlhIChieXRlYXJyYXkpLiBEZXZ1ZWx2ZSBl
:::bAogICAgbnVtZXJvIGRlIHRhYmxhcyBwYXJjaGVhZGFzLiBTb2xvIGVudHJhIGVu
:::IGxhcyBjYWphcyBjb250ZW5lZG9yCiAgICAobW9vdi90cmFrL21kaWEvbWluZi9z
:::dGJsKTogbnVuY2EgdG9jYSBlbCBtZGF0LCBkb25kZSBlbCBhdWRpbyBjcnVkbwog
:::ICAgcG9kcmlhICdwYXJlY2VyJyB1bmEgY2FqYSBwb3IgY2FzdWFsaWRhZC4iIiIK
:::ICAgIG4sIHBvcyA9IDAsIGJhc2UKICAgIHdoaWxlIHBvcyArIDggPD0gZmluOgog
:::ICAgICAgIHNpemUgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3M6cG9zICsgNF0s
:::ICdiaWcnKQogICAgICAgIHRpcG8gPSBieXRlcyhkYXRvc1twb3MgKyA0OnBvcyAr
:::IDhdKQogICAgICAgIGlmIHNpemUgPT0gMTogICAgICAgICAgICAgICAgICAgICAg
:::ICMgbGFyZ2VzaXplIGRlIDY0IGJpdHMKICAgICAgICAgICAgaWYgcG9zICsgMTYg
:::PiBmaW46CiAgICAgICAgICAgICAgICByZXR1cm4gbgogICAgICAgICAgICBzaXpl
:::ID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcG9zICsgODpwb3MgKyAxNl0sICdiaWcn
:::KQogICAgICAgICAgICBpZiBzaXplIDwgMTY6CiAgICAgICAgICAgICAgICByZXR1
:::cm4gbgogICAgICAgIGVsaWYgc2l6ZSA8IDg6ICAgICAgICAgICAgICAgICAgICAg
:::ICMgY2FqYSByb3RhIG8gRU9GCiAgICAgICAgICAgIHJldHVybiBuCiAgICAgICAg
:::aWYgdGlwbyBpbiBfQ09OVEVORURPUkVTX01QNDoKICAgICAgICAgICAgbiArPSBf
:::cGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3MsIHBvcyArIDgsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIG1pbihwb3MgKyBzaXplLCBmaW4p
:::LCBkZWx0YSkKICAgICAgICBlbGlmIHRpcG8gPT0gYidzdGNvJzoKICAgICAgICAg
:::ICAgY291bnQgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3MgKyAxMjpwb3MgKyAx
:::Nl0sICdiaWcnKQogICAgICAgICAgICBwMiA9IHBvcyArIDE2CiAgICAgICAgICAg
:::IGlmIGNvdW50IGFuZCBwb3MgKyAxNiArIGNvdW50ICogNCA8PSBmaW46CiAgICAg
:::ICAgICAgICAgICBmb3IgXyBpbiByYW5nZShjb3VudCk6CiAgICAgICAgICAgICAg
:::ICAgICAgb2ZmID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcDI6cDIgKyA0XSwgJ2Jp
:::ZycpICsgZGVsdGEKICAgICAgICAgICAgICAgICAgICBkYXRvc1twMjpwMiArIDRd
:::ID0gb2ZmLnRvX2J5dGVzKDQsICdiaWcnKQogICAgICAgICAgICAgICAgICAgIHAy
:::ICs9IDQKICAgICAgICAgICAgICAgIG4gKz0gMQogICAgICAgIGVsaWYgdGlwbyA9
:::PSBiJ2NvNjQnOgogICAgICAgICAgICBjb3VudCA9IGludC5mcm9tX2J5dGVzKGRh
:::dG9zW3BvcyArIDEyOnBvcyArIDE2XSwgJ2JpZycpCiAgICAgICAgICAgIHAyID0g
:::cG9zICsgMTYKICAgICAgICAgICAgaWYgY291bnQgYW5kIHBvcyArIDE2ICsgY291
:::bnQgKiA4IDw9IGZpbjoKICAgICAgICAgICAgICAgIGZvciBfIGluIHJhbmdlKGNv
:::dW50KToKICAgICAgICAgICAgICAgICAgICBvZmYgPSBpbnQuZnJvbV9ieXRlcyhk
:::YXRvc1twMjpwMiArIDhdLCAnYmlnJykgKyBkZWx0YQogICAgICAgICAgICAgICAg
:::ICAgIGRhdG9zW3AyOnAyICsgOF0gPSBvZmYudG9fYnl0ZXMoOCwgJ2JpZycpCiAg
:::ICAgICAgICAgICAgICAgICAgcDIgKz0gOAogICAgICAgICAgICAgICAgbiArPSAx
:::CiAgICAgICAgcG9zICs9IHNpemUKICAgIHJldHVybiBuCgoKZGVmIF92YWxpZGFf
:::bTRhKHJ1dGEpOgogICAgIiIiVHJ1ZSBzaSBgcnV0YWAgc2lndWUgc2llbmRvIHVu
:::IE00QSBsZWdpYmxlIGRlc3B1ZXMgZGUgdG9jYXJsbzoKICAgIG11dGFnZW4gZGVi
:::ZSBhYnJpcmxvIChmdHlwL21vb3YgaW50YWN0b3MpIHkgRkZtcGVnIGRlbXV4ZWFy
:::IGVsIGF1ZGlvCiAgICBlbnRlcm8gY29uIC1jIGNvcHkgKHBydWViYSBxdWUgbG9z
:::IG9mZnNldHMgc3Rjby9jbzY0IGFwdW50YW4gYmllbikuCiAgICBOdW5jYSBsZXZh
:::bnRhLiIiIgogICAgdHJ5OgogICAgICAgIGZyb20gbXV0YWdlbi5tcDQgaW1wb3J0
:::IE1QNAogICAgICAgIE1QNChzdHIocnV0YSkpCiAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgRkZNUEVHOgogICAgICAgIHRy
:::eToKICAgICAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICAg
:::ICAgW3N0cihGRk1QRUcpLCAnLXYnLCAnZXJyb3InLCAnLWknLCBzdHIocnV0YSks
:::ICctbWFwJywKICAgICAgICAgICAgICAgICAnMDphJywgJy1jJywgJ2NvcHknLCAn
:::LWYnLCAnbnVsbCcsICctJ10sCiAgICAgICAgICAgICAgICBzdGRvdXQ9c3VicHJv
:::Y2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMLAogICAgICAg
:::ICAgICAgICAgdGltZW91dD0xMjApCiAgICAgICAgICAgIGlmIHIucmV0dXJuY29k
:::ZSAhPSAwOgogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICByZXR1
:::cm4gVHJ1ZQoKCmRlZiBfcXVpdGFyX2ZyZWVfaWQzKHApOgogICAgIiIidjIuMTY6
:::IHNpIGVsIC5tNGEgZW1waWV6YSBjb24gTlVFU1RSQSBjYWphICdmcmVlJyBxdWUg
:::ZW52dWVsdmUgZWwKICAgIElEMyAobWFyY2E6IHBheWxvYWQgYXJyYW5jYW5kbyBj
:::b24gbG9zIGJ5dGVzICdJRDMnKSwgbGEgcXVpdGEgeSByZXN0YQogICAgc3UgdGFt
:::YW5vIGEgbGFzIHRhYmxhcyBzdGNvL2NvNjQuIEFzaSByZWV0aXF1ZXRhciB1biBh
:::cmNoaXZvIG5vCiAgICBhY3VtdWxhIGNhamFzLiBEZXZ1ZWx2ZSBUcnVlIHNpIHNl
:::IHF1aXRvIGFsZ287IHNpIGN1YWxxdWllciBwYXNvCiAgICBmYWxsYSBkZWphIGVs
:::IGFyY2hpdm8gdGFsIGN1YWwgKGNvbiBzdSBJRDMgdmllam8sIHF1ZSBzaWd1ZSBz
:::aWVuZG8KICAgIHZhbGlkbykuIiIiCiAgICB0cnk6CiAgICAgICAgZGF0b3MgPSBi
:::eXRlYXJyYXkocC5yZWFkX2J5dGVzKCkpCiAgICAgICAgaWYgbGVuKGRhdG9zKSA8
:::IDI0OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICBpZiBieXRlcyhk
:::YXRvc1s0OjhdKSAhPSBiJ2ZyZWUnIG9yIGJ5dGVzKGRhdG9zWzg6MTFdKSAhPSBi
:::J0lEMyc6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHRhbSA9IGlu
:::dC5mcm9tX2J5dGVzKGRhdG9zWzo0XSwgJ2JpZycpCiAgICAgICAgaWYgdGFtIDwg
:::MTggb3IgdGFtID4gbGVuKGRhdG9zKSAtIDg6CiAgICAgICAgICAgIHJldHVybiBG
:::YWxzZQogICAgICAgIHJlc3RvID0gYnl0ZWFycmF5KGRhdG9zW3RhbTpdKQogICAg
:::ICAgIF9wYXJjaGVhcl9vZmZzZXRzX21wNChyZXN0bywgMCwgbGVuKHJlc3RvKSwg
:::LXRhbSkKICAgICAgICB0bXAgPSBwLndpdGhfbmFtZShwLnN0ZW0gKyAnLnNpbmlk
:::My5tNGEnKQogICAgICAgIHRtcC53cml0ZV9ieXRlcyhieXRlcyhyZXN0bykpCiAg
:::ICAgICAgaWYgX3ZhbGlkYV9tNGEodG1wKToKICAgICAgICAgICAgb3MucmVwbGFj
:::ZSh0bXAsIHApCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICBleGNlcHQgT1NFcnJvcjoK
:::ICAgICAgICAgICAgcGFzcwogICAgICAgIHJldHVybiBGYWxzZQogICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYgX2lkM19ieXRl
:::c19jb21vX21wMyh0aXR1bG8sIGFydGlzdGEsIGFsYnVtLCBmZWNoYSwgZHVyLCB1
:::cmwsIHBvcnRhZGEpOgogICAgIiIidjIuMTY6IHNlcmlhbGl6YSB1biB0YWcgSUQz
:::djIuNCBJREVOVElDTyBhbCBxdWUgbGxldmFuIGxvcyBNUDMKICAgIChtaXNtb3Mg
:::ZnJhbWVzIFRJVDIvVFBFMS9UUEUyL1RBTEIvVERSQy9UTEVOL0NPTU0vQVBJQywg
:::ZW5jb2Rpbmc9MQogICAgVVRGLTE2IGNvbiBCT00sIEFQSUMgY29uIG1pbWUgJ2lt
:::YWdlL2pwZycsIHRpcG8gMyA9IENPVkVSX0ZST05UIHkKICAgIGRlc2MgJ2F0dGFj
:::aGVkIHBpY3R1cmUnLCBKUEVHIHJlYWwpIHkgZGV2dWVsdmUgU09MTyBzdXMgYnl0
:::ZXMKICAgIGV4YWN0b3MgKGNhYmVjZXJhIGRlIDEwICsgcGF5bG9hZCksIGxpc3Rv
:::cyBwYXJhIGluY3J1c3RhciBlbiBlbAogICAgLm00YS4gU2luIGRhdG9zIHN1Zmlj
:::aWVudGVzIGRldnVlbHZlIE5vbmUuIiIiCiAgICBmcm9tIG11dGFnZW4uaWQzIGlt
:::cG9ydCAoQVBJQywgQ09NTSwgSUQzLCBUQUxCLCBURFJDLCBUSVQyLCBUTEVOLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIFRQRTEsIFRQRTIpCiAgICB0cnk6
:::CiAgICAgICAgdGFncyA9IElEMygpCiAgICAgICAgaWYgdGl0dWxvOgogICAgICAg
:::ICAgICB0YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVuY29kaW5nPTEsIHRleHQ9
:::W3RpdHVsb10pXSkKICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICB0YWdz
:::LnNldGFsbCgnVFBFMScsIFtUUEUxKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFd
:::KV0pCiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUyJywgW1RQRTIoZW5jb2Rp
:::bmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICBpZiBhbGJ1bToKICAgICAg
:::ICAgICAgdGFncy5zZXRhbGwoJ1RBTEInLCBbVEFMQihlbmNvZGluZz0xLCB0ZXh0
:::PVthbGJ1bV0pXSkKICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgdGFncy5z
:::ZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0pXSkK
:::ICAgICAgICBpZiBkdXI6CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::IHRhZ3Muc2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rpbmc9MCwgdGV4dD1bCiAg
:::ICAgICAgICAgICAgICAgICAgc3RyKGludChmbG9hdChkdXIpICogMTAwMCkpXSld
:::KQogICAgICAgICAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAg
:::ICAgICAgICAgICAgICBwYXNzCiAgICAgICAgaWYgdXJsOgogICAgICAgICAgICB0
:::YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVuY29kaW5nPTEsIGxhbmc9J2VuZycs
:::IGRlc2M9JycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::dGV4dD1bdXJsXSldKQogICAgICAgIGRhdG9zID0gcG9ydGFkYQogICAgICAgIGlm
:::IGRhdG9zIGFuZCBub3QgX2VzX2pwZyhkYXRvcyk6CiAgICAgICAgICAgIGRhdG9z
:::ID0gX2FfanBnKGRhdG9zKQogICAgICAgIGlmIGRhdG9zOgogICAgICAgICAgICB0
:::YWdzLnNldGFsbCgnQVBJQycsIFtBUElDKGVuY29kaW5nPTEsIG1pbWU9J2ltYWdl
:::L2pwZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdHlw
:::ZT0zLCBkZXNjPSdhdHRhY2hlZCBwaWN0dXJlJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBkYXRhPWRhdG9zKV0pCiAgICAgICAgaWYgbm90
:::IGxpc3QodGFncy5rZXlzKCkpOgogICAgICAgICAgICByZXR1cm4gTm9uZQogICAg
:::ICAgIHRtcCA9IFBhdGgodGVtcGZpbGUuZ2V0dGVtcGRpcigpKSAvICgKICAgICAg
:::ICAgICAgJ211c2lrYWxhbl9pZDNfJWQubXAzJyAlIG9zLmdldHBpZCgpKQogICAg
:::ICAgIHRyeToKICAgICAgICAgICAgdGFncy5zYXZlKHN0cih0bXApLCB2MT0wLCB2
:::Ml92ZXJzaW9uPTQpCiAgICAgICAgICAgIGRhdGEgPSB0bXAucmVhZF9ieXRlcygp
:::CiAgICAgICAgICAgIGlmIGRhdGFbOjNdICE9IGInSUQzJzoKICAgICAgICAgICAg
:::ICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIGIgPSBkYXRhWzY6MTBdICAgICAg
:::ICAgICMgdGFtYW5vIHN5bmNzYWZlICg3IGJpdHMgcG9yIGJ5dGUpCiAgICAgICAg
:::ICAgIHRhbSA9ICgoKGJbMF0gJiAweDdGKSA8PCAyMSkgfCAoKGJbMV0gJiAweDdG
:::KSA8PCAxNCkKICAgICAgICAgICAgICAgICAgIHwgKChiWzJdICYgMHg3RikgPDwg
:::NykgfCAoYlszXSAmIDB4N0YpKQogICAgICAgICAgICBpZiB0YW0gPD0gMCBvciAx
:::MCArIHRhbSA+IGxlbihkYXRhKToKICAgICAgICAgICAgICAgIHJldHVybiBOb25l
:::CiAgICAgICAgICAgIHJldHVybiBkYXRhWzoxMCArIHRhbV0KICAgICAgICBmaW5h
:::bGx5OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0bXAudW5saW5r
:::KCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBw
:::YXNzCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBOb25lCgoK
:::ZGVmIF9hbnRlcG9uZXJfaWQzX200YShwLCBibG9xdWUpOgogICAgIiIidjIuMTY6
:::IGFudGVwb25lIGFsIC5tNGEgbGEgY2FqYSAnZnJlZScgY29uIGVsIElEMyBkZW50
:::cm8sCiAgICByZWFqdXN0YW5kbyBhbnRlcyBsYXMgdGFibGFzIHN0Y28vY282NCAo
:::K3RhbWFubyBkZSBsYSBjYWphKS4gRWwKICAgIHJlc3VsdGFkbyBzZSB2YWxpZGEg
:::KG11dGFnZW4gKyBkZW11eCBkZSBGRm1wZWcpIEFOVEVTIGRlIHJlZW1wbGF6YXIK
:::ICAgIGVsIGFyY2hpdm86IHNpIGFsZ28gZmFsbGEsIGVsIC5tNGEgcXVlZGEgY29t
:::byBlc3RhYmEgKGNvbiBzdXMKICAgIGF0b21vcyBpbHN0KSB5IG51bmNhIHNlIHJv
:::bXBlIGxhIGRlc2NhcmdhLiBUcnVlIHNpIHNlIGVzY3JpYmlvLiIiIgogICAgaWYg
:::bm90IGJsb3F1ZToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHRyeToKICAgICAg
:::ICBjYWphID0gKGxlbihibG9xdWUpICsgOCkudG9fYnl0ZXMoNCwgJ2JpZycpICsg
:::YidmcmVlJyArIGJsb3F1ZQogICAgICAgIGRhdG9zID0gYnl0ZWFycmF5KHAucmVh
:::ZF9ieXRlcygpKQogICAgICAgIGlmIGxlbihkYXRvcykgPCAzMiBvciBieXRlcyhk
:::YXRvc1s0OjhdKSAhPSBiJ2Z0eXAnOgogICAgICAgICAgICByZXR1cm4gRmFsc2UK
:::ICAgICAgICBpZiBfcGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3MsIDAsIGxlbihk
:::YXRvcyksIGxlbihjYWphKSkgPD0gMDoKICAgICAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICAgICAgdG1wID0gcC53aXRoX25hbWUocC5zdGVtICsgJy5jb25pZDMubTRh
:::JykKICAgICAgICB0cnk6CiAgICAgICAgICAgIHRtcC53cml0ZV9ieXRlcyhieXRl
:::cyhjYWphKSArIGJ5dGVzKGRhdG9zKSkKICAgICAgICAgICAgaWYgX3ZhbGlkYV9t
:::NGEodG1wKToKICAgICAgICAgICAgICAgIG9zLnJlcGxhY2UodG1wLCBwKQogICAg
:::ICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBmaW5hbGx5OgogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICAg
:::ICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAg
:::cmV0dXJuIEZhbHNlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVy
:::biBGYWxzZQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBldGlxdWV0YXMKZGVmIF9hcnRp
:::c3RhX2xpbXBpbyhpbmZvKToKICAgICIiIk5vbWJyZSBkZWwgYXJ0aXN0YSBsZWdp
:::YmxlIHBhcmEgcmVwcm9kdWN0b3Jlcy4KCiAgICBMb3MgY2FuYWxlcyBhdXRvbWF0
:::aWNvcyBkZSBtdXNpY2EgZGUgWW91VHViZSBzZSBsbGFtYW4gJ1ggLSBUb3BpYyc7
:::CiAgICBlc2Ugc3VmaWpvIHNvYnJhIGN1YW5kbyBzZSB2ZSBlbiBsYSBwYW50YWxs
:::YSBkZSB1biByZXByb2R1Y3Rvci4iIiIKICAgIGEgPSAoaW5mby5nZXQoJ2FydGlz
:::dCcpIG9yIGluZm8uZ2V0KCdjcmVhdG9yJykKICAgICAgICAgb3IgaW5mby5nZXQo
:::J3VwbG9hZGVyJykgb3IgaW5mby5nZXQoJ2NoYW5uZWwnKSBvciAnJykKICAgIGEg
:::PSBzdHIoYSkuc3RyaXAoKQogICAgYSA9IHJlLnN1YihyJ1xzKi1ccypUb3BpY1xz
:::KiQnLCAnJywgYSwgZmxhZ3M9cmUuSSkuc3RyaXAoKQogICAgcmV0dXJuIGEKCgpk
:::ZWYgX2FsYnVtX2RlKGluZm8pOgogICAgIiIiQWxidW0gcGFyYSBlbCBhcmNoaXZv
:::IGZpbmFsLgoKICAgIHl0LWRscCBzb2xvIGVzY3JpYmUgYWxidW0gc2kgZWwgcHJv
:::cGlvIHZpZGVvIGxvIHRyYWUgKGNhc2kgbnVuY2EpOgogICAgcG9yIGVzbyBsb3Mg
:::cmVwcm9kdWN0b3JlcyBtb3N0cmFiYW4gJ2FsYnVtIGRlc2Nvbm9jaWRvJy4gT3Jk
:::ZW4gZGUKICAgIHByZWZlcmVuY2lhOiBhbGJ1bSByZWFsIC0+IG5vbWJyZSBkZSBs
:::YSBwbGF5bGlzdCAtPiBhcnRpc3RhLiIiIgogICAgZm9yIGNsYXZlIGluICgnYWxi
:::dW0nLCAncGxheWxpc3RfdGl0bGUnKToKICAgICAgICB2ID0gc3RyKGluZm8uZ2V0
:::KGNsYXZlKSBvciAnJykuc3RyaXAoKQogICAgICAgIGlmIHY6CiAgICAgICAgICAg
:::IHJldHVybiB2CiAgICByZXR1cm4gX2FydGlzdGFfbGltcGlvKGluZm8pIG9yICdZ
:::b3VUdWJlJwoKCmRlZiBhcGxpY2FyX3RhZ3MoaW5mbywgYXJjaGl2bywgbG9nPU5v
:::bmUsIGNhcmF0dWxhPU5vbmUpOgogICAgIiIiRXNjcmliZSBjb24gbXV0YWdlbiBs
:::YXMgZXRpcXVldGFzIGRlbCBhcmNoaXZvIGZpbmFsLgoKICAgIEdhcmFudGl6YSBx
:::dWUgVE9ET1MgbG9zIHJlcHJvZHVjdG9yZXMgbXVlc3RyZW4gYXJ0aXN0YSB5IGFs
:::YnVtLAogICAgYXVucXVlIEZGbXBlZ01ldGFkYXRhIGRlIHl0LWRscCBubyBsb3Mg
:::aGF5YSBlc2NyaXRvLiBDYWRhIGZvcm1hdG8KICAgIGNvbiBTVSBmb3JtYSBlc3Rh
:::bmRhcjoKICAgICAgwrcgTVAzOiBJRDN2Mi40IGNvbiB0ZXh0b3MgVVRGLTE2IChl
:::bmNvZGluZz0xKSB5IEFQSUMobWltZQogICAgICAgICdpbWFnZS9qcGcnLCB0aXBv
:::IDMsIGRlc2MgJ2F0dGFjaGVkIHBpY3R1cmUnKSwgY2FsY2FkbyBkZWwKICAgICAg
:::ICBNUDMgZGUgcmVmZXJlbmNpYSBxdWUgZWwgcmVwcm9kdWN0b3IgZGVsIHVzdWFy
:::aW8gbXVlc3RyYQogICAgICAgIGJpZW4uIEVsIHBhc2UgYW50aWd1byB1c2FiYSBl
:::bmNvZGluZz0zIChVVEYtOCkgZGVudHJvIGRlIHVuCiAgICAgICAgdGFnIHYyLjM6
:::IGZ1ZXJhIGRlIGVzcGVjaWZpY2FjaW9uLCB5IGxvcyByZXByb2R1Y3RvcmVzCiAg
:::ICAgICAgYmFyYXRvcyBkZXNjYXJ0YWJhbiBsYSBldGlxdWV0YSBFTlRFUkEgKG5p
:::IGFydGlzdGEsIG5pCiAgICAgICAgYWxidW0sIG5pIHBvcnRhZGEpLgogICAgICDC
:::tyBNNEE6IGF0b21vcyBNUDQgZXN0YW5kYXIgKMKpbmFtL8KpQVJUL2FBUlQvwqlh
:::bGIvwqlkYXkvwqljbXQpIHkKICAgICAgICBjb3ZyIGVuIEpQRUcsIGNvbW8gaVR1
:::bmVzOyBhZGVtYXMgKHYyLjgpIGVsIGF0b21vIG1vb3YgcXVlZGEKICAgICAgICBB
:::TCBQUklOQ0lQSU8gZGVsIGFyY2hpdm8gKGZhc3RzdGFydCk6IGZmbXBlZyBsbyBl
:::c2NyaWJlIGFsCiAgICAgICAgZmluYWwgeSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJh
:::dG9zIHNvbG8gZXNjYW5lYW4gbGEgY2FiZWNlcmEsCiAgICAgICAgcG9yIGVzbyBt
:::b3N0cmFiYW4gJ3Vua25vd24nIGF1bnF1ZSBsYXMgZXRpcXVldGFzIGVzdHV2aWVy
:::YW4uCiAgICAgICAgWSBkZXNkZSBsYSB2Mi4xNiBUQU1CSUVOIGVsIG1pc21vIHRh
:::ZyBJRDN2Mi40IHF1ZSBsbGV2YW4gbG9zCiAgICAgICAgTVAzICh0ZXh0b3MgVVRG
:::LTE2IGNvbiBCT00gKyBBUElDIEpQRUcpIGRlbnRybyBkZSB1bmEgY2FqYQogICAg
:::ICAgICdmcmVlJyBkZWxhbnRlIGRlIHRvZG8gKGZyZWUgLT4gZnR5cCAtPiBtb292
:::IC0+IG1kYXQpLCBjb24gbG9zCiAgICAgICAgb2Zmc2V0cyBzdGNvL2NvNjQgcmVh
:::anVzdGFkb3M6IGVsIFNoZW5qdSBpZ25vcmEgbG9zIGF0b21vcyBNUDQKICAgICAg
:::ICBwZXJvIGxlZSBlbCBJRDMgY29tbyBlbiBsb3MgTVAzIHF1ZSBzaSBtdWVzdHJh
:::LiBMYSBjYWphIHNlCiAgICAgICAgdmFsaWRhIChtdXRhZ2VuICsgZGVtdXggZGUg
:::RkZtcGVnKSBhbnRlcyBkZSByZWVtcGxhemFyOyBzaQogICAgICAgIGFsZ28gZmFs
:::bGEgZWwgYXJjaGl2byBxdWVkYSBzb2xvIGNvbiBsb3MgYXRvbW9zIGlsc3QuCiAg
:::ICAgIMK3IFdBVjogSUQzIGRlbnRybyBkZWwgUklGRiAobXV0YWdlbi53YXZlKSwg
:::aWd1YWwgcXVlIGVsIE1QMywKICAgICAgICBtYXMgQVBJQyBjb24gbGEgY2FyYXR1
:::bGEgKG51ZXZvIGVuIHYyLjcpLgogICAgICDCtyBGTEFDOiBWb3JiaXMgY29tbWVu
:::dHMgKyBQaWN0dXJlIGVuIEpQRUcuCiAgICAgIMK3IFdNQTogQVNGIFRpdGxlL0F1
:::dGhvci9XTS9BbGJ1bVRpdGxlL1dNL0F1dGhvclVSTCArIFdNL1BpY3R1cmUuCiAg
:::ICAgIMK3IGxhIGNhcmF0dWxhIFNJRU1QUkUgYWNhYmEgZW4gSlBFRyB5IHNlIGVz
:::Y3JpYmUgQVFVSSBjb24KICAgICAgICBtdXRhZ2VuOiBkZXNkZSB2Mi43IEVtYmVk
:::VGh1bWJuYWlsIHlhIG5vIHRvY2EgbGEgY2FyYXR1bGEKICAgICAgICAoc3UgbWV0
:::b2RvIGNhbWJpYSBlbnRyZSB2ZXJzaW9uZXMgZGUgeXQtZGxwIHkgYWxndW5hCiAg
:::ICAgICAgY29udmVyc2lvbiBzdXlhIGRlamFiYSBQTkcvV2ViUCBxdWUgbG9zIHJl
:::cHJvZHVjdG9yZXMKICAgICAgICBiYXJhdG9zIG5vIGxlZW4pOwogICAgICDCtyBl
:::bCBjb21lbnRhcmlvIGd1YXJkYSBsYSBVUkwgZGVsIHZpZGVvIChjb21vIGVsIHNj
:::cmlwdCBhbnRpZ3VvKS4KICAgIGBjYXJhdHVsYWAgc29uIGxvcyBieXRlcyBkZSBs
:::YSBtaW5pYXR1cmEgZGVzY2FyZ2FkYSAob3BjaW9uYWwpLiIiIgogICAgdHJ5Ogog
:::ICAgICAgIHAgPSBQYXRoKGFyY2hpdm8pCiAgICAgICAgaWYgbm90IHAuZXhpc3Rz
:::KCk6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIGFydGlzdGEgPSBfYXJ0aXN0
:::YV9saW1waW8oaW5mbykKICAgICAgICBhbGJ1bSA9IF9hbGJ1bV9kZShpbmZvKQog
:::ICAgICAgIHRpdHVsbyA9IHN0cihpbmZvLmdldCgndHJhY2snKSBvciBpbmZvLmdl
:::dCgndGl0bGUnKSBvciAnJykuc3RyaXAoKQogICAgICAgIGZlY2hhID0gc3RyKGlu
:::Zm8uZ2V0KCdyZWxlYXNlX3llYXInKSBvciAnJykKICAgICAgICBpZiBub3QgZmVj
:::aGE6CiAgICAgICAgICAgIGZlY2hhID0gc3RyKGluZm8uZ2V0KCd1cGxvYWRfZGF0
:::ZScpIG9yICcnKQogICAgICAgICAgICBpZiBsZW4oZmVjaGEpID09IDggYW5kIGZl
:::Y2hhLmlzZGlnaXQoKToKICAgICAgICAgICAgICAgIGZlY2hhID0gZmVjaGFbOjRd
:::CiAgICAgICAgdXJsID0gc3RyKGluZm8uZ2V0KCd3ZWJwYWdlX3VybCcpIG9yICcn
:::KS5zdHJpcCgpCiAgICAgICAgaWYgY2FyYXR1bGEgYW5kIG5vdCBfZXNfanBnKGNh
:::cmF0dWxhKToKICAgICAgICAgICAgY2FyYXR1bGEgPSBfYV9qcGcoY2FyYXR1bGEp
:::CiAgICAgICAgZXh0ID0gcC5zdWZmaXgubG93ZXIoKQogICAgICAgIGlmIGV4dCA9
:::PSAnLm00YSc6CiAgICAgICAgICAgICMgdjIuMTY6IHNpIGVsIGFyY2hpdm8geWEg
:::bGxldmEgbGEgY2FqYSBmcmVlKElEMykgZGUgdW5hCiAgICAgICAgICAgICMgZXRp
:::cXVldGFkYSBhbnRlcmlvciwgc2UgcXVpdGEgcHJpbWVybyAocmVzdGF1cmFuZG8g
:::b2Zmc2V0cykKICAgICAgICAgICAgIyBwYXJhIG5vIGFjdW11bGFyIGNhamFzIGFs
:::IHJlZXRpcXVldGFyLgogICAgICAgICAgICBfcXVpdGFyX2ZyZWVfaWQzKHApCiAg
:::ICAgICAgICAgICMgdjIuODogQU5URVMgZGUgZXRpcXVldGFyLCBtb292ICh0aXR1
:::bG8vYXJ0aXN0YS9hbGJ1bS9jb3ZyKQogICAgICAgICAgICAjIGFsIHByaW5jaXBp
:::byBkZWwgYXJjaGl2bzsgbXV0YWdlbiBjb25zZXJ2YSBlc2Ugb3JkZW4uCiAgICAg
:::ICAgICAgIGlmIF9tb292X2FsX3ByaW5jaXBpbyhwKSBhbmQgbG9nOgogICAgICAg
:::ICAgICAgICAgbG9nKCdNNEEgcmVvcmRlbmFkbzogZXRpcXVldGFzIGFsIGluaWNp
:::byAoZmFzdHN0YXJ0LCAnCiAgICAgICAgICAgICAgICAgICAgJ2NvbW8gaVR1bmVz
:::KScsICdncmlzJykKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLm1wNCBpbXBvcnQg
:::TVA0LCBNUDRDb3ZlcgogICAgICAgICAgICBtID0gTVA0KHN0cihwKSkKICAgICAg
:::ICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgbVsnXHhhOW5hbSddID0g
:::W3RpdHVsb10KICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAg
:::IG1bJ1x4YTlBUlQnXSA9IFthcnRpc3RhXQogICAgICAgICAgICAgICAgbVsnYUFS
:::VCddID0gW2FydGlzdGFdCiAgICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAg
:::ICAgICAgbVsnXHhhOWFsYiddID0gW2FsYnVtXQogICAgICAgICAgICBpZiBmZWNo
:::YToKICAgICAgICAgICAgICAgIG1bJ1x4YTlkYXknXSA9IFtmZWNoYV0KICAgICAg
:::ICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAgbVsnXHhhOWNtdCddID0gW3Vy
:::bF0KICAgICAgICAgICAgIyAtLSBjYXJhdHVsYTogZGVzZGUgdjIuNyBsYSBlc2Ny
:::aWJlIFNJRU1QUkUgZXN0ZSBwYXNlIGNvbgogICAgICAgICAgICAjICAgIG11dGFn
:::ZW4gKEVtYmVkVGh1bWJuYWlsIHlhIG5vIHBhcnRpY2lwYSkuIEF0b21vCiAgICAg
:::ICAgICAgICMgICAgZXN0YW5kYXIgJ2NvdnInIChzaW4gZWwgcHJlZmlqbyAoYykp
:::OyBlbiBtdXRhZ2VuCiAgICAgICAgICAgICMgICAgbW9kZXJubyBlc2NyaWJpciAn
:::XHhhOWNvdnInIGxhbnphIFR5cGVFcnJvci4KICAgICAgICAgICAgdmllamFzID0g
:::bS5nZXQoJ2NvdnInKSBvciBtLmdldCgnXHhhOWNvdnInKSBvciBbXQogICAgICAg
:::ICAgICBwb3J0YWRhX2ZpbmFsID0gTm9uZQogICAgICAgICAgICBpZiBub3Qgdmll
:::amFzOgogICAgICAgICAgICAgICAgaWYgY2FyYXR1bGE6CiAgICAgICAgICAgICAg
:::ICAgICAgbVsnY292ciddID0gW01QNENvdmVyKGNhcmF0dWxhLCBNUDRDb3Zlci5G
:::T1JNQVRfSlBFRyldCiAgICAgICAgICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9
:::IGNhcmF0dWxhCiAgICAgICAgICAgIGVsaWYgYWxsKGMuaW1hZ2Vmb3JtYXQgIT0g
:::TVA0Q292ZXIuRk9STUFUX0pQRUcKICAgICAgICAgICAgICAgICAgICAgZm9yIGMg
:::aW4gdmllamFzKToKICAgICAgICAgICAgICAgIG51ZXZhID0gX2FfanBnKGJ5dGVz
:::KHZpZWphc1swXSkpIG9yIGNhcmF0dWxhCiAgICAgICAgICAgICAgICBpZiBudWV2
:::YToKICAgICAgICAgICAgICAgICAgICBtWydjb3ZyJ10gPSBbTVA0Q292ZXIobnVl
:::dmEsIE1QNENvdmVyLkZPUk1BVF9KUEVHKV0KICAgICAgICAgICAgICAgICAgICBt
:::LnBvcCgnXHhhOWNvdnInLCBOb25lKQogICAgICAgICAgICAgICAgICAgIHBvcnRh
:::ZGFfZmluYWwgPSBudWV2YQogICAgICAgICAgICBlbGlmIG0uZ2V0KCdceGE5Y292
:::cicpOgogICAgICAgICAgICAgICAgbVsnY292ciddID0gdmllamFzCiAgICAgICAg
:::ICAgICAgICBtLnBvcCgnXHhhOWNvdnInLCBOb25lKQogICAgICAgICAgICAgICAg
:::cG9ydGFkYV9maW5hbCA9IGJ5dGVzKHZpZWphc1swXSkKICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBieXRlcyh2aWVqYXNb
:::MF0pCiAgICAgICAgICAgIG0uc2F2ZSgpCiAgICAgICAgICAgICMgLS0gdjIuMTY6
:::IGVsIFNoZW5qdSBpZ25vcmEgbG9zIGF0b21vcyBpbHN0IGRlbCBNNEEgKHByb2Jh
:::ZG8KICAgICAgICAgICAgIyAgICBlbiB2Mi43IGNvbiBpbHN0IGNvcnJlY3RvcyB5
:::IGVuIHYyLjggY29uIGZhc3RzdGFydCkgcGVybwogICAgICAgICAgICAjICAgIGxl
:::ZSBlbCBJRDMgZGUgbG9zIE1QMy4gU2UgZ3VhcmRhbiBsb3MgZGF0b3MgRVhBQ1RP
:::IGlndWFsCiAgICAgICAgICAgICMgICAgcXVlIGVuIGVsIE1QMzogZWwgbWlzbW8g
:::dGFnIElEM3YyLjQgKFVURi0xNiBjb24gQk9NICsKICAgICAgICAgICAgIyAgICBB
:::UElDIEpQRUcpIGRlbnRybyBkZSB1bmEgY2FqYSAnZnJlZScgZGVsYW50ZSBkZWwg
:::YXJjaGl2bwogICAgICAgICAgICAjICAgIChmcmVlIC0+IGZ0eXAgLT4gbW9vdiAt
:::PiBtZGF0KSwgY29uIGxvcyBvZmZzZXRzCiAgICAgICAgICAgICMgICAgc3Rjby9j
:::bzY0IHJlYWp1c3RhZG9zLiBVbiBJRDMgY3J1ZG8gYW50ZXMgZGUgZnR5cCBkYWJh
:::CiAgICAgICAgICAgICMgICAgImVycm9yIiBlbiBlbCBmaXJtd2FyZTsgbGEgY2Fq
:::YSAnZnJlZScgZXMgMTAwJSBsZWdhbCB5CiAgICAgICAgICAgICMgICAgY3VhbHF1
:::aWVyIHBhcnNlciBsYSBzYWx0YS4gU2kgbGEgdmFsaWRhY2lvbiBmYWxsYSwgZWwK
:::ICAgICAgICAgICAgIyAgICBhcmNoaXZvIHF1ZWRhIHNvbG8gY29uIGxvcyBhdG9t
:::b3MgaWxzdDogbnVuY2Egc2Ugcm9tcGUuCiAgICAgICAgICAgIGR1ciA9IGluZm8u
:::Z2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAgIGJsb3F1ZSA9IF9pZDNfYnl0ZXNf
:::Y29tb19tcDModGl0dWxvLCBhcnRpc3RhLCBhbGJ1bSwgZmVjaGEsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZHVyLCB1cmwsIHBvcnRh
:::ZGFfZmluYWwpCiAgICAgICAgICAgIGlmIGJsb3F1ZSBhbmQgX2FudGVwb25lcl9p
:::ZDNfbTRhKHAsIGJsb3F1ZSkgYW5kIGxvZzoKICAgICAgICAgICAgICAgIGxvZygn
:::RXRpcXVldGFzIElEMyAobGFzIG1pc21hcyBkZWwgTVAzKSBhw7FhZGlkYXMgYWwg
:::JwogICAgICAgICAgICAgICAgICAgICdpbmljaW8gZGVsIE00QScsICdncmlzJykK
:::ICAgICAgICBlbGlmIGV4dCA9PSAnLm1wMyc6CiAgICAgICAgICAgICMgRm9ybWF0
:::byBFWEFDVE8gZGVsIE1QMyBkZSByZWZlcmVuY2lhIChTbmFwdHViZSwgZXNjcml0
:::byBwb3IKICAgICAgICAgICAgIyBGRm1wZWcvTGF2ZikgcXVlIGVsIHJlcHJvZHVj
:::dG9yIGRlbCB1c3VhcmlvIFNJIG11ZXN0cmE6CiAgICAgICAgICAgICMgICBJRDN2
:::Mi40LjAgKyBUSVQyL1RQRTEvVEFMQi9BUElDIGVuIGVuY29kaW5nPTEgKFVURi0x
:::NiBjb24KICAgICAgICAgICAgIyAgIEJPTSkgKyBBUElDKG1pbWUgJ2ltYWdlL2pw
:::ZycsIHRpcG8gMyA9IENPVkVSX0ZST05ULCBkZXNjCiAgICAgICAgICAgICMgICAn
:::YXR0YWNoZWQgcGljdHVyZScsIEpQRUcgcmVhbCkuIEVsIHBhc2UgYW50ZXJpb3Ig
:::ZXNjcmliaWEKICAgICAgICAgICAgIyAgIGVuY29kaW5nPTMgKFVURi04KSBkZW50
:::cm8gZGUgdW4gdGFnIHYyLjM6IGZ1ZXJhIGRlCiAgICAgICAgICAgICMgICBlc3Bl
:::Y2lmaWNhY2lvbiwgeSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9zIGRlc2NhcnRh
:::YmFuCiAgICAgICAgICAgICMgICBsYSBldGlxdWV0YSBlbnRlcmEgKG5pIGFydGlz
:::dGEsIG5pIGFsYnVtLCBuaSBwb3J0YWRhKS4KICAgICAgICAgICAgZnJvbSBtdXRh
:::Z2VuLmlkMyBpbXBvcnQgKEFQSUMsIENPTU0sIElEMywgVEFMQiwgVERSQywgVElU
:::MiwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIFRMRU4sIFRQ
:::RTEsIFRQRTIpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRhZ3Mg
:::PSBJRDMoc3RyKHApKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAg
:::ICAgICAgICAgICAgdGFncyA9IElEMygpCiAgICAgICAgICAgIGlmIHRpdHVsbzoK
:::ICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUSVQyJywgW1RJVDIoZW5jb2Rp
:::bmc9MSwgdGV4dD1bdGl0dWxvXSldKQogICAgICAgICAgICBpZiBhcnRpc3RhOgog
:::ICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShlbmNvZGlu
:::Zz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICAgICAgdGFncy5zZXRh
:::bGwoJ1RQRTInLCBbVFBFMihlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQog
:::ICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxs
:::KCdUQUxCJywgW1RBTEIoZW5jb2Rpbmc9MSwgdGV4dD1bYWxidW1dKV0pCiAgICAg
:::ICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RE
:::UkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAgICAg
:::ICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAgaWYgZHVy
:::OgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHRhZ3Mu
:::c2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rpbmc9MCwgdGV4dD1bCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIHN0cihpbnQoZmxvYXQoZHVyKSAqIDEwMDApKV0pXSkK
:::ICAgICAgICAgICAgICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9yKToK
:::ICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGlmIHVybDoKICAg
:::ICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdDT01NJywgW0NPTU0oZW5jb2Rpbmc9
:::MSwgbGFuZz0nZW5nJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZGVzYz0nJywgdGV4dD1bdXJsXSldKQogICAgICAgICAgICAjIFBv
:::cnRhZGE6IG1pc21hcyBjb25zdGFudGVzIGRlbCBhcmNoaXZvIGRlIHJlZmVyZW5j
:::aWEuCiAgICAgICAgICAgICMgQnl0ZXM6IGBjYXJhdHVsYWAgbywgc2kgRW1iZWRU
:::aHVtYm5haWwgeWEgaW5jcnVzdG8gYWxnbywKICAgICAgICAgICAgIyBsb3MgZGF0
:::b3MgZGVsIEFQSUMgZXhpc3RlbnRlOyBzaWVtcHJlIGFjYWJhbW9zIGVuIEpQRUcu
:::CiAgICAgICAgICAgIGRhdG9zID0gY2FyYXR1bGEKICAgICAgICAgICAgaWYgbm90
:::IGRhdG9zOgogICAgICAgICAgICAgICAgYXBpY3MgPSB0YWdzLmdldGFsbCgnQVBJ
:::QycpCiAgICAgICAgICAgICAgICBpZiBhcGljczoKICAgICAgICAgICAgICAgICAg
:::ICBkYXRvcyA9IGFwaWNzWzBdLmRhdGEKICAgICAgICAgICAgaWYgZGF0b3MgYW5k
:::IG5vdCBfZXNfanBnKGRhdG9zKToKICAgICAgICAgICAgICAgIGRhdG9zID0gX2Ff
:::anBnKGRhdG9zKQogICAgICAgICAgICBpZiBkYXRvczoKICAgICAgICAgICAgICAg
:::IHRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMoZW5jb2Rpbmc9MSwgbWltZT0naW1h
:::Z2UvanBnJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hlZCBwaWN0dXJlJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGF0YT1kYXRvcyldKQogICAg
:::ICAgICAgICAjIHYyLjQgKyBVVEYtMTY6IGxhIG1pc21hIGNvbWJpbmFjaW9uIGRl
:::bCBhcmNoaXZvIGRlCiAgICAgICAgICAgICMgcmVmZXJlbmNpYSAoSUQzdjIuNC4w
:::IGVzY3JpdG8gcG9yIExhdmY2MC4zLjEwMCkuCiAgICAgICAgICAgIHRhZ3Muc2F2
:::ZShzdHIocCksIHYyX3ZlcnNpb249NCkKICAgICAgICBlbGlmIGV4dCA9PSAnLndh
:::dic6CiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5pZDMgaW1wb3J0IChBUElDLCBD
:::T01NLCBURFJDLCBUSVQyLCBUTEVOLCBUUEUxLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgVFBFMiwgVEFMQikKICAgICAgICAgICAgZnJvbSBt
:::dXRhZ2VuLndhdmUgaW1wb3J0IFdBVkUKICAgICAgICAgICAgdyA9IFdBVkUoc3Ry
:::KHApKQogICAgICAgICAgICBpZiB3LnRhZ3MgaXMgTm9uZToKICAgICAgICAgICAg
:::ICAgIHcuYWRkX3RhZ3MoKQogICAgICAgICAgICAjIGVuY29kaW5nPTEgKFVURi0x
:::NiksIG1pc21hIHJlZ2xhIHF1ZSBlbiBNUDM6IGxvcwogICAgICAgICAgICAjIHJl
:::cHJvZHVjdG9yZXMgYmFyYXRvcyBubyBwYXJzZWFuIGZyYW1lcyBVVEYtOC4KICAg
:::ICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFs
:::bCgnVElUMicsIFtUSVQyKGVuY29kaW5nPTEsIHRleHQ9W3RpdHVsb10pXSkKICAg
:::ICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAgIHcudGFncy5zZXRh
:::bGwoJ1RQRTEnLCBbVFBFMShlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQog
:::ICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVFBFMicsIFtUUEUyKGVuY29k
:::aW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgIGlmIGFsYnVtOgog
:::ICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVEFMQicsIFtUQUxCKGVuY29k
:::aW5nPTEsIHRleHQ9W2FsYnVtXSldKQogICAgICAgICAgICBpZiBmZWNoYToKICAg
:::ICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGlu
:::Zz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAgICAgICAgZHVyID0gaW5mby5nZXQo
:::J2R1cmF0aW9uJykKICAgICAgICAgICAgaWYgZHVyOgogICAgICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RMRU4nLCBb
:::VExFTihlbmNvZGluZz0wLCB0ZXh0PVsKICAgICAgICAgICAgICAgICAgICAgICAg
:::c3RyKGludChmbG9hdChkdXIpICogMTAwMCkpXSldKQogICAgICAgICAgICAgICAg
:::ZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgICAgICAgICAg
:::ICAgIHBhc3MKICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAgdy50
:::YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVuY29kaW5nPTEsIGxhbmc9J2VuZycs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVz
:::Yz0nJywgdGV4dD1bdXJsXSldKQogICAgICAgICAgICAjIHYyLjc6IGNhcmF0dWxh
:::IGVuIGVsIElEMyBkZWwgV0FWIChtaXNtYXMgY29uc3RhbnRlcyBxdWUKICAgICAg
:::ICAgICAgIyBlbCBNUDMgZGUgcmVmZXJlbmNpYSksIHBhcmEgbG9zIHJlcHJvZHVj
:::dG9yZXMgcXVlIGxlZW4KICAgICAgICAgICAgIyBlbCBjaHVuayAnaWQzICcgZGVu
:::dHJvIGRlbCBSSUZGLgogICAgICAgICAgICBkYXRvcyA9IGNhcmF0dWxhCiAgICAg
:::ICAgICAgIGlmIG5vdCBkYXRvczoKICAgICAgICAgICAgICAgIGFwaWNzID0gdy50
:::YWdzLmdldGFsbCgnQVBJQycpCiAgICAgICAgICAgICAgICBpZiBhcGljczoKICAg
:::ICAgICAgICAgICAgICAgICBkYXRvcyA9IGFwaWNzWzBdLmRhdGEKICAgICAgICAg
:::ICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9zKToKICAgICAgICAgICAg
:::ICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQogICAgICAgICAgICBpZiBkYXRvczoK
:::ICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ0FQSUMnLCBbQVBJQyhlbmNv
:::ZGluZz0xLCBtaW1lPSdpbWFnZS9qcGcnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHR5cGU9MywgZGVzYz0nYXR0YWNoZWQgcGlj
:::dHVyZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgZGF0YT1kYXRvcyldKQogICAgICAgICAgICB3LnNhdmUoKQogICAgICAgIGVs
:::aWYgZXh0ID09ICcuZmxhYyc6CiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5mbGFj
:::IGltcG9ydCBGTEFDLCBQaWN0dXJlCiAgICAgICAgICAgIGYgPSBGTEFDKHN0cihw
:::KSkKICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgZlsndGl0
:::bGUnXSA9IFt0aXR1bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAg
:::ICAgICAgICBmWydhcnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAgICAgICAgICAg
:::ZlsnYWxidW1hcnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAgICAgICBpZiBhbGJ1
:::bToKICAgICAgICAgICAgICAgIGZbJ2FsYnVtJ10gPSBbYWxidW1dCiAgICAgICAg
:::ICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgZlsnZGF0ZSddID0gW2ZlY2hh
:::XQogICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICBmWydjb21tZW50
:::J10gPSBbdXJsXQogICAgICAgICAgICBpZiBub3QgZi5waWN0dXJlczoKICAgICAg
:::ICAgICAgICAgIGlmIGNhcmF0dWxhOgogICAgICAgICAgICAgICAgICAgIHBpYyA9
:::IFBpY3R1cmUoKQogICAgICAgICAgICAgICAgICAgIHBpYy5taW1lLCBwaWMudHlw
:::ZSwgcGljLmRlc2MgPSAnaW1hZ2UvanBlZycsIDMsICdDb3ZlcicKICAgICAgICAg
:::ICAgICAgICAgICBwaWMuZGF0YSA9IGNhcmF0dWxhCiAgICAgICAgICAgICAgICAg
:::ICAgZi5hZGRfcGljdHVyZShwaWMpCiAgICAgICAgICAgIGVsaWYgYWxsKHBpLm1p
:::bWUgIT0gJ2ltYWdlL2pwZWcnIGZvciBwaSBpbiBmLnBpY3R1cmVzKToKICAgICAg
:::ICAgICAgICAgIG51ZXZhID0gX2FfanBnKGYucGljdHVyZXNbMF0uZGF0YSkgb3Ig
:::Y2FyYXR1bGEKICAgICAgICAgICAgICAgIGlmIG51ZXZhOgogICAgICAgICAgICAg
:::ICAgICAgIGZvciB2aWVqYSBpbiBsaXN0KGYucGljdHVyZXMpOgogICAgICAgICAg
:::ICAgICAgICAgICAgICBmLnJlbW92ZV9waWN0dXJlKHZpZWphKQogICAgICAgICAg
:::ICAgICAgICAgIHBpYyA9IFBpY3R1cmUoKQogICAgICAgICAgICAgICAgICAgIHBp
:::Yy5taW1lLCBwaWMudHlwZSwgcGljLmRlc2MgPSAnaW1hZ2UvanBlZycsIDMsICdD
:::b3ZlcicKICAgICAgICAgICAgICAgICAgICBwaWMuZGF0YSA9IG51ZXZhCiAgICAg
:::ICAgICAgICAgICAgICAgZi5hZGRfcGljdHVyZShwaWMpCiAgICAgICAgICAgIGYu
:::c2F2ZSgpCiAgICAgICAgZWxpZiBleHQgPT0gJy53bWEnOgogICAgICAgICAgICBm
:::cm9tIG11dGFnZW4uYXNmIGltcG9ydCBBU0YsIEFTRkJ5dGVBcnJheUF0dHJpYnV0
:::ZQogICAgICAgICAgICBhID0gQVNGKHN0cihwKSkKICAgICAgICAgICAgaWYgdGl0
:::dWxvOgogICAgICAgICAgICAgICAgYVsnVGl0bGUnXSA9IFt0aXR1bG9dCiAgICAg
:::ICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICBhWydBdXRob3InXSA9
:::IFthcnRpc3RhXQogICAgICAgICAgICAgICAgYVsnV00vQWxidW1BcnRpc3QnXSA9
:::IFthcnRpc3RhXQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAg
:::IGFbJ1dNL0FsYnVtVGl0bGUnXSA9IFthbGJ1bV0KICAgICAgICAgICAgaWYgZmVj
:::aGE6CiAgICAgICAgICAgICAgICBhWydXTS9ZZWFyJ10gPSBbZmVjaGFdCiAgICAg
:::ICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIGFbJ0Rlc2NyaXB0aW9uJ10g
:::PSBbdXJsXQogICAgICAgICAgICAgICAgYVsnV00vQXV0aG9yVVJMJ10gPSBbdXJs
:::XQogICAgICAgICAgICBpZiBjYXJhdHVsYToKICAgICAgICAgICAgICAgIGFbJ1dN
:::L1BpY3R1cmUnXSA9IFtBU0ZCeXRlQXJyYXlBdHRyaWJ1dGUoCiAgICAgICAgICAg
:::ICAgICAgICAgX3dtX3BpY3R1cmUoY2FyYXR1bGEsIHRpdHVsbyBvciAnQ292ZXIn
:::KSldCiAgICAgICAgICAgIGEuc2F2ZSgpCiAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgaWYgbG9nOgogICAgICAgICAgICBleHRyYSA9ICcg
:::wrcgY2Fyw6F0dWxhIEpQRUcnIGlmIGNhcmF0dWxhIGVsc2UgJycKICAgICAgICAg
:::ICAgbG9nKCdFdGlxdWV0YXMgZXNjcml0YXM6IGFydGlzdGEgwqslc8K7IMK3IMOh
:::bGJ1bSDCqyVzwrslcycKICAgICAgICAgICAgICAgICUgKGFydGlzdGEgb3IgJ+KA
:::lCcsIGFsYnVtIG9yICfigJQnLCBleHRyYSksICdncmlzJykKICAgIGV4Y2VwdCBF
:::eGNlcHRpb24gYXMgZToKICAgICAgICAjIGxhcyBldGlxdWV0YXMgbm8gc29uIGNy
:::aXRpY2FzOiBudW5jYSBkZWJlbiByb21wZXIgbGEgZGVzY2FyZ2EKICAgICAgICBp
:::ZiBsb2c6CiAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkaWVyb24gZXNjcmliaXIg
:::dG9kYXMgbGFzIGV0aXF1ZXRhczogJXMnICUgZSwKICAgICAgICAgICAgICAgICdh
:::dmlzbycpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGRlc2NhcmdhcwpkZWYgZGVzY2Fy
:::Z2FyX2F1ZGlvKHVybCwgbm9tYnJlX2ZtdCwgY2FsaWRhZCwgZGVzdGlubywgZW1i
:::ZWJlciwgY29sYSk6CiAgICAiIiJBQUMgKC5tNGEpIC8gTVAzIC8gRkxBQyAvIFdB
:::ViB2w61hIHBvc3Rwcm9jZXNhZG9yZXMgZGUgeXQtZGxwLgoKICAgIHl0LWRscCBT
:::T0xPIGJhamEsIGNvbnZpZXJ0ZSB5IGVzY3JpYmUgbG9zIG1ldGFkYXRvcyBkZSB0
:::ZXh0bwogICAgKEZGbXBlZ01ldGFkYXRhKS4gTGEgY2Fyw6F0dWxhIE5PIGxhIGlu
:::Y3J1c3RhIEVtYmVkVGh1bWJuYWlsOiBkZXNkZQogICAgdjIuNyBsYSBlc2NyaWJl
:::IGFwbGljYXJfdGFncyBjb24gbXV0YWdlbiAoY292ciBlbiBtNGEsIEFQSUMgZW4K
:::ICAgIG1wMy93YXYsIFBpY3R1cmUgZW4gZmxhYyksIHNpZW1wcmUgZW4gSlBFRyB5
:::IGNvbiBsYSBlc3RydWN0dXJhCiAgICBleGFjdGEgcXVlIGxlZW4gbG9zIHJlcHJv
:::ZHVjdG9yZXMuIEFzw60gZWwgcmVzdWx0YWRvIG5vIGRlcGVuZGUgZGUKICAgIGxv
:::cyBtw6l0b2RvcyBpbnRlcm5vcyBkZSBFbWJlZFRodW1ibmFpbCwgcXVlIGNhbWJp
:::YW4gZW50cmUKICAgIHZlcnNpb25lcyBkZSB5dC1kbHAgKGFudGVzIGNvbnZlcnTD
:::rWEgbGEgcG9ydGFkYSBhIFBORywgeSBzdQogICAgbcOpdG9kbyBmZm1wZWcgYWRq
:::dW50YSBsYSBpbWFnZW4gY29tbyBzdHJlYW0gZGUgdsOtZGVvKS4iIiIKICAgIGRl
:::ZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwg
:::dCkpCgogICAgZm10ID0gRk9STUFUT1Nbbm9tYnJlX2ZtdF0KICAgIGNhcnBldGEg
:::PSBkZXN0aW5vICAgICAgICAgICMgdjIuMzogc2luIHN1YmNhcnBldGFzIHBvciBm
:::b3JtYXRvCiAgICBjYXJwZXRhLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9
:::VHJ1ZSkKICAgIGNvZGVjID0gZm10WydleHQnXQogICAgY29uX3BvcnRhZGEgPSBl
:::bWJlYmVyIGFuZCBub21icmVfZm10IGluICgnQUFDJywgJ01QMycsICdGTEFDJywg
:::J1dBVicpCiAgICBjb25fdGFncyA9IGVtYmViZXIKICAgIHBwcyA9IFtdCiAgICBp
:::ZiBjb25fcG9ydGFkYToKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBl
:::Z1RodW1ibmFpbHNDb252ZXJ0b3InLCAnZm9ybWF0JzogJ2pwZycsCiAgICAgICAg
:::ICAgICAgICAgICAgJ3doZW4nOiAnYmVmb3JlX2RsJ30pCiAgICBwcHMuYXBwZW5k
:::KHsna2V5JzogJ0ZGbXBlZ0V4dHJhY3RBdWRpbycsICdwcmVmZXJyZWRjb2RlYyc6
:::IGNvZGVjLAogICAgICAgICAgICAgICAgJ3ByZWZlcnJlZHF1YWxpdHknOiBjYWxp
:::ZGFkIG9yICcwJ30pCiAgICBpZiBjb25fdGFnczoKICAgICAgICBwcHMuYXBwZW5k
:::KHsna2V5JzogJ0ZGbXBlZ01ldGFkYXRhJywgJ2FkZF9tZXRhZGF0YSc6IFRydWV9
:::KQogICAgIyB2Mi43OiBTSU4gRW1iZWRUaHVtYm5haWwuIExhIG1pbmlhdHVyYSAo
:::ZGVqYWRhIGVuIC5qcGcganVudG8gYWwKICAgICMgYXJjaGl2byBwb3Igd3JpdGV0
:::aHVtYm5haWwgKyBDb252ZXJ0b3IpIGxhIGluY3J1c3RhIGFwbGljYXJfdGFncwog
:::ICAgIyBjb24gbXV0YWdlbjogZXN0cnVjdHVyYSBnYXJhbnRpemFkYSBlbiB0b2Rv
:::cyBsb3MgZm9ybWF0b3MgeSBzaW4KICAgICMgZGVwZW5kZXIgZGUgbG9zIG3DqXRv
:::ZG9zIGludGVybm9zIGRlIHl0LWRscC4KICAgIG8gPSBvcHRzX2Jhc2UoY2FycGV0
:::YSwgY29sYSkKICAgIG9bJ2Zvcm1hdCddID0gJ2Jlc3RhdWRpby9iZXN0JwogICAg
:::b1sncG9zdHByb2Nlc3NvcnMnXSA9IHBwcwogICAgb1snd3JpdGV0aHVtYm5haWwn
:::XSA9IGNvbl9wb3J0YWRhCiAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMg
:::eWRsOgogICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxv
:::YWQ9VHJ1ZSkKICAgIGFyY2hpdm8gPSBhcmNoaXZvX2ZpbmFsKGluZm8sIGNhcnBl
:::dGEsIGNvZGVjKQogICAgY2FyYXR1bGEgPSBfbWluaWF0dXJhX2J5dGVzKGNhcnBl
:::dGEsIGFyY2hpdm8pCiAgICBpZiBhcmNoaXZvIGFuZCBjb25fcG9ydGFkYToKICAg
:::ICAgICBsaW1waWFyX21pbmlhdHVyYXMoY2FycGV0YSwgYXJjaGl2bykKICAgIGlm
:::IGFyY2hpdm86CiAgICAgICAgYXBsaWNhcl90YWdzKGluZm8sIGFyY2hpdm8sIGxv
:::ZywgY2FyYXR1bGEpCiAgICByZXR1cm4gaW5mbywgYXJjaGl2bwoKCmRlZiBkZXNj
:::YXJnYXJfd21hKHVybCwgY2FsaWRhZCwgZGVzdGlubywgZW1iZWJlciwgY29sYSk6
:::CiAgICAiIiJXTUEgOTYvMTI4IGticHM6IHl0LWRscCBubyBzb3BvcnRhIHdtYSwg
:::YXPDrSBxdWUgc2UgYmFqYSBhIFdBViAoY29uCiAgICBldGlxdWV0YXMpIHkgbHVl
:::Z28gRkZtcGVnIHJlY29kaWZpY2EgYSB3bWF2MiBkZW50cm8gZGVsIC53bWEgZmlu
:::YWwuCiAgICBMYSBjYXLDoXR1bGEgKFdNL1BpY3R1cmUsIGVuIEpQRUcpIHkgbGEg
:::VVJMIChXTS9BdXRob3JVUkwpIHNlCiAgICBpbmNydXN0YW4gY29uIG11dGFnZW4s
:::IGNvbW8gZW4gZWwgc2NyaXB0IGFudGlndW8uIiIiCiAgICBkZWYgbG9nKG0sIHQ9
:::J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIGNh
:::cnBldGEgPSBkZXN0aW5vICAgICAgICAgICMgdjIuMzogc2luIHN1YmNhcnBldGFz
:::IHBvciBmb3JtYXRvCiAgICB0bXAgPSBjYXJwZXRhIC8gJ190bXAnCiAgICBzaHV0
:::aWwucm10cmVlKHRtcCwgaWdub3JlX2Vycm9ycz1UcnVlKQogICAgdG1wLm1rZGly
:::KHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG8gPSBvcHRzX2Jhc2Uo
:::dG1wLCBjb2xhKQogICAgb1snZm9ybWF0J10gPSAnYmVzdGF1ZGlvL2Jlc3QnCiAg
:::ICBwcHMgPSBbeydrZXknOiAnRkZtcGVnRXh0cmFjdEF1ZGlvJywgJ3ByZWZlcnJl
:::ZGNvZGVjJzogJ3dhdicsCiAgICAgICAgICAgICdwcmVmZXJyZWRxdWFsaXR5Jzog
:::JzAnfV0KICAgIGlmIGVtYmViZXI6CiAgICAgICAgcHBzLmluc2VydCgwLCB7J2tl
:::eSc6ICdGRm1wZWdUaHVtYm5haWxzQ29udmVydG9yJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAnZm9ybWF0JzogJ2pwZycsICd3aGVuJzogJ2JlZm9yZV9kbCd9KQog
:::ICAgICAgIHBwcy5hcHBlbmQoeydrZXknOiAnRkZtcGVnTWV0YWRhdGEnLCAnYWRk
:::X21ldGFkYXRhJzogVHJ1ZX0pCiAgICBvWydwb3N0cHJvY2Vzc29ycyddID0gcHBz
:::CiAgICBvWyd3cml0ZXRodW1ibmFpbCddID0gZW1iZWJlcgogICAgd2l0aCBZVF9E
:::TFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICBpbmZvID0geWRsLmV4dHJh
:::Y3RfaW5mbyh1cmwsIGRvd25sb2FkPVRydWUpCiAgICB3YXYgPSBhcmNoaXZvX2Zp
:::bmFsKGluZm8sIHRtcCwgJ3dhdicpCiAgICBpZiBub3Qgd2F2OgogICAgICAgIHJh
:::aXNlIFJ1bnRpbWVFcnJvcignTm8gc2UgZW5jb250csOzIGVsIFdBViBpbnRlcm1l
:::ZGlvLicpCiAgICBtZXRhID0gW10KICAgIGlmIGVtYmViZXI6CiAgICAgICAgYXJ0
:::aXN0YSA9IChpbmZvLmdldCgnYXJ0aXN0Jykgb3IgaW5mby5nZXQoJ3VwbG9hZGVy
:::JykKICAgICAgICAgICAgICAgICAgIG9yIGluZm8uZ2V0KCdjaGFubmVsJykgb3Ig
:::JycpCiAgICAgICAgaWYgaW5mby5nZXQoJ3RpdGxlJyk6CiAgICAgICAgICAgIG1l
:::dGEgKz0gWyctbWV0YWRhdGEnLCAndGl0bGU9JyArIHN0cihpbmZvWyd0aXRsZSdd
:::KV0KICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICBtZXRhICs9IFsnLW1l
:::dGFkYXRhJywgJ2FydGlzdD0nICsgc3RyKGFydGlzdGEpXQogICAgd21hID0gY2Fy
:::cGV0YSAvIChsaW1waWFyX25vbWJyZShpbmZvLmdldCgndGl0bGUnKSBvciAnYXVk
:::aW8nKSArICcud21hJykKICAgIGNtZCA9IFtzdHIoRkZNUEVHKSwgJy15JywgJy1p
:::Jywgc3RyKHdhdiksICctdm4nLAogICAgICAgICAgICctYzphJywgJ3dtYXYyJywg
:::Jy1iOmEnLCBmJ3tjYWxpZGFkfWsnXSArIG1ldGEgKyBbc3RyKHdtYSldCiAgICBv
:::ayA9IGNvbnZlcnRpcl9mZm1wZWcoCiAgICAgICAgY21kLCBmJ0NvbnZpcnRpZW5k
:::byBhIFdNQSAod21hdjIgwrcge2NhbGlkYWR9IGticHMpJywgY29sYSkKICAgIGlm
:::IG5vdCBvazoKICAgICAgICByYWlzZSBSdW50aW1lRXJyb3IoJ0ZGbXBlZyBubyBw
:::dWRvIGNyZWFyIGVsIGFyY2hpdm8gV01BLicpCiAgICBjYXJhdHVsYSA9IE5vbmUK
:::ICAgIGlmIGVtYmViZXI6CiAgICAgICAganBncyA9IHNvcnRlZCh0bXAuZ2xvYign
:::Ki5qcGcnKSwKICAgICAgICAgICAgICAgICAgICAgIGtleT1sYW1iZGEgcTogcS5z
:::dGF0KCkuc3RfbXRpbWUsIHJldmVyc2U9VHJ1ZSkKICAgICAgICBpZiBqcGdzOgog
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBjYXJhdHVsYSA9IGpwZ3Nb
:::MF0ucmVhZF9ieXRlcygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAg
:::ICAgICAgICAgICAgY2FyYXR1bGEgPSBOb25lCiAgICBhcGxpY2FyX3RhZ3MoaW5m
:::bywgd21hLCBsb2csIGNhcmF0dWxhKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGln
:::bm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHJldHVybiBpbmZvLCB3bWEKCgpkZWYgbWV0
:::YV9yaWZmX2luZm8oaW5mbyk6CiAgICAiIiJ2Mi43OiBhcmd1bWVudG9zIC1tZXRh
:::ZGF0YSBwYXJhIGxvcyB0YWdzIFJJRkYgSU5GTyBkZWwgQVZJLgoKICAgIEZGbXBl
:::ZyBsb3MgbWFwZWEgYSBJTkFNICh0aXR1bG8pLCBJQVJUIChhcnRpc3RhKSwgSVBS
:::RCAoYWxidW0pLAogICAgSUNSRCAoZmVjaGEpIGUgSUNNVCAoY29tZW50YXJpbykg
:::ZGVudHJvIGRlbCBjaHVuayBMSVNUL0lORk8gZGVsCiAgICBSSUZGLCBxdWUgZXMg
:::ZG9uZGUgbG9zIHJlcHJvZHVjdG9yZXMgYnVzY2FuIGxvcyBkYXRvcyBkZSB1biBB
:::VkkuIiIiCiAgICB0aXR1bG8gPSBzdHIoaW5mby5nZXQoJ3RyYWNrJykgb3IgaW5m
:::by5nZXQoJ3RpdGxlJykgb3IgJycpLnN0cmlwKCkKICAgIGFydGlzdGEgPSBfYXJ0
:::aXN0YV9saW1waW8oaW5mbykKICAgIGFsYnVtID0gX2FsYnVtX2RlKGluZm8pCiAg
:::ICBmZWNoYSA9IHN0cihpbmZvLmdldCgncmVsZWFzZV95ZWFyJykgb3IgJycpCiAg
:::ICBpZiBub3QgZmVjaGE6CiAgICAgICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3Vw
:::bG9hZF9kYXRlJykgb3IgJycpWzo0XQogICAgdXJsID0gc3RyKGluZm8uZ2V0KCd3
:::ZWJwYWdlX3VybCcpIG9yICcnKS5zdHJpcCgpCiAgICBtZXRhID0gW10KICAgIGlm
:::IHRpdHVsbzoKICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ3RpdGxlPScg
:::KyB0aXR1bG9dCiAgICBpZiBhcnRpc3RhOgogICAgICAgIG1ldGEgKz0gWyctbWV0
:::YWRhdGEnLCAnYXJ0aXN0PScgKyBhcnRpc3RhXQogICAgaWYgYWxidW06CiAgICAg
:::ICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICdhbGJ1bT0nICsgYWxidW1dCiAgICBp
:::ZiBmZWNoYToKICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2RhdGU9JyAr
:::IGZlY2hhXQogICAgaWYgdXJsOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEn
:::LCAnY29tbWVudD0nICsgdXJsXQogICAgcmV0dXJuIG1ldGEKCgojIFBhcsOhbWV0
:::cm9zIG9maWNpYWxlcyBkZWwgcmVwbyBmZGQ0cy9wb3J0YWJsZV9tcDNfcGxheWVy
:::X3ZpZGVvX2NvbnZlcnRlcl90b29scwojICh2aWRlbzJzaGVuanUxOC5zaCk6IE1K
:::UEVHIDE2IGZwcyArIFBDTSAyMjA1MCBIeiwgcm90YWRvcyBwYXJhIGxhIHBhbnRh
:::bGxhCiMgdmVydGljYWwgZGUgMTI4eDE2MCBkZWwgcmVwcm9kdWN0b3Igc2hlaWp1
:::IGRlIDEuOCBwdWxnYWRhcy4KVkZfU0hFSUpVID0gJ3NjYWxlPS0yOjEyOCwgY3Jv
:::cD0xNjA6MTI4LCB0cmFuc3Bvc2U9MiwgdmZsaXAnCiMgVmFyaWFudGUgYSBwcnVl
:::YmEgZGUgYmFsYXMgcGFyYSB2aWRlb3MgY3VhZHJhZG9zL3ZlcnRpY2FsZXMgKFNo
:::b3J0cyksCiMgZG9uZGUgZWwgcmVjb3J0ZSAxNjA6MTI4IG9yaWdpbmFsIHNlcsOt
:::YSBpbXBvc2libGU6ClZGX1NFR1VSTyA9ICgnc2NhbGU9MTYwOjEyODpmb3JjZV9v
:::cmlnaW5hbF9hc3BlY3RfcmF0aW89ZGVjcmVhc2UsJwogICAgICAgICAgICAgJ3Bh
:::ZD0xNjA6MTI4Oihvdy1pdykvMjoob2gtaWgpLzIsdHJhbnNwb3NlPTIsdmZsaXAn
:::KQoKCmRlZiBkZXNjYXJnYXJfYXZpKHVybCwgZGVzdGlubywgY29sYSk6CiAgICAi
:::IiJWaWRlbyBBVkkgcGFyYSBlbCByZXByb2R1Y3RvciBzaGVpanUgMS44IiAxMjh4
:::MTYwLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5w
:::dXQoKCdsb2cnLCBtLCB0KSkKCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAg
:::ICAjIHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgdG1wID0g
:::Y2FycGV0YSAvICdfdG1wJwogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9l
:::cnJvcnM9VHJ1ZSkKICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29r
:::PVRydWUpCiAgICBvID0gb3B0c19iYXNlKHRtcCwgY29sYSkKICAgICMgUGFyYSB1
:::bmEgcGFudGFsbGEgZGUgMTI4eDE2MCBiYXN0YSBjb24gNDgwcDogYWhvcnJhIG11
:::Y2hhIGRlc2NhcmdhLgogICAgb1snZm9ybWF0J10gPSAoJ2Jlc3RbaGVpZ2h0PD00
:::ODBdW2V4dD1tcDRdL2Jlc3RbaGVpZ2h0PD00ODBdLycKICAgICAgICAgICAgICAg
:::ICAgICdidipbaGVpZ2h0PD00ODBdK2JhL2InKQogICAgb1snbWVyZ2Vfb3V0cHV0
:::X2Zvcm1hdCddID0gJ21wNCcKICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBh
:::cyB5ZGw6CiAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3du
:::bG9hZD1UcnVlKQogICAgb3JpZ2VuID0gYXJjaGl2b19maW5hbChpbmZvLCB0bXAs
:::ICdtcDQnKQogICAgaWYgbm90IG9yaWdlbjoKICAgICAgICBvcmlnZW4gPSAoYXJj
:::aGl2b19maW5hbChpbmZvLCB0bXAsICdta3YnKQogICAgICAgICAgICAgICAgICBv
:::ciBhcmNoaXZvX2ZpbmFsKGluZm8sIHRtcCwgJ3dlYm0nKSkKICAgIGlmIG5vdCBv
:::cmlnZW46CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9yKCdObyBzZSBlbmNvbnRy
:::w7MgZWwgdmlkZW8gZGVzY2FyZ2Fkby4nKQogICAgYXZpID0gY2FycGV0YSAvIChs
:::aW1waWFyX25vbWJyZShpbmZvLmdldCgndGl0bGUnKSBvciAndmlkZW8nKSArICcu
:::YXZpJykKICAgICMgdjIuNzogZXRpcXVldGFzIFJJRkYgSU5GTyBkZW50cm8gZGVs
:::IEFWSSAodmVyIG1ldGFfcmlmZl9pbmZvKQogICAgIyBwYXJhIHF1ZSBlbCB2aWRl
:::byB0YW1iaWVuIG11ZXN0cmUgdGl0dWxvIHkgYXJ0aXN0YSBkb25kZSBlbAogICAg
:::IyByZXByb2R1Y3RvciBzZXBhIGxlZXJsYXMuCiAgICBtZXRhID0gbWV0YV9yaWZm
:::X2luZm8oaW5mbykKICAgIGJhc2UgPSBbc3RyKEZGTVBFRyksICcteScsICctaScs
:::IHN0cihvcmlnZW4pLCAnLXInLCAnMTYnLAogICAgICAgICAgICAnLWFjb2RlYycs
:::ICdwY21fczE2bGUnLCAnLWFjJywgJzInLCAnLWFyJywgJzIyMDUwJywKICAgICAg
:::ICAgICAgJy1waXhfZm10JywgJ3l1dmo0MjBwJywgJy1jOnYnLCAnbWpwZWcnLCAn
:::LXE6dicsICcyJ10gKyBtZXRhCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoYmFz
:::ZSArIFsnLXZmJywgVkZfU0hFSUpVLCBzdHIoYXZpKV0sCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ0NvbnZpcnRpZW5kbyBhIEFWSSAxMjh4MTYwIChzaGVpanUg
:::MS44IiknLCBjb2xhKQogICAgaWYgbm90IG9rOgogICAgICAgIGxvZygnVmlkZW8g
:::Y29uIHByb3BvcmNpw7NuIG5vIGVzdMOhbmRhcjsgJwogICAgICAgICAgICAncmVp
:::bnRlbnRhbmRvIGVuIG1vZG8gY29tcGF0aWJsZS4uLicsICdhdmlzbycpCiAgICAg
:::ICAgb2sgPSBjb252ZXJ0aXJfZmZtcGVnKGJhc2UgKyBbJy12ZicsIFZGX1NFR1VS
:::Tywgc3RyKGF2aSldLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnUmVj
:::b252aXJ0aWVuZG8gYSBBVkkgMTI4eDE2MCcsIGNvbGEpCiAgICBpZiBub3Qgb2s6
:::CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9yKCdGRm1wZWcgbm8gcHVkbyBjcmVh
:::ciBlbCBhcmNoaXZvIEFWSS4nKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9y
:::ZV9lcnJvcnM9VHJ1ZSkKICAgIHJldHVybiBpbmZvLCBhdmkKCgojIC0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0gZXN0aW1hY2nDs24KS0JQU19FU1RJTUFET1MgPSB7CiAgICAnQUFD
:::JzogMTI4LCAgICAgIyB0ZWNobyBkZWwgZm9ybWF0bwogICAgJ1dNQSc6IDEyOCwK
:::ICAgICdXQVYnOiAxNDExLCAgICAjIFBDTSA0NC4xIGtIeiDCtyAxNiBiaXQgwrcg
:::ZXN0w6lyZW8KICAgICdGTEFDJzogOTUwLCAgICAjIHTDrXBpY28gZGUgbcO6c2lj
:::YSBwcm9jZWRlbnRlIGRlIFlvdVR1YmUKICAgICdBVkknOiAxNDkwLCAgICAjIH43
:::ODQga2JwcyBNSlBFRyAxNmZwcyArIDcwNiBrYnBzIFBDTSAyMjA1MCBlc3TDqXJl
:::bwp9CgoKZGVmIGVzdGltYXJfYnl0ZXMoZHVyYWNpb25fcywgZm9ybWF0bywgY2Fs
:::aWRhZCwgZW1iZWJlcik6CiAgICAiIiJFc3RpbWEgZWwgdGFtYcOxbyBmaW5hbCBl
:::biBieXRlcyAoY8OhbGN1bG8gcHVybywgdGVzdGVhYmxlKS4iIiIKICAgIGlmIGZv
:::cm1hdG8gaW4gKCdNUDMnLCAnQUFDJywgJ1dNQScpOgogICAgICAgIGticHMgPSBp
:::bnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkgb3IgMCkKICAg
:::ICAgICBpZiBub3Qga2JwczoKICAgICAgICAgICAga2JwcyA9IEtCUFNfRVNUSU1B
:::RE9TLmdldChmb3JtYXRvLCAxMjgpCiAgICBlbHNlOgogICAgICAgIGticHMgPSBL
:::QlBTX0VTVElNQURPUy5nZXQoZm9ybWF0bywgMTI4KQogICAgZXh0cmEgPSAxMjBf
:::MDAwIGlmIChlbWJlYmVyIGFuZCBmb3JtYXRvIGluICgnQUFDJywgJ01QMycsICdG
:::TEFDJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ1dBVicpKSBlbHNlIDAKICAgIHJldHVybiBkdXJhY2lvbl9zICoga2Jw
:::cyAqIDEwMDAgLyA4ICsgZXh0cmEKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY2FsaWRh
:::ZApkZWYgY2xhc2VfY2FsaWRhZChleHQsIGticHMpOgogICAgIiIiQ2xhc2lmaWNh
:::IHVuIGFyY2hpdm8uIERldnVlbHZlICh0ZXh0bywgbml2ZWwpIGNvbiBuaXZlbCAw
:::PW9rIDE9bWVkaWEgMj1iYWphLiIiIgogICAgaWYgZXh0ID09ICcubXAzJzoKICAg
:::ICAgICBpZiBrYnBzID49IDMxNToKICAgICAgICAgICAgcmV0dXJuICczMjAga2Jw
:::cycsIDAKICAgICAgICBpZiBrYnBzID49IDI1MDoKICAgICAgICAgICAgcmV0dXJu
:::ICcyNTYga2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDE4NToKICAgICAgICAg
:::ICAgcmV0dXJuICcxOTIga2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDEyMDoK
:::ICAgICAgICAgICAgcmV0dXJuICcxMjgga2JwcycsIDEKICAgICAgICByZXR1cm4g
:::Zid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy5tNGEnOgog
:::ICAgICAgIGlmIGticHMgPj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJ0V4Y2Vs
:::ZW50ZSAoQUFDIOKJpDEyOGspJywgMAogICAgICAgIGlmIGticHMgPj0gODI6CiAg
:::ICAgICAgICAgIHJldHVybiAnOTYga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7
:::a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy53bWEnOgogICAg
:::ICAgIGlmIGticHMgPj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJzEyOCBrYnBz
:::JywgMAogICAgICAgIGlmIGticHMgPj0gODg6CiAgICAgICAgICAgIHJldHVybiAn
:::OTYga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFqYSkn
:::LCAyCiAgICBpZiBleHQgaW4gKCcuZmxhYycsICcud2F2Jyk6CiAgICAgICAgcmV0
:::dXJuICdTaW4gcMOpcmRpZGEnLCAwCiAgICBpZiBleHQgPT0gJy5hdmknOgogICAg
:::ICAgIGlmIGticHMgPj0gMTIwMDoKICAgICAgICAgICAgcmV0dXJuIGYne2ticHN9
:::IGticHMgKE1KUEVHK1BDTSAxMjh4MTYwKScsIDAKICAgICAgICByZXR1cm4gZid7
:::a2Jwc30ga2JwcyAoYWxnbyBiYWpvKScsIDEKICAgIHJldHVybiBmJ3trYnBzfSBr
:::YnBzJywgMQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSB0ZW1hcwpURU1BUyA9IHsKICAg
:::ICdPc2N1cm8nOiBkaWN0KAogICAgICAgIGZvbmRvPScjMWUxZjIyJywgY2FtcG89
:::JyMyYTJkMzEnLCBjYW1wb19ib3JkZT0nIzNhM2U0NCcsCiAgICAgICAgdGV4dG89
:::JyNkOGRhZGMnLCB0ZXh0bzI9JyM5YTlmYTQnLAogICAgICAgIGJvdG9uPScjM2Ez
:::ZDQyJywgYm90b25fYWN0PScjNGE0ZTU1JywgYm90b25fdHh0PScjZThlYWVjJywK
:::ICAgICAgICBsb2c9JyMxNDE1MTgnLCBsb2dfdHh0PScjY2ZkM2Q3JywgYWNlbnRv
:::PScjNGY5Y2Y5JywKICAgICAgICBvaz0nIzdlYzk3ZicsIGVycm9yPScjZTU3Mzcz
:::JywgYXZpc289JyNkOGI2NGEnLCB0cm91Z2g9JyMyNjI4MmMnLAogICAgICAgIHBs
:::YWNlaG9sZGVyPScjNzc3YzgyJyksCiAgICAnQ2xhcm8nOiBkaWN0KAogICAgICAg
:::IGZvbmRvPScjZjJmM2Y1JywgY2FtcG89JyNmZmZmZmYnLCBjYW1wb19ib3JkZT0n
:::I2M0YzhjZCcsCiAgICAgICAgdGV4dG89JyMyNDI3MmEnLCB0ZXh0bzI9JyM2YTcw
:::NzYnLAogICAgICAgIGJvdG9uPScjZTNlNWU4JywgYm90b25fYWN0PScjZDJkNWRh
:::JywgYm90b25fdHh0PScjMjQyNzJhJywKICAgICAgICBsb2c9JyNmZmZmZmYnLCBs
:::b2dfdHh0PScjMmIyZTMxJywgYWNlbnRvPScjMWE2NmQ2JywKICAgICAgICBvaz0n
:::IzFlN2UzNCcsIGVycm9yPScjYzYyODI4JywgYXZpc289JyM5YTY3MDAnLCB0cm91
:::Z2g9JyNkZmUxZTQnLAogICAgICAgIHBsYWNlaG9sZGVyPScjOWFhMGE2JyksCn0K
:::ClBMQUNFSE9MREVSX1VSTCA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRj
:::aD92PS4uLicKCkZVRU5URV9VSSA9ICgnU2Vnb2UgVUknLCA5KQpGVUVOVEVfQlRO
:::ID0gKCdTZWdvZSBVSScsIDEwKQpGVUVOVEVfQlROX0cgPSAoJ1NlZ29lIFVJJywg
:::MTEpCkZVRU5URV9MT0cgPSAoJ0NvbnNvbGFzJywgMTApCgoKaWYgVEtfT0s6Cgog
:::ICAgY2xhc3MgQXBwKHRrLlRrKToKICAgICAgICAiIiJWZW50YW5hIHByaW5jaXBh
:::bCAoZGlzZcOxbyBlc3Blam8gZGVsIG1vY2t1cDogZ3J1cG9zIG9zY3Vyb3MpLiIi
:::IgoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSBjb25zdHJ1Y2Npw7NuCiAgICAgICAgZGVmIF9faW5pdF9f
:::KHNlbGYpOgogICAgICAgICAgICBpZiBnZXRhdHRyKHN5cywgJ2Zyb3plbicsIEZh
:::bHNlKToKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgc3VwZXIoKS5f
:::X2luaXRfXygpCiAgICAgICAgICAgIHNlbGYudGl0bGUoJ011c2lrQUxBTicpCiAg
:::ICAgICAgICAgIHNlbGYuZ2VvbWV0cnkoJzg2MHg4NDAnKQogICAgICAgICAgICBz
:::ZWxmLm1pbnNpemUoNzAwLCA2NjApCiAgICAgICAgICAgIHNlbGYuY29sYSA9IHF1
:::ZXVlLlF1ZXVlKCkKICAgICAgICAgICAgc2VsZi5fb2N1cGFkbyA9IEZhbHNlCiAg
:::ICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gVHJ1ZQogICAgICAgICAg
:::ICBzZWxmLl90ZW1hX2FjdHVhbCA9IEFKVVNURVMuZ2V0KCd0ZW1hJywgJ09zY3Vy
:::bycpCiAgICAgICAgICAgIGlmIHNlbGYuX3RlbWFfYWN0dWFsIG5vdCBpbiBURU1B
:::UzoKICAgICAgICAgICAgICAgIHNlbGYuX3RlbWFfYWN0dWFsID0gJ09zY3VybycK
:::CiAgICAgICAgICAgIHNlbGYuX2VzdGlsbyA9IHR0ay5TdHlsZShzZWxmKQogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBzZWxmLl9lc3RpbG8udGhlbWVf
:::dXNlKCdjbGFtJykKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgIHBhc3MKCiAgICAgICAgICAgIHNlbGYuX2NvbnN0cnVpcigpCiAg
:::ICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVtYSgpCiAgICAgICAgICAgIHNlbGYu
:::X2NvbmVjdGFyX2V2ZW50b3MoKQogICAgICAgICAgICBSRUdJU1RSTy5sb2cgPSBs
:::YW1iZGEgbSwgdD0nYXZpc28nOiBzZWxmLmNvbGEucHV0KCgnbG9nJywgbSwgdCkp
:::CiAgICAgICAgICAgIHNlbGYuYWZ0ZXIoODAsIHNlbGYuX2JvbWJlYXJfY29sYSkK
:::ICAgICAgICAgICAgc2VsZi5hZnRlcigxNTAsIHNlbGYuX2FycmFucXVlKQoKICAg
:::ICAgICBkZWYgX2NvbnN0cnVpcihzZWxmKToKICAgICAgICAgICAgc2VsZi5fd2cg
:::PSB7fSAgICAgICAgICMgcmVmZXJlbmNpYXMgcGFyYSBlbCB0ZW1hCiAgICAgICAg
:::ICAgIHNlbGYuX2J0bnMgPSBbXSAgICAgICAjIGJvdG9uZXMgcGxhbm9zIChwYXJh
:::IGhvdmVyL3RlbWEpCiAgICAgICAgICAgIG1hcmNvID0gdGsuRnJhbWUoc2VsZikK
:::ICAgICAgICAgICAgbWFyY28ucGFjayhmaWxsPSdib3RoJywgZXhwYW5kPVRydWUs
:::IHBhZHg9MTAsIHBhZHk9OCkKICAgICAgICAgICAgc2VsZi5fd2dbJ21hcmNvJ10g
:::PSBtYXJjbwogICAgICAgICAgICBtYXJjby5jb2x1bW5jb25maWd1cmUoMCwgd2Vp
:::Z2h0PTEpCgogICAgICAgICAgICAjIC0tLSBmaWxhIFRlbWEgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAg
:::IGYwID0gdGsuRnJhbWUobWFyY28pCiAgICAgICAgICAgIGYwLmdyaWQocm93PTAs
:::IGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0oMCwgNikpCiAgICAgICAgICAg
:::IHNlbGYuX3dnWydmMCddID0gZjAKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF90
:::ZW1hJ10gPSB0ay5MYWJlbChmMCwgdGV4dD0nVGVtYTonLCBmb250PUZVRU5URV9V
:::SSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF90ZW1hJ10ucGFjayhzaWRlPSds
:::ZWZ0JykKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYSA9IHR0ay5Db21ib2JveCgK
:::ICAgICAgICAgICAgICAgIGYwLCB2YWx1ZXM9bGlzdChURU1BUyksIHN0YXRlPSdy
:::ZWFkb25seScsIHdpZHRoPTksCiAgICAgICAgICAgICAgICBmb250PUZVRU5URV9V
:::SSwgc3R5bGU9J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX3Rl
:::bWEuc2V0KHNlbGYuX3RlbWFfYWN0dWFsKQogICAgICAgICAgICBzZWxmLmNtYl90
:::ZW1hLnBhY2soc2lkZT0nbGVmdCcsIHBhZHg9KDgsIDApLCBpcGFkeT0yKQoKICAg
:::ICAgICAgICAgIyAtLS0gZ3J1cG86IFVSTCBkZSBZb3VUdWJlIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBndSA9IHRrLkxh
:::YmVsRnJhbWUobWFyY28sIHRleHQ9J1VSTCBkZSBZb3VUdWJlJywgZm9udD1GVUVO
:::VEVfVUksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3Nv
:::bGlkJywgYmQ9MSkKICAgICAgICAgICAgZ3UuZ3JpZChyb3c9MSwgY29sdW1uPTAs
:::IHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydndSdd
:::ID0gZ3UKICAgICAgICAgICAgZ3UuY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0x
:::KQogICAgICAgICAgICBzZWxmLmVudF91cmwgPSB0ay5FbnRyeShndSwgZm9udD1G
:::VUVOVEVfVUksIHJlbGllZj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQogICAgICAgICAgICBz
:::ZWxmLmVudF91cmwuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9OCwgaXBh
:::ZHk9NSkKICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAg
:::ICAgICAgICAjIHYyLjEyOiBib3RvbiBQZWdhciAocGVnYSBlbCBlbmxhY2UgZGVs
:::IHBvcnRhcGFwZWxlcykgKyBYCiAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyID0g
:::c2VsZi5fYm90b24oZ3UsICdQZWdhcicsIHNlbGYuX3BlZ2FyX3VybCkKICAgICAg
:::ICAgICAgc2VsZi5idG5fcGVnYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNr
:::eT0nZScsIHBhZHg9KDAsIDQpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYuYnRuX3ggPSBzZWxmLl9ib3Rv
:::bihndSwgJ1gnLCBzZWxmLl9saW1waWFyX3VybCwgd2lkdGg9MykKICAgICAgICAg
:::ICAgc2VsZi5idG5feC5ncmlkKHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywg
:::cGFkeD0oMCwgOCksIGlwYWR5PTMpCgogICAgICAgICAgICAjIC0tLSBncnVwbzog
:::Rm9ybWF0byB5IGNhbGlkYWQgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tCiAgICAgICAgICAgIGdmID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0n
:::Rm9ybWF0byB5IGNhbGlkYWQnLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAg
:::ICAgICBnZi5ncmlkKHJvdz0yLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9
:::NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2dmJ10gPSBnZgogICAgICAgICAgICBn
:::Zi5jb2x1bW5jb25maWd1cmUoMSwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydsYmxfZm10J10gPSB0ay5MYWJlbChnZiwgdGV4dD0nRm9ybWF0bzonLCBm
:::b250PUZVRU5URV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9mbXQnXS5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PTUp
:::CiAgICAgICAgICAgIHNlbGYuY21iX2Zvcm1hdG8gPSB0dGsuQ29tYm9ib3goCiAg
:::ICAgICAgICAgICAgICBnZiwgdmFsdWVzPVtmWyd0ZXh0byddIGZvciBmIGluIEZP
:::Uk1BVE9TLnZhbHVlcygpXSwKICAgICAgICAgICAgICAgIHN0YXRlPSdyZWFkb25s
:::eScsIGZvbnQ9RlVFTlRFX1VJLCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAgICAg
:::ICAgICAgc2VsZi5jbWJfZm9ybWF0by5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3Rp
:::Y2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4
:::PTgsIHBhZHk9NSwgaXBhZHk9MikKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9j
:::YWwnXSA9IHRrLkxhYmVsKGdmLCB0ZXh0PSdDYWxpZGFkOicsIGZvbnQ9RlVFTlRF
:::X1VJKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2NhbCddLmdyaWQocm93PTEs
:::IGNvbHVtbj0wLCBzdGlja3k9J3cnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAg
:::ICAgc2VsZi5jbWJfY2FsaWRhZCA9IHR0ay5Db21ib2JveCgKICAgICAgICAgICAg
:::ICAgIGdmLCBzdGF0ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwgc3R5bGU9
:::J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQuZ3Jp
:::ZChyb3c9MSwgY29sdW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIpCiAgICAg
:::ICAgICAgIHNlbGYuX3dnWydsYmxfY2FyJ10gPSB0ay5MYWJlbChnZiwgdGV4dD0n
:::Q2FycGV0YTonLCBmb250PUZVRU5URV9VSSkKICAgICAgICAgICAgc2VsZi5fd2db
:::J2xibF9jYXInXS5ncmlkKHJvdz0yLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFk
:::eD04LCBwYWR5PTUpCiAgICAgICAgICAgIGZjID0gdGsuRnJhbWUoZ2YpCiAgICAg
:::ICAgICAgIGZjLmdyaWQocm93PTIsIGNvbHVtbj0xLCBzdGlja3k9J2V3JywgcGFk
:::eD04LCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydmYyddID0gZmMKICAg
:::ICAgICAgICAgZmMuY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAg
:::ICAgICBzZWxmLmVudF9jYXJwZXRhID0gdGsuRW50cnkoZmMsIGZvbnQ9RlVFTlRF
:::X1VJLCByZWxpZWY9J2ZsYXQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgaGlnaGxpZ2h0dGhpY2tuZXNzPTEpCiAgICAgICAgICAgIHNl
:::bGYuZW50X2NhcnBldGEuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcn
:::LCBpcGFkeT00KQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgw
:::LCBBSlVTVEVTWydkZXN0aW5vJ10pCiAgICAgICAgICAgIHNlbGYuYnRuX2NhbWJp
:::YXIgPSBzZWxmLl9ib3RvbihmYywgJ0NhbWJpYXIuLi4nLCBzZWxmLl9jYW1iaWFy
:::X2NhcnBldGEpCiAgICAgICAgICAgIHNlbGYuYnRuX2NhbWJpYXIuZ3JpZChyb3c9
:::MCwgY29sdW1uPTEsIHBhZHg9KDgsIDApLCBpcGFkeT0zKQogICAgICAgICAgICBz
:::ZWxmLmJ0bl9hYnJpciA9IHNlbGYuX2JvdG9uKGZjLCAnQWJyaXInLCBzZWxmLl9h
:::YnJpcl9kZXN0aW5vLCB3aWR0aD01KQogICAgICAgICAgICBzZWxmLmJ0bl9hYnJp
:::ci5ncmlkKHJvdz0wLCBjb2x1bW49MiwgcGFkeD0oNiwgMCksIGlwYWR5PTMpCgog
:::ICAgICAgICAgICBzZWxmLnZhcl9lbWJlYmVyID0gdGsuQm9vbGVhblZhcih2YWx1
:::ZT1ib29sKEFKVVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAg
:::ICBzZWxmLmNoa19lbWJlYmVyID0gdGsuQ2hlY2tidXR0b24oCiAgICAgICAgICAg
:::ICAgICBnZiwgdGV4dD0nRW1iZWJlciBjYXLDoXR1bGEsIGFydGlzdGEgeSDDoWxi
:::dW0nLAogICAgICAgICAgICAgICAgdmFyaWFibGU9c2VsZi52YXJfZW1iZWJlciwg
:::Zm9udD1GVUVOVEVfVUksIGFuY2hvcj0ndycsCiAgICAgICAgICAgICAgICByZWxp
:::ZWY9J2ZsYXQnLCBoaWdobGlnaHR0aGlja25lc3M9MCwgYmQ9MCkKICAgICAgICAg
:::ICAgc2VsZi5jaGtfZW1iZWJlci5ncmlkKHJvdz0zLCBjb2x1bW49MCwgY29sdW1u
:::c3Bhbj0yLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5
:::PSdldycsIHBhZHg9OCwgcGFkeT0oMiwgNikpCiAgICAgICAgICAgICMgdjIuOTog
:::dsOtYSBhbnRpLWJsb3F1ZW8gKGNvb2tpZXMgZGVsIG5hdmVnYWRvciBzaSBZb3VU
:::dWJlCiAgICAgICAgICAgICMgcGlkZSB2ZXJpZmljYWNpw7NuKQogICAgICAgICAg
:::ICBzZWxmLl93Z1snbGJsX2Nvb2tpZXMnXSA9IHRrLkxhYmVsKAogICAgICAgICAg
:::ICAgICAgZ2YsIHRleHQ9J1NpIFlvdVR1YmUgYmxvcXVlYTonLCBmb250PUZVRU5U
:::RV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jb29raWVzJ10uZ3JpZChy
:::b3c9NCwgY29sdW1uPTAsIHN0aWNreT0ndycsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAg
:::IHNlbGYuY21iX2Nvb2tpZXMgPSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAgICAg
:::ICBnZiwgdmFsdWVzPShbJ0F1dG9tw6F0aWNvIChyZWNvbWVuZGFkbyknXQogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgKyBbJ1VzYXIgY29va2llcyBkZSAnICsg
:::bi5jYXBpdGFsaXplKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZv
:::ciBuIGluIE5BVkVHQURPUkVTX0NPT0tJRVNdKSwKICAgICAgICAgICAgICAgIHN0
:::YXRlPSdyZWFkb25seScsIGZvbnQ9RlVFTlRFX1VJLCBzdHlsZT0nZ3guVENvbWJv
:::Ym94JykKICAgICAgICAgICAgc2VsZi5jbWJfY29va2llcy5ncmlkKHJvdz00LCBj
:::b2x1bW49MSwgc3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBwYWR4PTgsIHBhZHk9NSwgaXBhZHk9MikKICAgICAgICAgICAgc2Vs
:::Zi5jbWJfY29va2llcy5zZXQoJ0F1dG9tw6F0aWNvIChyZWNvbWVuZGFkbyknKQoK
:::ICAgICAgICAgICAgIyAtLS0gZ3J1cG86IGVzdGltYWNpw7NuIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ2UgPSB0
:::ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdFc3RpbWFjacOzbicsIGZvbnQ9RlVF
:::TlRFX1VJLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdz
:::b2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdlLmdyaWQocm93PTMsIGNvbHVtbj0w
:::LCBzdGlja3k9J2V3JywgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1snZ2Un
:::XSA9IGdlCiAgICAgICAgICAgIGdlLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9
:::MSkKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbiA9IHRrLkxhYmVsKAog
:::ICAgICAgICAgICAgICAgZ2UsIHRleHQ9J0ludHJvZHVjZSB1bmEgVVJMIHkgcHVs
:::c2EgRXN0aW1hci4nLAogICAgICAgICAgICAgICAgZm9udD1GVUVOVEVfVUksIGFu
:::Y2hvcj0ndycpCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uZ3JpZChy
:::b3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5PTYpCiAgICAgICAgICAgIHNl
:::bGYuYnRuX2VzdGltYXIgPSBzZWxmLl9ib3RvbihnZSwgJ0VzdGltYXIgdGFtYW5v
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNl
:::bGYuX2FjY2lvbl9lc3RpbWFyKQogICAgICAgICAgICBzZWxmLmJ0bl9lc3RpbWFy
:::LmdyaWQocm93PTAsIGNvbHVtbj0xLCBzdGlja3k9J2UnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBpcGFkeT0zKQoKICAgICAgICAg
:::ICAgIyAtLS0gYm90b25lcyBncmFuZGVzIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBzZWxmLmJ0bl9kZXNjYXJn
:::YXIgPSBzZWxmLl9ib3RvbihtYXJjbywgJ0Rlc2NhcmdhciB5IGNvbnZlcnRpcics
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNl
:::bGYuX2FjY2lvbl9kZXNjYXJnYXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGZ1ZW50ZT1GVUVOVEVfQlROX0csIGFsdG89MikK
:::ICAgICAgICAgICAgc2VsZi5idG5fZGVzY2FyZ2FyLmdyaWQocm93PTQsIGNvbHVt
:::bj0wLCBzdGlja3k9J2V3JywgcGFkeT0oNywgNCkpCiAgICAgICAgICAgIHNlbGYu
:::YnRuX2NvbXByb2JhciA9IHNlbGYuX2JvdG9uKAogICAgICAgICAgICAgICAgbWFy
:::Y28sICdDb21wcm9iYXIgY2FsaWRhZCBkZSBsYSBjYXJwZXRhJywKICAgICAgICAg
:::ICAgICAgIHNlbGYuX2FjY2lvbl9jb21wcm9iYXIsIGZ1ZW50ZT1GVUVOVEVfQlRO
:::KQogICAgICAgICAgICBzZWxmLmJ0bl9jb21wcm9iYXIuZ3JpZChyb3c9NSwgY29s
:::dW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTMpCgogICAgICAgICAgICAjIC0tLSBl
:::c3RhZG8gKyBiYXJyYSBkZSBwcm9ncmVzbyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8gPSB0ay5MYWJl
:::bChtYXJjbywgdGV4dD0nJywgZm9udD1GVUVOVEVfVUksCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGFuY2hvcj0ndycpCiAgICAgICAgICAg
:::IHNlbGYubGJsX2VzdGFkby5ncmlkKHJvdz02LCBjb2x1bW49MCwgc3RpY2t5PSdl
:::dycsIHBhZHk9KDQsIDApKQogICAgICAgICAgICBzZWxmLmJhcnJhID0gdHRrLlBy
:::b2dyZXNzYmFyKAogICAgICAgICAgICAgICAgbWFyY28sIG1heGltdW09MTAwLCBz
:::dHlsZT0nZ3guSG9yaXpvbnRhbC5UUHJvZ3Jlc3NiYXInKQogICAgICAgICAgICBz
:::ZWxmLmJhcnJhLmdyaWQocm93PTcsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFk
:::eT0oMiwgNCkpCgogICAgICAgICAgICAjIC0tLSByZWdpc3RybyAobG9nKSAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cgPSBTY3JvbGxlZFRleHQobWFyY28sIGZvbnQ9RlVF
:::TlRFX0xPRywgaGVpZ2h0PTEyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgcmVsaWVmPSdmbGF0JywgYmQ9MCwgd3JhcD0nd29yZCcsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGF0ZT0nZGlz
:::YWJsZWQnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuZ3JpZChyb3c9OCwgY29s
:::dW1uPTAsIHN0aWNreT0nbnNldycpCiAgICAgICAgICAgIG1hcmNvLnJvd2NvbmZp
:::Z3VyZSg4LCB3ZWlnaHQ9MSkKICAgICAgICAgICAgZm9yIHRhZywgY29uZiBpbiAo
:::CiAgICAgICAgICAgICAgICAgICAgKCdpbmZvJywge30pLAogICAgICAgICAgICAg
:::ICAgICAgICgnZ3JpcycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ3RpdHVs
:::bycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ29rJywge30pLAogICAgICAg
:::ICAgICAgICAgICAgICgnYXZpc28nLCB7fSksCiAgICAgICAgICAgICAgICAgICAg
:::KCdlcnJvcicsIHt9KSk6CiAgICAgICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFn
:::X2NvbmZpZ3VyZSh0YWcsIGNvbmYpCgogICAgICAgICAgICAjIHNpbmNyb25pemFy
:::IHZhbG9yZXMgZ3VhcmRhZG9zCiAgICAgICAgICAgIGZtdCA9IEFKVVNURVMuZ2V0
:::KCdmb3JtYXRvJywgJ0FBQycpCiAgICAgICAgICAgIGlmIGZtdCBub3QgaW4gRk9S
:::TUFUT1M6CiAgICAgICAgICAgICAgICBmbXQgPSAnQUFDJwogICAgICAgICAgICBz
:::ZWxmLmNtYl9mb3JtYXRvLnNldChGT1JNQVRPU1tmbXRdWyd0ZXh0byddKQogICAg
:::ICAgICAgICBzZWxmLl9yZWNhcmdhcl9jYWxpZGFkZXMoZm10LCBBSlVTVEVTLmdl
:::dCgnY2FsaWRhZCcpKQogICAgICAgICAgICBjb29raWVzID0gc3RyKEFKVVNURVMu
:::Z2V0KCdjb29raWVzJywgJycpIG9yICcnKS5zdHJpcCgpLmxvd2VyKCkKICAgICAg
:::ICAgICAgaWYgY29va2llcyBpbiBOQVZFR0FET1JFU19DT09LSUVTOgogICAgICAg
:::ICAgICAgICAgc2VsZi5jbWJfY29va2llcy5zZXQoJ1VzYXIgY29va2llcyBkZSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICArIGNvb2tpZXMu
:::Y2FwaXRhbGl6ZSgpKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAg
:::c2VsZi5jbWJfY29va2llcy5zZXQoJ0F1dG9tw6F0aWNvIChyZWNvbWVuZGFkbykn
:::KQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSBoZWxwZXJzIHdpZGdldHMKICAgICAgICBkZWYgX2JvdG9u
:::KHNlbGYsIHBhZHJlLCB0ZXh0bywgY21kLCB3aWR0aD1Ob25lLCBmdWVudGU9RlVF
:::TlRFX0JUTiwKICAgICAgICAgICAgICAgICAgIGFsdG89MSk6CiAgICAgICAgICAg
:::IGIgPSB0ay5CdXR0b24ocGFkcmUsIHRleHQ9dGV4dG8sIGNvbW1hbmQ9Y21kLCBm
:::b250PWZ1ZW50ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J2Zs
:::YXQnLCBiZD0wLCBjdXJzb3I9J2hhbmQyJywgaGVpZ2h0PWFsdG8sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD0nI2ZmZmZmZicsIHRh
:::a2Vmb2N1cz0wKQogICAgICAgICAgICBpZiB3aWR0aDoKICAgICAgICAgICAgICAg
:::IGIuY29uZmlndXJlKHdpZHRoPXdpZHRoKQogICAgICAgICAgICBiLmJpbmQoJzxF
:::bnRlcj4nLCBsYW1iZGEgZSwgdz1iOiB3LmNvbmZpZ3VyZSgKICAgICAgICAgICAg
:::ICAgIGJnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsnYm90b25fYWN0J10pKQog
:::ICAgICAgICAgICBiLmJpbmQoJzxMZWF2ZT4nLCBsYW1iZGEgZSwgdz1iOiB3LmNv
:::bmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPVRFTUFTW3NlbGYuX3RlbWFfYWN0
:::dWFsXVsnYm90b24nXSkpCiAgICAgICAgICAgIHNlbGYuX2J0bnMuYXBwZW5kKGIp
:::CiAgICAgICAgICAgIHJldHVybiBiCgogICAgICAgIGRlZiBfcG9uZXJfcGxhY2Vo
:::b2xkZXIoc2VsZik6CiAgICAgICAgICAgIGlmIG5vdCBzZWxmLmVudF91cmwuZ2V0
:::KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUK
:::ICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5pbnNlcnQoMCwgUExBQ0VIT0xE
:::RVJfVVJMKQoKICAgICAgICBkZWYgX2xpbXBpYXJfdXJsKHNlbGYpOgogICAgICAg
:::ICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBz
:::ZWxmLmVudF91cmwuZm9jdXNfc2V0KCkKCiAgICAgICAgZGVmIF9wZWdhcl91cmwo
:::c2VsZik6CiAgICAgICAgICAgICIiInYyLjEyOiBwZWdhIGVuIGVsIGNhbXBvIGxh
:::IFVSTCBjb3BpYWRhIGFsIHBvcnRhcGFwZWxlcy4KICAgICAgICAgICAgU2kgZWwg
:::cG9ydGFwYXBlbGVzIHRyYWUgdGV4dG8gY29uIHVuIGVubGFjZSBkZW50cm8gKHAu
:::IGVqLgogICAgICAgICAgICAnbWlyYSBlc3RvIGh0dHBzOi8vLi4uJyksIHNlIHF1
:::ZWRhIHNvbG8gY29uIGVsIGVubGFjZS4iIiIKICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgdGV4dG8gPSAoc2VsZi5jbGlwYm9hcmRfZ2V0KCkgb3IgJycp
:::LnN0cmlwKCkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAg
:::ICAgICAgIHRleHRvID0gJycKICAgICAgICAgICAgaWYgbm90IHRleHRvOgogICAg
:::ICAgICAgICAgICAgc2VsZi5fbG9nKCdFbCBwb3J0YXBhcGVsZXMgZXN0w6EgdmFj
:::w61vIG8gbm8gdGllbmUgdGV4dG8uJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIG0g
:::PSByZS5zZWFyY2gocidodHRwcz86Ly9bXlxzIlwnXSsnLCB0ZXh0bywgcmUuSSkK
:::ICAgICAgICAgICAgaWYgbToKICAgICAgICAgICAgICAgIHRleHRvID0gbS5ncm91
:::cCgwKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQog
:::ICAgICAgICAgICBzZWxmLmVudF91cmwuaW5zZXJ0KDAsIHRleHRvKQogICAgICAg
:::ICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZhbHNlCiAgICAgICAgICAgIHNl
:::bGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCiAgICAgICAgICAgIHNlbGYuZW50
:::X3VybC5mb2N1c19zZXQoKQoKICAgICAgICBkZWYgX3Jlc2V0X3VybChzZWxmKToK
:::ICAgICAgICAgICAgIiIiRGVqYSBlbCBjYW1wbyBkZSBVUkwgdmFjw61vIGNvbiBz
:::dSBwbGFjZWhvbGRlciAodHJhcyB1biDDqXhpdG8pLiIiIgogICAgICAgICAgICBz
:::ZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLl9l
:::bl9wbGFjZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGxh
:::Y2Vob2xkZXIoKQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xk
:::ZXIoKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLSB0ZW1hCiAgICAgICAgZGVmIF9hcGxpY2FyX3RlbWEo
:::c2VsZik6CiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0K
:::ICAgICAgICAgICAgdyA9IHNlbGYuX3dnCiAgICAgICAgICAgIHNlbGYuY29uZmln
:::dXJlKGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIGZvciBub21icmUgaW4gKCdt
:::YXJjbycsICdmMCcsICdndScsICdnZicsICdmYycsICdnZScpOgogICAgICAgICAg
:::ICAgICAgd1tub21icmVdLmNvbmZpZ3VyZShiZz10Wydmb25kbyddKQogICAgICAg
:::ICAgICBmb3IgbGYgaW4gKHdbJ2d1J10sIHdbJ2dmJ10sIHdbJ2dlJ10pOgogICAg
:::ICAgICAgICAgICAgbGYuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3Rl
:::eHRvMiddKQogICAgICAgICAgICBmb3Igbm9tYnJlIGluICgnbGJsX3RlbWEnLCAn
:::bGJsX2ZtdCcsICdsYmxfY2FsJywgJ2xibF9jYXInKToKICAgICAgICAgICAgICAg
:::IHdbbm9tYnJlXS5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8n
:::XSkKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5jb25maWd1cmUoYmc9
:::dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSkKICAgICAgICAgICAgc2VsZi5sYmxf
:::ZXN0YWRvLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzInXSkK
:::ICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmNvbmZpZ3VyZSgKICAgICAgICAgICAg
:::ICAgIGJnPXRbJ2NhbXBvJ10sIGZnPXRbJ3RleHRvJ10sIGluc2VydGJhY2tncm91
:::bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGJhY2tncm91
:::bmQ9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGNv
:::bG9yPXRbJ2FjZW50byddLAogICAgICAgICAgICAgICAgZGlzYWJsZWRiYWNrZ3Jv
:::dW5kPXRbJ2NhbXBvJ10sIGRpc2FibGVkZm9yZWdyb3VuZD10Wyd0ZXh0bzInXSkK
:::ICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YS5jb25maWd1cmUoCiAgICAgICAg
:::ICAgICAgICBiZz10WydjYW1wbyddLCBmZz10Wyd0ZXh0byddLCBpbnNlcnRiYWNr
:::Z3JvdW5kPXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICBoaWdobGlnaHRiYWNr
:::Z3JvdW5kPXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAgICAgICBoaWdobGln
:::aHRjb2xvcj10WydhY2VudG8nXSkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJl
:::ci5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz10Wydmb25kbyddLCBmZz10
:::Wyd0ZXh0byddLCBhY3RpdmViYWNrZ3JvdW5kPXRbJ2ZvbmRvJ10sCiAgICAgICAg
:::ICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRbJ3RleHRvJ10sIHNlbGVjdGNvbG9y
:::PXRbJ2NhbXBvJ10pCiAgICAgICAgICAgIGZvciBiIGluIHNlbGYuX2J0bnM6CiAg
:::ICAgICAgICAgICAgICBiLmNvbmZpZ3VyZShiZz10Wydib3RvbiddLCBmZz10Wydi
:::b3Rvbl90eHQnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWJh
:::Y2tncm91bmQ9dFsnYm90b25fYWN0J10sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRbJ2JvdG9uX3R4dCddKQogICAgICAgICAg
:::ICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKGJnPXRbJ2xvZyddLCBmZz10Wydsb2df
:::dHh0J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaW5zZXJ0
:::YmFja2dyb3VuZD10Wydsb2dfdHh0J10pCiAgICAgICAgICAgIHNlbGYudHh0X2xv
:::Zy50YWdfY29uZmlndXJlKCdpbmZvJywgZm9yZWdyb3VuZD10Wydsb2dfdHh0J10p
:::CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCdncmlzJywg
:::Zm9yZWdyb3VuZD10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9n
:::LnRhZ19jb25maWd1cmUoJ3RpdHVsbycsIGZvcmVncm91bmQ9dFsndGV4dG8nXSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZm9udD0oJ0Nv
:::bnNvbGFzJywgMTAsICdib2xkJykpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50
:::YWdfY29uZmlndXJlKCdvaycsIGZvcmVncm91bmQ9dFsnb2snXSkKICAgICAgICAg
:::ICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2F2aXNvJywgZm9yZWdyb3Vu
:::ZD10WydhdmlzbyddKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZp
:::Z3VyZSgnZXJyb3InLCBmb3JlZ3JvdW5kPXRbJ2Vycm9yJ10pCiAgICAgICAgICAg
:::IGVzdCA9IHNlbGYuX2VzdGlsbwogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdn
:::eC5UQ29tYm9ib3gnLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZpZWxkYmFj
:::a2dyb3VuZD10WydjYW1wbyddLCBiYWNrZ3JvdW5kPXRbJ2JvdG9uJ10sCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZm9yZWdyb3VuZD10Wyd0ZXh0byddLCBhcnJv
:::d2NvbG9yPXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgYm9y
:::ZGVyY29sb3I9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBsaWdodGNvbG9yPXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZGFya2NvbG9yPXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgaW5zZXJ0Y29sb3I9dFsndGV4dG8nXSkKICAgICAg
:::ICAgICAgZXN0Lm1hcCgnZ3guVENvbWJvYm94JywKICAgICAgICAgICAgICAgICAg
:::ICBmaWVsZGJhY2tncm91bmQ9WygncmVhZG9ubHknLCB0WydjYW1wbyddKV0sCiAg
:::ICAgICAgICAgICAgICAgICAgZm9yZWdyb3VuZD1bKCdyZWFkb25seScsIHRbJ3Rl
:::eHRvJ10pXSkKICAgICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnZ3guSG9yaXpvbnRh
:::bC5UUHJvZ3Jlc3NiYXInLAogICAgICAgICAgICAgICAgICAgICAgICAgIHRyb3Vn
:::aGNvbG9yPXRbJ3Ryb3VnaCddLCBiYWNrZ3JvdW5kPXRbJ2FjZW50byddLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGJvcmRlcmNvbG9yPXRbJ2ZvbmRvJ10sIGxp
:::Z2h0Y29sb3I9dFsnYWNlbnRvJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ZGFya2NvbG9yPXRbJ2FjZW50byddKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9h
:::ZGQoJypUQ29tYm9ib3gqTGlzdGJveC5iYWNrZ3JvdW5kJywgdFsnY2FtcG8nXSkK
:::ICAgICAgICAgICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3gu
:::Zm9yZWdyb3VuZCcsIHRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYub3B0aW9u
:::X2FkZCgnKlRDb21ib2JveCpMaXN0Ym94LnNlbGVjdEJhY2tncm91bmQnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgdFsnYm90b25fYWN0J10pCiAgICAgICAg
:::ICAgIHNlbGYub3B0aW9uX2FkZCgnKlRDb21ib2JveCpMaXN0Ym94LnNlbGVjdEZv
:::cmVncm91bmQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgdFsnYm90b25f
:::dHh0J10pCiAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigp
:::CgogICAgICAgIGRlZiBfcmVmcmVzY2FyX3BsYWNlaG9sZGVyKHNlbGYpOgogICAg
:::ICAgICAgICB0ID0gVEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdCiAgICAgICAgICAg
:::IGlmIHNlbGYuX2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAgICAgICAgc2VsZi5l
:::bnRfdXJsLmNvbmZpZ3VyZShmZz10WydwbGFjZWhvbGRlciddKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmNvbmZpZ3VyZShm
:::Zz10Wyd0ZXh0byddKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBldmVudG9zCiAgICAgICAgZGVmIF9j
:::b25lY3Rhcl9ldmVudG9zKHNlbGYpOgogICAgICAgICAgICBzZWxmLmNtYl90ZW1h
:::LmJpbmQoJzw8Q29tYm9ib3hTZWxlY3RlZD4+Jywgc2VsZi5fb25fdGVtYSkKICAg
:::ICAgICAgICAgc2VsZi5jbWJfZm9ybWF0by5iaW5kKCc8PENvbWJvYm94U2VsZWN0
:::ZWQ+PicsIHNlbGYuX29uX2Zvcm1hdG8pCiAgICAgICAgICAgIHNlbGYuY21iX2Nh
:::bGlkYWQuYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBsYW1iZGEgZTogc2Vs
:::Zi5fZ3VhcmRhcigpKQogICAgICAgICAgICBzZWxmLmNoa19lbWJlYmVyLmNvbmZp
:::Z3VyZShjb21tYW5kPXNlbGYuX2d1YXJkYXIpCiAgICAgICAgICAgIHNlbGYuZW50
:::X3VybC5iaW5kKCc8Rm9jdXNJbj4nLCBzZWxmLl9vbl9mb2N1c191cmxfaW4pCiAg
:::ICAgICAgICAgIHNlbGYuZW50X3VybC5iaW5kKCc8Rm9jdXNPdXQ+Jywgc2VsZi5f
:::b25fZm9jdXNfdXJsX291dCkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmJpbmQo
:::JzxSZXR1cm4+JywgbGFtYmRhIGU6IHNlbGYuX2FjY2lvbl9kZXNjYXJnYXIoKSkK
:::ICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YS5iaW5kKCc8Rm9jdXNPdXQ+Jywg
:::c2VsZi5fb25fY2FycGV0YV9lc2NyaXRhKQogICAgICAgICAgICBzZWxmLnByb3Rv
:::Y29sKCdXTV9ERUxFVEVfV0lORE9XJywgc2VsZi5fYWxfY2VycmFyKQogICAgICAg
:::ICAgICBzZWxmLmJpbmQoJzxDb250cm9sLXU+JywgbGFtYmRhIGU6IHNlbGYuX2Fj
:::Y2lvbl9hY3R1YWxpemFyKCkpCiAgICAgICAgICAgIHNlbGYuYmluZCgnPENvbnRy
:::b2wtbD4nLCBsYW1iZGEgZTogc2VsZi5fbGltcGlhcl9sb2coKSkKICAgICAgICAg
:::ICAgc2VsZi5iaW5kKCc8Q29udHJvbC1VPicsIGxhbWJkYSBlOiBzZWxmLl9hY2Np
:::b25fYWN0dWFsaXphcigpKQoKICAgICAgICBkZWYgX29uX2ZvY3VzX3VybF9pbihz
:::ZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgaWYgc2VsZi5fZW5fcGxhY2Vob2xk
:::ZXI6CiAgICAgICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQn
:::KQogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBGYWxzZQog
:::ICAgICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKCiAg
:::ICAgICAgZGVmIF9vbl9mb2N1c191cmxfb3V0KHNlbGYsIF9lPU5vbmUpOgogICAg
:::ICAgICAgICBpZiBub3Qgc2VsZi5lbnRfdXJsLmdldCgpOgogICAgICAgICAgICAg
:::ICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAgICAgICAgICAgICAgICBz
:::ZWxmLl9wb25lcl9wbGFjZWhvbGRlcigpCiAgICAgICAgICAgICAgICBzZWxmLl9y
:::ZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQoKICAgICAgICBkZWYgX29uX3RlbWEoc2Vs
:::ZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIHNlbGYuX3RlbWFfYWN0dWFsID0gc2Vs
:::Zi5jbWJfdGVtYS5nZXQoKQogICAgICAgICAgICBBSlVTVEVTWyd0ZW1hJ10gPSBz
:::ZWxmLl90ZW1hX2FjdHVhbAogICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQog
:::ICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWEoKQoKICAgICAgICBkZWYgX29u
:::X2Zvcm1hdG8oc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGZtdCA9IHNlbGYu
:::X2ZtdF9hY3R1YWwoKQogICAgICAgICAgICBzZWxmLl9yZWNhcmdhcl9jYWxpZGFk
:::ZXMoZm10KQogICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAgICAgICAgICAg
:::c2VsZi5sYmxfZXN0aW1hY2lvbi5jb25maWd1cmUoCiAgICAgICAgICAgICAgICB0
:::ZXh0PSdJbnRyb2R1Y2UgdW5hIFVSTCB5IHB1bHNhIEVzdGltYXIuJywKICAgICAg
:::ICAgICAgICAgIGZnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsndGV4dG8nXSkK
:::CiAgICAgICAgZGVmIF9mbXRfYWN0dWFsKHNlbGYpOgogICAgICAgICAgICB0ZXh0
:::byA9IHNlbGYuY21iX2Zvcm1hdG8uZ2V0KCkKICAgICAgICAgICAgZm9yIGNsYXZl
:::LCBmIGluIEZPUk1BVE9TLml0ZW1zKCk6CiAgICAgICAgICAgICAgICBpZiBmWyd0
:::ZXh0byddID09IHRleHRvOgogICAgICAgICAgICAgICAgICAgIHJldHVybiBjbGF2
:::ZQogICAgICAgICAgICByZXR1cm4gJ0FBQycKCiAgICAgICAgZGVmIF9yZWNhcmdh
:::cl9jYWxpZGFkZXMoc2VsZiwgY2xhdmVfZm10LCBjYWxpZGFkX3ByZXZpYT1Ob25l
:::KToKICAgICAgICAgICAgZiA9IEZPUk1BVE9TW2NsYXZlX2ZtdF0KICAgICAgICAg
:::ICAgc2VsZi5jbWJfY2FsaWRhZFsndmFsdWVzJ10gPSBmWydjYWxpZGFkZXMnXQog
:::ICAgICAgICAgICBpZiBjYWxpZGFkX3ByZXZpYSBhbmQgY2FsaWRhZF9wcmV2aWEg
:::aW4gZlsnY2FsaWRhZGVzJ106CiAgICAgICAgICAgICAgICBzZWxmLmNtYl9jYWxp
:::ZGFkLnNldChjYWxpZGFkX3ByZXZpYSkKICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQuc2V0KGZbJ2RlZmVjdG8nXSkKICAg
:::ICAgICAgICAgQUpVU1RFU1snZm9ybWF0byddID0gY2xhdmVfZm10CiAgICAgICAg
:::ICAgIEFKVVNURVNbJ2NhbGlkYWQnXSA9IHNlbGYuY21iX2NhbGlkYWQuZ2V0KCkK
:::CiAgICAgICAgZGVmIF9ndWFyZGFyKHNlbGYpOgogICAgICAgICAgICBBSlVTVEVT
:::Wydmb3JtYXRvJ10gPSBzZWxmLl9mbXRfYWN0dWFsKCkKICAgICAgICAgICAgQUpV
:::U1RFU1snY2FsaWRhZCddID0gc2VsZi5jbWJfY2FsaWRhZC5nZXQoKQogICAgICAg
:::ICAgICBBSlVTVEVTWydlbWJlYmVyJ10gPSBib29sKHNlbGYudmFyX2VtYmViZXIu
:::Z2V0KCkpCiAgICAgICAgICAgIEFKVVNURVNbJ2Rlc3Rpbm8nXSA9IHNlbGYuZW50
:::X2NhcnBldGEuZ2V0KCkuc3RyaXAoKQogICAgICAgICAgICB2YWwgPSBzZWxmLmNt
:::Yl9jb29raWVzLmdldCgpCiAgICAgICAgICAgIEFKVVNURVNbJ2Nvb2tpZXMnXSA9
:::ICgnJyBpZiB2YWwuc3RhcnRzd2l0aCgnQXV0b23DoXRpY28nKSBlbHNlCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICB2YWwucmVwbGFjZSgnVXNhciBj
:::b29raWVzIGRlICcsICcnKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgLnN0cmlwKCkubG93ZXIoKSkKICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVz
:::KCkKCiAgICAgICAgZGVmIF9vbl9jYXJwZXRhX2VzY3JpdGEoc2VsZiwgX2U9Tm9u
:::ZSk6CiAgICAgICAgICAgIHAgPSBQYXRoKG9zLnBhdGguZXhwYW5kdmFycygKICAg
:::ICAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZ2V0KCkuc3RyaXAoKS5zdHJp
:::cCgnIicpKSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgcC5ta2Rp
:::cihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAgICAgICAgICAgICBB
:::SlVTVEVTWydkZXN0aW5vJ10gPSBzdHIocCkKICAgICAgICAgICAgICAgIGd1YXJk
:::YXJfYWp1c3RlcygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yIGFzIGU6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coZidObyBzZSBwdWRvIHVzYXIgZXNhIGNh
:::cnBldGE6IHtlfScsICdlcnJvcicpCgogICAgICAgIGRlZiBfY2FtYmlhcl9jYXJw
:::ZXRhKHNlbGYpOgogICAgICAgICAgICBhY3R1YWwgPSBzZWxmLmVudF9jYXJwZXRh
:::LmdldCgpLnN0cmlwKCkgb3IgQUpVU1RFU1snZGVzdGlubyddCiAgICAgICAgICAg
:::IG51ZXZhID0gZmlsZWRpYWxvZy5hc2tkaXJlY3RvcnkoCiAgICAgICAgICAgICAg
:::ICB0aXRsZT0nRWxpZ2UgbGEgY2FycGV0YSBkb25kZSBndWFyZGFyIGxhcyBkZXNj
:::YXJnYXMnLAogICAgICAgICAgICAgICAgaW5pdGlhbGRpcj1hY3R1YWwgaWYgb3Mu
:::cGF0aC5pc2RpcihhY3R1YWwpIGVsc2Ugc3RyKFBhdGguaG9tZSgpKSkKICAgICAg
:::ICAgICAgaWYgbm90IG51ZXZhOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAg
:::ICAgICAgIHRyeToKICAgICAgICAgICAgICAgIFBhdGgobnVldmEpLm1rZGlyKHBh
:::cmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAgZXhjZXB0IE9T
:::RXJyb3IgYXMgZToKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9y
:::KCdDYXJwZXRhIG5vIHbDoWxpZGEnLCBzdHIoZSkpCiAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YS5kZWxldGUoMCwgJ2Vu
:::ZCcpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuaW5zZXJ0KDAsIG51ZXZh
:::KQogICAgICAgICAgICBBSlVTVEVTWydkZXN0aW5vJ10gPSBudWV2YQogICAgICAg
:::ICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBzZWxmLl9sb2coJ0Nh
:::cnBldGEgZGUgZ3VhcmRhZG86ICcgKyBudWV2YSwgJ2dyaXMnKQoKICAgICAgICBk
:::ZWYgX2FicmlyX2Rlc3Rpbm8oc2VsZik6CiAgICAgICAgICAgIHAgPSBQYXRoKG9z
:::LnBhdGguZXhwYW5kdmFycygKICAgICAgICAgICAgICAgIHNlbGYuZW50X2NhcnBl
:::dGEuZ2V0KCkuc3RyaXAoKS5zdHJpcCgnIicpKSkKICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRy
:::dWUpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAg
:::cGFzcwogICAgICAgICAgICBhYnJpcl9jYXJwZXRhKHApCgogICAgICAgIGRlZiBf
:::YWxfY2VycmFyKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxmLl9vY3VwYWRvIGFu
:::ZCBub3QgbWVzc2FnZWJveC5hc2tva2NhbmNlbCgKICAgICAgICAgICAgICAgICAg
:::ICAnU2FsaXInLCAnSGF5IHVuYSB0YXJlYSBlbiBjdXJzby4gJwogICAgICAgICAg
:::ICAgICAgICAgICfCv1NlZ3VybyBxdWUgcXVpZXJlcyBzYWxpcj8nKToKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLmRlc3Ryb3koKQoKICAg
:::ICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLSByZWdpc3RybyAobG9nKQogICAgICAgIGRlZiBfbG9nKHNlbGYsIG1z
:::ZywgdGFnPSdpbmZvJyk6CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1
:::cmUoc3RhdGU9J25vcm1hbCcpCiAgICAgICAgICAgIG5fbGluZWFzID0gaW50KHNl
:::bGYudHh0X2xvZy5pbmRleCgnZW5kLTFjJykuc3BsaXQoJy4nKVswXSkKICAgICAg
:::ICAgICAgaWYgbl9saW5lYXMgPiA5MDA6CiAgICAgICAgICAgICAgICBzZWxmLnR4
:::dF9sb2cuZGVsZXRlKCcxLjAnLCAnMjAwLjAnKQogICAgICAgICAgICBzZWxmLnR4
:::dF9sb2cuaW5zZXJ0KCdlbmQnLCBzdHIobXNnKSArICdcbicsIHRhZykKICAgICAg
:::ICAgICAgc2VsZi50eHRfbG9nLnNlZSgnZW5kJykKICAgICAgICAgICAgc2VsZi50
:::eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nZGlzYWJsZWQnKQoKICAgICAgICBkZWYg
:::X2xpbXBpYXJfbG9nKHNlbGYpOgogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29u
:::ZmlndXJlKHN0YXRlPSdub3JtYWwnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cu
:::ZGVsZXRlKCcxLjAnLCAnZW5kJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNv
:::bmZpZ3VyZShzdGF0ZT0nZGlzYWJsZWQnKQoKICAgICAgICBkZWYgX2JvbWJlYXJf
:::Y29sYShzZWxmKToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgd2hp
:::bGUgVHJ1ZToKICAgICAgICAgICAgICAgICAgICBldiA9IHNlbGYuY29sYS5nZXRf
:::bm93YWl0KCkKICAgICAgICAgICAgICAgICAgICB0aXBvID0gZXZbMF0KICAgICAg
:::ICAgICAgICAgICAgICBpZiB0aXBvID09ICdsb2cnOgogICAgICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLl9sb2coZXZbMV0sIGV2WzJdKQogICAgICAgICAgICAgICAg
:::ICAgIGVsaWYgdGlwbyA9PSAncHJvZyc6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHBjdCwgdGV4dG8gPSBldlsxXSwgZXZbMl0KICAgICAgICAgICAgICAgICAgICAg
:::ICAgaWYgcGN0IGlzIE5vbmU6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBz
:::ZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5iYXJyYS5jb25maWd1cmUobW9kZT0naW5kZXRlcm1pbmF0ZScpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLnN0YXJ0KDYwKQogICAgICAg
:::ICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgc2VsZi5iYXJyYS5zdG9wKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHNlbGYuYmFycmEuY29uZmlndXJlKG1vZGU9J2RldGVybWluYXRlJykKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKHZhbHVl
:::PW1heCgwLCBtaW4oMTAwLCBwY3QpKSkKICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PXRleHRvKQogICAgICAgICAg
:::ICAgICAgICAgIGVsaWYgdGlwbyA9PSAnZXN0aW1hY2lvbic6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1ldlsxXSwgZmc9VEVNQVNbc2Vs
:::Zi5fdGVtYV9hY3R1YWxdWydhY2VudG8nXSkKICAgICAgICAgICAgICAgICAgICBl
:::bGlmIHRpcG8gPT0gJ3ByZWd1bnRhcic6CiAgICAgICAgICAgICAgICAgICAgICAg
:::ICMgdjIuMTQ6IGVsIGhpbG8gZGUgZGVzY2FyZ2EgcGlkZSB1bmEgZGVjaXNpb24g
:::YWwKICAgICAgICAgICAgICAgICAgICAgICAgIyB1c3VhcmlvIChyZWludGVudGFy
:::IGNvbiBjYWxpZGFkIG1hcyBiYWphKS4gTGEKICAgICAgICAgICAgICAgICAgICAg
:::ICAgIyByZXNwdWVzdGEgdmlhamEgcG9yIGxhIGNvbGEgcXVlIHRyYWUgZWwgZXZl
:::bnRvLgogICAgICAgICAgICAgICAgICAgICAgICBfLCB0aXR1bG8sIHRleHRvLCBy
:::ZXNwID0gZXYKICAgICAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm8odGl0dWxv
:::LCB0ZXh0bykKICAgICAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHIgPSBGYWxzZQogICAgICAg
:::ICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICByZXNwLnB1dF9ub3dhaXQoYm9vbChyKSkKICAgICAgICAgICAgICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHBhc3MKICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ2Zpbic6CiAg
:::ICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2Zpbl90YXJlYShldlsxXSwgZXZb
:::Ml0sIGV2WzNdIGlmIGxlbihldikgPiAzIGVsc2UgJycpCiAgICAgICAgICAgIGV4
:::Y2VwdCBxdWV1ZS5FbXB0eToKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAg
:::ICAgc2VsZi5hZnRlcig4MCwgc2VsZi5fYm9tYmVhcl9jb2xhKQoKICAgICAgICAj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSB0YXJlYXMKICAgICAgICBkZWYgX2hhYmlsaXRhcl9hY2Npb25lcyhzZWxmLCBv
:::bik6CiAgICAgICAgICAgIGVzdGFkbyA9ICdub3JtYWwnIGlmIG9uIGVsc2UgJ2Rp
:::c2FibGVkJwogICAgICAgICAgICBmb3IgYiBpbiAoc2VsZi5idG5fZGVzY2FyZ2Fy
:::LCBzZWxmLmJ0bl9jb21wcm9iYXIsCiAgICAgICAgICAgICAgICAgICAgICBzZWxm
:::LmJ0bl9lc3RpbWFyLCBzZWxmLmJ0bl9jYW1iaWFyLCBzZWxmLmJ0bl9hYnJpciwK
:::ICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyLCBzZWxmLmJ0bl94
:::KToKICAgICAgICAgICAgICAgIGIuY29uZmlndXJlKHN0YXRlPWVzdGFkbywgY3Vy
:::c29yPSdoYW5kMicgaWYgb24gZWxzZSAnYXJyb3cnKQoKICAgICAgICBkZWYgX2lu
:::aWNpYXIoc2VsZiwgb2JqZXRpdm8sIGNmZywgdGV4dG8pOgogICAgICAgICAgICBp
:::ZiBzZWxmLl9vY3VwYWRvOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdZYSBo
:::YXkgdW5hIHRhcmVhIGVuIGN1cnNvOyBlc3BlcmEgYSBxdWUgdGVybWluZS4nLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgICAg
:::ICByZXR1cm4gRmFsc2UKICAgICAgICAgICAgc2VsZi5fb2N1cGFkbyA9IFRydWUK
:::ICAgICAgICAgICAgc2VsZi5faGFiaWxpdGFyX2FjY2lvbmVzKEZhbHNlKQogICAg
:::ICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9dGV4dG8pCiAg
:::ICAgICAgICAgIHRocmVhZGluZy5UaHJlYWQodGFyZ2V0PW9iamV0aXZvLCBhcmdz
:::PShjZmcsKSwgZGFlbW9uPVRydWUpLnN0YXJ0KCkKICAgICAgICAgICAgcmV0dXJu
:::IFRydWUKCiAgICAgICAgZGVmIF9maW5fdGFyZWEoc2VsZiwgdGlwbywgb2ssIG1l
:::bnNhamU9JycpOgogICAgICAgICAgICBzZWxmLl9vY3VwYWRvID0gRmFsc2UKICAg
:::ICAgICAgICAgc2VsZi5faGFiaWxpdGFyX2FjY2lvbmVzKFRydWUpCiAgICAgICAg
:::ICAgIHNlbGYuYmFycmEuc3RvcCgpCiAgICAgICAgICAgIHNlbGYuYmFycmEuY29u
:::ZmlndXJlKG1vZGU9J2RldGVybWluYXRlJykKICAgICAgICAgICAgc2VsZi5iYXJy
:::YS5jb25maWd1cmUodmFsdWU9MCkKICAgICAgICAgICAgaWYgdGlwbyA9PSAnZGVz
:::Y2FyZ2EnIGFuZCBvazoKICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5j
:::b25maWd1cmUodGV4dD0nTGlzdG8uJykKICAgICAgICAgICAgICAgICMgTGEgZGVz
:::Y2FyZ2EgZnVlIGJpZW46IHNlIGxpbXBpYSBsYSBVUkwgcGFyYSBsYSBzaWd1aWVu
:::dGUuCiAgICAgICAgICAgICAgICBzZWxmLl9yZXNldF91cmwoKQogICAgICAgICAg
:::ICBlbGlmIG5vdCBvazoKICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5j
:::b25maWd1cmUodGV4dD0nVGVybWluYWRvIGNvbiBlcnJvcmVzLicpCiAgICAgICAg
:::ICAgICAgICBpZiB0aXBvID09ICdkZXNjYXJnYSc6CiAgICAgICAgICAgICAgICAg
:::ICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdFcnJvcicsIG1lbnNhamUgb3IgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIHRh
:::cmVhLiAnCiAgICAgICAgICAgICAgICAgICAgICAgICdSZXZpc2EgZWwgcmVnaXN0
:::cm8gcGFyYSBtw6FzIGRldGFsbGVzLicpCgogICAgICAgIGRlZiBfdXJsX3ZhbGlk
:::YShzZWxmKToKICAgICAgICAgICAgaWYgc2VsZi5fZW5fcGxhY2Vob2xkZXI6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coJ1ByaW1lcm8gcGVnYSBsYSBVUkwgZGVs
:::IHZpZGVvIGRlIFlvdVR1YmUuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJl
:::dHVybiBOb25lCiAgICAgICAgICAgIHUgPSBzZWxmLmVudF91cmwuZ2V0KCkuc3Ry
:::aXAoKS5zdHJpcCgnIicpLnN0cmlwKCInIikKICAgICAgICAgICAgaWYgbm90IHU6
:::CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0xhIFVSTCBlc3TDoSB2YWPDrWEu
:::JywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAg
:::ICAgIGlmIG5vdCByZS5tYXRjaChyJ15odHRwcz86Ly8nLCB1LCByZS5JKToKICAg
:::ICAgICAgICAgICAgIGlmIHJlLm1hdGNoKHInXnd3d1wuJywgdSwgcmUuSSk6CiAg
:::ICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczovLycgKyB1CiAgICAgICAgICAg
:::ICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRXNvIG5v
:::IHBhcmVjZSB1bmEgVVJMIChkZWJlIGVtcGV6YXIgcG9yICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2h0dHA6Ly8gbyBodHRwczovLyknLCAnZXJyb3In
:::KQogICAgICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgICMg
:::T0pPOiBhcXXDrSBOTyBzZSBxdWl0YSBsaXN0PTsgc2kgbGEgVVJMIHRyYWUgdW5h
:::IHBsYXlsaXN0LAogICAgICAgICAgICAjIF9hY2Npb25fZGVzY2FyZ2FyIHByZWd1
:::bnRhcsOhIHF1w6kgaGFjZXIgY29uIGVsbGEuCiAgICAgICAgICAgIHJldHVybiB1
:::CgogICAgICAgIGRlZiBfYWNjaW9uX2VzdGltYXIoc2VsZik6CiAgICAgICAgICAg
:::IHVybCA9IHNlbGYuX3VybF92YWxpZGEoKQogICAgICAgICAgICBpZiBub3QgdXJs
:::OgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2d1YXJk
:::YXIoKQogICAgICAgICAgICBjZmcgPSB7J3VybCc6IHVybH0KICAgICAgICAgICAg
:::c2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2VzdGltYXIsIGNmZywgJ0VzdGltYW5k
:::byB0YW1hw7FvLi4uJykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5j
:::b25maWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdDYWxjdWxhbmRvLi4uJywg
:::Zmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWyd0ZXh0bzInXSkKCiAgICAgICAg
:::ZGVmIF9hY2Npb25fZGVzY2FyZ2FyKHNlbGYpOgogICAgICAgICAgICB1cmwgPSBz
:::ZWxmLl91cmxfdmFsaWRhKCkKICAgICAgICAgICAgaWYgbm90IHVybDoKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAg
:::ICAgICAgICAgcGxheWxpc3QgPSBGYWxzZQogICAgICAgICAgICBpZiBlc191cmxf
:::cGxheWxpc3QodXJsKToKICAgICAgICAgICAgICAgIHIgPSBtZXNzYWdlYm94LmFz
:::a3llc25vY2FuY2VsKAogICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4g4oCU
:::IGxpc3RhIGRlIHJlcHJvZHVjY2nDs24nLAogICAgICAgICAgICAgICAgICAgICdF
:::c3RhIFVSTCBwZXJ0ZW5lY2UgYSB1bmEgbGlzdGEgZGUgcmVwcm9kdWNjacOzbi5c
:::blxuJwogICAgICAgICAgICAgICAgICAgICcgIFPDjSAg4oaSICBkZXNjYXJnYXIg
:::bGEgcGxheWxpc3QgY29tcGxldGFcbicKICAgICAgICAgICAgICAgICAgICAnICAg
:::ICAgICAgKHBhdXNhIGRlIDIgcyBlbnRyZSBjYW5jaW9uZXMpXG4nCiAgICAgICAg
:::ICAgICAgICAgICAgJyAgTk8gIOKGkiAgZGVzY2FyZ2FyIHNvbG8gZXN0YSBjYW5j
:::acOzblxuJwogICAgICAgICAgICAgICAgICAgICcgIENhbmNlbGFyICDihpIgIG5v
:::IGRlc2NhcmdhciBuYWRhJykKICAgICAgICAgICAgICAgIGlmIHIgaXMgTm9uZToK
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0Rlc2NhcmdhIGNhbmNlbGFk
:::YS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgICAgICBpZiByOgogICAgICAgICAgICAgICAgICAgIHBsYXlsaXN0ID0gVHJ1
:::ZQogICAgICAgICAgICAgICAgZWxpZiBlc19zb2xvX2xpc3RhKHVybCk6CiAgICAg
:::ICAgICAgICAgICAgICAgIyBFcyB1bmEgcGxheWxpc3QgcHVyYTogbm8gaGF5ICJ1
:::bmEgY2FuY2nDs24iIGFow60KICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2co
:::J0VzYSBVUkwgZXMgdW5hIGxpc3RhIGNvbXBsZXRhOyBzZSBkZXNjYXJnYXLDoSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdlbnRlcmEuJywgJ2F2aXNv
:::JykKICAgICAgICAgICAgICAgICAgICBwbGF5bGlzdCA9IFRydWUKICAgICAgICAg
:::ICAgY2ZnID0geyd1cmwnOiB1cmwsICdwbGF5bGlzdCc6IHBsYXlsaXN0fQogICAg
:::ICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fZGVzY2FyZ2FyLCBjZmcs
:::ICdEZXNjYXJnYW5kby4uLicpCgogICAgICAgIGRlZiBfYWNjaW9uX2NvbXByb2Jh
:::cihzZWxmKToKICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAg
:::IHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19jb21wcm9iYXIsIHt9LAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdDb21wcm9iYW5kbyBsYSBjYXJwZXRhLi4uJykK
:::CiAgICAgICAgZGVmIF9hY2Npb25fYWN0dWFsaXphcihzZWxmKToKICAgICAgICAg
:::ICAgaWYgbm90IFlUX0RMUDoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygneXQt
:::ZGxwIG5vIGVzdMOhIGluc3RhbGFkbzsgZWplY3V0YSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdC4nLCAnZXJyb3InKQog
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIo
:::c2VsZi5faGlsb19hY3R1YWxpemFyLCB7fSwgJ0FjdHVhbGl6YW5kbyB5dC1kbHAu
:::Li4nKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLSBoaWxvcwogICAgICAgIGRlZiBfaGlsb19lc3RpbWFy
:::KHNlbGYsIGNmZyk6CiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAg
:::ICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxv
:::ZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0
:::YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQo
:::KCdlc3RpbWFjaW9uJywgJ3l0LWRscCBubyBkaXNwb25pYmxlJykpCiAgICAgICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBsb2coJ09idGVuaWVu
:::ZG8gaW5mb3JtYWNpw7NuIGRlbCB2aWRlby4uLicsICdncmlzJykKICAgICAgICAg
:::ICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dhcm5pbmdzJzogVHJ1ZSwg
:::J25vcGxheWxpc3QnOiBUcnVlLAogICAgICAgICAgICAgICAgICAgICAnc29ja2V0
:::X3RpbWVvdXQnOiAzMCwgJ2xvZ2dlcic6IFJFR0lTVFJPfQogICAgICAgICAgICAg
:::ICAgX2FudGlfYm90KG8pCiAgICAgICAgICAgICAgICBpZiBlc191cmxfcGxheWxp
:::c3QoY2ZnWyd1cmwnXSk6CiAgICAgICAgICAgICAgICAgICAgbG9nKCcobGEgVVJM
:::IGNvbnRpZW5lIHVuYSBwbGF5bGlzdDogbGEgZXN0aW1hY2nDs24gZXMgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAnc29sbyBkZWwgdmlkZW8gcGVnYWRvKScsICdn
:::cmlzJykKICAgICAgICAgICAgICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBh
:::cyB5ZGw6CiAgICAgICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2lu
:::Zm8oY2ZnWyd1cmwnXSwgZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgICAgICBk
:::dXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICAgICAgaWYgbm90
:::IGR1cjoKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gb2J0ZW5l
:::ciBsYSBkdXJhY2nDs24gZGVsIHZpZGVvLicsICdlcnJvcicpCiAgICAgICAgICAg
:::ICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ1NpbiBkYXRvcyBwYXJh
:::IGVzdGltYXInKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgICAgIGNsYXZlID0gc2VsZi5fZm10X2FjdHVhbF9zb2xvKEFKVVNURVMuZ2V0
:::KCdmb3JtYXRvJywgJ0FBQycpKQogICAgICAgICAgICAgICAgdGFtID0gZXN0aW1h
:::cl9ieXRlcyhkdXIsIGNsYXZlLCBBSlVTVEVTLmdldCgnY2FsaWRhZCcpLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBib29sKEFKVVNURVMuZ2V0
:::KCdlbWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAgICAgICAgdGl0dWxvID0gc3Ry
:::KGluZm8uZ2V0KCd0aXRsZScpIG9yICcnKVs6NzBdCiAgICAgICAgICAgICAgICBp
:::ZiB0aXR1bG86CiAgICAgICAgICAgICAgICAgICAgbG9nKCfimaogJyArIHRpdHVs
:::bywgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICB0ZXh0byA9IChmJ357dGFtIC8g
:::MTA0ODU3NjouMWZ9IE1CIMK3ICcKICAgICAgICAgICAgICAgICAgICAgICAgIGYn
:::ZHVyYWNpw7NuIHtmbXRfdGllbShkdXIpfSDCtyAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmJ3tjbGF2ZX0ge0FKVVNURVMuZ2V0KCJjYWxpZGFkIiwgIiIpfScu
:::cnN0cmlwKCkpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNpb24n
:::LCB0ZXh0bykpCiAgICAgICAgICAgICAgICBsb2coJ0VzdGltYWNpw7NuOiAnICsg
:::dGV4dG8sICdvaycpCiAgICAgICAgICAgICAgICBsb2coJ0VsIHRhbWHDsW8gcmVh
:::bCBwdWVkZSB2YXJpYXIgYWxnbyBzZWfDum4gbGEgZnVlbnRlLicsCiAgICAgICAg
:::ICAgICAgICAgICAgJ2dyaXMnKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::IGFzIGU6CiAgICAgICAgICAgICAgICBsb2coZidObyBzZSBwdWRvIGVzdGltYXI6
:::IHtzZWxmLl9tc2dfZXJyb3IoZSl9JywgJ2Vycm9yJykKICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICdObyBzZSBwdWRvIGVzdGltYXInKSkK
:::ICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::ZmluJywgJ2VzdGltYWNpb24nLCBUcnVlLCAnJykpCgogICAgICAgIGRlZiBfZm10
:::X2FjdHVhbF9zb2xvKHNlbGYsIGNsYXZlKToKICAgICAgICAgICAgcmV0dXJuIGNs
:::YXZlIGlmIGNsYXZlIGluIEZPUk1BVE9TIGVsc2UgJ0FBQycKCiAgICAgICAgZGVm
:::IF9kZXNjYXJnYXJfdW5hKHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBl
:::bWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xh
:::KToKICAgICAgICAgICAgIiIiRGVzY2FyZ2EgeSBjb252aWVydGUgVU5BIFVSTC4g
:::RGV2dWVsdmUgZWwgUGF0aCBmaW5hbCBvIE5vbmUuIiIiCiAgICAgICAgICAgIGlm
:::IGNsYXZlID09ICdXTUEnOgogICAgICAgICAgICAgICAgcmV0dXJuIGRlc2Nhcmdh
:::cl93bWEodXJsLCBjYWxpZGFkX2FyZywgZGVzdGlubywgZW1iZWJlciwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEpWzFdCiAgICAgICAg
:::ICAgIGlmIGNsYXZlID09ICdBVkknOgogICAgICAgICAgICAgICAgcmV0dXJuIGRl
:::c2Nhcmdhcl9hdmkodXJsLCBkZXN0aW5vLCBjb2xhKVsxXQogICAgICAgICAgICBy
:::ZXR1cm4gZGVzY2FyZ2FyX2F1ZGlvKHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBk
:::ZXN0aW5vLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGNvbGEpWzFdCgogICAgICAgIGRlZiBfZGVzY2FyZ2FyX3BsYXlsaXN0KHNl
:::bGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGRlc3Rpbm8sIGNvbGEpOgogICAgICAgICAg
:::ICAiIiJCYWphIHVuYSBsaXN0YSBlbnRlcmEsIGNvbiAyIHMgZGUgZGVzY2Fuc28g
:::ZW50cmUgY2FuY2lvbmVzCiAgICAgICAgICAgIHBhcmEgbm8gc2F0dXJhciBhIFlv
:::dVR1YmUuIERldnVlbHZlIChkZXNjYXJnYWRhcywgdG90YWwpLiIiIgogICAgICAg
:::ICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEu
:::cHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBsb2coJ0xleWVuZG8gbGEg
:::bGlzdGEgZGUgcmVwcm9kdWNjacOzbi4uLicsICdncmlzJykKICAgICAgICAgICAg
:::byA9IHsncXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3MnOiBUcnVlLAogICAgICAg
:::ICAgICAgICAgICdleHRyYWN0X2ZsYXQnOiAnaW5fcGxheWxpc3QnLCAnc29ja2V0
:::X3RpbWVvdXQnOiAzMCwKICAgICAgICAgICAgICAgICAnbG9nZ2VyJzogUkVHSVNU
:::Uk99CiAgICAgICAgICAgIF9hbnRpX2JvdChvKQogICAgICAgICAgICB3aXRoIFlU
:::X0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgaW5mbyA9
:::IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1GYWxzZSkKICAgICAgICAg
:::ICAgZW50cmFkYXMgPSBsaXN0KGluZm8uZ2V0KCdlbnRyaWVzJykgb3IgW10pCiAg
:::ICAgICAgICAgIGlmIG5vdCBlbnRyYWRhczoKICAgICAgICAgICAgICAgIGxvZygn
:::Tm8gc2UgdmlvIG5pbmd1bmEgY2FuY2nDs24gZW4gbGEgbGlzdGE7IHNlIGludGVu
:::dGEgJwogICAgICAgICAgICAgICAgICAgICdjb21vIHZpZGVvIHN1ZWx0by4nLCAn
:::YXZpc28nKQogICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdh
:::cl91bmEoc2luX3BsYXlsaXN0KHVybClbMF0sIGNsYXZlLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcsIGVt
:::YmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBjb2xhKQogICAgICAgICAgICAgICAgcmV0dXJuICgxIGlm
:::IGFyY2hpdm8gZWxzZSAwKSwgMQogICAgICAgICAgICB0aXR1bG9fcGwgPSBzdHIo
:::aW5mby5nZXQoJ3RpdGxlJykgb3IgJ2xpc3RhJylbOjcwXQogICAgICAgICAgICB0
:::b3RhbCA9IGxlbihlbnRyYWRhcykKICAgICAgICAgICAgbG9nKGYnUGxheWxpc3Qg
:::wqt7dGl0dWxvX3BsfcK7IOKAlCB7dG90YWx9IHbDrWRlbyhzKS4nLCAndGl0dWxv
:::JykKICAgICAgICAgICAgb2thcyA9IDAKICAgICAgICAgICAgZmFsbG9zID0gW10K
:::ICAgICAgICAgICAgZm9yIGksIGUgaW4gZW51bWVyYXRlKGVudHJhZGFzKToKICAg
:::ICAgICAgICAgICAgIHUgPSBzdHIoZS5nZXQoJ3dlYnBhZ2VfdXJsJykgb3IgZS5n
:::ZXQoJ3VybCcpIG9yICcnKQogICAgICAgICAgICAgICAgaWYgdSBhbmQgbm90IHUu
:::c3RhcnRzd2l0aCgnaHR0cCcpOgogICAgICAgICAgICAgICAgICAgIHUgPSAnaHR0
:::cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0nICsgdQogICAgICAgICAgICAg
:::ICAgaWYgbm90IHUgYW5kIGUuZ2V0KCdpZCcpOgogICAgICAgICAgICAgICAgICAg
:::IHUgPSAnaHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0nICsgc3RyKGVb
:::J2lkJ10pCiAgICAgICAgICAgICAgICB0aXQgPSBzdHIoZS5nZXQoJ3RpdGxlJykg
:::b3IgdSBvciAnPycpWzo3MF0KICAgICAgICAgICAgICAgIGlmIGk6CiAgICAgICAg
:::ICAgICAgICAgICAgdGltZS5zbGVlcCgyKSAgICMgZGVzY2Fuc28gZW50cmUgY2Fu
:::Y2lvbmVzCiAgICAgICAgICAgICAgICBsb2coZidbe2kgKyAxfS97dG90YWx9XSDi
:::maoge3RpdH0nLCAndGl0dWxvJykKICAgICAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgICAgICBhcmNoaXZvID0gc2VsZi5fZGVzY2FyZ2FyX3VuYSh1LCBj
:::bGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZW1iZWJlciwgZGVzdGlubywgY29sYSkKICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZTI6CiAgICAgICAgICAg
:::ICAgICAgICAgaWYgX2VzX3Jlc3RyaWNjaW9uX2VkYWQoc3RyKGUyKSk6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgICMgdjIuMTU6IHZpZGVvIHJlc3RyaW5naWRvIHBv
:::ciBlZGFkOiBuaW5ndW5hIHbDrWEKICAgICAgICAgICAgICAgICAgICAgICAgIyBz
:::aXJ2ZSBzaW4gc2VzacOzbiBhYmllcnRhLiBTZSBzYWx0YSBjb24gYXZpc28KICAg
:::ICAgICAgICAgICAgICAgICAgICAgIyBjbGFybyB5IGxhIGxpc3RhIHNpZ3VlIGNv
:::biBsYXMgZGVtw6FzIGNhbmNpb25lcy4KICAgICAgICAgICAgICAgICAgICAgICAg
:::bG9nKGYn4pyWIFt7aSArIDF9L3t0b3RhbH1dIHt0aXR9OiB0aWVuZSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnUkVTVFJJQ0NJw5NOIERFIEVEQUQ7IFlv
:::dVR1YmUgbm8gZGVqYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYmFq
:::YXJsYSBzaW4gc2VzacOzbiBhYmllcnRhLiBCdXNjYSBvdHJhICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICd2ZXJzacOzbiBzaW4gbGEgcmVzdHJpY2Npw7Nu
:::LicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgICAgIGZhbGxvcy5hcHBl
:::bmQodGl0ICsgJyAocmVzdHJpY2Npw7NuIGRlIGVkYWQpJykKICAgICAgICAgICAg
:::ICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgICAgICBpZiBfZXNf
:::YmxvcXVlb19ib3Qoc3RyKGUyKSk6CiAgICAgICAgICAgICAgICAgICAgICAgICMg
:::YmxvcXVlbyBhbnRpLWJvdDogYWJvcnRhciBwYXJhIHF1ZSBlbCByZWludGVudG8K
:::ICAgICAgICAgICAgICAgICAgICAgICAgIyBhdXRvbcOhdGljbyBkZSBfaGlsb19k
:::ZXNjYXJnYXIgc2UgZW5jYXJndWUKICAgICAgICAgICAgICAgICAgICAgICAgcmFp
:::c2UKICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0gTm9uZQogICAgICAgICAg
:::ICAgICAgICAgIGxvZyhmJ+KcliBbe2kgKyAxfS97dG90YWx9XSBGYWxsw7M6IHtz
:::ZWxmLl9tc2dfZXJyb3IoZTIpfScsCiAgICAgICAgICAgICAgICAgICAgICAgICdl
:::cnJvcicpCiAgICAgICAgICAgICAgICBpZiBhcmNoaXZvIGFuZCBQYXRoKGFyY2hp
:::dm8pLmV4aXN0cygpOgogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgICAgICAgICAgdGFtID0gZm10X3RhbShQYXRoKGFyY2hpdm8pLnN0YXQo
:::KS5zdF9zaXplKQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgog
:::ICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSAnPycKICAgICAgICAgICAgICAg
:::ICAgICBsb2coZicgICDinJQge1BhdGgoYXJjaGl2bykubmFtZX0gICh7dGFtfSkn
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGYne3RleHRvX2NhbGlkYWQoY2xhdmUs
:::IGNhbGlkYWRfYXJnKX0nLCAnb2snKQogICAgICAgICAgICAgICAgICAgIG9rYXMg
:::Kz0gMQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBm
:::YWxsb3MuYXBwZW5kKHRpdCkKICAgICAgICAgICAgbG9nKGYnUGxheWxpc3QgdGVy
:::bWluYWRhOiB7b2thc30gZGUge3RvdGFsfSBkZXNjYXJnYWRhKHMpLicsCiAgICAg
:::ICAgICAgICAgICAnb2snIGlmIG5vdCBmYWxsb3MgZWxzZSAnYXZpc28nKQogICAg
:::ICAgICAgICBpZiBmYWxsb3M6CiAgICAgICAgICAgICAgICBsb2coJ1NpbiBkZXNj
:::YXJnYXI6ICcKICAgICAgICAgICAgICAgICAgICArICcgwrcgJy5qb2luKGZbOjQw
:::XSBmb3IgZiBpbiBmYWxsb3NbOjhdKQogICAgICAgICAgICAgICAgICAgICsgKCcu
:::Li4nIGlmIGxlbihmYWxsb3MpID4gOCBlbHNlICcnKSwgJ2dyaXMnKQogICAgICAg
:::ICAgICByZXR1cm4gb2thcywgdG90YWwKCiAgICAgICAgZGVmIF9oaWxvX2Rlc2Nh
:::cmdhcihzZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgog
:::ICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB1cmwgPSBjZmdb
:::J3VybCddCiAgICAgICAgICAgIGNsYXZlID0gc2VsZi5fZm10X2FjdHVhbF9zb2xv
:::KEFKVVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FBQycpKQogICAgICAgICAgICBjYWxp
:::ZGFkID0gQUpVU1RFUy5nZXQoJ2NhbGlkYWQnLCAnMTI4aycpCiAgICAgICAgICAg
:::IGVtYmViZXIgPSBib29sKEFKVVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1ZSkpCiAg
:::ICAgICAgICAgIGRlc3Rpbm8gPSBQYXRoKG9zLnBhdGguZXhwYW5kdmFycygKICAg
:::ICAgICAgICAgICAgIHN0cihBSlVTVEVTLmdldCgnZGVzdGlubycsIF9kZXN0aW5v
:::X3Bvcl9kZWZlY3RvKCkpKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxvZygn
:::eXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxh
:::cmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdm
:::aW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uJykpCiAgICAgICAgICAg
:::ICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBkZXN0aW5vLm1rZGlyKHBh
:::cmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAgICAgIGlmIGNs
:::YXZlIGluICgnRkxBQycsICdXQVYnKToKICAgICAgICAgICAgICAgICAgICBjYWxp
:::ZGFkX2FyZyA9ICcwJwogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAg
:::ICAgICAgICBjYWxpZGFkX2FyZyA9IChyZS5zdWIocidbXjAtOV0nLCAnJywgc3Ry
:::KGNhbGlkYWQpKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIG9y
:::ICgnMTI4JyBpZiBjbGF2ZSA9PSAnQUFDJyBlbHNlICczMjAnKSkKICAgICAgICAg
:::ICAgICAgIGlmIGNmZy5nZXQoJ3BsYXlsaXN0Jyk6CiAgICAgICAgICAgICAgICAg
:::ICAgb2thcywgdG90YWwgPSBzZWxmLl9kZXNjYXJnYXJfcGxheWxpc3QoCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJl
:::YmVyLCBkZXN0aW5vLCBjb2xhKQogICAgICAgICAgICAgICAgICAgIGlmIG9rYXMg
:::YW5kIG9rYXMgPT0gdG90YWw6CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZyhm
:::J0NhcnBldGE6IHtkZXN0aW5vfScsICdncmlzJykKICAgICAgICAgICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBUcnVlLCAnJykpCiAg
:::ICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAg
:::Y29sYS5wdXQoKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2ZpbicsICdk
:::ZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgZidT
:::ZSBkZXNjYXJnYXJvbiB7b2thc30gZGUge3RvdGFsfSBkZSBsYSAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAncGxheWxpc3QuIExhIFVSTCBubyBzZSBoYSBi
:::b3JyYWRvIHBvciBzaSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAncXVp
:::ZXJlcyByZWludGVudGFybG8uJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICB1cmxfdW5pY2EgPSBzaW5fcGxheWxpc3QodXJsKVsw
:::XQogICAgICAgICAgICAgICAgIyB2Mi4xNTogZXNjYWxlcmEgYXV0b23DoXRpY2Eg
:::ZGUgcmVpbnRlbnRvczogcHJpbWVybyBsYQogICAgICAgICAgICAgICAgIyB2w61h
:::IGNsw6FzaWNhIGRlIGxhIHYyLjg7IHNpIFlvdVR1YmUgcGlkZSBjb25maXJtYWNp
:::w7NuLAogICAgICAgICAgICAgICAgIyBsYXMgdsOtYXMgbcOzdmlsZXMgZGUgbGEg
:::djIuOS4gTGEgcmVzdHJpY2Npw7NuIGRlIGVkYWQgc2UKICAgICAgICAgICAgICAg
:::ICMgZGV0ZWN0YSBhcGFydGUgKHJlaW50ZW50YXIgbm8gc2lydmUpIGNvbiBzdSBh
:::dmlzby4KICAgICAgICAgICAgICAgIGFyY2hpdm8sIGNsYXNlLCBtc2dfZXJyID0g
:::ZGVzY2FyZ2FfY29uX2VzY2FsZXJhKAogICAgICAgICAgICAgICAgICAgIHNlbGYs
:::IHVybF91bmljYSwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5v
:::LAogICAgICAgICAgICAgICAgICAgIGNvbGEpCiAgICAgICAgICAgICAgICBpZiBh
:::cmNoaXZvIGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygpOgogICAgICAgICAgICAg
:::ICAgICAgIGFyY2hpdm8gPSBQYXRoKGFyY2hpdm8pCiAgICAgICAgICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBmbXRfdGFtKGFy
:::Y2hpdm8uc3RhdCgpLnN0X3NpemUpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0
:::IE9TRXJyb3I6CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9ICc/JwogICAg
:::ICAgICAgICAgICAgICAgIGxvZyhmJ+KclCDCoUxpc3RvISAge2FyY2hpdm8ubmFt
:::ZX0gICh7dGFtfSknCiAgICAgICAgICAgICAgICAgICAgICAgIGYne3RleHRvX2Nh
:::bGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKX0nLCAnb2snKQogICAgICAgICAgICAg
:::ICAgICAgICMgdjIuMTQ6IHNpIHF1ZWRvIGNvbiBjYWxpZGFkIG1hcyBiYWphIHF1
:::ZSBsYSBwZWRpZGEsCiAgICAgICAgICAgICAgICAgICAgIyBwcmVndW50YXIgc2kg
:::c2UgcmVpbnRlbnRhIHBvciBvdHJhcyB2aWFzIChxdWVkYXJhCiAgICAgICAgICAg
:::ICAgICAgICAgIyBjb24gbGEgbWVqb3IgZGUgbGFzIGRvcykgbyBzZSBjb25zZXJ2
:::YSBlc3RhLgogICAgICAgICAgICAgICAgICAgIGFyY2hpdm8gPSByZWludGVudG9f
:::Y2FsaWRhZCgKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZiwgdXJsX3VuaWNh
:::LCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGRlc3Rpbm8sIGFyY2hpdm8sIGNvbGEpCiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKGYnQ2FycGV0YToge2FyY2hpdm8ucGFyZW50fScsICdncmlzJykKICAg
:::ICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIFRy
:::dWUsICcnKSkKICAgICAgICAgICAgICAgIGVsaWYgY2xhc2UgPT0gJ2VkYWQnOgog
:::ICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIE5vIHNlIHB1ZWRlIGRlc2Nhcmdh
:::cjogZWwgdmlkZW8gdGllbmUgJwogICAgICAgICAgICAgICAgICAgICAgICAnUkVT
:::VFJJQ0NJw5NOIERFIEVEQUQuIE5vIGVzIHVuIGZhbGxvIGRlIGxhICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2FwcDogWW91VHViZSBubyBkZWphIGJhamFyIGVz
:::ZSB2aWRlbyBzaW4gdW5hICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3Nlc2nD
:::s24gYWJpZXJ0YS4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGxvZygn
:::UXXDqSBoYWNlcjogYnVzY2Egb3RyYSB2ZXJzacOzbiBkZSBsYSBjYW5jacOzbiAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICdzaW4gcmVzdHJpY2Npw7NuIGRlIGVk
:::YWQgKGx5cmljIHZpZGVvLCByYWRpbyAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdlZGl0LCBvdHJvIGNhbmFsKSB5IGRlc2NhcmdhIGVzYS4nLCAnZ3JpcycpCiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKCdTaSB0aWVuZXMgc2VzacOzbiBhYmllcnRh
:::IGVuIHR1IG5hdmVnYWRvciwgJwogICAgICAgICAgICAgICAgICAgICAgICAnZWxp
:::Z2UgwqtVc2FyIGNvb2tpZXMgZGUgLi4uwrsgZW4gwqtTaSBZb3VUdWJlICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2Jsb3F1ZWE6wrsgeSB2dWVsdmUgYSBpbnRl
:::bnRhcmxvOiBjb24gdHUgc2VzacOzbiAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdhYmllcnRhIFlvdVR1YmUgc3VlbGUgZGVqYXIgZGVzY2FyZ2FybG8uJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdFbCB2aWRlbyB0aWVuZSByZXN0cmljY2nDs24g
:::ZGUgZWRhZDogbm8gc2UgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::cHVlZGUgZGVzY2FyZ2FyLiBCdXNjYSBvdHJvIHZpZGVvIHNpbiBsYSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdyZXN0cmljY2nDs24uJykpCiAgICAg
:::ICAgICAgICAgICBlbGlmIGNsYXNlID09ICdib3QnOgogICAgICAgICAgICAgICAg
:::ICAgIGxvZygn4pyWIFlvdVR1YmUgcGlkacOzIHZlcmlmaWNhY2nDs24gcG9yIHRv
:::ZGFzIGxhcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICd2w61hczogJyArICht
:::c2dfZXJyIG9yICcnKVs6MjUwXSwgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ1NvbHVjacOzbiBmaWFibGU6IGVuIMKrU2kgWW91VHViZSBibG9xdWVh
:::OsK7ICcKICAgICAgICAgICAgICAgICAgICAgICAgJ2VsaWdlIFVzYXIgY29va2ll
:::cyBkZSBGaXJlZm94IChvIHR1IG5hdmVnYWRvcikgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAneSByZWludGVudGE6IGNvbiB0dSBzZXNpw7NuIGFiaWVydGEgWW91
:::VHViZSBubyAnCiAgICAgICAgICAgICAgICAgICAgICAgICd2dWVsdmUgYSBwZWRp
:::ciB2ZXJpZmljYWNpw7NuLicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICBs
:::b2coJ1RhbWJpw6luIHN1ZWxlbiBmdW5jaW9uYXI6IGVzcGVyYXIgdW5vcyAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICdtaW51dG9zLCBwdWxzYXIgQ3RybCtVIChh
:::Y3R1YWxpemFyIHl0LWRscCkgbyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdw
:::cm9iYXIgY29uIG90cmEgcmVkIChlbCB3aWZpIGRlIGNhc2EpLicsICdncmlzJykK
:::ICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScs
:::IEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnTm8gc2UgcHVk
:::byBjb21wbGV0YXIgbGEgZGVzY2FyZ2EgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnKHZlcmlmaWNhY2nDs24gZGUgWW91VHViZSkuIFJldmlzYSBlbCAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdyZWdpc3Ryby4nKSkKICAg
:::ICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgbG9nKCfinJYg
:::Tm8gc2UgcHVkbyBkZXNjYXJnYXI6ICcgKyAobXNnX2VyciBvciAnJykKICAgICAg
:::ICAgICAgICAgICAgICAgICAgWzoyNTBdLCAnZXJyb3InKQogICAgICAgICAgICAg
:::ICAgICAgIGxvZygnU2UgcHJvYsOzIGF1dG9tw6F0aWNhbWVudGUgcG9yIHRvZGFz
:::IGxhcyB2w61hcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdpbnRlcm5hcy4g
:::Q29uc2Vqb3M6IHJldmlzYSBsYSBVUkwgeSB0dSAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICdjb25leGnDs247IHNpIFlvdVR1YmUgY2FtYmnDsyBhbGdvLCBwdWxz
:::YSBDdHJsK1UgJwogICAgICAgICAgICAgICAgICAgICAgICAnKGFjdHVhbGl6YXIg
:::eXQtZGxwKSB5IHJlaW50ZW50YS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRl
:::c2NhcmdhLiBSZXZpc2EgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::ZWwgcmVnaXN0cm8gcGFyYSBtw6FzIGRldGFsbGVzLicpKQogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBub21icmVfZXhj
:::ID0gdHlwZShlKS5fX25hbWVfXwogICAgICAgICAgICAgICAgaWYgbm9tYnJlX2V4
:::YyA9PSAnRG93bmxvYWRFcnJvcic6CiAgICAgICAgICAgICAgICAgICAgbGluZWFz
:::ID0gW2wgZm9yIGwgaW4gc3RyKGUpLnN0cmlwKCkuc3BsaXRsaW5lcygpIGlmIGwu
:::c3RyaXAoKV0KICAgICAgICAgICAgICAgICAgICBtc2cgPSBsaW5lYXNbMF1bOjMw
:::MF0gaWYgbGluZWFzIGVsc2UgJ2Vycm9yIGRlc2Nvbm9jaWRvJwogICAgICAgICAg
:::ICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZSkpOgogICAgICAgICAg
:::ICAgICAgICAgICAgICBpZiBfQU5USV9CT1RbJ2NvbWJvJ10gPT0gMDoKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGxvZygnWW91VHViZSBlc3TDoSBwaWRpZW5k
:::byB2ZXJpZmljYWNpw7NuICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnYW50aS1ib3QgcGFyYSBlc3RhIHJlZC4gUmVpbnRlbnRhbmRvIGNvbiAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3VuYSB2w61hIGludGVybmEg
:::YWx0ZXJuYXRpdmEuLi4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgX0FOVElfQk9UWydjb21ibyddID0gMQogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRp
:::bWUuc2xlZXAoMykgICAjIHJlc3Bpcm8gcGFyYSBlbCA0MjkKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLl9oaWxvX2Rlc2NhcmdhcihjZmcpCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDAKICAgICAgICAgICAgICAg
:::ICAgICAgICAgbG9nKCfinJYgWW91VHViZSBzaWd1ZSBwaWRpZW5kbyB2ZXJpZmlj
:::YWNpw7NuOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICArIG1zZywgJ2Vy
:::cm9yJykKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdTb2x1Y2nDs24gZmlh
:::YmxlOiBlbiDCq1NpIFlvdVR1YmUgYmxvcXVlYTrCuyAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnZWxpZ2UgVXNhciBjb29raWVzIGRlIEZpcmVmb3ggKG8g
:::dHUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ25hdmVnYWRvcikgeSBy
:::ZWludGVudGE6IGNvbiB0dSBzZXNpw7NuICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdhYmllcnRhIFlvdVR1YmUgbm8gdnVlbHZlIGEgcGVkaXIgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ3ZlcmlmaWNhY2nDs24uJywgJ2dyaXMn
:::KQogICAgICAgICAgICAgICAgICAgICAgICBsb2coJ1RhbWJpw6luIHN1ZWxlbiBm
:::dW5jaW9uYXI6IGVzcGVyYXIgdW5vcyAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnbWludXRvcywgcHVsc2FyIEN0cmwrVSAoYWN0dWFsaXphciB5dC1kbHAp
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdvIHByb2JhciBjb24gb3Ry
:::YSByZWQgKGVsIHdpZmkgZGUgY2FzYSkuJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdncmlzJykKICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgICAgICAgICBsb2coJ+KcliBObyBzZSBwdWRvIGRlc2Nhcmdhcjog
:::JyArIG1zZywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdD
:::b25zZWpvczogcmV2aXNhIGxhIFVSTCB5IHR1IGNvbmV4acOzbjsgc2kgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ1lvdVR1YmUgY2FtYmnDsyBhbGdvLCBw
:::dWxzYSBDdHJsK1UgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJyhhY3R1
:::YWxpemFyIHl0LWRscCkgeSByZWludGVudGEuJywgJ2dyaXMnKQogICAgICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBsb2coZifinJYgRXJyb3Ig
:::aW5lc3BlcmFkbyAoe25vbWJyZV9leGN9KToge2V9JywgJ2Vycm9yJykKICAgICAg
:::ICAgICAgICAgICAgICB0YiA9IHRyYWNlYmFjay5mb3JtYXRfZXhjKGxpbWl0PTMp
:::CiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAg
:::ICB3aXRoIG9wZW4oTE9HX0VSUk9SRVMsICdhJywgZW5jb2Rpbmc9J3V0Zi04Jykg
:::YXMgZmg6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBmaC53cml0ZSh0YiAr
:::ICdcbicpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::ICAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICAgICAgY29sYS5w
:::dXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnTm8gc2UgcHVkbyBjb21wbGV0YXIgbGEgZGVzY2FyZ2EuIFJldmlz
:::YSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ3JlZ2lzdHJvIHBhcmEg
:::bcOhcyBkZXRhbGxlcy4nKSkKCiAgICAgICAgZGVmIF9oaWxvX2NvbXByb2Jhcihz
:::ZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAg
:::ICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEu
:::cHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBjYXJwZXRhID0gUGF0aChv
:::cy5wYXRoLmV4cGFuZHZhcnMoCiAgICAgICAgICAgICAgICBzdHIoQUpVU1RFUy5n
:::ZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVmZWN0bygpKSkpKQogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICBpZiBub3QgY2FycGV0YS5pc19kaXIo
:::KToKICAgICAgICAgICAgICAgICAgICBsb2coZidMYSBjYXJwZXRhIHRvZGF2w61h
:::IG5vIGV4aXN0ZToge2NhcnBldGF9JywgJ2F2aXNvJykKICAgICAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykp
:::CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBpZiBG
:::RlBST0JFIGlzIE5vbmU6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdmZnByb2Jl
:::IG5vIGVzdMOhIGRpc3BvbmlibGUgKHZpZW5lIGNvbiBGRm1wZWcpLiAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICdFamVjdXRhIERlc2NhcmdhZG9yTXVzaWNhLmJh
:::dCBwYXJhIGluc3RhbGFybG8uJywKICAgICAgICAgICAgICAgICAgICAgICAgJ2Vy
:::cm9yJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21w
:::cm9iYWNpb24nLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICBleHRzID0gKCcubTRhJywgJy5tcDMnLCAnLmZsYWMn
:::LCAnLndhdicsICcud21hJywgJy5hdmknKQogICAgICAgICAgICAgICAgYXJjaGl2
:::b3MgPSBbcCBmb3IgcCBpbiBzb3J0ZWQoY2FycGV0YS5yZ2xvYignKicpKQogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgaWYgcC5pc19maWxlKCkgYW5kIHAuc3Vm
:::Zml4Lmxvd2VyKCkgaW4gZXh0cwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::YW5kICdfdG1wJyBub3QgaW4gcC5wYXJ0c10KICAgICAgICAgICAgICAgIGxvZyhm
:::J0NvbXByb2JhbmRvIHtsZW4oYXJjaGl2b3MpfSBhcmNoaXZvKHMpIGVuICcKICAg
:::ICAgICAgICAgICAgICAgICBmJ3tjYXJwZXRhfSAuLi4nLCAndGl0dWxvJykKICAg
:::ICAgICAgICAgICAgIGlmIG5vdCBhcmNoaXZvczoKICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ05vIGhheSBhcmNoaXZvcyBkZSBhdWRpbyBvIHZpZGVvIHRvZGF2w61h
:::LicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2Zpbics
:::ICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAg
:::cmV0dXJuCiAgICAgICAgICAgICAgICB0b3RhbCA9IDAKICAgICAgICAgICAgICAg
:::IGJhamFzID0gMAogICAgICAgICAgICAgICAgZm9yIHAgaW4gYXJjaGl2b3M6CiAg
:::ICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICBy
:::ID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBb
:::c3RyKEZGUFJPQkUpLCAnLXYnLCAnZXJyb3InLCAnLXNob3dfZW50cmllcycsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2Zvcm1hdD1iaXRfcmF0ZSxkdXJh
:::dGlvbixzaXplJywgJy1vZicsICdqc29uJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzdHIocCldLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgc3Rk
:::b3V0PXN1YnByb2Nlc3MuUElQRSwgc3RkZXJyPXN1YnByb2Nlc3MuUElQRSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0
:::Zi04JywgZXJyb3JzPSdyZXBsYWNlJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRpbWVvdXQ9MzApCiAgICAgICAgICAgICAgICAgICAgICAgIGRhdG9zID0g
:::anNvbi5sb2FkcyhyLnN0ZG91dCBvciAne30nKS5nZXQoJ2Zvcm1hdCcsIHt9KQog
:::ICAgICAgICAgICAgICAgICAgICAgICBrYnBzID0gaW50KGZsb2F0KGRhdG9zLmdl
:::dCgnYml0X3JhdGUnKSBvciAwKSAvIDEwMDApCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIGR1ciA9IGZsb2F0KGRhdG9zLmdldCgnZHVyYXRpb24nKSBvciAwKQogICAg
:::ICAgICAgICAgICAgICAgICAgICB0YW0gPSBpbnQoZmxvYXQoZGF0b3MuZ2V0KCdz
:::aXplJykgb3IgMCkpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKGYnwrcge3AubmFtZVs6NjBd
:::fSDigJQgbm8gc2UgcHVkbyBsZWVyJywgJ2F2aXNvJykKICAgICAgICAgICAgICAg
:::ICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgICAgICB0b3RhbCArPSB0
:::YW0KICAgICAgICAgICAgICAgICAgICB0ZXh0bywgbml2ZWwgPSBjbGFzZV9jYWxp
:::ZGFkKHAuc3VmZml4Lmxvd2VyKCksIGticHMpCiAgICAgICAgICAgICAgICAgICAg
:::aWYgbml2ZWwgPT0gMjoKICAgICAgICAgICAgICAgICAgICAgICAgYmFqYXMgKz0g
:::MQogICAgICAgICAgICAgICAgICAgIHRhZyA9ICgnb2snIGlmIG5pdmVsID09IDAK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgZWxzZSAoJ2F2aXNvJyBpZiBuaXZl
:::bCA9PSAxIGVsc2UgJ2Vycm9yJykpCiAgICAgICAgICAgICAgICAgICAgbG9nKGYn
:::wrcge3AubmFtZVs6NThdfSDigJQge3RleHRvfSDCtyB7Zm10X3RpZW0oZHVyKX0g
:::wrcgJwogICAgICAgICAgICAgICAgICAgICAgICBmJ3tmbXRfdGFtKHRhbSl9Jywg
:::dGFnKQogICAgICAgICAgICAgICAgbG9nKGYnUmVzdWx0YWRvOiB7bGVuKGFyY2hp
:::dm9zKX0gYXJjaGl2byhzKSDCtyAnCiAgICAgICAgICAgICAgICAgICAgZid7Zm10
:::X3RhbSh0b3RhbCl9IGVuIHRvdGFsIMK3IHtiYWphc30gY29uIGNhbGlkYWQgYmFq
:::YScsCiAgICAgICAgICAgICAgICAgICAgJ3RpdHVsbycpCiAgICAgICAgICAgICAg
:::ICBpZiBiYWphczoKICAgICAgICAgICAgICAgICAgICBsb2coJ0NvbnNlam86IGxv
:::cyBhcmNoaXZvcyBtYXJjYWRvcyBlbiByb2pvIHNlIHB1ZWRlbiAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICd2b2x2ZXIgYSBkZXNjYXJnYXIgY29uIG3DoXMgYml0
:::cmF0ZS4nLCAnZ3JpcycpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMg
:::ZToKICAgICAgICAgICAgICAgIGxvZyhmJ0Vycm9yIGFsIGNvbXByb2JhciBsYSBj
:::YXJwZXRhOiB7ZX0nLCAnZXJyb3InKQogICAgICAgICAgICBmaW5hbGx5OgogICAg
:::ICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1
:::ZSwgJycpKQoKICAgICAgICBkZWYgX2hpbG9fYWN0dWFsaXphcihzZWxmLCBjZmcp
:::OgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYg
:::bG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9n
:::JywgbSwgdCkpCgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBsb2co
:::J0FjdHVhbGl6YW5kbyB5dC1kbHAgeSBtdXRhZ2VuLi4uJywgJ2dyaXMnKQogICAg
:::ICAgICAgICAgICAgcCA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICAgICAg
:::ICAgIFtzeXMuZXhlY3V0YWJsZSwgJy1tJywgJ3BpcCcsICdpbnN0YWxsJywgJy0t
:::dXBncmFkZScsCiAgICAgICAgICAgICAgICAgICAgICctLW5vLXdhcm4tc2NyaXB0
:::LWxvY2F0aW9uJywgJ3l0LWRscCcsICdtdXRhZ2VuJ10sCiAgICAgICAgICAgICAg
:::ICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSwgc3RkZXJyPXN1YnByb2Nlc3Mu
:::U1RET1VULAogICAgICAgICAgICAgICAgICAgIHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9
:::J3V0Zi04JywgZXJyb3JzPSdyZXBsYWNlJywgdGltZW91dD02MDApCiAgICAgICAg
:::ICAgICAgICBmb3IgbG4gaW4gKHAuc3Rkb3V0IG9yICcnKS5zdHJpcCgpLnNwbGl0
:::bGluZXMoKVstNjpdOgogICAgICAgICAgICAgICAgICAgIGxvZygnICAgJyArIGxu
:::WzoxNjBdLCAnZ3JpcycpCiAgICAgICAgICAgICAgICBpZiBwLnJldHVybmNvZGUg
:::PT0gMDoKICAgICAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBhY3R1YWxpemFk
:::by4gUmVpbmljaWEgbGEgYXBsaWNhY2nDs24gcGFyYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICd1c2FyIGxhIHZlcnNpw7NuIG51ZXZhLicsICdvaycpCiAgICAg
:::ICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIGxvZygnTGEgYWN0
:::dWFsaXphY2nDs24gZmFsbMOzICjCv3NpbiBpbnRlcm5ldD8pLicsICdlcnJvcicp
:::CiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAg
:::ICAgIGxvZyhmJ05vIHNlIHB1ZG8gZWplY3V0YXIgcGlwOiB7ZX0nLCAnZXJyb3In
:::KQogICAgICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICAgICAgY29sYS5wdXQo
:::KCdmaW4nLCAnYWN0dWFsaXphY2lvbicsIFRydWUsICcnKSkKCiAgICAgICAgZGVm
:::IF9tc2dfZXJyb3Ioc2VsZiwgZSk6CiAgICAgICAgICAgIGxpbmVhcyA9IFtsIGZv
:::ciBsIGluIHN0cihlKS5zdHJpcCgpLnNwbGl0bGluZXMoKSBpZiBsLnN0cmlwKCld
:::CiAgICAgICAgICAgIHJldHVybiAobGluZWFzWzBdWzoyNTBdIGlmIGxpbmVhcwog
:::ICAgICAgICAgICAgICAgICAgIGVsc2UgZid7dHlwZShlKS5fX25hbWVfX306IHNp
:::biBkZXRhbGxlcycpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGFycmFucXVlCiAgICAgICAgZGVmIF9h
:::cnJhbnF1ZShzZWxmKToKICAgICAgICAgICAgc2VsZi5fbG9nKGYnTXVzaWtBTEFO
:::IHZ7QVBQX1Z9JywgJ3RpdHVsbycpCiAgICAgICAgICAgIHNlbGYuX2xvZygnQ3Ry
:::bCtVOiBhY3R1YWxpemFyIHl0LWRscCDCtyBDdHJsK0w6IGxpbXBpYXIgcmVnaXN0
:::cm8nLAogICAgICAgICAgICAgICAgICAgICAgJ2dyaXMnKQogICAgICAgICAgICB0
:::aHJlYWRpbmcuVGhyZWFkKHRhcmdldD1zZWxmLl9oaWxvX3ZlcnNpb24sIGRhZW1v
:::bj1UcnVlKS5zdGFydCgpCgogICAgICAgIGRlZiBfaGlsb192ZXJzaW9uKHNlbGYp
:::OgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYg
:::bG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9n
:::JywgbSwgdCkpCgogICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAg
:::ICAgICAgICAgIGxvZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0
:::YSAnCiAgICAgICAgICAgICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdCBw
:::YXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgIGNvbGEu
:::cHV0KCgnZmluJywgJ3ZlcnNpb24nLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAg
:::ICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaW5zdGFs
:::YWRhID0gWVRfRExQLnZlcnNpb24uX192ZXJzaW9uX18KICAgICAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIGluc3RhbGFkYSA9ICc/Jwog
:::ICAgICAgICAgICB1bHRpbWEgPSBOb25lCiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIHdpdGggdXJsb3BlbignaHR0cHM6Ly9weXBpLm9yZy9weXBpL3l0
:::LWRscC9qc29uJywgdGltZW91dD0xMikgYXMgcjoKICAgICAgICAgICAgICAgICAg
:::ICB1bHRpbWEgPSBqc29uLmxvYWRzKHIucmVhZCgpLmRlY29kZSgndXRmLTgnKSlb
:::J2luZm8nXVsndmVyc2lvbiddCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgICAgICB1bHRpbWEgPSBOb25lCiAgICAgICAgICAgIGlmIHVs
:::dGltYSBpcyBOb25lOgogICAgICAgICAgICAgICAgbG9nKGYneXQtZGxwOiB2ZXJz
:::acOzbiB7aW5zdGFsYWRhfSAnCiAgICAgICAgICAgICAgICAgICAgJyhubyBzZSBw
:::dWRvIGNvbXByb2JhciBzaSBoYXkgbm92ZWRhZGVzKS4nLCAnZ3JpcycpCiAgICAg
:::ICAgICAgIGVsaWYgc3RyKHVsdGltYSkgPT0gc3RyKGluc3RhbGFkYSk6CiAgICAg
:::ICAgICAgICAgICBsb2coZid5dC1kbHA6IGVuIGxhIHVsdGltYSB2ZXJzaW9uICh7
:::aW5zdGFsYWRhfSkuJywgJ2luZm8nKQogICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgbG9nKGYneXQtZGxwOiBoYXkgdmVyc2lvbiBudWV2YSAoe3VsdGlt
:::YX0pOyBpbnN0YWxhZGE6ICcKICAgICAgICAgICAgICAgICAgICBmJ3tpbnN0YWxh
:::ZGF9LiBQdWxzYSBDdHJsK1UgcGFyYSBhY3R1YWxpemFyLicsICdhdmlzbycpCiAg
:::ICAgICAgICAgIGlmIEZGTVBFRyBpcyBOb25lOgogICAgICAgICAgICAgICAgbG9n
:::KCdGRm1wZWc6IE5PIEVOQ09OVFJBRE8g4oCUIGVqZWN1dGEgRGVzY2FyZ2Fkb3JN
:::dXNpY2EuYmF0ICcKICAgICAgICAgICAgICAgICAgICAncGFyYSBpbnN0YWxhcmxv
:::LicsICdlcnJvcicpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBs
:::b2coZidGRm1wZWc6IE9LICh7RkZNUEVHfSknLCAnZ3JpcycpCiAgICAgICAgICAg
:::IGxvZygnQ2FycGV0YSBkZSBndWFyZGFkbzogJyArIHN0cihBSlVTVEVTLmdldCgn
:::ZGVzdGlubycpKSwgJ2dyaXMnKQogICAgICAgICAgICBjb2xhLnB1dCgoJ2Zpbics
:::ICd2ZXJzaW9uJywgVHJ1ZSwgJycpKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBtYWlu
:::CmRlZiBtYWluKCk6CiAgICBfcmVjb25maWd1cmFyX3NhbGlkYSgpCiAgICBpZiBu
:::b3QgVEtfT0s6CiAgICAgICAgcHJpbnQoJ0VzdGEgYXBsaWNhY2nDs24gbmVjZXNp
:::dGEgVGtpbnRlciAoaW50ZXJmYXogZ3LDoWZpY2EpLicpCiAgICAgICAgcHJpbnQo
:::J0VsIFB5dGhvbiBhY3R1YWwgbm8gbG8gaW5jbHV5ZS4nKQogICAgICAgIHByaW50
:::KCdWdWVsdmUgYSBlamVjdXRhciBEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBp
:::bnN0YWxhciBlbCAnCiAgICAgICAgICAgICAgJ1B5dGhvbiBhZGVjdWFkby4nKQog
:::ICAgICAgIHJldHVybiAxCiAgICBjb21wcm9iYXJfZW50b3JubygpCiAgICBhcHAg
:::PSBBcHAoKQogICAgYXBwLm1haW5sb29wKCkKICAgIHJldHVybiAwCgoKaWYgX19u
:::YW1lX18gPT0gJ19fbWFpbl9fJzoKICAgIHRyeToKICAgICAgICBzeXMuZXhpdCht
:::YWluKCkpCiAgICBleGNlcHQgU3lzdGVtRXhpdDoKICAgICAgICByYWlzZQogICAg
:::ZXhjZXB0IEJhc2VFeGNlcHRpb246CiAgICAgICAgdHJ5OgogICAgICAgICAgICB3
:::aXRoIG9wZW4oTE9HX0VSUk9SRVMsICdhJywgZW5jb2Rpbmc9J3V0Zi04JykgYXMg
:::Zmg6CiAgICAgICAgICAgICAgICBmaC53cml0ZSh0cmFjZWJhY2suZm9ybWF0X2V4
:::YygpICsgJ1xuJykKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgcmFpc2UK
