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
title MusikALAN v2.27
rem  Marca de version: la busca este mismo archivo con findstr para
rem  compararse con la ultima release publicada en GitHub.
rem  NO cambiar el formato de la linea siguiente.
rem VERSION-BUSCABLE: 2.27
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
echo    %C_TIT%MusikALAN v2.27%C_FIN% - preparando el entorno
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
title MusikALAN v2.27 - YouTube a AAC/MP3/FLAC/WAV/WMA/AVI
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
:::YXMgZGUgc2llbXByZS4gRGVzZGUgbGEgdjIuMjcgbGEgYnVzcXVlZGEKc2UgaGFj
:::ZSBlbiBZT1VUVUJFIE1VU0lDIGNvbiBlbCBmaWx0cm8gb2ZpY2lhbCBkZSBjYW5j
:::aW9uZXMgKHNpIE11c2ljCm5vIHJlc3BvbmRlIG8gbm8gdHJhZSBuYWRhLCByZWlu
:::dGVudGEgZW4gWW91VHViZSksIGVsIGdydXBvIGRlbApidXNjYWRvciBzZSBwdWVk
:::ZSBDT0xBUFNBUiB5IHZvbHZlciBhIG1vc3RyYXIgY29uIGVsIGJvdG9uIGRlIGxh
:::IGZpbGEKc3VwZXJpb3IgKHNlIHJlY3VlcmRhIGVuIGFqdXN0ZXMuanNvbiksIGVs
:::IHRlbWEgcG9yIGRlZmVjdG8gcGFzYSBhIHNlcgrCq0FsYW5zIFRvdWNowrsgeSBz
:::dXMgZ3Jpc2VzIHNlIGFjbGFyYXJvbiBwYXJhIGxlZXJzZSBiaWVuIHNvYnJlIG5l
:::Z3JvLgpIYXkgVFJFUyB0ZW1hcyB2aXN1YWxlczogQ2xhcm8sIE9zY3VybyB5IMKr
:::QWxhbnMgVG91Y2jCuyAoZXN0aWxvIENSVC9QUzEKZGUgVGhlU3dvcmRMYXVuY2hl
:::cjogZm9uZG8gbmVncm8gcHVybywgcGFuZWxlcyAjMGQwZDBkLCBjaW50YSByb2ph
:::CiNjYzMzNDQgeSB0aXBvZ3JhZmlhIG1vbm9lc3BhY2lhZGEpLiBFbCB0ZW1hIHNl
:::IGVsaWdlIGVuIGxhIGZpbGEKc3VwZXJpb3IgeSBzZSBndWFyZGEgZW4gYWp1c3Rl
:::cy5qc29uLiBMYSBtaXNtYSBhcHAgc2lydmUgZW4gV2luZG93cyB5CmVuIExpbnV4
:::LgoiIiIKCmltcG9ydCBqc29uCmltcG9ydCBvcwppbXBvcnQgcXVldWUKaW1wb3J0
:::IHJlCmltcG9ydCBzaHV0aWwKaW1wb3J0IHN1YnByb2Nlc3MKaW1wb3J0IHN5cwpp
:::bXBvcnQgdGVtcGZpbGUKaW1wb3J0IHRocmVhZGluZwppbXBvcnQgdGltZQppbXBv
:::cnQgdHJhY2ViYWNrCmZyb20gcGF0aGxpYiBpbXBvcnQgUGF0aApmcm9tIHVybGxp
:::Yi5wYXJzZSBpbXBvcnQgcGFyc2VfcXMsIHF1b3RlX3BsdXMsIHVybGVuY29kZSwg
:::dXJscGFyc2UsIHVybHVucGFyc2UKZnJvbSB1cmxsaWIucmVxdWVzdCBpbXBvcnQg
:::UmVxdWVzdCwgdXJsb3BlbgoKQVBQX1YgPSAnMi4yNycKQVBQX0RJUiA9IFBhdGgo
:::X19maWxlX18pLnJlc29sdmUoKS5wYXJlbnQKUlVUQV9BSlVTVEVTID0gQVBQX0RJ
:::UiAvICdhanVzdGVzLmpzb24nCkxPR19FUlJPUkVTID0gQVBQX0RJUiAvICdkZXNj
:::YXJnYWRvcl9lcnJvcmVzLmxvZycKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBzYWxpZGEK
:::IyBBbCBlamVjdXRhcnNlIGNvbiBweXRob253LmV4ZSAoc2luIGNvbnNvbGEpIHN0
:::ZG91dC9zdGRlcnIgc29uIE5vbmU6CiMgY3VhbHF1aWVyIHByaW50IGZhbGxhcmlh
:::LiBMb3MgcmVkaXJpZ2ltb3MgYSB1biBzaXRpbyBzZWd1cm8uCnRyeToKICAgIGlm
:::IHN5cy5zdGRvdXQgaXMgTm9uZToKICAgICAgICBzeXMuc3Rkb3V0ID0gb3Blbihv
:::cy5kZXZudWxsLCAndycsIGVuY29kaW5nPSd1dGYtOCcpCmV4Y2VwdCBFeGNlcHRp
:::b246CiAgICBwYXNzCnRyeToKICAgIGlmIHN5cy5zdGRlcnIgaXMgTm9uZToKICAg
:::ICAgICBzeXMuc3RkZXJyID0gb3BlbihMT0dfRVJST1JFUywgJ2EnLCBlbmNvZGlu
:::Zz0ndXRmLTgnKQpleGNlcHQgRXhjZXB0aW9uOgogICAgcGFzcwoKCmRlZiBfcmVj
:::b25maWd1cmFyX3NhbGlkYSgpOgogICAgIiIiRXZpdGEgY3Jhc2hlcyBwb3IgY2Fy
:::YWN0ZXJlcyByYXJvcyBzaSBsYSBzYWxpZGEgc2UgcmVkaXJpZ2UuIiIiCiAgICBm
:::b3IgcyBpbiAoc3lzLnN0ZG91dCwgc3lzLnN0ZGVycik6CiAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICBpZiBzIGFuZCBoYXNhdHRyKHMsICdyZWNvbmZpZ3VyZScpOgog
:::ICAgICAgICAgICAgICAgcy5yZWNvbmZpZ3VyZShlcnJvcnM9J3JlcGxhY2UnKQog
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKCgojIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0gdGtpbnRlcgp0cnk6CiAgICBpbXBvcnQgdGtpbnRlciBh
:::cyB0awogICAgZnJvbSB0a2ludGVyIGltcG9ydCBmaWxlZGlhbG9nLCBtZXNzYWdl
:::Ym94LCB0dGsKICAgIGZyb20gdGtpbnRlci5zY3JvbGxlZHRleHQgaW1wb3J0IFNj
:::cm9sbGVkVGV4dAogICAgVEtfT0sgPSBUcnVlCmV4Y2VwdCBFeGNlcHRpb246CiAg
:::ICBUS19PSyA9IEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGFqdXN0ZXMKZGVm
:::IF9jYXJwZXRhX211c2ljYSgpOgogICAgIiIiQ2FycGV0YSAnTXVzaWNhJyByZWFs
:::IGRlbCB1c3VhcmlvIChGT0xERVJJRF9NdXNpYyBkZSBXaW5kb3dzKS4iIiIKICAg
:::IGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICB0cnk6CiAgICAgICAgICAgIGlt
:::cG9ydCBjdHlwZXMKCiAgICAgICAgICAgIGNsYXNzIF9HVUlEKGN0eXBlcy5TdHJ1
:::Y3R1cmUpOgogICAgICAgICAgICAgICAgX2ZpZWxkc18gPSBbKCdEMScsIGN0eXBl
:::cy5jX3Vsb25nKSwgKCdEMicsIGN0eXBlcy5jX3VzaG9ydCksCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAoJ0QzJywgY3R5cGVzLmNfdXNob3J0KSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICgnRDQnLCBjdHlwZXMuY191Ynl0ZSAqIDgp
:::XQoKICAgICAgICAgICAgbXVzaWNhID0gX0dVSUQoMHg0QkQ4RDU3MSwgMHg2RDE5
:::LCAweDQ4RDMsCiAgICAgICAgICAgICAgICAgICAgICAgICAgIChjdHlwZXMuY191
:::Ynl0ZSAqIDgpKDB4QkUsIDB4OTcsIDB4MDMsIDB4MzgsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIDB4NUYsIDB4N0YsIDB4
:::QzUsIDB4Q0UpKQogICAgICAgICAgICBwdHIgPSBjdHlwZXMuY193Y2hhcl9wKCkK
:::ICAgICAgICAgICAgaWYgY3R5cGVzLndpbmRsbC5zaGVsbDMyLlNIR2V0S25vd25G
:::b2xkZXJQYXRoKAogICAgICAgICAgICAgICAgICAgIGN0eXBlcy5ieXJlZihtdXNp
:::Y2EpLCAwLCBOb25lLAogICAgICAgICAgICAgICAgICAgIGN0eXBlcy5ieXJlZihw
:::dHIpKSA9PSAwIGFuZCBwdHIudmFsdWU6CiAgICAgICAgICAgICAgICBydXRhID0g
:::cHRyLnZhbHVlCiAgICAgICAgICAgICAgICBjdHlwZXMud2luZGxsLm9sZTMyLkNv
:::VGFza01lbUZyZWUocHRyKQogICAgICAgICAgICAgICAgcmV0dXJuIHJ1dGEKICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCiAgICByZXR1
:::cm4gc3RyKFBhdGguaG9tZSgpIC8gJ011c2ljJykKCgpkZWYgX2Rlc3Rpbm9fYXBw
:::ZGF0YV92aWVqbygpOgogICAgIiIiQ2FycGV0YSBkZWwgcHJvZ3JhbWEgKGVyYSBl
:::bCBkZXN0aW5vIHBvciBkZWZlY3RvIGVuIGxhIHYyLjIpLiIiIgogICAgYmFzZSA9
:::IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykgb3Igc3RyKFBhdGguaG9tZSgpIC8g
:::J0FwcERhdGEnIC8gJ1JvYW1pbmcnKQogICAgcmV0dXJuIHN0cihQYXRoKGJhc2Up
:::IC8gJ011c2lrQUxBTicpCgoKZGVmIF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCk6CiAg
:::ICAiIiJMb3MgYXJjaGl2b3Mgc2UgZ3VhcmRhbiBlbiBsYSBjYXJwZXRhIE11c2lj
:::YSBkZWwgdXN1YXJpby4iIiIKICAgIHJldHVybiBfY2FycGV0YV9tdXNpY2EoKQoK
:::CkFKVVNURVNfREVGRUNUTyA9IHsKICAgICdkZXN0aW5vJzogX2Rlc3Rpbm9fcG9y
:::X2RlZmVjdG8oKSwKICAgICd0ZW1hJzogJ0FsYW5zIFRvdWNoJywgICAjIHYyLjI3
:::OiBlbCB0ZW1hIGRlIGxhIGNhc2EgcG9yIGRlZmVjdG8KICAgICdmb3JtYXRvJzog
:::J0FBQycsCiAgICAnY2FsaWRhZCc6ICcxMjhrJywKICAgICdlbWJlYmVyJzogVHJ1
:::ZSwKICAgICdjb29raWVzJzogJycsICAgICMgdjIuOTogbmF2ZWdhZG9yIGN1eWFz
:::IGNvb2tpZXMgdXNhciBzaSBZb3VUdWJlIGJsb3F1ZWEKICAgICdidXNjYWRvcl9v
:::Y3VsdG8nOiBGYWxzZSwgICMgdjIuMjc6IGdydXBvIMKrQnVzY2FyIGNhbmNpb25l
:::c8K7IGNvbGFwc2Fkbwp9CgoKZGVmIGNhcmdhcl9hanVzdGVzKCk6CiAgICBhID0g
:::ZGljdChBSlVTVEVTX0RFRkVDVE8pCiAgICB0cnk6CiAgICAgICAgYS51cGRhdGUo
:::anNvbi5sb2FkcyhSVVRBX0FKVVNURVMucmVhZF90ZXh0KGVuY29kaW5nPSd1dGYt
:::OCcpKSkKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgYS5w
:::b3AoJ25hdmVnYWRvcicsIE5vbmUpICAjIHYyLjIgbyBhbnRlcmlvcjogbGEgc2Vj
:::Y2lvbiBkZSBjb29raWVzIHlhIG5vIGV4aXN0ZQogICAgIyBtaWdyYWNpb25lcyBk
:::ZWwgZGVzdGlubyBkZSBndWFyZGFkbzoKICAgICMgIMK3IHYyLjAvMi4xIHVzYWJh
:::IE11c2ljL1lURG93bmxvYWRlcgogICAgIyAgwrcgdjIuMiB1c2FiYSBsYSBjYXJw
:::ZXRhIGRlbCBwcm9ncmFtYSAoQXBwRGF0YVxSb2FtaW5nXE11c2lrQUxBTikKICAg
:::ICMgRGVzZGUgbGEgdjIuMyBlbCBkZXN0aW5vIHBvciBkZWZlY3RvIGVzIGxhIGNh
:::cnBldGEgTXVzaWNhIGRlbCB1c3VhcmlvLAogICAgIyBhc2kgcXVlIHNpIGVsIGFq
:::dXN0ZSBhcHVudGEgYSBjdWFscXVpZXJhIGRlIGxvcyBkb3MsIHNlIGFjdHVhbGl6
:::YS4KICAgIGRlc3Rpbm8gPSBzdHIoYS5nZXQoJ2Rlc3Rpbm8nKSBvciAnJykucmVw
:::bGFjZSgnXFwnLCAnLycpLnJzdHJpcCgnLycpLmxvd2VyKCkKICAgIGlmICd5dGRv
:::d25sb2FkZXInIGluIGRlc3Rpbm86CiAgICAgICAgYVsnZGVzdGlubyddID0gQUpV
:::U1RFU19ERUZFQ1RPWydkZXN0aW5vJ10KICAgIGVsc2U6CiAgICAgICAgdmllam8g
:::PSBfZGVzdGlub19hcHBkYXRhX3ZpZWpvKCkucmVwbGFjZSgnXFwnLCAnLycpLnJz
:::dHJpcCgnLycpLmxvd2VyKCkKICAgICAgICBpZiBkZXN0aW5vIGFuZCAoZGVzdGlu
:::byA9PSB2aWVqbwogICAgICAgICAgICAgICAgICAgICAgICBvciBkZXN0aW5vLnN0
:::YXJ0c3dpdGgodmllam8gKyAnLycpKToKICAgICAgICAgICAgYVsnZGVzdGlubydd
:::ID0gQUpVU1RFU19ERUZFQ1RPWydkZXN0aW5vJ10KICAgIHJldHVybiBhCgoKZGVm
:::IGd1YXJkYXJfYWp1c3RlcygpOgogICAgdHJ5OgogICAgICAgIFJVVEFfQUpVU1RF
:::Uy53cml0ZV90ZXh0KAogICAgICAgICAgICBqc29uLmR1bXBzKEFKVVNURVMsIGVu
:::c3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpLAogICAgICAgICAgICBlbmNvZGlu
:::Zz0ndXRmLTgnKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoK
:::QUpVU1RFUyA9IGNhcmdhcl9hanVzdGVzKCkKCiMgdjIuMjc6IGVsIHRlbWEgcG9y
:::IGRlZmVjdG8gcGFzYSBhIHNlciDCq0FsYW5zIFRvdWNowrsuIFNpIGVsIGFqdXN0
:::ZQojIGd1YXJkYWRvIHNpZ3VlIHNpZW5kbyBlbCBhbnRpZ3VvIGRlZmVjdG8gKE9z
:::Y3VybykgeSBlbCB1c3VhcmlvIGHDum4KIyBubyBoYSBlbGVnaWRvIHRlbWEgY29u
:::IGVzdGEgdmVyc2lvbiwgc2UgcGFzYSBVTkEgdW5pY2EgdmV6IGEgQWxhbnMKIyBU
:::b3VjaDsgbGEgbWFyY2EgdGVtYV9lbGVnaWRvX3YyNyBoYWNlIHF1ZSBkZXNwdWVz
:::IHNlIHJlc3BldGUgZWwKIyB0ZW1hIHF1ZSBlbCB1c3VhcmlvIGVsaWphIChPc2N1
:::cm8gaW5jbHVpZG8pLgppZiAoQUpVU1RFUy5nZXQoJ3RlbWEnKSA9PSAnT3NjdXJv
:::JwogICAgICAgIGFuZCBub3QgQUpVU1RFUy5nZXQoJ3RlbWFfZWxlZ2lkb192Mjcn
:::KSk6CiAgICBBSlVTVEVTWyd0ZW1hJ10gPSAnQWxhbnMgVG91Y2gnCiAgICBBSlVT
:::VEVTWyd0ZW1hX2VsZWdpZG9fdjI3J10gPSBUcnVlCiAgICBndWFyZGFyX2FqdXN0
:::ZXMoKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSBkZXNpbnN0YWxhY2nDs24gKHYyLjI1KQpkZWYgX2Rpcl9lc2NyaXRvcmlvX2xp
:::bnV4KCk6CiAgICAiIiJDYXJwZXRhIGRlbCBFc2NyaXRvcmlvIHJlYWwgZGVsIHVz
:::dWFyaW8gKHJlc3BldGEgWERHKS4iIiIKICAgIGlmIG9zLm5hbWUgIT0gJ250JzoK
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1bihbJ3hk
:::Zy11c2VyLWRpcicsICdERVNLVE9QJ10sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCwgdGV4dD1U
:::cnVlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdGltZW91dD01KQog
:::ICAgICAgICAgICBkID0gKHIuc3Rkb3V0IG9yICcnKS5zdHJpcCgpCiAgICAgICAg
:::ICAgIGlmIGQgYW5kIFBhdGgoZCkuaXNfZGlyKCk6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4gUGF0aChkKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgIHBhc3MKICAgIHJldHVybiBQYXRoLmhvbWUoKSAvICdEZXNrdG9wJwoKCmRl
:::ZiBfZGVzaW5zdGFsYXJfcHJvZ3JhbWEoKToKICAgICIiIkJvcnJhIFRPRE9TIGxv
:::cyBhcmNoaXZvcyBkZWwgUFJPR1JBTUEgKG51bmNhIGxhIG3DunNpY2EgZGVzY2Fy
:::Z2FkYSkuCiAgICBEZXZ1ZWx2ZSBsYSBsaXN0YSBkZSBjb3NhcyBxdWUgbm8gc2Ug
:::cHVkaWVyb24gYm9ycmFyIHlhIG1pc21vLgoKICAgIEVuIFdpbmRvd3MgZWwgcHl0
:::aG9uIGVuIGVqZWN1Y2nDs24gdml2ZSBERU5UUk8gZGUgbGEgY2FycGV0YSBkZSBk
:::YXRvcwogICAgKCVBUFBEQVRBJVxcTXVzaWtBTEFOXFxydW50aW1lKSwgYXPDrSBx
:::dWUgZXNhIGNhcnBldGEgbm8gc2UgcHVlZGUKICAgIGJvcnJhciBlbnRlcmEgbWll
:::bnRyYXMgbGEgYXBwIGNvcnJlOiBzZSBib3JyYSBsbyBxdWUgc2UgcHVlZGEgeSBl
:::bAogICAgcmVzdG8gbG8gZWxpbWluYSB1biBjbWQgYXBhcnRlIHkgb2N1bHRvIChf
:::bGltcGllemFfZGlmZXJpZGFfd2luZG93cykKICAgIGVuIGN1YW50byBsYSB2ZW50
:::YW5hIHNlIGNpZXJyYS4iIiIKICAgIGZhbGxvcyA9IFtdCgogICAgZGVmIF9mYWxs
:::YShwLCBlKToKICAgICAgICBmYWxsb3MuYXBwZW5kKGYne3B9ICh7dHlwZShlKS5f
:::X25hbWVfX30pJykKCiAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgYmFz
:::ZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykKICAgICAgICBhcHBkaXIgPSBQ
:::YXRoKGJhc2UpIC8gJ011c2lrQUxBTicgaWYgYmFzZSBlbHNlIEFQUF9ESVIKICAg
:::ICAgICBpbnN0YWxhZG9yID0gc3RyKEFKVVNURVMuZ2V0KCdpbnN0YWxhZG9yJykg
:::b3IgJycpLnN0cmlwKCkKICAgICAgICBpZiBpbnN0YWxhZG9yOgogICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICBQYXRoKGluc3RhbGFkb3IpLnVubGluaygp
:::CiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAg
:::ICAgIF9mYWxsYShpbnN0YWxhZG9yLCBlKQogICAgICAgIHRyeToKICAgICAgICAg
:::ICAgc2h1dGlsLnJtdHJlZShhcHBkaXIpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgZm9yIHAgaW4gc29ydGVkKGFwcGRpci5yZ2xvYignKicp
:::LCByZXZlcnNlPVRydWUpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgICAgIGlmIHAuaXNfZmlsZSgpIG9yIHAuaXNfc3ltbGluaygpOgogICAg
:::ICAgICAgICAgICAgICAgICAgICBwLnVubGluaygpCiAgICAgICAgICAgICAgICAg
:::ICAgZWxpZiBwLmlzX2RpcigpOgogICAgICAgICAgICAgICAgICAgICAgICBwLnJt
:::ZGlyKCkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgICAgICAgICAgcGFzcwogICAgICAgIHJldHVybiBmYWxsb3MKCiAgICAjIC0t
:::LS0gTGludXg6IGVsIGluc3RhbGFkb3IgY3JlYSB0b2RvIGNvbiBub21icmVzIGZp
:::am9zIC0tLS0KICAgIGhvbWUgPSBQYXRoLmhvbWUoKQogICAgY2ZnID0gUGF0aChv
:::cy5lbnZpcm9uLmdldCgnWERHX0NPTkZJR19IT01FJykgb3IgaG9tZSAvICcuY29u
:::ZmlnJykKICAgIGluc3QgPSBzdHIoQUpVU1RFUy5nZXQoJ2luc3RhbGFkb3InKSBv
:::ciAnJykuc3RyaXAoKQogICAgY2FuZGlkYXRvcyA9IFsKICAgICAgICBob21lIC8g
:::J011c2lrQUxBTi5zaCcsCiAgICAgICAgaG9tZSAvICcubG9jYWwnIC8gJ3NoYXJl
:::JyAvICdhcHBsaWNhdGlvbnMnIC8gJ011c2lrQUxBTi5kZXNrdG9wJywKICAgICAg
:::ICBjZmcgLyAnZmlzaCcgLyAnZnVuY3Rpb25zJyAvICdtdXNpa2FsYW4uZmlzaCcs
:::CiAgICAgICAgaG9tZSAvICcubG9jYWwnIC8gJ2JpbicgLyAnbXVzaWthbGFuJywK
:::ICAgIF0KICAgIGZvciBkIGluIHtzdHIoX2Rpcl9lc2NyaXRvcmlvX2xpbnV4KCkp
:::LCBzdHIoaG9tZSAvICdEZXNrdG9wJyksCiAgICAgICAgICAgICAgc3RyKGhvbWUg
:::LyAnRXNjcml0b3JpbycpfToKICAgICAgICBjYW5kaWRhdG9zLmFwcGVuZChQYXRo
:::KGQpIC8gJ011c2lrQUxBTi5kZXNrdG9wJykKICAgIGlmIGluc3Q6CiAgICAgICAg
:::Y2FuZGlkYXRvcy5hcHBlbmQoUGF0aChpbnN0KSkKICAgIHZpc3RvcyA9IHNldCgp
:::CiAgICBmb3IgcCBpbiBjYW5kaWRhdG9zOgogICAgICAgIHNwID0gc3RyKHApCiAg
:::ICAgICAgaWYgc3AgaW4gdmlzdG9zOgogICAgICAgICAgICBjb250aW51ZQogICAg
:::ICAgIHZpc3Rvcy5hZGQoc3ApCiAgICAgICAgdHJ5OgogICAgICAgICAgICBpZiBu
:::b3QgcC5leGlzdHMoKSBhbmQgbm90IHAuaXNfc3ltbGluaygpOgogICAgICAgICAg
:::ICAgICAgY29udGludWUKICAgICAgICAgICAgaWYgcC5zdWZmaXggPT0gJy5zaCcg
:::b3IgKGluc3QgYW5kIHNwID09IGluc3QpOgogICAgICAgICAgICAgICAgIyBQb3Ig
:::c2VndXJpZGFkOiBzb2xvIGJvcnJhciBzaSBlbCBhcmNoaXZvIGVzIHJlYWxtZW50
:::ZQogICAgICAgICAgICAgICAgIyBlbCBpbnN0YWxhZG9yIGRlIE11c2lrQUxBTiB5
:::IG5vIG90cmEgY29zYSBjb24gZXNlIG5vbWJyZS4KICAgICAgICAgICAgICAgIGNh
:::YiA9IHAucmVhZF90ZXh0KGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFj
:::ZScpWzo0MDBdCiAgICAgICAgICAgICAgICBpZiAnbXVzaWthbGFuJyBub3QgaW4g
:::Y2FiLmxvd2VyKCk6CiAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAg
:::ICAgICAgcC51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToK
:::ICAgICAgICAgICAgX2ZhbGxhKHAsIGUpCiAgICBzaHV0aWwucm10cmVlKEFQUF9E
:::SVIsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIGlmIEFQUF9ESVIuZXhpc3RzKCk6
:::CiAgICAgICAgZmFsbG9zLmFwcGVuZChzdHIoQVBQX0RJUikgKyAnIChubyBzZSBw
:::dWRvIGJvcnJhciBkZWwgdG9kbyknKQogICAgcmV0dXJuIGZhbGxvcwoKCmRlZiBf
:::bGltcGllemFfZGlmZXJpZGFfd2luZG93cygpOgogICAgIiIiQ29tYW5kbyBhcGFy
:::dGUgeSBPQ1VMVE8gcXVlIGJvcnJhIGxhIGNhcnBldGEgZGUgZGF0b3MgeSBlbCAu
:::YmF0CiAgICBjdWFuZG8gbGEgYXBwIHlhIHNlIGhhIGNlcnJhZG8gKHN1IHB5dGhv
:::bncgYmxvcXVlYSBsb3MgYXJjaGl2b3MKICAgIG1pZW50cmFzIGNvcnJlKS4gRXNw
:::ZXJhIDIgcywgYm9ycmEgeSByZWludGVudGEgdW5hIHZleiBtw6FzLiIiIgogICAg
:::YmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykKICAgIGFwcGRpciA9IFBh
:::dGgoYmFzZSkgLyAnTXVzaWtBTEFOJyBpZiBiYXNlIGVsc2UgQVBQX0RJUgogICAg
:::aW5zdGFsYWRvciA9IHN0cihBSlVTVEVTLmdldCgnaW5zdGFsYWRvcicpIG9yICcn
:::KS5zdHJpcCgpCiAgICBvcmRlbiA9ICgndGltZW91dCAvdCAyIC9ub2JyZWFrID5u
:::dWwgJiBybWRpciAvcyAvcSAiJwogICAgICAgICAgICAgKyBzdHIoYXBwZGlyKSAr
:::ICciJwogICAgICAgICAgICAgJyAmIHBpbmcgLW4gMiAxMjcuMC4wLjEgPm51bCcK
:::ICAgICAgICAgICAgICcgJiBybWRpciAvcyAvcSAiJyArIHN0cihhcHBkaXIpICsg
:::JyInKQogICAgaWYgaW5zdGFsYWRvcjoKICAgICAgICBvcmRlbiArPSAnICYgZGVs
:::IC9mIC9xICInICsgaW5zdGFsYWRvciArICciJwogICAgdHJ5OgogICAgICAgICMg
:::Q1JFQVRFX05PX1dJTkRPVyAoMHgwODAwMDAwMCk6IHNpbiBjb25zb2xhIHBhcnBh
:::ZGVhbnRlCiAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihvcmRlbiwgc2hlbGw9VHJ1
:::ZSwgY3JlYXRpb25mbGFncz0weDA4MDAwMDAwKQogICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICBwYXNzCgoKZGVmIF9ndWFyZGFyX2luc3RhbGFkb3JfZGVzZGVf
:::ZW50b3JubygpOgogICAgIiIiW3YyLjI1XSBFbCBpbnN0YWxhZG9yICguc2ggZGUg
:::TGludXggLyAuYmF0IGRlIFdpbmRvd3MpIGF2aXNhIGRlIHN1CiAgICBydXRhIGNv
:::biBsYSB2YXJpYWJsZSBkZSBlbnRvcm5vIE1VU0lLQUxBTl9JTlNUQUxBRE9SOiBz
:::ZSBndWFyZGEgZW4KICAgIGxvcyBhanVzdGVzIHBhcmEgcXVlIE9wY2lvbmVzIHB1
:::ZWRhIHJlaW5zdGFsYXIvcmVwYXJhciB5IHBhcmEgcXVlIGxhCiAgICBkZXNpbnN0
:::YWxhY2nDs24gc2VwYSBkw7NuZGUgZXN0w6EgZWwgaW5zdGFsYWRvci4iIiIKICAg
:::IGluc19lbnYgPSBvcy5lbnZpcm9uLmdldCgnTVVTSUtBTEFOX0lOU1RBTEFET1In
:::KSBvciAnJwogICAgaWYgaW5zX2VudiBhbmQgUGF0aChpbnNfZW52KS5pc19maWxl
:::KCk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBpbnNfcmVzID0gc3RyKFBhdGgo
:::aW5zX2VudikucmVzb2x2ZSgpKQogICAgICAgICAgICBpZiBBSlVTVEVTLmdldCgn
:::aW5zdGFsYWRvcicpICE9IGluc19yZXM6CiAgICAgICAgICAgICAgICBBSlVTVEVT
:::WydpbnN0YWxhZG9yJ10gPSBpbnNfcmVzCiAgICAgICAgICAgICAgICBndWFyZGFy
:::X2FqdXN0ZXMoKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAg
:::IHBhc3MKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdXRpbHMKZGVmIGZtdF90YW0obik6
:::CiAgICBpZiBub3QgbjoKICAgICAgICByZXR1cm4gJ+KAlCcKICAgIG4gPSBmbG9h
:::dChuKQogICAgZm9yIHUgaW4gKCdCJywgJ0tpQicsICdNaUInLCAnR2lCJyk6CiAg
:::ICAgICAgaWYgbiA8IDEwMjQgb3IgdSA9PSAnR2lCJzoKICAgICAgICAgICAgcmV0
:::dXJuIGYne2ludChuKX0ge3V9JyBpZiB1ID09ICdCJyBlbHNlIGYne246LjFmfSB7
:::dX0nCiAgICAgICAgbiAvPSAxMDI0CgoKZGVmIGZtdF90aWVtKHMpOgogICAgaWYg
:::cyBpcyBOb25lOgogICAgICAgIHJldHVybiAn4oCUJwogICAgcyA9IGludChzKQog
:::ICAgaCwgciA9IGRpdm1vZChzLCAzNjAwKQogICAgbSwgeCA9IGRpdm1vZChyLCA2
:::MCkKICAgIHJldHVybiBmJ3tofTp7bTowMmR9Ont4OjAyZH0nIGlmIGggZWxzZSBm
:::J3ttOjAyZH06e3g6MDJkfScKCgpkZWYgbGltcGlhcl9ub21icmUodCk6CiAgICB0
:::ID0gcmUuc3ViKHInWzw+OiIvXFx8PypceDAwLVx4MWZdJywgJ18nLCBzdHIodCkp
:::LnN0cmlwKCcgLicpCiAgICByZXR1cm4gdFs6MTUwXSBvciAnc2luX3RpdHVsbycK
:::CgpkZWYgc2luX3BsYXlsaXN0KHVybCk6CiAgICAiIiJRdWl0YSBlbCBwYXLDoW1l
:::dHJvIGxpc3Q9IGRlIGxhIFVSTCAobW9kbyBzb2xvIHZpZGVvKS4iIiIKICAgIHRy
:::eToKICAgICAgICBwID0gdXJscGFyc2UodXJsKQogICAgICAgIHEgPSBwYXJzZV9x
:::cyhwLnF1ZXJ5KQogICAgICAgIGlmICdsaXN0JyBpbiBxOgogICAgICAgICAgICBk
:::ZWwgcVsnbGlzdCddCiAgICAgICAgICAgIHJldHVybiB1cmx1bnBhcnNlKHAuX3Jl
:::cGxhY2UocXVlcnk9dXJsZW5jb2RlKHEsIGRvc2VxPVRydWUpKSksIFRydWUKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgcmV0dXJuIHVybCwg
:::RmFsc2UKCgojIHYyLjI3OiBwYXJhbWV0cm8gwqtzcMK7IGRlbCBmaWx0cm8gb2Zp
:::Y2lhbCBkZSBDQU5DSU9ORVMgZGUgbGEgYnVzcXVlZGEKIyBkZSBtdXNpYy55b3V0
:::dWJlLmNvbSAodmlhIFlvdXR1YmVNdXNpY1NlYXJjaFVSTElFIGRlIHl0LWRscCkK
:::U1BfQ0FOQ0lPTkVTX1lUTSA9ICdFZ1dLQVFJSUFXb0tFQW9RQXhBRUVBa1FCUSUz
:::RCUzRCcKCgpkZWYgX2NvbXBsZXRhcl9jYW5hbGVzKGl0ZW1zLCBoaWxvcz02KToK
:::ICAgICIiInYyLjI3OiBsYSBiw7pzcXVlZGEgcGxhbmEgZGUgWW91VHViZSBNdXNp
:::YyB0cmFlIHNvbG8gaWQgeSB0w610dWxvCiAgICAoc2luIGNhbmFsKS4gRXN0byBj
:::b21wbGV0YSBlbCBDQU5BTCBkZSBjYWRhIHJlc3VsdGFkbyBjb24gZWwKICAgIGVu
:::ZHBvaW50IHDDumJsaWNvIG9lbWJlZCBkZSBZb3VUdWJlOiB1bmEgcGV0aWNpw7Nu
:::IEhUVFAgbGlnZXJhIHF1ZQogICAgTk8gcGFzYSBwb3IgbGEgdmVyaWZpY2FjacOz
:::biBhbnRpLWJvdCBkZWwgcmVwcm9kdWN0b3IgKGEgZGlmZXJlbmNpYQogICAgZGUg
:::ZXh0cmFlciBjYWRhIHZpZGVvIGNvbiB5dC1kbHAsIHF1ZSBzw60gbGEgZGlzcGFy
:::YSkuIFZhIGVuCiAgICBwYXJhbGVsbyB5IGVzIGJlc3QtZWZmb3J0OiBsbyBxdWUg
:::bm8gc2UgY29tcGxldGUgc2UgbXVlc3RyYSBjb24KICAgIMKr4oCUwrsgeSBqYW3D
:::oXMgcm9tcGUgbGEgbGlzdGEgeWEgY29uc2VndWlkYS4iIiIKICAgIHRyeToKICAg
:::ICAgICBmcm9tIGNvbmN1cnJlbnQuZnV0dXJlcyBpbXBvcnQgVGhyZWFkUG9vbEV4
:::ZWN1dG9yCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybgoKICAg
:::IGRlZiB0cmFiYWpvKGl0KToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHUgPSAo
:::J2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL29lbWJlZD91cmw9JwogICAgICAgICAg
:::ICAgICAgICsgJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIGl0
:::WydpZCddCiAgICAgICAgICAgICAgICAgKyAnJmZvcm1hdD1qc29uJykKICAgICAg
:::ICAgICAgciA9IHVybG9wZW4oUmVxdWVzdCh1LCBoZWFkZXJzPXsnVXNlci1BZ2Vu
:::dCc6ICdNb3ppbGxhLzUuMCd9KSwKICAgICAgICAgICAgICAgICAgICAgICAgdGlt
:::ZW91dD0xMCkKICAgICAgICAgICAgZCA9IGpzb24ubG9hZHMoci5yZWFkKCkuZGVj
:::b2RlKCd1dGYtOCcpKQogICAgICAgICAgICBjYW5hbCA9IHN0cihkLmdldCgnYXV0
:::aG9yX25hbWUnKSBvciAnJykuc3RyaXAoKQogICAgICAgICAgICAjIGxvcyBjYW5h
:::bGVzIGRlIG3DunNpY2EgZGUgWW91VHViZSBsbGV2YW4gZWwgc3VmaWpvIMKrIC0g
:::VG9waWPCuwogICAgICAgICAgICBjYW5hbCA9IHJlLnN1YihyJ1xzKy1ccytUb3Bp
:::YyQnLCAnJywgY2FuYWwpLnN0cmlwKCkKICAgICAgICAgICAgaWYgY2FuYWw6CiAg
:::ICAgICAgICAgICAgICBpdFsnY2FuYWwnXSA9IGNhbmFsWzozOF0KICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCgogICAgdHJ5OgogICAg
:::ICAgIHdpdGggVGhyZWFkUG9vbEV4ZWN1dG9yKG1heF93b3JrZXJzPW1heCgxLCBo
:::aWxvcykpIGFzIHBvb2w6CiAgICAgICAgICAgIGxpc3QocG9vbC5tYXAodHJhYmFq
:::bywgaXRlbXMpKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoK
:::ZGVmIF9pdGVtc19kZV9idXNxdWVkYShpbmZvKToKICAgICIiIkNvbnZpZXJ0ZSBs
:::YXMgZW50cmFkYXMgcGxhbmFzIGRlIHVuYSBidXNxdWVkYSAoZGUgWW91VHViZSBN
:::dXNpYwogICAgbyBkZSBZb3VUdWJlKSBlbiBsYSBsaXN0YSBkZSBkaWN0cyBxdWUg
:::cGludGEgbGEgdGFibGEgZGVsIGJ1c2NhZG9yLgogICAgU2UgcXVlZGEgc29sbyBj
:::b24gVklERU9TIGluZGl2aWR1YWxlcyAoZGVzY2FydGEgYWxidW1lcywgbGlzdGFz
:::IHkKICAgIGFydGlzdGFzIHF1ZSBjdWVsYW4gZW4gbGEgYnVzcXVlZGEgZGUgTXVz
:::aWMpLCBxdWl0YSBkdXBsaWNhZG9zIHkKICAgIG5vcm1hbGl6YSBsYXMgVVJMcyBh
:::IHd3dy55b3V0dWJlLmNvbS93YXRjaD92PS4uLiIiIgogICAgaXRlbXMgPSBbXQog
:::ICAgdmlzdG9zID0gc2V0KCkKICAgIGZvciBlIGluIChpbmZvLmdldCgnZW50cmll
:::cycpIG9yIFtdKToKICAgICAgICB1ID0gc3RyKGUuZ2V0KCd1cmwnKSBvciBlLmdl
:::dCgnd2VicGFnZV91cmwnKSBvciAnJykKICAgICAgICBlaWQgPSBzdHIoZS5nZXQo
:::J2lkJykgb3IgJycpCiAgICAgICAgaWYgdSBhbmQgbm90IHUuc3RhcnRzd2l0aCgn
:::aHR0cCcpOgogICAgICAgICAgICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29t
:::L3dhdGNoP3Y9JyArIChlaWQgb3IgdSkKICAgICAgICBlbGlmIG5vdCB1IGFuZCBl
:::aWQ6CiAgICAgICAgICAgIHUgPSAnaHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0
:::Y2g/dj0nICsgZWlkCiAgICAgICAgaWYgbm90IHUuc3RhcnRzd2l0aCgnaHR0cCcp
:::OgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGlmICcvd2F0Y2gnIG5vdCBp
:::biB1IGFuZCAneW91dHUuYmUvJyBub3QgaW4gdToKICAgICAgICAgICAgY29udGlu
:::dWUgICMgYWxidW0sIGxpc3RhIGRlIHJlcHJvZHVjY2lvbiBvIGFydGlzdGEKICAg
:::ICAgICBtID0gKHJlLnNlYXJjaChyJ1s/Jl12PShbQS1aYS16MC05Xy1dezYsfSkn
:::LCB1KQogICAgICAgICAgICAgb3IgcmUuc2VhcmNoKHIneW91dHVcLmJlLyhbQS1a
:::YS16MC05Xy1dezYsfSknLCB1KSkKICAgICAgICB2aWQgPSBtLmdyb3VwKDEpIGlm
:::IG0gZWxzZSAoZWlkIG9yIE5vbmUpCiAgICAgICAgaWYgbm90IHZpZCBvciB2aWQg
:::aW4gdmlzdG9zOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHZpc3Rvcy5h
:::ZGQodmlkKQogICAgICAgIHUgPSByZS5zdWIocideaHR0cHM/Oi8vbXVzaWNcLnlv
:::dXR1YmVcLmNvbS8nLAogICAgICAgICAgICAgICAgICAgJ2h0dHBzOi8vd3d3Lnlv
:::dXR1YmUuY29tLycsIHUpCiAgICAgICAgZHVyID0gZS5nZXQoJ2R1cmF0aW9uJykK
:::ICAgICAgICBpdGVtcy5hcHBlbmQoZGljdCgKICAgICAgICAgICAgdXJsPXUsCiAg
:::ICAgICAgICAgIGlkPXZpZCwKICAgICAgICAgICAgdGl0dWxvPXN0cihlLmdldCgn
:::dGl0bGUnKSBvciAnPycpWzo5MF0sCiAgICAgICAgICAgIGNhbmFsPXN0cihlLmdl
:::dCgnY2hhbm5lbCcpIG9yIGUuZ2V0KCd1cGxvYWRlcicpIG9yICcnKVs6MzhdLAog
:::ICAgICAgICAgICBkdXI9KGludChkdXIpIGlmIGlzaW5zdGFuY2UoZHVyLCAoaW50
:::LCBmbG9hdCkpCiAgICAgICAgICAgICAgICAgYW5kIGR1ciBlbHNlIE5vbmUpKSkK
:::ICAgIHJldHVybiBpdGVtcwoKCmRlZiBlc191cmxfcGxheWxpc3QodXJsKToKICAg
:::ICIiIlRydWUgc2kgbGEgVVJMIHBlcnRlbmVjZSBhIHVuYSBsaXN0YSBkZSByZXBy
:::b2R1Y2Npw7NuIChsbGV2YSBsaXN0PSkuIiIiCiAgICB0cnk6CiAgICAgICAgcmV0
:::dXJuICdsaXN0JyBpbiBwYXJzZV9xcyh1cmxwYXJzZSh1cmwpLnF1ZXJ5KQogICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYgZXNf
:::c29sb19saXN0YSh1cmwpOgogICAgIiIiVHJ1ZSBzaSBsYSBVUkwgZXMgdW5hIHBs
:::YXlsaXN0IHB1cmEsIHNpbiB2aWRlbyBpbmRpdmlkdWFsIChzaW4gdj0pLiIiIgog
:::ICAgdHJ5OgogICAgICAgIHAgPSB1cmxwYXJzZSh1cmwpCiAgICAgICAgaWYgJ3Yn
:::IGluIHBhcnNlX3FzKHAucXVlcnkpIG9yICd5b3V0dS5iZScgaW4gKHAubmV0bG9j
:::IG9yICcnKToKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgcmV0dXJu
:::IChwLnBhdGggb3IgJycpLnJzdHJpcCgnLycpLmVuZHN3aXRoKCcvcGxheWxpc3Qn
:::KQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgpk
:::ZWYgYWJyaXJfY2FycGV0YShydXRhKToKICAgIHRyeToKICAgICAgICBpZiBvcy5u
:::YW1lID09ICdudCc6CiAgICAgICAgICAgIG9zLnN0YXJ0ZmlsZShzdHIocnV0YSkp
:::ICAjIG5vcWE6IHNvbG8gV2luZG93cwogICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::IHN1YnByb2Nlc3MuUG9wZW4oWyd4ZGctb3BlbicsIHN0cihydXRhKV0pCiAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKCgojIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0gZmZtcGVnCmRlZiBidXNjYXJfZmZtcGVnKCk6CiAgICBleGUgPSBzaHV0aWwu
:::d2hpY2goJ2ZmbXBlZycpCiAgICBpZiBleGU6CiAgICAgICAgcmV0dXJuIFBhdGgo
:::ZXhlKQogICAgY2FuZGlkYXRvcyA9IFsKICAgICAgICBBUFBfRElSIC8gJ2ZmbXBl
:::ZycgLyAnYmluJyAvICdmZm1wZWcuZXhlJywKICAgICAgICBBUFBfRElSIC8gJ2Zm
:::bXBlZycgLyAnYmluJyAvICdmZm1wZWcnLAogICAgICAgIEFQUF9ESVIgLyAncnVu
:::dGltZScgLyAnZmZtcGVnLmV4ZScsCiAgICBdCiAgICBmb3IgcCBpbiBjYW5kaWRh
:::dG9zOgogICAgICAgIGlmIHAuZXhpc3RzKCk6CiAgICAgICAgICAgIHJldHVybiBw
:::CiAgICByZXR1cm4gTm9uZQoKCmRlZiBidXNjYXJfZmZwcm9iZShmZm1wZWcpOgog
:::ICAgaWYgZmZtcGVnIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIHNodXRpbC53aGlj
:::aCgnZmZwcm9iZScpCiAgICBwID0gZmZtcGVnLndpdGhfbmFtZSgnZmZwcm9iZS5l
:::eGUnIGlmIG9zLm5hbWUgPT0gJ250JyBlbHNlICdmZnByb2JlJykKICAgIGlmIHAu
:::ZXhpc3RzKCk6CiAgICAgICAgcmV0dXJuIHAKICAgIHJldHVybiBzaHV0aWwud2hp
:::Y2goJ2ZmcHJvYmUnKQoKCllUX0RMUCA9IE5vbmUgICAjIG3Ds2R1bG8geXRfZGxw
:::OyBzZSByZWxsZW5hIGVuIGNvbXByb2Jhcl9lbnRvcm5vKCkKRkZNUEVHID0gTm9u
:::ZSAgICMgcnV0YSBkZSBmZm1wZWcKRkZQUk9CRSA9IE5vbmUgICMgcnV0YSBkZSBm
:::ZnByb2JlCgoKZGVmIGNvbXByb2Jhcl9lbnRvcm5vKCk6CiAgICBnbG9iYWwgWVRf
:::RExQLCBGRk1QRUcsIEZGUFJPQkUKICAgIHRyeToKICAgICAgICBpbXBvcnQgeXRf
:::ZGxwIGFzIG1vZAogICAgICAgIFlUX0RMUCA9IG1vZAogICAgZXhjZXB0IEV4Y2Vw
:::dGlvbjoKICAgICAgICBwYXNzCiAgICBGRk1QRUcgPSBidXNjYXJfZmZtcGVnKCkK
:::ICAgIEZGUFJPQkUgPSBidXNjYXJfZmZwcm9iZShGRk1QRUcpCgoKY2xhc3MgUmVn
:::aXN0cm86CiAgICAiIiJMb2dnZXIgcGFyYSB5dC1kbHA6IHJlZW52w61hIGF2aXNv
:::cy9lcnJvcmVzIGFsIHJlZ2lzdHJvIGRlIGxhIEdVSS4iIiIKCiAgICBkZWYgX19p
:::bml0X18oc2VsZik6CiAgICAgICAgc2VsZi5sb2cgPSBOb25lICAjIGxhIEdVSSBs
:::byBjb25lY3RhOiBsb2cobWVuc2FqZSwgZXRpcXVldGEpCgogICAgZGVmIGRlYnVn
:::KHNlbGYsIG0pOgogICAgICAgIHBhc3MKCiAgICAjIEF2aXNvcyBpbnRlcm5vcyBk
:::ZSB5dC1kbHAgcXVlIHNvbG8gbWV0ZW4gcnVpZG8gZW4gZWwgcmVnaXN0cm8uCiAg
:::ICAjIHYyLjEzOiBZb3VUdWJlIGVtaXRlIHRyZXMgYXZpc29zIElORk9STUFUSVZP
:::UyBlbiBjYXNpIHRvZGFzIGxhcwogICAgIyBkZXNjYXJnYXMgKGV4cGVyaW1lbnRv
:::cyBTQUJSIHkgZGVsIFBPIFRva2VuKS4gTm8gaW1waWRlbiBiYWphciBsYQogICAg
:::IyBjYW5jaW9uIC0tIGxvcyBmb3JtYXRvcyBkZSBhbmRyb2lkL2lvcyBzaWd1ZW4g
:::ZnVuY2lvbmFuZG8gLS0gcGVybwogICAgIyBlc2NyaXRvcyBlbiBhbWFyaWxsbyBh
:::c3VzdGFuOiBwYXJlY2UgcXVlIGFsZ28gc2FsaW8gbWFsIGN1YW5kbyBlbgogICAg
:::IyByZWFsaWRhZCB0b2RvIGZ1ZSBiaWVuLiBTZSBxdWVkYW4gZnVlcmEgZGVsIHJl
:::Z2lzdHJvOgogICAgQVZJU09TX1JVSURPU09TID0gKAogICAgICAgICdObyBzdXBw
:::b3J0ZWQgSmF2YVNjcmlwdCBydW50aW1lJywgJ0VKUycsCiAgICAgICAgIyAiLi4u
:::IFlvdVR1YmUgbWF5IGhhdmUgZW5hYmxlZCB0aGUgU0FCUi1vbmx5IHN0cmVhbWlu
:::ZyBleHBlcmltZW50Li4uIgogICAgICAgICdTQUJSJywKICAgICAgICAjICJTb21l
:::IGFuZHJvaWQvaW9zL3R2IGNsaWVudCBodHRwcyBmb3JtYXRzIGhhdmUgYmVlbiBz
:::a2lwcGVkLi4uIgogICAgICAgICdmb3JtYXRzIGhhdmUgYmVlbiBza2lwcGVkJywK
:::ICAgICAgICAjICJtd2ViIGNsaWVudCBodHRwcyBmb3JtYXRzIHJlcXVpcmUgYSBH
:::VlMgUE8gVG9rZW4uLi4iCiAgICAgICAgJ1BPIFRva2VuJywKICAgICkKCiAgICBk
:::ZWYgd2FybmluZyhzZWxmLCBtKToKICAgICAgICBtID0gc3RyKG0pLnN0cmlwKCkK
:::ICAgICAgICBpZiBub3QgbSBvciBhbnkoeCBpbiBtIGZvciB4IGluIHNlbGYuQVZJ
:::U09TX1JVSURPU09TKToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgaWYgc2Vs
:::Zi5sb2c6CiAgICAgICAgICAgIHNlbGYubG9nKG0sICdhdmlzbycpCgogICAgZGVm
:::IGVycm9yKHNlbGYsIG0pOgogICAgICAgIG0gPSBzdHIobSkuc3RyaXAoKQogICAg
:::ICAgIGlmIG0gYW5kIHNlbGYubG9nOgogICAgICAgICAgICBzZWxmLmxvZyhtLCAn
:::ZXJyb3InKQoKClJFR0lTVFJPID0gUmVnaXN0cm8oKQoKIyB2Mi4xMjogYml0cmF0
:::ZSAoa2JwcykgZGVsIGF1ZGlvIHF1ZSBZb3VUdWJlIGVudHJlZ28gZW4gbGEgdWx0
:::aW1hCiMgZGVzY2FyZ2EgKGxvIHJlbGxlbmEgZWwgaG9vayBkZSBwcm9ncmVzbyBh
:::bCB0ZXJtaW5hciBkZSBiYWphcikuIFNpcnZlCiMgcGFyYSBkZWNpciBlbiBlbCBt
:::ZW5zYWplIGZpbmFsIHNpIHNlIGNvbnNpZ3VpbyBsYSBjYWxpZGFkIHBlZGlkYSBv
:::IHNpCiMgWW91VHViZSBzb2xvIHRlbmlhIHVuYSBmdWVudGUgYWxnbyBtYXMgYmFq
:::YS4KX0ZVRU5URSA9IHsnYWJyJzogTm9uZX0KCk5PTUJSRVNfUFAgPSB7CiAgICAn
:::RkZtcGVnRXh0cmFjdEF1ZGlvJzogJ0NvbnZpcnRpZW5kbyBlbCBhdWRpbyBjb24g
:::RkZtcGVnJywKICAgICdFeHRyYWN0QXVkaW8nOiAnQ29udmlydGllbmRvIGVsIGF1
:::ZGlvJywKICAgICdGRm1wZWdUaHVtYm5haWxzQ29udmVydG9yJzogJ0NvbnZpcnRp
:::ZW5kbyBsYSBjYXLDoXR1bGEgYSBKUEcnLAogICAgJ1RodW1ibmFpbHNDb252ZXJ0
:::b3InOiAnQ29udmlydGllbmRvIGxhIGNhcsOhdHVsYScsCiAgICAnRkZtcGVnTWV0
:::YWRhdGEnOiAnRXNjcmliaWVuZG8gZXRpcXVldGFzICh0w610dWxvL2FydGlzdGEp
:::JywKICAgICdNZXRhZGF0YSc6ICdFc2NyaWJpZW5kbyBldGlxdWV0YXMnLAogICAg
:::J0VtYmVkVGh1bWJuYWlsJzogJ0luY3J1c3RhbmRvIGxhIGNhcsOhdHVsYScsCiAg
:::ICAnTW92ZUZpbGVzJzogJ09yZ2FuaXphbmRvIGFyY2hpdm9zJywKICAgICdGRm1w
:::ZWdNZXJnZXInOiAnVW5pZW5kbyBwaXN0YXMgZGUgdmlkZW8geSBhdWRpbycsCiAg
:::ICAnTWVyZ2VyJzogJ1VuaWVuZG8gcGlzdGFzJywKICAgICdGRm1wZWdWaWRlb0Nv
:::bnZlcnRvcic6ICdDb252aXJ0aWVuZG8gZWwgdmlkZW8nLAogICAgJ1ZpZGVvQ29u
:::dmVydG9yJzogJ0NvbnZpcnRpZW5kbyBlbCB2aWRlbycsCn0KCiMgLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLSBmb3JtYXRvcwpGT1JNQVRPUyA9IHsKICAgICdBQUMnOiBkaWN0KHRl
:::eHRvPSdBQUMgKC5tNGEpJywgZXh0PSdtNGEnLAogICAgICAgICAgICAgICAgY2Fs
:::aWRhZGVzPVsnOTZrJywgJzEyOGsnXSwgZGVmZWN0bz0nMTI4aycpLAogICAgJ01Q
:::Myc6IGRpY3QodGV4dG89J01QMyAoLm1wMyknLCBleHQ9J21wMycsCiAgICAgICAg
:::ICAgICAgICBjYWxpZGFkZXM9Wyc5NmsnLCAnMTI4aycsICcxOTJrJywgJzI1Nmsn
:::LCAnMzIwayddLAogICAgICAgICAgICAgICAgZGVmZWN0bz0nMzIwaycpLAogICAg
:::J0ZMQUMnOiBkaWN0KHRleHRvPSdGTEFDICguZmxhYyknLCBleHQ9J2ZsYWMnLAog
:::ICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1bJ3NpbiBwZXJkaWRhJ10sIGRlZmVj
:::dG89J3NpbiBwZXJkaWRhJyksCiAgICAnV0FWJzogZGljdCh0ZXh0bz0nV0FWICgu
:::d2F2KScsIGV4dD0nd2F2JywKICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1bJ3Np
:::biBwZXJkaWRhJ10sIGRlZmVjdG89J3NpbiBwZXJkaWRhJyksCiAgICAnV01BJzog
:::ZGljdCh0ZXh0bz0nV01BICgud21hKScsIGV4dD0nd21hJywKICAgICAgICAgICAg
:::ICAgIGNhbGlkYWRlcz1bJzk2aycsICcxMjhrJ10sIGRlZmVjdG89JzEyOGsnKSwK
:::ICAgICdBVkknOiBkaWN0KHRleHRvPSdBVkkgLSBzaGVpanUgMS44IiAoMTI4eDE2
:::MCknLCBleHQ9J2F2aScsCiAgICAgICAgICAgICAgICBjYWxpZGFkZXM9WycxMjh4
:::MTYwIMK3IDE2IGZwcyddLCBkZWZlY3RvPScxMjh4MTYwIMK3IDE2IGZwcycpLAp9
:::CgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIHByb2dyZXNvCmRlZiBob29rc19ndWkoY29s
:::YSk6CiAgICAiIiJDcmVhIGxvcyBob29rcyBkZSB5dC1kbHAgcXVlIHB1YmxpY2Fu
:::IGV2ZW50b3MgZW4gbGEgY29sYSBkZSBsYSBHVUkuIiIiCiAgICBlc3RhZG8gPSB7
:::J3RpdHVsbyc6IEZhbHNlLCAncHBfdWx0JzogTm9uZX0KCiAgICBkZWYgbG9nKG0s
:::IHQ9J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAg
:::IGRlZiBwcm9ncmVzbyhkKToKICAgICAgICBpZiBkWydzdGF0dXMnXSA9PSAnZG93
:::bmxvYWRpbmcnOgogICAgICAgICAgICBpZiBub3QgZXN0YWRvWyd0aXR1bG8nXToK
:::ICAgICAgICAgICAgICAgIGluZm8gPSBkLmdldCgnaW5mb19kaWN0Jykgb3Ige30K
:::ICAgICAgICAgICAgICAgIHQgPSBpbmZvLmdldCgndGl0bGUnKSBvciBQYXRoKGQu
:::Z2V0KCdmaWxlbmFtZScpIG9yICcnKS5zdGVtCiAgICAgICAgICAgICAgICBpZiB0
:::OgogICAgICAgICAgICAgICAgICAgIGxvZygn4pmqICcgKyBzdHIodClbOjkwXSwg
:::J3RpdHVsbycpCiAgICAgICAgICAgICAgICAgICAgZXN0YWRvWyd0aXR1bG8nXSA9
:::IFRydWUKICAgICAgICAgICAgdG90YWwgPSBkLmdldCgndG90YWxfYnl0ZXMnKSBv
:::ciBkLmdldCgndG90YWxfYnl0ZXNfZXN0aW1hdGUnKSBvciAwCiAgICAgICAgICAg
:::IGRvbmUgPSBkLmdldCgnZG93bmxvYWRlZF9ieXRlcycsIDApCiAgICAgICAgICAg
:::IHZlbCA9IGQuZ2V0KCdzcGVlZCcpCiAgICAgICAgICAgIGV0YSA9IGQuZ2V0KCdl
:::dGEnKQogICAgICAgICAgICBpZiB0b3RhbDoKICAgICAgICAgICAgICAgIHBjdCA9
:::IGRvbmUgLyB0b3RhbCAqIDEwMAogICAgICAgICAgICAgICAgdGV4dG8gPSBmJ3tw
:::Y3Q6NS4xZn0lIMK3IHtmbXRfdGFtKGRvbmUpfSAvIHtmbXRfdGFtKHRvdGFsKX0n
:::CiAgICAgICAgICAgICAgICBpZiB2ZWw6CiAgICAgICAgICAgICAgICAgICAgdGV4
:::dG8gKz0gZicgwrcge2ZtdF90YW0odmVsKX0vcycKICAgICAgICAgICAgICAgIGlm
:::IGV0YSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICB0ZXh0byArPSBm
:::JyDCtyBxdWVkYW4ge2ZtdF90aWVtKGV0YSl9JwogICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdwcm9nJywgcGN0LCB0ZXh0bykpCiAgICAgICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgICAgICB2ID0gZid7Zm10X3RhbSh2ZWwpfS9zJyBpZiB2ZWwgZWxz
:::ZSAnJwogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdwcm9nJywgTm9uZSwgZid7
:::Zm10X3RhbShkb25lKX0gwrcge3Z9JykpCiAgICAgICAgZWxpZiBkWydzdGF0dXMn
:::XSA9PSAnZmluaXNoZWQnOgogICAgICAgICAgICBlc3RhZG9bJ3BwX3VsdCddID0g
:::Tm9uZQogICAgICAgICAgICAjIHYyLjEyOiByZWNvcmRhciBsYSBjYWxpZGFkIFJF
:::QUwgcXVlIFlvdVR1YmUgZW50cmVnbyAoZWwKICAgICAgICAgICAgIyBmb3JtYXRv
:::IGVsZWdpZG8gcHVlZGUgc2VyIG1hcyBiYWpvIHF1ZSBlbCBwZWRpZG8pLiBTb2xv
:::IHNlCiAgICAgICAgICAgICMgYWNlcHRhIHNpIHRyYWUgYml0cmF0ZTogbGEgbWlu
:::aWF0dXJhIG5vIGxvIHRyYWUgeSBubyBkZWJlCiAgICAgICAgICAgICMgbWFjaGFj
:::YXIgZWwgdmFsb3IuCiAgICAgICAgICAgIGluZiA9IGQuZ2V0KCdpbmZvX2RpY3Qn
:::KSBvciB7fQogICAgICAgICAgICBhYnIgPSBpbmYuZ2V0KCdhYnInKSBvciBpbmYu
:::Z2V0KCd0YnInKQogICAgICAgICAgICBpZiBpc2luc3RhbmNlKGFiciwgKGludCwg
:::ZmxvYXQpKSBhbmQgYWJyID4gMDoKICAgICAgICAgICAgICAgIF9GVUVOVEVbJ2Fi
:::ciddID0gZmxvYXQoYWJyKQogICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsICdE
:::ZXNjYXJnYSByZWNpYmlkYS4gUHJvY2VzYW5kby4uLicsICdncmlzJykpCiAgICAg
:::ICAgICAgIGNvbGEucHV0KCgncHJvZycsIDAsICdQcm9jZXNhbmRvLi4uJykpCgog
:::ICAgZGVmIHBvc3Rwcm9jZXNvKGQpOgogICAgICAgIGlmIGRbJ3N0YXR1cyddID09
:::ICdzdGFydGVkJzoKICAgICAgICAgICAgbm9tID0gKGQuZ2V0KCdwb3N0cHJvY2Vz
:::c29yX25hbWUnKQogICAgICAgICAgICAgICAgICAgb3IgZC5nZXQoJ3Bvc3Rwcm9j
:::ZXNzb3InKSBvciAnUG9zdHByb2Nlc28nKQogICAgICAgICAgICBpZiBub20gPT0g
:::ZXN0YWRvWydwcF91bHQnXToKICAgICAgICAgICAgICAgIHJldHVybiAgIyB5dC1k
:::bHAgYSB2ZWNlcyBhbnVuY2lhIGVsIG1pc21vIHBhc28gZG9zIHZlY2VzCiAgICAg
:::ICAgICAgIGVzdGFkb1sncHBfdWx0J10gPSBub20KICAgICAgICAgICAgdGV4dG8g
:::PSBOT01CUkVTX1BQLmdldChub20sIG5vbSkgKyAnLi4uJwogICAgICAgICAgICAj
:::IHYyLjEyOiBsb3MgcGFzb3MgaW50ZXJub3Mgc29sbyBzZSB2ZW4gZW4gbGEgYmFy
:::cmEgZGUKICAgICAgICAgICAgIyBwcm9ncmVzbzsgZWwgcmVnaXN0cm8gc2UgcXVl
:::ZGEgY29uIGxvIGltcG9ydGFudGUKICAgICAgICAgICAgY29sYS5wdXQoKCdwcm9n
:::JywgTm9uZSwgdGV4dG8pKQoKICAgIHJldHVybiBwcm9ncmVzbywgcG9zdHByb2Nl
:::c28KCgpkZWYgdGV4dG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpOgogICAg
:::IiIiU3VmaWpvIGRlbCBtZW5zYWplIGZpbmFsOiDCv3NlIGNvbnNpZ3VpbyBsYSBj
:::YWxpZGFkIHBlZGlkYT8KICAgIENvbXBhcmEgZWwgYml0cmF0ZSBkZWwgZm9ybWF0
:::byBxdWUgWW91VHViZSBlbnRyZWdvIChfRlVFTlRFLCBxdWUKICAgIHJlbGxlbmEg
:::ZWwgaG9vayBkZSBwcm9ncmVzbykgY29uIGxhIGNhbGlkYWQgc2VsZWNjaW9uYWRh
:::LiBTb2xvCiAgICBhcGxpY2EgYSBsb3MgZm9ybWF0b3MgY29uIGJpdHJhdGU6IEZM
:::QUMvV0FWIG5vIHRpZW5lbiAnY2FsaWRhZCcKICAgIHF1ZSBjb21wYXJhciB5IGVs
:::IEFWSSBlcyB2aWRlby4gU2kgbm8gc2UgcHVkbyBzYWJlciBsYSBmdWVudGUsCiAg
:::ICBubyBzZSBhbmFkZSBuYWRhIChtZWpvciBjYWxsYXIgcXVlIGludmVudGFyKS4i
:::IiIKICAgIGVzdGFkbywgZnVlbnRlLCBwZWRpZGEgPSBfdmVyZWRpY3RvX2NhbGlk
:::YWQoY2xhdmUsIGNhbGlkYWRfYXJnKQogICAgaWYgZXN0YWRvID09ICdiYWphJzoK
:::ICAgICAgICByZXR1cm4gKCcgIMK3ICBjYWxpZGFkIGFsZ28gbcOhcyBiYWphOiBZ
:::b3VUdWJlIHNvbG8gb2ZyZWPDrWEgficKICAgICAgICAgICAgICAgIGYne2ludChy
:::b3VuZChmdWVudGUpKX1rIGRlIHtwZWRpZGF9aycpCiAgICBpZiBlc3RhZG8gPT0g
:::J29rJzoKICAgICAgICByZXR1cm4gZicgIMK3ICB7Y2xhdmV9IHtwZWRpZGF9ayAo
:::Y2FsaWRhZCBzZWxlY2Npb25hZGEpJwogICAgcmV0dXJuICcnCgoKZGVmIF92ZXJl
:::ZGljdG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpOgogICAgIiIidjIuMTQ6
:::IHNlcGFyYSBlbCBqdWljaW8gZGVsIHRleHRvLiBEZXZ1ZWx2ZSAoZXN0YWRvLCBm
:::dWVudGUsCiAgICBwZWRpZGEpIGNvbiBlc3RhZG8gZW46CiAgICAgICdvaycgICAt
:::PiBsYSBmdWVudGUgZW50cmVnYWRhIGFsY2FuemEgKG8gY2FzaSkgbGEgY2FsaWRh
:::ZCBwZWRpZGEKICAgICAgJ2JhamEnIC0+IFlvdVR1YmUgc29sbyBvZnJlY2lvIHVu
:::YSBmdWVudGUgY2xhcmFtZW50ZSBtYXMgYmFqYQogICAgICAnJyAgICAgLT4gbm8g
:::c2UgcHVlZGUganV6Z2FyIChmb3JtYXRvIHNpbiBiaXRyYXRlIG8gZmFsdGEgZWwg
:::ZGF0bykiIiIKICAgIGlmIGNsYXZlIG5vdCBpbiAoJ0FBQycsICdNUDMnLCAnV01B
:::Jyk6CiAgICAgICAgcmV0dXJuICcnLCBOb25lLCAwCiAgICB0cnk6CiAgICAgICAg
:::cGVkaWRhID0gaW50KHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIoY2FsaWRhZF9h
:::cmcpKSkKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIHJldHVybiAnJywg
:::Tm9uZSwgMAogICAgaWYgcGVkaWRhIDw9IDA6CiAgICAgICAgcmV0dXJuICcnLCBO
:::b25lLCAwCiAgICBmdWVudGUgPSBfRlVFTlRFLmdldCgnYWJyJykKICAgIGlmIG5v
:::dCBmdWVudGU6CiAgICAgICAgcmV0dXJuICcnLCBOb25lLCBwZWRpZGEKICAgIGlm
:::IGZ1ZW50ZSA8IHBlZGlkYSAqIDAuOToKICAgICAgICByZXR1cm4gJ2JhamEnLCBm
:::bG9hdChmdWVudGUpLCBwZWRpZGEKICAgIHJldHVybiAnb2snLCBmbG9hdChmdWVu
:::dGUpLCBwZWRpZGEKCgpkZWYgX3JlZW1wbGF6YXJfYXJjaGl2byh2aWVqbywgbnVl
:::dm8sIGZpbmFsKToKICAgICIiInYyLjE0OiBzdXN0aXR1eWUgbGEgZGVzY2FyZ2Eg
:::dmllamEgcG9yIGxhIGRlbCByZWludGVudG8uIE51bmNhCiAgICBsZXZhbnRhOiBz
:::aSBhbGdvIGZhbGxhIHNlIGNvbnNlcnZhIGxhIHZpZWphIChubyBzZSBwaWVyZGUg
:::bmFkYSkuCiAgICBEZXZ1ZWx2ZSBUcnVlIHNpIGVsIHJlZW1wbGF6byBzYWxpbyAo
:::dXNhciAnZmluYWwnKS4iIiIKICAgIHRyeToKICAgICAgICBpZiB2aWVqby5leGlz
:::dHMoKToKICAgICAgICAgICAgdmllam8udW5saW5rKCkKICAgICAgICBzaHV0aWwu
:::bW92ZShzdHIobnVldm8pLCBzdHIoZmluYWwpKQogICAgICAgIHJldHVybiBUcnVl
:::CiAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICB0cnk6CiAgICAgICAgICAgIGlm
:::IG51ZXZvLmV4aXN0cygpOgogICAgICAgICAgICAgICAgbnVldm8udW5saW5rKCkK
:::ICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgICAg
:::IHJldHVybiBGYWxzZQoKCmRlZiByZWludGVudG9fY2FsaWRhZChzZWxmLCB1cmws
:::IGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywKICAgICAgICAg
:::ICAgICAgICAgICAgIGFyY2hpdm8sIGNvbGEpOgogICAgIiIidjIuMTQ6IHNpIGxh
:::IGNhbmNpb24gcXVlZG8gY29uIHVuYSBjYWxpZGFkIG1hcyBiYWphIHF1ZSBsYQog
:::ICAgc2VsZWNjaW9uYWRhLCBwcmVndW50YSBhbCB1c3VhcmlvIHF1ZSBoYWNlcjoK
:::ICAgICAgLSBSZWludGVudGFyOiBiYWphIG90cmEgdmV6IHBvciBvdHJhcyB2aWFz
:::IChjb21ibyBhbmRyb2lkX3ZyLwogICAgICAgIGFuZHJvaWQvaW9zLCBxdWUgYSB2
:::ZWNlcyB0aWVuZSBtZWpvcmVzIGZ1ZW50ZXMpIGEgdW5hIGNhcnBldGEKICAgICAg
:::ICB0ZW1wb3JhbCB5IHNlIHF1ZWRhIGNvbiBsYSBNRUpPUiBkZSBsYXMgZG9zIGRl
:::c2Nhcmdhcy4gU2kgZWwKICAgICAgICByZWludGVudG8gZmFsbGEsIGxhIHByaW1l
:::cmEgbm8gc2UgdG9jYS4KICAgICAgLSBDb25zZXJ2YXI6IGRlamEgbGEgZGVzY2Fy
:::Z2EgdGFsIGN1YWwuCiAgICBEZXZ1ZWx2ZSBsYSBydXRhIGZpbmFsIChsYSBtaXNt
:::YSBvIGxhIG1lam9yYWRhKS4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgog
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgZXN0YWRvLCBmdWVu
:::dGUxLCBwZWRpZGEgPSBfdmVyZWRpY3RvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRf
:::YXJnKQogICAgaWYgZXN0YWRvICE9ICdiYWphJyBvciBub3QgYXJjaGl2bzoKICAg
:::ICAgICByZXR1cm4gYXJjaGl2bwogICAgcmVzcCA9IHF1ZXVlLlF1ZXVlKCkKICAg
:::IGNvbGEucHV0KCgncHJlZ3VudGFyJywgJ011c2lrQUxBTiDigJQgY2FsaWRhZCBt
:::w6FzIGJhamEnLAogICAgICAgICAgICAgIGYnwqt7YXJjaGl2by5zdGVtWzo2MF19
:::wrsgc2UgZGVzY2FyZ8OzIGNvbiB1bmEgZnVlbnRlIGRlICcKICAgICAgICAgICAg
:::ICBmJ357aW50KHJvdW5kKGZ1ZW50ZTEpKX1rIGVuIHZleiBkZSBsb3Mge3BlZGlk
:::YX1rICcKICAgICAgICAgICAgICAnc2VsZWNjaW9uYWRvcy5cblxuJwogICAgICAg
:::ICAgICAgICfCv0xvIGludGVudG8gZGUgbnVldm8gcG9yIHNpIGFob3JhIFlvdVR1
:::YmUgb2ZyZWNlIGxhICcKICAgICAgICAgICAgICAnY2FsaWRhZCBzZWxlY2Npb25h
:::ZGE/XG5cbicKICAgICAgICAgICAgICAnICBTw40gIOKGkiAgcmVpbnRlbnRhciB5
:::IHF1ZWRhcnNlIGNvbiBsYSBtZWpvclxuJwogICAgICAgICAgICAgICcgIE5PICDi
:::hpIgIGNvbnNlcnZhciBlc3RhIGRlc2NhcmdhJywgcmVzcCkpCiAgICB0cnk6CiAg
:::ICAgICAgcXVpZXJlID0gYm9vbChyZXNwLmdldCh0aW1lb3V0PTYwMCkpCiAgICBl
:::eGNlcHQgcXVldWUuRW1wdHk6CiAgICAgICAgcXVpZXJlID0gRmFsc2UKICAgIGlm
:::IG5vdCBxdWllcmU6CiAgICAgICAgbG9nKCdTZSBjb25zZXJ2YSBsYSBkZXNjYXJn
:::YSBjb24gbGEgY2FsaWRhZCBjb25zZWd1aWRhLicsICdncmlzJykKICAgICAgICBy
:::ZXR1cm4gYXJjaGl2bwogICAgbG9nKCfihrsgUmVpbnRlbnRhbmRvIHBvciBvdHJh
:::cyB2w61hcyBwYXJhIGJ1c2NhciBsYSBjYWxpZGFkICcKICAgICAgICBmJ3NlbGVj
:::Y2lvbmFkYSAoe3BlZGlkYX1rKS4uLicsICdpbmZvJykKICAgIHRtcCA9IGRlc3Rp
:::bm8gLyAnLm11c2lrYWxhbl9yZWludGVudG8nCiAgICB0cnk6CiAgICAgICAgdG1w
:::Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIGV4Y2VwdCBP
:::U0Vycm9yIGFzIGU6CiAgICAgICAgbG9nKCdObyBzZSBwdWRvIGNyZWFyIGxhIGNh
:::cnBldGEgdGVtcG9yYWwgZGVsIHJlaW50ZW50bzogJwogICAgICAgICAgICArIHN0
:::cihlKSwgJ2F2aXNvJykKICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgX0FOVElf
:::Qk9UWydjb21ibyddID0gMSAgICAjIGFuZHJvaWRfdnIvYW5kcm9pZC9pb3M6IGlu
:::dmVudGFyaW8gZGlzdGludG8KICAgIHRyeToKICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgIGFyY2hpdm8yID0gc2VsZi5fZGVzY2FyZ2FyX3VuYSh1cmwsIGNsYXZlLCBj
:::YWxpZGFkX2FyZywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGVtYmViZXIsIHRtcCwgY29sYSkKICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uIGFzIGU6CiAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZSkp
:::OgogICAgICAgICAgICAgICAgbG9nKCdFbCByZWludGVudG8gY2hvY8OzIGNvbiBs
:::YSB2ZXJpZmljYWNpw7NuIGFudGktYm90IGRlICcKICAgICAgICAgICAgICAgICAg
:::ICAnWW91VHViZS4gU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgYW50ZXJpb3IuJywg
:::J2F2aXNvJykKICAgICAgICAgICAgICAgIGxvZygnQ29uc2VqbzogZW4gwqtTaSBZ
:::b3VUdWJlIGJsb3F1ZWE6wrsgZWxpZ2UgVXNhciAnCiAgICAgICAgICAgICAgICAg
:::ICAgJ2Nvb2tpZXMgZGUgdHUgbmF2ZWdhZG9yIHkgdnVlbHZlIGEgZGVzY2FyZ2Fy
:::OiBjb24gJwogICAgICAgICAgICAgICAgICAgICd0dSBzZXNpw7NuIGFiaWVydGEg
:::c3VlbGUgZGFyIGxhIGNhbGlkYWQgYnVlbmEuJywKICAgICAgICAgICAgICAgICAg
:::ICAnZ3JpcycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBsb2co
:::J0VsIHJlaW50ZW50byBmYWxsw7M6ICcKICAgICAgICAgICAgICAgICAgICArIHN0
:::cihzZWxmLl9tc2dfZXJyb3IoZSkpWzoxMjBdLCAnYXZpc28nKQogICAgICAgICAg
:::ICAgICAgbG9nKCdTZSBjb25zZXJ2YSBsYSBkZXNjYXJnYSBhbnRlcmlvci4nLCAn
:::Z3JpcycpCiAgICAgICAgICAgIHJldHVybiBhcmNoaXZvCiAgICAgICAgaWYgbm90
:::IChhcmNoaXZvMiBhbmQgUGF0aChhcmNoaXZvMikuZXhpc3RzKCkpOgogICAgICAg
:::ICAgICBsb2coJ0VsIHJlaW50ZW50byBubyBwcm9kdWpvIGFyY2hpdm87IHNlIGNv
:::bnNlcnZhIGxhICcKICAgICAgICAgICAgICAgICdkZXNjYXJnYSBhbnRlcmlvci4n
:::LCAnYXZpc28nKQogICAgICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgICAgIGFy
:::Y2hpdm8yID0gUGF0aChhcmNoaXZvMikKICAgICAgICBmdWVudGUyID0gX0ZVRU5U
:::RS5nZXQoJ2FicicpIG9yIDAuMAogICAgICAgIGZpbmFsID0gZGVzdGlubyAvIGFy
:::Y2hpdm8yLm5hbWUKICAgICAgICBpZiBmdWVudGUyID49IHBlZGlkYSAqIDAuOToK
:::ICAgICAgICAgICAgaWYgX3JlZW1wbGF6YXJfYXJjaGl2byhhcmNoaXZvLCBhcmNo
:::aXZvMiwgZmluYWwpOgogICAgICAgICAgICAgICAgbG9nKGYn4pyUIMKhQWhvcmEg
:::c8OtISAge2ZpbmFsLm5hbWV9JwogICAgICAgICAgICAgICAgICAgIGYne3RleHRv
:::X2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKX0nLCAnb2snKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRvIHJlZW1wbGF6
:::YXIgZWwgYXJjaGl2bzsgc2UgY29uc2VydmEgbGEgJwogICAgICAgICAgICAgICAg
:::ICAgICdkZXNjYXJnYSBhbnRlcmlvci4nLCAnYXZpc28nKQogICAgICAgICAgICBy
:::ZXR1cm4gZmluYWwgaWYgZmluYWwuZXhpc3RzKCkgZWxzZSBhcmNoaXZvCiAgICAg
:::ICAgaWYgZnVlbnRlMiA+IGZ1ZW50ZTEgKiAxLjA1OgogICAgICAgICAgICBpZiBf
:::cmVlbXBsYXphcl9hcmNoaXZvKGFyY2hpdm8sIGFyY2hpdm8yLCBmaW5hbCk6CiAg
:::ICAgICAgICAgICAgICBsb2coZifinJQgTWVqb3LDsyBhIH57aW50KHJvdW5kKGZ1
:::ZW50ZTIpKX1rLCBwZXJvIFlvdVR1YmUgJwogICAgICAgICAgICAgICAgICAgIGYn
:::bm8gdGllbmUge3BlZGlkYX1rIGFob3JhOyBzZSBxdWVkw7MgY29uIGxhIG1lam9y
:::LicsCiAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkbyByZWVtcGxhemFyIGVs
:::IGFyY2hpdm87IHNlIGNvbnNlcnZhIGxhICcKICAgICAgICAgICAgICAgICAgICAn
:::ZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2F2aXNvJykKICAgICAgICAgICAgcmV0dXJu
:::IGZpbmFsIGlmIGZpbmFsLmV4aXN0cygpIGVsc2UgYXJjaGl2bwogICAgICAgIHRy
:::eToKICAgICAgICAgICAgYXJjaGl2bzIudW5saW5rKCkKICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgICAgIGxvZyhmJ1lvdVR1YmUg
:::c2lndWUgc2luIG9mcmVjZXIge3BlZGlkYX1rOyBzZSBjb25zZXJ2YSBsYSAnCiAg
:::ICAgICAgICAgIGYnZGVzY2FyZ2EgKH57aW50KHJvdW5kKGZ1ZW50ZTEpKX1rKS4n
:::LCAnZ3JpcycpCiAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgIGZpbmFsbHk6CiAg
:::ICAgICAgX0FOVElfQk9UWydjb21ibyddID0gMAogICAgICAgIHNodXRpbC5ybXRy
:::ZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCgoKIyAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGFudGktYmxvcXVlbyBkZSBZb3VU
:::dWJlICh2Mi45KQojIEN1YW5kbyBZb3VUdWJlIGRlc2NvbmbDrWEgZGUgdW5hIHJl
:::ZCAod2lmaSBjb21wYXJ0aWRvLCBkYXRvcyBtw7N2aWxlcywgVlBOCiMgbyBtdWNo
:::YXMgZGVzY2FyZ2FzIHNlZ3VpZGFzKSByZXNwb25kZSBhIGxvcyBjbGllbnRlcyB3
:::ZWIgY29uICJTaWduIGluIHRvCiMgY29uZmlybSB5b3UncmUgbm90IGEgYm90IiBv
:::IEhUVFAgNDI5LiBEZWZlbnNhIGVuIGNhcGFzOgojICAgMSkgUG9yIGRlZmVjdG8g
:::bG9zIGZvcm1hdG9zIHNlIHBpZGVuIGNvbiBsb3MgY2xpZW50ZXMgZGUgbGFzIEFQ
:::UFMKIyAgICAgIG3Ds3ZpbGVzIChhbmRyb2lkL2lvcy9td2ViKSwgcXVlIGVuIGxh
:::IG1heW9yw61hIGRlIGxhcyByZWRlcyBubyBwYXNhbgojICAgICAgcG9yIGVzZSBj
:::aGVxdWVvLgojICAgMikgU2kgYXVuIGFzw60gWW91VHViZSBpbnNpc3RlLCBsYSBk
:::ZXNjYXJnYSBzZSByZWludGVudGEgVU5BIHZleiBzb2xhCiMgICAgICBjb24gZWwg
:::Y29tYm8gMiAoYW5kcm9pZF92ci9hbmRyb2lkL2lvcywgc2luIGNsaWVudGVzIHdl
:::YikgdHJhcyB1bmEKIyAgICAgIHBlcXVlw7FhIHBhdXNhIHBhcmEgZGVqYXIgZW5m
:::cmlhciBlbCA0MjkuCiMgICAzKSDDmmx0aW1hIGzDrW5lYTogZWwgZGVzcGxlZ2Fi
:::bGUgIlNpIFlvdVR1YmUgYmxvcXVlYToiIHBlcm1pdGUgdXNhciBsYXMKIyAgICAg
:::IENPT0tJRVMgZGVsIG5hdmVnYWRvciBkZWwgdXN1YXJpbyAoY29uIHNlc2nDs24g
:::YWJpZXJ0YSBZb3VUdWJlIG5vCiMgICAgICBwaWRlIHZlcmlmaWNhY2nDs24pLiBF
:::cyBsYSB2w61hIG9maWNpYWwgcmVjb21lbmRhZGEgcG9yIHl0LWRscC4KQ09NQk9T
:::X0FOVElfQk9UID0gKAogICAgKCdhbmRyb2lkJywgJ2lvcycsICdtd2ViJyksCiAg
:::ICAoJ2FuZHJvaWRfdnInLCAnYW5kcm9pZCcsICdpb3MnKSwKKQpOQVZFR0FET1JF
:::U19DT09LSUVTID0gKCdmaXJlZm94JywgJ2Nocm9tZScsICdlZGdlJywgJ2JyYXZl
:::JywgJ29wZXJhJywKICAgICAgICAgICAgICAgICAgICAgICAndml2YWxkaScpCl9B
:::TlRJX0JPVCA9IHsnY29tYm8nOiAwfSAgICAgICMgY29tYm8gZW4gY3Vyc28gKGRp
:::Y3QgbXV0YWJsZSA9IGdsb2JhbCkKCgpkZWYgX2FudGlfYm90KG8pOgogICAgIiIi
:::SW55ZWN0YSBlbiBsYXMgb3BjaW9uZXMgZGUgeXQtZGxwIGxhIHbDrWEgYW50aS1i
:::bG9xdWVvIGVuIGN1cnNvLiIiIgogICAgY29tYm8gPSBfQU5USV9CT1RbJ2NvbWJv
:::J10KICAgIGlmIGNvbWJvID49IDA6CiAgICAgICAgb1snZXh0cmFjdG9yX2FyZ3Mn
:::XSA9IHsneW91dHViZSc6IHsncGxheWVyX2NsaWVudCc6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGxpc3QoQ09NQk9TX0FOVElfQk9UW2NvbWJvXSl9fQog
:::ICAgICAgIG9bJ2ZvcmNlaXB2NCddID0gVHJ1ZQogICAgIyB2Mi4xNTogY29tYm8g
:::LTEgPSB2w61hIGNsw6FzaWNhIGRlIGxhIHYyLjg6IGNsaWVudGVzIHBvciBkZWZl
:::Y3RvIGRlCiAgICAjIHl0LWRscCwgc2luIGZvcnphciBjbGllbnRlcyBtw7N2aWxl
:::cyBuaSBJUHY0IChsYXMgY29va2llcywgc2kgZWwKICAgICMgdXN1YXJpbyBsYXMg
:::ZWxpZ2nDsywgc2Ugc2lndWVuIHVzYW5kbzogc29uIGRlY2lzacOzbiBleHBsw61j
:::aXRhIHN1eWEpLgogICAgbmF2ZWdhZG9yID0gc3RyKEFKVVNURVMuZ2V0KCdjb29r
:::aWVzJywgJycpIG9yICcnKS5zdHJpcCgpLmxvd2VyKCkKICAgIGlmIG5hdmVnYWRv
:::ciBpbiBOQVZFR0FET1JFU19DT09LSUVTOgogICAgICAgIG9bJ2Nvb2tpZXNmcm9t
:::YnJvd3NlciddID0gKG5hdmVnYWRvciwpCiAgICByZXR1cm4gbwoKCmRlZiBfZXNf
:::YmxvcXVlb19ib3QodGV4dG8pOgogICAgIiIiVHJ1ZSBzaSBlbCBlcnJvciBkZSB5
:::dC1kbHAgZXMgZWwgY2hlcXVlbyBhbnRpLWJvdCBvIHVuIDQyOS4iIiIKICAgIHQg
:::PSAodGV4dG8gb3IgJycpLmxvd2VyKCkKICAgIHJldHVybiAoJ25vdCBhIGJvdCcg
:::aW4gdCBvciAnc2lnbiBpbiB0byBjb25maXJtJyBpbiB0CiAgICAgICAgICAgIG9y
:::ICd0b28gbWFueSByZXF1ZXN0cycgaW4gdCBvciAnaHR0cCBlcnJvciA0MjknIGlu
:::IHQKICAgICAgICAgICAgb3IgJyBlcnJvciA0MjknIGluIHQpCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHNlbGVj
:::Y2nDs24gZXN0cmljdGEgZGUgY2FsaWRhZCAodjIuMTcpCmRlZiBfc2VsZWN0b3Jf
:::Zm9ybWF0b19lc3RyaWN0byhub21icmVfZm10LCBjYWxpZGFkX2ticHMsIGVzX3dt
:::YT1GYWxzZSwgaW50ZW50bz0wKToKICAgICIiIgogICAgQ29uc3RydXllIGVsIHNl
:::bGVjdG9yIGRlIGZvcm1hdG8gZGUgeXQtZGxwIHBhcmEgZXhpZ2lyIGNhbGlkYWQg
:::bcOtbmltYS4KICAgIAogICAgQWhvcmEgdXNhIHNlbGVjdG9yZXMgcHJvZ3Jlc2l2
:::b3Mgc2Vnw7puIGVsIGludGVudG86CiAgICAtIGludGVudG8gMDogYmVzdGF1ZGlv
:::W2Ficj49WF0gICAgIChleGlnZSBjYWxpZGFkIGV4YWN0YSBvIHN1cGVyaW9yKQog
:::ICAgLSBpbnRlbnRvIDE6IGJlc3RhdWRpb1thYnI+PVgqMC45NV0gKHBlcm1pdGUg
:::NSUgbWVub3MpCiAgICAtIGludGVudG8gMjogYmVzdGF1ZGlvW2Ficj49WCowLjg1
:::XSAocGVybWl0ZSAxNSUgbWVub3MpCiAgICAtIGludGVudG8gMys6IGJlc3RhdWRp
:::by9iZXN0ICAgICAgICAgIChsbyBtZWpvciBkaXNwb25pYmxlKQogICAgIiIiCiAg
:::ICBpZiBub21icmVfZm10IGluICgnRkxBQycsICdXQVYnLCAnQVZJJyk6CiAgICAg
:::ICAgcmV0dXJuICdiZXN0YXVkaW8vYmVzdCcgICMgc2luIHDDqXJkaWRhIG8gdmlk
:::ZW8sIG5vIGFwbGljYSBiaXRyYXRlCiAgICAKICAgICMgUGFyYSBXTUEsIGxhIGNh
:::bGlkYWQgc2UgYXBsaWNhIGVuIGxhIGNvbnZlcnNpw7NuIEZGbXBlZywgbm8gZW4g
:::bGEgZGVzY2FyZ2EKICAgIGlmIGVzX3dtYToKICAgICAgICByZXR1cm4gJ2Jlc3Rh
:::dWRpby9iZXN0JwogICAgCiAgICBrYnBzID0gaW50KGNhbGlkYWRfa2JwcykKICAg
:::ICMgU2VsZWN0b3JlcyBwcm9ncmVzaXZvczogY2FkYSBpbnRlbnRvIGVzIG3DoXMg
:::cGVybWlzaXZvCiAgICBpZiBpbnRlbnRvID09IDA6CiAgICAgICAgIyBJbnRlbnRv
:::IDE6IGV4aWdpciBjYWxpZGFkIGV4YWN0YSBvIHN1cGVyaW9yIChzaW4gdG9sZXJh
:::bmNpYSkKICAgICAgICByZXR1cm4gZidiZXN0YXVkaW9bYWJyPj17a2Jwc31dJwog
:::ICAgZWxpZiBpbnRlbnRvID09IDE6CiAgICAgICAgIyBJbnRlbnRvIDI6IHBlcm1p
:::dGlyIDUlIG1lbm9zCiAgICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlvW2Ficj49e2lu
:::dChrYnBzICogMC45NSl9XScKICAgIGVsaWYgaW50ZW50byA9PSAyOgogICAgICAg
:::ICMgSW50ZW50byAzOiBwZXJtaXRpciAxNSUgbWVub3MKICAgICAgICByZXR1cm4g
:::ZidiZXN0YXVkaW9bYWJyPj17aW50KGticHMgKiAwLjg1KX1dJwogICAgZWxzZToK
:::ICAgICAgICAjIEludGVudG8gNCs6IGxvIG1lam9yIGRpc3BvbmlibGUgKGZhbGxi
:::YWNrIGZpbmFsKQogICAgICAgIHJldHVybiAnYmVzdGF1ZGlvL2Jlc3QnCgoKZGVm
:::IF92ZXJpZmljYXJfY2FsaWRhZF9kZXNjYXJnYWRhKGFyY2hpdm8sIGNhbGlkYWRf
:::cGVkaWRhX2ticHMsIGNvbGEpOgogICAgIiIiCiAgICBWZXJpZmljYSBsYSBjYWxp
:::ZGFkIHJlYWwgZGVsIGFyY2hpdm8gZGVzY2FyZ2FkbyB1c2FuZG8gZmZwcm9iZS4K
:::ICAgIFJldG9ybmEgKG9rLCBiaXRyYXRlX3JlYWxfa2JwcykgZG9uZGUgb2s9VHJ1
:::ZSBzaSBjdW1wbGUgbyBzdXBlcmEgbG8gcGVkaWRvLgogICAgIiIiCiAgICBpZiBu
:::b3QgYXJjaGl2byBvciBub3QgYXJjaGl2by5leGlzdHMoKSBvciBGRlBST0JFIGlz
:::IE5vbmU6CiAgICAgICAgcmV0dXJuIEZhbHNlLCAwCiAgICAKICAgIHRyeToKICAg
:::ICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAgIFtzdHIoRkZQUk9C
:::RSksICctdicsICdlcnJvcicsICctc2hvd19lbnRyaWVzJywKICAgICAgICAgICAg
:::ICdmb3JtYXQ9Yml0X3JhdGUnLCAnLW9mJywgJ2pzb24nLCBzdHIoYXJjaGl2byld
:::LAogICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLCBzdGRlcnI9c3Vi
:::cHJvY2Vzcy5QSVBFLAogICAgICAgICAgICB0ZXh0PVRydWUsIGVuY29kaW5nPSd1
:::dGYtOCcsIGVycm9ycz0ncmVwbGFjZScsIHRpbWVvdXQ9MTUpCiAgICAgICAgZGF0
:::b3MgPSBqc29uLmxvYWRzKHIuc3Rkb3V0IG9yICd7fScpLmdldCgnZm9ybWF0Jywg
:::e30pCiAgICAgICAgYml0cmF0ZSA9IGludChmbG9hdChkYXRvcy5nZXQoJ2JpdF9y
:::YXRlJykgb3IgMCkgLyAxMDAwKQogICAgICAgICMgVmVyaWZpY2FjacOzbiBlc3Ry
:::aWN0YTogOTUlIGRlIHRvbGVyYW5jaWEgKGFudGVzIDEwJSkKICAgICAgICByZXR1
:::cm4gYml0cmF0ZSA+PSBpbnQoY2FsaWRhZF9wZWRpZGFfa2JwcyAqIDAuOTUpLCBi
:::aXRyYXRlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxz
:::ZSwgMAoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLSBlc2NhbGVyYSBkZSByZWludGVudG9zCiMgdjIuMTU6IHNpIHVu
:::YSBkZXNjYXJnYSBzdWVsdGEgZmFsbGEsIHNlIHBydWViYSBhdXRvbcOhdGljYW1l
:::bnRlIHBvcgojIHZhcmlhcyB2w61hcyAoc2llbXByZSBwaWRpZW5kbyBsYSBjYWxp
:::ZGFkIHNlbGVjY2lvbmFkYSkgYW50ZXMgZGUgZGFyIGVsCiMgZmFsbG8gcG9yIGRl
:::ZmluaXRpdm86CiMgICAxKSBsYSB2w61hIGNsw6FzaWNhIGRlIGxhIHYyLjg6IGNs
:::aWVudGVzIHBvciBkZWZlY3RvIGRlIHl0LWRscAojICAgMikgbG9zIGNsaWVudGVz
:::IG3Ds3ZpbGVzIGRlIGxhIHYyLjk6IGFuZHJvaWQvaW9zL213ZWIKIyAgIDMpIGxh
:::IHbDrWEgc2luIGNsaWVudGVzIHdlYiBkZSBsYSB2Mi45OiBhbmRyb2lkX3ZyL2Fu
:::ZHJvaWQvaW9zCiMgU2kgWW91VHViZSBwaWRlIGNvbmZpcm1hY2nDs24gKGJvdC80
:::MjkpIHNlIHBhc2EgYSBsYSB2w61hIHNpZ3VpZW50ZS4gU2kKIyBlbCB2aWRlbyB0
:::aWVuZSByZXN0cmljY2nDs24gZGUgZWRhZCwgbGEgZXNjYWxlcmEgc2UgY29ydGE6
:::IG5pbmd1bmEgdsOtYQojIGFuw7NuaW1hIGxhIHBhc2EuCkVTQ0FMRVJBX1ZJQVMg
:::PSAoCiAgICAoLTEsICdsYSB2w61hIGNsw6FzaWNhIChjb21vIGxhIHYyLjgpJyks
:::CiAgICAoMCwgJ2xvcyBjbGllbnRlcyBtw7N2aWxlcyAoYW5kcm9pZC9pb3MpJyks
:::CiAgICAoMSwgJ2xhIHbDrWEgaW50ZXJuYSBhbHRlcm5hdGl2YSAoYW5kcm9pZF92
:::ciknKSwKKQoKCmRlZiBkZXNjYXJnYV9jb25fZXNjYWxlcmEoc2VsZiwgdXJsLCBj
:::bGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgY29sYSk6CiAgICAiIiJ2Mi4xNTogaW50ZW50YSBsYSBk
:::ZXNjYXJnYSBwb3IgbGFzIHbDrWFzIGRlIEVTQ0FMRVJBX1ZJQVMgZW4gb3JkZW4K
:::ICAgIGhhc3RhIHF1ZSB1bmEgc2FsZ2EsIHNpZW1wcmUgcGlkaWVuZG8gbGEgY2Fs
:::aWRhZCBzZWxlY2Npb25hZGEuCiAgICBEZXZ1ZWx2ZSAoYXJjaGl2b3xOb25lLCBj
:::bGFzZXxOb25lLCBtZW5zYWplKSBkb25kZSBjbGFzZSBOb25lID0KICAgIMOpeGl0
:::bywgJ2VkYWQnID0gcmVzdHJpY2Npw7NuIGRlIGVkYWQsICdib3QnID0gWW91VHVi
:::ZSBwaWRpw7MKICAgIHZlcmlmaWNhY2nDs24gcG9yIHRvZGFzIGxhcyB2w61hcywg
:::J290cm8nID0gZmFsbG8gbm9ybWFsLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZv
:::Jyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICB1bHRpbW8g
:::PSAnJwogICAgdHJ5OgogICAgICAgIGZvciBpLCAobW9kbywgbm9tYnJlKSBpbiBl
:::bnVtZXJhdGUoRVNDQUxFUkFfVklBUyk6CiAgICAgICAgICAgIGlmIGk6CiAgICAg
:::ICAgICAgICAgICB0aW1lLnNsZWVwKDMpICAgIyByZXNwaXJvIGVudHJlIHbDrWFz
:::IChkZWphciBlbmZyaWFyIGVsIDQyOSkKICAgICAgICAgICAgX0FOVElfQk9UWydj
:::b21ibyddID0gbW9kbwogICAgICAgICAgICBzaWd1aWVudGUgPSAoRVNDQUxFUkFf
:::VklBU1tpICsgMV1bMV0KICAgICAgICAgICAgICAgICAgICAgICAgIGlmIGkgKyAx
:::IDwgbGVuKEVTQ0FMRVJBX1ZJQVMpIGVsc2UgTm9uZSkKICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEo
:::dXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBlbWJlYmVyLCBkZXN0aW5vLCBjb2xhKQog
:::ICAgICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgUGF0aChhcmNoaXZvKS5leGlz
:::dHMoKToKICAgICAgICAgICAgICAgICAgICByZXR1cm4gYXJjaGl2bywgTm9uZSwg
:::JycKICAgICAgICAgICAgICAgIHVsdGltbyA9ICdlbCBhcmNoaXZvIGZpbmFsIG5v
:::IGFwYXJlY2nDsyBkb25kZSBzZSBlc3BlcmFiYScKICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgdWx0aW1vID0gc3RyKGUp
:::LnN0cmlwKCkgb3IgdHlwZShlKS5fX25hbWVfXwogICAgICAgICAgICAgICAgaWYg
:::X2VzX3Jlc3RyaWNjaW9uX2VkYWQodWx0aW1vKToKICAgICAgICAgICAgICAgICAg
:::ICByZXR1cm4gTm9uZSwgJ2VkYWQnLCB1bHRpbW8KICAgICAgICAgICAgICAgIGlm
:::IHNpZ3VpZW50ZToKICAgICAgICAgICAgICAgICAgICBtb3Rpdm8gPSAoJ1lvdVR1
:::YmUgcGlkacOzIGNvbmZpcm1hY2nDs24nCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdCh1bHRpbW8pCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGVsc2UgJ0ZhbGzDsyBwb3IgJyArIG5vbWJyZSkKICAg
:::ICAgICAgICAgICAgICAgICBsb2cobW90aXZvICsgJzsgcHJvYmFuZG8gcG9yICcg
:::KyBzaWd1aWVudGUgKyAnLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAgJ2F2
:::aXNvJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGlmIHNpZ3Vp
:::ZW50ZToKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIHNhbGnDsyBwb3IgJyAr
:::IG5vbWJyZSArICc7IHByb2JhbmRvIHBvciAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICsgc2lndWllbnRlICsgJy4uLicsICdhdmlzbycpCiAgICAgICAgcmV0dXJu
:::IE5vbmUsICgnYm90JyBpZiBfZXNfYmxvcXVlb19ib3QodWx0aW1vKSBlbHNlICdv
:::dHJvJyksIHVsdGltbwogICAgZmluYWxseToKICAgICAgICBfQU5USV9CT1RbJ2Nv
:::bWJvJ10gPSAwCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIG9wY2lvbmVzCmRlZiBvcHRz
:::X2Jhc2UoY2FycGV0YSwgY29sYSk6CiAgICBwcm9ncmVzbywgcG9zdHByb2Nlc28g
:::PSBob29rc19ndWkoY29sYSkKICAgIG8gPSB7CiAgICAgICAgJ291dHRtcGwnOiBz
:::dHIoY2FycGV0YSAvICclKHRpdGxlKXMuJShleHQpcycpLAogICAgICAgICdxdWll
:::dCc6IFRydWUsCiAgICAgICAgJ25vX3dhcm5pbmdzJzogVHJ1ZSwKICAgICAgICAn
:::bm9wcm9ncmVzcyc6IFRydWUsCiAgICAgICAgJ25vcGxheWxpc3QnOiBUcnVlLAog
:::ICAgICAgICdpZ25vcmVlcnJvcnMnOiBGYWxzZSwKICAgICAgICAncmV0cmllcyc6
:::IDEwLAogICAgICAgICdmcmFnbWVudF9yZXRyaWVzJzogMTAsCiAgICAgICAgJ3Nv
:::Y2tldF90aW1lb3V0JzogMzAsCiAgICAgICAgJ2NvbmN1cnJlbnRfZnJhZ21lbnRf
:::ZG93bmxvYWRzJzogNCwKICAgICAgICAnd2luZG93c2ZpbGVuYW1lcyc6IFRydWUs
:::CiAgICAgICAgJ292ZXJ3cml0ZXMnOiBGYWxzZSwKICAgICAgICAnbG9nZ2VyJzog
:::UkVHSVNUUk8sCiAgICAgICAgJ3Byb2dyZXNzX2hvb2tzJzogW3Byb2dyZXNvXSwK
:::ICAgICAgICAncG9zdHByb2Nlc3Nvcl9ob29rcyc6IFtwb3N0cHJvY2Vzb10sCiAg
:::ICB9CiAgICBpZiBGRk1QRUc6CiAgICAgICAgb1snZmZtcGVnX2xvY2F0aW9uJ10g
:::PSBzdHIoRkZNUEVHLnBhcmVudCkKICAgIF9hbnRpX2JvdChvKQogICAgcmV0dXJu
:::IG8KCgpkZWYgY29udmVydGlyX2ZmbXBlZyhjbWQsIGV0aXF1ZXRhLCBjb2xhKToK
:::ICAgICIiIkVqZWN1dGEgRkZtcGVnIChsaXN0YSBkZSBhcmd1bWVudG9zLCBzaW4g
:::c2hlbGwpIGNvbiBtYXJxdWVlLiIiIgogICAgY29sYS5wdXQoKCdwcm9nJywgTm9u
:::ZSwgZXRpcXVldGEpKQoKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAg
:::IGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgdHJ5OgogICAgICAgIHAgPSBz
:::dWJwcm9jZXNzLnJ1bihjbWQsIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUsIHRl
:::eHQ9VHJ1ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgZW5jb2Rpbmc9J3V0
:::Zi04JywgZXJyb3JzPSdyZXBsYWNlJykKICAgIGV4Y2VwdCBGaWxlTm90Rm91bmRF
:::cnJvcjoKICAgICAgICBwID0gTm9uZQogICAgaWYgcCBpcyBOb25lIG9yIHAucmV0
:::dXJuY29kZSAhPSAwOgogICAgICAgIGxvZygn4pyWIEZGbXBlZyBkZXZvbHZpw7Mg
:::dW4gZXJyb3I6JywgJ2Vycm9yJykKICAgICAgICBpZiBwIGlzIG5vdCBOb25lOgog
:::ICAgICAgICAgICBmb3IgbG4gaW4gKHAuc3RkZXJyIG9yICcnKS5zdHJpcCgpLnNw
:::bGl0bGluZXMoKVstNDpdOgogICAgICAgICAgICAgICAgbG9nKCcgICAnICsgbG5b
:::OjE4MF0sICdncmlzJykKICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCAwLCAnJykp
:::CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBhcmNo
:::aXZvX2ZpbmFsKGluZm8sIGNhcnBldGEsIGV4dCk6CiAgICAiIiJMb2NhbGl6YSBl
:::bCBhcmNoaXZvIHJlc3VsdGFudGUgKHl0LWRscCBsbyByZXBvcnRhOyBmYWxsYmFj
:::azogbcOhcyBudWV2bykuIiIiCiAgICB0cnk6CiAgICAgICAgZm9yIGQgaW4gKGlu
:::Zm8uZ2V0KCdyZXF1ZXN0ZWRfZG93bmxvYWRzJykgb3IgW10pOgogICAgICAgICAg
:::ICBmID0gZC5nZXQoJ2ZpbGVwYXRoJykKICAgICAgICAgICAgaWYgZjoKICAgICAg
:::ICAgICAgICAgIHJldHVybiBQYXRoKGYpCiAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgIHBhc3MKICAgIGNhbmQgPSBzb3J0ZWQoY2FycGV0YS5nbG9iKCcqLicg
:::KyBleHQpLAogICAgICAgICAgICAgICAgICBrZXk9bGFtYmRhIHA6IHAuc3RhdCgp
:::LnN0X210aW1lLCByZXZlcnNlPVRydWUpCiAgICByZXR1cm4gY2FuZFswXSBpZiBj
:::YW5kIGVsc2UgTm9uZQoKCmRlZiBsaW1waWFyX21pbmlhdHVyYXMoY2FycGV0YSwg
:::YXJjaGl2byk6CiAgICAiIiJCb3JyYSBtaW5pYXR1cmFzIHN1ZWx0YXMgcXVlIEVt
:::YmVkVGh1bWJuYWlsIGRlamFyYSBzaW4gaW5jcnVzdGFyLiIiIgogICAgZm9yIGV4
:::dCBpbiAoJy53ZWJwJywgJy5qcGcnLCAnLmpwZWcnLCAnLnBuZycpOgogICAgICAg
:::IHQgPSBhcmNoaXZvLndpdGhfc3VmZml4KGV4dCkKICAgICAgICBpZiB0LmV4aXN0
:::cygpOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0LnVubGluaygp
:::CiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgcGFz
:::cwoKCmRlZiBfbWluaWF0dXJhX2J5dGVzKGNhcnBldGEsIGFyY2hpdm8pOgogICAg
:::IiIiTGVlIGxvcyBieXRlcyBkZSBsYSBtaW5pYXR1cmEgcXVlIHl0LWRscCBkZWpv
:::IGp1bnRvIGFsIGFyY2hpdm8gZmluYWwuIiIiCiAgICBpZiBub3QgYXJjaGl2bzoK
:::ICAgICAgICByZXR1cm4gTm9uZQogICAgZm9yIGV4dCBpbiAoJy5qcGcnLCAnLmpw
:::ZWcnLCAnLndlYnAnLCAnLnBuZycpOgogICAgICAgIHQgPSBhcmNoaXZvLndpdGhf
:::c3VmZml4KGV4dCkKICAgICAgICBpZiB0LmV4aXN0cygpOgogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICByZXR1cm4gdC5yZWFkX2J5dGVzKCkKICAgICAg
:::ICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICBy
:::ZXR1cm4gTm9uZQoKCmRlZiBfZXNfanBnKGRhdG9zKToKICAgIHJldHVybiBib29s
:::KGRhdG9zKSBhbmQgZGF0b3NbOjNdID09IGInXHhmZlx4ZDhceGZmJwoKCmRlZiBf
:::YV9qcGcoZGF0b3MpOgogICAgIiIiQ29udmllcnRlIGxvcyBieXRlcyBkZSB1bmEg
:::aW1hZ2VuICh3ZWJwL3BuZy8uLi4pIGEgSlBFRyBjb24gRkZtcGVnLgoKICAgIExv
:::cyByZXByb2R1Y3RvcmVzIGJhcmF0b3MgKHRpcG8gc2hlaWp1KSBzdWVsZW4gbGVl
:::ciBzb2xvIEpQRUc6IGxhCiAgICBtaW5pYXR1cmEgZGUgWW91VHViZSB2aWVuZSBl
:::biBXZWJQIHkgRW1iZWRUaHVtYm5haWwgZGUgeXQtZGxwIGxhCiAgICBjb252aWVy
:::dGUgYSBQTkcgKCJQTkcgaXMgcHJlZmVycmVkIHNpbmNlIEpQRUcgaXMgbG9zc3ki
:::KSwgYXNpIHF1ZQogICAgYXF1aSBub3MgYXNlZ3VyYW1vcyBub3NvdHJvcyBkZSBx
:::dWUgYWNhYmUgZW4gSlBFRy4iIiIKICAgIGlmIG5vdCBkYXRvcyBvciBub3QgRkZN
:::UEVHOgogICAgICAgIHJldHVybiBOb25lCiAgICBiYXNlID0gUGF0aCh0ZW1wZmls
:::ZS5nZXR0ZW1wZGlyKCkpIC8gKCdtdXNpa2FsYW5fY2FyYXR1bGFfJWQnICUgb3Mu
:::Z2V0cGlkKCkpCiAgICBvcmlnZW4sIGRlc3Rpbm8gPSBiYXNlLndpdGhfc3VmZml4
:::KCcub3JpZycpLCBiYXNlLndpdGhfc3VmZml4KCcuanBnJykKICAgIHRyeToKICAg
:::ICAgICBvcmlnZW4ud3JpdGVfYnl0ZXMoZGF0b3MpCiAgICAgICAgciA9IHN1YnBy
:::b2Nlc3MucnVuKAogICAgICAgICAgICBbc3RyKEZGTVBFRyksICcteScsICctbG9n
:::bGV2ZWwnLCAnZXJyb3InLCAnLWknLCBzdHIob3JpZ2VuKSwKICAgICAgICAgICAg
:::ICctcTp2JywgJzInLCBzdHIoZGVzdGlubyldLAogICAgICAgICAgICBzdGRvdXQ9
:::c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMKQog
:::ICAgICAgIGlmIHIucmV0dXJuY29kZSA9PSAwIGFuZCBkZXN0aW5vLmV4aXN0cygp
:::OgogICAgICAgICAgICBqcGcgPSBkZXN0aW5vLnJlYWRfYnl0ZXMoKQogICAgICAg
:::ICAgICBpZiBfZXNfanBnKGpwZyk6CiAgICAgICAgICAgICAgICByZXR1cm4ganBn
:::CiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAgIGZpbmFsbHk6
:::CiAgICAgICAgZm9yIGYgaW4gKG9yaWdlbiwgZGVzdGlubyk6CiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIGYudW5saW5rKCkKICAgICAgICAgICAgZXhj
:::ZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gTm9u
:::ZQoKCmRlZiBfd21fcGljdHVyZShqcGcsIGRlc2NyaXBjaW9uPScnKToKICAgICIi
:::IkVtcGFxdWV0YSB1bm9zIGJ5dGVzIEpQRUcgZW4gZWwgYXRyaWJ1dG8gV00vUGlj
:::dHVyZSBkZWwgY29udGVuZWRvcgogICAgQVNGICh0aXBvIDMgPSBwb3J0YWRhIGZy
:::b250YWwpLCBjb21vIGhhY2lhIGVsIHNjcmlwdCBhbnRpZ3VvLiIiIgogICAgZGVm
:::IHUxNihzKToKICAgICAgICByZXR1cm4gc3RyKHMpLmVuY29kZSgndXRmLTE2LWxl
:::JykgKyBiJ1x4MDBceDAwJwoKICAgIG1pbWUgPSB1MTYoJ2ltYWdlL2pwZWcnKQog
:::ICAgZGVzYyA9IHUxNihkZXNjcmlwY2lvbikKICAgIHJldHVybiAoYidceDAzJyAr
:::IGxlbihtaW1lKS50b19ieXRlcyg0LCAnbGl0dGxlJykgKyBtaW1lCiAgICAgICAg
:::ICAgICsgbGVuKGRlc2MpLnRvX2J5dGVzKDQsICdsaXR0bGUnKSArIGRlc2MgKyBq
:::cGcpCgoKZGVmIF9tb292X3ByaW1lcm8ocnV0YSk6CiAgICAiIiJUcnVlIHNpIGVs
:::IGF0b21vICdtb292JyBlc3RhIEFOVEVTIHF1ZSAnbWRhdCcgZW50cmUgbGFzIGNh
:::amFzCiAgICB0b3AtbGV2ZWwgZGVsIE1QNC9NNEEgKGVsIG9yZGVuICdmYXN0c3Rh
:::cnQnIGRlIGlUdW5lcykuIFNvbG8gbGVlCiAgICBsYSBjYWJlY2VyYSAoNCBNQikg
:::Y29uIHVuIHBhc2UgZGUgdGFtYW5vczogbm8gY2FyZ2EgZWwgYXJjaGl2by4iIiIK
:::ICAgIHRyeToKICAgICAgICB3aXRoIG9wZW4ocnV0YSwgJ3JiJykgYXMgZmg6CiAg
:::ICAgICAgICAgIGNhYiA9IGZoLnJlYWQoNCA8PCAyMCkKICAgIGV4Y2VwdCBPU0Vy
:::cm9yOgogICAgICAgIHJldHVybiBGYWxzZQogICAgcG9zLCBmaW4gPSAwLCBsZW4o
:::Y2FiKQogICAgd2hpbGUgcG9zICsgOCA8PSBmaW46CiAgICAgICAgdGlwbyA9IGNh
:::Yltwb3MgKyA0OnBvcyArIDhdCiAgICAgICAgaWYgdGlwbyBpbiAoYidtb292Jywg
:::YidtZGF0Jyk6CiAgICAgICAgICAgIHJldHVybiB0aXBvID09IGInbW9vdicKICAg
:::ICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoY2FiW3Bvczpwb3MgKyA0XSwgJ2Jp
:::ZycpCiAgICAgICAgaWYgc2l6ZSA9PSAxOiAgICAgICAgICAgICAgICAgICAgICAg
:::IyBsYXJnZXNpemUgZGUgNjQgYml0cwogICAgICAgICAgICBpZiBwb3MgKyAxNiA+
:::IGZpbjoKICAgICAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgICAgICBz
:::aXplID0gaW50LmZyb21fYnl0ZXMoY2FiW3BvcyArIDg6cG9zICsgMTZdLCAnYmln
:::JykKICAgICAgICAgICAgaWYgc2l6ZSA8IDE2OgogICAgICAgICAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICAgICAgZWxpZiBzaXplIDwgODogICAgICAgICAgICAgICAg
:::ICAgICAgIyBjYWphIHJvdGEgbyBFT0YKICAgICAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICAgICAgcG9zICs9IHNpemUKICAgIHJldHVybiBGYWxzZQoKCmRlZiBfbW9v
:::dl9hbF9wcmluY2lwaW8ocCk6CiAgICAiIiJ2Mi44OiBkZWphIGVsIGF0b21vIG1v
:::b3YgKHF1ZSBsbGV2YSBsYXMgZXRpcXVldGFzKSBhbCBQUklOQ0lQSU8KICAgIGRl
:::bCAubTRhLCBjb21vIGhhY2UgaVR1bmVzICgnZmFzdHN0YXJ0JykuCgogICAgRkZt
:::cGVnIGVzY3JpYmUgZWwgTTRBIGNvbiBtb292IEFMIEZJTkFMLCBkZXRyYXMgZGUg
:::dG9kbyBlbCBhdWRpbwogICAgKG1kYXQpLiBFbCBNUDMgZGUgcmVmZXJlbmNpYSBx
:::dWUgZWwgcmVwcm9kdWN0b3IgZGVsIHVzdWFyaW8gc2kgbGVlCiAgICBsbGV2YSBz
:::dSBJRDN2MiBhbCBpbmljaW8gZGVsIGFyY2hpdm8sIHkgbG9zIHJlcHJvZHVjdG9y
:::ZXMgYmFyYXRvcwogICAgc3VlbGVuIGJ1c2NhciBsYXMgZXRpcXVldGFzIGVzY2Fu
:::ZWFuZG8gc29sbyBsYSBjYWJlY2VyYSBkZWwKICAgIGFyY2hpdm86IHBvciBlc28g
:::bW9zdHJhYmFuICd1bmtub3duJyBhdW5xdWUgZWwgTTRBIGVzdHV2aWVyYQogICAg
:::cGVyZmVjdGFtZW50ZSBldGlxdWV0YWRvIChhdG9tcyBpbHN0IGVzdGFuZGFyLCB2
:::ZXJpZmljYWRvIGVuCiAgICB2Mi43KS4gQ29uIC1tb3ZmbGFncyArZmFzdHN0YXJ0
:::IGVsIG1vb3YgZW50ZXJvICh5IGRlbnRybwogICAgbW9vdi51ZHRhLm1ldGEuaWxz
:::dCBjb24gdGl0dWxvL2FydGlzdGEvYWxidW0vY292cikgcGFzYSBkZWxhbnRlCiAg
:::ICBkZWwgbWRhdCBTSU4gcmVjb2RpZmljYXIgbmFkYSAoLWMgY29weSkuIFNpIGFs
:::Z28gZmFsbGEgc2UgZGV2dWVsdmUKICAgIEZhbHNlIHkgZWwgYXJjaGl2byBxdWVk
:::YSBjb21vIGVzdGFiYTogZXN0byBudW5jYSBkZWJlIHJvbXBlciBsYQogICAgZGVz
:::Y2FyZ2EgbmkgbGFzIGV0aXF1ZXRhcyB5YSBlc2NyaXRhcy4iIiIKICAgIGlmIG5v
:::dCBGRk1QRUcgb3IgX21vb3ZfcHJpbWVybyhwKToKICAgICAgICByZXR1cm4gRmFs
:::c2UKICAgIHRtcCA9IHAud2l0aF9uYW1lKHAuc3RlbSArICcuZmFzdHN0YXJ0Lm00
:::YScpCiAgICB0cnk6CiAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAg
:::ICAgICBbc3RyKEZGTVBFRyksICcteScsICctbG9nbGV2ZWwnLCAnZXJyb3InLCAn
:::LWknLCBzdHIocCksCiAgICAgICAgICAgICAnLW1hcCcsICcwJywgJy1jJywgJ2Nv
:::cHknLCAnLW1vdmZsYWdzJywgJytmYXN0c3RhcnQnLAogICAgICAgICAgICAgc3Ry
:::KHRtcCldLAogICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBz
:::dGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMKQogICAgICAgIGlmIChyLnJldHVybmNv
:::ZGUgPT0gMCBhbmQgdG1wLmV4aXN0cygpCiAgICAgICAgICAgICAgICBhbmQgX21v
:::b3ZfcHJpbWVybyh0bXApCiAgICAgICAgICAgICAgICBhbmQgdG1wLnN0YXQoKS5z
:::dF9zaXplICogMTAwCiAgICAgICAgICAgICAgICA+PSBwLnN0YXQoKS5zdF9zaXpl
:::ICogOTApOgogICAgICAgICAgICBvcy5yZXBsYWNlKHRtcCwgcCkKICAgICAgICAg
:::ICAgcmV0dXJuIFRydWUKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFz
:::cwogICAgZmluYWxseToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHRtcC51bmxp
:::bmsoKQogICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICBwYXNzCiAg
:::ICByZXR1cm4gRmFsc2UKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBJRDMgZGVudHJvIGRlbCBNNEEKIyB2Mi4x
:::NjogZWwgU2hlbmp1IFlQMyBtdWVzdHJhIGJpZW4gbGFzIGV0aXF1ZXRhcyBkZSBs
:::b3MgTVAzIChJRDN2Mi40ICsKIyBVVEYtMTYgY29uIEJPTSwgdmVyaWZpY2FkbyBj
:::b24gZWwgTVAzIGRlIHJlZmVyZW5jaWEgZGUgU25hcHR1YmUpLCBwZXJvCiMgaWdu
:::b3JhIGxvcyBhdG9tb3MgTVA0IGVzdGFuZGFyIGRlbCAubTRhIChwcm9iYWRvIGVu
:::IHYyLjcgY29uIGlsc3QKIyBjb3JyZWN0b3MgeSBlbiB2Mi44IGNvbiBtb292IGFs
:::IHByaW5jaXBpbzogc2VndWlhIG1vc3RyYW5kbyAndW5rbm93bicpLgojIExhIHNv
:::bHVjaW9uIHF1ZSBwaWRlIGVsIHVzdWFyaW8gZXMgZ3VhcmRhciBsb3MgZGF0b3Mg
:::ZGVsIE00QSBFWEFDVE8KIyBpZ3VhbCBxdWUgZW4gZWwgTVAzOiBlbCBtaXNtbyB0
:::YWcgSUQzLiBVbiBJRDMgY3J1ZG8gYW50ZXMgZGUgJ2Z0eXAnIG5vCiMgdmFsZSAo
:::cHJvYmFkbzogZWwgZmlybXdhcmUgZXhpZ2UgcXVlIGVsIGFyY2hpdm8gRU1QSUVD
:::RSBjb24gdW5hIGNhamEKIyBNUDQgdmFsaWRhIHkgZGFiYSAiZXJyb3IiIHNpbiBy
:::ZXByb2R1Y2lyIG5hZGEpLCBhc2kgcXVlIGVsIHRhZyB2YQojIERFTlRSTyBkZSB1
:::bmEgY2FqYSAnZnJlZScgZGVsYW50ZSBkZWwgYXJjaGl2bzogZnJlZShJRDMpIC0+
:::IGZ0eXAgLT4KIyBtb292IC0+IG1kYXQuIExhIGNhamEgJ2ZyZWUnIGxhIHNhbHRh
:::IGN1YWxxdWllciBwYXJzZXIgTVA0LCBlbCBhcmNoaXZvCiMgc2lndWUgc2llbmRv
:::IDEwMCUgbGVnYWwsIHkgbG9zIGJ5dGVzICdJRDMnIHF1ZWRhbiBkZXNkZSBlbCBv
:::ZmZzZXQgOCwKIyBwb3Igc2kgZWwgZmlybXdhcmUgYnVzY2EgZWwgdGFnIGVzY2Fu
:::ZWFuZG8gbGEgY2FiZWNlcmEgY29tbyBoYWNlIGNvbgojIGxvcyBNUDMuIEFsIG1v
:::dmVyIGJ5dGVzIGFsIHByaW5jaXBpbyBoYXkgcXVlIHJlYWp1c3RhciBsYXMgdGFi
:::bGFzCiMgc3Rjby9jbzY0IChvZmZzZXRzIGFic29sdXRvcyBkZSBsb3MgY2h1bmtz
:::IGRlIGF1ZGlvKSBvIGVsIGF1ZGlvIGRlamEKIyBkZSBlbmNvbnRyYXJzZS4KX0NP
:::TlRFTkVET1JFU19NUDQgPSAoYidtb292JywgYid0cmFrJywgYidtZGlhJywgYidt
:::aW5mJywgYidzdGJsJykKCgpkZWYgX3BhcmNoZWFyX29mZnNldHNfbXA0KGRhdG9z
:::LCBiYXNlLCBmaW4sIGRlbHRhKToKICAgICIiIlN1bWEgYGRlbHRhYCBhIGNhZGEg
:::b2Zmc2V0IGRlIGxhcyB0YWJsYXMgc3Rjby9jbzY0IHF1ZSBjdWVsZ2FuIGRlbAog
:::ICAgcmFuZ28gW2Jhc2UsIGZpbikgZGUgdW4gTVA0L000QSBlbiBtZW1vcmlhIChi
:::eXRlYXJyYXkpLiBEZXZ1ZWx2ZSBlbAogICAgbnVtZXJvIGRlIHRhYmxhcyBwYXJj
:::aGVhZGFzLiBTb2xvIGVudHJhIGVuIGxhcyBjYWphcyBjb250ZW5lZG9yCiAgICAo
:::bW9vdi90cmFrL21kaWEvbWluZi9zdGJsKTogbnVuY2EgdG9jYSBlbCBtZGF0LCBk
:::b25kZSBlbCBhdWRpbyBjcnVkbwogICAgcG9kcmlhICdwYXJlY2VyJyB1bmEgY2Fq
:::YSBwb3IgY2FzdWFsaWRhZC4iIiIKICAgIG4sIHBvcyA9IDAsIGJhc2UKICAgIHdo
:::aWxlIHBvcyArIDggPD0gZmluOgogICAgICAgIHNpemUgPSBpbnQuZnJvbV9ieXRl
:::cyhkYXRvc1twb3M6cG9zICsgNF0sICdiaWcnKQogICAgICAgIHRpcG8gPSBieXRl
:::cyhkYXRvc1twb3MgKyA0OnBvcyArIDhdKQogICAgICAgIGlmIHNpemUgPT0gMTog
:::ICAgICAgICAgICAgICAgICAgICAgICMgbGFyZ2VzaXplIGRlIDY0IGJpdHMKICAg
:::ICAgICAgICAgaWYgcG9zICsgMTYgPiBmaW46CiAgICAgICAgICAgICAgICByZXR1
:::cm4gbgogICAgICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcG9z
:::ICsgODpwb3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBpZiBzaXplIDwgMTY6
:::CiAgICAgICAgICAgICAgICByZXR1cm4gbgogICAgICAgIGVsaWYgc2l6ZSA8IDg6
:::ICAgICAgICAgICAgICAgICAgICAgICMgY2FqYSByb3RhIG8gRU9GCiAgICAgICAg
:::ICAgIHJldHVybiBuCiAgICAgICAgaWYgdGlwbyBpbiBfQ09OVEVORURPUkVTX01Q
:::NDoKICAgICAgICAgICAgbiArPSBfcGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3Ms
:::IHBvcyArIDgsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IG1pbihwb3MgKyBzaXplLCBmaW4pLCBkZWx0YSkKICAgICAgICBlbGlmIHRpcG8g
:::PT0gYidzdGNvJzoKICAgICAgICAgICAgY291bnQgPSBpbnQuZnJvbV9ieXRlcyhk
:::YXRvc1twb3MgKyAxMjpwb3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBwMiA9
:::IHBvcyArIDE2CiAgICAgICAgICAgIGlmIGNvdW50IGFuZCBwb3MgKyAxNiArIGNv
:::dW50ICogNCA8PSBmaW46CiAgICAgICAgICAgICAgICBmb3IgXyBpbiByYW5nZShj
:::b3VudCk6CiAgICAgICAgICAgICAgICAgICAgb2ZmID0gaW50LmZyb21fYnl0ZXMo
:::ZGF0b3NbcDI6cDIgKyA0XSwgJ2JpZycpICsgZGVsdGEKICAgICAgICAgICAgICAg
:::ICAgICBkYXRvc1twMjpwMiArIDRdID0gb2ZmLnRvX2J5dGVzKDQsICdiaWcnKQog
:::ICAgICAgICAgICAgICAgICAgIHAyICs9IDQKICAgICAgICAgICAgICAgIG4gKz0g
:::MQogICAgICAgIGVsaWYgdGlwbyA9PSBiJ2NvNjQnOgogICAgICAgICAgICBjb3Vu
:::dCA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3BvcyArIDEyOnBvcyArIDE2XSwgJ2Jp
:::ZycpCiAgICAgICAgICAgIHAyID0gcG9zICsgMTYKICAgICAgICAgICAgaWYgY291
:::bnQgYW5kIHBvcyArIDE2ICsgY291bnQgKiA4IDw9IGZpbjoKICAgICAgICAgICAg
:::ICAgIGZvciBfIGluIHJhbmdlKGNvdW50KToKICAgICAgICAgICAgICAgICAgICBv
:::ZmYgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twMjpwMiArIDhdLCAnYmlnJykgKyBk
:::ZWx0YQogICAgICAgICAgICAgICAgICAgIGRhdG9zW3AyOnAyICsgOF0gPSBvZmYu
:::dG9fYnl0ZXMoOCwgJ2JpZycpCiAgICAgICAgICAgICAgICAgICAgcDIgKz0gOAog
:::ICAgICAgICAgICAgICAgbiArPSAxCiAgICAgICAgcG9zICs9IHNpemUKICAgIHJl
:::dHVybiBuCgoKZGVmIF92YWxpZGFfbTRhKHJ1dGEpOgogICAgIiIiVHJ1ZSBzaSBg
:::cnV0YWAgc2lndWUgc2llbmRvIHVuIE00QSBsZWdpYmxlIGRlc3B1ZXMgZGUgdG9j
:::YXJsbzoKICAgIG11dGFnZW4gZGViZSBhYnJpcmxvIChmdHlwL21vb3YgaW50YWN0
:::b3MpIHkgRkZtcGVnIGRlbXV4ZWFyIGVsIGF1ZGlvCiAgICBlbnRlcm8gY29uIC1j
:::IGNvcHkgKHBydWViYSBxdWUgbG9zIG9mZnNldHMgc3Rjby9jbzY0IGFwdW50YW4g
:::YmllbikuCiAgICBOdW5jYSBsZXZhbnRhLiIiIgogICAgdHJ5OgogICAgICAgIGZy
:::b20gbXV0YWdlbi5tcDQgaW1wb3J0IE1QNAogICAgICAgIE1QNChzdHIocnV0YSkp
:::CiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQogICAg
:::aWYgRkZNUEVHOgogICAgICAgIHRyeToKICAgICAgICAgICAgciA9IHN1YnByb2Nl
:::c3MucnVuKAogICAgICAgICAgICAgICAgW3N0cihGRk1QRUcpLCAnLXYnLCAnZXJy
:::b3InLCAnLWknLCBzdHIocnV0YSksICctbWFwJywKICAgICAgICAgICAgICAgICAn
:::MDphJywgJy1jJywgJ2NvcHknLCAnLWYnLCAnbnVsbCcsICctJ10sCiAgICAgICAg
:::ICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJv
:::Y2Vzcy5ERVZOVUxMLAogICAgICAgICAgICAgICAgdGltZW91dD0xMjApCiAgICAg
:::ICAgICAgIGlmIHIucmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::cmV0dXJuIEZhbHNlCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBfcXVpdGFyX2ZyZWVf
:::aWQzKHApOgogICAgIiIidjIuMTY6IHNpIGVsIC5tNGEgZW1waWV6YSBjb24gTlVF
:::U1RSQSBjYWphICdmcmVlJyBxdWUgZW52dWVsdmUgZWwKICAgIElEMyAobWFyY2E6
:::IHBheWxvYWQgYXJyYW5jYW5kbyBjb24gbG9zIGJ5dGVzICdJRDMnKSwgbGEgcXVp
:::dGEgeSByZXN0YQogICAgc3UgdGFtYW5vIGEgbGFzIHRhYmxhcyBzdGNvL2NvNjQu
:::IEFzaSByZWV0aXF1ZXRhciB1biBhcmNoaXZvIG5vCiAgICBhY3VtdWxhIGNhamFz
:::LiBEZXZ1ZWx2ZSBUcnVlIHNpIHNlIHF1aXRvIGFsZ287IHNpIGN1YWxxdWllciBw
:::YXNvCiAgICBmYWxsYSBkZWphIGVsIGFyY2hpdm8gdGFsIGN1YWwgKGNvbiBzdSBJ
:::RDMgdmllam8sIHF1ZSBzaWd1ZSBzaWVuZG8KICAgIHZhbGlkbykuIiIiCiAgICB0
:::cnk6CiAgICAgICAgZGF0b3MgPSBieXRlYXJyYXkocC5yZWFkX2J5dGVzKCkpCiAg
:::ICAgICAgaWYgbGVuKGRhdG9zKSA8IDI0OgogICAgICAgICAgICByZXR1cm4gRmFs
:::c2UKICAgICAgICBpZiBieXRlcyhkYXRvc1s0OjhdKSAhPSBiJ2ZyZWUnIG9yIGJ5
:::dGVzKGRhdG9zWzg6MTFdKSAhPSBiJ0lEMyc6CiAgICAgICAgICAgIHJldHVybiBG
:::YWxzZQogICAgICAgIHRhbSA9IGludC5mcm9tX2J5dGVzKGRhdG9zWzo0XSwgJ2Jp
:::ZycpCiAgICAgICAgaWYgdGFtIDwgMTggb3IgdGFtID4gbGVuKGRhdG9zKSAtIDg6
:::CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHJlc3RvID0gYnl0ZWFy
:::cmF5KGRhdG9zW3RhbTpdKQogICAgICAgIF9wYXJjaGVhcl9vZmZzZXRzX21wNChy
:::ZXN0bywgMCwgbGVuKHJlc3RvKSwgLXRhbSkKICAgICAgICB0bXAgPSBwLndpdGhf
:::bmFtZShwLnN0ZW0gKyAnLnNpbmlkMy5tNGEnKQogICAgICAgIHRtcC53cml0ZV9i
:::eXRlcyhieXRlcyhyZXN0bykpCiAgICAgICAgaWYgX3ZhbGlkYV9tNGEodG1wKToK
:::ICAgICAgICAgICAgb3MucmVwbGFjZSh0bXAsIHApCiAgICAgICAgICAgIHJldHVy
:::biBUcnVlCiAgICAgICAgdHJ5OgogICAgICAgICAgICB0bXAudW5saW5rKCkKICAg
:::ICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgICAgIHJl
:::dHVybiBGYWxzZQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4g
:::RmFsc2UKCgpkZWYgX2lkM19ieXRlc19jb21vX21wMyh0aXR1bG8sIGFydGlzdGEs
:::IGFsYnVtLCBmZWNoYSwgZHVyLCB1cmwsIHBvcnRhZGEpOgogICAgIiIidjIuMTY6
:::IHNlcmlhbGl6YSB1biB0YWcgSUQzdjIuNCBJREVOVElDTyBhbCBxdWUgbGxldmFu
:::IGxvcyBNUDMKICAgIChtaXNtb3MgZnJhbWVzIFRJVDIvVFBFMS9UUEUyL1RBTEIv
:::VERSQy9UTEVOL0NPTU0vQVBJQywgZW5jb2Rpbmc9MQogICAgVVRGLTE2IGNvbiBC
:::T00sIEFQSUMgY29uIG1pbWUgJ2ltYWdlL2pwZycsIHRpcG8gMyA9IENPVkVSX0ZS
:::T05UIHkKICAgIGRlc2MgJ2F0dGFjaGVkIHBpY3R1cmUnLCBKUEVHIHJlYWwpIHkg
:::ZGV2dWVsdmUgU09MTyBzdXMgYnl0ZXMKICAgIGV4YWN0b3MgKGNhYmVjZXJhIGRl
:::IDEwICsgcGF5bG9hZCksIGxpc3RvcyBwYXJhIGluY3J1c3RhciBlbiBlbAogICAg
:::Lm00YS4gU2luIGRhdG9zIHN1ZmljaWVudGVzIGRldnVlbHZlIE5vbmUuIiIiCiAg
:::ICBmcm9tIG11dGFnZW4uaWQzIGltcG9ydCAoQVBJQywgQ09NTSwgSUQzLCBUQUxC
:::LCBURFJDLCBUSVQyLCBUTEVOLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IFRQRTEsIFRQRTIpCiAgICB0cnk6CiAgICAgICAgdGFncyA9IElEMygpCiAgICAg
:::ICAgaWYgdGl0dWxvOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnVElUMicsIFtU
:::SVQyKGVuY29kaW5nPTEsIHRleHQ9W3RpdHVsb10pXSkKICAgICAgICBpZiBhcnRp
:::c3RhOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnVFBFMScsIFtUUEUxKGVuY29k
:::aW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgIHRhZ3Muc2V0YWxs
:::KCdUUEUyJywgW1RQRTIoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAg
:::ICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RBTEInLCBb
:::VEFMQihlbmNvZGluZz0xLCB0ZXh0PVthbGJ1bV0pXSkKICAgICAgICBpZiBmZWNo
:::YToKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGlu
:::Zz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAgICBpZiBkdXI6CiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUTEVOJywgW1RMRU4o
:::ZW5jb2Rpbmc9MCwgdGV4dD1bCiAgICAgICAgICAgICAgICAgICAgc3RyKGludChm
:::bG9hdChkdXIpICogMTAwMCkpXSldKQogICAgICAgICAgICBleGNlcHQgKFR5cGVF
:::cnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAg
:::aWYgdXJsOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVu
:::Y29kaW5nPTEsIGxhbmc9J2VuZycsIGRlc2M9JycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgdGV4dD1bdXJsXSldKQogICAgICAgIGRhdG9z
:::ID0gcG9ydGFkYQogICAgICAgIGlmIGRhdG9zIGFuZCBub3QgX2VzX2pwZyhkYXRv
:::cyk6CiAgICAgICAgICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQogICAgICAgIGlm
:::IGRhdG9zOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnQVBJQycsIFtBUElDKGVu
:::Y29kaW5nPTEsIG1pbWU9J2ltYWdlL2pwZycsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hlZCBwaWN0dXJl
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBkYXRhPWRh
:::dG9zKV0pCiAgICAgICAgaWYgbm90IGxpc3QodGFncy5rZXlzKCkpOgogICAgICAg
:::ICAgICByZXR1cm4gTm9uZQogICAgICAgIHRtcCA9IFBhdGgodGVtcGZpbGUuZ2V0
:::dGVtcGRpcigpKSAvICgKICAgICAgICAgICAgJ211c2lrYWxhbl9pZDNfJWQubXAz
:::JyAlIG9zLmdldHBpZCgpKQogICAgICAgIHRyeToKICAgICAgICAgICAgdGFncy5z
:::YXZlKHN0cih0bXApLCB2MT0wLCB2Ml92ZXJzaW9uPTQpCiAgICAgICAgICAgIGRh
:::dGEgPSB0bXAucmVhZF9ieXRlcygpCiAgICAgICAgICAgIGlmIGRhdGFbOjNdICE9
:::IGInSUQzJzoKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAg
:::IGIgPSBkYXRhWzY6MTBdICAgICAgICAgICMgdGFtYW5vIHN5bmNzYWZlICg3IGJp
:::dHMgcG9yIGJ5dGUpCiAgICAgICAgICAgIHRhbSA9ICgoKGJbMF0gJiAweDdGKSA8
:::PCAyMSkgfCAoKGJbMV0gJiAweDdGKSA8PCAxNCkKICAgICAgICAgICAgICAgICAg
:::IHwgKChiWzJdICYgMHg3RikgPDwgNykgfCAoYlszXSAmIDB4N0YpKQogICAgICAg
:::ICAgICBpZiB0YW0gPD0gMCBvciAxMCArIHRhbSA+IGxlbihkYXRhKToKICAgICAg
:::ICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIHJldHVybiBkYXRhWzox
:::MCArIHRhbV0KICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJy
:::b3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgIHJldHVybiBOb25lCgoKZGVmIF9hbnRlcG9uZXJfaWQzX200YShwLCBi
:::bG9xdWUpOgogICAgIiIidjIuMTY6IGFudGVwb25lIGFsIC5tNGEgbGEgY2FqYSAn
:::ZnJlZScgY29uIGVsIElEMyBkZW50cm8sCiAgICByZWFqdXN0YW5kbyBhbnRlcyBs
:::YXMgdGFibGFzIHN0Y28vY282NCAoK3RhbWFubyBkZSBsYSBjYWphKS4gRWwKICAg
:::IHJlc3VsdGFkbyBzZSB2YWxpZGEgKG11dGFnZW4gKyBkZW11eCBkZSBGRm1wZWcp
:::IEFOVEVTIGRlIHJlZW1wbGF6YXIKICAgIGVsIGFyY2hpdm86IHNpIGFsZ28gZmFs
:::bGEsIGVsIC5tNGEgcXVlZGEgY29tbyBlc3RhYmEgKGNvbiBzdXMKICAgIGF0b21v
:::cyBpbHN0KSB5IG51bmNhIHNlIHJvbXBlIGxhIGRlc2NhcmdhLiBUcnVlIHNpIHNl
:::IGVzY3JpYmlvLiIiIgogICAgaWYgbm90IGJsb3F1ZToKICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgIHRyeToKICAgICAgICBjYWphID0gKGxlbihibG9xdWUpICsgOCku
:::dG9fYnl0ZXMoNCwgJ2JpZycpICsgYidmcmVlJyArIGJsb3F1ZQogICAgICAgIGRh
:::dG9zID0gYnl0ZWFycmF5KHAucmVhZF9ieXRlcygpKQogICAgICAgIGlmIGxlbihk
:::YXRvcykgPCAzMiBvciBieXRlcyhkYXRvc1s0OjhdKSAhPSBiJ2Z0eXAnOgogICAg
:::ICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICBpZiBfcGFyY2hlYXJfb2Zmc2V0
:::c19tcDQoZGF0b3MsIDAsIGxlbihkYXRvcyksIGxlbihjYWphKSkgPD0gMDoKICAg
:::ICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgdG1wID0gcC53aXRoX25hbWUo
:::cC5zdGVtICsgJy5jb25pZDMubTRhJykKICAgICAgICB0cnk6CiAgICAgICAgICAg
:::IHRtcC53cml0ZV9ieXRlcyhieXRlcyhjYWphKSArIGJ5dGVzKGRhdG9zKSkKICAg
:::ICAgICAgICAgaWYgX3ZhbGlkYV9tNGEodG1wKToKICAgICAgICAgICAgICAgIG9z
:::LnJlcGxhY2UodG1wLCBwKQogICAgICAgICAgICAgICAgcmV0dXJuIFRydWUKICAg
:::ICAgICBmaW5hbGx5OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0
:::bXAudW5saW5rKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAg
:::ICAgICAgICBwYXNzCiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCiMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSBldGlxdWV0YXMKZGVmIF9hcnRpc3RhX2xpbXBpbyhpbmZvKToKICAgICIiIk5v
:::bWJyZSBkZWwgYXJ0aXN0YSBsZWdpYmxlIHBhcmEgcmVwcm9kdWN0b3Jlcy4KCiAg
:::ICBMb3MgY2FuYWxlcyBhdXRvbWF0aWNvcyBkZSBtdXNpY2EgZGUgWW91VHViZSBz
:::ZSBsbGFtYW4gJ1ggLSBUb3BpYyc7CiAgICBlc2Ugc3VmaWpvIHNvYnJhIGN1YW5k
:::byBzZSB2ZSBlbiBsYSBwYW50YWxsYSBkZSB1biByZXByb2R1Y3Rvci4iIiIKICAg
:::IGEgPSAoaW5mby5nZXQoJ2FydGlzdCcpIG9yIGluZm8uZ2V0KCdjcmVhdG9yJykK
:::ICAgICAgICAgb3IgaW5mby5nZXQoJ3VwbG9hZGVyJykgb3IgaW5mby5nZXQoJ2No
:::YW5uZWwnKSBvciAnJykKICAgIGEgPSBzdHIoYSkuc3RyaXAoKQogICAgYSA9IHJl
:::LnN1YihyJ1xzKi1ccypUb3BpY1xzKiQnLCAnJywgYSwgZmxhZ3M9cmUuSSkuc3Ry
:::aXAoKQogICAgcmV0dXJuIGEKCgpkZWYgX2FsYnVtX2RlKGluZm8pOgogICAgIiIi
:::QWxidW0gcGFyYSBlbCBhcmNoaXZvIGZpbmFsLgoKICAgIHl0LWRscCBzb2xvIGVz
:::Y3JpYmUgYWxidW0gc2kgZWwgcHJvcGlvIHZpZGVvIGxvIHRyYWUgKGNhc2kgbnVu
:::Y2EpOgogICAgcG9yIGVzbyBsb3MgcmVwcm9kdWN0b3JlcyBtb3N0cmFiYW4gJ2Fs
:::YnVtIGRlc2Nvbm9jaWRvJy4gT3JkZW4gZGUKICAgIHByZWZlcmVuY2lhOiBhbGJ1
:::bSByZWFsIC0+IG5vbWJyZSBkZSBsYSBwbGF5bGlzdCAtPiBhcnRpc3RhLiIiIgog
:::ICAgZm9yIGNsYXZlIGluICgnYWxidW0nLCAncGxheWxpc3RfdGl0bGUnKToKICAg
:::ICAgICB2ID0gc3RyKGluZm8uZ2V0KGNsYXZlKSBvciAnJykuc3RyaXAoKQogICAg
:::ICAgIGlmIHY6CiAgICAgICAgICAgIHJldHVybiB2CiAgICByZXR1cm4gX2FydGlz
:::dGFfbGltcGlvKGluZm8pIG9yICdZb3VUdWJlJwoKCmRlZiBhcGxpY2FyX3RhZ3Mo
:::aW5mbywgYXJjaGl2bywgbG9nPU5vbmUsIGNhcmF0dWxhPU5vbmUpOgogICAgIiIi
:::RXNjcmliZSBjb24gbXV0YWdlbiBsYXMgZXRpcXVldGFzIGRlbCBhcmNoaXZvIGZp
:::bmFsLgoKICAgIEdhcmFudGl6YSBxdWUgVE9ET1MgbG9zIHJlcHJvZHVjdG9yZXMg
:::bXVlc3RyZW4gYXJ0aXN0YSB5IGFsYnVtLAogICAgYXVucXVlIEZGbXBlZ01ldGFk
:::YXRhIGRlIHl0LWRscCBubyBsb3MgaGF5YSBlc2NyaXRvLiBDYWRhIGZvcm1hdG8K
:::ICAgIGNvbiBTVSBmb3JtYSBlc3RhbmRhcjoKICAgICAgwrcgTVAzOiBJRDN2Mi40
:::IGNvbiB0ZXh0b3MgVVRGLTE2IChlbmNvZGluZz0xKSB5IEFQSUMobWltZQogICAg
:::ICAgICdpbWFnZS9qcGcnLCB0aXBvIDMsIGRlc2MgJ2F0dGFjaGVkIHBpY3R1cmUn
:::KSwgY2FsY2FkbyBkZWwKICAgICAgICBNUDMgZGUgcmVmZXJlbmNpYSBxdWUgZWwg
:::cmVwcm9kdWN0b3IgZGVsIHVzdWFyaW8gbXVlc3RyYQogICAgICAgIGJpZW4uIEVs
:::IHBhc2UgYW50aWd1byB1c2FiYSBlbmNvZGluZz0zIChVVEYtOCkgZGVudHJvIGRl
:::IHVuCiAgICAgICAgdGFnIHYyLjM6IGZ1ZXJhIGRlIGVzcGVjaWZpY2FjaW9uLCB5
:::IGxvcyByZXByb2R1Y3RvcmVzCiAgICAgICAgYmFyYXRvcyBkZXNjYXJ0YWJhbiBs
:::YSBldGlxdWV0YSBFTlRFUkEgKG5pIGFydGlzdGEsIG5pCiAgICAgICAgYWxidW0s
:::IG5pIHBvcnRhZGEpLgogICAgICDCtyBNNEE6IGF0b21vcyBNUDQgZXN0YW5kYXIg
:::KMKpbmFtL8KpQVJUL2FBUlQvwqlhbGIvwqlkYXkvwqljbXQpIHkKICAgICAgICBj
:::b3ZyIGVuIEpQRUcsIGNvbW8gaVR1bmVzOyBhZGVtYXMgKHYyLjgpIGVsIGF0b21v
:::IG1vb3YgcXVlZGEKICAgICAgICBBTCBQUklOQ0lQSU8gZGVsIGFyY2hpdm8gKGZh
:::c3RzdGFydCk6IGZmbXBlZyBsbyBlc2NyaWJlIGFsCiAgICAgICAgZmluYWwgeSBs
:::b3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9zIHNvbG8gZXNjYW5lYW4gbGEgY2FiZWNl
:::cmEsCiAgICAgICAgcG9yIGVzbyBtb3N0cmFiYW4gJ3Vua25vd24nIGF1bnF1ZSBs
:::YXMgZXRpcXVldGFzIGVzdHV2aWVyYW4uCiAgICAgICAgWSBkZXNkZSBsYSB2Mi4x
:::NiBUQU1CSUVOIGVsIG1pc21vIHRhZyBJRDN2Mi40IHF1ZSBsbGV2YW4gbG9zCiAg
:::ICAgICAgTVAzICh0ZXh0b3MgVVRGLTE2IGNvbiBCT00gKyBBUElDIEpQRUcpIGRl
:::bnRybyBkZSB1bmEgY2FqYQogICAgICAgICdmcmVlJyBkZWxhbnRlIGRlIHRvZG8g
:::KGZyZWUgLT4gZnR5cCAtPiBtb292IC0+IG1kYXQpLCBjb24gbG9zCiAgICAgICAg
:::b2Zmc2V0cyBzdGNvL2NvNjQgcmVhanVzdGFkb3M6IGVsIFNoZW5qdSBpZ25vcmEg
:::bG9zIGF0b21vcyBNUDQKICAgICAgICBwZXJvIGxlZSBlbCBJRDMgY29tbyBlbiBs
:::b3MgTVAzIHF1ZSBzaSBtdWVzdHJhLiBMYSBjYWphIHNlCiAgICAgICAgdmFsaWRh
:::IChtdXRhZ2VuICsgZGVtdXggZGUgRkZtcGVnKSBhbnRlcyBkZSByZWVtcGxhemFy
:::OyBzaQogICAgICAgIGFsZ28gZmFsbGEgZWwgYXJjaGl2byBxdWVkYSBzb2xvIGNv
:::biBsb3MgYXRvbW9zIGlsc3QuCiAgICAgIMK3IFdBVjogSUQzIGRlbnRybyBkZWwg
:::UklGRiAobXV0YWdlbi53YXZlKSwgaWd1YWwgcXVlIGVsIE1QMywKICAgICAgICBt
:::YXMgQVBJQyBjb24gbGEgY2FyYXR1bGEgKG51ZXZvIGVuIHYyLjcpLgogICAgICDC
:::tyBGTEFDOiBWb3JiaXMgY29tbWVudHMgKyBQaWN0dXJlIGVuIEpQRUcuCiAgICAg
:::IMK3IFdNQTogQVNGIFRpdGxlL0F1dGhvci9XTS9BbGJ1bVRpdGxlL1dNL0F1dGhv
:::clVSTCArIFdNL1BpY3R1cmUuCiAgICAgIMK3IGxhIGNhcmF0dWxhIFNJRU1QUkUg
:::YWNhYmEgZW4gSlBFRyB5IHNlIGVzY3JpYmUgQVFVSSBjb24KICAgICAgICBtdXRh
:::Z2VuOiBkZXNkZSB2Mi43IEVtYmVkVGh1bWJuYWlsIHlhIG5vIHRvY2EgbGEgY2Fy
:::YXR1bGEKICAgICAgICAoc3UgbWV0b2RvIGNhbWJpYSBlbnRyZSB2ZXJzaW9uZXMg
:::ZGUgeXQtZGxwIHkgYWxndW5hCiAgICAgICAgY29udmVyc2lvbiBzdXlhIGRlamFi
:::YSBQTkcvV2ViUCBxdWUgbG9zIHJlcHJvZHVjdG9yZXMKICAgICAgICBiYXJhdG9z
:::IG5vIGxlZW4pOwogICAgICDCtyBlbCBjb21lbnRhcmlvIGd1YXJkYSBsYSBVUkwg
:::ZGVsIHZpZGVvIChjb21vIGVsIHNjcmlwdCBhbnRpZ3VvKS4KICAgIGBjYXJhdHVs
:::YWAgc29uIGxvcyBieXRlcyBkZSBsYSBtaW5pYXR1cmEgZGVzY2FyZ2FkYSAob3Bj
:::aW9uYWwpLiIiIgogICAgdHJ5OgogICAgICAgIHAgPSBQYXRoKGFyY2hpdm8pCiAg
:::ICAgICAgaWYgbm90IHAuZXhpc3RzKCk6CiAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgIGFydGlzdGEgPSBfYXJ0aXN0YV9saW1waW8oaW5mbykKICAgICAgICBhbGJ1
:::bSA9IF9hbGJ1bV9kZShpbmZvKQogICAgICAgIHRpdHVsbyA9IHN0cihpbmZvLmdl
:::dCgndHJhY2snKSBvciBpbmZvLmdldCgndGl0bGUnKSBvciAnJykuc3RyaXAoKQog
:::ICAgICAgIGZlY2hhID0gc3RyKGluZm8uZ2V0KCdyZWxlYXNlX3llYXInKSBvciAn
:::JykKICAgICAgICBpZiBub3QgZmVjaGE6CiAgICAgICAgICAgIGZlY2hhID0gc3Ry
:::KGluZm8uZ2V0KCd1cGxvYWRfZGF0ZScpIG9yICcnKQogICAgICAgICAgICBpZiBs
:::ZW4oZmVjaGEpID09IDggYW5kIGZlY2hhLmlzZGlnaXQoKToKICAgICAgICAgICAg
:::ICAgIGZlY2hhID0gZmVjaGFbOjRdCiAgICAgICAgdXJsID0gc3RyKGluZm8uZ2V0
:::KCd3ZWJwYWdlX3VybCcpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgaWYgY2FyYXR1
:::bGEgYW5kIG5vdCBfZXNfanBnKGNhcmF0dWxhKToKICAgICAgICAgICAgY2FyYXR1
:::bGEgPSBfYV9qcGcoY2FyYXR1bGEpCiAgICAgICAgZXh0ID0gcC5zdWZmaXgubG93
:::ZXIoKQogICAgICAgIGlmIGV4dCA9PSAnLm00YSc6CiAgICAgICAgICAgICMgdjIu
:::MTY6IHNpIGVsIGFyY2hpdm8geWEgbGxldmEgbGEgY2FqYSBmcmVlKElEMykgZGUg
:::dW5hCiAgICAgICAgICAgICMgZXRpcXVldGFkYSBhbnRlcmlvciwgc2UgcXVpdGEg
:::cHJpbWVybyAocmVzdGF1cmFuZG8gb2Zmc2V0cykKICAgICAgICAgICAgIyBwYXJh
:::IG5vIGFjdW11bGFyIGNhamFzIGFsIHJlZXRpcXVldGFyLgogICAgICAgICAgICBf
:::cXVpdGFyX2ZyZWVfaWQzKHApCiAgICAgICAgICAgICMgdjIuODogQU5URVMgZGUg
:::ZXRpcXVldGFyLCBtb292ICh0aXR1bG8vYXJ0aXN0YS9hbGJ1bS9jb3ZyKQogICAg
:::ICAgICAgICAjIGFsIHByaW5jaXBpbyBkZWwgYXJjaGl2bzsgbXV0YWdlbiBjb25z
:::ZXJ2YSBlc2Ugb3JkZW4uCiAgICAgICAgICAgIGlmIF9tb292X2FsX3ByaW5jaXBp
:::byhwKSBhbmQgbG9nOgogICAgICAgICAgICAgICAgbG9nKCdNNEEgcmVvcmRlbmFk
:::bzogZXRpcXVldGFzIGFsIGluaWNpbyAoZmFzdHN0YXJ0LCAnCiAgICAgICAgICAg
:::ICAgICAgICAgJ2NvbW8gaVR1bmVzKScsICdncmlzJykKICAgICAgICAgICAgZnJv
:::bSBtdXRhZ2VuLm1wNCBpbXBvcnQgTVA0LCBNUDRDb3ZlcgogICAgICAgICAgICBt
:::ID0gTVA0KHN0cihwKSkKICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAg
:::ICAgICAgbVsnXHhhOW5hbSddID0gW3RpdHVsb10KICAgICAgICAgICAgaWYgYXJ0
:::aXN0YToKICAgICAgICAgICAgICAgIG1bJ1x4YTlBUlQnXSA9IFthcnRpc3RhXQog
:::ICAgICAgICAgICAgICAgbVsnYUFSVCddID0gW2FydGlzdGFdCiAgICAgICAgICAg
:::IGlmIGFsYnVtOgogICAgICAgICAgICAgICAgbVsnXHhhOWFsYiddID0gW2FsYnVt
:::XQogICAgICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIG1bJ1x4YTlk
:::YXknXSA9IFtmZWNoYV0KICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAgICAg
:::ICAgbVsnXHhhOWNtdCddID0gW3VybF0KICAgICAgICAgICAgIyAtLSBjYXJhdHVs
:::YTogZGVzZGUgdjIuNyBsYSBlc2NyaWJlIFNJRU1QUkUgZXN0ZSBwYXNlIGNvbgog
:::ICAgICAgICAgICAjICAgIG11dGFnZW4gKEVtYmVkVGh1bWJuYWlsIHlhIG5vIHBh
:::cnRpY2lwYSkuIEF0b21vCiAgICAgICAgICAgICMgICAgZXN0YW5kYXIgJ2NvdnIn
:::IChzaW4gZWwgcHJlZmlqbyAoYykpOyBlbiBtdXRhZ2VuCiAgICAgICAgICAgICMg
:::ICAgbW9kZXJubyBlc2NyaWJpciAnXHhhOWNvdnInIGxhbnphIFR5cGVFcnJvci4K
:::ICAgICAgICAgICAgdmllamFzID0gbS5nZXQoJ2NvdnInKSBvciBtLmdldCgnXHhh
:::OWNvdnInKSBvciBbXQogICAgICAgICAgICBwb3J0YWRhX2ZpbmFsID0gTm9uZQog
:::ICAgICAgICAgICBpZiBub3QgdmllamFzOgogICAgICAgICAgICAgICAgaWYgY2Fy
:::YXR1bGE6CiAgICAgICAgICAgICAgICAgICAgbVsnY292ciddID0gW01QNENvdmVy
:::KGNhcmF0dWxhLCBNUDRDb3Zlci5GT1JNQVRfSlBFRyldCiAgICAgICAgICAgICAg
:::ICAgICAgcG9ydGFkYV9maW5hbCA9IGNhcmF0dWxhCiAgICAgICAgICAgIGVsaWYg
:::YWxsKGMuaW1hZ2Vmb3JtYXQgIT0gTVA0Q292ZXIuRk9STUFUX0pQRUcKICAgICAg
:::ICAgICAgICAgICAgICAgZm9yIGMgaW4gdmllamFzKToKICAgICAgICAgICAgICAg
:::IG51ZXZhID0gX2FfanBnKGJ5dGVzKHZpZWphc1swXSkpIG9yIGNhcmF0dWxhCiAg
:::ICAgICAgICAgICAgICBpZiBudWV2YToKICAgICAgICAgICAgICAgICAgICBtWydj
:::b3ZyJ10gPSBbTVA0Q292ZXIobnVldmEsIE1QNENvdmVyLkZPUk1BVF9KUEVHKV0K
:::ICAgICAgICAgICAgICAgICAgICBtLnBvcCgnXHhhOWNvdnInLCBOb25lKQogICAg
:::ICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBudWV2YQogICAgICAgICAg
:::ICBlbGlmIG0uZ2V0KCdceGE5Y292cicpOgogICAgICAgICAgICAgICAgbVsnY292
:::ciddID0gdmllamFzCiAgICAgICAgICAgICAgICBtLnBvcCgnXHhhOWNvdnInLCBO
:::b25lKQogICAgICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9IGJ5dGVzKHZpZWph
:::c1swXSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHBvcnRhZGFf
:::ZmluYWwgPSBieXRlcyh2aWVqYXNbMF0pCiAgICAgICAgICAgIG0uc2F2ZSgpCiAg
:::ICAgICAgICAgICMgLS0gdjIuMTY6IGVsIFNoZW5qdSBpZ25vcmEgbG9zIGF0b21v
:::cyBpbHN0IGRlbCBNNEEgKHByb2JhZG8KICAgICAgICAgICAgIyAgICBlbiB2Mi43
:::IGNvbiBpbHN0IGNvcnJlY3RvcyB5IGVuIHYyLjggY29uIGZhc3RzdGFydCkgcGVy
:::bwogICAgICAgICAgICAjICAgIGxlZSBlbCBJRDMgZGUgbG9zIE1QMy4gU2UgZ3Vh
:::cmRhbiBsb3MgZGF0b3MgRVhBQ1RPIGlndWFsCiAgICAgICAgICAgICMgICAgcXVl
:::IGVuIGVsIE1QMzogZWwgbWlzbW8gdGFnIElEM3YyLjQgKFVURi0xNiBjb24gQk9N
:::ICsKICAgICAgICAgICAgIyAgICBBUElDIEpQRUcpIGRlbnRybyBkZSB1bmEgY2Fq
:::YSAnZnJlZScgZGVsYW50ZSBkZWwgYXJjaGl2bwogICAgICAgICAgICAjICAgIChm
:::cmVlIC0+IGZ0eXAgLT4gbW9vdiAtPiBtZGF0KSwgY29uIGxvcyBvZmZzZXRzCiAg
:::ICAgICAgICAgICMgICAgc3Rjby9jbzY0IHJlYWp1c3RhZG9zLiBVbiBJRDMgY3J1
:::ZG8gYW50ZXMgZGUgZnR5cCBkYWJhCiAgICAgICAgICAgICMgICAgImVycm9yIiBl
:::biBlbCBmaXJtd2FyZTsgbGEgY2FqYSAnZnJlZScgZXMgMTAwJSBsZWdhbCB5CiAg
:::ICAgICAgICAgICMgICAgY3VhbHF1aWVyIHBhcnNlciBsYSBzYWx0YS4gU2kgbGEg
:::dmFsaWRhY2lvbiBmYWxsYSwgZWwKICAgICAgICAgICAgIyAgICBhcmNoaXZvIHF1
:::ZWRhIHNvbG8gY29uIGxvcyBhdG9tb3MgaWxzdDogbnVuY2Egc2Ugcm9tcGUuCiAg
:::ICAgICAgICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAg
:::IGJsb3F1ZSA9IF9pZDNfYnl0ZXNfY29tb19tcDModGl0dWxvLCBhcnRpc3RhLCBh
:::bGJ1bSwgZmVjaGEsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgZHVyLCB1cmwsIHBvcnRhZGFfZmluYWwpCiAgICAgICAgICAgIGlmIGJs
:::b3F1ZSBhbmQgX2FudGVwb25lcl9pZDNfbTRhKHAsIGJsb3F1ZSkgYW5kIGxvZzoK
:::ICAgICAgICAgICAgICAgIGxvZygnRXRpcXVldGFzIElEMyAobGFzIG1pc21hcyBk
:::ZWwgTVAzKSBhw7FhZGlkYXMgYWwgJwogICAgICAgICAgICAgICAgICAgICdpbmlj
:::aW8gZGVsIE00QScsICdncmlzJykKICAgICAgICBlbGlmIGV4dCA9PSAnLm1wMyc6
:::CiAgICAgICAgICAgICMgRm9ybWF0byBFWEFDVE8gZGVsIE1QMyBkZSByZWZlcmVu
:::Y2lhIChTbmFwdHViZSwgZXNjcml0byBwb3IKICAgICAgICAgICAgIyBGRm1wZWcv
:::TGF2ZikgcXVlIGVsIHJlcHJvZHVjdG9yIGRlbCB1c3VhcmlvIFNJIG11ZXN0cmE6
:::CiAgICAgICAgICAgICMgICBJRDN2Mi40LjAgKyBUSVQyL1RQRTEvVEFMQi9BUElD
:::IGVuIGVuY29kaW5nPTEgKFVURi0xNiBjb24KICAgICAgICAgICAgIyAgIEJPTSkg
:::KyBBUElDKG1pbWUgJ2ltYWdlL2pwZycsIHRpcG8gMyA9IENPVkVSX0ZST05ULCBk
:::ZXNjCiAgICAgICAgICAgICMgICAnYXR0YWNoZWQgcGljdHVyZScsIEpQRUcgcmVh
:::bCkuIEVsIHBhc2UgYW50ZXJpb3IgZXNjcmliaWEKICAgICAgICAgICAgIyAgIGVu
:::Y29kaW5nPTMgKFVURi04KSBkZW50cm8gZGUgdW4gdGFnIHYyLjM6IGZ1ZXJhIGRl
:::CiAgICAgICAgICAgICMgICBlc3BlY2lmaWNhY2lvbiwgeSBsb3MgcmVwcm9kdWN0
:::b3JlcyBiYXJhdG9zIGRlc2NhcnRhYmFuCiAgICAgICAgICAgICMgICBsYSBldGlx
:::dWV0YSBlbnRlcmEgKG5pIGFydGlzdGEsIG5pIGFsYnVtLCBuaSBwb3J0YWRhKS4K
:::ICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmlkMyBpbXBvcnQgKEFQSUMsIENPTU0s
:::IElEMywgVEFMQiwgVERSQywgVElUMiwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIFRMRU4sIFRQRTEsIFRQRTIpCiAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgIHRhZ3MgPSBJRDMoc3RyKHApKQogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgdGFncyA9IElEMygpCiAg
:::ICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxs
:::KCdUSVQyJywgW1RJVDIoZW5jb2Rpbmc9MSwgdGV4dD1bdGl0dWxvXSldKQogICAg
:::ICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwo
:::J1RQRTEnLCBbVFBFMShlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAg
:::ICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTInLCBbVFBFMihlbmNvZGluZz0x
:::LCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAg
:::ICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUQUxCJywgW1RBTEIoZW5jb2Rpbmc9MSwg
:::dGV4dD1bYWxidW1dKV0pCiAgICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAg
:::ICAgICAgdGFncy5zZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0
:::PVtmZWNoYV0pXSkKICAgICAgICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9u
:::JykKICAgICAgICAgICAgaWYgZHVyOgogICAgICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rp
:::bmc9MCwgdGV4dD1bCiAgICAgICAgICAgICAgICAgICAgICAgIHN0cihpbnQoZmxv
:::YXQoZHVyKSAqIDEwMDApKV0pXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCAoVHlw
:::ZUVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAgICAgICBwYXNzCiAg
:::ICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdD
:::T01NJywgW0NPTU0oZW5jb2Rpbmc9MSwgbGFuZz0nZW5nJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVzYz0nJywgdGV4dD1bdXJs
:::XSldKQogICAgICAgICAgICAjIFBvcnRhZGE6IG1pc21hcyBjb25zdGFudGVzIGRl
:::bCBhcmNoaXZvIGRlIHJlZmVyZW5jaWEuCiAgICAgICAgICAgICMgQnl0ZXM6IGBj
:::YXJhdHVsYWAgbywgc2kgRW1iZWRUaHVtYm5haWwgeWEgaW5jcnVzdG8gYWxnbywK
:::ICAgICAgICAgICAgIyBsb3MgZGF0b3MgZGVsIEFQSUMgZXhpc3RlbnRlOyBzaWVt
:::cHJlIGFjYWJhbW9zIGVuIEpQRUcuCiAgICAgICAgICAgIGRhdG9zID0gY2FyYXR1
:::bGEKICAgICAgICAgICAgaWYgbm90IGRhdG9zOgogICAgICAgICAgICAgICAgYXBp
:::Y3MgPSB0YWdzLmdldGFsbCgnQVBJQycpCiAgICAgICAgICAgICAgICBpZiBhcGlj
:::czoKICAgICAgICAgICAgICAgICAgICBkYXRvcyA9IGFwaWNzWzBdLmRhdGEKICAg
:::ICAgICAgICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9zKToKICAgICAg
:::ICAgICAgICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQogICAgICAgICAgICBpZiBk
:::YXRvczoKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMo
:::ZW5jb2Rpbmc9MSwgbWltZT0naW1hZ2UvanBnJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hlZCBw
:::aWN0dXJlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgZGF0YT1kYXRvcyldKQogICAgICAgICAgICAjIHYyLjQgKyBVVEYtMTY6IGxh
:::IG1pc21hIGNvbWJpbmFjaW9uIGRlbCBhcmNoaXZvIGRlCiAgICAgICAgICAgICMg
:::cmVmZXJlbmNpYSAoSUQzdjIuNC4wIGVzY3JpdG8gcG9yIExhdmY2MC4zLjEwMCku
:::CiAgICAgICAgICAgIHRhZ3Muc2F2ZShzdHIocCksIHYyX3ZlcnNpb249NCkKICAg
:::ICAgICBlbGlmIGV4dCA9PSAnLndhdic6CiAgICAgICAgICAgIGZyb20gbXV0YWdl
:::bi5pZDMgaW1wb3J0IChBUElDLCBDT01NLCBURFJDLCBUSVQyLCBUTEVOLCBUUEUx
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgVFBFMiwgVEFM
:::QikKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLndhdmUgaW1wb3J0IFdBVkUKICAg
:::ICAgICAgICAgdyA9IFdBVkUoc3RyKHApKQogICAgICAgICAgICBpZiB3LnRhZ3Mg
:::aXMgTm9uZToKICAgICAgICAgICAgICAgIHcuYWRkX3RhZ3MoKQogICAgICAgICAg
:::ICAjIGVuY29kaW5nPTEgKFVURi0xNiksIG1pc21hIHJlZ2xhIHF1ZSBlbiBNUDM6
:::IGxvcwogICAgICAgICAgICAjIHJlcHJvZHVjdG9yZXMgYmFyYXRvcyBubyBwYXJz
:::ZWFuIGZyYW1lcyBVVEYtOC4KICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAg
:::ICAgICAgICAgdy50YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVuY29kaW5nPTEs
:::IHRleHQ9W3RpdHVsb10pXSkKICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAg
:::ICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShlbmNvZGluZz0x
:::LCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICAgICAgdy50YWdzLnNldGFs
:::bCgnVFBFMicsIFtUUEUyKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAg
:::ICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFs
:::bCgnVEFMQicsIFtUQUxCKGVuY29kaW5nPTEsIHRleHQ9W2FsYnVtXSldKQogICAg
:::ICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwo
:::J1REUkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAg
:::ICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAgaWYg
:::ZHVyOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHcu
:::dGFncy5zZXRhbGwoJ1RMRU4nLCBbVExFTihlbmNvZGluZz0wLCB0ZXh0PVsKICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RyKGludChmbG9hdChkdXIpICogMTAwMCkp
:::XSldKQogICAgICAgICAgICAgICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJy
:::b3IpOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgaWYgdXJs
:::OgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVu
:::Y29kaW5nPTEsIGxhbmc9J2VuZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgZGVzYz0nJywgdGV4dD1bdXJsXSldKQogICAgICAg
:::ICAgICAjIHYyLjc6IGNhcmF0dWxhIGVuIGVsIElEMyBkZWwgV0FWIChtaXNtYXMg
:::Y29uc3RhbnRlcyBxdWUKICAgICAgICAgICAgIyBlbCBNUDMgZGUgcmVmZXJlbmNp
:::YSksIHBhcmEgbG9zIHJlcHJvZHVjdG9yZXMgcXVlIGxlZW4KICAgICAgICAgICAg
:::IyBlbCBjaHVuayAnaWQzICcgZGVudHJvIGRlbCBSSUZGLgogICAgICAgICAgICBk
:::YXRvcyA9IGNhcmF0dWxhCiAgICAgICAgICAgIGlmIG5vdCBkYXRvczoKICAgICAg
:::ICAgICAgICAgIGFwaWNzID0gdy50YWdzLmdldGFsbCgnQVBJQycpCiAgICAgICAg
:::ICAgICAgICBpZiBhcGljczoKICAgICAgICAgICAgICAgICAgICBkYXRvcyA9IGFw
:::aWNzWzBdLmRhdGEKICAgICAgICAgICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBn
:::KGRhdG9zKToKICAgICAgICAgICAgICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQog
:::ICAgICAgICAgICBpZiBkYXRvczoKICAgICAgICAgICAgICAgIHcudGFncy5zZXRh
:::bGwoJ0FQSUMnLCBbQVBJQyhlbmNvZGluZz0xLCBtaW1lPSdpbWFnZS9qcGcnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHR5cGU9
:::MywgZGVzYz0nYXR0YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgZGF0YT1kYXRvcyldKQogICAgICAgICAg
:::ICB3LnNhdmUoKQogICAgICAgIGVsaWYgZXh0ID09ICcuZmxhYyc6CiAgICAgICAg
:::ICAgIGZyb20gbXV0YWdlbi5mbGFjIGltcG9ydCBGTEFDLCBQaWN0dXJlCiAgICAg
:::ICAgICAgIGYgPSBGTEFDKHN0cihwKSkKICAgICAgICAgICAgaWYgdGl0dWxvOgog
:::ICAgICAgICAgICAgICAgZlsndGl0bGUnXSA9IFt0aXR1bG9dCiAgICAgICAgICAg
:::IGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICBmWydhcnRpc3QnXSA9IFthcnRp
:::c3RhXQogICAgICAgICAgICAgICAgZlsnYWxidW1hcnRpc3QnXSA9IFthcnRpc3Rh
:::XQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIGZbJ2FsYnVt
:::J10gPSBbYWxidW1dCiAgICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICAg
:::ICAgZlsnZGF0ZSddID0gW2ZlY2hhXQogICAgICAgICAgICBpZiB1cmw6CiAgICAg
:::ICAgICAgICAgICBmWydjb21tZW50J10gPSBbdXJsXQogICAgICAgICAgICBpZiBu
:::b3QgZi5waWN0dXJlczoKICAgICAgICAgICAgICAgIGlmIGNhcmF0dWxhOgogICAg
:::ICAgICAgICAgICAgICAgIHBpYyA9IFBpY3R1cmUoKQogICAgICAgICAgICAgICAg
:::ICAgIHBpYy5taW1lLCBwaWMudHlwZSwgcGljLmRlc2MgPSAnaW1hZ2UvanBlZycs
:::IDMsICdDb3ZlcicKICAgICAgICAgICAgICAgICAgICBwaWMuZGF0YSA9IGNhcmF0
:::dWxhCiAgICAgICAgICAgICAgICAgICAgZi5hZGRfcGljdHVyZShwaWMpCiAgICAg
:::ICAgICAgIGVsaWYgYWxsKHBpLm1pbWUgIT0gJ2ltYWdlL2pwZWcnIGZvciBwaSBp
:::biBmLnBpY3R1cmVzKToKICAgICAgICAgICAgICAgIG51ZXZhID0gX2FfanBnKGYu
:::cGljdHVyZXNbMF0uZGF0YSkgb3IgY2FyYXR1bGEKICAgICAgICAgICAgICAgIGlm
:::IG51ZXZhOgogICAgICAgICAgICAgICAgICAgIGZvciB2aWVqYSBpbiBsaXN0KGYu
:::cGljdHVyZXMpOgogICAgICAgICAgICAgICAgICAgICAgICBmLnJlbW92ZV9waWN0
:::dXJlKHZpZWphKQogICAgICAgICAgICAgICAgICAgIHBpYyA9IFBpY3R1cmUoKQog
:::ICAgICAgICAgICAgICAgICAgIHBpYy5taW1lLCBwaWMudHlwZSwgcGljLmRlc2Mg
:::PSAnaW1hZ2UvanBlZycsIDMsICdDb3ZlcicKICAgICAgICAgICAgICAgICAgICBw
:::aWMuZGF0YSA9IG51ZXZhCiAgICAgICAgICAgICAgICAgICAgZi5hZGRfcGljdHVy
:::ZShwaWMpCiAgICAgICAgICAgIGYuc2F2ZSgpCiAgICAgICAgZWxpZiBleHQgPT0g
:::Jy53bWEnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4uYXNmIGltcG9ydCBBU0Ys
:::IEFTRkJ5dGVBcnJheUF0dHJpYnV0ZQogICAgICAgICAgICBhID0gQVNGKHN0cihw
:::KSkKICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgYVsnVGl0
:::bGUnXSA9IFt0aXR1bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAg
:::ICAgICAgICBhWydBdXRob3InXSA9IFthcnRpc3RhXQogICAgICAgICAgICAgICAg
:::YVsnV00vQWxidW1BcnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAgICAgICBpZiBh
:::bGJ1bToKICAgICAgICAgICAgICAgIGFbJ1dNL0FsYnVtVGl0bGUnXSA9IFthbGJ1
:::bV0KICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICBhWydXTS9Z
:::ZWFyJ10gPSBbZmVjaGFdCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAg
:::ICAgIGFbJ0Rlc2NyaXB0aW9uJ10gPSBbdXJsXQogICAgICAgICAgICAgICAgYVsn
:::V00vQXV0aG9yVVJMJ10gPSBbdXJsXQogICAgICAgICAgICBpZiBjYXJhdHVsYToK
:::ICAgICAgICAgICAgICAgIGFbJ1dNL1BpY3R1cmUnXSA9IFtBU0ZCeXRlQXJyYXlB
:::dHRyaWJ1dGUoCiAgICAgICAgICAgICAgICAgICAgX3dtX3BpY3R1cmUoY2FyYXR1
:::bGEsIHRpdHVsbyBvciAnQ292ZXInKSldCiAgICAgICAgICAgIGEuc2F2ZSgpCiAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgaWYgbG9nOgog
:::ICAgICAgICAgICBleHRyYSA9ICcgwrcgY2Fyw6F0dWxhIEpQRUcnIGlmIGNhcmF0
:::dWxhIGVsc2UgJycKICAgICAgICAgICAgbG9nKCdFdGlxdWV0YXMgZXNjcml0YXM6
:::IGFydGlzdGEgwqslc8K7IMK3IMOhbGJ1bSDCqyVzwrslcycKICAgICAgICAgICAg
:::ICAgICUgKGFydGlzdGEgb3IgJ+KAlCcsIGFsYnVtIG9yICfigJQnLCBleHRyYSks
:::ICdncmlzJykKICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAjIGxh
:::cyBldGlxdWV0YXMgbm8gc29uIGNyaXRpY2FzOiBudW5jYSBkZWJlbiByb21wZXIg
:::bGEgZGVzY2FyZ2EKICAgICAgICBpZiBsb2c6CiAgICAgICAgICAgIGxvZygnTm8g
:::c2UgcHVkaWVyb24gZXNjcmliaXIgdG9kYXMgbGFzIGV0aXF1ZXRhczogJXMnICUg
:::ZSwKICAgICAgICAgICAgICAgICdhdmlzbycpCgoKIyAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::IGRlc2NhcmdhcwpkZWYgZGVzY2FyZ2FyX2F1ZGlvKHVybCwgbm9tYnJlX2ZtdCwg
:::Y2FsaWRhZCwgZGVzdGlubywgZW1iZWJlciwgY29sYSk6CiAgICAiIiJBQUMgKC5t
:::NGEpIC8gTVAzIC8gRkxBQyAvIFdBViB2w61hIHBvc3Rwcm9jZXNhZG9yZXMgZGUg
:::eXQtZGxwLgogICAgCiAgICB2Mi4xNzogU2VsZWNjacOzbiBlc3RyaWN0YSBkZSBj
:::YWxpZGFkLiBTZSBpbnRlbnRhIGRlc2NhcmdhciBjb24gZWwgYml0cmF0ZQogICAg
:::ZXhhY3RvIHBlZGlkbyAoYmVzdGF1ZGlvW2Ficj49WF0pLCBjb24gZmFsbGJhY2sg
:::cHJvZ3Jlc2l2byBzaSBubyBlc3TDoQogICAgZGlzcG9uaWJsZSwgeSB2ZXJpZmlj
:::YWNpw7NuIGZpbmFsIGNvbiBmZnByb2JlIHBhcmEgZ2FyYW50aXphciBsYSBjYWxp
:::ZGFkLgogICAgCiAgICB5dC1kbHAgU09MTyBiYWphLCBjb252aWVydGUgeSBlc2Ny
:::aWJlIGxvcyBtZXRhZGF0b3MgZGUgdGV4dG8KICAgIChGRm1wZWdNZXRhZGF0YSku
:::IExhIGNhcsOhdHVsYSBOTyBsYSBpbmNydXN0YSBFbWJlZFRodW1ibmFpbDogZGVz
:::ZGUKICAgIHYyLjcgbGEgZXNjcmliZSBhcGxpY2FyX3RhZ3MgY29uIG11dGFnZW4g
:::KGNvdnIgZW4gbTRhLCBBUElDIGVuCiAgICBtcDMvd2F2LCBQaWN0dXJlIGVuIGZs
:::YWMpLCBzaWVtcHJlIGVuIEpQRUcgeSBjb24gbGEgZXN0cnVjdHVyYQogICAgZXhh
:::Y3RhIHF1ZSBsZWVuIGxvcyByZXByb2R1Y3RvcmVzLiBBc8OtIGVsIHJlc3VsdGFk
:::byBubyBkZXBlbmRlIGRlCiAgICBsb3MgbcOpdG9kb3MgaW50ZXJub3MgZGUgRW1i
:::ZWRUaHVtYm5haWwsIHF1ZSBjYW1iaWFuIGVudHJlCiAgICB2ZXJzaW9uZXMgZGUg
:::eXQtZGxwIChhbnRlcyBjb252ZXJ0w61hIGxhIHBvcnRhZGEgYSBQTkcsIHkgc3UK
:::ICAgIG3DqXRvZG8gZmZtcGVnIGFkanVudGEgbGEgaW1hZ2VuIGNvbW8gc3RyZWFt
:::IGRlIHbDrWRlbykuIiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAg
:::ICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIGZtdCA9IEZPUk1BVE9TW25v
:::bWJyZV9mbXRdCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAgICAjIHYyLjM6
:::IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgY2FycGV0YS5ta2Rpcihw
:::YXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBjb2RlYyA9IGZtdFsnZXh0
:::J10KICAgIGNvbl9wb3J0YWRhID0gZW1iZWJlciBhbmQgbm9tYnJlX2ZtdCBpbiAo
:::J0FBQycsICdNUDMnLCAnRkxBQycsICdXQVYnKQogICAgY29uX3RhZ3MgPSBlbWJl
:::YmVyCiAgICAKICAgICMgUGFyc2VhciBjYWxpZGFkIChlajogIjEyOGsiIC0+IDEy
:::OCkKICAgIGNhbGlkYWRfa2JwcyA9IGludChyZS5zdWIocidbXjAtOV0nLCAnJywg
:::c3RyKGNhbGlkYWQpKSkgaWYgY2FsaWRhZCBhbmQgY2FsaWRhZCAhPSAnMCcgZWxz
:::ZSAwCiAgICAKICAgICMgUGFyYSBmb3JtYXRvcyBzaW4gcMOpcmRpZGEsIHVzYXIg
:::c2VsZWN0b3Igc2ltcGxlCiAgICBpZiBub21icmVfZm10IGluICgnRkxBQycsICdX
:::QVYnKSBvciBjYWxpZGFkX2ticHMgPT0gMDoKICAgICAgICAjIFNpbiBww6lyZGlk
:::YTogc2VsZWN0b3Igc2ltcGxlLCBubyBoYXkgcmVpbnRlbnRvcyBkZSBjYWxpZGFk
:::CiAgICAgICAgbWF4X2ludGVudG9zID0gMQogICAgZWxzZToKICAgICAgICBtYXhf
:::aW50ZW50b3MgPSAzCiAgICAKICAgIHBwcyA9IFtdCiAgICBpZiBjb25fcG9ydGFk
:::YToKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ1RodW1ibmFpbHND
:::b252ZXJ0b3InLCAnZm9ybWF0JzogJ2pwZycsCiAgICAgICAgICAgICAgICAgICAg
:::J3doZW4nOiAnYmVmb3JlX2RsJ30pCiAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZG
:::bXBlZ0V4dHJhY3RBdWRpbycsICdwcmVmZXJyZWRjb2RlYyc6IGNvZGVjLAogICAg
:::ICAgICAgICAgICAgJ3ByZWZlcnJlZHF1YWxpdHknOiBjYWxpZGFkIG9yICcwJ30p
:::CiAgICBpZiBjb25fdGFnczoKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZG
:::bXBlZ01ldGFkYXRhJywgJ2FkZF9tZXRhZGF0YSc6IFRydWV9KQogICAgIyB2Mi43
:::OiBTSU4gRW1iZWRUaHVtYm5haWwuIExhIG1pbmlhdHVyYSAoZGVqYWRhIGVuIC5q
:::cGcganVudG8gYWwKICAgICMgYXJjaGl2byBwb3Igd3JpdGV0aHVtYm5haWwgKyBD
:::b252ZXJ0b3IpIGxhIGluY3J1c3RhIGFwbGljYXJfdGFncwogICAgIyBjb24gbXV0
:::YWdlbjogZXN0cnVjdHVyYSBnYXJhbnRpemFkYSBlbiB0b2RvcyBsb3MgZm9ybWF0
:::b3MgeSBzaW4KICAgICMgZGVwZW5kZXIgZGUgbG9zIG3DqXRvZG9zIGludGVybm9z
:::IGRlIHl0LWRscC4KICAgIAogICAgIyBJbnRlbnRhciBkZXNjYXJnYSBjb24gc2Vs
:::ZWNjacOzbiBlc3RyaWN0YQogICAgZm9yIGludGVudG8gaW4gcmFuZ2UobWF4X2lu
:::dGVudG9zKToKICAgICAgICAjIFNlbGVjdG9yIHByb2dyZXNpdm8gc2Vnw7puIGVs
:::IGludGVudG8gKHNvbG8gcGFyYSBmb3JtYXRvcyBjb24gYml0cmF0ZSkKICAgICAg
:::ICBpZiBub21icmVfZm10IGluICgnRkxBQycsICdXQVYnKSBvciBjYWxpZGFkX2ti
:::cHMgPT0gMDoKICAgICAgICAgICAgc2VsZWN0b3IgPSAnYmVzdGF1ZGlvL2Jlc3Qn
:::CiAgICAgICAgZWxzZToKICAgICAgICAgICAgc2VsZWN0b3IgPSBfc2VsZWN0b3Jf
:::Zm9ybWF0b19lc3RyaWN0byhub21icmVfZm10LCBjYWxpZGFkX2ticHMsIGVzX3dt
:::YT1GYWxzZSwgaW50ZW50bz1pbnRlbnRvKQogICAgICAgIAogICAgICAgIG8gPSBv
:::cHRzX2Jhc2UoY2FycGV0YSwgY29sYSkKICAgICAgICBvWydmb3JtYXQnXSA9IHNl
:::bGVjdG9yCiAgICAgICAgb1sncG9zdHByb2Nlc3NvcnMnXSA9IHBwcwogICAgICAg
:::IG9bJ3dyaXRldGh1bWJuYWlsJ10gPSBjb25fcG9ydGFkYQogICAgICAgIAogICAg
:::ICAgIGlmIGludGVudG8gPiAwOgogICAgICAgICAgICBsb2coZifihrsgUmVpbnRl
:::bnRhbmRvIGRlc2NhcmdhIChpbnRlbnRvIHtpbnRlbnRvICsgMX0ve21heF9pbnRl
:::bnRvc30pLi4uJywgJ2F2aXNvJykKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdp
:::dGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICBp
:::bmZvID0geWRsLmV4dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPVRydWUpCiAgICAg
:::ICAgICAgIGFyY2hpdm8gPSBhcmNoaXZvX2ZpbmFsKGluZm8sIGNhcnBldGEsIGNv
:::ZGVjKQogICAgICAgICAgICBjYXJhdHVsYSA9IF9taW5pYXR1cmFfYnl0ZXMoY2Fy
:::cGV0YSwgYXJjaGl2bykKICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgY29uX3Bv
:::cnRhZGE6CiAgICAgICAgICAgICAgICBsaW1waWFyX21pbmlhdHVyYXMoY2FycGV0
:::YSwgYXJjaGl2bykKICAgICAgICAgICAgaWYgYXJjaGl2bzoKICAgICAgICAgICAg
:::ICAgIGFwbGljYXJfdGFncyhpbmZvLCBhcmNoaXZvLCBsb2csIGNhcmF0dWxhKQog
:::ICAgICAgICAgICAKICAgICAgICAgICAgIyBWZXJpZmljYXIgY2FsaWRhZCByZWFs
:::IHNpIGVzIGZvcm1hdG8gY29uIGJpdHJhdGUKICAgICAgICAgICAgaWYgYXJjaGl2
:::byBhbmQgbm9tYnJlX2ZtdCBpbiAoJ0FBQycsICdNUDMnKSBhbmQgY2FsaWRhZF9r
:::YnBzID4gMDoKICAgICAgICAgICAgICAgIG9rLCBiaXRyYXRlX3JlYWwgPSBfdmVy
:::aWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYShhcmNoaXZvLCBjYWxpZGFkX2ticHMs
:::IGNvbGEpCiAgICAgICAgICAgICAgICBpZiBvazoKICAgICAgICAgICAgICAgICAg
:::ICBsb2coZifinJQgQ2FsaWRhZCB2ZXJpZmljYWRhOiB7Yml0cmF0ZV9yZWFsfSBr
:::YnBzIChwZWRpZG86IHtjYWxpZGFkX2ticHN9ayknLCAnb2snKQogICAgICAgICAg
:::ICAgICAgICAgIHJldHVybiBpbmZvLCBhcmNoaXZvCiAgICAgICAgICAgICAgICBl
:::bHNlOgogICAgICAgICAgICAgICAgICAgIGxvZyhmJ+KaoCBDYWxpZGFkIGluZmVy
:::aW9yOiB7Yml0cmF0ZV9yZWFsfSBrYnBzIHZzIHtjYWxpZGFkX2ticHN9ayBwZWRp
:::ZG9zJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICAjIEVsaW1pbmFyIGFy
:::Y2hpdm8gZGUgYmFqYSBjYWxpZGFkIHBhcmEgcmVpbnRlbnRhcgogICAgICAgICAg
:::ICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgYXJjaGl2
:::by5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFyY2hpdm8u
:::dW5saW5rKCkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgICAgICAgICAg
:::Y29udGludWUgICMgUmVpbnRlbnRhciBjb24gc2VsZWN0b3IgbcOhcyBwZXJtaXNp
:::dm8KICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHJldHVybiBpbmZv
:::LCBhcmNoaXZvCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAg
:::ICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKSBvciBfZXNfcmVzdHJpY2Np
:::b25fZWRhZChzdHIoZSkpOgogICAgICAgICAgICAgICAgcmFpc2UgICMgRXN0b3Mg
:::ZXJyb3JlcyBsb3MgbWFuZWphIGxhIGVzY2FsZXJhIHN1cGVyaW9yCiAgICAgICAg
:::ICAgIGlmIGludGVudG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAgICAgICAgICAg
:::ICAgIHJhaXNlCiAgICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2ludGVudG8gKyAx
:::fSBmYWxsw7M6IHtzdHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAgIAogICAgIyBT
:::aSBsbGVnYW1vcyBhcXXDrSwgZmFsbMOzIHRyYXMgdG9kb3MgbG9zIGludGVudG9z
:::CiAgICByYWlzZSBSdW50aW1lRXJyb3IoZidObyBzZSBwdWRvIGNvbnNlZ3VpciBs
:::YSBjYWxpZGFkIHtjYWxpZGFkX2ticHN9ayB0cmFzIHttYXhfaW50ZW50b3N9IGlu
:::dGVudG9zJykKCgpkZWYgZGVzY2FyZ2FyX3dtYSh1cmwsIGNhbGlkYWQsIGRlc3Rp
:::bm8sIGVtYmViZXIsIGNvbGEpOgogICAgIiIiV01BIDk2LzEyOCBrYnBzOiB5dC1k
:::bHAgbm8gc29wb3J0YSB3bWEsIGFzw60gcXVlIHNlIGJhamEgYSBXQVYgKGNvbgog
:::ICAgZXRpcXVldGFzKSB5IGx1ZWdvIEZGbXBlZyByZWNvZGlmaWNhIGEgd21hdjIg
:::ZGVudHJvIGRlbCAud21hIGZpbmFsLgogICAgTGEgY2Fyw6F0dWxhIChXTS9QaWN0
:::dXJlLCBlbiBKUEVHKSB5IGxhIFVSTCAoV00vQXV0aG9yVVJMKSBzZQogICAgaW5j
:::cnVzdGFuIGNvbiBtdXRhZ2VuLCBjb21vIGVuIGVsIHNjcmlwdCBhbnRpZ3VvLgog
:::ICAgCiAgICB2Mi4xNzogU2VsZWNjacOzbiBlc3RyaWN0YSBkZSBjYWxpZGFkIGVu
:::IGxhIGRlc2NhcmdhIGluaWNpYWwgKFdBVikKICAgIHkgdmVyaWZpY2FjacOzbiBk
:::ZWwgV01BIGZpbmFsLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAg
:::ICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBjYXJwZXRhID0gZGVzdGlu
:::byAgICAgICAgICAjIHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwog
:::ICAgdG1wID0gY2FycGV0YSAvICdfdG1wJwogICAgc2h1dGlsLnJtdHJlZSh0bXAs
:::IGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUs
:::IGV4aXN0X29rPVRydWUpCiAgICAKICAgICMgUGFyc2VhciBjYWxpZGFkIChlajog
:::IjEyOGsiIC0+IDEyOCkKICAgIGNhbGlkYWRfa2JwcyA9IGludChyZS5zdWIocidb
:::XjAtOV0nLCAnJywgc3RyKGNhbGlkYWQpKSkgaWYgY2FsaWRhZCBlbHNlIDAKICAg
:::IAogICAgcHBzID0gW3sna2V5JzogJ0ZGbXBlZ0V4dHJhY3RBdWRpbycsICdwcmVm
:::ZXJyZWRjb2RlYyc6ICd3YXYnLAogICAgICAgICAgICAncHJlZmVycmVkcXVhbGl0
:::eSc6ICcwJ31dCiAgICBpZiBlbWJlYmVyOgogICAgICAgIHBwcy5pbnNlcnQoMCwg
:::eydrZXknOiAnRkZtcGVnVGh1bWJuYWlsc0NvbnZlcnRvcicsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2Zvcm1hdCc6ICdqcGcnLCAnd2hlbic6ICdiZWZvcmVfZGwn
:::fSkKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ01ldGFkYXRhJywg
:::J2FkZF9tZXRhZGF0YSc6IFRydWV9KQogICAgCiAgICAjIEludGVudGFyIGRlc2Nh
:::cmdhIGNvbiBzZWxlY2Npw7NuIGVzdHJpY3RhIChtw6F4IDMgaW50ZW50b3MpCiAg
:::ICBtYXhfaW50ZW50b3MgPSAzIGlmIGNhbGlkYWRfa2JwcyA+IDAgZWxzZSAxCiAg
:::ICBpbmZvID0gTm9uZQogICAgd2F2ID0gTm9uZQogICAgZm9yIGludGVudG8gaW4g
:::cmFuZ2UobWF4X2ludGVudG9zKToKICAgICAgICAjIFNlbGVjdG9yIHByb2dyZXNp
:::dm8gc2Vnw7puIGVsIGludGVudG8gKHBhcmEgV0FWIGluaWNpYWwpCiAgICAgICAg
:::c2VsZWN0b3IgPSBfc2VsZWN0b3JfZm9ybWF0b19lc3RyaWN0bygnV01BJywgY2Fs
:::aWRhZF9rYnBzLCBlc193bWE9VHJ1ZSwgaW50ZW50bz1pbnRlbnRvKQogICAgICAg
:::IAogICAgICAgIG8gPSBvcHRzX2Jhc2UodG1wLCBjb2xhKQogICAgICAgIG9bJ2Zv
:::cm1hdCddID0gc2VsZWN0b3IKICAgICAgICBvWydwb3N0cHJvY2Vzc29ycyddID0g
:::cHBzCiAgICAgICAgb1snd3JpdGV0aHVtYm5haWwnXSA9IGVtYmViZXIKICAgICAg
:::ICAKICAgICAgICBpZiBpbnRlbnRvID4gMDoKICAgICAgICAgICAgbG9nKGYn4oa7
:::IFJlaW50ZW50YW5kbyBkZXNjYXJnYSBXQVYgKGludGVudG8ge2ludGVudG8gKyAx
:::fS97bWF4X2ludGVudG9zfSkuLi4nLCAnYXZpc28nKQogICAgICAgIHRyeToKICAg
:::ICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAg
:::ICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxvYWQ9
:::VHJ1ZSkKICAgICAgICAgICAgd2F2ID0gYXJjaGl2b19maW5hbChpbmZvLCB0bXAs
:::ICd3YXYnKQogICAgICAgICAgICBpZiB3YXY6CiAgICAgICAgICAgICAgICBicmVh
:::awogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgaWYg
:::X2VzX2Jsb3F1ZW9fYm90KHN0cihlKSkgb3IgX2VzX3Jlc3RyaWNjaW9uX2VkYWQo
:::c3RyKGUpKToKICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgIGlmIGlu
:::dGVudG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAgICAgICAgICAgICAgIHJhaXNl
:::CiAgICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2ludGVudG8gKyAxfSBmYWxsw7M6
:::IHtzdHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAgIAogICAgaWYgbm90IHdhdjoK
:::ICAgICAgICByYWlzZSBSdW50aW1lRXJyb3IoJ05vIHNlIGVuY29udHLDsyBlbCBX
:::QVYgaW50ZXJtZWRpby4nKQogICAgCiAgICBtZXRhID0gW10KICAgIGlmIGVtYmVi
:::ZXI6CiAgICAgICAgYXJ0aXN0YSA9IChpbmZvLmdldCgnYXJ0aXN0Jykgb3IgaW5m
:::by5nZXQoJ3VwbG9hZGVyJykKICAgICAgICAgICAgICAgICAgIG9yIGluZm8uZ2V0
:::KCdjaGFubmVsJykgb3IgJycpCiAgICAgICAgaWYgaW5mby5nZXQoJ3RpdGxlJyk6
:::CiAgICAgICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAndGl0bGU9JyArIHN0
:::cihpbmZvWyd0aXRsZSddKV0KICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAg
:::ICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2FydGlzdD0nICsgc3RyKGFydGlzdGEp
:::XQogICAgd21hID0gY2FycGV0YSAvIChsaW1waWFyX25vbWJyZShpbmZvLmdldCgn
:::dGl0bGUnKSBvciAnYXVkaW8nKSArICcud21hJykKICAgIGNtZCA9IFtzdHIoRkZN
:::UEVHKSwgJy15JywgJy1pJywgc3RyKHdhdiksICctdm4nLAogICAgICAgICAgICct
:::YzphJywgJ3dtYXYyJywgJy1iOmEnLCBmJ3tjYWxpZGFkfWsnXSArIG1ldGEgKyBb
:::c3RyKHdtYSldCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoCiAgICAgICAgY21k
:::LCBmJ0NvbnZpcnRpZW5kbyBhIFdNQSAod21hdjIgwrcge2NhbGlkYWR9IGticHMp
:::JywgY29sYSkKICAgIGlmIG5vdCBvazoKICAgICAgICByYWlzZSBSdW50aW1lRXJy
:::b3IoJ0ZGbXBlZyBubyBwdWRvIGNyZWFyIGVsIGFyY2hpdm8gV01BLicpCiAgICAK
:::ICAgICMgVmVyaWZpY2FyIGNhbGlkYWQgZGVsIFdNQSBmaW5hbAogICAgaWYgY2Fs
:::aWRhZF9rYnBzID4gMDoKICAgICAgICBva19jYWxpZGFkLCBiaXRyYXRlX3JlYWwg
:::PSBfdmVyaWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYSh3bWEsIGNhbGlkYWRfa2Jw
:::cywgY29sYSkKICAgICAgICBpZiBva19jYWxpZGFkOgogICAgICAgICAgICBsb2co
:::ZifinJQgQ2FsaWRhZCBXTUEgdmVyaWZpY2FkYToge2JpdHJhdGVfcmVhbH0ga2Jw
:::cyAocGVkaWRvOiB7Y2FsaWRhZF9rYnBzfWspJywgJ29rJykKICAgICAgICBlbHNl
:::OgogICAgICAgICAgICBsb2coZifimqAgQ2FsaWRhZCBXTUEgaW5mZXJpb3I6IHti
:::aXRyYXRlX3JlYWx9IGticHMgdnMge2NhbGlkYWRfa2Jwc31rIHBlZGlkb3MnLCAn
:::YXZpc28nKQogICAgCiAgICBjYXJhdHVsYSA9IE5vbmUKICAgIGlmIGVtYmViZXI6
:::CiAgICAgICAganBncyA9IHNvcnRlZCh0bXAuZ2xvYignKi5qcGcnKSwKICAgICAg
:::ICAgICAgICAgICAgICAgIGtleT1sYW1iZGEgcTogcS5zdGF0KCkuc3RfbXRpbWUs
:::IHJldmVyc2U9VHJ1ZSkKICAgICAgICBpZiBqcGdzOgogICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICBjYXJhdHVsYSA9IGpwZ3NbMF0ucmVhZF9ieXRlcygp
:::CiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgY2Fy
:::YXR1bGEgPSBOb25lCiAgICBhcGxpY2FyX3RhZ3MoaW5mbywgd21hLCBsb2csIGNh
:::cmF0dWxhKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1
:::ZSkKICAgIHJldHVybiBpbmZvLCB3bWEKCgpkZWYgbWV0YV9yaWZmX2luZm8oaW5m
:::byk6CiAgICAiIiJ2Mi43OiBhcmd1bWVudG9zIC1tZXRhZGF0YSBwYXJhIGxvcyB0
:::YWdzIFJJRkYgSU5GTyBkZWwgQVZJLgoKICAgIEZGbXBlZyBsb3MgbWFwZWEgYSBJ
:::TkFNICh0aXR1bG8pLCBJQVJUIChhcnRpc3RhKSwgSVBSRCAoYWxidW0pLAogICAg
:::SUNSRCAoZmVjaGEpIGUgSUNNVCAoY29tZW50YXJpbykgZGVudHJvIGRlbCBjaHVu
:::ayBMSVNUL0lORk8gZGVsCiAgICBSSUZGLCBxdWUgZXMgZG9uZGUgbG9zIHJlcHJv
:::ZHVjdG9yZXMgYnVzY2FuIGxvcyBkYXRvcyBkZSB1biBBVkkuIiIiCiAgICB0aXR1
:::bG8gPSBzdHIoaW5mby5nZXQoJ3RyYWNrJykgb3IgaW5mby5nZXQoJ3RpdGxlJykg
:::b3IgJycpLnN0cmlwKCkKICAgIGFydGlzdGEgPSBfYXJ0aXN0YV9saW1waW8oaW5m
:::bykKICAgIGFsYnVtID0gX2FsYnVtX2RlKGluZm8pCiAgICBmZWNoYSA9IHN0cihp
:::bmZvLmdldCgncmVsZWFzZV95ZWFyJykgb3IgJycpCiAgICBpZiBub3QgZmVjaGE6
:::CiAgICAgICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3VwbG9hZF9kYXRlJykgb3Ig
:::JycpWzo0XQogICAgdXJsID0gc3RyKGluZm8uZ2V0KCd3ZWJwYWdlX3VybCcpIG9y
:::ICcnKS5zdHJpcCgpCiAgICBtZXRhID0gW10KICAgIGlmIHRpdHVsbzoKICAgICAg
:::ICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ3RpdGxlPScgKyB0aXR1bG9dCiAgICBp
:::ZiBhcnRpc3RhOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnYXJ0aXN0
:::PScgKyBhcnRpc3RhXQogICAgaWYgYWxidW06CiAgICAgICAgbWV0YSArPSBbJy1t
:::ZXRhZGF0YScsICdhbGJ1bT0nICsgYWxidW1dCiAgICBpZiBmZWNoYToKICAgICAg
:::ICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2RhdGU9JyArIGZlY2hhXQogICAgaWYg
:::dXJsOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnY29tbWVudD0nICsg
:::dXJsXQogICAgcmV0dXJuIG1ldGEKCgojIFBhcsOhbWV0cm9zIG9maWNpYWxlcyBk
:::ZWwgcmVwbyBmZGQ0cy9wb3J0YWJsZV9tcDNfcGxheWVyX3ZpZGVvX2NvbnZlcnRl
:::cl90b29scwojICh2aWRlbzJzaGVuanUxOC5zaCk6IE1KUEVHIDE2IGZwcyArIFBD
:::TSAyMjA1MCBIeiwgcm90YWRvcyBwYXJhIGxhIHBhbnRhbGxhCiMgdmVydGljYWwg
:::ZGUgMTI4eDE2MCBkZWwgcmVwcm9kdWN0b3Igc2hlaWp1IGRlIDEuOCBwdWxnYWRh
:::cy4KVkZfU0hFSUpVID0gJ3NjYWxlPS0yOjEyOCwgY3JvcD0xNjA6MTI4LCB0cmFu
:::c3Bvc2U9MiwgdmZsaXAnCiMgVmFyaWFudGUgYSBwcnVlYmEgZGUgYmFsYXMgcGFy
:::YSB2aWRlb3MgY3VhZHJhZG9zL3ZlcnRpY2FsZXMgKFNob3J0cyksCiMgZG9uZGUg
:::ZWwgcmVjb3J0ZSAxNjA6MTI4IG9yaWdpbmFsIHNlcsOtYSBpbXBvc2libGU6ClZG
:::X1NFR1VSTyA9ICgnc2NhbGU9MTYwOjEyODpmb3JjZV9vcmlnaW5hbF9hc3BlY3Rf
:::cmF0aW89ZGVjcmVhc2UsJwogICAgICAgICAgICAgJ3BhZD0xNjA6MTI4Oihvdy1p
:::dykvMjoob2gtaWgpLzIsdHJhbnNwb3NlPTIsdmZsaXAnKQoKCmRlZiBkZXNjYXJn
:::YXJfYXZpKHVybCwgZGVzdGlubywgY29sYSk6CiAgICAiIiJWaWRlbyBBVkkgcGFy
:::YSBlbCByZXByb2R1Y3RvciBzaGVpanUgMS44IiAxMjh4MTYwLiIiIgogICAgZGVm
:::IGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0
:::KSkKCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAgICAjIHYyLjM6IHNpbiBz
:::dWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgdG1wID0gY2FycGV0YSAvICdfdG1w
:::JwogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAg
:::IHRtcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvID0g
:::b3B0c19iYXNlKHRtcCwgY29sYSkKICAgICMgUGFyYSB1bmEgcGFudGFsbGEgZGUg
:::MTI4eDE2MCBiYXN0YSBjb24gNDgwcDogYWhvcnJhIG11Y2hhIGRlc2NhcmdhLgog
:::ICAgb1snZm9ybWF0J10gPSAoJ2Jlc3RbaGVpZ2h0PD00ODBdW2V4dD1tcDRdL2Jl
:::c3RbaGVpZ2h0PD00ODBdLycKICAgICAgICAgICAgICAgICAgICdidipbaGVpZ2h0
:::PD00ODBdK2JhL2InKQogICAgb1snbWVyZ2Vfb3V0cHV0X2Zvcm1hdCddID0gJ21w
:::NCcKICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAg
:::aW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1UcnVlKQogICAg
:::b3JpZ2VuID0gYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICdtcDQnKQogICAgaWYg
:::bm90IG9yaWdlbjoKICAgICAgICBvcmlnZW4gPSAoYXJjaGl2b19maW5hbChpbmZv
:::LCB0bXAsICdta3YnKQogICAgICAgICAgICAgICAgICBvciBhcmNoaXZvX2ZpbmFs
:::KGluZm8sIHRtcCwgJ3dlYm0nKSkKICAgIGlmIG5vdCBvcmlnZW46CiAgICAgICAg
:::cmFpc2UgUnVudGltZUVycm9yKCdObyBzZSBlbmNvbnRyw7MgZWwgdmlkZW8gZGVz
:::Y2FyZ2Fkby4nKQogICAgYXZpID0gY2FycGV0YSAvIChsaW1waWFyX25vbWJyZShp
:::bmZvLmdldCgndGl0bGUnKSBvciAndmlkZW8nKSArICcuYXZpJykKICAgICMgdjIu
:::NzogZXRpcXVldGFzIFJJRkYgSU5GTyBkZW50cm8gZGVsIEFWSSAodmVyIG1ldGFf
:::cmlmZl9pbmZvKQogICAgIyBwYXJhIHF1ZSBlbCB2aWRlbyB0YW1iaWVuIG11ZXN0
:::cmUgdGl0dWxvIHkgYXJ0aXN0YSBkb25kZSBlbAogICAgIyByZXByb2R1Y3RvciBz
:::ZXBhIGxlZXJsYXMuCiAgICBtZXRhID0gbWV0YV9yaWZmX2luZm8oaW5mbykKICAg
:::IGJhc2UgPSBbc3RyKEZGTVBFRyksICcteScsICctaScsIHN0cihvcmlnZW4pLCAn
:::LXInLCAnMTYnLAogICAgICAgICAgICAnLWFjb2RlYycsICdwY21fczE2bGUnLCAn
:::LWFjJywgJzInLCAnLWFyJywgJzIyMDUwJywKICAgICAgICAgICAgJy1waXhfZm10
:::JywgJ3l1dmo0MjBwJywgJy1jOnYnLCAnbWpwZWcnLCAnLXE6dicsICcyJ10gKyBt
:::ZXRhCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoYmFzZSArIFsnLXZmJywgVkZf
:::U0hFSUpVLCBzdHIoYXZpKV0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ0Nv
:::bnZpcnRpZW5kbyBhIEFWSSAxMjh4MTYwIChzaGVpanUgMS44IiknLCBjb2xhKQog
:::ICAgaWYgbm90IG9rOgogICAgICAgIGxvZygnVmlkZW8gY29uIHByb3BvcmNpw7Nu
:::IG5vIGVzdMOhbmRhcjsgJwogICAgICAgICAgICAncmVpbnRlbnRhbmRvIGVuIG1v
:::ZG8gY29tcGF0aWJsZS4uLicsICdhdmlzbycpCiAgICAgICAgb2sgPSBjb252ZXJ0
:::aXJfZmZtcGVnKGJhc2UgKyBbJy12ZicsIFZGX1NFR1VSTywgc3RyKGF2aSldLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnUmVjb252aXJ0aWVuZG8gYSBB
:::VkkgMTI4eDE2MCcsIGNvbGEpCiAgICBpZiBub3Qgb2s6CiAgICAgICAgcmFpc2Ug
:::UnVudGltZUVycm9yKCdGRm1wZWcgbm8gcHVkbyBjcmVhciBlbCBhcmNoaXZvIEFW
:::SS4nKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkK
:::ICAgIHJldHVybiBpbmZvLCBhdmkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXN0aW1h
:::Y2nDs24KS0JQU19FU1RJTUFET1MgPSB7CiAgICAnQUFDJzogMTI4LCAgICAgIyB0
:::ZWNobyBkZWwgZm9ybWF0bwogICAgJ1dNQSc6IDEyOCwKICAgICdXQVYnOiAxNDEx
:::LCAgICAjIFBDTSA0NC4xIGtIeiDCtyAxNiBiaXQgwrcgZXN0w6lyZW8KICAgICdG
:::TEFDJzogOTUwLCAgICAjIHTDrXBpY28gZGUgbcO6c2ljYSBwcm9jZWRlbnRlIGRl
:::IFlvdVR1YmUKICAgICdBVkknOiAxNDkwLCAgICAjIH43ODQga2JwcyBNSlBFRyAx
:::NmZwcyArIDcwNiBrYnBzIFBDTSAyMjA1MCBlc3TDqXJlbwp9CgoKZGVmIGVzdGlt
:::YXJfYnl0ZXMoZHVyYWNpb25fcywgZm9ybWF0bywgY2FsaWRhZCwgZW1iZWJlcik6
:::CiAgICAiIiJFc3RpbWEgZWwgdGFtYcOxbyBmaW5hbCBlbiBieXRlcyAoY8OhbGN1
:::bG8gcHVybywgdGVzdGVhYmxlKS4iIiIKICAgIGlmIGZvcm1hdG8gaW4gKCdNUDMn
:::LCAnQUFDJywgJ1dNQScpOgogICAgICAgIGticHMgPSBpbnQocmUuc3ViKHInW14w
:::LTldJywgJycsIHN0cihjYWxpZGFkKSkgb3IgMCkKICAgICAgICBpZiBub3Qga2Jw
:::czoKICAgICAgICAgICAga2JwcyA9IEtCUFNfRVNUSU1BRE9TLmdldChmb3JtYXRv
:::LCAxMjgpCiAgICBlbHNlOgogICAgICAgIGticHMgPSBLQlBTX0VTVElNQURPUy5n
:::ZXQoZm9ybWF0bywgMTI4KQogICAgZXh0cmEgPSAxMjBfMDAwIGlmIChlbWJlYmVy
:::IGFuZCBmb3JtYXRvIGluICgnQUFDJywgJ01QMycsICdGTEFDJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1dBVicpKSBl
:::bHNlIDAKICAgIHJldHVybiBkdXJhY2lvbl9zICoga2JwcyAqIDEwMDAgLyA4ICsg
:::ZXh0cmEKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY2FsaWRhZApkZWYgY2xhc2VfY2Fs
:::aWRhZChleHQsIGticHMpOgogICAgIiIiQ2xhc2lmaWNhIHVuIGFyY2hpdm8uIERl
:::dnVlbHZlICh0ZXh0bywgbml2ZWwpIGNvbiBuaXZlbCAwPW9rIDE9bWVkaWEgMj1i
:::YWphLiIiIgogICAgaWYgZXh0ID09ICcubXAzJzoKICAgICAgICBpZiBrYnBzID49
:::IDMxNToKICAgICAgICAgICAgcmV0dXJuICczMjAga2JwcycsIDAKICAgICAgICBp
:::ZiBrYnBzID49IDI1MDoKICAgICAgICAgICAgcmV0dXJuICcyNTYga2JwcycsIDAK
:::ICAgICAgICBpZiBrYnBzID49IDE4NToKICAgICAgICAgICAgcmV0dXJuICcxOTIg
:::a2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDEyMDoKICAgICAgICAgICAgcmV0
:::dXJuICcxMjgga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAo
:::YmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy5tNGEnOgogICAgICAgIGlmIGticHMg
:::Pj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJ0V4Y2VsZW50ZSAoQUFDIOKJpDEy
:::OGspJywgMAogICAgICAgIGlmIGticHMgPj0gODI6CiAgICAgICAgICAgIHJldHVy
:::biAnOTYga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFq
:::YSknLCAyCiAgICBpZiBleHQgPT0gJy53bWEnOgogICAgICAgIGlmIGticHMgPj0g
:::MTE1OgogICAgICAgICAgICByZXR1cm4gJzEyOCBrYnBzJywgMAogICAgICAgIGlm
:::IGticHMgPj0gODg6CiAgICAgICAgICAgIHJldHVybiAnOTYga2JwcycsIDEKICAg
:::ICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAgICBpZiBleHQg
:::aW4gKCcuZmxhYycsICcud2F2Jyk6CiAgICAgICAgcmV0dXJuICdTaW4gcMOpcmRp
:::ZGEnLCAwCiAgICBpZiBleHQgPT0gJy5hdmknOgogICAgICAgIGlmIGticHMgPj0g
:::MTIwMDoKICAgICAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKE1KUEVHK1BD
:::TSAxMjh4MTYwKScsIDAKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYWxn
:::byBiYWpvKScsIDEKICAgIHJldHVybiBmJ3trYnBzfSBrYnBzJywgMQoKCiMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSB0ZW1hcwojIHYyLjI2OiBjbGF2ZXMgbnVldmFzICdwYW5l
:::bCcgKGNhYmVjZXJhcyBkZSB0YWJsYSksICdzZWxlY2Npb24nCiMgKGZpbGEgZWxl
:::Z2lkYSBkZWwgYXJib2wgZGUgYnVzcXVlZGEpLCAnY2ludGEnIChsaW5lYSByb2ph
:::IHN1cGVyaW9yLAojIHNvbG8gQWxhbnMgVG91Y2gpIHkgJ21vbm8nICh0aXBvZ3Jh
:::ZmlhIG1vbm9lc3BhY2lhZGEpLgpURU1BUyA9IHsKICAgICdPc2N1cm8nOiBkaWN0
:::KAogICAgICAgIGZvbmRvPScjMWUxZjIyJywgY2FtcG89JyMyYTJkMzEnLCBjYW1w
:::b19ib3JkZT0nIzNhM2U0NCcsCiAgICAgICAgdGV4dG89JyNkOGRhZGMnLCB0ZXh0
:::bzI9JyM5YTlmYTQnLAogICAgICAgIGJvdG9uPScjM2EzZDQyJywgYm90b25fYWN0
:::PScjNGE0ZTU1JywgYm90b25fdHh0PScjZThlYWVjJywKICAgICAgICBsb2c9JyMx
:::NDE1MTgnLCBsb2dfdHh0PScjY2ZkM2Q3JywgYWNlbnRvPScjNGY5Y2Y5JywKICAg
:::ICAgICBvaz0nIzdlYzk3ZicsIGVycm9yPScjZTU3MzczJywgYXZpc289JyNkOGI2
:::NGEnLCB0cm91Z2g9JyMyNjI4MmMnLAogICAgICAgIHBsYWNlaG9sZGVyPScjNzc3
:::YzgyJywgcGFuZWw9JyMyNjI4MmMnLCBzZWxlY2Npb249JyMzYTVmOGYnLAogICAg
:::ICAgIGNpbnRhPU5vbmUsIG1vbm89RmFsc2UpLAogICAgJ0NsYXJvJzogZGljdCgK
:::ICAgICAgICBmb25kbz0nI2YyZjNmNScsIGNhbXBvPScjZmZmZmZmJywgY2FtcG9f
:::Ym9yZGU9JyNjNGM4Y2QnLAogICAgICAgIHRleHRvPScjMjQyNzJhJywgdGV4dG8y
:::PScjNmE3MDc2JywKICAgICAgICBib3Rvbj0nI2UzZTVlOCcsIGJvdG9uX2FjdD0n
:::I2QyZDVkYScsIGJvdG9uX3R4dD0nIzI0MjcyYScsCiAgICAgICAgbG9nPScjZmZm
:::ZmZmJywgbG9nX3R4dD0nIzJiMmUzMScsIGFjZW50bz0nIzFhNjZkNicsCiAgICAg
:::ICAgb2s9JyMxZTdlMzQnLCBlcnJvcj0nI2M2MjgyOCcsIGF2aXNvPScjOWE2NzAw
:::JywgdHJvdWdoPScjZGZlMWU0JywKICAgICAgICBwbGFjZWhvbGRlcj0nIzlhYTBh
:::NicsIHBhbmVsPScjZTNlNWU4Jywgc2VsZWNjaW9uPScjYmNkMmYwJywKICAgICAg
:::ICBjaW50YT1Ob25lLCBtb25vPUZhbHNlKSwKICAgICMgdjIuMjY6IHBhbGV0YSBD
:::UlQvUFMxIGRlIFRoZVN3b3JkTGF1bmNoZXIKICAgICMgKGN1cmlmZW9zcHAuZ2l0
:::aHViLmlvL1RoZVN3b3JkTGF1bmNoZXIpOiBuZWdybyBwdXJvLCBwYW5lbGVzIGNh
:::c2kKICAgICMgbmVncm9zLCBhY2VudG8gcm9qbyB5IHRpcG9ncmFmaWEgbW9ub2Vz
:::cGFjaWFkYS4gRW4gbGEgdjIuMjcgbG9zCiAgICAjIGdyaXNlcyBzZSBBQ0xBUkFS
:::T04gKHRleHRvMiAjYWFhYWFhIC0+ICNjOWM5YzksIGxvZyAjYmJiYmJiIC0+CiAg
:::ICAjICNkMmQyZDIsIHBsYWNlaG9sZGVyICM2NjY2NjYgLT4gIzk5OTk5OSwgYm9y
:::ZGVzICMyYTJhMmEgLT4KICAgICMgIzM4MzgzOCkgcGFyYSBxdWUgc2UgbGVhbiBi
:::aWVuIHNvYnJlIGVsIGZvbmRvIG5lZ3JvLgogICAgJ0FsYW5zIFRvdWNoJzogZGlj
:::dCgKICAgICAgICBmb25kbz0nIzAwMDAwMCcsIGNhbXBvPScjMDgwODA4JywgY2Ft
:::cG9fYm9yZGU9JyMzODM4MzgnLAogICAgICAgIHRleHRvPScjZjBmMGYwJywgdGV4
:::dG8yPScjYzljOWM5JywKICAgICAgICBib3Rvbj0nIzFhMWExYScsIGJvdG9uX2Fj
:::dD0nIzMzMzMzMycsIGJvdG9uX3R4dD0nI2YwZjBmMCcsCiAgICAgICAgbG9nPScj
:::MGEwYTBhJywgbG9nX3R4dD0nI2QyZDJkMicsIGFjZW50bz0nI2NjMzM0NCcsCiAg
:::ICAgICAgb2s9JyM4ZmQ2OTQnLCBlcnJvcj0nI2UwNTU2NicsIGF2aXNvPScjZTBj
:::MjVjJywgdHJvdWdoPScjMGQwZDBkJywKICAgICAgICBwbGFjZWhvbGRlcj0nIzk5
:::OTk5OScsIHBhbmVsPScjMGQwZDBkJywgc2VsZWNjaW9uPScjY2MzMzQ0JywKICAg
:::ICAgICBjaW50YT0nI2NjMzM0NCcsIG1vbm89VHJ1ZSksCn0KClBMQUNFSE9MREVS
:::X1VSTCA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PS4uLicKUExB
:::Q0VIT0xERVJfQlVTUSA9ICgnRXNjcmliZSBlbCBub21icmUgZGUgdW5hIGNhbmNp
:::w7NuLCBhcnRpc3RhIG8gJwogICAgICAgICAgICAgICAgICAgICfDoWxidW0uLi4n
:::KQoKRlVFTlRFX1VJID0gKCdTZWdvZSBVSScsIDkpCkZVRU5URV9CVE4gPSAoJ1Nl
:::Z29lIFVJJywgMTApCkZVRU5URV9CVE5fRyA9ICgnU2Vnb2UgVUknLCAxMSkKRlVF
:::TlRFX0xPRyA9ICgnQ29uc29sYXMnLCAxMCkKCgppZiBUS19PSzoKCiAgICBjbGFz
:::cyBBcHAodGsuVGspOgogICAgICAgICIiIlZlbnRhbmEgcHJpbmNpcGFsIChkaXNl
:::w7FvIGVzcGVqbyBkZWwgbW9ja3VwOiBncnVwb3Mgb3NjdXJvcykuIiIiCgogICAg
:::ICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tIGNvbnN0cnVjY2nDs24KICAgICAgICBkZWYgX19pbml0X18oc2VsZik6
:::CiAgICAgICAgICAgIGlmIGdldGF0dHIoc3lzLCAnZnJvemVuJywgRmFsc2UpOgog
:::ICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBzdXBlcigpLl9faW5pdF9f
:::KCkKICAgICAgICAgICAgc2VsZi50aXRsZSgnTXVzaWtBTEFOJykKICAgICAgICAg
:::ICAgc2VsZi5nZW9tZXRyeSgnODYweDkyMCcpCiAgICAgICAgICAgIHNlbGYubWlu
:::c2l6ZSg3MDAsIDc5MCkKICAgICAgICAgICAgc2VsZi5jb2xhID0gcXVldWUuUXVl
:::dWUoKQogICAgICAgICAgICBzZWxmLl9vY3VwYWRvID0gRmFsc2UKICAgICAgICAg
:::ICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAgICAgICAgICAgIHNlbGYu
:::X3RlbWFfYWN0dWFsID0gQUpVU1RFUy5nZXQoJ3RlbWEnLCAnQWxhbnMgVG91Y2gn
:::KQogICAgICAgICAgICBpZiBzZWxmLl90ZW1hX2FjdHVhbCBub3QgaW4gVEVNQVM6
:::CiAgICAgICAgICAgICAgICBzZWxmLl90ZW1hX2FjdHVhbCA9ICdBbGFucyBUb3Vj
:::aCcKICAgICAgICAgICAgIyB2Mi4yNjogcmVzdWx0YWRvcyBkZSBsYSBidXNxdWVk
:::YSB5IGZhbWlsaWEgbW9ub2VzcGFjaWFkYQogICAgICAgICAgICAjIHBhcmEgZWwg
:::dGVtYSDCq0FsYW5zIFRvdWNowrsKICAgICAgICAgICAgc2VsZi5fcmVzdWx0YWRv
:::c19idXNxID0gW10KICAgICAgICAgICAgc2VsZi5fZmFtaWxpYV9tb25vX2ZhbSA9
:::IHNlbGYuX2ZhbWlsaWFfbW9ubygpCgogICAgICAgICAgICBzZWxmLl9lc3RpbG8g
:::PSB0dGsuU3R5bGUoc2VsZikKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAg
:::ICAgc2VsZi5fZXN0aWxvLnRoZW1lX3VzZSgnY2xhbScpCiAgICAgICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICBwYXNzCgogICAgICAgICAg
:::ICBzZWxmLl9jb25zdHJ1aXIoKQogICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3Rl
:::bWEoKQogICAgICAgICAgICBzZWxmLl9jb25lY3Rhcl9ldmVudG9zKCkKICAgICAg
:::ICAgICAgUkVHSVNUUk8ubG9nID0gbGFtYmRhIG0sIHQ9J2F2aXNvJzogc2VsZi5j
:::b2xhLnB1dCgoJ2xvZycsIG0sIHQpKQogICAgICAgICAgICBzZWxmLmFmdGVyKDgw
:::LCBzZWxmLl9ib21iZWFyX2NvbGEpCiAgICAgICAgICAgIHNlbGYuYWZ0ZXIoMTUw
:::LCBzZWxmLl9hcnJhbnF1ZSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZnVlbnRlcyAodjIuMjYpCiAgICAg
:::ICAgZGVmIF9mYW1pbGlhX21vbm8oc2VsZik6CiAgICAgICAgICAgICIiIkZhbWls
:::aWEgbW9ub2VzcGFjaWFkYSBkaXNwb25pYmxlIHBhcmEgZWwgdGVtYSBBbGFucyBU
:::b3VjaC4KICAgICAgICAgICAgRW4gV2luZG93cyBzZXJhIENvbnNvbGFzOyBlbiBM
:::aW51eCwgbGEgbWVqb3IgaW5zdGFsYWRhLiIiIgogICAgICAgICAgICBpbXBvcnQg
:::dGtpbnRlci5mb250IGFzIHRrZm9udAogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBmYW1zID0gc2V0KHRrZm9udC5mYW1pbGllcyhzZWxmKSkKICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHJldHVybiAn
:::Q291cmllciBOZXcnCiAgICAgICAgICAgIGZvciBmIGluICgnQ29uc29sYXMnLCAn
:::U2hhcmUgVGVjaCBNb25vJywgJ0pldEJyYWlucyBNb25vJywKICAgICAgICAgICAg
:::ICAgICAgICAgICdDYXNjYWRpYSBNb25vJywgJ0Nhc2NhZGlhIENvZGUnLCAnTWVu
:::bG8nLAogICAgICAgICAgICAgICAgICAgICAgJ0RlamFWdSBTYW5zIE1vbm8nLCAn
:::TGliZXJhdGlvbiBNb25vJywKICAgICAgICAgICAgICAgICAgICAgICdOb3RvIFNh
:::bnMgTW9ubycsICdDb3VyaWVyIE5ldycpOgogICAgICAgICAgICAgICAgaWYgZiBp
:::biBmYW1zOgogICAgICAgICAgICAgICAgICAgIHJldHVybiBmCiAgICAgICAgICAg
:::IHJldHVybiAnQ291cmllciBOZXcnCgogICAgICAgIGRlZiBfZnUoc2VsZiwgcm9s
:::PSd1aScpOgogICAgICAgICAgICAiIiJGdWVudGUgZGVsIHRlbWEgYWN0dWFsOiBt
:::b25vZXNwYWNpYWRhIGVuIEFsYW5zIFRvdWNoIChjb21vCiAgICAgICAgICAgIGxh
:::IHdlYiBkZSBUaGVTd29yZExhdW5jaGVyKSB5IFNlZ29lIFVJIGVuIENsYXJvL09z
:::Y3Vyby4iIiIKICAgICAgICAgICAgaWYgVEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxd
:::LmdldCgnbW9ubycpOgogICAgICAgICAgICAgICAgZmFtID0gZ2V0YXR0cihzZWxm
:::LCAnX2ZhbWlsaWFfbW9ub19mYW0nLCAnQ29uc29sYXMnKQogICAgICAgICAgICAg
:::ICAgdGFtID0geyd1aSc6IDksICdidG4nOiAxMCwgJ2J0bl9nJzogMTEsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2xvZyc6IDEwfS5nZXQocm9sLCA5KQogICAgICAg
:::ICAgICAgICAgcmV0dXJuIChmYW0sIHRhbSkKICAgICAgICAgICAgcmV0dXJuIHsn
:::dWknOiBGVUVOVEVfVUksICdidG4nOiBGVUVOVEVfQlROLAogICAgICAgICAgICAg
:::ICAgICAgICdidG5fZyc6IEZVRU5URV9CVE5fRywgJ2xvZyc6IEZVRU5URV9MT0d9
:::LmdldChyb2wsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIEZVRU5URV9VSSkKCiAgICAgICAg
:::ZGVmIF9kZXNjZW5kaWVudGVzKHNlbGYsIHcpOgogICAgICAgICAgICBvdXQgPSBb
:::XQogICAgICAgICAgICBmb3IgYyBpbiB3LndpbmZvX2NoaWxkcmVuKCk6CiAgICAg
:::ICAgICAgICAgICBvdXQuYXBwZW5kKGMpCiAgICAgICAgICAgICAgICBvdXQuZXh0
:::ZW5kKHNlbGYuX2Rlc2NlbmRpZW50ZXMoYykpCiAgICAgICAgICAgIHJldHVybiBv
:::dXQKCiAgICAgICAgZGVmIF9yZWdpc3RyYXJfZnVlbnRlcyhzZWxmLCByYWl6PU5v
:::bmUpOgogICAgICAgICAgICAiIiJJbnZlbnRhcmlvIGRlIGxvcyB3aWRnZXRzIHF1
:::ZSBsbGV2YW4gZnVlbnRlLCBwYXJhIHBvZGVyCiAgICAgICAgICAgIGNhbWJpYXIg
:::bGEgdGlwb2dyYWZpYSBhbCBjYW1iaWFyIGRlIHRlbWEgKEFsYW5zIFRvdWNoIHVz
:::YQogICAgICAgICAgICBtb25vZXNwYWNpYWRhKS4gRWwgcm9sIHNlIGRlZHVjZSBk
:::ZWwgdGFtYcOxbyBjb24gZWwgcXVlIHNlCiAgICAgICAgICAgIGNyZWFyb24gKDk9
:::dWksIDEwPWJ0biwgMTE9YnRuX2cpIHkgZGVsIHRpcG8gKFRleHQ9bG9nKS4gTG9z
:::CiAgICAgICAgICAgIGNvbWJvYm94IHR0ayB2YW4gYXBhcnRlLCByZWdpc3RyYWRv
:::cyBhIG1hbm8uIiIiCiAgICAgICAgICAgIGxpc3RhID0gZ2V0YXR0cihzZWxmLCAn
:::X3JlZ19mJywgTm9uZSkKICAgICAgICAgICAgaWYgbGlzdGEgaXMgTm9uZToKICAg
:::ICAgICAgICAgICAgIGxpc3RhID0gc2VsZi5fcmVnX2YgPSBbXQogICAgICAgICAg
:::ICBmb3IgdyBpbiBzZWxmLl9kZXNjZW5kaWVudGVzKHJhaXogb3Igc2VsZik6CiAg
:::ICAgICAgICAgICAgICBjbHMgPSB3LndpbmZvX2NsYXNzKCkKICAgICAgICAgICAg
:::ICAgIGlmIGNscyBpbiAoJ1RDb21ib2JveCcsICdUcmVldmlldycsICdTY3JvbGxi
:::YXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAnUHJvZ3Jlc3NiYXInKToK
:::ICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgICAgIGYgPSB3LmNnZXQoJ2ZvbnQnKQogICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBj
:::b250aW51ZQogICAgICAgICAgICAgICAgdGFtID0gTm9uZQogICAgICAgICAgICAg
:::ICAgaWYgaXNpbnN0YW5jZShmLCAodHVwbGUsIGxpc3QpKToKICAgICAgICAgICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9IGludChm
:::WzFdKQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRhbSA9IE5vbmUKICAgICAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICAgICAgbSA9IHJlLm1hdGNoKHInKD86XHtbXn1d
:::Klx9fFxTKykoPzpccytcUyspKlxzKygtP1xkKykkJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgc3RyKGYpLnN0cmlwKCkpCiAgICAgICAgICAgICAg
:::ICAgICAgaWYgbToKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gaW50KG0u
:::Z3JvdXAoMSkpCiAgICAgICAgICAgICAgICBpZiB0YW0gaXMgTm9uZToKICAgICAg
:::ICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAgaWYgY2xzID09
:::ICdUZXh0JzoKICAgICAgICAgICAgICAgICAgICByb2wgPSAnbG9nJwogICAgICAg
:::ICAgICAgICAgZWxpZiB0YW0gPj0gMTE6CiAgICAgICAgICAgICAgICAgICAgcm9s
:::ID0gJ2J0bl9nJwogICAgICAgICAgICAgICAgZWxpZiB0YW0gPD0gOToKICAgICAg
:::ICAgICAgICAgICAgICByb2wgPSAndWknCiAgICAgICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgICAgIHJvbCA9ICdidG4nCiAgICAgICAgICAgICAgICBs
:::aXN0YS5hcHBlbmQoKHcsIHJvbCkpCgogICAgICAgIGRlZiBfY29uc3RydWlyKHNl
:::bGYpOgogICAgICAgICAgICBzZWxmLl93ZyA9IHt9ICAgICAgICAgIyByZWZlcmVu
:::Y2lhcyBwYXJhIGVsIHRlbWEKICAgICAgICAgICAgc2VsZi5fYnRucyA9IFtdICAg
:::ICAgICMgYm90b25lcyBwbGFub3MgKHBhcmEgaG92ZXIvdGVtYSkKICAgICAgICAg
:::ICAgc2VsZi5fcmVnX2YgPSBbXSAgICAgICMgd2lkZ2V0cyBjb24gZnVlbnRlIChw
:::YXJhIGNhbWJpYXIgdGVtYSkKICAgICAgICAgICAgbWFyY28gPSB0ay5GcmFtZShz
:::ZWxmKQogICAgICAgICAgICBtYXJjby5wYWNrKGZpbGw9J2JvdGgnLCBleHBhbmQ9
:::VHJ1ZSwgcGFkeD0xMCwgcGFkeT04KQogICAgICAgICAgICBzZWxmLl93Z1snbWFy
:::Y28nXSA9IG1hcmNvCiAgICAgICAgICAgIG1hcmNvLmNvbHVtbmNvbmZpZ3VyZSgw
:::LCB3ZWlnaHQ9MSkKCiAgICAgICAgICAgICMgLS0tIGZpbGEgVGVtYSAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAg
:::ICAgICAgZjAgPSB0ay5GcmFtZShtYXJjbykKICAgICAgICAgICAgZjAuZ3JpZChy
:::b3c9MSwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PSgwLCA2KSkKICAgICAg
:::ICAgICAgc2VsZi5fd2dbJ2YwJ10gPSBmMAogICAgICAgICAgICBzZWxmLl93Z1sn
:::bGJsX3RlbWEnXSA9IHRrLkxhYmVsKGYwLCB0ZXh0PSdUZW1hOicsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9m
:::dSgndWknKSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF90ZW1hJ10ucGFjayhz
:::aWRlPSdsZWZ0JykKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYSA9IHR0ay5Db21i
:::b2JveCgKICAgICAgICAgICAgICAgIGYwLCB2YWx1ZXM9bGlzdChURU1BUyksIHN0
:::YXRlPSdyZWFkb25seScsIHdpZHRoPTEzLAogICAgICAgICAgICAgICAgZm9udD1z
:::ZWxmLl9mdSgndWknKSwgc3R5bGU9J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAg
:::IHNlbGYuY21iX3RlbWEuc2V0KHNlbGYuX3RlbWFfYWN0dWFsKQogICAgICAgICAg
:::ICBzZWxmLmNtYl90ZW1hLnBhY2soc2lkZT0nbGVmdCcsIHBhZHg9KDgsIDApLCBp
:::cGFkeT0yKQogICAgICAgICAgICAjIHYyLjI1OiBib3TDs24gT3BjaW9uZXMgKGNh
:::cnBldGEsIGFjdHVhbGl6YXIvcmVwYXJhciwKICAgICAgICAgICAgIyBkZXNpbnN0
:::YWxhcikuIElndWFsIGVuIFdpbmRvd3MgeSBMaW51eCAobWlzbWEgYXBwKS4KICAg
:::ICAgICAgICAgc2VsZi5idG5fb3BjaW9uZXMgPSBzZWxmLl9ib3RvbihmMCwgJ09w
:::Y2lvbmVzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLl9hYnJpcl9vcGNpb25lcykKICAgICAgICAgICAgc2VsZi5idG5f
:::b3BjaW9uZXMucGFjayhzaWRlPSdyaWdodCcsIGlwYWR5PTMpCiAgICAgICAgICAg
:::ICMgdjIuMjc6IGNvbGFwc2FyIC8gdm9sdmVyIGEgbW9zdHJhciBlbCBidXNjYWRv
:::ciBkZSBjYW5jaW9uZXMKICAgICAgICAgICAgc2VsZi5idG5fYnVzcV90b2dnbGUg
:::PSBzZWxmLl9ib3RvbihmMCwgJ09jdWx0YXIgYnVzY2Fkb3InLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FsdGVy
:::bmFyX2J1c2NhZG9yKQogICAgICAgICAgICBzZWxmLmJ0bl9idXNxX3RvZ2dsZS5w
:::YWNrKHNpZGU9J3JpZ2h0JywgcGFkeD0oMCwgOCksIGlwYWR5PTMpCiAgICAgICAg
:::ICAgICMgdjIuMjY6IGNpbnRhIHJvamEgc3VwZXJpb3IsIGltaXRhIGVsIGJvcmRl
:::IGRlbCBuYXZiYXIgZGUKICAgICAgICAgICAgIyBUaGVTd29yZExhdW5jaGVyOyBz
:::b2xvIHNlIHZlIGVuIGVsIHRlbWEgwqtBbGFucyBUb3VjaMK7LgogICAgICAgICAg
:::ICAjIHYyLjI3OiBmaWxhIHByb3BpYSBkZWwgZ3JpZCAoZmlsYSAwKSwgb2N1cGEg
:::VE9ETyBlbCBhbmNobwogICAgICAgICAgICAjIGRlIGxhIHZlbnRhbmEsIGNvbW8g
:::ZWwgYm9yZGVyLWJvdHRvbSBkZSBsYSB3ZWIKICAgICAgICAgICAgc2VsZi5jaW50
:::YSA9IHRrLkZyYW1lKG1hcmNvLCBoZWlnaHQ9MiwgYmQ9MCwgaGlnaGxpZ2h0dGhp
:::Y2tuZXNzPTApCiAgICAgICAgICAgIHNlbGYuY2ludGEuZ3JpZChyb3c9MCwgY29s
:::dW1uPTAsIHN0aWNreT0nZXcnKQogICAgICAgICAgICBzZWxmLl93Z1snY2ludGEn
:::XSA9IHNlbGYuY2ludGEKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBVUkwgZGUg
:::WW91VHViZSAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAg
:::ICAgICAgICAgZ3UgPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdVUkwgZGUg
:::WW91VHViZScsIGZvbnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGd1Lmdy
:::aWQocm93PTIsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT01KQogICAgICAg
:::ICAgICBzZWxmLl93Z1snZ3UnXSA9IGd1CiAgICAgICAgICAgIGd1LmNvbHVtbmNv
:::bmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsID0g
:::dGsuRW50cnkoZ3UsIGZvbnQ9RlVFTlRFX1VJLCByZWxpZWY9J2ZsYXQnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHR0aGlja25l
:::c3M9MSkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmdyaWQocm93PTAsIGNvbHVt
:::bj0wLCBzdGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::cGFkeD04LCBwYWR5PTgsIGlwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3BvbmVy
:::X3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgIyB2Mi4xMjogYm90b24gUGVnYXIg
:::KHBlZ2EgZWwgZW5sYWNlIGRlbCBwb3J0YXBhcGVsZXMpICsgWAogICAgICAgICAg
:::ICBzZWxmLmJ0bl9wZWdhciA9IHNlbGYuX2JvdG9uKGd1LCAnUGVnYXInLCBzZWxm
:::Ll9wZWdhcl91cmwpCiAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyLmdyaWQocm93
:::PTAsIGNvbHVtbj0xLCBzdGlja3k9J2UnLCBwYWR4PSgwLCA0KSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBpcGFkeT0zKQogICAgICAgICAgICBzZWxm
:::LmJ0bl94ID0gc2VsZi5fYm90b24oZ3UsICdYJywgc2VsZi5fbGltcGlhcl91cmws
:::IHdpZHRoPTMpCiAgICAgICAgICAgIHNlbGYuYnRuX3guZ3JpZChyb3c9MCwgY29s
:::dW1uPTIsIHN0aWNreT0nZScsIHBhZHg9KDAsIDgpLCBpcGFkeT0zKQoKICAgICAg
:::ICAgICAgIyAtLS0gZ3J1cG86IEJ1c2NhciBjYW5jaW9uZXMgZW4gWW91VHViZSBN
:::dXNpYyAodjIuMjYvMjcpIC0tLS0tLQogICAgICAgICAgICAjIEJ1c2NhIHBvciBu
:::b21icmUgZW4gbXVzaWMueW91dHViZS5jb20gKGZpbHRybyBvZmljaWFsIGRlCiAg
:::ICAgICAgICAgICMgQ0FOQ0lPTkVTOyBzaSBubywgcmVpbnRlbnRhIGVuIFlvdVR1
:::YmUpLCBzaW4gcGVnYXIgVVJMIG5pCiAgICAgICAgICAgICMgYWJyaXIgZWwgbmF2
:::ZWdhZG9yLiBSZXN1bHRhZG9zIGVuIHRhYmxhOyBzZSBlbGlnZW4gdW5hIG8KICAg
:::ICAgICAgICAgIyB2YXJpYXMgKEN0cmwrY2xpYykgeSBzZSBkZXNjYXJnYW4gZW4g
:::Y29sYS4gRWwgZ3J1cG8gc2UKICAgICAgICAgICAgIyBwdWVkZSBjb2xhcHNhciBj
:::b24gwqtPY3VsdGFyIGJ1c2NhZG9ywrsgKHYyLjI3KS4KICAgICAgICAgICAgZ2Ig
:::PSB0ay5MYWJlbEZyYW1lKAogICAgICAgICAgICAgICAgbWFyY28sCiAgICAgICAg
:::ICAgICAgICB0ZXh0PSdCdXNjYXIgY2FuY2lvbmVzIGVuIFlvdVR1YmUgTXVzaWMn
:::LAogICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSwgcmVsaWVmPSdz
:::b2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdiLmdyaWQocm93PTMsIGNvbHVtbj0w
:::LCBzdGlja3k9J2V3JywgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1snZ2In
:::XSA9IGdiCiAgICAgICAgICAgIGdiLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9
:::MSkKICAgICAgICAgICAgZmJ1ID0gdGsuRnJhbWUoZ2IpCiAgICAgICAgICAgIGZi
:::dS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J2V3
:::JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgICBwYWR5PSg4LCA0KSkKICAg
:::ICAgICAgICAgc2VsZi5fd2dbJ2ZidSddID0gZmJ1CiAgICAgICAgICAgIGZidS5j
:::b2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYuZW50
:::X2J1c3EgPSB0ay5FbnRyeShmYnUsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksIHJlbGll
:::Zj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBo
:::aWdobGlnaHR0aGlja25lc3M9MSkKICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIGlwYWR5PTUpCiAgICAg
:::ICAgICAgIHNlbGYuX2VuX3BoX2J1c3EgPSBUcnVlCiAgICAgICAgICAgIHNlbGYu
:::X3BvbmVyX3BoX2J1c3EoKQogICAgICAgICAgICBzZWxmLmJ0bl9idXNjYXIgPSBz
:::ZWxmLl9ib3RvbihmYnUsICdCdXNjYXInLCBzZWxmLl9hY2Npb25fYnVzY2FyKQog
:::ICAgICAgICAgICBzZWxmLmJ0bl9idXNjYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEs
:::IHN0aWNreT0nZScsIHBhZHg9KDYsIDApLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl9idXNxX3gg
:::PSBzZWxmLl9ib3RvbihmYnUsICdYJywgc2VsZi5fbGltcGlhcl9idXNxLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB3aWR0aD0zKQog
:::ICAgICAgICAgICBzZWxmLmJ0bl9idXNxX3guZ3JpZChyb3c9MCwgY29sdW1uPTIs
:::IHN0aWNreT0nZScsIHBhZHg9KDQsIDApLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBpcGFkeT0zKQogICAgICAgICAgICBmcmVzID0gdGsuRnJhbWUo
:::Z2IpCiAgICAgICAgICAgIGZyZXMuZ3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVt
:::bnNwYW49Miwgc3RpY2t5PSduc2V3JywgcGFkeD04LAogICAgICAgICAgICAgICAg
:::ICAgICAgcGFkeT0oMCwgNCkpCiAgICAgICAgICAgIHNlbGYuX3dnWydmcmVzJ10g
:::PSBmcmVzCiAgICAgICAgICAgIGZyZXMuY29sdW1uY29uZmlndXJlKDAsIHdlaWdo
:::dD0xKQogICAgICAgICAgICBmcmVzLnJvd2NvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkK
:::ICAgICAgICAgICAgc2VsZi50cnZfYnVzcSA9IHR0ay5UcmVldmlldygKICAgICAg
:::ICAgICAgICAgIGZyZXMsIGNvbHVtbnM9KCd0aXR1bG8nLCAnY2FuYWwnLCAnZHVy
:::YWNpb24nKSwKICAgICAgICAgICAgICAgIHNob3c9J2hlYWRpbmdzJywgaGVpZ2h0
:::PTUsIHNlbGVjdG1vZGU9J2V4dGVuZGVkJywKICAgICAgICAgICAgICAgIHN0eWxl
:::PSdSZXN1bHRhZG9zLlRyZWV2aWV3JykKICAgICAgICAgICAgc2VsZi50cnZfYnVz
:::cS5oZWFkaW5nKCd0aXR1bG8nLCB0ZXh0PSdDYW5jacOzbicpCiAgICAgICAgICAg
:::IHNlbGYudHJ2X2J1c3EuaGVhZGluZygnY2FuYWwnLCB0ZXh0PSdDYW5hbCcpCiAg
:::ICAgICAgICAgIHNlbGYudHJ2X2J1c3EuaGVhZGluZygnZHVyYWNpb24nLCB0ZXh0
:::PSdEdXIuJykKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5jb2x1bW4oJ3RpdHVs
:::bycsIHdpZHRoPTM4MCwgYW5jaG9yPSd3JykKICAgICAgICAgICAgc2VsZi50cnZf
:::YnVzcS5jb2x1bW4oJ2NhbmFsJywgd2lkdGg9MTUwLCBhbmNob3I9J3cnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdHJldGNoPUZhbHNlKQogICAg
:::ICAgICAgICBzZWxmLnRydl9idXNxLmNvbHVtbignZHVyYWNpb24nLCB3aWR0aD02
:::MiwgYW5jaG9yPSdjZW50ZXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzdHJldGNoPUZhbHNlKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmdy
:::aWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J25zZXcnKQogICAgICAgICAgICBz
:::YiA9IHR0ay5TY3JvbGxiYXIoZnJlcywgb3JpZW50PSd2ZXJ0aWNhbCcsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBjb21tYW5kPXNlbGYudHJ2X2J1c3Eu
:::eXZpZXcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdHlsZT0nZ3gu
:::VmVydGljYWwuVFNjcm9sbGJhcicpCiAgICAgICAgICAgIHNiLmdyaWQocm93PTAs
:::IGNvbHVtbj0xLCBzdGlja3k9J25zJykKICAgICAgICAgICAgc2VsZi50cnZfYnVz
:::cS5jb25maWd1cmUoeXNjcm9sbGNvbW1hbmQ9c2Iuc2V0KQogICAgICAgICAgICBm
:::YWNjID0gdGsuRnJhbWUoZ2IpCiAgICAgICAgICAgIGZhY2MuZ3JpZChyb3c9Miwg
:::Y29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSdldycsIHBhZHg9OCwKICAg
:::ICAgICAgICAgICAgICAgICAgIHBhZHk9KDAsIDYpKQogICAgICAgICAgICBzZWxm
:::Ll93Z1snZmFjYyddID0gZmFjYwogICAgICAgICAgICBzZWxmLmJ0bl9kZXNjX3Nl
:::bCA9IHNlbGYuX2JvdG9uKGZhY2MsICdEZXNjYXJnYXIgc2VsZWNjaW9uYWRhcycs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5fYWNjaW9uX2Rlc2Nfc2VsZWNjaW9uKQogICAgICAgICAgICBzZWxmLmJ0bl9k
:::ZXNjX3NlbC5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgaXBhZHk9
:::MykKICAgICAgICAgICAgc2VsZi5idG5fdXNhcl9yZXMgPSBzZWxmLl9ib3Rvbihm
:::YWNjLCAnUG9uZXIgZW4gbGEgVVJMJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25fdXNhcl9yZXN1bHRhZG8p
:::CiAgICAgICAgICAgIHNlbGYuYnRuX3VzYXJfcmVzLmdyaWQocm93PTAsIGNvbHVt
:::bj0xLCBzdGlja3k9J3cnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHBhZHg9KDgsIDApLCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmxibF9i
:::dXNxID0gdGsuTGFiZWwoCiAgICAgICAgICAgICAgICBmYWNjLCB0ZXh0PSdDdHJs
:::K2NsaWM6IGVsZWdpciB2YXJpYXMgwrcgZG9ibGUgY2xpYzogJwogICAgICAgICAg
:::ICAgICAgJ3ZlcmxhIGVuIGxhIFVSTCcsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksIGFu
:::Y2hvcj0nZScpCiAgICAgICAgICAgIHNlbGYubGJsX2J1c3EuZ3JpZChyb3c9MCwg
:::Y29sdW1uPTIsIHN0aWNreT0nZScsIHBhZHg9KDgsIDApKQoKICAgICAgICAgICAg
:::IyAtLS0gZ3J1cG86IEZvcm1hdG8geSBjYWxpZGFkIC0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBnZiA9IHRrLkxhYmVsRnJhbWUo
:::bWFyY28sIHRleHQ9J0Zvcm1hdG8geSBjYWxpZGFkJywgZm9udD1GVUVOVEVfVUks
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywg
:::YmQ9MSkKICAgICAgICAgICAgZ2YuZ3JpZChyb3c9NCwgY29sdW1uPTAsIHN0aWNr
:::eT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydnZiddID0gZ2YK
:::ICAgICAgICAgICAgZ2YuY29sdW1uY29uZmlndXJlKDEsIHdlaWdodD0xKQogICAg
:::ICAgICAgICBzZWxmLl93Z1snbGJsX2ZtdCddID0gdGsuTGFiZWwoZ2YsIHRleHQ9
:::J0Zvcm1hdG86JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dn
:::WydsYmxfZm10J10uZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBh
:::ZHg9OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLmNtYl9mb3JtYXRvID0gdHRr
:::LkNvbWJvYm94KAogICAgICAgICAgICAgICAgZ2YsIHZhbHVlcz1bZlsndGV4dG8n
:::XSBmb3IgZiBpbiBGT1JNQVRPUy52YWx1ZXMoKV0sCiAgICAgICAgICAgICAgICBz
:::dGF0ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwgc3R5bGU9J2d4LlRDb21i
:::b2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX2Zvcm1hdG8uZ3JpZChyb3c9MCwg
:::Y29sdW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIpCiAgICAgICAgICAgIHNl
:::bGYuX3dnWydsYmxfY2FsJ10gPSB0ay5MYWJlbChnZiwgdGV4dD0nQ2FsaWRhZDon
:::LCBmb250PUZVRU5URV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYWwn
:::XS5ncmlkKHJvdz0xLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5
:::PTUpCiAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQgPSB0dGsuQ29tYm9ib3go
:::CiAgICAgICAgICAgICAgICBnZiwgc3RhdGU9J3JlYWRvbmx5JywgZm9udD1GVUVO
:::VEVfVUksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAgICAgICAgICBzZWxmLmNt
:::Yl9jYWxpZGFkLmdyaWQocm93PTEsIGNvbHVtbj0xLCBzdGlja3k9J2V3JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT01LCBp
:::cGFkeT0yKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2NhciddID0gdGsuTGFi
:::ZWwoZ2YsIHRleHQ9J0NhcnBldGE6JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydsYmxfY2FyJ10uZ3JpZChyb3c9MiwgY29sdW1uPTAsIHN0
:::aWNreT0ndycsIHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBmYyA9IHRrLkZy
:::YW1lKGdmKQogICAgICAgICAgICBmYy5ncmlkKHJvdz0yLCBjb2x1bW49MSwgc3Rp
:::Y2t5PSdldycsIHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1sn
:::ZmMnXSA9IGZjCiAgICAgICAgICAgIGZjLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWln
:::aHQ9MSkKICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YSA9IHRrLkVudHJ5KGZj
:::LCBmb250PUZVRU5URV9VSSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQog
:::ICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmdyaWQocm93PTAsIGNvbHVtbj0w
:::LCBzdGlja3k9J2V3JywgaXBhZHk9NCkKICAgICAgICAgICAgc2VsZi5lbnRfY2Fy
:::cGV0YS5pbnNlcnQoMCwgQUpVU1RFU1snZGVzdGlubyddKQogICAgICAgICAgICBz
:::ZWxmLmJ0bl9jYW1iaWFyID0gc2VsZi5fYm90b24oZmMsICdDYW1iaWFyLi4uJywg
:::c2VsZi5fY2FtYmlhcl9jYXJwZXRhKQogICAgICAgICAgICBzZWxmLmJ0bl9jYW1i
:::aWFyLmdyaWQocm93PTAsIGNvbHVtbj0xLCBwYWR4PSg4LCAwKSwgaXBhZHk9MykK
:::ICAgICAgICAgICAgc2VsZi5idG5fYWJyaXIgPSBzZWxmLl9ib3RvbihmYywgJ0Fi
:::cmlyJywgc2VsZi5fYWJyaXJfZGVzdGlubywgd2lkdGg9NSkKICAgICAgICAgICAg
:::c2VsZi5idG5fYWJyaXIuZ3JpZChyb3c9MCwgY29sdW1uPTIsIHBhZHg9KDYsIDAp
:::LCBpcGFkeT0zKQoKICAgICAgICAgICAgc2VsZi52YXJfZW1iZWJlciA9IHRrLkJv
:::b2xlYW5WYXIodmFsdWU9Ym9vbChBSlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUp
:::KSkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlciA9IHRrLkNoZWNrYnV0dG9u
:::KAogICAgICAgICAgICAgICAgZ2YsIHRleHQ9J0VtYmViZXIgY2Fyw6F0dWxhLCBh
:::cnRpc3RhIHkgw6FsYnVtJywKICAgICAgICAgICAgICAgIHZhcmlhYmxlPXNlbGYu
:::dmFyX2VtYmViZXIsIGZvbnQ9RlVFTlRFX1VJLCBhbmNob3I9J3cnLAogICAgICAg
:::ICAgICAgICAgcmVsaWVmPSdmbGF0JywgaGlnaGxpZ2h0dGhpY2tuZXNzPTAsIGJk
:::PTApCiAgICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIuZ3JpZChyb3c9MywgY29s
:::dW1uPTAsIGNvbHVtbnNwYW49MiwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9KDIsIDYpKQogICAgICAg
:::ICAgICAjIHYyLjk6IHbDrWEgYW50aS1ibG9xdWVvIChjb29raWVzIGRlbCBuYXZl
:::Z2Fkb3Igc2kgWW91VHViZQogICAgICAgICAgICAjIHBpZGUgdmVyaWZpY2FjacOz
:::bikKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jb29raWVzJ10gPSB0ay5MYWJl
:::bCgKICAgICAgICAgICAgICAgIGdmLCB0ZXh0PSdTaSBZb3VUdWJlIGJsb3F1ZWE6
:::JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY29v
:::a2llcyddLmdyaWQocm93PTQsIGNvbHVtbj0wLCBzdGlja3k9J3cnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT01
:::KQogICAgICAgICAgICBzZWxmLmNtYl9jb29raWVzID0gdHRrLkNvbWJvYm94KAog
:::ICAgICAgICAgICAgICAgZ2YsIHZhbHVlcz0oWydBdXRvbcOhdGljbyAocmVjb21l
:::bmRhZG8pJ10KICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgWydVc2FyIGNv
:::b2tpZXMgZGUgJyArIG4uY2FwaXRhbGl6ZSgpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBmb3IgbiBpbiBOQVZFR0FET1JFU19DT09LSUVTXSksCiAgICAg
:::ICAgICAgICAgICBzdGF0ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwgc3R5
:::bGU9J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMu
:::Z3JpZChyb3c9NCwgY29sdW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIpCiAg
:::ICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuc2V0KCdBdXRvbcOhdGljbyAocmVj
:::b21lbmRhZG8pJykKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBlc3RpbWFjacOz
:::biAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAg
:::ICAgICAgIGdlID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRXN0aW1hY2nD
:::s24nLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBnZS5ncmlkKHJv
:::dz01LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAg
:::c2VsZi5fd2dbJ2dlJ10gPSBnZQogICAgICAgICAgICBnZS5jb2x1bW5jb25maWd1
:::cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24g
:::PSB0ay5MYWJlbCgKICAgICAgICAgICAgICAgIGdlLCB0ZXh0PSdJbnRyb2R1Y2Ug
:::dW5hIFVSTCB5IHB1bHNhIEVzdGltYXIuJywKICAgICAgICAgICAgICAgIGZvbnQ9
:::RlVFTlRFX1VJLCBhbmNob3I9J3cnKQogICAgICAgICAgICBzZWxmLmxibF9lc3Rp
:::bWFjaW9uLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT02KQog
:::ICAgICAgICAgICBzZWxmLmJ0bl9lc3RpbWFyID0gc2VsZi5fYm90b24oZ2UsICdF
:::c3RpbWFyIHRhbWFubycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLl9hY2Npb25fZXN0aW1hcikKICAgICAgICAgICAgc2Vs
:::Zi5idG5fZXN0aW1hci5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgaXBhZHk9
:::MykKCiAgICAgICAgICAgICMgLS0tIGJvdG9uZXMgZ3JhbmRlcyAtLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2Vs
:::Zi5idG5fZGVzY2FyZ2FyID0gc2VsZi5fYm90b24obWFyY28sICdEZXNjYXJnYXIg
:::eSBjb252ZXJ0aXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLl9hY2Npb25fZGVzY2FyZ2FyLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmdWVudGU9RlVFTlRFX0JU
:::Tl9HLCBhbHRvPTIpCiAgICAgICAgICAgIHNlbGYuYnRuX2Rlc2Nhcmdhci5ncmlk
:::KHJvdz02LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDcsIDQpKQogICAg
:::ICAgICAgICBzZWxmLmJ0bl9jb21wcm9iYXIgPSBzZWxmLl9ib3RvbigKICAgICAg
:::ICAgICAgICAgIG1hcmNvLCAnQ29tcHJvYmFyIGNhbGlkYWQgZGUgbGEgY2FycGV0
:::YScsCiAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25fY29tcHJvYmFyLCBmdWVu
:::dGU9RlVFTlRFX0JUTikKICAgICAgICAgICAgc2VsZi5idG5fY29tcHJvYmFyLmdy
:::aWQocm93PTcsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0zKQoKICAgICAg
:::ICAgICAgIyAtLS0gZXN0YWRvICsgYmFycmEgZGUgcHJvZ3Jlc28gLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2VsZi5sYmxfZXN0
:::YWRvID0gdGsuTGFiZWwobWFyY28sIHRleHQ9JycsIGZvbnQ9RlVFTlRFX1VJLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhbmNob3I9J3cn
:::KQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uZ3JpZChyb3c9OCwgY29sdW1u
:::PTAsIHN0aWNreT0nZXcnLCBwYWR5PSg0LCAwKSkKICAgICAgICAgICAgc2VsZi5i
:::YXJyYSA9IHR0ay5Qcm9ncmVzc2JhcigKICAgICAgICAgICAgICAgIG1hcmNvLCBt
:::YXhpbXVtPTEwMCwgc3R5bGU9J2d4Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJykK
:::ICAgICAgICAgICAgc2VsZi5iYXJyYS5ncmlkKHJvdz05LCBjb2x1bW49MCwgc3Rp
:::Y2t5PSdldycsIHBhZHk9KDIsIDQpKQoKICAgICAgICAgICAgIyAtLS0gcmVnaXN0
:::cm8gKGxvZykgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0KICAgICAgICAgICAgc2VsZi50eHRfbG9nID0gU2Nyb2xsZWRUZXh0KG1h
:::cmNvLCBmb250PUZVRU5URV9MT0csIGhlaWdodD0xMCwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nZmxhdCcsIGJkPTAsIHdy
:::YXA9J3dvcmQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgc3RhdGU9J2Rpc2FibGVkJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmdy
:::aWQocm93PTEwLCBjb2x1bW49MCwgc3RpY2t5PSduc2V3JykKICAgICAgICAgICAg
:::bWFyY28ucm93Y29uZmlndXJlKDEwLCB3ZWlnaHQ9MSkKICAgICAgICAgICAgZm9y
:::IHRhZywgY29uZiBpbiAoCiAgICAgICAgICAgICAgICAgICAgKCdpbmZvJywge30p
:::LAogICAgICAgICAgICAgICAgICAgICgnZ3JpcycsIHt9KSwKICAgICAgICAgICAg
:::ICAgICAgICAoJ3RpdHVsbycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ29r
:::Jywge30pLAogICAgICAgICAgICAgICAgICAgICgnYXZpc28nLCB7fSksCiAgICAg
:::ICAgICAgICAgICAgICAgKCdlcnJvcicsIHt9KSk6CiAgICAgICAgICAgICAgICBz
:::ZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSh0YWcsIGNvbmYpCgogICAgICAgICAg
:::ICAjIHNpbmNyb25pemFyIHZhbG9yZXMgZ3VhcmRhZG9zCiAgICAgICAgICAgIGZt
:::dCA9IEFKVVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FBQycpCiAgICAgICAgICAgIGlm
:::IGZtdCBub3QgaW4gRk9STUFUT1M6CiAgICAgICAgICAgICAgICBmbXQgPSAnQUFD
:::JwogICAgICAgICAgICBzZWxmLmNtYl9mb3JtYXRvLnNldChGT1JNQVRPU1tmbXRd
:::Wyd0ZXh0byddKQogICAgICAgICAgICBzZWxmLl9yZWNhcmdhcl9jYWxpZGFkZXMo
:::Zm10LCBBSlVTVEVTLmdldCgnY2FsaWRhZCcpKQogICAgICAgICAgICBjb29raWVz
:::ID0gc3RyKEFKVVNURVMuZ2V0KCdjb29raWVzJywgJycpIG9yICcnKS5zdHJpcCgp
:::Lmxvd2VyKCkKICAgICAgICAgICAgaWYgY29va2llcyBpbiBOQVZFR0FET1JFU19D
:::T09LSUVTOgogICAgICAgICAgICAgICAgc2VsZi5jbWJfY29va2llcy5zZXQoJ1Vz
:::YXIgY29va2llcyBkZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICArIGNvb2tpZXMuY2FwaXRhbGl6ZSgpKQogICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgc2VsZi5jbWJfY29va2llcy5zZXQoJ0F1dG9tw6F0aWNv
:::IChyZWNvbWVuZGFkbyknKQogICAgICAgICAgICAjIHJlZ2lzdHJhciBjb21ib2Jv
:::eCB0dGsgKGVsIGludmVudGFyaW8gZGUgZnVlbnRlcyBsb3Mgc2FsdGEpCiAgICAg
:::ICAgICAgIHNlbGYuX3JlZ19mICs9IFsodywgJ3VpJykgZm9yIHcgaW4KICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIChzZWxmLmNtYl90ZW1hLCBzZWxmLmNtYl9m
:::b3JtYXRvLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuY21iX2Nh
:::bGlkYWQsIHNlbGYuY21iX2Nvb2tpZXMpXQogICAgICAgICAgICAjIHYyLjI2OiBp
:::bnZlbnRhcmlvIGRlIGZ1ZW50ZXMgZGUgbGEgdmVudGFuYSBwcmluY2lwYWwKICAg
:::ICAgICAgICAgc2VsZi5fcmVnaXN0cmFyX2Z1ZW50ZXMoKQogICAgICAgICAgICAj
:::IHYyLjI3OiByZWN1cGVyYXIgZWwgZXN0YWRvIGd1YXJkYWRvIGRlbCBidXNjYWRv
:::cgogICAgICAgICAgICBzZWxmLl92ZXJfYnVzY2Fkb3Iobm90IEFKVVNURVMuZ2V0
:::KCdidXNjYWRvcl9vY3VsdG8nLCBGYWxzZSkpCgogICAgICAgICMgLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGhlbHBlcnMg
:::d2lkZ2V0cwogICAgICAgIGRlZiBfYm90b24oc2VsZiwgcGFkcmUsIHRleHRvLCBj
:::bWQsIHdpZHRoPU5vbmUsIGZ1ZW50ZT1Ob25lLAogICAgICAgICAgICAgICAgICAg
:::YWx0bz0xKToKICAgICAgICAgICAgaWYgZnVlbnRlIGlzIE5vbmU6CiAgICAgICAg
:::ICAgICAgICBmdWVudGUgPSBzZWxmLl9mdSgnYnRuJykKICAgICAgICAgICAgYiA9
:::IHRrLkJ1dHRvbihwYWRyZSwgdGV4dD10ZXh0bywgY29tbWFuZD1jbWQsIGZvbnQ9
:::ZnVlbnRlLAogICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nZmxhdCcs
:::IGJkPTAsIGN1cnNvcj0naGFuZDInLCBoZWlnaHQ9YWx0bywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZv
:::Y3VzPTApCiAgICAgICAgICAgIGlmIHdpZHRoOgogICAgICAgICAgICAgICAgYi5j
:::b25maWd1cmUod2lkdGg9d2lkdGgpCiAgICAgICAgICAgIGIuYmluZCgnPEVudGVy
:::PicsIGxhbWJkYSBlLCB3PWI6IHcuY29uZmlndXJlKAogICAgICAgICAgICAgICAg
:::Ymc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWydib3Rvbl9hY3QnXSkpCiAgICAg
:::ICAgICAgIGIuYmluZCgnPExlYXZlPicsIGxhbWJkYSBlLCB3PWI6IHcuY29uZmln
:::dXJlKAogICAgICAgICAgICAgICAgYmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxd
:::Wydib3RvbiddKSkKICAgICAgICAgICAgc2VsZi5fYnRucy5hcHBlbmQoYikKICAg
:::ICAgICAgICAgcmV0dXJuIGIKCiAgICAgICAgZGVmIF9wb25lcl9wbGFjZWhvbGRl
:::cihzZWxmKToKICAgICAgICAgICAgaWYgbm90IHNlbGYuZW50X3VybC5nZXQoKToK
:::ICAgICAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gVHJ1ZQogICAg
:::ICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmluc2VydCgwLCBQTEFDRUhPTERFUl9V
:::UkwpCgogICAgICAgIGRlZiBfbGltcGlhcl91cmwoc2VsZik6CiAgICAgICAgICAg
:::IHNlbGYuZW50X3VybC5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYu
:::ZW50X3VybC5mb2N1c19zZXQoKQoKICAgICAgICBkZWYgX3BlZ2FyX3VybChzZWxm
:::KToKICAgICAgICAgICAgIiIidjIuMTI6IHBlZ2EgZW4gZWwgY2FtcG8gbGEgVVJM
:::IGNvcGlhZGEgYWwgcG9ydGFwYXBlbGVzLgogICAgICAgICAgICBTaSBlbCBwb3J0
:::YXBhcGVsZXMgdHJhZSB0ZXh0byBjb24gdW4gZW5sYWNlIGRlbnRybyAocC4gZWou
:::CiAgICAgICAgICAgICdtaXJhIGVzdG8gaHR0cHM6Ly8uLi4nKSwgc2UgcXVlZGEg
:::c29sbyBjb24gZWwgZW5sYWNlLiIiIgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICB0ZXh0byA9IChzZWxmLmNsaXBib2FyZF9nZXQoKSBvciAnJykuc3Ry
:::aXAoKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgdGV4dG8gPSAnJwogICAgICAgICAgICBpZiBub3QgdGV4dG86CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9sb2coJ0VsIHBvcnRhcGFwZWxlcyBlc3TDoSB2YWPDrW8g
:::byBubyB0aWVuZSB0ZXh0by4nLAogICAgICAgICAgICAgICAgICAgICAgICAgICdh
:::dmlzbycpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgbSA9IHJl
:::LnNlYXJjaChyJ2h0dHBzPzovL1teXHMiXCddKycsIHRleHRvLCByZS5JKQogICAg
:::ICAgICAgICBpZiBtOgogICAgICAgICAgICAgICAgdGV4dG8gPSBtLmdyb3VwKDAp
:::CiAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxldGUoMCwgJ2VuZCcpCiAgICAg
:::ICAgICAgIHNlbGYuZW50X3VybC5pbnNlcnQoMCwgdGV4dG8pCiAgICAgICAgICAg
:::IHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5f
:::cmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5lbnRfdXJs
:::LmZvY3VzX3NldCgpCgogICAgICAgIGRlZiBfcmVzZXRfdXJsKHNlbGYpOgogICAg
:::ICAgICAgICAiIiJEZWphIGVsIGNhbXBvIGRlIFVSTCB2YWPDrW8gY29uIHN1IHBs
:::YWNlaG9sZGVyICh0cmFzIHVuIMOpeGl0bykuIiIiCiAgICAgICAgICAgIHNlbGYu
:::ZW50X3VybC5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuX2VuX3Bs
:::YWNlaG9sZGVyID0gVHJ1ZQogICAgICAgICAgICBzZWxmLl9wb25lcl9wbGFjZWhv
:::bGRlcigpCiAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigp
:::CgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGLD
:::unNxdWVkYSAodjIuMjYpCiAgICAgICAgZGVmIF9wb25lcl9waF9idXNxKHNlbGYp
:::OgogICAgICAgICAgICBpZiBub3Qgc2VsZi5lbnRfYnVzcS5nZXQoKToKICAgICAg
:::ICAgICAgICAgIHNlbGYuX2VuX3BoX2J1c3EgPSBUcnVlCiAgICAgICAgICAgICAg
:::ICBzZWxmLmVudF9idXNxLmluc2VydCgwLCBQTEFDRUhPTERFUl9CVVNRKQogICAg
:::ICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BoX2J1c3EoKQoKICAgICAgICBk
:::ZWYgX3JlZnJlc2Nhcl9waF9idXNxKHNlbGYpOgogICAgICAgICAgICB0ID0gVEVN
:::QVNbc2VsZi5fdGVtYV9hY3R1YWxdCiAgICAgICAgICAgIGlmIGdldGF0dHIoc2Vs
:::ZiwgJ19lbl9waF9idXNxJywgRmFsc2UpOgogICAgICAgICAgICAgICAgc2VsZi5l
:::bnRfYnVzcS5jb25maWd1cmUoZmc9dFsncGxhY2Vob2xkZXInXSkKICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuY29uZmlndXJl
:::KGZnPXRbJ3RleHRvJ10pCgogICAgICAgIGRlZiBfbGltcGlhcl9idXNxKHNlbGYp
:::OgogICAgICAgICAgICBzZWxmLmVudF9idXNxLmRlbGV0ZSgwLCAnZW5kJykKICAg
:::ICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IEZhbHNlCiAgICAgICAgICAgIHNl
:::bGYuX3JlZnJlc2Nhcl9waF9idXNxKCkKICAgICAgICAgICAgc2VsZi5lbnRfYnVz
:::cS5mb2N1c19zZXQoKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0gY29s
:::YXBzYXIgZWwgYnVzY2Fkb3IgKHYyLjI3KQogICAgICAgIGRlZiBfdmVyX2J1c2Nh
:::ZG9yKHNlbGYsIHZpc2libGUpOgogICAgICAgICAgICAiIiJNdWVzdHJhIHUgb2N1
:::bHRhIGVsIGdydXBvIGRlbCBidXNjYWRvciBkZSBjYW5jaW9uZXMuCiAgICAgICAg
:::ICAgIGdyaWRfcmVtb3ZlIHJlY3VlcmRhIGxhIHBvc2ljaW9uLCBhc2kgcXVlIGdy
:::aWQoKSBsYSByZXN0YXVyYQogICAgICAgICAgICB0YWwgY3VhbCBhbCB2b2x2ZXIg
:::YSBtb3N0cmFybG8uIEVsIGVzdGFkbyBzZSBndWFyZGEgZW4KICAgICAgICAgICAg
:::YWp1c3Rlcy5qc29uIChidXNjYWRvcl9vY3VsdG8pLiIiIgogICAgICAgICAgICBn
:::YiA9IHNlbGYuX3dnLmdldCgnZ2InKQogICAgICAgICAgICBpZiBnYiBpcyBOb25l
:::OgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIGlmIHZpc2libGU6
:::CiAgICAgICAgICAgICAgICBnYi5ncmlkKCkKICAgICAgICAgICAgICAgIHNlbGYu
:::YnRuX2J1c3FfdG9nZ2xlLmNvbmZpZ3VyZSh0ZXh0PSdPY3VsdGFyIGJ1c2NhZG9y
:::JykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGdiLmdyaWRfcmVt
:::b3ZlKCkKICAgICAgICAgICAgICAgIHNlbGYuYnRuX2J1c3FfdG9nZ2xlLmNvbmZp
:::Z3VyZSh0ZXh0PSdNb3N0cmFyIGJ1c2NhZG9yJykKCiAgICAgICAgZGVmIF9hbHRl
:::cm5hcl9idXNjYWRvcihzZWxmKToKICAgICAgICAgICAgb2N1bHRhciA9IG5vdCBi
:::b29sKEFKVVNURVMuZ2V0KCdidXNjYWRvcl9vY3VsdG8nLCBGYWxzZSkpCiAgICAg
:::ICAgICAgIEFKVVNURVNbJ2J1c2NhZG9yX29jdWx0byddID0gb2N1bHRhcgogICAg
:::ICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBzZWxmLl92ZXJf
:::YnVzY2Fkb3Iobm90IG9jdWx0YXIpCgogICAgICAgIGRlZiBfb25fYnVzcV9pbihz
:::ZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgaWYgZ2V0YXR0cihzZWxmLCAnX2Vu
:::X3BoX2J1c3EnLCBGYWxzZSk6CiAgICAgICAgICAgICAgICBzZWxmLmVudF9idXNx
:::LmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgICAgIHNlbGYuX2VuX3BoX2J1
:::c3EgPSBGYWxzZQogICAgICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BoX2J1
:::c3EoKQoKICAgICAgICBkZWYgX29uX2J1c3Ffb3V0KHNlbGYsIF9lPU5vbmUpOgog
:::ICAgICAgICAgICBpZiBub3Qgc2VsZi5lbnRfYnVzcS5nZXQoKToKICAgICAgICAg
:::ICAgICAgIHNlbGYuX2VuX3BoX2J1c3EgPSBUcnVlCiAgICAgICAgICAgICAgICBz
:::ZWxmLl9wb25lcl9waF9idXNxKCkKCiAgICAgICAgZGVmIF9idXNxdWVkYV92YWxp
:::ZGEoc2VsZik6CiAgICAgICAgICAgIGlmIGdldGF0dHIoc2VsZiwgJ19lbl9waF9i
:::dXNxJywgRmFsc2UpOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdFc2NyaWJl
:::IGFudGVzIGVsIG5vbWJyZSBkZSBsYSBjYW5jacOzbiBhICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnYnVzY2FyLicsICdhdmlzbycpCiAgICAgICAgICAgICAg
:::ICByZXR1cm4gTm9uZQogICAgICAgICAgICBxID0gc2VsZi5lbnRfYnVzcS5nZXQo
:::KS5zdHJpcCgpCiAgICAgICAgICAgIGlmIG5vdCBxOgogICAgICAgICAgICAgICAg
:::c2VsZi5fbG9nKCdMYSBiw7pzcXVlZGEgZXN0w6EgdmFjw61hLicsICdhdmlzbycp
:::CiAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICByZXR1cm4g
:::cQoKICAgICAgICBkZWYgX2FjY2lvbl9idXNjYXIoc2VsZik6CiAgICAgICAgICAg
:::IHEgPSBzZWxmLl9idXNxdWVkYV92YWxpZGEoKQogICAgICAgICAgICBpZiBub3Qg
:::cToKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9ndWFy
:::ZGFyKCkKICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAgICAg
:::ICAgICBzZWxmLl9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1
:::dGEgZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdpbnN0YWxhZG9yIHBh
:::cmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19idXNjYXIsIHsn
:::cSc6IHF9LAogICAgICAgICAgICAgICAgICAgICAgICAgICdCdXNjYW5kbyBlbiBZ
:::b3VUdWJlIE11c2ljLi4uJykKCiAgICAgICAgZGVmIF9oaWxvX2J1c2NhcihzZWxm
:::LCBjZmcpOgogICAgICAgICAgICAiIiJ2Mi4yNzogYnVzY2EgQ0FOQ0lPTkVTIGVu
:::IFlvdVR1YmUgTXVzaWMgKG11c2ljLnlvdXR1YmUuY29tCiAgICAgICAgICAgIGNv
:::biBlbCBmaWx0cm8gb2ZpY2lhbCDCq0NhbmNpb25lc8K7LCB1bmEgc29sYSBwZXRp
:::Y2lvbiBwbGFuYSkKICAgICAgICAgICAgeSBwdWJsaWNhICgncmVzdWx0YWRvcycs
:::IGl0ZW1zLCBjb25zdWx0YSkuIFNpIE11c2ljIG5vCiAgICAgICAgICAgIHJlc3Bv
:::bmRlIG8gbm8gdHJhZSBuYWRhLCByZWludGVudGEgZW4gWW91VHViZSAoeXRzZWFy
:::Y2gpCiAgICAgICAgICAgIHBhcmEgbm8gZGVqYXIgYWwgdXN1YXJpbyBzaW4gcmVz
:::dWx0YWRvcy4iIiIKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAg
:::ICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xh
:::LnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgcSA9IHN0cihjZmdbJ3En
:::XSkKICAgICAgICAgICAgbyA9IHsncXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3Mn
:::OiBUcnVlLAogICAgICAgICAgICAgICAgICdleHRyYWN0X2ZsYXQnOiBUcnVlLCAn
:::c29ja2V0X3RpbWVvdXQnOiAzMCwKICAgICAgICAgICAgICAgICAnbG9nZ2VyJzog
:::UkVHSVNUUk8sICdza2lwX2Rvd25sb2FkJzogVHJ1ZX0KICAgICAgICAgICAgX2Fu
:::dGlfYm90KG8pCiAgICAgICAgICAgIGl0ZW1zID0gW10KICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgbG9nKCdCdXNjYW5kbyDCqycgKyBxWzo2MF0gKyAn
:::wrsgZW4gWW91VHViZSBNdXNpYy4uLicsICdncmlzJykKICAgICAgICAgICAgICAg
:::IHVybF9tID0gKCdodHRwczovL211c2ljLnlvdXR1YmUuY29tL3NlYXJjaD9xPScK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICsgcXVvdGVfcGx1cyhxKSArICcmc3A9
:::JyArIFNQX0NBTkNJT05FU19ZVE0pCiAgICAgICAgICAgICAgICB3aXRoIFlUX0RM
:::UC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgICAgIGluZm8g
:::PSB5ZGwuZXh0cmFjdF9pbmZvKHVybF9tLCBkb3dubG9hZD1GYWxzZSkKICAgICAg
:::ICAgICAgICAgIGl0ZW1zID0gX2l0ZW1zX2RlX2J1c3F1ZWRhKGluZm8pCiAgICAg
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIGxv
:::ZygnWW91VHViZSBNdXNpYyBubyByZXNwb25kacOzICgnCiAgICAgICAgICAgICAg
:::ICAgICAgKyBzZWxmLl9tc2dfZXJyb3IoZSlbOjkwXSArICcpLicsICdhdmlzbycp
:::CiAgICAgICAgICAgIGlmIG5vdCBpdGVtczoKICAgICAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgICAgICBsb2coJ1BydWVibyBsYSBiw7pzcXVlZGEgZW4g
:::WW91VHViZS4uLicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICB3aXRoIFlU
:::X0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgICAgICAg
:::ICBpbmZvID0geWRsLmV4dHJhY3RfaW5mbygneXRzZWFyY2gxMjonICsgcSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZG93
:::bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgaXRlbXMgPSBfaXRlbXNf
:::ZGVfYnVzcXVlZGEoaW5mbykKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b24gYXMgZToKICAgICAgICAgICAgICAgICAgICBsb2coJ0xhIGLDunNxdWVkYSBm
:::YWxsw7M6ICcgKyBzZWxmLl9tc2dfZXJyb3IoZSksICdlcnJvcicpCiAgICAgICAg
:::ICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSk6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGxvZygnWW91VHViZSBwaWRpw7MgdmVyaWZpY2FjacOz
:::biBhIGxhIGLDunNxdWVkYTogJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2VuIMKrU2kgWW91VHViZSBibG9xdWVhOsK7IGVsaWdlIFVzYXIgY29va2llcyAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZGUgdHUgbmF2ZWdhZG9yIHkg
:::cmVpbnRlbnRhLicsICdncmlzJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgICMgdjIuMjc6IHJlbGxlbmFyIGVsIGNhbmFsIHF1ZSBsYSBiw7pzcXVl
:::ZGEgcGxhbmEgZGUgTXVzaWMKICAgICAgICAgICAgICAgICMgbm8gdHJhZSAob2Vt
:::YmVkIHDDumJsaWNvLCBlbiBwYXJhbGVsbywgYmVzdC1lZmZvcnQ6IHNpCiAgICAg
:::ICAgICAgICAgICAjIGZhbGxhLCBsYSBmaWxhIHF1ZWRhIGNvbiDCq+KAlMK7KQog
:::ICAgICAgICAgICAgICAgaWYgYW55KG5vdCBpdFsnY2FuYWwnXSBmb3IgaXQgaW4g
:::aXRlbXMpOgogICAgICAgICAgICAgICAgICAgIF9jb21wbGV0YXJfY2FuYWxlcyhp
:::dGVtc1s6MTJdKQogICAgICAgICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBp
:::dGVtc1s6MTJdLCBxKSkKCiAgICAgICAgZGVmIF9tb3N0cmFyX3Jlc3VsdGFkb3Mo
:::c2VsZiwgaXRlbXMsIGNvbnN1bHRhKToKICAgICAgICAgICAgIyB2Mi4yNzogc2kg
:::ZWwgYnVzY2Fkb3IgZXN0YWJhIGNvbGFwc2Fkbywgc2UgdnVlbHZlIGEgbW9zdHJh
:::cgogICAgICAgICAgICBpZiBpdGVtcyBhbmQgQUpVU1RFUy5nZXQoJ2J1c2NhZG9y
:::X29jdWx0bycpOgogICAgICAgICAgICAgICAgQUpVU1RFU1snYnVzY2Fkb3Jfb2N1
:::bHRvJ10gPSBGYWxzZQogICAgICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkK
:::ICAgICAgICAgICAgICAgIHNlbGYuX3Zlcl9idXNjYWRvcihUcnVlKQogICAgICAg
:::ICAgICBzZWxmLl9yZXN1bHRhZG9zX2J1c3EgPSBpdGVtcwogICAgICAgICAgICBz
:::ZWxmLnRydl9idXNxLmRlbGV0ZSgqc2VsZi50cnZfYnVzcS5nZXRfY2hpbGRyZW4o
:::KSkKICAgICAgICAgICAgZm9yIGksIGl0IGluIGVudW1lcmF0ZShpdGVtcyk6CiAg
:::ICAgICAgICAgICAgICBkdXIgPSBmbXRfdGllbShpdFsnZHVyJ10pIGlmIGl0Lmdl
:::dCgnZHVyJykgZWxzZSAn4oCUJwogICAgICAgICAgICAgICAgc2VsZi50cnZfYnVz
:::cS5pbnNlcnQoJycsICdlbmQnLCBpaWQ9c3RyKGkpLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgdmFsdWVzPShpdC5nZXQoJ3RpdHVsbycsICc/
:::JyksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGl0LmdldCgnY2FuYWwnKSBvciAn4oCUJywgZHVyKSkKICAgICAgICAgICAgaWYg
:::aXRlbXM6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coZid7bGVuKGl0ZW1zKX0g
:::cmVzdWx0YWRvcyBwYXJhIMKre2NvbnN1bHRhfcK7OiAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ3NlbGVjY2lvbmEgdW5hIChvIHZhcmlhcyBjb24gQ3RybCtj
:::bGljKSB5ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAncHVsc2EgwqtEZXNj
:::YXJnYXIgc2VsZWNjaW9uYWRhc8K7LicsICdvaycpCiAgICAgICAgICAgICAgICBz
:::ZWxmLnRydl9idXNxLnNlbGVjdGlvbl9zZXQoJzAnKQogICAgICAgICAgICBlbHNl
:::OgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdTaW4gcmVzdWx0YWRvcy4gUHJ1
:::ZWJhIGNvbiBvdHJhcyBwYWxhYnJhcy4nLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdhdmlzbycpCgogICAgICAgIGRlZiBfZmlsYXNfc2VsZWNjaW9uYWRhcyhz
:::ZWxmKToKICAgICAgICAgICAgIiIiVVJMcyBkZSBsYXMgZmlsYXMgZWxlZ2lkYXMg
:::ZGVsIGFyYm9sIGRlIGJ1c3F1ZWRhLiIiIgogICAgICAgICAgICB1cmxzID0gW10K
:::ICAgICAgICAgICAgZm9yIGlpZCBpbiBzZWxmLnRydl9idXNxLnNlbGVjdGlvbigp
:::OgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHVybHMu
:::YXBwZW5kKHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtpbnQoaWlkKV1bJ3VybCddKQog
:::ICAgICAgICAgICAgICAgZXhjZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwgVmFs
:::dWVFcnJvcik6CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBy
:::ZXR1cm4gdXJscwoKICAgICAgICBkZWYgX2FjY2lvbl9kZXNjX3NlbGVjY2lvbihz
:::ZWxmKToKICAgICAgICAgICAgdXJscyA9IHNlbGYuX2ZpbGFzX3NlbGVjY2lvbmFk
:::YXMoKQogICAgICAgICAgICBpZiBub3QgdXJsczoKICAgICAgICAgICAgICAgIHNl
:::bGYuX2xvZygnU2VsZWNjaW9uYSBhbnRlcyB1bmEgY2FuY2nDs24gZGUgbGEgbGlz
:::dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICcoQ3RybCtjbGljIHBhcmEg
:::dmFyaWFzKS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAg
:::ICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBpZiBZVF9ETFAgaXMg
:::Tm9uZToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygneXQtZGxwIG5vIGVzdMOh
:::IGluc3RhbGFkby4gRWplY3V0YSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2luc3RhbGFkb3IgcGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAg
:::ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgbiA9IGxlbih1cmxzKQogICAg
:::ICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fZGVzY2FyZ2FyLCB7J2xv
:::dGUnOiB1cmxzfSwKICAgICAgICAgICAgICAgICAgICAgICAgICBmJ0Rlc2Nhcmdh
:::bmRvIHtufSBjYW5jacOzbihlcykgZGUgbGEgYsO6c3F1ZWRhLi4uJykKCiAgICAg
:::ICAgZGVmIF9hY2Npb25fdXNhcl9yZXN1bHRhZG8oc2VsZiwgX2U9Tm9uZSk6CiAg
:::ICAgICAgICAgIHNlbCA9IHNlbGYudHJ2X2J1c3Euc2VsZWN0aW9uKCkKICAgICAg
:::ICAgICAgaWYgbm90IHNlbDoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnU2Vs
:::ZWNjaW9uYSB1bmEgY2FuY2nDs24gZGUgbGEgbGlzdGEgcHJpbWVyby4nLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaXQgPSBzZWxm
:::Ll9yZXN1bHRhZG9zX2J1c3FbaW50KHNlbFswXSldCiAgICAgICAgICAgIGV4Y2Vw
:::dCAoS2V5RXJyb3IsIEluZGV4RXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxldGUoMCwg
:::J2VuZCcpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5pbnNlcnQoMCwgaXRbJ3Vy
:::bCddKQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZhbHNlCiAg
:::ICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCiAgICAgICAg
:::ICAgIHNlbGYuX2xvZygnVVJMIHB1ZXN0YTogJyArIHN0cihpdC5nZXQoJ3RpdHVs
:::bycpIG9yICcnKSwgJ2dyaXMnKQoKICAgICAgICBkZWYgX29uX2RvYmxlX2NsaWNr
:::X3JlcyhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgc2VsZi5fYWNjaW9uX3Vz
:::YXJfcmVzdWx0YWRvKCkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGVtYQogICAgICAgIGRlZiBfYXBs
:::aWNhcl90ZW1hKHNlbGYpOgogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5fdGVt
:::YV9hY3R1YWxdCiAgICAgICAgICAgIHcgPSBzZWxmLl93ZwogICAgICAgICAgICBz
:::ZWxmLmNvbmZpZ3VyZShiZz10Wydmb25kbyddKQogICAgICAgICAgICBmb3Igbm9t
:::YnJlIGluICgnbWFyY28nLCAnZjAnLCAnZ3UnLCAnZ2YnLCAnZmMnLCAnZ2UnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnZ2InLCAnZmJ1JywgJ2ZyZXMnLCAn
:::ZmFjYycpOgogICAgICAgICAgICAgICAgd1tub21icmVdLmNvbmZpZ3VyZShiZz10
:::Wydmb25kbyddKQogICAgICAgICAgICBmb3IgbGYgaW4gKHdbJ2d1J10sIHdbJ2dm
:::J10sIHdbJ2dlJ10sIHdbJ2diJ10pOgogICAgICAgICAgICAgICAgbGYuY29uZmln
:::dXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICBm
:::b3Igbm9tYnJlIGluICgnbGJsX3RlbWEnLCAnbGJsX2ZtdCcsICdsYmxfY2FsJywg
:::J2xibF9jYXInKToKICAgICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25maWd1cmUo
:::Ymc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSkKICAgICAgICAgICAgc2VsZi5s
:::YmxfYnVzcS5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8yJ10p
:::CiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKGJnPXRb
:::J2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYubGJsX2Vz
:::dGFkby5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8yJ10pCiAg
:::ICAgICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUoCiAgICAgICAgICAgICAg
:::ICBiZz10WydjYW1wbyddLCBmZz10Wyd0ZXh0byddLCBpbnNlcnRiYWNrZ3JvdW5k
:::PXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICBoaWdobGlnaHRiYWNrZ3JvdW5k
:::PXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAgICAgICBoaWdobGlnaHRjb2xv
:::cj10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgIGRpc2FibGVkYmFja2dyb3Vu
:::ZD10WydjYW1wbyddLCBkaXNhYmxlZGZvcmVncm91bmQ9dFsndGV4dG8yJ10pCiAg
:::ICAgICAgICAgICMgdjIuMjc6IGVsIGNhbXBvIGRlbCBidXNjYWRvciB0YW1iaWVu
:::IHNlIGNvbG9yZWEgKGFudGVzIHNlCiAgICAgICAgICAgICMgcXVlZGFiYSBjb24g
:::ZWwgZm9uZG8gYmxhbmNvIGRlbCBzaXN0ZW1hIHkgZWwgdGV4dG8gY2xhcm8KICAg
:::ICAgICAgICAgIyBkZSBsb3MgdGVtYXMgT3NjdXJvL0FsYW5zIFRvdWNoIGVyYSBp
:::bnZpc2libGUpCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuY29uZmlndXJlKAog
:::ICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9dFsndGV4dG8nXSwgaW5z
:::ZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAgICAgICAgICAgaGlnaGxp
:::Z2h0YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAg
:::aGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10sCiAgICAgICAgICAgICAgICBkaXNh
:::YmxlZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwKICAgICAgICAgICAgICAgIGRpc2Fi
:::bGVkZm9yZWdyb3VuZD10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgc2VsZi5lbnRf
:::Y2FycGV0YS5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz10WydjYW1wbydd
:::LCBmZz10Wyd0ZXh0byddLCBpbnNlcnRiYWNrZ3JvdW5kPXRbJ3RleHRvJ10sCiAg
:::ICAgICAgICAgICAgICBoaWdobGlnaHRiYWNrZ3JvdW5kPXRbJ2NhbXBvX2JvcmRl
:::J10sCiAgICAgICAgICAgICAgICBoaWdobGlnaHRjb2xvcj10WydhY2VudG8nXSkK
:::ICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlci5jb25maWd1cmUoCiAgICAgICAg
:::ICAgICAgICBiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0byddLCBhY3RpdmViYWNr
:::Z3JvdW5kPXRbJ2ZvbmRvJ10sCiAgICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3Jv
:::dW5kPXRbJ3RleHRvJ10sIHNlbGVjdGNvbG9yPXRbJ2NhbXBvJ10pCiAgICAgICAg
:::ICAgIGZvciBiIGluIHNlbGYuX2J0bnM6CiAgICAgICAgICAgICAgICBiLmNvbmZp
:::Z3VyZShiZz10Wydib3RvbiddLCBmZz10Wydib3Rvbl90eHQnXSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGFjdGl2ZWJhY2tncm91bmQ9dFsnYm90b25fYWN0
:::J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5k
:::PXRbJ2JvdG9uX3R4dCddKQogICAgICAgICAgICAjIHYyLjI2LzI3OiBjaW50YSBy
:::b2phIHN1cGVyaW9yIHNvbG8gZW4gQWxhbnMgVG91Y2ggKGZpbGEgMAogICAgICAg
:::ICAgICAjIGRlbCBncmlkLCB0b2RvIGVsIGFuY2hvOyBncmlkX3JlbW92ZSB5IGdy
:::aWQoKSByZWN1ZXJkYW4gbGEKICAgICAgICAgICAgIyBwb3NpY2nDs24gYWwgY2Ft
:::YmlhciBkZSB0ZW1hKQogICAgICAgICAgICBpZiB0LmdldCgnY2ludGEnKToKICAg
:::ICAgICAgICAgICAgIHNlbGYuY2ludGEuY29uZmlndXJlKGJnPXRbJ2NpbnRhJ10s
:::IGhlaWdodD0yKQogICAgICAgICAgICAgICAgc2VsZi5jaW50YS5ncmlkKCkKICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYuY2ludGEuZ3JpZF9y
:::ZW1vdmUoKQogICAgICAgICAgICAjIHYyLjI2OiB0aXBvZ3JhZmlhIGRlbCB0ZW1h
:::IChtb25vIGVuIEFsYW5zIFRvdWNoKQogICAgICAgICAgICBmX21hcCA9IHsndWkn
:::OiBzZWxmLl9mdSgndWknKSwgJ2J0bic6IHNlbGYuX2Z1KCdidG4nKSwKICAgICAg
:::ICAgICAgICAgICAgICAgJ2J0bl9nJzogc2VsZi5fZnUoJ2J0bl9nJyksICdsb2cn
:::OiBzZWxmLl9mdSgnbG9nJyl9CiAgICAgICAgICAgIGZvciB3ZGcsIHJvbCBpbiBs
:::aXN0KGdldGF0dHIoc2VsZiwgJ19yZWdfZicsIFtdKSk6CiAgICAgICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICAgICAgaWYgd2RnLndpbmZvX2V4aXN0cygp
:::OgogICAgICAgICAgICAgICAgICAgICAgICB3ZGcuY29uZmlndXJlKGZvbnQ9Zl9t
:::YXBbcm9sXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29u
:::ZmlndXJlKGJnPXRbJ2xvZyddLCBmZz10Wydsb2dfdHh0J10sCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgaW5zZXJ0YmFja2dyb3VuZD10Wydsb2df
:::dHh0J10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCdp
:::bmZvJywgZm9yZWdyb3VuZD10Wydsb2dfdHh0J10pCiAgICAgICAgICAgIHNlbGYu
:::dHh0X2xvZy50YWdfY29uZmlndXJlKCdncmlzJywgZm9yZWdyb3VuZD10Wyd0ZXh0
:::bzInXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ3Rp
:::dHVsbycsIGZvcmVncm91bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZm9udD0oJ0NvbnNvbGFzJywgMTAsICdib2xk
:::JykpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCdvaycs
:::IGZvcmVncm91bmQ9dFsnb2snXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRh
:::Z19jb25maWd1cmUoJ2F2aXNvJywgZm9yZWdyb3VuZD10WydhdmlzbyddKQogICAg
:::ICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnZXJyb3InLCBmb3Jl
:::Z3JvdW5kPXRbJ2Vycm9yJ10pCiAgICAgICAgICAgIGVzdCA9IHNlbGYuX2VzdGls
:::bwogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdneC5UQ29tYm9ib3gnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGZpZWxkYmFja2dyb3VuZD10WydjYW1wbydd
:::LCBiYWNrZ3JvdW5kPXRbJ2JvdG9uJ10sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgZm9yZWdyb3VuZD10Wyd0ZXh0byddLCBhcnJvd2NvbG9yPXRbJ3RleHRvJ10s
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgYm9yZGVyY29sb3I9dFsnY2FtcG9f
:::Ym9yZGUnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBsaWdodGNvbG9yPXRb
:::J2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgZGFya2Nv
:::bG9yPXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::aW5zZXJ0Y29sb3I9dFsndGV4dG8nXSkKICAgICAgICAgICAgZXN0Lm1hcCgnZ3gu
:::VENvbWJvYm94JywKICAgICAgICAgICAgICAgICAgICBmaWVsZGJhY2tncm91bmQ9
:::WygncmVhZG9ubHknLCB0WydjYW1wbyddKV0sCiAgICAgICAgICAgICAgICAgICAg
:::Zm9yZWdyb3VuZD1bKCdyZWFkb25seScsIHRbJ3RleHRvJ10pXSkKICAgICAgICAg
:::ICAgZXN0LmNvbmZpZ3VyZSgnZ3guSG9yaXpvbnRhbC5UUHJvZ3Jlc3NiYXInLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHRyb3VnaGNvbG9yPXRbJ3Ryb3VnaCdd
:::LCBiYWNrZ3JvdW5kPXRbJ2FjZW50byddLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGJvcmRlcmNvbG9yPXRbJ2ZvbmRvJ10sIGxpZ2h0Y29sb3I9dFsnYWNlbnRv
:::J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgZGFya2NvbG9yPXRbJ2FjZW50
:::byddKQogICAgICAgICAgICAjIHYyLjI2OiBlc3RpbG8gZGVsIGFyYm9sIGRlIHJl
:::c3VsdGFkb3MgZGUgYnVzcXVlZGEKICAgICAgICAgICAgZXN0LmNvbmZpZ3VyZSgn
:::UmVzdWx0YWRvcy5UcmVldmlldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::YmFja2dyb3VuZD10WydjYW1wbyddLCBmaWVsZGJhY2tncm91bmQ9dFsnY2FtcG8n
:::XSwKICAgICAgICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPXRbJ3RleHRv
:::J10sIHJvd2hlaWdodD0yMiwKICAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdSZXN1
:::bHRhZG9zLlRyZWV2aWV3LkhlYWRpbmcnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGJhY2tncm91bmQ9dC5nZXQoJ3BhbmVsJywgdFsnYm90b24nXSksCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZm9yZWdyb3VuZD10Wyd0ZXh0byddLCByZWxp
:::ZWY9J2ZsYXQnLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5f
:::ZnUoJ3VpJykpCiAgICAgICAgICAgIGVzdC5tYXAoJ1Jlc3VsdGFkb3MuVHJlZXZp
:::ZXcnLAogICAgICAgICAgICAgICAgICAgIGJhY2tncm91bmQ9Wygnc2VsZWN0ZWQn
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB0LmdldCgnc2VsZWNj
:::aW9uJywgdFsnYWNlbnRvJ10pKV0sCiAgICAgICAgICAgICAgICAgICAgZm9yZWdy
:::b3VuZD1bKCdzZWxlY3RlZCcsIHRbJ2JvdG9uX3R4dCddKV0pCiAgICAgICAgICAg
:::IGVzdC5tYXAoJ1Jlc3VsdGFkb3MuVHJlZXZpZXcuSGVhZGluZycsCiAgICAgICAg
:::ICAgICAgICAgICAgYmFja2dyb3VuZD1bKCdhY3RpdmUnLCB0Wydib3Rvbl9hY3Qn
:::XSldKQogICAgICAgICAgICAjIHYyLjI2OiBzY3JvbGxiYXIgYSBqdWVnbyBjb24g
:::ZWwgdGVtYQogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdneC5WZXJ0aWNhbC5U
:::U2Nyb2xsYmFyJywKICAgICAgICAgICAgICAgICAgICAgICAgICB0cm91Z2hjb2xv
:::cj10Wyd0cm91Z2gnXSwgYmFja2dyb3VuZD10Wydib3RvbiddLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGJvcmRlcmNvbG9yPXRbJ2NhbXBvX2JvcmRlJ10sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgYXJyb3djb2xvcj10Wyd0ZXh0byddLCBs
:::aWdodGNvbG9yPXRbJ2JvdG9uJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ZGFya2NvbG9yPXRbJ2JvdG9uJ10pCiAgICAgICAgICAgIGVzdC5tYXAoJ2d4LlZl
:::cnRpY2FsLlRTY3JvbGxiYXInLAogICAgICAgICAgICAgICAgICAgIGJhY2tncm91
:::bmQ9WygnYWN0aXZlJywgdFsnYm90b25fYWN0J10pXSkKICAgICAgICAgICAgc2Vs
:::Zi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guYmFja2dyb3VuZCcsIHRb
:::J2NhbXBvJ10pCiAgICAgICAgICAgIHNlbGYub3B0aW9uX2FkZCgnKlRDb21ib2Jv
:::eCpMaXN0Ym94LmZvcmVncm91bmQnLCB0Wyd0ZXh0byddKQogICAgICAgICAgICBz
:::ZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlzdGJveC5mb250Jywgc2VsZi5f
:::ZnUoJ3VpJykpCiAgICAgICAgICAgIHNlbGYub3B0aW9uX2FkZCgnKlRDb21ib2Jv
:::eCpMaXN0Ym94LnNlbGVjdEJhY2tncm91bmQnLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgdFsnYm90b25fYWN0J10pCiAgICAgICAgICAgIHNlbGYub3B0aW9u
:::X2FkZCgnKlRDb21ib2JveCpMaXN0Ym94LnNlbGVjdEZvcmVncm91bmQnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgdFsnYm90b25fdHh0J10pCiAgICAgICAg
:::ICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCiAgICAgICAgICAgIHNl
:::bGYuX3JlZnJlc2Nhcl9waF9idXNxKCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNh
:::cl90ZW1hX29wY2lvbmVzKCkKCiAgICAgICAgZGVmIF9yZWZyZXNjYXJfcGxhY2Vo
:::b2xkZXIoc2VsZik6CiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2Fj
:::dHVhbF0KICAgICAgICAgICAgaWYgc2VsZi5fZW5fcGxhY2Vob2xkZXI6CiAgICAg
:::ICAgICAgICAgICBzZWxmLmVudF91cmwuY29uZmlndXJlKGZnPXRbJ3BsYWNlaG9s
:::ZGVyJ10pCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLmVu
:::dF91cmwuY29uZmlndXJlKGZnPXRbJ3RleHRvJ10pCgogICAgICAgICMgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGV2ZW50
:::b3MKICAgICAgICBkZWYgX2NvbmVjdGFyX2V2ZW50b3Moc2VsZik6CiAgICAgICAg
:::ICAgIHNlbGYuY21iX3RlbWEuYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBz
:::ZWxmLl9vbl90ZW1hKQogICAgICAgICAgICBzZWxmLmNtYl9mb3JtYXRvLmJpbmQo
:::Jzw8Q29tYm9ib3hTZWxlY3RlZD4+Jywgc2VsZi5fb25fZm9ybWF0bykKICAgICAg
:::ICAgICAgc2VsZi5jbWJfY2FsaWRhZC5iaW5kKCc8PENvbWJvYm94U2VsZWN0ZWQ+
:::PicsIGxhbWJkYSBlOiBzZWxmLl9ndWFyZGFyKCkpCiAgICAgICAgICAgIHNlbGYu
:::Y2hrX2VtYmViZXIuY29uZmlndXJlKGNvbW1hbmQ9c2VsZi5fZ3VhcmRhcikKICAg
:::ICAgICAgICAgc2VsZi5lbnRfdXJsLmJpbmQoJzxGb2N1c0luPicsIHNlbGYuX29u
:::X2ZvY3VzX3VybF9pbikKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmJpbmQoJzxG
:::b2N1c091dD4nLCBzZWxmLl9vbl9mb2N1c191cmxfb3V0KQogICAgICAgICAgICBz
:::ZWxmLmVudF91cmwuYmluZCgnPFJldHVybj4nLCBsYW1iZGEgZTogc2VsZi5fYWNj
:::aW9uX2Rlc2NhcmdhcigpKQogICAgICAgICAgICAjIHYyLjI2OiBidXNxdWVkYQog
:::ICAgICAgICAgICBzZWxmLmVudF9idXNxLmJpbmQoJzxGb2N1c0luPicsIHNlbGYu
:::X29uX2J1c3FfaW4pCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuYmluZCgnPEZv
:::Y3VzT3V0PicsIHNlbGYuX29uX2J1c3Ffb3V0KQogICAgICAgICAgICBzZWxmLmVu
:::dF9idXNxLmJpbmQoJzxSZXR1cm4+JywgbGFtYmRhIGU6IHNlbGYuX2FjY2lvbl9i
:::dXNjYXIoKSkKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5iaW5kKCc8RG91Ymxl
:::LTE+Jywgc2VsZi5fb25fZG9ibGVfY2xpY2tfcmVzKQogICAgICAgICAgICBzZWxm
:::LmVudF9jYXJwZXRhLmJpbmQoJzxGb2N1c091dD4nLCBzZWxmLl9vbl9jYXJwZXRh
:::X2VzY3JpdGEpCiAgICAgICAgICAgIHNlbGYucHJvdG9jb2woJ1dNX0RFTEVURV9X
:::SU5ET1cnLCBzZWxmLl9hbF9jZXJyYXIpCiAgICAgICAgICAgIHNlbGYuYmluZCgn
:::PENvbnRyb2wtdT4nLCBsYW1iZGEgZTogc2VsZi5fYWNjaW9uX2FjdHVhbGl6YXIo
:::KSkKICAgICAgICAgICAgc2VsZi5iaW5kKCc8Q29udHJvbC1sPicsIGxhbWJkYSBl
:::OiBzZWxmLl9saW1waWFyX2xvZygpKQogICAgICAgICAgICBzZWxmLmJpbmQoJzxD
:::b250cm9sLVU+JywgbGFtYmRhIGU6IHNlbGYuX2FjY2lvbl9hY3R1YWxpemFyKCkp
:::CgogICAgICAgIGRlZiBfb25fZm9jdXNfdXJsX2luKHNlbGYsIF9lPU5vbmUpOgog
:::ICAgICAgICAgICBpZiBzZWxmLl9lbl9wbGFjZWhvbGRlcjoKICAgICAgICAgICAg
:::ICAgIHNlbGYuZW50X3VybC5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgICAg
:::ICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZhbHNlCiAgICAgICAgICAgICAgICBz
:::ZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQoKICAgICAgICBkZWYgX29uX2Zv
:::Y3VzX3VybF9vdXQoc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGlmIG5vdCBz
:::ZWxmLmVudF91cmwuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9wbGFj
:::ZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgICAgIHNlbGYuX3BvbmVyX3BsYWNl
:::aG9sZGVyKCkKICAgICAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhv
:::bGRlcigpCgogICAgICAgIGRlZiBfb25fdGVtYShzZWxmLCBfZT1Ob25lKToKICAg
:::ICAgICAgICAgc2VsZi5fdGVtYV9hY3R1YWwgPSBzZWxmLmNtYl90ZW1hLmdldCgp
:::CiAgICAgICAgICAgIEFKVVNURVNbJ3RlbWEnXSA9IHNlbGYuX3RlbWFfYWN0dWFs
:::CiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3RlcygpCiAgICAgICAgICAgIHNlbGYu
:::X2FwbGljYXJfdGVtYSgpCgogICAgICAgIGRlZiBfb25fZm9ybWF0byhzZWxmLCBf
:::ZT1Ob25lKToKICAgICAgICAgICAgZm10ID0gc2VsZi5fZm10X2FjdHVhbCgpCiAg
:::ICAgICAgICAgIHNlbGYuX3JlY2FyZ2FyX2NhbGlkYWRlcyhmbXQpCiAgICAgICAg
:::ICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFj
:::aW9uLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIHRleHQ9J0ludHJvZHVjZSB1
:::bmEgVVJMIHkgcHVsc2EgRXN0aW1hci4nLAogICAgICAgICAgICAgICAgZmc9VEVN
:::QVNbc2VsZi5fdGVtYV9hY3R1YWxdWyd0ZXh0byddKQoKICAgICAgICBkZWYgX2Zt
:::dF9hY3R1YWwoc2VsZik6CiAgICAgICAgICAgIHRleHRvID0gc2VsZi5jbWJfZm9y
:::bWF0by5nZXQoKQogICAgICAgICAgICBmb3IgY2xhdmUsIGYgaW4gRk9STUFUT1Mu
:::aXRlbXMoKToKICAgICAgICAgICAgICAgIGlmIGZbJ3RleHRvJ10gPT0gdGV4dG86
:::CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGNsYXZlCiAgICAgICAgICAgIHJl
:::dHVybiAnQUFDJwoKICAgICAgICBkZWYgX3JlY2FyZ2FyX2NhbGlkYWRlcyhzZWxm
:::LCBjbGF2ZV9mbXQsIGNhbGlkYWRfcHJldmlhPU5vbmUpOgogICAgICAgICAgICBm
:::ID0gRk9STUFUT1NbY2xhdmVfZm10XQogICAgICAgICAgICBzZWxmLmNtYl9jYWxp
:::ZGFkWyd2YWx1ZXMnXSA9IGZbJ2NhbGlkYWRlcyddCiAgICAgICAgICAgIGlmIGNh
:::bGlkYWRfcHJldmlhIGFuZCBjYWxpZGFkX3ByZXZpYSBpbiBmWydjYWxpZGFkZXMn
:::XToKICAgICAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQuc2V0KGNhbGlkYWRf
:::cHJldmlhKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgc2VsZi5j
:::bWJfY2FsaWRhZC5zZXQoZlsnZGVmZWN0byddKQogICAgICAgICAgICBBSlVTVEVT
:::Wydmb3JtYXRvJ10gPSBjbGF2ZV9mbXQKICAgICAgICAgICAgQUpVU1RFU1snY2Fs
:::aWRhZCddID0gc2VsZi5jbWJfY2FsaWRhZC5nZXQoKQoKICAgICAgICBkZWYgX2d1
:::YXJkYXIoc2VsZik6CiAgICAgICAgICAgIEFKVVNURVNbJ2Zvcm1hdG8nXSA9IHNl
:::bGYuX2ZtdF9hY3R1YWwoKQogICAgICAgICAgICBBSlVTVEVTWydjYWxpZGFkJ10g
:::PSBzZWxmLmNtYl9jYWxpZGFkLmdldCgpCiAgICAgICAgICAgIEFKVVNURVNbJ2Vt
:::YmViZXInXSA9IGJvb2woc2VsZi52YXJfZW1iZWJlci5nZXQoKSkKICAgICAgICAg
:::ICAgQUpVU1RFU1snZGVzdGlubyddID0gc2VsZi5lbnRfY2FycGV0YS5nZXQoKS5z
:::dHJpcCgpCiAgICAgICAgICAgIHZhbCA9IHNlbGYuY21iX2Nvb2tpZXMuZ2V0KCkK
:::ICAgICAgICAgICAgQUpVU1RFU1snY29va2llcyddID0gKCcnIGlmIHZhbC5zdGFy
:::dHN3aXRoKCdBdXRvbcOhdGljbycpIGVsc2UKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHZhbC5yZXBsYWNlKCdVc2FyIGNvb2tpZXMgZGUgJywgJycp
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAuc3RyaXAoKS5sb3dl
:::cigpKQogICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQoKICAgICAgICBkZWYg
:::X29uX2NhcnBldGFfZXNjcml0YShzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAg
:::cCA9IFBhdGgob3MucGF0aC5leHBhbmR2YXJzKAogICAgICAgICAgICAgICAgc2Vs
:::Zi5lbnRfY2FycGV0YS5nZXQoKS5zdHJpcCgpLnN0cmlwKCciJykpKQogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICBwLm1rZGlyKHBhcmVudHM9VHJ1ZSwg
:::ZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAgICAgIEFKVVNURVNbJ2Rlc3Rpbm8n
:::XSA9IHN0cihwKQogICAgICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAg
:::ICAgICAgICAgZXhjZXB0IE9TRXJyb3IgYXMgZToKICAgICAgICAgICAgICAgIHNl
:::bGYuX2xvZyhmJ05vIHNlIHB1ZG8gdXNhciBlc2EgY2FycGV0YToge2V9JywgJ2Vy
:::cm9yJykKCiAgICAgICAgZGVmIF9jYW1iaWFyX2NhcnBldGEoc2VsZik6CiAgICAg
:::ICAgICAgIGFjdHVhbCA9IHNlbGYuZW50X2NhcnBldGEuZ2V0KCkuc3RyaXAoKSBv
:::ciBBSlVTVEVTWydkZXN0aW5vJ10KICAgICAgICAgICAgbnVldmEgPSBmaWxlZGlh
:::bG9nLmFza2RpcmVjdG9yeSgKICAgICAgICAgICAgICAgIHRpdGxlPSdFbGlnZSBs
:::YSBjYXJwZXRhIGRvbmRlIGd1YXJkYXIgbGFzIGRlc2NhcmdhcycsCiAgICAgICAg
:::ICAgICAgICBpbml0aWFsZGlyPWFjdHVhbCBpZiBvcy5wYXRoLmlzZGlyKGFjdHVh
:::bCkgZWxzZSBzdHIoUGF0aC5ob21lKCkpKQogICAgICAgICAgICBpZiBub3QgbnVl
:::dmE6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgUGF0aChudWV2YSkubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvciBhcyBlOgogICAg
:::ICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoJ0NhcnBldGEgbm8gdsOh
:::bGlkYScsIHN0cihlKSkKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAg
:::ICBzZWxmLmVudF9jYXJwZXRhLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAg
:::c2VsZi5lbnRfY2FycGV0YS5pbnNlcnQoMCwgbnVldmEpCiAgICAgICAgICAgIEFK
:::VVNURVNbJ2Rlc3Rpbm8nXSA9IG51ZXZhCiAgICAgICAgICAgIGd1YXJkYXJfYWp1
:::c3RlcygpCiAgICAgICAgICAgIHNlbGYuX2xvZygnQ2FycGV0YSBkZSBndWFyZGFk
:::bzogJyArIG51ZXZhLCAnZ3JpcycpCgogICAgICAgIGRlZiBfYWJyaXJfZGVzdGlu
:::byhzZWxmKToKICAgICAgICAgICAgcCA9IFBhdGgob3MucGF0aC5leHBhbmR2YXJz
:::KAogICAgICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YS5nZXQoKS5zdHJpcCgp
:::LnN0cmlwKCciJykpKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBw
:::Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAg
:::ZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAg
:::IGFicmlyX2NhcnBldGEocCkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gb3BjaW9uZXMgKHYyLjI1LCBhbWJvcyBTTykKICAg
:::ICAgICBkZWYgX2FicmlyX29wY2lvbmVzKHNlbGYpOgogICAgICAgICAgICB3ID0g
:::Z2V0YXR0cihzZWxmLCAnX3dpbl9vcCcsIE5vbmUpCiAgICAgICAgICAgIGlmIHcg
:::aXMgbm90IE5vbmUgYW5kIHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAg
:::ICB3LmRlaWNvbmlmeSgpCiAgICAgICAgICAgICAgICB3LmxpZnQoKQogICAgICAg
:::ICAgICAgICAgdy5mb2N1c19mb3JjZSgpCiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAg
:::ICAgICB3ID0gdGsuVG9wbGV2ZWwoc2VsZikKICAgICAgICAgICAgc2VsZi5fd2lu
:::X29wID0gdwogICAgICAgICAgICBzZWxmLl9vcF93ZyA9IHsnbGFiZWxzX3QnOiBb
:::XSwgJ2xhYmVsc18yJzogW119CiAgICAgICAgICAgIHcudGl0bGUoJ09wY2lvbmVz
:::IGRlIE11c2lrQUxBTicpCiAgICAgICAgICAgIHcuY29uZmlndXJlKGJnPXRbJ2Zv
:::bmRvJ10pCiAgICAgICAgICAgIHcucmVzaXphYmxlKEZhbHNlLCBGYWxzZSkKICAg
:::ICAgICAgICAgdy50cmFuc2llbnQoc2VsZikKICAgICAgICAgICAgbWFyY28gPSB0
:::ay5GcmFtZSh3LCBiZz10Wydmb25kbyddKQogICAgICAgICAgICBtYXJjby5wYWNr
:::KGZpbGw9J2JvdGgnLCBleHBhbmQ9VHJ1ZSwgcGFkeD0xNCwgcGFkeT0xMikKICAg
:::ICAgICAgICAgc2VsZi5fb3Bfd2dbJ21hcmNvJ10gPSBtYXJjbwoKICAgICAgICAg
:::ICAgbCA9IHRrLkxhYmVsKG1hcmNvLCB0ZXh0PSdPcGNpb25lcycsIGZvbnQ9c2Vs
:::Zi5fZnUoJ2J0bl9nJyksCiAgICAgICAgICAgICAgICAgICAgICAgICBhbmNob3I9
:::J3cnKQogICAgICAgICAgICBsLnBhY2soYW5jaG9yPSd3JykKICAgICAgICAgICAg
:::c2VsZi5fb3Bfd2dbJ2xhYmVsc190J10uYXBwZW5kKGwpCiAgICAgICAgICAgIGwg
:::PSB0ay5MYWJlbChtYXJjbywgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsIHdy
:::YXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxm
:::Ll9mdSgndWknKSwKICAgICAgICAgICAgICAgICAgICAgICAgIHRleHQ9ZidNdXNp
:::a0FMQU4gdntBUFBfVn0gICDCtyAgIHByb2dyYW1hIGVuOiAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGYne0FQUF9ESVJ9JykKICAgICAgICAgICAgbC5w
:::YWNrKGFuY2hvcj0ndycsIHBhZHk9KDIsIDEwKSkKICAgICAgICAgICAgc2VsZi5f
:::b3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBn
:::cnVwbzogRGVzY2FyZ2FzIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tCiAgICAgICAgICAgIGdkID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4
:::dD0nRGVzY2FyZ2FzJywgZm9udD1zZWxmLl9mdSgndWknKSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAg
:::ICAgICBnZC5wYWNrKGZpbGw9J3gnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYu
:::X29wX3dnWydnZCddID0gZ2QKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2NhcnBl
:::dGEgPSB0ay5MYWJlbChnZCwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgd3JhcGxl
:::bmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgZm9udD1zZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgc2VsZi5fb3Bf
:::bGJsX2NhcnBldGEuZ3JpZChyb3c9MCwgY29sdW1uPTAsIGNvbHVtbnNwYW49MywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J2V3
:::JywgcGFkeD04LCBwYWR5PSg4LCAyKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2db
:::J2xhYmVsc190J10uYXBwZW5kKHNlbGYuX29wX2xibF9jYXJwZXRhKQogICAgICAg
:::ICAgICBmb3AgPSB0ay5GcmFtZShnZCwgYmc9dFsnZm9uZG8nXSkKICAgICAgICAg
:::ICAgZm9wLmdyaWQocm93PTEsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNr
:::eT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDQp
:::KQogICAgICAgICAgICBzZWxmLl9vcF93Z1snZm9wJ10gPSBmb3AKICAgICAgICAg
:::ICAgc2VsZi5fYm90b24oZm9wLCAnQWJyaXIgY2FycGV0YSBkZSBtw7pzaWNhJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fb3BfYWJyaXJfY2FycGV0YSku
:::Z3JpZChyb3c9MCwgY29sdW1uPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MykK
:::ICAgICAgICAgICAgc2VsZi5fYm90b24oZm9wLCAnQ2FtYmlhciBjYXJwZXRhIGRl
:::IGRlc2Nhcmdhcy4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX29w
:::X2NhbWJpYXJfY2FycGV0YSkuZ3JpZChyb3c9MCwgY29sdW1uPTEsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBz
:::dGlja3k9J3cnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAgICAg
:::ICAgIHNlbGYuX2JvdG9uKGZvcCwgJ1Jlc3RhYmxlY2VyIGNhcnBldGEgcG9yIGRl
:::ZmVjdG8nLAogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcF9yZXNldF9j
:::YXJwZXRhKS5ncmlkKHJvdz0xLCBjb2x1bW49MCwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2x1bW5zcGFuPTIs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR5PSg4LCAwKSkKICAg
:::ICAgICAgICAgbCA9IHRrLkxhYmVsKGdkLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSds
:::ZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBm
:::b250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4
:::dD0nTGEgbcO6c2ljYSBzZSBndWFyZGEgZGlyZWN0YW1lbnRlIGVuIGVzYSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdjYXJwZXRhLCBzaW4gc3ViY2Fy
:::cGV0YXMuJykKICAgICAgICAgICAgbC5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29s
:::dW1uc3Bhbj0zLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAg
:::ICBwYWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18y
:::J10uYXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogUHJvZ3JhbWEg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAg
:::ICAgIGdwID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nUHJvZ3JhbWEnLCBm
:::b250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdwLnBhY2soZmls
:::bD0neCcsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2dwJ10gPSBn
:::cAogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdCA9IHRrLkxhYmVsKGdwLCBh
:::bmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScp
:::KQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdC5ncmlkKHJvdz0wLCBjb2x1
:::bW49MCwgY29sdW1uc3Bhbj0yLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9KDgsIDIpKQogICAgICAg
:::ICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQoc2VsZi5fb3BfbGJs
:::X2luc3QpCiAgICAgICAgICAgIGZwciA9IHRrLkZyYW1lKGdwLCBiZz10Wydmb25k
:::byddKQogICAgICAgICAgICBmcHIuZ3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVt
:::bnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAg
:::ICBwYWR5PSgyLCA0KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2ZwciddID0g
:::ZnByCiAgICAgICAgICAgIHNlbGYuX2JvdG9uKGZwciwgJ0FjdHVhbGl6YXIgLyBy
:::ZXBhcmFyIHByb2dyYW1hLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5fb3BjaW9uZXNfcmVpbnN0YWxhcikuZ3JpZChyb3c9MCwgY29sdW1uPTAsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAgICAgICAgbCA9IHRrLkxh
:::YmVsKGdwLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01
:::MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScp
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD0nQWJyZSBlbCBpbnN0YWxh
:::ZG9yIGVuIHVuYSB2ZW50YW5hIG51ZXZhOiAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdidXNjYSB2ZXJzaW9uZXMgbnVldmFzLCBpbnN0YWxhIGxvIHF1
:::ZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdmYWx0ZSAoeXQtZGxw
:::LCBGRm1wZWcuLi4pIHkgcmVwYXJhIGxvcyAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdpY29ub3MgeSBlbCBjb21hbmRvLiBFc3RhIHZlbnRhbmEgc2Ug
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnY2llcnJhIHkgZWwgcHJv
:::Z3JhbWEgc2UgYWJyZSBkZSBudWV2byAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdzb2xvLicpCiAgICAgICAgICAgIGwuZ3JpZChyb3c9MiwgY29sdW1u
:::PTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAg
:::ICAgICAgICAgcGFkeT0oMiwgOCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWyds
:::YWJlbHNfMiddLmFwcGVuZChsKQoKICAgICAgICAgICAgIyAtLS0gZ3J1cG86IERl
:::c2luc3RhbGFyIChTSUVNUFJFIGVsIMO6bHRpbW8pIC0tLS0tLS0tLS0tLS0tLS0K
:::ICAgICAgICAgICAgZ3ogPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdEZXNp
:::bnN0YWxhcicsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAg
:::Z3oucGFjayhmaWxsPSd4JywgcGFkeT0oNSwgMCkpCiAgICAgICAgICAgIHNlbGYu
:::X29wX3dnWydneiddID0gZ3oKICAgICAgICAgICAgYmRlcyA9IHRrLkJ1dHRvbihn
:::eiwgdGV4dD0nRGVzaW5zdGFsYXIgTXVzaWtBTEFOLi4uJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBjb21tYW5kPXNlbGYuX29wY2lvbmVzX2Rlc2luc3Rh
:::bGFyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUo
:::J2J0bicpLCByZWxpZWY9J2ZsYXQnLCBiZD0wLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGN1cnNvcj0naGFuZDInLCBiZz0nI2EwMzAzMCcsIGZnPScjZmZm
:::ZmZmJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmViYWNrZ3Jv
:::dW5kPScjYzA0MzQzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3Rp
:::dmVmb3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZvY3VzPTApCiAgICAgICAgICAg
:::IGJkZXMuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9OCwg
:::cGFkeT0oOCwgMiksCiAgICAgICAgICAgICAgICAgICAgICBpcGFkeT0zLCBpcGFk
:::eD04KQogICAgICAgICAgICBiZGVzLmJpbmQoJzxFbnRlcj4nLCBsYW1iZGEgZSwg
:::Yj1iZGVzOiBiLmNvbmZpZ3VyZShiZz0nI2MwNDM0MycpKQogICAgICAgICAgICBi
:::ZGVzLmJpbmQoJzxMZWF2ZT4nLCBsYW1iZGEgZSwgYj1iZGVzOiBiLmNvbmZpZ3Vy
:::ZShiZz0nI2EwMzAzMCcpKQogICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6
:::CiAgICAgICAgICAgICAgICB0eHRfYiA9ICgnQm9ycmEgZWwgcHJvZ3JhbWEgeSBz
:::dXMgZGF0b3MgKGluY2x1aWRvcyBzdSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnUHl0aG9uIHkgc3UgRkZtcGVnIHBvcnTDoXRpbGVzKSB5IGVsIGluc3RhbGFk
:::b3IgJwogICAgICAgICAgICAgICAgICAgICAgICAgJy5iYXQuIFR1IG3DunNpY2Eg
:::ZGVzY2FyZ2FkYSBOTyBzZSB0b2NhLicpCiAgICAgICAgICAgIGVsc2U6CiAgICAg
:::ICAgICAgICAgICB0eHRfYiA9ICgnQm9ycmEgZWwgcHJvZ3JhbWEsIGVsIGluc3Rh
:::bGFkb3IsIGVsIGljb25vIGRlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAn
:::ZXNjcml0b3JpbywgbGEgZW50cmFkYSBkZWwgbWVuw7osIGVsIGNvbWFuZG8gJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ8KrbXVzaWthbGFuwrsgeSBsb3MgYWp1
:::c3Rlcy4gVHUgbcO6c2ljYSBkZXNjYXJnYWRhICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdOTyBzZSB0b2NhLicpCiAgICAgICAgICAgIGwgPSB0ay5MYWJlbChn
:::eiwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsIHdyYXBsZW5ndGg9NTIwLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHRleHQ9dHh0X2IpCiAgICAgICAgICAgIGwu
:::Z3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3Jywg
:::cGFkeD04LAogICAgICAgICAgICAgICAgICAgcGFkeT0oMiwgOCkpCiAgICAgICAg
:::ICAgIHNlbGYuX29wX3dnWydsYWJlbHNfMiddLmFwcGVuZChsKQoKICAgICAgICAg
:::ICAgc2VsZi5fb3BfcmVmcmVzY2FyKCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNh
:::cl90ZW1hX29wY2lvbmVzKCkKICAgICAgICAgICAgIyB2Mi4yNjogcmVnaXN0cmFy
:::IGxhcyBmdWVudGVzIGRlIGVzdGEgdmVudGFuYSBwYXJhIGVsIGNhbWJpbwogICAg
:::ICAgICAgICAjIGRlIHRlbWEgZW4gdml2bwogICAgICAgICAgICBzZWxmLl9yZWdp
:::c3RyYXJfZnVlbnRlcyh3KQoKICAgICAgICBkZWYgX29wX3JlZnJlc2NhcihzZWxm
:::KToKICAgICAgICAgICAgdyA9IGdldGF0dHIoc2VsZiwgJ193aW5fb3AnLCBOb25l
:::KQogICAgICAgICAgICBpZiB3IGlzIE5vbmUgb3Igbm90IHcud2luZm9fZXhpc3Rz
:::KCk6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5fb3Bf
:::bGJsX2NhcnBldGEuY29uZmlndXJlKAogICAgICAgICAgICAgICAgdGV4dD0nQ2Fy
:::cGV0YSBkZSBkZXNjYXJnYXMgYWN0dWFsOlxuJwogICAgICAgICAgICAgICAgICAg
:::ICArIHN0cihBSlVTVEVTLmdldCgnZGVzdGlubycsICcnKSkpCiAgICAgICAgICAg
:::IGluc3QgPSBzZWxmLl9ydXRhX2luc3RhbGFkb3IoKQogICAgICAgICAgICBzZWxm
:::Ll9vcF9sYmxfaW5zdC5jb25maWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdJ
:::bnN0YWxhZG9yOiAnICsgKGluc3QgaWYgaW5zdCBlbHNlICdubyBlbmNvbnRyYWRv
:::JykpCgogICAgICAgIGRlZiBfb3BfYWJyaXJfY2FycGV0YShzZWxmKToKICAgICAg
:::ICAgICAgc2VsZi5fYWJyaXJfZGVzdGlubygpCiAgICAgICAgICAgIHNlbGYuX29w
:::X3JlZnJlc2NhcigpCgogICAgICAgIGRlZiBfb3BfY2FtYmlhcl9jYXJwZXRhKHNl
:::bGYpOgogICAgICAgICAgICBzZWxmLl9jYW1iaWFyX2NhcnBldGEoKQogICAgICAg
:::ICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQoKICAgICAgICBkZWYgX29wX3Jlc2V0
:::X2NhcnBldGEoc2VsZik6CiAgICAgICAgICAgIHBvcl9kZWZlY3RvID0gX2Rlc3Rp
:::bm9fcG9yX2RlZmVjdG8oKQogICAgICAgICAgICBBSlVTVEVTWydkZXN0aW5vJ10g
:::PSBzdHIocG9yX2RlZmVjdG8pCiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3Rlcygp
:::CiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZGVsZXRlKDAsICdlbmQnKQog
:::ICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgwLCBzdHIocG9yX2Rl
:::ZmVjdG8pKQogICAgICAgICAgICBzZWxmLl9sb2coJ0NhcnBldGEgZGUgZ3VhcmRh
:::ZG8gcmVzdGFibGVjaWRhOiAnCiAgICAgICAgICAgICAgICAgICAgICArIHN0cihw
:::b3JfZGVmZWN0byksICdncmlzJykKICAgICAgICAgICAgc2VsZi5fb3BfcmVmcmVz
:::Y2FyKCkKCiAgICAgICAgZGVmIF9hcGxpY2FyX3RlbWFfb3BjaW9uZXMoc2VsZik6
:::CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdfd2luX29wJywgTm9uZSkK
:::ICAgICAgICAgICAgaWYgdyBpcyBOb25lIG9yIG5vdCB3LndpbmZvX2V4aXN0cygp
:::OgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHQgPSBURU1BU1tz
:::ZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAgICAgd2cgPSBnZXRhdHRyKHNlbGYs
:::ICdfb3Bfd2cnLCB7fSkKICAgICAgICAgICAgZm9yIGsgaW4gKCdtYXJjbycsICdn
:::ZCcsICdncCcsICdneicsICdmb3AnLCAnZnByJyk6CiAgICAgICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICAgICAgd2dba10uY29uZmlndXJlKGJnPXRbJ2Zv
:::bmRvJ10pCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAg
:::ICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgZm9yIGsgaW4gKCdnZCcsICdn
:::cCcsICdneicpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::ICAgIHdnW2tdLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzIn
:::XSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAg
:::ICAgICAgICAgcGFzcwogICAgICAgICAgICBmb3IgbGJsIGluIHdnLmdldCgnbGFi
:::ZWxzX3QnLCAoKSk6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAg
:::ICAgICAgbGJsLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bydd
:::KQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::ICAgICAgICBwYXNzCiAgICAgICAgICAgIGZvciBsYmwgaW4gd2cuZ2V0KCdsYWJl
:::bHNfMicsICgpKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::ICAgICBsYmwuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMidd
:::KQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::ICAgICAgICBwYXNzCgogICAgICAgIGRlZiBfcnV0YV9pbnN0YWxhZG9yKHNlbGYp
:::OgogICAgICAgICAgICBwID0gc3RyKEFKVVNURVMuZ2V0KCdpbnN0YWxhZG9yJykg
:::b3IgJycpLnN0cmlwKCkKICAgICAgICAgICAgaWYgcCBhbmQgUGF0aChwKS5pc19m
:::aWxlKCk6CiAgICAgICAgICAgICAgICByZXR1cm4gcAogICAgICAgICAgICBpZiBv
:::cy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICBmb3IgZCBpbiAoUGF0aC5o
:::b21lKCkgLyAnRG93bmxvYWRzJywKICAgICAgICAgICAgICAgICAgICAgICAgICBQ
:::YXRoLmhvbWUoKSAvICdEZXNjYXJnYXMnLCBQYXRoLmhvbWUoKSk6CiAgICAgICAg
:::ICAgICAgICAgICAgYyA9IGQgLyAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0JwogICAg
:::ICAgICAgICAgICAgICAgIGlmIGMuaXNfZmlsZSgpOgogICAgICAgICAgICAgICAg
:::ICAgICAgICByZXR1cm4gc3RyKGMpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAg
:::ICAgICAgICBjID0gUGF0aC5ob21lKCkgLyAnTXVzaWtBTEFOLnNoJwogICAgICAg
:::ICAgICAgICAgaWYgYy5pc19maWxlKCk6CiAgICAgICAgICAgICAgICAgICAgcmV0
:::dXJuIHN0cihjKQogICAgICAgICAgICByZXR1cm4gTm9uZQoKICAgICAgICBkZWYg
:::X2J1c2Nhcl90ZXJtaW5hbChzZWxmKToKICAgICAgICAgICAgZm9yIHQgaW4gKCdx
:::dGVybWluYWwnLCAna29uc29sZScsICdnbm9tZS10ZXJtaW5hbCcsCiAgICAgICAg
:::ICAgICAgICAgICAgICAneGZjZTQtdGVybWluYWwnLCAnbWF0ZS10ZXJtaW5hbCcs
:::ICdseHRlcm1pbmFsJywKICAgICAgICAgICAgICAgICAgICAgICd0ZXJtaW5hdG9y
:::JywgJ2FsYWNyaXR0eScsICdraXR0eScsICd0aWxpeCcsICd4dGVybScsCiAgICAg
:::ICAgICAgICAgICAgICAgICAneC10ZXJtaW5hbC1lbXVsYXRvcicpOgogICAgICAg
:::ICAgICAgICAgcCA9IHNodXRpbC53aGljaCh0KQogICAgICAgICAgICAgICAgaWYg
:::cDoKICAgICAgICAgICAgICAgICAgICByZXR1cm4gcAogICAgICAgICAgICByZXR1
:::cm4gTm9uZQoKICAgICAgICBkZWYgX29wY2lvbmVzX3JlaW5zdGFsYXIoc2VsZik6
:::CiAgICAgICAgICAgIGluc3QgPSBzZWxmLl9ydXRhX2luc3RhbGFkb3IoKQogICAg
:::ICAgICAgICBpZiBub3QgaW5zdDoKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3gu
:::c2hvd2Vycm9yKAogICAgICAgICAgICAgICAgICAgICdBY3R1YWxpemFyIC8gcmVw
:::YXJhcicsCiAgICAgICAgICAgICAgICAgICAgJ05vIGVuY3VlbnRybyBlbCBpbnN0
:::YWxhZG9yIGRlIE11c2lrQUxBTi5cblxuJwogICAgICAgICAgICAgICAgICAgICsg
:::KCdWdWVsdmUgYSBkZXNjYXJnYXIgZWwgYXJjaGl2byAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdC4nCiAgICAgICAgICAgICAg
:::ICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQnIGVsc2UKICAgICAgICAgICAgICAg
:::ICAgICAgICAnVnVlbHZlIGEgaW5zdGFsYXJsbyBjb24gZWwgY29tYW5kbyBkZSB1
:::biBzb2xvICcKICAgICAgICAgICAgICAgICAgICAgICAncGFzbyBkZSBsYSBww6Fn
:::aW5hIGRlbCBwcm95ZWN0by4nKSkKICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICByID0gbWVzc2FnZWJveC5hc2t5ZXNubygKICAgICAgICAgICAgICAg
:::ICdBY3R1YWxpemFyIC8gcmVwYXJhcicsCiAgICAgICAgICAgICAgICAnU2UgYWJy
:::aXLDoSBlbCBpbnN0YWxhZG9yIGVuIHVuYSB2ZW50YW5hIG51ZXZhOlxuJwogICAg
:::ICAgICAgICAgICAgKyBpbnN0ICsgJ1xuXG4nCiAgICAgICAgICAgICAgICAnQ29t
:::cHJ1ZWJhIHNpIGhheSB2ZXJzacOzbiBudWV2YSwgaW5zdGFsYSBsbyBxdWUgZmFs
:::dGUgeSAnCiAgICAgICAgICAgICAgICAncmVwYXJhIGVsIHByb2dyYW1hLiBBbCB0
:::ZXJtaW5hciwgTXVzaWtBTEFOIHNlIGFicmUgZGUgJwogICAgICAgICAgICAgICAg
:::J251ZXZvIHkgZXN0YSB2ZW50YW5hIHNlIGNpZXJyYS5cblxuwr9Db250aW51YXI/
:::JykKICAgICAgICAgICAgaWYgbm90IHI6CiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAn
:::bnQnOgogICAgICAgICAgICAgICAgICAgIHN1YnByb2Nlc3MuUG9wZW4oWydjbWQn
:::LCAnL2MnLCAnc3RhcnQnLCAnJywgaW5zdF0sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBjbG9zZV9mZHM9VHJ1ZSkKICAgICAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgdGVybSA9IHNlbGYuX2J1c2Nhcl90
:::ZXJtaW5hbCgpCiAgICAgICAgICAgICAgICAgICAgaWYgbm90IHRlcm06CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBlbmNvbnRyw7MgbmluZ3Vu
:::YSB0ZXJtaW5hbC4gw4FicmVsbyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnZGVzZGUgdHUgdGVybWluYWw6XG4gIGJhc2ggIicgKyBpbnN0ICsgJyInKQog
:::ICAgICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgICAg
:::ICBvcmRlbiA9ICgnYmFzaCAiJDAiOyByYz0kPzsgaWYgWyAkcmMgLW5lIDAgXTsg
:::dGhlbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VjaG87IHJlYWQg
:::LXIgLXAgIltNdXNpa0FMQU5dIFB1bHNhIEVudGVyICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAncGFyYSBjZXJyYXIgZXN0YSB2ZW50YW5hLi4uIiBfOyBm
:::aTsgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICdleGl0ICRyYycpCiAg
:::ICAgICAgICAgICAgICAgICAgaWYgUGF0aCh0ZXJtKS5uYW1lID09ICdnbm9tZS10
:::ZXJtaW5hbCc6CiAgICAgICAgICAgICAgICAgICAgICAgIHN1YnByb2Nlc3MuUG9w
:::ZW4oW3Rlcm0sICctLScsICdiYXNoJywgJy1jJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgb3JkZW4sIGluc3RdLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0YXJ0X25ld19zZXNzaW9u
:::PVRydWUpCiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbdGVybSwgJy1lJywgJ2Jhc2gnLCAn
:::LWMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBv
:::cmRlbiwgaW5zdF0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93
:::ZXJyb3IoJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdObyBzZSBwdWRvIGFicmlyIGVsIGluc3RhbGFk
:::b3I6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc3Ry
:::KGUpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZGVz
:::dHJveSgpCiAgICAgICAgICAgIG9zLl9leGl0KDApCgogICAgICAgIGRlZiBfb3Bj
:::aW9uZXNfZGVzaW5zdGFsYXIoc2VsZik6CiAgICAgICAgICAgIGlmIG9zLm5hbWUg
:::PT0gJ250JzoKICAgICAgICAgICAgICAgIGJhc2UgPSBvcy5lbnZpcm9uLmdldCgn
:::QVBQREFUQScpIG9yIHN0cigKICAgICAgICAgICAgICAgICAgICBQYXRoLmhvbWUo
:::KSAvICdBcHBEYXRhJyAvICdSb2FtaW5nJykKICAgICAgICAgICAgICAgIGRldGFs
:::bGUgPSAoJyDCtyBFbCBwcm9ncmFtYSB5IHN1cyBkYXRvczogJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICArIHN0cihQYXRoKGJhc2UpIC8gJ011c2lrQUxBTicp
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICsgJyAoaW5jbHV5ZSBzdSBQeXRo
:::b24geSBzdSBGRm1wZWcgcG9ydMOhdGlsZXMpJykKICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgIGRldGFsbGUgPSAoJyDCtyBFbCBwcm9ncmFtYTogJyAr
:::IHN0cihBUFBfRElSKSArCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdcbiDC
:::tyBFbCBpbnN0YWxhZG9yOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICsg
:::c3RyKHNlbGYuX3J1dGFfaW5zdGFsYWRvcigpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIG9yIFBhdGguaG9tZSgpIC8gJ011c2lrQUxBTi5zaCcpICsK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3IEVsIGljb25vIGRlbCBl
:::c2NyaXRvcmlvIHkgbGEgZW50cmFkYSBkZWwgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnbWVuw7ogZGUgYXBsaWNhY2lvbmVzJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnXG4gwrcgRWwgY29tYW5kbyDCq211c2lrYWxhbsK7IChmaXNo
:::IHkgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAnfi8ubG9jYWwvYmluKScK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3IExvcyBhanVzdGVzIGd1
:::YXJkYWRvcycpCiAgICAgICAgICAgIHIgPSBtZXNzYWdlYm94LmFza3llc25vKAog
:::ICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFyIE11c2lrQUxBTicsCiAgICAgICAg
:::ICAgICAgICAnwr9TZWd1cm8gcXVlIHF1aWVyZXMgREVTSU5TVEFMQVIgTXVzaWtB
:::TEFOP1xuXG4nCiAgICAgICAgICAgICAgICAnU2UgZWxpbWluYXLDoTpcbicgKyBk
:::ZXRhbGxlICsgJ1xuXG4nCiAgICAgICAgICAgICAgICAnVHUgbcO6c2ljYSBkZXNj
:::YXJnYWRhIE5PIHNlIHRvY2EuIEVzdGEgdmVudGFuYSBzZSBjZXJyYXLDoSAnCiAg
:::ICAgICAgICAgICAgICAnYWwgdGVybWluYXI7IHBhcmEgdm9sdmVyIGEgdXNhciBl
:::bCBwcm9ncmFtYSwgaW5zdMOhbGFsbyAnCiAgICAgICAgICAgICAgICAnZGUgbnVl
:::dm8gY29tbyBsYSBwcmltZXJhIHZlei5cblxuwr9Db250aW51YXI/JykKICAgICAg
:::ICAgICAgaWYgbm90IHI6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgZmFsbG9zID0gX2Rlc2luc3RhbGFyX3Byb2dyYW1hKCkKICAgICAgICAgICAg
:::aWYgZmFsbG9zIGFuZCBvcy5uYW1lICE9ICdudCc6CiAgICAgICAgICAgICAgICBt
:::ZXNzYWdlYm94LnNob3d3YXJuaW5nKAogICAgICAgICAgICAgICAgICAgICdEZXNp
:::bnN0YWxhZG8gKGNvbiBhdmlzb3MpJywKICAgICAgICAgICAgICAgICAgICAnTXVz
:::aWtBTEFOIHNlIGhhIGRlc2luc3RhbGFkbywgcGVybyBubyBzZSBwdWRpZXJvbiAn
:::CiAgICAgICAgICAgICAgICAgICAgJ2JvcnJhciBlc3RvcyBhcmNoaXZvcyAoYsOz
:::cnJhbG9zIGEgbWFubyBzaSBxdWllcmVzKTpcblxuJwogICAgICAgICAgICAgICAg
:::ICAgICsgJ1xuJy5qb2luKCcgwrcgJyArIGYgZm9yIGYgaW4gZmFsbG9zWzo4XSkp
:::CiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNo
:::b3dpbmZvKAogICAgICAgICAgICAgICAgICAgICdEZXNpbnN0YWxhZG8nLAogICAg
:::ICAgICAgICAgICAgICAgICdNdXNpa0FMQU4gc2UgaGEgZGVzaW5zdGFsYWRvLlxu
:::XG7CoUhhc3RhIHByb250byEnKQogICAgICAgICAgICBpZiBvcy5uYW1lID09ICdu
:::dCc6CiAgICAgICAgICAgICAgICBfbGltcGllemFfZGlmZXJpZGFfd2luZG93cygp
:::CiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgpCiAgICAgICAgICAgIG9zLl9leGl0
:::KDApCgogICAgICAgIGRlZiBfYWxfY2VycmFyKHNlbGYpOgogICAgICAgICAgICBp
:::ZiBzZWxmLl9vY3VwYWRvIGFuZCBub3QgbWVzc2FnZWJveC5hc2tva2NhbmNlbCgK
:::ICAgICAgICAgICAgICAgICAgICAnU2FsaXInLCAnSGF5IHVuYSB0YXJlYSBlbiBj
:::dXJzby4gJwogICAgICAgICAgICAgICAgICAgICfCv1NlZ3VybyBxdWUgcXVpZXJl
:::cyBzYWxpcj8nKToKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBz
:::ZWxmLmRlc3Ryb3koKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSByZWdpc3RybyAobG9nKQogICAgICAg
:::IGRlZiBfbG9nKHNlbGYsIG1zZywgdGFnPSdpbmZvJyk6CiAgICAgICAgICAgIHNl
:::bGYudHh0X2xvZy5jb25maWd1cmUoc3RhdGU9J25vcm1hbCcpCiAgICAgICAgICAg
:::IG5fbGluZWFzID0gaW50KHNlbGYudHh0X2xvZy5pbmRleCgnZW5kLTFjJykuc3Bs
:::aXQoJy4nKVswXSkKICAgICAgICAgICAgaWYgbl9saW5lYXMgPiA5MDA6CiAgICAg
:::ICAgICAgICAgICBzZWxmLnR4dF9sb2cuZGVsZXRlKCcxLjAnLCAnMjAwLjAnKQog
:::ICAgICAgICAgICBzZWxmLnR4dF9sb2cuaW5zZXJ0KCdlbmQnLCBzdHIobXNnKSAr
:::ICdcbicsIHRhZykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnNlZSgnZW5kJykK
:::ICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nZGlzYWJs
:::ZWQnKQoKICAgICAgICBkZWYgX2xpbXBpYXJfbG9nKHNlbGYpOgogICAgICAgICAg
:::ICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdub3JtYWwnKQogICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cuZGVsZXRlKCcxLjAnLCAnZW5kJykKICAgICAgICAg
:::ICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nZGlzYWJsZWQnKQoKICAg
:::ICAgICBkZWYgX2JvbWJlYXJfY29sYShzZWxmKToKICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgd2hpbGUgVHJ1ZToKICAgICAgICAgICAgICAgICAgICBl
:::diA9IHNlbGYuY29sYS5nZXRfbm93YWl0KCkKICAgICAgICAgICAgICAgICAgICB0
:::aXBvID0gZXZbMF0KICAgICAgICAgICAgICAgICAgICBpZiB0aXBvID09ICdsb2cn
:::OgogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2coZXZbMV0sIGV2WzJd
:::KQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAncHJvZyc6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHBjdCwgdGV4dG8gPSBldlsxXSwgZXZbMl0KICAg
:::ICAgICAgICAgICAgICAgICAgICAgaWYgcGN0IGlzIE5vbmU6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0naW5kZXRl
:::cm1pbmF0ZScpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJh
:::LnN0YXJ0KDYwKQogICAgICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5zdG9wKCkKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKG1vZGU9J2Rl
:::dGVybWluYXRlJykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFy
:::cmEuY29uZmlndXJlKHZhbHVlPW1heCgwLCBtaW4oMTAwLCBwY3QpKSkKICAgICAg
:::ICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0
:::PXRleHRvKQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAnZXN0aW1h
:::Y2lvbic6CiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNp
:::b24uY29uZmlndXJlKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1l
:::dlsxXSwgZmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWydhY2VudG8nXSkKICAg
:::ICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ3Jlc3VsdGFkb3MnOgogICAg
:::ICAgICAgICAgICAgICAgICAgICAjIHYyLjI2OiBsbGVnYW4gbG9zIHJlc3VsdGFk
:::b3MgZGUgbGEgYnVzcXVlZGEKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5f
:::bW9zdHJhcl9yZXN1bHRhZG9zKGV2WzFdLCBldlsyXSkKICAgICAgICAgICAgICAg
:::ICAgICBlbGlmIHRpcG8gPT0gJ3ByZWd1bnRhcic6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgICMgdjIuMTQ6IGVsIGhpbG8gZGUgZGVzY2FyZ2EgcGlkZSB1bmEgZGVj
:::aXNpb24gYWwKICAgICAgICAgICAgICAgICAgICAgICAgIyB1c3VhcmlvIChyZWlu
:::dGVudGFyIGNvbiBjYWxpZGFkIG1hcyBiYWphKS4gTGEKICAgICAgICAgICAgICAg
:::ICAgICAgICAgIyByZXNwdWVzdGEgdmlhamEgcG9yIGxhIGNvbGEgcXVlIHRyYWUg
:::ZWwgZXZlbnRvLgogICAgICAgICAgICAgICAgICAgICAgICBfLCB0aXR1bG8sIHRl
:::eHRvLCByZXNwID0gZXYKICAgICAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm8o
:::dGl0dWxvLCB0ZXh0bykKICAgICAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHIgPSBGYWxzZQog
:::ICAgICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICByZXNwLnB1dF9ub3dhaXQoYm9vbChyKSkKICAgICAgICAgICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ2Zp
:::bic6CiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2Zpbl90YXJlYShldlsx
:::XSwgZXZbMl0sIGV2WzNdIGlmIGxlbihldikgPiAzIGVsc2UgJycpCiAgICAgICAg
:::ICAgIGV4Y2VwdCBxdWV1ZS5FbXB0eToKICAgICAgICAgICAgICAgIHBhc3MKICAg
:::ICAgICAgICAgc2VsZi5hZnRlcig4MCwgc2VsZi5fYm9tYmVhcl9jb2xhKQoKICAg
:::ICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLSB0YXJlYXMKICAgICAgICBkZWYgX2hhYmlsaXRhcl9hY2Npb25lcyhz
:::ZWxmLCBvbik6CiAgICAgICAgICAgIGVzdGFkbyA9ICdub3JtYWwnIGlmIG9uIGVs
:::c2UgJ2Rpc2FibGVkJwogICAgICAgICAgICBmb3IgYiBpbiAoc2VsZi5idG5fZGVz
:::Y2FyZ2FyLCBzZWxmLmJ0bl9jb21wcm9iYXIsCiAgICAgICAgICAgICAgICAgICAg
:::ICBzZWxmLmJ0bl9lc3RpbWFyLCBzZWxmLmJ0bl9jYW1iaWFyLCBzZWxmLmJ0bl9h
:::YnJpciwKICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyLCBzZWxm
:::LmJ0bl94LCBzZWxmLmJ0bl9vcGNpb25lcywKICAgICAgICAgICAgICAgICAgICAg
:::IHNlbGYuYnRuX2J1c2Nhciwgc2VsZi5idG5fYnVzcV94LAogICAgICAgICAgICAg
:::ICAgICAgICAgc2VsZi5idG5fZGVzY19zZWwsIHNlbGYuYnRuX3VzYXJfcmVzKToK
:::ICAgICAgICAgICAgICAgIGIuY29uZmlndXJlKHN0YXRlPWVzdGFkbywgY3Vyc29y
:::PSdoYW5kMicgaWYgb24gZWxzZSAnYXJyb3cnKQoKICAgICAgICBkZWYgX2luaWNp
:::YXIoc2VsZiwgb2JqZXRpdm8sIGNmZywgdGV4dG8pOgogICAgICAgICAgICBpZiBz
:::ZWxmLl9vY3VwYWRvOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdZYSBoYXkg
:::dW5hIHRhcmVhIGVuIGN1cnNvOyBlc3BlcmEgYSBxdWUgdGVybWluZS4nLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgICAgICBy
:::ZXR1cm4gRmFsc2UKICAgICAgICAgICAgc2VsZi5fb2N1cGFkbyA9IFRydWUKICAg
:::ICAgICAgICAgc2VsZi5faGFiaWxpdGFyX2FjY2lvbmVzKEZhbHNlKQogICAgICAg
:::ICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9dGV4dG8pCiAgICAg
:::ICAgICAgIHRocmVhZGluZy5UaHJlYWQodGFyZ2V0PW9iamV0aXZvLCBhcmdzPShj
:::ZmcsKSwgZGFlbW9uPVRydWUpLnN0YXJ0KCkKICAgICAgICAgICAgcmV0dXJuIFRy
:::dWUKCiAgICAgICAgZGVmIF9maW5fdGFyZWEoc2VsZiwgdGlwbywgb2ssIG1lbnNh
:::amU9JycpOgogICAgICAgICAgICBzZWxmLl9vY3VwYWRvID0gRmFsc2UKICAgICAg
:::ICAgICAgc2VsZi5faGFiaWxpdGFyX2FjY2lvbmVzKFRydWUpCiAgICAgICAgICAg
:::IHNlbGYuYmFycmEuc3RvcCgpCiAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmln
:::dXJlKG1vZGU9J2RldGVybWluYXRlJykKICAgICAgICAgICAgc2VsZi5iYXJyYS5j
:::b25maWd1cmUodmFsdWU9MCkKICAgICAgICAgICAgaWYgdGlwbyA9PSAnZGVzY2Fy
:::Z2EnIGFuZCBvazoKICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25m
:::aWd1cmUodGV4dD0nTGlzdG8uJykKICAgICAgICAgICAgICAgICMgTGEgZGVzY2Fy
:::Z2EgZnVlIGJpZW46IHNlIGxpbXBpYSBsYSBVUkwgcGFyYSBsYSBzaWd1aWVudGUu
:::CiAgICAgICAgICAgICAgICBzZWxmLl9yZXNldF91cmwoKQogICAgICAgICAgICBl
:::bGlmIG5vdCBvazoKICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25m
:::aWd1cmUodGV4dD0nVGVybWluYWRvIGNvbiBlcnJvcmVzLicpCiAgICAgICAgICAg
:::ICAgICBpZiB0aXBvID09ICdkZXNjYXJnYSc6CiAgICAgICAgICAgICAgICAgICAg
:::bWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAgICAgICAgICAgICdF
:::cnJvcicsIG1lbnNhamUgb3IgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIHRhcmVh
:::LiAnCiAgICAgICAgICAgICAgICAgICAgICAgICdSZXZpc2EgZWwgcmVnaXN0cm8g
:::cGFyYSBtw6FzIGRldGFsbGVzLicpCgogICAgICAgIGRlZiBfdXJsX3ZhbGlkYShz
:::ZWxmKToKICAgICAgICAgICAgaWYgc2VsZi5fZW5fcGxhY2Vob2xkZXI6CiAgICAg
:::ICAgICAgICAgICBzZWxmLl9sb2coJ1ByaW1lcm8gcGVnYSBsYSBVUkwgZGVsIHZp
:::ZGVvIGRlIFlvdVR1YmUuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVy
:::biBOb25lCiAgICAgICAgICAgIHUgPSBzZWxmLmVudF91cmwuZ2V0KCkuc3RyaXAo
:::KS5zdHJpcCgnIicpLnN0cmlwKCInIikKICAgICAgICAgICAgaWYgbm90IHU6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coJ0xhIFVSTCBlc3TDoSB2YWPDrWEuJywg
:::J2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAg
:::IGlmIG5vdCByZS5tYXRjaChyJ15odHRwcz86Ly8nLCB1LCByZS5JKToKICAgICAg
:::ICAgICAgICAgIGlmIHJlLm1hdGNoKHInXnd3d1wuJywgdSwgcmUuSSk6CiAgICAg
:::ICAgICAgICAgICAgICAgdSA9ICdodHRwczovLycgKyB1CiAgICAgICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRXNvIG5vIHBh
:::cmVjZSB1bmEgVVJMIChkZWJlIGVtcGV6YXIgcG9yICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2h0dHA6Ly8gbyBodHRwczovLyknLCAnZXJyb3InKQog
:::ICAgICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgICMgT0pP
:::OiBhcXXDrSBOTyBzZSBxdWl0YSBsaXN0PTsgc2kgbGEgVVJMIHRyYWUgdW5hIHBs
:::YXlsaXN0LAogICAgICAgICAgICAjIF9hY2Npb25fZGVzY2FyZ2FyIHByZWd1bnRh
:::csOhIHF1w6kgaGFjZXIgY29uIGVsbGEuCiAgICAgICAgICAgIHJldHVybiB1Cgog
:::ICAgICAgIGRlZiBfYWNjaW9uX2VzdGltYXIoc2VsZik6CiAgICAgICAgICAgIHVy
:::bCA9IHNlbGYuX3VybF92YWxpZGEoKQogICAgICAgICAgICBpZiBub3QgdXJsOgog
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIo
:::KQogICAgICAgICAgICBjZmcgPSB7J3VybCc6IHVybH0KICAgICAgICAgICAgc2Vs
:::Zi5faW5pY2lhcihzZWxmLl9oaWxvX2VzdGltYXIsIGNmZywgJ0VzdGltYW5kbyB0
:::YW1hw7FvLi4uJykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5jb25m
:::aWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdDYWxjdWxhbmRvLi4uJywgZmc9
:::VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWyd0ZXh0bzInXSkKCiAgICAgICAgZGVm
:::IF9hY2Npb25fZGVzY2FyZ2FyKHNlbGYpOgogICAgICAgICAgICB1cmwgPSBzZWxm
:::Ll91cmxfdmFsaWRhKCkKICAgICAgICAgICAgaWYgbm90IHVybDoKICAgICAgICAg
:::ICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAgICAg
:::ICAgICAgcGxheWxpc3QgPSBGYWxzZQogICAgICAgICAgICBpZiBlc191cmxfcGxh
:::eWxpc3QodXJsKToKICAgICAgICAgICAgICAgIHIgPSBtZXNzYWdlYm94LmFza3ll
:::c25vY2FuY2VsKAogICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4g4oCUIGxp
:::c3RhIGRlIHJlcHJvZHVjY2nDs24nLAogICAgICAgICAgICAgICAgICAgICdFc3Rh
:::IFVSTCBwZXJ0ZW5lY2UgYSB1bmEgbGlzdGEgZGUgcmVwcm9kdWNjacOzbi5cblxu
:::JwogICAgICAgICAgICAgICAgICAgICcgIFPDjSAg4oaSICBkZXNjYXJnYXIgbGEg
:::cGxheWxpc3QgY29tcGxldGFcbicKICAgICAgICAgICAgICAgICAgICAnICAgICAg
:::ICAgKHBhdXNhIGRlIDIgcyBlbnRyZSBjYW5jaW9uZXMpXG4nCiAgICAgICAgICAg
:::ICAgICAgICAgJyAgTk8gIOKGkiAgZGVzY2FyZ2FyIHNvbG8gZXN0YSBjYW5jacOz
:::blxuJwogICAgICAgICAgICAgICAgICAgICcgIENhbmNlbGFyICDihpIgIG5vIGRl
:::c2NhcmdhciBuYWRhJykKICAgICAgICAgICAgICAgIGlmIHIgaXMgTm9uZToKICAg
:::ICAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0Rlc2NhcmdhIGNhbmNlbGFkYS4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAg
:::ICAgICBpZiByOgogICAgICAgICAgICAgICAgICAgIHBsYXlsaXN0ID0gVHJ1ZQog
:::ICAgICAgICAgICAgICAgZWxpZiBlc19zb2xvX2xpc3RhKHVybCk6CiAgICAgICAg
:::ICAgICAgICAgICAgIyBFcyB1bmEgcGxheWxpc3QgcHVyYTogbm8gaGF5ICJ1bmEg
:::Y2FuY2nDs24iIGFow60KICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0Vz
:::YSBVUkwgZXMgdW5hIGxpc3RhIGNvbXBsZXRhOyBzZSBkZXNjYXJnYXLDoSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdlbnRlcmEuJywgJ2F2aXNvJykK
:::ICAgICAgICAgICAgICAgICAgICBwbGF5bGlzdCA9IFRydWUKICAgICAgICAgICAg
:::Y2ZnID0geyd1cmwnOiB1cmwsICdwbGF5bGlzdCc6IHBsYXlsaXN0fQogICAgICAg
:::ICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fZGVzY2FyZ2FyLCBjZmcsICdE
:::ZXNjYXJnYW5kby4uLicpCgogICAgICAgIGRlZiBfYWNjaW9uX2NvbXByb2Jhcihz
:::ZWxmKToKICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgIHNl
:::bGYuX2luaWNpYXIoc2VsZi5faGlsb19jb21wcm9iYXIsIHt9LAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdDb21wcm9iYW5kbyBsYSBjYXJwZXRhLi4uJykKCiAg
:::ICAgICAgZGVmIF9hY2Npb25fYWN0dWFsaXphcihzZWxmKToKICAgICAgICAgICAg
:::aWYgbm90IFlUX0RMUDoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygneXQtZGxw
:::IG5vIGVzdMOhIGluc3RhbGFkbzsgZWplY3V0YSAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdC4nLCAnZXJyb3InKQogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2Vs
:::Zi5faGlsb19hY3R1YWxpemFyLCB7fSwgJ0FjdHVhbGl6YW5kbyB5dC1kbHAuLi4n
:::KQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSBoaWxvcwogICAgICAgIGRlZiBfaGlsb19lc3RpbWFyKHNl
:::bGYsIGNmZyk6CiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAg
:::ICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5w
:::dXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxvZygn
:::eXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxh
:::cmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdl
:::c3RpbWFjaW9uJywgJ3l0LWRscCBubyBkaXNwb25pYmxlJykpCiAgICAgICAgICAg
:::ICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBsb2coJ09idGVuaWVuZG8g
:::aW5mb3JtYWNpw7NuIGRlbCB2aWRlby4uLicsICdncmlzJykKICAgICAgICAgICAg
:::ICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dhcm5pbmdzJzogVHJ1ZSwgJ25v
:::cGxheWxpc3QnOiBUcnVlLAogICAgICAgICAgICAgICAgICAgICAnc29ja2V0X3Rp
:::bWVvdXQnOiAzMCwgJ2xvZ2dlcic6IFJFR0lTVFJPfQogICAgICAgICAgICAgICAg
:::X2FudGlfYm90KG8pCiAgICAgICAgICAgICAgICBpZiBlc191cmxfcGxheWxpc3Qo
:::Y2ZnWyd1cmwnXSk6CiAgICAgICAgICAgICAgICAgICAgbG9nKCcobGEgVVJMIGNv
:::bnRpZW5lIHVuYSBwbGF5bGlzdDogbGEgZXN0aW1hY2nDs24gZXMgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAnc29sbyBkZWwgdmlkZW8gcGVnYWRvKScsICdncmlz
:::JykKICAgICAgICAgICAgICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5
:::ZGw6CiAgICAgICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8o
:::Y2ZnWyd1cmwnXSwgZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgICAgICBkdXIg
:::PSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICAgICAgaWYgbm90IGR1
:::cjoKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gb2J0ZW5lciBs
:::YSBkdXJhY2nDs24gZGVsIHZpZGVvLicsICdlcnJvcicpCiAgICAgICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ1NpbiBkYXRvcyBwYXJhIGVz
:::dGltYXInKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAg
:::ICAgIGNsYXZlID0gc2VsZi5fZm10X2FjdHVhbF9zb2xvKEFKVVNURVMuZ2V0KCdm
:::b3JtYXRvJywgJ0FBQycpKQogICAgICAgICAgICAgICAgdGFtID0gZXN0aW1hcl9i
:::eXRlcyhkdXIsIGNsYXZlLCBBSlVTVEVTLmdldCgnY2FsaWRhZCcpLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBib29sKEFKVVNURVMuZ2V0KCdl
:::bWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAgICAgICAgdGl0dWxvID0gc3RyKGlu
:::Zm8uZ2V0KCd0aXRsZScpIG9yICcnKVs6NzBdCiAgICAgICAgICAgICAgICBpZiB0
:::aXR1bG86CiAgICAgICAgICAgICAgICAgICAgbG9nKCfimaogJyArIHRpdHVsbywg
:::J3RpdHVsbycpCiAgICAgICAgICAgICAgICB0ZXh0byA9IChmJ357dGFtIC8gMTA0
:::ODU3NjouMWZ9IE1CIMK3ICcKICAgICAgICAgICAgICAgICAgICAgICAgIGYnZHVy
:::YWNpw7NuIHtmbXRfdGllbShkdXIpfSDCtyAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICBmJ3tjbGF2ZX0ge0FKVVNURVMuZ2V0KCJjYWxpZGFkIiwgIiIpfScucnN0
:::cmlwKCkpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNpb24nLCB0
:::ZXh0bykpCiAgICAgICAgICAgICAgICBsb2coJ0VzdGltYWNpw7NuOiAnICsgdGV4
:::dG8sICdvaycpCiAgICAgICAgICAgICAgICBsb2coJ0VsIHRhbWHDsW8gcmVhbCBw
:::dWVkZSB2YXJpYXIgYWxnbyBzZWfDum4gbGEgZnVlbnRlLicsCiAgICAgICAgICAg
:::ICAgICAgICAgJ2dyaXMnKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFz
:::IGU6CiAgICAgICAgICAgICAgICBsb2coZidObyBzZSBwdWRvIGVzdGltYXI6IHtz
:::ZWxmLl9tc2dfZXJyb3IoZSl9JywgJ2Vycm9yJykKICAgICAgICAgICAgICAgIGNv
:::bGEucHV0KCgnZXN0aW1hY2lvbicsICdObyBzZSBwdWRvIGVzdGltYXInKSkKICAg
:::ICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmlu
:::JywgJ2VzdGltYWNpb24nLCBUcnVlLCAnJykpCgogICAgICAgIGRlZiBfZm10X2Fj
:::dHVhbF9zb2xvKHNlbGYsIGNsYXZlKToKICAgICAgICAgICAgcmV0dXJuIGNsYXZl
:::IGlmIGNsYXZlIGluIEZPUk1BVE9TIGVsc2UgJ0FBQycKCiAgICAgICAgZGVmIF9k
:::ZXNjYXJnYXJfdW5hKHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJl
:::YmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKToK
:::ICAgICAgICAgICAgIiIiRGVzY2FyZ2EgeSBjb252aWVydGUgVU5BIFVSTC4gRGV2
:::dWVsdmUgZWwgUGF0aCBmaW5hbCBvIE5vbmUuIiIiCiAgICAgICAgICAgIGlmIGNs
:::YXZlID09ICdXTUEnOgogICAgICAgICAgICAgICAgcmV0dXJuIGRlc2Nhcmdhcl93
:::bWEodXJsLCBjYWxpZGFkX2FyZywgZGVzdGlubywgZW1iZWJlciwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEpWzFdCiAgICAgICAgICAg
:::IGlmIGNsYXZlID09ICdBVkknOgogICAgICAgICAgICAgICAgcmV0dXJuIGRlc2Nh
:::cmdhcl9hdmkodXJsLCBkZXN0aW5vLCBjb2xhKVsxXQogICAgICAgICAgICByZXR1
:::cm4gZGVzY2FyZ2FyX2F1ZGlvKHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBkZXN0
:::aW5vLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGNvbGEpWzFdCgogICAgICAgIGRlZiBfZGVzY2FyZ2FyX2xvdGUoc2VsZiwgdXJs
:::cywgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZGVzdGlubywgY29sYSwgdGl0dWxvcz1Ob25lLCB0aXR1bG9f
:::cGw9Tm9uZSk6CiAgICAgICAgICAgICIiIkJhamEgdW5hIGxpc3RhIGRlIFVSTHMg
:::dW5hIGEgdW5hLCBjb24gMiBzIGRlIGRlc2NhbnNvIGVudHJlCiAgICAgICAgICAg
:::IGNhbmNpb25lcyBwYXJhIG5vIHNhdHVyYXIgYSBZb3VUdWJlLiBTaXJ2ZSBhIGxh
:::cyBwbGF5bGlzdHMKICAgICAgICAgICAgKHYyLjE1KSB5IGEgbGFzIGRlc2Nhcmdh
:::cyBtdWx0aXBsZXMgZGUgbGEgYnVzcXVlZGEgKHYyLjI2KS4KICAgICAgICAgICAg
:::RGV2dWVsdmUgKGRlc2NhcmdhZGFzLCB0b3RhbCkuIiIiCiAgICAgICAgICAgIGRl
:::ZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCds
:::b2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRvdGFsID0gbGVuKHVybHMpCiAgICAg
:::ICAgICAgIGlmIHRpdHVsb19wbDoKICAgICAgICAgICAgICAgIGxvZyhmJ1BsYXls
:::aXN0IMKre3RpdHVsb19wbH3CuyDigJQge3RvdGFsfSB2w61kZW8ocykuJywgJ3Rp
:::dHVsbycpCiAgICAgICAgICAgIG9rYXMgPSAwCiAgICAgICAgICAgIGZhbGxvcyA9
:::IFtdCiAgICAgICAgICAgIGZvciBpLCB1IGluIGVudW1lcmF0ZSh1cmxzKToKICAg
:::ICAgICAgICAgICAgIHRpdCA9ICh0aXR1bG9zW2ldIGlmIHRpdHVsb3MgYW5kIGkg
:::PCBsZW4odGl0dWxvcykKICAgICAgICAgICAgICAgICAgICAgICBhbmQgdGl0dWxv
:::c1tpXSBlbHNlIHUpWzo3MF0KICAgICAgICAgICAgICAgIGlmIGk6CiAgICAgICAg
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
:::YWxsb3MuYXBwZW5kKHRpdCkKICAgICAgICAgICAgbG9nKGYnTGlzdGEgdGVybWlu
:::YWRhOiB7b2thc30gZGUge3RvdGFsfSBkZXNjYXJnYWRhKHMpLicsCiAgICAgICAg
:::ICAgICAgICAnb2snIGlmIG5vdCBmYWxsb3MgZWxzZSAnYXZpc28nKQogICAgICAg
:::ICAgICBpZiBmYWxsb3M6CiAgICAgICAgICAgICAgICBsb2coJ1NpbiBkZXNjYXJn
:::YXI6ICcKICAgICAgICAgICAgICAgICAgICArICcgwrcgJy5qb2luKGZbOjQwXSBm
:::b3IgZiBpbiBmYWxsb3NbOjhdKQogICAgICAgICAgICAgICAgICAgICsgKCcuLi4n
:::IGlmIGxlbihmYWxsb3MpID4gOCBlbHNlICcnKSwgJ2dyaXMnKQogICAgICAgICAg
:::ICByZXR1cm4gb2thcywgdG90YWwKCiAgICAgICAgZGVmIF9kZXNjYXJnYXJfcGxh
:::eWxpc3Qoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVzdGlubywgY29sYSk6CiAg
:::ICAgICAgICAgICIiIkJhamEgdW5hIGxpc3RhIGVudGVyYSBkZSBZb3VUdWJlLCB1
:::bmEgY2FuY2lvbiB0cmFzIG90cmEuCiAgICAgICAgICAgIERldnVlbHZlIChkZXNj
:::YXJnYWRhcywgdG90YWwpLiIiIgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2lu
:::Zm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgog
:::ICAgICAgICAgICBsb2coJ0xleWVuZG8gbGEgbGlzdGEgZGUgcmVwcm9kdWNjacOz
:::bi4uLicsICdncmlzJykKICAgICAgICAgICAgbyA9IHsncXVpZXQnOiBUcnVlLCAn
:::bm9fd2FybmluZ3MnOiBUcnVlLAogICAgICAgICAgICAgICAgICdleHRyYWN0X2Zs
:::YXQnOiAnaW5fcGxheWxpc3QnLCAnc29ja2V0X3RpbWVvdXQnOiAzMCwKICAgICAg
:::ICAgICAgICAgICAnbG9nZ2VyJzogUkVHSVNUUk99CiAgICAgICAgICAgIF9hbnRp
:::X2JvdChvKQogICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMg
:::eWRsOgogICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJs
:::LCBkb3dubG9hZD1GYWxzZSkKICAgICAgICAgICAgZW50cmFkYXMgPSBsaXN0KGlu
:::Zm8uZ2V0KCdlbnRyaWVzJykgb3IgW10pCiAgICAgICAgICAgIGlmIG5vdCBlbnRy
:::YWRhczoKICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgdmlvIG5pbmd1bmEgY2Fu
:::Y2nDs24gZW4gbGEgbGlzdGE7IHNlIGludGVudGEgJwogICAgICAgICAgICAgICAg
:::ICAgICdjb21vIHZpZGVvIHN1ZWx0by4nLCAnYXZpc28nKQogICAgICAgICAgICAg
:::ICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEoc2luX3BsYXlsaXN0KHVy
:::bClbMF0sIGNsYXZlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKQog
:::ICAgICAgICAgICAgICAgcmV0dXJuICgxIGlmIGFyY2hpdm8gZWxzZSAwKSwgMQog
:::ICAgICAgICAgICB0aXR1bG9fcGwgPSBzdHIoaW5mby5nZXQoJ3RpdGxlJykgb3Ig
:::J2xpc3RhJylbOjcwXQogICAgICAgICAgICB1cmxzLCB0aXR1bG9zID0gW10sIFtd
:::CiAgICAgICAgICAgIGZvciBlIGluIGVudHJhZGFzOgogICAgICAgICAgICAgICAg
:::dSA9IHN0cihlLmdldCgnd2VicGFnZV91cmwnKSBvciBlLmdldCgndXJsJykgb3Ig
:::JycpCiAgICAgICAgICAgICAgICBpZiB1IGFuZCBub3QgdS5zdGFydHN3aXRoKCdo
:::dHRwJyk6CiAgICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0
:::dWJlLmNvbS93YXRjaD92PScgKyB1CiAgICAgICAgICAgICAgICBpZiBub3QgdSBh
:::bmQgZS5nZXQoJ2lkJyk6CiAgICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczov
:::L3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyBzdHIoZVsnaWQnXSkKICAgICAg
:::ICAgICAgICAgIGlmIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAg
:::ICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAgdXJscy5hcHBlbmQo
:::dSkKICAgICAgICAgICAgICAgIHRpdHVsb3MuYXBwZW5kKHN0cihlLmdldCgndGl0
:::bGUnKSBvciB1IG9yICc/JylbOjcwXSkKICAgICAgICAgICAgcmV0dXJuIHNlbGYu
:::X2Rlc2Nhcmdhcl9sb3RlKHVybHMsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJl
:::ciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRlc3Rp
:::bm8sIGNvbGEsIHRpdHVsb3M9dGl0dWxvcywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRpdHVsb19wbD10aXR1bG9fcGwpCgogICAgICAg
:::IGRlZiBfaGlsb19kZXNjYXJnYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29s
:::YSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6
:::CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAg
:::ICAgICAgIyB2Mi4yNjogY2ZnIHB1ZWRlIHRyYWVyICdsb3RlJyAoZGVzY2FyZ2Fz
:::IGRlIGxhIGJ1c3F1ZWRhKQogICAgICAgICAgICAjIHNpbiAndXJsJyBpbmRpdmlk
:::dWFsCiAgICAgICAgICAgIHVybCA9IGNmZy5nZXQoJ3VybCcsICcnKQogICAgICAg
:::ICAgICBjbGF2ZSA9IHNlbGYuX2ZtdF9hY3R1YWxfc29sbyhBSlVTVEVTLmdldCgn
:::Zm9ybWF0bycsICdBQUMnKSkKICAgICAgICAgICAgY2FsaWRhZCA9IEFKVVNURVMu
:::Z2V0KCdjYWxpZGFkJywgJzEyOGsnKQogICAgICAgICAgICBlbWJlYmVyID0gYm9v
:::bChBSlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUpKQogICAgICAgICAgICBkZXN0
:::aW5vID0gUGF0aChvcy5wYXRoLmV4cGFuZHZhcnMoCiAgICAgICAgICAgICAgICBz
:::dHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVmZWN0bygp
:::KSkpKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpZiBZVF9ETFAg
:::aXMgTm9uZToKICAgICAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TD
:::oSBpbnN0YWxhZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAn
:::RGVzY2FyZ2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3In
:::KQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2Nhcmdh
:::JywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICd5dC1kbHAg
:::bm8gZXN0w6EgaW5zdGFsYWRvLicpKQogICAgICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICAgICAgZGVzdGluby5ta2RpcihwYXJlbnRzPVRydWUsIGV4
:::aXN0X29rPVRydWUpCiAgICAgICAgICAgICAgICBpZiBjbGF2ZSBpbiAoJ0ZMQUMn
:::LCAnV0FWJyk6CiAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcgPSAnMCcK
:::ICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgY2FsaWRh
:::ZF9hcmcgPSAocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBvciAoJzEyOCcgaWYgY2xh
:::dmUgPT0gJ0FBQycgZWxzZSAnMzIwJykpCiAgICAgICAgICAgICAgICBpZiBjZmcu
:::Z2V0KCdsb3RlJyk6CiAgICAgICAgICAgICAgICAgICAgIyB2Mi4yNjogZGVzY2Fy
:::Z2EgbXVsdGlwbGUgZGVzZGUgbGEgYnVzcXVlZGEgKGNvbGEgZGUKICAgICAgICAg
:::ICAgICAgICAgICAjIGNhbmNpb25lcyBlbGVnaWRhcyBlbiBlbCBhcmJvbCBkZSBy
:::ZXN1bHRhZG9zKQogICAgICAgICAgICAgICAgICAgIG9rYXMsIHRvdGFsID0gc2Vs
:::Zi5fZGVzY2FyZ2FyX2xvdGUoCiAgICAgICAgICAgICAgICAgICAgICAgIGNmZ1sn
:::bG90ZSddLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIGNvbGEpCiAgICAgICAgICAgICAgICAgICAg
:::aWYgb2thcyBhbmQgb2thcyA9PSB0b3RhbDoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgbG9nKGYnQ2FycGV0YToge2Rlc3Rpbm99JywgJ2dyaXMnKQogICAgICAgICAg
:::ICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIFRydWUs
:::ICcnKSkKICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAg
:::ICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZidTZSBkZXNjYXJnYXJvbiB7
:::b2thc30gZGUge3RvdGFsfSBkZSBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnc2VsZWNjaW9uLiBSZXZpc2EgZWwgcmVnaXN0cm87IGxhcyAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZmFsbGFkYXMgc2Ug
:::cHVlZGVuIHJlaW50ZW50YXIuJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICBpZiBjZmcuZ2V0KCdwbGF5bGlzdCcpOgogICAgICAg
:::ICAgICAgICAgICAgIG9rYXMsIHRvdGFsID0gc2VsZi5fZGVzY2FyZ2FyX3BsYXls
:::aXN0KAogICAgICAgICAgICAgICAgICAgICAgICB1cmwsIGNsYXZlLCBjYWxpZGFk
:::X2FyZywgZW1iZWJlciwgZGVzdGlubywgY29sYSkKICAgICAgICAgICAgICAgICAg
:::ICBpZiBva2FzIGFuZCBva2FzID09IHRvdGFsOgogICAgICAgICAgICAgICAgICAg
:::ICAgICBsb2coZidDYXJwZXRhOiB7ZGVzdGlub30nLCAnZ3JpcycpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgVHJ1
:::ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGYnU2UgZGVzY2FyZ2Fyb24ge29rYXN9IGRlIHt0b3RhbH0gZGUgbGEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3BsYXlsaXN0LiBMYSBVUkwg
:::bm8gc2UgaGEgYm9ycmFkbyBwb3Igc2kgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ3F1aWVyZXMgcmVpbnRlbnRhcmxvLicpKQogICAgICAgICAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgICAgICAgICAgdXJsX3VuaWNhID0gc2luX3BsYXls
:::aXN0KHVybClbMF0KICAgICAgICAgICAgICAgICMgdjIuMTU6IGVzY2FsZXJhIGF1
:::dG9tw6F0aWNhIGRlIHJlaW50ZW50b3M6IHByaW1lcm8gbGEKICAgICAgICAgICAg
:::ICAgICMgdsOtYSBjbMOhc2ljYSBkZSBsYSB2Mi44OyBzaSBZb3VUdWJlIHBpZGUg
:::Y29uZmlybWFjacOzbiwKICAgICAgICAgICAgICAgICMgbGFzIHbDrWFzIG3Ds3Zp
:::bGVzIGRlIGxhIHYyLjkuIExhIHJlc3RyaWNjacOzbiBkZSBlZGFkIHNlCiAgICAg
:::ICAgICAgICAgICAjIGRldGVjdGEgYXBhcnRlIChyZWludGVudGFyIG5vIHNpcnZl
:::KSBjb24gc3UgYXZpc28uCiAgICAgICAgICAgICAgICBhcmNoaXZvLCBjbGFzZSwg
:::bXNnX2VyciA9IGRlc2NhcmdhX2Nvbl9lc2NhbGVyYSgKICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLCB1cmxfdW5pY2EsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJl
:::ciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAgICBjb2xhKQogICAgICAgICAg
:::ICAgICAgaWYgYXJjaGl2byBhbmQgUGF0aChhcmNoaXZvKS5leGlzdHMoKToKICAg
:::ICAgICAgICAgICAgICAgICBhcmNoaXZvID0gUGF0aChhcmNoaXZvKQogICAgICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0g
:::Zm10X3RhbShhcmNoaXZvLnN0YXQoKS5zdF9zaXplKQogICAgICAgICAgICAgICAg
:::ICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0g
:::PSAnPycKICAgICAgICAgICAgICAgICAgICBsb2coZifinJQgwqFMaXN0byEgIHth
:::cmNoaXZvLm5hbWV9ICAoe3RhbX0pJwogICAgICAgICAgICAgICAgICAgICAgICBm
:::J3t0ZXh0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyl9JywgJ29rJykKICAg
:::ICAgICAgICAgICAgICAgICAjIHYyLjE0OiBzaSBxdWVkbyBjb24gY2FsaWRhZCBt
:::YXMgYmFqYSBxdWUgbGEgcGVkaWRhLAogICAgICAgICAgICAgICAgICAgICMgcHJl
:::Z3VudGFyIHNpIHNlIHJlaW50ZW50YSBwb3Igb3RyYXMgdmlhcyAocXVlZGFyYQog
:::ICAgICAgICAgICAgICAgICAgICMgY29uIGxhIG1lam9yIGRlIGxhcyBkb3MpIG8g
:::c2UgY29uc2VydmEgZXN0YS4KICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0g
:::cmVpbnRlbnRvX2NhbGlkYWQoCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYs
:::IHVybF91bmljYSwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLAogICAgICAg
:::ICAgICAgICAgICAgICAgICBkZXN0aW5vLCBhcmNoaXZvLCBjb2xhKQogICAgICAg
:::ICAgICAgICAgICAgIGxvZyhmJ0NhcnBldGE6IHthcmNoaXZvLnBhcmVudH0nLCAn
:::Z3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVz
:::Y2FyZ2EnLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICBlbGlmIGNsYXNlID09
:::ICdlZGFkJzoKICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBObyBzZSBwdWVk
:::ZSBkZXNjYXJnYXI6IGVsIHZpZGVvIHRpZW5lICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ1JFU1RSSUNDScOTTiBERSBFREFELiBObyBlcyB1biBmYWxsbyBkZSBs
:::YSAnCiAgICAgICAgICAgICAgICAgICAgICAgICdhcHA6IFlvdVR1YmUgbm8gZGVq
:::YSBiYWphciBlc2UgdmlkZW8gc2luIHVuYSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICdzZXNpw7NuIGFiaWVydGEuJywgJ2Vycm9yJykKICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ1F1w6kgaGFjZXI6IGJ1c2NhIG90cmEgdmVyc2nDs24gZGUgbGEg
:::Y2FuY2nDs24gJwogICAgICAgICAgICAgICAgICAgICAgICAnc2luIHJlc3RyaWNj
:::acOzbiBkZSBlZGFkIChseXJpYyB2aWRlbywgcmFkaW8gJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAnZWRpdCwgb3RybyBjYW5hbCkgeSBkZXNjYXJnYSBlc2EuJywg
:::J2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGxvZygnU2kgdGllbmVzIHNlc2nD
:::s24gYWJpZXJ0YSBlbiB0dSBuYXZlZ2Fkb3IsICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2VsaWdlIMKrVXNhciBjb29raWVzIGRlIC4uLsK7IGVuIMKrU2kgWW91
:::VHViZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICdibG9xdWVhOsK7IHkgdnVl
:::bHZlIGEgaW50ZW50YXJsbzogY29uIHR1IHNlc2nDs24gJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAnYWJpZXJ0YSBZb3VUdWJlIHN1ZWxlIGRlamFyIGRlc2Nhcmdh
:::cmxvLicsCiAgICAgICAgICAgICAgICAgICAgICAgICdncmlzJykKICAgICAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnRWwgdmlkZW8gdGllbmUgcmVz
:::dHJpY2Npw7NuIGRlIGVkYWQ6IG5vIHNlICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ3B1ZWRlIGRlc2Nhcmdhci4gQnVzY2Egb3RybyB2aWRlbyBzaW4g
:::bGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAncmVzdHJpY2Npw7Nu
:::LicpKQogICAgICAgICAgICAgICAgZWxpZiBjbGFzZSA9PSAnYm90JzoKICAgICAg
:::ICAgICAgICAgICAgICBsb2coJ+KcliBZb3VUdWJlIHBpZGnDsyB2ZXJpZmljYWNp
:::w7NuIHBvciB0b2RhcyBsYXMgJwogICAgICAgICAgICAgICAgICAgICAgICAndsOt
:::YXM6ICcgKyAobXNnX2VyciBvciAnJylbOjI1MF0sICdlcnJvcicpCiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKCdTb2x1Y2nDs24gZmlhYmxlOiBlbiDCq1NpIFlvdVR1
:::YmUgYmxvcXVlYTrCuyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdlbGlnZSBV
:::c2FyIGNvb2tpZXMgZGUgRmlyZWZveCAobyB0dSBuYXZlZ2Fkb3IpICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ3kgcmVpbnRlbnRhOiBjb24gdHUgc2VzacOzbiBh
:::YmllcnRhIFlvdVR1YmUgbm8gJwogICAgICAgICAgICAgICAgICAgICAgICAndnVl
:::bHZlIGEgcGVkaXIgdmVyaWZpY2FjacOzbi4nLCAnZ3JpcycpCiAgICAgICAgICAg
:::ICAgICAgICAgbG9nKCdUYW1iacOpbiBzdWVsZW4gZnVuY2lvbmFyOiBlc3BlcmFy
:::IHVub3MgJwogICAgICAgICAgICAgICAgICAgICAgICAnbWludXRvcywgcHVsc2Fy
:::IEN0cmwrVSAoYWN0dWFsaXphciB5dC1kbHApIG8gJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAncHJvYmFyIGNvbiBvdHJhIHJlZCAoZWwgd2lmaSBkZSBjYXNhKS4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAn
:::ZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRlc2NhcmdhICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJyh2ZXJpZmljYWNpw7NuIGRlIFlvdVR1YmUpLiBS
:::ZXZpc2EgZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAncmVnaXN0
:::cm8uJykpCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAg
:::IGxvZygn4pyWIE5vIHNlIHB1ZG8gZGVzY2FyZ2FyOiAnICsgKG1zZ19lcnIgb3Ig
:::JycpCiAgICAgICAgICAgICAgICAgICAgICAgIFs6MjUwXSwgJ2Vycm9yJykKICAg
:::ICAgICAgICAgICAgICAgICBsb2coJ1NlIHByb2LDsyBhdXRvbcOhdGljYW1lbnRl
:::IHBvciB0b2RhcyBsYXMgdsOtYXMgJwogICAgICAgICAgICAgICAgICAgICAgICAn
:::aW50ZXJuYXMuIENvbnNlam9zOiByZXZpc2EgbGEgVVJMIHkgdHUgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAnY29uZXhpw7NuOyBzaSBZb3VUdWJlIGNhbWJpw7Mg
:::YWxnbywgcHVsc2EgQ3RybCtVICcKICAgICAgICAgICAgICAgICAgICAgICAgJyhh
:::Y3R1YWxpemFyIHl0LWRscCkgeSByZWludGVudGEuJywgJ2dyaXMnKQogICAgICAg
:::ICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2Us
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBwdWRvIGNvbXBs
:::ZXRhciBsYSBkZXNjYXJnYS4gUmV2aXNhICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2VsIHJlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxlcy4nKSkKICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAg
:::bm9tYnJlX2V4YyA9IHR5cGUoZSkuX19uYW1lX18KICAgICAgICAgICAgICAgIGlm
:::IG5vbWJyZV9leGMgPT0gJ0Rvd25sb2FkRXJyb3InOgogICAgICAgICAgICAgICAg
:::ICAgIGxpbmVhcyA9IFtsIGZvciBsIGluIHN0cihlKS5zdHJpcCgpLnNwbGl0bGlu
:::ZXMoKSBpZiBsLnN0cmlwKCldCiAgICAgICAgICAgICAgICAgICAgbXNnID0gbGlu
:::ZWFzWzBdWzozMDBdIGlmIGxpbmVhcyBlbHNlICdlcnJvciBkZXNjb25vY2lkbycK
:::ICAgICAgICAgICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKToK
:::ICAgICAgICAgICAgICAgICAgICAgICAgaWYgX0FOVElfQk9UWydjb21ibyddID09
:::IDA6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBsb2coJ1lvdVR1YmUgZXN0
:::w6EgcGlkaWVuZG8gdmVyaWZpY2FjacOzbiAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2FudGktYm90IHBhcmEgZXN0YSByZWQuIFJlaW50ZW50YW5k
:::byBjb24gJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICd1bmEgdsOt
:::YSBpbnRlcm5hIGFsdGVybmF0aXZhLi4uJywgJ2F2aXNvJykKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDEKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICB0aW1lLnNsZWVwKDMpICAgIyByZXNwaXJvIHBhcmEgZWwgNDI5CiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5faGlsb19kZXNjYXJn
:::YXIoY2ZnKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAwCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIFlvdVR1YmUgc2lndWUgcGlkaWVu
:::ZG8gdmVyaWZpY2FjacOzbjogJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::KyBtc2csICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygnU29s
:::dWNpw7NuIGZpYWJsZTogZW4gwqtTaSBZb3VUdWJlIGJsb3F1ZWE6wrsgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2VsaWdlIFVzYXIgY29va2llcyBkZSBG
:::aXJlZm94IChvIHR1ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICduYXZl
:::Z2Fkb3IpIHkgcmVpbnRlbnRhOiBjb24gdHUgc2VzacOzbiAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnYWJpZXJ0YSBZb3VUdWJlIG5vIHZ1ZWx2ZSBhIHBl
:::ZGlyICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICd2ZXJpZmljYWNpw7Nu
:::LicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdUYW1iacOp
:::biBzdWVsZW4gZnVuY2lvbmFyOiBlc3BlcmFyIHVub3MgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ21pbnV0b3MsIHB1bHNhciBDdHJsK1UgKGFjdHVhbGl6
:::YXIgeXQtZGxwKSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnbyBwcm9i
:::YXIgY29uIG90cmEgcmVkIChlbCB3aWZpIGRlIGNhc2EpLicsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCfinJYgTm8gc2UgcHVkbyBk
:::ZXNjYXJnYXI6ICcgKyBtc2csICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIGxvZygnQ29uc2Vqb3M6IHJldmlzYSBsYSBVUkwgeSB0dSBjb25leGnDs247
:::IHNpICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdZb3VUdWJlIGNhbWJp
:::w7MgYWxnbywgcHVsc2EgQ3RybCtVICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICcoYWN0dWFsaXphciB5dC1kbHApIHkgcmVpbnRlbnRhLicsICdncmlzJykK
:::ICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgbG9nKGYn
:::4pyWIEVycm9yIGluZXNwZXJhZG8gKHtub21icmVfZXhjfSk6IHtlfScsICdlcnJv
:::cicpCiAgICAgICAgICAgICAgICAgICAgdGIgPSB0cmFjZWJhY2suZm9ybWF0X2V4
:::YyhsaW1pdD0zKQogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgICAgICAgICAgd2l0aCBvcGVuKExPR19FUlJPUkVTLCAnYScsIGVuY29kaW5n
:::PSd1dGYtOCcpIGFzIGZoOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgZmgu
:::d3JpdGUodGIgKyAnXG4nKQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb246CiAgICAgICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAg
:::ICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRlc2Nh
:::cmdhLiBSZXZpc2EgZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdyZWdp
:::c3RybyBwYXJhIG3DoXMgZGV0YWxsZXMuJykpCgogICAgICAgIGRlZiBfaGlsb19j
:::b21wcm9iYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29s
:::YQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgY2FycGV0
:::YSA9IFBhdGgob3MucGF0aC5leHBhbmR2YXJzKAogICAgICAgICAgICAgICAgc3Ry
:::KEFKVVNURVMuZ2V0KCdkZXN0aW5vJywgX2Rlc3Rpbm9fcG9yX2RlZmVjdG8oKSkp
:::KSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaWYgbm90IGNhcnBl
:::dGEuaXNfZGlyKCk6CiAgICAgICAgICAgICAgICAgICAgbG9nKGYnTGEgY2FycGV0
:::YSB0b2RhdsOtYSBubyBleGlzdGU6IHtjYXJwZXRhfScsICdhdmlzbycpCiAgICAg
:::ICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywg
:::VHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAg
:::ICAgICAgaWYgRkZQUk9CRSBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxv
:::ZygnZmZwcm9iZSBubyBlc3TDoSBkaXNwb25pYmxlICh2aWVuZSBjb24gRkZtcGVn
:::KS4gJwogICAgICAgICAgICAgICAgICAgICAgICAnRWplY3V0YSBEZXNjYXJnYWRv
:::ck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLicsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdm
:::aW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgICAgICAgICAgZXh0cyA9ICgnLm00YScsICcubXAz
:::JywgJy5mbGFjJywgJy53YXYnLCAnLndtYScsICcuYXZpJykKICAgICAgICAgICAg
:::ICAgIGFyY2hpdm9zID0gW3AgZm9yIHAgaW4gc29ydGVkKGNhcnBldGEucmdsb2Io
:::JyonKSkKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIHAuaXNfZmlsZSgp
:::IGFuZCBwLnN1ZmZpeC5sb3dlcigpIGluIGV4dHMKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGFuZCAnX3RtcCcgbm90IGluIHAucGFydHNdCiAgICAgICAgICAg
:::ICAgICBsb2coZidDb21wcm9iYW5kbyB7bGVuKGFyY2hpdm9zKX0gYXJjaGl2byhz
:::KSBlbiAnCiAgICAgICAgICAgICAgICAgICAgZid7Y2FycGV0YX0gLi4uJywgJ3Rp
:::dHVsbycpCiAgICAgICAgICAgICAgICBpZiBub3QgYXJjaGl2b3M6CiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKCdObyBoYXkgYXJjaGl2b3MgZGUgYXVkaW8gbyB2aWRl
:::byB0b2RhdsOtYS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5w
:::dXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQogICAgICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgdG90YWwgPSAwCiAgICAg
:::ICAgICAgICAgICBiYWphcyA9IDAKICAgICAgICAgICAgICAgIGZvciBwIGluIGFy
:::Y2hpdm9zOgogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgW3N0cihGRlBST0JFKSwgJy12JywgJ2Vycm9yJywgJy1zaG93X2Vu
:::dHJpZXMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICdmb3JtYXQ9Yml0
:::X3JhdGUsZHVyYXRpb24sc2l6ZScsICctb2YnLCAnanNvbicsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgc3RyKHApXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUsIHN0ZGVycj1zdWJwcm9jZXNz
:::LlBJUEUsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0ZXh0PVRydWUsIGVu
:::Y29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFjZScsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB0aW1lb3V0PTMwKQogICAgICAgICAgICAgICAgICAgICAg
:::ICBkYXRvcyA9IGpzb24ubG9hZHMoci5zdGRvdXQgb3IgJ3t9JykuZ2V0KCdmb3Jt
:::YXQnLCB7fSkKICAgICAgICAgICAgICAgICAgICAgICAga2JwcyA9IGludChmbG9h
:::dChkYXRvcy5nZXQoJ2JpdF9yYXRlJykgb3IgMCkgLyAxMDAwKQogICAgICAgICAg
:::ICAgICAgICAgICAgICBkdXIgPSBmbG9hdChkYXRvcy5nZXQoJ2R1cmF0aW9uJykg
:::b3IgMCkKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gaW50KGZsb2F0KGRh
:::dG9zLmdldCgnc2l6ZScpIG9yIDApKQogICAgICAgICAgICAgICAgICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZyhmJ8K3IHtw
:::Lm5hbWVbOjYwXX0g4oCUIG5vIHNlIHB1ZG8gbGVlcicsICdhdmlzbycpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICAgICAg
:::dG90YWwgKz0gdGFtCiAgICAgICAgICAgICAgICAgICAgdGV4dG8sIG5pdmVsID0g
:::Y2xhc2VfY2FsaWRhZChwLnN1ZmZpeC5sb3dlcigpLCBrYnBzKQogICAgICAgICAg
:::ICAgICAgICAgIGlmIG5pdmVsID09IDI6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IGJhamFzICs9IDEKICAgICAgICAgICAgICAgICAgICB0YWcgPSAoJ29rJyBpZiBu
:::aXZlbCA9PSAwCiAgICAgICAgICAgICAgICAgICAgICAgICAgIGVsc2UgKCdhdmlz
:::bycgaWYgbml2ZWwgPT0gMSBlbHNlICdlcnJvcicpKQogICAgICAgICAgICAgICAg
:::ICAgIGxvZyhmJ8K3IHtwLm5hbWVbOjU4XX0g4oCUIHt0ZXh0b30gwrcge2ZtdF90
:::aWVtKGR1cil9IMK3ICcKICAgICAgICAgICAgICAgICAgICAgICAgZid7Zm10X3Rh
:::bSh0YW0pfScsIHRhZykKICAgICAgICAgICAgICAgIGxvZyhmJ1Jlc3VsdGFkbzog
:::e2xlbihhcmNoaXZvcyl9IGFyY2hpdm8ocykgwrcgJwogICAgICAgICAgICAgICAg
:::ICAgIGYne2ZtdF90YW0odG90YWwpfSBlbiB0b3RhbCDCtyB7YmFqYXN9IGNvbiBj
:::YWxpZGFkIGJhamEnLAogICAgICAgICAgICAgICAgICAgICd0aXR1bG8nKQogICAg
:::ICAgICAgICAgICAgaWYgYmFqYXM6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdD
:::b25zZWpvOiBsb3MgYXJjaGl2b3MgbWFyY2Fkb3MgZW4gcm9qbyBzZSBwdWVkZW4g
:::JwogICAgICAgICAgICAgICAgICAgICAgICAndm9sdmVyIGEgZGVzY2FyZ2FyIGNv
:::biBtw6FzIGJpdHJhdGUuJywgJ2dyaXMnKQogICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBsb2coZidFcnJvciBhbCBjb21w
:::cm9iYXIgbGEgY2FycGV0YToge2V9JywgJ2Vycm9yJykKICAgICAgICAgICAgZmlu
:::YWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXByb2Jh
:::Y2lvbicsIFRydWUsICcnKSkKCiAgICAgICAgZGVmIF9oaWxvX2FjdHVhbGl6YXIo
:::c2VsZiwgY2ZnKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAg
:::ICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xh
:::LnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgbG9nKCdBY3R1YWxpemFuZG8geXQtZGxwIHkgbXV0YWdlbi4uLicsICdn
:::cmlzJykKICAgICAgICAgICAgICAgIHAgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAg
:::ICAgICAgICAgICAgICBbc3lzLmV4ZWN1dGFibGUsICctbScsICdwaXAnLCAnaW5z
:::dGFsbCcsICctLXVwZ3JhZGUnLAogICAgICAgICAgICAgICAgICAgICAnLS1uby13
:::YXJuLXNjcmlwdC1sb2NhdGlvbicsICd5dC1kbHAnLCAnbXV0YWdlbiddLAogICAg
:::ICAgICAgICAgICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUsIHN0ZGVycj1z
:::dWJwcm9jZXNzLlNURE9VVCwKICAgICAgICAgICAgICAgICAgICB0ZXh0PVRydWUs
:::IGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFjZScsIHRpbWVvdXQ9NjAw
:::KQogICAgICAgICAgICAgICAgZm9yIGxuIGluIChwLnN0ZG91dCBvciAnJykuc3Ry
:::aXAoKS5zcGxpdGxpbmVzKClbLTY6XToKICAgICAgICAgICAgICAgICAgICBsb2co
:::JyAgICcgKyBsbls6MTYwXSwgJ2dyaXMnKQogICAgICAgICAgICAgICAgaWYgcC5y
:::ZXR1cm5jb2RlID09IDA6CiAgICAgICAgICAgICAgICAgICAgbG9nKCd5dC1kbHAg
:::YWN0dWFsaXphZG8uIFJlaW5pY2lhIGxhIGFwbGljYWNpw7NuIHBhcmEgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAndXNhciBsYSB2ZXJzacOzbiBudWV2YS4nLCAn
:::b2snKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBs
:::b2coJ0xhIGFjdHVhbGl6YWNpw7NuIGZhbGzDsyAowr9zaW4gaW50ZXJuZXQ/KS4n
:::LCAnZXJyb3InKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAg
:::ICAgICAgICAgICAgICBsb2coZidObyBzZSBwdWRvIGVqZWN1dGFyIHBpcDoge2V9
:::JywgJ2Vycm9yJykKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnZmluJywgJ2FjdHVhbGl6YWNpb24nLCBUcnVlLCAnJykpCgog
:::ICAgICAgIGRlZiBfbXNnX2Vycm9yKHNlbGYsIGUpOgogICAgICAgICAgICBsaW5l
:::YXMgPSBbbCBmb3IgbCBpbiBzdHIoZSkuc3RyaXAoKS5zcGxpdGxpbmVzKCkgaWYg
:::bC5zdHJpcCgpXQogICAgICAgICAgICByZXR1cm4gKGxpbmVhc1swXVs6MjUwXSBp
:::ZiBsaW5lYXMKICAgICAgICAgICAgICAgICAgICBlbHNlIGYne3R5cGUoZSkuX19u
:::YW1lX199OiBzaW4gZGV0YWxsZXMnKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBhcnJhbnF1ZQogICAg
:::ICAgIGRlZiBfYXJyYW5xdWUoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX2xvZyhm
:::J011c2lrQUxBTiB2e0FQUF9WfScsICd0aXR1bG8nKQogICAgICAgICAgICBzZWxm
:::Ll9sb2coJ05vdmVkYWRlcyB2Mi4yNjogYnVzY2EgY2FuY2lvbmVzIHBvciBub21i
:::cmUgZW4gZWwgJwogICAgICAgICAgICAgICAgICAgICAgJ2dydXBvIMKrQnVzY2Fy
:::IGVuIFlvdVR1YmXCuyAoc2luIHBlZ2FyIFVSTCksIGVsaWdlICcKICAgICAgICAg
:::ICAgICAgICAgICAgICd2YXJpYXMgY29uIEN0cmwrY2xpYyB5IGRlc2PDoXJnYWxh
:::cyBlbiBjb2xhOyB5IGVsICcKICAgICAgICAgICAgICAgICAgICAgICd0ZW1hIG51
:::ZXZvIMKrQWxhbnMgVG91Y2jCuy4gQ3RybCtVOiBhY3R1YWxpemFyICcKICAgICAg
:::ICAgICAgICAgICAgICAgICd5dC1kbHAgwrcgQ3RybCtMOiBsaW1waWFyIHJlZ2lz
:::dHJvJywgJ2dyaXMnKQogICAgICAgICAgICB0aHJlYWRpbmcuVGhyZWFkKHRhcmdl
:::dD1zZWxmLl9oaWxvX3ZlcnNpb24sIGRhZW1vbj1UcnVlKS5zdGFydCgpCgogICAg
:::ICAgIGRlZiBfaGlsb192ZXJzaW9uKHNlbGYpOgogICAgICAgICAgICBjb2xhID0g
:::c2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAg
:::ICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAg
:::ICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAgICAgICAgIGxvZygneXQtZGxw
:::IG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAgICAgICAg
:::ICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdCBwYXJhIGluc3RhbGFybG8uJywgJ2Vy
:::cm9yJykKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ3ZlcnNpb24n
:::LCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgaW5zdGFsYWRhID0gWVRfRExQLnZlcnNpb24u
:::X192ZXJzaW9uX18KICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgIGluc3RhbGFkYSA9ICc/JwogICAgICAgICAgICB1bHRpbWEgPSBO
:::b25lCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHdpdGggdXJsb3Bl
:::bignaHR0cHM6Ly9weXBpLm9yZy9weXBpL3l0LWRscC9qc29uJywgdGltZW91dD0x
:::MikgYXMgcjoKICAgICAgICAgICAgICAgICAgICB1bHRpbWEgPSBqc29uLmxvYWRz
:::KHIucmVhZCgpLmRlY29kZSgndXRmLTgnKSlbJ2luZm8nXVsndmVyc2lvbiddCiAg
:::ICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICB1bHRp
:::bWEgPSBOb25lCiAgICAgICAgICAgIGlmIHVsdGltYSBpcyBOb25lOgogICAgICAg
:::ICAgICAgICAgbG9nKGYneXQtZGxwOiB2ZXJzacOzbiB7aW5zdGFsYWRhfSAnCiAg
:::ICAgICAgICAgICAgICAgICAgJyhubyBzZSBwdWRvIGNvbXByb2JhciBzaSBoYXkg
:::bm92ZWRhZGVzKS4nLCAnZ3JpcycpCiAgICAgICAgICAgIGVsaWYgc3RyKHVsdGlt
:::YSkgPT0gc3RyKGluc3RhbGFkYSk6CiAgICAgICAgICAgICAgICBsb2coZid5dC1k
:::bHA6IGVuIGxhIHVsdGltYSB2ZXJzaW9uICh7aW5zdGFsYWRhfSkuJywgJ2luZm8n
:::KQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKGYneXQtZGxw
:::OiBoYXkgdmVyc2lvbiBudWV2YSAoe3VsdGltYX0pOyBpbnN0YWxhZGE6ICcKICAg
:::ICAgICAgICAgICAgICAgICBmJ3tpbnN0YWxhZGF9LiBQdWxzYSBDdHJsK1UgcGFy
:::YSBhY3R1YWxpemFyLicsICdhdmlzbycpCiAgICAgICAgICAgIGlmIEZGTVBFRyBp
:::cyBOb25lOgogICAgICAgICAgICAgICAgbG9nKCdGRm1wZWc6IE5PIEVOQ09OVFJB
:::RE8g4oCUIGVqZWN1dGEgRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0ICcKICAgICAgICAg
:::ICAgICAgICAgICAncGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAg
:::ICAgIGVsc2U6CiAgICAgICAgICAgICAgICBsb2coZidGRm1wZWc6IE9LICh7RkZN
:::UEVHfSknLCAnZ3JpcycpCiAgICAgICAgICAgIGxvZygnQ2FycGV0YSBkZSBndWFy
:::ZGFkbzogJyArIHN0cihBSlVTVEVTLmdldCgnZGVzdGlubycpKSwgJ2dyaXMnKQog
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICd2ZXJzaW9uJywgVHJ1ZSwgJycp
:::KQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBtYWluCmRlZiBtYWluKCk6CiAgICBfcmVj
:::b25maWd1cmFyX3NhbGlkYSgpCiAgICAjIFt2Mi4yNF0gUGFyw6FtZXRybyBvcGNp
:::b25hbCAtLWF2aXNvLWxpc3RvIEFSQ0hJVk8gKHNvbG8gbG8gcGFzYSBlbAogICAg
:::IyBpbnN0YWxhZG9yIC5zaCBkZSBMaW51eCk6IGVuIGN1YW50byBsYSB2ZW50YW5h
:::IGVzdMOhIGNyZWFkYSB5CiAgICAjIGRpYnVqYWRhLCBzZSBlc2NyaWJlIEFSQ0hJ
:::Vk8uIEVsIC5zaCBlc3BlcmEgZXNlIGFyY2hpdm8geSwgYWwKICAgICMgYXBhcmVj
:::ZXIsIGNpZXJyYSBzdSB0ZXJtaW5hbCBkZWphbmRvIGxhIEdVSSBzb2xhIChpZ3Vh
:::bCBxdWUgZWwKICAgICMgLmJhdCBlbiBXaW5kb3dzIGNvbiBzdGFydCAiIiBweXRo
:::b253LmV4ZSkuIEVuIFdpbmRvd3Mgbm8gc2UgcGFzYQogICAgIyB5IGVzdG8gbm8g
:::c2UgdXNhLgogICAgYXJjaGl2b19saXN0byA9IE5vbmUKICAgIGFyZ3MgPSBzeXMu
:::YXJndlsxOl0KICAgIGlmICctLWF2aXNvLWxpc3RvJyBpbiBhcmdzOgogICAgICAg
:::IGkgPSBhcmdzLmluZGV4KCctLWF2aXNvLWxpc3RvJykKICAgICAgICBpZiBpICsg
:::MSA8IGxlbihhcmdzKToKICAgICAgICAgICAgYXJjaGl2b19saXN0byA9IGFyZ3Nb
:::aSArIDFdCiAgICAjIFt2Mi4yNV0gR3VhcmRhciBsYSBydXRhIGRlbCBpbnN0YWxh
:::ZG9yIHF1ZSBub3MgaGEgbGFuemFkbyAodmVyCiAgICAjIF9ndWFyZGFyX2luc3Rh
:::bGFkb3JfZGVzZGVfZW50b3JubykuCiAgICBfZ3VhcmRhcl9pbnN0YWxhZG9yX2Rl
:::c2RlX2VudG9ybm8oKQogICAgaWYgbm90IFRLX09LOgogICAgICAgIHByaW50KCdF
:::c3RhIGFwbGljYWNpw7NuIG5lY2VzaXRhIFRraW50ZXIgKGludGVyZmF6IGdyw6Fm
:::aWNhKS4nKQogICAgICAgIHByaW50KCdFbCBQeXRob24gYWN0dWFsIG5vIGxvIGlu
:::Y2x1eWUuJykKICAgICAgICBwcmludCgnVnVlbHZlIGEgZWplY3V0YXIgRGVzY2Fy
:::Z2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFsYXIgZWwgJwogICAgICAgICAgICAg
:::ICdQeXRob24gYWRlY3VhZG8uJykKICAgICAgICByZXR1cm4gMQogICAgY29tcHJv
:::YmFyX2VudG9ybm8oKQogICAgYXBwID0gQXBwKCkKICAgIGlmIGFyY2hpdm9fbGlz
:::dG86CiAgICAgICAgdHJ5OgogICAgICAgICAgICAjIERpYnVqYXIgbGEgdmVudGFu
:::YSBZQSAoYW50ZXMgZGUgbWFpbmxvb3ApIHBhcmEgcXVlIGVsIC5zaAogICAgICAg
:::ICAgICAjIGNpZXJyZSBzdSB0ZXJtaW5hbCBlbiBlbCBtb21lbnRvIGV4YWN0bzog
:::bmkgYW50ZXMgKHF1ZWRhcsOtYQogICAgICAgICAgICAjIHVuIHZhY8OtbyBzaW4g
:::dmVudGFuYSkgbmkgZGVzcHXDqXMgKHNvYnJhcsOtYSB1biB0ZXJtaW5hbCkuCiAg
:::ICAgICAgICAgIGFwcC51cGRhdGVfaWRsZXRhc2tzKCkKICAgICAgICAgICAgYXBw
:::LnVwZGF0ZSgpCiAgICAgICAgICAgIHdpdGggb3BlbihhcmNoaXZvX2xpc3RvLCAn
:::dycsIGVuY29kaW5nPSd1dGYtOCcpIGFzIF9mOgogICAgICAgICAgICAgICAgX2Yu
:::d3JpdGUoJ29rJykKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICBwYXNzCiAgICBhcHAubWFpbmxvb3AoKQogICAgcmV0dXJuIDAKCgppZiBfX25h
:::bWVfXyA9PSAnX19tYWluX18nOgogICAgdHJ5OgogICAgICAgIHN5cy5leGl0KG1h
:::aW4oKSkKICAgIGV4Y2VwdCBTeXN0ZW1FeGl0OgogICAgICAgIHJhaXNlCiAgICBl
:::eGNlcHQgQmFzZUV4Y2VwdGlvbjoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdp
:::dGggb3BlbihMT0dfRVJST1JFUywgJ2EnLCBlbmNvZGluZz0ndXRmLTgnKSBhcyBm
:::aDoKICAgICAgICAgICAgICAgIGZoLndyaXRlKHRyYWNlYmFjay5mb3JtYXRfZXhj
:::KCkgKyAnXG4nKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAg
:::IHBhc3MKICAgICAgICByYWlzZQo=
