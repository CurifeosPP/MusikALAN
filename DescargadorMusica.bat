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
rem  Desde la v2.25 la ventana tiene boton de OPCIONES (arriba a la
rem  derecha): carpeta de descargas, actualizar/reparar el programa con
rem  este mismo .bat y, lo ultimo, DESINSTALAR MusikALAN (borra el
rem  programa, sus datos y este .bat; la musica descargada no se toca).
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
title MusikALAN v2.30
rem  Marca de version: la busca este mismo archivo con findstr para
rem  compararse con la ultima release publicada en GitHub.
rem  NO cambiar el formato de la linea siguiente.
rem VERSION-BUSCABLE: 2.30
cd /d "%~dp0"
set "SELF=%~f0"
rem  v2.25: la GUI guarda la ruta de este instalador en ajustes.json
rem  (via variable de entorno) para poder reinstalar/reparar y para
rem  saber que borrar al desinstalar el programa.
set "MUSIKALAN_INSTALADOR=%SELF%"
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
echo    %C_TIT%MusikALAN v2.30%C_FIN% - preparando el entorno
echo    Instalador portable: no pide permisos de administrador.
echo    Si falta algo (Python, yt-dlp, FFmpeg) se descarga e instala aqui.
echo   %C_GRI%--------------------------------------------------------------------%C_FIN%
echo    Sistema : Windows 10 o superior, %ARCH%
echo    Datos   : %APPDIR%
echo    Musica  : carpeta ajustable en Opciones (por defecto, tu carpeta de Musica)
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
echo   La musica se guarda en tu carpeta de Musica (cambiable en Opciones).
echo   La ventana de descargas se abre a continuacion.
echo   %C_GRI%--------------------------------------------------------------------%C_FIN%
echo.
title MusikALAN v2.30 - YouTube a AAC/MP3/FLAC/WAV/WMA/AVI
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
:::Mjgga2JwcyAoc2VsZWNjacOzbiBlc3RyaWN0YSBkZSBjYWxpZGFkKQogIMK3IE1Q
:::MyAgKC5tcDMpICA5NiAvIDEyOCAvIDE5MiAvIDI1NiAvIDMyMCBrYnBzIChkZXNw
:::bGVnYWJsZSAiQ2FsaWRhZCIpCiAgwrcgRkxBQyAoLmZsYWMpIHNpbiBwZXJkaWRh
:::CiAgwrcgV0FWICAoLndhdikgIHNpbiBwZXJkaWRhIChhcmNoaXZvcyBncmFuZGVz
:::KQogIMK3IFdNQSAgKC53bWEpICA5NiAvIDEyOCBrYnBzIChjb2RpZmljYWRvciB3
:::bWF2MiBkZSBGRm1wZWcsIGNvbiBjYXJhdHVsYQogICAgICAgICAgICAgICAgIHkg
:::VVJMIGluY3J1c3RhZGFzIHZpYSBtdXRhZ2VuOiBXTS9QaWN0dXJlICsgV00vQXV0
:::aG9yVVJMKQogIMK3IEFWSSAgKC5hdmkpICB2aWRlbyByZWNvZGlmaWNhZG8gcGFy
:::YSBlbCByZXByb2R1Y3RvciBzaGVpanUgMS44IgogICAgICAgICAgICAgICAgIDEy
:::OHgxNjAsIGNvbiBsb3MgcGFyYW1ldHJvcyBvZmljaWFsZXMgZGVsIHJlcG9zaXRv
:::cmlvCiAgICAgICAgICAgICAgICAgZ2l0aHViLmNvbS9mZGQ0cy9wb3J0YWJsZV9t
:::cDNfcGxheWVyX3ZpZGVvX2NvbnZlcnRlcl90b29scwogICAgICAgICAgICAgICAg
:::IChzY3JpcHQgdmlkZW8yc2hlbmp1MTguc2gpCgpMYSBpbnN0YWxhY2lvbiBkZSBQ
:::eXRob24sIHl0LWRscCB5IEZGbXBlZyBsYSBoYWNlIGF1dG9tYXRpY2FtZW50ZSBl
:::bAphcmNoaXZvIERlc2NhcmdhZG9yTXVzaWNhLmJhdDsgZXN0ZSBzY3JpcHQgZXMg
:::bGEgdmVudGFuYSBxdWUgc2UgdXNhIGEKZGlhcmlvICh0ZW1hcyBDbGFybyAvIE9z
:::Y3VybyAvIEFsYW5zIFRvdWNoLCBCVVNRVUVEQSBkZSBjYW5jaW9uZXMgcG9yCm5v
:::bWJyZSBzaW4gcGVnYXIgVVJMLCBkZXNjYXJnYXMgbXVsdGlwbGVzIGVuIGNvbGEs
:::IGVzdGltYWNpb24gZGUKdGFtYW5vIHkgY29tcHJvYmFkb3IgZGUgY2FsaWRhZCBk
:::ZSBsYSBjYXJwZXRhKS4gRGVzZGUgbGEgdjIuMTcsIGxhIHNlbGVjY2nDs24gZGUg
:::Y2FsaWRhZCBlcyBlc3RyaWN0YTogc2kgWW91VHViZSBubyBvZnJlY2UgbGEgY2Fs
:::aWRhZCBwZWRpZGEsIHNlIHJlaW50ZW50YSBhdXRvbcOhdGljYW1lbnRlLiBMYSBj
:::YXJwZXRhIGRlIGd1YXJkYWRvIHBvciBkZWZlY3RvIGVzIGxhCmNhcnBldGEgTXVz
:::aWNhIGRlIFdpbmRvd3MsIHkgbG9zIGFyY2hpdm9zIHZhbiBkaXJlY3RvcyBhIGVs
:::bGEsIHNpbgpzdWJjYXJwZXRhcyBwb3IgZm9ybWF0by4gVHJhcyBjYWRhIGRlc2Nh
:::cmdhIHNlIGVzY3JpYmVuIGxhcyBldGlxdWV0YXMKZGVsIGFyY2hpdm8gKGFydGlz
:::dGEgc2luIGVsIHN1ZmlqbyAiIC0gVG9waWMiLCBhbGJ1bSwgdGl0dWxvLCBhbm8s
:::IFVSTCkKZW4gZWwgTUlTTU8gZm9ybWF0byBiaW5hcmlvIHF1ZSB1c2EgRkZtcGVn
:::IGVuIGxvcyBNUDMgcXVlIGxvcwpyZXByb2R1Y3RvcmVzIGJhcmF0b3MgU0kgbGVl
:::biAoSUQzdjIuNCArIHRleHRvcyBVVEYtMTYgY29uIEJPTSwKdmVyaWZpY2FkbyBj
:::b250cmEgdW4gTVAzIHJlYWwgZGVzY2FyZ2FkbyBjb24gU25hcHR1YmUpLCB5IGxh
:::IGNhcmF0dWxhClNJRU1QUkUgc2UgaW5jcnVzdGEgZW4gSlBFRzogbGEgbWluaWF0
:::dXJhIGRlIFlvdVR1YmUgdmllbmUgZW4gV2ViUCB5Cm11Y2hvcyByZXByb2R1Y3Rv
:::cmVzIHNvbG8gbGVlbiBKUEVHIChpZ3VhbCBxdWUgLS1jb252ZXJ0LXRodW1ibmFp
:::bHMKanBnIGRlbCBjb21hbmRvIGFudGlndW8sIHF1ZSBlcyBsbyBxdWUgc2kgZnVu
:::Y2lvbmFiYSkuCgpEZXNkZSBsYSB2Mi43IFRPRE9TIGxvcyBmb3JtYXRvcyBsbGV2
:::YW4gbGFzIGV0aXF1ZXRhcyBlbiBzdSBmb3JtYQplc3RhbmRhciB5IHZlcmlmaWNh
:::ZGE6IElEM3YyLjQgKyBVVEYtMTYgZW4gLm1wMywgYXRvbW9zIE1QNCAowqluYW0s
:::CsKpQVJULCDCqWFsYiwgY292ci4uLikgZW4gLm00YSBjb21vIGlUdW5lcywgSUQz
:::IGRlbnRybyBkZWwgUklGRiBlbgoud2F2LCBWb3JiaXMgKyBQaWN0dXJlIGVuIC5m
:::bGFjLCBBU0YgKFRpdGxlL0F1dGhvci9XTS8qKSBlbiAud21hIHkKUklGRiBJTkZP
:::IChJTkFNL0lBUlQvSVBSRCkgZW4gLmF2aS4gTGEgY2FyYXR1bGEgc2UgZXNjcmli
:::ZSBTSUVNUFJFCmNvbiBtdXRhZ2VuLCBudW5jYSB2aWEgRW1iZWRUaHVtYm5haWwg
:::ZGUgeXQtZGxwOiBzdXMgbWV0b2RvcwppbnRlcm5vcyBjYW1iaWFuIGVudHJlIHZl
:::cnNpb25lcyB5IGZ1ZXJvbiBsYSBmdWVudGUgZGUgcG9ydGFkYXMKUE5HL21hbCBj
:::b252ZXJ0aWRhcyBxdWUgaGFjaWFuIHF1ZSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJh
:::dG9zCmRlc2NhcnRhcmFuIHRhbWJpZW4gYXJ0aXN0YSB5IGFsYnVtLgoKRGVzZGUg
:::bGEgdjIuMTYgbG9zIC5tNGEgbGxldmFuIEFERU1BUyBlbCBNSVNNTyB0YWcgSUQz
:::djIuNCBkZWwgTVAzCihhcnRpc3RhLCBhbGJ1bSwgdGl0dWxvLCBhbm8sIFVSTCB5
:::IGNhcmF0dWxhIEpQRUcpIGRlbnRybyBkZSB1bmEgY2FqYQonZnJlZScgYWwgaW5p
:::Y2lvIGRlbCBhcmNoaXZvLCBjb24gbGFzIHRhYmxhcyBzdGNvL2NvNjQgcmVhanVz
:::dGFkYXM6CmVsIFNoZW5qdSBpZ25vcmEgbG9zIGF0b21vcyBNUDQgKHByb2JhZG8g
:::ZW4gdjIuNy92Mi44KSBwZXJvIGxlZSBlbApJRDMgZGUgbG9zIE1QMywgeSB1bmEg
:::Y2FqYSAnZnJlZScgdmFsaWRhIGRlbGFudGUgZGVsIGZ0eXAgbWFudGllbmUgZWwK
:::YXJjaGl2byAxMDAlIHJlcHJvZHVjaWJsZSAodW4gSUQzIGNydWRvIGFudGVzIGRl
:::IGZ0eXAgZGFiYSAiZXJyb3IiIGVuCmVsIGZpcm13YXJlIHkgbm8gc2UgcmVwcm9k
:::dWNpYSBuYWRhKS4KClVzbzogIHB5dGhvbiBkZXNjYXJnYWRvci5weSAgIChvIGRv
:::YmxlIGNsaWMgZW4gRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0KQpTaSBsYSBVUkwgcGVy
:::dGVuZWNlIGEgdW5hIGxpc3RhIGRlIHJlcHJvZHVjY2lvbiwgZWwgcHJvZ3JhbWEg
:::cHJlZ3VudGEKc2kgYmFqYXIgc29sbyBsYSBjYW5jaW9uIHBlZ2FkYSBvIGxhIHBs
:::YXlsaXN0IGNvbXBsZXRhIChjb24gdW5hIHBhdXNhCmRlIDIgcyBlbnRyZSBjYW5j
:::aW9uZXMgcGFyYSBubyBzYXR1cmFyIGEgWW91VHViZSkuCgpEZXNkZSBsYSB2Mi4y
:::NiBlbCBhcGFydGFkbyBkZSBkZXNjYXJnYSBlc3RyZW5hIEJVU1FVRURBIGludGVn
:::cmFkYToKZWwgZ3J1cG8gwqtCdXNjYXIgY2FuY2lvbmVzIGVuIFlvdVR1YmUgTXVz
:::aWPCuyBidXNjYSBjYW5jaW9uZXMgcG9yCm5vbWJyZSAoc2luIGFicmlyIGVsIG5h
:::dmVnYWRvciksIGxhcyBtdWVzdHJhIGVuIHVuYSB0YWJsYSBjb24gY2FuYWwsCnBl
:::cm1pdGUgZWxlZ2lyIHVuYSBvIHZhcmlhcyAoQ3RybCtjbGljKSB5IGRlc2Nhcmdh
:::cmxhcyBlbiBjb2xhIGNvbiBsYQptaXNtYSBjYWxpZGFkL2Zvcm1hdG8vY2FycGV0
:::YXMgZGUgc2llbXByZS4gRGVzZGUgbGEgdjIuMjggbGEgYnVzcXVlZGEKdmEgUE9S
:::IExBIEFQSSBJTlRFUk5BIGRlIFlvdVR1YmUgTXVzaWMgKElubmVyVHViZTogdW5h
:::IHBldGljaW9uIGRlCn4xIHM7IGFudGVzIHNlIGV4dHJhaWEgbGEgcGFnaW5hIHdl
:::YiBkZSBNdXNpYyBjb24geXQtZGxwIHkgdGFyZGFiYQoxMC0zMCBzKSwgY2FkYSB0
:::YXJlYSBTT0xPIGRlc2FjdGl2YSBTVVMgYm90b25lcyAoYnVzY2FyIHlhIG5vIGRl
:::amEKbXVlcnRvcyBkZXNjYXJnYXIvY29tcHJvYmFyL2NhcnBldGEvb3BjaW9uZXMs
:::IHkgbGEgYnVzcXVlZGEgU0lFTVBSRQphdmlzYSBkZSBzdSBmaW4pLCBhYnJpciBs
:::YSBjYXJwZXRhIGVuIExpbnV4IHBydWViYSB2YXJpb3Mgdmlzb3JlcwooeGRnLW9w
:::ZW4sIGdpbywga2RlLW9wZW4sIFBDTWFuRk0uLi4pIGV4cGFuZGllbmRvIH4geSBh
:::dmlzYSBzaQpuaW5ndW5vIGZ1bmNpb25hLCB5IE1BTlRFTkVSIGVsIGNsaWMgaXpx
:::dWllcmRvIDMgcyBzb2JyZSB1biByZXN1bHRhZG8KZGUgbGEgYnVzcXVlZGEgYWJy
:::ZSBzdSBVUkwgZW4gZWwgbmF2ZWdhZG9yIHByZWRldGVybWluYWRvIChjb24gY3Vl
:::bnRhCmF0cmFzIGVuIGVsIGVzdGFkbzsgc29sdGFyIGFudGVzIGRlIHRpZW1wbyBj
:::YW5jZWxhKS4gRGVzZGUgbGEgdjIuMjcKbGEgYnVzcXVlZGEgc2UgaGFjZSBlbiBZ
:::T1VUVUJFIE1VU0lDIGNvbiBlbCBmaWx0cm8gb2ZpY2lhbCBkZQpjYW5jaW9uZXMg
:::KHNpIE11c2ljIG5vIHJlc3BvbmRlIG8gbm8gdHJhZSBuYWRhLCByZWludGVudGEg
:::ZW4KWW91VHViZSksIGVsIGdydXBvIGRlbCBidXNjYWRvciBzZSBwdWVkZSBDT0xB
:::UFNBUiB5IHZvbHZlciBhIG1vc3RyYXIKY29uIGVsIGJvdG9uIGRlIGxhIGZpbGEg
:::c3VwZXJpb3IgKHNlIHJlY3VlcmRhIGVuIGFqdXN0ZXMuanNvbiksIGVsCnRlbWEg
:::cG9yIGRlZmVjdG8gcGFzYSBhIHNlciDCq0FsYW5zIFRvdWNowrsgeSBzdXMgZ3Jp
:::c2VzIHNlIGFjbGFyYXJvbgpwYXJhIGxlZXJzZSBiaWVuIHNvYnJlIG5lZ3JvLgpI
:::YXkgVFJFUyB0ZW1hcyB2aXN1YWxlczogQ2xhcm8sIE9zY3VybyB5IMKrQWxhbnMg
:::VG91Y2jCuyAoZXN0aWxvIENSVC9QUzEKZGUgVGhlU3dvcmRMYXVuY2hlcjogZm9u
:::ZG8gbmVncm8gcHVybywgcGFuZWxlcyAjMGQwZDBkLCBjaW50YSByb2phCiNjYzMz
:::NDQgeSB0aXBvZ3JhZmlhIG1vbm9lc3BhY2lhZGEpLiBFbCB0ZW1hIHNlIGVsaWdl
:::IGVuIGxhIGZpbGEKc3VwZXJpb3IgeSBzZSBndWFyZGEgZW4gYWp1c3Rlcy5qc29u
:::LiBMYSBtaXNtYSBhcHAgc2lydmUgZW4gV2luZG93cyB5CmVuIExpbnV4LgoiIiIK
:::CmltcG9ydCBqc29uCmltcG9ydCBvcwppbXBvcnQgcXVldWUKaW1wb3J0IHJlCmlt
:::cG9ydCBzaHV0aWwKaW1wb3J0IHN1YnByb2Nlc3MKaW1wb3J0IHN5cwppbXBvcnQg
:::dGVtcGZpbGUKaW1wb3J0IHRocmVhZGluZwppbXBvcnQgdGltZQppbXBvcnQgdHJh
:::Y2ViYWNrCmltcG9ydCB3ZWJicm93c2VyCmZyb20gcGF0aGxpYiBpbXBvcnQgUGF0
:::aApmcm9tIHVybGxpYi5wYXJzZSBpbXBvcnQgcGFyc2VfcXMsIHF1b3RlX3BsdXMs
:::IHVybGVuY29kZSwgdXJscGFyc2UsIHVybHVucGFyc2UKZnJvbSB1cmxsaWIucmVx
:::dWVzdCBpbXBvcnQgUmVxdWVzdCwgdXJsb3BlbgoKQVBQX1YgPSAnMi4zMCcKQVBQ
:::X0RJUiA9IFBhdGgoX19maWxlX18pLnJlc29sdmUoKS5wYXJlbnQKUlVUQV9BSlVT
:::VEVTID0gQVBQX0RJUiAvICdhanVzdGVzLmpzb24nCkxPR19FUlJPUkVTID0gQVBQ
:::X0RJUiAvICdkZXNjYXJnYWRvcl9lcnJvcmVzLmxvZycKCiMgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLSBzYWxpZGEKIyBBbCBlamVjdXRhcnNlIGNvbiBweXRob253LmV4ZSAoc2lu
:::IGNvbnNvbGEpIHN0ZG91dC9zdGRlcnIgc29uIE5vbmU6CiMgY3VhbHF1aWVyIHBy
:::aW50IGZhbGxhcmlhLiBMb3MgcmVkaXJpZ2ltb3MgYSB1biBzaXRpbyBzZWd1cm8u
:::CnRyeToKICAgIGlmIHN5cy5zdGRvdXQgaXMgTm9uZToKICAgICAgICBzeXMuc3Rk
:::b3V0ID0gb3Blbihvcy5kZXZudWxsLCAndycsIGVuY29kaW5nPSd1dGYtOCcpCmV4
:::Y2VwdCBFeGNlcHRpb246CiAgICBwYXNzCnRyeToKICAgIGlmIHN5cy5zdGRlcnIg
:::aXMgTm9uZToKICAgICAgICBzeXMuc3RkZXJyID0gb3BlbihMT0dfRVJST1JFUywg
:::J2EnLCBlbmNvZGluZz0ndXRmLTgnKQpleGNlcHQgRXhjZXB0aW9uOgogICAgcGFz
:::cwoKCmRlZiBfcmVjb25maWd1cmFyX3NhbGlkYSgpOgogICAgIiIiRXZpdGEgY3Jh
:::c2hlcyBwb3IgY2FyYWN0ZXJlcyByYXJvcyBzaSBsYSBzYWxpZGEgc2UgcmVkaXJp
:::Z2UuIiIiCiAgICBmb3IgcyBpbiAoc3lzLnN0ZG91dCwgc3lzLnN0ZGVycik6CiAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICBpZiBzIGFuZCBoYXNhdHRyKHMsICdyZWNv
:::bmZpZ3VyZScpOgogICAgICAgICAgICAgICAgcy5yZWNvbmZpZ3VyZShlcnJvcnM9
:::J3JlcGxhY2UnKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAg
:::IHBhc3MKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGtpbnRlcgp0cnk6CiAgICBpbXBv
:::cnQgdGtpbnRlciBhcyB0awogICAgZnJvbSB0a2ludGVyIGltcG9ydCBmaWxlZGlh
:::bG9nLCBtZXNzYWdlYm94LCB0dGsKICAgIGZyb20gdGtpbnRlci5zY3JvbGxlZHRl
:::eHQgaW1wb3J0IFNjcm9sbGVkVGV4dAogICAgVEtfT0sgPSBUcnVlCmV4Y2VwdCBF
:::eGNlcHRpb246CiAgICBUS19PSyA9IEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::IGFqdXN0ZXMKZGVmIF9jYXJwZXRhX211c2ljYSgpOgogICAgIiIiQ2FycGV0YSAn
:::TXVzaWNhJyByZWFsIGRlbCB1c3VhcmlvIChGT0xERVJJRF9NdXNpYyBkZSBXaW5k
:::b3dzKS4iIiIKICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgIGltcG9ydCBjdHlwZXMKCiAgICAgICAgICAgIGNsYXNzIF9HVUlE
:::KGN0eXBlcy5TdHJ1Y3R1cmUpOgogICAgICAgICAgICAgICAgX2ZpZWxkc18gPSBb
:::KCdEMScsIGN0eXBlcy5jX3Vsb25nKSwgKCdEMicsIGN0eXBlcy5jX3VzaG9ydCks
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAoJ0QzJywgY3R5cGVzLmNfdXNo
:::b3J0KSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICgnRDQnLCBjdHlwZXMu
:::Y191Ynl0ZSAqIDgpXQoKICAgICAgICAgICAgbXVzaWNhID0gX0dVSUQoMHg0QkQ4
:::RDU3MSwgMHg2RDE5LCAweDQ4RDMsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IChjdHlwZXMuY191Ynl0ZSAqIDgpKDB4QkUsIDB4OTcsIDB4MDMsIDB4MzgsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIDB4
:::NUYsIDB4N0YsIDB4QzUsIDB4Q0UpKQogICAgICAgICAgICBwdHIgPSBjdHlwZXMu
:::Y193Y2hhcl9wKCkKICAgICAgICAgICAgaWYgY3R5cGVzLndpbmRsbC5zaGVsbDMy
:::LlNIR2V0S25vd25Gb2xkZXJQYXRoKAogICAgICAgICAgICAgICAgICAgIGN0eXBl
:::cy5ieXJlZihtdXNpY2EpLCAwLCBOb25lLAogICAgICAgICAgICAgICAgICAgIGN0
:::eXBlcy5ieXJlZihwdHIpKSA9PSAwIGFuZCBwdHIudmFsdWU6CiAgICAgICAgICAg
:::ICAgICBydXRhID0gcHRyLnZhbHVlCiAgICAgICAgICAgICAgICBjdHlwZXMud2lu
:::ZGxsLm9sZTMyLkNvVGFza01lbUZyZWUocHRyKQogICAgICAgICAgICAgICAgcmV0
:::dXJuIHJ1dGEKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBw
:::YXNzCiAgICByZXR1cm4gc3RyKFBhdGguaG9tZSgpIC8gJ011c2ljJykKCgpkZWYg
:::X2Rlc3Rpbm9fYXBwZGF0YV92aWVqbygpOgogICAgIiIiQ2FycGV0YSBkZWwgcHJv
:::Z3JhbWEgKGVyYSBlbCBkZXN0aW5vIHBvciBkZWZlY3RvIGVuIGxhIHYyLjIpLiIi
:::IgogICAgYmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykgb3Igc3RyKFBh
:::dGguaG9tZSgpIC8gJ0FwcERhdGEnIC8gJ1JvYW1pbmcnKQogICAgcmV0dXJuIHN0
:::cihQYXRoKGJhc2UpIC8gJ011c2lrQUxBTicpCgoKZGVmIF9kZXN0aW5vX3Bvcl9k
:::ZWZlY3RvKCk6CiAgICAiIiJMb3MgYXJjaGl2b3Mgc2UgZ3VhcmRhbiBlbiBsYSBj
:::YXJwZXRhIE11c2ljYSBkZWwgdXN1YXJpby4iIiIKICAgIHJldHVybiBfY2FycGV0
:::YV9tdXNpY2EoKQoKCkFKVVNURVNfREVGRUNUTyA9IHsKICAgICdkZXN0aW5vJzog
:::X2Rlc3Rpbm9fcG9yX2RlZmVjdG8oKSwKICAgICd0ZW1hJzogJ0FsYW5zIFRvdWNo
:::JywgICAjIHYyLjI3OiBlbCB0ZW1hIGRlIGxhIGNhc2EgcG9yIGRlZmVjdG8KICAg
:::ICdmb3JtYXRvJzogJ0FBQycsCiAgICAnY2FsaWRhZCc6ICcxMjhrJywKICAgICdl
:::bWJlYmVyJzogVHJ1ZSwKICAgICdjb29raWVzJzogJycsICAgICMgdjIuOTogbmF2
:::ZWdhZG9yIHBhcmEgY29va2llczsgZGVzcGxlZ2FibGUgcmV0aXJhZG8KICAgICAg
:::ICAgICAgICAgICAgICAgICMgZW4gdjIuMjksIHBlcm8gc2kgcXVlZMOzIGd1YXJk
:::YWRvIHNlIHNpZ3VlIHVzYW5kbwogICAgJ2J1c2NhZG9yX29jdWx0byc6IEZhbHNl
:::LCAgIyB2Mi4yNzogZ3J1cG8gwqtCdXNjYXIgY2FuY2lvbmVzwrsgY29sYXBzYWRv
:::Cn0KCgpkZWYgY2FyZ2FyX2FqdXN0ZXMoKToKICAgIGEgPSBkaWN0KEFKVVNURVNf
:::REVGRUNUTykKICAgIHRyeToKICAgICAgICBhLnVwZGF0ZShqc29uLmxvYWRzKFJV
:::VEFfQUpVU1RFUy5yZWFkX3RleHQoZW5jb2Rpbmc9J3V0Zi04JykpKQogICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICBhLnBvcCgnbmF2ZWdhZG9y
:::JywgTm9uZSkgICMgdjIuMiBvIGFudGVyaW9yOiBsYSBzZWNjaW9uIGRlIGNvb2tp
:::ZXMgeWEgbm8gZXhpc3RlCiAgICAjIG1pZ3JhY2lvbmVzIGRlbCBkZXN0aW5vIGRl
:::IGd1YXJkYWRvOgogICAgIyAgwrcgdjIuMC8yLjEgdXNhYmEgTXVzaWMvWVREb3du
:::bG9hZGVyCiAgICAjICDCtyB2Mi4yIHVzYWJhIGxhIGNhcnBldGEgZGVsIHByb2dy
:::YW1hIChBcHBEYXRhXFJvYW1pbmdcTXVzaWtBTEFOKQogICAgIyBEZXNkZSBsYSB2
:::Mi4zIGVsIGRlc3Rpbm8gcG9yIGRlZmVjdG8gZXMgbGEgY2FycGV0YSBNdXNpY2Eg
:::ZGVsIHVzdWFyaW8sCiAgICAjIGFzaSBxdWUgc2kgZWwgYWp1c3RlIGFwdW50YSBh
:::IGN1YWxxdWllcmEgZGUgbG9zIGRvcywgc2UgYWN0dWFsaXphLgogICAgZGVzdGlu
:::byA9IHN0cihhLmdldCgnZGVzdGlubycpIG9yICcnKS5yZXBsYWNlKCdcXCcsICcv
:::JykucnN0cmlwKCcvJykubG93ZXIoKQogICAgaWYgJ3l0ZG93bmxvYWRlcicgaW4g
:::ZGVzdGlubzoKICAgICAgICBhWydkZXN0aW5vJ10gPSBBSlVTVEVTX0RFRkVDVE9b
:::J2Rlc3Rpbm8nXQogICAgZWxzZToKICAgICAgICB2aWVqbyA9IF9kZXN0aW5vX2Fw
:::cGRhdGFfdmllam8oKS5yZXBsYWNlKCdcXCcsICcvJykucnN0cmlwKCcvJykubG93
:::ZXIoKQogICAgICAgIGlmIGRlc3Rpbm8gYW5kIChkZXN0aW5vID09IHZpZWpvCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIG9yIGRlc3Rpbm8uc3RhcnRzd2l0aCh2aWVq
:::byArICcvJykpOgogICAgICAgICAgICBhWydkZXN0aW5vJ10gPSBBSlVTVEVTX0RF
:::RkVDVE9bJ2Rlc3Rpbm8nXQogICAgcmV0dXJuIGEKCgpkZWYgZ3VhcmRhcl9hanVz
:::dGVzKCk6CiAgICB0cnk6CiAgICAgICAgUlVUQV9BSlVTVEVTLndyaXRlX3RleHQo
:::CiAgICAgICAgICAgIGpzb24uZHVtcHMoQUpVU1RFUywgZW5zdXJlX2FzY2lpPUZh
:::bHNlLCBpbmRlbnQ9MiksCiAgICAgICAgICAgIGVuY29kaW5nPSd1dGYtOCcpCiAg
:::ICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKCgpBSlVTVEVTID0gY2Fy
:::Z2FyX2FqdXN0ZXMoKQoKIyB2Mi4yNzogZWwgdGVtYSBwb3IgZGVmZWN0byBwYXNh
:::IGEgc2VyIMKrQWxhbnMgVG91Y2jCuy4gU2kgZWwgYWp1c3RlCiMgZ3VhcmRhZG8g
:::c2lndWUgc2llbmRvIGVsIGFudGlndW8gZGVmZWN0byAoT3NjdXJvKSB5IGVsIHVz
:::dWFyaW8gYcO6bgojIG5vIGhhIGVsZWdpZG8gdGVtYSBjb24gZXN0YSB2ZXJzaW9u
:::LCBzZSBwYXNhIFVOQSB1bmljYSB2ZXogYSBBbGFucwojIFRvdWNoOyBsYSBtYXJj
:::YSB0ZW1hX2VsZWdpZG9fdjI3IGhhY2UgcXVlIGRlc3B1ZXMgc2UgcmVzcGV0ZSBl
:::bAojIHRlbWEgcXVlIGVsIHVzdWFyaW8gZWxpamEgKE9zY3VybyBpbmNsdWlkbyku
:::CmlmIChBSlVTVEVTLmdldCgndGVtYScpID09ICdPc2N1cm8nCiAgICAgICAgYW5k
:::IG5vdCBBSlVTVEVTLmdldCgndGVtYV9lbGVnaWRvX3YyNycpKToKICAgIEFKVVNU
:::RVNbJ3RlbWEnXSA9ICdBbGFucyBUb3VjaCcKICAgIEFKVVNURVNbJ3RlbWFfZWxl
:::Z2lkb192MjcnXSA9IFRydWUKICAgIGd1YXJkYXJfYWp1c3RlcygpCgoKIyAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGRlc2luc3RhbGFj
:::acOzbiAodjIuMjUpCmRlZiBfZGlyX2VzY3JpdG9yaW9fbGludXgoKToKICAgICIi
:::IkNhcnBldGEgZGVsIEVzY3JpdG9yaW8gcmVhbCBkZWwgdXN1YXJpbyAocmVzcGV0
:::YSBYREcpLiIiIgogICAgaWYgb3MubmFtZSAhPSAnbnQnOgogICAgICAgIHRyeToK
:::ICAgICAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKFsneGRnLXVzZXItZGlyJywg
:::J0RFU0tUT1AnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0ZG91
:::dD1zdWJwcm9jZXNzLlBJUEUsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMLCB0ZXh0PVRydWUsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICB0aW1lb3V0PTUpCiAgICAgICAgICAgIGQg
:::PSAoci5zdGRvdXQgb3IgJycpLnN0cmlwKCkKICAgICAgICAgICAgaWYgZCBhbmQg
:::UGF0aChkKS5pc19kaXIoKToKICAgICAgICAgICAgICAgIHJldHVybiBQYXRoKGQp
:::CiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwogICAg
:::cmV0dXJuIFBhdGguaG9tZSgpIC8gJ0Rlc2t0b3AnCgoKZGVmIF9kZXNpbnN0YWxh
:::cl9wcm9ncmFtYSgpOgogICAgIiIiQm9ycmEgVE9ET1MgbG9zIGFyY2hpdm9zIGRl
:::bCBQUk9HUkFNQSAobnVuY2EgbGEgbcO6c2ljYSBkZXNjYXJnYWRhKS4KICAgIERl
:::dnVlbHZlIGxhIGxpc3RhIGRlIGNvc2FzIHF1ZSBubyBzZSBwdWRpZXJvbiBib3Jy
:::YXIgeWEgbWlzbW8uCgogICAgRW4gV2luZG93cyBlbCBweXRob24gZW4gZWplY3Vj
:::acOzbiB2aXZlIERFTlRSTyBkZSBsYSBjYXJwZXRhIGRlIGRhdG9zCiAgICAoJUFQ
:::UERBVEElXFxNdXNpa0FMQU5cXHJ1bnRpbWUpLCBhc8OtIHF1ZSBlc2EgY2FycGV0
:::YSBubyBzZSBwdWVkZQogICAgYm9ycmFyIGVudGVyYSBtaWVudHJhcyBsYSBhcHAg
:::Y29ycmU6IHNlIGJvcnJhIGxvIHF1ZSBzZSBwdWVkYSB5IGVsCiAgICByZXN0byBs
:::byBlbGltaW5hIHVuIGNtZCBhcGFydGUgeSBvY3VsdG8gKF9saW1waWV6YV9kaWZl
:::cmlkYV93aW5kb3dzKQogICAgZW4gY3VhbnRvIGxhIHZlbnRhbmEgc2UgY2llcnJh
:::LiIiIgogICAgZmFsbG9zID0gW10KCiAgICBkZWYgX2ZhbGxhKHAsIGUpOgogICAg
:::ICAgIGZhbGxvcy5hcHBlbmQoZid7cH0gKHt0eXBlKGUpLl9fbmFtZV9ffSknKQoK
:::ICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICBiYXNlID0gb3MuZW52aXJv
:::bi5nZXQoJ0FQUERBVEEnKQogICAgICAgIGFwcGRpciA9IFBhdGgoYmFzZSkgLyAn
:::TXVzaWtBTEFOJyBpZiBiYXNlIGVsc2UgQVBQX0RJUgogICAgICAgIGluc3RhbGFk
:::b3IgPSBzdHIoQUpVU1RFUy5nZXQoJ2luc3RhbGFkb3InKSBvciAnJykuc3RyaXAo
:::KQogICAgICAgIGlmIGluc3RhbGFkb3I6CiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIFBhdGgoaW5zdGFsYWRvcikudW5saW5rKCkKICAgICAgICAgICAg
:::ZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgX2ZhbGxhKGlu
:::c3RhbGFkb3IsIGUpCiAgICAgICAgdHJ5OgogICAgICAgICAgICBzaHV0aWwucm10
:::cmVlKGFwcGRpcikKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICBmb3IgcCBpbiBzb3J0ZWQoYXBwZGlyLnJnbG9iKCcqJyksIHJldmVyc2U9VHJ1
:::ZSk6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgaWYg
:::cC5pc19maWxlKCkgb3IgcC5pc19zeW1saW5rKCk6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIHAudW5saW5rKCkKICAgICAgICAgICAgICAgICAgICBlbGlmIHAuaXNf
:::ZGlyKCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHAucm1kaXIoKQogICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBw
:::YXNzCiAgICAgICAgcmV0dXJuIGZhbGxvcwoKICAgICMgLS0tLSBMaW51eDogZWwg
:::aW5zdGFsYWRvciBjcmVhIHRvZG8gY29uIG5vbWJyZXMgZmlqb3MgLS0tLQogICAg
:::aG9tZSA9IFBhdGguaG9tZSgpCiAgICBjZmcgPSBQYXRoKG9zLmVudmlyb24uZ2V0
:::KCdYREdfQ09ORklHX0hPTUUnKSBvciBob21lIC8gJy5jb25maWcnKQogICAgaW5z
:::dCA9IHN0cihBSlVTVEVTLmdldCgnaW5zdGFsYWRvcicpIG9yICcnKS5zdHJpcCgp
:::CiAgICBjYW5kaWRhdG9zID0gWwogICAgICAgIGhvbWUgLyAnTXVzaWtBTEFOLnNo
:::JywKICAgICAgICBob21lIC8gJy5sb2NhbCcgLyAnc2hhcmUnIC8gJ2FwcGxpY2F0
:::aW9ucycgLyAnTXVzaWtBTEFOLmRlc2t0b3AnLAogICAgICAgIGNmZyAvICdmaXNo
:::JyAvICdmdW5jdGlvbnMnIC8gJ211c2lrYWxhbi5maXNoJywKICAgICAgICBob21l
:::IC8gJy5sb2NhbCcgLyAnYmluJyAvICdtdXNpa2FsYW4nLAogICAgXQogICAgZm9y
:::IGQgaW4ge3N0cihfZGlyX2VzY3JpdG9yaW9fbGludXgoKSksIHN0cihob21lIC8g
:::J0Rlc2t0b3AnKSwKICAgICAgICAgICAgICBzdHIoaG9tZSAvICdFc2NyaXRvcmlv
:::Jyl9OgogICAgICAgIGNhbmRpZGF0b3MuYXBwZW5kKFBhdGgoZCkgLyAnTXVzaWtB
:::TEFOLmRlc2t0b3AnKQogICAgaWYgaW5zdDoKICAgICAgICBjYW5kaWRhdG9zLmFw
:::cGVuZChQYXRoKGluc3QpKQogICAgdmlzdG9zID0gc2V0KCkKICAgIGZvciBwIGlu
:::IGNhbmRpZGF0b3M6CiAgICAgICAgc3AgPSBzdHIocCkKICAgICAgICBpZiBzcCBp
:::biB2aXN0b3M6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdmlzdG9zLmFk
:::ZChzcCkKICAgICAgICB0cnk6CiAgICAgICAgICAgIGlmIG5vdCBwLmV4aXN0cygp
:::IGFuZCBub3QgcC5pc19zeW1saW5rKCk6CiAgICAgICAgICAgICAgICBjb250aW51
:::ZQogICAgICAgICAgICBpZiBwLnN1ZmZpeCA9PSAnLnNoJyBvciAoaW5zdCBhbmQg
:::c3AgPT0gaW5zdCk6CiAgICAgICAgICAgICAgICAjIFBvciBzZWd1cmlkYWQ6IHNv
:::bG8gYm9ycmFyIHNpIGVsIGFyY2hpdm8gZXMgcmVhbG1lbnRlCiAgICAgICAgICAg
:::ICAgICAjIGVsIGluc3RhbGFkb3IgZGUgTXVzaWtBTEFOIHkgbm8gb3RyYSBjb3Nh
:::IGNvbiBlc2Ugbm9tYnJlLgogICAgICAgICAgICAgICAgY2FiID0gcC5yZWFkX3Rl
:::eHQoZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdyZXBsYWNlJylbOjQwMF0KICAg
:::ICAgICAgICAgICAgIGlmICdtdXNpa2FsYW4nIG5vdCBpbiBjYWIubG93ZXIoKToK
:::ICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICBwLnVubGlu
:::aygpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICBf
:::ZmFsbGEocCwgZSkKICAgIHNodXRpbC5ybXRyZWUoQVBQX0RJUiwgaWdub3JlX2Vy
:::cm9ycz1UcnVlKQogICAgaWYgQVBQX0RJUi5leGlzdHMoKToKICAgICAgICBmYWxs
:::b3MuYXBwZW5kKHN0cihBUFBfRElSKSArICcgKG5vIHNlIHB1ZG8gYm9ycmFyIGRl
:::bCB0b2RvKScpCiAgICByZXR1cm4gZmFsbG9zCgoKZGVmIF9saW1waWV6YV9kaWZl
:::cmlkYV93aW5kb3dzKCk6CiAgICAiIiJDb21hbmRvIGFwYXJ0ZSB5IE9DVUxUTyBx
:::dWUgYm9ycmEgbGEgY2FycGV0YSBkZSBkYXRvcyB5IGVsIC5iYXQKICAgIGN1YW5k
:::byBsYSBhcHAgeWEgc2UgaGEgY2VycmFkbyAoc3UgcHl0aG9udyBibG9xdWVhIGxv
:::cyBhcmNoaXZvcwogICAgbWllbnRyYXMgY29ycmUpLiBFc3BlcmEgMiBzLCBib3Jy
:::YSB5IHJlaW50ZW50YSB1bmEgdmV6IG3DoXMuIiIiCiAgICBiYXNlID0gb3MuZW52
:::aXJvbi5nZXQoJ0FQUERBVEEnKQogICAgYXBwZGlyID0gUGF0aChiYXNlKSAvICdN
:::dXNpa0FMQU4nIGlmIGJhc2UgZWxzZSBBUFBfRElSCiAgICBpbnN0YWxhZG9yID0g
:::c3RyKEFKVVNURVMuZ2V0KCdpbnN0YWxhZG9yJykgb3IgJycpLnN0cmlwKCkKICAg
:::IG9yZGVuID0gKCd0aW1lb3V0IC90IDIgL25vYnJlYWsgPm51bCAmIHJtZGlyIC9z
:::IC9xICInCiAgICAgICAgICAgICArIHN0cihhcHBkaXIpICsgJyInCiAgICAgICAg
:::ICAgICAnICYgcGluZyAtbiAyIDEyNy4wLjAuMSA+bnVsJwogICAgICAgICAgICAg
:::JyAmIHJtZGlyIC9zIC9xICInICsgc3RyKGFwcGRpcikgKyAnIicpCiAgICBpZiBp
:::bnN0YWxhZG9yOgogICAgICAgIG9yZGVuICs9ICcgJiBkZWwgL2YgL3EgIicgKyBp
:::bnN0YWxhZG9yICsgJyInCiAgICB0cnk6CiAgICAgICAgIyBDUkVBVEVfTk9fV0lO
:::RE9XICgweDA4MDAwMDAwKTogc2luIGNvbnNvbGEgcGFycGFkZWFudGUKICAgICAg
:::ICBzdWJwcm9jZXNzLlBvcGVuKG9yZGVuLCBzaGVsbD1UcnVlLCBjcmVhdGlvbmZs
:::YWdzPTB4MDgwMDAwMDApCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBh
:::c3MKCgpkZWYgX2d1YXJkYXJfaW5zdGFsYWRvcl9kZXNkZV9lbnRvcm5vKCk6CiAg
:::ICAiIiJbdjIuMjVdIEVsIGluc3RhbGFkb3IgKC5zaCBkZSBMaW51eCAvIC5iYXQg
:::ZGUgV2luZG93cykgYXZpc2EgZGUgc3UKICAgIHJ1dGEgY29uIGxhIHZhcmlhYmxl
:::IGRlIGVudG9ybm8gTVVTSUtBTEFOX0lOU1RBTEFET1I6IHNlIGd1YXJkYSBlbgog
:::ICAgbG9zIGFqdXN0ZXMgcGFyYSBxdWUgT3BjaW9uZXMgcHVlZGEgcmVpbnN0YWxh
:::ci9yZXBhcmFyIHkgcGFyYSBxdWUgbGEKICAgIGRlc2luc3RhbGFjacOzbiBzZXBh
:::IGTDs25kZSBlc3TDoSBlbCBpbnN0YWxhZG9yLiIiIgogICAgaW5zX2VudiA9IG9z
:::LmVudmlyb24uZ2V0KCdNVVNJS0FMQU5fSU5TVEFMQURPUicpIG9yICcnCiAgICBp
:::ZiBpbnNfZW52IGFuZCBQYXRoKGluc19lbnYpLmlzX2ZpbGUoKToKICAgICAgICB0
:::cnk6CiAgICAgICAgICAgIGluc19yZXMgPSBzdHIoUGF0aChpbnNfZW52KS5yZXNv
:::bHZlKCkpCiAgICAgICAgICAgIGlmIEFKVVNURVMuZ2V0KCdpbnN0YWxhZG9yJykg
:::IT0gaW5zX3JlczoKICAgICAgICAgICAgICAgIEFKVVNURVNbJ2luc3RhbGFkb3In
:::XSA9IGluc19yZXMKICAgICAgICAgICAgICAgIGd1YXJkYXJfYWp1c3RlcygpCiAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwoKCiMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSB1dGlscwpkZWYgZm10X3RhbShuKToKICAgIGlmIG5vdCBu
:::OgogICAgICAgIHJldHVybiAn4oCUJwogICAgbiA9IGZsb2F0KG4pCiAgICBmb3Ig
:::dSBpbiAoJ0InLCAnS2lCJywgJ01pQicsICdHaUInKToKICAgICAgICBpZiBuIDwg
:::MTAyNCBvciB1ID09ICdHaUInOgogICAgICAgICAgICByZXR1cm4gZid7aW50KG4p
:::fSB7dX0nIGlmIHUgPT0gJ0InIGVsc2UgZid7bjouMWZ9IHt1fScKICAgICAgICBu
:::IC89IDEwMjQKCgpkZWYgZm10X3RpZW0ocyk6CiAgICBpZiBzIGlzIE5vbmU6CiAg
:::ICAgICAgcmV0dXJuICfigJQnCiAgICBzID0gaW50KHMpCiAgICBoLCByID0gZGl2
:::bW9kKHMsIDM2MDApCiAgICBtLCB4ID0gZGl2bW9kKHIsIDYwKQogICAgcmV0dXJu
:::IGYne2h9OnttOjAyZH06e3g6MDJkfScgaWYgaCBlbHNlIGYne206MDJkfTp7eDow
:::MmR9JwoKCmRlZiBsaW1waWFyX25vbWJyZSh0KToKICAgIHQgPSByZS5zdWIocidb
:::PD46Ii9cXHw/Klx4MDAtXHgxZl0nLCAnXycsIHN0cih0KSkuc3RyaXAoJyAuJykK
:::ICAgIHJldHVybiB0WzoxNTBdIG9yICdzaW5fdGl0dWxvJwoKCmRlZiBzaW5fcGxh
:::eWxpc3QodXJsKToKICAgICIiIlF1aXRhIGVsIHBhcsOhbWV0cm8gbGlzdD0gZGUg
:::bGEgVVJMIChtb2RvIHNvbG8gdmlkZW8pLiIiIgogICAgdHJ5OgogICAgICAgIHAg
:::PSB1cmxwYXJzZSh1cmwpCiAgICAgICAgcSA9IHBhcnNlX3FzKHAucXVlcnkpCiAg
:::ICAgICAgaWYgJ2xpc3QnIGluIHE6CiAgICAgICAgICAgIGRlbCBxWydsaXN0J10K
:::ICAgICAgICAgICAgcmV0dXJuIHVybHVucGFyc2UocC5fcmVwbGFjZShxdWVyeT11
:::cmxlbmNvZGUocSwgZG9zZXE9VHJ1ZSkpKSwgVHJ1ZQogICAgZXhjZXB0IEV4Y2Vw
:::dGlvbjoKICAgICAgICBwYXNzCiAgICByZXR1cm4gdXJsLCBGYWxzZQoKCiMgdjIu
:::Mjc6IHBhcmFtZXRybyDCq3NwwrsgZGVsIGZpbHRybyBvZmljaWFsIGRlIENBTkNJ
:::T05FUyBkZSBsYSBidXNxdWVkYQojIGRlIG11c2ljLnlvdXR1YmUuY29tICh2aWEg
:::WW91dHViZU11c2ljU2VhcmNoVVJMSUUgZGUgeXQtZGxwKQpTUF9DQU5DSU9ORVNf
:::WVRNID0gJ0VnV0tBUUlJQVdvS0VBb1FBeEFFRUFrUUJRJTNEJTNEJwoKIyB2Mi4y
:::ODogY2FkYSB0YXJlYSBTT0xPIGRlc2FjdGl2YSBTVVMgYm90b25lcy4gQW50ZXMg
:::Y3VhbHF1aWVyIHRhcmVhCiMgKGluY2x1aWRhIGxhIGJ1c3F1ZWRhKSBkZXNhY3Rp
:::dmFiYSBUT0RPIGVsIHBhbmVsOiBkZXNjYXJnYXIsCiMgY29tcHJvYmFyLCBhYnJp
:::ci9jYW1iaWFyIGNhcnBldGEgeSBvcGNpb25lcyBzZSBxdWVkYWJhbiBtdWVydG9z
:::LCB5CiMgY29uIGVsIGZhbGxvIGRlbCDCq2ZpbsK7IGRlIGxhIGJ1c3F1ZWRhICh2
:::Mi4yNykgc2UgcXVlZGFiYW4gbXVlcnRvcwojIFBBUkEgU0lFTVBSRS4gTG9zIG5v
:::bWJyZXMgc29uIGF0cmlidXRvcyBkZSBsYSBBcHA7IGxvIHF1ZSBubyBlc3RlCiMg
:::ZW4gbGEgbGlzdGEgKGNhcnBldGEsIG9wY2lvbmVzLCBwZWdhci4uLikgTlVOQ0Eg
:::c2UgZGVzYWN0aXZhLgpHUlVQT1NfQUNDSU9OID0gewogICAgJ2J1c3F1ZWRhJzog
:::KCdidG5fYnVzY2FyJywgJ2J0bl9idXNxX3gnKSwKICAgICdkZXNjYXJnYSc6ICgn
:::YnRuX2Rlc2NhcmdhcicsICdidG5fZGVzY19zZWwnKSwKICAgICdlc3RpbWFjaW9u
:::JzogKCdidG5fZXN0aW1hcicsKSwKICAgICdjb21wcm9iYWNpb24nOiAoJ2J0bl9j
:::b21wcm9iYXInLCksCiAgICAnYWN0dWFsaXphY2lvbic6ICgpLAp9CgoKZGVmIF9j
:::b21wbGV0YXJfY2FuYWxlcyhpdGVtcywgaGlsb3M9Nik6CiAgICAiIiJ2Mi4yNzog
:::bGEgYsO6c3F1ZWRhIHBsYW5hIGRlIFlvdVR1YmUgTXVzaWMgdHJhZSBzb2xvIGlk
:::IHkgdMOtdHVsbwogICAgKHNpbiBjYW5hbCkuIEVzdG8gY29tcGxldGEgZWwgQ0FO
:::QUwgZGUgY2FkYSByZXN1bHRhZG8gY29uIGVsCiAgICBlbmRwb2ludCBww7pibGlj
:::byBvZW1iZWQgZGUgWW91VHViZTogdW5hIHBldGljacOzbiBIVFRQIGxpZ2VyYSBx
:::dWUKICAgIE5PIHBhc2EgcG9yIGxhIHZlcmlmaWNhY2nDs24gYW50aS1ib3QgZGVs
:::IHJlcHJvZHVjdG9yIChhIGRpZmVyZW5jaWEKICAgIGRlIGV4dHJhZXIgY2FkYSB2
:::aWRlbyBjb24geXQtZGxwLCBxdWUgc8OtIGxhIGRpc3BhcmEpLiBWYSBlbgogICAg
:::cGFyYWxlbG8geSBlcyBiZXN0LWVmZm9ydDogbG8gcXVlIG5vIHNlIGNvbXBsZXRl
:::IHNlIG11ZXN0cmEgY29uCiAgICDCq+KAlMK7IHkgamFtw6FzIHJvbXBlIGxhIGxp
:::c3RhIHlhIGNvbnNlZ3VpZGEuIiIiCiAgICB0cnk6CiAgICAgICAgZnJvbSBjb25j
:::dXJyZW50LmZ1dHVyZXMgaW1wb3J0IFRocmVhZFBvb2xFeGVjdXRvcgogICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4KCiAgICBkZWYgdHJhYmFqbyhp
:::dCk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICB1ID0gKCdodHRwczovL3d3dy55
:::b3V0dWJlLmNvbS9vZW1iZWQ/dXJsPScKICAgICAgICAgICAgICAgICArICdodHRw
:::czovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyBpdFsnaWQnXQogICAgICAg
:::ICAgICAgICAgICsgJyZmb3JtYXQ9anNvbicpCiAgICAgICAgICAgIHIgPSB1cmxv
:::cGVuKFJlcXVlc3QodSwgaGVhZGVycz17J1VzZXItQWdlbnQnOiAnTW96aWxsYS81
:::LjAnfSksCiAgICAgICAgICAgICAgICAgICAgICAgIHRpbWVvdXQ9MTApCiAgICAg
:::ICAgICAgIGQgPSBqc29uLmxvYWRzKHIucmVhZCgpLmRlY29kZSgndXRmLTgnKSkK
:::ICAgICAgICAgICAgY2FuYWwgPSBzdHIoZC5nZXQoJ2F1dGhvcl9uYW1lJykgb3Ig
:::JycpLnN0cmlwKCkKICAgICAgICAgICAgIyBsb3MgY2FuYWxlcyBkZSBtw7pzaWNh
:::IGRlIFlvdVR1YmUgbGxldmFuIGVsIHN1ZmlqbyDCqyAtIFRvcGljwrsKICAgICAg
:::ICAgICAgY2FuYWwgPSByZS5zdWIocidccystXHMrVG9waWMkJywgJycsIGNhbmFs
:::KS5zdHJpcCgpCiAgICAgICAgICAgIGlmIGNhbmFsOgogICAgICAgICAgICAgICAg
:::aXRbJ2NhbmFsJ10gPSBjYW5hbFs6MzhdCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgcGFzcwoKICAgIHRyeToKICAgICAgICB3aXRoIFRocmVh
:::ZFBvb2xFeGVjdXRvcihtYXhfd29ya2Vycz1tYXgoMSwgaGlsb3MpKSBhcyBwb29s
:::OgogICAgICAgICAgICBsaXN0KHBvb2wubWFwKHRyYWJham8sIGl0ZW1zKSkKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwoKCmRlZiBfaXRlbXNfZGVf
:::YnVzcXVlZGEoaW5mbyk6CiAgICAiIiJDb252aWVydGUgbGFzIGVudHJhZGFzIHBs
:::YW5hcyBkZSB1bmEgYnVzcXVlZGEgKGRlIFlvdVR1YmUgTXVzaWMKICAgIG8gZGUg
:::WW91VHViZSkgZW4gbGEgbGlzdGEgZGUgZGljdHMgcXVlIHBpbnRhIGxhIHRhYmxh
:::IGRlbCBidXNjYWRvci4KICAgIFNlIHF1ZWRhIHNvbG8gY29uIFZJREVPUyBpbmRp
:::dmlkdWFsZXMgKGRlc2NhcnRhIGFsYnVtZXMsIGxpc3RhcyB5CiAgICBhcnRpc3Rh
:::cyBxdWUgY3VlbGFuIGVuIGxhIGJ1c3F1ZWRhIGRlIE11c2ljKSwgcXVpdGEgZHVw
:::bGljYWRvcyB5CiAgICBub3JtYWxpemEgbGFzIFVSTHMgYSB3d3cueW91dHViZS5j
:::b20vd2F0Y2g/dj0uLi4iIiIKICAgIGl0ZW1zID0gW10KICAgIHZpc3RvcyA9IHNl
:::dCgpCiAgICBmb3IgZSBpbiAoaW5mby5nZXQoJ2VudHJpZXMnKSBvciBbXSk6CiAg
:::ICAgICAgdSA9IHN0cihlLmdldCgndXJsJykgb3IgZS5nZXQoJ3dlYnBhZ2VfdXJs
:::Jykgb3IgJycpCiAgICAgICAgZWlkID0gc3RyKGUuZ2V0KCdpZCcpIG9yICcnKQog
:::ICAgICAgIGlmIHUgYW5kIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAg
:::ICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyAo
:::ZWlkIG9yIHUpCiAgICAgICAgZWxpZiBub3QgdSBhbmQgZWlkOgogICAgICAgICAg
:::ICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIGVpZAog
:::ICAgICAgIGlmIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAgICAg
:::Y29udGludWUKICAgICAgICBpZiAnL3dhdGNoJyBub3QgaW4gdSBhbmQgJ3lvdXR1
:::LmJlLycgbm90IGluIHU6CiAgICAgICAgICAgIGNvbnRpbnVlICAjIGFsYnVtLCBs
:::aXN0YSBkZSByZXByb2R1Y2Npb24gbyBhcnRpc3RhCiAgICAgICAgbSA9IChyZS5z
:::ZWFyY2gocidbPyZddj0oW0EtWmEtejAtOV8tXXs2LH0pJywgdSkKICAgICAgICAg
:::ICAgIG9yIHJlLnNlYXJjaChyJ3lvdXR1XC5iZS8oW0EtWmEtejAtOV8tXXs2LH0p
:::JywgdSkpCiAgICAgICAgdmlkID0gbS5ncm91cCgxKSBpZiBtIGVsc2UgKGVpZCBv
:::ciBOb25lKQogICAgICAgIGlmIG5vdCB2aWQgb3IgdmlkIGluIHZpc3RvczoKICAg
:::ICAgICAgICAgY29udGludWUKICAgICAgICB2aXN0b3MuYWRkKHZpZCkKICAgICAg
:::ICB1ID0gcmUuc3ViKHInXmh0dHBzPzovL211c2ljXC55b3V0dWJlXC5jb20vJywK
:::ICAgICAgICAgICAgICAgICAgICdodHRwczovL3d3dy55b3V0dWJlLmNvbS8nLCB1
:::KQogICAgICAgIGR1ciA9IGUuZ2V0KCdkdXJhdGlvbicpCiAgICAgICAgaXRlbXMu
:::YXBwZW5kKGRpY3QoCiAgICAgICAgICAgIHVybD11LAogICAgICAgICAgICBpZD12
:::aWQsCiAgICAgICAgICAgIHRpdHVsbz1zdHIoZS5nZXQoJ3RpdGxlJykgb3IgJz8n
:::KVs6OTBdLAogICAgICAgICAgICBjYW5hbD1zdHIoZS5nZXQoJ2NoYW5uZWwnKSBv
:::ciBlLmdldCgndXBsb2FkZXInKSBvciAnJylbOjM4XSwKICAgICAgICAgICAgZHVy
:::PShpbnQoZHVyKSBpZiBpc2luc3RhbmNlKGR1ciwgKGludCwgZmxvYXQpKQogICAg
:::ICAgICAgICAgICAgIGFuZCBkdXIgZWxzZSBOb25lKSkpCiAgICByZXR1cm4gaXRl
:::bXMKCgpkZWYgZXNfdXJsX3BsYXlsaXN0KHVybCk6CiAgICAiIiJUcnVlIHNpIGxh
:::IFVSTCBwZXJ0ZW5lY2UgYSB1bmEgbGlzdGEgZGUgcmVwcm9kdWNjacOzbiAobGxl
:::dmEgbGlzdD0pLiIiIgogICAgdHJ5OgogICAgICAgIHJldHVybiAnbGlzdCcgaW4g
:::cGFyc2VfcXModXJscGFyc2UodXJsKS5xdWVyeSkKICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIGVzX3NvbG9fbGlzdGEodXJs
:::KToKICAgICIiIlRydWUgc2kgbGEgVVJMIGVzIHVuYSBwbGF5bGlzdCBwdXJhLCBz
:::aW4gdmlkZW8gaW5kaXZpZHVhbCAoc2luIHY9KS4iIiIKICAgIHRyeToKICAgICAg
:::ICBwID0gdXJscGFyc2UodXJsKQogICAgICAgIGlmICd2JyBpbiBwYXJzZV9xcyhw
:::LnF1ZXJ5KSBvciAneW91dHUuYmUnIGluIChwLm5ldGxvYyBvciAnJyk6CiAgICAg
:::ICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHJldHVybiAocC5wYXRoIG9yICcn
:::KS5yc3RyaXAoJy8nKS5lbmRzd2l0aCgnL3BsYXlsaXN0JykKICAgIGV4Y2VwdCBF
:::eGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIHJ1dGFfZXhwYW5k
:::KHApOgogICAgIiIiQ29udmllcnRlIGxvIGVzY3JpdG8gZW4gZWwgY2FtcG8gZGUg
:::Y2FycGV0YSBlbiB1bmEgcnV0YSBkZQogICAgdmVyZGFkOiBleHBhbmRlIH4geSB+
:::dXN1YXJpbyAob3MucGF0aC5leHBhbmR2YXJzIE5PIGxvcyBleHBhbmRlKQogICAg
:::eSBsYXMgdmFyaWFibGVzIGRlIGVudG9ybm8sIHkgcXVpdGEgY29taWxsYXMgc29i
:::cmFudGVzLiIiIgogICAgcmV0dXJuIFBhdGgob3MucGF0aC5leHBhbmR1c2VyKAog
:::ICAgICAgIG9zLnBhdGguZXhwYW5kdmFycyhzdHIocCkuc3RyaXAoKS5zdHJpcCgn
:::IicpKSkpCgoKZGVmIGFicmlyX2NhcnBldGEocnV0YSk6CiAgICAiIiJBYnJlIGxh
:::IGNhcnBldGEgZW4gZWwgZ2VzdG9yIGRlIGFyY2hpdm9zIGRlbCBzaXN0ZW1hLgog
:::ICAgRGV2dWVsdmUgVHJ1ZSBzaSBzZSBsYW56byBhbGd1biB2aXNvciAodjIuMjgp
:::LiBFbiBMaW51eCB4ZGctb3BlbgogICAgYSB2ZWNlcyBubyBleGlzdGUsIG8gZXhp
:::c3RlIHBlcm8gbm8gc2FiZSBxdWUgaGFjZXIgY29uIGxhIHJ1dGEKICAgIChzaW4g
:::R1Zmcywgc2luIG5hdmVnYWRvciBwb3IgZGVmZWN0by4uLikgeSBzYWxpYSBzaW4g
:::YWJyaXIgTkFEQSB5CiAgICBzaW4gYXZpc2FyOiBhaG9yYSBzZSBwcnVlYmFuIHZh
:::cmlvcyB2aXNvcmVzIHBvciBvcmRlbiB5IGVsIHF1ZQogICAgZmFsbGUgcmFwaWRv
:::IGRlamEgcGFzbyBhbCBzaWd1aWVudGUuIFdpbmRvd3Mgbm8gY2FtYmlhLiIiIgog
:::ICAgcCA9IHN0cihydXRhKQogICAgaWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAg
:::IHRyeToKICAgICAgICAgICAgb3Muc3RhcnRmaWxlKHApICAjIG5vcWE6IHNvbG8g
:::V2luZG93cwogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBF
:::eGNlcHRpb246CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgdmlzb3JlcyA9
:::ICgKICAgICAgICAoWyd4ZGctb3BlbicsIHBdLCBUcnVlKSwgICAgICAjIGdlbmVy
:::aWNvOiBtaXJhciBzaSBmYWxsYSByYXBpZG8KICAgICAgICAoWydnaW8nLCAnb3Bl
:::bicsIHBdLCBUcnVlKSwKICAgICAgICAoWydrZGUtb3BlbjUnLCBwXSwgRmFsc2Up
:::LAogICAgICAgIChbJ2tkZS1vcGVuJywgcF0sIEZhbHNlKSwKICAgICAgICAoWydw
:::Y21hbmZtLXF0JywgcF0sIEZhbHNlKSwKICAgICAgICAoWyd0aHVuYXInLCBwXSwg
:::RmFsc2UpLAogICAgICAgIChbJ25hdXRpbHVzJywgcF0sIEZhbHNlKSwKICAgICAg
:::ICAoWydkb2xwaGluJywgcF0sIEZhbHNlKSwKICAgICkKICAgIGZvciBjbWQsIGVz
:::cGVyYXIgaW4gdmlzb3JlczoKICAgICAgICBleGUgPSBzaHV0aWwud2hpY2goY21k
:::WzBdKQogICAgICAgIGlmIG5vdCBleGU6CiAgICAgICAgICAgIGNvbnRpbnVlCiAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICBwcm9jID0gc3VicHJvY2Vzcy5Qb3BlbigK
:::ICAgICAgICAgICAgICAgIGNtZCwgc3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwK
:::ICAgICAgICAgICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLkRFVk5VTEwsIHN0YXJ0
:::X25ld19zZXNzaW9uPVRydWUpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::ICAgICAgICAgY29udGludWUKICAgICAgICBpZiBub3QgZXNwZXJhcjoKICAgICAg
:::ICAgICAgcmV0dXJuIFRydWUKICAgICAgICAjIExvcyBnZW5lcmljb3MgKHhkZy1v
:::cGVuL2dpbykgYSB2ZWNlcyBzYWxlbiBhbCBpbnN0YW50ZSBjb24gdW4KICAgICAg
:::ICAjIGVycm9yIChzaW4gR1Zmcywgc2luIG5hZGEgYXNvY2lhZG8uLi4pLiBTaSBz
:::aWd1ZSB2aXZvIG8gc2FsaW8KICAgICAgICAjIGJpZW4sIGZ1bmNpb25vOyBzaSBu
:::bywgcHJvYmFtb3MgZWwgc2lndWllbnRlIHZpc29yLgogICAgICAgIHRyeToKICAg
:::ICAgICAgICAgdGltZS5zbGVlcCgwLjQpCiAgICAgICAgICAgIGlmIHByb2MucG9s
:::bCgpIGlzIE5vbmUgb3IgcHJvYy5wb2xsKCkgPT0gMDoKICAgICAgICAgICAgICAg
:::IHJldHVybiBUcnVlCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAg
:::ICAgcmV0dXJuIFRydWUKICAgIHJldHVybiBGYWxzZQoKCiMgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLSBmZm1wZWcKZGVmIGJ1c2Nhcl9mZm1wZWcoKToKICAgIGV4ZSA9IHNodXRp
:::bC53aGljaCgnZmZtcGVnJykKICAgIGlmIGV4ZToKICAgICAgICByZXR1cm4gUGF0
:::aChleGUpCiAgICBjYW5kaWRhdG9zID0gWwogICAgICAgIEFQUF9ESVIgLyAnZmZt
:::cGVnJyAvICdiaW4nIC8gJ2ZmbXBlZy5leGUnLAogICAgICAgIEFQUF9ESVIgLyAn
:::ZmZtcGVnJyAvICdiaW4nIC8gJ2ZmbXBlZycsCiAgICAgICAgQVBQX0RJUiAvICdy
:::dW50aW1lJyAvICdmZm1wZWcuZXhlJywKICAgIF0KICAgIGZvciBwIGluIGNhbmRp
:::ZGF0b3M6CiAgICAgICAgaWYgcC5leGlzdHMoKToKICAgICAgICAgICAgcmV0dXJu
:::IHAKICAgIHJldHVybiBOb25lCgoKZGVmIGJ1c2Nhcl9mZnByb2JlKGZmbXBlZyk6
:::CiAgICBpZiBmZm1wZWcgaXMgTm9uZToKICAgICAgICByZXR1cm4gc2h1dGlsLndo
:::aWNoKCdmZnByb2JlJykKICAgIHAgPSBmZm1wZWcud2l0aF9uYW1lKCdmZnByb2Jl
:::LmV4ZScgaWYgb3MubmFtZSA9PSAnbnQnIGVsc2UgJ2ZmcHJvYmUnKQogICAgaWYg
:::cC5leGlzdHMoKToKICAgICAgICByZXR1cm4gcAogICAgcmV0dXJuIHNodXRpbC53
:::aGljaCgnZmZwcm9iZScpCgoKWVRfRExQID0gTm9uZSAgICMgbcOzZHVsbyB5dF9k
:::bHA7IHNlIHJlbGxlbmEgZW4gY29tcHJvYmFyX2VudG9ybm8oKQpGRk1QRUcgPSBO
:::b25lICAgIyBydXRhIGRlIGZmbXBlZwpGRlBST0JFID0gTm9uZSAgIyBydXRhIGRl
:::IGZmcHJvYmUKCgpkZWYgY29tcHJvYmFyX2VudG9ybm8oKToKICAgIGdsb2JhbCBZ
:::VF9ETFAsIEZGTVBFRywgRkZQUk9CRQogICAgdHJ5OgogICAgICAgIGltcG9ydCB5
:::dF9kbHAgYXMgbW9kCiAgICAgICAgWVRfRExQID0gbW9kCiAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgIHBhc3MKICAgIEZGTVBFRyA9IGJ1c2Nhcl9mZm1wZWco
:::KQogICAgRkZQUk9CRSA9IGJ1c2Nhcl9mZnByb2JlKEZGTVBFRykKCgpjbGFzcyBS
:::ZWdpc3RybzoKICAgICIiIkxvZ2dlciBwYXJhIHl0LWRscDogcmVlbnbDrWEgYXZp
:::c29zL2Vycm9yZXMgYWwgcmVnaXN0cm8gZGUgbGEgR1VJLiIiIgoKICAgIGRlZiBf
:::X2luaXRfXyhzZWxmKToKICAgICAgICBzZWxmLmxvZyA9IE5vbmUgICMgbGEgR1VJ
:::IGxvIGNvbmVjdGE6IGxvZyhtZW5zYWplLCBldGlxdWV0YSkKCiAgICBkZWYgZGVi
:::dWcoc2VsZiwgbSk6CiAgICAgICAgcGFzcwoKICAgICMgQXZpc29zIGludGVybm9z
:::IGRlIHl0LWRscCBxdWUgc29sbyBtZXRlbiBydWlkbyBlbiBlbCByZWdpc3Ryby4K
:::ICAgICMgdjIuMTM6IFlvdVR1YmUgZW1pdGUgdHJlcyBhdmlzb3MgSU5GT1JNQVRJ
:::Vk9TIGVuIGNhc2kgdG9kYXMgbGFzCiAgICAjIGRlc2NhcmdhcyAoZXhwZXJpbWVu
:::dG9zIFNBQlIgeSBkZWwgUE8gVG9rZW4pLiBObyBpbXBpZGVuIGJhamFyIGxhCiAg
:::ICAjIGNhbmNpb24gLS0gbG9zIGZvcm1hdG9zIGRlIGFuZHJvaWQvaW9zIHNpZ3Vl
:::biBmdW5jaW9uYW5kbyAtLSBwZXJvCiAgICAjIGVzY3JpdG9zIGVuIGFtYXJpbGxv
:::IGFzdXN0YW46IHBhcmVjZSBxdWUgYWxnbyBzYWxpbyBtYWwgY3VhbmRvIGVuCiAg
:::ICAjIHJlYWxpZGFkIHRvZG8gZnVlIGJpZW4uIFNlIHF1ZWRhbiBmdWVyYSBkZWwg
:::cmVnaXN0cm86CiAgICBBVklTT1NfUlVJRE9TT1MgPSAoCiAgICAgICAgJ05vIHN1
:::cHBvcnRlZCBKYXZhU2NyaXB0IHJ1bnRpbWUnLCAnRUpTJywKICAgICAgICAjICIu
:::Li4gWW91VHViZSBtYXkgaGF2ZSBlbmFibGVkIHRoZSBTQUJSLW9ubHkgc3RyZWFt
:::aW5nIGV4cGVyaW1lbnQuLi4iCiAgICAgICAgJ1NBQlInLAogICAgICAgICMgIlNv
:::bWUgYW5kcm9pZC9pb3MvdHYgY2xpZW50IGh0dHBzIGZvcm1hdHMgaGF2ZSBiZWVu
:::IHNraXBwZWQuLi4iCiAgICAgICAgJ2Zvcm1hdHMgaGF2ZSBiZWVuIHNraXBwZWQn
:::LAogICAgICAgICMgIm13ZWIgY2xpZW50IGh0dHBzIGZvcm1hdHMgcmVxdWlyZSBh
:::IEdWUyBQTyBUb2tlbi4uLiIKICAgICAgICAnUE8gVG9rZW4nLAogICAgKQoKICAg
:::IGRlZiB3YXJuaW5nKHNlbGYsIG0pOgogICAgICAgIG0gPSBzdHIobSkuc3RyaXAo
:::KQogICAgICAgIGlmIG5vdCBtIG9yIGFueSh4IGluIG0gZm9yIHggaW4gc2VsZi5B
:::VklTT1NfUlVJRE9TT1MpOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBpZiBz
:::ZWxmLmxvZzoKICAgICAgICAgICAgc2VsZi5sb2cobSwgJ2F2aXNvJykKCiAgICBk
:::ZWYgZXJyb3Ioc2VsZiwgbSk6CiAgICAgICAgbSA9IHN0cihtKS5zdHJpcCgpCiAg
:::ICAgICAgaWYgbSBhbmQgc2VsZi5sb2c6CiAgICAgICAgICAgIHNlbGYubG9nKG0s
:::ICdlcnJvcicpCgoKUkVHSVNUUk8gPSBSZWdpc3RybygpCgojIHYyLjEyOiBiaXRy
:::YXRlIChrYnBzKSBkZWwgYXVkaW8gcXVlIFlvdVR1YmUgZW50cmVnbyBlbiBsYSB1
:::bHRpbWEKIyBkZXNjYXJnYSAobG8gcmVsbGVuYSBlbCBob29rIGRlIHByb2dyZXNv
:::IGFsIHRlcm1pbmFyIGRlIGJhamFyKS4gU2lydmUKIyBwYXJhIGRlY2lyIGVuIGVs
:::IG1lbnNhamUgZmluYWwgc2kgc2UgY29uc2lndWlvIGxhIGNhbGlkYWQgcGVkaWRh
:::IG8gc2kKIyBZb3VUdWJlIHNvbG8gdGVuaWEgdW5hIGZ1ZW50ZSBhbGdvIG1hcyBi
:::YWphLgpfRlVFTlRFID0geydhYnInOiBOb25lfQoKTk9NQlJFU19QUCA9IHsKICAg
:::ICdGRm1wZWdFeHRyYWN0QXVkaW8nOiAnQ29udmlydGllbmRvIGVsIGF1ZGlvIGNv
:::biBGRm1wZWcnLAogICAgJ0V4dHJhY3RBdWRpbyc6ICdDb252aXJ0aWVuZG8gZWwg
:::YXVkaW8nLAogICAgJ0ZGbXBlZ1RodW1ibmFpbHNDb252ZXJ0b3InOiAnQ29udmly
:::dGllbmRvIGxhIGNhcsOhdHVsYSBhIEpQRycsCiAgICAnVGh1bWJuYWlsc0NvbnZl
:::cnRvcic6ICdDb252aXJ0aWVuZG8gbGEgY2Fyw6F0dWxhJywKICAgICdGRm1wZWdN
:::ZXRhZGF0YSc6ICdFc2NyaWJpZW5kbyBldGlxdWV0YXMgKHTDrXR1bG8vYXJ0aXN0
:::YSknLAogICAgJ01ldGFkYXRhJzogJ0VzY3JpYmllbmRvIGV0aXF1ZXRhcycsCiAg
:::ICAnRW1iZWRUaHVtYm5haWwnOiAnSW5jcnVzdGFuZG8gbGEgY2Fyw6F0dWxhJywK
:::ICAgICdNb3ZlRmlsZXMnOiAnT3JnYW5pemFuZG8gYXJjaGl2b3MnLAogICAgJ0ZG
:::bXBlZ01lcmdlcic6ICdVbmllbmRvIHBpc3RhcyBkZSB2aWRlbyB5IGF1ZGlvJywK
:::ICAgICdNZXJnZXInOiAnVW5pZW5kbyBwaXN0YXMnLAogICAgJ0ZGbXBlZ1ZpZGVv
:::Q29udmVydG9yJzogJ0NvbnZpcnRpZW5kbyBlbCB2aWRlbycsCiAgICAnVmlkZW9D
:::b252ZXJ0b3InOiAnQ29udmlydGllbmRvIGVsIHZpZGVvJywKfQoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIGZvcm1hdG9zCkZPUk1BVE9TID0gewogICAgJ0FBQyc6IGRpY3Qo
:::dGV4dG89J0FBQyAoLm00YSknLCBleHQ9J200YScsCiAgICAgICAgICAgICAgICBj
:::YWxpZGFkZXM9Wyc5NmsnLCAnMTI4ayddLCBkZWZlY3RvPScxMjhrJyksCiAgICAn
:::TVAzJzogZGljdCh0ZXh0bz0nTVAzICgubXAzKScsIGV4dD0nbXAzJywKICAgICAg
:::ICAgICAgICAgIGNhbGlkYWRlcz1bJzk2aycsICcxMjhrJywgJzE5MmsnLCAnMjU2
:::aycsICczMjBrJ10sCiAgICAgICAgICAgICAgICBkZWZlY3RvPSczMjBrJyksCiAg
:::ICAnRkxBQyc6IGRpY3QodGV4dG89J0ZMQUMgKC5mbGFjKScsIGV4dD0nZmxhYycs
:::CiAgICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsnc2luIHBlcmRpZGEnXSwgZGVm
:::ZWN0bz0nc2luIHBlcmRpZGEnKSwKICAgICdXQVYnOiBkaWN0KHRleHRvPSdXQVYg
:::KC53YXYpJywgZXh0PSd3YXYnLAogICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsn
:::c2luIHBlcmRpZGEnXSwgZGVmZWN0bz0nc2luIHBlcmRpZGEnKSwKICAgICdXTUEn
:::OiBkaWN0KHRleHRvPSdXTUEgKC53bWEpJywgZXh0PSd3bWEnLAogICAgICAgICAg
:::ICAgICAgY2FsaWRhZGVzPVsnOTZrJywgJzEyOGsnXSwgZGVmZWN0bz0nMTI4aycp
:::LAogICAgJ0FWSSc6IGRpY3QodGV4dG89J0FWSSAtIHNoZWlqdSAxLjgiICgxMjh4
:::MTYwKScsIGV4dD0nYXZpJywKICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1bJzEy
:::OHgxNjAgwrcgMTYgZnBzJ10sIGRlZmVjdG89JzEyOHgxNjAgwrcgMTYgZnBzJyks
:::Cn0KCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gcHJvZ3Jlc28KZGVmIGhvb2tzX2d1aShj
:::b2xhKToKICAgICIiIkNyZWEgbG9zIGhvb2tzIGRlIHl0LWRscCBxdWUgcHVibGlj
:::YW4gZXZlbnRvcyBlbiBsYSBjb2xhIGRlIGxhIEdVSS4iIiIKICAgIGVzdGFkbyA9
:::IHsndGl0dWxvJzogRmFsc2UsICdwcF91bHQnOiBOb25lfQoKICAgIGRlZiBsb2co
:::bSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgog
:::ICAgZGVmIHByb2dyZXNvKGQpOgogICAgICAgIGlmIGRbJ3N0YXR1cyddID09ICdk
:::b3dubG9hZGluZyc6CiAgICAgICAgICAgIGlmIG5vdCBlc3RhZG9bJ3RpdHVsbydd
:::OgogICAgICAgICAgICAgICAgaW5mbyA9IGQuZ2V0KCdpbmZvX2RpY3QnKSBvciB7
:::fQogICAgICAgICAgICAgICAgdCA9IGluZm8uZ2V0KCd0aXRsZScpIG9yIFBhdGgo
:::ZC5nZXQoJ2ZpbGVuYW1lJykgb3IgJycpLnN0ZW0KICAgICAgICAgICAgICAgIGlm
:::IHQ6CiAgICAgICAgICAgICAgICAgICAgbG9nKCfimaogJyArIHN0cih0KVs6OTBd
:::LCAndGl0dWxvJykKICAgICAgICAgICAgICAgICAgICBlc3RhZG9bJ3RpdHVsbydd
:::ID0gVHJ1ZQogICAgICAgICAgICB0b3RhbCA9IGQuZ2V0KCd0b3RhbF9ieXRlcycp
:::IG9yIGQuZ2V0KCd0b3RhbF9ieXRlc19lc3RpbWF0ZScpIG9yIDAKICAgICAgICAg
:::ICAgZG9uZSA9IGQuZ2V0KCdkb3dubG9hZGVkX2J5dGVzJywgMCkKICAgICAgICAg
:::ICAgdmVsID0gZC5nZXQoJ3NwZWVkJykKICAgICAgICAgICAgZXRhID0gZC5nZXQo
:::J2V0YScpCiAgICAgICAgICAgIGlmIHRvdGFsOgogICAgICAgICAgICAgICAgcGN0
:::ID0gZG9uZSAvIHRvdGFsICogMTAwCiAgICAgICAgICAgICAgICB0ZXh0byA9IGYn
:::e3BjdDo1LjFmfSUgwrcge2ZtdF90YW0oZG9uZSl9IC8ge2ZtdF90YW0odG90YWwp
:::fScKICAgICAgICAgICAgICAgIGlmIHZlbDoKICAgICAgICAgICAgICAgICAgICB0
:::ZXh0byArPSBmJyDCtyB7Zm10X3RhbSh2ZWwpfS9zJwogICAgICAgICAgICAgICAg
:::aWYgZXRhIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHRleHRvICs9
:::IGYnIMK3IHF1ZWRhbiB7Zm10X3RpZW0oZXRhKX0nCiAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ3Byb2cnLCBwY3QsIHRleHRvKSkKICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgIHYgPSBmJ3tmbXRfdGFtKHZlbCl9L3MnIGlmIHZlbCBl
:::bHNlICcnCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCBOb25lLCBm
:::J3tmbXRfdGFtKGRvbmUpfSDCtyB7dn0nKSkKICAgICAgICBlbGlmIGRbJ3N0YXR1
:::cyddID09ICdmaW5pc2hlZCc6CiAgICAgICAgICAgIGVzdGFkb1sncHBfdWx0J10g
:::PSBOb25lCiAgICAgICAgICAgICMgdjIuMTI6IHJlY29yZGFyIGxhIGNhbGlkYWQg
:::UkVBTCBxdWUgWW91VHViZSBlbnRyZWdvIChlbAogICAgICAgICAgICAjIGZvcm1h
:::dG8gZWxlZ2lkbyBwdWVkZSBzZXIgbWFzIGJham8gcXVlIGVsIHBlZGlkbykuIFNv
:::bG8gc2UKICAgICAgICAgICAgIyBhY2VwdGEgc2kgdHJhZSBiaXRyYXRlOiBsYSBt
:::aW5pYXR1cmEgbm8gbG8gdHJhZSB5IG5vIGRlYmUKICAgICAgICAgICAgIyBtYWNo
:::YWNhciBlbCB2YWxvci4KICAgICAgICAgICAgaW5mID0gZC5nZXQoJ2luZm9fZGlj
:::dCcpIG9yIHt9CiAgICAgICAgICAgIGFiciA9IGluZi5nZXQoJ2FicicpIG9yIGlu
:::Zi5nZXQoJ3RicicpCiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UoYWJyLCAoaW50
:::LCBmbG9hdCkpIGFuZCBhYnIgPiAwOgogICAgICAgICAgICAgICAgX0ZVRU5URVsn
:::YWJyJ10gPSBmbG9hdChhYnIpCiAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywg
:::J0Rlc2NhcmdhIHJlY2liaWRhLiBQcm9jZXNhbmRvLi4uJywgJ2dyaXMnKSkKICAg
:::ICAgICAgICAgY29sYS5wdXQoKCdwcm9nJywgMCwgJ1Byb2Nlc2FuZG8uLi4nKSkK
:::CiAgICBkZWYgcG9zdHByb2Nlc28oZCk6CiAgICAgICAgaWYgZFsnc3RhdHVzJ10g
:::PT0gJ3N0YXJ0ZWQnOgogICAgICAgICAgICBub20gPSAoZC5nZXQoJ3Bvc3Rwcm9j
:::ZXNzb3JfbmFtZScpCiAgICAgICAgICAgICAgICAgICBvciBkLmdldCgncG9zdHBy
:::b2Nlc3NvcicpIG9yICdQb3N0cHJvY2VzbycpCiAgICAgICAgICAgIGlmIG5vbSA9
:::PSBlc3RhZG9bJ3BwX3VsdCddOgogICAgICAgICAgICAgICAgcmV0dXJuICAjIHl0
:::LWRscCBhIHZlY2VzIGFudW5jaWEgZWwgbWlzbW8gcGFzbyBkb3MgdmVjZXMKICAg
:::ICAgICAgICAgZXN0YWRvWydwcF91bHQnXSA9IG5vbQogICAgICAgICAgICB0ZXh0
:::byA9IE5PTUJSRVNfUFAuZ2V0KG5vbSwgbm9tKSArICcuLi4nCiAgICAgICAgICAg
:::ICMgdjIuMTI6IGxvcyBwYXNvcyBpbnRlcm5vcyBzb2xvIHNlIHZlbiBlbiBsYSBi
:::YXJyYSBkZQogICAgICAgICAgICAjIHByb2dyZXNvOyBlbCByZWdpc3RybyBzZSBx
:::dWVkYSBjb24gbG8gaW1wb3J0YW50ZQogICAgICAgICAgICBjb2xhLnB1dCgoJ3By
:::b2cnLCBOb25lLCB0ZXh0bykpCgogICAgcmV0dXJuIHByb2dyZXNvLCBwb3N0cHJv
:::Y2VzbwoKCmRlZiB0ZXh0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyk6CiAg
:::ICAiIiJTdWZpam8gZGVsIG1lbnNhamUgZmluYWw6IMK/c2UgY29uc2lndWlvIGxh
:::IGNhbGlkYWQgcGVkaWRhPwogICAgQ29tcGFyYSBlbCBiaXRyYXRlIGRlbCBmb3Jt
:::YXRvIHF1ZSBZb3VUdWJlIGVudHJlZ28gKF9GVUVOVEUsIHF1ZQogICAgcmVsbGVu
:::YSBlbCBob29rIGRlIHByb2dyZXNvKSBjb24gbGEgY2FsaWRhZCBzZWxlY2Npb25h
:::ZGEuIFNvbG8KICAgIGFwbGljYSBhIGxvcyBmb3JtYXRvcyBjb24gYml0cmF0ZTog
:::RkxBQy9XQVYgbm8gdGllbmVuICdjYWxpZGFkJwogICAgcXVlIGNvbXBhcmFyIHkg
:::ZWwgQVZJIGVzIHZpZGVvLiBTaSBubyBzZSBwdWRvIHNhYmVyIGxhIGZ1ZW50ZSwK
:::ICAgIG5vIHNlIGFuYWRlIG5hZGEgKG1lam9yIGNhbGxhciBxdWUgaW52ZW50YXIp
:::LiIiIgogICAgZXN0YWRvLCBmdWVudGUsIHBlZGlkYSA9IF92ZXJlZGljdG9fY2Fs
:::aWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpCiAgICBpZiBlc3RhZG8gPT0gJ2JhamEn
:::OgogICAgICAgIHJldHVybiAoJyAgwrcgIGNhbGlkYWQgYWxnbyBtw6FzIGJhamE6
:::IFlvdVR1YmUgc29sbyBvZnJlY8OtYSB+JwogICAgICAgICAgICAgICAgZid7aW50
:::KHJvdW5kKGZ1ZW50ZSkpfWsgZGUge3BlZGlkYX1rJykKICAgIGlmIGVzdGFkbyA9
:::PSAnb2snOgogICAgICAgIHJldHVybiBmJyAgwrcgIHtjbGF2ZX0ge3BlZGlkYX1r
:::IChjYWxpZGFkIHNlbGVjY2lvbmFkYSknCiAgICByZXR1cm4gJycKCgpkZWYgX3Zl
:::cmVkaWN0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyk6CiAgICAiIiJ2Mi4x
:::NDogc2VwYXJhIGVsIGp1aWNpbyBkZWwgdGV4dG8uIERldnVlbHZlIChlc3RhZG8s
:::IGZ1ZW50ZSwKICAgIHBlZGlkYSkgY29uIGVzdGFkbyBlbjoKICAgICAgJ29rJyAg
:::IC0+IGxhIGZ1ZW50ZSBlbnRyZWdhZGEgYWxjYW56YSAobyBjYXNpKSBsYSBjYWxp
:::ZGFkIHBlZGlkYQogICAgICAnYmFqYScgLT4gWW91VHViZSBzb2xvIG9mcmVjaW8g
:::dW5hIGZ1ZW50ZSBjbGFyYW1lbnRlIG1hcyBiYWphCiAgICAgICcnICAgICAtPiBu
:::byBzZSBwdWVkZSBqdXpnYXIgKGZvcm1hdG8gc2luIGJpdHJhdGUgbyBmYWx0YSBl
:::bCBkYXRvKSIiIgogICAgaWYgY2xhdmUgbm90IGluICgnQUFDJywgJ01QMycsICdX
:::TUEnKToKICAgICAgICByZXR1cm4gJycsIE5vbmUsIDAKICAgIHRyeToKICAgICAg
:::ICBwZWRpZGEgPSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFk
:::X2FyZykpKQogICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgcmV0dXJuICcn
:::LCBOb25lLCAwCiAgICBpZiBwZWRpZGEgPD0gMDoKICAgICAgICByZXR1cm4gJycs
:::IE5vbmUsIDAKICAgIGZ1ZW50ZSA9IF9GVUVOVEUuZ2V0KCdhYnInKQogICAgaWYg
:::bm90IGZ1ZW50ZToKICAgICAgICByZXR1cm4gJycsIE5vbmUsIHBlZGlkYQogICAg
:::aWYgZnVlbnRlIDwgcGVkaWRhICogMC45OgogICAgICAgIHJldHVybiAnYmFqYScs
:::IGZsb2F0KGZ1ZW50ZSksIHBlZGlkYQogICAgcmV0dXJuICdvaycsIGZsb2F0KGZ1
:::ZW50ZSksIHBlZGlkYQoKCmRlZiBfcmVlbXBsYXphcl9hcmNoaXZvKHZpZWpvLCBu
:::dWV2bywgZmluYWwpOgogICAgIiIidjIuMTQ6IHN1c3RpdHV5ZSBsYSBkZXNjYXJn
:::YSB2aWVqYSBwb3IgbGEgZGVsIHJlaW50ZW50by4gTnVuY2EKICAgIGxldmFudGE6
:::IHNpIGFsZ28gZmFsbGEgc2UgY29uc2VydmEgbGEgdmllamEgKG5vIHNlIHBpZXJk
:::ZSBuYWRhKS4KICAgIERldnVlbHZlIFRydWUgc2kgZWwgcmVlbXBsYXpvIHNhbGlv
:::ICh1c2FyICdmaW5hbCcpLiIiIgogICAgdHJ5OgogICAgICAgIGlmIHZpZWpvLmV4
:::aXN0cygpOgogICAgICAgICAgICB2aWVqby51bmxpbmsoKQogICAgICAgIHNodXRp
:::bC5tb3ZlKHN0cihudWV2byksIHN0cihmaW5hbCkpCiAgICAgICAgcmV0dXJuIFRy
:::dWUKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHRyeToKICAgICAgICAgICAg
:::aWYgbnVldm8uZXhpc3RzKCk6CiAgICAgICAgICAgICAgICBudWV2by51bmxpbmso
:::KQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICBwYXNzCiAgICAg
:::ICAgcmV0dXJuIEZhbHNlCgoKZGVmIHJlaW50ZW50b19jYWxpZGFkKHNlbGYsIHVy
:::bCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAg
:::ICAgICAgICAgICAgICAgYXJjaGl2bywgY29sYSk6CiAgICAiIiJ2Mi4xNDogc2kg
:::bGEgY2FuY2lvbiBxdWVkbyBjb24gdW5hIGNhbGlkYWQgbWFzIGJhamEgcXVlIGxh
:::CiAgICBzZWxlY2Npb25hZGEsIHByZWd1bnRhIGFsIHVzdWFyaW8gcXVlIGhhY2Vy
:::OgogICAgICAtIFJlaW50ZW50YXI6IGJhamEgb3RyYSB2ZXogcG9yIG90cmFzIHZp
:::YXMgKGNvbWJvIGFuZHJvaWRfdnIvCiAgICAgICAgYW5kcm9pZC9pb3MsIHF1ZSBh
:::IHZlY2VzIHRpZW5lIG1lam9yZXMgZnVlbnRlcykgYSB1bmEgY2FycGV0YQogICAg
:::ICAgIHRlbXBvcmFsIHkgc2UgcXVlZGEgY29uIGxhIE1FSk9SIGRlIGxhcyBkb3Mg
:::ZGVzY2FyZ2FzLiBTaSBlbAogICAgICAgIHJlaW50ZW50byBmYWxsYSwgbGEgcHJp
:::bWVyYSBubyBzZSB0b2NhLgogICAgICAtIENvbnNlcnZhcjogZGVqYSBsYSBkZXNj
:::YXJnYSB0YWwgY3VhbC4KICAgIERldnVlbHZlIGxhIHJ1dGEgZmluYWwgKGxhIG1p
:::c21hIG8gbGEgbWVqb3JhZGEpLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6
:::CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBlc3RhZG8sIGZ1
:::ZW50ZTEsIHBlZGlkYSA9IF92ZXJlZGljdG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRh
:::ZF9hcmcpCiAgICBpZiBlc3RhZG8gIT0gJ2JhamEnIG9yIG5vdCBhcmNoaXZvOgog
:::ICAgICAgIHJldHVybiBhcmNoaXZvCiAgICByZXNwID0gcXVldWUuUXVldWUoKQog
:::ICAgY29sYS5wdXQoKCdwcmVndW50YXInLCAnTXVzaWtBTEFOIOKAlCBjYWxpZGFk
:::IG3DoXMgYmFqYScsCiAgICAgICAgICAgICAgZifCq3thcmNoaXZvLnN0ZW1bOjYw
:::XX3CuyBzZSBkZXNjYXJnw7MgY29uIHVuYSBmdWVudGUgZGUgJwogICAgICAgICAg
:::ICAgIGYnfntpbnQocm91bmQoZnVlbnRlMSkpfWsgZW4gdmV6IGRlIGxvcyB7cGVk
:::aWRhfWsgJwogICAgICAgICAgICAgICdzZWxlY2Npb25hZG9zLlxuXG4nCiAgICAg
:::ICAgICAgICAgJ8K/TG8gaW50ZW50byBkZSBudWV2byBwb3Igc2kgYWhvcmEgWW91
:::VHViZSBvZnJlY2UgbGEgJwogICAgICAgICAgICAgICdjYWxpZGFkIHNlbGVjY2lv
:::bmFkYT9cblxuJwogICAgICAgICAgICAgICcgIFPDjSAg4oaSICByZWludGVudGFy
:::IHkgcXVlZGFyc2UgY29uIGxhIG1lam9yXG4nCiAgICAgICAgICAgICAgJyAgTk8g
:::IOKGkiAgY29uc2VydmFyIGVzdGEgZGVzY2FyZ2EnLCByZXNwKSkKICAgIHRyeToK
:::ICAgICAgICBxdWllcmUgPSBib29sKHJlc3AuZ2V0KHRpbWVvdXQ9NjAwKSkKICAg
:::IGV4Y2VwdCBxdWV1ZS5FbXB0eToKICAgICAgICBxdWllcmUgPSBGYWxzZQogICAg
:::aWYgbm90IHF1aWVyZToKICAgICAgICBsb2coJ1NlIGNvbnNlcnZhIGxhIGRlc2Nh
:::cmdhIGNvbiBsYSBjYWxpZGFkIGNvbnNlZ3VpZGEuJywgJ2dyaXMnKQogICAgICAg
:::IHJldHVybiBhcmNoaXZvCiAgICBsb2coJ+KGuyBSZWludGVudGFuZG8gcG9yIG90
:::cmFzIHbDrWFzIHBhcmEgYnVzY2FyIGxhIGNhbGlkYWQgJwogICAgICAgIGYnc2Vs
:::ZWNjaW9uYWRhICh7cGVkaWRhfWspLi4uJywgJ2luZm8nKQogICAgdG1wID0gZGVz
:::dGlubyAvICcubXVzaWthbGFuX3JlaW50ZW50bycKICAgIHRyeToKICAgICAgICB0
:::bXAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgZXhjZXB0
:::IE9TRXJyb3IgYXMgZToKICAgICAgICBsb2coJ05vIHNlIHB1ZG8gY3JlYXIgbGEg
:::Y2FycGV0YSB0ZW1wb3JhbCBkZWwgcmVpbnRlbnRvOiAnCiAgICAgICAgICAgICsg
:::c3RyKGUpLCAnYXZpc28nKQogICAgICAgIHJldHVybiBhcmNoaXZvCiAgICBfQU5U
:::SV9CT1RbJ2NvbWJvJ10gPSAxICAgICMgYW5kcm9pZF92ci9hbmRyb2lkL2lvczog
:::aW52ZW50YXJpbyBkaXN0aW50bwogICAgdHJ5OgogICAgICAgIHRyeToKICAgICAg
:::ICAgICAgYXJjaGl2bzIgPSBzZWxmLl9kZXNjYXJnYXJfdW5hKHVybCwgY2xhdmUs
:::IGNhbGlkYWRfYXJnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZW1iZWJlciwgdG1wLCBjb2xhKQogICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb24gYXMgZToKICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihl
:::KSk6CiAgICAgICAgICAgICAgICBsb2coJ0VsIHJlaW50ZW50byBjaG9jw7MgY29u
:::IGxhIHZlcmlmaWNhY2nDs24gYW50aS1ib3QgZGUgJwogICAgICAgICAgICAgICAg
:::ICAgICdZb3VUdWJlLiBTZSBjb25zZXJ2YSBsYSBkZXNjYXJnYSBhbnRlcmlvci4n
:::LCAnYXZpc28nKQogICAgICAgICAgICAgICAgbG9nKCdDb25zZWpvOiBlc3BlcmEg
:::dW5vcyBtaW51dG9zIHkgdnVlbHZlIGEgJwogICAgICAgICAgICAgICAgICAgICdk
:::ZXNjYXJnYXIsIG8gcHJ1ZWJhIGNvbiBvdHJhIHJlZCAoZWwgd2lmaSBkZSAnCiAg
:::ICAgICAgICAgICAgICAgICAgJ2Nhc2EpOiBjb24gbGEgcmVkIGxpbXBpYSBzdWVs
:::ZSBzYWxpciBsYSBjYWxpZGFkICcKICAgICAgICAgICAgICAgICAgICAnYnVlbmEu
:::JywgJ2dyaXMnKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgbG9n
:::KCdFbCByZWludGVudG8gZmFsbMOzOiAnCiAgICAgICAgICAgICAgICAgICAgKyBz
:::dHIoc2VsZi5fbXNnX2Vycm9yKGUpKVs6MTIwXSwgJ2F2aXNvJykKICAgICAgICAg
:::ICAgICAgIGxvZygnU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgYW50ZXJpb3IuJywg
:::J2dyaXMnKQogICAgICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgICAgIGlmIG5v
:::dCAoYXJjaGl2bzIgYW5kIFBhdGgoYXJjaGl2bzIpLmV4aXN0cygpKToKICAgICAg
:::ICAgICAgbG9nKCdFbCByZWludGVudG8gbm8gcHJvZHVqbyBhcmNoaXZvOyBzZSBj
:::b25zZXJ2YSBsYSAnCiAgICAgICAgICAgICAgICAnZGVzY2FyZ2EgYW50ZXJpb3Iu
:::JywgJ2F2aXNvJykKICAgICAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgICAgICBh
:::cmNoaXZvMiA9IFBhdGgoYXJjaGl2bzIpCiAgICAgICAgZnVlbnRlMiA9IF9GVUVO
:::VEUuZ2V0KCdhYnInKSBvciAwLjAKICAgICAgICBmaW5hbCA9IGRlc3Rpbm8gLyBh
:::cmNoaXZvMi5uYW1lCiAgICAgICAgaWYgZnVlbnRlMiA+PSBwZWRpZGEgKiAwLjk6
:::CiAgICAgICAgICAgIGlmIF9yZWVtcGxhemFyX2FyY2hpdm8oYXJjaGl2bywgYXJj
:::aGl2bzIsIGZpbmFsKToKICAgICAgICAgICAgICAgIGxvZyhmJ+KclCDCoUFob3Jh
:::IHPDrSEgIHtmaW5hbC5uYW1lfScKICAgICAgICAgICAgICAgICAgICBmJ3t0ZXh0
:::b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyl9JywgJ29rJykKICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkbyByZWVtcGxh
:::emFyIGVsIGFyY2hpdm87IHNlIGNvbnNlcnZhIGxhICcKICAgICAgICAgICAgICAg
:::ICAgICAnZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2F2aXNvJykKICAgICAgICAgICAg
:::cmV0dXJuIGZpbmFsIGlmIGZpbmFsLmV4aXN0cygpIGVsc2UgYXJjaGl2bwogICAg
:::ICAgIGlmIGZ1ZW50ZTIgPiBmdWVudGUxICogMS4wNToKICAgICAgICAgICAgaWYg
:::X3JlZW1wbGF6YXJfYXJjaGl2byhhcmNoaXZvLCBhcmNoaXZvMiwgZmluYWwpOgog
:::ICAgICAgICAgICAgICAgbG9nKGYn4pyUIE1lam9yw7MgYSB+e2ludChyb3VuZChm
:::dWVudGUyKSl9aywgcGVybyBZb3VUdWJlICcKICAgICAgICAgICAgICAgICAgICBm
:::J25vIHRpZW5lIHtwZWRpZGF9ayBhaG9yYTsgc2UgcXVlZMOzIGNvbiBsYSBtZWpv
:::ci4nLAogICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gcmVlbXBsYXphciBl
:::bCBhcmNoaXZvOyBzZSBjb25zZXJ2YSBsYSAnCiAgICAgICAgICAgICAgICAgICAg
:::J2Rlc2NhcmdhIGFudGVyaW9yLicsICdhdmlzbycpCiAgICAgICAgICAgIHJldHVy
:::biBmaW5hbCBpZiBmaW5hbC5leGlzdHMoKSBlbHNlIGFyY2hpdm8KICAgICAgICB0
:::cnk6CiAgICAgICAgICAgIGFyY2hpdm8yLnVubGluaygpCiAgICAgICAgZXhjZXB0
:::IE9TRXJyb3I6CiAgICAgICAgICAgIHBhc3MKICAgICAgICBsb2coZidZb3VUdWJl
:::IHNpZ3VlIHNpbiBvZnJlY2VyIHtwZWRpZGF9azsgc2UgY29uc2VydmEgbGEgJwog
:::ICAgICAgICAgICBmJ2Rlc2NhcmdhICh+e2ludChyb3VuZChmdWVudGUxKSl9ayku
:::JywgJ2dyaXMnKQogICAgICAgIHJldHVybiBhcmNoaXZvCiAgICBmaW5hbGx5Ogog
:::ICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDAKICAgICAgICBzaHV0aWwucm10
:::cmVlKHRtcCwgaWdub3JlX2Vycm9ycz1UcnVlKQoKCiMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBhbnRpLWJsb3F1ZW8gZGUgWW91
:::VHViZSAodjIuOSkKIyBDdWFuZG8gWW91VHViZSBkZXNjb25mw61hIGRlIHVuYSBy
:::ZWQgKHdpZmkgY29tcGFydGlkbywgZGF0b3MgbcOzdmlsZXMsIFZQTgojIG8gbXVj
:::aGFzIGRlc2NhcmdhcyBzZWd1aWRhcykgcmVzcG9uZGUgYSBsb3MgY2xpZW50ZXMg
:::d2ViIGNvbiAiU2lnbiBpbiB0bwojIGNvbmZpcm0geW91J3JlIG5vdCBhIGJvdCIg
:::byBIVFRQIDQyOS4gRGVmZW5zYSBlbiBjYXBhczoKIyAgIDEpIFBvciBkZWZlY3Rv
:::IGxvcyBmb3JtYXRvcyBzZSBwaWRlbiBjb24gbG9zIGNsaWVudGVzIGRlIGxhcyBB
:::UFBTCiMgICAgICBtw7N2aWxlcyAoYW5kcm9pZC9pb3MvbXdlYiksIHF1ZSBlbiBs
:::YSBtYXlvcsOtYSBkZSBsYXMgcmVkZXMgbm8gcGFzYW4KIyAgICAgIHBvciBlc2Ug
:::Y2hlcXVlby4KIyAgIDIpIFNpIGF1biBhc8OtIFlvdVR1YmUgaW5zaXN0ZSwgbGEg
:::ZGVzY2FyZ2Egc2UgcmVpbnRlbnRhIFVOQSB2ZXogc29sYQojICAgICAgY29uIGVs
:::IGNvbWJvIDIgKGFuZHJvaWRfdnIvYW5kcm9pZC9pb3MsIHNpbiBjbGllbnRlcyB3
:::ZWIpIHRyYXMgdW5hCiMgICAgICBwZXF1ZcOxYSBwYXVzYSBwYXJhIGRlamFyIGVu
:::ZnJpYXIgZWwgNDI5LgojICAgMykgw5psdGltYSBsw61uZWEgKHYyLjI5KTogZWwg
:::ZGVzcGxlZ2FibGUgZGUgY29va2llcyBzZSBSRVRJUsOTIGRlIGxhCiMgICAgICB2
:::ZW50YW5hOyBzaSBlbiBhanVzdGVzLmpzb24gcXVlZMOzIHVuIG5hdmVnYWRvciBk
:::ZSB1bmEgY29uZmlndXJhY2nDs24KIyAgICAgIGFudGVyaW9yLCBzdXMgQ09PS0lF
:::UyBzZSB1c2FuIGlndWFsbWVudGUgYXF1w60gZW4gc2lsZW5jaW8gKGNvbgojICAg
:::ICAgc2VzacOzbiBhYmllcnRhIFlvdVR1YmUgbm8gcGlkZSB2ZXJpZmljYWNpw7Nu
:::KS4KQ09NQk9TX0FOVElfQk9UID0gKAogICAgKCdhbmRyb2lkJywgJ2lvcycsICdt
:::d2ViJyksCiAgICAoJ2FuZHJvaWRfdnInLCAnYW5kcm9pZCcsICdpb3MnKSwKKQpO
:::QVZFR0FET1JFU19DT09LSUVTID0gKCdmaXJlZm94JywgJ2Nocm9tZScsICdlZGdl
:::JywgJ2JyYXZlJywgJ29wZXJhJywKICAgICAgICAgICAgICAgICAgICAgICAndml2
:::YWxkaScpCl9BTlRJX0JPVCA9IHsnY29tYm8nOiAwfSAgICAgICMgY29tYm8gZW4g
:::Y3Vyc28gKGRpY3QgbXV0YWJsZSA9IGdsb2JhbCkKCgpkZWYgX2FudGlfYm90KG8p
:::OgogICAgIiIiSW55ZWN0YSBlbiBsYXMgb3BjaW9uZXMgZGUgeXQtZGxwIGxhIHbD
:::rWEgYW50aS1ibG9xdWVvIGVuIGN1cnNvLiIiIgogICAgY29tYm8gPSBfQU5USV9C
:::T1RbJ2NvbWJvJ10KICAgIGlmIGNvbWJvID49IDA6CiAgICAgICAgb1snZXh0cmFj
:::dG9yX2FyZ3MnXSA9IHsneW91dHViZSc6IHsncGxheWVyX2NsaWVudCc6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGxpc3QoQ09NQk9TX0FOVElfQk9UW2Nv
:::bWJvXSl9fQogICAgICAgIG9bJ2ZvcmNlaXB2NCddID0gVHJ1ZQogICAgIyB2Mi4x
:::NTogY29tYm8gLTEgPSB2w61hIGNsw6FzaWNhIGRlIGxhIHYyLjg6IGNsaWVudGVz
:::IHBvciBkZWZlY3RvIGRlCiAgICAjIHl0LWRscCwgc2luIGZvcnphciBjbGllbnRl
:::cyBtw7N2aWxlcyBuaSBJUHY0IChsYXMgY29va2llcywgc2kgZWwKICAgICMgdXN1
:::YXJpbyBsYXMgZWxpZ2nDsywgc2Ugc2lndWVuIHVzYW5kbzogc29uIGRlY2lzacOz
:::biBleHBsw61jaXRhIHN1eWEpLgogICAgbmF2ZWdhZG9yID0gc3RyKEFKVVNURVMu
:::Z2V0KCdjb29raWVzJywgJycpIG9yICcnKS5zdHJpcCgpLmxvd2VyKCkKICAgIGlm
:::IG5hdmVnYWRvciBpbiBOQVZFR0FET1JFU19DT09LSUVTOgogICAgICAgIG9bJ2Nv
:::b2tpZXNmcm9tYnJvd3NlciddID0gKG5hdmVnYWRvciwpCiAgICByZXR1cm4gbwoK
:::CmRlZiBfZXNfYmxvcXVlb19ib3QodGV4dG8pOgogICAgIiIiVHJ1ZSBzaSBlbCBl
:::cnJvciBkZSB5dC1kbHAgZXMgZWwgY2hlcXVlbyBhbnRpLWJvdCBvIHVuIDQyOS4i
:::IiIKICAgIHQgPSAodGV4dG8gb3IgJycpLmxvd2VyKCkKICAgIHJldHVybiAoJ25v
:::dCBhIGJvdCcgaW4gdCBvciAnc2lnbiBpbiB0byBjb25maXJtJyBpbiB0CiAgICAg
:::ICAgICAgIG9yICd0b28gbWFueSByZXF1ZXN0cycgaW4gdCBvciAnaHR0cCBlcnJv
:::ciA0MjknIGluIHQKICAgICAgICAgICAgb3IgJyBlcnJvciA0MjknIGluIHQpCgoK
:::IyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tIHNlbGVjY2nDs24gZXN0cmljdGEgZGUgY2FsaWRhZCAodjIuMTcpCmRlZiBf
:::c2VsZWN0b3JfZm9ybWF0b19lc3RyaWN0byhub21icmVfZm10LCBjYWxpZGFkX2ti
:::cHMsIGVzX3dtYT1GYWxzZSwgaW50ZW50bz0wKToKICAgICIiIgogICAgQ29uc3Ry
:::dXllIGVsIHNlbGVjdG9yIGRlIGZvcm1hdG8gZGUgeXQtZGxwIHBhcmEgZXhpZ2ly
:::IGNhbGlkYWQgbcOtbmltYS4KICAgIAogICAgQWhvcmEgdXNhIHNlbGVjdG9yZXMg
:::cHJvZ3Jlc2l2b3Mgc2Vnw7puIGVsIGludGVudG86CiAgICAtIGludGVudG8gMDog
:::YmVzdGF1ZGlvW2Ficj49WF0gICAgIChleGlnZSBjYWxpZGFkIGV4YWN0YSBvIHN1
:::cGVyaW9yKQogICAgLSBpbnRlbnRvIDE6IGJlc3RhdWRpb1thYnI+PVgqMC45NV0g
:::KHBlcm1pdGUgNSUgbWVub3MpCiAgICAtIGludGVudG8gMjogYmVzdGF1ZGlvW2Fi
:::cj49WCowLjg1XSAocGVybWl0ZSAxNSUgbWVub3MpCiAgICAtIGludGVudG8gMys6
:::IGJlc3RhdWRpby9iZXN0ICAgICAgICAgIChsbyBtZWpvciBkaXNwb25pYmxlKQog
:::ICAgIiIiCiAgICBpZiBub21icmVfZm10IGluICgnRkxBQycsICdXQVYnLCAnQVZJ
:::Jyk6CiAgICAgICAgcmV0dXJuICdiZXN0YXVkaW8vYmVzdCcgICMgc2luIHDDqXJk
:::aWRhIG8gdmlkZW8sIG5vIGFwbGljYSBiaXRyYXRlCiAgICAKICAgICMgUGFyYSBX
:::TUEsIGxhIGNhbGlkYWQgc2UgYXBsaWNhIGVuIGxhIGNvbnZlcnNpw7NuIEZGbXBl
:::Zywgbm8gZW4gbGEgZGVzY2FyZ2EKICAgIGlmIGVzX3dtYToKICAgICAgICByZXR1
:::cm4gJ2Jlc3RhdWRpby9iZXN0JwogICAgCiAgICBrYnBzID0gaW50KGNhbGlkYWRf
:::a2JwcykKICAgICMgU2VsZWN0b3JlcyBwcm9ncmVzaXZvczogY2FkYSBpbnRlbnRv
:::IGVzIG3DoXMgcGVybWlzaXZvCiAgICBpZiBpbnRlbnRvID09IDA6CiAgICAgICAg
:::IyBJbnRlbnRvIDE6IGV4aWdpciBjYWxpZGFkIGV4YWN0YSBvIHN1cGVyaW9yIChz
:::aW4gdG9sZXJhbmNpYSkKICAgICAgICByZXR1cm4gZidiZXN0YXVkaW9bYWJyPj17
:::a2Jwc31dJwogICAgZWxpZiBpbnRlbnRvID09IDE6CiAgICAgICAgIyBJbnRlbnRv
:::IDI6IHBlcm1pdGlyIDUlIG1lbm9zCiAgICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlv
:::W2Ficj49e2ludChrYnBzICogMC45NSl9XScKICAgIGVsaWYgaW50ZW50byA9PSAy
:::OgogICAgICAgICMgSW50ZW50byAzOiBwZXJtaXRpciAxNSUgbWVub3MKICAgICAg
:::ICByZXR1cm4gZidiZXN0YXVkaW9bYWJyPj17aW50KGticHMgKiAwLjg1KX1dJwog
:::ICAgZWxzZToKICAgICAgICAjIEludGVudG8gNCs6IGxvIG1lam9yIGRpc3Bvbmli
:::bGUgKGZhbGxiYWNrIGZpbmFsKQogICAgICAgIHJldHVybiAnYmVzdGF1ZGlvL2Jl
:::c3QnCgoKZGVmIF92ZXJpZmljYXJfY2FsaWRhZF9kZXNjYXJnYWRhKGFyY2hpdm8s
:::IGNhbGlkYWRfcGVkaWRhX2ticHMsIGNvbGEpOgogICAgIiIiCiAgICBWZXJpZmlj
:::YSBsYSBjYWxpZGFkIHJlYWwgZGVsIGFyY2hpdm8gZGVzY2FyZ2FkbyB1c2FuZG8g
:::ZmZwcm9iZS4KICAgIFJldG9ybmEgKG9rLCBiaXRyYXRlX3JlYWxfa2JwcykgZG9u
:::ZGUgb2s9VHJ1ZSBzaSBjdW1wbGUgbyBzdXBlcmEgbG8gcGVkaWRvLgogICAgIiIi
:::CiAgICBpZiBub3QgYXJjaGl2byBvciBub3QgYXJjaGl2by5leGlzdHMoKSBvciBG
:::RlBST0JFIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIEZhbHNlLCAwCiAgICAKICAg
:::IHRyeToKICAgICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAgIFtz
:::dHIoRkZQUk9CRSksICctdicsICdlcnJvcicsICctc2hvd19lbnRyaWVzJywKICAg
:::ICAgICAgICAgICdmb3JtYXQ9Yml0X3JhdGUnLCAnLW9mJywgJ2pzb24nLCBzdHIo
:::YXJjaGl2byldLAogICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLCBz
:::dGRlcnI9c3VicHJvY2Vzcy5QSVBFLAogICAgICAgICAgICB0ZXh0PVRydWUsIGVu
:::Y29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFjZScsIHRpbWVvdXQ9MTUpCiAg
:::ICAgICAgZGF0b3MgPSBqc29uLmxvYWRzKHIuc3Rkb3V0IG9yICd7fScpLmdldCgn
:::Zm9ybWF0Jywge30pCiAgICAgICAgYml0cmF0ZSA9IGludChmbG9hdChkYXRvcy5n
:::ZXQoJ2JpdF9yYXRlJykgb3IgMCkgLyAxMDAwKQogICAgICAgICMgVmVyaWZpY2Fj
:::acOzbiBlc3RyaWN0YTogOTUlIGRlIHRvbGVyYW5jaWEgKGFudGVzIDEwJSkKICAg
:::ICAgICByZXR1cm4gYml0cmF0ZSA+PSBpbnQoY2FsaWRhZF9wZWRpZGFfa2JwcyAq
:::IDAuOTUpLCBiaXRyYXRlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJl
:::dHVybiBGYWxzZSwgMAoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLSBlc2NhbGVyYSBkZSByZWludGVudG9zCiMgdjIu
:::MTU6IHNpIHVuYSBkZXNjYXJnYSBzdWVsdGEgZmFsbGEsIHNlIHBydWViYSBhdXRv
:::bcOhdGljYW1lbnRlIHBvcgojIHZhcmlhcyB2w61hcyAoc2llbXByZSBwaWRpZW5k
:::byBsYSBjYWxpZGFkIHNlbGVjY2lvbmFkYSkgYW50ZXMgZGUgZGFyIGVsCiMgZmFs
:::bG8gcG9yIGRlZmluaXRpdm86CiMgICAxKSBsYSB2w61hIGNsw6FzaWNhIGRlIGxh
:::IHYyLjg6IGNsaWVudGVzIHBvciBkZWZlY3RvIGRlIHl0LWRscAojICAgMikgbG9z
:::IGNsaWVudGVzIG3Ds3ZpbGVzIGRlIGxhIHYyLjk6IGFuZHJvaWQvaW9zL213ZWIK
:::IyAgIDMpIGxhIHbDrWEgc2luIGNsaWVudGVzIHdlYiBkZSBsYSB2Mi45OiBhbmRy
:::b2lkX3ZyL2FuZHJvaWQvaW9zCiMgU2kgWW91VHViZSBwaWRlIGNvbmZpcm1hY2nD
:::s24gKGJvdC80MjkpIHNlIHBhc2EgYSBsYSB2w61hIHNpZ3VpZW50ZS4gU2kKIyBl
:::bCB2aWRlbyB0aWVuZSByZXN0cmljY2nDs24gZGUgZWRhZCwgbGEgZXNjYWxlcmEg
:::c2UgY29ydGE6IG5pbmd1bmEgdsOtYQojIGFuw7NuaW1hIGxhIHBhc2EuCkVTQ0FM
:::RVJBX1ZJQVMgPSAoCiAgICAoLTEsICdsYSB2w61hIGNsw6FzaWNhIChjb21vIGxh
:::IHYyLjgpJyksCiAgICAoMCwgJ2xvcyBjbGllbnRlcyBtw7N2aWxlcyAoYW5kcm9p
:::ZC9pb3MpJyksCiAgICAoMSwgJ2xhIHbDrWEgaW50ZXJuYSBhbHRlcm5hdGl2YSAo
:::YW5kcm9pZF92ciknKSwKKQoKCmRlZiBkZXNjYXJnYV9jb25fZXNjYWxlcmEoc2Vs
:::ZiwgdXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgY29sYSk6CiAgICAiIiJ2Mi4xNTogaW50
:::ZW50YSBsYSBkZXNjYXJnYSBwb3IgbGFzIHbDrWFzIGRlIEVTQ0FMRVJBX1ZJQVMg
:::ZW4gb3JkZW4KICAgIGhhc3RhIHF1ZSB1bmEgc2FsZ2EsIHNpZW1wcmUgcGlkaWVu
:::ZG8gbGEgY2FsaWRhZCBzZWxlY2Npb25hZGEuCiAgICBEZXZ1ZWx2ZSAoYXJjaGl2
:::b3xOb25lLCBjbGFzZXxOb25lLCBtZW5zYWplKSBkb25kZSBjbGFzZSBOb25lID0K
:::ICAgIMOpeGl0bywgJ2VkYWQnID0gcmVzdHJpY2Npw7NuIGRlIGVkYWQsICdib3Qn
:::ID0gWW91VHViZSBwaWRpw7MKICAgIHZlcmlmaWNhY2nDs24gcG9yIHRvZGFzIGxh
:::cyB2w61hcywgJ290cm8nID0gZmFsbG8gbm9ybWFsLiIiIgogICAgZGVmIGxvZyht
:::LCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAg
:::ICB1bHRpbW8gPSAnJwogICAgdHJ5OgogICAgICAgIGZvciBpLCAobW9kbywgbm9t
:::YnJlKSBpbiBlbnVtZXJhdGUoRVNDQUxFUkFfVklBUyk6CiAgICAgICAgICAgIGlm
:::IGk6CiAgICAgICAgICAgICAgICB0aW1lLnNsZWVwKDMpICAgIyByZXNwaXJvIGVu
:::dHJlIHbDrWFzIChkZWphciBlbmZyaWFyIGVsIDQyOSkKICAgICAgICAgICAgX0FO
:::VElfQk9UWydjb21ibyddID0gbW9kbwogICAgICAgICAgICBzaWd1aWVudGUgPSAo
:::RVNDQUxFUkFfVklBU1tpICsgMV1bMV0KICAgICAgICAgICAgICAgICAgICAgICAg
:::IGlmIGkgKyAxIDwgbGVuKEVTQ0FMRVJBX1ZJQVMpIGVsc2UgTm9uZSkKICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nh
:::cmdhcl91bmEodXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBlbWJlYmVyLCBkZXN0aW5v
:::LCBjb2xhKQogICAgICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgUGF0aChhcmNo
:::aXZvKS5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICByZXR1cm4gYXJjaGl2
:::bywgTm9uZSwgJycKICAgICAgICAgICAgICAgIHVsdGltbyA9ICdlbCBhcmNoaXZv
:::IGZpbmFsIG5vIGFwYXJlY2nDsyBkb25kZSBzZSBlc3BlcmFiYScKICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgdWx0aW1v
:::ID0gc3RyKGUpLnN0cmlwKCkgb3IgdHlwZShlKS5fX25hbWVfXwogICAgICAgICAg
:::ICAgICAgaWYgX2VzX3Jlc3RyaWNjaW9uX2VkYWQodWx0aW1vKToKICAgICAgICAg
:::ICAgICAgICAgICByZXR1cm4gTm9uZSwgJ2VkYWQnLCB1bHRpbW8KICAgICAgICAg
:::ICAgICAgIGlmIHNpZ3VpZW50ZToKICAgICAgICAgICAgICAgICAgICBtb3Rpdm8g
:::PSAoJ1lvdVR1YmUgcGlkacOzIGNvbmZpcm1hY2nDs24nCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdCh1bHRpbW8pCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGVsc2UgJ0ZhbGzDsyBwb3IgJyArIG5v
:::bWJyZSkKICAgICAgICAgICAgICAgICAgICBsb2cobW90aXZvICsgJzsgcHJvYmFu
:::ZG8gcG9yICcgKyBzaWd1aWVudGUgKyAnLi4uJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IGlmIHNpZ3VpZW50ZToKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIHNhbGnD
:::syBwb3IgJyArIG5vbWJyZSArICc7IHByb2JhbmRvIHBvciAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICsgc2lndWllbnRlICsgJy4uLicsICdhdmlzbycpCiAgICAg
:::ICAgcmV0dXJuIE5vbmUsICgnYm90JyBpZiBfZXNfYmxvcXVlb19ib3QodWx0aW1v
:::KSBlbHNlICdvdHJvJyksIHVsdGltbwogICAgZmluYWxseToKICAgICAgICBfQU5U
:::SV9CT1RbJ2NvbWJvJ10gPSAwCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIG9wY2lvbmVz
:::CmRlZiBvcHRzX2Jhc2UoY2FycGV0YSwgY29sYSk6CiAgICBwcm9ncmVzbywgcG9z
:::dHByb2Nlc28gPSBob29rc19ndWkoY29sYSkKICAgIG8gPSB7CiAgICAgICAgJ291
:::dHRtcGwnOiBzdHIoY2FycGV0YSAvICclKHRpdGxlKXMuJShleHQpcycpLAogICAg
:::ICAgICdxdWlldCc6IFRydWUsCiAgICAgICAgJ25vX3dhcm5pbmdzJzogVHJ1ZSwK
:::ICAgICAgICAnbm9wcm9ncmVzcyc6IFRydWUsCiAgICAgICAgJ25vcGxheWxpc3Qn
:::OiBUcnVlLAogICAgICAgICdpZ25vcmVlcnJvcnMnOiBGYWxzZSwKICAgICAgICAn
:::cmV0cmllcyc6IDEwLAogICAgICAgICdmcmFnbWVudF9yZXRyaWVzJzogMTAsCiAg
:::ICAgICAgJ3NvY2tldF90aW1lb3V0JzogMzAsCiAgICAgICAgJ2NvbmN1cnJlbnRf
:::ZnJhZ21lbnRfZG93bmxvYWRzJzogNCwKICAgICAgICAnd2luZG93c2ZpbGVuYW1l
:::cyc6IFRydWUsCiAgICAgICAgJ292ZXJ3cml0ZXMnOiBGYWxzZSwKICAgICAgICAn
:::bG9nZ2VyJzogUkVHSVNUUk8sCiAgICAgICAgJ3Byb2dyZXNzX2hvb2tzJzogW3By
:::b2dyZXNvXSwKICAgICAgICAncG9zdHByb2Nlc3Nvcl9ob29rcyc6IFtwb3N0cHJv
:::Y2Vzb10sCiAgICB9CiAgICBpZiBGRk1QRUc6CiAgICAgICAgb1snZmZtcGVnX2xv
:::Y2F0aW9uJ10gPSBzdHIoRkZNUEVHLnBhcmVudCkKICAgIF9hbnRpX2JvdChvKQog
:::ICAgcmV0dXJuIG8KCgpkZWYgY29udmVydGlyX2ZmbXBlZyhjbWQsIGV0aXF1ZXRh
:::LCBjb2xhKToKICAgICIiIkVqZWN1dGEgRkZtcGVnIChsaXN0YSBkZSBhcmd1bWVu
:::dG9zLCBzaW4gc2hlbGwpIGNvbiBtYXJxdWVlLiIiIgogICAgY29sYS5wdXQoKCdw
:::cm9nJywgTm9uZSwgZXRpcXVldGEpKQoKICAgIGRlZiBsb2cobSwgdD0naW5mbycp
:::OgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgdHJ5OgogICAg
:::ICAgIHAgPSBzdWJwcm9jZXNzLnJ1bihjbWQsIHN0ZG91dD1zdWJwcm9jZXNzLlBJ
:::UEUsCiAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0ZGVycj1zdWJwcm9jZXNz
:::LlBJUEUsIHRleHQ9VHJ1ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgZW5j
:::b2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdyZXBsYWNlJykKICAgIGV4Y2VwdCBGaWxl
:::Tm90Rm91bmRFcnJvcjoKICAgICAgICBwID0gTm9uZQogICAgaWYgcCBpcyBOb25l
:::IG9yIHAucmV0dXJuY29kZSAhPSAwOgogICAgICAgIGxvZygn4pyWIEZGbXBlZyBk
:::ZXZvbHZpw7MgdW4gZXJyb3I6JywgJ2Vycm9yJykKICAgICAgICBpZiBwIGlzIG5v
:::dCBOb25lOgogICAgICAgICAgICBmb3IgbG4gaW4gKHAuc3RkZXJyIG9yICcnKS5z
:::dHJpcCgpLnNwbGl0bGluZXMoKVstNDpdOgogICAgICAgICAgICAgICAgbG9nKCcg
:::ICAnICsgbG5bOjE4MF0sICdncmlzJykKICAgICAgICBjb2xhLnB1dCgoJ3Byb2cn
:::LCAwLCAnJykpCiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICByZXR1cm4gVHJ1ZQoK
:::CmRlZiBhcmNoaXZvX2ZpbmFsKGluZm8sIGNhcnBldGEsIGV4dCk6CiAgICAiIiJM
:::b2NhbGl6YSBlbCBhcmNoaXZvIHJlc3VsdGFudGUgKHl0LWRscCBsbyByZXBvcnRh
:::OyBmYWxsYmFjazogbcOhcyBudWV2bykuIiIiCiAgICB0cnk6CiAgICAgICAgZm9y
:::IGQgaW4gKGluZm8uZ2V0KCdyZXF1ZXN0ZWRfZG93bmxvYWRzJykgb3IgW10pOgog
:::ICAgICAgICAgICBmID0gZC5nZXQoJ2ZpbGVwYXRoJykKICAgICAgICAgICAgaWYg
:::ZjoKICAgICAgICAgICAgICAgIHJldHVybiBQYXRoKGYpCiAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgIHBhc3MKICAgIGNhbmQgPSBzb3J0ZWQoY2FycGV0YS5n
:::bG9iKCcqLicgKyBleHQpLAogICAgICAgICAgICAgICAgICBrZXk9bGFtYmRhIHA6
:::IHAuc3RhdCgpLnN0X210aW1lLCByZXZlcnNlPVRydWUpCiAgICByZXR1cm4gY2Fu
:::ZFswXSBpZiBjYW5kIGVsc2UgTm9uZQoKCmRlZiBsaW1waWFyX21pbmlhdHVyYXMo
:::Y2FycGV0YSwgYXJjaGl2byk6CiAgICAiIiJCb3JyYSBtaW5pYXR1cmFzIHN1ZWx0
:::YXMgcXVlIEVtYmVkVGh1bWJuYWlsIGRlamFyYSBzaW4gaW5jcnVzdGFyLiIiIgog
:::ICAgZm9yIGV4dCBpbiAoJy53ZWJwJywgJy5qcGcnLCAnLmpwZWcnLCAnLnBuZycp
:::OgogICAgICAgIHQgPSBhcmNoaXZvLndpdGhfc3VmZml4KGV4dCkKICAgICAgICBp
:::ZiB0LmV4aXN0cygpOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0
:::LnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAg
:::ICAgICAgcGFzcwoKCmRlZiBfbWluaWF0dXJhX2J5dGVzKGNhcnBldGEsIGFyY2hp
:::dm8pOgogICAgIiIiTGVlIGxvcyBieXRlcyBkZSBsYSBtaW5pYXR1cmEgcXVlIHl0
:::LWRscCBkZWpvIGp1bnRvIGFsIGFyY2hpdm8gZmluYWwuIiIiCiAgICBpZiBub3Qg
:::YXJjaGl2bzoKICAgICAgICByZXR1cm4gTm9uZQogICAgZm9yIGV4dCBpbiAoJy5q
:::cGcnLCAnLmpwZWcnLCAnLndlYnAnLCAnLnBuZycpOgogICAgICAgIHQgPSBhcmNo
:::aXZvLndpdGhfc3VmZml4KGV4dCkKICAgICAgICBpZiB0LmV4aXN0cygpOgogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICByZXR1cm4gdC5yZWFkX2J5dGVz
:::KCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBw
:::YXNzCiAgICByZXR1cm4gTm9uZQoKCmRlZiBfZXNfanBnKGRhdG9zKToKICAgIHJl
:::dHVybiBib29sKGRhdG9zKSBhbmQgZGF0b3NbOjNdID09IGInXHhmZlx4ZDhceGZm
:::JwoKCmRlZiBfYV9qcGcoZGF0b3MpOgogICAgIiIiQ29udmllcnRlIGxvcyBieXRl
:::cyBkZSB1bmEgaW1hZ2VuICh3ZWJwL3BuZy8uLi4pIGEgSlBFRyBjb24gRkZtcGVn
:::LgoKICAgIExvcyByZXByb2R1Y3RvcmVzIGJhcmF0b3MgKHRpcG8gc2hlaWp1KSBz
:::dWVsZW4gbGVlciBzb2xvIEpQRUc6IGxhCiAgICBtaW5pYXR1cmEgZGUgWW91VHVi
:::ZSB2aWVuZSBlbiBXZWJQIHkgRW1iZWRUaHVtYm5haWwgZGUgeXQtZGxwIGxhCiAg
:::ICBjb252aWVydGUgYSBQTkcgKCJQTkcgaXMgcHJlZmVycmVkIHNpbmNlIEpQRUcg
:::aXMgbG9zc3kiKSwgYXNpIHF1ZQogICAgYXF1aSBub3MgYXNlZ3VyYW1vcyBub3Nv
:::dHJvcyBkZSBxdWUgYWNhYmUgZW4gSlBFRy4iIiIKICAgIGlmIG5vdCBkYXRvcyBv
:::ciBub3QgRkZNUEVHOgogICAgICAgIHJldHVybiBOb25lCiAgICBiYXNlID0gUGF0
:::aCh0ZW1wZmlsZS5nZXR0ZW1wZGlyKCkpIC8gKCdtdXNpa2FsYW5fY2FyYXR1bGFf
:::JWQnICUgb3MuZ2V0cGlkKCkpCiAgICBvcmlnZW4sIGRlc3Rpbm8gPSBiYXNlLndp
:::dGhfc3VmZml4KCcub3JpZycpLCBiYXNlLndpdGhfc3VmZml4KCcuanBnJykKICAg
:::IHRyeToKICAgICAgICBvcmlnZW4ud3JpdGVfYnl0ZXMoZGF0b3MpCiAgICAgICAg
:::ciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICBbc3RyKEZGTVBFRyksICct
:::eScsICctbG9nbGV2ZWwnLCAnZXJyb3InLCAnLWknLCBzdHIob3JpZ2VuKSwKICAg
:::ICAgICAgICAgICctcTp2JywgJzInLCBzdHIoZGVzdGlubyldLAogICAgICAgICAg
:::ICBzdGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5E
:::RVZOVUxMKQogICAgICAgIGlmIHIucmV0dXJuY29kZSA9PSAwIGFuZCBkZXN0aW5v
:::LmV4aXN0cygpOgogICAgICAgICAgICBqcGcgPSBkZXN0aW5vLnJlYWRfYnl0ZXMo
:::KQogICAgICAgICAgICBpZiBfZXNfanBnKGpwZyk6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4ganBnCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAg
:::IGZpbmFsbHk6CiAgICAgICAgZm9yIGYgaW4gKG9yaWdlbiwgZGVzdGlubyk6CiAg
:::ICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGYudW5saW5rKCkKICAgICAg
:::ICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICBy
:::ZXR1cm4gTm9uZQoKCmRlZiBfd21fcGljdHVyZShqcGcsIGRlc2NyaXBjaW9uPScn
:::KToKICAgICIiIkVtcGFxdWV0YSB1bm9zIGJ5dGVzIEpQRUcgZW4gZWwgYXRyaWJ1
:::dG8gV00vUGljdHVyZSBkZWwgY29udGVuZWRvcgogICAgQVNGICh0aXBvIDMgPSBw
:::b3J0YWRhIGZyb250YWwpLCBjb21vIGhhY2lhIGVsIHNjcmlwdCBhbnRpZ3VvLiIi
:::IgogICAgZGVmIHUxNihzKToKICAgICAgICByZXR1cm4gc3RyKHMpLmVuY29kZSgn
:::dXRmLTE2LWxlJykgKyBiJ1x4MDBceDAwJwoKICAgIG1pbWUgPSB1MTYoJ2ltYWdl
:::L2pwZWcnKQogICAgZGVzYyA9IHUxNihkZXNjcmlwY2lvbikKICAgIHJldHVybiAo
:::YidceDAzJyArIGxlbihtaW1lKS50b19ieXRlcyg0LCAnbGl0dGxlJykgKyBtaW1l
:::CiAgICAgICAgICAgICsgbGVuKGRlc2MpLnRvX2J5dGVzKDQsICdsaXR0bGUnKSAr
:::IGRlc2MgKyBqcGcpCgoKZGVmIF9tb292X3ByaW1lcm8ocnV0YSk6CiAgICAiIiJU
:::cnVlIHNpIGVsIGF0b21vICdtb292JyBlc3RhIEFOVEVTIHF1ZSAnbWRhdCcgZW50
:::cmUgbGFzIGNhamFzCiAgICB0b3AtbGV2ZWwgZGVsIE1QNC9NNEEgKGVsIG9yZGVu
:::ICdmYXN0c3RhcnQnIGRlIGlUdW5lcykuIFNvbG8gbGVlCiAgICBsYSBjYWJlY2Vy
:::YSAoNCBNQikgY29uIHVuIHBhc2UgZGUgdGFtYW5vczogbm8gY2FyZ2EgZWwgYXJj
:::aGl2by4iIiIKICAgIHRyeToKICAgICAgICB3aXRoIG9wZW4ocnV0YSwgJ3JiJykg
:::YXMgZmg6CiAgICAgICAgICAgIGNhYiA9IGZoLnJlYWQoNCA8PCAyMCkKICAgIGV4
:::Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBGYWxzZQogICAgcG9zLCBmaW4g
:::PSAwLCBsZW4oY2FiKQogICAgd2hpbGUgcG9zICsgOCA8PSBmaW46CiAgICAgICAg
:::dGlwbyA9IGNhYltwb3MgKyA0OnBvcyArIDhdCiAgICAgICAgaWYgdGlwbyBpbiAo
:::Yidtb292JywgYidtZGF0Jyk6CiAgICAgICAgICAgIHJldHVybiB0aXBvID09IGIn
:::bW9vdicKICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoY2FiW3Bvczpwb3Mg
:::KyA0XSwgJ2JpZycpCiAgICAgICAgaWYgc2l6ZSA9PSAxOiAgICAgICAgICAgICAg
:::ICAgICAgICAgIyBsYXJnZXNpemUgZGUgNjQgYml0cwogICAgICAgICAgICBpZiBw
:::b3MgKyAxNiA+IGZpbjoKICAgICAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAg
:::ICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoY2FiW3BvcyArIDg6cG9zICsg
:::MTZdLCAnYmlnJykKICAgICAgICAgICAgaWYgc2l6ZSA8IDE2OgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgZWxpZiBzaXplIDwgODogICAgICAg
:::ICAgICAgICAgICAgICAgIyBjYWphIHJvdGEgbyBFT0YKICAgICAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICAgICAgcG9zICs9IHNpemUKICAgIHJldHVybiBGYWxzZQoK
:::CmRlZiBfbW9vdl9hbF9wcmluY2lwaW8ocCk6CiAgICAiIiJ2Mi44OiBkZWphIGVs
:::IGF0b21vIG1vb3YgKHF1ZSBsbGV2YSBsYXMgZXRpcXVldGFzKSBhbCBQUklOQ0lQ
:::SU8KICAgIGRlbCAubTRhLCBjb21vIGhhY2UgaVR1bmVzICgnZmFzdHN0YXJ0Jyku
:::CgogICAgRkZtcGVnIGVzY3JpYmUgZWwgTTRBIGNvbiBtb292IEFMIEZJTkFMLCBk
:::ZXRyYXMgZGUgdG9kbyBlbCBhdWRpbwogICAgKG1kYXQpLiBFbCBNUDMgZGUgcmVm
:::ZXJlbmNpYSBxdWUgZWwgcmVwcm9kdWN0b3IgZGVsIHVzdWFyaW8gc2kgbGVlCiAg
:::ICBsbGV2YSBzdSBJRDN2MiBhbCBpbmljaW8gZGVsIGFyY2hpdm8sIHkgbG9zIHJl
:::cHJvZHVjdG9yZXMgYmFyYXRvcwogICAgc3VlbGVuIGJ1c2NhciBsYXMgZXRpcXVl
:::dGFzIGVzY2FuZWFuZG8gc29sbyBsYSBjYWJlY2VyYSBkZWwKICAgIGFyY2hpdm86
:::IHBvciBlc28gbW9zdHJhYmFuICd1bmtub3duJyBhdW5xdWUgZWwgTTRBIGVzdHV2
:::aWVyYQogICAgcGVyZmVjdGFtZW50ZSBldGlxdWV0YWRvIChhdG9tcyBpbHN0IGVz
:::dGFuZGFyLCB2ZXJpZmljYWRvIGVuCiAgICB2Mi43KS4gQ29uIC1tb3ZmbGFncyAr
:::ZmFzdHN0YXJ0IGVsIG1vb3YgZW50ZXJvICh5IGRlbnRybwogICAgbW9vdi51ZHRh
:::Lm1ldGEuaWxzdCBjb24gdGl0dWxvL2FydGlzdGEvYWxidW0vY292cikgcGFzYSBk
:::ZWxhbnRlCiAgICBkZWwgbWRhdCBTSU4gcmVjb2RpZmljYXIgbmFkYSAoLWMgY29w
:::eSkuIFNpIGFsZ28gZmFsbGEgc2UgZGV2dWVsdmUKICAgIEZhbHNlIHkgZWwgYXJj
:::aGl2byBxdWVkYSBjb21vIGVzdGFiYTogZXN0byBudW5jYSBkZWJlIHJvbXBlciBs
:::YQogICAgZGVzY2FyZ2EgbmkgbGFzIGV0aXF1ZXRhcyB5YSBlc2NyaXRhcy4iIiIK
:::ICAgIGlmIG5vdCBGRk1QRUcgb3IgX21vb3ZfcHJpbWVybyhwKToKICAgICAgICBy
:::ZXR1cm4gRmFsc2UKICAgIHRtcCA9IHAud2l0aF9uYW1lKHAuc3RlbSArICcuZmFz
:::dHN0YXJ0Lm00YScpCiAgICB0cnk6CiAgICAgICAgciA9IHN1YnByb2Nlc3MucnVu
:::KAogICAgICAgICAgICBbc3RyKEZGTVBFRyksICcteScsICctbG9nbGV2ZWwnLCAn
:::ZXJyb3InLCAnLWknLCBzdHIocCksCiAgICAgICAgICAgICAnLW1hcCcsICcwJywg
:::Jy1jJywgJ2NvcHknLCAnLW1vdmZsYWdzJywgJytmYXN0c3RhcnQnLAogICAgICAg
:::ICAgICAgc3RyKHRtcCldLAogICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5E
:::RVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMKQogICAgICAgIGlmIChy
:::LnJldHVybmNvZGUgPT0gMCBhbmQgdG1wLmV4aXN0cygpCiAgICAgICAgICAgICAg
:::ICBhbmQgX21vb3ZfcHJpbWVybyh0bXApCiAgICAgICAgICAgICAgICBhbmQgdG1w
:::LnN0YXQoKS5zdF9zaXplICogMTAwCiAgICAgICAgICAgICAgICA+PSBwLnN0YXQo
:::KS5zdF9zaXplICogOTApOgogICAgICAgICAgICBvcy5yZXBsYWNlKHRtcCwgcCkK
:::ICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAg
:::ICAgICAgcGFzcwogICAgZmluYWxseToKICAgICAgICB0cnk6CiAgICAgICAgICAg
:::IHRtcC51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAg
:::ICBwYXNzCiAgICByZXR1cm4gRmFsc2UKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBJRDMgZGVudHJvIGRlbCBN
:::NEEKIyB2Mi4xNjogZWwgU2hlbmp1IFlQMyBtdWVzdHJhIGJpZW4gbGFzIGV0aXF1
:::ZXRhcyBkZSBsb3MgTVAzIChJRDN2Mi40ICsKIyBVVEYtMTYgY29uIEJPTSwgdmVy
:::aWZpY2FkbyBjb24gZWwgTVAzIGRlIHJlZmVyZW5jaWEgZGUgU25hcHR1YmUpLCBw
:::ZXJvCiMgaWdub3JhIGxvcyBhdG9tb3MgTVA0IGVzdGFuZGFyIGRlbCAubTRhIChw
:::cm9iYWRvIGVuIHYyLjcgY29uIGlsc3QKIyBjb3JyZWN0b3MgeSBlbiB2Mi44IGNv
:::biBtb292IGFsIHByaW5jaXBpbzogc2VndWlhIG1vc3RyYW5kbyAndW5rbm93bicp
:::LgojIExhIHNvbHVjaW9uIHF1ZSBwaWRlIGVsIHVzdWFyaW8gZXMgZ3VhcmRhciBs
:::b3MgZGF0b3MgZGVsIE00QSBFWEFDVE8KIyBpZ3VhbCBxdWUgZW4gZWwgTVAzOiBl
:::bCBtaXNtbyB0YWcgSUQzLiBVbiBJRDMgY3J1ZG8gYW50ZXMgZGUgJ2Z0eXAnIG5v
:::CiMgdmFsZSAocHJvYmFkbzogZWwgZmlybXdhcmUgZXhpZ2UgcXVlIGVsIGFyY2hp
:::dm8gRU1QSUVDRSBjb24gdW5hIGNhamEKIyBNUDQgdmFsaWRhIHkgZGFiYSAiZXJy
:::b3IiIHNpbiByZXByb2R1Y2lyIG5hZGEpLCBhc2kgcXVlIGVsIHRhZyB2YQojIERF
:::TlRSTyBkZSB1bmEgY2FqYSAnZnJlZScgZGVsYW50ZSBkZWwgYXJjaGl2bzogZnJl
:::ZShJRDMpIC0+IGZ0eXAgLT4KIyBtb292IC0+IG1kYXQuIExhIGNhamEgJ2ZyZWUn
:::IGxhIHNhbHRhIGN1YWxxdWllciBwYXJzZXIgTVA0LCBlbCBhcmNoaXZvCiMgc2ln
:::dWUgc2llbmRvIDEwMCUgbGVnYWwsIHkgbG9zIGJ5dGVzICdJRDMnIHF1ZWRhbiBk
:::ZXNkZSBlbCBvZmZzZXQgOCwKIyBwb3Igc2kgZWwgZmlybXdhcmUgYnVzY2EgZWwg
:::dGFnIGVzY2FuZWFuZG8gbGEgY2FiZWNlcmEgY29tbyBoYWNlIGNvbgojIGxvcyBN
:::UDMuIEFsIG1vdmVyIGJ5dGVzIGFsIHByaW5jaXBpbyBoYXkgcXVlIHJlYWp1c3Rh
:::ciBsYXMgdGFibGFzCiMgc3Rjby9jbzY0IChvZmZzZXRzIGFic29sdXRvcyBkZSBs
:::b3MgY2h1bmtzIGRlIGF1ZGlvKSBvIGVsIGF1ZGlvIGRlamEKIyBkZSBlbmNvbnRy
:::YXJzZS4KX0NPTlRFTkVET1JFU19NUDQgPSAoYidtb292JywgYid0cmFrJywgYidt
:::ZGlhJywgYidtaW5mJywgYidzdGJsJykKCgpkZWYgX3BhcmNoZWFyX29mZnNldHNf
:::bXA0KGRhdG9zLCBiYXNlLCBmaW4sIGRlbHRhKToKICAgICIiIlN1bWEgYGRlbHRh
:::YCBhIGNhZGEgb2Zmc2V0IGRlIGxhcyB0YWJsYXMgc3Rjby9jbzY0IHF1ZSBjdWVs
:::Z2FuIGRlbAogICAgcmFuZ28gW2Jhc2UsIGZpbikgZGUgdW4gTVA0L000QSBlbiBt
:::ZW1vcmlhIChieXRlYXJyYXkpLiBEZXZ1ZWx2ZSBlbAogICAgbnVtZXJvIGRlIHRh
:::YmxhcyBwYXJjaGVhZGFzLiBTb2xvIGVudHJhIGVuIGxhcyBjYWphcyBjb250ZW5l
:::ZG9yCiAgICAobW9vdi90cmFrL21kaWEvbWluZi9zdGJsKTogbnVuY2EgdG9jYSBl
:::bCBtZGF0LCBkb25kZSBlbCBhdWRpbyBjcnVkbwogICAgcG9kcmlhICdwYXJlY2Vy
:::JyB1bmEgY2FqYSBwb3IgY2FzdWFsaWRhZC4iIiIKICAgIG4sIHBvcyA9IDAsIGJh
:::c2UKICAgIHdoaWxlIHBvcyArIDggPD0gZmluOgogICAgICAgIHNpemUgPSBpbnQu
:::ZnJvbV9ieXRlcyhkYXRvc1twb3M6cG9zICsgNF0sICdiaWcnKQogICAgICAgIHRp
:::cG8gPSBieXRlcyhkYXRvc1twb3MgKyA0OnBvcyArIDhdKQogICAgICAgIGlmIHNp
:::emUgPT0gMTogICAgICAgICAgICAgICAgICAgICAgICMgbGFyZ2VzaXplIGRlIDY0
:::IGJpdHMKICAgICAgICAgICAgaWYgcG9zICsgMTYgPiBmaW46CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gbgogICAgICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMo
:::ZGF0b3NbcG9zICsgODpwb3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBpZiBz
:::aXplIDwgMTY6CiAgICAgICAgICAgICAgICByZXR1cm4gbgogICAgICAgIGVsaWYg
:::c2l6ZSA8IDg6ICAgICAgICAgICAgICAgICAgICAgICMgY2FqYSByb3RhIG8gRU9G
:::CiAgICAgICAgICAgIHJldHVybiBuCiAgICAgICAgaWYgdGlwbyBpbiBfQ09OVEVO
:::RURPUkVTX01QNDoKICAgICAgICAgICAgbiArPSBfcGFyY2hlYXJfb2Zmc2V0c19t
:::cDQoZGF0b3MsIHBvcyArIDgsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIG1pbihwb3MgKyBzaXplLCBmaW4pLCBkZWx0YSkKICAgICAgICBl
:::bGlmIHRpcG8gPT0gYidzdGNvJzoKICAgICAgICAgICAgY291bnQgPSBpbnQuZnJv
:::bV9ieXRlcyhkYXRvc1twb3MgKyAxMjpwb3MgKyAxNl0sICdiaWcnKQogICAgICAg
:::ICAgICBwMiA9IHBvcyArIDE2CiAgICAgICAgICAgIGlmIGNvdW50IGFuZCBwb3Mg
:::KyAxNiArIGNvdW50ICogNCA8PSBmaW46CiAgICAgICAgICAgICAgICBmb3IgXyBp
:::biByYW5nZShjb3VudCk6CiAgICAgICAgICAgICAgICAgICAgb2ZmID0gaW50LmZy
:::b21fYnl0ZXMoZGF0b3NbcDI6cDIgKyA0XSwgJ2JpZycpICsgZGVsdGEKICAgICAg
:::ICAgICAgICAgICAgICBkYXRvc1twMjpwMiArIDRdID0gb2ZmLnRvX2J5dGVzKDQs
:::ICdiaWcnKQogICAgICAgICAgICAgICAgICAgIHAyICs9IDQKICAgICAgICAgICAg
:::ICAgIG4gKz0gMQogICAgICAgIGVsaWYgdGlwbyA9PSBiJ2NvNjQnOgogICAgICAg
:::ICAgICBjb3VudCA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3BvcyArIDEyOnBvcyAr
:::IDE2XSwgJ2JpZycpCiAgICAgICAgICAgIHAyID0gcG9zICsgMTYKICAgICAgICAg
:::ICAgaWYgY291bnQgYW5kIHBvcyArIDE2ICsgY291bnQgKiA4IDw9IGZpbjoKICAg
:::ICAgICAgICAgICAgIGZvciBfIGluIHJhbmdlKGNvdW50KToKICAgICAgICAgICAg
:::ICAgICAgICBvZmYgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twMjpwMiArIDhdLCAn
:::YmlnJykgKyBkZWx0YQogICAgICAgICAgICAgICAgICAgIGRhdG9zW3AyOnAyICsg
:::OF0gPSBvZmYudG9fYnl0ZXMoOCwgJ2JpZycpCiAgICAgICAgICAgICAgICAgICAg
:::cDIgKz0gOAogICAgICAgICAgICAgICAgbiArPSAxCiAgICAgICAgcG9zICs9IHNp
:::emUKICAgIHJldHVybiBuCgoKZGVmIF92YWxpZGFfbTRhKHJ1dGEpOgogICAgIiIi
:::VHJ1ZSBzaSBgcnV0YWAgc2lndWUgc2llbmRvIHVuIE00QSBsZWdpYmxlIGRlc3B1
:::ZXMgZGUgdG9jYXJsbzoKICAgIG11dGFnZW4gZGViZSBhYnJpcmxvIChmdHlwL21v
:::b3YgaW50YWN0b3MpIHkgRkZtcGVnIGRlbXV4ZWFyIGVsIGF1ZGlvCiAgICBlbnRl
:::cm8gY29uIC1jIGNvcHkgKHBydWViYSBxdWUgbG9zIG9mZnNldHMgc3Rjby9jbzY0
:::IGFwdW50YW4gYmllbikuCiAgICBOdW5jYSBsZXZhbnRhLiIiIgogICAgdHJ5Ogog
:::ICAgICAgIGZyb20gbXV0YWdlbi5tcDQgaW1wb3J0IE1QNAogICAgICAgIE1QNChz
:::dHIocnV0YSkpCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBG
:::YWxzZQogICAgaWYgRkZNUEVHOgogICAgICAgIHRyeToKICAgICAgICAgICAgciA9
:::IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICAgICAgW3N0cihGRk1QRUcpLCAn
:::LXYnLCAnZXJyb3InLCAnLWknLCBzdHIocnV0YSksICctbWFwJywKICAgICAgICAg
:::ICAgICAgICAnMDphJywgJy1jJywgJ2NvcHknLCAnLWYnLCAnbnVsbCcsICctJ10s
:::CiAgICAgICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRl
:::cnI9c3VicHJvY2Vzcy5ERVZOVUxMLAogICAgICAgICAgICAgICAgdGltZW91dD0x
:::MjApCiAgICAgICAgICAgIGlmIHIucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::ICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBfcXVp
:::dGFyX2ZyZWVfaWQzKHApOgogICAgIiIidjIuMTY6IHNpIGVsIC5tNGEgZW1waWV6
:::YSBjb24gTlVFU1RSQSBjYWphICdmcmVlJyBxdWUgZW52dWVsdmUgZWwKICAgIElE
:::MyAobWFyY2E6IHBheWxvYWQgYXJyYW5jYW5kbyBjb24gbG9zIGJ5dGVzICdJRDMn
:::KSwgbGEgcXVpdGEgeSByZXN0YQogICAgc3UgdGFtYW5vIGEgbGFzIHRhYmxhcyBz
:::dGNvL2NvNjQuIEFzaSByZWV0aXF1ZXRhciB1biBhcmNoaXZvIG5vCiAgICBhY3Vt
:::dWxhIGNhamFzLiBEZXZ1ZWx2ZSBUcnVlIHNpIHNlIHF1aXRvIGFsZ287IHNpIGN1
:::YWxxdWllciBwYXNvCiAgICBmYWxsYSBkZWphIGVsIGFyY2hpdm8gdGFsIGN1YWwg
:::KGNvbiBzdSBJRDMgdmllam8sIHF1ZSBzaWd1ZSBzaWVuZG8KICAgIHZhbGlkbyku
:::IiIiCiAgICB0cnk6CiAgICAgICAgZGF0b3MgPSBieXRlYXJyYXkocC5yZWFkX2J5
:::dGVzKCkpCiAgICAgICAgaWYgbGVuKGRhdG9zKSA8IDI0OgogICAgICAgICAgICBy
:::ZXR1cm4gRmFsc2UKICAgICAgICBpZiBieXRlcyhkYXRvc1s0OjhdKSAhPSBiJ2Zy
:::ZWUnIG9yIGJ5dGVzKGRhdG9zWzg6MTFdKSAhPSBiJ0lEMyc6CiAgICAgICAgICAg
:::IHJldHVybiBGYWxzZQogICAgICAgIHRhbSA9IGludC5mcm9tX2J5dGVzKGRhdG9z
:::Wzo0XSwgJ2JpZycpCiAgICAgICAgaWYgdGFtIDwgMTggb3IgdGFtID4gbGVuKGRh
:::dG9zKSAtIDg6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHJlc3Rv
:::ID0gYnl0ZWFycmF5KGRhdG9zW3RhbTpdKQogICAgICAgIF9wYXJjaGVhcl9vZmZz
:::ZXRzX21wNChyZXN0bywgMCwgbGVuKHJlc3RvKSwgLXRhbSkKICAgICAgICB0bXAg
:::PSBwLndpdGhfbmFtZShwLnN0ZW0gKyAnLnNpbmlkMy5tNGEnKQogICAgICAgIHRt
:::cC53cml0ZV9ieXRlcyhieXRlcyhyZXN0bykpCiAgICAgICAgaWYgX3ZhbGlkYV9t
:::NGEodG1wKToKICAgICAgICAgICAgb3MucmVwbGFjZSh0bXAsIHApCiAgICAgICAg
:::ICAgIHJldHVybiBUcnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICB0bXAudW5s
:::aW5rKCkKICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgcGFzcwog
:::ICAgICAgIHJldHVybiBGYWxzZQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICByZXR1cm4gRmFsc2UKCgpkZWYgX2lkM19ieXRlc19jb21vX21wMyh0aXR1bG8s
:::IGFydGlzdGEsIGFsYnVtLCBmZWNoYSwgZHVyLCB1cmwsIHBvcnRhZGEpOgogICAg
:::IiIidjIuMTY6IHNlcmlhbGl6YSB1biB0YWcgSUQzdjIuNCBJREVOVElDTyBhbCBx
:::dWUgbGxldmFuIGxvcyBNUDMKICAgIChtaXNtb3MgZnJhbWVzIFRJVDIvVFBFMS9U
:::UEUyL1RBTEIvVERSQy9UTEVOL0NPTU0vQVBJQywgZW5jb2Rpbmc9MQogICAgVVRG
:::LTE2IGNvbiBCT00sIEFQSUMgY29uIG1pbWUgJ2ltYWdlL2pwZycsIHRpcG8gMyA9
:::IENPVkVSX0ZST05UIHkKICAgIGRlc2MgJ2F0dGFjaGVkIHBpY3R1cmUnLCBKUEVH
:::IHJlYWwpIHkgZGV2dWVsdmUgU09MTyBzdXMgYnl0ZXMKICAgIGV4YWN0b3MgKGNh
:::YmVjZXJhIGRlIDEwICsgcGF5bG9hZCksIGxpc3RvcyBwYXJhIGluY3J1c3RhciBl
:::biBlbAogICAgLm00YS4gU2luIGRhdG9zIHN1ZmljaWVudGVzIGRldnVlbHZlIE5v
:::bmUuIiIiCiAgICBmcm9tIG11dGFnZW4uaWQzIGltcG9ydCAoQVBJQywgQ09NTSwg
:::SUQzLCBUQUxCLCBURFJDLCBUSVQyLCBUTEVOLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIFRQRTEsIFRQRTIpCiAgICB0cnk6CiAgICAgICAgdGFncyA9IElE
:::MygpCiAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICB0YWdzLnNldGFsbCgn
:::VElUMicsIFtUSVQyKGVuY29kaW5nPTEsIHRleHQ9W3RpdHVsb10pXSkKICAgICAg
:::ICBpZiBhcnRpc3RhOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnVFBFMScsIFtU
:::UEUxKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgIHRh
:::Z3Muc2V0YWxsKCdUUEUyJywgW1RQRTIoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0
:::YV0pXSkKICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgdGFncy5zZXRhbGwo
:::J1RBTEInLCBbVEFMQihlbmNvZGluZz0xLCB0ZXh0PVthbGJ1bV0pXSkKICAgICAg
:::ICBpZiBmZWNoYToKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1REUkMnLCBbVERS
:::QyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAgICBpZiBkdXI6CiAg
:::ICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUTEVO
:::JywgW1RMRU4oZW5jb2Rpbmc9MCwgdGV4dD1bCiAgICAgICAgICAgICAgICAgICAg
:::c3RyKGludChmbG9hdChkdXIpICogMTAwMCkpXSldKQogICAgICAgICAgICBleGNl
:::cHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICBwYXNz
:::CiAgICAgICAgaWYgdXJsOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnQ09NTScs
:::IFtDT01NKGVuY29kaW5nPTEsIGxhbmc9J2VuZycsIGRlc2M9JycsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1bdXJsXSldKQogICAg
:::ICAgIGRhdG9zID0gcG9ydGFkYQogICAgICAgIGlmIGRhdG9zIGFuZCBub3QgX2Vz
:::X2pwZyhkYXRvcyk6CiAgICAgICAgICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQog
:::ICAgICAgIGlmIGRhdG9zOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnQVBJQycs
:::IFtBUElDKGVuY29kaW5nPTEsIG1pbWU9J2ltYWdlL2pwZycsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hl
:::ZCBwaWN0dXJlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBkYXRhPWRhdG9zKV0pCiAgICAgICAgaWYgbm90IGxpc3QodGFncy5rZXlzKCkp
:::OgogICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgIHRtcCA9IFBhdGgodGVt
:::cGZpbGUuZ2V0dGVtcGRpcigpKSAvICgKICAgICAgICAgICAgJ211c2lrYWxhbl9p
:::ZDNfJWQubXAzJyAlIG9zLmdldHBpZCgpKQogICAgICAgIHRyeToKICAgICAgICAg
:::ICAgdGFncy5zYXZlKHN0cih0bXApLCB2MT0wLCB2Ml92ZXJzaW9uPTQpCiAgICAg
:::ICAgICAgIGRhdGEgPSB0bXAucmVhZF9ieXRlcygpCiAgICAgICAgICAgIGlmIGRh
:::dGFbOjNdICE9IGInSUQzJzoKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAg
:::ICAgICAgICAgIGIgPSBkYXRhWzY6MTBdICAgICAgICAgICMgdGFtYW5vIHN5bmNz
:::YWZlICg3IGJpdHMgcG9yIGJ5dGUpCiAgICAgICAgICAgIHRhbSA9ICgoKGJbMF0g
:::JiAweDdGKSA8PCAyMSkgfCAoKGJbMV0gJiAweDdGKSA8PCAxNCkKICAgICAgICAg
:::ICAgICAgICAgIHwgKChiWzJdICYgMHg3RikgPDwgNykgfCAoYlszXSAmIDB4N0Yp
:::KQogICAgICAgICAgICBpZiB0YW0gPD0gMCBvciAxMCArIHRhbSA+IGxlbihkYXRh
:::KToKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIHJldHVy
:::biBkYXRhWzoxMCArIHRhbV0KICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICAgICAgZXhj
:::ZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgIHJldHVybiBOb25lCgoKZGVmIF9hbnRlcG9uZXJfaWQz
:::X200YShwLCBibG9xdWUpOgogICAgIiIidjIuMTY6IGFudGVwb25lIGFsIC5tNGEg
:::bGEgY2FqYSAnZnJlZScgY29uIGVsIElEMyBkZW50cm8sCiAgICByZWFqdXN0YW5k
:::byBhbnRlcyBsYXMgdGFibGFzIHN0Y28vY282NCAoK3RhbWFubyBkZSBsYSBjYWph
:::KS4gRWwKICAgIHJlc3VsdGFkbyBzZSB2YWxpZGEgKG11dGFnZW4gKyBkZW11eCBk
:::ZSBGRm1wZWcpIEFOVEVTIGRlIHJlZW1wbGF6YXIKICAgIGVsIGFyY2hpdm86IHNp
:::IGFsZ28gZmFsbGEsIGVsIC5tNGEgcXVlZGEgY29tbyBlc3RhYmEgKGNvbiBzdXMK
:::ICAgIGF0b21vcyBpbHN0KSB5IG51bmNhIHNlIHJvbXBlIGxhIGRlc2NhcmdhLiBU
:::cnVlIHNpIHNlIGVzY3JpYmlvLiIiIgogICAgaWYgbm90IGJsb3F1ZToKICAgICAg
:::ICByZXR1cm4gRmFsc2UKICAgIHRyeToKICAgICAgICBjYWphID0gKGxlbihibG9x
:::dWUpICsgOCkudG9fYnl0ZXMoNCwgJ2JpZycpICsgYidmcmVlJyArIGJsb3F1ZQog
:::ICAgICAgIGRhdG9zID0gYnl0ZWFycmF5KHAucmVhZF9ieXRlcygpKQogICAgICAg
:::IGlmIGxlbihkYXRvcykgPCAzMiBvciBieXRlcyhkYXRvc1s0OjhdKSAhPSBiJ2Z0
:::eXAnOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICBpZiBfcGFyY2hl
:::YXJfb2Zmc2V0c19tcDQoZGF0b3MsIDAsIGxlbihkYXRvcyksIGxlbihjYWphKSkg
:::PD0gMDoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgdG1wID0gcC53
:::aXRoX25hbWUocC5zdGVtICsgJy5jb25pZDMubTRhJykKICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgIHRtcC53cml0ZV9ieXRlcyhieXRlcyhjYWphKSArIGJ5dGVzKGRh
:::dG9zKSkKICAgICAgICAgICAgaWYgX3ZhbGlkYV9tNGEodG1wKToKICAgICAgICAg
:::ICAgICAgIG9zLnJlcGxhY2UodG1wLCBwKQogICAgICAgICAgICAgICAgcmV0dXJu
:::IFRydWUKICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6
:::CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCiMgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLSBldGlxdWV0YXMKZGVmIF9hcnRpc3RhX2xpbXBpbyhpbmZvKToK
:::ICAgICIiIk5vbWJyZSBkZWwgYXJ0aXN0YSBsZWdpYmxlIHBhcmEgcmVwcm9kdWN0
:::b3Jlcy4KCiAgICBMb3MgY2FuYWxlcyBhdXRvbWF0aWNvcyBkZSBtdXNpY2EgZGUg
:::WW91VHViZSBzZSBsbGFtYW4gJ1ggLSBUb3BpYyc7CiAgICBlc2Ugc3VmaWpvIHNv
:::YnJhIGN1YW5kbyBzZSB2ZSBlbiBsYSBwYW50YWxsYSBkZSB1biByZXByb2R1Y3Rv
:::ci4iIiIKICAgIGEgPSAoaW5mby5nZXQoJ2FydGlzdCcpIG9yIGluZm8uZ2V0KCdj
:::cmVhdG9yJykKICAgICAgICAgb3IgaW5mby5nZXQoJ3VwbG9hZGVyJykgb3IgaW5m
:::by5nZXQoJ2NoYW5uZWwnKSBvciAnJykKICAgIGEgPSBzdHIoYSkuc3RyaXAoKQog
:::ICAgYSA9IHJlLnN1YihyJ1xzKi1ccypUb3BpY1xzKiQnLCAnJywgYSwgZmxhZ3M9
:::cmUuSSkuc3RyaXAoKQogICAgcmV0dXJuIGEKCgpkZWYgX2FsYnVtX2RlKGluZm8p
:::OgogICAgIiIiQWxidW0gcGFyYSBlbCBhcmNoaXZvIGZpbmFsLgoKICAgIHl0LWRs
:::cCBzb2xvIGVzY3JpYmUgYWxidW0gc2kgZWwgcHJvcGlvIHZpZGVvIGxvIHRyYWUg
:::KGNhc2kgbnVuY2EpOgogICAgcG9yIGVzbyBsb3MgcmVwcm9kdWN0b3JlcyBtb3N0
:::cmFiYW4gJ2FsYnVtIGRlc2Nvbm9jaWRvJy4gT3JkZW4gZGUKICAgIHByZWZlcmVu
:::Y2lhOiBhbGJ1bSByZWFsIC0+IG5vbWJyZSBkZSBsYSBwbGF5bGlzdCAtPiBhcnRp
:::c3RhLiIiIgogICAgZm9yIGNsYXZlIGluICgnYWxidW0nLCAncGxheWxpc3RfdGl0
:::bGUnKToKICAgICAgICB2ID0gc3RyKGluZm8uZ2V0KGNsYXZlKSBvciAnJykuc3Ry
:::aXAoKQogICAgICAgIGlmIHY6CiAgICAgICAgICAgIHJldHVybiB2CiAgICByZXR1
:::cm4gX2FydGlzdGFfbGltcGlvKGluZm8pIG9yICdZb3VUdWJlJwoKCmRlZiBhcGxp
:::Y2FyX3RhZ3MoaW5mbywgYXJjaGl2bywgbG9nPU5vbmUsIGNhcmF0dWxhPU5vbmUp
:::OgogICAgIiIiRXNjcmliZSBjb24gbXV0YWdlbiBsYXMgZXRpcXVldGFzIGRlbCBh
:::cmNoaXZvIGZpbmFsLgoKICAgIEdhcmFudGl6YSBxdWUgVE9ET1MgbG9zIHJlcHJv
:::ZHVjdG9yZXMgbXVlc3RyZW4gYXJ0aXN0YSB5IGFsYnVtLAogICAgYXVucXVlIEZG
:::bXBlZ01ldGFkYXRhIGRlIHl0LWRscCBubyBsb3MgaGF5YSBlc2NyaXRvLiBDYWRh
:::IGZvcm1hdG8KICAgIGNvbiBTVSBmb3JtYSBlc3RhbmRhcjoKICAgICAgwrcgTVAz
:::OiBJRDN2Mi40IGNvbiB0ZXh0b3MgVVRGLTE2IChlbmNvZGluZz0xKSB5IEFQSUMo
:::bWltZQogICAgICAgICdpbWFnZS9qcGcnLCB0aXBvIDMsIGRlc2MgJ2F0dGFjaGVk
:::IHBpY3R1cmUnKSwgY2FsY2FkbyBkZWwKICAgICAgICBNUDMgZGUgcmVmZXJlbmNp
:::YSBxdWUgZWwgcmVwcm9kdWN0b3IgZGVsIHVzdWFyaW8gbXVlc3RyYQogICAgICAg
:::IGJpZW4uIEVsIHBhc2UgYW50aWd1byB1c2FiYSBlbmNvZGluZz0zIChVVEYtOCkg
:::ZGVudHJvIGRlIHVuCiAgICAgICAgdGFnIHYyLjM6IGZ1ZXJhIGRlIGVzcGVjaWZp
:::Y2FjaW9uLCB5IGxvcyByZXByb2R1Y3RvcmVzCiAgICAgICAgYmFyYXRvcyBkZXNj
:::YXJ0YWJhbiBsYSBldGlxdWV0YSBFTlRFUkEgKG5pIGFydGlzdGEsIG5pCiAgICAg
:::ICAgYWxidW0sIG5pIHBvcnRhZGEpLgogICAgICDCtyBNNEE6IGF0b21vcyBNUDQg
:::ZXN0YW5kYXIgKMKpbmFtL8KpQVJUL2FBUlQvwqlhbGIvwqlkYXkvwqljbXQpIHkK
:::ICAgICAgICBjb3ZyIGVuIEpQRUcsIGNvbW8gaVR1bmVzOyBhZGVtYXMgKHYyLjgp
:::IGVsIGF0b21vIG1vb3YgcXVlZGEKICAgICAgICBBTCBQUklOQ0lQSU8gZGVsIGFy
:::Y2hpdm8gKGZhc3RzdGFydCk6IGZmbXBlZyBsbyBlc2NyaWJlIGFsCiAgICAgICAg
:::ZmluYWwgeSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9zIHNvbG8gZXNjYW5lYW4g
:::bGEgY2FiZWNlcmEsCiAgICAgICAgcG9yIGVzbyBtb3N0cmFiYW4gJ3Vua25vd24n
:::IGF1bnF1ZSBsYXMgZXRpcXVldGFzIGVzdHV2aWVyYW4uCiAgICAgICAgWSBkZXNk
:::ZSBsYSB2Mi4xNiBUQU1CSUVOIGVsIG1pc21vIHRhZyBJRDN2Mi40IHF1ZSBsbGV2
:::YW4gbG9zCiAgICAgICAgTVAzICh0ZXh0b3MgVVRGLTE2IGNvbiBCT00gKyBBUElD
:::IEpQRUcpIGRlbnRybyBkZSB1bmEgY2FqYQogICAgICAgICdmcmVlJyBkZWxhbnRl
:::IGRlIHRvZG8gKGZyZWUgLT4gZnR5cCAtPiBtb292IC0+IG1kYXQpLCBjb24gbG9z
:::CiAgICAgICAgb2Zmc2V0cyBzdGNvL2NvNjQgcmVhanVzdGFkb3M6IGVsIFNoZW5q
:::dSBpZ25vcmEgbG9zIGF0b21vcyBNUDQKICAgICAgICBwZXJvIGxlZSBlbCBJRDMg
:::Y29tbyBlbiBsb3MgTVAzIHF1ZSBzaSBtdWVzdHJhLiBMYSBjYWphIHNlCiAgICAg
:::ICAgdmFsaWRhIChtdXRhZ2VuICsgZGVtdXggZGUgRkZtcGVnKSBhbnRlcyBkZSBy
:::ZWVtcGxhemFyOyBzaQogICAgICAgIGFsZ28gZmFsbGEgZWwgYXJjaGl2byBxdWVk
:::YSBzb2xvIGNvbiBsb3MgYXRvbW9zIGlsc3QuCiAgICAgIMK3IFdBVjogSUQzIGRl
:::bnRybyBkZWwgUklGRiAobXV0YWdlbi53YXZlKSwgaWd1YWwgcXVlIGVsIE1QMywK
:::ICAgICAgICBtYXMgQVBJQyBjb24gbGEgY2FyYXR1bGEgKG51ZXZvIGVuIHYyLjcp
:::LgogICAgICDCtyBGTEFDOiBWb3JiaXMgY29tbWVudHMgKyBQaWN0dXJlIGVuIEpQ
:::RUcuCiAgICAgIMK3IFdNQTogQVNGIFRpdGxlL0F1dGhvci9XTS9BbGJ1bVRpdGxl
:::L1dNL0F1dGhvclVSTCArIFdNL1BpY3R1cmUuCiAgICAgIMK3IGxhIGNhcmF0dWxh
:::IFNJRU1QUkUgYWNhYmEgZW4gSlBFRyB5IHNlIGVzY3JpYmUgQVFVSSBjb24KICAg
:::ICAgICBtdXRhZ2VuOiBkZXNkZSB2Mi43IEVtYmVkVGh1bWJuYWlsIHlhIG5vIHRv
:::Y2EgbGEgY2FyYXR1bGEKICAgICAgICAoc3UgbWV0b2RvIGNhbWJpYSBlbnRyZSB2
:::ZXJzaW9uZXMgZGUgeXQtZGxwIHkgYWxndW5hCiAgICAgICAgY29udmVyc2lvbiBz
:::dXlhIGRlamFiYSBQTkcvV2ViUCBxdWUgbG9zIHJlcHJvZHVjdG9yZXMKICAgICAg
:::ICBiYXJhdG9zIG5vIGxlZW4pOwogICAgICDCtyBlbCBjb21lbnRhcmlvIGd1YXJk
:::YSBsYSBVUkwgZGVsIHZpZGVvIChjb21vIGVsIHNjcmlwdCBhbnRpZ3VvKS4KICAg
:::IGBjYXJhdHVsYWAgc29uIGxvcyBieXRlcyBkZSBsYSBtaW5pYXR1cmEgZGVzY2Fy
:::Z2FkYSAob3BjaW9uYWwpLiIiIgogICAgdHJ5OgogICAgICAgIHAgPSBQYXRoKGFy
:::Y2hpdm8pCiAgICAgICAgaWYgbm90IHAuZXhpc3RzKCk6CiAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgIGFydGlzdGEgPSBfYXJ0aXN0YV9saW1waW8oaW5mbykKICAg
:::ICAgICBhbGJ1bSA9IF9hbGJ1bV9kZShpbmZvKQogICAgICAgIHRpdHVsbyA9IHN0
:::cihpbmZvLmdldCgndHJhY2snKSBvciBpbmZvLmdldCgndGl0bGUnKSBvciAnJyku
:::c3RyaXAoKQogICAgICAgIGZlY2hhID0gc3RyKGluZm8uZ2V0KCdyZWxlYXNlX3ll
:::YXInKSBvciAnJykKICAgICAgICBpZiBub3QgZmVjaGE6CiAgICAgICAgICAgIGZl
:::Y2hhID0gc3RyKGluZm8uZ2V0KCd1cGxvYWRfZGF0ZScpIG9yICcnKQogICAgICAg
:::ICAgICBpZiBsZW4oZmVjaGEpID09IDggYW5kIGZlY2hhLmlzZGlnaXQoKToKICAg
:::ICAgICAgICAgICAgIGZlY2hhID0gZmVjaGFbOjRdCiAgICAgICAgdXJsID0gc3Ry
:::KGluZm8uZ2V0KCd3ZWJwYWdlX3VybCcpIG9yICcnKS5zdHJpcCgpCiAgICAgICAg
:::aWYgY2FyYXR1bGEgYW5kIG5vdCBfZXNfanBnKGNhcmF0dWxhKToKICAgICAgICAg
:::ICAgY2FyYXR1bGEgPSBfYV9qcGcoY2FyYXR1bGEpCiAgICAgICAgZXh0ID0gcC5z
:::dWZmaXgubG93ZXIoKQogICAgICAgIGlmIGV4dCA9PSAnLm00YSc6CiAgICAgICAg
:::ICAgICMgdjIuMTY6IHNpIGVsIGFyY2hpdm8geWEgbGxldmEgbGEgY2FqYSBmcmVl
:::KElEMykgZGUgdW5hCiAgICAgICAgICAgICMgZXRpcXVldGFkYSBhbnRlcmlvciwg
:::c2UgcXVpdGEgcHJpbWVybyAocmVzdGF1cmFuZG8gb2Zmc2V0cykKICAgICAgICAg
:::ICAgIyBwYXJhIG5vIGFjdW11bGFyIGNhamFzIGFsIHJlZXRpcXVldGFyLgogICAg
:::ICAgICAgICBfcXVpdGFyX2ZyZWVfaWQzKHApCiAgICAgICAgICAgICMgdjIuODog
:::QU5URVMgZGUgZXRpcXVldGFyLCBtb292ICh0aXR1bG8vYXJ0aXN0YS9hbGJ1bS9j
:::b3ZyKQogICAgICAgICAgICAjIGFsIHByaW5jaXBpbyBkZWwgYXJjaGl2bzsgbXV0
:::YWdlbiBjb25zZXJ2YSBlc2Ugb3JkZW4uCiAgICAgICAgICAgIGlmIF9tb292X2Fs
:::X3ByaW5jaXBpbyhwKSBhbmQgbG9nOgogICAgICAgICAgICAgICAgbG9nKCdNNEEg
:::cmVvcmRlbmFkbzogZXRpcXVldGFzIGFsIGluaWNpbyAoZmFzdHN0YXJ0LCAnCiAg
:::ICAgICAgICAgICAgICAgICAgJ2NvbW8gaVR1bmVzKScsICdncmlzJykKICAgICAg
:::ICAgICAgZnJvbSBtdXRhZ2VuLm1wNCBpbXBvcnQgTVA0LCBNUDRDb3ZlcgogICAg
:::ICAgICAgICBtID0gTVA0KHN0cihwKSkKICAgICAgICAgICAgaWYgdGl0dWxvOgog
:::ICAgICAgICAgICAgICAgbVsnXHhhOW5hbSddID0gW3RpdHVsb10KICAgICAgICAg
:::ICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAgIG1bJ1x4YTlBUlQnXSA9IFth
:::cnRpc3RhXQogICAgICAgICAgICAgICAgbVsnYUFSVCddID0gW2FydGlzdGFdCiAg
:::ICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAgICAgICAgbVsnXHhhOWFsYidd
:::ID0gW2FsYnVtXQogICAgICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAg
:::IG1bJ1x4YTlkYXknXSA9IFtmZWNoYV0KICAgICAgICAgICAgaWYgdXJsOgogICAg
:::ICAgICAgICAgICAgbVsnXHhhOWNtdCddID0gW3VybF0KICAgICAgICAgICAgIyAt
:::LSBjYXJhdHVsYTogZGVzZGUgdjIuNyBsYSBlc2NyaWJlIFNJRU1QUkUgZXN0ZSBw
:::YXNlIGNvbgogICAgICAgICAgICAjICAgIG11dGFnZW4gKEVtYmVkVGh1bWJuYWls
:::IHlhIG5vIHBhcnRpY2lwYSkuIEF0b21vCiAgICAgICAgICAgICMgICAgZXN0YW5k
:::YXIgJ2NvdnInIChzaW4gZWwgcHJlZmlqbyAoYykpOyBlbiBtdXRhZ2VuCiAgICAg
:::ICAgICAgICMgICAgbW9kZXJubyBlc2NyaWJpciAnXHhhOWNvdnInIGxhbnphIFR5
:::cGVFcnJvci4KICAgICAgICAgICAgdmllamFzID0gbS5nZXQoJ2NvdnInKSBvciBt
:::LmdldCgnXHhhOWNvdnInKSBvciBbXQogICAgICAgICAgICBwb3J0YWRhX2ZpbmFs
:::ID0gTm9uZQogICAgICAgICAgICBpZiBub3QgdmllamFzOgogICAgICAgICAgICAg
:::ICAgaWYgY2FyYXR1bGE6CiAgICAgICAgICAgICAgICAgICAgbVsnY292ciddID0g
:::W01QNENvdmVyKGNhcmF0dWxhLCBNUDRDb3Zlci5GT1JNQVRfSlBFRyldCiAgICAg
:::ICAgICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9IGNhcmF0dWxhCiAgICAgICAg
:::ICAgIGVsaWYgYWxsKGMuaW1hZ2Vmb3JtYXQgIT0gTVA0Q292ZXIuRk9STUFUX0pQ
:::RUcKICAgICAgICAgICAgICAgICAgICAgZm9yIGMgaW4gdmllamFzKToKICAgICAg
:::ICAgICAgICAgIG51ZXZhID0gX2FfanBnKGJ5dGVzKHZpZWphc1swXSkpIG9yIGNh
:::cmF0dWxhCiAgICAgICAgICAgICAgICBpZiBudWV2YToKICAgICAgICAgICAgICAg
:::ICAgICBtWydjb3ZyJ10gPSBbTVA0Q292ZXIobnVldmEsIE1QNENvdmVyLkZPUk1B
:::VF9KUEVHKV0KICAgICAgICAgICAgICAgICAgICBtLnBvcCgnXHhhOWNvdnInLCBO
:::b25lKQogICAgICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBudWV2YQog
:::ICAgICAgICAgICBlbGlmIG0uZ2V0KCdceGE5Y292cicpOgogICAgICAgICAgICAg
:::ICAgbVsnY292ciddID0gdmllamFzCiAgICAgICAgICAgICAgICBtLnBvcCgnXHhh
:::OWNvdnInLCBOb25lKQogICAgICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9IGJ5
:::dGVzKHZpZWphc1swXSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IHBvcnRhZGFfZmluYWwgPSBieXRlcyh2aWVqYXNbMF0pCiAgICAgICAgICAgIG0u
:::c2F2ZSgpCiAgICAgICAgICAgICMgLS0gdjIuMTY6IGVsIFNoZW5qdSBpZ25vcmEg
:::bG9zIGF0b21vcyBpbHN0IGRlbCBNNEEgKHByb2JhZG8KICAgICAgICAgICAgIyAg
:::ICBlbiB2Mi43IGNvbiBpbHN0IGNvcnJlY3RvcyB5IGVuIHYyLjggY29uIGZhc3Rz
:::dGFydCkgcGVybwogICAgICAgICAgICAjICAgIGxlZSBlbCBJRDMgZGUgbG9zIE1Q
:::My4gU2UgZ3VhcmRhbiBsb3MgZGF0b3MgRVhBQ1RPIGlndWFsCiAgICAgICAgICAg
:::ICMgICAgcXVlIGVuIGVsIE1QMzogZWwgbWlzbW8gdGFnIElEM3YyLjQgKFVURi0x
:::NiBjb24gQk9NICsKICAgICAgICAgICAgIyAgICBBUElDIEpQRUcpIGRlbnRybyBk
:::ZSB1bmEgY2FqYSAnZnJlZScgZGVsYW50ZSBkZWwgYXJjaGl2bwogICAgICAgICAg
:::ICAjICAgIChmcmVlIC0+IGZ0eXAgLT4gbW9vdiAtPiBtZGF0KSwgY29uIGxvcyBv
:::ZmZzZXRzCiAgICAgICAgICAgICMgICAgc3Rjby9jbzY0IHJlYWp1c3RhZG9zLiBV
:::biBJRDMgY3J1ZG8gYW50ZXMgZGUgZnR5cCBkYWJhCiAgICAgICAgICAgICMgICAg
:::ImVycm9yIiBlbiBlbCBmaXJtd2FyZTsgbGEgY2FqYSAnZnJlZScgZXMgMTAwJSBs
:::ZWdhbCB5CiAgICAgICAgICAgICMgICAgY3VhbHF1aWVyIHBhcnNlciBsYSBzYWx0
:::YS4gU2kgbGEgdmFsaWRhY2lvbiBmYWxsYSwgZWwKICAgICAgICAgICAgIyAgICBh
:::cmNoaXZvIHF1ZWRhIHNvbG8gY29uIGxvcyBhdG9tb3MgaWxzdDogbnVuY2Egc2Ug
:::cm9tcGUuCiAgICAgICAgICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAg
:::ICAgICAgICAgIGJsb3F1ZSA9IF9pZDNfYnl0ZXNfY29tb19tcDModGl0dWxvLCBh
:::cnRpc3RhLCBhbGJ1bSwgZmVjaGEsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgZHVyLCB1cmwsIHBvcnRhZGFfZmluYWwpCiAgICAgICAg
:::ICAgIGlmIGJsb3F1ZSBhbmQgX2FudGVwb25lcl9pZDNfbTRhKHAsIGJsb3F1ZSkg
:::YW5kIGxvZzoKICAgICAgICAgICAgICAgIGxvZygnRXRpcXVldGFzIElEMyAobGFz
:::IG1pc21hcyBkZWwgTVAzKSBhw7FhZGlkYXMgYWwgJwogICAgICAgICAgICAgICAg
:::ICAgICdpbmljaW8gZGVsIE00QScsICdncmlzJykKICAgICAgICBlbGlmIGV4dCA9
:::PSAnLm1wMyc6CiAgICAgICAgICAgICMgRm9ybWF0byBFWEFDVE8gZGVsIE1QMyBk
:::ZSByZWZlcmVuY2lhIChTbmFwdHViZSwgZXNjcml0byBwb3IKICAgICAgICAgICAg
:::IyBGRm1wZWcvTGF2ZikgcXVlIGVsIHJlcHJvZHVjdG9yIGRlbCB1c3VhcmlvIFNJ
:::IG11ZXN0cmE6CiAgICAgICAgICAgICMgICBJRDN2Mi40LjAgKyBUSVQyL1RQRTEv
:::VEFMQi9BUElDIGVuIGVuY29kaW5nPTEgKFVURi0xNiBjb24KICAgICAgICAgICAg
:::IyAgIEJPTSkgKyBBUElDKG1pbWUgJ2ltYWdlL2pwZycsIHRpcG8gMyA9IENPVkVS
:::X0ZST05ULCBkZXNjCiAgICAgICAgICAgICMgICAnYXR0YWNoZWQgcGljdHVyZScs
:::IEpQRUcgcmVhbCkuIEVsIHBhc2UgYW50ZXJpb3IgZXNjcmliaWEKICAgICAgICAg
:::ICAgIyAgIGVuY29kaW5nPTMgKFVURi04KSBkZW50cm8gZGUgdW4gdGFnIHYyLjM6
:::IGZ1ZXJhIGRlCiAgICAgICAgICAgICMgICBlc3BlY2lmaWNhY2lvbiwgeSBsb3Mg
:::cmVwcm9kdWN0b3JlcyBiYXJhdG9zIGRlc2NhcnRhYmFuCiAgICAgICAgICAgICMg
:::ICBsYSBldGlxdWV0YSBlbnRlcmEgKG5pIGFydGlzdGEsIG5pIGFsYnVtLCBuaSBw
:::b3J0YWRhKS4KICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmlkMyBpbXBvcnQgKEFQ
:::SUMsIENPTU0sIElEMywgVEFMQiwgVERSQywgVElUMiwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIFRMRU4sIFRQRTEsIFRQRTIpCiAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgIHRhZ3MgPSBJRDMoc3RyKHApKQogICAg
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgdGFncyA9
:::IElEMygpCiAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIHRh
:::Z3Muc2V0YWxsKCdUSVQyJywgW1RJVDIoZW5jb2Rpbmc9MSwgdGV4dD1bdGl0dWxv
:::XSldKQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICAgICAgdGFn
:::cy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3Rh
:::XSldKQogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTInLCBbVFBFMihl
:::bmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICBpZiBhbGJ1
:::bToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUQUxCJywgW1RBTEIoZW5j
:::b2Rpbmc9MSwgdGV4dD1bYWxidW1dKV0pCiAgICAgICAgICAgIGlmIGZlY2hhOgog
:::ICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGlu
:::Zz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAgICAgICAgZHVyID0gaW5mby5nZXQo
:::J2R1cmF0aW9uJykKICAgICAgICAgICAgaWYgZHVyOgogICAgICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUTEVOJywgW1RM
:::RU4oZW5jb2Rpbmc9MCwgdGV4dD1bCiAgICAgICAgICAgICAgICAgICAgICAgIHN0
:::cihpbnQoZmxvYXQoZHVyKSAqIDEwMDApKV0pXSkKICAgICAgICAgICAgICAgIGV4
:::Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIHRhZ3Mu
:::c2V0YWxsKCdDT01NJywgW0NPTU0oZW5jb2Rpbmc9MSwgbGFuZz0nZW5nJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVzYz0nJywg
:::dGV4dD1bdXJsXSldKQogICAgICAgICAgICAjIFBvcnRhZGE6IG1pc21hcyBjb25z
:::dGFudGVzIGRlbCBhcmNoaXZvIGRlIHJlZmVyZW5jaWEuCiAgICAgICAgICAgICMg
:::Qnl0ZXM6IGBjYXJhdHVsYWAgbywgc2kgRW1iZWRUaHVtYm5haWwgeWEgaW5jcnVz
:::dG8gYWxnbywKICAgICAgICAgICAgIyBsb3MgZGF0b3MgZGVsIEFQSUMgZXhpc3Rl
:::bnRlOyBzaWVtcHJlIGFjYWJhbW9zIGVuIEpQRUcuCiAgICAgICAgICAgIGRhdG9z
:::ID0gY2FyYXR1bGEKICAgICAgICAgICAgaWYgbm90IGRhdG9zOgogICAgICAgICAg
:::ICAgICAgYXBpY3MgPSB0YWdzLmdldGFsbCgnQVBJQycpCiAgICAgICAgICAgICAg
:::ICBpZiBhcGljczoKICAgICAgICAgICAgICAgICAgICBkYXRvcyA9IGFwaWNzWzBd
:::LmRhdGEKICAgICAgICAgICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9z
:::KToKICAgICAgICAgICAgICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQogICAgICAg
:::ICAgICBpZiBkYXRvczoKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdBUElD
:::JywgW0FQSUMoZW5jb2Rpbmc9MSwgbWltZT0naW1hZ2UvanBnJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdHlwZT0zLCBkZXNjPSdh
:::dHRhY2hlZCBwaWN0dXJlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZGF0YT1kYXRvcyldKQogICAgICAgICAgICAjIHYyLjQgKyBV
:::VEYtMTY6IGxhIG1pc21hIGNvbWJpbmFjaW9uIGRlbCBhcmNoaXZvIGRlCiAgICAg
:::ICAgICAgICMgcmVmZXJlbmNpYSAoSUQzdjIuNC4wIGVzY3JpdG8gcG9yIExhdmY2
:::MC4zLjEwMCkuCiAgICAgICAgICAgIHRhZ3Muc2F2ZShzdHIocCksIHYyX3ZlcnNp
:::b249NCkKICAgICAgICBlbGlmIGV4dCA9PSAnLndhdic6CiAgICAgICAgICAgIGZy
:::b20gbXV0YWdlbi5pZDMgaW1wb3J0IChBUElDLCBDT01NLCBURFJDLCBUSVQyLCBU
:::TEVOLCBUUEUxLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::VFBFMiwgVEFMQikKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLndhdmUgaW1wb3J0
:::IFdBVkUKICAgICAgICAgICAgdyA9IFdBVkUoc3RyKHApKQogICAgICAgICAgICBp
:::ZiB3LnRhZ3MgaXMgTm9uZToKICAgICAgICAgICAgICAgIHcuYWRkX3RhZ3MoKQog
:::ICAgICAgICAgICAjIGVuY29kaW5nPTEgKFVURi0xNiksIG1pc21hIHJlZ2xhIHF1
:::ZSBlbiBNUDM6IGxvcwogICAgICAgICAgICAjIHJlcHJvZHVjdG9yZXMgYmFyYXRv
:::cyBubyBwYXJzZWFuIGZyYW1lcyBVVEYtOC4KICAgICAgICAgICAgaWYgdGl0dWxv
:::OgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVu
:::Y29kaW5nPTEsIHRleHQ9W3RpdHVsb10pXSkKICAgICAgICAgICAgaWYgYXJ0aXN0
:::YToKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShl
:::bmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICAgICAgdy50
:::YWdzLnNldGFsbCgnVFBFMicsIFtUUEUyKGVuY29kaW5nPTEsIHRleHQ9W2FydGlz
:::dGFdKV0pCiAgICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAgICAgICAgdy50
:::YWdzLnNldGFsbCgnVEFMQicsIFtUQUxCKGVuY29kaW5nPTEsIHRleHQ9W2FsYnVt
:::XSldKQogICAgICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIHcudGFn
:::cy5zZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0p
:::XSkKICAgICAgICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAg
:::ICAgICAgaWYgZHVyOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAg
:::ICAgICAgIHcudGFncy5zZXRhbGwoJ1RMRU4nLCBbVExFTihlbmNvZGluZz0wLCB0
:::ZXh0PVsKICAgICAgICAgICAgICAgICAgICAgICAgc3RyKGludChmbG9hdChkdXIp
:::ICogMTAwMCkpXSldKQogICAgICAgICAgICAgICAgZXhjZXB0IChUeXBlRXJyb3Is
:::IFZhbHVlRXJyb3IpOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAg
:::ICAgaWYgdXJsOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnQ09NTScs
:::IFtDT01NKGVuY29kaW5nPTEsIGxhbmc9J2VuZycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVzYz0nJywgdGV4dD1bdXJsXSld
:::KQogICAgICAgICAgICAjIHYyLjc6IGNhcmF0dWxhIGVuIGVsIElEMyBkZWwgV0FW
:::IChtaXNtYXMgY29uc3RhbnRlcyBxdWUKICAgICAgICAgICAgIyBlbCBNUDMgZGUg
:::cmVmZXJlbmNpYSksIHBhcmEgbG9zIHJlcHJvZHVjdG9yZXMgcXVlIGxlZW4KICAg
:::ICAgICAgICAgIyBlbCBjaHVuayAnaWQzICcgZGVudHJvIGRlbCBSSUZGLgogICAg
:::ICAgICAgICBkYXRvcyA9IGNhcmF0dWxhCiAgICAgICAgICAgIGlmIG5vdCBkYXRv
:::czoKICAgICAgICAgICAgICAgIGFwaWNzID0gdy50YWdzLmdldGFsbCgnQVBJQycp
:::CiAgICAgICAgICAgICAgICBpZiBhcGljczoKICAgICAgICAgICAgICAgICAgICBk
:::YXRvcyA9IGFwaWNzWzBdLmRhdGEKICAgICAgICAgICAgaWYgZGF0b3MgYW5kIG5v
:::dCBfZXNfanBnKGRhdG9zKToKICAgICAgICAgICAgICAgIGRhdG9zID0gX2FfanBn
:::KGRhdG9zKQogICAgICAgICAgICBpZiBkYXRvczoKICAgICAgICAgICAgICAgIHcu
:::dGFncy5zZXRhbGwoJ0FQSUMnLCBbQVBJQyhlbmNvZGluZz0xLCBtaW1lPSdpbWFn
:::ZS9qcGcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHR5cGU9MywgZGVzYz0nYXR0YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGF0YT1kYXRvcyldKQog
:::ICAgICAgICAgICB3LnNhdmUoKQogICAgICAgIGVsaWYgZXh0ID09ICcuZmxhYyc6
:::CiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5mbGFjIGltcG9ydCBGTEFDLCBQaWN0
:::dXJlCiAgICAgICAgICAgIGYgPSBGTEFDKHN0cihwKSkKICAgICAgICAgICAgaWYg
:::dGl0dWxvOgogICAgICAgICAgICAgICAgZlsndGl0bGUnXSA9IFt0aXR1bG9dCiAg
:::ICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICBmWydhcnRpc3Qn
:::XSA9IFthcnRpc3RhXQogICAgICAgICAgICAgICAgZlsnYWxidW1hcnRpc3QnXSA9
:::IFthcnRpc3RhXQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAg
:::IGZbJ2FsYnVtJ10gPSBbYWxidW1dCiAgICAgICAgICAgIGlmIGZlY2hhOgogICAg
:::ICAgICAgICAgICAgZlsnZGF0ZSddID0gW2ZlY2hhXQogICAgICAgICAgICBpZiB1
:::cmw6CiAgICAgICAgICAgICAgICBmWydjb21tZW50J10gPSBbdXJsXQogICAgICAg
:::ICAgICBpZiBub3QgZi5waWN0dXJlczoKICAgICAgICAgICAgICAgIGlmIGNhcmF0
:::dWxhOgogICAgICAgICAgICAgICAgICAgIHBpYyA9IFBpY3R1cmUoKQogICAgICAg
:::ICAgICAgICAgICAgIHBpYy5taW1lLCBwaWMudHlwZSwgcGljLmRlc2MgPSAnaW1h
:::Z2UvanBlZycsIDMsICdDb3ZlcicKICAgICAgICAgICAgICAgICAgICBwaWMuZGF0
:::YSA9IGNhcmF0dWxhCiAgICAgICAgICAgICAgICAgICAgZi5hZGRfcGljdHVyZShw
:::aWMpCiAgICAgICAgICAgIGVsaWYgYWxsKHBpLm1pbWUgIT0gJ2ltYWdlL2pwZWcn
:::IGZvciBwaSBpbiBmLnBpY3R1cmVzKToKICAgICAgICAgICAgICAgIG51ZXZhID0g
:::X2FfanBnKGYucGljdHVyZXNbMF0uZGF0YSkgb3IgY2FyYXR1bGEKICAgICAgICAg
:::ICAgICAgIGlmIG51ZXZhOgogICAgICAgICAgICAgICAgICAgIGZvciB2aWVqYSBp
:::biBsaXN0KGYucGljdHVyZXMpOgogICAgICAgICAgICAgICAgICAgICAgICBmLnJl
:::bW92ZV9waWN0dXJlKHZpZWphKQogICAgICAgICAgICAgICAgICAgIHBpYyA9IFBp
:::Y3R1cmUoKQogICAgICAgICAgICAgICAgICAgIHBpYy5taW1lLCBwaWMudHlwZSwg
:::cGljLmRlc2MgPSAnaW1hZ2UvanBlZycsIDMsICdDb3ZlcicKICAgICAgICAgICAg
:::ICAgICAgICBwaWMuZGF0YSA9IG51ZXZhCiAgICAgICAgICAgICAgICAgICAgZi5h
:::ZGRfcGljdHVyZShwaWMpCiAgICAgICAgICAgIGYuc2F2ZSgpCiAgICAgICAgZWxp
:::ZiBleHQgPT0gJy53bWEnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4uYXNmIGlt
:::cG9ydCBBU0YsIEFTRkJ5dGVBcnJheUF0dHJpYnV0ZQogICAgICAgICAgICBhID0g
:::QVNGKHN0cihwKSkKICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAg
:::ICAgYVsnVGl0bGUnXSA9IFt0aXR1bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6
:::CiAgICAgICAgICAgICAgICBhWydBdXRob3InXSA9IFthcnRpc3RhXQogICAgICAg
:::ICAgICAgICAgYVsnV00vQWxidW1BcnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAg
:::ICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIGFbJ1dNL0FsYnVtVGl0bGUn
:::XSA9IFthbGJ1bV0KICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAg
:::ICBhWydXTS9ZZWFyJ10gPSBbZmVjaGFdCiAgICAgICAgICAgIGlmIHVybDoKICAg
:::ICAgICAgICAgICAgIGFbJ0Rlc2NyaXB0aW9uJ10gPSBbdXJsXQogICAgICAgICAg
:::ICAgICAgYVsnV00vQXV0aG9yVVJMJ10gPSBbdXJsXQogICAgICAgICAgICBpZiBj
:::YXJhdHVsYToKICAgICAgICAgICAgICAgIGFbJ1dNL1BpY3R1cmUnXSA9IFtBU0ZC
:::eXRlQXJyYXlBdHRyaWJ1dGUoCiAgICAgICAgICAgICAgICAgICAgX3dtX3BpY3R1
:::cmUoY2FyYXR1bGEsIHRpdHVsbyBvciAnQ292ZXInKSldCiAgICAgICAgICAgIGEu
:::c2F2ZSgpCiAgICAgICAgZWxzZToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::aWYgbG9nOgogICAgICAgICAgICBleHRyYSA9ICcgwrcgY2Fyw6F0dWxhIEpQRUcn
:::IGlmIGNhcmF0dWxhIGVsc2UgJycKICAgICAgICAgICAgbG9nKCdFdGlxdWV0YXMg
:::ZXNjcml0YXM6IGFydGlzdGEgwqslc8K7IMK3IMOhbGJ1bSDCqyVzwrslcycKICAg
:::ICAgICAgICAgICAgICUgKGFydGlzdGEgb3IgJ+KAlCcsIGFsYnVtIG9yICfigJQn
:::LCBleHRyYSksICdncmlzJykKICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAg
:::ICAgICAjIGxhcyBldGlxdWV0YXMgbm8gc29uIGNyaXRpY2FzOiBudW5jYSBkZWJl
:::biByb21wZXIgbGEgZGVzY2FyZ2EKICAgICAgICBpZiBsb2c6CiAgICAgICAgICAg
:::IGxvZygnTm8gc2UgcHVkaWVyb24gZXNjcmliaXIgdG9kYXMgbGFzIGV0aXF1ZXRh
:::czogJXMnICUgZSwKICAgICAgICAgICAgICAgICdhdmlzbycpCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIGRlc2NhcmdhcwpkZWYgZGVzY2FyZ2FyX2F1ZGlvKHVybCwgbm9t
:::YnJlX2ZtdCwgY2FsaWRhZCwgZGVzdGlubywgZW1iZWJlciwgY29sYSk6CiAgICAi
:::IiJBQUMgKC5tNGEpIC8gTVAzIC8gRkxBQyAvIFdBViB2w61hIHBvc3Rwcm9jZXNh
:::ZG9yZXMgZGUgeXQtZGxwLgogICAgCiAgICB2Mi4xNzogU2VsZWNjacOzbiBlc3Ry
:::aWN0YSBkZSBjYWxpZGFkLiBTZSBpbnRlbnRhIGRlc2NhcmdhciBjb24gZWwgYml0
:::cmF0ZQogICAgZXhhY3RvIHBlZGlkbyAoYmVzdGF1ZGlvW2Ficj49WF0pLCBjb24g
:::ZmFsbGJhY2sgcHJvZ3Jlc2l2byBzaSBubyBlc3TDoQogICAgZGlzcG9uaWJsZSwg
:::eSB2ZXJpZmljYWNpw7NuIGZpbmFsIGNvbiBmZnByb2JlIHBhcmEgZ2FyYW50aXph
:::ciBsYSBjYWxpZGFkLgogICAgCiAgICB5dC1kbHAgU09MTyBiYWphLCBjb252aWVy
:::dGUgeSBlc2NyaWJlIGxvcyBtZXRhZGF0b3MgZGUgdGV4dG8KICAgIChGRm1wZWdN
:::ZXRhZGF0YSkuIExhIGNhcsOhdHVsYSBOTyBsYSBpbmNydXN0YSBFbWJlZFRodW1i
:::bmFpbDogZGVzZGUKICAgIHYyLjcgbGEgZXNjcmliZSBhcGxpY2FyX3RhZ3MgY29u
:::IG11dGFnZW4gKGNvdnIgZW4gbTRhLCBBUElDIGVuCiAgICBtcDMvd2F2LCBQaWN0
:::dXJlIGVuIGZsYWMpLCBzaWVtcHJlIGVuIEpQRUcgeSBjb24gbGEgZXN0cnVjdHVy
:::YQogICAgZXhhY3RhIHF1ZSBsZWVuIGxvcyByZXByb2R1Y3RvcmVzLiBBc8OtIGVs
:::IHJlc3VsdGFkbyBubyBkZXBlbmRlIGRlCiAgICBsb3MgbcOpdG9kb3MgaW50ZXJu
:::b3MgZGUgRW1iZWRUaHVtYm5haWwsIHF1ZSBjYW1iaWFuIGVudHJlCiAgICB2ZXJz
:::aW9uZXMgZGUgeXQtZGxwIChhbnRlcyBjb252ZXJ0w61hIGxhIHBvcnRhZGEgYSBQ
:::TkcsIHkgc3UKICAgIG3DqXRvZG8gZmZtcGVnIGFkanVudGEgbGEgaW1hZ2VuIGNv
:::bW8gc3RyZWFtIGRlIHbDrWRlbykuIiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8n
:::KToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIGZtdCA9IEZP
:::Uk1BVE9TW25vbWJyZV9mbXRdCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAg
:::ICAjIHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgY2FycGV0
:::YS5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBjb2RlYyA9
:::IGZtdFsnZXh0J10KICAgIGNvbl9wb3J0YWRhID0gZW1iZWJlciBhbmQgbm9tYnJl
:::X2ZtdCBpbiAoJ0FBQycsICdNUDMnLCAnRkxBQycsICdXQVYnKQogICAgY29uX3Rh
:::Z3MgPSBlbWJlYmVyCiAgICAKICAgICMgUGFyc2VhciBjYWxpZGFkIChlajogIjEy
:::OGsiIC0+IDEyOCkKICAgIGNhbGlkYWRfa2JwcyA9IGludChyZS5zdWIocidbXjAt
:::OV0nLCAnJywgc3RyKGNhbGlkYWQpKSkgaWYgY2FsaWRhZCBhbmQgY2FsaWRhZCAh
:::PSAnMCcgZWxzZSAwCiAgICAKICAgICMgUGFyYSBmb3JtYXRvcyBzaW4gcMOpcmRp
:::ZGEsIHVzYXIgc2VsZWN0b3Igc2ltcGxlCiAgICBpZiBub21icmVfZm10IGluICgn
:::RkxBQycsICdXQVYnKSBvciBjYWxpZGFkX2ticHMgPT0gMDoKICAgICAgICAjIFNp
:::biBww6lyZGlkYTogc2VsZWN0b3Igc2ltcGxlLCBubyBoYXkgcmVpbnRlbnRvcyBk
:::ZSBjYWxpZGFkCiAgICAgICAgbWF4X2ludGVudG9zID0gMQogICAgZWxzZToKICAg
:::ICAgICBtYXhfaW50ZW50b3MgPSAzCiAgICAKICAgIHBwcyA9IFtdCiAgICBpZiBj
:::b25fcG9ydGFkYToKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ1Ro
:::dW1ibmFpbHNDb252ZXJ0b3InLCAnZm9ybWF0JzogJ2pwZycsCiAgICAgICAgICAg
:::ICAgICAgICAgJ3doZW4nOiAnYmVmb3JlX2RsJ30pCiAgICBwcHMuYXBwZW5kKHsn
:::a2V5JzogJ0ZGbXBlZ0V4dHJhY3RBdWRpbycsICdwcmVmZXJyZWRjb2RlYyc6IGNv
:::ZGVjLAogICAgICAgICAgICAgICAgJ3ByZWZlcnJlZHF1YWxpdHknOiBjYWxpZGFk
:::IG9yICcwJ30pCiAgICBpZiBjb25fdGFnczoKICAgICAgICBwcHMuYXBwZW5kKHsn
:::a2V5JzogJ0ZGbXBlZ01ldGFkYXRhJywgJ2FkZF9tZXRhZGF0YSc6IFRydWV9KQog
:::ICAgIyB2Mi43OiBTSU4gRW1iZWRUaHVtYm5haWwuIExhIG1pbmlhdHVyYSAoZGVq
:::YWRhIGVuIC5qcGcganVudG8gYWwKICAgICMgYXJjaGl2byBwb3Igd3JpdGV0aHVt
:::Ym5haWwgKyBDb252ZXJ0b3IpIGxhIGluY3J1c3RhIGFwbGljYXJfdGFncwogICAg
:::IyBjb24gbXV0YWdlbjogZXN0cnVjdHVyYSBnYXJhbnRpemFkYSBlbiB0b2RvcyBs
:::b3MgZm9ybWF0b3MgeSBzaW4KICAgICMgZGVwZW5kZXIgZGUgbG9zIG3DqXRvZG9z
:::IGludGVybm9zIGRlIHl0LWRscC4KICAgIAogICAgIyBJbnRlbnRhciBkZXNjYXJn
:::YSBjb24gc2VsZWNjacOzbiBlc3RyaWN0YQogICAgZm9yIGludGVudG8gaW4gcmFu
:::Z2UobWF4X2ludGVudG9zKToKICAgICAgICAjIFNlbGVjdG9yIHByb2dyZXNpdm8g
:::c2Vnw7puIGVsIGludGVudG8gKHNvbG8gcGFyYSBmb3JtYXRvcyBjb24gYml0cmF0
:::ZSkKICAgICAgICBpZiBub21icmVfZm10IGluICgnRkxBQycsICdXQVYnKSBvciBj
:::YWxpZGFkX2ticHMgPT0gMDoKICAgICAgICAgICAgc2VsZWN0b3IgPSAnYmVzdGF1
:::ZGlvL2Jlc3QnCiAgICAgICAgZWxzZToKICAgICAgICAgICAgc2VsZWN0b3IgPSBf
:::c2VsZWN0b3JfZm9ybWF0b19lc3RyaWN0byhub21icmVfZm10LCBjYWxpZGFkX2ti
:::cHMsIGVzX3dtYT1GYWxzZSwgaW50ZW50bz1pbnRlbnRvKQogICAgICAgIAogICAg
:::ICAgIG8gPSBvcHRzX2Jhc2UoY2FycGV0YSwgY29sYSkKICAgICAgICBvWydmb3Jt
:::YXQnXSA9IHNlbGVjdG9yCiAgICAgICAgb1sncG9zdHByb2Nlc3NvcnMnXSA9IHBw
:::cwogICAgICAgIG9bJ3dyaXRldGh1bWJuYWlsJ10gPSBjb25fcG9ydGFkYQogICAg
:::ICAgIAogICAgICAgIGlmIGludGVudG8gPiAwOgogICAgICAgICAgICBsb2coZifi
:::hrsgUmVpbnRlbnRhbmRvIGRlc2NhcmdhIChpbnRlbnRvIHtpbnRlbnRvICsgMX0v
:::e21heF9pbnRlbnRvc30pLi4uJywgJ2F2aXNvJykKICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAg
:::ICAgICAgICBpbmZvID0geWRsLmV4dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPVRy
:::dWUpCiAgICAgICAgICAgIGFyY2hpdm8gPSBhcmNoaXZvX2ZpbmFsKGluZm8sIGNh
:::cnBldGEsIGNvZGVjKQogICAgICAgICAgICBjYXJhdHVsYSA9IF9taW5pYXR1cmFf
:::Ynl0ZXMoY2FycGV0YSwgYXJjaGl2bykKICAgICAgICAgICAgaWYgYXJjaGl2byBh
:::bmQgY29uX3BvcnRhZGE6CiAgICAgICAgICAgICAgICBsaW1waWFyX21pbmlhdHVy
:::YXMoY2FycGV0YSwgYXJjaGl2bykKICAgICAgICAgICAgaWYgYXJjaGl2bzoKICAg
:::ICAgICAgICAgICAgIGFwbGljYXJfdGFncyhpbmZvLCBhcmNoaXZvLCBsb2csIGNh
:::cmF0dWxhKQogICAgICAgICAgICAKICAgICAgICAgICAgIyBWZXJpZmljYXIgY2Fs
:::aWRhZCByZWFsIHNpIGVzIGZvcm1hdG8gY29uIGJpdHJhdGUKICAgICAgICAgICAg
:::aWYgYXJjaGl2byBhbmQgbm9tYnJlX2ZtdCBpbiAoJ0FBQycsICdNUDMnKSBhbmQg
:::Y2FsaWRhZF9rYnBzID4gMDoKICAgICAgICAgICAgICAgIG9rLCBiaXRyYXRlX3Jl
:::YWwgPSBfdmVyaWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYShhcmNoaXZvLCBjYWxp
:::ZGFkX2ticHMsIGNvbGEpCiAgICAgICAgICAgICAgICBpZiBvazoKICAgICAgICAg
:::ICAgICAgICAgICBsb2coZifinJQgQ2FsaWRhZCB2ZXJpZmljYWRhOiB7Yml0cmF0
:::ZV9yZWFsfSBrYnBzIChwZWRpZG86IHtjYWxpZGFkX2ticHN9ayknLCAnb2snKQog
:::ICAgICAgICAgICAgICAgICAgIHJldHVybiBpbmZvLCBhcmNoaXZvCiAgICAgICAg
:::ICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIGxvZyhmJ+KaoCBDYWxp
:::ZGFkIGluZmVyaW9yOiB7Yml0cmF0ZV9yZWFsfSBrYnBzIHZzIHtjYWxpZGFkX2ti
:::cHN9ayBwZWRpZG9zJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICAjIEVs
:::aW1pbmFyIGFyY2hpdm8gZGUgYmFqYSBjYWxpZGFkIHBhcmEgcmVpbnRlbnRhcgog
:::ICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAg
:::aWYgYXJjaGl2by5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGFyY2hpdm8udW5saW5rKCkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAg
:::ICAgICAgICAgY29udGludWUgICMgUmVpbnRlbnRhciBjb24gc2VsZWN0b3IgbcOh
:::cyBwZXJtaXNpdm8KICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHJl
:::dHVybiBpbmZvLCBhcmNoaXZvCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBl
:::OgogICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKSBvciBfZXNf
:::cmVzdHJpY2Npb25fZWRhZChzdHIoZSkpOgogICAgICAgICAgICAgICAgcmFpc2Ug
:::ICMgRXN0b3MgZXJyb3JlcyBsb3MgbWFuZWphIGxhIGVzY2FsZXJhIHN1cGVyaW9y
:::CiAgICAgICAgICAgIGlmIGludGVudG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAg
:::ICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2lu
:::dGVudG8gKyAxfSBmYWxsw7M6IHtzdHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAg
:::IAogICAgIyBTaSBsbGVnYW1vcyBhcXXDrSwgZmFsbMOzIHRyYXMgdG9kb3MgbG9z
:::IGludGVudG9zCiAgICByYWlzZSBSdW50aW1lRXJyb3IoZidObyBzZSBwdWRvIGNv
:::bnNlZ3VpciBsYSBjYWxpZGFkIHtjYWxpZGFkX2ticHN9ayB0cmFzIHttYXhfaW50
:::ZW50b3N9IGludGVudG9zJykKCgpkZWYgZGVzY2FyZ2FyX3dtYSh1cmwsIGNhbGlk
:::YWQsIGRlc3Rpbm8sIGVtYmViZXIsIGNvbGEpOgogICAgIiIiV01BIDk2LzEyOCBr
:::YnBzOiB5dC1kbHAgbm8gc29wb3J0YSB3bWEsIGFzw60gcXVlIHNlIGJhamEgYSBX
:::QVYgKGNvbgogICAgZXRpcXVldGFzKSB5IGx1ZWdvIEZGbXBlZyByZWNvZGlmaWNh
:::IGEgd21hdjIgZGVudHJvIGRlbCAud21hIGZpbmFsLgogICAgTGEgY2Fyw6F0dWxh
:::IChXTS9QaWN0dXJlLCBlbiBKUEVHKSB5IGxhIFVSTCAoV00vQXV0aG9yVVJMKSBz
:::ZQogICAgaW5jcnVzdGFuIGNvbiBtdXRhZ2VuLCBjb21vIGVuIGVsIHNjcmlwdCBh
:::bnRpZ3VvLgogICAgCiAgICB2Mi4xNzogU2VsZWNjacOzbiBlc3RyaWN0YSBkZSBj
:::YWxpZGFkIGVuIGxhIGRlc2NhcmdhIGluaWNpYWwgKFdBVikKICAgIHkgdmVyaWZp
:::Y2FjacOzbiBkZWwgV01BIGZpbmFsLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZv
:::Jyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBjYXJwZXRh
:::ID0gZGVzdGlubyAgICAgICAgICAjIHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBwb3Ig
:::Zm9ybWF0bwogICAgdG1wID0gY2FycGV0YSAvICdfdG1wJwogICAgc2h1dGlsLnJt
:::dHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHRtcC5ta2RpcihwYXJl
:::bnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAKICAgICMgUGFyc2VhciBjYWxp
:::ZGFkIChlajogIjEyOGsiIC0+IDEyOCkKICAgIGNhbGlkYWRfa2JwcyA9IGludChy
:::ZS5zdWIocidbXjAtOV0nLCAnJywgc3RyKGNhbGlkYWQpKSkgaWYgY2FsaWRhZCBl
:::bHNlIDAKICAgIAogICAgcHBzID0gW3sna2V5JzogJ0ZGbXBlZ0V4dHJhY3RBdWRp
:::bycsICdwcmVmZXJyZWRjb2RlYyc6ICd3YXYnLAogICAgICAgICAgICAncHJlZmVy
:::cmVkcXVhbGl0eSc6ICcwJ31dCiAgICBpZiBlbWJlYmVyOgogICAgICAgIHBwcy5p
:::bnNlcnQoMCwgeydrZXknOiAnRkZtcGVnVGh1bWJuYWlsc0NvbnZlcnRvcicsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2Zvcm1hdCc6ICdqcGcnLCAnd2hlbic6ICdi
:::ZWZvcmVfZGwnfSkKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ01l
:::dGFkYXRhJywgJ2FkZF9tZXRhZGF0YSc6IFRydWV9KQogICAgCiAgICAjIEludGVu
:::dGFyIGRlc2NhcmdhIGNvbiBzZWxlY2Npw7NuIGVzdHJpY3RhIChtw6F4IDMgaW50
:::ZW50b3MpCiAgICBtYXhfaW50ZW50b3MgPSAzIGlmIGNhbGlkYWRfa2JwcyA+IDAg
:::ZWxzZSAxCiAgICBpbmZvID0gTm9uZQogICAgd2F2ID0gTm9uZQogICAgZm9yIGlu
:::dGVudG8gaW4gcmFuZ2UobWF4X2ludGVudG9zKToKICAgICAgICAjIFNlbGVjdG9y
:::IHByb2dyZXNpdm8gc2Vnw7puIGVsIGludGVudG8gKHBhcmEgV0FWIGluaWNpYWwp
:::CiAgICAgICAgc2VsZWN0b3IgPSBfc2VsZWN0b3JfZm9ybWF0b19lc3RyaWN0bygn
:::V01BJywgY2FsaWRhZF9rYnBzLCBlc193bWE9VHJ1ZSwgaW50ZW50bz1pbnRlbnRv
:::KQogICAgICAgIAogICAgICAgIG8gPSBvcHRzX2Jhc2UodG1wLCBjb2xhKQogICAg
:::ICAgIG9bJ2Zvcm1hdCddID0gc2VsZWN0b3IKICAgICAgICBvWydwb3N0cHJvY2Vz
:::c29ycyddID0gcHBzCiAgICAgICAgb1snd3JpdGV0aHVtYm5haWwnXSA9IGVtYmVi
:::ZXIKICAgICAgICAKICAgICAgICBpZiBpbnRlbnRvID4gMDoKICAgICAgICAgICAg
:::bG9nKGYn4oa7IFJlaW50ZW50YW5kbyBkZXNjYXJnYSBXQVYgKGludGVudG8ge2lu
:::dGVudG8gKyAxfS97bWF4X2ludGVudG9zfSkuLi4nLCAnYXZpc28nKQogICAgICAg
:::IHRyeToKICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8pIGFzIHlk
:::bDoKICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwg
:::ZG93bmxvYWQ9VHJ1ZSkKICAgICAgICAgICAgd2F2ID0gYXJjaGl2b19maW5hbChp
:::bmZvLCB0bXAsICd3YXYnKQogICAgICAgICAgICBpZiB3YXY6CiAgICAgICAgICAg
:::ICAgICBicmVhawogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAg
:::ICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSkgb3IgX2VzX3Jlc3RyaWNj
:::aW9uX2VkYWQoc3RyKGUpKToKICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAg
:::ICAgIGlmIGludGVudG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAgICAgICAgICAg
:::ICAgIHJhaXNlCiAgICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2ludGVudG8gKyAx
:::fSBmYWxsw7M6IHtzdHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAgIAogICAgaWYg
:::bm90IHdhdjoKICAgICAgICByYWlzZSBSdW50aW1lRXJyb3IoJ05vIHNlIGVuY29u
:::dHLDsyBlbCBXQVYgaW50ZXJtZWRpby4nKQogICAgCiAgICBtZXRhID0gW10KICAg
:::IGlmIGVtYmViZXI6CiAgICAgICAgYXJ0aXN0YSA9IChpbmZvLmdldCgnYXJ0aXN0
:::Jykgb3IgaW5mby5nZXQoJ3VwbG9hZGVyJykKICAgICAgICAgICAgICAgICAgIG9y
:::IGluZm8uZ2V0KCdjaGFubmVsJykgb3IgJycpCiAgICAgICAgaWYgaW5mby5nZXQo
:::J3RpdGxlJyk6CiAgICAgICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAndGl0
:::bGU9JyArIHN0cihpbmZvWyd0aXRsZSddKV0KICAgICAgICBpZiBhcnRpc3RhOgog
:::ICAgICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2FydGlzdD0nICsgc3Ry
:::KGFydGlzdGEpXQogICAgd21hID0gY2FycGV0YSAvIChsaW1waWFyX25vbWJyZShp
:::bmZvLmdldCgndGl0bGUnKSBvciAnYXVkaW8nKSArICcud21hJykKICAgIGNtZCA9
:::IFtzdHIoRkZNUEVHKSwgJy15JywgJy1pJywgc3RyKHdhdiksICctdm4nLAogICAg
:::ICAgICAgICctYzphJywgJ3dtYXYyJywgJy1iOmEnLCBmJ3tjYWxpZGFkfWsnXSAr
:::IG1ldGEgKyBbc3RyKHdtYSldCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoCiAg
:::ICAgICAgY21kLCBmJ0NvbnZpcnRpZW5kbyBhIFdNQSAod21hdjIgwrcge2NhbGlk
:::YWR9IGticHMpJywgY29sYSkKICAgIGlmIG5vdCBvazoKICAgICAgICByYWlzZSBS
:::dW50aW1lRXJyb3IoJ0ZGbXBlZyBubyBwdWRvIGNyZWFyIGVsIGFyY2hpdm8gV01B
:::LicpCiAgICAKICAgICMgVmVyaWZpY2FyIGNhbGlkYWQgZGVsIFdNQSBmaW5hbAog
:::ICAgaWYgY2FsaWRhZF9rYnBzID4gMDoKICAgICAgICBva19jYWxpZGFkLCBiaXRy
:::YXRlX3JlYWwgPSBfdmVyaWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYSh3bWEsIGNh
:::bGlkYWRfa2JwcywgY29sYSkKICAgICAgICBpZiBva19jYWxpZGFkOgogICAgICAg
:::ICAgICBsb2coZifinJQgQ2FsaWRhZCBXTUEgdmVyaWZpY2FkYToge2JpdHJhdGVf
:::cmVhbH0ga2JwcyAocGVkaWRvOiB7Y2FsaWRhZF9rYnBzfWspJywgJ29rJykKICAg
:::ICAgICBlbHNlOgogICAgICAgICAgICBsb2coZifimqAgQ2FsaWRhZCBXTUEgaW5m
:::ZXJpb3I6IHtiaXRyYXRlX3JlYWx9IGticHMgdnMge2NhbGlkYWRfa2Jwc31rIHBl
:::ZGlkb3MnLCAnYXZpc28nKQogICAgCiAgICBjYXJhdHVsYSA9IE5vbmUKICAgIGlm
:::IGVtYmViZXI6CiAgICAgICAganBncyA9IHNvcnRlZCh0bXAuZ2xvYignKi5qcGcn
:::KSwKICAgICAgICAgICAgICAgICAgICAgIGtleT1sYW1iZGEgcTogcS5zdGF0KCku
:::c3RfbXRpbWUsIHJldmVyc2U9VHJ1ZSkKICAgICAgICBpZiBqcGdzOgogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICBjYXJhdHVsYSA9IGpwZ3NbMF0ucmVh
:::ZF9ieXRlcygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAg
:::ICAgICAgY2FyYXR1bGEgPSBOb25lCiAgICBhcGxpY2FyX3RhZ3MoaW5mbywgd21h
:::LCBsb2csIGNhcmF0dWxhKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9l
:::cnJvcnM9VHJ1ZSkKICAgIHJldHVybiBpbmZvLCB3bWEKCgpkZWYgbWV0YV9yaWZm
:::X2luZm8oaW5mbyk6CiAgICAiIiJ2Mi43OiBhcmd1bWVudG9zIC1tZXRhZGF0YSBw
:::YXJhIGxvcyB0YWdzIFJJRkYgSU5GTyBkZWwgQVZJLgoKICAgIEZGbXBlZyBsb3Mg
:::bWFwZWEgYSBJTkFNICh0aXR1bG8pLCBJQVJUIChhcnRpc3RhKSwgSVBSRCAoYWxi
:::dW0pLAogICAgSUNSRCAoZmVjaGEpIGUgSUNNVCAoY29tZW50YXJpbykgZGVudHJv
:::IGRlbCBjaHVuayBMSVNUL0lORk8gZGVsCiAgICBSSUZGLCBxdWUgZXMgZG9uZGUg
:::bG9zIHJlcHJvZHVjdG9yZXMgYnVzY2FuIGxvcyBkYXRvcyBkZSB1biBBVkkuIiIi
:::CiAgICB0aXR1bG8gPSBzdHIoaW5mby5nZXQoJ3RyYWNrJykgb3IgaW5mby5nZXQo
:::J3RpdGxlJykgb3IgJycpLnN0cmlwKCkKICAgIGFydGlzdGEgPSBfYXJ0aXN0YV9s
:::aW1waW8oaW5mbykKICAgIGFsYnVtID0gX2FsYnVtX2RlKGluZm8pCiAgICBmZWNo
:::YSA9IHN0cihpbmZvLmdldCgncmVsZWFzZV95ZWFyJykgb3IgJycpCiAgICBpZiBu
:::b3QgZmVjaGE6CiAgICAgICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3VwbG9hZF9k
:::YXRlJykgb3IgJycpWzo0XQogICAgdXJsID0gc3RyKGluZm8uZ2V0KCd3ZWJwYWdl
:::X3VybCcpIG9yICcnKS5zdHJpcCgpCiAgICBtZXRhID0gW10KICAgIGlmIHRpdHVs
:::bzoKICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ3RpdGxlPScgKyB0aXR1
:::bG9dCiAgICBpZiBhcnRpc3RhOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEn
:::LCAnYXJ0aXN0PScgKyBhcnRpc3RhXQogICAgaWYgYWxidW06CiAgICAgICAgbWV0
:::YSArPSBbJy1tZXRhZGF0YScsICdhbGJ1bT0nICsgYWxidW1dCiAgICBpZiBmZWNo
:::YToKICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2RhdGU9JyArIGZlY2hh
:::XQogICAgaWYgdXJsOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnY29t
:::bWVudD0nICsgdXJsXQogICAgcmV0dXJuIG1ldGEKCgojIFBhcsOhbWV0cm9zIG9m
:::aWNpYWxlcyBkZWwgcmVwbyBmZGQ0cy9wb3J0YWJsZV9tcDNfcGxheWVyX3ZpZGVv
:::X2NvbnZlcnRlcl90b29scwojICh2aWRlbzJzaGVuanUxOC5zaCk6IE1KUEVHIDE2
:::IGZwcyArIFBDTSAyMjA1MCBIeiwgcm90YWRvcyBwYXJhIGxhIHBhbnRhbGxhCiMg
:::dmVydGljYWwgZGUgMTI4eDE2MCBkZWwgcmVwcm9kdWN0b3Igc2hlaWp1IGRlIDEu
:::OCBwdWxnYWRhcy4KVkZfU0hFSUpVID0gJ3NjYWxlPS0yOjEyOCwgY3JvcD0xNjA6
:::MTI4LCB0cmFuc3Bvc2U9MiwgdmZsaXAnCiMgVmFyaWFudGUgYSBwcnVlYmEgZGUg
:::YmFsYXMgcGFyYSB2aWRlb3MgY3VhZHJhZG9zL3ZlcnRpY2FsZXMgKFNob3J0cyks
:::CiMgZG9uZGUgZWwgcmVjb3J0ZSAxNjA6MTI4IG9yaWdpbmFsIHNlcsOtYSBpbXBv
:::c2libGU6ClZGX1NFR1VSTyA9ICgnc2NhbGU9MTYwOjEyODpmb3JjZV9vcmlnaW5h
:::bF9hc3BlY3RfcmF0aW89ZGVjcmVhc2UsJwogICAgICAgICAgICAgJ3BhZD0xNjA6
:::MTI4Oihvdy1pdykvMjoob2gtaWgpLzIsdHJhbnNwb3NlPTIsdmZsaXAnKQoKCmRl
:::ZiBkZXNjYXJnYXJfYXZpKHVybCwgZGVzdGlubywgY29sYSk6CiAgICAiIiJWaWRl
:::byBBVkkgcGFyYSBlbCByZXByb2R1Y3RvciBzaGVpanUgMS44IiAxMjh4MTYwLiIi
:::IgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCds
:::b2cnLCBtLCB0KSkKCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAgICAjIHYy
:::LjM6IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgdG1wID0gY2FycGV0
:::YSAvICdfdG1wJwogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9
:::VHJ1ZSkKICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUp
:::CiAgICBvID0gb3B0c19iYXNlKHRtcCwgY29sYSkKICAgICMgUGFyYSB1bmEgcGFu
:::dGFsbGEgZGUgMTI4eDE2MCBiYXN0YSBjb24gNDgwcDogYWhvcnJhIG11Y2hhIGRl
:::c2NhcmdhLgogICAgb1snZm9ybWF0J10gPSAoJ2Jlc3RbaGVpZ2h0PD00ODBdW2V4
:::dD1tcDRdL2Jlc3RbaGVpZ2h0PD00ODBdLycKICAgICAgICAgICAgICAgICAgICdi
:::dipbaGVpZ2h0PD00ODBdK2JhL2InKQogICAgb1snbWVyZ2Vfb3V0cHV0X2Zvcm1h
:::dCddID0gJ21wNCcKICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6
:::CiAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1U
:::cnVlKQogICAgb3JpZ2VuID0gYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICdtcDQn
:::KQogICAgaWYgbm90IG9yaWdlbjoKICAgICAgICBvcmlnZW4gPSAoYXJjaGl2b19m
:::aW5hbChpbmZvLCB0bXAsICdta3YnKQogICAgICAgICAgICAgICAgICBvciBhcmNo
:::aXZvX2ZpbmFsKGluZm8sIHRtcCwgJ3dlYm0nKSkKICAgIGlmIG5vdCBvcmlnZW46
:::CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9yKCdObyBzZSBlbmNvbnRyw7MgZWwg
:::dmlkZW8gZGVzY2FyZ2Fkby4nKQogICAgYXZpID0gY2FycGV0YSAvIChsaW1waWFy
:::X25vbWJyZShpbmZvLmdldCgndGl0bGUnKSBvciAndmlkZW8nKSArICcuYXZpJykK
:::ICAgICMgdjIuNzogZXRpcXVldGFzIFJJRkYgSU5GTyBkZW50cm8gZGVsIEFWSSAo
:::dmVyIG1ldGFfcmlmZl9pbmZvKQogICAgIyBwYXJhIHF1ZSBlbCB2aWRlbyB0YW1i
:::aWVuIG11ZXN0cmUgdGl0dWxvIHkgYXJ0aXN0YSBkb25kZSBlbAogICAgIyByZXBy
:::b2R1Y3RvciBzZXBhIGxlZXJsYXMuCiAgICBtZXRhID0gbWV0YV9yaWZmX2luZm8o
:::aW5mbykKICAgIGJhc2UgPSBbc3RyKEZGTVBFRyksICcteScsICctaScsIHN0cihv
:::cmlnZW4pLCAnLXInLCAnMTYnLAogICAgICAgICAgICAnLWFjb2RlYycsICdwY21f
:::czE2bGUnLCAnLWFjJywgJzInLCAnLWFyJywgJzIyMDUwJywKICAgICAgICAgICAg
:::Jy1waXhfZm10JywgJ3l1dmo0MjBwJywgJy1jOnYnLCAnbWpwZWcnLCAnLXE6dics
:::ICcyJ10gKyBtZXRhCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoYmFzZSArIFsn
:::LXZmJywgVkZfU0hFSUpVLCBzdHIoYXZpKV0sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ0NvbnZpcnRpZW5kbyBhIEFWSSAxMjh4MTYwIChzaGVpanUgMS44Iikn
:::LCBjb2xhKQogICAgaWYgbm90IG9rOgogICAgICAgIGxvZygnVmlkZW8gY29uIHBy
:::b3BvcmNpw7NuIG5vIGVzdMOhbmRhcjsgJwogICAgICAgICAgICAncmVpbnRlbnRh
:::bmRvIGVuIG1vZG8gY29tcGF0aWJsZS4uLicsICdhdmlzbycpCiAgICAgICAgb2sg
:::PSBjb252ZXJ0aXJfZmZtcGVnKGJhc2UgKyBbJy12ZicsIFZGX1NFR1VSTywgc3Ry
:::KGF2aSldLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnUmVjb252aXJ0
:::aWVuZG8gYSBBVkkgMTI4eDE2MCcsIGNvbGEpCiAgICBpZiBub3Qgb2s6CiAgICAg
:::ICAgcmFpc2UgUnVudGltZUVycm9yKCdGRm1wZWcgbm8gcHVkbyBjcmVhciBlbCBh
:::cmNoaXZvIEFWSS4nKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJv
:::cnM9VHJ1ZSkKICAgIHJldHVybiBpbmZvLCBhdmkKCgojIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0gZXN0aW1hY2nDs24KS0JQU19FU1RJTUFET1MgPSB7CiAgICAnQUFDJzogMTI4
:::LCAgICAgIyB0ZWNobyBkZWwgZm9ybWF0bwogICAgJ1dNQSc6IDEyOCwKICAgICdX
:::QVYnOiAxNDExLCAgICAjIFBDTSA0NC4xIGtIeiDCtyAxNiBiaXQgwrcgZXN0w6ly
:::ZW8KICAgICdGTEFDJzogOTUwLCAgICAjIHTDrXBpY28gZGUgbcO6c2ljYSBwcm9j
:::ZWRlbnRlIGRlIFlvdVR1YmUKICAgICdBVkknOiAxNDkwLCAgICAjIH43ODQga2Jw
:::cyBNSlBFRyAxNmZwcyArIDcwNiBrYnBzIFBDTSAyMjA1MCBlc3TDqXJlbwp9CgoK
:::ZGVmIGVzdGltYXJfYnl0ZXMoZHVyYWNpb25fcywgZm9ybWF0bywgY2FsaWRhZCwg
:::ZW1iZWJlcik6CiAgICAiIiJFc3RpbWEgZWwgdGFtYcOxbyBmaW5hbCBlbiBieXRl
:::cyAoY8OhbGN1bG8gcHVybywgdGVzdGVhYmxlKS4iIiIKICAgIGlmIGZvcm1hdG8g
:::aW4gKCdNUDMnLCAnQUFDJywgJ1dNQScpOgogICAgICAgIGticHMgPSBpbnQocmUu
:::c3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkgb3IgMCkKICAgICAgICBp
:::ZiBub3Qga2JwczoKICAgICAgICAgICAga2JwcyA9IEtCUFNfRVNUSU1BRE9TLmdl
:::dChmb3JtYXRvLCAxMjgpCiAgICBlbHNlOgogICAgICAgIGticHMgPSBLQlBTX0VT
:::VElNQURPUy5nZXQoZm9ybWF0bywgMTI4KQogICAgZXh0cmEgPSAxMjBfMDAwIGlm
:::IChlbWJlYmVyIGFuZCBmb3JtYXRvIGluICgnQUFDJywgJ01QMycsICdGTEFDJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J1dBVicpKSBlbHNlIDAKICAgIHJldHVybiBkdXJhY2lvbl9zICoga2JwcyAqIDEw
:::MDAgLyA4ICsgZXh0cmEKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY2FsaWRhZApkZWYg
:::Y2xhc2VfY2FsaWRhZChleHQsIGticHMpOgogICAgIiIiQ2xhc2lmaWNhIHVuIGFy
:::Y2hpdm8uIERldnVlbHZlICh0ZXh0bywgbml2ZWwpIGNvbiBuaXZlbCAwPW9rIDE9
:::bWVkaWEgMj1iYWphLiIiIgogICAgaWYgZXh0ID09ICcubXAzJzoKICAgICAgICBp
:::ZiBrYnBzID49IDMxNToKICAgICAgICAgICAgcmV0dXJuICczMjAga2JwcycsIDAK
:::ICAgICAgICBpZiBrYnBzID49IDI1MDoKICAgICAgICAgICAgcmV0dXJuICcyNTYg
:::a2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDE4NToKICAgICAgICAgICAgcmV0
:::dXJuICcxOTIga2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDEyMDoKICAgICAg
:::ICAgICAgcmV0dXJuICcxMjgga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jw
:::c30ga2JwcyAoYmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy5tNGEnOgogICAgICAg
:::IGlmIGticHMgPj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJ0V4Y2VsZW50ZSAo
:::QUFDIOKJpDEyOGspJywgMAogICAgICAgIGlmIGticHMgPj0gODI6CiAgICAgICAg
:::ICAgIHJldHVybiAnOTYga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30g
:::a2JwcyAoYmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy53bWEnOgogICAgICAgIGlm
:::IGticHMgPj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJzEyOCBrYnBzJywgMAog
:::ICAgICAgIGlmIGticHMgPj0gODg6CiAgICAgICAgICAgIHJldHVybiAnOTYga2Jw
:::cycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAg
:::ICBpZiBleHQgaW4gKCcuZmxhYycsICcud2F2Jyk6CiAgICAgICAgcmV0dXJuICdT
:::aW4gcMOpcmRpZGEnLCAwCiAgICBpZiBleHQgPT0gJy5hdmknOgogICAgICAgIGlm
:::IGticHMgPj0gMTIwMDoKICAgICAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMg
:::KE1KUEVHK1BDTSAxMjh4MTYwKScsIDAKICAgICAgICByZXR1cm4gZid7a2Jwc30g
:::a2JwcyAoYWxnbyBiYWpvKScsIDEKICAgIHJldHVybiBmJ3trYnBzfSBrYnBzJywg
:::MQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSB0ZW1hcwojIHYyLjI2OiBjbGF2ZXMgbnVl
:::dmFzICdwYW5lbCcgKGNhYmVjZXJhcyBkZSB0YWJsYSksICdzZWxlY2Npb24nCiMg
:::KGZpbGEgZWxlZ2lkYSBkZWwgYXJib2wgZGUgYnVzcXVlZGEpLCAnY2ludGEnIChs
:::aW5lYSByb2phIHN1cGVyaW9yLAojIHNvbG8gQWxhbnMgVG91Y2gpIHkgJ21vbm8n
:::ICh0aXBvZ3JhZmlhIG1vbm9lc3BhY2lhZGEpLgpURU1BUyA9IHsKICAgICdPc2N1
:::cm8nOiBkaWN0KAogICAgICAgIGZvbmRvPScjMWUxZjIyJywgY2FtcG89JyMyYTJk
:::MzEnLCBjYW1wb19ib3JkZT0nIzNhM2U0NCcsCiAgICAgICAgdGV4dG89JyNkOGRh
:::ZGMnLCB0ZXh0bzI9JyM5YTlmYTQnLAogICAgICAgIGJvdG9uPScjM2EzZDQyJywg
:::Ym90b25fYWN0PScjNGE0ZTU1JywgYm90b25fdHh0PScjZThlYWVjJywKICAgICAg
:::ICBsb2c9JyMxNDE1MTgnLCBsb2dfdHh0PScjY2ZkM2Q3JywgYWNlbnRvPScjNGY5
:::Y2Y5JywKICAgICAgICBvaz0nIzdlYzk3ZicsIGVycm9yPScjZTU3MzczJywgYXZp
:::c289JyNkOGI2NGEnLCB0cm91Z2g9JyMyNjI4MmMnLAogICAgICAgIHBsYWNlaG9s
:::ZGVyPScjNzc3YzgyJywgcGFuZWw9JyMyNjI4MmMnLCBzZWxlY2Npb249JyMzYTVm
:::OGYnLAogICAgICAgIGNpbnRhPU5vbmUsIG1vbm89RmFsc2UsCiAgICAgICAgIyB2
:::Mi4yOTogYmFycmEgZGVsIMKrbWFudGVuZXIgY2xpYyAzIHPCuyAoYmxhbmNvIGVu
:::IE9zY3VybykKICAgICAgICBiYXJyYV9ob2xkPScjZmZmZmZmJyksCiAgICAnQ2xh
:::cm8nOiBkaWN0KAogICAgICAgIGZvbmRvPScjZjJmM2Y1JywgY2FtcG89JyNmZmZm
:::ZmYnLCBjYW1wb19ib3JkZT0nI2M0YzhjZCcsCiAgICAgICAgdGV4dG89JyMyNDI3
:::MmEnLCB0ZXh0bzI9JyM2YTcwNzYnLAogICAgICAgIGJvdG9uPScjZTNlNWU4Jywg
:::Ym90b25fYWN0PScjZDJkNWRhJywgYm90b25fdHh0PScjMjQyNzJhJywKICAgICAg
:::ICBsb2c9JyNmZmZmZmYnLCBsb2dfdHh0PScjMmIyZTMxJywgYWNlbnRvPScjMWE2
:::NmQ2JywKICAgICAgICBvaz0nIzFlN2UzNCcsIGVycm9yPScjYzYyODI4JywgYXZp
:::c289JyM5YTY3MDAnLCB0cm91Z2g9JyNkZmUxZTQnLAogICAgICAgIHBsYWNlaG9s
:::ZGVyPScjOWFhMGE2JywgcGFuZWw9JyNlM2U1ZTgnLCBzZWxlY2Npb249JyNiY2Qy
:::ZjAnLAogICAgICAgIGNpbnRhPU5vbmUsIG1vbm89RmFsc2UsCiAgICAgICAgIyB2
:::Mi4yOTogYmFycmEgZGVsIMKrbWFudGVuZXIgY2xpYyAzIHPCuyAobmVncm8gZW4g
:::Q2xhcm8pCiAgICAgICAgYmFycmFfaG9sZD0nIzAwMDAwMCcpLAogICAgIyB2Mi4y
:::NjogcGFsZXRhIENSVC9QUzEgZGUgVGhlU3dvcmRMYXVuY2hlcgogICAgIyAoY3Vy
:::aWZlb3NwcC5naXRodWIuaW8vVGhlU3dvcmRMYXVuY2hlcik6IG5lZ3JvIHB1cm8s
:::IHBhbmVsZXMgY2FzaQogICAgIyBuZWdyb3MsIGFjZW50byByb2pvIHkgdGlwb2dy
:::YWZpYSBtb25vZXNwYWNpYWRhLiBFbiBsYSB2Mi4yNyBsb3MKICAgICMgZ3Jpc2Vz
:::IHNlIEFDTEFSQVJPTiAodGV4dG8yICNhYWFhYWEgLT4gI2M5YzljOSwgbG9nICNi
:::YmJiYmIgLT4KICAgICMgI2QyZDJkMiwgcGxhY2Vob2xkZXIgIzY2NjY2NiAtPiAj
:::OTk5OTk5LCBib3JkZXMgIzJhMmEyYSAtPgogICAgIyAjMzgzODM4KSBwYXJhIHF1
:::ZSBzZSBsZWFuIGJpZW4gc29icmUgZWwgZm9uZG8gbmVncm8uCiAgICAnQWxhbnMg
:::VG91Y2gnOiBkaWN0KAogICAgICAgIGZvbmRvPScjMDAwMDAwJywgY2FtcG89JyMw
:::ODA4MDgnLCBjYW1wb19ib3JkZT0nIzM4MzgzOCcsCiAgICAgICAgdGV4dG89JyNm
:::MGYwZjAnLCB0ZXh0bzI9JyNjOWM5YzknLAogICAgICAgIGJvdG9uPScjMWExYTFh
:::JywgYm90b25fYWN0PScjMzMzMzMzJywgYm90b25fdHh0PScjZjBmMGYwJywKICAg
:::ICAgICBsb2c9JyMwYTBhMGEnLCBsb2dfdHh0PScjZDJkMmQyJywgYWNlbnRvPScj
:::Y2MzMzQ0JywKICAgICAgICBvaz0nIzhmZDY5NCcsIGVycm9yPScjZTA1NTY2Jywg
:::YXZpc289JyNlMGMyNWMnLCB0cm91Z2g9JyMwZDBkMGQnLAogICAgICAgIHBsYWNl
:::aG9sZGVyPScjOTk5OTk5JywgcGFuZWw9JyMwZDBkMGQnLCBzZWxlY2Npb249JyNj
:::YzMzNDQnLAogICAgICAgIGNpbnRhPScjY2MzMzQ0JywgbW9ubz1UcnVlLAogICAg
:::ICAgICMgdjIuMjk6IGJhcnJhIGRlbCDCq21hbnRlbmVyIGNsaWMgMyBzwrsgZW4g
:::ZWwgcm9qbyBkZWwgdGVtYQogICAgICAgICMgKHYyLjMwOiBsb3MgQ09OVE9STk9T
:::IHJvam9zIGRlIGJvdG9uZXMgeSBjYWphcyBzZSBSRVRJUkFST04sCiAgICAgICAg
:::IyBlbCB1c3VhcmlvIG5vIHF1ZXJpYSB0b2RvIGVuIHJvam87IGxvcyBib3JkZXMg
:::dnVlbHZlbiBhIHNlcgogICAgICAgICMgbG9zIGdyaXNlcyBkZSBzaWVtcHJlOiBj
:::YW1wb19ib3JkZSAjMzgzODM4KQogICAgICAgIGJhcnJhX2hvbGQ9JyNjYzMzNDQn
:::KSwKfQoKUExBQ0VIT0xERVJfVVJMID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29t
:::L3dhdGNoP3Y9Li4uJwpQTEFDRUhPTERFUl9CVVNRID0gKCdFc2NyaWJlIGVsIG5v
:::bWJyZSBkZSB1bmEgY2FuY2nDs24sIGFydGlzdGEgbyAnCiAgICAgICAgICAgICAg
:::ICAgICAgJ8OhbGJ1bS4uLicpCgpGVUVOVEVfVUkgPSAoJ1NlZ29lIFVJJywgOSkK
:::RlVFTlRFX0JUTiA9ICgnU2Vnb2UgVUknLCAxMCkKRlVFTlRFX0JUTl9HID0gKCdT
:::ZWdvZSBVSScsIDExKQpGVUVOVEVfTE9HID0gKCdDb25zb2xhcycsIDEwKQoKCmlm
:::IFRLX09LOgoKICAgIGNsYXNzIEFwcCh0ay5Uayk6CiAgICAgICAgIiIiVmVudGFu
:::YSBwcmluY2lwYWwgKGRpc2XDsW8gZXNwZWpvIGRlbCBtb2NrdXA6IGdydXBvcyBv
:::c2N1cm9zKS4iIiIKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY29uc3RydWNjacOzbgogICAgICAgIGRl
:::ZiBfX2luaXRfXyhzZWxmKToKICAgICAgICAgICAgaWYgZ2V0YXR0cihzeXMsICdm
:::cm96ZW4nLCBGYWxzZSk6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAg
:::IHN1cGVyKCkuX19pbml0X18oKQogICAgICAgICAgICBzZWxmLnRpdGxlKCdNdXNp
:::a0FMQU4nKQogICAgICAgICAgICBzZWxmLmdlb21ldHJ5KCc4NjB4OTIwJykKICAg
:::ICAgICAgICAgc2VsZi5taW5zaXplKDcwMCwgNzkwKQogICAgICAgICAgICBzZWxm
:::LmNvbGEgPSBxdWV1ZS5RdWV1ZSgpCiAgICAgICAgICAgIHNlbGYuX29jdXBhZG8g
:::PSBGYWxzZQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUK
:::ICAgICAgICAgICAgc2VsZi5fdGVtYV9hY3R1YWwgPSBBSlVTVEVTLmdldCgndGVt
:::YScsICdBbGFucyBUb3VjaCcpCiAgICAgICAgICAgIGlmIHNlbGYuX3RlbWFfYWN0
:::dWFsIG5vdCBpbiBURU1BUzoKICAgICAgICAgICAgICAgIHNlbGYuX3RlbWFfYWN0
:::dWFsID0gJ0FsYW5zIFRvdWNoJwogICAgICAgICAgICAjIHYyLjI2OiByZXN1bHRh
:::ZG9zIGRlIGxhIGJ1c3F1ZWRhIHkgZmFtaWxpYSBtb25vZXNwYWNpYWRhCiAgICAg
:::ICAgICAgICMgcGFyYSBlbCB0ZW1hIMKrQWxhbnMgVG91Y2jCuwogICAgICAgICAg
:::ICBzZWxmLl9yZXN1bHRhZG9zX2J1c3EgPSBbXQogICAgICAgICAgICAjIHYyLjI4
:::OiBtYW50ZW5lciBlbCBjbGljIGl6cXVpZXJkbyAzIHMgc29icmUgdW4gcmVzdWx0
:::YWRvCiAgICAgICAgICAgICMgYWJyZSBzdSBVUkwgZW4gZWwgbmF2ZWdhZG9yIHBy
:::ZWRldGVybWluYWRvCiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBOb25l
:::CiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gRmFsc2UKICAgICAgICAg
:::ICAgc2VsZi5faG9sZF9paWQgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2hvbGRf
:::dXJsID0gJycKICAgICAgICAgICAgc2VsZi5faG9sZF90aXR1bG8gPSAnJwogICAg
:::ICAgICAgICAjIHYyLjI5OiBiYXJyYSBkZSBwcm9ncmVzbyBzb2JyZSBsYSBmaWxh
:::IHB1bHNhZGEgKG5lZ3JvIGVuCiAgICAgICAgICAgICMgQ2xhcm8sIGJsYW5jbyBl
:::biBPc2N1cm8sIHJvam8gZW4gQWxhbnMgVG91Y2gpCiAgICAgICAgICAgIHNlbGYu
:::X2hvbGRfYmFyID0gTm9uZQogICAgICAgICAgICBzZWxmLl9ob2xkX21zID0gMAog
:::ICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93ID0gTm9uZQogICAgICAgICAgICBz
:::ZWxmLl9ob2xkX2luaSA9IDAuMAogICAgICAgICAgICBzZWxmLl9ob2xkX3F1ZWRh
:::bl91bHQgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2ZhbWlsaWFfbW9ub19mYW0g
:::PSBzZWxmLl9mYW1pbGlhX21vbm8oKQoKICAgICAgICAgICAgc2VsZi5fZXN0aWxv
:::ID0gdHRrLlN0eWxlKHNlbGYpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2VzdGlsby50aGVtZV91c2UoJ2NsYW0nKQogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcGFzcwoKICAgICAgICAg
:::ICAgc2VsZi5fY29uc3RydWlyKCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNhcl90
:::ZW1hKCkKICAgICAgICAgICAgc2VsZi5fY29uZWN0YXJfZXZlbnRvcygpCiAgICAg
:::ICAgICAgIFJFR0lTVFJPLmxvZyA9IGxhbWJkYSBtLCB0PSdhdmlzbyc6IHNlbGYu
:::Y29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKICAgICAgICAgICAgc2VsZi5hZnRlcig4
:::MCwgc2VsZi5fYm9tYmVhcl9jb2xhKQogICAgICAgICAgICBzZWxmLmFmdGVyKDE1
:::MCwgc2VsZi5fYXJyYW5xdWUpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGZ1ZW50ZXMgKHYyLjI2KQogICAg
:::ICAgIGRlZiBfZmFtaWxpYV9tb25vKHNlbGYpOgogICAgICAgICAgICAiIiJGYW1p
:::bGlhIG1vbm9lc3BhY2lhZGEgZGlzcG9uaWJsZSBwYXJhIGVsIHRlbWEgQWxhbnMg
:::VG91Y2guCiAgICAgICAgICAgIEVuIFdpbmRvd3Mgc2VyYSBDb25zb2xhczsgZW4g
:::TGludXgsIGxhIG1lam9yIGluc3RhbGFkYS4iIiIKICAgICAgICAgICAgaW1wb3J0
:::IHRraW50ZXIuZm9udCBhcyB0a2ZvbnQKICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgZmFtcyA9IHNldCh0a2ZvbnQuZmFtaWxpZXMoc2VsZikpCiAgICAg
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICByZXR1cm4g
:::J0NvdXJpZXIgTmV3JwogICAgICAgICAgICBmb3IgZiBpbiAoJ0NvbnNvbGFzJywg
:::J1NoYXJlIFRlY2ggTW9ubycsICdKZXRCcmFpbnMgTW9ubycsCiAgICAgICAgICAg
:::ICAgICAgICAgICAnQ2FzY2FkaWEgTW9ubycsICdDYXNjYWRpYSBDb2RlJywgJ01l
:::bmxvJywKICAgICAgICAgICAgICAgICAgICAgICdEZWphVnUgU2FucyBNb25vJywg
:::J0xpYmVyYXRpb24gTW9ubycsCiAgICAgICAgICAgICAgICAgICAgICAnTm90byBT
:::YW5zIE1vbm8nLCAnQ291cmllciBOZXcnKToKICAgICAgICAgICAgICAgIGlmIGYg
:::aW4gZmFtczoKICAgICAgICAgICAgICAgICAgICByZXR1cm4gZgogICAgICAgICAg
:::ICByZXR1cm4gJ0NvdXJpZXIgTmV3JwoKICAgICAgICBkZWYgX2Z1KHNlbGYsIHJv
:::bD0ndWknKToKICAgICAgICAgICAgIiIiRnVlbnRlIGRlbCB0ZW1hIGFjdHVhbDog
:::bW9ub2VzcGFjaWFkYSBlbiBBbGFucyBUb3VjaCAoY29tbwogICAgICAgICAgICBs
:::YSB3ZWIgZGUgVGhlU3dvcmRMYXVuY2hlcikgeSBTZWdvZSBVSSBlbiBDbGFyby9P
:::c2N1cm8uIiIiCiAgICAgICAgICAgIGlmIFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFs
:::XS5nZXQoJ21vbm8nKToKICAgICAgICAgICAgICAgIGZhbSA9IGdldGF0dHIoc2Vs
:::ZiwgJ19mYW1pbGlhX21vbm9fZmFtJywgJ0NvbnNvbGFzJykKICAgICAgICAgICAg
:::ICAgIHRhbSA9IHsndWknOiA5LCAnYnRuJzogMTAsICdidG5fZyc6IDExLAogICAg
:::ICAgICAgICAgICAgICAgICAgICdsb2cnOiAxMH0uZ2V0KHJvbCwgOSkKICAgICAg
:::ICAgICAgICAgIHJldHVybiAoZmFtLCB0YW0pCiAgICAgICAgICAgIHJldHVybiB7
:::J3VpJzogRlVFTlRFX1VJLCAnYnRuJzogRlVFTlRFX0JUTiwKICAgICAgICAgICAg
:::ICAgICAgICAnYnRuX2cnOiBGVUVOVEVfQlROX0csICdsb2cnOiBGVUVOVEVfTE9H
:::fS5nZXQocm9sLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBGVUVOVEVfVUkpCgogICAgICAg
:::IGRlZiBfZGVzY2VuZGllbnRlcyhzZWxmLCB3KToKICAgICAgICAgICAgb3V0ID0g
:::W10KICAgICAgICAgICAgZm9yIGMgaW4gdy53aW5mb19jaGlsZHJlbigpOgogICAg
:::ICAgICAgICAgICAgb3V0LmFwcGVuZChjKQogICAgICAgICAgICAgICAgb3V0LmV4
:::dGVuZChzZWxmLl9kZXNjZW5kaWVudGVzKGMpKQogICAgICAgICAgICByZXR1cm4g
:::b3V0CgogICAgICAgIGRlZiBfcmVnaXN0cmFyX2Z1ZW50ZXMoc2VsZiwgcmFpej1O
:::b25lKToKICAgICAgICAgICAgIiIiSW52ZW50YXJpbyBkZSBsb3Mgd2lkZ2V0cyBx
:::dWUgbGxldmFuIGZ1ZW50ZSwgcGFyYSBwb2RlcgogICAgICAgICAgICBjYW1iaWFy
:::IGxhIHRpcG9ncmFmaWEgYWwgY2FtYmlhciBkZSB0ZW1hIChBbGFucyBUb3VjaCB1
:::c2EKICAgICAgICAgICAgbW9ub2VzcGFjaWFkYSkuIEVsIHJvbCBzZSBkZWR1Y2Ug
:::ZGVsIHRhbWHDsW8gY29uIGVsIHF1ZSBzZQogICAgICAgICAgICBjcmVhcm9uICg5
:::PXVpLCAxMD1idG4sIDExPWJ0bl9nKSB5IGRlbCB0aXBvIChUZXh0PWxvZykuIExv
:::cwogICAgICAgICAgICBjb21ib2JveCB0dGsgdmFuIGFwYXJ0ZSwgcmVnaXN0cmFk
:::b3MgYSBtYW5vLiIiIgogICAgICAgICAgICBsaXN0YSA9IGdldGF0dHIoc2VsZiwg
:::J19yZWdfZicsIE5vbmUpCiAgICAgICAgICAgIGlmIGxpc3RhIGlzIE5vbmU6CiAg
:::ICAgICAgICAgICAgICBsaXN0YSA9IHNlbGYuX3JlZ19mID0gW10KICAgICAgICAg
:::ICAgZm9yIHcgaW4gc2VsZi5fZGVzY2VuZGllbnRlcyhyYWl6IG9yIHNlbGYpOgog
:::ICAgICAgICAgICAgICAgY2xzID0gdy53aW5mb19jbGFzcygpCiAgICAgICAgICAg
:::ICAgICBpZiBjbHMgaW4gKCdUQ29tYm9ib3gnLCAnVHJlZXZpZXcnLCAnU2Nyb2xs
:::YmFyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1Byb2dyZXNzYmFyJyk6
:::CiAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgICAgICBmID0gdy5jZ2V0KCdmb250JykKICAgICAg
:::ICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAg
:::Y29udGludWUKICAgICAgICAgICAgICAgIHRhbSA9IE5vbmUKICAgICAgICAgICAg
:::ICAgIGlmIGlzaW5zdGFuY2UoZiwgKHR1cGxlLCBsaXN0KSk6CiAgICAgICAgICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBpbnQo
:::ZlsxXSkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAg
:::ICAgICAgICAgICAgICAgICAgICB0YW0gPSBOb25lCiAgICAgICAgICAgICAgICBl
:::bHNlOgogICAgICAgICAgICAgICAgICAgIG0gPSByZS5tYXRjaChyJyg/Olx7W159
:::XSpcfXxcUyspKD86XHMrXFMrKSpccysoLT9cZCspJCcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHN0cihmKS5zdHJpcCgpKQogICAgICAgICAgICAg
:::ICAgICAgIGlmIG06CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9IGludCht
:::Lmdyb3VwKDEpKQogICAgICAgICAgICAgICAgaWYgdGFtIGlzIE5vbmU6CiAgICAg
:::ICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIGlmIGNscyA9
:::PSAnVGV4dCc6CiAgICAgICAgICAgICAgICAgICAgcm9sID0gJ2xvZycKICAgICAg
:::ICAgICAgICAgIGVsaWYgdGFtID49IDExOgogICAgICAgICAgICAgICAgICAgIHJv
:::bCA9ICdidG5fZycKICAgICAgICAgICAgICAgIGVsaWYgdGFtIDw9IDk6CiAgICAg
:::ICAgICAgICAgICAgICAgcm9sID0gJ3VpJwogICAgICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgICAgICByb2wgPSAnYnRuJwogICAgICAgICAgICAgICAg
:::bGlzdGEuYXBwZW5kKCh3LCByb2wpKQoKICAgICAgICBkZWYgX2NvbnN0cnVpcihz
:::ZWxmKToKICAgICAgICAgICAgc2VsZi5fd2cgPSB7fSAgICAgICAgICMgcmVmZXJl
:::bmNpYXMgcGFyYSBlbCB0ZW1hCiAgICAgICAgICAgIHNlbGYuX2J0bnMgPSBbXSAg
:::ICAgICAjIGJvdG9uZXMgcGxhbm9zIChwYXJhIGhvdmVyL3RlbWEpCiAgICAgICAg
:::ICAgIHNlbGYuX3JlZ19mID0gW10gICAgICAjIHdpZGdldHMgY29uIGZ1ZW50ZSAo
:::cGFyYSBjYW1iaWFyIHRlbWEpCiAgICAgICAgICAgIG1hcmNvID0gdGsuRnJhbWUo
:::c2VsZikKICAgICAgICAgICAgbWFyY28ucGFjayhmaWxsPSdib3RoJywgZXhwYW5k
:::PVRydWUsIHBhZHg9MTAsIHBhZHk9OCkKICAgICAgICAgICAgc2VsZi5fd2dbJ21h
:::cmNvJ10gPSBtYXJjbwogICAgICAgICAgICBtYXJjby5jb2x1bW5jb25maWd1cmUo
:::MCwgd2VpZ2h0PTEpCgogICAgICAgICAgICAjIC0tLSBmaWxhIFRlbWEgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAg
:::ICAgICAgIGYwID0gdGsuRnJhbWUobWFyY28pCiAgICAgICAgICAgIGYwLmdyaWQo
:::cm93PTEsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0oMCwgNikpCiAgICAg
:::ICAgICAgIHNlbGYuX3dnWydmMCddID0gZjAKICAgICAgICAgICAgc2VsZi5fd2db
:::J2xibF90ZW1hJ10gPSB0ay5MYWJlbChmMCwgdGV4dD0nVGVtYTonLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5f
:::ZnUoJ3VpJykpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfdGVtYSddLnBhY2so
:::c2lkZT0nbGVmdCcpCiAgICAgICAgICAgIHNlbGYuY21iX3RlbWEgPSB0dGsuQ29t
:::Ym9ib3goCiAgICAgICAgICAgICAgICBmMCwgdmFsdWVzPWxpc3QoVEVNQVMpLCBz
:::dGF0ZT0ncmVhZG9ubHknLCB3aWR0aD0xMywKICAgICAgICAgICAgICAgIGZvbnQ9
:::c2VsZi5fZnUoJ3VpJyksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAgICAgICAg
:::ICBzZWxmLmNtYl90ZW1hLnNldChzZWxmLl90ZW1hX2FjdHVhbCkKICAgICAgICAg
:::ICAgc2VsZi5jbWJfdGVtYS5wYWNrKHNpZGU9J2xlZnQnLCBwYWR4PSg4LCAwKSwg
:::aXBhZHk9MikKICAgICAgICAgICAgIyB2Mi4yNTogYm90w7NuIE9wY2lvbmVzIChj
:::YXJwZXRhLCBhY3R1YWxpemFyL3JlcGFyYXIsCiAgICAgICAgICAgICMgZGVzaW5z
:::dGFsYXIpLiBJZ3VhbCBlbiBXaW5kb3dzIHkgTGludXggKG1pc21hIGFwcCkuCiAg
:::ICAgICAgICAgIHNlbGYuYnRuX29wY2lvbmVzID0gc2VsZi5fYm90b24oZjAsICdP
:::cGNpb25lcycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc2VsZi5fYWJyaXJfb3BjaW9uZXMpCiAgICAgICAgICAgIHNlbGYuYnRu
:::X29wY2lvbmVzLnBhY2soc2lkZT0ncmlnaHQnLCBpcGFkeT0zKQogICAgICAgICAg
:::ICAjIHYyLjI3OiBjb2xhcHNhciAvIHZvbHZlciBhIG1vc3RyYXIgZWwgYnVzY2Fk
:::b3IgZGUgY2FuY2lvbmVzCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c3FfdG9nZ2xl
:::ID0gc2VsZi5fYm90b24oZjAsICdPY3VsdGFyIGJ1c2NhZG9yJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hbHRl
:::cm5hcl9idXNjYWRvcikKICAgICAgICAgICAgc2VsZi5idG5fYnVzcV90b2dnbGUu
:::cGFjayhzaWRlPSdyaWdodCcsIHBhZHg9KDAsIDgpLCBpcGFkeT0zKQogICAgICAg
:::ICAgICAjIHYyLjI2OiBjaW50YSByb2phIHN1cGVyaW9yLCBpbWl0YSBlbCBib3Jk
:::ZSBkZWwgbmF2YmFyIGRlCiAgICAgICAgICAgICMgVGhlU3dvcmRMYXVuY2hlcjsg
:::c29sbyBzZSB2ZSBlbiBlbCB0ZW1hIMKrQWxhbnMgVG91Y2jCuy4KICAgICAgICAg
:::ICAgIyB2Mi4yNzogZmlsYSBwcm9waWEgZGVsIGdyaWQgKGZpbGEgMCksIG9jdXBh
:::IFRPRE8gZWwgYW5jaG8KICAgICAgICAgICAgIyBkZSBsYSB2ZW50YW5hLCBjb21v
:::IGVsIGJvcmRlci1ib3R0b20gZGUgbGEgd2ViCiAgICAgICAgICAgIHNlbGYuY2lu
:::dGEgPSB0ay5GcmFtZShtYXJjbywgaGVpZ2h0PTIsIGJkPTAsIGhpZ2hsaWdodHRo
:::aWNrbmVzcz0wKQogICAgICAgICAgICBzZWxmLmNpbnRhLmdyaWQocm93PTAsIGNv
:::bHVtbj0wLCBzdGlja3k9J2V3JykKICAgICAgICAgICAgc2VsZi5fd2dbJ2NpbnRh
:::J10gPSBzZWxmLmNpbnRhCgogICAgICAgICAgICAjIC0tLSBncnVwbzogVVJMIGRl
:::IFlvdVR1YmUgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAg
:::ICAgICAgICAgIGd1ID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nVVJMIGRl
:::IFlvdVR1YmUnLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBndS5n
:::cmlkKHJvdz0yLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAg
:::ICAgICAgc2VsZi5fd2dbJ2d1J10gPSBndQogICAgICAgICAgICBndS5jb2x1bW5j
:::b25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYuZW50X3VybCA9
:::IHRrLkVudHJ5KGd1LCBmb250PUZVRU5URV9VSSwgcmVsaWVmPSdmbGF0JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaGlnaGxpZ2h0dGhpY2tu
:::ZXNzPTEpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5ncmlkKHJvdz0wLCBjb2x1
:::bW49MCwgc3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHBhZHg9OCwgcGFkeT04LCBpcGFkeT01KQogICAgICAgICAgICBzZWxmLl9wb25l
:::cl9wbGFjZWhvbGRlcigpCiAgICAgICAgICAgICMgdjIuMTI6IGJvdG9uIFBlZ2Fy
:::IChwZWdhIGVsIGVubGFjZSBkZWwgcG9ydGFwYXBlbGVzKSArIFgKICAgICAgICAg
:::ICAgc2VsZi5idG5fcGVnYXIgPSBzZWxmLl9ib3RvbihndSwgJ1BlZ2FyJywgc2Vs
:::Zi5fcGVnYXJfdXJsKQogICAgICAgICAgICBzZWxmLmJ0bl9wZWdhci5ncmlkKHJv
:::dz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywgcGFkeD0oMCwgNCksCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgaXBhZHk9MykKICAgICAgICAgICAgc2Vs
:::Zi5idG5feCA9IHNlbGYuX2JvdG9uKGd1LCAnWCcsIHNlbGYuX2xpbXBpYXJfdXJs
:::LCB3aWR0aD0zKQogICAgICAgICAgICBzZWxmLmJ0bl94LmdyaWQocm93PTAsIGNv
:::bHVtbj0yLCBzdGlja3k9J2UnLCBwYWR4PSgwLCA4KSwgaXBhZHk9MykKCiAgICAg
:::ICAgICAgICMgLS0tIGdydXBvOiBCdXNjYXIgY2FuY2lvbmVzIGVuIFlvdVR1YmUg
:::TXVzaWMgKHYyLjI2LzI3KSAtLS0tLS0KICAgICAgICAgICAgIyBCdXNjYSBwb3Ig
:::bm9tYnJlIGVuIG11c2ljLnlvdXR1YmUuY29tIChmaWx0cm8gb2ZpY2lhbCBkZQog
:::ICAgICAgICAgICAjIENBTkNJT05FUzsgc2kgbm8sIHJlaW50ZW50YSBlbiBZb3VU
:::dWJlKSwgc2luIHBlZ2FyIFVSTCBuaQogICAgICAgICAgICAjIGFicmlyIGVsIG5h
:::dmVnYWRvci4gUmVzdWx0YWRvcyBlbiB0YWJsYTsgc2UgZWxpZ2VuIHVuYSBvCiAg
:::ICAgICAgICAgICMgdmFyaWFzIChDdHJsK2NsaWMpIHkgc2UgZGVzY2FyZ2FuIGVu
:::IGNvbGEuIEVsIGdydXBvIHNlCiAgICAgICAgICAgICMgcHVlZGUgY29sYXBzYXIg
:::Y29uIMKrT2N1bHRhciBidXNjYWRvcsK7ICh2Mi4yNykuCiAgICAgICAgICAgIGdi
:::ID0gdGsuTGFiZWxGcmFtZSgKICAgICAgICAgICAgICAgIG1hcmNvLAogICAgICAg
:::ICAgICAgICAgdGV4dD0nQnVzY2FyIGNhbmNpb25lcyBlbiBZb3VUdWJlIE11c2lj
:::JywKICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJyksIHJlbGllZj0n
:::c29saWQnLCBiZD0xKQogICAgICAgICAgICBnYi5ncmlkKHJvdz0zLCBjb2x1bW49
:::MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2di
:::J10gPSBnYgogICAgICAgICAgICBnYi5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0
:::PTEpCiAgICAgICAgICAgIGZidSA9IHRrLkZyYW1lKGdiKQogICAgICAgICAgICBm
:::YnUuZ3JpZChyb3c9MCwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSdl
:::dycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAgICAgcGFkeT0oOCwgNCkpCiAg
:::ICAgICAgICAgIHNlbGYuX3dnWydmYnUnXSA9IGZidQogICAgICAgICAgICBmYnUu
:::Y29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmVu
:::dF9idXNxID0gdGsuRW50cnkoZmJ1LCBmb250PXNlbGYuX2Z1KCd1aScpLCByZWxp
:::ZWY9J2ZsYXQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::aGlnaGxpZ2h0dGhpY2tuZXNzPTEpCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3Eu
:::Z3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBpcGFkeT01KQogICAg
:::ICAgICAgICBzZWxmLl9lbl9waF9idXNxID0gVHJ1ZQogICAgICAgICAgICBzZWxm
:::Ll9wb25lcl9waF9idXNxKCkKICAgICAgICAgICAgc2VsZi5idG5fYnVzY2FyID0g
:::c2VsZi5fYm90b24oZmJ1LCAnQnVzY2FyJywgc2VsZi5fYWNjaW9uX2J1c2NhcikK
:::ICAgICAgICAgICAgc2VsZi5idG5fYnVzY2FyLmdyaWQocm93PTAsIGNvbHVtbj0x
:::LCBzdGlja3k9J2UnLCBwYWR4PSg2LCAwKSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5idG5fYnVzcV94
:::ID0gc2VsZi5fYm90b24oZmJ1LCAnWCcsIHNlbGYuX2xpbXBpYXJfYnVzcSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgd2lkdGg9MykK
:::ICAgICAgICAgICAgc2VsZi5idG5fYnVzcV94LmdyaWQocm93PTAsIGNvbHVtbj0y
:::LCBzdGlja3k9J2UnLCBwYWR4PSg0LCAwKSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgaXBhZHk9MykKICAgICAgICAgICAgZnJlcyA9IHRrLkZyYW1l
:::KGdiKQogICAgICAgICAgICBmcmVzLmdyaWQocm93PTEsIGNvbHVtbj0wLCBjb2x1
:::bW5zcGFuPTIsIHN0aWNreT0nbnNldycsIHBhZHg9OCwKICAgICAgICAgICAgICAg
:::ICAgICAgIHBhZHk9KDAsIDQpKQogICAgICAgICAgICBzZWxmLl93Z1snZnJlcydd
:::ID0gZnJlcwogICAgICAgICAgICBmcmVzLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWln
:::aHQ9MSkKICAgICAgICAgICAgZnJlcy5yb3djb25maWd1cmUoMCwgd2VpZ2h0PTEp
:::CiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EgPSB0dGsuVHJlZXZpZXcoCiAgICAg
:::ICAgICAgICAgICBmcmVzLCBjb2x1bW5zPSgndGl0dWxvJywgJ2NhbmFsJywgJ2R1
:::cmFjaW9uJyksCiAgICAgICAgICAgICAgICBzaG93PSdoZWFkaW5ncycsIGhlaWdo
:::dD01LCBzZWxlY3Rtb2RlPSdleHRlbmRlZCcsCiAgICAgICAgICAgICAgICBzdHls
:::ZT0nUmVzdWx0YWRvcy5UcmVldmlldycpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1
:::c3EuaGVhZGluZygndGl0dWxvJywgdGV4dD0nQ2FuY2nDs24nKQogICAgICAgICAg
:::ICBzZWxmLnRydl9idXNxLmhlYWRpbmcoJ2NhbmFsJywgdGV4dD0nQ2FuYWwnKQog
:::ICAgICAgICAgICBzZWxmLnRydl9idXNxLmhlYWRpbmcoJ2R1cmFjaW9uJywgdGV4
:::dD0nRHVyLicpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29sdW1uKCd0aXR1
:::bG8nLCB3aWR0aD0zODAsIGFuY2hvcj0ndycpCiAgICAgICAgICAgIHNlbGYudHJ2
:::X2J1c3EuY29sdW1uKCdjYW5hbCcsIHdpZHRoPTE1MCwgYW5jaG9yPSd3JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RyZXRjaD1GYWxzZSkKICAg
:::ICAgICAgICAgc2VsZi50cnZfYnVzcS5jb2x1bW4oJ2R1cmFjaW9uJywgd2lkdGg9
:::NjIsIGFuY2hvcj0nY2VudGVyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RyZXRjaD1GYWxzZSkKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSduc2V3JykKICAgICAgICAgICAg
:::c2IgPSB0dGsuU2Nyb2xsYmFyKGZyZXMsIG9yaWVudD0ndmVydGljYWwnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgY29tbWFuZD1zZWxmLnRydl9idXNx
:::Lnl2aWV3LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3R5bGU9J2d4
:::LlZlcnRpY2FsLlRTY3JvbGxiYXInKQogICAgICAgICAgICBzYi5ncmlkKHJvdz0w
:::LCBjb2x1bW49MSwgc3RpY2t5PSducycpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1
:::c3EuY29uZmlndXJlKHlzY3JvbGxjb21tYW5kPXNiLnNldCkKICAgICAgICAgICAg
:::ZmFjYyA9IHRrLkZyYW1lKGdiKQogICAgICAgICAgICBmYWNjLmdyaWQocm93PTIs
:::IGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsIHN0aWNreT0nZXcnLCBwYWR4PTgsCiAg
:::ICAgICAgICAgICAgICAgICAgICBwYWR5PSgwLCA2KSkKICAgICAgICAgICAgc2Vs
:::Zi5fd2dbJ2ZhY2MnXSA9IGZhY2MKICAgICAgICAgICAgc2VsZi5idG5fZGVzY19z
:::ZWwgPSBzZWxmLl9ib3RvbihmYWNjLCAnRGVzY2FyZ2FyIHNlbGVjY2lvbmFkYXMn
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNl
:::bGYuX2FjY2lvbl9kZXNjX3NlbGVjY2lvbikKICAgICAgICAgICAgc2VsZi5idG5f
:::ZGVzY19zZWwuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIGlwYWR5
:::PTMpCiAgICAgICAgICAgIHNlbGYuYnRuX3VzYXJfcmVzID0gc2VsZi5fYm90b24o
:::ZmFjYywgJ1BvbmVyIGVuIGxhIFVSTCcsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc2VsZi5fYWNjaW9uX3VzYXJfcmVzdWx0YWRv
:::KQogICAgICAgICAgICBzZWxmLmJ0bl91c2FyX3Jlcy5ncmlkKHJvdz0wLCBjb2x1
:::bW49MSwgc3RpY2t5PSd3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBwYWR4PSg4LCAwKSwgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5sYmxf
:::YnVzcSA9IHRrLkxhYmVsKAogICAgICAgICAgICAgICAgZmFjYywgdGV4dD0nQ3Ry
:::bCtjbGljOiBlbGVnaXIgdmFyaWFzIMK3IGRvYmxlIGNsaWM6ICcKICAgICAgICAg
:::ICAgICAgICd2ZXJsYSBlbiBsYSBVUkwnLCBmb250PXNlbGYuX2Z1KCd1aScpLCBh
:::bmNob3I9J2UnKQogICAgICAgICAgICBzZWxmLmxibF9idXNxLmdyaWQocm93PTAs
:::IGNvbHVtbj0yLCBzdGlja3k9J2UnLCBwYWR4PSg4LCAwKSkKCiAgICAgICAgICAg
:::ICMgLS0tIGdydXBvOiBGb3JtYXRvIHkgY2FsaWRhZCAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ2YgPSB0ay5MYWJlbEZyYW1l
:::KG1hcmNvLCB0ZXh0PSdGb3JtYXRvIHkgY2FsaWRhZCcsIGZvbnQ9RlVFTlRFX1VJ
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdzb2xpZCcs
:::IGJkPTEpCiAgICAgICAgICAgIGdmLmdyaWQocm93PTQsIGNvbHVtbj0wLCBzdGlj
:::a3k9J2V3JywgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1snZ2YnXSA9IGdm
:::CiAgICAgICAgICAgIGdmLmNvbHVtbmNvbmZpZ3VyZSgxLCB3ZWlnaHQ9MSkKICAg
:::ICAgICAgICAgc2VsZi5fd2dbJ2xibF9mbXQnXSA9IHRrLkxhYmVsKGdmLCB0ZXh0
:::PSdGb3JtYXRvOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBzZWxmLl93
:::Z1snbGJsX2ZtdCddLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J3cnLCBw
:::YWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0byA9IHR0
:::ay5Db21ib2JveCgKICAgICAgICAgICAgICAgIGdmLCB2YWx1ZXM9W2ZbJ3RleHRv
:::J10gZm9yIGYgaW4gRk9STUFUT1MudmFsdWVzKCldLAogICAgICAgICAgICAgICAg
:::c3RhdGU9J3JlYWRvbmx5JywgZm9udD1GVUVOVEVfVUksIHN0eWxlPSdneC5UQ29t
:::Ym9ib3gnKQogICAgICAgICAgICBzZWxmLmNtYl9mb3JtYXRvLmdyaWQocm93PTAs
:::IGNvbHVtbj0xLCBzdGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHBhZHg9OCwgcGFkeT01LCBpcGFkeT0yKQogICAgICAgICAgICBz
:::ZWxmLl93Z1snbGJsX2NhbCddID0gdGsuTGFiZWwoZ2YsIHRleHQ9J0NhbGlkYWQ6
:::JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY2Fs
:::J10uZ3JpZChyb3c9MSwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9OCwgcGFk
:::eT01KQogICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkID0gdHRrLkNvbWJvYm94
:::KAogICAgICAgICAgICAgICAgZ2YsIHN0YXRlPSdyZWFkb25seScsIGZvbnQ9RlVF
:::TlRFX1VJLCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAgICAgICAgICAgc2VsZi5j
:::bWJfY2FsaWRhZC5ncmlkKHJvdz0xLCBjb2x1bW49MSwgc3RpY2t5PSdldycsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9NSwg
:::aXBhZHk9MikKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYXInXSA9IHRrLkxh
:::YmVsKGdmLCB0ZXh0PSdDYXJwZXRhOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAg
:::ICAgICBzZWxmLl93Z1snbGJsX2NhciddLmdyaWQocm93PTIsIGNvbHVtbj0wLCBz
:::dGlja3k9J3cnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgZmMgPSB0ay5G
:::cmFtZShnZikKICAgICAgICAgICAgZmMuZ3JpZChyb3c9MiwgY29sdW1uPTEsIHN0
:::aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2db
:::J2ZjJ10gPSBmYwogICAgICAgICAgICBmYy5jb2x1bW5jb25maWd1cmUoMCwgd2Vp
:::Z2h0PTEpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEgPSB0ay5FbnRyeShm
:::YywgZm9udD1GVUVOVEVfVUksIHJlbGllZj0nZmxhdCcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHR0aGlja25lc3M9MSkK
:::ICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YS5ncmlkKHJvdz0wLCBjb2x1bW49
:::MCwgc3RpY2t5PSdldycsIGlwYWR5PTQpCiAgICAgICAgICAgIHNlbGYuZW50X2Nh
:::cnBldGEuaW5zZXJ0KDAsIEFKVVNURVNbJ2Rlc3Rpbm8nXSkKICAgICAgICAgICAg
:::c2VsZi5idG5fY2FtYmlhciA9IHNlbGYuX2JvdG9uKGZjLCAnQ2FtYmlhci4uLics
:::IHNlbGYuX2NhbWJpYXJfY2FycGV0YSkKICAgICAgICAgICAgc2VsZi5idG5fY2Ft
:::Ymlhci5ncmlkKHJvdz0wLCBjb2x1bW49MSwgcGFkeD0oOCwgMCksIGlwYWR5PTMp
:::CiAgICAgICAgICAgIHNlbGYuYnRuX2FicmlyID0gc2VsZi5fYm90b24oZmMsICdB
:::YnJpcicsIHNlbGYuX2FicmlyX2Rlc3Rpbm8sIHdpZHRoPTUpCiAgICAgICAgICAg
:::IHNlbGYuYnRuX2FicmlyLmdyaWQocm93PTAsIGNvbHVtbj0yLCBwYWR4PSg2LCAw
:::KSwgaXBhZHk9MykKCiAgICAgICAgICAgIHNlbGYudmFyX2VtYmViZXIgPSB0ay5C
:::b29sZWFuVmFyKHZhbHVlPWJvb2woQUpVU1RFUy5nZXQoJ2VtYmViZXInLCBUcnVl
:::KSkpCiAgICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIgPSB0ay5DaGVja2J1dHRv
:::bigKICAgICAgICAgICAgICAgIGdmLCB0ZXh0PSdFbWJlYmVyIGNhcsOhdHVsYSwg
:::YXJ0aXN0YSB5IMOhbGJ1bScsCiAgICAgICAgICAgICAgICB2YXJpYWJsZT1zZWxm
:::LnZhcl9lbWJlYmVyLCBmb250PUZVRU5URV9VSSwgYW5jaG9yPSd3JywKICAgICAg
:::ICAgICAgICAgIHJlbGllZj0nZmxhdCcsIGhpZ2hsaWdodHRoaWNrbmVzcz0wLCBi
:::ZD0wKQogICAgICAgICAgICBzZWxmLmNoa19lbWJlYmVyLmdyaWQocm93PTMsIGNv
:::bHVtbj0wLCBjb2x1bW5zcGFuPTIsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5PSgyLCA2KSkKCiAgICAg
:::ICAgICAgICMgLS0tIGdydXBvOiBlc3RpbWFjacOzbiAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGdlID0gdGsuTGFi
:::ZWxGcmFtZShtYXJjbywgdGV4dD0nRXN0aW1hY2nDs24nLCBmb250PUZVRU5URV9V
:::SSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQn
:::LCBiZD0xKQogICAgICAgICAgICBnZS5ncmlkKHJvdz01LCBjb2x1bW49MCwgc3Rp
:::Y2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2dlJ10gPSBn
:::ZQogICAgICAgICAgICBnZS5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAg
:::ICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24gPSB0ay5MYWJlbCgKICAgICAg
:::ICAgICAgICAgIGdlLCB0ZXh0PSdJbnRyb2R1Y2UgdW5hIFVSTCB5IHB1bHNhIEVz
:::dGltYXIuJywKICAgICAgICAgICAgICAgIGZvbnQ9RlVFTlRFX1VJLCBhbmNob3I9
:::J3cnKQogICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uLmdyaWQocm93PTAs
:::IGNvbHVtbj0wLCBzdGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT02KQogICAgICAgICAgICBzZWxmLmJ0
:::bl9lc3RpbWFyID0gc2VsZi5fYm90b24oZ2UsICdFc3RpbWFyIHRhbWFubycsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9h
:::Y2Npb25fZXN0aW1hcikKICAgICAgICAgICAgc2VsZi5idG5fZXN0aW1hci5ncmlk
:::KHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHBhZHg9OCwgaXBhZHk9MykKCiAgICAgICAgICAgICMg
:::LS0tIGJvdG9uZXMgZ3JhbmRlcyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2VsZi5idG5fZGVzY2FyZ2FyID0g
:::c2VsZi5fYm90b24obWFyY28sICdEZXNjYXJnYXIgeSBjb252ZXJ0aXInLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9h
:::Y2Npb25fZGVzY2FyZ2FyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmdWVudGU9RlVFTlRFX0JUTl9HLCBhbHRvPTIpCiAgICAg
:::ICAgICAgIHNlbGYuYnRuX2Rlc2Nhcmdhci5ncmlkKHJvdz02LCBjb2x1bW49MCwg
:::c3RpY2t5PSdldycsIHBhZHk9KDcsIDQpKQogICAgICAgICAgICBzZWxmLmJ0bl9j
:::b21wcm9iYXIgPSBzZWxmLl9ib3RvbigKICAgICAgICAgICAgICAgIG1hcmNvLCAn
:::Q29tcHJvYmFyIGNhbGlkYWQgZGUgbGEgY2FycGV0YScsCiAgICAgICAgICAgICAg
:::ICBzZWxmLl9hY2Npb25fY29tcHJvYmFyLCBmdWVudGU9RlVFTlRFX0JUTikKICAg
:::ICAgICAgICAgc2VsZi5idG5fY29tcHJvYmFyLmdyaWQocm93PTcsIGNvbHVtbj0w
:::LCBzdGlja3k9J2V3JywgcGFkeT0zKQoKICAgICAgICAgICAgIyAtLS0gZXN0YWRv
:::ICsgYmFycmEgZGUgcHJvZ3Jlc28gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0KICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvID0gdGsuTGFiZWwobWFy
:::Y28sIHRleHQ9JycsIGZvbnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBhbmNob3I9J3cnKQogICAgICAgICAgICBzZWxm
:::LmxibF9lc3RhZG8uZ3JpZChyb3c9OCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBw
:::YWR5PSg0LCAwKSkKICAgICAgICAgICAgc2VsZi5iYXJyYSA9IHR0ay5Qcm9ncmVz
:::c2JhcigKICAgICAgICAgICAgICAgIG1hcmNvLCBtYXhpbXVtPTEwMCwgc3R5bGU9
:::J2d4Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJykKICAgICAgICAgICAgc2VsZi5i
:::YXJyYS5ncmlkKHJvdz05LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDIs
:::IDQpKQoKICAgICAgICAgICAgIyAtLS0gcmVnaXN0cm8gKGxvZykgLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAg
:::c2VsZi50eHRfbG9nID0gU2Nyb2xsZWRUZXh0KG1hcmNvLCBmb250PUZVRU5URV9M
:::T0csIGhlaWdodD0xMCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHJlbGllZj0nZmxhdCcsIGJkPTAsIHdyYXA9J3dvcmQnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RhdGU9J2Rpc2FibGVk
:::JykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmdyaWQocm93PTEwLCBjb2x1bW49
:::MCwgc3RpY2t5PSduc2V3JykKICAgICAgICAgICAgbWFyY28ucm93Y29uZmlndXJl
:::KDEwLCB3ZWlnaHQ9MSkKICAgICAgICAgICAgZm9yIHRhZywgY29uZiBpbiAoCiAg
:::ICAgICAgICAgICAgICAgICAgKCdpbmZvJywge30pLAogICAgICAgICAgICAgICAg
:::ICAgICgnZ3JpcycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ3RpdHVsbycs
:::IHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ29rJywge30pLAogICAgICAgICAg
:::ICAgICAgICAgICgnYXZpc28nLCB7fSksCiAgICAgICAgICAgICAgICAgICAgKCdl
:::cnJvcicsIHt9KSk6CiAgICAgICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2Nv
:::bmZpZ3VyZSh0YWcsIGNvbmYpCgogICAgICAgICAgICAjIHNpbmNyb25pemFyIHZh
:::bG9yZXMgZ3VhcmRhZG9zCiAgICAgICAgICAgIGZtdCA9IEFKVVNURVMuZ2V0KCdm
:::b3JtYXRvJywgJ0FBQycpCiAgICAgICAgICAgIGlmIGZtdCBub3QgaW4gRk9STUFU
:::T1M6CiAgICAgICAgICAgICAgICBmbXQgPSAnQUFDJwogICAgICAgICAgICBzZWxm
:::LmNtYl9mb3JtYXRvLnNldChGT1JNQVRPU1tmbXRdWyd0ZXh0byddKQogICAgICAg
:::ICAgICBzZWxmLl9yZWNhcmdhcl9jYWxpZGFkZXMoZm10LCBBSlVTVEVTLmdldCgn
:::Y2FsaWRhZCcpKQogICAgICAgICAgICAjIHYyLjI5OiBRVUlUQURPIGVsIGRlc3Bs
:::ZWdhYmxlIGRlIGNvb2tpZXMgKHNpIGVuIGFqdXN0ZXMuanNvbgogICAgICAgICAg
:::ICAjIHF1ZWTDsyB1biBuYXZlZ2Fkb3IgZ3VhcmRhZG8gZGUgdmVyc2lvbmVzIGFu
:::dGVyaW9yZXMsCiAgICAgICAgICAgICMgX2FudGlfYm90IGxvIHNpZ3VlIHVzYW5k
:::byBlbiBzaWxlbmNpbykKICAgICAgICAgICAgIyByZWdpc3RyYXIgY29tYm9ib3gg
:::dHRrIChlbCBpbnZlbnRhcmlvIGRlIGZ1ZW50ZXMgbG9zIHNhbHRhKQogICAgICAg
:::ICAgICBzZWxmLl9yZWdfZiArPSBbKHcsICd1aScpIGZvciB3IGluCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAoc2VsZi5jbWJfdGVtYSwgc2VsZi5jbWJfZm9y
:::bWF0bywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmNtYl9jYWxp
:::ZGFkKV0KICAgICAgICAgICAgIyB2Mi4yNjogaW52ZW50YXJpbyBkZSBmdWVudGVz
:::IGRlIGxhIHZlbnRhbmEgcHJpbmNpcGFsCiAgICAgICAgICAgIHNlbGYuX3JlZ2lz
:::dHJhcl9mdWVudGVzKCkKICAgICAgICAgICAgIyB2Mi4yNzogcmVjdXBlcmFyIGVs
:::IGVzdGFkbyBndWFyZGFkbyBkZWwgYnVzY2Fkb3IKICAgICAgICAgICAgc2VsZi5f
:::dmVyX2J1c2NhZG9yKG5vdCBBSlVTVEVTLmdldCgnYnVzY2Fkb3Jfb2N1bHRvJywg
:::RmFsc2UpKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLSBoZWxwZXJzIHdpZGdldHMKICAgICAgICBkZWYg
:::X2JvdG9uKHNlbGYsIHBhZHJlLCB0ZXh0bywgY21kLCB3aWR0aD1Ob25lLCBmdWVu
:::dGU9Tm9uZSwKICAgICAgICAgICAgICAgICAgIGFsdG89MSk6CiAgICAgICAgICAg
:::IGlmIGZ1ZW50ZSBpcyBOb25lOgogICAgICAgICAgICAgICAgZnVlbnRlID0gc2Vs
:::Zi5fZnUoJ2J0bicpCiAgICAgICAgICAgIGIgPSB0ay5CdXR0b24ocGFkcmUsIHRl
:::eHQ9dGV4dG8sIGNvbW1hbmQ9Y21kLCBmb250PWZ1ZW50ZSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQnLCBiZD0wLCBjdXJzb3I9J2hhbmQy
:::JywgaGVpZ2h0PWFsdG8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgYWN0aXZl
:::Zm9yZWdyb3VuZD0nI2ZmZmZmZicsIHRha2Vmb2N1cz0wKQogICAgICAgICAgICBp
:::ZiB3aWR0aDoKICAgICAgICAgICAgICAgIGIuY29uZmlndXJlKHdpZHRoPXdpZHRo
:::KQogICAgICAgICAgICBiLmJpbmQoJzxFbnRlcj4nLCBsYW1iZGEgZSwgdz1iOiB3
:::LmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPVRFTUFTW3NlbGYuX3RlbWFf
:::YWN0dWFsXVsnYm90b25fYWN0J10pKQogICAgICAgICAgICBiLmJpbmQoJzxMZWF2
:::ZT4nLCBsYW1iZGEgZSwgdz1iOiB3LmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAg
:::IGJnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsnYm90b24nXSkpCiAgICAgICAg
:::ICAgIHNlbGYuX2J0bnMuYXBwZW5kKGIpCiAgICAgICAgICAgIHJldHVybiBiCgog
:::ICAgICAgIGRlZiBfcG9uZXJfcGxhY2Vob2xkZXIoc2VsZik6CiAgICAgICAgICAg
:::IGlmIG5vdCBzZWxmLmVudF91cmwuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxm
:::Ll9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgICAgIHNlbGYuZW50
:::X3VybC5pbnNlcnQoMCwgUExBQ0VIT0xERVJfVVJMKQoKICAgICAgICBkZWYgX2xp
:::bXBpYXJfdXJsKHNlbGYpOgogICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRl
:::KDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZm9jdXNfc2V0KCkK
:::CiAgICAgICAgZGVmIF9wZWdhcl91cmwoc2VsZik6CiAgICAgICAgICAgICIiInYy
:::LjEyOiBwZWdhIGVuIGVsIGNhbXBvIGxhIFVSTCBjb3BpYWRhIGFsIHBvcnRhcGFw
:::ZWxlcy4KICAgICAgICAgICAgU2kgZWwgcG9ydGFwYXBlbGVzIHRyYWUgdGV4dG8g
:::Y29uIHVuIGVubGFjZSBkZW50cm8gKHAuIGVqLgogICAgICAgICAgICAnbWlyYSBl
:::c3RvIGh0dHBzOi8vLi4uJyksIHNlIHF1ZWRhIHNvbG8gY29uIGVsIGVubGFjZS4i
:::IiIKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdGV4dG8gPSAoc2Vs
:::Zi5jbGlwYm9hcmRfZ2V0KCkgb3IgJycpLnN0cmlwKCkKICAgICAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHRleHRvID0gJycKICAgICAg
:::ICAgICAgaWYgbm90IHRleHRvOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdF
:::bCBwb3J0YXBhcGVsZXMgZXN0w6EgdmFjw61vIG8gbm8gdGllbmUgdGV4dG8uJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQogICAgICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgICAgIG0gPSByZS5zZWFyY2gocidodHRwcz86Ly9b
:::XlxzIlwnXSsnLCB0ZXh0bywgcmUuSSkKICAgICAgICAgICAgaWYgbToKICAgICAg
:::ICAgICAgICAgIHRleHRvID0gbS5ncm91cCgwKQogICAgICAgICAgICBzZWxmLmVu
:::dF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF91cmwu
:::aW5zZXJ0KDAsIHRleHRvKQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRl
:::ciA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRl
:::cigpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5mb2N1c19zZXQoKQoKICAgICAg
:::ICBkZWYgX3Jlc2V0X3VybChzZWxmKToKICAgICAgICAgICAgIiIiRGVqYSBlbCBj
:::YW1wbyBkZSBVUkwgdmFjw61vIGNvbiBzdSBwbGFjZWhvbGRlciAodHJhcyB1biDD
:::qXhpdG8pLiIiIgogICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdl
:::bmQnKQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAg
:::ICAgICAgICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICBz
:::ZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQoKICAgICAgICAjIC0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBiw7pzcXVlZGEgKHYyLjI2KQogICAg
:::ICAgIGRlZiBfcG9uZXJfcGhfYnVzcShzZWxmKToKICAgICAgICAgICAgaWYgbm90
:::IHNlbGYuZW50X2J1c3EuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9w
:::aF9idXNxID0gVHJ1ZQogICAgICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5pbnNl
:::cnQoMCwgUExBQ0VIT0xERVJfQlVTUSkKICAgICAgICAgICAgICAgIHNlbGYuX3Jl
:::ZnJlc2Nhcl9waF9idXNxKCkKCiAgICAgICAgZGVmIF9yZWZyZXNjYXJfcGhfYnVz
:::cShzZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFs
:::XQogICAgICAgICAgICBpZiBnZXRhdHRyKHNlbGYsICdfZW5fcGhfYnVzcScsIEZh
:::bHNlKToKICAgICAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuY29uZmlndXJlKGZn
:::PXRbJ3BsYWNlaG9sZGVyJ10pCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICBzZWxmLmVudF9idXNxLmNvbmZpZ3VyZShmZz10Wyd0ZXh0byddKQoKICAg
:::ICAgICBkZWYgX2xpbXBpYXJfYnVzcShzZWxmKToKICAgICAgICAgICAgc2VsZi5l
:::bnRfYnVzcS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuX2VuX3Bo
:::X2J1c3EgPSBGYWxzZQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGhfYnVz
:::cSgpCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuZm9jdXNfc2V0KCkKCiAgICAg
:::ICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tIGNvbGFwc2FyIGVsIGJ1c2NhZG9yICh2
:::Mi4yNykKICAgICAgICBkZWYgX3Zlcl9idXNjYWRvcihzZWxmLCB2aXNpYmxlKToK
:::ICAgICAgICAgICAgIiIiTXVlc3RyYSB1IG9jdWx0YSBlbCBncnVwbyBkZWwgYnVz
:::Y2Fkb3IgZGUgY2FuY2lvbmVzLgogICAgICAgICAgICBncmlkX3JlbW92ZSByZWN1
:::ZXJkYSBsYSBwb3NpY2lvbiwgYXNpIHF1ZSBncmlkKCkgbGEgcmVzdGF1cmEKICAg
:::ICAgICAgICAgdGFsIGN1YWwgYWwgdm9sdmVyIGEgbW9zdHJhcmxvLiBFbCBlc3Rh
:::ZG8gc2UgZ3VhcmRhIGVuCiAgICAgICAgICAgIGFqdXN0ZXMuanNvbiAoYnVzY2Fk
:::b3Jfb2N1bHRvKS4iIiIKICAgICAgICAgICAgZ2IgPSBzZWxmLl93Zy5nZXQoJ2di
:::JykKICAgICAgICAgICAgaWYgZ2IgaXMgTm9uZToKICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICBpZiB2aXNpYmxlOgogICAgICAgICAgICAgICAgZ2Iu
:::Z3JpZCgpCiAgICAgICAgICAgICAgICBzZWxmLmJ0bl9idXNxX3RvZ2dsZS5jb25m
:::aWd1cmUodGV4dD0nT2N1bHRhciBidXNjYWRvcicpCiAgICAgICAgICAgIGVsc2U6
:::CiAgICAgICAgICAgICAgICBnYi5ncmlkX3JlbW92ZSgpCiAgICAgICAgICAgICAg
:::ICBzZWxmLmJ0bl9idXNxX3RvZ2dsZS5jb25maWd1cmUodGV4dD0nTW9zdHJhciBi
:::dXNjYWRvcicpCgogICAgICAgIGRlZiBfYWx0ZXJuYXJfYnVzY2Fkb3Ioc2VsZik6
:::CiAgICAgICAgICAgIG9jdWx0YXIgPSBub3QgYm9vbChBSlVTVEVTLmdldCgnYnVz
:::Y2Fkb3Jfb2N1bHRvJywgRmFsc2UpKQogICAgICAgICAgICBBSlVTVEVTWydidXNj
:::YWRvcl9vY3VsdG8nXSA9IG9jdWx0YXIKICAgICAgICAgICAgZ3VhcmRhcl9hanVz
:::dGVzKCkKICAgICAgICAgICAgc2VsZi5fdmVyX2J1c2NhZG9yKG5vdCBvY3VsdGFy
:::KQoKICAgICAgICBkZWYgX29uX2J1c3FfaW4oc2VsZiwgX2U9Tm9uZSk6CiAgICAg
:::ICAgICAgIGlmIGdldGF0dHIoc2VsZiwgJ19lbl9waF9idXNxJywgRmFsc2UpOgog
:::ICAgICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5kZWxldGUoMCwgJ2VuZCcpCiAg
:::ICAgICAgICAgICAgICBzZWxmLl9lbl9waF9idXNxID0gRmFsc2UKICAgICAgICAg
:::ICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9waF9idXNxKCkKCiAgICAgICAgZGVmIF9v
:::bl9idXNxX291dChzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgaWYgbm90IHNl
:::bGYuZW50X2J1c3EuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9waF9i
:::dXNxID0gVHJ1ZQogICAgICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGhfYnVzcSgp
:::CgogICAgICAgIGRlZiBfYnVzcXVlZGFfdmFsaWRhKHNlbGYpOgogICAgICAgICAg
:::ICBpZiBnZXRhdHRyKHNlbGYsICdfZW5fcGhfYnVzcScsIEZhbHNlKToKICAgICAg
:::ICAgICAgICAgIHNlbGYuX2xvZygnRXNjcmliZSBhbnRlcyBlbCBub21icmUgZGUg
:::bGEgY2FuY2nDs24gYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2J1c2Nh
:::ci4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAg
:::ICAgICAgcSA9IHNlbGYuZW50X2J1c3EuZ2V0KCkuc3RyaXAoKQogICAgICAgICAg
:::ICBpZiBub3QgcToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnTGEgYsO6c3F1
:::ZWRhIGVzdMOhIHZhY8OtYS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0
:::dXJuIE5vbmUKICAgICAgICAgICAgcmV0dXJuIHEKCiAgICAgICAgZGVmIF9hY2Np
:::b25fYnVzY2FyKHNlbGYpOgogICAgICAgICAgICBxID0gc2VsZi5fYnVzcXVlZGFf
:::dmFsaWRhKCkKICAgICAgICAgICAgaWYgbm90IHE6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgICMg
:::djIuMzA6IGxhIGJ1c3F1ZWRhIHZ1ZWx2ZSBhIG5lY2VzaXRhciB5dC1kbHAgKGVz
:::IGxhIGJ1c3F1ZWRhCiAgICAgICAgICAgICMgRVhBQ1RBIGRlIGxhIHYyLjI3OiB2
:::aWEgd2ViIGRlIE11c2ljLCBubyBsYSBBUEkgaW50ZXJuYSkKICAgICAgICAgICAg
:::aWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ3l0
:::LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEgZWwgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdpbnN0YWxhZG9yIHBhcmEgaW5zdGFsYXJsby4nLCAn
:::ZXJyb3InKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYu
:::X2luaWNpYXIoc2VsZi5faGlsb19idXNjYXIsIHsncSc6IHF9LAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdCdXNjYW5kbyBlbiBZb3VUdWJlIE11c2ljLi4uJywg
:::J2J1c3F1ZWRhJykKCiAgICAgICAgZGVmIF9oaWxvX2J1c2NhcihzZWxmLCBjZmcp
:::OgogICAgICAgICAgICAiIiJ2Mi4zMDogbGEgYnVzcXVlZGEgdnVlbHZlIGEgc2Vy
:::IEVYQUNUQU1FTlRFIGxhIGRlIGxhIHYyLjI3LAogICAgICAgICAgICBsYSBxdWUg
:::ZWwgdXN1YXJpbyBkaW8gcG9yIGJ1ZW5hIChsYXMgcnV0YXMgcmFwaWRhcyBwb3Ig
:::bGEgQVBJCiAgICAgICAgICAgIGludGVybmEgZGUgbGEgdjIuMjgvMjkgdHJhaWFu
:::IHJlc3VsdGFkb3MgcXVlIG5vIGVyYW4gbG9zIGRlCiAgICAgICAgICAgIE11c2lj
:::KS4gQnVzY2EgQ0FOQ0lPTkVTIGVuIFlvdVR1YmUgTXVzaWMgKG11c2ljLnlvdXR1
:::YmUuY29tCiAgICAgICAgICAgIGNvbiBlbCBmaWx0cm8gb2ZpY2lhbCDCq0NhbmNp
:::b25lc8K7LCB1bmEgc29sYSBwZXRpY2lvbiBwbGFuYSBkZQogICAgICAgICAgICB5
:::dC1kbHApIHkgcHVibGljYSAoJ3Jlc3VsdGFkb3MnLCBpdGVtcywgY29uc3VsdGEp
:::LiBTaSBNdXNpYwogICAgICAgICAgICBubyByZXNwb25kZSBvIG5vIHRyYWUgbmFk
:::YSwgcmVpbnRlbnRhIGVuIFlvdVR1YmUgKHl0c2VhcmNoKQogICAgICAgICAgICBw
:::YXJhIG5vIGRlamFyIGFsIHVzdWFyaW8gc2luIHJlc3VsdGFkb3MuCiAgICAgICAg
:::ICAgIElNUE9SVEFOVEU6IFNJRU1QUkUgdGVybWluYSBwb25pZW5kbyAoJ2Zpbics
:::J2J1c3F1ZWRhJywuLi4pCiAgICAgICAgICAgIGVuIGxhIGNvbGEgKGdhcmFudGlh
:::IGRlIGxhIHYyLjI4OiBzaW4gZXNlICdmaW4nIGxvcyBib3RvbmVzCiAgICAgICAg
:::ICAgIGRlIGJ1c3F1ZWRhIHF1ZWRhcmlhbiBibG9xdWVhZG9zIHBhcmEgc2llbXBy
:::ZSkuIiIiCiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAg
:::IGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQo
:::KCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHEgPSBzdHIoY2ZnWydxJ10pCiAg
:::ICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dhcm5pbmdzJzogVHJ1
:::ZSwKICAgICAgICAgICAgICAgICAnZXh0cmFjdF9mbGF0JzogVHJ1ZSwgJ3NvY2tl
:::dF90aW1lb3V0JzogMzAsCiAgICAgICAgICAgICAgICAgJ2xvZ2dlcic6IFJFR0lT
:::VFJPLCAnc2tpcF9kb3dubG9hZCc6IFRydWV9CiAgICAgICAgICAgIF9hbnRpX2Jv
:::dChvKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpdGVtcyA9IFtd
:::CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdC
:::dXNjYW5kbyDCqycgKyBxWzo2MF0gKyAnwrsgZW4gWW91VHViZSBNdXNpYy4uLics
:::CiAgICAgICAgICAgICAgICAgICAgICAgICdncmlzJykKICAgICAgICAgICAgICAg
:::ICAgICB1cmxfbSA9ICgnaHR0cHM6Ly9tdXNpYy55b3V0dWJlLmNvbS9zZWFyY2g/
:::cT0nCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgKyBxdW90ZV9wbHVzKHEp
:::ICsgJyZzcD0nICsgU1BfQ0FOQ0lPTkVTX1lUTSkKICAgICAgICAgICAgICAgICAg
:::ICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAg
:::ICAgICAgICAgICBpbmZvID0geWRsLmV4dHJhY3RfaW5mbyh1cmxfbSwgZG93bmxv
:::YWQ9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgaXRlbXMgPSBfaXRlbXNfZGVf
:::YnVzcXVlZGEoaW5mbykKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24g
:::YXMgZToKICAgICAgICAgICAgICAgICAgICBsb2coJ1lvdVR1YmUgTXVzaWMgbm8g
:::cmVzcG9uZGnDsyAoJwogICAgICAgICAgICAgICAgICAgICAgICArIHNlbGYuX21z
:::Z19lcnJvcihlKVs6OTBdICsgJykuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAg
:::IGlmIG5vdCBpdGVtczoKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGxvZygnUHJ1ZWJvIGxhIGLDunNxdWVkYSBlbiBZb3VU
:::dWJlLi4uJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgICAgICB3aXRoIFlU
:::X0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8oJ3l0c2VhcmNoMTI6JyArIHEs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBkb3dubG9hZD1GYWxzZSkKICAgICAgICAgICAgICAgICAgICAgICAgaXRl
:::bXMgPSBfaXRlbXNfZGVfYnVzcXVlZGEoaW5mbykKICAgICAgICAgICAgICAgICAg
:::ICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IGxvZygnTGEgYsO6c3F1ZWRhIGZhbGzDszogJyArIHNlbGYuX21zZ19lcnJvcihl
:::KSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdlcnJvcicpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZSkpOgogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdZb3VUdWJlIHBpZGnDsyB2ZXJp
:::ZmljYWNpw7NuIGEgbGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdiw7pzcXVlZGE6IGVzcGVyYSB1bm9zIG1pbnV0b3MgeSAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ3Z1ZWx2ZSBhIGludGVudGFybG8uJywgJ2dy
:::aXMnKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAj
:::IHYyLjI3OiByZWxsZW5hciBlbCBjYW5hbCBxdWUgbGEgYsO6c3F1ZWRhIHBsYW5h
:::IGRlCiAgICAgICAgICAgICAgICAgICAgIyBNdXNpYyBubyB0cmFlIChvZW1iZWQg
:::cMO6YmxpY28sIGVuIHBhcmFsZWxvLAogICAgICAgICAgICAgICAgICAgICMgYmVz
:::dC1lZmZvcnQ6IHNpIGZhbGxhLCBsYSBmaWxhIHF1ZWRhIGNvbiDCq+KAlMK7KQog
:::ICAgICAgICAgICAgICAgICAgIGlmIGFueShub3QgaXRbJ2NhbmFsJ10gZm9yIGl0
:::IGluIGl0ZW1zKToKICAgICAgICAgICAgICAgICAgICAgICAgX2NvbXBsZXRhcl9j
:::YW5hbGVzKGl0ZW1zWzoxMl0pCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Jl
:::c3VsdGFkb3MnLCBpdGVtc1s6MTJdLCBxKSkKICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbiBhcyBlOiAgIyBuYWRhIGRlYmUgZGVqYXIgbGEgVUkgY29sZ2FkYQog
:::ICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnbG9nJywgJ0Vycm9yIGluZXNwZXJhZG8gZW4gbGEgYsO6c3F1ZWRhOiAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc2VsZi5fbXNnX2Vycm9yKGUp
:::LCAnZXJyb3InKSkKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Jlc3Vs
:::dGFkb3MnLCBbXSwgcSkpCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgZmluYWxseToK
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2J1c3F1ZWRhJywgVHJ1
:::ZSwgJycpKQoKICAgICAgICBkZWYgX21vc3RyYXJfcmVzdWx0YWRvcyhzZWxmLCBp
:::dGVtcywgY29uc3VsdGEpOgogICAgICAgICAgICAjIHYyLjI3OiBzaSBlbCBidXNj
:::YWRvciBlc3RhYmEgY29sYXBzYWRvLCBzZSB2dWVsdmUgYSBtb3N0cmFyCiAgICAg
:::ICAgICAgIGlmIGl0ZW1zIGFuZCBBSlVTVEVTLmdldCgnYnVzY2Fkb3Jfb2N1bHRv
:::Jyk6CiAgICAgICAgICAgICAgICBBSlVTVEVTWydidXNjYWRvcl9vY3VsdG8nXSA9
:::IEZhbHNlCiAgICAgICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAg
:::ICAgICAgICAgc2VsZi5fdmVyX2J1c2NhZG9yKFRydWUpCiAgICAgICAgICAgIHNl
:::bGYuX3Jlc3VsdGFkb3NfYnVzcSA9IGl0ZW1zCiAgICAgICAgICAgIHNlbGYudHJ2
:::X2J1c3EuZGVsZXRlKCpzZWxmLnRydl9idXNxLmdldF9jaGlsZHJlbigpKQogICAg
:::ICAgICAgICBmb3IgaSwgaXQgaW4gZW51bWVyYXRlKGl0ZW1zKToKICAgICAgICAg
:::ICAgICAgIGR1ciA9IGZtdF90aWVtKGl0WydkdXInXSkgaWYgaXQuZ2V0KCdkdXIn
:::KSBlbHNlICfigJQnCiAgICAgICAgICAgICAgICBzZWxmLnRydl9idXNxLmluc2Vy
:::dCgnJywgJ2VuZCcsIGlpZD1zdHIoaSksCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB2YWx1ZXM9KGl0LmdldCgndGl0dWxvJywgJz8nKSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaXQuZ2V0
:::KCdjYW5hbCcpIG9yICfigJQnLCBkdXIpKQogICAgICAgICAgICBpZiBpdGVtczoK
:::ICAgICAgICAgICAgICAgIHNlbGYuX2xvZyhmJ3tsZW4oaXRlbXMpfSByZXN1bHRh
:::ZG9zIHBhcmEgwqt7Y29uc3VsdGF9wrs6ICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnc2VsZWNjaW9uYSB1bmEgKG8gdmFyaWFzIGNvbiBDdHJsK2NsaWMpIHkg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICdwdWxzYSDCq0Rlc2NhcmdhciBz
:::ZWxlY2Npb25hZGFzwrsuIERvYmxlIGNsaWMgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdwb25lIGxhIFVSTCBhcnJpYmEgeSBNQU5Uw4lOIGVsIGNsaWMgMyBz
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAnc29icmUgdW5hIGZpbGEgcGFy
:::YSBhYnJpcmxhIGVuIHR1IG5hdmVnYWRvci4nLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdvaycpCiAgICAgICAgICAgICAgICBzZWxmLnRydl9idXNxLnNlbGVj
:::dGlvbl9zZXQoJzAnKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAg
:::c2VsZi5fbG9nKCdTaW4gcmVzdWx0YWRvcy4gUHJ1ZWJhIGNvbiBvdHJhcyBwYWxh
:::YnJhcy4nLAogICAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCgogICAg
:::ICAgIGRlZiBfZmlsYXNfc2VsZWNjaW9uYWRhcyhzZWxmKToKICAgICAgICAgICAg
:::IiIiVVJMcyBkZSBsYXMgZmlsYXMgZWxlZ2lkYXMgZGVsIGFyYm9sIGRlIGJ1c3F1
:::ZWRhLiIiIgogICAgICAgICAgICB1cmxzID0gW10KICAgICAgICAgICAgZm9yIGlp
:::ZCBpbiBzZWxmLnRydl9idXNxLnNlbGVjdGlvbigpOgogICAgICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgICAgIHVybHMuYXBwZW5kKHNlbGYuX3Jlc3Vs
:::dGFkb3NfYnVzcVtpbnQoaWlkKV1bJ3VybCddKQogICAgICAgICAgICAgICAgZXhj
:::ZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAg
:::ICAgICAgICAgICAgcGFzcwogICAgICAgICAgICByZXR1cm4gdXJscwoKICAgICAg
:::ICBkZWYgX2FjY2lvbl9kZXNjX3NlbGVjY2lvbihzZWxmKToKICAgICAgICAgICAg
:::dXJscyA9IHNlbGYuX2ZpbGFzX3NlbGVjY2lvbmFkYXMoKQogICAgICAgICAgICBp
:::ZiBub3QgdXJsczoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnU2VsZWNjaW9u
:::YSBhbnRlcyB1bmEgY2FuY2nDs24gZGUgbGEgbGlzdGEgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICcoQ3RybCtjbGljIHBhcmEgdmFyaWFzKS4nLCAnYXZpc28n
:::KQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2d1YXJk
:::YXIoKQogICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2xvZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0
:::YSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2luc3RhbGFkb3IgcGFy
:::YSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgbiA9IGxlbih1cmxzKQogICAgICAgICAgICBzZWxmLl9pbmlj
:::aWFyKHNlbGYuX2hpbG9fZGVzY2FyZ2FyLCB7J2xvdGUnOiB1cmxzfSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBmJ0Rlc2NhcmdhbmRvIHtufSBjYW5jacOzbihl
:::cykgZGUgbGEgYsO6c3F1ZWRhLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnZGVzY2FyZ2EnKQoKICAgICAgICBkZWYgX2FjY2lvbl91c2FyX3Jlc3VsdGFk
:::byhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgc2VsID0gc2VsZi50cnZfYnVz
:::cS5zZWxlY3Rpb24oKQogICAgICAgICAgICBpZiBub3Qgc2VsOgogICAgICAgICAg
:::ICAgICAgc2VsZi5fbG9nKCdTZWxlY2Npb25hIHVuYSBjYW5jacOzbiBkZSBsYSBs
:::aXN0YSBwcmltZXJvLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNv
:::JykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICBpdCA9IHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtpbnQoc2VsWzBd
:::KV0KICAgICAgICAgICAgZXhjZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwgVmFs
:::dWVFcnJvcik6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2Vs
:::Zi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRf
:::dXJsLmluc2VydCgwLCBpdFsndXJsJ10pCiAgICAgICAgICAgIHNlbGYuX2VuX3Bs
:::YWNlaG9sZGVyID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3Bs
:::YWNlaG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5fbG9nKCdVUkwgcHVlc3RhOiAn
:::ICsgc3RyKGl0LmdldCgndGl0dWxvJykgb3IgJycpLCAnZ3JpcycpCgogICAgICAg
:::IGRlZiBfb25fZG9ibGVfY2xpY2tfcmVzKHNlbGYsIF9lPU5vbmUpOgogICAgICAg
:::ICAgICBzZWxmLl9hY2Npb25fdXNhcl9yZXN1bHRhZG8oKQoKICAgICAgICAjIC0t
:::LS0tLS0tIG1hbnRlbmVyIGVsIGNsaWMgMyBzIC0+IGFicmlyIGVuIGVsIG5hdmVn
:::YWRvciAodjIuMjgpCiAgICAgICAgZGVmIF9vbl9wcmVzc19yZXMoc2VsZiwgZSk6
:::CiAgICAgICAgICAgICIiIkNsaWNrIGl6cXVpZXJkbyBQVUxTQURPIHNvYnJlIHVu
:::YSBmaWxhOiBhcnJhbmNhIGxhIGN1ZW50YQogICAgICAgICAgICBhdHJhcyBkZSAz
:::IHMuIEFsIHNvbHRhciBhbnRlcyBkZSB0aWVtcG8gc2UgY2FuY2VsYS4iIiIKICAg
:::ICAgICAgICAgc2VsZi5fY2FuY2VsYXJfbWFudGVuZXIoKQogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICAjIGlkZW50aWZ5KCdyZWdpb24nLCAuLi4pIGRl
:::dnVlbHZlIGVsIFRFWFRPICdjZWxsJy8naGVhZGluZycKICAgICAgICAgICAgICAg
:::IHJlZ2lvbiA9IHNlbGYudHJ2X2J1c3EuaWRlbnRpZnkoJ3JlZ2lvbicsIGUueCwg
:::ZS55KQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgICAgIGlpZCA9IHNlbGYudHJ2X2J1c3EuaWRlbnRp
:::Znlfcm93KGUueSkKICAgICAgICAgICAgaWYgcmVnaW9uICE9ICdjZWxsJyBvciBu
:::b3QgaWlkOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgIGl0ID0gc2VsZi5fcmVzdWx0YWRvc19idXNxW2ludChp
:::aWQpXQogICAgICAgICAgICBleGNlcHQgKEtleUVycm9yLCBJbmRleEVycm9yLCBW
:::YWx1ZUVycm9yKToKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB1
:::cmwgPSBzdHIoaXQuZ2V0KCd1cmwnKSBvciAnJykKICAgICAgICAgICAgaWYgbm90
:::IHVybC5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgc2VsZi5faG9sZF9paWQgPSBpaWQKICAgICAgICAgICAgc2Vs
:::Zi5faG9sZF91cmwgPSB1cmwKICAgICAgICAgICAgc2VsZi5faG9sZF90aXR1bG8g
:::PSBzdHIoaXQuZ2V0KCd0aXR1bG8nKSBvciAnJykKICAgICAgICAgICAgc2VsZi5f
:::aG9sZF9tcyA9IDAKICAgICAgICAgICAgIyB2Mi4yOTogZWwgb2JqZXRpdm8gZGUg
:::MyBzIHNlIG1pZGUgZW4gUkVMT0ogUkVBTCAobW9ub3TDs25pY28pOgogICAgICAg
:::ICAgICAjIHNpIGxhIGludGVyZmF6IHZhIGNhcmdhZGEgeSBsb3MgdGljcyBsbGVn
:::YW4gdGFyZGUsIGxhIGJhcnJhCiAgICAgICAgICAgICMgc2UgZGlidWphIHNlZ8O6
:::biBlbCB0aWVtcG8gcmVhbG1lbnRlIHBhc2FkbyB5IGxhIGNhbmNpw7NuIHNlCiAg
:::ICAgICAgICAgICMgYWJyZSBhIGxvcyAzIHMgZGUgdmVyZGFkLCBubyBhIGxvcyA2
:::MCB0aWNzCiAgICAgICAgICAgIHNlbGYuX2hvbGRfaW5pID0gdGltZS5tb25vdG9u
:::aWMoKQogICAgICAgICAgICBzZWxmLl9ob2xkX3F1ZWRhbl91bHQgPSBOb25lCiAg
:::ICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gVHJ1ZQogICAgICAgICAgICAj
:::IHYyLjI5OiBiYXJyYSBkZSBwcm9ncmVzbyBFTkNJTUEgZGUgbGEgZmlsYSBwdWxz
:::YWRhLCBkZWwKICAgICAgICAgICAgIyBjb2xvciBkZWwgdGVtYSAobmVncm8gY2xh
:::cm8gLyBibGFuY28gb3NjdXJvIC8gcm9qbyBBbGFucyksCiAgICAgICAgICAgICMg
:::cXVlIGNyZWNlIGhhc3RhIGVsIGFuY2hvIGRlIGxhIGZpbGEgZW4gbG9zIDMgcwog
:::ICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93ID0gTm9uZQogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICBiYm94ID0gc2VsZi50cnZfYnVzcS5iYm94KGlp
:::ZCkgICMgKHgsIHksIGFuY2hvLCBhbHRvKQogICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgYmJveCA9IE5vbmUKICAgICAgICAgICAg
:::aWYgYmJveCBhbmQgbGVuKGJib3gpID09IDQ6CiAgICAgICAgICAgICAgICBzZWxm
:::Ll9ob2xkX2Jhcl93ID0gaW50KGJib3hbMl0pCiAgICAgICAgICAgICAgICAjIGp1
:::c3RvIEVOQ0lNQSBkZSBsYSBmaWxhIChib3JkZSBzdXBlcmlvcik6IGFzw60gZWwg
:::Y29sb3IKICAgICAgICAgICAgICAgICMgZGVsIHRlbWEgY29udHJhc3RhIGNvbiBl
:::bCBmb25kbyBlbiBsb3MgdHJlcyB0ZW1hcyAoZW4KICAgICAgICAgICAgICAgICMg
:::QWxhbnMgVG91Y2ggbGEgZmlsYSBzZWxlY2Npb25hZGEgeWEgZXMgcm9qYSB5IHVu
:::YSBiYXJyYQogICAgICAgICAgICAgICAgIyBzdXBlcnB1ZXN0YSBzZSBjYW11Zmxh
:::csOtYSkKICAgICAgICAgICAgICAgIHNlbGYuX21vc3RyYXJfYmFycmEoaW50KGJi
:::b3hbMV0pIC0gNCkKICAgICAgICAgICAgc2VsZi5faG9sZF9hZnRlciA9IHNlbGYu
:::YWZ0ZXIoNTAsIHNlbGYuX21hbnRlbmVyX3RpYykKCiAgICAgICAgZGVmIF9jb2xv
:::cl9iYXJyYV9ob2xkKHNlbGYpOgogICAgICAgICAgICAiIiJDb2xvciBkZSBsYSBi
:::YXJyYSBkZWwgwqttYW50ZW5lciBjbGljwrsgc2Vnw7puIGVsIHRlbWEuIiIiCiAg
:::ICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAg
:::ICAgcmV0dXJuIHQuZ2V0KCdiYXJyYV9ob2xkJykgb3IgdFsnYWNlbnRvJ10KCiAg
:::ICAgICAgZGVmIF9tb3N0cmFyX2JhcnJhKHNlbGYsIHkpOgogICAgICAgICAgICAi
:::IiJDb2xvY2EgbGEgYmFycmEgKGEgMCBweCBkZSBhbmNobykgc29icmUgZWwgYm9y
:::ZGUgc3VwZXJpb3IKICAgICAgICAgICAgZGUgbGEgZmlsYSBwdWxzYWRhLiIiIgog
:::ICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2JhciBpcyBOb25lOgogICAgICAgICAg
:::ICAgICAgc2VsZi5faG9sZF9iYXIgPSB0ay5DYW52YXMoc2VsZi50cnZfYnVzcSwg
:::aGlnaGxpZ2h0dGhpY2tuZXNzPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBiZD0wKQogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9ob2xkX2Jhci5jb25maWd1cmUoYmc9c2VsZi5fY29sb3Jf
:::YmFycmFfaG9sZCgpKQogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9iYXIucGxh
:::Y2UoeD0wLCB5PW1heCgwLCB5KSwgd2lkdGg9MCwgaGVpZ2h0PTQpCiAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICBzZWxmLl9ob2xk
:::X2JhciA9IE5vbmUKCiAgICAgICAgZGVmIF9vY3VsdGFyX2JhcnJhKHNlbGYpOgog
:::ICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2JhciBpcyBub3QgTm9uZToKICAgICAg
:::ICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBzZWxmLl9ob2xkX2Jh
:::ci5wbGFjZV9mb3JnZXQoKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICBwYXNzCgogICAgICAgIGRlZiBfbWFudGVu
:::ZXJfdGljKHNlbGYpOgogICAgICAgICAgICAiIiJVbiB0aWMgY2FkYSA1MCBtcyBt
:::aWVudHJhcyBlbCBjbGljIHNpZ3VlIHB1bHNhZG86IGxhIGJhcnJhCiAgICAgICAg
:::ICAgIGNyZWNlIHNvYnJlIGxhIGZpbGEgeSBhbCBsbGVnYXIgYSBsb3MgMyBzICht
:::ZWRpZG9zIGVuIHJlbG9qCiAgICAgICAgICAgIHJlYWwsIG5vIGVuIG7Dum1lcm8g
:::ZGUgdGljcykgc2UgYWJyZSBsYSBVUkwuIiIiCiAgICAgICAgICAgIHNlbGYuX2hv
:::bGRfYWZ0ZXIgPSBOb25lCiAgICAgICAgICAgIGlmIG5vdCBzZWxmLl9ob2xkX2Fj
:::dGl2bzoKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9o
:::b2xkX21zID0gaW50KCh0aW1lLm1vbm90b25pYygpIC0gc2VsZi5faG9sZF9pbmkp
:::ICogMTAwMCkKICAgICAgICAgICAgaWYgc2VsZi5faG9sZF9iYXIgaXMgbm90IE5v
:::bmUgYW5kIHNlbGYuX2hvbGRfYmFyX3c6CiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgYW5jaG8gPSBpbnQoc2VsZi5faG9sZF9iYXJfdyAq
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgbWluKDEuMCwgc2VsZi5f
:::aG9sZF9tcyAvIDMwMDAuMCkpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5faG9s
:::ZF9iYXIucGxhY2Uod2lkdGg9YW5jaG8sIGhlaWdodD00KQogICAgICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAg
:::ICAgICAgICAgIGlmIHNlbGYuX2hvbGRfbXMgPj0gMzAwMDoKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gRmFsc2UKICAgICAgICAgICAgICAgIHNl
:::bGYuX29jdWx0YXJfYmFycmEoKQogICAgICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgICAgIHdlYmJyb3dzZXIub3Blbl9uZXdfdGFiKHNlbGYuX2hvbGRf
:::dXJsKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBleDoKICAg
:::ICAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ05vIHNlIHB1ZG8gYWJyaXIgZWwg
:::bmF2ZWdhZG9yOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc2Vs
:::Zi5fbXNnX2Vycm9yKGV4KSwgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICBz
:::ZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0xpc3RvLicpCiAgICAgICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3Rh
:::ZG8uY29uZmlndXJlKHRleHQ9J0FiaWVydGEgZW4gZWwgbmF2ZWdhZG9yLicpCiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coJ0FiaWVydGEgZW4gdHUgbmF2ZWdhZG9y
:::OiAnICsgc2VsZi5faG9sZF90aXR1bG8sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ29rJykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBxdWVk
:::YW4gPSBtYXgoMSwgKDMwMDAgLSBzZWxmLl9ob2xkX21zICsgOTk5KSAvLyAxMDAw
:::KQogICAgICAgICAgICBpZiBxdWVkYW4gIT0gc2VsZi5faG9sZF9xdWVkYW5fdWx0
:::OgogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9xdWVkYW5fdWx0ID0gcXVlZGFu
:::CiAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKAogICAg
:::ICAgICAgICAgICAgICAgIHRleHQ9J1NpZ3VlIHB1bHNhbmRvLi4uIHNlIGFicmUg
:::ZW4gZWwgbmF2ZWdhZG9yIGVuICcKICAgICAgICAgICAgICAgICAgICAgICAgICsg
:::c3RyKHF1ZWRhbikgKyAnIHMnKQogICAgICAgICAgICBzZWxmLl9ob2xkX2FmdGVy
:::ID0gc2VsZi5hZnRlcig1MCwgc2VsZi5fbWFudGVuZXJfdGljKQoKICAgICAgICBk
:::ZWYgX2NhbmNlbGFyX21hbnRlbmVyKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxm
:::Ll9ob2xkX2FmdGVyIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgICAgIHNlbGYuYWZ0ZXJfY2FuY2VsKHNlbGYuX2hvbGRf
:::YWZ0ZXIpCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAg
:::ICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0
:::ZXIgPSBOb25lCiAgICAgICAgICAgICAgICAjIHNlIHNvbHRvIGFudGVzIGRlIGxv
:::cyAzIHM6IGRldm9sdmVyIGVsIGVzdGFkbwogICAgICAgICAgICAgICAgaWYgbm90
:::IHNlbGYuX29jdXBhZG86CiAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0
:::YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQogICAgICAgICAgICBzZWxmLl9o
:::b2xkX2FjdGl2byA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX29jdWx0YXJfYmFy
:::cmEoKSAgICMgdjIuMjk6IHF1aXRhciBsYSBiYXJyYQogICAgICAgICAgICBzZWxm
:::Ll9ob2xkX21zID0gMAogICAgICAgICAgICBzZWxmLl9ob2xkX3F1ZWRhbl91bHQg
:::PSBOb25lCgogICAgICAgIGRlZiBfb25fcmVsZWFzZV9yZXMoc2VsZiwgX2U9Tm9u
:::ZSk6CiAgICAgICAgICAgIHNlbGYuX2NhbmNlbGFyX21hbnRlbmVyKCkKCiAgICAg
:::ICAgZGVmIF9vbl9tb3Rpb25fcmVzKHNlbGYsIGUpOgogICAgICAgICAgICAjIHNp
:::IGVsIGRlZG8gc2UgZGVzbGl6YSBhIE9UUkEgZmlsYSwgc2UgY2FuY2VsYTsgbW92
:::ZXJzZQogICAgICAgICAgICAjIGRlbnRybyBkZSBsYSBtaXNtYSBmaWxhIG5vIHJv
:::bXBlIGxhIGN1ZW50YQogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2FjdGl2byBh
:::bmQgc2VsZi5faG9sZF9paWQ6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICAgICAgaWYgc2VsZi50cnZfYnVzcS5pZGVudGlmeV9yb3coZS55KSAh
:::PSBzZWxmLl9ob2xkX2lpZDoKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5f
:::Y2FuY2VsYXJfbWFudGVuZXIoKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2Vw
:::dGlvbjoKICAgICAgICAgICAgICAgICAgICBzZWxmLl9jYW5jZWxhcl9tYW50ZW5l
:::cigpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tIHRlbWEKICAgICAgICBkZWYgX2FwbGljYXJfdGVtYShz
:::ZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQog
:::ICAgICAgICAgICB3ID0gc2VsZi5fd2cKICAgICAgICAgICAgc2VsZi5jb25maWd1
:::cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9yIG5vbWJyZSBpbiAoJ21h
:::cmNvJywgJ2YwJywgJ2d1JywgJ2dmJywgJ2ZjJywgJ2dlJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2diJywgJ2ZidScsICdmcmVzJywgJ2ZhY2MnKToKICAg
:::ICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkK
:::ICAgICAgICAgICAgZm9yIGxmIGluICh3WydndSddLCB3WydnZiddLCB3WydnZSdd
:::LCB3WydnYiddKToKICAgICAgICAgICAgICAgIGxmLmNvbmZpZ3VyZShiZz10Wydm
:::b25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgZm9yIG5vbWJyZSBp
:::biAoJ2xibF90ZW1hJywgJ2xibF9mbXQnLCAnbGJsX2NhbCcsICdsYmxfY2FyJyk6
:::CiAgICAgICAgICAgICAgICB3W25vbWJyZV0uY29uZmlndXJlKGJnPXRbJ2ZvbmRv
:::J10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYubGJsX2J1c3EuY29u
:::ZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAg
:::ICBzZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBm
:::Zz10Wyd0ZXh0byddKQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmln
:::dXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICBz
:::ZWxmLmVudF91cmwuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnY2Ft
:::cG8nXSwgZmc9dFsndGV4dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0ZXh0bydd
:::LAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10WydjYW1wb19i
:::b3JkZSddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRv
:::J10sCiAgICAgICAgICAgICAgICBkaXNhYmxlZGJhY2tncm91bmQ9dFsnY2FtcG8n
:::XSwgZGlzYWJsZWRmb3JlZ3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAgICAgICAj
:::IHYyLjI3OiBlbCBjYW1wbyBkZWwgYnVzY2Fkb3IgdGFtYmllbiBzZSBjb2xvcmVh
:::IChhbnRlcyBzZQogICAgICAgICAgICAjIHF1ZWRhYmEgY29uIGVsIGZvbmRvIGJs
:::YW5jbyBkZWwgc2lzdGVtYSB5IGVsIHRleHRvIGNsYXJvCiAgICAgICAgICAgICMg
:::ZGUgbG9zIHRlbWFzIE9zY3Vyby9BbGFucyBUb3VjaCBlcmEgaW52aXNpYmxlKQog
:::ICAgICAgICAgICBzZWxmLmVudF9idXNxLmNvbmZpZ3VyZSgKICAgICAgICAgICAg
:::ICAgIGJnPXRbJ2NhbXBvJ10sIGZnPXRbJ3RleHRvJ10sIGluc2VydGJhY2tncm91
:::bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGJhY2tncm91
:::bmQ9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGNv
:::bG9yPXRbJ2FjZW50byddLAogICAgICAgICAgICAgICAgZGlzYWJsZWRiYWNrZ3Jv
:::dW5kPXRbJ2NhbXBvJ10sCiAgICAgICAgICAgICAgICBkaXNhYmxlZGZvcmVncm91
:::bmQ9dFsndGV4dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuY29u
:::ZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9dFsndGV4
:::dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAgICAgICAg
:::ICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAogICAgICAg
:::ICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10pCiAgICAgICAgICAg
:::IHNlbGYuY2hrX2VtYmViZXIuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9
:::dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSwgYWN0aXZlYmFja2dyb3VuZD10Wydm
:::b25kbyddLAogICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10Wyd0ZXh0
:::byddLCBzZWxlY3Rjb2xvcj10WydjYW1wbyddKQogICAgICAgICAgICBmb3IgYiBp
:::biBzZWxmLl9idG5zOgogICAgICAgICAgICAgICAgYi5jb25maWd1cmUoYmc9dFsn
:::Ym90b24nXSwgZmc9dFsnYm90b25fdHh0J10sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBhY3RpdmViYWNrZ3JvdW5kPXRbJ2JvdG9uX2FjdCddLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10Wydib3Rvbl90
:::eHQnXSkKICAgICAgICAgICAgIyB2Mi4yNi8yNzogY2ludGEgcm9qYSBzdXBlcmlv
:::ciBzb2xvIGVuIEFsYW5zIFRvdWNoIChmaWxhIDAKICAgICAgICAgICAgIyBkZWwg
:::Z3JpZCwgdG9kbyBlbCBhbmNobzsgZ3JpZF9yZW1vdmUgeSBncmlkKCkgcmVjdWVy
:::ZGFuIGxhCiAgICAgICAgICAgICMgcG9zaWNpw7NuIGFsIGNhbWJpYXIgZGUgdGVt
:::YSkKICAgICAgICAgICAgaWYgdC5nZXQoJ2NpbnRhJyk6CiAgICAgICAgICAgICAg
:::ICBzZWxmLmNpbnRhLmNvbmZpZ3VyZShiZz10WydjaW50YSddLCBoZWlnaHQ9MikK
:::ICAgICAgICAgICAgICAgIHNlbGYuY2ludGEuZ3JpZCgpCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICBzZWxmLmNpbnRhLmdyaWRfcmVtb3ZlKCkKICAg
:::ICAgICAgICAgIyB2Mi4yNjogdGlwb2dyYWZpYSBkZWwgdGVtYSAobW9ubyBlbiBB
:::bGFucyBUb3VjaCkKICAgICAgICAgICAgZl9tYXAgPSB7J3VpJzogc2VsZi5fZnUo
:::J3VpJyksICdidG4nOiBzZWxmLl9mdSgnYnRuJyksCiAgICAgICAgICAgICAgICAg
:::ICAgICdidG5fZyc6IHNlbGYuX2Z1KCdidG5fZycpLCAnbG9nJzogc2VsZi5fZnUo
:::J2xvZycpfQogICAgICAgICAgICBmb3Igd2RnLCByb2wgaW4gbGlzdChnZXRhdHRy
:::KHNlbGYsICdfcmVnX2YnLCBbXSkpOgogICAgICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgICAgIGlmIHdkZy53aW5mb19leGlzdHMoKToKICAgICAgICAg
:::ICAgICAgICAgICAgICAgd2RnLmNvbmZpZ3VyZShmb250PWZfbWFwW3JvbF0pCiAg
:::ICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAg
:::ICAgIHBhc3MKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShiZz10
:::Wydsb2cnXSwgZmc9dFsnbG9nX3R4dCddLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGluc2VydGJhY2tncm91bmQ9dFsnbG9nX3R4dCddKQogICAg
:::ICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnaW5mbycsIGZvcmVn
:::cm91bmQ9dFsnbG9nX3R4dCddKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFn
:::X2NvbmZpZ3VyZSgnZ3JpcycsIGZvcmVncm91bmQ9dFsndGV4dG8yJ10pCiAgICAg
:::ICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCd0aXR1bG8nLCBmb3Jl
:::Z3JvdW5kPXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGZvbnQ9KCdDb25zb2xhcycsIDEwLCAnYm9sZCcpKQogICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnb2snLCBmb3JlZ3JvdW5k
:::PXRbJ29rJ10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJl
:::KCdhdmlzbycsIGZvcmVncm91bmQ9dFsnYXZpc28nXSkKICAgICAgICAgICAgc2Vs
:::Zi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2Vycm9yJywgZm9yZWdyb3VuZD10Wydl
:::cnJvciddKQogICAgICAgICAgICBlc3QgPSBzZWxmLl9lc3RpbG8KICAgICAgICAg
:::ICAgZXN0LmNvbmZpZ3VyZSgnZ3guVENvbWJvYm94JywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBmaWVsZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwgYmFja2dyb3Vu
:::ZD10Wydib3RvbiddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZvcmVncm91
:::bmQ9dFsndGV4dG8nXSwgYXJyb3djb2xvcj10Wyd0ZXh0byddLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGJvcmRlcmNvbG9yPXRbJ2NhbXBvX2JvcmRlJ10sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgbGlnaHRjb2xvcj10WydjYW1wb19ib3Jk
:::ZSddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10WydjYW1w
:::b19ib3JkZSddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGluc2VydGNvbG9y
:::PXRbJ3RleHRvJ10pCiAgICAgICAgICAgIGVzdC5tYXAoJ2d4LlRDb21ib2JveCcs
:::CiAgICAgICAgICAgICAgICAgICAgZmllbGRiYWNrZ3JvdW5kPVsoJ3JlYWRvbmx5
:::JywgdFsnY2FtcG8nXSldLAogICAgICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9
:::WygncmVhZG9ubHknLCB0Wyd0ZXh0byddKV0pCiAgICAgICAgICAgIGVzdC5jb25m
:::aWd1cmUoJ2d4Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB0cm91Z2hjb2xvcj10Wyd0cm91Z2gnXSwgYmFja2dyb3Vu
:::ZD10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBib3JkZXJj
:::b2xvcj10Wydmb25kbyddLCBsaWdodGNvbG9yPXRbJ2FjZW50byddLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10WydhY2VudG8nXSkKICAgICAg
:::ICAgICAgIyB2Mi4yNjogZXN0aWxvIGRlbCBhcmJvbCBkZSByZXN1bHRhZG9zIGRl
:::IGJ1c3F1ZWRhCiAgICAgICAgICAgIGVzdC5jb25maWd1cmUoJ1Jlc3VsdGFkb3Mu
:::VHJlZXZpZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgIGJhY2tncm91bmQ9
:::dFsnY2FtcG8nXSwgZmllbGRiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgZm9yZWdyb3VuZD10Wyd0ZXh0byddLCByb3doZWln
:::aHQ9MjIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgn
:::dWknKSkKICAgICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnUmVzdWx0YWRvcy5UcmVl
:::dmlldy5IZWFkaW5nJywKICAgICAgICAgICAgICAgICAgICAgICAgICBiYWNrZ3Jv
:::dW5kPXQuZ2V0KCdwYW5lbCcsIHRbJ2JvdG9uJ10pLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGZvcmVncm91bmQ9dFsndGV4dG8nXSwgcmVsaWVmPSdmbGF0JywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpKQog
:::ICAgICAgICAgICBlc3QubWFwKCdSZXN1bHRhZG9zLlRyZWV2aWV3JywKICAgICAg
:::ICAgICAgICAgICAgICBiYWNrZ3JvdW5kPVsoJ3NlbGVjdGVkJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgdC5nZXQoJ3NlbGVjY2lvbicsIHRbJ2Fj
:::ZW50byddKSldLAogICAgICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9Wygnc2Vs
:::ZWN0ZWQnLCB0Wydib3Rvbl90eHQnXSldKQogICAgICAgICAgICBlc3QubWFwKCdS
:::ZXN1bHRhZG9zLlRyZWV2aWV3LkhlYWRpbmcnLAogICAgICAgICAgICAgICAgICAg
:::IGJhY2tncm91bmQ9WygnYWN0aXZlJywgdFsnYm90b25fYWN0J10pXSkKICAgICAg
:::ICAgICAgIyB2Mi4yNjogc2Nyb2xsYmFyIGEganVlZ28gY29uIGVsIHRlbWEKICAg
:::ICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnZ3guVmVydGljYWwuVFNjcm9sbGJhcics
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgdHJvdWdoY29sb3I9dFsndHJvdWdo
:::J10sIGJhY2tncm91bmQ9dFsnYm90b24nXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBib3JkZXJjb2xvcj10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGFycm93Y29sb3I9dFsndGV4dG8nXSwgbGlnaHRjb2xvcj10
:::Wydib3RvbiddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10
:::Wydib3RvbiddKQogICAgICAgICAgICBlc3QubWFwKCdneC5WZXJ0aWNhbC5UU2Ny
:::b2xsYmFyJywKICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPVsoJ2FjdGl2
:::ZScsIHRbJ2JvdG9uX2FjdCddKV0pCiAgICAgICAgICAgIHNlbGYub3B0aW9uX2Fk
:::ZCgnKlRDb21ib2JveCpMaXN0Ym94LmJhY2tncm91bmQnLCB0WydjYW1wbyddKQog
:::ICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlzdGJveC5m
:::b3JlZ3JvdW5kJywgdFsndGV4dG8nXSkKICAgICAgICAgICAgc2VsZi5vcHRpb25f
:::YWRkKCcqVENvbWJvYm94Kkxpc3Rib3guZm9udCcsIHNlbGYuX2Z1KCd1aScpKQog
:::ICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlzdGJveC5z
:::ZWxlY3RCYWNrZ3JvdW5kJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRb
:::J2JvdG9uX2FjdCddKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29t
:::Ym9ib3gqTGlzdGJveC5zZWxlY3RGb3JlZ3JvdW5kJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHRbJ2JvdG9uX3R4dCddKQogICAgICAgICAgICBzZWxmLl9y
:::ZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICBzZWxmLl9yZWZyZXNj
:::YXJfcGhfYnVzcSgpCiAgICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVtYV9vcGNp
:::b25lcygpCgogICAgICAgIGRlZiBfcmVmcmVzY2FyX3BsYWNlaG9sZGVyKHNlbGYp
:::OgogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdCiAgICAg
:::ICAgICAgIGlmIHNlbGYuX2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAgICAgICAg
:::c2VsZi5lbnRfdXJsLmNvbmZpZ3VyZShmZz10WydwbGFjZWhvbGRlciddKQogICAg
:::ICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmNvbmZp
:::Z3VyZShmZz10Wyd0ZXh0byddKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBldmVudG9zCiAgICAgICAg
:::ZGVmIF9jb25lY3Rhcl9ldmVudG9zKHNlbGYpOgogICAgICAgICAgICBzZWxmLmNt
:::Yl90ZW1hLmJpbmQoJzw8Q29tYm9ib3hTZWxlY3RlZD4+Jywgc2VsZi5fb25fdGVt
:::YSkKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0by5iaW5kKCc8PENvbWJvYm94
:::U2VsZWN0ZWQ+PicsIHNlbGYuX29uX2Zvcm1hdG8pCiAgICAgICAgICAgIHNlbGYu
:::Y21iX2NhbGlkYWQuYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBsYW1iZGEg
:::ZTogc2VsZi5fZ3VhcmRhcigpKQogICAgICAgICAgICBzZWxmLmNoa19lbWJlYmVy
:::LmNvbmZpZ3VyZShjb21tYW5kPXNlbGYuX2d1YXJkYXIpCiAgICAgICAgICAgIHNl
:::bGYuZW50X3VybC5iaW5kKCc8Rm9jdXNJbj4nLCBzZWxmLl9vbl9mb2N1c191cmxf
:::aW4pCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5iaW5kKCc8Rm9jdXNPdXQ+Jywg
:::c2VsZi5fb25fZm9jdXNfdXJsX291dCkKICAgICAgICAgICAgc2VsZi5lbnRfdXJs
:::LmJpbmQoJzxSZXR1cm4+JywgbGFtYmRhIGU6IHNlbGYuX2FjY2lvbl9kZXNjYXJn
:::YXIoKSkKICAgICAgICAgICAgIyB2Mi4yNjogYnVzcXVlZGEKICAgICAgICAgICAg
:::c2VsZi5lbnRfYnVzcS5iaW5kKCc8Rm9jdXNJbj4nLCBzZWxmLl9vbl9idXNxX2lu
:::KQogICAgICAgICAgICBzZWxmLmVudF9idXNxLmJpbmQoJzxGb2N1c091dD4nLCBz
:::ZWxmLl9vbl9idXNxX291dCkKICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5iaW5k
:::KCc8UmV0dXJuPicsIGxhbWJkYSBlOiBzZWxmLl9hY2Npb25fYnVzY2FyKCkpCiAg
:::ICAgICAgICAgIHNlbGYudHJ2X2J1c3EuYmluZCgnPERvdWJsZS0xPicsIHNlbGYu
:::X29uX2RvYmxlX2NsaWNrX3JlcykKICAgICAgICAgICAgIyB2Mi4yODogbWFudGVu
:::ZXIgZWwgY2xpYyBpenF1aWVyZG8gMyBzIHNvYnJlIHVuYSBmaWxhCiAgICAgICAg
:::ICAgICMgYWJyZSBzdSBVUkwgZW4gZWwgbmF2ZWdhZG9yIHByZWRldGVybWluYWRv
:::CiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuYmluZCgnPEJ1dHRvblByZXNzLTE+
:::Jywgc2VsZi5fb25fcHJlc3NfcmVzKQogICAgICAgICAgICAjIFRrIGVudHJlZ2Eg
:::Y29tbyDCq2RvYmxlwrsgbGEgc2VndW5kYSBwdWxzYWNpb24gcXVlIGxsZWdhCiAg
:::ICAgICAgICAgICMgcmFwaWRvICh0YW1iaWVuIGNvbiBldmVudG9zIHNpbnRldGlj
:::b3MpOiBtYW50ZW5lciAzIHMKICAgICAgICAgICAgIyB0cmFzIHVuIGRvYmxlIGNs
:::aWMgZGViZSBmdW5jaW9uYXIgaWd1YWwKICAgICAgICAgICAgc2VsZi50cnZfYnVz
:::cS5iaW5kKCc8RG91YmxlLUJ1dHRvblByZXNzLTE+Jywgc2VsZi5fb25fcHJlc3Nf
:::cmVzKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmJpbmQoJzxCdXR0b25SZWxl
:::YXNlLTE+Jywgc2VsZi5fb25fcmVsZWFzZV9yZXMpCiAgICAgICAgICAgIHNlbGYu
:::dHJ2X2J1c3EuYmluZCgnPEIxLU1vdGlvbj4nLCBzZWxmLl9vbl9tb3Rpb25fcmVz
:::KQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmJpbmQoJzxGb2N1c091dD4n
:::LCBzZWxmLl9vbl9jYXJwZXRhX2VzY3JpdGEpCiAgICAgICAgICAgIHNlbGYucHJv
:::dG9jb2woJ1dNX0RFTEVURV9XSU5ET1cnLCBzZWxmLl9hbF9jZXJyYXIpCiAgICAg
:::ICAgICAgIHNlbGYuYmluZCgnPENvbnRyb2wtdT4nLCBsYW1iZGEgZTogc2VsZi5f
:::YWNjaW9uX2FjdHVhbGl6YXIoKSkKICAgICAgICAgICAgc2VsZi5iaW5kKCc8Q29u
:::dHJvbC1sPicsIGxhbWJkYSBlOiBzZWxmLl9saW1waWFyX2xvZygpKQogICAgICAg
:::ICAgICBzZWxmLmJpbmQoJzxDb250cm9sLVU+JywgbGFtYmRhIGU6IHNlbGYuX2Fj
:::Y2lvbl9hY3R1YWxpemFyKCkpCgogICAgICAgIGRlZiBfb25fZm9jdXNfdXJsX2lu
:::KHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBpZiBzZWxmLl9lbl9wbGFjZWhv
:::bGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxldGUoMCwgJ2Vu
:::ZCcpCiAgICAgICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZhbHNl
:::CiAgICAgICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQoK
:::ICAgICAgICBkZWYgX29uX2ZvY3VzX3VybF9vdXQoc2VsZiwgX2U9Tm9uZSk6CiAg
:::ICAgICAgICAgIGlmIG5vdCBzZWxmLmVudF91cmwuZ2V0KCk6CiAgICAgICAgICAg
:::ICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgICAg
:::IHNlbGYuX3BvbmVyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgICAgIHNlbGYu
:::X3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCgogICAgICAgIGRlZiBfb25fdGVtYShz
:::ZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgc2VsZi5fdGVtYV9hY3R1YWwgPSBz
:::ZWxmLmNtYl90ZW1hLmdldCgpCiAgICAgICAgICAgIEFKVVNURVNbJ3RlbWEnXSA9
:::IHNlbGYuX3RlbWFfYWN0dWFsCiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3Rlcygp
:::CiAgICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVtYSgpCgogICAgICAgIGRlZiBf
:::b25fZm9ybWF0byhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgZm10ID0gc2Vs
:::Zi5fZm10X2FjdHVhbCgpCiAgICAgICAgICAgIHNlbGYuX3JlY2FyZ2FyX2NhbGlk
:::YWRlcyhmbXQpCiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAg
:::ICBzZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAg
:::IHRleHQ9J0ludHJvZHVjZSB1bmEgVVJMIHkgcHVsc2EgRXN0aW1hci4nLAogICAg
:::ICAgICAgICAgICAgZmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWyd0ZXh0bydd
:::KQoKICAgICAgICBkZWYgX2ZtdF9hY3R1YWwoc2VsZik6CiAgICAgICAgICAgIHRl
:::eHRvID0gc2VsZi5jbWJfZm9ybWF0by5nZXQoKQogICAgICAgICAgICBmb3IgY2xh
:::dmUsIGYgaW4gRk9STUFUT1MuaXRlbXMoKToKICAgICAgICAgICAgICAgIGlmIGZb
:::J3RleHRvJ10gPT0gdGV4dG86CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGNs
:::YXZlCiAgICAgICAgICAgIHJldHVybiAnQUFDJwoKICAgICAgICBkZWYgX3JlY2Fy
:::Z2FyX2NhbGlkYWRlcyhzZWxmLCBjbGF2ZV9mbXQsIGNhbGlkYWRfcHJldmlhPU5v
:::bmUpOgogICAgICAgICAgICBmID0gRk9STUFUT1NbY2xhdmVfZm10XQogICAgICAg
:::ICAgICBzZWxmLmNtYl9jYWxpZGFkWyd2YWx1ZXMnXSA9IGZbJ2NhbGlkYWRlcydd
:::CiAgICAgICAgICAgIGlmIGNhbGlkYWRfcHJldmlhIGFuZCBjYWxpZGFkX3ByZXZp
:::YSBpbiBmWydjYWxpZGFkZXMnXToKICAgICAgICAgICAgICAgIHNlbGYuY21iX2Nh
:::bGlkYWQuc2V0KGNhbGlkYWRfcHJldmlhKQogICAgICAgICAgICBlbHNlOgogICAg
:::ICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZC5zZXQoZlsnZGVmZWN0byddKQog
:::ICAgICAgICAgICBBSlVTVEVTWydmb3JtYXRvJ10gPSBjbGF2ZV9mbXQKICAgICAg
:::ICAgICAgQUpVU1RFU1snY2FsaWRhZCddID0gc2VsZi5jbWJfY2FsaWRhZC5nZXQo
:::KQoKICAgICAgICBkZWYgX2d1YXJkYXIoc2VsZik6CiAgICAgICAgICAgIEFKVVNU
:::RVNbJ2Zvcm1hdG8nXSA9IHNlbGYuX2ZtdF9hY3R1YWwoKQogICAgICAgICAgICBB
:::SlVTVEVTWydjYWxpZGFkJ10gPSBzZWxmLmNtYl9jYWxpZGFkLmdldCgpCiAgICAg
:::ICAgICAgIEFKVVNURVNbJ2VtYmViZXInXSA9IGJvb2woc2VsZi52YXJfZW1iZWJl
:::ci5nZXQoKSkKICAgICAgICAgICAgQUpVU1RFU1snZGVzdGlubyddID0gc2VsZi5l
:::bnRfY2FycGV0YS5nZXQoKS5zdHJpcCgpCiAgICAgICAgICAgIGd1YXJkYXJfYWp1
:::c3RlcygpCgogICAgICAgIGRlZiBfb25fY2FycGV0YV9lc2NyaXRhKHNlbGYsIF9l
:::PU5vbmUpOgogICAgICAgICAgICBwID0gcnV0YV9leHBhbmQoc2VsZi5lbnRfY2Fy
:::cGV0YS5nZXQoKSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgcC5t
:::a2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAgICAgICAgICAg
:::ICBBSlVTVEVTWydkZXN0aW5vJ10gPSBzdHIocCkKICAgICAgICAgICAgICAgIGd1
:::YXJkYXJfYWp1c3RlcygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yIGFzIGU6
:::CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coZidObyBzZSBwdWRvIHVzYXIgZXNh
:::IGNhcnBldGE6IHtlfScsICdlcnJvcicpCgogICAgICAgIGRlZiBfY2FtYmlhcl9j
:::YXJwZXRhKHNlbGYpOgogICAgICAgICAgICBhY3R1YWwgPSBzZWxmLmVudF9jYXJw
:::ZXRhLmdldCgpLnN0cmlwKCkgb3IgQUpVU1RFU1snZGVzdGlubyddCiAgICAgICAg
:::ICAgIGFjdCA9IHJ1dGFfZXhwYW5kKGFjdHVhbCkKICAgICAgICAgICAgbnVldmEg
:::PSBmaWxlZGlhbG9nLmFza2RpcmVjdG9yeSgKICAgICAgICAgICAgICAgIHRpdGxl
:::PSdFbGlnZSBsYSBjYXJwZXRhIGRvbmRlIGd1YXJkYXIgbGFzIGRlc2Nhcmdhcycs
:::CiAgICAgICAgICAgICAgICBpbml0aWFsZGlyPWFjdCBpZiBhY3QuaXNfZGlyKCkg
:::ZWxzZSBzdHIoUGF0aC5ob21lKCkpKQogICAgICAgICAgICBpZiBub3QgbnVldmE6
:::CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgUGF0aChudWV2YSkubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9v
:::az1UcnVlKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvciBhcyBlOgogICAgICAg
:::ICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoJ0NhcnBldGEgbm8gdsOhbGlk
:::YScsIHN0cihlKSkKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBz
:::ZWxmLmVudF9jYXJwZXRhLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2Vs
:::Zi5lbnRfY2FycGV0YS5pbnNlcnQoMCwgbnVldmEpCiAgICAgICAgICAgIEFKVVNU
:::RVNbJ2Rlc3Rpbm8nXSA9IG51ZXZhCiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3Rl
:::cygpCiAgICAgICAgICAgIHNlbGYuX2xvZygnQ2FycGV0YSBkZSBndWFyZGFkbzog
:::JyArIG51ZXZhLCAnZ3JpcycpCgogICAgICAgIGRlZiBfYWJyaXJfZGVzdGlubyhz
:::ZWxmKToKICAgICAgICAgICAgIyB2Mi4yODogZXhwYW5kaXIgfiB5IHZhcmlhYmxl
:::cyBkZSBlbnRvcm5vIChhbnRlcyB1bmEgcnV0YQogICAgICAgICAgICAjIGNvbiB+
:::IGNyZWFiYSB1bmEgY2FycGV0YSBsaXRlcmFsIMKrfi8uLi7CuyByZWxhdGl2YSB5
:::IG5hZGEKICAgICAgICAgICAgIyBzZSBhYnJpYSkgeSBhdmlzYXIgc2kgZWwgZ2Vz
:::dG9yIGRlIGFyY2hpdm9zIG5vIHNlIGFicmlvLgogICAgICAgICAgICBwID0gcnV0
:::YV9leHBhbmQoc2VsZi5lbnRfY2FycGV0YS5nZXQoKSkKICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29r
:::PVRydWUpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgICAgICBpZiBhYnJpcl9jYXJwZXRhKHApOgogICAgICAg
:::ICAgICAgICAgc2VsZi5fbG9nKCdDYXJwZXRhIGFiaWVydGE6ICcgKyBzdHIocCks
:::ICdncmlzJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYu
:::X2xvZygnTm8gc2UgcHVkbyBhYnJpciBsYSBjYXJwZXRhIMKrJyArIHN0cihwKQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICsgJ8K7OiBubyBoYXkgeGRnLW9wZW4v
:::Z2lvIG5pIGdlc3RvciBkZSBhcmNoaXZvcy4gJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdBYnJlIGxhIHJ1dGEgYSBtYW5vOyBsYXMgZGVzY2FyZ2FzIE5PIHNl
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAndmVuIGFmZWN0YWRhcy4nLCAn
:::YXZpc28nKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLSBvcGNpb25lcyAodjIuMjUsIGFtYm9zIFNPKQogICAgICAgIGRlZiBf
:::YWJyaXJfb3BjaW9uZXMoc2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNl
:::bGYsICdfd2luX29wJywgTm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBub3QgTm9u
:::ZSBhbmQgdy53aW5mb19leGlzdHMoKToKICAgICAgICAgICAgICAgIHcuZGVpY29u
:::aWZ5KCkKICAgICAgICAgICAgICAgIHcubGlmdCgpCiAgICAgICAgICAgICAgICB3
:::LmZvY3VzX2ZvcmNlKCkKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAg
:::ICB0ID0gVEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdCiAgICAgICAgICAgIHcgPSB0
:::ay5Ub3BsZXZlbChzZWxmKQogICAgICAgICAgICBzZWxmLl93aW5fb3AgPSB3CiAg
:::ICAgICAgICAgIHNlbGYuX29wX3dnID0geydsYWJlbHNfdCc6IFtdLCAnbGFiZWxz
:::XzInOiBbXX0KICAgICAgICAgICAgdy50aXRsZSgnT3BjaW9uZXMgZGUgTXVzaWtB
:::TEFOJykKICAgICAgICAgICAgdy5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAg
:::ICAgICAgICAgdy5yZXNpemFibGUoRmFsc2UsIEZhbHNlKQogICAgICAgICAgICB3
:::LnRyYW5zaWVudChzZWxmKQogICAgICAgICAgICBtYXJjbyA9IHRrLkZyYW1lKHcs
:::IGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIG1hcmNvLnBhY2soZmlsbD0nYm90
:::aCcsIGV4cGFuZD1UcnVlLCBwYWR4PTE0LCBwYWR5PTEyKQogICAgICAgICAgICBz
:::ZWxmLl9vcF93Z1snbWFyY28nXSA9IG1hcmNvCgogICAgICAgICAgICBsID0gdGsu
:::TGFiZWwobWFyY28sIHRleHQ9J09wY2lvbmVzJywgZm9udD1zZWxmLl9mdSgnYnRu
:::X2cnKSwKICAgICAgICAgICAgICAgICAgICAgICAgIGFuY2hvcj0ndycpCiAgICAg
:::ICAgICAgIGwucGFjayhhbmNob3I9J3cnKQogICAgICAgICAgICBzZWxmLl9vcF93
:::Z1snbGFiZWxzX3QnXS5hcHBlbmQobCkKICAgICAgICAgICAgbCA9IHRrLkxhYmVs
:::KG1hcmNvLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01
:::MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScp
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1mJ011c2lrQUxBTiB2e0FQ
:::UF9WfSAgIMK3ICAgcHJvZ3JhbWEgZW46ICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZid7QVBQX0RJUn0nKQogICAgICAgICAgICBsLnBhY2soYW5jaG9y
:::PSd3JywgcGFkeT0oMiwgMTApKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFi
:::ZWxzXzInXS5hcHBlbmQobCkKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBEZXNj
:::YXJnYXMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAg
:::ICAgICAgICAgZ2QgPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdEZXNjYXJn
:::YXMnLCBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdkLnBh
:::Y2soZmlsbD0neCcsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2dk
:::J10gPSBnZAogICAgICAgICAgICBzZWxmLl9vcF9sYmxfY2FycGV0YSA9IHRrLkxh
:::YmVsKGdkLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUyMCwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfY2FycGV0
:::YS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0zLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgs
:::IHBhZHk9KDgsIDIpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzX3Qn
:::XS5hcHBlbmQoc2VsZi5fb3BfbGJsX2NhcnBldGEpCiAgICAgICAgICAgIGZvcCA9
:::IHRrLkZyYW1lKGdkLCBiZz10Wydmb25kbyddKQogICAgICAgICAgICBmb3AuZ3Jp
:::ZChyb3c9MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49Mywgc3RpY2t5PSdldycsIHBh
:::ZHg9OCwKICAgICAgICAgICAgICAgICAgICAgcGFkeT0oMiwgNCkpCiAgICAgICAg
:::ICAgIHNlbGYuX29wX3dnWydmb3AnXSA9IGZvcAogICAgICAgICAgICBzZWxmLl9i
:::b3Rvbihmb3AsICdBYnJpciBjYXJwZXRhIGRlIG3DunNpY2EnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICBzZWxmLl9vcF9hYnJpcl9jYXJwZXRhKS5ncmlkKHJvdz0w
:::LCBjb2x1bW49MCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBzdGlja3k9J3cnLCBpcGFkeT0zKQogICAgICAgICAg
:::ICBzZWxmLl9ib3Rvbihmb3AsICdDYW1iaWFyIGNhcnBldGEgZGUgZGVzY2FyZ2Fz
:::Li4uJywKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fb3BfY2FtYmlhcl9j
:::YXJwZXRhKS5ncmlkKHJvdz0wLCBjb2x1bW49MSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0ndycs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBwYWR4PSg4LCAwKSwgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5f
:::Ym90b24oZm9wLCAnUmVzdGFibGVjZXIgY2FycGV0YSBwb3IgZGVmZWN0bycsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX29wX3Jlc2V0X2NhcnBldGEpLmdy
:::aWQocm93PTEsIGNvbHVtbj0wLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGNvbHVtbnNwYW49MiwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlj
:::a3k9J3cnLCBpcGFkeT0zLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDgsIDApKQogICAgICAgICAgICBs
:::ID0gdGsuTGFiZWwoZ2QsIGFuY2hvcj0ndycsIGp1c3RpZnk9J2xlZnQnLCB3cmFw
:::bGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5f
:::ZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAgICAgICAgICB0ZXh0PSdMYSBtw7pz
:::aWNhIHNlIGd1YXJkYSBkaXJlY3RhbWVudGUgZW4gZXNhICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2NhcnBldGEsIHNpbiBzdWJjYXJwZXRhcy4nKQog
:::ICAgICAgICAgICBsLmdyaWQocm93PTIsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMs
:::IHN0aWNreT0ndycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAgIHBhZHk9KDIs
:::IDgpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQo
:::bCkKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBQcm9ncmFtYSAtLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ3AgPSB0
:::ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdQcm9ncmFtYScsIGZvbnQ9c2VsZi5f
:::ZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9
:::J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ3AucGFjayhmaWxsPSd4JywgcGFk
:::eT01KQogICAgICAgICAgICBzZWxmLl9vcF93Z1snZ3AnXSA9IGdwCiAgICAgICAg
:::ICAgIHNlbGYuX29wX2xibF9pbnN0ID0gdGsuTGFiZWwoZ3AsIGFuY2hvcj0ndycs
:::IGp1c3RpZnk9J2xlZnQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHdyYXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJykpCiAgICAgICAg
:::ICAgIHNlbGYuX29wX2xibF9pbnN0LmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1
:::bW5zcGFuPTIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3Rp
:::Y2t5PSdldycsIHBhZHg9OCwgcGFkeT0oOCwgMikpCiAgICAgICAgICAgIHNlbGYu
:::X29wX3dnWydsYWJlbHNfMiddLmFwcGVuZChzZWxmLl9vcF9sYmxfaW5zdCkKICAg
:::ICAgICAgICAgZnByID0gdGsuRnJhbWUoZ3AsIGJnPXRbJ2ZvbmRvJ10pCiAgICAg
:::ICAgICAgIGZwci5ncmlkKHJvdz0xLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBz
:::dGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDIs
:::IDQpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snZnByJ10gPSBmcHIKICAgICAg
:::ICAgICAgc2VsZi5fYm90b24oZnByLCAnQWN0dWFsaXphciAvIHJlcGFyYXIgcHJv
:::Z3JhbWEuLi4nLAogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcGNpb25l
:::c19yZWluc3RhbGFyKS5ncmlkKHJvdz0wLCBjb2x1bW49MCwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlj
:::a3k9J3cnLCBpcGFkeT0zKQogICAgICAgICAgICBsID0gdGsuTGFiZWwoZ3AsIGFu
:::Y2hvcj0ndycsIGp1c3RpZnk9J2xlZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICB0ZXh0PSdBYnJlIGVsIGluc3RhbGFkb3IgZW4gdW5h
:::IHZlbnRhbmEgbnVldmE6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2J1c2NhIHZlcnNpb25lcyBudWV2YXMsIGluc3RhbGEgbG8gcXVlICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2ZhbHRlICh5dC1kbHAsIEZGbXBlZy4u
:::LikgeSByZXBhcmEgbG9zICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2ljb25vcyB5IGVsIGNvbWFuZG8uIEVzdGEgdmVudGFuYSBzZSAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdjaWVycmEgeSBlbCBwcm9ncmFtYSBzZSBh
:::YnJlIGRlIG51ZXZvICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3Nv
:::bG8uJykKICAgICAgICAgICAgbC5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1u
:::c3Bhbj0yLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICBw
:::YWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10u
:::YXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogRGVzaW5zdGFsYXIg
:::KFNJRU1QUkUgZWwgw7psdGltbykgLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAg
:::ICBneiA9IHRrLkxhYmVsRnJhbWUobWFyY28sIHRleHQ9J0Rlc2luc3RhbGFyJywg
:::Zm9udD1zZWxmLl9mdSgndWknKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBnei5wYWNrKGZp
:::bGw9J3gnLCBwYWR5PSg1LCAwKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2d6
:::J10gPSBnegogICAgICAgICAgICBiZGVzID0gdGsuQnV0dG9uKGd6LCB0ZXh0PSdE
:::ZXNpbnN0YWxhciBNdXNpa0FMQU4uLi4nLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGNvbW1hbmQ9c2VsZi5fb3BjaW9uZXNfZGVzaW5zdGFsYXIsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgnYnRuJyksIHJl
:::bGllZj0nZmxhdCcsIGJkPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::Y3Vyc29yPSdoYW5kMicsIGJnPScjYTAzMDMwJywgZmc9JyNmZmZmZmYnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWJhY2tncm91bmQ9JyNjMDQz
:::NDMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWZvcmVncm91
:::bmQ9JyNmZmZmZmYnLCB0YWtlZm9jdXM9MCkKICAgICAgICAgICAgYmRlcy5ncmlk
:::KHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PSg4LCAy
:::KSwKICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMsIGlwYWR4PTgpCiAgICAg
:::ICAgICAgIGJkZXMuYmluZCgnPEVudGVyPicsIGxhbWJkYSBlLCBiPWJkZXM6IGIu
:::Y29uZmlndXJlKGJnPScjYzA0MzQzJykpCiAgICAgICAgICAgIGJkZXMuYmluZCgn
:::PExlYXZlPicsIGxhbWJkYSBlLCBiPWJkZXM6IGIuY29uZmlndXJlKGJnPScjYTAz
:::MDMwJykpCiAgICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAg
:::ICAgICAgIHR4dF9iID0gKCdCb3JyYSBlbCBwcm9ncmFtYSB5IHN1cyBkYXRvcyAo
:::aW5jbHVpZG9zIHN1ICcKICAgICAgICAgICAgICAgICAgICAgICAgICdQeXRob24g
:::eSBzdSBGRm1wZWcgcG9ydMOhdGlsZXMpIHkgZWwgaW5zdGFsYWRvciAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnLmJhdC4gVHUgbcO6c2ljYSBkZXNjYXJnYWRh
:::IE5PIHNlIHRvY2EuJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IHR4dF9iID0gKCdCb3JyYSBlbCBwcm9ncmFtYSwgZWwgaW5zdGFsYWRvciwgZWwg
:::aWNvbm8gZGVsICcKICAgICAgICAgICAgICAgICAgICAgICAgICdlc2NyaXRvcmlv
:::LCBsYSBlbnRyYWRhIGRlbCBtZW7DuiwgZWwgY29tYW5kbyAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnwqttdXNpa2FsYW7CuyB5IGxvcyBhanVzdGVzLiBUdSBt
:::w7pzaWNhIGRlc2NhcmdhZGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgJ05P
:::IHNlIHRvY2EuJykKICAgICAgICAgICAgbCA9IHRrLkxhYmVsKGd6LCBhbmNob3I9
:::J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgdGV4dD10eHRfYikKICAgICAgICAgICAgbC5ncmlkKHJvdz0x
:::LCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAg
:::ICAgICAgICAgICAgICAgICBwYWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5f
:::b3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGwpCgogICAgICAgICAgICBzZWxmLl9v
:::cF9yZWZyZXNjYXIoKQogICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWFfb3Bj
:::aW9uZXMoKQogICAgICAgICAgICAjIHYyLjI2OiByZWdpc3RyYXIgbGFzIGZ1ZW50
:::ZXMgZGUgZXN0YSB2ZW50YW5hIHBhcmEgZWwgY2FtYmlvCiAgICAgICAgICAgICMg
:::ZGUgdGVtYSBlbiB2aXZvCiAgICAgICAgICAgIHNlbGYuX3JlZ2lzdHJhcl9mdWVu
:::dGVzKHcpCgogICAgICAgIGRlZiBfb3BfcmVmcmVzY2FyKHNlbGYpOgogICAgICAg
:::ICAgICB3ID0gZ2V0YXR0cihzZWxmLCAnX3dpbl9vcCcsIE5vbmUpCiAgICAgICAg
:::ICAgIGlmIHcgaXMgTm9uZSBvciBub3Qgdy53aW5mb19leGlzdHMoKToKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9vcF9sYmxfY2FycGV0
:::YS5jb25maWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdDYXJwZXRhIGRlIGRl
:::c2NhcmdhcyBhY3R1YWw6XG4nCiAgICAgICAgICAgICAgICAgICAgICsgc3RyKEFK
:::VVNURVMuZ2V0KCdkZXN0aW5vJywgJycpKSkKICAgICAgICAgICAgaW5zdCA9IHNl
:::bGYuX3J1dGFfaW5zdGFsYWRvcigpCiAgICAgICAgICAgIHNlbGYuX29wX2xibF9p
:::bnN0LmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIHRleHQ9J0luc3RhbGFkb3I6
:::ICcgKyAoaW5zdCBpZiBpbnN0IGVsc2UgJ25vIGVuY29udHJhZG8nKSkKCiAgICAg
:::ICAgZGVmIF9vcF9hYnJpcl9jYXJwZXRhKHNlbGYpOgogICAgICAgICAgICBzZWxm
:::Ll9hYnJpcl9kZXN0aW5vKCkKICAgICAgICAgICAgc2VsZi5fb3BfcmVmcmVzY2Fy
:::KCkKCiAgICAgICAgZGVmIF9vcF9jYW1iaWFyX2NhcnBldGEoc2VsZik6CiAgICAg
:::ICAgICAgIHNlbGYuX2NhbWJpYXJfY2FycGV0YSgpCiAgICAgICAgICAgIHNlbGYu
:::X29wX3JlZnJlc2NhcigpCgogICAgICAgIGRlZiBfb3BfcmVzZXRfY2FycGV0YShz
:::ZWxmKToKICAgICAgICAgICAgcG9yX2RlZmVjdG8gPSBfZGVzdGlub19wb3JfZGVm
:::ZWN0bygpCiAgICAgICAgICAgIEFKVVNURVNbJ2Rlc3Rpbm8nXSA9IHN0cihwb3Jf
:::ZGVmZWN0bykKICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAg
:::ICAgc2VsZi5lbnRfY2FycGV0YS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAg
:::IHNlbGYuZW50X2NhcnBldGEuaW5zZXJ0KDAsIHN0cihwb3JfZGVmZWN0bykpCiAg
:::ICAgICAgICAgIHNlbGYuX2xvZygnQ2FycGV0YSBkZSBndWFyZGFkbyByZXN0YWJs
:::ZWNpZGE6ICcKICAgICAgICAgICAgICAgICAgICAgICsgc3RyKHBvcl9kZWZlY3Rv
:::KSwgJ2dyaXMnKQogICAgICAgICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQoKICAg
:::ICAgICBkZWYgX2FwbGljYXJfdGVtYV9vcGNpb25lcyhzZWxmKToKICAgICAgICAg
:::ICAgdyA9IGdldGF0dHIoc2VsZiwgJ193aW5fb3AnLCBOb25lKQogICAgICAgICAg
:::ICBpZiB3IGlzIE5vbmUgb3Igbm90IHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFf
:::YWN0dWFsXQogICAgICAgICAgICB3ZyA9IGdldGF0dHIoc2VsZiwgJ19vcF93Zycs
:::IHt9KQogICAgICAgICAgICBmb3IgayBpbiAoJ21hcmNvJywgJ2dkJywgJ2dwJywg
:::J2d6JywgJ2ZvcCcsICdmcHInKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgICAgICB3Z1trXS5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgICAgICBmb3IgayBpbiAoJ2dkJywgJ2dwJywgJ2d6Jyk6
:::CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgd2dba10u
:::Y29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBw
:::YXNzCiAgICAgICAgICAgIGZvciBsYmwgaW4gd2cuZ2V0KCdsYWJlbHNfdCcsICgp
:::KToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBsYmwu
:::Y29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAg
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBh
:::c3MKICAgICAgICAgICAgZm9yIGxibCBpbiB3Zy5nZXQoJ2xhYmVsc18yJywgKCkp
:::OgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGxibC5j
:::b25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8yJ10pCiAgICAgICAg
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBh
:::c3MKCiAgICAgICAgZGVmIF9ydXRhX2luc3RhbGFkb3Ioc2VsZik6CiAgICAgICAg
:::ICAgIHAgPSBzdHIoQUpVU1RFUy5nZXQoJ2luc3RhbGFkb3InKSBvciAnJykuc3Ry
:::aXAoKQogICAgICAgICAgICBpZiBwIGFuZCBQYXRoKHApLmlzX2ZpbGUoKToKICAg
:::ICAgICAgICAgICAgIHJldHVybiBwCiAgICAgICAgICAgIGlmIG9zLm5hbWUgPT0g
:::J250JzoKICAgICAgICAgICAgICAgIGZvciBkIGluIChQYXRoLmhvbWUoKSAvICdE
:::b3dubG9hZHMnLAogICAgICAgICAgICAgICAgICAgICAgICAgIFBhdGguaG9tZSgp
:::IC8gJ0Rlc2NhcmdhcycsIFBhdGguaG9tZSgpKToKICAgICAgICAgICAgICAgICAg
:::ICBjID0gZCAvICdEZXNjYXJnYWRvck11c2ljYS5iYXQnCiAgICAgICAgICAgICAg
:::ICAgICAgaWYgYy5pc19maWxlKCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJl
:::dHVybiBzdHIoYykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGMg
:::PSBQYXRoLmhvbWUoKSAvICdNdXNpa0FMQU4uc2gnCiAgICAgICAgICAgICAgICBp
:::ZiBjLmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICByZXR1cm4gc3RyKGMp
:::CiAgICAgICAgICAgIHJldHVybiBOb25lCgogICAgICAgIGRlZiBfYnVzY2FyX3Rl
:::cm1pbmFsKHNlbGYpOgogICAgICAgICAgICBmb3IgdCBpbiAoJ3F0ZXJtaW5hbCcs
:::ICdrb25zb2xlJywgJ2dub21lLXRlcm1pbmFsJywKICAgICAgICAgICAgICAgICAg
:::ICAgICd4ZmNlNC10ZXJtaW5hbCcsICdtYXRlLXRlcm1pbmFsJywgJ2x4dGVybWlu
:::YWwnLAogICAgICAgICAgICAgICAgICAgICAgJ3Rlcm1pbmF0b3InLCAnYWxhY3Jp
:::dHR5JywgJ2tpdHR5JywgJ3RpbGl4JywgJ3h0ZXJtJywKICAgICAgICAgICAgICAg
:::ICAgICAgICd4LXRlcm1pbmFsLWVtdWxhdG9yJyk6CiAgICAgICAgICAgICAgICBw
:::ID0gc2h1dGlsLndoaWNoKHQpCiAgICAgICAgICAgICAgICBpZiBwOgogICAgICAg
:::ICAgICAgICAgICAgIHJldHVybiBwCiAgICAgICAgICAgIHJldHVybiBOb25lCgog
:::ICAgICAgIGRlZiBfb3BjaW9uZXNfcmVpbnN0YWxhcihzZWxmKToKICAgICAgICAg
:::ICAgaW5zdCA9IHNlbGYuX3J1dGFfaW5zdGFsYWRvcigpCiAgICAgICAgICAgIGlm
:::IG5vdCBpbnN0OgogICAgICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3Io
:::CiAgICAgICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAg
:::ICAgICAgICAgICAgICAgICAnTm8gZW5jdWVudHJvIGVsIGluc3RhbGFkb3IgZGUg
:::TXVzaWtBTEFOLlxuXG4nCiAgICAgICAgICAgICAgICAgICAgKyAoJ1Z1ZWx2ZSBh
:::IGRlc2NhcmdhciBlbCBhcmNoaXZvICcKICAgICAgICAgICAgICAgICAgICAgICAn
:::RGVzY2FyZ2Fkb3JNdXNpY2EuYmF0LicKICAgICAgICAgICAgICAgICAgICAgICBp
:::ZiBvcy5uYW1lID09ICdudCcgZWxzZQogICAgICAgICAgICAgICAgICAgICAgICdW
:::dWVsdmUgYSBpbnN0YWxhcmxvIGNvbiBlbCBjb21hbmRvIGRlIHVuIHNvbG8gJwog
:::ICAgICAgICAgICAgICAgICAgICAgICdwYXNvIGRlIGxhIHDDoWdpbmEgZGVsIHBy
:::b3llY3RvLicpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHIg
:::PSBtZXNzYWdlYm94LmFza3llc25vKAogICAgICAgICAgICAgICAgJ0FjdHVhbGl6
:::YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICdTZSBhYnJpcsOhIGVsIGlu
:::c3RhbGFkb3IgZW4gdW5hIHZlbnRhbmEgbnVldmE6XG4nCiAgICAgICAgICAgICAg
:::ICArIGluc3QgKyAnXG5cbicKICAgICAgICAgICAgICAgICdDb21wcnVlYmEgc2kg
:::aGF5IHZlcnNpw7NuIG51ZXZhLCBpbnN0YWxhIGxvIHF1ZSBmYWx0ZSB5ICcKICAg
:::ICAgICAgICAgICAgICdyZXBhcmEgZWwgcHJvZ3JhbWEuIEFsIHRlcm1pbmFyLCBN
:::dXNpa0FMQU4gc2UgYWJyZSBkZSAnCiAgICAgICAgICAgICAgICAnbnVldm8geSBl
:::c3RhIHZlbnRhbmEgc2UgY2llcnJhLlxuXG7Cv0NvbnRpbnVhcj8nKQogICAgICAg
:::ICAgICBpZiBub3QgcjoKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAg
:::ICAgICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbJ2NtZCcsICcvYycsICdz
:::dGFydCcsICcnLCBpbnN0XSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGNsb3NlX2Zkcz1UcnVlKQogICAgICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgICAgICB0ZXJtID0gc2VsZi5fYnVzY2FyX3Rlcm1pbmFsKCkK
:::ICAgICAgICAgICAgICAgICAgICBpZiBub3QgdGVybToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnQWN0dWFsaXphciAvIHJlcGFyYXInLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ05vIHNlIGVuY29udHLDsyBuaW5ndW5hIHRlcm1pbmFs
:::LiDDgWJyZWxvICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdkZXNkZSB0
:::dSB0ZXJtaW5hbDpcbiAgYmFzaCAiJyArIGluc3QgKyAnIicpCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgICAgIG9yZGVuID0g
:::KCdiYXNoICIkMCI7IHJjPSQ/OyBpZiBbICRyYyAtbmUgMCBdOyB0aGVuICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnZWNobzsgcmVhZCAtciAtcCAiW011
:::c2lrQUxBTl0gUHVsc2EgRW50ZXIgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdwYXJhIGNlcnJhciBlc3RhIHZlbnRhbmEuLi4iIF87IGZpOyAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2V4aXQgJHJjJykKICAgICAgICAgICAg
:::ICAgICAgICBpZiBQYXRoKHRlcm0pLm5hbWUgPT0gJ2dub21lLXRlcm1pbmFsJzoK
:::ICAgICAgICAgICAgICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbdGVybSwg
:::Jy0tJywgJ2Jhc2gnLCAnLWMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBvcmRlbiwgaW5zdF0sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAg
:::ICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICBz
:::dWJwcm9jZXNzLlBvcGVuKFt0ZXJtLCAnLWUnLCAnYmFzaCcsICctYycsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIG9yZGVuLCBpbnN0
:::XSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGFy
:::dF9uZXdfc2Vzc2lvbj1UcnVlKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::IGFzIGU6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3dlcnJvcignQWN0
:::dWFsaXphciAvIHJlcGFyYXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ05vIHNlIHB1ZG8gYWJyaXIgZWwgaW5zdGFsYWRvcjogJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgKyBzdHIoZSkpCiAgICAg
:::ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5kZXN0cm95KCkKICAg
:::ICAgICAgICAgb3MuX2V4aXQoMCkKCiAgICAgICAgZGVmIF9vcGNpb25lc19kZXNp
:::bnN0YWxhcihzZWxmKToKICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQnOgog
:::ICAgICAgICAgICAgICAgYmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykg
:::b3Igc3RyKAogICAgICAgICAgICAgICAgICAgIFBhdGguaG9tZSgpIC8gJ0FwcERh
:::dGEnIC8gJ1JvYW1pbmcnKQogICAgICAgICAgICAgICAgZGV0YWxsZSA9ICgnIMK3
:::IEVsIHByb2dyYW1hIHkgc3VzIGRhdG9zOiAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICsgc3RyKFBhdGgoYmFzZSkgLyAnTXVzaWtBTEFOJykKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgKyAnIChpbmNsdXllIHN1IFB5dGhvbiB5IHN1IEZG
:::bXBlZyBwb3J0w6F0aWxlcyknKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICAgICAgZGV0YWxsZSA9ICgnIMK3IEVsIHByb2dyYW1hOiAnICsgc3RyKEFQUF9E
:::SVIpICsKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3IEVsIGluc3Rh
:::bGFkb3I6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgKyBzdHIoc2VsZi5f
:::cnV0YV9pbnN0YWxhZG9yKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgb3IgUGF0aC5ob21lKCkgLyAnTXVzaWtBTEFOLnNoJykgKwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnXG4gwrcgRWwgaWNvbm8gZGVsIGVzY3JpdG9yaW8g
:::eSBsYSBlbnRyYWRhIGRlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdt
:::ZW7DuiBkZSBhcGxpY2FjaW9uZXMnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdcbiDCtyBFbCBjb21hbmRvIMKrbXVzaWthbGFuwrsgKGZpc2ggeSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICd+Ly5sb2NhbC9iaW4pJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnXG4gwrcgTG9zIGFqdXN0ZXMgZ3VhcmRhZG9zJykK
:::ICAgICAgICAgICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm8oCiAgICAgICAgICAg
:::ICAgICAnRGVzaW5zdGFsYXIgTXVzaWtBTEFOJywKICAgICAgICAgICAgICAgICfC
:::v1NlZ3VybyBxdWUgcXVpZXJlcyBERVNJTlNUQUxBUiBNdXNpa0FMQU4/XG5cbicK
:::ICAgICAgICAgICAgICAgICdTZSBlbGltaW5hcsOhOlxuJyArIGRldGFsbGUgKyAn
:::XG5cbicKICAgICAgICAgICAgICAgICdUdSBtw7pzaWNhIGRlc2NhcmdhZGEgTk8g
:::c2UgdG9jYS4gRXN0YSB2ZW50YW5hIHNlIGNlcnJhcsOhICcKICAgICAgICAgICAg
:::ICAgICdhbCB0ZXJtaW5hcjsgcGFyYSB2b2x2ZXIgYSB1c2FyIGVsIHByb2dyYW1h
:::LCBpbnN0w6FsYWxvICcKICAgICAgICAgICAgICAgICdkZSBudWV2byBjb21vIGxh
:::IHByaW1lcmEgdmV6LlxuXG7Cv0NvbnRpbnVhcj8nKQogICAgICAgICAgICBpZiBu
:::b3QgcjoKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBmYWxsb3Mg
:::PSBfZGVzaW5zdGFsYXJfcHJvZ3JhbWEoKQogICAgICAgICAgICBpZiBmYWxsb3Mg
:::YW5kIG9zLm5hbWUgIT0gJ250JzoKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3gu
:::c2hvd3dhcm5pbmcoCiAgICAgICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFkbyAo
:::Y29uIGF2aXNvcyknLAogICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4gc2Ug
:::aGEgZGVzaW5zdGFsYWRvLCBwZXJvIG5vIHNlIHB1ZGllcm9uICcKICAgICAgICAg
:::ICAgICAgICAgICAnYm9ycmFyIGVzdG9zIGFyY2hpdm9zIChiw7NycmFsb3MgYSBt
:::YW5vIHNpIHF1aWVyZXMpOlxuXG4nCiAgICAgICAgICAgICAgICAgICAgKyAnXG4n
:::LmpvaW4oJyDCtyAnICsgZiBmb3IgZiBpbiBmYWxsb3NbOjhdKSkKICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2luZm8oCiAg
:::ICAgICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFkbycsCiAgICAgICAgICAgICAg
:::ICAgICAgJ011c2lrQUxBTiBzZSBoYSBkZXNpbnN0YWxhZG8uXG5cbsKhSGFzdGEg
:::cHJvbnRvIScpCiAgICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAg
:::ICAgICAgICAgIF9saW1waWV6YV9kaWZlcmlkYV93aW5kb3dzKCkKICAgICAgICAg
:::ICAgc2VsZi5kZXN0cm95KCkKICAgICAgICAgICAgb3MuX2V4aXQoMCkKCiAgICAg
:::ICAgZGVmIF9hbF9jZXJyYXIoc2VsZik6CiAgICAgICAgICAgIGlmIHNlbGYuX29j
:::dXBhZG8gYW5kIG5vdCBtZXNzYWdlYm94LmFza29rY2FuY2VsKAogICAgICAgICAg
:::ICAgICAgICAgICdTYWxpcicsICdIYXkgdW5hIHRhcmVhIGVuIGN1cnNvLiAnCiAg
:::ICAgICAgICAgICAgICAgICAgJ8K/U2VndXJvIHF1ZSBxdWllcmVzIHNhbGlyPycp
:::OgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZGVzdHJv
:::eSgpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tIHJlZ2lzdHJvIChsb2cpCiAgICAgICAgZGVmIF9sb2co
:::c2VsZiwgbXNnLCB0YWc9J2luZm8nKToKICAgICAgICAgICAgc2VsZi50eHRfbG9n
:::LmNvbmZpZ3VyZShzdGF0ZT0nbm9ybWFsJykKICAgICAgICAgICAgbl9saW5lYXMg
:::PSBpbnQoc2VsZi50eHRfbG9nLmluZGV4KCdlbmQtMWMnKS5zcGxpdCgnLicpWzBd
:::KQogICAgICAgICAgICBpZiBuX2xpbmVhcyA+IDkwMDoKICAgICAgICAgICAgICAg
:::IHNlbGYudHh0X2xvZy5kZWxldGUoJzEuMCcsICcyMDAuMCcpCiAgICAgICAgICAg
:::IHNlbGYudHh0X2xvZy5pbnNlcnQoJ2VuZCcsIHN0cihtc2cpICsgJ1xuJywgdGFn
:::KQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuc2VlKCdlbmQnKQogICAgICAgICAg
:::ICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdkaXNhYmxlZCcpCgogICAg
:::ICAgIGRlZiBfbGltcGlhcl9sb2coc2VsZik6CiAgICAgICAgICAgIHNlbGYudHh0
:::X2xvZy5jb25maWd1cmUoc3RhdGU9J25vcm1hbCcpCiAgICAgICAgICAgIHNlbGYu
:::dHh0X2xvZy5kZWxldGUoJzEuMCcsICdlbmQnKQogICAgICAgICAgICBzZWxmLnR4
:::dF9sb2cuY29uZmlndXJlKHN0YXRlPSdkaXNhYmxlZCcpCgogICAgICAgIGRlZiBf
:::Ym9tYmVhcl9jb2xhKHNlbGYpOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
:::ICAgICB3aGlsZSBUcnVlOgogICAgICAgICAgICAgICAgICAgIGV2ID0gc2VsZi5j
:::b2xhLmdldF9ub3dhaXQoKQogICAgICAgICAgICAgICAgICAgIHRpcG8gPSBldlsw
:::XQogICAgICAgICAgICAgICAgICAgIGlmIHRpcG8gPT0gJ2xvZyc6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgIHNlbGYuX2xvZyhldlsxXSwgZXZbMl0pCiAgICAgICAg
:::ICAgICAgICAgICAgZWxpZiB0aXBvID09ICdwcm9nJzoKICAgICAgICAgICAgICAg
:::ICAgICAgICAgcGN0LCB0ZXh0byA9IGV2WzFdLCBldlsyXQogICAgICAgICAgICAg
:::ICAgICAgICAgICBpZiBwY3QgaXMgTm9uZToKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHNlbGYuYmFycmEuc3RvcCgpCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZShtb2RlPSdpbmRldGVybWluYXRlJykK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuc3RhcnQoNjAp
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0nZGV0ZXJtaW5hdGUn
:::KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1
:::cmUodmFsdWU9bWF4KDAsIG1pbigxMDAsIHBjdCkpKQogICAgICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9dGV4dG8pCiAg
:::ICAgICAgICAgICAgICAgICAgZWxpZiB0aXBvID09ICdlc3RpbWFjaW9uJzoKICAg
:::ICAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5jb25maWd1
:::cmUoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0ZXh0PWV2WzFdLCBmZz1U
:::RU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ2FjZW50byddKQogICAgICAgICAgICAg
:::ICAgICAgIGVsaWYgdGlwbyA9PSAncmVzdWx0YWRvcyc6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgICMgdjIuMjY6IGxsZWdhbiBsb3MgcmVzdWx0YWRvcyBkZSBsYSBi
:::dXNxdWVkYQogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9tb3N0cmFyX3Jl
:::c3VsdGFkb3MoZXZbMV0sIGV2WzJdKQogICAgICAgICAgICAgICAgICAgIGVsaWYg
:::dGlwbyA9PSAncHJlZ3VudGFyJzoKICAgICAgICAgICAgICAgICAgICAgICAgIyB2
:::Mi4xNDogZWwgaGlsbyBkZSBkZXNjYXJnYSBwaWRlIHVuYSBkZWNpc2lvbiBhbAog
:::ICAgICAgICAgICAgICAgICAgICAgICAjIHVzdWFyaW8gKHJlaW50ZW50YXIgY29u
:::IGNhbGlkYWQgbWFzIGJhamEpLiBMYQogICAgICAgICAgICAgICAgICAgICAgICAj
:::IHJlc3B1ZXN0YSB2aWFqYSBwb3IgbGEgY29sYSBxdWUgdHJhZSBlbCBldmVudG8u
:::CiAgICAgICAgICAgICAgICAgICAgICAgIF8sIHRpdHVsbywgdGV4dG8sIHJlc3Ag
:::PSBldgogICAgICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICByID0gbWVzc2FnZWJveC5hc2t5ZXNubyh0aXR1bG8sIHRl
:::eHRvKQogICAgICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgciA9IEZhbHNlCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJl
:::c3AucHV0X25vd2FpdChib29sKHIpKQogICAgICAgICAgICAgICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFz
:::cwogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAnZmluJzoKICAgICAg
:::ICAgICAgICAgICAgICAgICAgc2VsZi5fZmluX3RhcmVhKGV2WzFdLCBldlsyXSwg
:::ZXZbM10gaWYgbGVuKGV2KSA+IDMgZWxzZSAnJykKICAgICAgICAgICAgZXhjZXB0
:::IHF1ZXVlLkVtcHR5OgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBz
:::ZWxmLmFmdGVyKDgwLCBzZWxmLl9ib21iZWFyX2NvbGEpCgogICAgICAgICMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRh
:::cmVhcwogICAgICAgIGRlZiBfaGFiaWxpdGFyX2FjY2lvbmVzKHNlbGYsIG9uLCBn
:::cnVwbz1Ob25lKToKICAgICAgICAgICAgaWYgb246CiAgICAgICAgICAgICAgICAj
:::IGZpbiBkZSB0YXJlYTogVE9ETyB2dWVsdmUgYSBlc3RhciBhY3Rpdm8KICAgICAg
:::ICAgICAgICAgIG5vbWJyZXMgPSBzZXQoKQogICAgICAgICAgICAgICAgZm9yIGcg
:::aW4gR1JVUE9TX0FDQ0lPTi52YWx1ZXMoKToKICAgICAgICAgICAgICAgICAgICBu
:::b21icmVzLnVwZGF0ZShnKQogICAgICAgICAgICAgICAgZXN0YWRvLCBjdXJzb3Ig
:::PSAnbm9ybWFsJywgJ2hhbmQyJwogICAgICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICAgICAgbm9tYnJlcyA9IHNldChHUlVQT1NfQUNDSU9OLmdldChncnVwbywgKCkp
:::KQogICAgICAgICAgICAgICAgZXN0YWRvLCBjdXJzb3IgPSAnZGlzYWJsZWQnLCAn
:::YXJyb3cnCiAgICAgICAgICAgIGZvciBub21icmUgaW4gbm9tYnJlczoKICAgICAg
:::ICAgICAgICAgIGIgPSBnZXRhdHRyKHNlbGYsIG5vbWJyZSwgTm9uZSkKICAgICAg
:::ICAgICAgICAgIGlmIGIgaXMgbm90IE5vbmUgYW5kIGIud2luZm9fZXhpc3RzKCk6
:::CiAgICAgICAgICAgICAgICAgICAgYi5jb25maWd1cmUoc3RhdGU9ZXN0YWRvLCBj
:::dXJzb3I9Y3Vyc29yKQoKICAgICAgICBkZWYgX2luaWNpYXIoc2VsZiwgb2JqZXRp
:::dm8sIGNmZywgdGV4dG8sIGdydXBvPSdkZXNjYXJnYScpOgogICAgICAgICAgICBp
:::ZiBzZWxmLl9vY3VwYWRvOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdZYSBo
:::YXkgdW5hIHRhcmVhIGVuIGN1cnNvOyBlc3BlcmEgYSBxdWUgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICd0ZXJtaW5lLicsICdhdmlzbycpCiAgICAgICAgICAg
:::ICAgICByZXR1cm4gRmFsc2UKICAgICAgICAgICAgc2VsZi5fb2N1cGFkbyA9IFRy
:::dWUKICAgICAgICAgICAgc2VsZi5faGFiaWxpdGFyX2FjY2lvbmVzKEZhbHNlLCBn
:::cnVwbykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0
:::PXRleHRvKQogICAgICAgICAgICB0aHJlYWRpbmcuVGhyZWFkKHRhcmdldD1vYmpl
:::dGl2bywgYXJncz0oY2ZnLCksIGRhZW1vbj1UcnVlKS5zdGFydCgpCiAgICAgICAg
:::ICAgIHJldHVybiBUcnVlCgogICAgICAgIGRlZiBfZmluX3RhcmVhKHNlbGYsIHRp
:::cG8sIG9rLCBtZW5zYWplPScnKToKICAgICAgICAgICAgc2VsZi5fb2N1cGFkbyA9
:::IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX2hhYmlsaXRhcl9hY2Npb25lcyhUcnVl
:::KQogICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICBzZWxm
:::LmJhcnJhLmNvbmZpZ3VyZShtb2RlPSdkZXRlcm1pbmF0ZScpCiAgICAgICAgICAg
:::IHNlbGYuYmFycmEuY29uZmlndXJlKHZhbHVlPTApCiAgICAgICAgICAgIGlmIHRp
:::cG8gPT0gJ2Rlc2NhcmdhJyBhbmQgb2s6CiAgICAgICAgICAgICAgICBzZWxmLmxi
:::bF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0xpc3RvLicpCiAgICAgICAgICAgICAg
:::ICAjIExhIGRlc2NhcmdhIGZ1ZSBiaWVuOiBzZSBsaW1waWEgbGEgVVJMIHBhcmEg
:::bGEgc2lndWllbnRlLgogICAgICAgICAgICAgICAgc2VsZi5fcmVzZXRfdXJsKCkK
:::ICAgICAgICAgICAgZWxpZiB0aXBvID09ICdidXNxdWVkYScgYW5kIG9rOgogICAg
:::ICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0
:::by4nKQogICAgICAgICAgICBlbGlmIG5vdCBvazoKICAgICAgICAgICAgICAgIHNl
:::bGYubGJsX2VzdGFkby5jb25maWd1cmUodGV4dD0nVGVybWluYWRvIGNvbiBlcnJv
:::cmVzLicpCiAgICAgICAgICAgICAgICBpZiB0aXBvID09ICdkZXNjYXJnYSc6CiAg
:::ICAgICAgICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICdFcnJvcicsIG1lbnNhamUgb3IgJ05vIHNlIHB1ZG8g
:::Y29tcGxldGFyIGxhIHRhcmVhLiAnCiAgICAgICAgICAgICAgICAgICAgICAgICdS
:::ZXZpc2EgZWwgcmVnaXN0cm8gcGFyYSBtw6FzIGRldGFsbGVzLicpCgogICAgICAg
:::IGRlZiBfdXJsX3ZhbGlkYShzZWxmKToKICAgICAgICAgICAgaWYgc2VsZi5fZW5f
:::cGxhY2Vob2xkZXI6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ1ByaW1lcm8g
:::cGVnYSBsYSBVUkwgZGVsIHZpZGVvIGRlIFlvdVR1YmUuJywgJ2F2aXNvJykKICAg
:::ICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIHUgPSBzZWxmLmVu
:::dF91cmwuZ2V0KCkuc3RyaXAoKS5zdHJpcCgnIicpLnN0cmlwKCInIikKICAgICAg
:::ICAgICAgaWYgbm90IHU6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0xhIFVS
:::TCBlc3TDoSB2YWPDrWEuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVy
:::biBOb25lCiAgICAgICAgICAgIGlmIG5vdCByZS5tYXRjaChyJ15odHRwcz86Ly8n
:::LCB1LCByZS5JKToKICAgICAgICAgICAgICAgIGlmIHJlLm1hdGNoKHInXnd3d1wu
:::JywgdSwgcmUuSSk6CiAgICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczovLycg
:::KyB1CiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIHNl
:::bGYuX2xvZygnRXNvIG5vIHBhcmVjZSB1bmEgVVJMIChkZWJlIGVtcGV6YXIgcG9y
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2h0dHA6Ly8gbyBodHRw
:::czovLyknLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIHJldHVybiBOb25l
:::CiAgICAgICAgICAgICMgT0pPOiBhcXXDrSBOTyBzZSBxdWl0YSBsaXN0PTsgc2kg
:::bGEgVVJMIHRyYWUgdW5hIHBsYXlsaXN0LAogICAgICAgICAgICAjIF9hY2Npb25f
:::ZGVzY2FyZ2FyIHByZWd1bnRhcsOhIHF1w6kgaGFjZXIgY29uIGVsbGEuCiAgICAg
:::ICAgICAgIHJldHVybiB1CgogICAgICAgIGRlZiBfYWNjaW9uX2VzdGltYXIoc2Vs
:::Zik6CiAgICAgICAgICAgIHVybCA9IHNlbGYuX3VybF92YWxpZGEoKQogICAgICAg
:::ICAgICBpZiBub3QgdXJsOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBjZmcgPSB7J3VybCc6IHVy
:::bH0KICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2VzdGltYXIs
:::IGNmZywgJ0VzdGltYW5kbyB0YW1hw7FvLi4uJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnZXN0aW1hY2lvbicpCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGlt
:::YWNpb24uY29uZmlndXJlKAogICAgICAgICAgICAgICAgdGV4dD0nQ2FsY3VsYW5k
:::by4uLicsIGZnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsndGV4dG8yJ10pCgog
:::ICAgICAgIGRlZiBfYWNjaW9uX2Rlc2NhcmdhcihzZWxmKToKICAgICAgICAgICAg
:::dXJsID0gc2VsZi5fdXJsX3ZhbGlkYSgpCiAgICAgICAgICAgIGlmIG5vdCB1cmw6
:::CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5fZ3VhcmRh
:::cigpCiAgICAgICAgICAgIHBsYXlsaXN0ID0gRmFsc2UKICAgICAgICAgICAgaWYg
:::ZXNfdXJsX3BsYXlsaXN0KHVybCk6CiAgICAgICAgICAgICAgICByID0gbWVzc2Fn
:::ZWJveC5hc2t5ZXNub2NhbmNlbCgKICAgICAgICAgICAgICAgICAgICAnTXVzaWtB
:::TEFOIOKAlCBsaXN0YSBkZSByZXByb2R1Y2Npw7NuJywKICAgICAgICAgICAgICAg
:::ICAgICAnRXN0YSBVUkwgcGVydGVuZWNlIGEgdW5hIGxpc3RhIGRlIHJlcHJvZHVj
:::Y2nDs24uXG5cbicKICAgICAgICAgICAgICAgICAgICAnICBTw40gIOKGkiAgZGVz
:::Y2FyZ2FyIGxhIHBsYXlsaXN0IGNvbXBsZXRhXG4nCiAgICAgICAgICAgICAgICAg
:::ICAgJyAgICAgICAgIChwYXVzYSBkZSAyIHMgZW50cmUgY2FuY2lvbmVzKVxuJwog
:::ICAgICAgICAgICAgICAgICAgICcgIE5PICDihpIgIGRlc2NhcmdhciBzb2xvIGVz
:::dGEgY2FuY2nDs25cbicKICAgICAgICAgICAgICAgICAgICAnICBDYW5jZWxhciAg
:::4oaSICBubyBkZXNjYXJnYXIgbmFkYScpCiAgICAgICAgICAgICAgICBpZiByIGlz
:::IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdEZXNjYXJnYSBj
:::YW5jZWxhZGEuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICAgICAgaWYgcjoKICAgICAgICAgICAgICAgICAgICBwbGF5bGlz
:::dCA9IFRydWUKICAgICAgICAgICAgICAgIGVsaWYgZXNfc29sb19saXN0YSh1cmwp
:::OgogICAgICAgICAgICAgICAgICAgICMgRXMgdW5hIHBsYXlsaXN0IHB1cmE6IG5v
:::IGhheSAidW5hIGNhbmNpw7NuIiBhaMOtCiAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5fbG9nKCdFc2EgVVJMIGVzIHVuYSBsaXN0YSBjb21wbGV0YTsgc2UgZGVzY2Fy
:::Z2Fyw6EgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZW50ZXJhLics
:::ICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgcGxheWxpc3QgPSBUcnVlCiAg
:::ICAgICAgICAgIGNmZyA9IHsndXJsJzogdXJsLCAncGxheWxpc3QnOiBwbGF5bGlz
:::dH0KICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2Rlc2Nhcmdh
:::ciwgY2ZnLCAnRGVzY2FyZ2FuZG8uLi4nLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdkZXNjYXJnYScpCgogICAgICAgIGRlZiBfYWNjaW9uX2NvbXByb2Jhcihz
:::ZWxmKToKICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgIHNl
:::bGYuX2luaWNpYXIoc2VsZi5faGlsb19jb21wcm9iYXIsIHt9LAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdDb21wcm9iYW5kbyBsYSBjYXJwZXRhLi4uJywgJ2Nv
:::bXByb2JhY2lvbicpCgogICAgICAgIGRlZiBfYWNjaW9uX2FjdHVhbGl6YXIoc2Vs
:::Zik6CiAgICAgICAgICAgIGlmIG5vdCBZVF9ETFA6CiAgICAgICAgICAgICAgICBz
:::ZWxmLl9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG87IGVqZWN1dGEgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQu
:::JywgJ2Vycm9yJykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBz
:::ZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fYWN0dWFsaXphciwge30sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ0FjdHVhbGl6YW5kbyB5dC1kbHAuLi4nLCAnYWN0
:::dWFsaXphY2lvbicpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGhpbG9zCiAgICAgICAgZGVmIF9oaWxv
:::X2VzdGltYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29s
:::YQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvLiBFamVjdXRhICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdCBw
:::YXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2VzdGltYWNpb24nLCAneXQtZGxwIG5vIGRpc3BvbmlibGUnKSkK
:::ICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGxvZygn
:::T2J0ZW5pZW5kbyBpbmZvcm1hY2nDs24gZGVsIHZpZGVvLi4uJywgJ2dyaXMnKQog
:::ICAgICAgICAgICAgICAgbyA9IHsncXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3Mn
:::OiBUcnVlLCAnbm9wbGF5bGlzdCc6IFRydWUsCiAgICAgICAgICAgICAgICAgICAg
:::ICdzb2NrZXRfdGltZW91dCc6IDMwLCAnbG9nZ2VyJzogUkVHSVNUUk99CiAgICAg
:::ICAgICAgICAgICBfYW50aV9ib3QobykKICAgICAgICAgICAgICAgIGlmIGVzX3Vy
:::bF9wbGF5bGlzdChjZmdbJ3VybCddKToKICAgICAgICAgICAgICAgICAgICBsb2co
:::JyhsYSBVUkwgY29udGllbmUgdW5hIHBsYXlsaXN0OiBsYSBlc3RpbWFjacOzbiBl
:::cyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdzb2xvIGRlbCB2aWRlbyBwZWdh
:::ZG8pJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHVi
:::ZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgICAgICBpbmZvID0geWRsLmV4
:::dHJhY3RfaW5mbyhjZmdbJ3VybCddLCBkb3dubG9hZD1GYWxzZSkKICAgICAgICAg
:::ICAgICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAgICAg
:::ICBpZiBub3QgZHVyOgogICAgICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgcHVk
:::byBvYnRlbmVyIGxhIGR1cmFjacOzbiBkZWwgdmlkZW8uJywgJ2Vycm9yJykKICAg
:::ICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNpb24nLCAnU2luIGRh
:::dG9zIHBhcmEgZXN0aW1hcicpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICAgICAgY2xhdmUgPSBzZWxmLl9mbXRfYWN0dWFsX3NvbG8oQUpV
:::U1RFUy5nZXQoJ2Zvcm1hdG8nLCAnQUFDJykpCiAgICAgICAgICAgICAgICB0YW0g
:::PSBlc3RpbWFyX2J5dGVzKGR1ciwgY2xhdmUsIEFKVVNURVMuZ2V0KCdjYWxpZGFk
:::JyksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGJvb2woQUpV
:::U1RFUy5nZXQoJ2VtYmViZXInLCBUcnVlKSkpCiAgICAgICAgICAgICAgICB0aXR1
:::bG8gPSBzdHIoaW5mby5nZXQoJ3RpdGxlJykgb3IgJycpWzo3MF0KICAgICAgICAg
:::ICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgICAgICBsb2coJ+KZqiAn
:::ICsgdGl0dWxvLCAndGl0dWxvJykKICAgICAgICAgICAgICAgIHRleHRvID0gKGYn
:::fnt0YW0gLyAxMDQ4NTc2Oi4xZn0gTUIgwrcgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgZidkdXJhY2nDs24ge2ZtdF90aWVtKGR1cil9IMK3ICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGYne2NsYXZlfSB7QUpVU1RFUy5nZXQoImNhbGlkYWQi
:::LCAiIil9Jy5yc3RyaXAoKSkKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZXN0
:::aW1hY2lvbicsIHRleHRvKSkKICAgICAgICAgICAgICAgIGxvZygnRXN0aW1hY2nD
:::s246ICcgKyB0ZXh0bywgJ29rJykKICAgICAgICAgICAgICAgIGxvZygnRWwgdGFt
:::YcOxbyByZWFsIHB1ZWRlIHZhcmlhciBhbGdvIHNlZ8O6biBsYSBmdWVudGUuJywK
:::ICAgICAgICAgICAgICAgICAgICAnZ3JpcycpCiAgICAgICAgICAgIGV4Y2VwdCBF
:::eGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIGxvZyhmJ05vIHNlIHB1ZG8g
:::ZXN0aW1hcjoge3NlbGYuX21zZ19lcnJvcihlKX0nLCAnZXJyb3InKQogICAgICAg
:::ICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ05vIHNlIHB1ZG8gZXN0
:::aW1hcicpKQogICAgICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdmaW4nLCAnZXN0aW1hY2lvbicsIFRydWUsICcnKSkKCiAgICAgICAg
:::ZGVmIF9mbXRfYWN0dWFsX3NvbG8oc2VsZiwgY2xhdmUpOgogICAgICAgICAgICBy
:::ZXR1cm4gY2xhdmUgaWYgY2xhdmUgaW4gRk9STUFUT1MgZWxzZSAnQUFDJwoKICAg
:::ICAgICBkZWYgX2Rlc2Nhcmdhcl91bmEoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGNvbGEpOgogICAgICAgICAgICAiIiJEZXNjYXJnYSB5IGNvbnZpZXJ0ZSBV
:::TkEgVVJMLiBEZXZ1ZWx2ZSBlbCBQYXRoIGZpbmFsIG8gTm9uZS4iIiIKICAgICAg
:::ICAgICAgaWYgY2xhdmUgPT0gJ1dNQSc6CiAgICAgICAgICAgICAgICByZXR1cm4g
:::ZGVzY2FyZ2FyX3dtYSh1cmwsIGNhbGlkYWRfYXJnLCBkZXN0aW5vLCBlbWJlYmVy
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY29sYSlbMV0K
:::ICAgICAgICAgICAgaWYgY2xhdmUgPT0gJ0FWSSc6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4gZGVzY2FyZ2FyX2F2aSh1cmwsIGRlc3Rpbm8sIGNvbGEpWzFdCiAgICAg
:::ICAgICAgIHJldHVybiBkZXNjYXJnYXJfYXVkaW8odXJsLCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsIGRlc3Rpbm8sIGVtYmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgY29sYSlbMV0KCiAgICAgICAgZGVmIF9kZXNjYXJnYXJfbG90
:::ZShzZWxmLCB1cmxzLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBkZXN0aW5vLCBjb2xhLCB0aXR1bG9zPU5v
:::bmUsIHRpdHVsb19wbD1Ob25lKToKICAgICAgICAgICAgIiIiQmFqYSB1bmEgbGlz
:::dGEgZGUgVVJMcyB1bmEgYSB1bmEsIGNvbiAyIHMgZGUgZGVzY2Fuc28gZW50cmUK
:::ICAgICAgICAgICAgY2FuY2lvbmVzIHBhcmEgbm8gc2F0dXJhciBhIFlvdVR1YmUu
:::IFNpcnZlIGEgbGFzIHBsYXlsaXN0cwogICAgICAgICAgICAodjIuMTUpIHkgYSBs
:::YXMgZGVzY2FyZ2FzIG11bHRpcGxlcyBkZSBsYSBidXNxdWVkYSAodjIuMjYpLgog
:::ICAgICAgICAgICBEZXZ1ZWx2ZSAoZGVzY2FyZ2FkYXMsIHRvdGFsKS4iIiIKICAg
:::ICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgdG90YWwgPSBsZW4o
:::dXJscykKICAgICAgICAgICAgaWYgdGl0dWxvX3BsOgogICAgICAgICAgICAgICAg
:::bG9nKGYnUGxheWxpc3Qgwqt7dGl0dWxvX3BsfcK7IOKAlCB7dG90YWx9IHbDrWRl
:::byhzKS4nLCAndGl0dWxvJykKICAgICAgICAgICAgb2thcyA9IDAKICAgICAgICAg
:::ICAgZmFsbG9zID0gW10KICAgICAgICAgICAgZm9yIGksIHUgaW4gZW51bWVyYXRl
:::KHVybHMpOgogICAgICAgICAgICAgICAgdGl0ID0gKHRpdHVsb3NbaV0gaWYgdGl0
:::dWxvcyBhbmQgaSA8IGxlbih0aXR1bG9zKQogICAgICAgICAgICAgICAgICAgICAg
:::IGFuZCB0aXR1bG9zW2ldIGVsc2UgdSlbOjcwXQogICAgICAgICAgICAgICAgaWYg
:::aToKICAgICAgICAgICAgICAgICAgICB0aW1lLnNsZWVwKDIpICAgIyBkZXNjYW5z
:::byBlbnRyZSBjYW5jaW9uZXMKICAgICAgICAgICAgICAgIGxvZyhmJ1t7aSArIDF9
:::L3t0b3RhbH1dIOKZqiB7dGl0fScsICd0aXR1bG8nKQogICAgICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgICAgIGFyY2hpdm8gPSBzZWxmLl9kZXNjYXJn
:::YXJfdW5hKHUsIGNsYXZlLCBjYWxpZGFkX2FyZywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBlbWJlYmVyLCBkZXN0aW5v
:::LCBjb2xhKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlMjoK
:::ICAgICAgICAgICAgICAgICAgICBpZiBfZXNfcmVzdHJpY2Npb25fZWRhZChzdHIo
:::ZTIpKToKICAgICAgICAgICAgICAgICAgICAgICAgIyB2Mi4xNTogdmlkZW8gcmVz
:::dHJpbmdpZG8gcG9yIGVkYWQ6IG5pbmd1bmEgdsOtYQogICAgICAgICAgICAgICAg
:::ICAgICAgICAjIHNpcnZlIHNpbiBzZXNpw7NuIGFiaWVydGEuIFNlIHNhbHRhIGNv
:::biBhdmlzbwogICAgICAgICAgICAgICAgICAgICAgICAjIGNsYXJvIHkgbGEgbGlz
:::dGEgc2lndWUgY29uIGxhcyBkZW3DoXMgY2FuY2lvbmVzLgogICAgICAgICAgICAg
:::ICAgICAgICAgICBsb2coZifinJYgW3tpICsgMX0ve3RvdGFsfV0ge3RpdH06IHRp
:::ZW5lICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdSRVNUUklDQ0nDk04g
:::REUgRURBRDsgWW91VHViZSBubyBkZWphICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdiYWphcmxhIHNpbiBzZXNpw7NuIGFiaWVydGEuIEJ1c2NhIG90cmEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3ZlcnNpw7NuIHNpbiBsYSBy
:::ZXN0cmljY2nDs24uJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICAgICAg
:::ZmFsbG9zLmFwcGVuZCh0aXQgKyAnIChyZXN0cmljY2nDs24gZGUgZWRhZCknKQog
:::ICAgICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAg
:::ICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZTIpKToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgIyBibG9xdWVvIGFudGktYm90OiBhYm9ydGFyIHBhcmEgcXVlIGVs
:::IHJlaW50ZW50bwogICAgICAgICAgICAgICAgICAgICAgICAjIGF1dG9tw6F0aWNv
:::IGRlIF9oaWxvX2Rlc2NhcmdhciBzZSBlbmNhcmd1ZQogICAgICAgICAgICAgICAg
:::ICAgICAgICByYWlzZQogICAgICAgICAgICAgICAgICAgIGFyY2hpdm8gPSBOb25l
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyWIFt7aSArIDF9L3t0b3RhbH1d
:::IEZhbGzDszoge3NlbGYuX21zZ19lcnJvcihlMil9JywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2Vycm9yJykKICAgICAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5k
:::IFBhdGgoYXJjaGl2bykuZXhpc3RzKCk6CiAgICAgICAgICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBmbXRfdGFtKFBhdGgoYXJj
:::aGl2bykuc3RhdCgpLnN0X3NpemUpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0
:::IE9TRXJyb3I6CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9ICc/JwogICAg
:::ICAgICAgICAgICAgICAgIGxvZyhmJyAgIOKclCB7UGF0aChhcmNoaXZvKS5uYW1l
:::fSAgKHt0YW19KScKICAgICAgICAgICAgICAgICAgICAgICAgZid7dGV4dG9fY2Fs
:::aWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpfScsICdvaycpCiAgICAgICAgICAgICAg
:::ICAgICAgb2thcyArPSAxCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICAgICAgICAgIGZhbGxvcy5hcHBlbmQodGl0KQogICAgICAgICAgICBsb2coZidM
:::aXN0YSB0ZXJtaW5hZGE6IHtva2FzfSBkZSB7dG90YWx9IGRlc2NhcmdhZGEocyku
:::JywKICAgICAgICAgICAgICAgICdvaycgaWYgbm90IGZhbGxvcyBlbHNlICdhdmlz
:::bycpCiAgICAgICAgICAgIGlmIGZhbGxvczoKICAgICAgICAgICAgICAgIGxvZygn
:::U2luIGRlc2NhcmdhcjogJwogICAgICAgICAgICAgICAgICAgICsgJyDCtyAnLmpv
:::aW4oZls6NDBdIGZvciBmIGluIGZhbGxvc1s6OF0pCiAgICAgICAgICAgICAgICAg
:::ICAgKyAoJy4uLicgaWYgbGVuKGZhbGxvcykgPiA4IGVsc2UgJycpLCAnZ3Jpcycp
:::CiAgICAgICAgICAgIHJldHVybiBva2FzLCB0b3RhbAoKICAgICAgICBkZWYgX2Rl
:::c2Nhcmdhcl9wbGF5bGlzdChzZWxmLCB1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywg
:::ZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBkZXN0aW5v
:::LCBjb2xhKToKICAgICAgICAgICAgIiIiQmFqYSB1bmEgbGlzdGEgZW50ZXJhIGRl
:::IFlvdVR1YmUsIHVuYSBjYW5jaW9uIHRyYXMgb3RyYS4KICAgICAgICAgICAgRGV2
:::dWVsdmUgKGRlc2NhcmdhZGFzLCB0b3RhbCkuIiIiCiAgICAgICAgICAgIGRlZiBs
:::b2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cn
:::LCBtLCB0KSkKCiAgICAgICAgICAgIGxvZygnTGV5ZW5kbyBsYSBsaXN0YSBkZSBy
:::ZXByb2R1Y2Npw7NuLi4uJywgJ2dyaXMnKQogICAgICAgICAgICBvID0geydxdWll
:::dCc6IFRydWUsICdub193YXJuaW5ncyc6IFRydWUsCiAgICAgICAgICAgICAgICAg
:::J2V4dHJhY3RfZmxhdCc6ICdpbl9wbGF5bGlzdCcsICdzb2NrZXRfdGltZW91dCc6
:::IDMwLAogICAgICAgICAgICAgICAgICdsb2dnZXInOiBSRUdJU1RST30KICAgICAg
:::ICAgICAgX2FudGlfYm90KG8pCiAgICAgICAgICAgIHdpdGggWVRfRExQLllvdXR1
:::YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICBpbmZvID0geWRsLmV4dHJh
:::Y3RfaW5mbyh1cmwsIGRvd25sb2FkPUZhbHNlKQogICAgICAgICAgICBlbnRyYWRh
:::cyA9IGxpc3QoaW5mby5nZXQoJ2VudHJpZXMnKSBvciBbXSkKICAgICAgICAgICAg
:::aWYgbm90IGVudHJhZGFzOgogICAgICAgICAgICAgICAgbG9nKCdObyBzZSB2aW8g
:::bmluZ3VuYSBjYW5jacOzbiBlbiBsYSBsaXN0YTsgc2UgaW50ZW50YSAnCiAgICAg
:::ICAgICAgICAgICAgICAgJ2NvbW8gdmlkZW8gc3VlbHRvLicsICdhdmlzbycpCiAg
:::ICAgICAgICAgICAgICBhcmNoaXZvID0gc2VsZi5fZGVzY2FyZ2FyX3VuYShzaW5f
:::cGxheWxpc3QodXJsKVswXSwgY2xhdmUsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVz
:::dGlubywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGNvbGEpCiAgICAgICAgICAgICAgICByZXR1cm4gKDEgaWYgYXJjaGl2byBl
:::bHNlIDApLCAxCiAgICAgICAgICAgIHRpdHVsb19wbCA9IHN0cihpbmZvLmdldCgn
:::dGl0bGUnKSBvciAnbGlzdGEnKVs6NzBdCiAgICAgICAgICAgIHVybHMsIHRpdHVs
:::b3MgPSBbXSwgW10KICAgICAgICAgICAgZm9yIGUgaW4gZW50cmFkYXM6CiAgICAg
:::ICAgICAgICAgICB1ID0gc3RyKGUuZ2V0KCd3ZWJwYWdlX3VybCcpIG9yIGUuZ2V0
:::KCd1cmwnKSBvciAnJykKICAgICAgICAgICAgICAgIGlmIHUgYW5kIG5vdCB1LnN0
:::YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAgICAgICAgICAgICB1ID0gJ2h0dHBz
:::Oi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIHUKICAgICAgICAgICAgICAg
:::IGlmIG5vdCB1IGFuZCBlLmdldCgnaWQnKToKICAgICAgICAgICAgICAgICAgICB1
:::ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIHN0cihlWydp
:::ZCddKQogICAgICAgICAgICAgICAgaWYgbm90IHUuc3RhcnRzd2l0aCgnaHR0cCcp
:::OgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICB1
:::cmxzLmFwcGVuZCh1KQogICAgICAgICAgICAgICAgdGl0dWxvcy5hcHBlbmQoc3Ry
:::KGUuZ2V0KCd0aXRsZScpIG9yIHUgb3IgJz8nKVs6NzBdKQogICAgICAgICAgICBy
:::ZXR1cm4gc2VsZi5fZGVzY2FyZ2FyX2xvdGUodXJscywgY2xhdmUsIGNhbGlkYWRf
:::YXJnLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgZGVzdGlubywgY29sYSwgdGl0dWxvcz10aXR1bG9zLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdGl0dWxvX3BsPXRpdHVsb19w
:::bCkKCiAgICAgICAgZGVmIF9oaWxvX2Rlc2NhcmdhcihzZWxmLCBjZmcpOgogICAg
:::ICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0s
:::IHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwg
:::dCkpCgogICAgICAgICAgICAjIHYyLjI2OiBjZmcgcHVlZGUgdHJhZXIgJ2xvdGUn
:::IChkZXNjYXJnYXMgZGUgbGEgYnVzcXVlZGEpCiAgICAgICAgICAgICMgc2luICd1
:::cmwnIGluZGl2aWR1YWwKICAgICAgICAgICAgdXJsID0gY2ZnLmdldCgndXJsJywg
:::JycpCiAgICAgICAgICAgIGNsYXZlID0gc2VsZi5fZm10X2FjdHVhbF9zb2xvKEFK
:::VVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FBQycpKQogICAgICAgICAgICBjYWxpZGFk
:::ID0gQUpVU1RFUy5nZXQoJ2NhbGlkYWQnLCAnMTI4aycpCiAgICAgICAgICAgIGVt
:::YmViZXIgPSBib29sKEFKVVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1ZSkpCiAgICAg
:::ICAgICAgIGRlc3Rpbm8gPSBydXRhX2V4cGFuZCgKICAgICAgICAgICAgICAgIHN0
:::cihBSlVTVEVTLmdldCgnZGVzdGlubycsIF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCkp
:::KSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaWYgWVRfRExQIGlz
:::IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgbG9nKCd5dC1kbHAgbm8gZXN0w6Eg
:::aW5zdGFsYWRvLiBFamVjdXRhICcKICAgICAgICAgICAgICAgICAgICAgICAgJ0Rl
:::c2NhcmdhZG9yTXVzaWNhLmJhdCBwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykK
:::ICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScs
:::IEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAneXQtZGxwIG5v
:::IGVzdMOhIGluc3RhbGFkby4nKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgICAgIGRlc3Rpbm8ubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgICAgICAgICAgICAgaWYgY2xhdmUgaW4gKCdGTEFDJywg
:::J1dBVicpOgogICAgICAgICAgICAgICAgICAgIGNhbGlkYWRfYXJnID0gJzAnCiAg
:::ICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIGNhbGlkYWRf
:::YXJnID0gKHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIoY2FsaWRhZCkpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgb3IgKCcxMjgnIGlmIGNsYXZl
:::ID09ICdBQUMnIGVsc2UgJzMyMCcpKQogICAgICAgICAgICAgICAgaWYgY2ZnLmdl
:::dCgnbG90ZScpOgogICAgICAgICAgICAgICAgICAgICMgdjIuMjY6IGRlc2Nhcmdh
:::IG11bHRpcGxlIGRlc2RlIGxhIGJ1c3F1ZWRhIChjb2xhIGRlCiAgICAgICAgICAg
:::ICAgICAgICAgIyBjYW5jaW9uZXMgZWxlZ2lkYXMgZW4gZWwgYXJib2wgZGUgcmVz
:::dWx0YWRvcykKICAgICAgICAgICAgICAgICAgICBva2FzLCB0b3RhbCA9IHNlbGYu
:::X2Rlc2Nhcmdhcl9sb3RlKAogICAgICAgICAgICAgICAgICAgICAgICBjZmdbJ2xv
:::dGUnXSwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAg
:::ICAgICAgICAgICAgICAgICAgICBjb2xhKQogICAgICAgICAgICAgICAgICAgIGlm
:::IG9rYXMgYW5kIG9rYXMgPT0gdG90YWw6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IGxvZyhmJ0NhcnBldGE6IHtkZXN0aW5vfScsICdncmlzJykKICAgICAgICAgICAg
:::ICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBUcnVlLCAn
:::JykpCiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGYnU2UgZGVzY2FyZ2Fyb24ge29r
:::YXN9IGRlIHt0b3RhbH0gZGUgbGEgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ3NlbGVjY2lvbi4gUmV2aXNhIGVsIHJlZ2lzdHJvOyBsYXMgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2ZhbGxhZGFzIHNlIHB1
:::ZWRlbiByZWludGVudGFyLicpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICAgICAgaWYgY2ZnLmdldCgncGxheWxpc3QnKToKICAgICAgICAg
:::ICAgICAgICAgICBva2FzLCB0b3RhbCA9IHNlbGYuX2Rlc2Nhcmdhcl9wbGF5bGlz
:::dCgKICAgICAgICAgICAgICAgICAgICAgICAgdXJsLCBjbGF2ZSwgY2FsaWRhZF9h
:::cmcsIGVtYmViZXIsIGRlc3Rpbm8sIGNvbGEpCiAgICAgICAgICAgICAgICAgICAg
:::aWYgb2thcyBhbmQgb2thcyA9PSB0b3RhbDoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgbG9nKGYnQ2FycGV0YToge2Rlc3Rpbm99JywgJ2dyaXMnKQogICAgICAgICAg
:::ICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIFRydWUs
:::ICcnKSkKICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAg
:::ICAgICAgICBjb2xhLnB1dCgoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::ZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBmJ1NlIGRlc2Nhcmdhcm9uIHtva2FzfSBkZSB7dG90YWx9IGRlIGxhICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdwbGF5bGlzdC4gTGEgVVJMIG5v
:::IHNlIGhhIGJvcnJhZG8gcG9yIHNpICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdxdWllcmVzIHJlaW50ZW50YXJsby4nKSkKICAgICAgICAgICAgICAgICAg
:::ICByZXR1cm4KICAgICAgICAgICAgICAgIHVybF91bmljYSA9IHNpbl9wbGF5bGlz
:::dCh1cmwpWzBdCiAgICAgICAgICAgICAgICAjIHYyLjE1OiBlc2NhbGVyYSBhdXRv
:::bcOhdGljYSBkZSByZWludGVudG9zOiBwcmltZXJvIGxhCiAgICAgICAgICAgICAg
:::ICAjIHbDrWEgY2zDoXNpY2EgZGUgbGEgdjIuODsgc2kgWW91VHViZSBwaWRlIGNv
:::bmZpcm1hY2nDs24sCiAgICAgICAgICAgICAgICAjIGxhcyB2w61hcyBtw7N2aWxl
:::cyBkZSBsYSB2Mi45LiBMYSByZXN0cmljY2nDs24gZGUgZWRhZCBzZQogICAgICAg
:::ICAgICAgICAgIyBkZXRlY3RhIGFwYXJ0ZSAocmVpbnRlbnRhciBubyBzaXJ2ZSkg
:::Y29uIHN1IGF2aXNvLgogICAgICAgICAgICAgICAgYXJjaGl2bywgY2xhc2UsIG1z
:::Z19lcnIgPSBkZXNjYXJnYV9jb25fZXNjYWxlcmEoCiAgICAgICAgICAgICAgICAg
:::ICAgc2VsZiwgdXJsX3VuaWNhLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIs
:::IGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgY29sYSkKICAgICAgICAgICAg
:::ICAgIGlmIGFyY2hpdm8gYW5kIFBhdGgoYXJjaGl2bykuZXhpc3RzKCk6CiAgICAg
:::ICAgICAgICAgICAgICAgYXJjaGl2byA9IFBhdGgoYXJjaGl2bykKICAgICAgICAg
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9IGZt
:::dF90YW0oYXJjaGl2by5zdGF0KCkuc3Rfc2l6ZSkKICAgICAgICAgICAgICAgICAg
:::ICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0g
:::Jz8nCiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyUIMKhTGlzdG8hICB7YXJj
:::aGl2by5uYW1lfSAgKHt0YW19KScKICAgICAgICAgICAgICAgICAgICAgICAgZid7
:::dGV4dG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpfScsICdvaycpCiAgICAg
:::ICAgICAgICAgICAgICAgIyB2Mi4xNDogc2kgcXVlZG8gY29uIGNhbGlkYWQgbWFz
:::IGJhamEgcXVlIGxhIHBlZGlkYSwKICAgICAgICAgICAgICAgICAgICAjIHByZWd1
:::bnRhciBzaSBzZSByZWludGVudGEgcG9yIG90cmFzIHZpYXMgKHF1ZWRhcmEKICAg
:::ICAgICAgICAgICAgICAgICAjIGNvbiBsYSBtZWpvciBkZSBsYXMgZG9zKSBvIHNl
:::IGNvbnNlcnZhIGVzdGEuCiAgICAgICAgICAgICAgICAgICAgYXJjaGl2byA9IHJl
:::aW50ZW50b19jYWxpZGFkKAogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLCB1
:::cmxfdW5pY2EsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgZGVzdGlubywgYXJjaGl2bywgY29sYSkKICAgICAgICAg
:::ICAgICAgICAgICBsb2coZidDYXJwZXRhOiB7YXJjaGl2by5wYXJlbnR9JywgJ2dy
:::aXMnKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2Nh
:::cmdhJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgZWxpZiBjbGFzZSA9PSAn
:::ZWRhZCc6CiAgICAgICAgICAgICAgICAgICAgbG9nKCfinJYgTm8gc2UgcHVlZGUg
:::ZGVzY2FyZ2FyOiBlbCB2aWRlbyB0aWVuZSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICdSRVNUUklDQ0nDk04gREUgRURBRC4gTm8gZXMgdW4gZmFsbG8gZGUgbGEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAnYXBwOiBZb3VUdWJlIG5vIGRlamEg
:::YmFqYXIgZXNlIHZpZGVvIHNpbiB1bmEgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAnc2VzacOzbiBhYmllcnRhLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCdRdcOpIGhhY2VyOiBidXNjYSBvdHJhIHZlcnNpw7NuIGRlIGxhIGNh
:::bmNpw7NuICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3NpbiByZXN0cmljY2nD
:::s24gZGUgZWRhZCAobHlyaWMgdmlkZW8sIHJhZGlvICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2VkaXQsIG90cm8gY2FuYWwpIHkgZGVzY2FyZ2EgZXNhLicsICdn
:::cmlzJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNj
:::YXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnRWwg
:::dmlkZW8gdGllbmUgcmVzdHJpY2Npw7NuIGRlIGVkYWQ6IG5vIHNlICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ3B1ZWRlIGRlc2Nhcmdhci4gQnVzY2Eg
:::b3RybyB2aWRlbyBzaW4gbGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAncmVzdHJpY2Npw7NuLicpKQogICAgICAgICAgICAgICAgZWxpZiBjbGFzZSA9
:::PSAnYm90JzoKICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBZb3VUdWJlIHBp
:::ZGnDsyB2ZXJpZmljYWNpw7NuIHBvciB0b2RhcyBsYXMgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAndsOtYXM6ICcgKyAobXNnX2VyciBvciAnJylbOjI1MF0sICdl
:::cnJvcicpCiAgICAgICAgICAgICAgICAgICAgbG9nKCdTdWVsZW4gZnVuY2lvbmFy
:::OiBlc3BlcmFyIHVub3MgbWludXRvcywgcHVsc2FyICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ0N0cmwrVSAoYWN0dWFsaXphciB5dC1kbHApIG8gcHJvYmFyIGNv
:::biBvdHJhICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3JlZCAoZWwgd2lmaSBk
:::ZSBjYXNhKS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQo
:::KCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRlc2NhcmdhICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJyh2ZXJpZmljYWNpw7NuIGRlIFlv
:::dVR1YmUpLiBSZXZpc2EgZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAncmVnaXN0cm8uJykpCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygn4pyWIE5vIHNlIHB1ZG8gZGVzY2FyZ2FyOiAnICsgKG1z
:::Z19lcnIgb3IgJycpCiAgICAgICAgICAgICAgICAgICAgICAgIFs6MjUwXSwgJ2Vy
:::cm9yJykKICAgICAgICAgICAgICAgICAgICBsb2coJ1NlIHByb2LDsyBhdXRvbcOh
:::dGljYW1lbnRlIHBvciB0b2RhcyBsYXMgdsOtYXMgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAnaW50ZXJuYXMuIENvbnNlam9zOiByZXZpc2EgbGEgVVJMIHkgdHUg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAnY29uZXhpw7NuOyBzaSBZb3VUdWJl
:::IGNhbWJpw7MgYWxnbywgcHVsc2EgQ3RybCtVICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJyhhY3R1YWxpemFyIHl0LWRscCkgeSByZWludGVudGEuJywgJ2dyaXMn
:::KQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2Nhcmdh
:::JywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBw
:::dWRvIGNvbXBsZXRhciBsYSBkZXNjYXJnYS4gUmV2aXNhICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2VsIHJlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxl
:::cy4nKSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAg
:::ICAgICAgICAgbm9tYnJlX2V4YyA9IHR5cGUoZSkuX19uYW1lX18KICAgICAgICAg
:::ICAgICAgIGlmIG5vbWJyZV9leGMgPT0gJ0Rvd25sb2FkRXJyb3InOgogICAgICAg
:::ICAgICAgICAgICAgIGxpbmVhcyA9IFtsIGZvciBsIGluIHN0cihlKS5zdHJpcCgp
:::LnNwbGl0bGluZXMoKSBpZiBsLnN0cmlwKCldCiAgICAgICAgICAgICAgICAgICAg
:::bXNnID0gbGluZWFzWzBdWzozMDBdIGlmIGxpbmVhcyBlbHNlICdlcnJvciBkZXNj
:::b25vY2lkbycKICAgICAgICAgICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qo
:::c3RyKGUpKToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgX0FOVElfQk9UWydj
:::b21ibyddID09IDA6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBsb2coJ1lv
:::dVR1YmUgZXN0w6EgcGlkaWVuZG8gdmVyaWZpY2FjacOzbiAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2FudGktYm90IHBhcmEgZXN0YSByZWQuIFJl
:::aW50ZW50YW5kbyBjb24gJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICd1bmEgdsOtYSBpbnRlcm5hIGFsdGVybmF0aXZhLi4uJywgJ2F2aXNvJykKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDEK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICB0aW1lLnNsZWVwKDMpICAgIyByZXNwaXJvIHBhcmEg
:::ZWwgNDI5CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5faGls
:::b19kZXNjYXJnYXIoY2ZnKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHJldHVybgogICAgICAgICAgICAgICAgICAgICAgICAgICAgZmluYWxseToKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBfQU5USV9CT1RbJ2NvbWJvJ10g
:::PSAwCiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIFlvdVR1YmUgc2ln
:::dWUgcGlkaWVuZG8gdmVyaWZpY2FjacOzbjogJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgKyBtc2csICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgICAg
:::IGxvZygnU3VlbGVuIGZ1bmNpb25hcjogZXNwZXJhciB1bm9zIG1pbnV0b3MsICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdwdWxzYXIgQ3RybCtVIChhY3R1
:::YWxpemFyIHl0LWRscCkgbyBwcm9iYXIgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2NvbiBvdHJhIHJlZCAoZWwgd2lmaSBkZSBjYXNhKS4nLCAnZ3Jpcycp
:::CiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCfinJYgTm8gc2UgcHVkbyBkZXNjYXJnYXI6ICcgKyBtc2csICdlcnJv
:::cicpCiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygnQ29uc2Vqb3M6IHJldmlz
:::YSBsYSBVUkwgeSB0dSBjb25leGnDs247IHNpICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdZb3VUdWJlIGNhbWJpw7MgYWxnbywgcHVsc2EgQ3RybCtVICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICcoYWN0dWFsaXphciB5dC1kbHAp
:::IHkgcmVpbnRlbnRhLicsICdncmlzJykKICAgICAgICAgICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKGYn4pyWIEVycm9yIGluZXNwZXJhZG8gKHtu
:::b21icmVfZXhjfSk6IHtlfScsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAg
:::dGIgPSB0cmFjZWJhY2suZm9ybWF0X2V4YyhsaW1pdD0zKQogICAgICAgICAgICAg
:::ICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgd2l0aCBvcGVuKExP
:::R19FUlJPUkVTLCAnYScsIGVuY29kaW5nPSd1dGYtOCcpIGFzIGZoOgogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZmgud3JpdGUodGIgKyAnXG4nKQogICAgICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rl
:::c2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ05vIHNl
:::IHB1ZG8gY29tcGxldGFyIGxhIGRlc2NhcmdhLiBSZXZpc2EgZWwgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdyZWdpc3RybyBwYXJhIG3DoXMgZGV0YWxsZXMu
:::JykpCgogICAgICAgIGRlZiBfaGlsb19jb21wcm9iYXIoc2VsZiwgY2ZnKToKICAg
:::ICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyht
:::LCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0s
:::IHQpKQoKICAgICAgICAgICAgY2FycGV0YSA9IHJ1dGFfZXhwYW5kKAogICAgICAg
:::ICAgICAgICAgc3RyKEFKVVNURVMuZ2V0KCdkZXN0aW5vJywgX2Rlc3Rpbm9fcG9y
:::X2RlZmVjdG8oKSkpKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBp
:::ZiBub3QgY2FycGV0YS5pc19kaXIoKToKICAgICAgICAgICAgICAgICAgICBsb2co
:::ZidMYSBjYXJwZXRhIHRvZGF2w61hIG5vIGV4aXN0ZToge2NhcnBldGF9JywgJ2F2
:::aXNvJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21w
:::cm9iYWNpb24nLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICBpZiBGRlBST0JFIGlzIE5vbmU6CiAgICAgICAgICAg
:::ICAgICAgICAgbG9nKCdmZnByb2JlIG5vIGVzdMOhIGRpc3BvbmlibGUgKHZpZW5l
:::IGNvbiBGRm1wZWcpLiAnCiAgICAgICAgICAgICAgICAgICAgICAgICdFamVjdXRh
:::IERlc2NhcmdhZG9yTXVzaWNhLmJhdCBwYXJhIGluc3RhbGFybG8uJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykpCiAgICAg
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBleHRzID0gKCcu
:::bTRhJywgJy5tcDMnLCAnLmZsYWMnLCAnLndhdicsICcud21hJywgJy5hdmknKQog
:::ICAgICAgICAgICAgICAgYXJjaGl2b3MgPSBbcCBmb3IgcCBpbiBzb3J0ZWQoY2Fy
:::cGV0YS5yZ2xvYignKicpKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYg
:::cC5pc19maWxlKCkgYW5kIHAuc3VmZml4Lmxvd2VyKCkgaW4gZXh0cwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgYW5kICdfdG1wJyBub3QgaW4gcC5wYXJ0c10K
:::ICAgICAgICAgICAgICAgIGxvZyhmJ0NvbXByb2JhbmRvIHtsZW4oYXJjaGl2b3Mp
:::fSBhcmNoaXZvKHMpIGVuICcKICAgICAgICAgICAgICAgICAgICBmJ3tjYXJwZXRh
:::fSAuLi4nLCAndGl0dWxvJykKICAgICAgICAgICAgICAgIGlmIG5vdCBhcmNoaXZv
:::czoKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIGhheSBhcmNoaXZvcyBkZSBh
:::dWRpbyBvIHZpZGVvIHRvZGF2w61hLicsICdncmlzJykKICAgICAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykp
:::CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICB0b3Rh
:::bCA9IDAKICAgICAgICAgICAgICAgIGJhamFzID0gMAogICAgICAgICAgICAgICAg
:::Zm9yIHAgaW4gYXJjaGl2b3M6CiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgICAgICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBbc3RyKEZGUFJPQkUpLCAnLXYnLCAnZXJyb3In
:::LCAnLXNob3dfZW50cmllcycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2Zvcm1hdD1iaXRfcmF0ZSxkdXJhdGlvbixzaXplJywgJy1vZicsICdqc29uJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdHIocCldLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSwgc3RkZXJy
:::PXN1YnByb2Nlc3MuUElQRSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRl
:::eHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdyZXBsYWNlJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHRpbWVvdXQ9MzApCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIGRhdG9zID0ganNvbi5sb2FkcyhyLnN0ZG91dCBvciAne30n
:::KS5nZXQoJ2Zvcm1hdCcsIHt9KQogICAgICAgICAgICAgICAgICAgICAgICBrYnBz
:::ID0gaW50KGZsb2F0KGRhdG9zLmdldCgnYml0X3JhdGUnKSBvciAwKSAvIDEwMDAp
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGR1ciA9IGZsb2F0KGRhdG9zLmdldCgn
:::ZHVyYXRpb24nKSBvciAwKQogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBp
:::bnQoZmxvYXQoZGF0b3MuZ2V0KCdzaXplJykgb3IgMCkpCiAgICAgICAgICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAg
:::bG9nKGYnwrcge3AubmFtZVs6NjBdfSDigJQgbm8gc2UgcHVkbyBsZWVyJywgJ2F2
:::aXNvJykKICAgICAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAg
:::ICAgICAgICAgICB0b3RhbCArPSB0YW0KICAgICAgICAgICAgICAgICAgICB0ZXh0
:::bywgbml2ZWwgPSBjbGFzZV9jYWxpZGFkKHAuc3VmZml4Lmxvd2VyKCksIGticHMp
:::CiAgICAgICAgICAgICAgICAgICAgaWYgbml2ZWwgPT0gMjoKICAgICAgICAgICAg
:::ICAgICAgICAgICAgYmFqYXMgKz0gMQogICAgICAgICAgICAgICAgICAgIHRhZyA9
:::ICgnb2snIGlmIG5pdmVsID09IDAKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ZWxzZSAoJ2F2aXNvJyBpZiBuaXZlbCA9PSAxIGVsc2UgJ2Vycm9yJykpCiAgICAg
:::ICAgICAgICAgICAgICAgbG9nKGYnwrcge3AubmFtZVs6NThdfSDigJQge3RleHRv
:::fSDCtyB7Zm10X3RpZW0oZHVyKX0gwrcgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICBmJ3tmbXRfdGFtKHRhbSl9JywgdGFnKQogICAgICAgICAgICAgICAgbG9nKGYn
:::UmVzdWx0YWRvOiB7bGVuKGFyY2hpdm9zKX0gYXJjaGl2byhzKSDCtyAnCiAgICAg
:::ICAgICAgICAgICAgICAgZid7Zm10X3RhbSh0b3RhbCl9IGVuIHRvdGFsIMK3IHti
:::YWphc30gY29uIGNhbGlkYWQgYmFqYScsCiAgICAgICAgICAgICAgICAgICAgJ3Rp
:::dHVsbycpCiAgICAgICAgICAgICAgICBpZiBiYWphczoKICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ0NvbnNlam86IGxvcyBhcmNoaXZvcyBtYXJjYWRvcyBlbiByb2pv
:::IHNlIHB1ZWRlbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICd2b2x2ZXIgYSBk
:::ZXNjYXJnYXIgY29uIG3DoXMgYml0cmF0ZS4nLCAnZ3JpcycpCiAgICAgICAgICAg
:::IGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIGxvZyhmJ0Vy
:::cm9yIGFsIGNvbXByb2JhciBsYSBjYXJwZXRhOiB7ZX0nLCAnZXJyb3InKQogICAg
:::ICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4n
:::LCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQoKICAgICAgICBkZWYgX2hpbG9f
:::YWN0dWFsaXphcihzZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5j
:::b2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICBsb2coJ0FjdHVhbGl6YW5kbyB5dC1kbHAgeSBtdXRh
:::Z2VuLi4uJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgcCA9IHN1YnByb2Nlc3Mu
:::cnVuKAogICAgICAgICAgICAgICAgICAgIFtzeXMuZXhlY3V0YWJsZSwgJy1tJywg
:::J3BpcCcsICdpbnN0YWxsJywgJy0tdXBncmFkZScsCiAgICAgICAgICAgICAgICAg
:::ICAgICctLW5vLXdhcm4tc2NyaXB0LWxvY2F0aW9uJywgJ3l0LWRscCcsICdtdXRh
:::Z2VuJ10sCiAgICAgICAgICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQ
:::RSwgc3RkZXJyPXN1YnByb2Nlc3MuU1RET1VULAogICAgICAgICAgICAgICAgICAg
:::IHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdyZXBsYWNlJywg
:::dGltZW91dD02MDApCiAgICAgICAgICAgICAgICBmb3IgbG4gaW4gKHAuc3Rkb3V0
:::IG9yICcnKS5zdHJpcCgpLnNwbGl0bGluZXMoKVstNjpdOgogICAgICAgICAgICAg
:::ICAgICAgIGxvZygnICAgJyArIGxuWzoxNjBdLCAnZ3JpcycpCiAgICAgICAgICAg
:::ICAgICBpZiBwLnJldHVybmNvZGUgPT0gMDoKICAgICAgICAgICAgICAgICAgICBs
:::b2coJ3l0LWRscCBhY3R1YWxpemFkby4gUmVpbmljaWEgbGEgYXBsaWNhY2nDs24g
:::cGFyYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICd1c2FyIGxhIHZlcnNpw7Nu
:::IG51ZXZhLicsICdvaycpCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygnTGEgYWN0dWFsaXphY2nDs24gZmFsbMOzICjCv3NpbiBp
:::bnRlcm5ldD8pLicsICdlcnJvcicpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b24gYXMgZToKICAgICAgICAgICAgICAgIGxvZyhmJ05vIHNlIHB1ZG8gZWplY3V0
:::YXIgcGlwOiB7ZX0nLCAnZXJyb3InKQogICAgICAgICAgICBmaW5hbGx5OgogICAg
:::ICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnYWN0dWFsaXphY2lvbicsIFRy
:::dWUsICcnKSkKCiAgICAgICAgZGVmIF9tc2dfZXJyb3Ioc2VsZiwgZSk6CiAgICAg
:::ICAgICAgIGxpbmVhcyA9IFtsIGZvciBsIGluIHN0cihlKS5zdHJpcCgpLnNwbGl0
:::bGluZXMoKSBpZiBsLnN0cmlwKCldCiAgICAgICAgICAgIHJldHVybiAobGluZWFz
:::WzBdWzoyNTBdIGlmIGxpbmVhcwogICAgICAgICAgICAgICAgICAgIGVsc2UgZid7
:::dHlwZShlKS5fX25hbWVfX306IHNpbiBkZXRhbGxlcycpCgogICAgICAgICMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGFy
:::cmFucXVlCiAgICAgICAgZGVmIF9hcnJhbnF1ZShzZWxmKToKICAgICAgICAgICAg
:::c2VsZi5fbG9nKGYnTXVzaWtBTEFOIHZ7QVBQX1Z9JywgJ3RpdHVsbycpCiAgICAg
:::ICAgICAgIHNlbGYuX2xvZygnTm92ZWRhZGVzIHYyLjI2OiBidXNjYSBjYW5jaW9u
:::ZXMgcG9yIG5vbWJyZSBlbiBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAnZ3J1
:::cG8gwqtCdXNjYXIgZW4gWW91VHViZcK7IChzaW4gcGVnYXIgVVJMKSwgZWxpZ2Ug
:::JwogICAgICAgICAgICAgICAgICAgICAgJ3ZhcmlhcyBjb24gQ3RybCtjbGljIHkg
:::ZGVzY8OhcmdhbGFzIGVuIGNvbGE7IHkgZWwgJwogICAgICAgICAgICAgICAgICAg
:::ICAgJ3RlbWEgbnVldm8gwqtBbGFucyBUb3VjaMK7LiBDdHJsK1U6IGFjdHVhbGl6
:::YXIgJwogICAgICAgICAgICAgICAgICAgICAgJ3l0LWRscCDCtyBDdHJsK0w6IGxp
:::bXBpYXIgcmVnaXN0cm8nLCAnZ3JpcycpCiAgICAgICAgICAgIHRocmVhZGluZy5U
:::aHJlYWQodGFyZ2V0PXNlbGYuX2hpbG9fdmVyc2lvbiwgZGFlbW9uPVRydWUpLnN0
:::YXJ0KCkKCiAgICAgICAgZGVmIF9oaWxvX3ZlcnNpb24oc2VsZik6CiAgICAgICAg
:::ICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0n
:::aW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkK
:::CiAgICAgICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAg
:::bG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvLiBFamVjdXRhICcKICAgICAg
:::ICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFs
:::YXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4n
:::LCAndmVyc2lvbicsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpbnN0YWxhZGEgPSBZVF9E
:::TFAudmVyc2lvbi5fX3ZlcnNpb25fXwogICAgICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uOgogICAgICAgICAgICAgICAgaW5zdGFsYWRhID0gJz8nCiAgICAgICAgICAg
:::IHVsdGltYSA9IE5vbmUKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::d2l0aCB1cmxvcGVuKCdodHRwczovL3B5cGkub3JnL3B5cGkveXQtZGxwL2pzb24n
:::LCB0aW1lb3V0PTEyKSBhcyByOgogICAgICAgICAgICAgICAgICAgIHVsdGltYSA9
:::IGpzb24ubG9hZHMoci5yZWFkKCkuZGVjb2RlKCd1dGYtOCcpKVsnaW5mbyddWyd2
:::ZXJzaW9uJ10KICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAg
:::ICAgICAgIHVsdGltYSA9IE5vbmUKICAgICAgICAgICAgaWYgdWx0aW1hIGlzIE5v
:::bmU6CiAgICAgICAgICAgICAgICBsb2coZid5dC1kbHA6IHZlcnNpw7NuIHtpbnN0
:::YWxhZGF9ICcKICAgICAgICAgICAgICAgICAgICAnKG5vIHNlIHB1ZG8gY29tcHJv
:::YmFyIHNpIGhheSBub3ZlZGFkZXMpLicsICdncmlzJykKICAgICAgICAgICAgZWxp
:::ZiBzdHIodWx0aW1hKSA9PSBzdHIoaW5zdGFsYWRhKToKICAgICAgICAgICAgICAg
:::IGxvZyhmJ3l0LWRscDogZW4gbGEgdWx0aW1hIHZlcnNpb24gKHtpbnN0YWxhZGF9
:::KS4nLCAnaW5mbycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBs
:::b2coZid5dC1kbHA6IGhheSB2ZXJzaW9uIG51ZXZhICh7dWx0aW1hfSk7IGluc3Rh
:::bGFkYTogJwogICAgICAgICAgICAgICAgICAgIGYne2luc3RhbGFkYX0uIFB1bHNh
:::IEN0cmwrVSBwYXJhIGFjdHVhbGl6YXIuJywgJ2F2aXNvJykKICAgICAgICAgICAg
:::aWYgRkZNUEVHIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsb2coJ0ZGbXBlZzog
:::Tk8gRU5DT05UUkFETyDigJQgZWplY3V0YSBEZXNjYXJnYWRvck11c2ljYS5iYXQg
:::JwogICAgICAgICAgICAgICAgICAgICdwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9y
:::JykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZyhmJ0ZGbXBl
:::ZzogT0sgKHtGRk1QRUd9KScsICdncmlzJykKICAgICAgICAgICAgbG9nKCdDYXJw
:::ZXRhIGRlIGd1YXJkYWRvOiAnICsgc3RyKEFKVVNURVMuZ2V0KCdkZXN0aW5vJykp
:::LCAnZ3JpcycpCiAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ3ZlcnNpb24n
:::LCBUcnVlLCAnJykpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIG1haW4KZGVmIG1haW4o
:::KToKICAgIF9yZWNvbmZpZ3VyYXJfc2FsaWRhKCkKICAgICMgW3YyLjI0XSBQYXLD
:::oW1ldHJvIG9wY2lvbmFsIC0tYXZpc28tbGlzdG8gQVJDSElWTyAoc29sbyBsbyBw
:::YXNhIGVsCiAgICAjIGluc3RhbGFkb3IgLnNoIGRlIExpbnV4KTogZW4gY3VhbnRv
:::IGxhIHZlbnRhbmEgZXN0w6EgY3JlYWRhIHkKICAgICMgZGlidWphZGEsIHNlIGVz
:::Y3JpYmUgQVJDSElWTy4gRWwgLnNoIGVzcGVyYSBlc2UgYXJjaGl2byB5LCBhbAog
:::ICAgIyBhcGFyZWNlciwgY2llcnJhIHN1IHRlcm1pbmFsIGRlamFuZG8gbGEgR1VJ
:::IHNvbGEgKGlndWFsIHF1ZSBlbAogICAgIyAuYmF0IGVuIFdpbmRvd3MgY29uIHN0
:::YXJ0ICIiIHB5dGhvbncuZXhlKS4gRW4gV2luZG93cyBubyBzZSBwYXNhCiAgICAj
:::IHkgZXN0byBubyBzZSB1c2EuCiAgICBhcmNoaXZvX2xpc3RvID0gTm9uZQogICAg
:::YXJncyA9IHN5cy5hcmd2WzE6XQogICAgaWYgJy0tYXZpc28tbGlzdG8nIGluIGFy
:::Z3M6CiAgICAgICAgaSA9IGFyZ3MuaW5kZXgoJy0tYXZpc28tbGlzdG8nKQogICAg
:::ICAgIGlmIGkgKyAxIDwgbGVuKGFyZ3MpOgogICAgICAgICAgICBhcmNoaXZvX2xp
:::c3RvID0gYXJnc1tpICsgMV0KICAgICMgW3YyLjI1XSBHdWFyZGFyIGxhIHJ1dGEg
:::ZGVsIGluc3RhbGFkb3IgcXVlIG5vcyBoYSBsYW56YWRvICh2ZXIKICAgICMgX2d1
:::YXJkYXJfaW5zdGFsYWRvcl9kZXNkZV9lbnRvcm5vKS4KICAgIF9ndWFyZGFyX2lu
:::c3RhbGFkb3JfZGVzZGVfZW50b3JubygpCiAgICBpZiBub3QgVEtfT0s6CiAgICAg
:::ICAgcHJpbnQoJ0VzdGEgYXBsaWNhY2nDs24gbmVjZXNpdGEgVGtpbnRlciAoaW50
:::ZXJmYXogZ3LDoWZpY2EpLicpCiAgICAgICAgcHJpbnQoJ0VsIFB5dGhvbiBhY3R1
:::YWwgbm8gbG8gaW5jbHV5ZS4nKQogICAgICAgIHByaW50KCdWdWVsdmUgYSBlamVj
:::dXRhciBEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhciBlbCAnCiAg
:::ICAgICAgICAgICAgJ1B5dGhvbiBhZGVjdWFkby4nKQogICAgICAgIHJldHVybiAx
:::CiAgICBjb21wcm9iYXJfZW50b3JubygpCiAgICBhcHAgPSBBcHAoKQogICAgaWYg
:::YXJjaGl2b19saXN0bzoKICAgICAgICB0cnk6CiAgICAgICAgICAgICMgRGlidWph
:::ciBsYSB2ZW50YW5hIFlBIChhbnRlcyBkZSBtYWlubG9vcCkgcGFyYSBxdWUgZWwg
:::LnNoCiAgICAgICAgICAgICMgY2llcnJlIHN1IHRlcm1pbmFsIGVuIGVsIG1vbWVu
:::dG8gZXhhY3RvOiBuaSBhbnRlcyAocXVlZGFyw61hCiAgICAgICAgICAgICMgdW4g
:::dmFjw61vIHNpbiB2ZW50YW5hKSBuaSBkZXNwdcOpcyAoc29icmFyw61hIHVuIHRl
:::cm1pbmFsKS4KICAgICAgICAgICAgYXBwLnVwZGF0ZV9pZGxldGFza3MoKQogICAg
:::ICAgICAgICBhcHAudXBkYXRlKCkKICAgICAgICAgICAgd2l0aCBvcGVuKGFyY2hp
:::dm9fbGlzdG8sICd3JywgZW5jb2Rpbmc9J3V0Zi04JykgYXMgX2Y6CiAgICAgICAg
:::ICAgICAgICBfZi53cml0ZSgnb2snKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgIHBhc3MKICAgIGFwcC5tYWlubG9vcCgpCiAgICByZXR1cm4g
:::MAoKCmlmIF9fbmFtZV9fID09ICdfX21haW5fXyc6CiAgICB0cnk6CiAgICAgICAg
:::c3lzLmV4aXQobWFpbigpKQogICAgZXhjZXB0IFN5c3RlbUV4aXQ6CiAgICAgICAg
:::cmFpc2UKICAgIGV4Y2VwdCBCYXNlRXhjZXB0aW9uOgogICAgICAgIHRyeToKICAg
:::ICAgICAgICAgd2l0aCBvcGVuKExPR19FUlJPUkVTLCAnYScsIGVuY29kaW5nPSd1
:::dGYtOCcpIGFzIGZoOgogICAgICAgICAgICAgICAgZmgud3JpdGUodHJhY2ViYWNr
:::LmZvcm1hdF9leGMoKSArICdcbicpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoK
:::ICAgICAgICAgICAgcGFzcwogICAgICAgIHJhaXNlCg==
