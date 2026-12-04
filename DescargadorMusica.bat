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
title MusikALAN v2.29
rem  Marca de version: la busca este mismo archivo con findstr para
rem  compararse con la ultima release publicada en GitHub.
rem  NO cambiar el formato de la linea siguiente.
rem VERSION-BUSCABLE: 2.29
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
echo    %C_TIT%MusikALAN v2.29%C_FIN% - preparando el entorno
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
title MusikALAN v2.29 - YouTube a AAC/MP3/FLAC/WAV/WMA/AVI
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
:::dWVzdCBpbXBvcnQgUmVxdWVzdCwgdXJsb3BlbgoKQVBQX1YgPSAnMi4yOScKQVBQ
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
:::bXMKCgpkZWYgX2J1c2Nhcl95dG1fcmFwaWRhKHEsIGxpbWl0ZT0xMiwgdGltZW91
:::dD04KToKICAgICIiInYyLjI4OiBidXNxdWVkYSBkZSBDQU5DSU9ORVMgcG9yIGxh
:::IEFQSSBpbnRlcm5hIGRlIFlvdVR1YmUgTXVzaWMKICAgIChJbm5lclR1YmUsIGxh
:::IG1pc21hIHF1ZSB1c2EgbGEgcHJvcGlhIHdlYiBkZSBtdXNpYy55b3V0dWJlLmNv
:::bSk6CiAgICBVTkEgc29sYSBwZXRpY2lvbiBQT1NUIGRlIH4wLDUgcyDigJQgZnJl
:::bnRlIGEgbG9zIDEwLTMwIHMgZGUgbGEgdmlhCiAgICBhbnRlcmlvciAoeXQtZGxw
:::IGV4dHJheWVuZG8gbGEgcGFnaW5hIHdlYiBkZSByZXN1bHRhZG9zLCBjb24gc3UK
:::ICAgIHZlcmlmaWNhY2lvbiBhbnRpLWJvdCkg4oCUIHkgc2luIHl0LWRscCwgc2lu
:::IGNvb2tpZXMgeSBzaW4gSlMuCiAgICBDb24gZWwgZmlsdHJvIG9maWNpYWwgZGUg
:::Q0FOQ0lPTkVTIChwYXJhbXMgRWdJUUFRPT0pIGxhIHJlc3B1ZXN0YQogICAgdHJh
:::ZSBzb2xvIGxhIGxpc3RhIGRlIGNhbmNpb25lcyBkZSBNdXNpYywgbm8gdmlkZW9z
:::IHN1ZWx0b3MuCiAgICBEZXZ1ZWx2ZSBsYSBtaXNtYSBsaXN0YSBkZSBkaWN0cyBx
:::dWUgX2l0ZW1zX2RlX2J1c3F1ZWRhOyBzaSBsYSBBUEkKICAgIGNhbWJpYSBvIG5v
:::IHJlc3BvbmRlIGxhbnphIGV4Y2VwY2lvbiB5IGVsIGxsYW1hZG9yIHVzYSBsYSB2
:::aWEKICAgIGxlbnRhIGNvbW8gcmVzcGFsZG8uIEVsIGNhbmFsIHNhbGUgZGVsIHJ1
:::biBxdWUgZW5sYXphIGFsIGNhbmFsIHkKICAgIGxhIGR1cmFjaW9uIGRlIGxvcyBW
:::SURFT1MgdmllbmUgYWwgZmluYWwgZGVsIHN1YnRpdHVsbyAowqtBcnRpc3RhIOKA
:::ogogICAgOTYgTSBkZSB2aXN1YWxpemFjaW9uZXMg4oCiIDQ6MzPCuyk7IGVuIGxh
:::cyBDQU5DSU9ORVMgTXVzaWMgbm8gbGEgZGE6CiAgICBsYSBmaWxhIGxhIG11ZXN0
:::cmEgY29uIMKr4oCUwrsuCiAgICB2Mi4yOTogc2kgbGEgcHJpbWVyYSB2ZXJzaW9u
:::IGRlIGNsaWVudGUgZmFsbGEgbyBubyB0cmFlIG5hZGEsCiAgICByZWludGVudGEg
:::Y29uIHVuYSBzZWd1bmRhIHZlcnNpb24gYW50ZXMgZGUgcmVuZGlyc2UuIiIiCiAg
:::ICBkID0gTm9uZQogICAgdWx0aW1vX2Vycm9yID0gTm9uZQogICAgZm9yIGN2ZXIg
:::aW4gKCcxLjIwMjQwNDAxLjAxLjAwJywgJzEuMjAyNDEyMDIuMDEuMDAnKToKICAg
:::ICAgICBjdWVycG8gPSBqc29uLmR1bXBzKHsKICAgICAgICAgICAgJ2NvbnRleHQn
:::OiB7J2NsaWVudCc6IHsKICAgICAgICAgICAgICAgICdjbGllbnROYW1lJzogJ1dF
:::Ql9SRU1JWCcsCiAgICAgICAgICAgICAgICAnY2xpZW50VmVyc2lvbic6IGN2ZXIs
:::CiAgICAgICAgICAgICAgICAnaGwnOiAnZXMnLCAnZ2wnOiAnVVMnLAogICAgICAg
:::ICAgICB9fSwKICAgICAgICAgICAgJ3F1ZXJ5Jzogc3RyKHEpLAogICAgICAgICAg
:::ICAncGFyYW1zJzogJ0VnSVFBUT09JywgICMgZmlsdHJvIG9maWNpYWwgwqtDYW5j
:::aW9uZXPCuyBkZSBNdXNpYwogICAgICAgIH0pLmVuY29kZSgndXRmLTgnKQogICAg
:::ICAgIHBldGljaW9uID0gUmVxdWVzdCgKICAgICAgICAgICAgJ2h0dHBzOi8vbXVz
:::aWMueW91dHViZS5jb20veW91dHViZWkvdjEvc2VhcmNoP3ByZXR0eVByaW50PWZh
:::bHNlJywKICAgICAgICAgICAgZGF0YT1jdWVycG8sCiAgICAgICAgICAgIGhlYWRl
:::cnM9ewogICAgICAgICAgICAgICAgJ0NvbnRlbnQtVHlwZSc6ICdhcHBsaWNhdGlv
:::bi9qc29uJywKICAgICAgICAgICAgICAgICdVc2VyLUFnZW50JzogJ01vemlsbGEv
:::NS4wIChYMTE7IExpbnV4IHg4Nl82NDsgcnY6MTI4LjApICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ0dlY2tvLzIwMTAwMTAxIEZpcmVmb3gvMTI4LjAn
:::LAogICAgICAgICAgICAgICAgJ1gtWW91VHViZS1DbGllbnQtTmFtZSc6ICc2Nycs
:::CiAgICAgICAgICAgICAgICAnWC1Zb3VUdWJlLUNsaWVudC1WZXJzaW9uJzogY3Zl
:::ciwKICAgICAgICAgICAgICAgICdPcmlnaW4nOiAnaHR0cHM6Ly9tdXNpYy55b3V0
:::dWJlLmNvbScsCiAgICAgICAgICAgICAgICAnUmVmZXJlcic6ICdodHRwczovL211
:::c2ljLnlvdXR1YmUuY29tLycsCiAgICAgICAgICAgIH0pCiAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICB3aXRoIHVybG9wZW4ocGV0aWNpb24sIHRpbWVvdXQ9dGltZW91
:::dCkgYXMgcjoKICAgICAgICAgICAgICAgIGQgPSBqc29uLmxvYWRzKHIucmVhZCgp
:::LmRlY29kZSgndXRmLTgnKSkKICAgICAgICAgICAgaWYgZDoKICAgICAgICAgICAg
:::ICAgIGJyZWFrCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAg
:::ICAgICB1bHRpbW9fZXJyb3IgPSBlCiAgICAgICAgICAgIGQgPSBOb25lCiAgICBp
:::ZiBub3QgZDoKICAgICAgICByYWlzZSAodWx0aW1vX2Vycm9yIGlmIHVsdGltb19l
:::cnJvciBpcyBub3QgTm9uZQogICAgICAgICAgICAgICBlbHNlIFJ1bnRpbWVFcnJv
:::cignWW91VHViZSBNdXNpYyBubyBkZXZvbHZpbyBkYXRvcycpKQoKICAgIGZpbGFz
:::ID0gW10KCiAgICBkZWYgY29nZXIobm9kbyk6CiAgICAgICAgIyBSZWNvZ2UgVE9E
:::T1MgbG9zIG11c2ljUmVzcG9uc2l2ZUxpc3RJdGVtUmVuZGVyZXIgcXVlIGN1ZWxn
:::dWVuCiAgICAgICAgIyBkZSBsYSByZXNwdWVzdGEsIHNlYSBjdWFsIHNlYSBsYSBk
:::aXNwb3NpY2lvbiAocG9yIHNlY2Npb25lcywKICAgICAgICAjIHBvciBlc3RhbnRl
:::IG11c2ljU2hlbGZSZW5kZXJlciBvIGNhcmQgZGUgwqttZWpvciByZXN1bHRhZG/C
:::uykuCiAgICAgICAgaWYgaXNpbnN0YW5jZShub2RvLCBkaWN0KToKICAgICAgICAg
:::ICAgbHIgPSBub2RvLmdldCgnbXVzaWNSZXNwb25zaXZlTGlzdEl0ZW1SZW5kZXJl
:::cicpCiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UobHIsIGRpY3QpOgogICAgICAg
:::ICAgICAgICAgZmlsYXMuYXBwZW5kKGxyKQogICAgICAgICAgICBmb3IgdiBpbiBu
:::b2RvLnZhbHVlcygpOgogICAgICAgICAgICAgICAgY29nZXIodikKICAgICAgICBl
:::bGlmIGlzaW5zdGFuY2Uobm9kbywgbGlzdCk6CiAgICAgICAgICAgIGZvciB2IGlu
:::IG5vZG86CiAgICAgICAgICAgICAgICBjb2dlcih2KQoKICAgIGNvZ2VyKGQuZ2V0
:::KCdjb250ZW50cycpIG9yIHt9KQoKICAgIGRlZiBfcnVucyhjb2wpOgogICAgICAg
:::IGZjID0gY29sLmdldCgnbXVzaWNSZXNwb25zaXZlTGlzdEl0ZW1GbGV4Q29sdW1u
:::UmVuZGVyZXInKSBvciB7fQogICAgICAgIHJldHVybiAoKGZjLmdldCgndGV4dCcp
:::IG9yIHt9KS5nZXQoJ3J1bnMnKSkgb3IgW10KCiAgICBpdGVtcyA9IFtdCiAgICB2
:::aXN0b3MgPSBzZXQoKQogICAgZm9yIGxyIGluIGZpbGFzOgogICAgICAgIGNvbHMg
:::PSBsci5nZXQoJ2ZsZXhDb2x1bW5zJykgb3IgW10KICAgICAgICBpZiBub3QgY29s
:::czoKICAgICAgICAgICAgY29udGludWUKICAgICAgICByMCA9IF9ydW5zKGNvbHNb
:::MF0pCiAgICAgICAgaWYgbm90IHIwOgogICAgICAgICAgICBjb250aW51ZQogICAg
:::ICAgIHZpZCA9IE5vbmUKICAgICAgICBmb3IgZXAgaW4gKHIwWzBdLmdldCgnbmF2
:::aWdhdGlvbkVuZHBvaW50Jykgb3Ige30sKToKICAgICAgICAgICAgd2UgPSBlcC5n
:::ZXQoJ3dhdGNoRW5kcG9pbnQnKSBvciB7fQogICAgICAgICAgICBpZiB3ZS5nZXQo
:::J3ZpZGVvSWQnKToKICAgICAgICAgICAgICAgIHZpZCA9IHN0cih3ZVsndmlkZW9J
:::ZCddKQogICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICBpZiBub3QgdmlkOgog
:::ICAgICAgICAgICBjb250aW51ZSAgIyBhbGJ1bSwgYXJ0aXN0YSBvIGxpc3RhOiBu
:::byBlcyB1biB2aWRlbyBkZXNjYXJnYWJsZQogICAgICAgIGlmIHZpZCBpbiB2aXN0
:::b3M6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdGl0dWxvID0gJycuam9p
:::bih4LmdldCgndGV4dCcsICcnKSBmb3IgeCBpbiByMCkuc3RyaXAoKQogICAgICAg
:::IGlmIG5vdCB0aXR1bG86CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdmlz
:::dG9zLmFkZCh2aWQpCiAgICAgICAgY2FuYWwgPSAnJwogICAgICAgIGR1ciA9IE5v
:::bmUKICAgICAgICBpZiBsZW4oY29scykgPiAxOgogICAgICAgICAgICByczEgPSBf
:::cnVucyhjb2xzWzFdKQogICAgICAgICAgICAjIENhbmFsOiBlbCBydW4gcXVlIEVO
:::TEFaQSBhIHVuIGNhbmFsIChicm93c2VJZCBVQy4uLikuIEVuCiAgICAgICAgICAg
:::ICMgTXVzaWMgbGFzIGNhbmNpb25lcyB2aWVuZW4gY29tbyDCq0NhbmNpw7NuIOKA
:::oiBBcnRpc3RhwrsgeSBsb3MKICAgICAgICAgICAgIyB2aWRlb3MgY29tbyDCq0Fy
:::dGlzdGEg4oCiIDk2IE0gZGUgdmlzdWFsaXphY2lvbmVzIOKAoiA0OjMzwrssCiAg
:::ICAgICAgICAgICMgYXNpIHF1ZSBlbCB0cm96byBkZSB0ZXh0byBubyBiYXN0YSAo
:::c2FsZW4gbGFzIHZpc3RhcykuCiAgICAgICAgICAgIGZvciB4IGluIHJzMToKICAg
:::ICAgICAgICAgICAgIG5hdiA9ICh4LmdldCgnbmF2aWdhdGlvbkVuZHBvaW50Jykg
:::b3Ige30pCiAgICAgICAgICAgICAgICBiZSA9IChuYXYuZ2V0KCdicm93c2VFbmRw
:::b2ludCcpIG9yIHt9KQogICAgICAgICAgICAgICAgYmlkID0gc3RyKGJlLmdldCgn
:::YnJvd3NlSWQnKSBvciAnJykKICAgICAgICAgICAgICAgIGlmIGJpZC5zdGFydHN3
:::aXRoKCdVQycpIGFuZCB4LmdldCgndGV4dCcpOgogICAgICAgICAgICAgICAgICAg
:::IGNhbmFsID0gc3RyKHhbJ3RleHQnXSkuc3RyaXAoKQogICAgICAgICAgICAgICAg
:::ICAgIGJyZWFrCiAgICAgICAgICAgICMgRHVyYWNpb246IGVsIHVsdGltbyB0cm96
:::byBjb24gZm9ybWEgZGUgdGllbXBvICg0OjMzLAogICAgICAgICAgICAjIDE6MDI6
:::MzApOyBlbiBsYXMgY2FuY2lvbmVzIE11c2ljIG5vIGxhIHRyYWUKICAgICAgICAg
:::ICAgZm9yIHggaW4gcmV2ZXJzZWQocnMxKToKICAgICAgICAgICAgICAgIG1tID0g
:::cmUubWF0Y2gocideKFxkKyk6KFxkXGQpKD86OihcZFxkKSk/JCcsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0cih4LmdldCgndGV4dCcpIG9yICcnKS5z
:::dHJpcCgpKQogICAgICAgICAgICAgICAgaWYgbW06CiAgICAgICAgICAgICAgICAg
:::ICAgYSwgYiwgYyA9IG1tLmdyb3VwcygpCiAgICAgICAgICAgICAgICAgICAgZHVy
:::ID0gKChpbnQoYSkgKiAzNjAwICsgaW50KGIpICogNjAgKyBpbnQoYykpIGlmIGMK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgZWxzZSAoaW50KGEpICogNjAgKyBp
:::bnQoYikpKQogICAgICAgICAgICAgICAgICAgIGJyZWFrCiAgICAgICAgICAgICMg
:::UmVzcGFsZG8gcG9yIHRleHRvIHNpIG5vIGhhYmlhIGVubGFjZSBhbCBjYW5hbAog
:::ICAgICAgICAgICBpZiBub3QgY2FuYWw6CiAgICAgICAgICAgICAgICB0b2RvID0g
:::Jycuam9pbih4LmdldCgndGV4dCcsICcnKSBmb3IgeCBpbiByczEpCiAgICAgICAg
:::ICAgICAgICBwYXJ0ZXMgPSB0b2RvLnNwbGl0KCcg4oCiICcpCiAgICAgICAgICAg
:::ICAgICBjYW5hbCA9IChwYXJ0ZXNbMV0gaWYgbGVuKHBhcnRlcykgPj0gMgogICAg
:::ICAgICAgICAgICAgICAgICAgICAgZWxzZSBwYXJ0ZXNbMF0pLnN0cmlwKCkKICAg
:::ICAgICAgICAgY2FuYWwgPSByZS5zdWIocidccystXHMrVG9waWMkJywgJycsIGNh
:::bmFsKS5zdHJpcCgpCiAgICAgICAgaXRlbXMuYXBwZW5kKGRpY3QoCiAgICAgICAg
:::ICAgIHVybD0naHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0nICsgdmlk
:::LAogICAgICAgICAgICBpZD12aWQsCiAgICAgICAgICAgIHRpdHVsbz10aXR1bG9b
:::OjkwXSwKICAgICAgICAgICAgY2FuYWw9Y2FuYWxbOjM4XSwKICAgICAgICAgICAg
:::ZHVyPWR1cikpCiAgICAgICAgaWYgbGVuKGl0ZW1zKSA+PSBsaW1pdGU6CiAgICAg
:::ICAgICAgIGJyZWFrCiAgICByZXR1cm4gaXRlbXMKCgpkZWYgZXNfdXJsX3BsYXls
:::aXN0KHVybCk6CiAgICAiIiJUcnVlIHNpIGxhIFVSTCBwZXJ0ZW5lY2UgYSB1bmEg
:::bGlzdGEgZGUgcmVwcm9kdWNjacOzbiAobGxldmEgbGlzdD0pLiIiIgogICAgdHJ5
:::OgogICAgICAgIHJldHVybiAnbGlzdCcgaW4gcGFyc2VfcXModXJscGFyc2UodXJs
:::KS5xdWVyeSkKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZh
:::bHNlCgoKZGVmIGVzX3NvbG9fbGlzdGEodXJsKToKICAgICIiIlRydWUgc2kgbGEg
:::VVJMIGVzIHVuYSBwbGF5bGlzdCBwdXJhLCBzaW4gdmlkZW8gaW5kaXZpZHVhbCAo
:::c2luIHY9KS4iIiIKICAgIHRyeToKICAgICAgICBwID0gdXJscGFyc2UodXJsKQog
:::ICAgICAgIGlmICd2JyBpbiBwYXJzZV9xcyhwLnF1ZXJ5KSBvciAneW91dHUuYmUn
:::IGluIChwLm5ldGxvYyBvciAnJyk6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQog
:::ICAgICAgIHJldHVybiAocC5wYXRoIG9yICcnKS5yc3RyaXAoJy8nKS5lbmRzd2l0
:::aCgnL3BsYXlsaXN0JykKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0
:::dXJuIEZhbHNlCgoKZGVmIHJ1dGFfZXhwYW5kKHApOgogICAgIiIiQ29udmllcnRl
:::IGxvIGVzY3JpdG8gZW4gZWwgY2FtcG8gZGUgY2FycGV0YSBlbiB1bmEgcnV0YSBk
:::ZQogICAgdmVyZGFkOiBleHBhbmRlIH4geSB+dXN1YXJpbyAob3MucGF0aC5leHBh
:::bmR2YXJzIE5PIGxvcyBleHBhbmRlKQogICAgeSBsYXMgdmFyaWFibGVzIGRlIGVu
:::dG9ybm8sIHkgcXVpdGEgY29taWxsYXMgc29icmFudGVzLiIiIgogICAgcmV0dXJu
:::IFBhdGgob3MucGF0aC5leHBhbmR1c2VyKAogICAgICAgIG9zLnBhdGguZXhwYW5k
:::dmFycyhzdHIocCkuc3RyaXAoKS5zdHJpcCgnIicpKSkpCgoKZGVmIGFicmlyX2Nh
:::cnBldGEocnV0YSk6CiAgICAiIiJBYnJlIGxhIGNhcnBldGEgZW4gZWwgZ2VzdG9y
:::IGRlIGFyY2hpdm9zIGRlbCBzaXN0ZW1hLgogICAgRGV2dWVsdmUgVHJ1ZSBzaSBz
:::ZSBsYW56byBhbGd1biB2aXNvciAodjIuMjgpLiBFbiBMaW51eCB4ZGctb3Blbgog
:::ICAgYSB2ZWNlcyBubyBleGlzdGUsIG8gZXhpc3RlIHBlcm8gbm8gc2FiZSBxdWUg
:::aGFjZXIgY29uIGxhIHJ1dGEKICAgIChzaW4gR1Zmcywgc2luIG5hdmVnYWRvciBw
:::b3IgZGVmZWN0by4uLikgeSBzYWxpYSBzaW4gYWJyaXIgTkFEQSB5CiAgICBzaW4g
:::YXZpc2FyOiBhaG9yYSBzZSBwcnVlYmFuIHZhcmlvcyB2aXNvcmVzIHBvciBvcmRl
:::biB5IGVsIHF1ZQogICAgZmFsbGUgcmFwaWRvIGRlamEgcGFzbyBhbCBzaWd1aWVu
:::dGUuIFdpbmRvd3Mgbm8gY2FtYmlhLiIiIgogICAgcCA9IHN0cihydXRhKQogICAg
:::aWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgIHRyeToKICAgICAgICAgICAgb3Mu
:::c3RhcnRmaWxlKHApICAjIG5vcWE6IHNvbG8gV2luZG93cwogICAgICAgICAgICBy
:::ZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAg
:::IHJldHVybiBGYWxzZQogICAgdmlzb3JlcyA9ICgKICAgICAgICAoWyd4ZGctb3Bl
:::bicsIHBdLCBUcnVlKSwgICAgICAjIGdlbmVyaWNvOiBtaXJhciBzaSBmYWxsYSBy
:::YXBpZG8KICAgICAgICAoWydnaW8nLCAnb3BlbicsIHBdLCBUcnVlKSwKICAgICAg
:::ICAoWydrZGUtb3BlbjUnLCBwXSwgRmFsc2UpLAogICAgICAgIChbJ2tkZS1vcGVu
:::JywgcF0sIEZhbHNlKSwKICAgICAgICAoWydwY21hbmZtLXF0JywgcF0sIEZhbHNl
:::KSwKICAgICAgICAoWyd0aHVuYXInLCBwXSwgRmFsc2UpLAogICAgICAgIChbJ25h
:::dXRpbHVzJywgcF0sIEZhbHNlKSwKICAgICAgICAoWydkb2xwaGluJywgcF0sIEZh
:::bHNlKSwKICAgICkKICAgIGZvciBjbWQsIGVzcGVyYXIgaW4gdmlzb3JlczoKICAg
:::ICAgICBleGUgPSBzaHV0aWwud2hpY2goY21kWzBdKQogICAgICAgIGlmIG5vdCBl
:::eGU6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICBwcm9jID0gc3VicHJvY2Vzcy5Qb3BlbigKICAgICAgICAgICAgICAgIGNtZCwg
:::c3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwKICAgICAgICAgICAgICAgIHN0ZGVy
:::cj1zdWJwcm9jZXNzLkRFVk5VTEwsIHN0YXJ0X25ld19zZXNzaW9uPVRydWUpCiAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgY29udGludWUKICAg
:::ICAgICBpZiBub3QgZXNwZXJhcjoKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAg
:::ICAgICAjIExvcyBnZW5lcmljb3MgKHhkZy1vcGVuL2dpbykgYSB2ZWNlcyBzYWxl
:::biBhbCBpbnN0YW50ZSBjb24gdW4KICAgICAgICAjIGVycm9yIChzaW4gR1Zmcywg
:::c2luIG5hZGEgYXNvY2lhZG8uLi4pLiBTaSBzaWd1ZSB2aXZvIG8gc2FsaW8KICAg
:::ICAgICAjIGJpZW4sIGZ1bmNpb25vOyBzaSBubywgcHJvYmFtb3MgZWwgc2lndWll
:::bnRlIHZpc29yLgogICAgICAgIHRyeToKICAgICAgICAgICAgdGltZS5zbGVlcCgw
:::LjQpCiAgICAgICAgICAgIGlmIHByb2MucG9sbCgpIGlzIE5vbmUgb3IgcHJvYy5w
:::b2xsKCkgPT0gMDoKICAgICAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgIHJl
:::dHVybiBGYWxzZQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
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
:::ICAgICAgbG9nKCdDb25zZWpvOiBlc3BlcmEgdW5vcyBtaW51dG9zIHkgdnVlbHZl
:::IGEgJwogICAgICAgICAgICAgICAgICAgICdkZXNjYXJnYXIsIG8gcHJ1ZWJhIGNv
:::biBvdHJhIHJlZCAoZWwgd2lmaSBkZSAnCiAgICAgICAgICAgICAgICAgICAgJ2Nh
:::c2EpOiBjb24gbGEgcmVkIGxpbXBpYSBzdWVsZSBzYWxpciBsYSBjYWxpZGFkICcK
:::ICAgICAgICAgICAgICAgICAgICAnYnVlbmEuJywgJ2dyaXMnKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKCdFbCByZWludGVudG8gZmFsbMOz
:::OiAnCiAgICAgICAgICAgICAgICAgICAgKyBzdHIoc2VsZi5fbXNnX2Vycm9yKGUp
:::KVs6MTIwXSwgJ2F2aXNvJykKICAgICAgICAgICAgICAgIGxvZygnU2UgY29uc2Vy
:::dmEgbGEgZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2dyaXMnKQogICAgICAgICAgICBy
:::ZXR1cm4gYXJjaGl2bwogICAgICAgIGlmIG5vdCAoYXJjaGl2bzIgYW5kIFBhdGgo
:::YXJjaGl2bzIpLmV4aXN0cygpKToKICAgICAgICAgICAgbG9nKCdFbCByZWludGVu
:::dG8gbm8gcHJvZHVqbyBhcmNoaXZvOyBzZSBjb25zZXJ2YSBsYSAnCiAgICAgICAg
:::ICAgICAgICAnZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2F2aXNvJykKICAgICAgICAg
:::ICAgcmV0dXJuIGFyY2hpdm8KICAgICAgICBhcmNoaXZvMiA9IFBhdGgoYXJjaGl2
:::bzIpCiAgICAgICAgZnVlbnRlMiA9IF9GVUVOVEUuZ2V0KCdhYnInKSBvciAwLjAK
:::ICAgICAgICBmaW5hbCA9IGRlc3Rpbm8gLyBhcmNoaXZvMi5uYW1lCiAgICAgICAg
:::aWYgZnVlbnRlMiA+PSBwZWRpZGEgKiAwLjk6CiAgICAgICAgICAgIGlmIF9yZWVt
:::cGxhemFyX2FyY2hpdm8oYXJjaGl2bywgYXJjaGl2bzIsIGZpbmFsKToKICAgICAg
:::ICAgICAgICAgIGxvZyhmJ+KclCDCoUFob3JhIHPDrSEgIHtmaW5hbC5uYW1lfScK
:::ICAgICAgICAgICAgICAgICAgICBmJ3t0ZXh0b19jYWxpZGFkKGNsYXZlLCBjYWxp
:::ZGFkX2FyZyl9JywgJ29rJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAg
:::ICAgIGxvZygnTm8gc2UgcHVkbyByZWVtcGxhemFyIGVsIGFyY2hpdm87IHNlIGNv
:::bnNlcnZhIGxhICcKICAgICAgICAgICAgICAgICAgICAnZGVzY2FyZ2EgYW50ZXJp
:::b3IuJywgJ2F2aXNvJykKICAgICAgICAgICAgcmV0dXJuIGZpbmFsIGlmIGZpbmFs
:::LmV4aXN0cygpIGVsc2UgYXJjaGl2bwogICAgICAgIGlmIGZ1ZW50ZTIgPiBmdWVu
:::dGUxICogMS4wNToKICAgICAgICAgICAgaWYgX3JlZW1wbGF6YXJfYXJjaGl2byhh
:::cmNoaXZvLCBhcmNoaXZvMiwgZmluYWwpOgogICAgICAgICAgICAgICAgbG9nKGYn
:::4pyUIE1lam9yw7MgYSB+e2ludChyb3VuZChmdWVudGUyKSl9aywgcGVybyBZb3VU
:::dWJlICcKICAgICAgICAgICAgICAgICAgICBmJ25vIHRpZW5lIHtwZWRpZGF9ayBh
:::aG9yYTsgc2UgcXVlZMOzIGNvbiBsYSBtZWpvci4nLAogICAgICAgICAgICAgICAg
:::ICAgICdhdmlzbycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBs
:::b2coJ05vIHNlIHB1ZG8gcmVlbXBsYXphciBlbCBhcmNoaXZvOyBzZSBjb25zZXJ2
:::YSBsYSAnCiAgICAgICAgICAgICAgICAgICAgJ2Rlc2NhcmdhIGFudGVyaW9yLics
:::ICdhdmlzbycpCiAgICAgICAgICAgIHJldHVybiBmaW5hbCBpZiBmaW5hbC5leGlz
:::dHMoKSBlbHNlIGFyY2hpdm8KICAgICAgICB0cnk6CiAgICAgICAgICAgIGFyY2hp
:::dm8yLnVubGluaygpCiAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAg
:::IHBhc3MKICAgICAgICBsb2coZidZb3VUdWJlIHNpZ3VlIHNpbiBvZnJlY2VyIHtw
:::ZWRpZGF9azsgc2UgY29uc2VydmEgbGEgJwogICAgICAgICAgICBmJ2Rlc2Nhcmdh
:::ICh+e2ludChyb3VuZChmdWVudGUxKSl9aykuJywgJ2dyaXMnKQogICAgICAgIHJl
:::dHVybiBhcmNoaXZvCiAgICBmaW5hbGx5OgogICAgICAgIF9BTlRJX0JPVFsnY29t
:::Ym8nXSA9IDAKICAgICAgICBzaHV0aWwucm10cmVlKHRtcCwgaWdub3JlX2Vycm9y
:::cz1UcnVlKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLSBhbnRpLWJsb3F1ZW8gZGUgWW91VHViZSAodjIuOSkKIyBDdWFuZG8g
:::WW91VHViZSBkZXNjb25mw61hIGRlIHVuYSByZWQgKHdpZmkgY29tcGFydGlkbywg
:::ZGF0b3MgbcOzdmlsZXMsIFZQTgojIG8gbXVjaGFzIGRlc2NhcmdhcyBzZWd1aWRh
:::cykgcmVzcG9uZGUgYSBsb3MgY2xpZW50ZXMgd2ViIGNvbiAiU2lnbiBpbiB0bwoj
:::IGNvbmZpcm0geW91J3JlIG5vdCBhIGJvdCIgbyBIVFRQIDQyOS4gRGVmZW5zYSBl
:::biBjYXBhczoKIyAgIDEpIFBvciBkZWZlY3RvIGxvcyBmb3JtYXRvcyBzZSBwaWRl
:::biBjb24gbG9zIGNsaWVudGVzIGRlIGxhcyBBUFBTCiMgICAgICBtw7N2aWxlcyAo
:::YW5kcm9pZC9pb3MvbXdlYiksIHF1ZSBlbiBsYSBtYXlvcsOtYSBkZSBsYXMgcmVk
:::ZXMgbm8gcGFzYW4KIyAgICAgIHBvciBlc2UgY2hlcXVlby4KIyAgIDIpIFNpIGF1
:::biBhc8OtIFlvdVR1YmUgaW5zaXN0ZSwgbGEgZGVzY2FyZ2Egc2UgcmVpbnRlbnRh
:::IFVOQSB2ZXogc29sYQojICAgICAgY29uIGVsIGNvbWJvIDIgKGFuZHJvaWRfdnIv
:::YW5kcm9pZC9pb3MsIHNpbiBjbGllbnRlcyB3ZWIpIHRyYXMgdW5hCiMgICAgICBw
:::ZXF1ZcOxYSBwYXVzYSBwYXJhIGRlamFyIGVuZnJpYXIgZWwgNDI5LgojICAgMykg
:::w5psdGltYSBsw61uZWEgKHYyLjI5KTogZWwgZGVzcGxlZ2FibGUgZGUgY29va2ll
:::cyBzZSBSRVRJUsOTIGRlIGxhCiMgICAgICB2ZW50YW5hOyBzaSBlbiBhanVzdGVz
:::Lmpzb24gcXVlZMOzIHVuIG5hdmVnYWRvciBkZSB1bmEgY29uZmlndXJhY2nDs24K
:::IyAgICAgIGFudGVyaW9yLCBzdXMgQ09PS0lFUyBzZSB1c2FuIGlndWFsbWVudGUg
:::YXF1w60gZW4gc2lsZW5jaW8gKGNvbgojICAgICAgc2VzacOzbiBhYmllcnRhIFlv
:::dVR1YmUgbm8gcGlkZSB2ZXJpZmljYWNpw7NuKS4KQ09NQk9TX0FOVElfQk9UID0g
:::KAogICAgKCdhbmRyb2lkJywgJ2lvcycsICdtd2ViJyksCiAgICAoJ2FuZHJvaWRf
:::dnInLCAnYW5kcm9pZCcsICdpb3MnKSwKKQpOQVZFR0FET1JFU19DT09LSUVTID0g
:::KCdmaXJlZm94JywgJ2Nocm9tZScsICdlZGdlJywgJ2JyYXZlJywgJ29wZXJhJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAndml2YWxkaScpCl9BTlRJX0JPVCA9IHsn
:::Y29tYm8nOiAwfSAgICAgICMgY29tYm8gZW4gY3Vyc28gKGRpY3QgbXV0YWJsZSA9
:::IGdsb2JhbCkKCgpkZWYgX2FudGlfYm90KG8pOgogICAgIiIiSW55ZWN0YSBlbiBs
:::YXMgb3BjaW9uZXMgZGUgeXQtZGxwIGxhIHbDrWEgYW50aS1ibG9xdWVvIGVuIGN1
:::cnNvLiIiIgogICAgY29tYm8gPSBfQU5USV9CT1RbJ2NvbWJvJ10KICAgIGlmIGNv
:::bWJvID49IDA6CiAgICAgICAgb1snZXh0cmFjdG9yX2FyZ3MnXSA9IHsneW91dHVi
:::ZSc6IHsncGxheWVyX2NsaWVudCc6CiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGxpc3QoQ09NQk9TX0FOVElfQk9UW2NvbWJvXSl9fQogICAgICAgIG9bJ2Zv
:::cmNlaXB2NCddID0gVHJ1ZQogICAgIyB2Mi4xNTogY29tYm8gLTEgPSB2w61hIGNs
:::w6FzaWNhIGRlIGxhIHYyLjg6IGNsaWVudGVzIHBvciBkZWZlY3RvIGRlCiAgICAj
:::IHl0LWRscCwgc2luIGZvcnphciBjbGllbnRlcyBtw7N2aWxlcyBuaSBJUHY0IChs
:::YXMgY29va2llcywgc2kgZWwKICAgICMgdXN1YXJpbyBsYXMgZWxpZ2nDsywgc2Ug
:::c2lndWVuIHVzYW5kbzogc29uIGRlY2lzacOzbiBleHBsw61jaXRhIHN1eWEpLgog
:::ICAgbmF2ZWdhZG9yID0gc3RyKEFKVVNURVMuZ2V0KCdjb29raWVzJywgJycpIG9y
:::ICcnKS5zdHJpcCgpLmxvd2VyKCkKICAgIGlmIG5hdmVnYWRvciBpbiBOQVZFR0FE
:::T1JFU19DT09LSUVTOgogICAgICAgIG9bJ2Nvb2tpZXNmcm9tYnJvd3NlciddID0g
:::KG5hdmVnYWRvciwpCiAgICByZXR1cm4gbwoKCmRlZiBfZXNfYmxvcXVlb19ib3Qo
:::dGV4dG8pOgogICAgIiIiVHJ1ZSBzaSBlbCBlcnJvciBkZSB5dC1kbHAgZXMgZWwg
:::Y2hlcXVlbyBhbnRpLWJvdCBvIHVuIDQyOS4iIiIKICAgIHQgPSAodGV4dG8gb3Ig
:::JycpLmxvd2VyKCkKICAgIHJldHVybiAoJ25vdCBhIGJvdCcgaW4gdCBvciAnc2ln
:::biBpbiB0byBjb25maXJtJyBpbiB0CiAgICAgICAgICAgIG9yICd0b28gbWFueSBy
:::ZXF1ZXN0cycgaW4gdCBvciAnaHR0cCBlcnJvciA0MjknIGluIHQKICAgICAgICAg
:::ICAgb3IgJyBlcnJvciA0MjknIGluIHQpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHNlbGVjY2nDs24gZXN0cmlj
:::dGEgZGUgY2FsaWRhZCAodjIuMTcpCmRlZiBfc2VsZWN0b3JfZm9ybWF0b19lc3Ry
:::aWN0byhub21icmVfZm10LCBjYWxpZGFkX2ticHMsIGVzX3dtYT1GYWxzZSwgaW50
:::ZW50bz0wKToKICAgICIiIgogICAgQ29uc3RydXllIGVsIHNlbGVjdG9yIGRlIGZv
:::cm1hdG8gZGUgeXQtZGxwIHBhcmEgZXhpZ2lyIGNhbGlkYWQgbcOtbmltYS4KICAg
:::IAogICAgQWhvcmEgdXNhIHNlbGVjdG9yZXMgcHJvZ3Jlc2l2b3Mgc2Vnw7puIGVs
:::IGludGVudG86CiAgICAtIGludGVudG8gMDogYmVzdGF1ZGlvW2Ficj49WF0gICAg
:::IChleGlnZSBjYWxpZGFkIGV4YWN0YSBvIHN1cGVyaW9yKQogICAgLSBpbnRlbnRv
:::IDE6IGJlc3RhdWRpb1thYnI+PVgqMC45NV0gKHBlcm1pdGUgNSUgbWVub3MpCiAg
:::ICAtIGludGVudG8gMjogYmVzdGF1ZGlvW2Ficj49WCowLjg1XSAocGVybWl0ZSAx
:::NSUgbWVub3MpCiAgICAtIGludGVudG8gMys6IGJlc3RhdWRpby9iZXN0ICAgICAg
:::ICAgIChsbyBtZWpvciBkaXNwb25pYmxlKQogICAgIiIiCiAgICBpZiBub21icmVf
:::Zm10IGluICgnRkxBQycsICdXQVYnLCAnQVZJJyk6CiAgICAgICAgcmV0dXJuICdi
:::ZXN0YXVkaW8vYmVzdCcgICMgc2luIHDDqXJkaWRhIG8gdmlkZW8sIG5vIGFwbGlj
:::YSBiaXRyYXRlCiAgICAKICAgICMgUGFyYSBXTUEsIGxhIGNhbGlkYWQgc2UgYXBs
:::aWNhIGVuIGxhIGNvbnZlcnNpw7NuIEZGbXBlZywgbm8gZW4gbGEgZGVzY2FyZ2EK
:::ICAgIGlmIGVzX3dtYToKICAgICAgICByZXR1cm4gJ2Jlc3RhdWRpby9iZXN0Jwog
:::ICAgCiAgICBrYnBzID0gaW50KGNhbGlkYWRfa2JwcykKICAgICMgU2VsZWN0b3Jl
:::cyBwcm9ncmVzaXZvczogY2FkYSBpbnRlbnRvIGVzIG3DoXMgcGVybWlzaXZvCiAg
:::ICBpZiBpbnRlbnRvID09IDA6CiAgICAgICAgIyBJbnRlbnRvIDE6IGV4aWdpciBj
:::YWxpZGFkIGV4YWN0YSBvIHN1cGVyaW9yIChzaW4gdG9sZXJhbmNpYSkKICAgICAg
:::ICByZXR1cm4gZidiZXN0YXVkaW9bYWJyPj17a2Jwc31dJwogICAgZWxpZiBpbnRl
:::bnRvID09IDE6CiAgICAgICAgIyBJbnRlbnRvIDI6IHBlcm1pdGlyIDUlIG1lbm9z
:::CiAgICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlvW2Ficj49e2ludChrYnBzICogMC45
:::NSl9XScKICAgIGVsaWYgaW50ZW50byA9PSAyOgogICAgICAgICMgSW50ZW50byAz
:::OiBwZXJtaXRpciAxNSUgbWVub3MKICAgICAgICByZXR1cm4gZidiZXN0YXVkaW9b
:::YWJyPj17aW50KGticHMgKiAwLjg1KX1dJwogICAgZWxzZToKICAgICAgICAjIElu
:::dGVudG8gNCs6IGxvIG1lam9yIGRpc3BvbmlibGUgKGZhbGxiYWNrIGZpbmFsKQog
:::ICAgICAgIHJldHVybiAnYmVzdGF1ZGlvL2Jlc3QnCgoKZGVmIF92ZXJpZmljYXJf
:::Y2FsaWRhZF9kZXNjYXJnYWRhKGFyY2hpdm8sIGNhbGlkYWRfcGVkaWRhX2ticHMs
:::IGNvbGEpOgogICAgIiIiCiAgICBWZXJpZmljYSBsYSBjYWxpZGFkIHJlYWwgZGVs
:::IGFyY2hpdm8gZGVzY2FyZ2FkbyB1c2FuZG8gZmZwcm9iZS4KICAgIFJldG9ybmEg
:::KG9rLCBiaXRyYXRlX3JlYWxfa2JwcykgZG9uZGUgb2s9VHJ1ZSBzaSBjdW1wbGUg
:::byBzdXBlcmEgbG8gcGVkaWRvLgogICAgIiIiCiAgICBpZiBub3QgYXJjaGl2byBv
:::ciBub3QgYXJjaGl2by5leGlzdHMoKSBvciBGRlBST0JFIGlzIE5vbmU6CiAgICAg
:::ICAgcmV0dXJuIEZhbHNlLCAwCiAgICAKICAgIHRyeToKICAgICAgICByID0gc3Vi
:::cHJvY2Vzcy5ydW4oCiAgICAgICAgICAgIFtzdHIoRkZQUk9CRSksICctdicsICdl
:::cnJvcicsICctc2hvd19lbnRyaWVzJywKICAgICAgICAgICAgICdmb3JtYXQ9Yml0
:::X3JhdGUnLCAnLW9mJywgJ2pzb24nLCBzdHIoYXJjaGl2byldLAogICAgICAgICAg
:::ICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLCBzdGRlcnI9c3VicHJvY2Vzcy5QSVBF
:::LAogICAgICAgICAgICB0ZXh0PVRydWUsIGVuY29kaW5nPSd1dGYtOCcsIGVycm9y
:::cz0ncmVwbGFjZScsIHRpbWVvdXQ9MTUpCiAgICAgICAgZGF0b3MgPSBqc29uLmxv
:::YWRzKHIuc3Rkb3V0IG9yICd7fScpLmdldCgnZm9ybWF0Jywge30pCiAgICAgICAg
:::Yml0cmF0ZSA9IGludChmbG9hdChkYXRvcy5nZXQoJ2JpdF9yYXRlJykgb3IgMCkg
:::LyAxMDAwKQogICAgICAgICMgVmVyaWZpY2FjacOzbiBlc3RyaWN0YTogOTUlIGRl
:::IHRvbGVyYW5jaWEgKGFudGVzIDEwJSkKICAgICAgICByZXR1cm4gYml0cmF0ZSA+
:::PSBpbnQoY2FsaWRhZF9wZWRpZGFfa2JwcyAqIDAuOTUpLCBiaXRyYXRlCiAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZSwgMAoKCiMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBl
:::c2NhbGVyYSBkZSByZWludGVudG9zCiMgdjIuMTU6IHNpIHVuYSBkZXNjYXJnYSBz
:::dWVsdGEgZmFsbGEsIHNlIHBydWViYSBhdXRvbcOhdGljYW1lbnRlIHBvcgojIHZh
:::cmlhcyB2w61hcyAoc2llbXByZSBwaWRpZW5kbyBsYSBjYWxpZGFkIHNlbGVjY2lv
:::bmFkYSkgYW50ZXMgZGUgZGFyIGVsCiMgZmFsbG8gcG9yIGRlZmluaXRpdm86CiMg
:::ICAxKSBsYSB2w61hIGNsw6FzaWNhIGRlIGxhIHYyLjg6IGNsaWVudGVzIHBvciBk
:::ZWZlY3RvIGRlIHl0LWRscAojICAgMikgbG9zIGNsaWVudGVzIG3Ds3ZpbGVzIGRl
:::IGxhIHYyLjk6IGFuZHJvaWQvaW9zL213ZWIKIyAgIDMpIGxhIHbDrWEgc2luIGNs
:::aWVudGVzIHdlYiBkZSBsYSB2Mi45OiBhbmRyb2lkX3ZyL2FuZHJvaWQvaW9zCiMg
:::U2kgWW91VHViZSBwaWRlIGNvbmZpcm1hY2nDs24gKGJvdC80MjkpIHNlIHBhc2Eg
:::YSBsYSB2w61hIHNpZ3VpZW50ZS4gU2kKIyBlbCB2aWRlbyB0aWVuZSByZXN0cmlj
:::Y2nDs24gZGUgZWRhZCwgbGEgZXNjYWxlcmEgc2UgY29ydGE6IG5pbmd1bmEgdsOt
:::YQojIGFuw7NuaW1hIGxhIHBhc2EuCkVTQ0FMRVJBX1ZJQVMgPSAoCiAgICAoLTEs
:::ICdsYSB2w61hIGNsw6FzaWNhIChjb21vIGxhIHYyLjgpJyksCiAgICAoMCwgJ2xv
:::cyBjbGllbnRlcyBtw7N2aWxlcyAoYW5kcm9pZC9pb3MpJyksCiAgICAoMSwgJ2xh
:::IHbDrWEgaW50ZXJuYSBhbHRlcm5hdGl2YSAoYW5kcm9pZF92ciknKSwKKQoKCmRl
:::ZiBkZXNjYXJnYV9jb25fZXNjYWxlcmEoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgY29sYSk6CiAgICAiIiJ2Mi4xNTogaW50ZW50YSBsYSBkZXNjYXJnYSBwb3Ig
:::bGFzIHbDrWFzIGRlIEVTQ0FMRVJBX1ZJQVMgZW4gb3JkZW4KICAgIGhhc3RhIHF1
:::ZSB1bmEgc2FsZ2EsIHNpZW1wcmUgcGlkaWVuZG8gbGEgY2FsaWRhZCBzZWxlY2Np
:::b25hZGEuCiAgICBEZXZ1ZWx2ZSAoYXJjaGl2b3xOb25lLCBjbGFzZXxOb25lLCBt
:::ZW5zYWplKSBkb25kZSBjbGFzZSBOb25lID0KICAgIMOpeGl0bywgJ2VkYWQnID0g
:::cmVzdHJpY2Npw7NuIGRlIGVkYWQsICdib3QnID0gWW91VHViZSBwaWRpw7MKICAg
:::IHZlcmlmaWNhY2nDs24gcG9yIHRvZGFzIGxhcyB2w61hcywgJ290cm8nID0gZmFs
:::bG8gbm9ybWFsLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAg
:::Y29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICB1bHRpbW8gPSAnJwogICAgdHJ5
:::OgogICAgICAgIGZvciBpLCAobW9kbywgbm9tYnJlKSBpbiBlbnVtZXJhdGUoRVND
:::QUxFUkFfVklBUyk6CiAgICAgICAgICAgIGlmIGk6CiAgICAgICAgICAgICAgICB0
:::aW1lLnNsZWVwKDMpICAgIyByZXNwaXJvIGVudHJlIHbDrWFzIChkZWphciBlbmZy
:::aWFyIGVsIDQyOSkKICAgICAgICAgICAgX0FOVElfQk9UWydjb21ibyddID0gbW9k
:::bwogICAgICAgICAgICBzaWd1aWVudGUgPSAoRVNDQUxFUkFfVklBU1tpICsgMV1b
:::MV0KICAgICAgICAgICAgICAgICAgICAgICAgIGlmIGkgKyAxIDwgbGVuKEVTQ0FM
:::RVJBX1ZJQVMpIGVsc2UgTm9uZSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEodXJsLCBjbGF2ZSwg
:::Y2FsaWRhZF9hcmcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBlbWJlYmVyLCBkZXN0aW5vLCBjb2xhKQogICAgICAgICAgICAg
:::ICAgaWYgYXJjaGl2byBhbmQgUGF0aChhcmNoaXZvKS5leGlzdHMoKToKICAgICAg
:::ICAgICAgICAgICAgICByZXR1cm4gYXJjaGl2bywgTm9uZSwgJycKICAgICAgICAg
:::ICAgICAgIHVsdGltbyA9ICdlbCBhcmNoaXZvIGZpbmFsIG5vIGFwYXJlY2nDsyBk
:::b25kZSBzZSBlc3BlcmFiYScKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBh
:::cyBlOgogICAgICAgICAgICAgICAgdWx0aW1vID0gc3RyKGUpLnN0cmlwKCkgb3Ig
:::dHlwZShlKS5fX25hbWVfXwogICAgICAgICAgICAgICAgaWYgX2VzX3Jlc3RyaWNj
:::aW9uX2VkYWQodWx0aW1vKToKICAgICAgICAgICAgICAgICAgICByZXR1cm4gTm9u
:::ZSwgJ2VkYWQnLCB1bHRpbW8KICAgICAgICAgICAgICAgIGlmIHNpZ3VpZW50ZToK
:::ICAgICAgICAgICAgICAgICAgICBtb3Rpdm8gPSAoJ1lvdVR1YmUgcGlkacOzIGNv
:::bmZpcm1hY2nDs24nCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIF9l
:::c19ibG9xdWVvX2JvdCh1bHRpbW8pCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGVsc2UgJ0ZhbGzDsyBwb3IgJyArIG5vbWJyZSkKICAgICAgICAgICAgICAg
:::ICAgICBsb2cobW90aXZvICsgJzsgcHJvYmFuZG8gcG9yICcgKyBzaWd1aWVudGUg
:::KyAnLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGlmIHNpZ3VpZW50ZToKICAgICAg
:::ICAgICAgICAgICAgICBsb2coJ05vIHNhbGnDsyBwb3IgJyArIG5vbWJyZSArICc7
:::IHByb2JhbmRvIHBvciAnCiAgICAgICAgICAgICAgICAgICAgICAgICsgc2lndWll
:::bnRlICsgJy4uLicsICdhdmlzbycpCiAgICAgICAgcmV0dXJuIE5vbmUsICgnYm90
:::JyBpZiBfZXNfYmxvcXVlb19ib3QodWx0aW1vKSBlbHNlICdvdHJvJyksIHVsdGlt
:::bwogICAgZmluYWxseToKICAgICAgICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAwCgoK
:::IyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tIG9wY2lvbmVzCmRlZiBvcHRzX2Jhc2UoY2FycGV0
:::YSwgY29sYSk6CiAgICBwcm9ncmVzbywgcG9zdHByb2Nlc28gPSBob29rc19ndWko
:::Y29sYSkKICAgIG8gPSB7CiAgICAgICAgJ291dHRtcGwnOiBzdHIoY2FycGV0YSAv
:::ICclKHRpdGxlKXMuJShleHQpcycpLAogICAgICAgICdxdWlldCc6IFRydWUsCiAg
:::ICAgICAgJ25vX3dhcm5pbmdzJzogVHJ1ZSwKICAgICAgICAnbm9wcm9ncmVzcyc6
:::IFRydWUsCiAgICAgICAgJ25vcGxheWxpc3QnOiBUcnVlLAogICAgICAgICdpZ25v
:::cmVlcnJvcnMnOiBGYWxzZSwKICAgICAgICAncmV0cmllcyc6IDEwLAogICAgICAg
:::ICdmcmFnbWVudF9yZXRyaWVzJzogMTAsCiAgICAgICAgJ3NvY2tldF90aW1lb3V0
:::JzogMzAsCiAgICAgICAgJ2NvbmN1cnJlbnRfZnJhZ21lbnRfZG93bmxvYWRzJzog
:::NCwKICAgICAgICAnd2luZG93c2ZpbGVuYW1lcyc6IFRydWUsCiAgICAgICAgJ292
:::ZXJ3cml0ZXMnOiBGYWxzZSwKICAgICAgICAnbG9nZ2VyJzogUkVHSVNUUk8sCiAg
:::ICAgICAgJ3Byb2dyZXNzX2hvb2tzJzogW3Byb2dyZXNvXSwKICAgICAgICAncG9z
:::dHByb2Nlc3Nvcl9ob29rcyc6IFtwb3N0cHJvY2Vzb10sCiAgICB9CiAgICBpZiBG
:::Rk1QRUc6CiAgICAgICAgb1snZmZtcGVnX2xvY2F0aW9uJ10gPSBzdHIoRkZNUEVH
:::LnBhcmVudCkKICAgIF9hbnRpX2JvdChvKQogICAgcmV0dXJuIG8KCgpkZWYgY29u
:::dmVydGlyX2ZmbXBlZyhjbWQsIGV0aXF1ZXRhLCBjb2xhKToKICAgICIiIkVqZWN1
:::dGEgRkZtcGVnIChsaXN0YSBkZSBhcmd1bWVudG9zLCBzaW4gc2hlbGwpIGNvbiBt
:::YXJxdWVlLiIiIgogICAgY29sYS5wdXQoKCdwcm9nJywgTm9uZSwgZXRpcXVldGEp
:::KQoKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgn
:::bG9nJywgbSwgdCkpCgogICAgdHJ5OgogICAgICAgIHAgPSBzdWJwcm9jZXNzLnJ1
:::bihjbWQsIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUsIHRleHQ9VHJ1ZSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3Jz
:::PSdyZXBsYWNlJykKICAgIGV4Y2VwdCBGaWxlTm90Rm91bmRFcnJvcjoKICAgICAg
:::ICBwID0gTm9uZQogICAgaWYgcCBpcyBOb25lIG9yIHAucmV0dXJuY29kZSAhPSAw
:::OgogICAgICAgIGxvZygn4pyWIEZGbXBlZyBkZXZvbHZpw7MgdW4gZXJyb3I6Jywg
:::J2Vycm9yJykKICAgICAgICBpZiBwIGlzIG5vdCBOb25lOgogICAgICAgICAgICBm
:::b3IgbG4gaW4gKHAuc3RkZXJyIG9yICcnKS5zdHJpcCgpLnNwbGl0bGluZXMoKVst
:::NDpdOgogICAgICAgICAgICAgICAgbG9nKCcgICAnICsgbG5bOjE4MF0sICdncmlz
:::JykKICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCAwLCAnJykpCiAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBhcmNoaXZvX2ZpbmFsKGlu
:::Zm8sIGNhcnBldGEsIGV4dCk6CiAgICAiIiJMb2NhbGl6YSBlbCBhcmNoaXZvIHJl
:::c3VsdGFudGUgKHl0LWRscCBsbyByZXBvcnRhOyBmYWxsYmFjazogbcOhcyBudWV2
:::bykuIiIiCiAgICB0cnk6CiAgICAgICAgZm9yIGQgaW4gKGluZm8uZ2V0KCdyZXF1
:::ZXN0ZWRfZG93bmxvYWRzJykgb3IgW10pOgogICAgICAgICAgICBmID0gZC5nZXQo
:::J2ZpbGVwYXRoJykKICAgICAgICAgICAgaWYgZjoKICAgICAgICAgICAgICAgIHJl
:::dHVybiBQYXRoKGYpCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MK
:::ICAgIGNhbmQgPSBzb3J0ZWQoY2FycGV0YS5nbG9iKCcqLicgKyBleHQpLAogICAg
:::ICAgICAgICAgICAgICBrZXk9bGFtYmRhIHA6IHAuc3RhdCgpLnN0X210aW1lLCBy
:::ZXZlcnNlPVRydWUpCiAgICByZXR1cm4gY2FuZFswXSBpZiBjYW5kIGVsc2UgTm9u
:::ZQoKCmRlZiBsaW1waWFyX21pbmlhdHVyYXMoY2FycGV0YSwgYXJjaGl2byk6CiAg
:::ICAiIiJCb3JyYSBtaW5pYXR1cmFzIHN1ZWx0YXMgcXVlIEVtYmVkVGh1bWJuYWls
:::IGRlamFyYSBzaW4gaW5jcnVzdGFyLiIiIgogICAgZm9yIGV4dCBpbiAoJy53ZWJw
:::JywgJy5qcGcnLCAnLmpwZWcnLCAnLnBuZycpOgogICAgICAgIHQgPSBhcmNoaXZv
:::LndpdGhfc3VmZml4KGV4dCkKICAgICAgICBpZiB0LmV4aXN0cygpOgogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICB0LnVubGluaygpCiAgICAgICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwoKCmRlZiBfbWlu
:::aWF0dXJhX2J5dGVzKGNhcnBldGEsIGFyY2hpdm8pOgogICAgIiIiTGVlIGxvcyBi
:::eXRlcyBkZSBsYSBtaW5pYXR1cmEgcXVlIHl0LWRscCBkZWpvIGp1bnRvIGFsIGFy
:::Y2hpdm8gZmluYWwuIiIiCiAgICBpZiBub3QgYXJjaGl2bzoKICAgICAgICByZXR1
:::cm4gTm9uZQogICAgZm9yIGV4dCBpbiAoJy5qcGcnLCAnLmpwZWcnLCAnLndlYnAn
:::LCAnLnBuZycpOgogICAgICAgIHQgPSBhcmNoaXZvLndpdGhfc3VmZml4KGV4dCkK
:::ICAgICAgICBpZiB0LmV4aXN0cygpOgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICByZXR1cm4gdC5yZWFkX2J5dGVzKCkKICAgICAgICAgICAgZXhjZXB0
:::IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gTm9uZQoK
:::CmRlZiBfZXNfanBnKGRhdG9zKToKICAgIHJldHVybiBib29sKGRhdG9zKSBhbmQg
:::ZGF0b3NbOjNdID09IGInXHhmZlx4ZDhceGZmJwoKCmRlZiBfYV9qcGcoZGF0b3Mp
:::OgogICAgIiIiQ29udmllcnRlIGxvcyBieXRlcyBkZSB1bmEgaW1hZ2VuICh3ZWJw
:::L3BuZy8uLi4pIGEgSlBFRyBjb24gRkZtcGVnLgoKICAgIExvcyByZXByb2R1Y3Rv
:::cmVzIGJhcmF0b3MgKHRpcG8gc2hlaWp1KSBzdWVsZW4gbGVlciBzb2xvIEpQRUc6
:::IGxhCiAgICBtaW5pYXR1cmEgZGUgWW91VHViZSB2aWVuZSBlbiBXZWJQIHkgRW1i
:::ZWRUaHVtYm5haWwgZGUgeXQtZGxwIGxhCiAgICBjb252aWVydGUgYSBQTkcgKCJQ
:::TkcgaXMgcHJlZmVycmVkIHNpbmNlIEpQRUcgaXMgbG9zc3kiKSwgYXNpIHF1ZQog
:::ICAgYXF1aSBub3MgYXNlZ3VyYW1vcyBub3NvdHJvcyBkZSBxdWUgYWNhYmUgZW4g
:::SlBFRy4iIiIKICAgIGlmIG5vdCBkYXRvcyBvciBub3QgRkZNUEVHOgogICAgICAg
:::IHJldHVybiBOb25lCiAgICBiYXNlID0gUGF0aCh0ZW1wZmlsZS5nZXR0ZW1wZGly
:::KCkpIC8gKCdtdXNpa2FsYW5fY2FyYXR1bGFfJWQnICUgb3MuZ2V0cGlkKCkpCiAg
:::ICBvcmlnZW4sIGRlc3Rpbm8gPSBiYXNlLndpdGhfc3VmZml4KCcub3JpZycpLCBi
:::YXNlLndpdGhfc3VmZml4KCcuanBnJykKICAgIHRyeToKICAgICAgICBvcmlnZW4u
:::d3JpdGVfYnl0ZXMoZGF0b3MpCiAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAog
:::ICAgICAgICAgICBbc3RyKEZGTVBFRyksICcteScsICctbG9nbGV2ZWwnLCAnZXJy
:::b3InLCAnLWknLCBzdHIob3JpZ2VuKSwKICAgICAgICAgICAgICctcTp2JywgJzIn
:::LCBzdHIoZGVzdGlubyldLAogICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5E
:::RVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMKQogICAgICAgIGlmIHIu
:::cmV0dXJuY29kZSA9PSAwIGFuZCBkZXN0aW5vLmV4aXN0cygpOgogICAgICAgICAg
:::ICBqcGcgPSBkZXN0aW5vLnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBpZiBfZXNf
:::anBnKGpwZyk6CiAgICAgICAgICAgICAgICByZXR1cm4ganBnCiAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAgIGZpbmFsbHk6CiAgICAgICAgZm9y
:::IGYgaW4gKG9yaWdlbiwgZGVzdGlubyk6CiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIGYudW5saW5rKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6
:::CiAgICAgICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gTm9uZQoKCmRlZiBfd21f
:::cGljdHVyZShqcGcsIGRlc2NyaXBjaW9uPScnKToKICAgICIiIkVtcGFxdWV0YSB1
:::bm9zIGJ5dGVzIEpQRUcgZW4gZWwgYXRyaWJ1dG8gV00vUGljdHVyZSBkZWwgY29u
:::dGVuZWRvcgogICAgQVNGICh0aXBvIDMgPSBwb3J0YWRhIGZyb250YWwpLCBjb21v
:::IGhhY2lhIGVsIHNjcmlwdCBhbnRpZ3VvLiIiIgogICAgZGVmIHUxNihzKToKICAg
:::ICAgICByZXR1cm4gc3RyKHMpLmVuY29kZSgndXRmLTE2LWxlJykgKyBiJ1x4MDBc
:::eDAwJwoKICAgIG1pbWUgPSB1MTYoJ2ltYWdlL2pwZWcnKQogICAgZGVzYyA9IHUx
:::NihkZXNjcmlwY2lvbikKICAgIHJldHVybiAoYidceDAzJyArIGxlbihtaW1lKS50
:::b19ieXRlcyg0LCAnbGl0dGxlJykgKyBtaW1lCiAgICAgICAgICAgICsgbGVuKGRl
:::c2MpLnRvX2J5dGVzKDQsICdsaXR0bGUnKSArIGRlc2MgKyBqcGcpCgoKZGVmIF9t
:::b292X3ByaW1lcm8ocnV0YSk6CiAgICAiIiJUcnVlIHNpIGVsIGF0b21vICdtb292
:::JyBlc3RhIEFOVEVTIHF1ZSAnbWRhdCcgZW50cmUgbGFzIGNhamFzCiAgICB0b3At
:::bGV2ZWwgZGVsIE1QNC9NNEEgKGVsIG9yZGVuICdmYXN0c3RhcnQnIGRlIGlUdW5l
:::cykuIFNvbG8gbGVlCiAgICBsYSBjYWJlY2VyYSAoNCBNQikgY29uIHVuIHBhc2Ug
:::ZGUgdGFtYW5vczogbm8gY2FyZ2EgZWwgYXJjaGl2by4iIiIKICAgIHRyeToKICAg
:::ICAgICB3aXRoIG9wZW4ocnV0YSwgJ3JiJykgYXMgZmg6CiAgICAgICAgICAgIGNh
:::YiA9IGZoLnJlYWQoNCA8PCAyMCkKICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAg
:::IHJldHVybiBGYWxzZQogICAgcG9zLCBmaW4gPSAwLCBsZW4oY2FiKQogICAgd2hp
:::bGUgcG9zICsgOCA8PSBmaW46CiAgICAgICAgdGlwbyA9IGNhYltwb3MgKyA0OnBv
:::cyArIDhdCiAgICAgICAgaWYgdGlwbyBpbiAoYidtb292JywgYidtZGF0Jyk6CiAg
:::ICAgICAgICAgIHJldHVybiB0aXBvID09IGInbW9vdicKICAgICAgICBzaXplID0g
:::aW50LmZyb21fYnl0ZXMoY2FiW3Bvczpwb3MgKyA0XSwgJ2JpZycpCiAgICAgICAg
:::aWYgc2l6ZSA9PSAxOiAgICAgICAgICAgICAgICAgICAgICAgIyBsYXJnZXNpemUg
:::ZGUgNjQgYml0cwogICAgICAgICAgICBpZiBwb3MgKyAxNiA+IGZpbjoKICAgICAg
:::ICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgICAgICBzaXplID0gaW50LmZy
:::b21fYnl0ZXMoY2FiW3BvcyArIDg6cG9zICsgMTZdLCAnYmlnJykKICAgICAgICAg
:::ICAgaWYgc2l6ZSA8IDE2OgogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAg
:::ICAgICAgZWxpZiBzaXplIDwgODogICAgICAgICAgICAgICAgICAgICAgIyBjYWph
:::IHJvdGEgbyBFT0YKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgcG9z
:::ICs9IHNpemUKICAgIHJldHVybiBGYWxzZQoKCmRlZiBfbW9vdl9hbF9wcmluY2lw
:::aW8ocCk6CiAgICAiIiJ2Mi44OiBkZWphIGVsIGF0b21vIG1vb3YgKHF1ZSBsbGV2
:::YSBsYXMgZXRpcXVldGFzKSBhbCBQUklOQ0lQSU8KICAgIGRlbCAubTRhLCBjb21v
:::IGhhY2UgaVR1bmVzICgnZmFzdHN0YXJ0JykuCgogICAgRkZtcGVnIGVzY3JpYmUg
:::ZWwgTTRBIGNvbiBtb292IEFMIEZJTkFMLCBkZXRyYXMgZGUgdG9kbyBlbCBhdWRp
:::bwogICAgKG1kYXQpLiBFbCBNUDMgZGUgcmVmZXJlbmNpYSBxdWUgZWwgcmVwcm9k
:::dWN0b3IgZGVsIHVzdWFyaW8gc2kgbGVlCiAgICBsbGV2YSBzdSBJRDN2MiBhbCBp
:::bmljaW8gZGVsIGFyY2hpdm8sIHkgbG9zIHJlcHJvZHVjdG9yZXMgYmFyYXRvcwog
:::ICAgc3VlbGVuIGJ1c2NhciBsYXMgZXRpcXVldGFzIGVzY2FuZWFuZG8gc29sbyBs
:::YSBjYWJlY2VyYSBkZWwKICAgIGFyY2hpdm86IHBvciBlc28gbW9zdHJhYmFuICd1
:::bmtub3duJyBhdW5xdWUgZWwgTTRBIGVzdHV2aWVyYQogICAgcGVyZmVjdGFtZW50
:::ZSBldGlxdWV0YWRvIChhdG9tcyBpbHN0IGVzdGFuZGFyLCB2ZXJpZmljYWRvIGVu
:::CiAgICB2Mi43KS4gQ29uIC1tb3ZmbGFncyArZmFzdHN0YXJ0IGVsIG1vb3YgZW50
:::ZXJvICh5IGRlbnRybwogICAgbW9vdi51ZHRhLm1ldGEuaWxzdCBjb24gdGl0dWxv
:::L2FydGlzdGEvYWxidW0vY292cikgcGFzYSBkZWxhbnRlCiAgICBkZWwgbWRhdCBT
:::SU4gcmVjb2RpZmljYXIgbmFkYSAoLWMgY29weSkuIFNpIGFsZ28gZmFsbGEgc2Ug
:::ZGV2dWVsdmUKICAgIEZhbHNlIHkgZWwgYXJjaGl2byBxdWVkYSBjb21vIGVzdGFi
:::YTogZXN0byBudW5jYSBkZWJlIHJvbXBlciBsYQogICAgZGVzY2FyZ2EgbmkgbGFz
:::IGV0aXF1ZXRhcyB5YSBlc2NyaXRhcy4iIiIKICAgIGlmIG5vdCBGRk1QRUcgb3Ig
:::X21vb3ZfcHJpbWVybyhwKToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHRtcCA9
:::IHAud2l0aF9uYW1lKHAuc3RlbSArICcuZmFzdHN0YXJ0Lm00YScpCiAgICB0cnk6
:::CiAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICBbc3RyKEZG
:::TVBFRyksICcteScsICctbG9nbGV2ZWwnLCAnZXJyb3InLCAnLWknLCBzdHIocCks
:::CiAgICAgICAgICAgICAnLW1hcCcsICcwJywgJy1jJywgJ2NvcHknLCAnLW1vdmZs
:::YWdzJywgJytmYXN0c3RhcnQnLAogICAgICAgICAgICAgc3RyKHRtcCldLAogICAg
:::ICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJv
:::Y2Vzcy5ERVZOVUxMKQogICAgICAgIGlmIChyLnJldHVybmNvZGUgPT0gMCBhbmQg
:::dG1wLmV4aXN0cygpCiAgICAgICAgICAgICAgICBhbmQgX21vb3ZfcHJpbWVybyh0
:::bXApCiAgICAgICAgICAgICAgICBhbmQgdG1wLnN0YXQoKS5zdF9zaXplICogMTAw
:::CiAgICAgICAgICAgICAgICA+PSBwLnN0YXQoKS5zdF9zaXplICogOTApOgogICAg
:::ICAgICAgICBvcy5yZXBsYWNlKHRtcCwgcCkKICAgICAgICAgICAgcmV0dXJuIFRy
:::dWUKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgZmluYWxs
:::eToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHRtcC51bmxpbmsoKQogICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gRmFs
:::c2UKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLSBJRDMgZGVudHJvIGRlbCBNNEEKIyB2Mi4xNjogZWwgU2hlbmp1
:::IFlQMyBtdWVzdHJhIGJpZW4gbGFzIGV0aXF1ZXRhcyBkZSBsb3MgTVAzIChJRDN2
:::Mi40ICsKIyBVVEYtMTYgY29uIEJPTSwgdmVyaWZpY2FkbyBjb24gZWwgTVAzIGRl
:::IHJlZmVyZW5jaWEgZGUgU25hcHR1YmUpLCBwZXJvCiMgaWdub3JhIGxvcyBhdG9t
:::b3MgTVA0IGVzdGFuZGFyIGRlbCAubTRhIChwcm9iYWRvIGVuIHYyLjcgY29uIGls
:::c3QKIyBjb3JyZWN0b3MgeSBlbiB2Mi44IGNvbiBtb292IGFsIHByaW5jaXBpbzog
:::c2VndWlhIG1vc3RyYW5kbyAndW5rbm93bicpLgojIExhIHNvbHVjaW9uIHF1ZSBw
:::aWRlIGVsIHVzdWFyaW8gZXMgZ3VhcmRhciBsb3MgZGF0b3MgZGVsIE00QSBFWEFD
:::VE8KIyBpZ3VhbCBxdWUgZW4gZWwgTVAzOiBlbCBtaXNtbyB0YWcgSUQzLiBVbiBJ
:::RDMgY3J1ZG8gYW50ZXMgZGUgJ2Z0eXAnIG5vCiMgdmFsZSAocHJvYmFkbzogZWwg
:::ZmlybXdhcmUgZXhpZ2UgcXVlIGVsIGFyY2hpdm8gRU1QSUVDRSBjb24gdW5hIGNh
:::amEKIyBNUDQgdmFsaWRhIHkgZGFiYSAiZXJyb3IiIHNpbiByZXByb2R1Y2lyIG5h
:::ZGEpLCBhc2kgcXVlIGVsIHRhZyB2YQojIERFTlRSTyBkZSB1bmEgY2FqYSAnZnJl
:::ZScgZGVsYW50ZSBkZWwgYXJjaGl2bzogZnJlZShJRDMpIC0+IGZ0eXAgLT4KIyBt
:::b292IC0+IG1kYXQuIExhIGNhamEgJ2ZyZWUnIGxhIHNhbHRhIGN1YWxxdWllciBw
:::YXJzZXIgTVA0LCBlbCBhcmNoaXZvCiMgc2lndWUgc2llbmRvIDEwMCUgbGVnYWws
:::IHkgbG9zIGJ5dGVzICdJRDMnIHF1ZWRhbiBkZXNkZSBlbCBvZmZzZXQgOCwKIyBw
:::b3Igc2kgZWwgZmlybXdhcmUgYnVzY2EgZWwgdGFnIGVzY2FuZWFuZG8gbGEgY2Fi
:::ZWNlcmEgY29tbyBoYWNlIGNvbgojIGxvcyBNUDMuIEFsIG1vdmVyIGJ5dGVzIGFs
:::IHByaW5jaXBpbyBoYXkgcXVlIHJlYWp1c3RhciBsYXMgdGFibGFzCiMgc3Rjby9j
:::bzY0IChvZmZzZXRzIGFic29sdXRvcyBkZSBsb3MgY2h1bmtzIGRlIGF1ZGlvKSBv
:::IGVsIGF1ZGlvIGRlamEKIyBkZSBlbmNvbnRyYXJzZS4KX0NPTlRFTkVET1JFU19N
:::UDQgPSAoYidtb292JywgYid0cmFrJywgYidtZGlhJywgYidtaW5mJywgYidzdGJs
:::JykKCgpkZWYgX3BhcmNoZWFyX29mZnNldHNfbXA0KGRhdG9zLCBiYXNlLCBmaW4s
:::IGRlbHRhKToKICAgICIiIlN1bWEgYGRlbHRhYCBhIGNhZGEgb2Zmc2V0IGRlIGxh
:::cyB0YWJsYXMgc3Rjby9jbzY0IHF1ZSBjdWVsZ2FuIGRlbAogICAgcmFuZ28gW2Jh
:::c2UsIGZpbikgZGUgdW4gTVA0L000QSBlbiBtZW1vcmlhIChieXRlYXJyYXkpLiBE
:::ZXZ1ZWx2ZSBlbAogICAgbnVtZXJvIGRlIHRhYmxhcyBwYXJjaGVhZGFzLiBTb2xv
:::IGVudHJhIGVuIGxhcyBjYWphcyBjb250ZW5lZG9yCiAgICAobW9vdi90cmFrL21k
:::aWEvbWluZi9zdGJsKTogbnVuY2EgdG9jYSBlbCBtZGF0LCBkb25kZSBlbCBhdWRp
:::byBjcnVkbwogICAgcG9kcmlhICdwYXJlY2VyJyB1bmEgY2FqYSBwb3IgY2FzdWFs
:::aWRhZC4iIiIKICAgIG4sIHBvcyA9IDAsIGJhc2UKICAgIHdoaWxlIHBvcyArIDgg
:::PD0gZmluOgogICAgICAgIHNpemUgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3M6
:::cG9zICsgNF0sICdiaWcnKQogICAgICAgIHRpcG8gPSBieXRlcyhkYXRvc1twb3Mg
:::KyA0OnBvcyArIDhdKQogICAgICAgIGlmIHNpemUgPT0gMTogICAgICAgICAgICAg
:::ICAgICAgICAgICMgbGFyZ2VzaXplIGRlIDY0IGJpdHMKICAgICAgICAgICAgaWYg
:::cG9zICsgMTYgPiBmaW46CiAgICAgICAgICAgICAgICByZXR1cm4gbgogICAgICAg
:::ICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcG9zICsgODpwb3MgKyAx
:::Nl0sICdiaWcnKQogICAgICAgICAgICBpZiBzaXplIDwgMTY6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gbgogICAgICAgIGVsaWYgc2l6ZSA8IDg6ICAgICAgICAgICAg
:::ICAgICAgICAgICMgY2FqYSByb3RhIG8gRU9GCiAgICAgICAgICAgIHJldHVybiBu
:::CiAgICAgICAgaWYgdGlwbyBpbiBfQ09OVEVORURPUkVTX01QNDoKICAgICAgICAg
:::ICAgbiArPSBfcGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3MsIHBvcyArIDgsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIG1pbihwb3MgKyBz
:::aXplLCBmaW4pLCBkZWx0YSkKICAgICAgICBlbGlmIHRpcG8gPT0gYidzdGNvJzoK
:::ICAgICAgICAgICAgY291bnQgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3MgKyAx
:::Mjpwb3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBwMiA9IHBvcyArIDE2CiAg
:::ICAgICAgICAgIGlmIGNvdW50IGFuZCBwb3MgKyAxNiArIGNvdW50ICogNCA8PSBm
:::aW46CiAgICAgICAgICAgICAgICBmb3IgXyBpbiByYW5nZShjb3VudCk6CiAgICAg
:::ICAgICAgICAgICAgICAgb2ZmID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcDI6cDIg
:::KyA0XSwgJ2JpZycpICsgZGVsdGEKICAgICAgICAgICAgICAgICAgICBkYXRvc1tw
:::MjpwMiArIDRdID0gb2ZmLnRvX2J5dGVzKDQsICdiaWcnKQogICAgICAgICAgICAg
:::ICAgICAgIHAyICs9IDQKICAgICAgICAgICAgICAgIG4gKz0gMQogICAgICAgIGVs
:::aWYgdGlwbyA9PSBiJ2NvNjQnOgogICAgICAgICAgICBjb3VudCA9IGludC5mcm9t
:::X2J5dGVzKGRhdG9zW3BvcyArIDEyOnBvcyArIDE2XSwgJ2JpZycpCiAgICAgICAg
:::ICAgIHAyID0gcG9zICsgMTYKICAgICAgICAgICAgaWYgY291bnQgYW5kIHBvcyAr
:::IDE2ICsgY291bnQgKiA4IDw9IGZpbjoKICAgICAgICAgICAgICAgIGZvciBfIGlu
:::IHJhbmdlKGNvdW50KToKICAgICAgICAgICAgICAgICAgICBvZmYgPSBpbnQuZnJv
:::bV9ieXRlcyhkYXRvc1twMjpwMiArIDhdLCAnYmlnJykgKyBkZWx0YQogICAgICAg
:::ICAgICAgICAgICAgIGRhdG9zW3AyOnAyICsgOF0gPSBvZmYudG9fYnl0ZXMoOCwg
:::J2JpZycpCiAgICAgICAgICAgICAgICAgICAgcDIgKz0gOAogICAgICAgICAgICAg
:::ICAgbiArPSAxCiAgICAgICAgcG9zICs9IHNpemUKICAgIHJldHVybiBuCgoKZGVm
:::IF92YWxpZGFfbTRhKHJ1dGEpOgogICAgIiIiVHJ1ZSBzaSBgcnV0YWAgc2lndWUg
:::c2llbmRvIHVuIE00QSBsZWdpYmxlIGRlc3B1ZXMgZGUgdG9jYXJsbzoKICAgIG11
:::dGFnZW4gZGViZSBhYnJpcmxvIChmdHlwL21vb3YgaW50YWN0b3MpIHkgRkZtcGVn
:::IGRlbXV4ZWFyIGVsIGF1ZGlvCiAgICBlbnRlcm8gY29uIC1jIGNvcHkgKHBydWVi
:::YSBxdWUgbG9zIG9mZnNldHMgc3Rjby9jbzY0IGFwdW50YW4gYmllbikuCiAgICBO
:::dW5jYSBsZXZhbnRhLiIiIgogICAgdHJ5OgogICAgICAgIGZyb20gbXV0YWdlbi5t
:::cDQgaW1wb3J0IE1QNAogICAgICAgIE1QNChzdHIocnV0YSkpCiAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgRkZNUEVHOgog
:::ICAgICAgIHRyeToKICAgICAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAg
:::ICAgICAgICAgICAgW3N0cihGRk1QRUcpLCAnLXYnLCAnZXJyb3InLCAnLWknLCBz
:::dHIocnV0YSksICctbWFwJywKICAgICAgICAgICAgICAgICAnMDphJywgJy1jJywg
:::J2NvcHknLCAnLWYnLCAnbnVsbCcsICctJ10sCiAgICAgICAgICAgICAgICBzdGRv
:::dXQ9c3VicHJvY2Vzcy5ERVZOVUxMLCBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxM
:::LAogICAgICAgICAgICAgICAgdGltZW91dD0xMjApCiAgICAgICAgICAgIGlmIHIu
:::cmV0dXJuY29kZSAhPSAwOgogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICByZXR1cm4gVHJ1ZQoKCmRlZiBfcXVpdGFyX2ZyZWVfaWQzKHApOgogICAg
:::IiIidjIuMTY6IHNpIGVsIC5tNGEgZW1waWV6YSBjb24gTlVFU1RSQSBjYWphICdm
:::cmVlJyBxdWUgZW52dWVsdmUgZWwKICAgIElEMyAobWFyY2E6IHBheWxvYWQgYXJy
:::YW5jYW5kbyBjb24gbG9zIGJ5dGVzICdJRDMnKSwgbGEgcXVpdGEgeSByZXN0YQog
:::ICAgc3UgdGFtYW5vIGEgbGFzIHRhYmxhcyBzdGNvL2NvNjQuIEFzaSByZWV0aXF1
:::ZXRhciB1biBhcmNoaXZvIG5vCiAgICBhY3VtdWxhIGNhamFzLiBEZXZ1ZWx2ZSBU
:::cnVlIHNpIHNlIHF1aXRvIGFsZ287IHNpIGN1YWxxdWllciBwYXNvCiAgICBmYWxs
:::YSBkZWphIGVsIGFyY2hpdm8gdGFsIGN1YWwgKGNvbiBzdSBJRDMgdmllam8sIHF1
:::ZSBzaWd1ZSBzaWVuZG8KICAgIHZhbGlkbykuIiIiCiAgICB0cnk6CiAgICAgICAg
:::ZGF0b3MgPSBieXRlYXJyYXkocC5yZWFkX2J5dGVzKCkpCiAgICAgICAgaWYgbGVu
:::KGRhdG9zKSA8IDI0OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICBp
:::ZiBieXRlcyhkYXRvc1s0OjhdKSAhPSBiJ2ZyZWUnIG9yIGJ5dGVzKGRhdG9zWzg6
:::MTFdKSAhPSBiJ0lEMyc6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAg
:::IHRhbSA9IGludC5mcm9tX2J5dGVzKGRhdG9zWzo0XSwgJ2JpZycpCiAgICAgICAg
:::aWYgdGFtIDwgMTggb3IgdGFtID4gbGVuKGRhdG9zKSAtIDg6CiAgICAgICAgICAg
:::IHJldHVybiBGYWxzZQogICAgICAgIHJlc3RvID0gYnl0ZWFycmF5KGRhdG9zW3Rh
:::bTpdKQogICAgICAgIF9wYXJjaGVhcl9vZmZzZXRzX21wNChyZXN0bywgMCwgbGVu
:::KHJlc3RvKSwgLXRhbSkKICAgICAgICB0bXAgPSBwLndpdGhfbmFtZShwLnN0ZW0g
:::KyAnLnNpbmlkMy5tNGEnKQogICAgICAgIHRtcC53cml0ZV9ieXRlcyhieXRlcyhy
:::ZXN0bykpCiAgICAgICAgaWYgX3ZhbGlkYV9tNGEodG1wKToKICAgICAgICAgICAg
:::b3MucmVwbGFjZSh0bXAsIHApCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgICAgIHJldHVybiBGYWxzZQog
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYg
:::X2lkM19ieXRlc19jb21vX21wMyh0aXR1bG8sIGFydGlzdGEsIGFsYnVtLCBmZWNo
:::YSwgZHVyLCB1cmwsIHBvcnRhZGEpOgogICAgIiIidjIuMTY6IHNlcmlhbGl6YSB1
:::biB0YWcgSUQzdjIuNCBJREVOVElDTyBhbCBxdWUgbGxldmFuIGxvcyBNUDMKICAg
:::IChtaXNtb3MgZnJhbWVzIFRJVDIvVFBFMS9UUEUyL1RBTEIvVERSQy9UTEVOL0NP
:::TU0vQVBJQywgZW5jb2Rpbmc9MQogICAgVVRGLTE2IGNvbiBCT00sIEFQSUMgY29u
:::IG1pbWUgJ2ltYWdlL2pwZycsIHRpcG8gMyA9IENPVkVSX0ZST05UIHkKICAgIGRl
:::c2MgJ2F0dGFjaGVkIHBpY3R1cmUnLCBKUEVHIHJlYWwpIHkgZGV2dWVsdmUgU09M
:::TyBzdXMgYnl0ZXMKICAgIGV4YWN0b3MgKGNhYmVjZXJhIGRlIDEwICsgcGF5bG9h
:::ZCksIGxpc3RvcyBwYXJhIGluY3J1c3RhciBlbiBlbAogICAgLm00YS4gU2luIGRh
:::dG9zIHN1ZmljaWVudGVzIGRldnVlbHZlIE5vbmUuIiIiCiAgICBmcm9tIG11dGFn
:::ZW4uaWQzIGltcG9ydCAoQVBJQywgQ09NTSwgSUQzLCBUQUxCLCBURFJDLCBUSVQy
:::LCBUTEVOLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIFRQRTEsIFRQRTIp
:::CiAgICB0cnk6CiAgICAgICAgdGFncyA9IElEMygpCiAgICAgICAgaWYgdGl0dWxv
:::OgogICAgICAgICAgICB0YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVuY29kaW5n
:::PTEsIHRleHQ9W3RpdHVsb10pXSkKICAgICAgICBpZiBhcnRpc3RhOgogICAgICAg
:::ICAgICB0YWdzLnNldGFsbCgnVFBFMScsIFtUUEUxKGVuY29kaW5nPTEsIHRleHQ9
:::W2FydGlzdGFdKV0pCiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUyJywgW1RQ
:::RTIoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICBpZiBhbGJ1
:::bToKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RBTEInLCBbVEFMQihlbmNvZGlu
:::Zz0xLCB0ZXh0PVthbGJ1bV0pXSkKICAgICAgICBpZiBmZWNoYToKICAgICAgICAg
:::ICAgdGFncy5zZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0PVtm
:::ZWNoYV0pXSkKICAgICAgICBpZiBkdXI6CiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rpbmc9MCwg
:::dGV4dD1bCiAgICAgICAgICAgICAgICAgICAgc3RyKGludChmbG9hdChkdXIpICog
:::MTAwMCkpXSldKQogICAgICAgICAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVF
:::cnJvcik6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgaWYgdXJsOgogICAg
:::ICAgICAgICB0YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVuY29kaW5nPTEsIGxh
:::bmc9J2VuZycsIGRlc2M9JycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgdGV4dD1bdXJsXSldKQogICAgICAgIGRhdG9zID0gcG9ydGFkYQog
:::ICAgICAgIGlmIGRhdG9zIGFuZCBub3QgX2VzX2pwZyhkYXRvcyk6CiAgICAgICAg
:::ICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQogICAgICAgIGlmIGRhdG9zOgogICAg
:::ICAgICAgICB0YWdzLnNldGFsbCgnQVBJQycsIFtBUElDKGVuY29kaW5nPTEsIG1p
:::bWU9J2ltYWdlL2pwZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hlZCBwaWN0dXJlJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBkYXRhPWRhdG9zKV0pCiAgICAg
:::ICAgaWYgbm90IGxpc3QodGFncy5rZXlzKCkpOgogICAgICAgICAgICByZXR1cm4g
:::Tm9uZQogICAgICAgIHRtcCA9IFBhdGgodGVtcGZpbGUuZ2V0dGVtcGRpcigpKSAv
:::ICgKICAgICAgICAgICAgJ211c2lrYWxhbl9pZDNfJWQubXAzJyAlIG9zLmdldHBp
:::ZCgpKQogICAgICAgIHRyeToKICAgICAgICAgICAgdGFncy5zYXZlKHN0cih0bXAp
:::LCB2MT0wLCB2Ml92ZXJzaW9uPTQpCiAgICAgICAgICAgIGRhdGEgPSB0bXAucmVh
:::ZF9ieXRlcygpCiAgICAgICAgICAgIGlmIGRhdGFbOjNdICE9IGInSUQzJzoKICAg
:::ICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIGIgPSBkYXRhWzY6
:::MTBdICAgICAgICAgICMgdGFtYW5vIHN5bmNzYWZlICg3IGJpdHMgcG9yIGJ5dGUp
:::CiAgICAgICAgICAgIHRhbSA9ICgoKGJbMF0gJiAweDdGKSA8PCAyMSkgfCAoKGJb
:::MV0gJiAweDdGKSA8PCAxNCkKICAgICAgICAgICAgICAgICAgIHwgKChiWzJdICYg
:::MHg3RikgPDwgNykgfCAoYlszXSAmIDB4N0YpKQogICAgICAgICAgICBpZiB0YW0g
:::PD0gMCBvciAxMCArIHRhbSA+IGxlbihkYXRhKToKICAgICAgICAgICAgICAgIHJl
:::dHVybiBOb25lCiAgICAgICAgICAgIHJldHVybiBkYXRhWzoxMCArIHRhbV0KICAg
:::ICAgICBmaW5hbGx5OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0
:::bXAudW5saW5rKCkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAg
:::ICAgICAgICBwYXNzCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVy
:::biBOb25lCgoKZGVmIF9hbnRlcG9uZXJfaWQzX200YShwLCBibG9xdWUpOgogICAg
:::IiIidjIuMTY6IGFudGVwb25lIGFsIC5tNGEgbGEgY2FqYSAnZnJlZScgY29uIGVs
:::IElEMyBkZW50cm8sCiAgICByZWFqdXN0YW5kbyBhbnRlcyBsYXMgdGFibGFzIHN0
:::Y28vY282NCAoK3RhbWFubyBkZSBsYSBjYWphKS4gRWwKICAgIHJlc3VsdGFkbyBz
:::ZSB2YWxpZGEgKG11dGFnZW4gKyBkZW11eCBkZSBGRm1wZWcpIEFOVEVTIGRlIHJl
:::ZW1wbGF6YXIKICAgIGVsIGFyY2hpdm86IHNpIGFsZ28gZmFsbGEsIGVsIC5tNGEg
:::cXVlZGEgY29tbyBlc3RhYmEgKGNvbiBzdXMKICAgIGF0b21vcyBpbHN0KSB5IG51
:::bmNhIHNlIHJvbXBlIGxhIGRlc2NhcmdhLiBUcnVlIHNpIHNlIGVzY3JpYmlvLiIi
:::IgogICAgaWYgbm90IGJsb3F1ZToKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHRy
:::eToKICAgICAgICBjYWphID0gKGxlbihibG9xdWUpICsgOCkudG9fYnl0ZXMoNCwg
:::J2JpZycpICsgYidmcmVlJyArIGJsb3F1ZQogICAgICAgIGRhdG9zID0gYnl0ZWFy
:::cmF5KHAucmVhZF9ieXRlcygpKQogICAgICAgIGlmIGxlbihkYXRvcykgPCAzMiBv
:::ciBieXRlcyhkYXRvc1s0OjhdKSAhPSBiJ2Z0eXAnOgogICAgICAgICAgICByZXR1
:::cm4gRmFsc2UKICAgICAgICBpZiBfcGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3Ms
:::IDAsIGxlbihkYXRvcyksIGxlbihjYWphKSkgPD0gMDoKICAgICAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICAgICAgdG1wID0gcC53aXRoX25hbWUocC5zdGVtICsgJy5j
:::b25pZDMubTRhJykKICAgICAgICB0cnk6CiAgICAgICAgICAgIHRtcC53cml0ZV9i
:::eXRlcyhieXRlcyhjYWphKSArIGJ5dGVzKGRhdG9zKSkKICAgICAgICAgICAgaWYg
:::X3ZhbGlkYV9tNGEodG1wKToKICAgICAgICAgICAgICAgIG9zLnJlcGxhY2UodG1w
:::LCBwKQogICAgICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBmaW5hbGx5
:::OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0bXAudW5saW5rKCkK
:::ICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNz
:::CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAg
:::ICAgIHJldHVybiBGYWxzZQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBldGlxdWV0YXMK
:::ZGVmIF9hcnRpc3RhX2xpbXBpbyhpbmZvKToKICAgICIiIk5vbWJyZSBkZWwgYXJ0
:::aXN0YSBsZWdpYmxlIHBhcmEgcmVwcm9kdWN0b3Jlcy4KCiAgICBMb3MgY2FuYWxl
:::cyBhdXRvbWF0aWNvcyBkZSBtdXNpY2EgZGUgWW91VHViZSBzZSBsbGFtYW4gJ1gg
:::LSBUb3BpYyc7CiAgICBlc2Ugc3VmaWpvIHNvYnJhIGN1YW5kbyBzZSB2ZSBlbiBs
:::YSBwYW50YWxsYSBkZSB1biByZXByb2R1Y3Rvci4iIiIKICAgIGEgPSAoaW5mby5n
:::ZXQoJ2FydGlzdCcpIG9yIGluZm8uZ2V0KCdjcmVhdG9yJykKICAgICAgICAgb3Ig
:::aW5mby5nZXQoJ3VwbG9hZGVyJykgb3IgaW5mby5nZXQoJ2NoYW5uZWwnKSBvciAn
:::JykKICAgIGEgPSBzdHIoYSkuc3RyaXAoKQogICAgYSA9IHJlLnN1YihyJ1xzKi1c
:::cypUb3BpY1xzKiQnLCAnJywgYSwgZmxhZ3M9cmUuSSkuc3RyaXAoKQogICAgcmV0
:::dXJuIGEKCgpkZWYgX2FsYnVtX2RlKGluZm8pOgogICAgIiIiQWxidW0gcGFyYSBl
:::bCBhcmNoaXZvIGZpbmFsLgoKICAgIHl0LWRscCBzb2xvIGVzY3JpYmUgYWxidW0g
:::c2kgZWwgcHJvcGlvIHZpZGVvIGxvIHRyYWUgKGNhc2kgbnVuY2EpOgogICAgcG9y
:::IGVzbyBsb3MgcmVwcm9kdWN0b3JlcyBtb3N0cmFiYW4gJ2FsYnVtIGRlc2Nvbm9j
:::aWRvJy4gT3JkZW4gZGUKICAgIHByZWZlcmVuY2lhOiBhbGJ1bSByZWFsIC0+IG5v
:::bWJyZSBkZSBsYSBwbGF5bGlzdCAtPiBhcnRpc3RhLiIiIgogICAgZm9yIGNsYXZl
:::IGluICgnYWxidW0nLCAncGxheWxpc3RfdGl0bGUnKToKICAgICAgICB2ID0gc3Ry
:::KGluZm8uZ2V0KGNsYXZlKSBvciAnJykuc3RyaXAoKQogICAgICAgIGlmIHY6CiAg
:::ICAgICAgICAgIHJldHVybiB2CiAgICByZXR1cm4gX2FydGlzdGFfbGltcGlvKGlu
:::Zm8pIG9yICdZb3VUdWJlJwoKCmRlZiBhcGxpY2FyX3RhZ3MoaW5mbywgYXJjaGl2
:::bywgbG9nPU5vbmUsIGNhcmF0dWxhPU5vbmUpOgogICAgIiIiRXNjcmliZSBjb24g
:::bXV0YWdlbiBsYXMgZXRpcXVldGFzIGRlbCBhcmNoaXZvIGZpbmFsLgoKICAgIEdh
:::cmFudGl6YSBxdWUgVE9ET1MgbG9zIHJlcHJvZHVjdG9yZXMgbXVlc3RyZW4gYXJ0
:::aXN0YSB5IGFsYnVtLAogICAgYXVucXVlIEZGbXBlZ01ldGFkYXRhIGRlIHl0LWRs
:::cCBubyBsb3MgaGF5YSBlc2NyaXRvLiBDYWRhIGZvcm1hdG8KICAgIGNvbiBTVSBm
:::b3JtYSBlc3RhbmRhcjoKICAgICAgwrcgTVAzOiBJRDN2Mi40IGNvbiB0ZXh0b3Mg
:::VVRGLTE2IChlbmNvZGluZz0xKSB5IEFQSUMobWltZQogICAgICAgICdpbWFnZS9q
:::cGcnLCB0aXBvIDMsIGRlc2MgJ2F0dGFjaGVkIHBpY3R1cmUnKSwgY2FsY2FkbyBk
:::ZWwKICAgICAgICBNUDMgZGUgcmVmZXJlbmNpYSBxdWUgZWwgcmVwcm9kdWN0b3Ig
:::ZGVsIHVzdWFyaW8gbXVlc3RyYQogICAgICAgIGJpZW4uIEVsIHBhc2UgYW50aWd1
:::byB1c2FiYSBlbmNvZGluZz0zIChVVEYtOCkgZGVudHJvIGRlIHVuCiAgICAgICAg
:::dGFnIHYyLjM6IGZ1ZXJhIGRlIGVzcGVjaWZpY2FjaW9uLCB5IGxvcyByZXByb2R1
:::Y3RvcmVzCiAgICAgICAgYmFyYXRvcyBkZXNjYXJ0YWJhbiBsYSBldGlxdWV0YSBF
:::TlRFUkEgKG5pIGFydGlzdGEsIG5pCiAgICAgICAgYWxidW0sIG5pIHBvcnRhZGEp
:::LgogICAgICDCtyBNNEE6IGF0b21vcyBNUDQgZXN0YW5kYXIgKMKpbmFtL8KpQVJU
:::L2FBUlQvwqlhbGIvwqlkYXkvwqljbXQpIHkKICAgICAgICBjb3ZyIGVuIEpQRUcs
:::IGNvbW8gaVR1bmVzOyBhZGVtYXMgKHYyLjgpIGVsIGF0b21vIG1vb3YgcXVlZGEK
:::ICAgICAgICBBTCBQUklOQ0lQSU8gZGVsIGFyY2hpdm8gKGZhc3RzdGFydCk6IGZm
:::bXBlZyBsbyBlc2NyaWJlIGFsCiAgICAgICAgZmluYWwgeSBsb3MgcmVwcm9kdWN0
:::b3JlcyBiYXJhdG9zIHNvbG8gZXNjYW5lYW4gbGEgY2FiZWNlcmEsCiAgICAgICAg
:::cG9yIGVzbyBtb3N0cmFiYW4gJ3Vua25vd24nIGF1bnF1ZSBsYXMgZXRpcXVldGFz
:::IGVzdHV2aWVyYW4uCiAgICAgICAgWSBkZXNkZSBsYSB2Mi4xNiBUQU1CSUVOIGVs
:::IG1pc21vIHRhZyBJRDN2Mi40IHF1ZSBsbGV2YW4gbG9zCiAgICAgICAgTVAzICh0
:::ZXh0b3MgVVRGLTE2IGNvbiBCT00gKyBBUElDIEpQRUcpIGRlbnRybyBkZSB1bmEg
:::Y2FqYQogICAgICAgICdmcmVlJyBkZWxhbnRlIGRlIHRvZG8gKGZyZWUgLT4gZnR5
:::cCAtPiBtb292IC0+IG1kYXQpLCBjb24gbG9zCiAgICAgICAgb2Zmc2V0cyBzdGNv
:::L2NvNjQgcmVhanVzdGFkb3M6IGVsIFNoZW5qdSBpZ25vcmEgbG9zIGF0b21vcyBN
:::UDQKICAgICAgICBwZXJvIGxlZSBlbCBJRDMgY29tbyBlbiBsb3MgTVAzIHF1ZSBz
:::aSBtdWVzdHJhLiBMYSBjYWphIHNlCiAgICAgICAgdmFsaWRhIChtdXRhZ2VuICsg
:::ZGVtdXggZGUgRkZtcGVnKSBhbnRlcyBkZSByZWVtcGxhemFyOyBzaQogICAgICAg
:::IGFsZ28gZmFsbGEgZWwgYXJjaGl2byBxdWVkYSBzb2xvIGNvbiBsb3MgYXRvbW9z
:::IGlsc3QuCiAgICAgIMK3IFdBVjogSUQzIGRlbnRybyBkZWwgUklGRiAobXV0YWdl
:::bi53YXZlKSwgaWd1YWwgcXVlIGVsIE1QMywKICAgICAgICBtYXMgQVBJQyBjb24g
:::bGEgY2FyYXR1bGEgKG51ZXZvIGVuIHYyLjcpLgogICAgICDCtyBGTEFDOiBWb3Ji
:::aXMgY29tbWVudHMgKyBQaWN0dXJlIGVuIEpQRUcuCiAgICAgIMK3IFdNQTogQVNG
:::IFRpdGxlL0F1dGhvci9XTS9BbGJ1bVRpdGxlL1dNL0F1dGhvclVSTCArIFdNL1Bp
:::Y3R1cmUuCiAgICAgIMK3IGxhIGNhcmF0dWxhIFNJRU1QUkUgYWNhYmEgZW4gSlBF
:::RyB5IHNlIGVzY3JpYmUgQVFVSSBjb24KICAgICAgICBtdXRhZ2VuOiBkZXNkZSB2
:::Mi43IEVtYmVkVGh1bWJuYWlsIHlhIG5vIHRvY2EgbGEgY2FyYXR1bGEKICAgICAg
:::ICAoc3UgbWV0b2RvIGNhbWJpYSBlbnRyZSB2ZXJzaW9uZXMgZGUgeXQtZGxwIHkg
:::YWxndW5hCiAgICAgICAgY29udmVyc2lvbiBzdXlhIGRlamFiYSBQTkcvV2ViUCBx
:::dWUgbG9zIHJlcHJvZHVjdG9yZXMKICAgICAgICBiYXJhdG9zIG5vIGxlZW4pOwog
:::ICAgICDCtyBlbCBjb21lbnRhcmlvIGd1YXJkYSBsYSBVUkwgZGVsIHZpZGVvIChj
:::b21vIGVsIHNjcmlwdCBhbnRpZ3VvKS4KICAgIGBjYXJhdHVsYWAgc29uIGxvcyBi
:::eXRlcyBkZSBsYSBtaW5pYXR1cmEgZGVzY2FyZ2FkYSAob3BjaW9uYWwpLiIiIgog
:::ICAgdHJ5OgogICAgICAgIHAgPSBQYXRoKGFyY2hpdm8pCiAgICAgICAgaWYgbm90
:::IHAuZXhpc3RzKCk6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIGFydGlzdGEg
:::PSBfYXJ0aXN0YV9saW1waW8oaW5mbykKICAgICAgICBhbGJ1bSA9IF9hbGJ1bV9k
:::ZShpbmZvKQogICAgICAgIHRpdHVsbyA9IHN0cihpbmZvLmdldCgndHJhY2snKSBv
:::ciBpbmZvLmdldCgndGl0bGUnKSBvciAnJykuc3RyaXAoKQogICAgICAgIGZlY2hh
:::ID0gc3RyKGluZm8uZ2V0KCdyZWxlYXNlX3llYXInKSBvciAnJykKICAgICAgICBp
:::ZiBub3QgZmVjaGE6CiAgICAgICAgICAgIGZlY2hhID0gc3RyKGluZm8uZ2V0KCd1
:::cGxvYWRfZGF0ZScpIG9yICcnKQogICAgICAgICAgICBpZiBsZW4oZmVjaGEpID09
:::IDggYW5kIGZlY2hhLmlzZGlnaXQoKToKICAgICAgICAgICAgICAgIGZlY2hhID0g
:::ZmVjaGFbOjRdCiAgICAgICAgdXJsID0gc3RyKGluZm8uZ2V0KCd3ZWJwYWdlX3Vy
:::bCcpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgaWYgY2FyYXR1bGEgYW5kIG5vdCBf
:::ZXNfanBnKGNhcmF0dWxhKToKICAgICAgICAgICAgY2FyYXR1bGEgPSBfYV9qcGco
:::Y2FyYXR1bGEpCiAgICAgICAgZXh0ID0gcC5zdWZmaXgubG93ZXIoKQogICAgICAg
:::IGlmIGV4dCA9PSAnLm00YSc6CiAgICAgICAgICAgICMgdjIuMTY6IHNpIGVsIGFy
:::Y2hpdm8geWEgbGxldmEgbGEgY2FqYSBmcmVlKElEMykgZGUgdW5hCiAgICAgICAg
:::ICAgICMgZXRpcXVldGFkYSBhbnRlcmlvciwgc2UgcXVpdGEgcHJpbWVybyAocmVz
:::dGF1cmFuZG8gb2Zmc2V0cykKICAgICAgICAgICAgIyBwYXJhIG5vIGFjdW11bGFy
:::IGNhamFzIGFsIHJlZXRpcXVldGFyLgogICAgICAgICAgICBfcXVpdGFyX2ZyZWVf
:::aWQzKHApCiAgICAgICAgICAgICMgdjIuODogQU5URVMgZGUgZXRpcXVldGFyLCBt
:::b292ICh0aXR1bG8vYXJ0aXN0YS9hbGJ1bS9jb3ZyKQogICAgICAgICAgICAjIGFs
:::IHByaW5jaXBpbyBkZWwgYXJjaGl2bzsgbXV0YWdlbiBjb25zZXJ2YSBlc2Ugb3Jk
:::ZW4uCiAgICAgICAgICAgIGlmIF9tb292X2FsX3ByaW5jaXBpbyhwKSBhbmQgbG9n
:::OgogICAgICAgICAgICAgICAgbG9nKCdNNEEgcmVvcmRlbmFkbzogZXRpcXVldGFz
:::IGFsIGluaWNpbyAoZmFzdHN0YXJ0LCAnCiAgICAgICAgICAgICAgICAgICAgJ2Nv
:::bW8gaVR1bmVzKScsICdncmlzJykKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLm1w
:::NCBpbXBvcnQgTVA0LCBNUDRDb3ZlcgogICAgICAgICAgICBtID0gTVA0KHN0cihw
:::KSkKICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgbVsnXHhh
:::OW5hbSddID0gW3RpdHVsb10KICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAg
:::ICAgICAgICAgIG1bJ1x4YTlBUlQnXSA9IFthcnRpc3RhXQogICAgICAgICAgICAg
:::ICAgbVsnYUFSVCddID0gW2FydGlzdGFdCiAgICAgICAgICAgIGlmIGFsYnVtOgog
:::ICAgICAgICAgICAgICAgbVsnXHhhOWFsYiddID0gW2FsYnVtXQogICAgICAgICAg
:::ICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIG1bJ1x4YTlkYXknXSA9IFtmZWNo
:::YV0KICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAgbVsnXHhhOWNt
:::dCddID0gW3VybF0KICAgICAgICAgICAgIyAtLSBjYXJhdHVsYTogZGVzZGUgdjIu
:::NyBsYSBlc2NyaWJlIFNJRU1QUkUgZXN0ZSBwYXNlIGNvbgogICAgICAgICAgICAj
:::ICAgIG11dGFnZW4gKEVtYmVkVGh1bWJuYWlsIHlhIG5vIHBhcnRpY2lwYSkuIEF0
:::b21vCiAgICAgICAgICAgICMgICAgZXN0YW5kYXIgJ2NvdnInIChzaW4gZWwgcHJl
:::ZmlqbyAoYykpOyBlbiBtdXRhZ2VuCiAgICAgICAgICAgICMgICAgbW9kZXJubyBl
:::c2NyaWJpciAnXHhhOWNvdnInIGxhbnphIFR5cGVFcnJvci4KICAgICAgICAgICAg
:::dmllamFzID0gbS5nZXQoJ2NvdnInKSBvciBtLmdldCgnXHhhOWNvdnInKSBvciBb
:::XQogICAgICAgICAgICBwb3J0YWRhX2ZpbmFsID0gTm9uZQogICAgICAgICAgICBp
:::ZiBub3QgdmllamFzOgogICAgICAgICAgICAgICAgaWYgY2FyYXR1bGE6CiAgICAg
:::ICAgICAgICAgICAgICAgbVsnY292ciddID0gW01QNENvdmVyKGNhcmF0dWxhLCBN
:::UDRDb3Zlci5GT1JNQVRfSlBFRyldCiAgICAgICAgICAgICAgICAgICAgcG9ydGFk
:::YV9maW5hbCA9IGNhcmF0dWxhCiAgICAgICAgICAgIGVsaWYgYWxsKGMuaW1hZ2Vm
:::b3JtYXQgIT0gTVA0Q292ZXIuRk9STUFUX0pQRUcKICAgICAgICAgICAgICAgICAg
:::ICAgZm9yIGMgaW4gdmllamFzKToKICAgICAgICAgICAgICAgIG51ZXZhID0gX2Ff
:::anBnKGJ5dGVzKHZpZWphc1swXSkpIG9yIGNhcmF0dWxhCiAgICAgICAgICAgICAg
:::ICBpZiBudWV2YToKICAgICAgICAgICAgICAgICAgICBtWydjb3ZyJ10gPSBbTVA0
:::Q292ZXIobnVldmEsIE1QNENvdmVyLkZPUk1BVF9KUEVHKV0KICAgICAgICAgICAg
:::ICAgICAgICBtLnBvcCgnXHhhOWNvdnInLCBOb25lKQogICAgICAgICAgICAgICAg
:::ICAgIHBvcnRhZGFfZmluYWwgPSBudWV2YQogICAgICAgICAgICBlbGlmIG0uZ2V0
:::KCdceGE5Y292cicpOgogICAgICAgICAgICAgICAgbVsnY292ciddID0gdmllamFz
:::CiAgICAgICAgICAgICAgICBtLnBvcCgnXHhhOWNvdnInLCBOb25lKQogICAgICAg
:::ICAgICAgICAgcG9ydGFkYV9maW5hbCA9IGJ5dGVzKHZpZWphc1swXSkKICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBieXRl
:::cyh2aWVqYXNbMF0pCiAgICAgICAgICAgIG0uc2F2ZSgpCiAgICAgICAgICAgICMg
:::LS0gdjIuMTY6IGVsIFNoZW5qdSBpZ25vcmEgbG9zIGF0b21vcyBpbHN0IGRlbCBN
:::NEEgKHByb2JhZG8KICAgICAgICAgICAgIyAgICBlbiB2Mi43IGNvbiBpbHN0IGNv
:::cnJlY3RvcyB5IGVuIHYyLjggY29uIGZhc3RzdGFydCkgcGVybwogICAgICAgICAg
:::ICAjICAgIGxlZSBlbCBJRDMgZGUgbG9zIE1QMy4gU2UgZ3VhcmRhbiBsb3MgZGF0
:::b3MgRVhBQ1RPIGlndWFsCiAgICAgICAgICAgICMgICAgcXVlIGVuIGVsIE1QMzog
:::ZWwgbWlzbW8gdGFnIElEM3YyLjQgKFVURi0xNiBjb24gQk9NICsKICAgICAgICAg
:::ICAgIyAgICBBUElDIEpQRUcpIGRlbnRybyBkZSB1bmEgY2FqYSAnZnJlZScgZGVs
:::YW50ZSBkZWwgYXJjaGl2bwogICAgICAgICAgICAjICAgIChmcmVlIC0+IGZ0eXAg
:::LT4gbW9vdiAtPiBtZGF0KSwgY29uIGxvcyBvZmZzZXRzCiAgICAgICAgICAgICMg
:::ICAgc3Rjby9jbzY0IHJlYWp1c3RhZG9zLiBVbiBJRDMgY3J1ZG8gYW50ZXMgZGUg
:::ZnR5cCBkYWJhCiAgICAgICAgICAgICMgICAgImVycm9yIiBlbiBlbCBmaXJtd2Fy
:::ZTsgbGEgY2FqYSAnZnJlZScgZXMgMTAwJSBsZWdhbCB5CiAgICAgICAgICAgICMg
:::ICAgY3VhbHF1aWVyIHBhcnNlciBsYSBzYWx0YS4gU2kgbGEgdmFsaWRhY2lvbiBm
:::YWxsYSwgZWwKICAgICAgICAgICAgIyAgICBhcmNoaXZvIHF1ZWRhIHNvbG8gY29u
:::IGxvcyBhdG9tb3MgaWxzdDogbnVuY2Egc2Ugcm9tcGUuCiAgICAgICAgICAgIGR1
:::ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAgIGJsb3F1ZSA9IF9p
:::ZDNfYnl0ZXNfY29tb19tcDModGl0dWxvLCBhcnRpc3RhLCBhbGJ1bSwgZmVjaGEs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZHVyLCB1
:::cmwsIHBvcnRhZGFfZmluYWwpCiAgICAgICAgICAgIGlmIGJsb3F1ZSBhbmQgX2Fu
:::dGVwb25lcl9pZDNfbTRhKHAsIGJsb3F1ZSkgYW5kIGxvZzoKICAgICAgICAgICAg
:::ICAgIGxvZygnRXRpcXVldGFzIElEMyAobGFzIG1pc21hcyBkZWwgTVAzKSBhw7Fh
:::ZGlkYXMgYWwgJwogICAgICAgICAgICAgICAgICAgICdpbmljaW8gZGVsIE00QScs
:::ICdncmlzJykKICAgICAgICBlbGlmIGV4dCA9PSAnLm1wMyc6CiAgICAgICAgICAg
:::ICMgRm9ybWF0byBFWEFDVE8gZGVsIE1QMyBkZSByZWZlcmVuY2lhIChTbmFwdHVi
:::ZSwgZXNjcml0byBwb3IKICAgICAgICAgICAgIyBGRm1wZWcvTGF2ZikgcXVlIGVs
:::IHJlcHJvZHVjdG9yIGRlbCB1c3VhcmlvIFNJIG11ZXN0cmE6CiAgICAgICAgICAg
:::ICMgICBJRDN2Mi40LjAgKyBUSVQyL1RQRTEvVEFMQi9BUElDIGVuIGVuY29kaW5n
:::PTEgKFVURi0xNiBjb24KICAgICAgICAgICAgIyAgIEJPTSkgKyBBUElDKG1pbWUg
:::J2ltYWdlL2pwZycsIHRpcG8gMyA9IENPVkVSX0ZST05ULCBkZXNjCiAgICAgICAg
:::ICAgICMgICAnYXR0YWNoZWQgcGljdHVyZScsIEpQRUcgcmVhbCkuIEVsIHBhc2Ug
:::YW50ZXJpb3IgZXNjcmliaWEKICAgICAgICAgICAgIyAgIGVuY29kaW5nPTMgKFVU
:::Ri04KSBkZW50cm8gZGUgdW4gdGFnIHYyLjM6IGZ1ZXJhIGRlCiAgICAgICAgICAg
:::ICMgICBlc3BlY2lmaWNhY2lvbiwgeSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9z
:::IGRlc2NhcnRhYmFuCiAgICAgICAgICAgICMgICBsYSBldGlxdWV0YSBlbnRlcmEg
:::KG5pIGFydGlzdGEsIG5pIGFsYnVtLCBuaSBwb3J0YWRhKS4KICAgICAgICAgICAg
:::ZnJvbSBtdXRhZ2VuLmlkMyBpbXBvcnQgKEFQSUMsIENPTU0sIElEMywgVEFMQiwg
:::VERSQywgVElUMiwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IFRMRU4sIFRQRTEsIFRQRTIpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgIHRhZ3MgPSBJRDMoc3RyKHApKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uOgogICAgICAgICAgICAgICAgdGFncyA9IElEMygpCiAgICAgICAgICAgIGlm
:::IHRpdHVsbzoKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUSVQyJywgW1RJ
:::VDIoZW5jb2Rpbmc9MSwgdGV4dD1bdGl0dWxvXSldKQogICAgICAgICAgICBpZiBh
:::cnRpc3RhOgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTEnLCBbVFBF
:::MShlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICAgICAg
:::dGFncy5zZXRhbGwoJ1RQRTInLCBbVFBFMihlbmNvZGluZz0xLCB0ZXh0PVthcnRp
:::c3RhXSldKQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIHRh
:::Z3Muc2V0YWxsKCdUQUxCJywgW1RBTEIoZW5jb2Rpbmc9MSwgdGV4dD1bYWxidW1d
:::KV0pCiAgICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgdGFncy5z
:::ZXRhbGwoJ1REUkMnLCBbVERSQyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0pXSkK
:::ICAgICAgICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAg
:::ICAgaWYgZHVyOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::ICAgIHRhZ3Muc2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rpbmc9MCwgdGV4dD1b
:::CiAgICAgICAgICAgICAgICAgICAgICAgIHN0cihpbnQoZmxvYXQoZHVyKSAqIDEw
:::MDApKV0pXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1
:::ZUVycm9yKToKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGlm
:::IHVybDoKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdDT01NJywgW0NPTU0o
:::ZW5jb2Rpbmc9MSwgbGFuZz0nZW5nJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgZGVzYz0nJywgdGV4dD1bdXJsXSldKQogICAgICAg
:::ICAgICAjIFBvcnRhZGE6IG1pc21hcyBjb25zdGFudGVzIGRlbCBhcmNoaXZvIGRl
:::IHJlZmVyZW5jaWEuCiAgICAgICAgICAgICMgQnl0ZXM6IGBjYXJhdHVsYWAgbywg
:::c2kgRW1iZWRUaHVtYm5haWwgeWEgaW5jcnVzdG8gYWxnbywKICAgICAgICAgICAg
:::IyBsb3MgZGF0b3MgZGVsIEFQSUMgZXhpc3RlbnRlOyBzaWVtcHJlIGFjYWJhbW9z
:::IGVuIEpQRUcuCiAgICAgICAgICAgIGRhdG9zID0gY2FyYXR1bGEKICAgICAgICAg
:::ICAgaWYgbm90IGRhdG9zOgogICAgICAgICAgICAgICAgYXBpY3MgPSB0YWdzLmdl
:::dGFsbCgnQVBJQycpCiAgICAgICAgICAgICAgICBpZiBhcGljczoKICAgICAgICAg
:::ICAgICAgICAgICBkYXRvcyA9IGFwaWNzWzBdLmRhdGEKICAgICAgICAgICAgaWYg
:::ZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9zKToKICAgICAgICAgICAgICAgIGRh
:::dG9zID0gX2FfanBnKGRhdG9zKQogICAgICAgICAgICBpZiBkYXRvczoKICAgICAg
:::ICAgICAgICAgIHRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMoZW5jb2Rpbmc9MSwg
:::bWltZT0naW1hZ2UvanBnJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hlZCBwaWN0dXJlJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGF0YT1kYXRv
:::cyldKQogICAgICAgICAgICAjIHYyLjQgKyBVVEYtMTY6IGxhIG1pc21hIGNvbWJp
:::bmFjaW9uIGRlbCBhcmNoaXZvIGRlCiAgICAgICAgICAgICMgcmVmZXJlbmNpYSAo
:::SUQzdjIuNC4wIGVzY3JpdG8gcG9yIExhdmY2MC4zLjEwMCkuCiAgICAgICAgICAg
:::IHRhZ3Muc2F2ZShzdHIocCksIHYyX3ZlcnNpb249NCkKICAgICAgICBlbGlmIGV4
:::dCA9PSAnLndhdic6CiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5pZDMgaW1wb3J0
:::IChBUElDLCBDT01NLCBURFJDLCBUSVQyLCBUTEVOLCBUUEUxLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgVFBFMiwgVEFMQikKICAgICAgICAg
:::ICAgZnJvbSBtdXRhZ2VuLndhdmUgaW1wb3J0IFdBVkUKICAgICAgICAgICAgdyA9
:::IFdBVkUoc3RyKHApKQogICAgICAgICAgICBpZiB3LnRhZ3MgaXMgTm9uZToKICAg
:::ICAgICAgICAgICAgIHcuYWRkX3RhZ3MoKQogICAgICAgICAgICAjIGVuY29kaW5n
:::PTEgKFVURi0xNiksIG1pc21hIHJlZ2xhIHF1ZSBlbiBNUDM6IGxvcwogICAgICAg
:::ICAgICAjIHJlcHJvZHVjdG9yZXMgYmFyYXRvcyBubyBwYXJzZWFuIGZyYW1lcyBV
:::VEYtOC4KICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgdy50
:::YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVuY29kaW5nPTEsIHRleHQ9W3RpdHVs
:::b10pXSkKICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAgIHcu
:::dGFncy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShlbmNvZGluZz0xLCB0ZXh0PVthcnRp
:::c3RhXSldKQogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVFBFMicsIFtU
:::UEUyKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgIGlm
:::IGFsYnVtOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVEFMQicsIFtU
:::QUxCKGVuY29kaW5nPTEsIHRleHQ9W2FsYnVtXSldKQogICAgICAgICAgICBpZiBm
:::ZWNoYToKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1REUkMnLCBbVERS
:::QyhlbmNvZGluZz0xLCB0ZXh0PVtmZWNoYV0pXSkKICAgICAgICAgICAgZHVyID0g
:::aW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAgaWYgZHVyOgogICAgICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwo
:::J1RMRU4nLCBbVExFTihlbmNvZGluZz0wLCB0ZXh0PVsKICAgICAgICAgICAgICAg
:::ICAgICAgICAgc3RyKGludChmbG9hdChkdXIpICogMTAwMCkpXSldKQogICAgICAg
:::ICAgICAgICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAg
:::ICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAg
:::ICAgICAgdy50YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVuY29kaW5nPTEsIGxh
:::bmc9J2VuZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgZGVzYz0nJywgdGV4dD1bdXJsXSldKQogICAgICAgICAgICAjIHYyLjc6
:::IGNhcmF0dWxhIGVuIGVsIElEMyBkZWwgV0FWIChtaXNtYXMgY29uc3RhbnRlcyBx
:::dWUKICAgICAgICAgICAgIyBlbCBNUDMgZGUgcmVmZXJlbmNpYSksIHBhcmEgbG9z
:::IHJlcHJvZHVjdG9yZXMgcXVlIGxlZW4KICAgICAgICAgICAgIyBlbCBjaHVuayAn
:::aWQzICcgZGVudHJvIGRlbCBSSUZGLgogICAgICAgICAgICBkYXRvcyA9IGNhcmF0
:::dWxhCiAgICAgICAgICAgIGlmIG5vdCBkYXRvczoKICAgICAgICAgICAgICAgIGFw
:::aWNzID0gdy50YWdzLmdldGFsbCgnQVBJQycpCiAgICAgICAgICAgICAgICBpZiBh
:::cGljczoKICAgICAgICAgICAgICAgICAgICBkYXRvcyA9IGFwaWNzWzBdLmRhdGEK
:::ICAgICAgICAgICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9zKToKICAg
:::ICAgICAgICAgICAgIGRhdG9zID0gX2FfanBnKGRhdG9zKQogICAgICAgICAgICBp
:::ZiBkYXRvczoKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ0FQSUMnLCBb
:::QVBJQyhlbmNvZGluZz0xLCBtaW1lPSdpbWFnZS9qcGcnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHR5cGU9MywgZGVzYz0nYXR0
:::YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZGF0YT1kYXRvcyldKQogICAgICAgICAgICB3LnNhdmUoKQog
:::ICAgICAgIGVsaWYgZXh0ID09ICcuZmxhYyc6CiAgICAgICAgICAgIGZyb20gbXV0
:::YWdlbi5mbGFjIGltcG9ydCBGTEFDLCBQaWN0dXJlCiAgICAgICAgICAgIGYgPSBG
:::TEFDKHN0cihwKSkKICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAg
:::ICAgZlsndGl0bGUnXSA9IFt0aXR1bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6
:::CiAgICAgICAgICAgICAgICBmWydhcnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAg
:::ICAgICAgICAgZlsnYWxidW1hcnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAgICAg
:::ICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIGZbJ2FsYnVtJ10gPSBbYWxidW1d
:::CiAgICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgZlsnZGF0ZSdd
:::ID0gW2ZlY2hhXQogICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICBm
:::Wydjb21tZW50J10gPSBbdXJsXQogICAgICAgICAgICBpZiBub3QgZi5waWN0dXJl
:::czoKICAgICAgICAgICAgICAgIGlmIGNhcmF0dWxhOgogICAgICAgICAgICAgICAg
:::ICAgIHBpYyA9IFBpY3R1cmUoKQogICAgICAgICAgICAgICAgICAgIHBpYy5taW1l
:::LCBwaWMudHlwZSwgcGljLmRlc2MgPSAnaW1hZ2UvanBlZycsIDMsICdDb3ZlcicK
:::ICAgICAgICAgICAgICAgICAgICBwaWMuZGF0YSA9IGNhcmF0dWxhCiAgICAgICAg
:::ICAgICAgICAgICAgZi5hZGRfcGljdHVyZShwaWMpCiAgICAgICAgICAgIGVsaWYg
:::YWxsKHBpLm1pbWUgIT0gJ2ltYWdlL2pwZWcnIGZvciBwaSBpbiBmLnBpY3R1cmVz
:::KToKICAgICAgICAgICAgICAgIG51ZXZhID0gX2FfanBnKGYucGljdHVyZXNbMF0u
:::ZGF0YSkgb3IgY2FyYXR1bGEKICAgICAgICAgICAgICAgIGlmIG51ZXZhOgogICAg
:::ICAgICAgICAgICAgICAgIGZvciB2aWVqYSBpbiBsaXN0KGYucGljdHVyZXMpOgog
:::ICAgICAgICAgICAgICAgICAgICAgICBmLnJlbW92ZV9waWN0dXJlKHZpZWphKQog
:::ICAgICAgICAgICAgICAgICAgIHBpYyA9IFBpY3R1cmUoKQogICAgICAgICAgICAg
:::ICAgICAgIHBpYy5taW1lLCBwaWMudHlwZSwgcGljLmRlc2MgPSAnaW1hZ2UvanBl
:::ZycsIDMsICdDb3ZlcicKICAgICAgICAgICAgICAgICAgICBwaWMuZGF0YSA9IG51
:::ZXZhCiAgICAgICAgICAgICAgICAgICAgZi5hZGRfcGljdHVyZShwaWMpCiAgICAg
:::ICAgICAgIGYuc2F2ZSgpCiAgICAgICAgZWxpZiBleHQgPT0gJy53bWEnOgogICAg
:::ICAgICAgICBmcm9tIG11dGFnZW4uYXNmIGltcG9ydCBBU0YsIEFTRkJ5dGVBcnJh
:::eUF0dHJpYnV0ZQogICAgICAgICAgICBhID0gQVNGKHN0cihwKSkKICAgICAgICAg
:::ICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgYVsnVGl0bGUnXSA9IFt0aXR1
:::bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICBhWydB
:::dXRob3InXSA9IFthcnRpc3RhXQogICAgICAgICAgICAgICAgYVsnV00vQWxidW1B
:::cnRpc3QnXSA9IFthcnRpc3RhXQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAg
:::ICAgICAgICAgIGFbJ1dNL0FsYnVtVGl0bGUnXSA9IFthbGJ1bV0KICAgICAgICAg
:::ICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICBhWydXTS9ZZWFyJ10gPSBbZmVj
:::aGFdCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIGFbJ0Rlc2Ny
:::aXB0aW9uJ10gPSBbdXJsXQogICAgICAgICAgICAgICAgYVsnV00vQXV0aG9yVVJM
:::J10gPSBbdXJsXQogICAgICAgICAgICBpZiBjYXJhdHVsYToKICAgICAgICAgICAg
:::ICAgIGFbJ1dNL1BpY3R1cmUnXSA9IFtBU0ZCeXRlQXJyYXlBdHRyaWJ1dGUoCiAg
:::ICAgICAgICAgICAgICAgICAgX3dtX3BpY3R1cmUoY2FyYXR1bGEsIHRpdHVsbyBv
:::ciAnQ292ZXInKSldCiAgICAgICAgICAgIGEuc2F2ZSgpCiAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgaWYgbG9nOgogICAgICAgICAgICBl
:::eHRyYSA9ICcgwrcgY2Fyw6F0dWxhIEpQRUcnIGlmIGNhcmF0dWxhIGVsc2UgJycK
:::ICAgICAgICAgICAgbG9nKCdFdGlxdWV0YXMgZXNjcml0YXM6IGFydGlzdGEgwqsl
:::c8K7IMK3IMOhbGJ1bSDCqyVzwrslcycKICAgICAgICAgICAgICAgICUgKGFydGlz
:::dGEgb3IgJ+KAlCcsIGFsYnVtIG9yICfigJQnLCBleHRyYSksICdncmlzJykKICAg
:::IGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAjIGxhcyBldGlxdWV0YXMg
:::bm8gc29uIGNyaXRpY2FzOiBudW5jYSBkZWJlbiByb21wZXIgbGEgZGVzY2FyZ2EK
:::ICAgICAgICBpZiBsb2c6CiAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkaWVyb24g
:::ZXNjcmliaXIgdG9kYXMgbGFzIGV0aXF1ZXRhczogJXMnICUgZSwKICAgICAgICAg
:::ICAgICAgICdhdmlzbycpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGRlc2Nhcmdhcwpk
:::ZWYgZGVzY2FyZ2FyX2F1ZGlvKHVybCwgbm9tYnJlX2ZtdCwgY2FsaWRhZCwgZGVz
:::dGlubywgZW1iZWJlciwgY29sYSk6CiAgICAiIiJBQUMgKC5tNGEpIC8gTVAzIC8g
:::RkxBQyAvIFdBViB2w61hIHBvc3Rwcm9jZXNhZG9yZXMgZGUgeXQtZGxwLgogICAg
:::CiAgICB2Mi4xNzogU2VsZWNjacOzbiBlc3RyaWN0YSBkZSBjYWxpZGFkLiBTZSBp
:::bnRlbnRhIGRlc2NhcmdhciBjb24gZWwgYml0cmF0ZQogICAgZXhhY3RvIHBlZGlk
:::byAoYmVzdGF1ZGlvW2Ficj49WF0pLCBjb24gZmFsbGJhY2sgcHJvZ3Jlc2l2byBz
:::aSBubyBlc3TDoQogICAgZGlzcG9uaWJsZSwgeSB2ZXJpZmljYWNpw7NuIGZpbmFs
:::IGNvbiBmZnByb2JlIHBhcmEgZ2FyYW50aXphciBsYSBjYWxpZGFkLgogICAgCiAg
:::ICB5dC1kbHAgU09MTyBiYWphLCBjb252aWVydGUgeSBlc2NyaWJlIGxvcyBtZXRh
:::ZGF0b3MgZGUgdGV4dG8KICAgIChGRm1wZWdNZXRhZGF0YSkuIExhIGNhcsOhdHVs
:::YSBOTyBsYSBpbmNydXN0YSBFbWJlZFRodW1ibmFpbDogZGVzZGUKICAgIHYyLjcg
:::bGEgZXNjcmliZSBhcGxpY2FyX3RhZ3MgY29uIG11dGFnZW4gKGNvdnIgZW4gbTRh
:::LCBBUElDIGVuCiAgICBtcDMvd2F2LCBQaWN0dXJlIGVuIGZsYWMpLCBzaWVtcHJl
:::IGVuIEpQRUcgeSBjb24gbGEgZXN0cnVjdHVyYQogICAgZXhhY3RhIHF1ZSBsZWVu
:::IGxvcyByZXByb2R1Y3RvcmVzLiBBc8OtIGVsIHJlc3VsdGFkbyBubyBkZXBlbmRl
:::IGRlCiAgICBsb3MgbcOpdG9kb3MgaW50ZXJub3MgZGUgRW1iZWRUaHVtYm5haWws
:::IHF1ZSBjYW1iaWFuIGVudHJlCiAgICB2ZXJzaW9uZXMgZGUgeXQtZGxwIChhbnRl
:::cyBjb252ZXJ0w61hIGxhIHBvcnRhZGEgYSBQTkcsIHkgc3UKICAgIG3DqXRvZG8g
:::ZmZtcGVnIGFkanVudGEgbGEgaW1hZ2VuIGNvbW8gc3RyZWFtIGRlIHbDrWRlbyku
:::IiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgo
:::J2xvZycsIG0sIHQpKQoKICAgIGZtdCA9IEZPUk1BVE9TW25vbWJyZV9mbXRdCiAg
:::ICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAgICAjIHYyLjM6IHNpbiBzdWJjYXJw
:::ZXRhcyBwb3IgZm9ybWF0bwogICAgY2FycGV0YS5ta2RpcihwYXJlbnRzPVRydWUs
:::IGV4aXN0X29rPVRydWUpCiAgICBjb2RlYyA9IGZtdFsnZXh0J10KICAgIGNvbl9w
:::b3J0YWRhID0gZW1iZWJlciBhbmQgbm9tYnJlX2ZtdCBpbiAoJ0FBQycsICdNUDMn
:::LCAnRkxBQycsICdXQVYnKQogICAgY29uX3RhZ3MgPSBlbWJlYmVyCiAgICAKICAg
:::ICMgUGFyc2VhciBjYWxpZGFkIChlajogIjEyOGsiIC0+IDEyOCkKICAgIGNhbGlk
:::YWRfa2JwcyA9IGludChyZS5zdWIocidbXjAtOV0nLCAnJywgc3RyKGNhbGlkYWQp
:::KSkgaWYgY2FsaWRhZCBhbmQgY2FsaWRhZCAhPSAnMCcgZWxzZSAwCiAgICAKICAg
:::ICMgUGFyYSBmb3JtYXRvcyBzaW4gcMOpcmRpZGEsIHVzYXIgc2VsZWN0b3Igc2lt
:::cGxlCiAgICBpZiBub21icmVfZm10IGluICgnRkxBQycsICdXQVYnKSBvciBjYWxp
:::ZGFkX2ticHMgPT0gMDoKICAgICAgICAjIFNpbiBww6lyZGlkYTogc2VsZWN0b3Ig
:::c2ltcGxlLCBubyBoYXkgcmVpbnRlbnRvcyBkZSBjYWxpZGFkCiAgICAgICAgbWF4
:::X2ludGVudG9zID0gMQogICAgZWxzZToKICAgICAgICBtYXhfaW50ZW50b3MgPSAz
:::CiAgICAKICAgIHBwcyA9IFtdCiAgICBpZiBjb25fcG9ydGFkYToKICAgICAgICBw
:::cHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ1RodW1ibmFpbHNDb252ZXJ0b3InLCAn
:::Zm9ybWF0JzogJ2pwZycsCiAgICAgICAgICAgICAgICAgICAgJ3doZW4nOiAnYmVm
:::b3JlX2RsJ30pCiAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ0V4dHJhY3RB
:::dWRpbycsICdwcmVmZXJyZWRjb2RlYyc6IGNvZGVjLAogICAgICAgICAgICAgICAg
:::J3ByZWZlcnJlZHF1YWxpdHknOiBjYWxpZGFkIG9yICcwJ30pCiAgICBpZiBjb25f
:::dGFnczoKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ01ldGFkYXRh
:::JywgJ2FkZF9tZXRhZGF0YSc6IFRydWV9KQogICAgIyB2Mi43OiBTSU4gRW1iZWRU
:::aHVtYm5haWwuIExhIG1pbmlhdHVyYSAoZGVqYWRhIGVuIC5qcGcganVudG8gYWwK
:::ICAgICMgYXJjaGl2byBwb3Igd3JpdGV0aHVtYm5haWwgKyBDb252ZXJ0b3IpIGxh
:::IGluY3J1c3RhIGFwbGljYXJfdGFncwogICAgIyBjb24gbXV0YWdlbjogZXN0cnVj
:::dHVyYSBnYXJhbnRpemFkYSBlbiB0b2RvcyBsb3MgZm9ybWF0b3MgeSBzaW4KICAg
:::ICMgZGVwZW5kZXIgZGUgbG9zIG3DqXRvZG9zIGludGVybm9zIGRlIHl0LWRscC4K
:::ICAgIAogICAgIyBJbnRlbnRhciBkZXNjYXJnYSBjb24gc2VsZWNjacOzbiBlc3Ry
:::aWN0YQogICAgZm9yIGludGVudG8gaW4gcmFuZ2UobWF4X2ludGVudG9zKToKICAg
:::ICAgICAjIFNlbGVjdG9yIHByb2dyZXNpdm8gc2Vnw7puIGVsIGludGVudG8gKHNv
:::bG8gcGFyYSBmb3JtYXRvcyBjb24gYml0cmF0ZSkKICAgICAgICBpZiBub21icmVf
:::Zm10IGluICgnRkxBQycsICdXQVYnKSBvciBjYWxpZGFkX2ticHMgPT0gMDoKICAg
:::ICAgICAgICAgc2VsZWN0b3IgPSAnYmVzdGF1ZGlvL2Jlc3QnCiAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgc2VsZWN0b3IgPSBfc2VsZWN0b3JfZm9ybWF0b19lc3Ry
:::aWN0byhub21icmVfZm10LCBjYWxpZGFkX2ticHMsIGVzX3dtYT1GYWxzZSwgaW50
:::ZW50bz1pbnRlbnRvKQogICAgICAgIAogICAgICAgIG8gPSBvcHRzX2Jhc2UoY2Fy
:::cGV0YSwgY29sYSkKICAgICAgICBvWydmb3JtYXQnXSA9IHNlbGVjdG9yCiAgICAg
:::ICAgb1sncG9zdHByb2Nlc3NvcnMnXSA9IHBwcwogICAgICAgIG9bJ3dyaXRldGh1
:::bWJuYWlsJ10gPSBjb25fcG9ydGFkYQogICAgICAgIAogICAgICAgIGlmIGludGVu
:::dG8gPiAwOgogICAgICAgICAgICBsb2coZifihrsgUmVpbnRlbnRhbmRvIGRlc2Nh
:::cmdhIChpbnRlbnRvIHtpbnRlbnRvICsgMX0ve21heF9pbnRlbnRvc30pLi4uJywg
:::J2F2aXNvJykKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggWVRfRExQLllv
:::dXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICBpbmZvID0geWRsLmV4
:::dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPVRydWUpCiAgICAgICAgICAgIGFyY2hp
:::dm8gPSBhcmNoaXZvX2ZpbmFsKGluZm8sIGNhcnBldGEsIGNvZGVjKQogICAgICAg
:::ICAgICBjYXJhdHVsYSA9IF9taW5pYXR1cmFfYnl0ZXMoY2FycGV0YSwgYXJjaGl2
:::bykKICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgY29uX3BvcnRhZGE6CiAgICAg
:::ICAgICAgICAgICBsaW1waWFyX21pbmlhdHVyYXMoY2FycGV0YSwgYXJjaGl2bykK
:::ICAgICAgICAgICAgaWYgYXJjaGl2bzoKICAgICAgICAgICAgICAgIGFwbGljYXJf
:::dGFncyhpbmZvLCBhcmNoaXZvLCBsb2csIGNhcmF0dWxhKQogICAgICAgICAgICAK
:::ICAgICAgICAgICAgIyBWZXJpZmljYXIgY2FsaWRhZCByZWFsIHNpIGVzIGZvcm1h
:::dG8gY29uIGJpdHJhdGUKICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgbm9tYnJl
:::X2ZtdCBpbiAoJ0FBQycsICdNUDMnKSBhbmQgY2FsaWRhZF9rYnBzID4gMDoKICAg
:::ICAgICAgICAgICAgIG9rLCBiaXRyYXRlX3JlYWwgPSBfdmVyaWZpY2FyX2NhbGlk
:::YWRfZGVzY2FyZ2FkYShhcmNoaXZvLCBjYWxpZGFkX2ticHMsIGNvbGEpCiAgICAg
:::ICAgICAgICAgICBpZiBvazoKICAgICAgICAgICAgICAgICAgICBsb2coZifinJQg
:::Q2FsaWRhZCB2ZXJpZmljYWRhOiB7Yml0cmF0ZV9yZWFsfSBrYnBzIChwZWRpZG86
:::IHtjYWxpZGFkX2ticHN9ayknLCAnb2snKQogICAgICAgICAgICAgICAgICAgIHJl
:::dHVybiBpbmZvLCBhcmNoaXZvCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgICAgIGxvZyhmJ+KaoCBDYWxpZGFkIGluZmVyaW9yOiB7Yml0cmF0
:::ZV9yZWFsfSBrYnBzIHZzIHtjYWxpZGFkX2ticHN9ayBwZWRpZG9zJywgJ2F2aXNv
:::JykKICAgICAgICAgICAgICAgICAgICAjIEVsaW1pbmFyIGFyY2hpdm8gZGUgYmFq
:::YSBjYWxpZGFkIHBhcmEgcmVpbnRlbnRhcgogICAgICAgICAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgYXJjaGl2by5leGlzdHMoKToK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFyY2hpdm8udW5saW5rKCkKICAg
:::ICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgICAgICAgICBwYXNzCiAgICAgICAgICAgICAgICAgICAgY29udGludWUgICMg
:::UmVpbnRlbnRhciBjb24gc2VsZWN0b3IgbcOhcyBwZXJtaXNpdm8KICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgIHJldHVybiBpbmZvLCBhcmNoaXZvCiAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICBpZiBfZXNf
:::YmxvcXVlb19ib3Qoc3RyKGUpKSBvciBfZXNfcmVzdHJpY2Npb25fZWRhZChzdHIo
:::ZSkpOgogICAgICAgICAgICAgICAgcmFpc2UgICMgRXN0b3MgZXJyb3JlcyBsb3Mg
:::bWFuZWphIGxhIGVzY2FsZXJhIHN1cGVyaW9yCiAgICAgICAgICAgIGlmIGludGVu
:::dG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAgICAgICAgICAgICAgIHJhaXNlCiAg
:::ICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2ludGVudG8gKyAxfSBmYWxsw7M6IHtz
:::dHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAgIAogICAgIyBTaSBsbGVnYW1vcyBh
:::cXXDrSwgZmFsbMOzIHRyYXMgdG9kb3MgbG9zIGludGVudG9zCiAgICByYWlzZSBS
:::dW50aW1lRXJyb3IoZidObyBzZSBwdWRvIGNvbnNlZ3VpciBsYSBjYWxpZGFkIHtj
:::YWxpZGFkX2ticHN9ayB0cmFzIHttYXhfaW50ZW50b3N9IGludGVudG9zJykKCgpk
:::ZWYgZGVzY2FyZ2FyX3dtYSh1cmwsIGNhbGlkYWQsIGRlc3Rpbm8sIGVtYmViZXIs
:::IGNvbGEpOgogICAgIiIiV01BIDk2LzEyOCBrYnBzOiB5dC1kbHAgbm8gc29wb3J0
:::YSB3bWEsIGFzw60gcXVlIHNlIGJhamEgYSBXQVYgKGNvbgogICAgZXRpcXVldGFz
:::KSB5IGx1ZWdvIEZGbXBlZyByZWNvZGlmaWNhIGEgd21hdjIgZGVudHJvIGRlbCAu
:::d21hIGZpbmFsLgogICAgTGEgY2Fyw6F0dWxhIChXTS9QaWN0dXJlLCBlbiBKUEVH
:::KSB5IGxhIFVSTCAoV00vQXV0aG9yVVJMKSBzZQogICAgaW5jcnVzdGFuIGNvbiBt
:::dXRhZ2VuLCBjb21vIGVuIGVsIHNjcmlwdCBhbnRpZ3VvLgogICAgCiAgICB2Mi4x
:::NzogU2VsZWNjacOzbiBlc3RyaWN0YSBkZSBjYWxpZGFkIGVuIGxhIGRlc2Nhcmdh
:::IGluaWNpYWwgKFdBVikKICAgIHkgdmVyaWZpY2FjacOzbiBkZWwgV01BIGZpbmFs
:::LiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQo
:::KCdsb2cnLCBtLCB0KSkKCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAgICAj
:::IHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgdG1wID0gY2Fy
:::cGV0YSAvICdfdG1wJwogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJv
:::cnM9VHJ1ZSkKICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRy
:::dWUpCiAgICAKICAgICMgUGFyc2VhciBjYWxpZGFkIChlajogIjEyOGsiIC0+IDEy
:::OCkKICAgIGNhbGlkYWRfa2JwcyA9IGludChyZS5zdWIocidbXjAtOV0nLCAnJywg
:::c3RyKGNhbGlkYWQpKSkgaWYgY2FsaWRhZCBlbHNlIDAKICAgIAogICAgcHBzID0g
:::W3sna2V5JzogJ0ZGbXBlZ0V4dHJhY3RBdWRpbycsICdwcmVmZXJyZWRjb2RlYyc6
:::ICd3YXYnLAogICAgICAgICAgICAncHJlZmVycmVkcXVhbGl0eSc6ICcwJ31dCiAg
:::ICBpZiBlbWJlYmVyOgogICAgICAgIHBwcy5pbnNlcnQoMCwgeydrZXknOiAnRkZt
:::cGVnVGh1bWJuYWlsc0NvbnZlcnRvcicsCiAgICAgICAgICAgICAgICAgICAgICAg
:::J2Zvcm1hdCc6ICdqcGcnLCAnd2hlbic6ICdiZWZvcmVfZGwnfSkKICAgICAgICBw
:::cHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ01ldGFkYXRhJywgJ2FkZF9tZXRhZGF0
:::YSc6IFRydWV9KQogICAgCiAgICAjIEludGVudGFyIGRlc2NhcmdhIGNvbiBzZWxl
:::Y2Npw7NuIGVzdHJpY3RhIChtw6F4IDMgaW50ZW50b3MpCiAgICBtYXhfaW50ZW50
:::b3MgPSAzIGlmIGNhbGlkYWRfa2JwcyA+IDAgZWxzZSAxCiAgICBpbmZvID0gTm9u
:::ZQogICAgd2F2ID0gTm9uZQogICAgZm9yIGludGVudG8gaW4gcmFuZ2UobWF4X2lu
:::dGVudG9zKToKICAgICAgICAjIFNlbGVjdG9yIHByb2dyZXNpdm8gc2Vnw7puIGVs
:::IGludGVudG8gKHBhcmEgV0FWIGluaWNpYWwpCiAgICAgICAgc2VsZWN0b3IgPSBf
:::c2VsZWN0b3JfZm9ybWF0b19lc3RyaWN0bygnV01BJywgY2FsaWRhZF9rYnBzLCBl
:::c193bWE9VHJ1ZSwgaW50ZW50bz1pbnRlbnRvKQogICAgICAgIAogICAgICAgIG8g
:::PSBvcHRzX2Jhc2UodG1wLCBjb2xhKQogICAgICAgIG9bJ2Zvcm1hdCddID0gc2Vs
:::ZWN0b3IKICAgICAgICBvWydwb3N0cHJvY2Vzc29ycyddID0gcHBzCiAgICAgICAg
:::b1snd3JpdGV0aHVtYm5haWwnXSA9IGVtYmViZXIKICAgICAgICAKICAgICAgICBp
:::ZiBpbnRlbnRvID4gMDoKICAgICAgICAgICAgbG9nKGYn4oa7IFJlaW50ZW50YW5k
:::byBkZXNjYXJnYSBXQVYgKGludGVudG8ge2ludGVudG8gKyAxfS97bWF4X2ludGVu
:::dG9zfSkuLi4nLCAnYXZpc28nKQogICAgICAgIHRyeToKICAgICAgICAgICAgd2l0
:::aCBZVF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgIGlu
:::Zm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxvYWQ9VHJ1ZSkKICAgICAg
:::ICAgICAgd2F2ID0gYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICd3YXYnKQogICAg
:::ICAgICAgICBpZiB3YXY6CiAgICAgICAgICAgICAgICBicmVhawogICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9f
:::Ym90KHN0cihlKSkgb3IgX2VzX3Jlc3RyaWNjaW9uX2VkYWQoc3RyKGUpKToKICAg
:::ICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgIGlmIGludGVudG8gPT0gbWF4
:::X2ludGVudG9zIC0gMToKICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAg
:::IGxvZyhmJ0ludGVudG8ge2ludGVudG8gKyAxfSBmYWxsw7M6IHtzdHIoZSlbOjEw
:::MF19JywgJ2F2aXNvJykKICAgIAogICAgaWYgbm90IHdhdjoKICAgICAgICByYWlz
:::ZSBSdW50aW1lRXJyb3IoJ05vIHNlIGVuY29udHLDsyBlbCBXQVYgaW50ZXJtZWRp
:::by4nKQogICAgCiAgICBtZXRhID0gW10KICAgIGlmIGVtYmViZXI6CiAgICAgICAg
:::YXJ0aXN0YSA9IChpbmZvLmdldCgnYXJ0aXN0Jykgb3IgaW5mby5nZXQoJ3VwbG9h
:::ZGVyJykKICAgICAgICAgICAgICAgICAgIG9yIGluZm8uZ2V0KCdjaGFubmVsJykg
:::b3IgJycpCiAgICAgICAgaWYgaW5mby5nZXQoJ3RpdGxlJyk6CiAgICAgICAgICAg
:::IG1ldGEgKz0gWyctbWV0YWRhdGEnLCAndGl0bGU9JyArIHN0cihpbmZvWyd0aXRs
:::ZSddKV0KICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICBtZXRhICs9IFsn
:::LW1ldGFkYXRhJywgJ2FydGlzdD0nICsgc3RyKGFydGlzdGEpXQogICAgd21hID0g
:::Y2FycGV0YSAvIChsaW1waWFyX25vbWJyZShpbmZvLmdldCgndGl0bGUnKSBvciAn
:::YXVkaW8nKSArICcud21hJykKICAgIGNtZCA9IFtzdHIoRkZNUEVHKSwgJy15Jywg
:::Jy1pJywgc3RyKHdhdiksICctdm4nLAogICAgICAgICAgICctYzphJywgJ3dtYXYy
:::JywgJy1iOmEnLCBmJ3tjYWxpZGFkfWsnXSArIG1ldGEgKyBbc3RyKHdtYSldCiAg
:::ICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoCiAgICAgICAgY21kLCBmJ0NvbnZpcnRp
:::ZW5kbyBhIFdNQSAod21hdjIgwrcge2NhbGlkYWR9IGticHMpJywgY29sYSkKICAg
:::IGlmIG5vdCBvazoKICAgICAgICByYWlzZSBSdW50aW1lRXJyb3IoJ0ZGbXBlZyBu
:::byBwdWRvIGNyZWFyIGVsIGFyY2hpdm8gV01BLicpCiAgICAKICAgICMgVmVyaWZp
:::Y2FyIGNhbGlkYWQgZGVsIFdNQSBmaW5hbAogICAgaWYgY2FsaWRhZF9rYnBzID4g
:::MDoKICAgICAgICBva19jYWxpZGFkLCBiaXRyYXRlX3JlYWwgPSBfdmVyaWZpY2Fy
:::X2NhbGlkYWRfZGVzY2FyZ2FkYSh3bWEsIGNhbGlkYWRfa2JwcywgY29sYSkKICAg
:::ICAgICBpZiBva19jYWxpZGFkOgogICAgICAgICAgICBsb2coZifinJQgQ2FsaWRh
:::ZCBXTUEgdmVyaWZpY2FkYToge2JpdHJhdGVfcmVhbH0ga2JwcyAocGVkaWRvOiB7
:::Y2FsaWRhZF9rYnBzfWspJywgJ29rJykKICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICBsb2coZifimqAgQ2FsaWRhZCBXTUEgaW5mZXJpb3I6IHtiaXRyYXRlX3JlYWx9
:::IGticHMgdnMge2NhbGlkYWRfa2Jwc31rIHBlZGlkb3MnLCAnYXZpc28nKQogICAg
:::CiAgICBjYXJhdHVsYSA9IE5vbmUKICAgIGlmIGVtYmViZXI6CiAgICAgICAganBn
:::cyA9IHNvcnRlZCh0bXAuZ2xvYignKi5qcGcnKSwKICAgICAgICAgICAgICAgICAg
:::ICAgIGtleT1sYW1iZGEgcTogcS5zdGF0KCkuc3RfbXRpbWUsIHJldmVyc2U9VHJ1
:::ZSkKICAgICAgICBpZiBqcGdzOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
:::ICAgICBjYXJhdHVsYSA9IGpwZ3NbMF0ucmVhZF9ieXRlcygpCiAgICAgICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgY2FyYXR1bGEgPSBOb25l
:::CiAgICBhcGxpY2FyX3RhZ3MoaW5mbywgd21hLCBsb2csIGNhcmF0dWxhKQogICAg
:::c2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHJldHVy
:::biBpbmZvLCB3bWEKCgpkZWYgbWV0YV9yaWZmX2luZm8oaW5mbyk6CiAgICAiIiJ2
:::Mi43OiBhcmd1bWVudG9zIC1tZXRhZGF0YSBwYXJhIGxvcyB0YWdzIFJJRkYgSU5G
:::TyBkZWwgQVZJLgoKICAgIEZGbXBlZyBsb3MgbWFwZWEgYSBJTkFNICh0aXR1bG8p
:::LCBJQVJUIChhcnRpc3RhKSwgSVBSRCAoYWxidW0pLAogICAgSUNSRCAoZmVjaGEp
:::IGUgSUNNVCAoY29tZW50YXJpbykgZGVudHJvIGRlbCBjaHVuayBMSVNUL0lORk8g
:::ZGVsCiAgICBSSUZGLCBxdWUgZXMgZG9uZGUgbG9zIHJlcHJvZHVjdG9yZXMgYnVz
:::Y2FuIGxvcyBkYXRvcyBkZSB1biBBVkkuIiIiCiAgICB0aXR1bG8gPSBzdHIoaW5m
:::by5nZXQoJ3RyYWNrJykgb3IgaW5mby5nZXQoJ3RpdGxlJykgb3IgJycpLnN0cmlw
:::KCkKICAgIGFydGlzdGEgPSBfYXJ0aXN0YV9saW1waW8oaW5mbykKICAgIGFsYnVt
:::ID0gX2FsYnVtX2RlKGluZm8pCiAgICBmZWNoYSA9IHN0cihpbmZvLmdldCgncmVs
:::ZWFzZV95ZWFyJykgb3IgJycpCiAgICBpZiBub3QgZmVjaGE6CiAgICAgICAgZmVj
:::aGEgPSBzdHIoaW5mby5nZXQoJ3VwbG9hZF9kYXRlJykgb3IgJycpWzo0XQogICAg
:::dXJsID0gc3RyKGluZm8uZ2V0KCd3ZWJwYWdlX3VybCcpIG9yICcnKS5zdHJpcCgp
:::CiAgICBtZXRhID0gW10KICAgIGlmIHRpdHVsbzoKICAgICAgICBtZXRhICs9IFsn
:::LW1ldGFkYXRhJywgJ3RpdGxlPScgKyB0aXR1bG9dCiAgICBpZiBhcnRpc3RhOgog
:::ICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnYXJ0aXN0PScgKyBhcnRpc3Rh
:::XQogICAgaWYgYWxidW06CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICdh
:::bGJ1bT0nICsgYWxidW1dCiAgICBpZiBmZWNoYToKICAgICAgICBtZXRhICs9IFsn
:::LW1ldGFkYXRhJywgJ2RhdGU9JyArIGZlY2hhXQogICAgaWYgdXJsOgogICAgICAg
:::IG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnY29tbWVudD0nICsgdXJsXQogICAgcmV0
:::dXJuIG1ldGEKCgojIFBhcsOhbWV0cm9zIG9maWNpYWxlcyBkZWwgcmVwbyBmZGQ0
:::cy9wb3J0YWJsZV9tcDNfcGxheWVyX3ZpZGVvX2NvbnZlcnRlcl90b29scwojICh2
:::aWRlbzJzaGVuanUxOC5zaCk6IE1KUEVHIDE2IGZwcyArIFBDTSAyMjA1MCBIeiwg
:::cm90YWRvcyBwYXJhIGxhIHBhbnRhbGxhCiMgdmVydGljYWwgZGUgMTI4eDE2MCBk
:::ZWwgcmVwcm9kdWN0b3Igc2hlaWp1IGRlIDEuOCBwdWxnYWRhcy4KVkZfU0hFSUpV
:::ID0gJ3NjYWxlPS0yOjEyOCwgY3JvcD0xNjA6MTI4LCB0cmFuc3Bvc2U9MiwgdmZs
:::aXAnCiMgVmFyaWFudGUgYSBwcnVlYmEgZGUgYmFsYXMgcGFyYSB2aWRlb3MgY3Vh
:::ZHJhZG9zL3ZlcnRpY2FsZXMgKFNob3J0cyksCiMgZG9uZGUgZWwgcmVjb3J0ZSAx
:::NjA6MTI4IG9yaWdpbmFsIHNlcsOtYSBpbXBvc2libGU6ClZGX1NFR1VSTyA9ICgn
:::c2NhbGU9MTYwOjEyODpmb3JjZV9vcmlnaW5hbF9hc3BlY3RfcmF0aW89ZGVjcmVh
:::c2UsJwogICAgICAgICAgICAgJ3BhZD0xNjA6MTI4Oihvdy1pdykvMjoob2gtaWgp
:::LzIsdHJhbnNwb3NlPTIsdmZsaXAnKQoKCmRlZiBkZXNjYXJnYXJfYXZpKHVybCwg
:::ZGVzdGlubywgY29sYSk6CiAgICAiIiJWaWRlbyBBVkkgcGFyYSBlbCByZXByb2R1
:::Y3RvciBzaGVpanUgMS44IiAxMjh4MTYwLiIiIgogICAgZGVmIGxvZyhtLCB0PSdp
:::bmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBjYXJw
:::ZXRhID0gZGVzdGlubyAgICAgICAgICAjIHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBw
:::b3IgZm9ybWF0bwogICAgdG1wID0gY2FycGV0YSAvICdfdG1wJwogICAgc2h1dGls
:::LnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHRtcC5ta2Rpcihw
:::YXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBvID0gb3B0c19iYXNlKHRt
:::cCwgY29sYSkKICAgICMgUGFyYSB1bmEgcGFudGFsbGEgZGUgMTI4eDE2MCBiYXN0
:::YSBjb24gNDgwcDogYWhvcnJhIG11Y2hhIGRlc2NhcmdhLgogICAgb1snZm9ybWF0
:::J10gPSAoJ2Jlc3RbaGVpZ2h0PD00ODBdW2V4dD1tcDRdL2Jlc3RbaGVpZ2h0PD00
:::ODBdLycKICAgICAgICAgICAgICAgICAgICdidipbaGVpZ2h0PD00ODBdK2JhL2In
:::KQogICAgb1snbWVyZ2Vfb3V0cHV0X2Zvcm1hdCddID0gJ21wNCcKICAgIHdpdGgg
:::WVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgaW5mbyA9IHlkbC5l
:::eHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1UcnVlKQogICAgb3JpZ2VuID0gYXJj
:::aGl2b19maW5hbChpbmZvLCB0bXAsICdtcDQnKQogICAgaWYgbm90IG9yaWdlbjoK
:::ICAgICAgICBvcmlnZW4gPSAoYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICdta3Yn
:::KQogICAgICAgICAgICAgICAgICBvciBhcmNoaXZvX2ZpbmFsKGluZm8sIHRtcCwg
:::J3dlYm0nKSkKICAgIGlmIG5vdCBvcmlnZW46CiAgICAgICAgcmFpc2UgUnVudGlt
:::ZUVycm9yKCdObyBzZSBlbmNvbnRyw7MgZWwgdmlkZW8gZGVzY2FyZ2Fkby4nKQog
:::ICAgYXZpID0gY2FycGV0YSAvIChsaW1waWFyX25vbWJyZShpbmZvLmdldCgndGl0
:::bGUnKSBvciAndmlkZW8nKSArICcuYXZpJykKICAgICMgdjIuNzogZXRpcXVldGFz
:::IFJJRkYgSU5GTyBkZW50cm8gZGVsIEFWSSAodmVyIG1ldGFfcmlmZl9pbmZvKQog
:::ICAgIyBwYXJhIHF1ZSBlbCB2aWRlbyB0YW1iaWVuIG11ZXN0cmUgdGl0dWxvIHkg
:::YXJ0aXN0YSBkb25kZSBlbAogICAgIyByZXByb2R1Y3RvciBzZXBhIGxlZXJsYXMu
:::CiAgICBtZXRhID0gbWV0YV9yaWZmX2luZm8oaW5mbykKICAgIGJhc2UgPSBbc3Ry
:::KEZGTVBFRyksICcteScsICctaScsIHN0cihvcmlnZW4pLCAnLXInLCAnMTYnLAog
:::ICAgICAgICAgICAnLWFjb2RlYycsICdwY21fczE2bGUnLCAnLWFjJywgJzInLCAn
:::LWFyJywgJzIyMDUwJywKICAgICAgICAgICAgJy1waXhfZm10JywgJ3l1dmo0MjBw
:::JywgJy1jOnYnLCAnbWpwZWcnLCAnLXE6dicsICcyJ10gKyBtZXRhCiAgICBvayA9
:::IGNvbnZlcnRpcl9mZm1wZWcoYmFzZSArIFsnLXZmJywgVkZfU0hFSUpVLCBzdHIo
:::YXZpKV0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ0NvbnZpcnRpZW5kbyBh
:::IEFWSSAxMjh4MTYwIChzaGVpanUgMS44IiknLCBjb2xhKQogICAgaWYgbm90IG9r
:::OgogICAgICAgIGxvZygnVmlkZW8gY29uIHByb3BvcmNpw7NuIG5vIGVzdMOhbmRh
:::cjsgJwogICAgICAgICAgICAncmVpbnRlbnRhbmRvIGVuIG1vZG8gY29tcGF0aWJs
:::ZS4uLicsICdhdmlzbycpCiAgICAgICAgb2sgPSBjb252ZXJ0aXJfZmZtcGVnKGJh
:::c2UgKyBbJy12ZicsIFZGX1NFR1VSTywgc3RyKGF2aSldLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnUmVjb252aXJ0aWVuZG8gYSBBVkkgMTI4eDE2MCcs
:::IGNvbGEpCiAgICBpZiBub3Qgb2s6CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9y
:::KCdGRm1wZWcgbm8gcHVkbyBjcmVhciBlbCBhcmNoaXZvIEFWSS4nKQogICAgc2h1
:::dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHJldHVybiBp
:::bmZvLCBhdmkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXN0aW1hY2nDs24KS0JQU19F
:::U1RJTUFET1MgPSB7CiAgICAnQUFDJzogMTI4LCAgICAgIyB0ZWNobyBkZWwgZm9y
:::bWF0bwogICAgJ1dNQSc6IDEyOCwKICAgICdXQVYnOiAxNDExLCAgICAjIFBDTSA0
:::NC4xIGtIeiDCtyAxNiBiaXQgwrcgZXN0w6lyZW8KICAgICdGTEFDJzogOTUwLCAg
:::ICAjIHTDrXBpY28gZGUgbcO6c2ljYSBwcm9jZWRlbnRlIGRlIFlvdVR1YmUKICAg
:::ICdBVkknOiAxNDkwLCAgICAjIH43ODQga2JwcyBNSlBFRyAxNmZwcyArIDcwNiBr
:::YnBzIFBDTSAyMjA1MCBlc3TDqXJlbwp9CgoKZGVmIGVzdGltYXJfYnl0ZXMoZHVy
:::YWNpb25fcywgZm9ybWF0bywgY2FsaWRhZCwgZW1iZWJlcik6CiAgICAiIiJFc3Rp
:::bWEgZWwgdGFtYcOxbyBmaW5hbCBlbiBieXRlcyAoY8OhbGN1bG8gcHVybywgdGVz
:::dGVhYmxlKS4iIiIKICAgIGlmIGZvcm1hdG8gaW4gKCdNUDMnLCAnQUFDJywgJ1dN
:::QScpOgogICAgICAgIGticHMgPSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0
:::cihjYWxpZGFkKSkgb3IgMCkKICAgICAgICBpZiBub3Qga2JwczoKICAgICAgICAg
:::ICAga2JwcyA9IEtCUFNfRVNUSU1BRE9TLmdldChmb3JtYXRvLCAxMjgpCiAgICBl
:::bHNlOgogICAgICAgIGticHMgPSBLQlBTX0VTVElNQURPUy5nZXQoZm9ybWF0bywg
:::MTI4KQogICAgZXh0cmEgPSAxMjBfMDAwIGlmIChlbWJlYmVyIGFuZCBmb3JtYXRv
:::IGluICgnQUFDJywgJ01QMycsICdGTEFDJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1dBVicpKSBlbHNlIDAKICAgIHJl
:::dHVybiBkdXJhY2lvbl9zICoga2JwcyAqIDEwMDAgLyA4ICsgZXh0cmEKCgojIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0gY2FsaWRhZApkZWYgY2xhc2VfY2FsaWRhZChleHQsIGti
:::cHMpOgogICAgIiIiQ2xhc2lmaWNhIHVuIGFyY2hpdm8uIERldnVlbHZlICh0ZXh0
:::bywgbml2ZWwpIGNvbiBuaXZlbCAwPW9rIDE9bWVkaWEgMj1iYWphLiIiIgogICAg
:::aWYgZXh0ID09ICcubXAzJzoKICAgICAgICBpZiBrYnBzID49IDMxNToKICAgICAg
:::ICAgICAgcmV0dXJuICczMjAga2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDI1
:::MDoKICAgICAgICAgICAgcmV0dXJuICcyNTYga2JwcycsIDAKICAgICAgICBpZiBr
:::YnBzID49IDE4NToKICAgICAgICAgICAgcmV0dXJuICcxOTIga2JwcycsIDAKICAg
:::ICAgICBpZiBrYnBzID49IDEyMDoKICAgICAgICAgICAgcmV0dXJuICcxMjgga2Jw
:::cycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAg
:::ICBpZiBleHQgPT0gJy5tNGEnOgogICAgICAgIGlmIGticHMgPj0gMTE1OgogICAg
:::ICAgICAgICByZXR1cm4gJ0V4Y2VsZW50ZSAoQUFDIOKJpDEyOGspJywgMAogICAg
:::ICAgIGlmIGticHMgPj0gODI6CiAgICAgICAgICAgIHJldHVybiAnOTYga2Jwcycs
:::IDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAgICBp
:::ZiBleHQgPT0gJy53bWEnOgogICAgICAgIGlmIGticHMgPj0gMTE1OgogICAgICAg
:::ICAgICByZXR1cm4gJzEyOCBrYnBzJywgMAogICAgICAgIGlmIGticHMgPj0gODg6
:::CiAgICAgICAgICAgIHJldHVybiAnOTYga2JwcycsIDEKICAgICAgICByZXR1cm4g
:::Zid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAgICBpZiBleHQgaW4gKCcuZmxhYycs
:::ICcud2F2Jyk6CiAgICAgICAgcmV0dXJuICdTaW4gcMOpcmRpZGEnLCAwCiAgICBp
:::ZiBleHQgPT0gJy5hdmknOgogICAgICAgIGlmIGticHMgPj0gMTIwMDoKICAgICAg
:::ICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKE1KUEVHK1BDTSAxMjh4MTYwKScs
:::IDAKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYWxnbyBiYWpvKScsIDEK
:::ICAgIHJldHVybiBmJ3trYnBzfSBrYnBzJywgMQoKCiMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSB0ZW1hcwojIHYyLjI2OiBjbGF2ZXMgbnVldmFzICdwYW5lbCcgKGNhYmVjZXJh
:::cyBkZSB0YWJsYSksICdzZWxlY2Npb24nCiMgKGZpbGEgZWxlZ2lkYSBkZWwgYXJi
:::b2wgZGUgYnVzcXVlZGEpLCAnY2ludGEnIChsaW5lYSByb2phIHN1cGVyaW9yLAoj
:::IHNvbG8gQWxhbnMgVG91Y2gpIHkgJ21vbm8nICh0aXBvZ3JhZmlhIG1vbm9lc3Bh
:::Y2lhZGEpLgpURU1BUyA9IHsKICAgICdPc2N1cm8nOiBkaWN0KAogICAgICAgIGZv
:::bmRvPScjMWUxZjIyJywgY2FtcG89JyMyYTJkMzEnLCBjYW1wb19ib3JkZT0nIzNh
:::M2U0NCcsCiAgICAgICAgdGV4dG89JyNkOGRhZGMnLCB0ZXh0bzI9JyM5YTlmYTQn
:::LAogICAgICAgIGJvdG9uPScjM2EzZDQyJywgYm90b25fYWN0PScjNGE0ZTU1Jywg
:::Ym90b25fdHh0PScjZThlYWVjJywKICAgICAgICBsb2c9JyMxNDE1MTgnLCBsb2df
:::dHh0PScjY2ZkM2Q3JywgYWNlbnRvPScjNGY5Y2Y5JywKICAgICAgICBvaz0nIzdl
:::Yzk3ZicsIGVycm9yPScjZTU3MzczJywgYXZpc289JyNkOGI2NGEnLCB0cm91Z2g9
:::JyMyNjI4MmMnLAogICAgICAgIHBsYWNlaG9sZGVyPScjNzc3YzgyJywgcGFuZWw9
:::JyMyNjI4MmMnLCBzZWxlY2Npb249JyMzYTVmOGYnLAogICAgICAgIGNpbnRhPU5v
:::bmUsIG1vbm89RmFsc2UsCiAgICAgICAgIyB2Mi4yOTogYmFycmEgZGVsIMKrbWFu
:::dGVuZXIgY2xpYyAzIHPCuyAoYmxhbmNvIGVuIE9zY3VybykKICAgICAgICBiYXJy
:::YV9ob2xkPScjZmZmZmZmJyksCiAgICAnQ2xhcm8nOiBkaWN0KAogICAgICAgIGZv
:::bmRvPScjZjJmM2Y1JywgY2FtcG89JyNmZmZmZmYnLCBjYW1wb19ib3JkZT0nI2M0
:::YzhjZCcsCiAgICAgICAgdGV4dG89JyMyNDI3MmEnLCB0ZXh0bzI9JyM2YTcwNzYn
:::LAogICAgICAgIGJvdG9uPScjZTNlNWU4JywgYm90b25fYWN0PScjZDJkNWRhJywg
:::Ym90b25fdHh0PScjMjQyNzJhJywKICAgICAgICBsb2c9JyNmZmZmZmYnLCBsb2df
:::dHh0PScjMmIyZTMxJywgYWNlbnRvPScjMWE2NmQ2JywKICAgICAgICBvaz0nIzFl
:::N2UzNCcsIGVycm9yPScjYzYyODI4JywgYXZpc289JyM5YTY3MDAnLCB0cm91Z2g9
:::JyNkZmUxZTQnLAogICAgICAgIHBsYWNlaG9sZGVyPScjOWFhMGE2JywgcGFuZWw9
:::JyNlM2U1ZTgnLCBzZWxlY2Npb249JyNiY2QyZjAnLAogICAgICAgIGNpbnRhPU5v
:::bmUsIG1vbm89RmFsc2UsCiAgICAgICAgIyB2Mi4yOTogYmFycmEgZGVsIMKrbWFu
:::dGVuZXIgY2xpYyAzIHPCuyAobmVncm8gZW4gQ2xhcm8pCiAgICAgICAgYmFycmFf
:::aG9sZD0nIzAwMDAwMCcpLAogICAgIyB2Mi4yNjogcGFsZXRhIENSVC9QUzEgZGUg
:::VGhlU3dvcmRMYXVuY2hlcgogICAgIyAoY3VyaWZlb3NwcC5naXRodWIuaW8vVGhl
:::U3dvcmRMYXVuY2hlcik6IG5lZ3JvIHB1cm8sIHBhbmVsZXMgY2FzaQogICAgIyBu
:::ZWdyb3MsIGFjZW50byByb2pvIHkgdGlwb2dyYWZpYSBtb25vZXNwYWNpYWRhLiBF
:::biBsYSB2Mi4yNyBsb3MKICAgICMgZ3Jpc2VzIHNlIEFDTEFSQVJPTiAodGV4dG8y
:::ICNhYWFhYWEgLT4gI2M5YzljOSwgbG9nICNiYmJiYmIgLT4KICAgICMgI2QyZDJk
:::MiwgcGxhY2Vob2xkZXIgIzY2NjY2NiAtPiAjOTk5OTk5LCBib3JkZXMgIzJhMmEy
:::YSAtPgogICAgIyAjMzgzODM4KSBwYXJhIHF1ZSBzZSBsZWFuIGJpZW4gc29icmUg
:::ZWwgZm9uZG8gbmVncm8uCiAgICAnQWxhbnMgVG91Y2gnOiBkaWN0KAogICAgICAg
:::IGZvbmRvPScjMDAwMDAwJywgY2FtcG89JyMwODA4MDgnLCBjYW1wb19ib3JkZT0n
:::I2NjMzM0NCcsCiAgICAgICAgdGV4dG89JyNmMGYwZjAnLCB0ZXh0bzI9JyNjOWM5
:::YzknLAogICAgICAgIGJvdG9uPScjMWExYTFhJywgYm90b25fYWN0PScjMzMzMzMz
:::JywgYm90b25fdHh0PScjZjBmMGYwJywKICAgICAgICBsb2c9JyMwYTBhMGEnLCBs
:::b2dfdHh0PScjZDJkMmQyJywgYWNlbnRvPScjY2MzMzQ0JywKICAgICAgICBvaz0n
:::IzhmZDY5NCcsIGVycm9yPScjZTA1NTY2JywgYXZpc289JyNlMGMyNWMnLCB0cm91
:::Z2g9JyMwZDBkMGQnLAogICAgICAgIHBsYWNlaG9sZGVyPScjOTk5OTk5JywgcGFu
:::ZWw9JyMwZDBkMGQnLCBzZWxlY2Npb249JyNjYzMzNDQnLAogICAgICAgIGNpbnRh
:::PScjY2MzMzQ0JywgbW9ubz1UcnVlLAogICAgICAgICMgdjIuMjk6IGNvbnRvcm5v
:::cyBST0pPUyAoYm90b25lcyB5IG1hcmNvcyBkZSBsb3MgZ3J1cG9zKSB5IGJhcnJh
:::CiAgICAgICAgIyBkZWwgwqttYW50ZW5lciBjbGljIDMgc8K7LCB0b2RvIGVuIGVs
:::IHJvam8gZGVsIHRlbWEKICAgICAgICBjb250b3Jubz0nI2NjMzM0NCcsIGJhcnJh
:::X2hvbGQ9JyNjYzMzNDQnKSwKfQoKUExBQ0VIT0xERVJfVVJMID0gJ2h0dHBzOi8v
:::d3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9Li4uJwpQTEFDRUhPTERFUl9CVVNRID0g
:::KCdFc2NyaWJlIGVsIG5vbWJyZSBkZSB1bmEgY2FuY2nDs24sIGFydGlzdGEgbyAn
:::CiAgICAgICAgICAgICAgICAgICAgJ8OhbGJ1bS4uLicpCgpGVUVOVEVfVUkgPSAo
:::J1NlZ29lIFVJJywgOSkKRlVFTlRFX0JUTiA9ICgnU2Vnb2UgVUknLCAxMCkKRlVF
:::TlRFX0JUTl9HID0gKCdTZWdvZSBVSScsIDExKQpGVUVOVEVfTE9HID0gKCdDb25z
:::b2xhcycsIDEwKQoKCmlmIFRLX09LOgoKICAgIGNsYXNzIEFwcCh0ay5Uayk6CiAg
:::ICAgICAgIiIiVmVudGFuYSBwcmluY2lwYWwgKGRpc2XDsW8gZXNwZWpvIGRlbCBt
:::b2NrdXA6IGdydXBvcyBvc2N1cm9zKS4iIiIKCiAgICAgICAgIyAtLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY29uc3RydWNj
:::acOzbgogICAgICAgIGRlZiBfX2luaXRfXyhzZWxmKToKICAgICAgICAgICAgaWYg
:::Z2V0YXR0cihzeXMsICdmcm96ZW4nLCBGYWxzZSk6CiAgICAgICAgICAgICAgICBw
:::YXNzCiAgICAgICAgICAgIHN1cGVyKCkuX19pbml0X18oKQogICAgICAgICAgICBz
:::ZWxmLnRpdGxlKCdNdXNpa0FMQU4nKQogICAgICAgICAgICBzZWxmLmdlb21ldHJ5
:::KCc4NjB4OTIwJykKICAgICAgICAgICAgc2VsZi5taW5zaXplKDcwMCwgNzkwKQog
:::ICAgICAgICAgICBzZWxmLmNvbGEgPSBxdWV1ZS5RdWV1ZSgpCiAgICAgICAgICAg
:::IHNlbGYuX29jdXBhZG8gPSBGYWxzZQogICAgICAgICAgICBzZWxmLl9lbl9wbGFj
:::ZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgc2VsZi5fdGVtYV9hY3R1YWwgPSBB
:::SlVTVEVTLmdldCgndGVtYScsICdBbGFucyBUb3VjaCcpCiAgICAgICAgICAgIGlm
:::IHNlbGYuX3RlbWFfYWN0dWFsIG5vdCBpbiBURU1BUzoKICAgICAgICAgICAgICAg
:::IHNlbGYuX3RlbWFfYWN0dWFsID0gJ0FsYW5zIFRvdWNoJwogICAgICAgICAgICAj
:::IHYyLjI2OiByZXN1bHRhZG9zIGRlIGxhIGJ1c3F1ZWRhIHkgZmFtaWxpYSBtb25v
:::ZXNwYWNpYWRhCiAgICAgICAgICAgICMgcGFyYSBlbCB0ZW1hIMKrQWxhbnMgVG91
:::Y2jCuwogICAgICAgICAgICBzZWxmLl9yZXN1bHRhZG9zX2J1c3EgPSBbXQogICAg
:::ICAgICAgICAjIHYyLjI4OiBtYW50ZW5lciBlbCBjbGljIGl6cXVpZXJkbyAzIHMg
:::c29icmUgdW4gcmVzdWx0YWRvCiAgICAgICAgICAgICMgYWJyZSBzdSBVUkwgZW4g
:::ZWwgbmF2ZWdhZG9yIHByZWRldGVybWluYWRvCiAgICAgICAgICAgIHNlbGYuX2hv
:::bGRfYWZ0ZXIgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0g
:::RmFsc2UKICAgICAgICAgICAgc2VsZi5faG9sZF9paWQgPSBOb25lCiAgICAgICAg
:::ICAgIHNlbGYuX2hvbGRfdXJsID0gJycKICAgICAgICAgICAgc2VsZi5faG9sZF90
:::aXR1bG8gPSAnJwogICAgICAgICAgICAjIHYyLjI5OiBiYXJyYSBkZSBwcm9ncmVz
:::byBzb2JyZSBsYSBmaWxhIHB1bHNhZGEgKG5lZ3JvIGVuCiAgICAgICAgICAgICMg
:::Q2xhcm8sIGJsYW5jbyBlbiBPc2N1cm8sIHJvam8gZW4gQWxhbnMgVG91Y2gpCiAg
:::ICAgICAgICAgIHNlbGYuX2hvbGRfYmFyID0gTm9uZQogICAgICAgICAgICBzZWxm
:::Ll9ob2xkX21zID0gMAogICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93ID0gTm9u
:::ZQogICAgICAgICAgICBzZWxmLl9ob2xkX2luaSA9IDAuMAogICAgICAgICAgICBz
:::ZWxmLl9ob2xkX3F1ZWRhbl91bHQgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2Zh
:::bWlsaWFfbW9ub19mYW0gPSBzZWxmLl9mYW1pbGlhX21vbm8oKQoKICAgICAgICAg
:::ICAgc2VsZi5fZXN0aWxvID0gdHRrLlN0eWxlKHNlbGYpCiAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgIHNlbGYuX2VzdGlsby50aGVtZV91c2UoJ2NsYW0n
:::KQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAg
:::cGFzcwoKICAgICAgICAgICAgc2VsZi5fY29uc3RydWlyKCkKICAgICAgICAgICAg
:::c2VsZi5fYXBsaWNhcl90ZW1hKCkKICAgICAgICAgICAgc2VsZi5fY29uZWN0YXJf
:::ZXZlbnRvcygpCiAgICAgICAgICAgIFJFR0lTVFJPLmxvZyA9IGxhbWJkYSBtLCB0
:::PSdhdmlzbyc6IHNlbGYuY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKICAgICAgICAg
:::ICAgc2VsZi5hZnRlcig4MCwgc2VsZi5fYm9tYmVhcl9jb2xhKQogICAgICAgICAg
:::ICBzZWxmLmFmdGVyKDE1MCwgc2VsZi5fYXJyYW5xdWUpCgogICAgICAgICMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGZ1ZW50
:::ZXMgKHYyLjI2KQogICAgICAgIGRlZiBfZmFtaWxpYV9tb25vKHNlbGYpOgogICAg
:::ICAgICAgICAiIiJGYW1pbGlhIG1vbm9lc3BhY2lhZGEgZGlzcG9uaWJsZSBwYXJh
:::IGVsIHRlbWEgQWxhbnMgVG91Y2guCiAgICAgICAgICAgIEVuIFdpbmRvd3Mgc2Vy
:::YSBDb25zb2xhczsgZW4gTGludXgsIGxhIG1lam9yIGluc3RhbGFkYS4iIiIKICAg
:::ICAgICAgICAgaW1wb3J0IHRraW50ZXIuZm9udCBhcyB0a2ZvbnQKICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgZmFtcyA9IHNldCh0a2ZvbnQuZmFtaWxp
:::ZXMoc2VsZikpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgICAgICByZXR1cm4gJ0NvdXJpZXIgTmV3JwogICAgICAgICAgICBmb3IgZiBp
:::biAoJ0NvbnNvbGFzJywgJ1NoYXJlIFRlY2ggTW9ubycsICdKZXRCcmFpbnMgTW9u
:::bycsCiAgICAgICAgICAgICAgICAgICAgICAnQ2FzY2FkaWEgTW9ubycsICdDYXNj
:::YWRpYSBDb2RlJywgJ01lbmxvJywKICAgICAgICAgICAgICAgICAgICAgICdEZWph
:::VnUgU2FucyBNb25vJywgJ0xpYmVyYXRpb24gTW9ubycsCiAgICAgICAgICAgICAg
:::ICAgICAgICAnTm90byBTYW5zIE1vbm8nLCAnQ291cmllciBOZXcnKToKICAgICAg
:::ICAgICAgICAgIGlmIGYgaW4gZmFtczoKICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4gZgogICAgICAgICAgICByZXR1cm4gJ0NvdXJpZXIgTmV3JwoKICAgICAgICBk
:::ZWYgX2Z1KHNlbGYsIHJvbD0ndWknKToKICAgICAgICAgICAgIiIiRnVlbnRlIGRl
:::bCB0ZW1hIGFjdHVhbDogbW9ub2VzcGFjaWFkYSBlbiBBbGFucyBUb3VjaCAoY29t
:::bwogICAgICAgICAgICBsYSB3ZWIgZGUgVGhlU3dvcmRMYXVuY2hlcikgeSBTZWdv
:::ZSBVSSBlbiBDbGFyby9Pc2N1cm8uIiIiCiAgICAgICAgICAgIGlmIFRFTUFTW3Nl
:::bGYuX3RlbWFfYWN0dWFsXS5nZXQoJ21vbm8nKToKICAgICAgICAgICAgICAgIGZh
:::bSA9IGdldGF0dHIoc2VsZiwgJ19mYW1pbGlhX21vbm9fZmFtJywgJ0NvbnNvbGFz
:::JykKICAgICAgICAgICAgICAgIHRhbSA9IHsndWknOiA5LCAnYnRuJzogMTAsICdi
:::dG5fZyc6IDExLAogICAgICAgICAgICAgICAgICAgICAgICdsb2cnOiAxMH0uZ2V0
:::KHJvbCwgOSkKICAgICAgICAgICAgICAgIHJldHVybiAoZmFtLCB0YW0pCiAgICAg
:::ICAgICAgIHJldHVybiB7J3VpJzogRlVFTlRFX1VJLCAnYnRuJzogRlVFTlRFX0JU
:::TiwKICAgICAgICAgICAgICAgICAgICAnYnRuX2cnOiBGVUVOVEVfQlROX0csICds
:::b2cnOiBGVUVOVEVfTE9HfS5nZXQocm9sLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBGVUVO
:::VEVfVUkpCgogICAgICAgIGRlZiBfZGVzY2VuZGllbnRlcyhzZWxmLCB3KToKICAg
:::ICAgICAgICAgb3V0ID0gW10KICAgICAgICAgICAgZm9yIGMgaW4gdy53aW5mb19j
:::aGlsZHJlbigpOgogICAgICAgICAgICAgICAgb3V0LmFwcGVuZChjKQogICAgICAg
:::ICAgICAgICAgb3V0LmV4dGVuZChzZWxmLl9kZXNjZW5kaWVudGVzKGMpKQogICAg
:::ICAgICAgICByZXR1cm4gb3V0CgogICAgICAgIGRlZiBfcmVnaXN0cmFyX2Z1ZW50
:::ZXMoc2VsZiwgcmFpej1Ob25lKToKICAgICAgICAgICAgIiIiSW52ZW50YXJpbyBk
:::ZSBsb3Mgd2lkZ2V0cyBxdWUgbGxldmFuIGZ1ZW50ZSwgcGFyYSBwb2RlcgogICAg
:::ICAgICAgICBjYW1iaWFyIGxhIHRpcG9ncmFmaWEgYWwgY2FtYmlhciBkZSB0ZW1h
:::IChBbGFucyBUb3VjaCB1c2EKICAgICAgICAgICAgbW9ub2VzcGFjaWFkYSkuIEVs
:::IHJvbCBzZSBkZWR1Y2UgZGVsIHRhbWHDsW8gY29uIGVsIHF1ZSBzZQogICAgICAg
:::ICAgICBjcmVhcm9uICg5PXVpLCAxMD1idG4sIDExPWJ0bl9nKSB5IGRlbCB0aXBv
:::IChUZXh0PWxvZykuIExvcwogICAgICAgICAgICBjb21ib2JveCB0dGsgdmFuIGFw
:::YXJ0ZSwgcmVnaXN0cmFkb3MgYSBtYW5vLiIiIgogICAgICAgICAgICBsaXN0YSA9
:::IGdldGF0dHIoc2VsZiwgJ19yZWdfZicsIE5vbmUpCiAgICAgICAgICAgIGlmIGxp
:::c3RhIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsaXN0YSA9IHNlbGYuX3JlZ19m
:::ID0gW10KICAgICAgICAgICAgZm9yIHcgaW4gc2VsZi5fZGVzY2VuZGllbnRlcyhy
:::YWl6IG9yIHNlbGYpOgogICAgICAgICAgICAgICAgY2xzID0gdy53aW5mb19jbGFz
:::cygpCiAgICAgICAgICAgICAgICBpZiBjbHMgaW4gKCdUQ29tYm9ib3gnLCAnVHJl
:::ZXZpZXcnLCAnU2Nyb2xsYmFyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J1Byb2dyZXNzYmFyJyk6CiAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBmID0gdy5jZ2V0
:::KCdmb250JykKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIHRhbSA9IE5v
:::bmUKICAgICAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UoZiwgKHR1cGxlLCBsaXN0
:::KSk6CiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAg
:::ICAgICB0YW0gPSBpbnQoZlsxXSkKICAgICAgICAgICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBOb25lCiAg
:::ICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIG0gPSByZS5t
:::YXRjaChyJyg/Olx7W159XSpcfXxcUyspKD86XHMrXFMrKSpccysoLT9cZCspJCcs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0cihmKS5zdHJpcCgp
:::KQogICAgICAgICAgICAgICAgICAgIGlmIG06CiAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRhbSA9IGludChtLmdyb3VwKDEpKQogICAgICAgICAgICAgICAgaWYgdGFt
:::IGlzIE5vbmU6CiAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAg
:::ICAgICAgIGlmIGNscyA9PSAnVGV4dCc6CiAgICAgICAgICAgICAgICAgICAgcm9s
:::ID0gJ2xvZycKICAgICAgICAgICAgICAgIGVsaWYgdGFtID49IDExOgogICAgICAg
:::ICAgICAgICAgICAgIHJvbCA9ICdidG5fZycKICAgICAgICAgICAgICAgIGVsaWYg
:::dGFtIDw9IDk6CiAgICAgICAgICAgICAgICAgICAgcm9sID0gJ3VpJwogICAgICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICByb2wgPSAnYnRuJwog
:::ICAgICAgICAgICAgICAgbGlzdGEuYXBwZW5kKCh3LCByb2wpKQoKICAgICAgICBk
:::ZWYgX2NvbnN0cnVpcihzZWxmKToKICAgICAgICAgICAgc2VsZi5fd2cgPSB7fSAg
:::ICAgICAgICMgcmVmZXJlbmNpYXMgcGFyYSBlbCB0ZW1hCiAgICAgICAgICAgIHNl
:::bGYuX2J0bnMgPSBbXSAgICAgICAjIGJvdG9uZXMgcGxhbm9zIChwYXJhIGhvdmVy
:::L3RlbWEpCiAgICAgICAgICAgIHNlbGYuX3JlZ19mID0gW10gICAgICAjIHdpZGdl
:::dHMgY29uIGZ1ZW50ZSAocGFyYSBjYW1iaWFyIHRlbWEpCiAgICAgICAgICAgICMg
:::djIuMjk6IGNvbnRvcm5vIHBvciBkZWZlY3RvIGRlbCBzaXN0ZW1hIHBhcmEgbG9z
:::IGJvdG9uZXMKICAgICAgICAgICAgIyAoZW4gWDExIGVzIHVuIGFuaWxsbyBjbGFy
:::byAjZDlkOWQ5KTsgQWxhbnMgVG91Y2ggbG8gY2FtYmlhIGEKICAgICAgICAgICAg
:::IyByb2pvIHkgbG9zIG90cm9zIHRlbWFzIGxvIFJFU1RBVVJBTiBhIGVzdG9zIHZh
:::bG9yZXMKICAgICAgICAgICAgc2VsZi5fYnRuX2h0X2Jhc2UgPSBOb25lCiAgICAg
:::ICAgICAgIHNlbGYuX2J0bl9oYl9iYXNlID0gTm9uZQogICAgICAgICAgICBtYXJj
:::byA9IHRrLkZyYW1lKHNlbGYpCiAgICAgICAgICAgIG1hcmNvLnBhY2soZmlsbD0n
:::Ym90aCcsIGV4cGFuZD1UcnVlLCBwYWR4PTEwLCBwYWR5PTgpCiAgICAgICAgICAg
:::IHNlbGYuX3dnWydtYXJjbyddID0gbWFyY28KICAgICAgICAgICAgbWFyY28uY29s
:::dW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQoKICAgICAgICAgICAgIyAtLS0gZmls
:::YSBUZW1hIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLQogICAgICAgICAgICBmMCA9IHRrLkZyYW1lKG1hcmNvKQogICAgICAg
:::ICAgICBmMC5ncmlkKHJvdz0xLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9
:::KDAsIDYpKQogICAgICAgICAgICBzZWxmLl93Z1snZjAnXSA9IGYwCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydsYmxfdGVtYSddID0gdGsuTGFiZWwoZjAsIHRleHQ9J1Rl
:::bWE6JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBmb250PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBzZWxmLl93Z1snbGJs
:::X3RlbWEnXS5wYWNrKHNpZGU9J2xlZnQnKQogICAgICAgICAgICBzZWxmLmNtYl90
:::ZW1hID0gdHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAgZjAsIHZhbHVlcz1s
:::aXN0KFRFTUFTKSwgc3RhdGU9J3JlYWRvbmx5Jywgd2lkdGg9MTMsCiAgICAgICAg
:::ICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLCBzdHlsZT0nZ3guVENvbWJvYm94
:::JykKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5zZXQoc2VsZi5fdGVtYV9hY3R1
:::YWwpCiAgICAgICAgICAgIHNlbGYuY21iX3RlbWEucGFjayhzaWRlPSdsZWZ0Jywg
:::cGFkeD0oOCwgMCksIGlwYWR5PTIpCiAgICAgICAgICAgICMgdjIuMjU6IGJvdMOz
:::biBPcGNpb25lcyAoY2FycGV0YSwgYWN0dWFsaXphci9yZXBhcmFyLAogICAgICAg
:::ICAgICAjIGRlc2luc3RhbGFyKS4gSWd1YWwgZW4gV2luZG93cyB5IExpbnV4ICht
:::aXNtYSBhcHApLgogICAgICAgICAgICBzZWxmLmJ0bl9vcGNpb25lcyA9IHNlbGYu
:::X2JvdG9uKGYwLCAnT3BjaW9uZXMnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHNlbGYuX2FicmlyX29wY2lvbmVzKQogICAgICAg
:::ICAgICBzZWxmLmJ0bl9vcGNpb25lcy5wYWNrKHNpZGU9J3JpZ2h0JywgaXBhZHk9
:::MykKICAgICAgICAgICAgIyB2Mi4yNzogY29sYXBzYXIgLyB2b2x2ZXIgYSBtb3N0
:::cmFyIGVsIGJ1c2NhZG9yIGRlIGNhbmNpb25lcwogICAgICAgICAgICBzZWxmLmJ0
:::bl9idXNxX3RvZ2dsZSA9IHNlbGYuX2JvdG9uKGYwLCAnT2N1bHRhciBidXNjYWRv
:::cicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgc2VsZi5fYWx0ZXJuYXJfYnVzY2Fkb3IpCiAgICAgICAgICAgIHNlbGYuYnRu
:::X2J1c3FfdG9nZ2xlLnBhY2soc2lkZT0ncmlnaHQnLCBwYWR4PSgwLCA4KSwgaXBh
:::ZHk9MykKICAgICAgICAgICAgIyB2Mi4yNjogY2ludGEgcm9qYSBzdXBlcmlvciwg
:::aW1pdGEgZWwgYm9yZGUgZGVsIG5hdmJhciBkZQogICAgICAgICAgICAjIFRoZVN3
:::b3JkTGF1bmNoZXI7IHNvbG8gc2UgdmUgZW4gZWwgdGVtYSDCq0FsYW5zIFRvdWNo
:::wrsuCiAgICAgICAgICAgICMgdjIuMjc6IGZpbGEgcHJvcGlhIGRlbCBncmlkIChm
:::aWxhIDApLCBvY3VwYSBUT0RPIGVsIGFuY2hvCiAgICAgICAgICAgICMgZGUgbGEg
:::dmVudGFuYSwgY29tbyBlbCBib3JkZXItYm90dG9tIGRlIGxhIHdlYgogICAgICAg
:::ICAgICBzZWxmLmNpbnRhID0gdGsuRnJhbWUobWFyY28sIGhlaWdodD0yLCBiZD0w
:::LCBoaWdobGlnaHR0aGlja25lc3M9MCkKICAgICAgICAgICAgc2VsZi5jaW50YS5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycpCiAgICAgICAgICAgIHNl
:::bGYuX3dnWydjaW50YSddID0gc2VsZi5jaW50YQoKICAgICAgICAgICAgIyAtLS0g
:::Z3J1cG86IFVSTCBkZSBZb3VUdWJlIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLQogICAgICAgICAgICBndSA9IHRrLkxhYmVsRnJhbWUobWFyY28s
:::IHRleHQ9J1VSTCBkZSBZb3VUdWJlJywgZm9udD1GVUVOVEVfVUksCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAg
:::ICAgICAgICAgZ3UuZ3JpZChyb3c9MiwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBw
:::YWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydndSddID0gZ3UKICAgICAgICAg
:::ICAgZ3UuY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBz
:::ZWxmLmVudF91cmwgPSB0ay5FbnRyeShndSwgZm9udD1GVUVOVEVfVUksIHJlbGll
:::Zj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGhp
:::Z2hsaWdodHRoaWNrbmVzcz0xKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZ3Jp
:::ZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9OCwgaXBhZHk9NSkKICAgICAgICAg
:::ICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICAjIHYyLjEy
:::OiBib3RvbiBQZWdhciAocGVnYSBlbCBlbmxhY2UgZGVsIHBvcnRhcGFwZWxlcykg
:::KyBYCiAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyID0gc2VsZi5fYm90b24oZ3Us
:::ICdQZWdhcicsIHNlbGYuX3BlZ2FyX3VybCkKICAgICAgICAgICAgc2VsZi5idG5f
:::cGVnYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nZScsIHBhZHg9KDAs
:::IDQpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAg
:::ICAgICAgICAgIHNlbGYuYnRuX3ggPSBzZWxmLl9ib3RvbihndSwgJ1gnLCBzZWxm
:::Ll9saW1waWFyX3VybCwgd2lkdGg9MykKICAgICAgICAgICAgc2VsZi5idG5feC5n
:::cmlkKHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oMCwgOCksIGlw
:::YWR5PTMpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogQnVzY2FyIGNhbmNpb25l
:::cyBlbiBZb3VUdWJlIE11c2ljICh2Mi4yNi8yNykgLS0tLS0tCiAgICAgICAgICAg
:::ICMgQnVzY2EgcG9yIG5vbWJyZSBlbiBtdXNpYy55b3V0dWJlLmNvbSAoZmlsdHJv
:::IG9maWNpYWwgZGUKICAgICAgICAgICAgIyBDQU5DSU9ORVM7IHNpIG5vLCByZWlu
:::dGVudGEgZW4gWW91VHViZSksIHNpbiBwZWdhciBVUkwgbmkKICAgICAgICAgICAg
:::IyBhYnJpciBlbCBuYXZlZ2Fkb3IuIFJlc3VsdGFkb3MgZW4gdGFibGE7IHNlIGVs
:::aWdlbiB1bmEgbwogICAgICAgICAgICAjIHZhcmlhcyAoQ3RybCtjbGljKSB5IHNl
:::IGRlc2NhcmdhbiBlbiBjb2xhLiBFbCBncnVwbyBzZQogICAgICAgICAgICAjIHB1
:::ZWRlIGNvbGFwc2FyIGNvbiDCq09jdWx0YXIgYnVzY2Fkb3LCuyAodjIuMjcpLgog
:::ICAgICAgICAgICBnYiA9IHRrLkxhYmVsRnJhbWUoCiAgICAgICAgICAgICAgICBt
:::YXJjbywKICAgICAgICAgICAgICAgIHRleHQ9J0J1c2NhciBjYW5jaW9uZXMgZW4g
:::WW91VHViZSBNdXNpYycsCiAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1
:::aScpLCByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ2IuZ3JpZChy
:::b3c9MywgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAg
:::IHNlbGYuX3dnWydnYiddID0gZ2IKICAgICAgICAgICAgZ2IuY29sdW1uY29uZmln
:::dXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBmYnUgPSB0ay5GcmFtZShnYikK
:::ICAgICAgICAgICAgZmJ1LmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5zcGFu
:::PTIsIHN0aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgIHBh
:::ZHk9KDgsIDQpKQogICAgICAgICAgICBzZWxmLl93Z1snZmJ1J10gPSBmYnUKICAg
:::ICAgICAgICAgZmJ1LmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAgICAg
:::ICAgICAgc2VsZi5lbnRfYnVzcSA9IHRrLkVudHJ5KGZidSwgZm9udD1zZWxmLl9m
:::dSgndWknKSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQogICAgICAgICAgICBz
:::ZWxmLmVudF9idXNxLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3Jywg
:::aXBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IFRydWUKICAg
:::ICAgICAgICAgc2VsZi5fcG9uZXJfcGhfYnVzcSgpCiAgICAgICAgICAgIHNlbGYu
:::YnRuX2J1c2NhciA9IHNlbGYuX2JvdG9uKGZidSwgJ0J1c2NhcicsIHNlbGYuX2Fj
:::Y2lvbl9idXNjYXIpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c2Nhci5ncmlkKHJv
:::dz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywgcGFkeD0oNiwgMCksCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAgIHNl
:::bGYuYnRuX2J1c3FfeCA9IHNlbGYuX2JvdG9uKGZidSwgJ1gnLCBzZWxmLl9saW1w
:::aWFyX2J1c3EsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHdpZHRoPTMpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c3FfeC5ncmlkKHJv
:::dz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oNCwgMCksCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAgIGZy
:::ZXMgPSB0ay5GcmFtZShnYikKICAgICAgICAgICAgZnJlcy5ncmlkKHJvdz0xLCBj
:::b2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J25zZXcnLCBwYWR4PTgsCiAg
:::ICAgICAgICAgICAgICAgICAgICBwYWR5PSgwLCA0KSkKICAgICAgICAgICAgc2Vs
:::Zi5fd2dbJ2ZyZXMnXSA9IGZyZXMKICAgICAgICAgICAgZnJlcy5jb2x1bW5jb25m
:::aWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZyZXMucm93Y29uZmlndXJl
:::KDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLnRydl9idXNxID0gdHRrLlRy
:::ZWV2aWV3KAogICAgICAgICAgICAgICAgZnJlcywgY29sdW1ucz0oJ3RpdHVsbycs
:::ICdjYW5hbCcsICdkdXJhY2lvbicpLAogICAgICAgICAgICAgICAgc2hvdz0naGVh
:::ZGluZ3MnLCBoZWlnaHQ9NSwgc2VsZWN0bW9kZT0nZXh0ZW5kZWQnLAogICAgICAg
:::ICAgICAgICAgc3R5bGU9J1Jlc3VsdGFkb3MuVHJlZXZpZXcnKQogICAgICAgICAg
:::ICBzZWxmLnRydl9idXNxLmhlYWRpbmcoJ3RpdHVsbycsIHRleHQ9J0NhbmNpw7Nu
:::JykKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5oZWFkaW5nKCdjYW5hbCcsIHRl
:::eHQ9J0NhbmFsJykKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5oZWFkaW5nKCdk
:::dXJhY2lvbicsIHRleHQ9J0R1ci4nKQogICAgICAgICAgICBzZWxmLnRydl9idXNx
:::LmNvbHVtbigndGl0dWxvJywgd2lkdGg9MzgwLCBhbmNob3I9J3cnKQogICAgICAg
:::ICAgICBzZWxmLnRydl9idXNxLmNvbHVtbignY2FuYWwnLCB3aWR0aD0xNTAsIGFu
:::Y2hvcj0ndycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0cmV0
:::Y2g9RmFsc2UpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29sdW1uKCdkdXJh
:::Y2lvbicsIHdpZHRoPTYyLCBhbmNob3I9J2NlbnRlcicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHN0cmV0Y2g9RmFsc2UpCiAgICAgICAgICAgIHNl
:::bGYudHJ2X2J1c3EuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nbnNldycp
:::CiAgICAgICAgICAgIHNiID0gdHRrLlNjcm9sbGJhcihmcmVzLCBvcmllbnQ9J3Zl
:::cnRpY2FsJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbW1hbmQ9
:::c2VsZi50cnZfYnVzcS55dmlldywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHN0eWxlPSdneC5WZXJ0aWNhbC5UU2Nyb2xsYmFyJykKICAgICAgICAgICAg
:::c2IuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nbnMnKQogICAgICAgICAg
:::ICBzZWxmLnRydl9idXNxLmNvbmZpZ3VyZSh5c2Nyb2xsY29tbWFuZD1zYi5zZXQp
:::CiAgICAgICAgICAgIGZhY2MgPSB0ay5GcmFtZShnYikKICAgICAgICAgICAgZmFj
:::Yy5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J2V3
:::JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgICAgcGFkeT0oMCwgNikpCiAg
:::ICAgICAgICAgIHNlbGYuX3dnWydmYWNjJ10gPSBmYWNjCiAgICAgICAgICAgIHNl
:::bGYuYnRuX2Rlc2Nfc2VsID0gc2VsZi5fYm90b24oZmFjYywgJ0Rlc2NhcmdhciBz
:::ZWxlY2Npb25hZGFzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLl9hY2Npb25fZGVzY19zZWxlY2Npb24pCiAgICAgICAg
:::ICAgIHNlbGYuYnRuX2Rlc2Nfc2VsLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlj
:::a3k9J3cnLCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl91c2FyX3JlcyA9
:::IHNlbGYuX2JvdG9uKGZhY2MsICdQb25lciBlbiBsYSBVUkwnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FjY2lvbl91
:::c2FyX3Jlc3VsdGFkbykKICAgICAgICAgICAgc2VsZi5idG5fdXNhcl9yZXMuZ3Jp
:::ZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0ndycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAgICAg
:::ICAgIHNlbGYubGJsX2J1c3EgPSB0ay5MYWJlbCgKICAgICAgICAgICAgICAgIGZh
:::Y2MsIHRleHQ9J0N0cmwrY2xpYzogZWxlZ2lyIHZhcmlhcyDCtyBkb2JsZSBjbGlj
:::OiAnCiAgICAgICAgICAgICAgICAndmVybGEgZW4gbGEgVVJMJywgZm9udD1zZWxm
:::Ll9mdSgndWknKSwgYW5jaG9yPSdlJykKICAgICAgICAgICAgc2VsZi5sYmxfYnVz
:::cS5ncmlkKHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oOCwgMCkp
:::CgogICAgICAgICAgICAjIC0tLSBncnVwbzogRm9ybWF0byB5IGNhbGlkYWQgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGdmID0g
:::dGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRm9ybWF0byB5IGNhbGlkYWQnLCBm
:::b250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJl
:::bGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBnZi5ncmlkKHJvdz00LCBj
:::b2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5f
:::d2dbJ2dmJ10gPSBnZgogICAgICAgICAgICBnZi5jb2x1bW5jb25maWd1cmUoMSwg
:::d2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfZm10J10gPSB0ay5M
:::YWJlbChnZiwgdGV4dD0nRm9ybWF0bzonLCBmb250PUZVRU5URV9VSSkKICAgICAg
:::ICAgICAgc2VsZi5fd2dbJ2xibF9mbXQnXS5ncmlkKHJvdz0wLCBjb2x1bW49MCwg
:::c3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuY21i
:::X2Zvcm1hdG8gPSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAgICAgICBnZiwgdmFs
:::dWVzPVtmWyd0ZXh0byddIGZvciBmIGluIEZPUk1BVE9TLnZhbHVlcygpXSwKICAg
:::ICAgICAgICAgICAgIHN0YXRlPSdyZWFkb25seScsIGZvbnQ9RlVFTlRFX1VJLCBz
:::dHlsZT0nZ3guVENvbWJvYm94JykKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0
:::by5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdldycsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9NSwgaXBhZHk9MikK
:::ICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYWwnXSA9IHRrLkxhYmVsKGdmLCB0
:::ZXh0PSdDYWxpZGFkOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBzZWxm
:::Ll93Z1snbGJsX2NhbCddLmdyaWQocm93PTEsIGNvbHVtbj0wLCBzdGlja3k9J3cn
:::LCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZCA9
:::IHR0ay5Db21ib2JveCgKICAgICAgICAgICAgICAgIGdmLCBzdGF0ZT0ncmVhZG9u
:::bHknLCBmb250PUZVRU5URV9VSSwgc3R5bGU9J2d4LlRDb21ib2JveCcpCiAgICAg
:::ICAgICAgIHNlbGYuY21iX2NhbGlkYWQuZ3JpZChyb3c9MSwgY29sdW1uPTEsIHN0
:::aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFk
:::eD04LCBwYWR5PTUsIGlwYWR5PTIpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxf
:::Y2FyJ10gPSB0ay5MYWJlbChnZiwgdGV4dD0nQ2FycGV0YTonLCBmb250PUZVRU5U
:::RV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYXInXS5ncmlkKHJvdz0y
:::LCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAg
:::ICAgIGZjID0gdGsuRnJhbWUoZ2YpCiAgICAgICAgICAgIGZjLmdyaWQocm93PTIs
:::IGNvbHVtbj0xLCBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydmYyddID0gZmMKICAgICAgICAgICAgZmMuY29sdW1uY29u
:::ZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRh
:::ID0gdGsuRW50cnkoZmMsIGZvbnQ9RlVFTlRFX1VJLCByZWxpZWY9J2ZsYXQnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaGlnaGxpZ2h0
:::dGhpY2tuZXNzPTEpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZ3JpZChy
:::b3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBpcGFkeT00KQogICAgICAgICAg
:::ICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgwLCBBSlVTVEVTWydkZXN0aW5vJ10p
:::CiAgICAgICAgICAgIHNlbGYuYnRuX2NhbWJpYXIgPSBzZWxmLl9ib3RvbihmYywg
:::J0NhbWJpYXIuLi4nLCBzZWxmLl9jYW1iaWFyX2NhcnBldGEpCiAgICAgICAgICAg
:::IHNlbGYuYnRuX2NhbWJpYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHBhZHg9KDgs
:::IDApLCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl9hYnJpciA9IHNlbGYu
:::X2JvdG9uKGZjLCAnQWJyaXInLCBzZWxmLl9hYnJpcl9kZXN0aW5vLCB3aWR0aD01
:::KQogICAgICAgICAgICBzZWxmLmJ0bl9hYnJpci5ncmlkKHJvdz0wLCBjb2x1bW49
:::MiwgcGFkeD0oNiwgMCksIGlwYWR5PTMpCgogICAgICAgICAgICBzZWxmLnZhcl9l
:::bWJlYmVyID0gdGsuQm9vbGVhblZhcih2YWx1ZT1ib29sKEFKVVNURVMuZ2V0KCdl
:::bWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAgICBzZWxmLmNoa19lbWJlYmVyID0g
:::dGsuQ2hlY2tidXR0b24oCiAgICAgICAgICAgICAgICBnZiwgdGV4dD0nRW1iZWJl
:::ciBjYXLDoXR1bGEsIGFydGlzdGEgeSDDoWxidW0nLAogICAgICAgICAgICAgICAg
:::dmFyaWFibGU9c2VsZi52YXJfZW1iZWJlciwgZm9udD1GVUVOVEVfVUksIGFuY2hv
:::cj0ndycsCiAgICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQnLCBoaWdobGlnaHR0
:::aGlja25lc3M9MCwgYmQ9MCkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlci5n
:::cmlkKHJvdz0zLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSdldycsIHBhZHg9OCwgcGFkeT0o
:::MiwgNikpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogZXN0aW1hY2nDs24gLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAg
:::ICBnZSA9IHRrLkxhYmVsRnJhbWUobWFyY28sIHRleHQ9J0VzdGltYWNpw7NuJywg
:::Zm9udD1GVUVOVEVfVUksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBy
:::ZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ2UuZ3JpZChyb3c9NSwg
:::Y29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydnZSddID0gZ2UKICAgICAgICAgICAgZ2UuY29sdW1uY29uZmlndXJlKDAs
:::IHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uID0gdGsu
:::TGFiZWwoCiAgICAgICAgICAgICAgICBnZSwgdGV4dD0nSW50cm9kdWNlIHVuYSBV
:::UkwgeSBwdWxzYSBFc3RpbWFyLicsCiAgICAgICAgICAgICAgICBmb250PUZVRU5U
:::RV9VSSwgYW5jaG9yPSd3JykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lv
:::bi5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9NikKICAgICAg
:::ICAgICAgc2VsZi5idG5fZXN0aW1hciA9IHNlbGYuX2JvdG9uKGdlLCAnRXN0aW1h
:::ciB0YW1hbm8nLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc2VsZi5fYWNjaW9uX2VzdGltYXIpCiAgICAgICAgICAgIHNlbGYuYnRu
:::X2VzdGltYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nZScsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIGlwYWR5PTMpCgog
:::ICAgICAgICAgICAjIC0tLSBib3RvbmVzIGdyYW5kZXMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIHNlbGYuYnRu
:::X2Rlc2NhcmdhciA9IHNlbGYuX2JvdG9uKG1hcmNvLCAnRGVzY2FyZ2FyIHkgY29u
:::dmVydGlyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc2VsZi5fYWNjaW9uX2Rlc2NhcmdhciwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgZnVlbnRlPUZVRU5URV9CVE5fRywg
:::YWx0bz0yKQogICAgICAgICAgICBzZWxmLmJ0bl9kZXNjYXJnYXIuZ3JpZChyb3c9
:::NiwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PSg3LCA0KSkKICAgICAgICAg
:::ICAgc2VsZi5idG5fY29tcHJvYmFyID0gc2VsZi5fYm90b24oCiAgICAgICAgICAg
:::ICAgICBtYXJjbywgJ0NvbXByb2JhciBjYWxpZGFkIGRlIGxhIGNhcnBldGEnLAog
:::ICAgICAgICAgICAgICAgc2VsZi5fYWNjaW9uX2NvbXByb2JhciwgZnVlbnRlPUZV
:::RU5URV9CVE4pCiAgICAgICAgICAgIHNlbGYuYnRuX2NvbXByb2Jhci5ncmlkKHJv
:::dz03LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9MykKCiAgICAgICAgICAg
:::ICMgLS0tIGVzdGFkbyArIGJhcnJhIGRlIHByb2dyZXNvIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkbyA9
:::IHRrLkxhYmVsKG1hcmNvLCB0ZXh0PScnLCBmb250PUZVRU5URV9VSSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgYW5jaG9yPSd3JykKICAg
:::ICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmdyaWQocm93PTgsIGNvbHVtbj0wLCBz
:::dGlja3k9J2V3JywgcGFkeT0oNCwgMCkpCiAgICAgICAgICAgIHNlbGYuYmFycmEg
:::PSB0dGsuUHJvZ3Jlc3NiYXIoCiAgICAgICAgICAgICAgICBtYXJjbywgbWF4aW11
:::bT0xMDAsIHN0eWxlPSdneC5Ib3Jpem9udGFsLlRQcm9ncmVzc2JhcicpCiAgICAg
:::ICAgICAgIHNlbGYuYmFycmEuZ3JpZChyb3c9OSwgY29sdW1uPTAsIHN0aWNreT0n
:::ZXcnLCBwYWR5PSgyLCA0KSkKCiAgICAgICAgICAgICMgLS0tIHJlZ2lzdHJvIChs
:::b2cpIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::CiAgICAgICAgICAgIHNlbGYudHh0X2xvZyA9IFNjcm9sbGVkVGV4dChtYXJjbywg
:::Zm9udD1GVUVOVEVfTE9HLCBoZWlnaHQ9MTAsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQnLCBiZD0wLCB3cmFwPSd3
:::b3JkJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0
:::YXRlPSdkaXNhYmxlZCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5ncmlkKHJv
:::dz0xMCwgY29sdW1uPTAsIHN0aWNreT0nbnNldycpCiAgICAgICAgICAgIG1hcmNv
:::LnJvd2NvbmZpZ3VyZSgxMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZvciB0YWcs
:::IGNvbmYgaW4gKAogICAgICAgICAgICAgICAgICAgICgnaW5mbycsIHt9KSwKICAg
:::ICAgICAgICAgICAgICAgICAoJ2dyaXMnLCB7fSksCiAgICAgICAgICAgICAgICAg
:::ICAgKCd0aXR1bG8nLCB7fSksCiAgICAgICAgICAgICAgICAgICAgKCdvaycsIHt9
:::KSwKICAgICAgICAgICAgICAgICAgICAoJ2F2aXNvJywge30pLAogICAgICAgICAg
:::ICAgICAgICAgICgnZXJyb3InLCB7fSkpOgogICAgICAgICAgICAgICAgc2VsZi50
:::eHRfbG9nLnRhZ19jb25maWd1cmUodGFnLCBjb25mKQoKICAgICAgICAgICAgIyBz
:::aW5jcm9uaXphciB2YWxvcmVzIGd1YXJkYWRvcwogICAgICAgICAgICBmbXQgPSBB
:::SlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKQogICAgICAgICAgICBpZiBmbXQg
:::bm90IGluIEZPUk1BVE9TOgogICAgICAgICAgICAgICAgZm10ID0gJ0FBQycKICAg
:::ICAgICAgICAgc2VsZi5jbWJfZm9ybWF0by5zZXQoRk9STUFUT1NbZm10XVsndGV4
:::dG8nXSkKICAgICAgICAgICAgc2VsZi5fcmVjYXJnYXJfY2FsaWRhZGVzKGZtdCwg
:::QUpVU1RFUy5nZXQoJ2NhbGlkYWQnKSkKICAgICAgICAgICAgIyB2Mi4yOTogUVVJ
:::VEFETyBlbCBkZXNwbGVnYWJsZSBkZSBjb29raWVzIChzaSBlbiBhanVzdGVzLmpz
:::b24KICAgICAgICAgICAgIyBxdWVkw7MgdW4gbmF2ZWdhZG9yIGd1YXJkYWRvIGRl
:::IHZlcnNpb25lcyBhbnRlcmlvcmVzLAogICAgICAgICAgICAjIF9hbnRpX2JvdCBs
:::byBzaWd1ZSB1c2FuZG8gZW4gc2lsZW5jaW8pCiAgICAgICAgICAgICMgcmVnaXN0
:::cmFyIGNvbWJvYm94IHR0ayAoZWwgaW52ZW50YXJpbyBkZSBmdWVudGVzIGxvcyBz
:::YWx0YSkKICAgICAgICAgICAgc2VsZi5fcmVnX2YgKz0gWyh3LCAndWknKSBmb3Ig
:::dyBpbgogICAgICAgICAgICAgICAgICAgICAgICAgICAgKHNlbGYuY21iX3RlbWEs
:::IHNlbGYuY21iX2Zvcm1hdG8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5jbWJfY2FsaWRhZCldCiAgICAgICAgICAgICMgdjIuMjY6IGludmVudGFy
:::aW8gZGUgZnVlbnRlcyBkZSBsYSB2ZW50YW5hIHByaW5jaXBhbAogICAgICAgICAg
:::ICBzZWxmLl9yZWdpc3RyYXJfZnVlbnRlcygpCiAgICAgICAgICAgICMgdjIuMjc6
:::IHJlY3VwZXJhciBlbCBlc3RhZG8gZ3VhcmRhZG8gZGVsIGJ1c2NhZG9yCiAgICAg
:::ICAgICAgIHNlbGYuX3Zlcl9idXNjYWRvcihub3QgQUpVU1RFUy5nZXQoJ2J1c2Nh
:::ZG9yX29jdWx0bycsIEZhbHNlKSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGVscGVycyB3aWRnZXRz
:::CiAgICAgICAgZGVmIF9ib3RvbihzZWxmLCBwYWRyZSwgdGV4dG8sIGNtZCwgd2lk
:::dGg9Tm9uZSwgZnVlbnRlPU5vbmUsCiAgICAgICAgICAgICAgICAgICBhbHRvPTEp
:::OgogICAgICAgICAgICBpZiBmdWVudGUgaXMgTm9uZToKICAgICAgICAgICAgICAg
:::IGZ1ZW50ZSA9IHNlbGYuX2Z1KCdidG4nKQogICAgICAgICAgICBiID0gdGsuQnV0
:::dG9uKHBhZHJlLCB0ZXh0PXRleHRvLCBjb21tYW5kPWNtZCwgZm9udD1mdWVudGUs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdmbGF0JywgYmQ9MCwg
:::Y3Vyc29yPSdoYW5kMicsIGhlaWdodD1hbHRvLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGFjdGl2ZWZvcmVncm91bmQ9JyNmZmZmZmYnLCB0YWtlZm9jdXM9MCkK
:::ICAgICAgICAgICAgaWYgd2lkdGg6CiAgICAgICAgICAgICAgICBiLmNvbmZpZ3Vy
:::ZSh3aWR0aD13aWR0aCkKICAgICAgICAgICAgaWYgc2VsZi5fYnRuX2h0X2Jhc2Ug
:::aXMgTm9uZToKICAgICAgICAgICAgICAgIHNlbGYuX2J0bl9odF9iYXNlID0gYi5j
:::Z2V0KCdoaWdobGlnaHR0aGlja25lc3MnKQogICAgICAgICAgICAgICAgc2VsZi5f
:::YnRuX2hiX2Jhc2UgPSBiLmNnZXQoJ2hpZ2hsaWdodGJhY2tncm91bmQnKQogICAg
:::ICAgICAgICBiLmJpbmQoJzxFbnRlcj4nLCBsYW1iZGEgZSwgdz1iOiB3LmNvbmZp
:::Z3VyZSgKICAgICAgICAgICAgICAgIGJnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFs
:::XVsnYm90b25fYWN0J10pKQogICAgICAgICAgICBiLmJpbmQoJzxMZWF2ZT4nLCBs
:::YW1iZGEgZSwgdz1iOiB3LmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPVRF
:::TUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsnYm90b24nXSkpCiAgICAgICAgICAgIHNl
:::bGYuX2J0bnMuYXBwZW5kKGIpCiAgICAgICAgICAgIHJldHVybiBiCgogICAgICAg
:::IGRlZiBfcG9uZXJfcGxhY2Vob2xkZXIoc2VsZik6CiAgICAgICAgICAgIGlmIG5v
:::dCBzZWxmLmVudF91cmwuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9w
:::bGFjZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5p
:::bnNlcnQoMCwgUExBQ0VIT0xERVJfVVJMKQoKICAgICAgICBkZWYgX2xpbXBpYXJf
:::dXJsKHNlbGYpOgogICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdl
:::bmQnKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZm9jdXNfc2V0KCkKCiAgICAg
:::ICAgZGVmIF9wZWdhcl91cmwoc2VsZik6CiAgICAgICAgICAgICIiInYyLjEyOiBw
:::ZWdhIGVuIGVsIGNhbXBvIGxhIFVSTCBjb3BpYWRhIGFsIHBvcnRhcGFwZWxlcy4K
:::ICAgICAgICAgICAgU2kgZWwgcG9ydGFwYXBlbGVzIHRyYWUgdGV4dG8gY29uIHVu
:::IGVubGFjZSBkZW50cm8gKHAuIGVqLgogICAgICAgICAgICAnbWlyYSBlc3RvIGh0
:::dHBzOi8vLi4uJyksIHNlIHF1ZWRhIHNvbG8gY29uIGVsIGVubGFjZS4iIiIKICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdGV4dG8gPSAoc2VsZi5jbGlw
:::Ym9hcmRfZ2V0KCkgb3IgJycpLnN0cmlwKCkKICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHRleHRvID0gJycKICAgICAgICAgICAg
:::aWYgbm90IHRleHRvOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdFbCBwb3J0
:::YXBhcGVsZXMgZXN0w6EgdmFjw61vIG8gbm8gdGllbmUgdGV4dG8uJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgIG0gPSByZS5zZWFyY2gocidodHRwcz86Ly9bXlxzIlwn
:::XSsnLCB0ZXh0bywgcmUuSSkKICAgICAgICAgICAgaWYgbToKICAgICAgICAgICAg
:::ICAgIHRleHRvID0gbS5ncm91cCgwKQogICAgICAgICAgICBzZWxmLmVudF91cmwu
:::ZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF91cmwuaW5zZXJ0
:::KDAsIHRleHRvKQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZh
:::bHNlCiAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCiAg
:::ICAgICAgICAgIHNlbGYuZW50X3VybC5mb2N1c19zZXQoKQoKICAgICAgICBkZWYg
:::X3Jlc2V0X3VybChzZWxmKToKICAgICAgICAgICAgIiIiRGVqYSBlbCBjYW1wbyBk
:::ZSBVUkwgdmFjw61vIGNvbiBzdSBwbGFjZWhvbGRlciAodHJhcyB1biDDqXhpdG8p
:::LiIiIgogICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQog
:::ICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAgICAgICAg
:::ICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICBzZWxmLl9y
:::ZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLSBiw7pzcXVlZGEgKHYyLjI2KQogICAgICAgIGRl
:::ZiBfcG9uZXJfcGhfYnVzcShzZWxmKToKICAgICAgICAgICAgaWYgbm90IHNlbGYu
:::ZW50X2J1c3EuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9waF9idXNx
:::ID0gVHJ1ZQogICAgICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5pbnNlcnQoMCwg
:::UExBQ0VIT0xERVJfQlVTUSkKICAgICAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nh
:::cl9waF9idXNxKCkKCiAgICAgICAgZGVmIF9yZWZyZXNjYXJfcGhfYnVzcShzZWxm
:::KToKICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAg
:::ICAgICAgICBpZiBnZXRhdHRyKHNlbGYsICdfZW5fcGhfYnVzcScsIEZhbHNlKToK
:::ICAgICAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuY29uZmlndXJlKGZnPXRbJ3Bs
:::YWNlaG9sZGVyJ10pCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBz
:::ZWxmLmVudF9idXNxLmNvbmZpZ3VyZShmZz10Wyd0ZXh0byddKQoKICAgICAgICBk
:::ZWYgX2xpbXBpYXJfYnVzcShzZWxmKToKICAgICAgICAgICAgc2VsZi5lbnRfYnVz
:::cS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuX2VuX3BoX2J1c3Eg
:::PSBGYWxzZQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGhfYnVzcSgpCiAg
:::ICAgICAgICAgIHNlbGYuZW50X2J1c3EuZm9jdXNfc2V0KCkKCiAgICAgICAgIyAt
:::LS0tLS0tLS0tLS0tLS0tLS0tIGNvbGFwc2FyIGVsIGJ1c2NhZG9yICh2Mi4yNykK
:::ICAgICAgICBkZWYgX3Zlcl9idXNjYWRvcihzZWxmLCB2aXNpYmxlKToKICAgICAg
:::ICAgICAgIiIiTXVlc3RyYSB1IG9jdWx0YSBlbCBncnVwbyBkZWwgYnVzY2Fkb3Ig
:::ZGUgY2FuY2lvbmVzLgogICAgICAgICAgICBncmlkX3JlbW92ZSByZWN1ZXJkYSBs
:::YSBwb3NpY2lvbiwgYXNpIHF1ZSBncmlkKCkgbGEgcmVzdGF1cmEKICAgICAgICAg
:::ICAgdGFsIGN1YWwgYWwgdm9sdmVyIGEgbW9zdHJhcmxvLiBFbCBlc3RhZG8gc2Ug
:::Z3VhcmRhIGVuCiAgICAgICAgICAgIGFqdXN0ZXMuanNvbiAoYnVzY2Fkb3Jfb2N1
:::bHRvKS4iIiIKICAgICAgICAgICAgZ2IgPSBzZWxmLl93Zy5nZXQoJ2diJykKICAg
:::ICAgICAgICAgaWYgZ2IgaXMgTm9uZToKICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICBpZiB2aXNpYmxlOgogICAgICAgICAgICAgICAgZ2IuZ3JpZCgp
:::CiAgICAgICAgICAgICAgICBzZWxmLmJ0bl9idXNxX3RvZ2dsZS5jb25maWd1cmUo
:::dGV4dD0nT2N1bHRhciBidXNjYWRvcicpCiAgICAgICAgICAgIGVsc2U6CiAgICAg
:::ICAgICAgICAgICBnYi5ncmlkX3JlbW92ZSgpCiAgICAgICAgICAgICAgICBzZWxm
:::LmJ0bl9idXNxX3RvZ2dsZS5jb25maWd1cmUodGV4dD0nTW9zdHJhciBidXNjYWRv
:::cicpCgogICAgICAgIGRlZiBfYWx0ZXJuYXJfYnVzY2Fkb3Ioc2VsZik6CiAgICAg
:::ICAgICAgIG9jdWx0YXIgPSBub3QgYm9vbChBSlVTVEVTLmdldCgnYnVzY2Fkb3Jf
:::b2N1bHRvJywgRmFsc2UpKQogICAgICAgICAgICBBSlVTVEVTWydidXNjYWRvcl9v
:::Y3VsdG8nXSA9IG9jdWx0YXIKICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkK
:::ICAgICAgICAgICAgc2VsZi5fdmVyX2J1c2NhZG9yKG5vdCBvY3VsdGFyKQoKICAg
:::ICAgICBkZWYgX29uX2J1c3FfaW4oc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAg
:::IGlmIGdldGF0dHIoc2VsZiwgJ19lbl9waF9idXNxJywgRmFsc2UpOgogICAgICAg
:::ICAgICAgICAgc2VsZi5lbnRfYnVzcS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAg
:::ICAgICAgICBzZWxmLl9lbl9waF9idXNxID0gRmFsc2UKICAgICAgICAgICAgICAg
:::IHNlbGYuX3JlZnJlc2Nhcl9waF9idXNxKCkKCiAgICAgICAgZGVmIF9vbl9idXNx
:::X291dChzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgaWYgbm90IHNlbGYuZW50
:::X2J1c3EuZ2V0KCk6CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9waF9idXNxID0g
:::VHJ1ZQogICAgICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGhfYnVzcSgpCgogICAg
:::ICAgIGRlZiBfYnVzcXVlZGFfdmFsaWRhKHNlbGYpOgogICAgICAgICAgICBpZiBn
:::ZXRhdHRyKHNlbGYsICdfZW5fcGhfYnVzcScsIEZhbHNlKToKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2xvZygnRXNjcmliZSBhbnRlcyBlbCBub21icmUgZGUgbGEgY2Fu
:::Y2nDs24gYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2J1c2Nhci4nLCAn
:::YXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAg
:::cSA9IHNlbGYuZW50X2J1c3EuZ2V0KCkuc3RyaXAoKQogICAgICAgICAgICBpZiBu
:::b3QgcToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnTGEgYsO6c3F1ZWRhIGVz
:::dMOhIHZhY8OtYS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuIE5v
:::bmUKICAgICAgICAgICAgcmV0dXJuIHEKCiAgICAgICAgZGVmIF9hY2Npb25fYnVz
:::Y2FyKHNlbGYpOgogICAgICAgICAgICBxID0gc2VsZi5fYnVzcXVlZGFfdmFsaWRh
:::KCkKICAgICAgICAgICAgaWYgbm90IHE6CiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgICMgdjIuMjg6
:::IHlhIE5PIHNlIGV4aWdlIHl0LWRscCBwYXJhIGJ1c2NhciDigJQgbGEgcnV0YSBy
:::w6FwaWRhCiAgICAgICAgICAgICMgKEFQSSBpbnRlcm5hIGRlIE11c2ljKSBubyBs
:::byBuZWNlc2l0YTsgc29sbyBsb3MgcmVzcGFsZG9zCiAgICAgICAgICAgIHNlbGYu
:::X2luaWNpYXIoc2VsZi5faGlsb19idXNjYXIsIHsncSc6IHF9LAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdCdXNjYW5kbyBlbiBZb3VUdWJlIE11c2ljLi4uJywg
:::J2J1c3F1ZWRhJykKCiAgICAgICAgZGVmIF9oaWxvX2J1c2NhcihzZWxmLCBjZmcp
:::OgogICAgICAgICAgICAiIiJ2Mi4yOTogYnVzY2EgQ0FOQ0lPTkVTIGVuIFlvdVR1
:::YmUgTXVzaWMgeSBTT0xPIGFow60uIENhZGVuYToKICAgICAgICAgICAgMSkgcnV0
:::YSByw6FwaWRhIHBvciBsYSBBUEkgaW50ZXJuYSAoSW5uZXJUdWJlOiB1bmEgcGV0
:::aWNpw7NuLAogICAgICAgICAgICB+MSBzKTsgMikgc2kgbm8gcmVzcG9uZGUsIGxh
:::IHbDrWEgd2ViIGRlIE11c2ljIGNvbiB5dC1kbHAgeQogICAgICAgICAgICBlbCBm
:::aWx0cm8gb2ZpY2lhbCBkZSBjYW5jaW9uZXM7IDMpIHNpIHRhbXBvY28sIGxhIHDD
:::oWdpbmEgZGUKICAgICAgICAgICAgTXVzaWMgc2luIGZpbHRyby4gTlVOQ0Egc2Ug
:::YnVzY2EgeWEgZW4gWW91VHViZSBnZW7DqXJpY286IGxhCiAgICAgICAgICAgIHYy
:::LjI4IGhhY8OtYSB1biDDumx0aW1vIHJlc3BhbGRvIHl0c2VhcmNoIHF1ZSBkZXZv
:::bHbDrWEgdmlkZW9zCiAgICAgICAgICAgIGN1YWxxdWllcmEgY3VhbmRvIE11c2lj
:::IGZhbGxhYmEsIHkgZWwgdXN1YXJpbyBxdWllcmUgU09MTwogICAgICAgICAgICBZ
:::b3VUdWJlIE11c2ljIChwcmVmaWVyZSB1biBlcnJvciB5IHJlaW50ZW50YXIpLgog
:::ICAgICAgICAgICBJTVBPUlRBTlRFOiBTSUVNUFJFIHRlcm1pbmEgcG9uaWVuZG8g
:::KCdmaW4nLCdidXNxdWVkYScsLi4uKQogICAgICAgICAgICBlbiBsYSBjb2xhICh2
:::Mi4yNyBubyBsbyBwb25pYSB5IGxvcyBib3RvbmVzIHF1ZWRhYmFuCiAgICAgICAg
:::ICAgIGJsb3F1ZWFkb3MgcGFyYSBzaWVtcHJlIHRyYXMgbGEgcHJpbWVyYSBidXNx
:::dWVkYSkuIiIiCiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAg
:::ICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5w
:::dXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHEgPSBzdHIoY2ZnWydxJ10p
:::CiAgICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dhcm5pbmdzJzog
:::VHJ1ZSwKICAgICAgICAgICAgICAgICAnZXh0cmFjdF9mbGF0JzogVHJ1ZSwgJ3Nv
:::Y2tldF90aW1lb3V0JzogMzAsCiAgICAgICAgICAgICAgICAgJ2xvZ2dlcic6IFJF
:::R0lTVFJPLCAnc2tpcF9kb3dubG9hZCc6IFRydWV9CiAgICAgICAgICAgIF9hbnRp
:::X2JvdChvKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpdGVtcyA9
:::IFtdCiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgdDAg
:::PSB0aW1lLnRpbWUoKQogICAgICAgICAgICAgICAgICAgIGxvZygnQnVzY2FuZG8g
:::wqsnICsgcVs6NjBdICsgJ8K7IGVuIFlvdVR1YmUgTXVzaWMuLi4nLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgaXRl
:::bXMgPSBfYnVzY2FyX3l0bV9yYXBpZGEocSkKICAgICAgICAgICAgICAgICAgICBs
:::b2coZicoe3RpbWUudGltZSgpIC0gdDA6LjFmfSBzKScsICdncmlzJykKICAgICAg
:::ICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ0xhIHJ1dGEgcsOhcGlkYSBkZSBNdXNpYyBubyByZXNwb25kacOz
:::ICgnCiAgICAgICAgICAgICAgICAgICAgICAgICsgc2VsZi5fbXNnX2Vycm9yKGUp
:::Wzo5MF0KICAgICAgICAgICAgICAgICAgICAgICAgKyAnKTsgcHJ1ZWJvIHBvciBs
:::YSB2w61hIHdlYi4uLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICBpZiBub3Qg
:::aXRlbXMgYW5kIFlUX0RMUCBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAg
:::ICAjIHbDrWEgd2ViIGRlIE11c2ljOiBwcmltZXJvIGNvbiBlbCBmaWx0cm8gb2Zp
:::Y2lhbCBkZQogICAgICAgICAgICAgICAgICAgICMgY2FuY2lvbmVzIHksIHNpIG5h
:::ZGEsIGxhIHDDoWdpbmEgZGUgTXVzaWMgZW50ZXJhCiAgICAgICAgICAgICAgICAg
:::ICAgZm9yIHNwLCBldGlxdWV0YSBpbiAoKFNQX0NBTkNJT05FU19ZVE0sICdjYW5j
:::aW9uZXMnKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAoTm9uZSwgJ3NpbiBmaWx0cm8nKSk6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHVybF9tID0gKCdodHRw
:::czovL211c2ljLnlvdXR1YmUuY29tL3NlYXJjaD9xPScKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICsgcXVvdGVfcGx1cyhxKSkKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGlmIHNwOgogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHVybF9tICs9ICcmc3A9JyArIHNwCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9p
:::bmZvKHVybF9tLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGRvd25sb2FkPUZhbHNlKQogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgaXRlbXMgPSBfaXRlbXNfZGVfYnVzcXVlZGEoaW5mbykK
:::ICAgICAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdZb3VUdWJlIE11c2ljICgn
:::ICsgZXRpcXVldGEKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICArICcp
:::IG5vIHJlc3BvbmRpw7MgKCcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICArIHNlbGYuX21zZ19lcnJvcihlKVs6OTBdICsgJykuJywgJ2F2aXNvJykKICAg
:::ICAgICAgICAgICAgICAgICAgICAgaWYgaXRlbXM6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBicmVhawogICAgICAgICAgICAgICAgICAgIGlmIGl0ZW1zIGFu
:::ZCBhbnkobm90IGl0WydjYW5hbCddIGZvciBpdCBpbiBpdGVtcyk6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgICMgdjIuMjc6IHJlbGxlbmFyIGVsIGNhbmFsIHF1ZSBs
:::YSBiw7pzcXVlZGEgcGxhbmEKICAgICAgICAgICAgICAgICAgICAgICAgIyBkZSBN
:::dXNpYyBubyB0cmFlIChvZW1iZWQgcMO6YmxpY28sIGVuIHBhcmFsZWxvLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAjIGJlc3QtZWZmb3J0OyBsYSBydXRhIHLDoXBp
:::ZGEgeWEgdHJhZSBlbCBjYW5hbCkKICAgICAgICAgICAgICAgICAgICAgICAgX2Nv
:::bXBsZXRhcl9jYW5hbGVzKGl0ZW1zWzoxMl0pCiAgICAgICAgICAgICAgICBpZiBu
:::b3QgaXRlbXM6CiAgICAgICAgICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5vbmU6
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkbyBidXNjYXIg
:::ZW4gWW91VHViZSBNdXNpYyB5IHl0LWRscCAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnbm8gZXN0w6EgaW5zdGFsYWRvIHBhcmEgbGEgdsOtYSB3ZWIuIEVq
:::ZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VsIGluc3RhbGFk
:::b3Igc2kgcXVpZXJlcyB0YW1iacOpbiBlc2UgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ3Jlc3BhbGRvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRv
:::IGJ1c2NhciBlbiBZb3VUdWJlIE11c2ljIGFob3JhICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICdtaXNtby4gUmV2aXNhIHR1IGNvbmV4acOzbiB5IHZ1ZWx2
:::ZSBhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdpbnRlbnRhcmxvIChN
:::dXNpa0FMQU4gbm8gYnVzY2EgZnVlcmEgZGUgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ1lvdVR1YmUgTXVzaWMpLicsICdlcnJvcicpCiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBpdGVtc1s6MTJdLCBxKSkKICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOiAgIyBuYWRhIGRlYmUgZGVq
:::YXIgbGEgVUkgY29sZ2FkYQogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgJ0Vycm9yIGluZXNwZXJhZG8gZW4g
:::bGEgYsO6c3F1ZWRhOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICsg
:::c2VsZi5fbXNnX2Vycm9yKGUpLCAnZXJyb3InKSkKICAgICAgICAgICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBbXSwgcSkpCiAgICAgICAgICAgICAg
:::ICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAg
:::ICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmlu
:::JywgJ2J1c3F1ZWRhJywgVHJ1ZSwgJycpKQoKICAgICAgICBkZWYgX21vc3RyYXJf
:::cmVzdWx0YWRvcyhzZWxmLCBpdGVtcywgY29uc3VsdGEpOgogICAgICAgICAgICAj
:::IHYyLjI3OiBzaSBlbCBidXNjYWRvciBlc3RhYmEgY29sYXBzYWRvLCBzZSB2dWVs
:::dmUgYSBtb3N0cmFyCiAgICAgICAgICAgIGlmIGl0ZW1zIGFuZCBBSlVTVEVTLmdl
:::dCgnYnVzY2Fkb3Jfb2N1bHRvJyk6CiAgICAgICAgICAgICAgICBBSlVTVEVTWydi
:::dXNjYWRvcl9vY3VsdG8nXSA9IEZhbHNlCiAgICAgICAgICAgICAgICBndWFyZGFy
:::X2FqdXN0ZXMoKQogICAgICAgICAgICAgICAgc2VsZi5fdmVyX2J1c2NhZG9yKFRy
:::dWUpCiAgICAgICAgICAgIHNlbGYuX3Jlc3VsdGFkb3NfYnVzcSA9IGl0ZW1zCiAg
:::ICAgICAgICAgIHNlbGYudHJ2X2J1c3EuZGVsZXRlKCpzZWxmLnRydl9idXNxLmdl
:::dF9jaGlsZHJlbigpKQogICAgICAgICAgICBmb3IgaSwgaXQgaW4gZW51bWVyYXRl
:::KGl0ZW1zKToKICAgICAgICAgICAgICAgIGR1ciA9IGZtdF90aWVtKGl0WydkdXIn
:::XSkgaWYgaXQuZ2V0KCdkdXInKSBlbHNlICfigJQnCiAgICAgICAgICAgICAgICBz
:::ZWxmLnRydl9idXNxLmluc2VydCgnJywgJ2VuZCcsIGlpZD1zdHIoaSksCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB2YWx1ZXM9KGl0LmdldCgn
:::dGl0dWxvJywgJz8nKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgaXQuZ2V0KCdjYW5hbCcpIG9yICfigJQnLCBkdXIpKQogICAg
:::ICAgICAgICBpZiBpdGVtczoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZyhmJ3ts
:::ZW4oaXRlbXMpfSByZXN1bHRhZG9zIHBhcmEgwqt7Y29uc3VsdGF9wrs6ICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnc2VsZWNjaW9uYSB1bmEgKG8gdmFyaWFz
:::IGNvbiBDdHJsK2NsaWMpIHkgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdw
:::dWxzYSDCq0Rlc2NhcmdhciBzZWxlY2Npb25hZGFzwrsuIERvYmxlIGNsaWMgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdwb25lIGxhIFVSTCBhcnJpYmEgeSBN
:::QU5Uw4lOIGVsIGNsaWMgMyBzICcKICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::c29icmUgdW5hIGZpbGEgcGFyYSBhYnJpcmxhIGVuIHR1IG5hdmVnYWRvci4nLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdvaycpCiAgICAgICAgICAgICAgICBz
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
:::bmRvIHtufSBjYW5jacOzbihlcykgZGUgbGEgYsO6c3F1ZWRhLi4uJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnZGVzY2FyZ2EnKQoKICAgICAgICBkZWYgX2Fj
:::Y2lvbl91c2FyX3Jlc3VsdGFkbyhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAg
:::c2VsID0gc2VsZi50cnZfYnVzcS5zZWxlY3Rpb24oKQogICAgICAgICAgICBpZiBu
:::b3Qgc2VsOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdTZWxlY2Npb25hIHVu
:::YSBjYW5jacOzbiBkZSBsYSBsaXN0YSBwcmltZXJvLicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpdCA9IHNlbGYuX3Jlc3VsdGFk
:::b3NfYnVzcVtpbnQoc2VsWzBdKV0KICAgICAgICAgICAgZXhjZXB0IChLZXlFcnJv
:::ciwgSW5kZXhFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAg
:::ICAgICAgICAgc2VsZi5lbnRfdXJsLmluc2VydCgwLCBpdFsndXJsJ10pCiAgICAg
:::ICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gRmFsc2UKICAgICAgICAgICAg
:::c2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5f
:::bG9nKCdVUkwgcHVlc3RhOiAnICsgc3RyKGl0LmdldCgndGl0dWxvJykgb3IgJycp
:::LCAnZ3JpcycpCgogICAgICAgIGRlZiBfb25fZG9ibGVfY2xpY2tfcmVzKHNlbGYs
:::IF9lPU5vbmUpOgogICAgICAgICAgICBzZWxmLl9hY2Npb25fdXNhcl9yZXN1bHRh
:::ZG8oKQoKICAgICAgICAjIC0tLS0tLS0tIG1hbnRlbmVyIGVsIGNsaWMgMyBzIC0+
:::IGFicmlyIGVuIGVsIG5hdmVnYWRvciAodjIuMjgpCiAgICAgICAgZGVmIF9vbl9w
:::cmVzc19yZXMoc2VsZiwgZSk6CiAgICAgICAgICAgICIiIkNsaWNrIGl6cXVpZXJk
:::byBQVUxTQURPIHNvYnJlIHVuYSBmaWxhOiBhcnJhbmNhIGxhIGN1ZW50YQogICAg
:::ICAgICAgICBhdHJhcyBkZSAzIHMuIEFsIHNvbHRhciBhbnRlcyBkZSB0aWVtcG8g
:::c2UgY2FuY2VsYS4iIiIKICAgICAgICAgICAgc2VsZi5fY2FuY2VsYXJfbWFudGVu
:::ZXIoKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAjIGlkZW50aWZ5
:::KCdyZWdpb24nLCAuLi4pIGRldnVlbHZlIGVsIFRFWFRPICdjZWxsJy8naGVhZGlu
:::ZycKICAgICAgICAgICAgICAgIHJlZ2lvbiA9IHNlbGYudHJ2X2J1c3EuaWRlbnRp
:::ZnkoJ3JlZ2lvbicsIGUueCwgZS55KQogICAgICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIGlpZCA9IHNl
:::bGYudHJ2X2J1c3EuaWRlbnRpZnlfcm93KGUueSkKICAgICAgICAgICAgaWYgcmVn
:::aW9uICE9ICdjZWxsJyBvciBub3QgaWlkOgogICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGl0ID0gc2VsZi5fcmVz
:::dWx0YWRvc19idXNxW2ludChpaWQpXQogICAgICAgICAgICBleGNlcHQgKEtleUVy
:::cm9yLCBJbmRleEVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICB1cmwgPSBzdHIoaXQuZ2V0KCd1cmwnKSBvciAnJykK
:::ICAgICAgICAgICAgaWYgbm90IHVybC5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAg
:::ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5faG9sZF9paWQgPSBp
:::aWQKICAgICAgICAgICAgc2VsZi5faG9sZF91cmwgPSB1cmwKICAgICAgICAgICAg
:::c2VsZi5faG9sZF90aXR1bG8gPSBzdHIoaXQuZ2V0KCd0aXR1bG8nKSBvciAnJykK
:::ICAgICAgICAgICAgc2VsZi5faG9sZF9tcyA9IDAKICAgICAgICAgICAgIyB2Mi4y
:::OTogZWwgb2JqZXRpdm8gZGUgMyBzIHNlIG1pZGUgZW4gUkVMT0ogUkVBTCAobW9u
:::b3TDs25pY28pOgogICAgICAgICAgICAjIHNpIGxhIGludGVyZmF6IHZhIGNhcmdh
:::ZGEgeSBsb3MgdGljcyBsbGVnYW4gdGFyZGUsIGxhIGJhcnJhCiAgICAgICAgICAg
:::ICMgc2UgZGlidWphIHNlZ8O6biBlbCB0aWVtcG8gcmVhbG1lbnRlIHBhc2FkbyB5
:::IGxhIGNhbmNpw7NuIHNlCiAgICAgICAgICAgICMgYWJyZSBhIGxvcyAzIHMgZGUg
:::dmVyZGFkLCBubyBhIGxvcyA2MCB0aWNzCiAgICAgICAgICAgIHNlbGYuX2hvbGRf
:::aW5pID0gdGltZS5tb25vdG9uaWMoKQogICAgICAgICAgICBzZWxmLl9ob2xkX3F1
:::ZWRhbl91bHQgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0g
:::VHJ1ZQogICAgICAgICAgICAjIHYyLjI5OiBiYXJyYSBkZSBwcm9ncmVzbyBFTkNJ
:::TUEgZGUgbGEgZmlsYSBwdWxzYWRhLCBkZWwKICAgICAgICAgICAgIyBjb2xvciBk
:::ZWwgdGVtYSAobmVncm8gY2xhcm8gLyBibGFuY28gb3NjdXJvIC8gcm9qbyBBbGFu
:::cyksCiAgICAgICAgICAgICMgcXVlIGNyZWNlIGhhc3RhIGVsIGFuY2hvIGRlIGxh
:::IGZpbGEgZW4gbG9zIDMgcwogICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93ID0g
:::Tm9uZQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBiYm94ID0gc2Vs
:::Zi50cnZfYnVzcS5iYm94KGlpZCkgICMgKHgsIHksIGFuY2hvLCBhbHRvKQogICAg
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgYmJveCA9
:::IE5vbmUKICAgICAgICAgICAgaWYgYmJveCBhbmQgbGVuKGJib3gpID09IDQ6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93ID0gaW50KGJib3hbMl0pCiAg
:::ICAgICAgICAgICAgICAjIGp1c3RvIEVOQ0lNQSBkZSBsYSBmaWxhIChib3JkZSBz
:::dXBlcmlvcik6IGFzw60gZWwgY29sb3IKICAgICAgICAgICAgICAgICMgZGVsIHRl
:::bWEgY29udHJhc3RhIGNvbiBlbCBmb25kbyBlbiBsb3MgdHJlcyB0ZW1hcyAoZW4K
:::ICAgICAgICAgICAgICAgICMgQWxhbnMgVG91Y2ggbGEgZmlsYSBzZWxlY2Npb25h
:::ZGEgeWEgZXMgcm9qYSB5IHVuYSBiYXJyYQogICAgICAgICAgICAgICAgIyBzdXBl
:::cnB1ZXN0YSBzZSBjYW11ZmxhcsOtYSkKICAgICAgICAgICAgICAgIHNlbGYuX21v
:::c3RyYXJfYmFycmEoaW50KGJib3hbMV0pIC0gNCkKICAgICAgICAgICAgc2VsZi5f
:::aG9sZF9hZnRlciA9IHNlbGYuYWZ0ZXIoNTAsIHNlbGYuX21hbnRlbmVyX3RpYykK
:::CiAgICAgICAgZGVmIF9jb2xvcl9iYXJyYV9ob2xkKHNlbGYpOgogICAgICAgICAg
:::ICAiIiJDb2xvciBkZSBsYSBiYXJyYSBkZWwgwqttYW50ZW5lciBjbGljwrsgc2Vn
:::w7puIGVsIHRlbWEuIiIiCiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1h
:::X2FjdHVhbF0KICAgICAgICAgICAgcmV0dXJuIHQuZ2V0KCdiYXJyYV9ob2xkJykg
:::b3IgdFsnYWNlbnRvJ10KCiAgICAgICAgZGVmIF9tb3N0cmFyX2JhcnJhKHNlbGYs
:::IHkpOgogICAgICAgICAgICAiIiJDb2xvY2EgbGEgYmFycmEgKGEgMCBweCBkZSBh
:::bmNobykgc29icmUgZWwgYm9yZGUgc3VwZXJpb3IKICAgICAgICAgICAgZGUgbGEg
:::ZmlsYSBwdWxzYWRhLiIiIgogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2JhciBp
:::cyBOb25lOgogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9iYXIgPSB0ay5DYW52
:::YXMoc2VsZi50cnZfYnVzcSwgaGlnaGxpZ2h0dGhpY2tuZXNzPTAsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBiZD0wKQogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICBzZWxmLl9ob2xkX2Jhci5jb25maWd1
:::cmUoYmc9c2VsZi5fY29sb3JfYmFycmFfaG9sZCgpKQogICAgICAgICAgICAgICAg
:::c2VsZi5faG9sZF9iYXIucGxhY2UoeD0wLCB5PW1heCgwLCB5KSwgd2lkdGg9MCwg
:::aGVpZ2h0PTQpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9ob2xkX2JhciA9IE5vbmUKCiAgICAgICAgZGVmIF9vY3Vs
:::dGFyX2JhcnJhKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2JhciBp
:::cyBub3QgTm9uZToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLl9ob2xkX2Jhci5wbGFjZV9mb3JnZXQoKQogICAgICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCgog
:::ICAgICAgIGRlZiBfbWFudGVuZXJfdGljKHNlbGYpOgogICAgICAgICAgICAiIiJV
:::biB0aWMgY2FkYSA1MCBtcyBtaWVudHJhcyBlbCBjbGljIHNpZ3VlIHB1bHNhZG86
:::IGxhIGJhcnJhCiAgICAgICAgICAgIGNyZWNlIHNvYnJlIGxhIGZpbGEgeSBhbCBs
:::bGVnYXIgYSBsb3MgMyBzIChtZWRpZG9zIGVuIHJlbG9qCiAgICAgICAgICAgIHJl
:::YWwsIG5vIGVuIG7Dum1lcm8gZGUgdGljcykgc2UgYWJyZSBsYSBVUkwuIiIiCiAg
:::ICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBOb25lCiAgICAgICAgICAgIGlm
:::IG5vdCBzZWxmLl9ob2xkX2FjdGl2bzoKICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICBzZWxmLl9ob2xkX21zID0gaW50KCh0aW1lLm1vbm90b25pYygp
:::IC0gc2VsZi5faG9sZF9pbmkpICogMTAwMCkKICAgICAgICAgICAgaWYgc2VsZi5f
:::aG9sZF9iYXIgaXMgbm90IE5vbmUgYW5kIHNlbGYuX2hvbGRfYmFyX3c6CiAgICAg
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgYW5jaG8gPSBpbnQo
:::c2VsZi5faG9sZF9iYXJfdyAqCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgbWluKDEuMCwgc2VsZi5faG9sZF9tcyAvIDMwMDAuMCkpCiAgICAgICAgICAg
:::ICAgICAgICAgc2VsZi5faG9sZF9iYXIucGxhY2Uod2lkdGg9YW5jaG8sIGhlaWdo
:::dD00KQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAg
:::ICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGlmIHNlbGYuX2hvbGRfbXMgPj0g
:::MzAwMDoKICAgICAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gRmFsc2UK
:::ICAgICAgICAgICAgICAgIHNlbGYuX29jdWx0YXJfYmFycmEoKQogICAgICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHdlYmJyb3dzZXIub3Blbl9u
:::ZXdfdGFiKHNlbGYuX2hvbGRfdXJsKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbiBhcyBleDoKICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ05v
:::IHNlIHB1ZG8gYWJyaXIgZWwgbmF2ZWdhZG9yOiAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICsgc2VsZi5fbXNnX2Vycm9yKGV4KSwgJ2F2aXNvJykKICAg
:::ICAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9
:::J0xpc3RvLicpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAg
:::ICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0FiaWVydGEgZW4g
:::ZWwgbmF2ZWdhZG9yLicpCiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0FiaWVy
:::dGEgZW4gdHUgbmF2ZWdhZG9yOiAnICsgc2VsZi5faG9sZF90aXR1bG8sCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ29rJykKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICBxdWVkYW4gPSBtYXgoMSwgKDMwMDAgLSBzZWxmLl9ob2xk
:::X21zICsgOTk5KSAvLyAxMDAwKQogICAgICAgICAgICBpZiBxdWVkYW4gIT0gc2Vs
:::Zi5faG9sZF9xdWVkYW5fdWx0OgogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9x
:::dWVkYW5fdWx0ID0gcXVlZGFuCiAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3Rh
:::ZG8uY29uZmlndXJlKAogICAgICAgICAgICAgICAgICAgIHRleHQ9J1NpZ3VlIHB1
:::bHNhbmRvLi4uIHNlIGFicmUgZW4gZWwgbmF2ZWdhZG9yIGVuICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICsgc3RyKHF1ZWRhbikgKyAnIHMnKQogICAgICAgICAg
:::ICBzZWxmLl9ob2xkX2FmdGVyID0gc2VsZi5hZnRlcig1MCwgc2VsZi5fbWFudGVu
:::ZXJfdGljKQoKICAgICAgICBkZWYgX2NhbmNlbGFyX21hbnRlbmVyKHNlbGYpOgog
:::ICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2FmdGVyIGlzIG5vdCBOb25lOgogICAg
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHNlbGYuYWZ0ZXJf
:::Y2FuY2VsKHNlbGYuX2hvbGRfYWZ0ZXIpCiAgICAgICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBOb25lCiAgICAgICAgICAgICAgICAjIHNl
:::IHNvbHRvIGFudGVzIGRlIGxvcyAzIHM6IGRldm9sdmVyIGVsIGVzdGFkbwogICAg
:::ICAgICAgICAgICAgaWYgbm90IHNlbGYuX29jdXBhZG86CiAgICAgICAgICAgICAg
:::ICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQog
:::ICAgICAgICAgICBzZWxmLl9ob2xkX2FjdGl2byA9IEZhbHNlCiAgICAgICAgICAg
:::IHNlbGYuX29jdWx0YXJfYmFycmEoKSAgICMgdjIuMjk6IHF1aXRhciBsYSBiYXJy
:::YQogICAgICAgICAgICBzZWxmLl9ob2xkX21zID0gMAogICAgICAgICAgICBzZWxm
:::Ll9ob2xkX3F1ZWRhbl91bHQgPSBOb25lCgogICAgICAgIGRlZiBfb25fcmVsZWFz
:::ZV9yZXMoc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIHNlbGYuX2NhbmNlbGFy
:::X21hbnRlbmVyKCkKCiAgICAgICAgZGVmIF9vbl9tb3Rpb25fcmVzKHNlbGYsIGUp
:::OgogICAgICAgICAgICAjIHNpIGVsIGRlZG8gc2UgZGVzbGl6YSBhIE9UUkEgZmls
:::YSwgc2UgY2FuY2VsYTsgbW92ZXJzZQogICAgICAgICAgICAjIGRlbnRybyBkZSBs
:::YSBtaXNtYSBmaWxhIG5vIHJvbXBlIGxhIGN1ZW50YQogICAgICAgICAgICBpZiBz
:::ZWxmLl9ob2xkX2FjdGl2byBhbmQgc2VsZi5faG9sZF9paWQ6CiAgICAgICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgaWYgc2VsZi50cnZfYnVzcS5p
:::ZGVudGlmeV9yb3coZS55KSAhPSBzZWxmLl9ob2xkX2lpZDoKICAgICAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5fY2FuY2VsYXJfbWFudGVuZXIoKQogICAgICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBzZWxm
:::Ll9jYW5jZWxhcl9tYW50ZW5lcigpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRlbWEKICAgICAgICBk
:::ZWYgX2FwbGljYXJfdGVtYShzZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFTW3Nl
:::bGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICB3ID0gc2VsZi5fd2cKICAgICAg
:::ICAgICAgc2VsZi5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAg
:::Zm9yIG5vbWJyZSBpbiAoJ21hcmNvJywgJ2YwJywgJ2d1JywgJ2dmJywgJ2ZjJywg
:::J2dlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2diJywgJ2ZidScsICdm
:::cmVzJywgJ2ZhY2MnKToKICAgICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25maWd1
:::cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9yIGxmIGluICh3WydndSdd
:::LCB3WydnZiddLCB3WydnZSddLCB3WydnYiddKToKICAgICAgICAgICAgICAgIGxm
:::LmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAg
:::ICAgICAgICAgICMgdjIuMjk6IGNvbnRvcm5vIGRlIGxvcyBncnVwb3MuIEVuIEFs
:::YW5zIFRvdWNoIFJFRCAoYW5pbGxvCiAgICAgICAgICAgICAgICAjIGhpZ2hsaWdo
:::dCBlbiB2ZXogZGVsIGJvcmRlIMKrc29saWTCuyBkZWwgc2lzdGVtYSwgcXVlIHNh
:::bGUKICAgICAgICAgICAgICAgICMgY2xhcm8pOyBlbiBDbGFyby9Pc2N1cm8sIGVs
:::IGJvcmRlIMKrc29saWTCuyBkZSBzaWVtcHJlLgogICAgICAgICAgICAgICAgY29u
:::dG9ybm8gPSB0LmdldCgnY29udG9ybm8nKQogICAgICAgICAgICAgICAgaWYgY29u
:::dG9ybm86CiAgICAgICAgICAgICAgICAgICAgbGYuY29uZmlndXJlKHJlbGllZj0n
:::ZmxhdCcsIGJkPTAsIGhpZ2hsaWdodHRoaWNrbmVzcz0xLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHRiYWNrZ3JvdW5kPWNvbnRvcm5v
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHRjb2xv
:::cj1jb250b3JubykKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICAgICAgbGYuY29uZmlndXJlKHJlbGllZj0nc29saWQnLCBiZD0xLCBoaWdobGln
:::aHR0aGlja25lc3M9MCkKICAgICAgICAgICAgZm9yIG5vbWJyZSBpbiAoJ2xibF90
:::ZW1hJywgJ2xibF9mbXQnLCAnbGJsX2NhbCcsICdsYmxfY2FyJyk6CiAgICAgICAg
:::ICAgICAgICB3W25vbWJyZV0uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRb
:::J3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYubGJsX2J1c3EuY29uZmlndXJlKGJn
:::PXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICBzZWxmLmxi
:::bF9lc3RpbWFjaW9uLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0
:::byddKQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKGJnPXRb
:::J2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICBzZWxmLmVudF91
:::cmwuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9
:::dFsndGV4dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAg
:::ICAgICAgICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAog
:::ICAgICAgICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10sCiAgICAg
:::ICAgICAgICAgICBkaXNhYmxlZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwgZGlzYWJs
:::ZWRmb3JlZ3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAgICAgICAjIHYyLjI3OiBl
:::bCBjYW1wbyBkZWwgYnVzY2Fkb3IgdGFtYmllbiBzZSBjb2xvcmVhIChhbnRlcyBz
:::ZQogICAgICAgICAgICAjIHF1ZWRhYmEgY29uIGVsIGZvbmRvIGJsYW5jbyBkZWwg
:::c2lzdGVtYSB5IGVsIHRleHRvIGNsYXJvCiAgICAgICAgICAgICMgZGUgbG9zIHRl
:::bWFzIE9zY3Vyby9BbGFucyBUb3VjaCBlcmEgaW52aXNpYmxlKQogICAgICAgICAg
:::ICBzZWxmLmVudF9idXNxLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPXRb
:::J2NhbXBvJ10sIGZnPXRbJ3RleHRvJ10sIGluc2VydGJhY2tncm91bmQ9dFsndGV4
:::dG8nXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGJhY2tncm91bmQ9dFsnY2Ft
:::cG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGNvbG9yPXRbJ2Fj
:::ZW50byddLAogICAgICAgICAgICAgICAgZGlzYWJsZWRiYWNrZ3JvdW5kPXRbJ2Nh
:::bXBvJ10sCiAgICAgICAgICAgICAgICBkaXNhYmxlZGZvcmVncm91bmQ9dFsndGV4
:::dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuY29uZmlndXJlKAog
:::ICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9dFsndGV4dG8nXSwgaW5z
:::ZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAgICAgICAgICAgaGlnaGxp
:::Z2h0YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAg
:::aGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10pCiAgICAgICAgICAgIHNlbGYuY2hr
:::X2VtYmViZXIuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnZm9uZG8n
:::XSwgZmc9dFsndGV4dG8nXSwgYWN0aXZlYmFja2dyb3VuZD10Wydmb25kbyddLAog
:::ICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10Wyd0ZXh0byddLCBzZWxl
:::Y3Rjb2xvcj10WydjYW1wbyddKQogICAgICAgICAgICBjb250b3JubyA9IHQuZ2V0
:::KCdjb250b3JubycpCiAgICAgICAgICAgIGZvciBiIGluIHNlbGYuX2J0bnM6CiAg
:::ICAgICAgICAgICAgICBiLmNvbmZpZ3VyZShiZz10Wydib3RvbiddLCBmZz10Wydi
:::b3Rvbl90eHQnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWJh
:::Y2tncm91bmQ9dFsnYm90b25fYWN0J10sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRbJ2JvdG9uX3R4dCddKQogICAgICAgICAg
:::ICAgICAgIyB2Mi4yOTogY29udG9ybm8gUk9KTyBkZSBsb3MgYm90b25lcyBlbiBB
:::bGFucyBUb3VjaCAoZWwKICAgICAgICAgICAgICAgICMgYW5pbGxvIHBvciBkZWZl
:::Y3RvIGRlbCBzaXN0ZW1hIHNhbGUgYmxhbmNvL2dyaXMgY2xhcm8KICAgICAgICAg
:::ICAgICAgICMgc29icmUgZWwgZm9uZG8gbmVncm8pOyBlbiBsb3Mgb3Ryb3MgdGVt
:::YXMgc2UgcmVzdGF1cmEKICAgICAgICAgICAgICAgICMgZWwgY29udG9ybm8gb3Jp
:::Z2luYWwgZGVsIHNpc3RlbWEKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgICAgICBpZiBjb250b3JubzoKICAgICAgICAgICAgICAgICAgICAgICAg
:::Yi5jb25maWd1cmUoaGlnaGxpZ2h0dGhpY2tuZXNzPTEsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdodGJhY2tncm91bmQ9Y29udG9y
:::bm8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdo
:::dGNvbG9yPWNvbnRvcm5vKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGIuY29uZmlndXJlKAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgaGlnaGxpZ2h0dGhpY2tuZXNzPXNlbGYuX2J0bl9odF9iYXNl
:::IG9yIDAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHRiYWNr
:::Z3JvdW5kPXNlbGYuX2J0bl9oYl9iYXNlCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBvciB0Wydmb25kbyddKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2Vw
:::dGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgICMgdjIu
:::MjYvMjc6IGNpbnRhIHJvamEgc3VwZXJpb3Igc29sbyBlbiBBbGFucyBUb3VjaCAo
:::ZmlsYSAwCiAgICAgICAgICAgICMgZGVsIGdyaWQsIHRvZG8gZWwgYW5jaG87IGdy
:::aWRfcmVtb3ZlIHkgZ3JpZCgpIHJlY3VlcmRhbiBsYQogICAgICAgICAgICAjIHBv
:::c2ljacOzbiBhbCBjYW1iaWFyIGRlIHRlbWEpCiAgICAgICAgICAgIGlmIHQuZ2V0
:::KCdjaW50YScpOgogICAgICAgICAgICAgICAgc2VsZi5jaW50YS5jb25maWd1cmUo
:::Ymc9dFsnY2ludGEnXSwgaGVpZ2h0PTIpCiAgICAgICAgICAgICAgICBzZWxmLmNp
:::bnRhLmdyaWQoKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgc2Vs
:::Zi5jaW50YS5ncmlkX3JlbW92ZSgpCiAgICAgICAgICAgICMgdjIuMjY6IHRpcG9n
:::cmFmaWEgZGVsIHRlbWEgKG1vbm8gZW4gQWxhbnMgVG91Y2gpCiAgICAgICAgICAg
:::IGZfbWFwID0geyd1aSc6IHNlbGYuX2Z1KCd1aScpLCAnYnRuJzogc2VsZi5fZnUo
:::J2J0bicpLAogICAgICAgICAgICAgICAgICAgICAnYnRuX2cnOiBzZWxmLl9mdSgn
:::YnRuX2cnKSwgJ2xvZyc6IHNlbGYuX2Z1KCdsb2cnKX0KICAgICAgICAgICAgZm9y
:::IHdkZywgcm9sIGluIGxpc3QoZ2V0YXR0cihzZWxmLCAnX3JlZ19mJywgW10pKToK
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBpZiB3ZGcu
:::d2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHdkZy5jb25m
:::aWd1cmUoZm9udD1mX21hcFtyb2xdKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIHNl
:::bGYudHh0X2xvZy5jb25maWd1cmUoYmc9dFsnbG9nJ10sIGZnPXRbJ2xvZ190eHQn
:::XSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBpbnNlcnRiYWNr
:::Z3JvdW5kPXRbJ2xvZ190eHQnXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRh
:::Z19jb25maWd1cmUoJ2luZm8nLCBmb3JlZ3JvdW5kPXRbJ2xvZ190eHQnXSkKICAg
:::ICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2dyaXMnLCBmb3Jl
:::Z3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFn
:::X2NvbmZpZ3VyZSgndGl0dWxvJywgZm9yZWdyb3VuZD10Wyd0ZXh0byddLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PSgnQ29uc29s
:::YXMnLCAxMCwgJ2JvbGQnKSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19j
:::b25maWd1cmUoJ29rJywgZm9yZWdyb3VuZD10WydvayddKQogICAgICAgICAgICBz
:::ZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnYXZpc28nLCBmb3JlZ3JvdW5kPXRb
:::J2F2aXNvJ10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJl
:::KCdlcnJvcicsIGZvcmVncm91bmQ9dFsnZXJyb3InXSkKICAgICAgICAgICAgZXN0
:::ID0gc2VsZi5fZXN0aWxvCiAgICAgICAgICAgIGVzdC5jb25maWd1cmUoJ2d4LlRD
:::b21ib2JveCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgZmllbGRiYWNrZ3Jv
:::dW5kPXRbJ2NhbXBvJ10sIGJhY2tncm91bmQ9dFsnYm90b24nXSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPXRbJ3RleHRvJ10sIGFycm93Y29s
:::b3I9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBib3JkZXJj
:::b2xvcj10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::IGxpZ2h0Y29sb3I9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBkYXJrY29sb3I9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBpbnNlcnRjb2xvcj10Wyd0ZXh0byddKQogICAgICAgICAg
:::ICBlc3QubWFwKCdneC5UQ29tYm9ib3gnLAogICAgICAgICAgICAgICAgICAgIGZp
:::ZWxkYmFja2dyb3VuZD1bKCdyZWFkb25seScsIHRbJ2NhbXBvJ10pXSwKICAgICAg
:::ICAgICAgICAgICAgICBmb3JlZ3JvdW5kPVsoJ3JlYWRvbmx5JywgdFsndGV4dG8n
:::XSldKQogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdneC5Ib3Jpem9udGFsLlRQ
:::cm9ncmVzc2JhcicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgdHJvdWdoY29s
:::b3I9dFsndHJvdWdoJ10sIGJhY2tncm91bmQ9dFsnYWNlbnRvJ10sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgYm9yZGVyY29sb3I9dFsnZm9uZG8nXSwgbGlnaHRj
:::b2xvcj10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBkYXJr
:::Y29sb3I9dFsnYWNlbnRvJ10pCiAgICAgICAgICAgICMgdjIuMjY6IGVzdGlsbyBk
:::ZWwgYXJib2wgZGUgcmVzdWx0YWRvcyBkZSBidXNxdWVkYQogICAgICAgICAgICBl
:::c3QuY29uZmlndXJlKCdSZXN1bHRhZG9zLlRyZWV2aWV3JywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sIGZpZWxkYmFja2dy
:::b3VuZD10WydjYW1wbyddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZvcmVn
:::cm91bmQ9dFsndGV4dG8nXSwgcm93aGVpZ2h0PTIyLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJykpCiAgICAgICAgICAgIGVzdC5j
:::b25maWd1cmUoJ1Jlc3VsdGFkb3MuVHJlZXZpZXcuSGVhZGluZycsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgYmFja2dyb3VuZD10LmdldCgncGFuZWwnLCB0Wydi
:::b3RvbiddKSwKICAgICAgICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPXRb
:::J3RleHRvJ10sIHJlbGllZj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgZm9udD1zZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgZXN0Lm1hcCgnUmVz
:::dWx0YWRvcy5UcmVldmlldycsCiAgICAgICAgICAgICAgICAgICAgYmFja2dyb3Vu
:::ZD1bKCdzZWxlY3RlZCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHQuZ2V0KCdzZWxlY2Npb24nLCB0WydhY2VudG8nXSkpXSwKICAgICAgICAgICAg
:::ICAgICAgICBmb3JlZ3JvdW5kPVsoJ3NlbGVjdGVkJywgdFsnYm90b25fdHh0J10p
:::XSkKICAgICAgICAgICAgZXN0Lm1hcCgnUmVzdWx0YWRvcy5UcmVldmlldy5IZWFk
:::aW5nJywKICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPVsoJ2FjdGl2ZScs
:::IHRbJ2JvdG9uX2FjdCddKV0pCiAgICAgICAgICAgICMgdjIuMjY6IHNjcm9sbGJh
:::ciBhIGp1ZWdvIGNvbiBlbCB0ZW1hCiAgICAgICAgICAgIGVzdC5jb25maWd1cmUo
:::J2d4LlZlcnRpY2FsLlRTY3JvbGxiYXInLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRyb3VnaGNvbG9yPXRbJ3Ryb3VnaCddLCBiYWNrZ3JvdW5kPXRbJ2JvdG9u
:::J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgYm9yZGVyY29sb3I9dFsnY2Ft
:::cG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBhcnJvd2NvbG9y
:::PXRbJ3RleHRvJ10sIGxpZ2h0Y29sb3I9dFsnYm90b24nXSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBkYXJrY29sb3I9dFsnYm90b24nXSkKICAgICAgICAgICAg
:::ZXN0Lm1hcCgnZ3guVmVydGljYWwuVFNjcm9sbGJhcicsCiAgICAgICAgICAgICAg
:::ICAgICAgYmFja2dyb3VuZD1bKCdhY3RpdmUnLCB0Wydib3Rvbl9hY3QnXSldKQog
:::ICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlzdGJveC5i
:::YWNrZ3JvdW5kJywgdFsnY2FtcG8nXSkKICAgICAgICAgICAgc2VsZi5vcHRpb25f
:::YWRkKCcqVENvbWJvYm94Kkxpc3Rib3guZm9yZWdyb3VuZCcsIHRbJ3RleHRvJ10p
:::CiAgICAgICAgICAgIHNlbGYub3B0aW9uX2FkZCgnKlRDb21ib2JveCpMaXN0Ym94
:::LmZvbnQnLCBzZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgc2VsZi5vcHRpb25f
:::YWRkKCcqVENvbWJvYm94Kkxpc3Rib3guc2VsZWN0QmFja2dyb3VuZCcsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICB0Wydib3Rvbl9hY3QnXSkKICAgICAgICAg
:::ICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guc2VsZWN0Rm9y
:::ZWdyb3VuZCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0Wydib3Rvbl90
:::eHQnXSkKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkK
:::ICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BoX2J1c3EoKQogICAgICAgICAg
:::ICBzZWxmLl9hcGxpY2FyX3RlbWFfb3BjaW9uZXMoKQoKICAgICAgICBkZWYgX3Jl
:::ZnJlc2Nhcl9wbGFjZWhvbGRlcihzZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFT
:::W3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICBpZiBzZWxmLl9lbl9wbGFj
:::ZWhvbGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUo
:::Zmc9dFsncGxhY2Vob2xkZXInXSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUoZmc9dFsndGV4dG8nXSkKCiAg
:::ICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0gZXZlbnRvcwogICAgICAgIGRlZiBfY29uZWN0YXJfZXZlbnRvcyhz
:::ZWxmKToKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5iaW5kKCc8PENvbWJvYm94
:::U2VsZWN0ZWQ+PicsIHNlbGYuX29uX3RlbWEpCiAgICAgICAgICAgIHNlbGYuY21i
:::X2Zvcm1hdG8uYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBzZWxmLl9vbl9m
:::b3JtYXRvKQogICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLmJpbmQoJzw8Q29t
:::Ym9ib3hTZWxlY3RlZD4+JywgbGFtYmRhIGU6IHNlbGYuX2d1YXJkYXIoKSkKICAg
:::ICAgICAgICAgc2VsZi5jaGtfZW1iZWJlci5jb25maWd1cmUoY29tbWFuZD1zZWxm
:::Ll9ndWFyZGFyKQogICAgICAgICAgICBzZWxmLmVudF91cmwuYmluZCgnPEZvY3Vz
:::SW4+Jywgc2VsZi5fb25fZm9jdXNfdXJsX2luKQogICAgICAgICAgICBzZWxmLmVu
:::dF91cmwuYmluZCgnPEZvY3VzT3V0PicsIHNlbGYuX29uX2ZvY3VzX3VybF9vdXQp
:::CiAgICAgICAgICAgIHNlbGYuZW50X3VybC5iaW5kKCc8UmV0dXJuPicsIGxhbWJk
:::YSBlOiBzZWxmLl9hY2Npb25fZGVzY2FyZ2FyKCkpCiAgICAgICAgICAgICMgdjIu
:::MjY6IGJ1c3F1ZWRhCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuYmluZCgnPEZv
:::Y3VzSW4+Jywgc2VsZi5fb25fYnVzcV9pbikKICAgICAgICAgICAgc2VsZi5lbnRf
:::YnVzcS5iaW5kKCc8Rm9jdXNPdXQ+Jywgc2VsZi5fb25fYnVzcV9vdXQpCiAgICAg
:::ICAgICAgIHNlbGYuZW50X2J1c3EuYmluZCgnPFJldHVybj4nLCBsYW1iZGEgZTog
:::c2VsZi5fYWNjaW9uX2J1c2NhcigpKQogICAgICAgICAgICBzZWxmLnRydl9idXNx
:::LmJpbmQoJzxEb3VibGUtMT4nLCBzZWxmLl9vbl9kb2JsZV9jbGlja19yZXMpCiAg
:::ICAgICAgICAgICMgdjIuMjg6IG1hbnRlbmVyIGVsIGNsaWMgaXpxdWllcmRvIDMg
:::cyBzb2JyZSB1bmEgZmlsYQogICAgICAgICAgICAjIGFicmUgc3UgVVJMIGVuIGVs
:::IG5hdmVnYWRvciBwcmVkZXRlcm1pbmFkbwogICAgICAgICAgICBzZWxmLnRydl9i
:::dXNxLmJpbmQoJzxCdXR0b25QcmVzcy0xPicsIHNlbGYuX29uX3ByZXNzX3JlcykK
:::ICAgICAgICAgICAgIyBUayBlbnRyZWdhIGNvbW8gwqtkb2JsZcK7IGxhIHNlZ3Vu
:::ZGEgcHVsc2FjaW9uIHF1ZSBsbGVnYQogICAgICAgICAgICAjIHJhcGlkbyAodGFt
:::YmllbiBjb24gZXZlbnRvcyBzaW50ZXRpY29zKTogbWFudGVuZXIgMyBzCiAgICAg
:::ICAgICAgICMgdHJhcyB1biBkb2JsZSBjbGljIGRlYmUgZnVuY2lvbmFyIGlndWFs
:::CiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuYmluZCgnPERvdWJsZS1CdXR0b25Q
:::cmVzcy0xPicsIHNlbGYuX29uX3ByZXNzX3JlcykKICAgICAgICAgICAgc2VsZi50
:::cnZfYnVzcS5iaW5kKCc8QnV0dG9uUmVsZWFzZS0xPicsIHNlbGYuX29uX3JlbGVh
:::c2VfcmVzKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmJpbmQoJzxCMS1Nb3Rp
:::b24+Jywgc2VsZi5fb25fbW90aW9uX3JlcykKICAgICAgICAgICAgc2VsZi5lbnRf
:::Y2FycGV0YS5iaW5kKCc8Rm9jdXNPdXQ+Jywgc2VsZi5fb25fY2FycGV0YV9lc2Ny
:::aXRhKQogICAgICAgICAgICBzZWxmLnByb3RvY29sKCdXTV9ERUxFVEVfV0lORE9X
:::Jywgc2VsZi5fYWxfY2VycmFyKQogICAgICAgICAgICBzZWxmLmJpbmQoJzxDb250
:::cm9sLXU+JywgbGFtYmRhIGU6IHNlbGYuX2FjY2lvbl9hY3R1YWxpemFyKCkpCiAg
:::ICAgICAgICAgIHNlbGYuYmluZCgnPENvbnRyb2wtbD4nLCBsYW1iZGEgZTogc2Vs
:::Zi5fbGltcGlhcl9sb2coKSkKICAgICAgICAgICAgc2VsZi5iaW5kKCc8Q29udHJv
:::bC1VPicsIGxhbWJkYSBlOiBzZWxmLl9hY2Npb25fYWN0dWFsaXphcigpKQoKICAg
:::ICAgICBkZWYgX29uX2ZvY3VzX3VybF9pbihzZWxmLCBfZT1Ob25lKToKICAgICAg
:::ICAgICAgaWYgc2VsZi5fZW5fcGxhY2Vob2xkZXI6CiAgICAgICAgICAgICAgICBz
:::ZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICAgICAgc2Vs
:::Zi5fZW5fcGxhY2Vob2xkZXIgPSBGYWxzZQogICAgICAgICAgICAgICAgc2VsZi5f
:::cmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKCiAgICAgICAgZGVmIF9vbl9mb2N1c191
:::cmxfb3V0KHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBpZiBub3Qgc2VsZi5l
:::bnRfdXJsLmdldCgpOgogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xk
:::ZXIgPSBUcnVlCiAgICAgICAgICAgICAgICBzZWxmLl9wb25lcl9wbGFjZWhvbGRl
:::cigpCiAgICAgICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIo
:::KQoKICAgICAgICBkZWYgX29uX3RlbWEoc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAg
:::ICAgIHNlbGYuX3RlbWFfYWN0dWFsID0gc2VsZi5jbWJfdGVtYS5nZXQoKQogICAg
:::ICAgICAgICBBSlVTVEVTWyd0ZW1hJ10gPSBzZWxmLl90ZW1hX2FjdHVhbAogICAg
:::ICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBzZWxmLl9hcGxp
:::Y2FyX3RlbWEoKQoKICAgICAgICBkZWYgX29uX2Zvcm1hdG8oc2VsZiwgX2U9Tm9u
:::ZSk6CiAgICAgICAgICAgIGZtdCA9IHNlbGYuX2ZtdF9hY3R1YWwoKQogICAgICAg
:::ICAgICBzZWxmLl9yZWNhcmdhcl9jYWxpZGFkZXMoZm10KQogICAgICAgICAgICBz
:::ZWxmLl9ndWFyZGFyKCkKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5j
:::b25maWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdJbnRyb2R1Y2UgdW5hIFVS
:::TCB5IHB1bHNhIEVzdGltYXIuJywKICAgICAgICAgICAgICAgIGZnPVRFTUFTW3Nl
:::bGYuX3RlbWFfYWN0dWFsXVsndGV4dG8nXSkKCiAgICAgICAgZGVmIF9mbXRfYWN0
:::dWFsKHNlbGYpOgogICAgICAgICAgICB0ZXh0byA9IHNlbGYuY21iX2Zvcm1hdG8u
:::Z2V0KCkKICAgICAgICAgICAgZm9yIGNsYXZlLCBmIGluIEZPUk1BVE9TLml0ZW1z
:::KCk6CiAgICAgICAgICAgICAgICBpZiBmWyd0ZXh0byddID09IHRleHRvOgogICAg
:::ICAgICAgICAgICAgICAgIHJldHVybiBjbGF2ZQogICAgICAgICAgICByZXR1cm4g
:::J0FBQycKCiAgICAgICAgZGVmIF9yZWNhcmdhcl9jYWxpZGFkZXMoc2VsZiwgY2xh
:::dmVfZm10LCBjYWxpZGFkX3ByZXZpYT1Ob25lKToKICAgICAgICAgICAgZiA9IEZP
:::Uk1BVE9TW2NsYXZlX2ZtdF0KICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZFsn
:::dmFsdWVzJ10gPSBmWydjYWxpZGFkZXMnXQogICAgICAgICAgICBpZiBjYWxpZGFk
:::X3ByZXZpYSBhbmQgY2FsaWRhZF9wcmV2aWEgaW4gZlsnY2FsaWRhZGVzJ106CiAg
:::ICAgICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLnNldChjYWxpZGFkX3ByZXZp
:::YSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYuY21iX2Nh
:::bGlkYWQuc2V0KGZbJ2RlZmVjdG8nXSkKICAgICAgICAgICAgQUpVU1RFU1snZm9y
:::bWF0byddID0gY2xhdmVfZm10CiAgICAgICAgICAgIEFKVVNURVNbJ2NhbGlkYWQn
:::XSA9IHNlbGYuY21iX2NhbGlkYWQuZ2V0KCkKCiAgICAgICAgZGVmIF9ndWFyZGFy
:::KHNlbGYpOgogICAgICAgICAgICBBSlVTVEVTWydmb3JtYXRvJ10gPSBzZWxmLl9m
:::bXRfYWN0dWFsKCkKICAgICAgICAgICAgQUpVU1RFU1snY2FsaWRhZCddID0gc2Vs
:::Zi5jbWJfY2FsaWRhZC5nZXQoKQogICAgICAgICAgICBBSlVTVEVTWydlbWJlYmVy
:::J10gPSBib29sKHNlbGYudmFyX2VtYmViZXIuZ2V0KCkpCiAgICAgICAgICAgIEFK
:::VVNURVNbJ2Rlc3Rpbm8nXSA9IHNlbGYuZW50X2NhcnBldGEuZ2V0KCkuc3RyaXAo
:::KQogICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQoKICAgICAgICBkZWYgX29u
:::X2NhcnBldGFfZXNjcml0YShzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgcCA9
:::IHJ1dGFfZXhwYW5kKHNlbGYuZW50X2NhcnBldGEuZ2V0KCkpCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgICAgICAgICAgICAgQUpVU1RFU1snZGVzdGlubyddID0g
:::c3RyKHApCiAgICAgICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAg
:::ICAgICBleGNlcHQgT1NFcnJvciBhcyBlOgogICAgICAgICAgICAgICAgc2VsZi5f
:::bG9nKGYnTm8gc2UgcHVkbyB1c2FyIGVzYSBjYXJwZXRhOiB7ZX0nLCAnZXJyb3In
:::KQoKICAgICAgICBkZWYgX2NhbWJpYXJfY2FycGV0YShzZWxmKToKICAgICAgICAg
:::ICAgYWN0dWFsID0gc2VsZi5lbnRfY2FycGV0YS5nZXQoKS5zdHJpcCgpIG9yIEFK
:::VVNURVNbJ2Rlc3Rpbm8nXQogICAgICAgICAgICBhY3QgPSBydXRhX2V4cGFuZChh
:::Y3R1YWwpCiAgICAgICAgICAgIG51ZXZhID0gZmlsZWRpYWxvZy5hc2tkaXJlY3Rv
:::cnkoCiAgICAgICAgICAgICAgICB0aXRsZT0nRWxpZ2UgbGEgY2FycGV0YSBkb25k
:::ZSBndWFyZGFyIGxhcyBkZXNjYXJnYXMnLAogICAgICAgICAgICAgICAgaW5pdGlh
:::bGRpcj1hY3QgaWYgYWN0LmlzX2RpcigpIGVsc2Ugc3RyKFBhdGguaG9tZSgpKSkK
:::ICAgICAgICAgICAgaWYgbm90IG51ZXZhOgogICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIFBhdGgobnVldmEpLm1r
:::ZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAgZXhj
:::ZXB0IE9TRXJyb3IgYXMgZToKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hv
:::d2Vycm9yKCdDYXJwZXRhIG5vIHbDoWxpZGEnLCBzdHIoZSkpCiAgICAgICAgICAg
:::ICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YS5kZWxldGUo
:::MCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuaW5zZXJ0KDAs
:::IG51ZXZhKQogICAgICAgICAgICBBSlVTVEVTWydkZXN0aW5vJ10gPSBudWV2YQog
:::ICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBzZWxmLl9s
:::b2coJ0NhcnBldGEgZGUgZ3VhcmRhZG86ICcgKyBudWV2YSwgJ2dyaXMnKQoKICAg
:::ICAgICBkZWYgX2FicmlyX2Rlc3Rpbm8oc2VsZik6CiAgICAgICAgICAgICMgdjIu
:::Mjg6IGV4cGFuZGlyIH4geSB2YXJpYWJsZXMgZGUgZW50b3JubyAoYW50ZXMgdW5h
:::IHJ1dGEKICAgICAgICAgICAgIyBjb24gfiBjcmVhYmEgdW5hIGNhcnBldGEgbGl0
:::ZXJhbCDCq34vLi4uwrsgcmVsYXRpdmEgeSBuYWRhCiAgICAgICAgICAgICMgc2Ug
:::YWJyaWEpIHkgYXZpc2FyIHNpIGVsIGdlc3RvciBkZSBhcmNoaXZvcyBubyBzZSBh
:::YnJpby4KICAgICAgICAgICAgcCA9IHJ1dGFfZXhwYW5kKHNlbGYuZW50X2NhcnBl
:::dGEuZ2V0KCkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHAubWtk
:::aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAgICBleGNl
:::cHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgaWYg
:::YWJyaXJfY2FycGV0YShwKToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnQ2Fy
:::cGV0YSBhYmllcnRhOiAnICsgc3RyKHApLCAnZ3JpcycpCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ05vIHNlIHB1ZG8gYWJyaXIg
:::bGEgY2FycGV0YSDCqycgKyBzdHIocCkKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICArICfCuzogbm8gaGF5IHhkZy1vcGVuL2dpbyBuaSBnZXN0b3IgZGUgYXJjaGl2
:::b3MuICcKICAgICAgICAgICAgICAgICAgICAgICAgICAnQWJyZSBsYSBydXRhIGEg
:::bWFubzsgbGFzIGRlc2NhcmdhcyBOTyBzZSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ3ZlbiBhZmVjdGFkYXMuJywgJ2F2aXNvJykKCiAgICAgICAgIyAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gb3BjaW9uZXMgKHYyLjI1
:::LCBhbWJvcyBTTykKICAgICAgICBkZWYgX2FicmlyX29wY2lvbmVzKHNlbGYpOgog
:::ICAgICAgICAgICB3ID0gZ2V0YXR0cihzZWxmLCAnX3dpbl9vcCcsIE5vbmUpCiAg
:::ICAgICAgICAgIGlmIHcgaXMgbm90IE5vbmUgYW5kIHcud2luZm9fZXhpc3RzKCk6
:::CiAgICAgICAgICAgICAgICB3LmRlaWNvbmlmeSgpCiAgICAgICAgICAgICAgICB3
:::LmxpZnQoKQogICAgICAgICAgICAgICAgdy5mb2N1c19mb3JjZSgpCiAgICAgICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFf
:::YWN0dWFsXQogICAgICAgICAgICB3ID0gdGsuVG9wbGV2ZWwoc2VsZikKICAgICAg
:::ICAgICAgc2VsZi5fd2luX29wID0gdwogICAgICAgICAgICBzZWxmLl9vcF93ZyA9
:::IHsnbGFiZWxzX3QnOiBbXSwgJ2xhYmVsc18yJzogW119CiAgICAgICAgICAgIHcu
:::dGl0bGUoJ09wY2lvbmVzIGRlIE11c2lrQUxBTicpCiAgICAgICAgICAgIHcuY29u
:::ZmlndXJlKGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIHcucmVzaXphYmxlKEZh
:::bHNlLCBGYWxzZSkKICAgICAgICAgICAgdy50cmFuc2llbnQoc2VsZikKICAgICAg
:::ICAgICAgbWFyY28gPSB0ay5GcmFtZSh3LCBiZz10Wydmb25kbyddKQogICAgICAg
:::ICAgICBtYXJjby5wYWNrKGZpbGw9J2JvdGgnLCBleHBhbmQ9VHJ1ZSwgcGFkeD0x
:::NCwgcGFkeT0xMikKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ21hcmNvJ10gPSBt
:::YXJjbwoKICAgICAgICAgICAgbCA9IHRrLkxhYmVsKG1hcmNvLCB0ZXh0PSdPcGNp
:::b25lcycsIGZvbnQ9c2VsZi5fZnUoJ2J0bl9nJyksCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICBhbmNob3I9J3cnKQogICAgICAgICAgICBsLnBhY2soYW5jaG9yPSd3
:::JykKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc190J10uYXBwZW5kKGwp
:::CiAgICAgICAgICAgIGwgPSB0ay5MYWJlbChtYXJjbywgYW5jaG9yPSd3JywganVz
:::dGlmeT0nbGVmdCcsIHdyYXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgZm9udD1zZWxmLl9mdSgndWknKSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRleHQ9ZidNdXNpa0FMQU4gdntBUFBfVn0gICDCtyAgIHByb2dyYW1hIGVu
:::OiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGYne0FQUF9ESVJ9JykK
:::ICAgICAgICAgICAgbC5wYWNrKGFuY2hvcj0ndycsIHBhZHk9KDIsIDEwKSkKICAg
:::ICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGwpCgogICAg
:::ICAgICAgICAjIC0tLSBncnVwbzogRGVzY2FyZ2FzIC0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGdkID0gdGsuTGFiZWxG
:::cmFtZShtYXJjbywgdGV4dD0nRGVzY2FyZ2FzJywgZm9udD1zZWxmLl9mdSgndWkn
:::KSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQn
:::LCBiZD0xKQogICAgICAgICAgICBnZC5wYWNrKGZpbGw9J3gnLCBwYWR5PTUpCiAg
:::ICAgICAgICAgIHNlbGYuX29wX3dnWydnZCddID0gZ2QKICAgICAgICAgICAgc2Vs
:::Zi5fb3BfbGJsX2NhcnBldGEgPSB0ay5MYWJlbChnZCwgYW5jaG9yPSd3JywganVz
:::dGlmeT0nbGVmdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSkKICAgICAg
:::ICAgICAgc2VsZi5fb3BfbGJsX2NhcnBldGEuZ3JpZChyb3c9MCwgY29sdW1uPTAs
:::IGNvbHVtbnNwYW49MywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5PSg4LCAyKSkKICAgICAgICAg
:::ICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc190J10uYXBwZW5kKHNlbGYuX29wX2xibF9j
:::YXJwZXRhKQogICAgICAgICAgICBmb3AgPSB0ay5GcmFtZShnZCwgYmc9dFsnZm9u
:::ZG8nXSkKICAgICAgICAgICAgZm9wLmdyaWQocm93PTEsIGNvbHVtbj0wLCBjb2x1
:::bW5zcGFuPTMsIHN0aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAg
:::ICAgIHBhZHk9KDIsIDQpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snZm9wJ10g
:::PSBmb3AKICAgICAgICAgICAgc2VsZi5fYm90b24oZm9wLCAnQWJyaXIgY2FycGV0
:::YSBkZSBtw7pzaWNhJywKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fb3Bf
:::YWJyaXJfY2FycGV0YSkuZ3JpZChyb3c9MCwgY29sdW1uPTAsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5
:::PSd3JywgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5fYm90b24oZm9wLCAnQ2Ft
:::YmlhciBjYXJwZXRhIGRlIGRlc2Nhcmdhcy4uLicsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIHNlbGYuX29wX2NhbWJpYXJfY2FycGV0YSkuZ3JpZChyb3c9MCwgY29s
:::dW1uPTEsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBzdGlja3k9J3cnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD0oOCwgMCksIGlw
:::YWR5PTMpCiAgICAgICAgICAgIHNlbGYuX2JvdG9uKGZvcCwgJ1Jlc3RhYmxlY2Vy
:::IGNhcnBldGEgcG9yIGRlZmVjdG8nLAogICAgICAgICAgICAgICAgICAgICAgICBz
:::ZWxmLl9vcF9yZXNldF9jYXJwZXRhKS5ncmlkKHJvdz0xLCBjb2x1bW49MCwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBjb2x1bW5zcGFuPTIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBw
:::YWR5PSg4LCAwKSkKICAgICAgICAgICAgbCA9IHRrLkxhYmVsKGdkLCBhbmNob3I9
:::J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgdGV4dD0nTGEgbcO6c2ljYSBzZSBndWFyZGEgZGlyZWN0YW1l
:::bnRlIGVuIGVzYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdjYXJw
:::ZXRhLCBzaW4gc3ViY2FycGV0YXMuJykKICAgICAgICAgICAgbC5ncmlkKHJvdz0y
:::LCBjb2x1bW49MCwgY29sdW1uc3Bhbj0zLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAg
:::ICAgICAgICAgICAgICAgICBwYWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5f
:::b3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBn
:::cnVwbzogUHJvZ3JhbWEgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tCiAgICAgICAgICAgIGdwID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4
:::dD0nUHJvZ3JhbWEnLCBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAg
:::ICAgIGdwLnBhY2soZmlsbD0neCcsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5f
:::b3Bfd2dbJ2dwJ10gPSBncAogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdCA9
:::IHRrLkxhYmVsKGdwLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUy
:::MCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdC5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9
:::KDgsIDIpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBl
:::bmQoc2VsZi5fb3BfbGJsX2luc3QpCiAgICAgICAgICAgIGZwciA9IHRrLkZyYW1l
:::KGdwLCBiZz10Wydmb25kbyddKQogICAgICAgICAgICBmcHIuZ3JpZChyb3c9MSwg
:::Y29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAg
:::ICAgICAgICAgICAgICAgICBwYWR5PSgyLCA0KSkKICAgICAgICAgICAgc2VsZi5f
:::b3Bfd2dbJ2ZwciddID0gZnByCiAgICAgICAgICAgIHNlbGYuX2JvdG9uKGZwciwg
:::J0FjdHVhbGl6YXIgLyByZXBhcmFyIHByb2dyYW1hLi4uJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5fb3BjaW9uZXNfcmVpbnN0YWxhcikuZ3JpZChyb3c9
:::MCwgY29sdW1uPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAg
:::ICAgICAgbCA9IHRrLkxhYmVsKGdwLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0
:::Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD0n
:::QWJyZSBlbCBpbnN0YWxhZG9yIGVuIHVuYSB2ZW50YW5hIG51ZXZhOiAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdidXNjYSB2ZXJzaW9uZXMgbnVldmFz
:::LCBpbnN0YWxhIGxvIHF1ZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdmYWx0ZSAoeXQtZGxwLCBGRm1wZWcuLi4pIHkgcmVwYXJhIGxvcyAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdpY29ub3MgeSBlbCBjb21hbmRvLiBF
:::c3RhIHZlbnRhbmEgc2UgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::Y2llcnJhIHkgZWwgcHJvZ3JhbWEgc2UgYWJyZSBkZSBudWV2byAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdzb2xvLicpCiAgICAgICAgICAgIGwuZ3Jp
:::ZChyb3c9MiwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFk
:::eD04LAogICAgICAgICAgICAgICAgICAgcGFkeT0oMiwgOCkpCiAgICAgICAgICAg
:::IHNlbGYuX29wX3dnWydsYWJlbHNfMiddLmFwcGVuZChsKQoKICAgICAgICAgICAg
:::IyAtLS0gZ3J1cG86IERlc2luc3RhbGFyIChTSUVNUFJFIGVsIMO6bHRpbW8pIC0t
:::LS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ3ogPSB0ay5MYWJlbEZyYW1lKG1h
:::cmNvLCB0ZXh0PSdEZXNpbnN0YWxhcicsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9
:::MSkKICAgICAgICAgICAgZ3oucGFjayhmaWxsPSd4JywgcGFkeT0oNSwgMCkpCiAg
:::ICAgICAgICAgIHNlbGYuX29wX3dnWydneiddID0gZ3oKICAgICAgICAgICAgYmRl
:::cyA9IHRrLkJ1dHRvbihneiwgdGV4dD0nRGVzaW5zdGFsYXIgTXVzaWtBTEFOLi4u
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb21tYW5kPXNlbGYuX29w
:::Y2lvbmVzX2Rlc2luc3RhbGFyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGZvbnQ9c2VsZi5fZnUoJ2J0bicpLCByZWxpZWY9J2ZsYXQnLCBiZD0wLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGN1cnNvcj0naGFuZDInLCBiZz0nI2Ew
:::MzAzMCcsIGZnPScjZmZmZmZmJywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBhY3RpdmViYWNrZ3JvdW5kPScjYzA0MzQzJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZvY3Vz
:::PTApCiAgICAgICAgICAgIGJkZXMuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNr
:::eT0ndycsIHBhZHg9OCwgcGFkeT0oOCwgMiksCiAgICAgICAgICAgICAgICAgICAg
:::ICBpcGFkeT0zLCBpcGFkeD04KQogICAgICAgICAgICBiZGVzLmJpbmQoJzxFbnRl
:::cj4nLCBsYW1iZGEgZSwgYj1iZGVzOiBiLmNvbmZpZ3VyZShiZz0nI2MwNDM0Mycp
:::KQogICAgICAgICAgICBiZGVzLmJpbmQoJzxMZWF2ZT4nLCBsYW1iZGEgZSwgYj1i
:::ZGVzOiBiLmNvbmZpZ3VyZShiZz0nI2EwMzAzMCcpKQogICAgICAgICAgICBpZiBv
:::cy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICB0eHRfYiA9ICgnQm9ycmEg
:::ZWwgcHJvZ3JhbWEgeSBzdXMgZGF0b3MgKGluY2x1aWRvcyBzdSAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnUHl0aG9uIHkgc3UgRkZtcGVnIHBvcnTDoXRpbGVz
:::KSB5IGVsIGluc3RhbGFkb3IgJwogICAgICAgICAgICAgICAgICAgICAgICAgJy5i
:::YXQuIFR1IG3DunNpY2EgZGVzY2FyZ2FkYSBOTyBzZSB0b2NhLicpCiAgICAgICAg
:::ICAgIGVsc2U6CiAgICAgICAgICAgICAgICB0eHRfYiA9ICgnQm9ycmEgZWwgcHJv
:::Z3JhbWEsIGVsIGluc3RhbGFkb3IsIGVsIGljb25vIGRlbCAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnZXNjcml0b3JpbywgbGEgZW50cmFkYSBkZWwgbWVuw7os
:::IGVsIGNvbWFuZG8gJwogICAgICAgICAgICAgICAgICAgICAgICAgJ8KrbXVzaWth
:::bGFuwrsgeSBsb3MgYWp1c3Rlcy4gVHUgbcO6c2ljYSBkZXNjYXJnYWRhICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdOTyBzZSB0b2NhLicpCiAgICAgICAgICAg
:::IGwgPSB0ay5MYWJlbChneiwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsIHdy
:::YXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxm
:::Ll9mdSgndWknKSwKICAgICAgICAgICAgICAgICAgICAgICAgIHRleHQ9dHh0X2Ip
:::CiAgICAgICAgICAgIGwuZ3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49
:::Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgcGFkeT0o
:::MiwgOCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydsYWJlbHNfMiddLmFwcGVu
:::ZChsKQoKICAgICAgICAgICAgc2VsZi5fb3BfcmVmcmVzY2FyKCkKICAgICAgICAg
:::ICAgc2VsZi5fYXBsaWNhcl90ZW1hX29wY2lvbmVzKCkKICAgICAgICAgICAgIyB2
:::Mi4yNjogcmVnaXN0cmFyIGxhcyBmdWVudGVzIGRlIGVzdGEgdmVudGFuYSBwYXJh
:::IGVsIGNhbWJpbwogICAgICAgICAgICAjIGRlIHRlbWEgZW4gdml2bwogICAgICAg
:::ICAgICBzZWxmLl9yZWdpc3RyYXJfZnVlbnRlcyh3KQoKICAgICAgICBkZWYgX29w
:::X3JlZnJlc2NhcihzZWxmKToKICAgICAgICAgICAgdyA9IGdldGF0dHIoc2VsZiwg
:::J193aW5fb3AnLCBOb25lKQogICAgICAgICAgICBpZiB3IGlzIE5vbmUgb3Igbm90
:::IHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
:::ICAgICAgc2VsZi5fb3BfbGJsX2NhcnBldGEuY29uZmlndXJlKAogICAgICAgICAg
:::ICAgICAgdGV4dD0nQ2FycGV0YSBkZSBkZXNjYXJnYXMgYWN0dWFsOlxuJwogICAg
:::ICAgICAgICAgICAgICAgICArIHN0cihBSlVTVEVTLmdldCgnZGVzdGlubycsICcn
:::KSkpCiAgICAgICAgICAgIGluc3QgPSBzZWxmLl9ydXRhX2luc3RhbGFkb3IoKQog
:::ICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdC5jb25maWd1cmUoCiAgICAgICAg
:::ICAgICAgICB0ZXh0PSdJbnN0YWxhZG9yOiAnICsgKGluc3QgaWYgaW5zdCBlbHNl
:::ICdubyBlbmNvbnRyYWRvJykpCgogICAgICAgIGRlZiBfb3BfYWJyaXJfY2FycGV0
:::YShzZWxmKToKICAgICAgICAgICAgc2VsZi5fYWJyaXJfZGVzdGlubygpCiAgICAg
:::ICAgICAgIHNlbGYuX29wX3JlZnJlc2NhcigpCgogICAgICAgIGRlZiBfb3BfY2Ft
:::Ymlhcl9jYXJwZXRhKHNlbGYpOgogICAgICAgICAgICBzZWxmLl9jYW1iaWFyX2Nh
:::cnBldGEoKQogICAgICAgICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQoKICAgICAg
:::ICBkZWYgX29wX3Jlc2V0X2NhcnBldGEoc2VsZik6CiAgICAgICAgICAgIHBvcl9k
:::ZWZlY3RvID0gX2Rlc3Rpbm9fcG9yX2RlZmVjdG8oKQogICAgICAgICAgICBBSlVT
:::VEVTWydkZXN0aW5vJ10gPSBzdHIocG9yX2RlZmVjdG8pCiAgICAgICAgICAgIGd1
:::YXJkYXJfYWp1c3RlcygpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZGVs
:::ZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2Vy
:::dCgwLCBzdHIocG9yX2RlZmVjdG8pKQogICAgICAgICAgICBzZWxmLl9sb2coJ0Nh
:::cnBldGEgZGUgZ3VhcmRhZG8gcmVzdGFibGVjaWRhOiAnCiAgICAgICAgICAgICAg
:::ICAgICAgICArIHN0cihwb3JfZGVmZWN0byksICdncmlzJykKICAgICAgICAgICAg
:::c2VsZi5fb3BfcmVmcmVzY2FyKCkKCiAgICAgICAgZGVmIF9hcGxpY2FyX3RlbWFf
:::b3BjaW9uZXMoc2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdf
:::d2luX29wJywgTm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBOb25lIG9yIG5vdCB3
:::LndpbmZvX2V4aXN0cygpOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAgICAgd2cg
:::PSBnZXRhdHRyKHNlbGYsICdfb3Bfd2cnLCB7fSkKICAgICAgICAgICAgZm9yIGsg
:::aW4gKCdtYXJjbycsICdnZCcsICdncCcsICdneicsICdmb3AnLCAnZnByJyk6CiAg
:::ICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgd2dba10uY29u
:::ZmlndXJlKGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgZm9y
:::IGsgaW4gKCdnZCcsICdncCcsICdneicpOgogICAgICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgICAgIHdnW2tdLmNvbmZpZ3VyZShiZz10Wydmb25kbydd
:::LCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBmb3IgbGJs
:::IGluIHdnLmdldCgnbGFiZWxzX3QnLCAoKSk6CiAgICAgICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICAgICAgbGJsLmNvbmZpZ3VyZShiZz10Wydmb25kbydd
:::LCBmZz10Wyd0ZXh0byddKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGZvciBsYmwg
:::aW4gd2cuZ2V0KCdsYWJlbHNfMicsICgpKToKICAgICAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgICAgICBsYmwuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10s
:::IGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICBwYXNzCgogICAgICAgIGRlZiBfcnV0YV9p
:::bnN0YWxhZG9yKHNlbGYpOgogICAgICAgICAgICBwID0gc3RyKEFKVVNURVMuZ2V0
:::KCdpbnN0YWxhZG9yJykgb3IgJycpLnN0cmlwKCkKICAgICAgICAgICAgaWYgcCBh
:::bmQgUGF0aChwKS5pc19maWxlKCk6CiAgICAgICAgICAgICAgICByZXR1cm4gcAog
:::ICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICBm
:::b3IgZCBpbiAoUGF0aC5ob21lKCkgLyAnRG93bmxvYWRzJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBQYXRoLmhvbWUoKSAvICdEZXNjYXJnYXMnLCBQYXRoLmhv
:::bWUoKSk6CiAgICAgICAgICAgICAgICAgICAgYyA9IGQgLyAnRGVzY2FyZ2Fkb3JN
:::dXNpY2EuYmF0JwogICAgICAgICAgICAgICAgICAgIGlmIGMuaXNfZmlsZSgpOgog
:::ICAgICAgICAgICAgICAgICAgICAgICByZXR1cm4gc3RyKGMpCiAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICBjID0gUGF0aC5ob21lKCkgLyAnTXVzaWtB
:::TEFOLnNoJwogICAgICAgICAgICAgICAgaWYgYy5pc19maWxlKCk6CiAgICAgICAg
:::ICAgICAgICAgICAgcmV0dXJuIHN0cihjKQogICAgICAgICAgICByZXR1cm4gTm9u
:::ZQoKICAgICAgICBkZWYgX2J1c2Nhcl90ZXJtaW5hbChzZWxmKToKICAgICAgICAg
:::ICAgZm9yIHQgaW4gKCdxdGVybWluYWwnLCAna29uc29sZScsICdnbm9tZS10ZXJt
:::aW5hbCcsCiAgICAgICAgICAgICAgICAgICAgICAneGZjZTQtdGVybWluYWwnLCAn
:::bWF0ZS10ZXJtaW5hbCcsICdseHRlcm1pbmFsJywKICAgICAgICAgICAgICAgICAg
:::ICAgICd0ZXJtaW5hdG9yJywgJ2FsYWNyaXR0eScsICdraXR0eScsICd0aWxpeCcs
:::ICd4dGVybScsCiAgICAgICAgICAgICAgICAgICAgICAneC10ZXJtaW5hbC1lbXVs
:::YXRvcicpOgogICAgICAgICAgICAgICAgcCA9IHNodXRpbC53aGljaCh0KQogICAg
:::ICAgICAgICAgICAgaWYgcDoKICAgICAgICAgICAgICAgICAgICByZXR1cm4gcAog
:::ICAgICAgICAgICByZXR1cm4gTm9uZQoKICAgICAgICBkZWYgX29wY2lvbmVzX3Jl
:::aW5zdGFsYXIoc2VsZik6CiAgICAgICAgICAgIGluc3QgPSBzZWxmLl9ydXRhX2lu
:::c3RhbGFkb3IoKQogICAgICAgICAgICBpZiBub3QgaW5zdDoKICAgICAgICAgICAg
:::ICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKAogICAgICAgICAgICAgICAgICAgICdB
:::Y3R1YWxpemFyIC8gcmVwYXJhcicsCiAgICAgICAgICAgICAgICAgICAgJ05vIGVu
:::Y3VlbnRybyBlbCBpbnN0YWxhZG9yIGRlIE11c2lrQUxBTi5cblxuJwogICAgICAg
:::ICAgICAgICAgICAgICsgKCdWdWVsdmUgYSBkZXNjYXJnYXIgZWwgYXJjaGl2byAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdC4n
:::CiAgICAgICAgICAgICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQnIGVsc2UK
:::ICAgICAgICAgICAgICAgICAgICAgICAnVnVlbHZlIGEgaW5zdGFsYXJsbyBjb24g
:::ZWwgY29tYW5kbyBkZSB1biBzb2xvICcKICAgICAgICAgICAgICAgICAgICAgICAn
:::cGFzbyBkZSBsYSBww6FnaW5hIGRlbCBwcm95ZWN0by4nKSkKICAgICAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgICAgICByID0gbWVzc2FnZWJveC5hc2t5ZXNubygK
:::ICAgICAgICAgICAgICAgICdBY3R1YWxpemFyIC8gcmVwYXJhcicsCiAgICAgICAg
:::ICAgICAgICAnU2UgYWJyaXLDoSBlbCBpbnN0YWxhZG9yIGVuIHVuYSB2ZW50YW5h
:::IG51ZXZhOlxuJwogICAgICAgICAgICAgICAgKyBpbnN0ICsgJ1xuXG4nCiAgICAg
:::ICAgICAgICAgICAnQ29tcHJ1ZWJhIHNpIGhheSB2ZXJzacOzbiBudWV2YSwgaW5z
:::dGFsYSBsbyBxdWUgZmFsdGUgeSAnCiAgICAgICAgICAgICAgICAncmVwYXJhIGVs
:::IHByb2dyYW1hLiBBbCB0ZXJtaW5hciwgTXVzaWtBTEFOIHNlIGFicmUgZGUgJwog
:::ICAgICAgICAgICAgICAgJ251ZXZvIHkgZXN0YSB2ZW50YW5hIHNlIGNpZXJyYS5c
:::blxuwr9Db250aW51YXI/JykKICAgICAgICAgICAgaWYgbm90IHI6CiAgICAgICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::aWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgICAgICAgICAgICAgIHN1YnByb2Nl
:::c3MuUG9wZW4oWydjbWQnLCAnL2MnLCAnc3RhcnQnLCAnJywgaW5zdF0sCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjbG9zZV9mZHM9VHJ1ZSkK
:::ICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgdGVybSA9
:::IHNlbGYuX2J1c2Nhcl90ZXJtaW5hbCgpCiAgICAgICAgICAgICAgICAgICAgaWYg
:::bm90IHRlcm06CiAgICAgICAgICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hv
:::d2Vycm9yKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIg
:::LyByZXBhcmFyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBl
:::bmNvbnRyw7MgbmluZ3VuYSB0ZXJtaW5hbC4gw4FicmVsbyAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnZGVzZGUgdHUgdGVybWluYWw6XG4gIGJhc2ggIicg
:::KyBpbnN0ICsgJyInKQogICAgICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAg
:::ICAgICAgICAgICAgICAgICBvcmRlbiA9ICgnYmFzaCAiJDAiOyByYz0kPzsgaWYg
:::WyAkcmMgLW5lIDAgXTsgdGhlbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2VjaG87IHJlYWQgLXIgLXAgIltNdXNpa0FMQU5dIFB1bHNhIEVudGVyICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAncGFyYSBjZXJyYXIgZXN0YSB2
:::ZW50YW5hLi4uIiBfOyBmaTsgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdleGl0ICRyYycpCiAgICAgICAgICAgICAgICAgICAgaWYgUGF0aCh0ZXJtKS5u
:::YW1lID09ICdnbm9tZS10ZXJtaW5hbCc6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHN1YnByb2Nlc3MuUG9wZW4oW3Rlcm0sICctLScsICdiYXNoJywgJy1jJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgb3JkZW4sIGlu
:::c3RdLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0
:::YXJ0X25ld19zZXNzaW9uPVRydWUpCiAgICAgICAgICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbdGVybSwg
:::Jy1lJywgJ2Jhc2gnLCAnLWMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBvcmRlbiwgaW5zdF0sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAg
:::bWVzc2FnZWJveC5zaG93ZXJyb3IoJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBwdWRvIGFi
:::cmlyIGVsIGluc3RhbGFkb3I6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICsgc3RyKGUpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAg
:::ICAgICAgIHNlbGYuZGVzdHJveSgpCiAgICAgICAgICAgIG9zLl9leGl0KDApCgog
:::ICAgICAgIGRlZiBfb3BjaW9uZXNfZGVzaW5zdGFsYXIoc2VsZik6CiAgICAgICAg
:::ICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAgICAgICAgIGJhc2UgPSBv
:::cy5lbnZpcm9uLmdldCgnQVBQREFUQScpIG9yIHN0cigKICAgICAgICAgICAgICAg
:::ICAgICBQYXRoLmhvbWUoKSAvICdBcHBEYXRhJyAvICdSb2FtaW5nJykKICAgICAg
:::ICAgICAgICAgIGRldGFsbGUgPSAoJyDCtyBFbCBwcm9ncmFtYSB5IHN1cyBkYXRv
:::czogJwogICAgICAgICAgICAgICAgICAgICAgICAgICArIHN0cihQYXRoKGJhc2Up
:::IC8gJ011c2lrQUxBTicpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICsgJyAo
:::aW5jbHV5ZSBzdSBQeXRob24geSBzdSBGRm1wZWcgcG9ydMOhdGlsZXMpJykKICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGRldGFsbGUgPSAoJyDCtyBF
:::bCBwcm9ncmFtYTogJyArIHN0cihBUFBfRElSKSArCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdcbiDCtyBFbCBpbnN0YWxhZG9yOiAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICsgc3RyKHNlbGYuX3J1dGFfaW5zdGFsYWRvcigpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIG9yIFBhdGguaG9tZSgpIC8gJ011
:::c2lrQUxBTi5zaCcpICsKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3
:::IEVsIGljb25vIGRlbCBlc2NyaXRvcmlvIHkgbGEgZW50cmFkYSBkZWwgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnbWVuw7ogZGUgYXBsaWNhY2lvbmVzJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnXG4gwrcgRWwgY29tYW5kbyDCq211
:::c2lrYWxhbsK7IChmaXNoIHkgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::fi8ubG9jYWwvYmluKScKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3
:::IExvcyBhanVzdGVzIGd1YXJkYWRvcycpCiAgICAgICAgICAgIHIgPSBtZXNzYWdl
:::Ym94LmFza3llc25vKAogICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFyIE11c2lr
:::QUxBTicsCiAgICAgICAgICAgICAgICAnwr9TZWd1cm8gcXVlIHF1aWVyZXMgREVT
:::SU5TVEFMQVIgTXVzaWtBTEFOP1xuXG4nCiAgICAgICAgICAgICAgICAnU2UgZWxp
:::bWluYXLDoTpcbicgKyBkZXRhbGxlICsgJ1xuXG4nCiAgICAgICAgICAgICAgICAn
:::VHUgbcO6c2ljYSBkZXNjYXJnYWRhIE5PIHNlIHRvY2EuIEVzdGEgdmVudGFuYSBz
:::ZSBjZXJyYXLDoSAnCiAgICAgICAgICAgICAgICAnYWwgdGVybWluYXI7IHBhcmEg
:::dm9sdmVyIGEgdXNhciBlbCBwcm9ncmFtYSwgaW5zdMOhbGFsbyAnCiAgICAgICAg
:::ICAgICAgICAnZGUgbnVldm8gY29tbyBsYSBwcmltZXJhIHZlei5cblxuwr9Db250
:::aW51YXI/JykKICAgICAgICAgICAgaWYgbm90IHI6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgZmFsbG9zID0gX2Rlc2luc3RhbGFyX3Byb2dyYW1h
:::KCkKICAgICAgICAgICAgaWYgZmFsbG9zIGFuZCBvcy5uYW1lICE9ICdudCc6CiAg
:::ICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3d3YXJuaW5nKAogICAgICAgICAg
:::ICAgICAgICAgICdEZXNpbnN0YWxhZG8gKGNvbiBhdmlzb3MpJywKICAgICAgICAg
:::ICAgICAgICAgICAnTXVzaWtBTEFOIHNlIGhhIGRlc2luc3RhbGFkbywgcGVybyBu
:::byBzZSBwdWRpZXJvbiAnCiAgICAgICAgICAgICAgICAgICAgJ2JvcnJhciBlc3Rv
:::cyBhcmNoaXZvcyAoYsOzcnJhbG9zIGEgbWFubyBzaSBxdWllcmVzKTpcblxuJwog
:::ICAgICAgICAgICAgICAgICAgICsgJ1xuJy5qb2luKCcgwrcgJyArIGYgZm9yIGYg
:::aW4gZmFsbG9zWzo4XSkpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICBtZXNzYWdlYm94LnNob3dpbmZvKAogICAgICAgICAgICAgICAgICAgICdEZXNp
:::bnN0YWxhZG8nLAogICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4gc2UgaGEg
:::ZGVzaW5zdGFsYWRvLlxuXG7CoUhhc3RhIHByb250byEnKQogICAgICAgICAgICBp
:::ZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICBfbGltcGllemFfZGlm
:::ZXJpZGFfd2luZG93cygpCiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgpCiAgICAg
:::ICAgICAgIG9zLl9leGl0KDApCgogICAgICAgIGRlZiBfYWxfY2VycmFyKHNlbGYp
:::OgogICAgICAgICAgICBpZiBzZWxmLl9vY3VwYWRvIGFuZCBub3QgbWVzc2FnZWJv
:::eC5hc2tva2NhbmNlbCgKICAgICAgICAgICAgICAgICAgICAnU2FsaXInLCAnSGF5
:::IHVuYSB0YXJlYSBlbiBjdXJzby4gJwogICAgICAgICAgICAgICAgICAgICfCv1Nl
:::Z3VybyBxdWUgcXVpZXJlcyBzYWxpcj8nKToKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICBzZWxmLmRlc3Ryb3koKQoKICAgICAgICAjIC0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSByZWdpc3Ry
:::byAobG9nKQogICAgICAgIGRlZiBfbG9nKHNlbGYsIG1zZywgdGFnPSdpbmZvJyk6
:::CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoc3RhdGU9J25vcm1h
:::bCcpCiAgICAgICAgICAgIG5fbGluZWFzID0gaW50KHNlbGYudHh0X2xvZy5pbmRl
:::eCgnZW5kLTFjJykuc3BsaXQoJy4nKVswXSkKICAgICAgICAgICAgaWYgbl9saW5l
:::YXMgPiA5MDA6CiAgICAgICAgICAgICAgICBzZWxmLnR4dF9sb2cuZGVsZXRlKCcx
:::LjAnLCAnMjAwLjAnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuaW5zZXJ0KCdl
:::bmQnLCBzdHIobXNnKSArICdcbicsIHRhZykKICAgICAgICAgICAgc2VsZi50eHRf
:::bG9nLnNlZSgnZW5kJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3Vy
:::ZShzdGF0ZT0nZGlzYWJsZWQnKQoKICAgICAgICBkZWYgX2xpbXBpYXJfbG9nKHNl
:::bGYpOgogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdu
:::b3JtYWwnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuZGVsZXRlKCcxLjAnLCAn
:::ZW5kJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0n
:::ZGlzYWJsZWQnKQoKICAgICAgICBkZWYgX2JvbWJlYXJfY29sYShzZWxmKToKICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgd2hpbGUgVHJ1ZToKICAgICAg
:::ICAgICAgICAgICAgICBldiA9IHNlbGYuY29sYS5nZXRfbm93YWl0KCkKICAgICAg
:::ICAgICAgICAgICAgICB0aXBvID0gZXZbMF0KICAgICAgICAgICAgICAgICAgICBp
:::ZiB0aXBvID09ICdsb2cnOgogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9s
:::b2coZXZbMV0sIGV2WzJdKQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9
:::PSAncHJvZyc6CiAgICAgICAgICAgICAgICAgICAgICAgIHBjdCwgdGV4dG8gPSBl
:::dlsxXSwgZXZbMl0KICAgICAgICAgICAgICAgICAgICAgICAgaWYgcGN0IGlzIE5v
:::bmU6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3Ao
:::KQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1
:::cmUobW9kZT0naW5kZXRlcm1pbmF0ZScpCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLmJhcnJhLnN0YXJ0KDYwKQogICAgICAgICAgICAgICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5z
:::dG9wKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuY29u
:::ZmlndXJlKG1vZGU9J2RldGVybWluYXRlJykKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKHZhbHVlPW1heCgwLCBtaW4oMTAw
:::LCBwY3QpKSkKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRv
:::LmNvbmZpZ3VyZSh0ZXh0PXRleHRvKQogICAgICAgICAgICAgICAgICAgIGVsaWYg
:::dGlwbyA9PSAnZXN0aW1hY2lvbic6CiAgICAgICAgICAgICAgICAgICAgICAgIHNl
:::bGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgdGV4dD1ldlsxXSwgZmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxd
:::WydhY2VudG8nXSkKICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ3Jl
:::c3VsdGFkb3MnOgogICAgICAgICAgICAgICAgICAgICAgICAjIHYyLjI2OiBsbGVn
:::YW4gbG9zIHJlc3VsdGFkb3MgZGUgbGEgYnVzcXVlZGEKICAgICAgICAgICAgICAg
:::ICAgICAgICAgc2VsZi5fbW9zdHJhcl9yZXN1bHRhZG9zKGV2WzFdLCBldlsyXSkK
:::ICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ3ByZWd1bnRhcic6CiAg
:::ICAgICAgICAgICAgICAgICAgICAgICMgdjIuMTQ6IGVsIGhpbG8gZGUgZGVzY2Fy
:::Z2EgcGlkZSB1bmEgZGVjaXNpb24gYWwKICAgICAgICAgICAgICAgICAgICAgICAg
:::IyB1c3VhcmlvIChyZWludGVudGFyIGNvbiBjYWxpZGFkIG1hcyBiYWphKS4gTGEK
:::ICAgICAgICAgICAgICAgICAgICAgICAgIyByZXNwdWVzdGEgdmlhamEgcG9yIGxh
:::IGNvbGEgcXVlIHRyYWUgZWwgZXZlbnRvLgogICAgICAgICAgICAgICAgICAgICAg
:::ICBfLCB0aXR1bG8sIHRleHRvLCByZXNwID0gZXYKICAgICAgICAgICAgICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgciA9IG1lc3Nh
:::Z2Vib3guYXNreWVzbm8odGl0dWxvLCB0ZXh0bykKICAgICAgICAgICAgICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHIgPSBGYWxzZQogICAgICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICByZXNwLnB1dF9ub3dhaXQoYm9vbChyKSkK
:::ICAgICAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgICAgICAgICBl
:::bGlmIHRpcG8gPT0gJ2Zpbic6CiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYu
:::X2Zpbl90YXJlYShldlsxXSwgZXZbMl0sIGV2WzNdIGlmIGxlbihldikgPiAzIGVs
:::c2UgJycpCiAgICAgICAgICAgIGV4Y2VwdCBxdWV1ZS5FbXB0eToKICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgc2VsZi5hZnRlcig4MCwgc2VsZi5fYm9t
:::YmVhcl9jb2xhKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSB0YXJlYXMKICAgICAgICBkZWYgX2hhYmls
:::aXRhcl9hY2Npb25lcyhzZWxmLCBvbiwgZ3J1cG89Tm9uZSk6CiAgICAgICAgICAg
:::IGlmIG9uOgogICAgICAgICAgICAgICAgIyBmaW4gZGUgdGFyZWE6IFRPRE8gdnVl
:::bHZlIGEgZXN0YXIgYWN0aXZvCiAgICAgICAgICAgICAgICBub21icmVzID0gc2V0
:::KCkKICAgICAgICAgICAgICAgIGZvciBnIGluIEdSVVBPU19BQ0NJT04udmFsdWVz
:::KCk6CiAgICAgICAgICAgICAgICAgICAgbm9tYnJlcy51cGRhdGUoZykKICAgICAg
:::ICAgICAgICAgIGVzdGFkbywgY3Vyc29yID0gJ25vcm1hbCcsICdoYW5kMicKICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIG5vbWJyZXMgPSBzZXQoR1JV
:::UE9TX0FDQ0lPTi5nZXQoZ3J1cG8sICgpKSkKICAgICAgICAgICAgICAgIGVzdGFk
:::bywgY3Vyc29yID0gJ2Rpc2FibGVkJywgJ2Fycm93JwogICAgICAgICAgICBmb3Ig
:::bm9tYnJlIGluIG5vbWJyZXM6CiAgICAgICAgICAgICAgICBiID0gZ2V0YXR0cihz
:::ZWxmLCBub21icmUsIE5vbmUpCiAgICAgICAgICAgICAgICBpZiBiIGlzIG5vdCBO
:::b25lIGFuZCBiLndpbmZvX2V4aXN0cygpOgogICAgICAgICAgICAgICAgICAgIGIu
:::Y29uZmlndXJlKHN0YXRlPWVzdGFkbywgY3Vyc29yPWN1cnNvcikKCiAgICAgICAg
:::ZGVmIF9pbmljaWFyKHNlbGYsIG9iamV0aXZvLCBjZmcsIHRleHRvLCBncnVwbz0n
:::ZGVzY2FyZ2EnKToKICAgICAgICAgICAgaWYgc2VsZi5fb2N1cGFkbzoKICAgICAg
:::ICAgICAgICAgIHNlbGYuX2xvZygnWWEgaGF5IHVuYSB0YXJlYSBlbiBjdXJzbzsg
:::ZXNwZXJhIGEgcXVlICcKICAgICAgICAgICAgICAgICAgICAgICAgICAndGVybWlu
:::ZS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAg
:::ICAgICAgIHNlbGYuX29jdXBhZG8gPSBUcnVlCiAgICAgICAgICAgIHNlbGYuX2hh
:::YmlsaXRhcl9hY2Npb25lcyhGYWxzZSwgZ3J1cG8pCiAgICAgICAgICAgIHNlbGYu
:::bGJsX2VzdGFkby5jb25maWd1cmUodGV4dD10ZXh0bykKICAgICAgICAgICAgdGhy
:::ZWFkaW5nLlRocmVhZCh0YXJnZXQ9b2JqZXRpdm8sIGFyZ3M9KGNmZywpLCBkYWVt
:::b249VHJ1ZSkuc3RhcnQoKQogICAgICAgICAgICByZXR1cm4gVHJ1ZQoKICAgICAg
:::ICBkZWYgX2Zpbl90YXJlYShzZWxmLCB0aXBvLCBvaywgbWVuc2FqZT0nJyk6CiAg
:::ICAgICAgICAgIHNlbGYuX29jdXBhZG8gPSBGYWxzZQogICAgICAgICAgICBzZWxm
:::Ll9oYWJpbGl0YXJfYWNjaW9uZXMoVHJ1ZSkKICAgICAgICAgICAgc2VsZi5iYXJy
:::YS5zdG9wKCkKICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0n
:::ZGV0ZXJtaW5hdGUnKQogICAgICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZSh2
:::YWx1ZT0wKQogICAgICAgICAgICBpZiB0aXBvID09ICdkZXNjYXJnYScgYW5kIG9r
:::OgogICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0
:::PSdMaXN0by4nKQogICAgICAgICAgICAgICAgIyBMYSBkZXNjYXJnYSBmdWUgYmll
:::bjogc2UgbGltcGlhIGxhIFVSTCBwYXJhIGxhIHNpZ3VpZW50ZS4KICAgICAgICAg
:::ICAgICAgIHNlbGYuX3Jlc2V0X3VybCgpCiAgICAgICAgICAgIGVsaWYgdGlwbyA9
:::PSAnYnVzcXVlZGEnIGFuZCBvazoKICAgICAgICAgICAgICAgIHNlbGYubGJsX2Vz
:::dGFkby5jb25maWd1cmUodGV4dD0nTGlzdG8uJykKICAgICAgICAgICAgZWxpZiBu
:::b3Qgb2s6CiAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJl
:::KHRleHQ9J1Rlcm1pbmFkbyBjb24gZXJyb3Jlcy4nKQogICAgICAgICAgICAgICAg
:::aWYgdGlwbyA9PSAnZGVzY2FyZ2EnOgogICAgICAgICAgICAgICAgICAgIG1lc3Nh
:::Z2Vib3guc2hvd2Vycm9yKAogICAgICAgICAgICAgICAgICAgICAgICAnRXJyb3In
:::LCBtZW5zYWplIG9yICdObyBzZSBwdWRvIGNvbXBsZXRhciBsYSB0YXJlYS4gJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAnUmV2aXNhIGVsIHJlZ2lzdHJvIHBhcmEg
:::bcOhcyBkZXRhbGxlcy4nKQoKICAgICAgICBkZWYgX3VybF92YWxpZGEoc2VsZik6
:::CiAgICAgICAgICAgIGlmIHNlbGYuX2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAg
:::ICAgICAgc2VsZi5fbG9nKCdQcmltZXJvIHBlZ2EgbGEgVVJMIGRlbCB2aWRlbyBk
:::ZSBZb3VUdWJlLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICByZXR1cm4gTm9u
:::ZQogICAgICAgICAgICB1ID0gc2VsZi5lbnRfdXJsLmdldCgpLnN0cmlwKCkuc3Ry
:::aXAoJyInKS5zdHJpcCgiJyIpCiAgICAgICAgICAgIGlmIG5vdCB1OgogICAgICAg
:::ICAgICAgICAgc2VsZi5fbG9nKCdMYSBVUkwgZXN0w6EgdmFjw61hLicsICdhdmlz
:::bycpCiAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICBpZiBu
:::b3QgcmUubWF0Y2gocideaHR0cHM/Oi8vJywgdSwgcmUuSSk6CiAgICAgICAgICAg
:::ICAgICBpZiByZS5tYXRjaChyJ153d3dcLicsIHUsIHJlLkkpOgogICAgICAgICAg
:::ICAgICAgICAgIHUgPSAnaHR0cHM6Ly8nICsgdQogICAgICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0VzbyBubyBwYXJlY2Ug
:::dW5hIFVSTCAoZGViZSBlbXBlemFyIHBvciAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdodHRwOi8vIG8gaHR0cHM6Ly8pJywgJ2Vycm9yJykKICAgICAg
:::ICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICAjIE9KTzogYXF1
:::w60gTk8gc2UgcXVpdGEgbGlzdD07IHNpIGxhIFVSTCB0cmFlIHVuYSBwbGF5bGlz
:::dCwKICAgICAgICAgICAgIyBfYWNjaW9uX2Rlc2NhcmdhciBwcmVndW50YXLDoSBx
:::dcOpIGhhY2VyIGNvbiBlbGxhLgogICAgICAgICAgICByZXR1cm4gdQoKICAgICAg
:::ICBkZWYgX2FjY2lvbl9lc3RpbWFyKHNlbGYpOgogICAgICAgICAgICB1cmwgPSBz
:::ZWxmLl91cmxfdmFsaWRhKCkKICAgICAgICAgICAgaWYgbm90IHVybDoKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAg
:::ICAgICAgICAgY2ZnID0geyd1cmwnOiB1cmx9CiAgICAgICAgICAgIHNlbGYuX2lu
:::aWNpYXIoc2VsZi5faGlsb19lc3RpbWFyLCBjZmcsICdFc3RpbWFuZG8gdGFtYcOx
:::by4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VzdGltYWNpb24nKQog
:::ICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZpZ3VyZSgKICAgICAg
:::ICAgICAgICAgIHRleHQ9J0NhbGN1bGFuZG8uLi4nLCBmZz1URU1BU1tzZWxmLl90
:::ZW1hX2FjdHVhbF1bJ3RleHRvMiddKQoKICAgICAgICBkZWYgX2FjY2lvbl9kZXNj
:::YXJnYXIoc2VsZik6CiAgICAgICAgICAgIHVybCA9IHNlbGYuX3VybF92YWxpZGEo
:::KQogICAgICAgICAgICBpZiBub3QgdXJsOgogICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBwbGF5bGlz
:::dCA9IEZhbHNlCiAgICAgICAgICAgIGlmIGVzX3VybF9wbGF5bGlzdCh1cmwpOgog
:::ICAgICAgICAgICAgICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm9jYW5jZWwoCiAg
:::ICAgICAgICAgICAgICAgICAgJ011c2lrQUxBTiDigJQgbGlzdGEgZGUgcmVwcm9k
:::dWNjacOzbicsCiAgICAgICAgICAgICAgICAgICAgJ0VzdGEgVVJMIHBlcnRlbmVj
:::ZSBhIHVuYSBsaXN0YSBkZSByZXByb2R1Y2Npw7NuLlxuXG4nCiAgICAgICAgICAg
:::ICAgICAgICAgJyAgU8ONICDihpIgIGRlc2NhcmdhciBsYSBwbGF5bGlzdCBjb21w
:::bGV0YVxuJwogICAgICAgICAgICAgICAgICAgICcgICAgICAgICAocGF1c2EgZGUg
:::MiBzIGVudHJlIGNhbmNpb25lcylcbicKICAgICAgICAgICAgICAgICAgICAnICBO
:::TyAg4oaSICBkZXNjYXJnYXIgc29sbyBlc3RhIGNhbmNpw7NuXG4nCiAgICAgICAg
:::ICAgICAgICAgICAgJyAgQ2FuY2VsYXIgIOKGkiAgbm8gZGVzY2FyZ2FyIG5hZGEn
:::KQogICAgICAgICAgICAgICAgaWYgciBpcyBOb25lOgogICAgICAgICAgICAgICAg
:::ICAgIHNlbGYuX2xvZygnRGVzY2FyZ2EgY2FuY2VsYWRhLicsICdncmlzJykKICAg
:::ICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGlmIHI6CiAg
:::ICAgICAgICAgICAgICAgICAgcGxheWxpc3QgPSBUcnVlCiAgICAgICAgICAgICAg
:::ICBlbGlmIGVzX3NvbG9fbGlzdGEodXJsKToKICAgICAgICAgICAgICAgICAgICAj
:::IEVzIHVuYSBwbGF5bGlzdCBwdXJhOiBubyBoYXkgInVuYSBjYW5jacOzbiIgYWjD
:::rQogICAgICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRXNhIFVSTCBlcyB1bmEg
:::bGlzdGEgY29tcGxldGE7IHNlIGRlc2NhcmdhcsOhICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2VudGVyYS4nLCAnYXZpc28nKQogICAgICAgICAgICAg
:::ICAgICAgIHBsYXlsaXN0ID0gVHJ1ZQogICAgICAgICAgICBjZmcgPSB7J3VybCc6
:::IHVybCwgJ3BsYXlsaXN0JzogcGxheWxpc3R9CiAgICAgICAgICAgIHNlbGYuX2lu
:::aWNpYXIoc2VsZi5faGlsb19kZXNjYXJnYXIsIGNmZywgJ0Rlc2NhcmdhbmRvLi4u
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAnZGVzY2FyZ2EnKQoKICAgICAg
:::ICBkZWYgX2FjY2lvbl9jb21wcm9iYXIoc2VsZik6CiAgICAgICAgICAgIHNlbGYu
:::X2d1YXJkYXIoKQogICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9f
:::Y29tcHJvYmFyLCB7fSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnQ29tcHJv
:::YmFuZG8gbGEgY2FycGV0YS4uLicsICdjb21wcm9iYWNpb24nKQoKICAgICAgICBk
:::ZWYgX2FjY2lvbl9hY3R1YWxpemFyKHNlbGYpOgogICAgICAgICAgICBpZiBub3Qg
:::WVRfRExQOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCd5dC1kbHAgbm8gZXN0
:::w6EgaW5zdGFsYWRvOyBlamVjdXRhICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0LicsICdlcnJvcicpCiAgICAgICAgICAg
:::ICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxv
:::X2FjdHVhbGl6YXIsIHt9LAogICAgICAgICAgICAgICAgICAgICAgICAgICdBY3R1
:::YWxpemFuZG8geXQtZGxwLi4uJywgJ2FjdHVhbGl6YWNpb24nKQoKICAgICAgICAj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSBoaWxvcwogICAgICAgIGRlZiBfaGlsb19lc3RpbWFyKHNlbGYsIGNmZyk6CiAg
:::ICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2co
:::bSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBt
:::LCB0KSkKCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGlmIFlUX0RM
:::UCBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxvZygneXQtZGxwIG5vIGVz
:::dMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLicsICdlcnJv
:::cicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywg
:::J3l0LWRscCBubyBkaXNwb25pYmxlJykpCiAgICAgICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgICAgICBsb2coJ09idGVuaWVuZG8gaW5mb3JtYWNpw7Nu
:::IGRlbCB2aWRlby4uLicsICdncmlzJykKICAgICAgICAgICAgICAgIG8gPSB7J3F1
:::aWV0JzogVHJ1ZSwgJ25vX3dhcm5pbmdzJzogVHJ1ZSwgJ25vcGxheWxpc3QnOiBU
:::cnVlLAogICAgICAgICAgICAgICAgICAgICAnc29ja2V0X3RpbWVvdXQnOiAzMCwg
:::J2xvZ2dlcic6IFJFR0lTVFJPfQogICAgICAgICAgICAgICAgX2FudGlfYm90KG8p
:::CiAgICAgICAgICAgICAgICBpZiBlc191cmxfcGxheWxpc3QoY2ZnWyd1cmwnXSk6
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKCcobGEgVVJMIGNvbnRpZW5lIHVuYSBw
:::bGF5bGlzdDogbGEgZXN0aW1hY2nDs24gZXMgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAnc29sbyBkZWwgdmlkZW8gcGVnYWRvKScsICdncmlzJykKICAgICAgICAg
:::ICAgICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAg
:::ICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8oY2ZnWyd1cmwnXSwg
:::ZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgICAgICBkdXIgPSBpbmZvLmdldCgn
:::ZHVyYXRpb24nKQogICAgICAgICAgICAgICAgaWYgbm90IGR1cjoKICAgICAgICAg
:::ICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gb2J0ZW5lciBsYSBkdXJhY2nDs24g
:::ZGVsIHZpZGVvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5w
:::dXQoKCdlc3RpbWFjaW9uJywgJ1NpbiBkYXRvcyBwYXJhIGVzdGltYXInKSkKICAg
:::ICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGNsYXZlID0g
:::c2VsZi5fZm10X2FjdHVhbF9zb2xvKEFKVVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FB
:::QycpKQogICAgICAgICAgICAgICAgdGFtID0gZXN0aW1hcl9ieXRlcyhkdXIsIGNs
:::YXZlLCBBSlVTVEVTLmdldCgnY2FsaWRhZCcpLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBib29sKEFKVVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1
:::ZSkpKQogICAgICAgICAgICAgICAgdGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0aXRs
:::ZScpIG9yICcnKVs6NzBdCiAgICAgICAgICAgICAgICBpZiB0aXR1bG86CiAgICAg
:::ICAgICAgICAgICAgICAgbG9nKCfimaogJyArIHRpdHVsbywgJ3RpdHVsbycpCiAg
:::ICAgICAgICAgICAgICB0ZXh0byA9IChmJ357dGFtIC8gMTA0ODU3NjouMWZ9IE1C
:::IMK3ICcKICAgICAgICAgICAgICAgICAgICAgICAgIGYnZHVyYWNpw7NuIHtmbXRf
:::dGllbShkdXIpfSDCtyAnCiAgICAgICAgICAgICAgICAgICAgICAgICBmJ3tjbGF2
:::ZX0ge0FKVVNURVMuZ2V0KCJjYWxpZGFkIiwgIiIpfScucnN0cmlwKCkpCiAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNpb24nLCB0ZXh0bykpCiAgICAg
:::ICAgICAgICAgICBsb2coJ0VzdGltYWNpw7NuOiAnICsgdGV4dG8sICdvaycpCiAg
:::ICAgICAgICAgICAgICBsb2coJ0VsIHRhbWHDsW8gcmVhbCBwdWVkZSB2YXJpYXIg
:::YWxnbyBzZWfDum4gbGEgZnVlbnRlLicsCiAgICAgICAgICAgICAgICAgICAgJ2dy
:::aXMnKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAg
:::ICAgICAgICBsb2coZidObyBzZSBwdWRvIGVzdGltYXI6IHtzZWxmLl9tc2dfZXJy
:::b3IoZSl9JywgJ2Vycm9yJykKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZXN0
:::aW1hY2lvbicsICdObyBzZSBwdWRvIGVzdGltYXInKSkKICAgICAgICAgICAgZmlu
:::YWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2VzdGltYWNp
:::b24nLCBUcnVlLCAnJykpCgogICAgICAgIGRlZiBfZm10X2FjdHVhbF9zb2xvKHNl
:::bGYsIGNsYXZlKToKICAgICAgICAgICAgcmV0dXJuIGNsYXZlIGlmIGNsYXZlIGlu
:::IEZPUk1BVE9TIGVsc2UgJ0FBQycKCiAgICAgICAgZGVmIF9kZXNjYXJnYXJfdW5h
:::KHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5v
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKToKICAgICAgICAgICAg
:::IiIiRGVzY2FyZ2EgeSBjb252aWVydGUgVU5BIFVSTC4gRGV2dWVsdmUgZWwgUGF0
:::aCBmaW5hbCBvIE5vbmUuIiIiCiAgICAgICAgICAgIGlmIGNsYXZlID09ICdXTUEn
:::OgogICAgICAgICAgICAgICAgcmV0dXJuIGRlc2Nhcmdhcl93bWEodXJsLCBjYWxp
:::ZGFkX2FyZywgZGVzdGlubywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbGEpWzFdCiAgICAgICAgICAgIGlmIGNsYXZlID09
:::ICdBVkknOgogICAgICAgICAgICAgICAgcmV0dXJuIGRlc2Nhcmdhcl9hdmkodXJs
:::LCBkZXN0aW5vLCBjb2xhKVsxXQogICAgICAgICAgICByZXR1cm4gZGVzY2FyZ2Fy
:::X2F1ZGlvKHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBkZXN0aW5vLCBlbWJlYmVy
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEpWzFdCgog
:::ICAgICAgIGRlZiBfZGVzY2FyZ2FyX2xvdGUoc2VsZiwgdXJscywgY2xhdmUsIGNh
:::bGlkYWRfYXJnLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ZGVzdGlubywgY29sYSwgdGl0dWxvcz1Ob25lLCB0aXR1bG9fcGw9Tm9uZSk6CiAg
:::ICAgICAgICAgICIiIkJhamEgdW5hIGxpc3RhIGRlIFVSTHMgdW5hIGEgdW5hLCBj
:::b24gMiBzIGRlIGRlc2NhbnNvIGVudHJlCiAgICAgICAgICAgIGNhbmNpb25lcyBw
:::YXJhIG5vIHNhdHVyYXIgYSBZb3VUdWJlLiBTaXJ2ZSBhIGxhcyBwbGF5bGlzdHMK
:::ICAgICAgICAgICAgKHYyLjE1KSB5IGEgbGFzIGRlc2NhcmdhcyBtdWx0aXBsZXMg
:::ZGUgbGEgYnVzcXVlZGEgKHYyLjI2KS4KICAgICAgICAgICAgRGV2dWVsdmUgKGRl
:::c2NhcmdhZGFzLCB0b3RhbCkuIiIiCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0n
:::aW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkK
:::CiAgICAgICAgICAgIHRvdGFsID0gbGVuKHVybHMpCiAgICAgICAgICAgIGlmIHRp
:::dHVsb19wbDoKICAgICAgICAgICAgICAgIGxvZyhmJ1BsYXlsaXN0IMKre3RpdHVs
:::b19wbH3CuyDigJQge3RvdGFsfSB2w61kZW8ocykuJywgJ3RpdHVsbycpCiAgICAg
:::ICAgICAgIG9rYXMgPSAwCiAgICAgICAgICAgIGZhbGxvcyA9IFtdCiAgICAgICAg
:::ICAgIGZvciBpLCB1IGluIGVudW1lcmF0ZSh1cmxzKToKICAgICAgICAgICAgICAg
:::IHRpdCA9ICh0aXR1bG9zW2ldIGlmIHRpdHVsb3MgYW5kIGkgPCBsZW4odGl0dWxv
:::cykKICAgICAgICAgICAgICAgICAgICAgICBhbmQgdGl0dWxvc1tpXSBlbHNlIHUp
:::Wzo3MF0KICAgICAgICAgICAgICAgIGlmIGk6CiAgICAgICAgICAgICAgICAgICAg
:::dGltZS5zbGVlcCgyKSAgICMgZGVzY2Fuc28gZW50cmUgY2FuY2lvbmVzCiAgICAg
:::ICAgICAgICAgICBsb2coZidbe2kgKyAxfS97dG90YWx9XSDimaoge3RpdH0nLCAn
:::dGl0dWxvJykKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAg
:::ICBhcmNoaXZvID0gc2VsZi5fZGVzY2FyZ2FyX3VuYSh1LCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZW1iZWJlciwgZGVzdGlubywgY29sYSkKICAgICAgICAgICAgICAg
:::IGV4Y2VwdCBFeGNlcHRpb24gYXMgZTI6CiAgICAgICAgICAgICAgICAgICAgaWYg
:::X2VzX3Jlc3RyaWNjaW9uX2VkYWQoc3RyKGUyKSk6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgICMgdjIuMTU6IHZpZGVvIHJlc3RyaW5naWRvIHBvciBlZGFkOiBuaW5n
:::dW5hIHbDrWEKICAgICAgICAgICAgICAgICAgICAgICAgIyBzaXJ2ZSBzaW4gc2Vz
:::acOzbiBhYmllcnRhLiBTZSBzYWx0YSBjb24gYXZpc28KICAgICAgICAgICAgICAg
:::ICAgICAgICAgIyBjbGFybyB5IGxhIGxpc3RhIHNpZ3VlIGNvbiBsYXMgZGVtw6Fz
:::IGNhbmNpb25lcy4KICAgICAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyWIFt7
:::aSArIDF9L3t0b3RhbH1dIHt0aXR9OiB0aWVuZSAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnUkVTVFJJQ0NJw5NOIERFIEVEQUQ7IFlvdVR1YmUgbm8gZGVq
:::YSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYmFqYXJsYSBzaW4gc2Vz
:::acOzbiBhYmllcnRhLiBCdXNjYSBvdHJhICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICd2ZXJzacOzbiBzaW4gbGEgcmVzdHJpY2Npw7NuLicsICdlcnJvcicp
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGZhbGxvcy5hcHBlbmQodGl0ICsgJyAo
:::cmVzdHJpY2Npw7NuIGRlIGVkYWQpJykKICAgICAgICAgICAgICAgICAgICAgICAg
:::Y29udGludWUKICAgICAgICAgICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qo
:::c3RyKGUyKSk6CiAgICAgICAgICAgICAgICAgICAgICAgICMgYmxvcXVlbyBhbnRp
:::LWJvdDogYWJvcnRhciBwYXJhIHF1ZSBlbCByZWludGVudG8KICAgICAgICAgICAg
:::ICAgICAgICAgICAgIyBhdXRvbcOhdGljbyBkZSBfaGlsb19kZXNjYXJnYXIgc2Ug
:::ZW5jYXJndWUKICAgICAgICAgICAgICAgICAgICAgICAgcmFpc2UKICAgICAgICAg
:::ICAgICAgICAgICBhcmNoaXZvID0gTm9uZQogICAgICAgICAgICAgICAgICAgIGxv
:::ZyhmJ+KcliBbe2kgKyAxfS97dG90YWx9XSBGYWxsw7M6IHtzZWxmLl9tc2dfZXJy
:::b3IoZTIpfScsCiAgICAgICAgICAgICAgICAgICAgICAgICdlcnJvcicpCiAgICAg
:::ICAgICAgICAgICBpZiBhcmNoaXZvIGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygp
:::OgogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAg
:::ICAgdGFtID0gZm10X3RhbShQYXRoKGFyY2hpdm8pLnN0YXQoKS5zdF9zaXplKQog
:::ICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAg
:::ICAgICAgICAgICB0YW0gPSAnPycKICAgICAgICAgICAgICAgICAgICBsb2coZicg
:::ICDinJQge1BhdGgoYXJjaGl2bykubmFtZX0gICh7dGFtfSknCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIGYne3RleHRvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJn
:::KX0nLCAnb2snKQogICAgICAgICAgICAgICAgICAgIG9rYXMgKz0gMQogICAgICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBmYWxsb3MuYXBwZW5k
:::KHRpdCkKICAgICAgICAgICAgbG9nKGYnTGlzdGEgdGVybWluYWRhOiB7b2thc30g
:::ZGUge3RvdGFsfSBkZXNjYXJnYWRhKHMpLicsCiAgICAgICAgICAgICAgICAnb2sn
:::IGlmIG5vdCBmYWxsb3MgZWxzZSAnYXZpc28nKQogICAgICAgICAgICBpZiBmYWxs
:::b3M6CiAgICAgICAgICAgICAgICBsb2coJ1NpbiBkZXNjYXJnYXI6ICcKICAgICAg
:::ICAgICAgICAgICAgICArICcgwrcgJy5qb2luKGZbOjQwXSBmb3IgZiBpbiBmYWxs
:::b3NbOjhdKQogICAgICAgICAgICAgICAgICAgICsgKCcuLi4nIGlmIGxlbihmYWxs
:::b3MpID4gOCBlbHNlICcnKSwgJ2dyaXMnKQogICAgICAgICAgICByZXR1cm4gb2th
:::cywgdG90YWwKCiAgICAgICAgZGVmIF9kZXNjYXJnYXJfcGxheWxpc3Qoc2VsZiwg
:::dXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgZGVzdGlubywgY29sYSk6CiAgICAgICAgICAgICIi
:::IkJhamEgdW5hIGxpc3RhIGVudGVyYSBkZSBZb3VUdWJlLCB1bmEgY2FuY2lvbiB0
:::cmFzIG90cmEuCiAgICAgICAgICAgIERldnVlbHZlIChkZXNjYXJnYWRhcywgdG90
:::YWwpLiIiIgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBs
:::b2coJ0xleWVuZG8gbGEgbGlzdGEgZGUgcmVwcm9kdWNjacOzbi4uLicsICdncmlz
:::JykKICAgICAgICAgICAgbyA9IHsncXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3Mn
:::OiBUcnVlLAogICAgICAgICAgICAgICAgICdleHRyYWN0X2ZsYXQnOiAnaW5fcGxh
:::eWxpc3QnLCAnc29ja2V0X3RpbWVvdXQnOiAzMCwKICAgICAgICAgICAgICAgICAn
:::bG9nZ2VyJzogUkVHSVNUUk99CiAgICAgICAgICAgIF9hbnRpX2JvdChvKQogICAg
:::ICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAg
:::ICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1G
:::YWxzZSkKICAgICAgICAgICAgZW50cmFkYXMgPSBsaXN0KGluZm8uZ2V0KCdlbnRy
:::aWVzJykgb3IgW10pCiAgICAgICAgICAgIGlmIG5vdCBlbnRyYWRhczoKICAgICAg
:::ICAgICAgICAgIGxvZygnTm8gc2UgdmlvIG5pbmd1bmEgY2FuY2nDs24gZW4gbGEg
:::bGlzdGE7IHNlIGludGVudGEgJwogICAgICAgICAgICAgICAgICAgICdjb21vIHZp
:::ZGVvIHN1ZWx0by4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgYXJjaGl2byA9
:::IHNlbGYuX2Rlc2Nhcmdhcl91bmEoc2luX3BsYXlsaXN0KHVybClbMF0sIGNsYXZl
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::Y2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKQogICAgICAgICAgICAg
:::ICAgcmV0dXJuICgxIGlmIGFyY2hpdm8gZWxzZSAwKSwgMQogICAgICAgICAgICB0
:::aXR1bG9fcGwgPSBzdHIoaW5mby5nZXQoJ3RpdGxlJykgb3IgJ2xpc3RhJylbOjcw
:::XQogICAgICAgICAgICB1cmxzLCB0aXR1bG9zID0gW10sIFtdCiAgICAgICAgICAg
:::IGZvciBlIGluIGVudHJhZGFzOgogICAgICAgICAgICAgICAgdSA9IHN0cihlLmdl
:::dCgnd2VicGFnZV91cmwnKSBvciBlLmdldCgndXJsJykgb3IgJycpCiAgICAgICAg
:::ICAgICAgICBpZiB1IGFuZCBub3QgdS5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAg
:::ICAgICAgICAgICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRj
:::aD92PScgKyB1CiAgICAgICAgICAgICAgICBpZiBub3QgdSBhbmQgZS5nZXQoJ2lk
:::Jyk6CiAgICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0dWJl
:::LmNvbS93YXRjaD92PScgKyBzdHIoZVsnaWQnXSkKICAgICAgICAgICAgICAgIGlm
:::IG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAgICAgICAgICAgICBj
:::b250aW51ZQogICAgICAgICAgICAgICAgdXJscy5hcHBlbmQodSkKICAgICAgICAg
:::ICAgICAgIHRpdHVsb3MuYXBwZW5kKHN0cihlLmdldCgndGl0bGUnKSBvciB1IG9y
:::ICc/JylbOjcwXSkKICAgICAgICAgICAgcmV0dXJuIHNlbGYuX2Rlc2Nhcmdhcl9s
:::b3RlKHVybHMsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRlc3Rpbm8sIGNvbGEsIHRp
:::dHVsb3M9dGl0dWxvcywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHRpdHVsb19wbD10aXR1bG9fcGwpCgogICAgICAgIGRlZiBfaGlsb19k
:::ZXNjYXJnYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29s
:::YQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgIyB2Mi4y
:::NjogY2ZnIHB1ZWRlIHRyYWVyICdsb3RlJyAoZGVzY2FyZ2FzIGRlIGxhIGJ1c3F1
:::ZWRhKQogICAgICAgICAgICAjIHNpbiAndXJsJyBpbmRpdmlkdWFsCiAgICAgICAg
:::ICAgIHVybCA9IGNmZy5nZXQoJ3VybCcsICcnKQogICAgICAgICAgICBjbGF2ZSA9
:::IHNlbGYuX2ZtdF9hY3R1YWxfc29sbyhBSlVTVEVTLmdldCgnZm9ybWF0bycsICdB
:::QUMnKSkKICAgICAgICAgICAgY2FsaWRhZCA9IEFKVVNURVMuZ2V0KCdjYWxpZGFk
:::JywgJzEyOGsnKQogICAgICAgICAgICBlbWJlYmVyID0gYm9vbChBSlVTVEVTLmdl
:::dCgnZW1iZWJlcicsIFRydWUpKQogICAgICAgICAgICBkZXN0aW5vID0gcnV0YV9l
:::eHBhbmQoCiAgICAgICAgICAgICAgICBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8n
:::LCBfZGVzdGlub19wb3JfZGVmZWN0bygpKSkpCiAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAg
:::ICAgIGxvZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFy
:::YSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uJykpCiAg
:::ICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBkZXN0aW5v
:::Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAg
:::ICAgIGlmIGNsYXZlIGluICgnRkxBQycsICdXQVYnKToKICAgICAgICAgICAgICAg
:::ICAgICBjYWxpZGFkX2FyZyA9ICcwJwogICAgICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgICAgICBjYWxpZGFkX2FyZyA9IChyZS5zdWIocidbXjAtOV0n
:::LCAnJywgc3RyKGNhbGlkYWQpKQogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIG9yICgnMTI4JyBpZiBjbGF2ZSA9PSAnQUFDJyBlbHNlICczMjAnKSkK
:::ICAgICAgICAgICAgICAgIGlmIGNmZy5nZXQoJ2xvdGUnKToKICAgICAgICAgICAg
:::ICAgICAgICAjIHYyLjI2OiBkZXNjYXJnYSBtdWx0aXBsZSBkZXNkZSBsYSBidXNx
:::dWVkYSAoY29sYSBkZQogICAgICAgICAgICAgICAgICAgICMgY2FuY2lvbmVzIGVs
:::ZWdpZGFzIGVuIGVsIGFyYm9sIGRlIHJlc3VsdGFkb3MpCiAgICAgICAgICAgICAg
:::ICAgICAgb2thcywgdG90YWwgPSBzZWxmLl9kZXNjYXJnYXJfbG90ZSgKICAgICAg
:::ICAgICAgICAgICAgICAgICAgY2ZnWydsb3RlJ10sIGNsYXZlLCBjYWxpZGFkX2Fy
:::ZywgZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAgICAgICAgY29s
:::YSkKICAgICAgICAgICAgICAgICAgICBpZiBva2FzIGFuZCBva2FzID09IHRvdGFs
:::OgogICAgICAgICAgICAgICAgICAgICAgICBsb2coZidDYXJwZXRhOiB7ZGVzdGlu
:::b30nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::ZmluJywgJ2Rlc2NhcmdhJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywg
:::J2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBmJ1NlIGRlc2Nhcmdhcm9uIHtva2FzfSBkZSB7dG90YWx9IGRlIGxhICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdzZWxlY2Npb24uIFJl
:::dmlzYSBlbCByZWdpc3RybzsgbGFzICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdmYWxsYWRhcyBzZSBwdWVkZW4gcmVpbnRlbnRhci4nKSkKICAg
:::ICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGlmIGNmZy5n
:::ZXQoJ3BsYXlsaXN0Jyk6CiAgICAgICAgICAgICAgICAgICAgb2thcywgdG90YWwg
:::PSBzZWxmLl9kZXNjYXJnYXJfcGxheWxpc3QoCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLCBj
:::b2xhKQogICAgICAgICAgICAgICAgICAgIGlmIG9rYXMgYW5kIG9rYXMgPT0gdG90
:::YWw6CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZyhmJ0NhcnBldGE6IHtkZXN0
:::aW5vfScsICdncmlzJykKICAgICAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQo
:::KCdmaW4nLCAnZGVzY2FyZ2EnLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNl
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgZidTZSBkZXNjYXJnYXJvbiB7
:::b2thc30gZGUge3RvdGFsfSBkZSBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAncGxheWxpc3QuIExhIFVSTCBubyBzZSBoYSBib3JyYWRvIHBvciBzaSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAncXVpZXJlcyByZWludGVudGFy
:::bG8uJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAg
:::ICB1cmxfdW5pY2EgPSBzaW5fcGxheWxpc3QodXJsKVswXQogICAgICAgICAgICAg
:::ICAgIyB2Mi4xNTogZXNjYWxlcmEgYXV0b23DoXRpY2EgZGUgcmVpbnRlbnRvczog
:::cHJpbWVybyBsYQogICAgICAgICAgICAgICAgIyB2w61hIGNsw6FzaWNhIGRlIGxh
:::IHYyLjg7IHNpIFlvdVR1YmUgcGlkZSBjb25maXJtYWNpw7NuLAogICAgICAgICAg
:::ICAgICAgIyBsYXMgdsOtYXMgbcOzdmlsZXMgZGUgbGEgdjIuOS4gTGEgcmVzdHJp
:::Y2Npw7NuIGRlIGVkYWQgc2UKICAgICAgICAgICAgICAgICMgZGV0ZWN0YSBhcGFy
:::dGUgKHJlaW50ZW50YXIgbm8gc2lydmUpIGNvbiBzdSBhdmlzby4KICAgICAgICAg
:::ICAgICAgIGFyY2hpdm8sIGNsYXNlLCBtc2dfZXJyID0gZGVzY2FyZ2FfY29uX2Vz
:::Y2FsZXJhKAogICAgICAgICAgICAgICAgICAgIHNlbGYsIHVybF91bmljYSwgY2xh
:::dmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAg
:::ICAgICAgIGNvbGEpCiAgICAgICAgICAgICAgICBpZiBhcmNoaXZvIGFuZCBQYXRo
:::KGFyY2hpdm8pLmV4aXN0cygpOgogICAgICAgICAgICAgICAgICAgIGFyY2hpdm8g
:::PSBQYXRoKGFyY2hpdm8pCiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgICAgICAgICB0YW0gPSBmbXRfdGFtKGFyY2hpdm8uc3RhdCgpLnN0
:::X3NpemUpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRhbSA9ICc/JwogICAgICAgICAgICAgICAgICAg
:::IGxvZyhmJ+KclCDCoUxpc3RvISAge2FyY2hpdm8ubmFtZX0gICh7dGFtfSknCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIGYne3RleHRvX2NhbGlkYWQoY2xhdmUsIGNh
:::bGlkYWRfYXJnKX0nLCAnb2snKQogICAgICAgICAgICAgICAgICAgICMgdjIuMTQ6
:::IHNpIHF1ZWRvIGNvbiBjYWxpZGFkIG1hcyBiYWphIHF1ZSBsYSBwZWRpZGEsCiAg
:::ICAgICAgICAgICAgICAgICAgIyBwcmVndW50YXIgc2kgc2UgcmVpbnRlbnRhIHBv
:::ciBvdHJhcyB2aWFzIChxdWVkYXJhCiAgICAgICAgICAgICAgICAgICAgIyBjb24g
:::bGEgbWVqb3IgZGUgbGFzIGRvcykgbyBzZSBjb25zZXJ2YSBlc3RhLgogICAgICAg
:::ICAgICAgICAgICAgIGFyY2hpdm8gPSByZWludGVudG9fY2FsaWRhZCgKICAgICAg
:::ICAgICAgICAgICAgICAgICAgc2VsZiwgdXJsX3VuaWNhLCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsIGVtYmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAgIGRlc3Rpbm8s
:::IGFyY2hpdm8sIGNvbGEpCiAgICAgICAgICAgICAgICAgICAgbG9nKGYnQ2FycGV0
:::YToge2FyY2hpdm8ucGFyZW50fScsICdncmlzJykKICAgICAgICAgICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIFRydWUsICcnKSkKICAgICAg
:::ICAgICAgICAgIGVsaWYgY2xhc2UgPT0gJ2VkYWQnOgogICAgICAgICAgICAgICAg
:::ICAgIGxvZygn4pyWIE5vIHNlIHB1ZWRlIGRlc2NhcmdhcjogZWwgdmlkZW8gdGll
:::bmUgJwogICAgICAgICAgICAgICAgICAgICAgICAnUkVTVFJJQ0NJw5NOIERFIEVE
:::QUQuIE5vIGVzIHVuIGZhbGxvIGRlIGxhICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2FwcDogWW91VHViZSBubyBkZWphIGJhamFyIGVzZSB2aWRlbyBzaW4gdW5h
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3Nlc2nDs24gYWJpZXJ0YS4nLCAn
:::ZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGxvZygnUXXDqSBoYWNlcjogYnVz
:::Y2Egb3RyYSB2ZXJzacOzbiBkZSBsYSBjYW5jacOzbiAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICdzaW4gcmVzdHJpY2Npw7NuIGRlIGVkYWQgKGx5cmljIHZpZGVv
:::LCByYWRpbyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdlZGl0LCBvdHJvIGNh
:::bmFsKSB5IGRlc2NhcmdhIGVzYS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ0VsIHZpZGVvIHRpZW5lIHJlc3RyaWNjacOz
:::biBkZSBlZGFkOiBubyBzZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdwdWVkZSBkZXNjYXJnYXIuIEJ1c2NhIG90cm8gdmlkZW8gc2luIGxhICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3Jlc3RyaWNjacOzbi4nKSkKICAg
:::ICAgICAgICAgICAgIGVsaWYgY2xhc2UgPT0gJ2JvdCc6CiAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCfinJYgWW91VHViZSBwaWRpw7MgdmVyaWZpY2FjacOzbiBwb3Ig
:::dG9kYXMgbGFzICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3bDrWFzOiAnICsg
:::KG1zZ19lcnIgb3IgJycpWzoyNTBdLCAnZXJyb3InKQogICAgICAgICAgICAgICAg
:::ICAgIGxvZygnU3VlbGVuIGZ1bmNpb25hcjogZXNwZXJhciB1bm9zIG1pbnV0b3Ms
:::IHB1bHNhciAnCiAgICAgICAgICAgICAgICAgICAgICAgICdDdHJsK1UgKGFjdHVh
:::bGl6YXIgeXQtZGxwKSBvIHByb2JhciBjb24gb3RyYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICdyZWQgKGVsIHdpZmkgZGUgY2FzYSkuJywgJ2dyaXMnKQogICAg
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFs
:::c2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBwdWRvIGNv
:::bXBsZXRhciBsYSBkZXNjYXJnYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICcodmVyaWZpY2FjacOzbiBkZSBZb3VUdWJlKS4gUmV2aXNhIGVsICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3JlZ2lzdHJvLicpKQogICAgICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBObyBz
:::ZSBwdWRvIGRlc2NhcmdhcjogJyArIChtc2dfZXJyIG9yICcnKQogICAgICAgICAg
:::ICAgICAgICAgICAgICBbOjI1MF0sICdlcnJvcicpCiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCdTZSBwcm9iw7MgYXV0b23DoXRpY2FtZW50ZSBwb3IgdG9kYXMgbGFz
:::IHbDrWFzICcKICAgICAgICAgICAgICAgICAgICAgICAgJ2ludGVybmFzLiBDb25z
:::ZWpvczogcmV2aXNhIGxhIFVSTCB5IHR1ICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2NvbmV4acOzbjsgc2kgWW91VHViZSBjYW1iacOzIGFsZ28sIHB1bHNhIEN0
:::cmwrVSAnCiAgICAgICAgICAgICAgICAgICAgICAgICcoYWN0dWFsaXphciB5dC1k
:::bHApIHkgcmVpbnRlbnRhLicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnTm8gc2UgcHVkbyBjb21wbGV0YXIgbGEgZGVzY2Fy
:::Z2EuIFJldmlzYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdlbCBy
:::ZWdpc3RybyBwYXJhIG3DoXMgZGV0YWxsZXMuJykpCiAgICAgICAgICAgIGV4Y2Vw
:::dCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIG5vbWJyZV9leGMgPSB0
:::eXBlKGUpLl9fbmFtZV9fCiAgICAgICAgICAgICAgICBpZiBub21icmVfZXhjID09
:::ICdEb3dubG9hZEVycm9yJzoKICAgICAgICAgICAgICAgICAgICBsaW5lYXMgPSBb
:::bCBmb3IgbCBpbiBzdHIoZSkuc3RyaXAoKS5zcGxpdGxpbmVzKCkgaWYgbC5zdHJp
:::cCgpXQogICAgICAgICAgICAgICAgICAgIG1zZyA9IGxpbmVhc1swXVs6MzAwXSBp
:::ZiBsaW5lYXMgZWxzZSAnZXJyb3IgZGVzY29ub2NpZG8nCiAgICAgICAgICAgICAg
:::ICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSk6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGlmIF9BTlRJX0JPVFsnY29tYm8nXSA9PSAwOgogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgbG9nKCdZb3VUdWJlIGVzdMOhIHBpZGllbmRvIHZl
:::cmlmaWNhY2nDs24gJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdh
:::bnRpLWJvdCBwYXJhIGVzdGEgcmVkLiBSZWludGVudGFuZG8gY29uICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAndW5hIHbDrWEgaW50ZXJuYSBhbHRl
:::cm5hdGl2YS4uLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAxCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdGltZS5z
:::bGVlcCgzKSAgICMgcmVzcGlybyBwYXJhIGVsIDQyOQogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHNlbGYuX2hpbG9fZGVzY2FyZ2FyKGNmZykKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgX0FOVElfQk9UWydjb21ibyddID0gMAogICAgICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ+KcliBZb3VUdWJlIHNpZ3VlIHBpZGllbmRvIHZlcmlmaWNhY2nD
:::s246ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgbXNnLCAnZXJyb3In
:::KQogICAgICAgICAgICAgICAgICAgICAgICBsb2coJ1N1ZWxlbiBmdW5jaW9uYXI6
:::IGVzcGVyYXIgdW5vcyBtaW51dG9zLCAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAncHVsc2FyIEN0cmwrVSAoYWN0dWFsaXphciB5dC1kbHApIG8gcHJvYmFy
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdjb24gb3RyYSByZWQgKGVs
:::IHdpZmkgZGUgY2FzYSkuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIE5vIHNlIHB1ZG8g
:::ZGVzY2FyZ2FyOiAnICsgbXNnLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ0NvbnNlam9zOiByZXZpc2EgbGEgVVJMIHkgdHUgY29uZXhpw7Nu
:::OyBzaSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnWW91VHViZSBjYW1i
:::acOzIGFsZ28sIHB1bHNhIEN0cmwrVSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnKGFjdHVhbGl6YXIgeXQtZGxwKSB5IHJlaW50ZW50YS4nLCAnZ3Jpcycp
:::CiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgIGxvZyhm
:::J+KcliBFcnJvciBpbmVzcGVyYWRvICh7bm9tYnJlX2V4Y30pOiB7ZX0nLCAnZXJy
:::b3InKQogICAgICAgICAgICAgICAgICAgIHRiID0gdHJhY2ViYWNrLmZvcm1hdF9l
:::eGMobGltaXQ9MykKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHdpdGggb3BlbihMT0dfRVJST1JFUywgJ2EnLCBlbmNvZGlu
:::Zz0ndXRmLTgnKSBhcyBmaDoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZo
:::LndyaXRlKHRiICsgJ1xuJykKICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdObyBzZSBwdWRvIGNvbXBsZXRhciBsYSBkZXNj
:::YXJnYS4gUmV2aXNhIGVsICcKICAgICAgICAgICAgICAgICAgICAgICAgICAncmVn
:::aXN0cm8gcGFyYSBtw6FzIGRldGFsbGVzLicpKQoKICAgICAgICBkZWYgX2hpbG9f
:::Y29tcHJvYmFyKHNlbGYsIGNmZyk6CiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNv
:::bGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIGNhcnBl
:::dGEgPSBydXRhX2V4cGFuZCgKICAgICAgICAgICAgICAgIHN0cihBSlVTVEVTLmdl
:::dCgnZGVzdGlubycsIF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCkpKSkKICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgaWYgbm90IGNhcnBldGEuaXNfZGlyKCk6
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKGYnTGEgY2FycGV0YSB0b2RhdsOtYSBu
:::byBleGlzdGU6IHtjYXJwZXRhfScsICdhdmlzbycpCiAgICAgICAgICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQog
:::ICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgaWYgRkZQ
:::Uk9CRSBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxvZygnZmZwcm9iZSBu
:::byBlc3TDoSBkaXNwb25pYmxlICh2aWVuZSBjb24gRkZtcGVnKS4gJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAnRWplY3V0YSBEZXNjYXJnYWRvck11c2ljYS5iYXQg
:::cGFyYSBpbnN0YWxhcmxvLicsCiAgICAgICAgICAgICAgICAgICAgICAgICdlcnJv
:::cicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnY29tcHJv
:::YmFjaW9uJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICAgICAgZXh0cyA9ICgnLm00YScsICcubXAzJywgJy5mbGFjJywg
:::Jy53YXYnLCAnLndtYScsICcuYXZpJykKICAgICAgICAgICAgICAgIGFyY2hpdm9z
:::ID0gW3AgZm9yIHAgaW4gc29ydGVkKGNhcnBldGEucmdsb2IoJyonKSkKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGlmIHAuaXNfZmlsZSgpIGFuZCBwLnN1ZmZp
:::eC5sb3dlcigpIGluIGV4dHMKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFu
:::ZCAnX3RtcCcgbm90IGluIHAucGFydHNdCiAgICAgICAgICAgICAgICBsb2coZidD
:::b21wcm9iYW5kbyB7bGVuKGFyY2hpdm9zKX0gYXJjaGl2byhzKSBlbiAnCiAgICAg
:::ICAgICAgICAgICAgICAgZid7Y2FycGV0YX0gLi4uJywgJ3RpdHVsbycpCiAgICAg
:::ICAgICAgICAgICBpZiBub3QgYXJjaGl2b3M6CiAgICAgICAgICAgICAgICAgICAg
:::bG9nKCdObyBoYXkgYXJjaGl2b3MgZGUgYXVkaW8gbyB2aWRlbyB0b2RhdsOtYS4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAn
:::Y29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICAgICAgdG90YWwgPSAwCiAgICAgICAgICAgICAgICBi
:::YWphcyA9IDAKICAgICAgICAgICAgICAgIGZvciBwIGluIGFyY2hpdm9zOgogICAg
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgciA9
:::IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgW3N0
:::cihGRlBST0JFKSwgJy12JywgJ2Vycm9yJywgJy1zaG93X2VudHJpZXMnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdmb3JtYXQ9Yml0X3JhdGUsZHVyYXRp
:::b24sc2l6ZScsICctb2YnLCAnanNvbicsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RyKHApXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0ZG91
:::dD1zdWJwcm9jZXNzLlBJUEUsIHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICB0ZXh0PVRydWUsIGVuY29kaW5nPSd1dGYt
:::OCcsIGVycm9ycz0ncmVwbGFjZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICB0aW1lb3V0PTMwKQogICAgICAgICAgICAgICAgICAgICAgICBkYXRvcyA9IGpz
:::b24ubG9hZHMoci5zdGRvdXQgb3IgJ3t9JykuZ2V0KCdmb3JtYXQnLCB7fSkKICAg
:::ICAgICAgICAgICAgICAgICAgICAga2JwcyA9IGludChmbG9hdChkYXRvcy5nZXQo
:::J2JpdF9yYXRlJykgb3IgMCkgLyAxMDAwKQogICAgICAgICAgICAgICAgICAgICAg
:::ICBkdXIgPSBmbG9hdChkYXRvcy5nZXQoJ2R1cmF0aW9uJykgb3IgMCkKICAgICAg
:::ICAgICAgICAgICAgICAgICAgdGFtID0gaW50KGZsb2F0KGRhdG9zLmdldCgnc2l6
:::ZScpIG9yIDApKQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZyhmJ8K3IHtwLm5hbWVbOjYwXX0g
:::4oCUIG5vIHNlIHB1ZG8gbGVlcicsICdhdmlzbycpCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICAgICAgdG90YWwgKz0gdGFt
:::CiAgICAgICAgICAgICAgICAgICAgdGV4dG8sIG5pdmVsID0gY2xhc2VfY2FsaWRh
:::ZChwLnN1ZmZpeC5sb3dlcigpLCBrYnBzKQogICAgICAgICAgICAgICAgICAgIGlm
:::IG5pdmVsID09IDI6CiAgICAgICAgICAgICAgICAgICAgICAgIGJhamFzICs9IDEK
:::ICAgICAgICAgICAgICAgICAgICB0YWcgPSAoJ29rJyBpZiBuaXZlbCA9PSAwCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGVsc2UgKCdhdmlzbycgaWYgbml2ZWwg
:::PT0gMSBlbHNlICdlcnJvcicpKQogICAgICAgICAgICAgICAgICAgIGxvZyhmJ8K3
:::IHtwLm5hbWVbOjU4XX0g4oCUIHt0ZXh0b30gwrcge2ZtdF90aWVtKGR1cil9IMK3
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgZid7Zm10X3RhbSh0YW0pfScsIHRh
:::ZykKICAgICAgICAgICAgICAgIGxvZyhmJ1Jlc3VsdGFkbzoge2xlbihhcmNoaXZv
:::cyl9IGFyY2hpdm8ocykgwrcgJwogICAgICAgICAgICAgICAgICAgIGYne2ZtdF90
:::YW0odG90YWwpfSBlbiB0b3RhbCDCtyB7YmFqYXN9IGNvbiBjYWxpZGFkIGJhamEn
:::LAogICAgICAgICAgICAgICAgICAgICd0aXR1bG8nKQogICAgICAgICAgICAgICAg
:::aWYgYmFqYXM6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdDb25zZWpvOiBsb3Mg
:::YXJjaGl2b3MgbWFyY2Fkb3MgZW4gcm9qbyBzZSBwdWVkZW4gJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAndm9sdmVyIGEgZGVzY2FyZ2FyIGNvbiBtw6FzIGJpdHJh
:::dGUuJywgJ2dyaXMnKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6
:::CiAgICAgICAgICAgICAgICBsb2coZidFcnJvciBhbCBjb21wcm9iYXIgbGEgY2Fy
:::cGV0YToge2V9JywgJ2Vycm9yJykKICAgICAgICAgICAgZmluYWxseToKICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXByb2JhY2lvbicsIFRydWUs
:::ICcnKSkKCiAgICAgICAgZGVmIF9oaWxvX2FjdHVhbGl6YXIoc2VsZiwgY2ZnKToK
:::ICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxv
:::ZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycs
:::IG0sIHQpKQoKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgbG9nKCdB
:::Y3R1YWxpemFuZG8geXQtZGxwIHkgbXV0YWdlbi4uLicsICdncmlzJykKICAgICAg
:::ICAgICAgICAgIHAgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgICAgICAg
:::ICBbc3lzLmV4ZWN1dGFibGUsICctbScsICdwaXAnLCAnaW5zdGFsbCcsICctLXVw
:::Z3JhZGUnLAogICAgICAgICAgICAgICAgICAgICAnLS1uby13YXJuLXNjcmlwdC1s
:::b2NhdGlvbicsICd5dC1kbHAnLCAnbXV0YWdlbiddLAogICAgICAgICAgICAgICAg
:::ICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUsIHN0ZGVycj1zdWJwcm9jZXNzLlNU
:::RE9VVCwKICAgICAgICAgICAgICAgICAgICB0ZXh0PVRydWUsIGVuY29kaW5nPSd1
:::dGYtOCcsIGVycm9ycz0ncmVwbGFjZScsIHRpbWVvdXQ9NjAwKQogICAgICAgICAg
:::ICAgICAgZm9yIGxuIGluIChwLnN0ZG91dCBvciAnJykuc3RyaXAoKS5zcGxpdGxp
:::bmVzKClbLTY6XToKICAgICAgICAgICAgICAgICAgICBsb2coJyAgICcgKyBsbls6
:::MTYwXSwgJ2dyaXMnKQogICAgICAgICAgICAgICAgaWYgcC5yZXR1cm5jb2RlID09
:::IDA6CiAgICAgICAgICAgICAgICAgICAgbG9nKCd5dC1kbHAgYWN0dWFsaXphZG8u
:::IFJlaW5pY2lhIGxhIGFwbGljYWNpw7NuIHBhcmEgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAndXNhciBsYSB2ZXJzacOzbiBudWV2YS4nLCAnb2snKQogICAgICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBsb2coJ0xhIGFjdHVh
:::bGl6YWNpw7NuIGZhbGzDsyAowr9zaW4gaW50ZXJuZXQ/KS4nLCAnZXJyb3InKQog
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAg
:::ICBsb2coZidObyBzZSBwdWRvIGVqZWN1dGFyIHBpcDoge2V9JywgJ2Vycm9yJykK
:::ICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::ZmluJywgJ2FjdHVhbGl6YWNpb24nLCBUcnVlLCAnJykpCgogICAgICAgIGRlZiBf
:::bXNnX2Vycm9yKHNlbGYsIGUpOgogICAgICAgICAgICBsaW5lYXMgPSBbbCBmb3Ig
:::bCBpbiBzdHIoZSkuc3RyaXAoKS5zcGxpdGxpbmVzKCkgaWYgbC5zdHJpcCgpXQog
:::ICAgICAgICAgICByZXR1cm4gKGxpbmVhc1swXVs6MjUwXSBpZiBsaW5lYXMKICAg
:::ICAgICAgICAgICAgICAgICBlbHNlIGYne3R5cGUoZSkuX19uYW1lX199OiBzaW4g
:::ZGV0YWxsZXMnKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBhcnJhbnF1ZQogICAgICAgIGRlZiBfYXJy
:::YW5xdWUoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX2xvZyhmJ011c2lrQUxBTiB2
:::e0FQUF9WfScsICd0aXR1bG8nKQogICAgICAgICAgICBzZWxmLl9sb2coJ05vdmVk
:::YWRlcyB2Mi4yNjogYnVzY2EgY2FuY2lvbmVzIHBvciBub21icmUgZW4gZWwgJwog
:::ICAgICAgICAgICAgICAgICAgICAgJ2dydXBvIMKrQnVzY2FyIGVuIFlvdVR1YmXC
:::uyAoc2luIHBlZ2FyIFVSTCksIGVsaWdlICcKICAgICAgICAgICAgICAgICAgICAg
:::ICd2YXJpYXMgY29uIEN0cmwrY2xpYyB5IGRlc2PDoXJnYWxhcyBlbiBjb2xhOyB5
:::IGVsICcKICAgICAgICAgICAgICAgICAgICAgICd0ZW1hIG51ZXZvIMKrQWxhbnMg
:::VG91Y2jCuy4gQ3RybCtVOiBhY3R1YWxpemFyICcKICAgICAgICAgICAgICAgICAg
:::ICAgICd5dC1kbHAgwrcgQ3RybCtMOiBsaW1waWFyIHJlZ2lzdHJvJywgJ2dyaXMn
:::KQogICAgICAgICAgICB0aHJlYWRpbmcuVGhyZWFkKHRhcmdldD1zZWxmLl9oaWxv
:::X3ZlcnNpb24sIGRhZW1vbj1UcnVlKS5zdGFydCgpCgogICAgICAgIGRlZiBfaGls
:::b192ZXJzaW9uKHNlbGYpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgog
:::ICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBpZiBZVF9ETFAg
:::aXMgTm9uZToKICAgICAgICAgICAgICAgIGxvZygneXQtZGxwIG5vIGVzdMOhIGlu
:::c3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAgICAgICAgICAgJ0Rlc2Nhcmdh
:::ZG9yTXVzaWNhLmJhdCBwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ3ZlcnNpb24nLCBUcnVlLCAnJykp
:::CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgaW5zdGFsYWRhID0gWVRfRExQLnZlcnNpb24uX192ZXJzaW9uX18K
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIGlu
:::c3RhbGFkYSA9ICc/JwogICAgICAgICAgICB1bHRpbWEgPSBOb25lCiAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgIHdpdGggdXJsb3BlbignaHR0cHM6Ly9w
:::eXBpLm9yZy9weXBpL3l0LWRscC9qc29uJywgdGltZW91dD0xMikgYXMgcjoKICAg
:::ICAgICAgICAgICAgICAgICB1bHRpbWEgPSBqc29uLmxvYWRzKHIucmVhZCgpLmRl
:::Y29kZSgndXRmLTgnKSlbJ2luZm8nXVsndmVyc2lvbiddCiAgICAgICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICB1bHRpbWEgPSBOb25lCiAg
:::ICAgICAgICAgIGlmIHVsdGltYSBpcyBOb25lOgogICAgICAgICAgICAgICAgbG9n
:::KGYneXQtZGxwOiB2ZXJzacOzbiB7aW5zdGFsYWRhfSAnCiAgICAgICAgICAgICAg
:::ICAgICAgJyhubyBzZSBwdWRvIGNvbXByb2JhciBzaSBoYXkgbm92ZWRhZGVzKS4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgIGVsaWYgc3RyKHVsdGltYSkgPT0gc3RyKGlu
:::c3RhbGFkYSk6CiAgICAgICAgICAgICAgICBsb2coZid5dC1kbHA6IGVuIGxhIHVs
:::dGltYSB2ZXJzaW9uICh7aW5zdGFsYWRhfSkuJywgJ2luZm8nKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKGYneXQtZGxwOiBoYXkgdmVyc2lv
:::biBudWV2YSAoe3VsdGltYX0pOyBpbnN0YWxhZGE6ICcKICAgICAgICAgICAgICAg
:::ICAgICBmJ3tpbnN0YWxhZGF9LiBQdWxzYSBDdHJsK1UgcGFyYSBhY3R1YWxpemFy
:::LicsICdhdmlzbycpCiAgICAgICAgICAgIGlmIEZGTVBFRyBpcyBOb25lOgogICAg
:::ICAgICAgICAgICAgbG9nKCdGRm1wZWc6IE5PIEVOQ09OVFJBRE8g4oCUIGVqZWN1
:::dGEgRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0ICcKICAgICAgICAgICAgICAgICAgICAn
:::cGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgICAgICBsb2coZidGRm1wZWc6IE9LICh7RkZNUEVHfSknLCAnZ3Jp
:::cycpCiAgICAgICAgICAgIGxvZygnQ2FycGV0YSBkZSBndWFyZGFkbzogJyArIHN0
:::cihBSlVTVEVTLmdldCgnZGVzdGlubycpKSwgJ2dyaXMnKQogICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2ZpbicsICd2ZXJzaW9uJywgVHJ1ZSwgJycpKQoKCiMgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLSBtYWluCmRlZiBtYWluKCk6CiAgICBfcmVjb25maWd1cmFyX3Nh
:::bGlkYSgpCiAgICAjIFt2Mi4yNF0gUGFyw6FtZXRybyBvcGNpb25hbCAtLWF2aXNv
:::LWxpc3RvIEFSQ0hJVk8gKHNvbG8gbG8gcGFzYSBlbAogICAgIyBpbnN0YWxhZG9y
:::IC5zaCBkZSBMaW51eCk6IGVuIGN1YW50byBsYSB2ZW50YW5hIGVzdMOhIGNyZWFk
:::YSB5CiAgICAjIGRpYnVqYWRhLCBzZSBlc2NyaWJlIEFSQ0hJVk8uIEVsIC5zaCBl
:::c3BlcmEgZXNlIGFyY2hpdm8geSwgYWwKICAgICMgYXBhcmVjZXIsIGNpZXJyYSBz
:::dSB0ZXJtaW5hbCBkZWphbmRvIGxhIEdVSSBzb2xhIChpZ3VhbCBxdWUgZWwKICAg
:::ICMgLmJhdCBlbiBXaW5kb3dzIGNvbiBzdGFydCAiIiBweXRob253LmV4ZSkuIEVu
:::IFdpbmRvd3Mgbm8gc2UgcGFzYQogICAgIyB5IGVzdG8gbm8gc2UgdXNhLgogICAg
:::YXJjaGl2b19saXN0byA9IE5vbmUKICAgIGFyZ3MgPSBzeXMuYXJndlsxOl0KICAg
:::IGlmICctLWF2aXNvLWxpc3RvJyBpbiBhcmdzOgogICAgICAgIGkgPSBhcmdzLmlu
:::ZGV4KCctLWF2aXNvLWxpc3RvJykKICAgICAgICBpZiBpICsgMSA8IGxlbihhcmdz
:::KToKICAgICAgICAgICAgYXJjaGl2b19saXN0byA9IGFyZ3NbaSArIDFdCiAgICAj
:::IFt2Mi4yNV0gR3VhcmRhciBsYSBydXRhIGRlbCBpbnN0YWxhZG9yIHF1ZSBub3Mg
:::aGEgbGFuemFkbyAodmVyCiAgICAjIF9ndWFyZGFyX2luc3RhbGFkb3JfZGVzZGVf
:::ZW50b3JubykuCiAgICBfZ3VhcmRhcl9pbnN0YWxhZG9yX2Rlc2RlX2VudG9ybm8o
:::KQogICAgaWYgbm90IFRLX09LOgogICAgICAgIHByaW50KCdFc3RhIGFwbGljYWNp
:::w7NuIG5lY2VzaXRhIFRraW50ZXIgKGludGVyZmF6IGdyw6FmaWNhKS4nKQogICAg
:::ICAgIHByaW50KCdFbCBQeXRob24gYWN0dWFsIG5vIGxvIGluY2x1eWUuJykKICAg
:::ICAgICBwcmludCgnVnVlbHZlIGEgZWplY3V0YXIgRGVzY2FyZ2Fkb3JNdXNpY2Eu
:::YmF0IHBhcmEgaW5zdGFsYXIgZWwgJwogICAgICAgICAgICAgICdQeXRob24gYWRl
:::Y3VhZG8uJykKICAgICAgICByZXR1cm4gMQogICAgY29tcHJvYmFyX2VudG9ybm8o
:::KQogICAgYXBwID0gQXBwKCkKICAgIGlmIGFyY2hpdm9fbGlzdG86CiAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAjIERpYnVqYXIgbGEgdmVudGFuYSBZQSAoYW50ZXMg
:::ZGUgbWFpbmxvb3ApIHBhcmEgcXVlIGVsIC5zaAogICAgICAgICAgICAjIGNpZXJy
:::ZSBzdSB0ZXJtaW5hbCBlbiBlbCBtb21lbnRvIGV4YWN0bzogbmkgYW50ZXMgKHF1
:::ZWRhcsOtYQogICAgICAgICAgICAjIHVuIHZhY8OtbyBzaW4gdmVudGFuYSkgbmkg
:::ZGVzcHXDqXMgKHNvYnJhcsOtYSB1biB0ZXJtaW5hbCkuCiAgICAgICAgICAgIGFw
:::cC51cGRhdGVfaWRsZXRhc2tzKCkKICAgICAgICAgICAgYXBwLnVwZGF0ZSgpCiAg
:::ICAgICAgICAgIHdpdGggb3BlbihhcmNoaXZvX2xpc3RvLCAndycsIGVuY29kaW5n
:::PSd1dGYtOCcpIGFzIF9mOgogICAgICAgICAgICAgICAgX2Yud3JpdGUoJ29rJykK
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCiAgICBh
:::cHAubWFpbmxvb3AoKQogICAgcmV0dXJuIDAKCgppZiBfX25hbWVfXyA9PSAnX19t
:::YWluX18nOgogICAgdHJ5OgogICAgICAgIHN5cy5leGl0KG1haW4oKSkKICAgIGV4
:::Y2VwdCBTeXN0ZW1FeGl0OgogICAgICAgIHJhaXNlCiAgICBleGNlcHQgQmFzZUV4
:::Y2VwdGlvbjoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggb3BlbihMT0df
:::RVJST1JFUywgJ2EnLCBlbmNvZGluZz0ndXRmLTgnKSBhcyBmaDoKICAgICAgICAg
:::ICAgICAgIGZoLndyaXRlKHRyYWNlYmFjay5mb3JtYXRfZXhjKCkgKyAnXG4nKQog
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKICAgICAg
:::ICByYWlzZQo=
