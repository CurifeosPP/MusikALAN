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
title MusikALAN v2.24
rem  Marca de version: la busca este mismo archivo con findstr para
rem  compararse con la ultima release publicada en GitHub.
rem  NO cambiar el formato de la linea siguiente.
rem VERSION-BUSCABLE: 2.24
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
echo    %C_TIT%MusikALAN v2.24%C_FIN% - preparando el entorno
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
title MusikALAN v2.24 - YouTube a AAC/MP3/FLAC/WAV/WMA/AVI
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
:::bGEgdmVudGFuYSBxdWUgc2UgdXNhIGEKZGlhcmlvICh0ZW1hIG9zY3Vyby9jbGFy
:::bywgZXN0aW1hY2lvbiBkZSB0YW1hbm8geSBjb21wcm9iYWRvciBkZQpjYWxpZGFk
:::IGRlIGxhIGNhcnBldGEpLiBEZXNkZSBsYSB2Mi4xNywgbGEgc2VsZWNjacOzbiBk
:::ZSBjYWxpZGFkIGVzIGVzdHJpY3RhOiBzaSBZb3VUdWJlIG5vIG9mcmVjZSBsYSBj
:::YWxpZGFkIHBlZGlkYSwgc2UgcmVpbnRlbnRhIGF1dG9tw6F0aWNhbWVudGUuIExh
:::IGNhcnBldGEgZGUgZ3VhcmRhZG8gcG9yIGRlZmVjdG8gZXMgbGEKY2FycGV0YSBN
:::dXNpY2EgZGUgV2luZG93cywgeSBsb3MgYXJjaGl2b3MgdmFuIGRpcmVjdG9zIGEg
:::ZWxsYSwgc2luCnN1YmNhcnBldGFzIHBvciBmb3JtYXRvLiBUcmFzIGNhZGEgZGVz
:::Y2FyZ2Egc2UgZXNjcmliZW4gbGFzIGV0aXF1ZXRhcwpkZWwgYXJjaGl2byAoYXJ0
:::aXN0YSBzaW4gZWwgc3VmaWpvICIgLSBUb3BpYyIsIGFsYnVtLCB0aXR1bG8sIGFu
:::bywgVVJMKQplbiBlbCBNSVNNTyBmb3JtYXRvIGJpbmFyaW8gcXVlIHVzYSBGRm1w
:::ZWcgZW4gbG9zIE1QMyBxdWUgbG9zCnJlcHJvZHVjdG9yZXMgYmFyYXRvcyBTSSBs
:::ZWVuIChJRDN2Mi40ICsgdGV4dG9zIFVURi0xNiBjb24gQk9NLAp2ZXJpZmljYWRv
:::IGNvbnRyYSB1biBNUDMgcmVhbCBkZXNjYXJnYWRvIGNvbiBTbmFwdHViZSksIHkg
:::bGEgY2FyYXR1bGEKU0lFTVBSRSBzZSBpbmNydXN0YSBlbiBKUEVHOiBsYSBtaW5p
:::YXR1cmEgZGUgWW91VHViZSB2aWVuZSBlbiBXZWJQIHkKbXVjaG9zIHJlcHJvZHVj
:::dG9yZXMgc29sbyBsZWVuIEpQRUcgKGlndWFsIHF1ZSAtLWNvbnZlcnQtdGh1bWJu
:::YWlscwpqcGcgZGVsIGNvbWFuZG8gYW50aWd1bywgcXVlIGVzIGxvIHF1ZSBzaSBm
:::dW5jaW9uYWJhKS4KCkRlc2RlIGxhIHYyLjcgVE9ET1MgbG9zIGZvcm1hdG9zIGxs
:::ZXZhbiBsYXMgZXRpcXVldGFzIGVuIHN1IGZvcm1hCmVzdGFuZGFyIHkgdmVyaWZp
:::Y2FkYTogSUQzdjIuNCArIFVURi0xNiBlbiAubXAzLCBhdG9tb3MgTVA0ICjCqW5h
:::bSwKwqlBUlQsIMKpYWxiLCBjb3ZyLi4uKSBlbiAubTRhIGNvbW8gaVR1bmVzLCBJ
:::RDMgZGVudHJvIGRlbCBSSUZGIGVuCi53YXYsIFZvcmJpcyArIFBpY3R1cmUgZW4g
:::LmZsYWMsIEFTRiAoVGl0bGUvQXV0aG9yL1dNLyopIGVuIC53bWEgeQpSSUZGIElO
:::Rk8gKElOQU0vSUFSVC9JUFJEKSBlbiAuYXZpLiBMYSBjYXJhdHVsYSBzZSBlc2Ny
:::aWJlIFNJRU1QUkUKY29uIG11dGFnZW4sIG51bmNhIHZpYSBFbWJlZFRodW1ibmFp
:::bCBkZSB5dC1kbHA6IHN1cyBtZXRvZG9zCmludGVybm9zIGNhbWJpYW4gZW50cmUg
:::dmVyc2lvbmVzIHkgZnVlcm9uIGxhIGZ1ZW50ZSBkZSBwb3J0YWRhcwpQTkcvbWFs
:::IGNvbnZlcnRpZGFzIHF1ZSBoYWNpYW4gcXVlIGxvcyByZXByb2R1Y3RvcmVzIGJh
:::cmF0b3MKZGVzY2FydGFyYW4gdGFtYmllbiBhcnRpc3RhIHkgYWxidW0uCgpEZXNk
:::ZSBsYSB2Mi4xNiBsb3MgLm00YSBsbGV2YW4gQURFTUFTIGVsIE1JU01PIHRhZyBJ
:::RDN2Mi40IGRlbCBNUDMKKGFydGlzdGEsIGFsYnVtLCB0aXR1bG8sIGFubywgVVJM
:::IHkgY2FyYXR1bGEgSlBFRykgZGVudHJvIGRlIHVuYSBjYWphCidmcmVlJyBhbCBp
:::bmljaW8gZGVsIGFyY2hpdm8sIGNvbiBsYXMgdGFibGFzIHN0Y28vY282NCByZWFq
:::dXN0YWRhczoKZWwgU2hlbmp1IGlnbm9yYSBsb3MgYXRvbW9zIE1QNCAocHJvYmFk
:::byBlbiB2Mi43L3YyLjgpIHBlcm8gbGVlIGVsCklEMyBkZSBsb3MgTVAzLCB5IHVu
:::YSBjYWphICdmcmVlJyB2YWxpZGEgZGVsYW50ZSBkZWwgZnR5cCBtYW50aWVuZSBl
:::bAphcmNoaXZvIDEwMCUgcmVwcm9kdWNpYmxlICh1biBJRDMgY3J1ZG8gYW50ZXMg
:::ZGUgZnR5cCBkYWJhICJlcnJvciIgZW4KZWwgZmlybXdhcmUgeSBubyBzZSByZXBy
:::b2R1Y2lhIG5hZGEpLgoKVXNvOiAgcHl0aG9uIGRlc2NhcmdhZG9yLnB5ICAgKG8g
:::ZG9ibGUgY2xpYyBlbiBEZXNjYXJnYWRvck11c2ljYS5iYXQpClNpIGxhIFVSTCBw
:::ZXJ0ZW5lY2UgYSB1bmEgbGlzdGEgZGUgcmVwcm9kdWNjaW9uLCBlbCBwcm9ncmFt
:::YSBwcmVndW50YQpzaSBiYWphciBzb2xvIGxhIGNhbmNpb24gcGVnYWRhIG8gbGEg
:::cGxheWxpc3QgY29tcGxldGEgKGNvbiB1bmEgcGF1c2EKZGUgMiBzIGVudHJlIGNh
:::bmNpb25lcyBwYXJhIG5vIHNhdHVyYXIgYSBZb3VUdWJlKS4KIiIiCgppbXBvcnQg
:::anNvbgppbXBvcnQgb3MKaW1wb3J0IHF1ZXVlCmltcG9ydCByZQppbXBvcnQgc2h1
:::dGlsCmltcG9ydCBzdWJwcm9jZXNzCmltcG9ydCBzeXMKaW1wb3J0IHRlbXBmaWxl
:::CmltcG9ydCB0aHJlYWRpbmcKaW1wb3J0IHRpbWUKaW1wb3J0IHRyYWNlYmFjawpm
:::cm9tIHBhdGhsaWIgaW1wb3J0IFBhdGgKZnJvbSB1cmxsaWIucGFyc2UgaW1wb3J0
:::IHBhcnNlX3FzLCB1cmxlbmNvZGUsIHVybHBhcnNlLCB1cmx1bnBhcnNlCmZyb20g
:::dXJsbGliLnJlcXVlc3QgaW1wb3J0IHVybG9wZW4KCkFQUF9WID0gJzIuMjQnCkFQ
:::UF9ESVIgPSBQYXRoKF9fZmlsZV9fKS5yZXNvbHZlKCkucGFyZW50ClJVVEFfQUpV
:::U1RFUyA9IEFQUF9ESVIgLyAnYWp1c3Rlcy5qc29uJwpMT0dfRVJST1JFUyA9IEFQ
:::UF9ESVIgLyAnZGVzY2FyZ2Fkb3JfZXJyb3Jlcy5sb2cnCgojIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0gc2FsaWRhCiMgQWwgZWplY3V0YXJzZSBjb24gcHl0aG9udy5leGUgKHNp
:::biBjb25zb2xhKSBzdGRvdXQvc3RkZXJyIHNvbiBOb25lOgojIGN1YWxxdWllciBw
:::cmludCBmYWxsYXJpYS4gTG9zIHJlZGlyaWdpbW9zIGEgdW4gc2l0aW8gc2VndXJv
:::Lgp0cnk6CiAgICBpZiBzeXMuc3Rkb3V0IGlzIE5vbmU6CiAgICAgICAgc3lzLnN0
:::ZG91dCA9IG9wZW4ob3MuZGV2bnVsbCwgJ3cnLCBlbmNvZGluZz0ndXRmLTgnKQpl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgcGFzcwp0cnk6CiAgICBpZiBzeXMuc3RkZXJy
:::IGlzIE5vbmU6CiAgICAgICAgc3lzLnN0ZGVyciA9IG9wZW4oTE9HX0VSUk9SRVMs
:::ICdhJywgZW5jb2Rpbmc9J3V0Zi04JykKZXhjZXB0IEV4Y2VwdGlvbjoKICAgIHBh
:::c3MKCgpkZWYgX3JlY29uZmlndXJhcl9zYWxpZGEoKToKICAgICIiIkV2aXRhIGNy
:::YXNoZXMgcG9yIGNhcmFjdGVyZXMgcmFyb3Mgc2kgbGEgc2FsaWRhIHNlIHJlZGly
:::aWdlLiIiIgogICAgZm9yIHMgaW4gKHN5cy5zdGRvdXQsIHN5cy5zdGRlcnIpOgog
:::ICAgICAgIHRyeToKICAgICAgICAgICAgaWYgcyBhbmQgaGFzYXR0cihzLCAncmVj
:::b25maWd1cmUnKToKICAgICAgICAgICAgICAgIHMucmVjb25maWd1cmUoZXJyb3Jz
:::PSdyZXBsYWNlJykKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICBwYXNzCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRraW50ZXIKdHJ5OgogICAgaW1w
:::b3J0IHRraW50ZXIgYXMgdGsKICAgIGZyb20gdGtpbnRlciBpbXBvcnQgZmlsZWRp
:::YWxvZywgbWVzc2FnZWJveCwgdHRrCiAgICBmcm9tIHRraW50ZXIuc2Nyb2xsZWR0
:::ZXh0IGltcG9ydCBTY3JvbGxlZFRleHQKICAgIFRLX09LID0gVHJ1ZQpleGNlcHQg
:::RXhjZXB0aW9uOgogICAgVEtfT0sgPSBGYWxzZQoKCiMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSBhanVzdGVzCmRlZiBfY2FycGV0YV9tdXNpY2EoKToKICAgICIiIkNhcnBldGEg
:::J011c2ljYScgcmVhbCBkZWwgdXN1YXJpbyAoRk9MREVSSURfTXVzaWMgZGUgV2lu
:::ZG93cykuIiIiCiAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICBpbXBvcnQgY3R5cGVzCgogICAgICAgICAgICBjbGFzcyBfR1VJ
:::RChjdHlwZXMuU3RydWN0dXJlKToKICAgICAgICAgICAgICAgIF9maWVsZHNfID0g
:::WygnRDEnLCBjdHlwZXMuY191bG9uZyksICgnRDInLCBjdHlwZXMuY191c2hvcnQp
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgKCdEMycsIGN0eXBlcy5jX3Vz
:::aG9ydCksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAoJ0Q0JywgY3R5cGVz
:::LmNfdWJ5dGUgKiA4KV0KCiAgICAgICAgICAgIG11c2ljYSA9IF9HVUlEKDB4NEJE
:::OEQ1NzEsIDB4NkQxOSwgMHg0OEQzLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAoY3R5cGVzLmNfdWJ5dGUgKiA4KSgweEJFLCAweDk3LCAweDAzLCAweDM4LAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAw
:::eDVGLCAweDdGLCAweEM1LCAweENFKSkKICAgICAgICAgICAgcHRyID0gY3R5cGVz
:::LmNfd2NoYXJfcCgpCiAgICAgICAgICAgIGlmIGN0eXBlcy53aW5kbGwuc2hlbGwz
:::Mi5TSEdldEtub3duRm9sZGVyUGF0aCgKICAgICAgICAgICAgICAgICAgICBjdHlw
:::ZXMuYnlyZWYobXVzaWNhKSwgMCwgTm9uZSwKICAgICAgICAgICAgICAgICAgICBj
:::dHlwZXMuYnlyZWYocHRyKSkgPT0gMCBhbmQgcHRyLnZhbHVlOgogICAgICAgICAg
:::ICAgICAgcnV0YSA9IHB0ci52YWx1ZQogICAgICAgICAgICAgICAgY3R5cGVzLndp
:::bmRsbC5vbGUzMi5Db1Rhc2tNZW1GcmVlKHB0cikKICAgICAgICAgICAgICAgIHJl
:::dHVybiBydXRhCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::cGFzcwogICAgcmV0dXJuIHN0cihQYXRoLmhvbWUoKSAvICdNdXNpYycpCgoKZGVm
:::IF9kZXN0aW5vX2FwcGRhdGFfdmllam8oKToKICAgICIiIkNhcnBldGEgZGVsIHBy
:::b2dyYW1hIChlcmEgZWwgZGVzdGlubyBwb3IgZGVmZWN0byBlbiBsYSB2Mi4yKS4i
:::IiIKICAgIGJhc2UgPSBvcy5lbnZpcm9uLmdldCgnQVBQREFUQScpIG9yIHN0cihQ
:::YXRoLmhvbWUoKSAvICdBcHBEYXRhJyAvICdSb2FtaW5nJykKICAgIHJldHVybiBz
:::dHIoUGF0aChiYXNlKSAvICdNdXNpa0FMQU4nKQoKCmRlZiBfZGVzdGlub19wb3Jf
:::ZGVmZWN0bygpOgogICAgIiIiTG9zIGFyY2hpdm9zIHNlIGd1YXJkYW4gZW4gbGEg
:::Y2FycGV0YSBNdXNpY2EgZGVsIHVzdWFyaW8uIiIiCiAgICByZXR1cm4gX2NhcnBl
:::dGFfbXVzaWNhKCkKCgpBSlVTVEVTX0RFRkVDVE8gPSB7CiAgICAnZGVzdGlubyc6
:::IF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCksCiAgICAndGVtYSc6ICdPc2N1cm8nLAog
:::ICAgJ2Zvcm1hdG8nOiAnQUFDJywKICAgICdjYWxpZGFkJzogJzEyOGsnLAogICAg
:::J2VtYmViZXInOiBUcnVlLAogICAgJ2Nvb2tpZXMnOiAnJywgICAgIyB2Mi45OiBu
:::YXZlZ2Fkb3IgY3V5YXMgY29va2llcyB1c2FyIHNpIFlvdVR1YmUgYmxvcXVlYQp9
:::CgoKZGVmIGNhcmdhcl9hanVzdGVzKCk6CiAgICBhID0gZGljdChBSlVTVEVTX0RF
:::RkVDVE8pCiAgICB0cnk6CiAgICAgICAgYS51cGRhdGUoanNvbi5sb2FkcyhSVVRB
:::X0FKVVNURVMucmVhZF90ZXh0KGVuY29kaW5nPSd1dGYtOCcpKSkKICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgYS5wb3AoJ25hdmVnYWRvcics
:::IE5vbmUpICAjIHYyLjIgbyBhbnRlcmlvcjogbGEgc2VjY2lvbiBkZSBjb29raWVz
:::IHlhIG5vIGV4aXN0ZQogICAgIyBtaWdyYWNpb25lcyBkZWwgZGVzdGlubyBkZSBn
:::dWFyZGFkbzoKICAgICMgIMK3IHYyLjAvMi4xIHVzYWJhIE11c2ljL1lURG93bmxv
:::YWRlcgogICAgIyAgwrcgdjIuMiB1c2FiYSBsYSBjYXJwZXRhIGRlbCBwcm9ncmFt
:::YSAoQXBwRGF0YVxSb2FtaW5nXE11c2lrQUxBTikKICAgICMgRGVzZGUgbGEgdjIu
:::MyBlbCBkZXN0aW5vIHBvciBkZWZlY3RvIGVzIGxhIGNhcnBldGEgTXVzaWNhIGRl
:::bCB1c3VhcmlvLAogICAgIyBhc2kgcXVlIHNpIGVsIGFqdXN0ZSBhcHVudGEgYSBj
:::dWFscXVpZXJhIGRlIGxvcyBkb3MsIHNlIGFjdHVhbGl6YS4KICAgIGRlc3Rpbm8g
:::PSBzdHIoYS5nZXQoJ2Rlc3Rpbm8nKSBvciAnJykucmVwbGFjZSgnXFwnLCAnLycp
:::LnJzdHJpcCgnLycpLmxvd2VyKCkKICAgIGlmICd5dGRvd25sb2FkZXInIGluIGRl
:::c3Rpbm86CiAgICAgICAgYVsnZGVzdGlubyddID0gQUpVU1RFU19ERUZFQ1RPWydk
:::ZXN0aW5vJ10KICAgIGVsc2U6CiAgICAgICAgdmllam8gPSBfZGVzdGlub19hcHBk
:::YXRhX3ZpZWpvKCkucmVwbGFjZSgnXFwnLCAnLycpLnJzdHJpcCgnLycpLmxvd2Vy
:::KCkKICAgICAgICBpZiBkZXN0aW5vIGFuZCAoZGVzdGlubyA9PSB2aWVqbwogICAg
:::ICAgICAgICAgICAgICAgICAgICBvciBkZXN0aW5vLnN0YXJ0c3dpdGgodmllam8g
:::KyAnLycpKToKICAgICAgICAgICAgYVsnZGVzdGlubyddID0gQUpVU1RFU19ERUZF
:::Q1RPWydkZXN0aW5vJ10KICAgIHJldHVybiBhCgoKZGVmIGd1YXJkYXJfYWp1c3Rl
:::cygpOgogICAgdHJ5OgogICAgICAgIFJVVEFfQUpVU1RFUy53cml0ZV90ZXh0KAog
:::ICAgICAgICAgICBqc29uLmR1bXBzKEFKVVNURVMsIGVuc3VyZV9hc2NpaT1GYWxz
:::ZSwgaW5kZW50PTIpLAogICAgICAgICAgICBlbmNvZGluZz0ndXRmLTgnKQogICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoKQUpVU1RFUyA9IGNhcmdh
:::cl9hanVzdGVzKCkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdXRpbHMKZGVmIGZtdF90
:::YW0obik6CiAgICBpZiBub3QgbjoKICAgICAgICByZXR1cm4gJ+KAlCcKICAgIG4g
:::PSBmbG9hdChuKQogICAgZm9yIHUgaW4gKCdCJywgJ0tpQicsICdNaUInLCAnR2lC
:::Jyk6CiAgICAgICAgaWYgbiA8IDEwMjQgb3IgdSA9PSAnR2lCJzoKICAgICAgICAg
:::ICAgcmV0dXJuIGYne2ludChuKX0ge3V9JyBpZiB1ID09ICdCJyBlbHNlIGYne246
:::LjFmfSB7dX0nCiAgICAgICAgbiAvPSAxMDI0CgoKZGVmIGZtdF90aWVtKHMpOgog
:::ICAgaWYgcyBpcyBOb25lOgogICAgICAgIHJldHVybiAn4oCUJwogICAgcyA9IGlu
:::dChzKQogICAgaCwgciA9IGRpdm1vZChzLCAzNjAwKQogICAgbSwgeCA9IGRpdm1v
:::ZChyLCA2MCkKICAgIHJldHVybiBmJ3tofTp7bTowMmR9Ont4OjAyZH0nIGlmIGgg
:::ZWxzZSBmJ3ttOjAyZH06e3g6MDJkfScKCgpkZWYgbGltcGlhcl9ub21icmUodCk6
:::CiAgICB0ID0gcmUuc3ViKHInWzw+OiIvXFx8PypceDAwLVx4MWZdJywgJ18nLCBz
:::dHIodCkpLnN0cmlwKCcgLicpCiAgICByZXR1cm4gdFs6MTUwXSBvciAnc2luX3Rp
:::dHVsbycKCgpkZWYgc2luX3BsYXlsaXN0KHVybCk6CiAgICAiIiJRdWl0YSBlbCBw
:::YXLDoW1ldHJvIGxpc3Q9IGRlIGxhIFVSTCAobW9kbyBzb2xvIHZpZGVvKS4iIiIK
:::ICAgIHRyeToKICAgICAgICBwID0gdXJscGFyc2UodXJsKQogICAgICAgIHEgPSBw
:::YXJzZV9xcyhwLnF1ZXJ5KQogICAgICAgIGlmICdsaXN0JyBpbiBxOgogICAgICAg
:::ICAgICBkZWwgcVsnbGlzdCddCiAgICAgICAgICAgIHJldHVybiB1cmx1bnBhcnNl
:::KHAuX3JlcGxhY2UocXVlcnk9dXJsZW5jb2RlKHEsIGRvc2VxPVRydWUpKSksIFRy
:::dWUKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgcmV0dXJu
:::IHVybCwgRmFsc2UKCgpkZWYgZXNfdXJsX3BsYXlsaXN0KHVybCk6CiAgICAiIiJU
:::cnVlIHNpIGxhIFVSTCBwZXJ0ZW5lY2UgYSB1bmEgbGlzdGEgZGUgcmVwcm9kdWNj
:::acOzbiAobGxldmEgbGlzdD0pLiIiIgogICAgdHJ5OgogICAgICAgIHJldHVybiAn
:::bGlzdCcgaW4gcGFyc2VfcXModXJscGFyc2UodXJsKS5xdWVyeSkKICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIGVzX3NvbG9f
:::bGlzdGEodXJsKToKICAgICIiIlRydWUgc2kgbGEgVVJMIGVzIHVuYSBwbGF5bGlz
:::dCBwdXJhLCBzaW4gdmlkZW8gaW5kaXZpZHVhbCAoc2luIHY9KS4iIiIKICAgIHRy
:::eToKICAgICAgICBwID0gdXJscGFyc2UodXJsKQogICAgICAgIGlmICd2JyBpbiBw
:::YXJzZV9xcyhwLnF1ZXJ5KSBvciAneW91dHUuYmUnIGluIChwLm5ldGxvYyBvciAn
:::Jyk6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHJldHVybiAocC5w
:::YXRoIG9yICcnKS5yc3RyaXAoJy8nKS5lbmRzd2l0aCgnL3BsYXlsaXN0JykKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIGFi
:::cmlyX2NhcnBldGEocnV0YSk6CiAgICB0cnk6CiAgICAgICAgaWYgb3MubmFtZSA9
:::PSAnbnQnOgogICAgICAgICAgICBvcy5zdGFydGZpbGUoc3RyKHJ1dGEpKSAgIyBu
:::b3FhOiBzb2xvIFdpbmRvd3MKICAgICAgICBlbHNlOgogICAgICAgICAgICBzdWJw
:::cm9jZXNzLlBvcGVuKFsneGRnLW9wZW4nLCBzdHIocnV0YSldKQogICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGZm
:::bXBlZwpkZWYgYnVzY2FyX2ZmbXBlZygpOgogICAgZXhlID0gc2h1dGlsLndoaWNo
:::KCdmZm1wZWcnKQogICAgaWYgZXhlOgogICAgICAgIHJldHVybiBQYXRoKGV4ZSkK
:::ICAgIGNhbmRpZGF0b3MgPSBbCiAgICAgICAgQVBQX0RJUiAvICdmZm1wZWcnIC8g
:::J2JpbicgLyAnZmZtcGVnLmV4ZScsCiAgICAgICAgQVBQX0RJUiAvICdmZm1wZWcn
:::IC8gJ2JpbicgLyAnZmZtcGVnJywKICAgICAgICBBUFBfRElSIC8gJ3J1bnRpbWUn
:::IC8gJ2ZmbXBlZy5leGUnLAogICAgXQogICAgZm9yIHAgaW4gY2FuZGlkYXRvczoK
:::ICAgICAgICBpZiBwLmV4aXN0cygpOgogICAgICAgICAgICByZXR1cm4gcAogICAg
:::cmV0dXJuIE5vbmUKCgpkZWYgYnVzY2FyX2ZmcHJvYmUoZmZtcGVnKToKICAgIGlm
:::IGZmbXBlZyBpcyBOb25lOgogICAgICAgIHJldHVybiBzaHV0aWwud2hpY2goJ2Zm
:::cHJvYmUnKQogICAgcCA9IGZmbXBlZy53aXRoX25hbWUoJ2ZmcHJvYmUuZXhlJyBp
:::ZiBvcy5uYW1lID09ICdudCcgZWxzZSAnZmZwcm9iZScpCiAgICBpZiBwLmV4aXN0
:::cygpOgogICAgICAgIHJldHVybiBwCiAgICByZXR1cm4gc2h1dGlsLndoaWNoKCdm
:::ZnByb2JlJykKCgpZVF9ETFAgPSBOb25lICAgIyBtw7NkdWxvIHl0X2RscDsgc2Ug
:::cmVsbGVuYSBlbiBjb21wcm9iYXJfZW50b3JubygpCkZGTVBFRyA9IE5vbmUgICAj
:::IHJ1dGEgZGUgZmZtcGVnCkZGUFJPQkUgPSBOb25lICAjIHJ1dGEgZGUgZmZwcm9i
:::ZQoKCmRlZiBjb21wcm9iYXJfZW50b3JubygpOgogICAgZ2xvYmFsIFlUX0RMUCwg
:::RkZNUEVHLCBGRlBST0JFCiAgICB0cnk6CiAgICAgICAgaW1wb3J0IHl0X2RscCBh
:::cyBtb2QKICAgICAgICBZVF9ETFAgPSBtb2QKICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgcGFzcwogICAgRkZNUEVHID0gYnVzY2FyX2ZmbXBlZygpCiAgICBG
:::RlBST0JFID0gYnVzY2FyX2ZmcHJvYmUoRkZNUEVHKQoKCmNsYXNzIFJlZ2lzdHJv
:::OgogICAgIiIiTG9nZ2VyIHBhcmEgeXQtZGxwOiByZWVudsOtYSBhdmlzb3MvZXJy
:::b3JlcyBhbCByZWdpc3RybyBkZSBsYSBHVUkuIiIiCgogICAgZGVmIF9faW5pdF9f
:::KHNlbGYpOgogICAgICAgIHNlbGYubG9nID0gTm9uZSAgIyBsYSBHVUkgbG8gY29u
:::ZWN0YTogbG9nKG1lbnNhamUsIGV0aXF1ZXRhKQoKICAgIGRlZiBkZWJ1ZyhzZWxm
:::LCBtKToKICAgICAgICBwYXNzCgogICAgIyBBdmlzb3MgaW50ZXJub3MgZGUgeXQt
:::ZGxwIHF1ZSBzb2xvIG1ldGVuIHJ1aWRvIGVuIGVsIHJlZ2lzdHJvLgogICAgIyB2
:::Mi4xMzogWW91VHViZSBlbWl0ZSB0cmVzIGF2aXNvcyBJTkZPUk1BVElWT1MgZW4g
:::Y2FzaSB0b2RhcyBsYXMKICAgICMgZGVzY2FyZ2FzIChleHBlcmltZW50b3MgU0FC
:::UiB5IGRlbCBQTyBUb2tlbikuIE5vIGltcGlkZW4gYmFqYXIgbGEKICAgICMgY2Fu
:::Y2lvbiAtLSBsb3MgZm9ybWF0b3MgZGUgYW5kcm9pZC9pb3Mgc2lndWVuIGZ1bmNp
:::b25hbmRvIC0tIHBlcm8KICAgICMgZXNjcml0b3MgZW4gYW1hcmlsbG8gYXN1c3Rh
:::bjogcGFyZWNlIHF1ZSBhbGdvIHNhbGlvIG1hbCBjdWFuZG8gZW4KICAgICMgcmVh
:::bGlkYWQgdG9kbyBmdWUgYmllbi4gU2UgcXVlZGFuIGZ1ZXJhIGRlbCByZWdpc3Ry
:::bzoKICAgIEFWSVNPU19SVUlET1NPUyA9ICgKICAgICAgICAnTm8gc3VwcG9ydGVk
:::IEphdmFTY3JpcHQgcnVudGltZScsICdFSlMnLAogICAgICAgICMgIi4uLiBZb3VU
:::dWJlIG1heSBoYXZlIGVuYWJsZWQgdGhlIFNBQlItb25seSBzdHJlYW1pbmcgZXhw
:::ZXJpbWVudC4uLiIKICAgICAgICAnU0FCUicsCiAgICAgICAgIyAiU29tZSBhbmRy
:::b2lkL2lvcy90diBjbGllbnQgaHR0cHMgZm9ybWF0cyBoYXZlIGJlZW4gc2tpcHBl
:::ZC4uLiIKICAgICAgICAnZm9ybWF0cyBoYXZlIGJlZW4gc2tpcHBlZCcsCiAgICAg
:::ICAgIyAibXdlYiBjbGllbnQgaHR0cHMgZm9ybWF0cyByZXF1aXJlIGEgR1ZTIFBP
:::IFRva2VuLi4uIgogICAgICAgICdQTyBUb2tlbicsCiAgICApCgogICAgZGVmIHdh
:::cm5pbmcoc2VsZiwgbSk6CiAgICAgICAgbSA9IHN0cihtKS5zdHJpcCgpCiAgICAg
:::ICAgaWYgbm90IG0gb3IgYW55KHggaW4gbSBmb3IgeCBpbiBzZWxmLkFWSVNPU19S
:::VUlET1NPUyk6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIGlmIHNlbGYubG9n
:::OgogICAgICAgICAgICBzZWxmLmxvZyhtLCAnYXZpc28nKQoKICAgIGRlZiBlcnJv
:::cihzZWxmLCBtKToKICAgICAgICBtID0gc3RyKG0pLnN0cmlwKCkKICAgICAgICBp
:::ZiBtIGFuZCBzZWxmLmxvZzoKICAgICAgICAgICAgc2VsZi5sb2cobSwgJ2Vycm9y
:::JykKCgpSRUdJU1RSTyA9IFJlZ2lzdHJvKCkKCiMgdjIuMTI6IGJpdHJhdGUgKGti
:::cHMpIGRlbCBhdWRpbyBxdWUgWW91VHViZSBlbnRyZWdvIGVuIGxhIHVsdGltYQoj
:::IGRlc2NhcmdhIChsbyByZWxsZW5hIGVsIGhvb2sgZGUgcHJvZ3Jlc28gYWwgdGVy
:::bWluYXIgZGUgYmFqYXIpLiBTaXJ2ZQojIHBhcmEgZGVjaXIgZW4gZWwgbWVuc2Fq
:::ZSBmaW5hbCBzaSBzZSBjb25zaWd1aW8gbGEgY2FsaWRhZCBwZWRpZGEgbyBzaQoj
:::IFlvdVR1YmUgc29sbyB0ZW5pYSB1bmEgZnVlbnRlIGFsZ28gbWFzIGJhamEuCl9G
:::VUVOVEUgPSB7J2Ficic6IE5vbmV9CgpOT01CUkVTX1BQID0gewogICAgJ0ZGbXBl
:::Z0V4dHJhY3RBdWRpbyc6ICdDb252aXJ0aWVuZG8gZWwgYXVkaW8gY29uIEZGbXBl
:::ZycsCiAgICAnRXh0cmFjdEF1ZGlvJzogJ0NvbnZpcnRpZW5kbyBlbCBhdWRpbycs
:::CiAgICAnRkZtcGVnVGh1bWJuYWlsc0NvbnZlcnRvcic6ICdDb252aXJ0aWVuZG8g
:::bGEgY2Fyw6F0dWxhIGEgSlBHJywKICAgICdUaHVtYm5haWxzQ29udmVydG9yJzog
:::J0NvbnZpcnRpZW5kbyBsYSBjYXLDoXR1bGEnLAogICAgJ0ZGbXBlZ01ldGFkYXRh
:::JzogJ0VzY3JpYmllbmRvIGV0aXF1ZXRhcyAodMOtdHVsby9hcnRpc3RhKScsCiAg
:::ICAnTWV0YWRhdGEnOiAnRXNjcmliaWVuZG8gZXRpcXVldGFzJywKICAgICdFbWJl
:::ZFRodW1ibmFpbCc6ICdJbmNydXN0YW5kbyBsYSBjYXLDoXR1bGEnLAogICAgJ01v
:::dmVGaWxlcyc6ICdPcmdhbml6YW5kbyBhcmNoaXZvcycsCiAgICAnRkZtcGVnTWVy
:::Z2VyJzogJ1VuaWVuZG8gcGlzdGFzIGRlIHZpZGVvIHkgYXVkaW8nLAogICAgJ01l
:::cmdlcic6ICdVbmllbmRvIHBpc3RhcycsCiAgICAnRkZtcGVnVmlkZW9Db252ZXJ0
:::b3InOiAnQ29udmlydGllbmRvIGVsIHZpZGVvJywKICAgICdWaWRlb0NvbnZlcnRv
:::cic6ICdDb252aXJ0aWVuZG8gZWwgdmlkZW8nLAp9CgojIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0gZm9ybWF0b3MKRk9STUFUT1MgPSB7CiAgICAnQUFDJzogZGljdCh0ZXh0bz0n
:::QUFDICgubTRhKScsIGV4dD0nbTRhJywKICAgICAgICAgICAgICAgIGNhbGlkYWRl
:::cz1bJzk2aycsICcxMjhrJ10sIGRlZmVjdG89JzEyOGsnKSwKICAgICdNUDMnOiBk
:::aWN0KHRleHRvPSdNUDMgKC5tcDMpJywgZXh0PSdtcDMnLAogICAgICAgICAgICAg
:::ICAgY2FsaWRhZGVzPVsnOTZrJywgJzEyOGsnLCAnMTkyaycsICcyNTZrJywgJzMy
:::MGsnXSwKICAgICAgICAgICAgICAgIGRlZmVjdG89JzMyMGsnKSwKICAgICdGTEFD
:::JzogZGljdCh0ZXh0bz0nRkxBQyAoLmZsYWMpJywgZXh0PSdmbGFjJywKICAgICAg
:::ICAgICAgICAgICBjYWxpZGFkZXM9WydzaW4gcGVyZGlkYSddLCBkZWZlY3RvPSdz
:::aW4gcGVyZGlkYScpLAogICAgJ1dBVic6IGRpY3QodGV4dG89J1dBViAoLndhdikn
:::LCBleHQ9J3dhdicsCiAgICAgICAgICAgICAgICBjYWxpZGFkZXM9WydzaW4gcGVy
:::ZGlkYSddLCBkZWZlY3RvPSdzaW4gcGVyZGlkYScpLAogICAgJ1dNQSc6IGRpY3Qo
:::dGV4dG89J1dNQSAoLndtYSknLCBleHQ9J3dtYScsCiAgICAgICAgICAgICAgICBj
:::YWxpZGFkZXM9Wyc5NmsnLCAnMTI4ayddLCBkZWZlY3RvPScxMjhrJyksCiAgICAn
:::QVZJJzogZGljdCh0ZXh0bz0nQVZJIC0gc2hlaWp1IDEuOCIgKDEyOHgxNjApJywg
:::ZXh0PSdhdmknLAogICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsnMTI4eDE2MCDC
:::tyAxNiBmcHMnXSwgZGVmZWN0bz0nMTI4eDE2MCDCtyAxNiBmcHMnKSwKfQoKCiMg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLSBwcm9ncmVzbwpkZWYgaG9va3NfZ3VpKGNvbGEpOgog
:::ICAgIiIiQ3JlYSBsb3MgaG9va3MgZGUgeXQtZGxwIHF1ZSBwdWJsaWNhbiBldmVu
:::dG9zIGVuIGxhIGNvbGEgZGUgbGEgR1VJLiIiIgogICAgZXN0YWRvID0geyd0aXR1
:::bG8nOiBGYWxzZSwgJ3BwX3VsdCc6IE5vbmV9CgogICAgZGVmIGxvZyhtLCB0PSdp
:::bmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBkZWYg
:::cHJvZ3Jlc28oZCk6CiAgICAgICAgaWYgZFsnc3RhdHVzJ10gPT0gJ2Rvd25sb2Fk
:::aW5nJzoKICAgICAgICAgICAgaWYgbm90IGVzdGFkb1sndGl0dWxvJ106CiAgICAg
:::ICAgICAgICAgICBpbmZvID0gZC5nZXQoJ2luZm9fZGljdCcpIG9yIHt9CiAgICAg
:::ICAgICAgICAgICB0ID0gaW5mby5nZXQoJ3RpdGxlJykgb3IgUGF0aChkLmdldCgn
:::ZmlsZW5hbWUnKSBvciAnJykuc3RlbQogICAgICAgICAgICAgICAgaWYgdDoKICAg
:::ICAgICAgICAgICAgICAgICBsb2coJ+KZqiAnICsgc3RyKHQpWzo5MF0sICd0aXR1
:::bG8nKQogICAgICAgICAgICAgICAgICAgIGVzdGFkb1sndGl0dWxvJ10gPSBUcnVl
:::CiAgICAgICAgICAgIHRvdGFsID0gZC5nZXQoJ3RvdGFsX2J5dGVzJykgb3IgZC5n
:::ZXQoJ3RvdGFsX2J5dGVzX2VzdGltYXRlJykgb3IgMAogICAgICAgICAgICBkb25l
:::ID0gZC5nZXQoJ2Rvd25sb2FkZWRfYnl0ZXMnLCAwKQogICAgICAgICAgICB2ZWwg
:::PSBkLmdldCgnc3BlZWQnKQogICAgICAgICAgICBldGEgPSBkLmdldCgnZXRhJykK
:::ICAgICAgICAgICAgaWYgdG90YWw6CiAgICAgICAgICAgICAgICBwY3QgPSBkb25l
:::IC8gdG90YWwgKiAxMDAKICAgICAgICAgICAgICAgIHRleHRvID0gZid7cGN0OjUu
:::MWZ9JSDCtyB7Zm10X3RhbShkb25lKX0gLyB7Zm10X3RhbSh0b3RhbCl9JwogICAg
:::ICAgICAgICAgICAgaWYgdmVsOgogICAgICAgICAgICAgICAgICAgIHRleHRvICs9
:::IGYnIMK3IHtmbXRfdGFtKHZlbCl9L3MnCiAgICAgICAgICAgICAgICBpZiBldGEg
:::aXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAgdGV4dG8gKz0gZicgwrcg
:::cXVlZGFuIHtmbXRfdGllbShldGEpfScKICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgncHJvZycsIHBjdCwgdGV4dG8pKQogICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgdiA9IGYne2ZtdF90YW0odmVsKX0vcycgaWYgdmVsIGVsc2UgJycK
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgncHJvZycsIE5vbmUsIGYne2ZtdF90
:::YW0oZG9uZSl9IMK3IHt2fScpKQogICAgICAgIGVsaWYgZFsnc3RhdHVzJ10gPT0g
:::J2ZpbmlzaGVkJzoKICAgICAgICAgICAgZXN0YWRvWydwcF91bHQnXSA9IE5vbmUK
:::ICAgICAgICAgICAgIyB2Mi4xMjogcmVjb3JkYXIgbGEgY2FsaWRhZCBSRUFMIHF1
:::ZSBZb3VUdWJlIGVudHJlZ28gKGVsCiAgICAgICAgICAgICMgZm9ybWF0byBlbGVn
:::aWRvIHB1ZWRlIHNlciBtYXMgYmFqbyBxdWUgZWwgcGVkaWRvKS4gU29sbyBzZQog
:::ICAgICAgICAgICAjIGFjZXB0YSBzaSB0cmFlIGJpdHJhdGU6IGxhIG1pbmlhdHVy
:::YSBubyBsbyB0cmFlIHkgbm8gZGViZQogICAgICAgICAgICAjIG1hY2hhY2FyIGVs
:::IHZhbG9yLgogICAgICAgICAgICBpbmYgPSBkLmdldCgnaW5mb19kaWN0Jykgb3Ig
:::e30KICAgICAgICAgICAgYWJyID0gaW5mLmdldCgnYWJyJykgb3IgaW5mLmdldCgn
:::dGJyJykKICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShhYnIsIChpbnQsIGZsb2F0
:::KSkgYW5kIGFiciA+IDA6CiAgICAgICAgICAgICAgICBfRlVFTlRFWydhYnInXSA9
:::IGZsb2F0KGFicikKICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCAnRGVzY2Fy
:::Z2EgcmVjaWJpZGEuIFByb2Nlc2FuZG8uLi4nLCAnZ3JpcycpKQogICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ3Byb2cnLCAwLCAnUHJvY2VzYW5kby4uLicpKQoKICAgIGRl
:::ZiBwb3N0cHJvY2VzbyhkKToKICAgICAgICBpZiBkWydzdGF0dXMnXSA9PSAnc3Rh
:::cnRlZCc6CiAgICAgICAgICAgIG5vbSA9IChkLmdldCgncG9zdHByb2Nlc3Nvcl9u
:::YW1lJykKICAgICAgICAgICAgICAgICAgIG9yIGQuZ2V0KCdwb3N0cHJvY2Vzc29y
:::Jykgb3IgJ1Bvc3Rwcm9jZXNvJykKICAgICAgICAgICAgaWYgbm9tID09IGVzdGFk
:::b1sncHBfdWx0J106CiAgICAgICAgICAgICAgICByZXR1cm4gICMgeXQtZGxwIGEg
:::dmVjZXMgYW51bmNpYSBlbCBtaXNtbyBwYXNvIGRvcyB2ZWNlcwogICAgICAgICAg
:::ICBlc3RhZG9bJ3BwX3VsdCddID0gbm9tCiAgICAgICAgICAgIHRleHRvID0gTk9N
:::QlJFU19QUC5nZXQobm9tLCBub20pICsgJy4uLicKICAgICAgICAgICAgIyB2Mi4x
:::MjogbG9zIHBhc29zIGludGVybm9zIHNvbG8gc2UgdmVuIGVuIGxhIGJhcnJhIGRl
:::CiAgICAgICAgICAgICMgcHJvZ3Jlc287IGVsIHJlZ2lzdHJvIHNlIHF1ZWRhIGNv
:::biBsbyBpbXBvcnRhbnRlCiAgICAgICAgICAgIGNvbGEucHV0KCgncHJvZycsIE5v
:::bmUsIHRleHRvKSkKCiAgICByZXR1cm4gcHJvZ3Jlc28sIHBvc3Rwcm9jZXNvCgoK
:::ZGVmIHRleHRvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKToKICAgICIiIlN1
:::ZmlqbyBkZWwgbWVuc2FqZSBmaW5hbDogwr9zZSBjb25zaWd1aW8gbGEgY2FsaWRh
:::ZCBwZWRpZGE/CiAgICBDb21wYXJhIGVsIGJpdHJhdGUgZGVsIGZvcm1hdG8gcXVl
:::IFlvdVR1YmUgZW50cmVnbyAoX0ZVRU5URSwgcXVlCiAgICByZWxsZW5hIGVsIGhv
:::b2sgZGUgcHJvZ3Jlc28pIGNvbiBsYSBjYWxpZGFkIHNlbGVjY2lvbmFkYS4gU29s
:::bwogICAgYXBsaWNhIGEgbG9zIGZvcm1hdG9zIGNvbiBiaXRyYXRlOiBGTEFDL1dB
:::ViBubyB0aWVuZW4gJ2NhbGlkYWQnCiAgICBxdWUgY29tcGFyYXIgeSBlbCBBVkkg
:::ZXMgdmlkZW8uIFNpIG5vIHNlIHB1ZG8gc2FiZXIgbGEgZnVlbnRlLAogICAgbm8g
:::c2UgYW5hZGUgbmFkYSAobWVqb3IgY2FsbGFyIHF1ZSBpbnZlbnRhcikuIiIiCiAg
:::ICBlc3RhZG8sIGZ1ZW50ZSwgcGVkaWRhID0gX3ZlcmVkaWN0b19jYWxpZGFkKGNs
:::YXZlLCBjYWxpZGFkX2FyZykKICAgIGlmIGVzdGFkbyA9PSAnYmFqYSc6CiAgICAg
:::ICAgcmV0dXJuICgnICDCtyAgY2FsaWRhZCBhbGdvIG3DoXMgYmFqYTogWW91VHVi
:::ZSBzb2xvIG9mcmVjw61hIH4nCiAgICAgICAgICAgICAgICBmJ3tpbnQocm91bmQo
:::ZnVlbnRlKSl9ayBkZSB7cGVkaWRhfWsnKQogICAgaWYgZXN0YWRvID09ICdvayc6
:::CiAgICAgICAgcmV0dXJuIGYnICDCtyAge2NsYXZlfSB7cGVkaWRhfWsgKGNhbGlk
:::YWQgc2VsZWNjaW9uYWRhKScKICAgIHJldHVybiAnJwoKCmRlZiBfdmVyZWRpY3Rv
:::X2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKToKICAgICIiInYyLjE0OiBzZXBh
:::cmEgZWwganVpY2lvIGRlbCB0ZXh0by4gRGV2dWVsdmUgKGVzdGFkbywgZnVlbnRl
:::LAogICAgcGVkaWRhKSBjb24gZXN0YWRvIGVuOgogICAgICAnb2snICAgLT4gbGEg
:::ZnVlbnRlIGVudHJlZ2FkYSBhbGNhbnphIChvIGNhc2kpIGxhIGNhbGlkYWQgcGVk
:::aWRhCiAgICAgICdiYWphJyAtPiBZb3VUdWJlIHNvbG8gb2ZyZWNpbyB1bmEgZnVl
:::bnRlIGNsYXJhbWVudGUgbWFzIGJhamEKICAgICAgJycgICAgIC0+IG5vIHNlIHB1
:::ZWRlIGp1emdhciAoZm9ybWF0byBzaW4gYml0cmF0ZSBvIGZhbHRhIGVsIGRhdG8p
:::IiIiCiAgICBpZiBjbGF2ZSBub3QgaW4gKCdBQUMnLCAnTVAzJywgJ1dNQScpOgog
:::ICAgICAgIHJldHVybiAnJywgTm9uZSwgMAogICAgdHJ5OgogICAgICAgIHBlZGlk
:::YSA9IGludChyZS5zdWIocidbXjAtOV0nLCAnJywgc3RyKGNhbGlkYWRfYXJnKSkp
:::CiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICByZXR1cm4gJycsIE5vbmUs
:::IDAKICAgIGlmIHBlZGlkYSA8PSAwOgogICAgICAgIHJldHVybiAnJywgTm9uZSwg
:::MAogICAgZnVlbnRlID0gX0ZVRU5URS5nZXQoJ2FicicpCiAgICBpZiBub3QgZnVl
:::bnRlOgogICAgICAgIHJldHVybiAnJywgTm9uZSwgcGVkaWRhCiAgICBpZiBmdWVu
:::dGUgPCBwZWRpZGEgKiAwLjk6CiAgICAgICAgcmV0dXJuICdiYWphJywgZmxvYXQo
:::ZnVlbnRlKSwgcGVkaWRhCiAgICByZXR1cm4gJ29rJywgZmxvYXQoZnVlbnRlKSwg
:::cGVkaWRhCgoKZGVmIF9yZWVtcGxhemFyX2FyY2hpdm8odmllam8sIG51ZXZvLCBm
:::aW5hbCk6CiAgICAiIiJ2Mi4xNDogc3VzdGl0dXllIGxhIGRlc2NhcmdhIHZpZWph
:::IHBvciBsYSBkZWwgcmVpbnRlbnRvLiBOdW5jYQogICAgbGV2YW50YTogc2kgYWxn
:::byBmYWxsYSBzZSBjb25zZXJ2YSBsYSB2aWVqYSAobm8gc2UgcGllcmRlIG5hZGEp
:::LgogICAgRGV2dWVsdmUgVHJ1ZSBzaSBlbCByZWVtcGxhem8gc2FsaW8gKHVzYXIg
:::J2ZpbmFsJykuIiIiCiAgICB0cnk6CiAgICAgICAgaWYgdmllam8uZXhpc3RzKCk6
:::CiAgICAgICAgICAgIHZpZWpvLnVubGluaygpCiAgICAgICAgc2h1dGlsLm1vdmUo
:::c3RyKG51ZXZvKSwgc3RyKGZpbmFsKSkKICAgICAgICByZXR1cm4gVHJ1ZQogICAg
:::ZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBpZiBudWV2
:::by5leGlzdHMoKToKICAgICAgICAgICAgICAgIG51ZXZvLnVubGluaygpCiAgICAg
:::ICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgIHBhc3MKICAgICAgICByZXR1
:::cm4gRmFsc2UKCgpkZWYgcmVpbnRlbnRvX2NhbGlkYWQoc2VsZiwgdXJsLCBjbGF2
:::ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAg
:::ICAgICAgICBhcmNoaXZvLCBjb2xhKToKICAgICIiInYyLjE0OiBzaSBsYSBjYW5j
:::aW9uIHF1ZWRvIGNvbiB1bmEgY2FsaWRhZCBtYXMgYmFqYSBxdWUgbGEKICAgIHNl
:::bGVjY2lvbmFkYSwgcHJlZ3VudGEgYWwgdXN1YXJpbyBxdWUgaGFjZXI6CiAgICAg
:::IC0gUmVpbnRlbnRhcjogYmFqYSBvdHJhIHZleiBwb3Igb3RyYXMgdmlhcyAoY29t
:::Ym8gYW5kcm9pZF92ci8KICAgICAgICBhbmRyb2lkL2lvcywgcXVlIGEgdmVjZXMg
:::dGllbmUgbWVqb3JlcyBmdWVudGVzKSBhIHVuYSBjYXJwZXRhCiAgICAgICAgdGVt
:::cG9yYWwgeSBzZSBxdWVkYSBjb24gbGEgTUVKT1IgZGUgbGFzIGRvcyBkZXNjYXJn
:::YXMuIFNpIGVsCiAgICAgICAgcmVpbnRlbnRvIGZhbGxhLCBsYSBwcmltZXJhIG5v
:::IHNlIHRvY2EuCiAgICAgIC0gQ29uc2VydmFyOiBkZWphIGxhIGRlc2NhcmdhIHRh
:::bCBjdWFsLgogICAgRGV2dWVsdmUgbGEgcnV0YSBmaW5hbCAobGEgbWlzbWEgbyBs
:::YSBtZWpvcmFkYSkuIiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAg
:::ICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIGVzdGFkbywgZnVlbnRlMSwg
:::cGVkaWRhID0gX3ZlcmVkaWN0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZykK
:::ICAgIGlmIGVzdGFkbyAhPSAnYmFqYScgb3Igbm90IGFyY2hpdm86CiAgICAgICAg
:::cmV0dXJuIGFyY2hpdm8KICAgIHJlc3AgPSBxdWV1ZS5RdWV1ZSgpCiAgICBjb2xh
:::LnB1dCgoJ3ByZWd1bnRhcicsICdNdXNpa0FMQU4g4oCUIGNhbGlkYWQgbcOhcyBi
:::YWphJywKICAgICAgICAgICAgICBmJ8Kre2FyY2hpdm8uc3RlbVs6NjBdfcK7IHNl
:::IGRlc2NhcmfDsyBjb24gdW5hIGZ1ZW50ZSBkZSAnCiAgICAgICAgICAgICAgZid+
:::e2ludChyb3VuZChmdWVudGUxKSl9ayBlbiB2ZXogZGUgbG9zIHtwZWRpZGF9ayAn
:::CiAgICAgICAgICAgICAgJ3NlbGVjY2lvbmFkb3MuXG5cbicKICAgICAgICAgICAg
:::ICAnwr9MbyBpbnRlbnRvIGRlIG51ZXZvIHBvciBzaSBhaG9yYSBZb3VUdWJlIG9m
:::cmVjZSBsYSAnCiAgICAgICAgICAgICAgJ2NhbGlkYWQgc2VsZWNjaW9uYWRhP1xu
:::XG4nCiAgICAgICAgICAgICAgJyAgU8ONICDihpIgIHJlaW50ZW50YXIgeSBxdWVk
:::YXJzZSBjb24gbGEgbWVqb3JcbicKICAgICAgICAgICAgICAnICBOTyAg4oaSICBj
:::b25zZXJ2YXIgZXN0YSBkZXNjYXJnYScsIHJlc3ApKQogICAgdHJ5OgogICAgICAg
:::IHF1aWVyZSA9IGJvb2wocmVzcC5nZXQodGltZW91dD02MDApKQogICAgZXhjZXB0
:::IHF1ZXVlLkVtcHR5OgogICAgICAgIHF1aWVyZSA9IEZhbHNlCiAgICBpZiBub3Qg
:::cXVpZXJlOgogICAgICAgIGxvZygnU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgY29u
:::IGxhIGNhbGlkYWQgY29uc2VndWlkYS4nLCAnZ3JpcycpCiAgICAgICAgcmV0dXJu
:::IGFyY2hpdm8KICAgIGxvZygn4oa7IFJlaW50ZW50YW5kbyBwb3Igb3RyYXMgdsOt
:::YXMgcGFyYSBidXNjYXIgbGEgY2FsaWRhZCAnCiAgICAgICAgZidzZWxlY2Npb25h
:::ZGEgKHtwZWRpZGF9aykuLi4nLCAnaW5mbycpCiAgICB0bXAgPSBkZXN0aW5vIC8g
:::Jy5tdXNpa2FsYW5fcmVpbnRlbnRvJwogICAgdHJ5OgogICAgICAgIHRtcC5ta2Rp
:::cihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBleGNlcHQgT1NFcnJv
:::ciBhcyBlOgogICAgICAgIGxvZygnTm8gc2UgcHVkbyBjcmVhciBsYSBjYXJwZXRh
:::IHRlbXBvcmFsIGRlbCByZWludGVudG86ICcKICAgICAgICAgICAgKyBzdHIoZSks
:::ICdhdmlzbycpCiAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgIF9BTlRJX0JPVFsn
:::Y29tYm8nXSA9IDEgICAgIyBhbmRyb2lkX3ZyL2FuZHJvaWQvaW9zOiBpbnZlbnRh
:::cmlvIGRpc3RpbnRvCiAgICB0cnk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBh
:::cmNoaXZvMiA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEodXJsLCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBlbWJlYmVyLCB0bXAsIGNvbGEpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBh
:::cyBlOgogICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKToKICAg
:::ICAgICAgICAgICAgIGxvZygnRWwgcmVpbnRlbnRvIGNob2PDsyBjb24gbGEgdmVy
:::aWZpY2FjacOzbiBhbnRpLWJvdCBkZSAnCiAgICAgICAgICAgICAgICAgICAgJ1lv
:::dVR1YmUuIFNlIGNvbnNlcnZhIGxhIGRlc2NhcmdhIGFudGVyaW9yLicsICdhdmlz
:::bycpCiAgICAgICAgICAgICAgICBsb2coJ0NvbnNlam86IGVuIMKrU2kgWW91VHVi
:::ZSBibG9xdWVhOsK7IGVsaWdlIFVzYXIgJwogICAgICAgICAgICAgICAgICAgICdj
:::b29raWVzIGRlIHR1IG5hdmVnYWRvciB5IHZ1ZWx2ZSBhIGRlc2NhcmdhcjogY29u
:::ICcKICAgICAgICAgICAgICAgICAgICAndHUgc2VzacOzbiBhYmllcnRhIHN1ZWxl
:::IGRhciBsYSBjYWxpZGFkIGJ1ZW5hLicsCiAgICAgICAgICAgICAgICAgICAgJ2dy
:::aXMnKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKCdFbCBy
:::ZWludGVudG8gZmFsbMOzOiAnCiAgICAgICAgICAgICAgICAgICAgKyBzdHIoc2Vs
:::Zi5fbXNnX2Vycm9yKGUpKVs6MTIwXSwgJ2F2aXNvJykKICAgICAgICAgICAgICAg
:::IGxvZygnU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2dyaXMn
:::KQogICAgICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgICAgIGlmIG5vdCAoYXJj
:::aGl2bzIgYW5kIFBhdGgoYXJjaGl2bzIpLmV4aXN0cygpKToKICAgICAgICAgICAg
:::bG9nKCdFbCByZWludGVudG8gbm8gcHJvZHVqbyBhcmNoaXZvOyBzZSBjb25zZXJ2
:::YSBsYSAnCiAgICAgICAgICAgICAgICAnZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2F2
:::aXNvJykKICAgICAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgICAgICBhcmNoaXZv
:::MiA9IFBhdGgoYXJjaGl2bzIpCiAgICAgICAgZnVlbnRlMiA9IF9GVUVOVEUuZ2V0
:::KCdhYnInKSBvciAwLjAKICAgICAgICBmaW5hbCA9IGRlc3Rpbm8gLyBhcmNoaXZv
:::Mi5uYW1lCiAgICAgICAgaWYgZnVlbnRlMiA+PSBwZWRpZGEgKiAwLjk6CiAgICAg
:::ICAgICAgIGlmIF9yZWVtcGxhemFyX2FyY2hpdm8oYXJjaGl2bywgYXJjaGl2bzIs
:::IGZpbmFsKToKICAgICAgICAgICAgICAgIGxvZyhmJ+KclCDCoUFob3JhIHPDrSEg
:::IHtmaW5hbC5uYW1lfScKICAgICAgICAgICAgICAgICAgICBmJ3t0ZXh0b19jYWxp
:::ZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyl9JywgJ29rJykKICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkbyByZWVtcGxhemFyIGVs
:::IGFyY2hpdm87IHNlIGNvbnNlcnZhIGxhICcKICAgICAgICAgICAgICAgICAgICAn
:::ZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2F2aXNvJykKICAgICAgICAgICAgcmV0dXJu
:::IGZpbmFsIGlmIGZpbmFsLmV4aXN0cygpIGVsc2UgYXJjaGl2bwogICAgICAgIGlm
:::IGZ1ZW50ZTIgPiBmdWVudGUxICogMS4wNToKICAgICAgICAgICAgaWYgX3JlZW1w
:::bGF6YXJfYXJjaGl2byhhcmNoaXZvLCBhcmNoaXZvMiwgZmluYWwpOgogICAgICAg
:::ICAgICAgICAgbG9nKGYn4pyUIE1lam9yw7MgYSB+e2ludChyb3VuZChmdWVudGUy
:::KSl9aywgcGVybyBZb3VUdWJlICcKICAgICAgICAgICAgICAgICAgICBmJ25vIHRp
:::ZW5lIHtwZWRpZGF9ayBhaG9yYTsgc2UgcXVlZMOzIGNvbiBsYSBtZWpvci4nLAog
:::ICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gcmVlbXBsYXphciBlbCBhcmNo
:::aXZvOyBzZSBjb25zZXJ2YSBsYSAnCiAgICAgICAgICAgICAgICAgICAgJ2Rlc2Nh
:::cmdhIGFudGVyaW9yLicsICdhdmlzbycpCiAgICAgICAgICAgIHJldHVybiBmaW5h
:::bCBpZiBmaW5hbC5leGlzdHMoKSBlbHNlIGFyY2hpdm8KICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgIGFyY2hpdm8yLnVubGluaygpCiAgICAgICAgZXhjZXB0IE9TRXJy
:::b3I6CiAgICAgICAgICAgIHBhc3MKICAgICAgICBsb2coZidZb3VUdWJlIHNpZ3Vl
:::IHNpbiBvZnJlY2VyIHtwZWRpZGF9azsgc2UgY29uc2VydmEgbGEgJwogICAgICAg
:::ICAgICBmJ2Rlc2NhcmdhICh+e2ludChyb3VuZChmdWVudGUxKSl9aykuJywgJ2dy
:::aXMnKQogICAgICAgIHJldHVybiBhcmNoaXZvCiAgICBmaW5hbGx5OgogICAgICAg
:::IF9BTlRJX0JPVFsnY29tYm8nXSA9IDAKICAgICAgICBzaHV0aWwucm10cmVlKHRt
:::cCwgaWdub3JlX2Vycm9ycz1UcnVlKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBhbnRpLWJsb3F1ZW8gZGUgWW91VHViZSAo
:::djIuOSkKIyBDdWFuZG8gWW91VHViZSBkZXNjb25mw61hIGRlIHVuYSByZWQgKHdp
:::ZmkgY29tcGFydGlkbywgZGF0b3MgbcOzdmlsZXMsIFZQTgojIG8gbXVjaGFzIGRl
:::c2NhcmdhcyBzZWd1aWRhcykgcmVzcG9uZGUgYSBsb3MgY2xpZW50ZXMgd2ViIGNv
:::biAiU2lnbiBpbiB0bwojIGNvbmZpcm0geW91J3JlIG5vdCBhIGJvdCIgbyBIVFRQ
:::IDQyOS4gRGVmZW5zYSBlbiBjYXBhczoKIyAgIDEpIFBvciBkZWZlY3RvIGxvcyBm
:::b3JtYXRvcyBzZSBwaWRlbiBjb24gbG9zIGNsaWVudGVzIGRlIGxhcyBBUFBTCiMg
:::ICAgICBtw7N2aWxlcyAoYW5kcm9pZC9pb3MvbXdlYiksIHF1ZSBlbiBsYSBtYXlv
:::csOtYSBkZSBsYXMgcmVkZXMgbm8gcGFzYW4KIyAgICAgIHBvciBlc2UgY2hlcXVl
:::by4KIyAgIDIpIFNpIGF1biBhc8OtIFlvdVR1YmUgaW5zaXN0ZSwgbGEgZGVzY2Fy
:::Z2Egc2UgcmVpbnRlbnRhIFVOQSB2ZXogc29sYQojICAgICAgY29uIGVsIGNvbWJv
:::IDIgKGFuZHJvaWRfdnIvYW5kcm9pZC9pb3MsIHNpbiBjbGllbnRlcyB3ZWIpIHRy
:::YXMgdW5hCiMgICAgICBwZXF1ZcOxYSBwYXVzYSBwYXJhIGRlamFyIGVuZnJpYXIg
:::ZWwgNDI5LgojICAgMykgw5psdGltYSBsw61uZWE6IGVsIGRlc3BsZWdhYmxlICJT
:::aSBZb3VUdWJlIGJsb3F1ZWE6IiBwZXJtaXRlIHVzYXIgbGFzCiMgICAgICBDT09L
:::SUVTIGRlbCBuYXZlZ2Fkb3IgZGVsIHVzdWFyaW8gKGNvbiBzZXNpw7NuIGFiaWVy
:::dGEgWW91VHViZSBubwojICAgICAgcGlkZSB2ZXJpZmljYWNpw7NuKS4gRXMgbGEg
:::dsOtYSBvZmljaWFsIHJlY29tZW5kYWRhIHBvciB5dC1kbHAuCkNPTUJPU19BTlRJ
:::X0JPVCA9ICgKICAgICgnYW5kcm9pZCcsICdpb3MnLCAnbXdlYicpLAogICAgKCdh
:::bmRyb2lkX3ZyJywgJ2FuZHJvaWQnLCAnaW9zJyksCikKTkFWRUdBRE9SRVNfQ09P
:::S0lFUyA9ICgnZmlyZWZveCcsICdjaHJvbWUnLCAnZWRnZScsICdicmF2ZScsICdv
:::cGVyYScsCiAgICAgICAgICAgICAgICAgICAgICAgJ3ZpdmFsZGknKQpfQU5USV9C
:::T1QgPSB7J2NvbWJvJzogMH0gICAgICAjIGNvbWJvIGVuIGN1cnNvIChkaWN0IG11
:::dGFibGUgPSBnbG9iYWwpCgoKZGVmIF9hbnRpX2JvdChvKToKICAgICIiIklueWVj
:::dGEgZW4gbGFzIG9wY2lvbmVzIGRlIHl0LWRscCBsYSB2w61hIGFudGktYmxvcXVl
:::byBlbiBjdXJzby4iIiIKICAgIGNvbWJvID0gX0FOVElfQk9UWydjb21ibyddCiAg
:::ICBpZiBjb21ibyA+PSAwOgogICAgICAgIG9bJ2V4dHJhY3Rvcl9hcmdzJ10gPSB7
:::J3lvdXR1YmUnOiB7J3BsYXllcl9jbGllbnQnOgogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBsaXN0KENPTUJPU19BTlRJX0JPVFtjb21ib10pfX0KICAgICAg
:::ICBvWydmb3JjZWlwdjQnXSA9IFRydWUKICAgICMgdjIuMTU6IGNvbWJvIC0xID0g
:::dsOtYSBjbMOhc2ljYSBkZSBsYSB2Mi44OiBjbGllbnRlcyBwb3IgZGVmZWN0byBk
:::ZQogICAgIyB5dC1kbHAsIHNpbiBmb3J6YXIgY2xpZW50ZXMgbcOzdmlsZXMgbmkg
:::SVB2NCAobGFzIGNvb2tpZXMsIHNpIGVsCiAgICAjIHVzdWFyaW8gbGFzIGVsaWdp
:::w7MsIHNlIHNpZ3VlbiB1c2FuZG86IHNvbiBkZWNpc2nDs24gZXhwbMOtY2l0YSBz
:::dXlhKS4KICAgIG5hdmVnYWRvciA9IHN0cihBSlVTVEVTLmdldCgnY29va2llcycs
:::ICcnKSBvciAnJykuc3RyaXAoKS5sb3dlcigpCiAgICBpZiBuYXZlZ2Fkb3IgaW4g
:::TkFWRUdBRE9SRVNfQ09PS0lFUzoKICAgICAgICBvWydjb29raWVzZnJvbWJyb3dz
:::ZXInXSA9IChuYXZlZ2Fkb3IsKQogICAgcmV0dXJuIG8KCgpkZWYgX2VzX2Jsb3F1
:::ZW9fYm90KHRleHRvKToKICAgICIiIlRydWUgc2kgZWwgZXJyb3IgZGUgeXQtZGxw
:::IGVzIGVsIGNoZXF1ZW8gYW50aS1ib3QgbyB1biA0MjkuIiIiCiAgICB0ID0gKHRl
:::eHRvIG9yICcnKS5sb3dlcigpCiAgICByZXR1cm4gKCdub3QgYSBib3QnIGluIHQg
:::b3IgJ3NpZ24gaW4gdG8gY29uZmlybScgaW4gdAogICAgICAgICAgICBvciAndG9v
:::IG1hbnkgcmVxdWVzdHMnIGluIHQgb3IgJ2h0dHAgZXJyb3IgNDI5JyBpbiB0CiAg
:::ICAgICAgICAgIG9yICcgZXJyb3IgNDI5JyBpbiB0KQoKCiMgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBzZWxlY2Npw7Nu
:::IGVzdHJpY3RhIGRlIGNhbGlkYWQgKHYyLjE3KQpkZWYgX3NlbGVjdG9yX2Zvcm1h
:::dG9fZXN0cmljdG8obm9tYnJlX2ZtdCwgY2FsaWRhZF9rYnBzLCBlc193bWE9RmFs
:::c2UsIGludGVudG89MCk6CiAgICAiIiIKICAgIENvbnN0cnV5ZSBlbCBzZWxlY3Rv
:::ciBkZSBmb3JtYXRvIGRlIHl0LWRscCBwYXJhIGV4aWdpciBjYWxpZGFkIG3DrW5p
:::bWEuCiAgICAKICAgIEFob3JhIHVzYSBzZWxlY3RvcmVzIHByb2dyZXNpdm9zIHNl
:::Z8O6biBlbCBpbnRlbnRvOgogICAgLSBpbnRlbnRvIDA6IGJlc3RhdWRpb1thYnI+
:::PVhdICAgICAoZXhpZ2UgY2FsaWRhZCBleGFjdGEgbyBzdXBlcmlvcikKICAgIC0g
:::aW50ZW50byAxOiBiZXN0YXVkaW9bYWJyPj1YKjAuOTVdIChwZXJtaXRlIDUlIG1l
:::bm9zKQogICAgLSBpbnRlbnRvIDI6IGJlc3RhdWRpb1thYnI+PVgqMC44NV0gKHBl
:::cm1pdGUgMTUlIG1lbm9zKQogICAgLSBpbnRlbnRvIDMrOiBiZXN0YXVkaW8vYmVz
:::dCAgICAgICAgICAobG8gbWVqb3IgZGlzcG9uaWJsZSkKICAgICIiIgogICAgaWYg
:::bm9tYnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FWJywgJ0FWSScpOgogICAgICAgIHJl
:::dHVybiAnYmVzdGF1ZGlvL2Jlc3QnICAjIHNpbiBww6lyZGlkYSBvIHZpZGVvLCBu
:::byBhcGxpY2EgYml0cmF0ZQogICAgCiAgICAjIFBhcmEgV01BLCBsYSBjYWxpZGFk
:::IHNlIGFwbGljYSBlbiBsYSBjb252ZXJzacOzbiBGRm1wZWcsIG5vIGVuIGxhIGRl
:::c2NhcmdhCiAgICBpZiBlc193bWE6CiAgICAgICAgcmV0dXJuICdiZXN0YXVkaW8v
:::YmVzdCcKICAgIAogICAga2JwcyA9IGludChjYWxpZGFkX2ticHMpCiAgICAjIFNl
:::bGVjdG9yZXMgcHJvZ3Jlc2l2b3M6IGNhZGEgaW50ZW50byBlcyBtw6FzIHBlcm1p
:::c2l2bwogICAgaWYgaW50ZW50byA9PSAwOgogICAgICAgICMgSW50ZW50byAxOiBl
:::eGlnaXIgY2FsaWRhZCBleGFjdGEgbyBzdXBlcmlvciAoc2luIHRvbGVyYW5jaWEp
:::CiAgICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlvW2Ficj49e2ticHN9XScKICAgIGVs
:::aWYgaW50ZW50byA9PSAxOgogICAgICAgICMgSW50ZW50byAyOiBwZXJtaXRpciA1
:::JSBtZW5vcwogICAgICAgIHJldHVybiBmJ2Jlc3RhdWRpb1thYnI+PXtpbnQoa2Jw
:::cyAqIDAuOTUpfV0nCiAgICBlbGlmIGludGVudG8gPT0gMjoKICAgICAgICAjIElu
:::dGVudG8gMzogcGVybWl0aXIgMTUlIG1lbm9zCiAgICAgICAgcmV0dXJuIGYnYmVz
:::dGF1ZGlvW2Ficj49e2ludChrYnBzICogMC44NSl9XScKICAgIGVsc2U6CiAgICAg
:::ICAgIyBJbnRlbnRvIDQrOiBsbyBtZWpvciBkaXNwb25pYmxlIChmYWxsYmFjayBm
:::aW5hbCkKICAgICAgICByZXR1cm4gJ2Jlc3RhdWRpby9iZXN0JwoKCmRlZiBfdmVy
:::aWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYShhcmNoaXZvLCBjYWxpZGFkX3BlZGlk
:::YV9rYnBzLCBjb2xhKToKICAgICIiIgogICAgVmVyaWZpY2EgbGEgY2FsaWRhZCBy
:::ZWFsIGRlbCBhcmNoaXZvIGRlc2NhcmdhZG8gdXNhbmRvIGZmcHJvYmUuCiAgICBS
:::ZXRvcm5hIChvaywgYml0cmF0ZV9yZWFsX2ticHMpIGRvbmRlIG9rPVRydWUgc2kg
:::Y3VtcGxlIG8gc3VwZXJhIGxvIHBlZGlkby4KICAgICIiIgogICAgaWYgbm90IGFy
:::Y2hpdm8gb3Igbm90IGFyY2hpdm8uZXhpc3RzKCkgb3IgRkZQUk9CRSBpcyBOb25l
:::OgogICAgICAgIHJldHVybiBGYWxzZSwgMAogICAgCiAgICB0cnk6CiAgICAgICAg
:::ciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICBbc3RyKEZGUFJPQkUpLCAn
:::LXYnLCAnZXJyb3InLCAnLXNob3dfZW50cmllcycsCiAgICAgICAgICAgICAnZm9y
:::bWF0PWJpdF9yYXRlJywgJy1vZicsICdqc29uJywgc3RyKGFyY2hpdm8pXSwKICAg
:::ICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSwgc3RkZXJyPXN1YnByb2Nl
:::c3MuUElQRSwKICAgICAgICAgICAgdGV4dD1UcnVlLCBlbmNvZGluZz0ndXRmLTgn
:::LCBlcnJvcnM9J3JlcGxhY2UnLCB0aW1lb3V0PTE1KQogICAgICAgIGRhdG9zID0g
:::anNvbi5sb2FkcyhyLnN0ZG91dCBvciAne30nKS5nZXQoJ2Zvcm1hdCcsIHt9KQog
:::ICAgICAgIGJpdHJhdGUgPSBpbnQoZmxvYXQoZGF0b3MuZ2V0KCdiaXRfcmF0ZScp
:::IG9yIDApIC8gMTAwMCkKICAgICAgICAjIFZlcmlmaWNhY2nDs24gZXN0cmljdGE6
:::IDk1JSBkZSB0b2xlcmFuY2lhIChhbnRlcyAxMCUpCiAgICAgICAgcmV0dXJuIGJp
:::dHJhdGUgPj0gaW50KGNhbGlkYWRfcGVkaWRhX2ticHMgKiAwLjk1KSwgYml0cmF0
:::ZQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UsIDAK
:::CgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0gZXNjYWxlcmEgZGUgcmVpbnRlbnRvcwojIHYyLjE1OiBzaSB1bmEgZGVz
:::Y2FyZ2Egc3VlbHRhIGZhbGxhLCBzZSBwcnVlYmEgYXV0b23DoXRpY2FtZW50ZSBw
:::b3IKIyB2YXJpYXMgdsOtYXMgKHNpZW1wcmUgcGlkaWVuZG8gbGEgY2FsaWRhZCBz
:::ZWxlY2Npb25hZGEpIGFudGVzIGRlIGRhciBlbAojIGZhbGxvIHBvciBkZWZpbml0
:::aXZvOgojICAgMSkgbGEgdsOtYSBjbMOhc2ljYSBkZSBsYSB2Mi44OiBjbGllbnRl
:::cyBwb3IgZGVmZWN0byBkZSB5dC1kbHAKIyAgIDIpIGxvcyBjbGllbnRlcyBtw7N2
:::aWxlcyBkZSBsYSB2Mi45OiBhbmRyb2lkL2lvcy9td2ViCiMgICAzKSBsYSB2w61h
:::IHNpbiBjbGllbnRlcyB3ZWIgZGUgbGEgdjIuOTogYW5kcm9pZF92ci9hbmRyb2lk
:::L2lvcwojIFNpIFlvdVR1YmUgcGlkZSBjb25maXJtYWNpw7NuIChib3QvNDI5KSBz
:::ZSBwYXNhIGEgbGEgdsOtYSBzaWd1aWVudGUuIFNpCiMgZWwgdmlkZW8gdGllbmUg
:::cmVzdHJpY2Npw7NuIGRlIGVkYWQsIGxhIGVzY2FsZXJhIHNlIGNvcnRhOiBuaW5n
:::dW5hIHbDrWEKIyBhbsOzbmltYSBsYSBwYXNhLgpFU0NBTEVSQV9WSUFTID0gKAog
:::ICAgKC0xLCAnbGEgdsOtYSBjbMOhc2ljYSAoY29tbyBsYSB2Mi44KScpLAogICAg
:::KDAsICdsb3MgY2xpZW50ZXMgbcOzdmlsZXMgKGFuZHJvaWQvaW9zKScpLAogICAg
:::KDEsICdsYSB2w61hIGludGVybmEgYWx0ZXJuYXRpdmEgKGFuZHJvaWRfdnIpJyks
:::CikKCgpkZWYgZGVzY2FyZ2FfY29uX2VzY2FsZXJhKHNlbGYsIHVybCwgY2xhdmUs
:::IGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGNvbGEpOgogICAgIiIidjIuMTU6IGludGVudGEgbGEgZGVzY2Fy
:::Z2EgcG9yIGxhcyB2w61hcyBkZSBFU0NBTEVSQV9WSUFTIGVuIG9yZGVuCiAgICBo
:::YXN0YSBxdWUgdW5hIHNhbGdhLCBzaWVtcHJlIHBpZGllbmRvIGxhIGNhbGlkYWQg
:::c2VsZWNjaW9uYWRhLgogICAgRGV2dWVsdmUgKGFyY2hpdm98Tm9uZSwgY2xhc2V8
:::Tm9uZSwgbWVuc2FqZSkgZG9uZGUgY2xhc2UgTm9uZSA9CiAgICDDqXhpdG8sICdl
:::ZGFkJyA9IHJlc3RyaWNjacOzbiBkZSBlZGFkLCAnYm90JyA9IFlvdVR1YmUgcGlk
:::acOzCiAgICB2ZXJpZmljYWNpw7NuIHBvciB0b2RhcyBsYXMgdsOtYXMsICdvdHJv
:::JyA9IGZhbGxvIG5vcm1hbC4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgog
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgdWx0aW1vID0gJycK
:::ICAgIHRyeToKICAgICAgICBmb3IgaSwgKG1vZG8sIG5vbWJyZSkgaW4gZW51bWVy
:::YXRlKEVTQ0FMRVJBX1ZJQVMpOgogICAgICAgICAgICBpZiBpOgogICAgICAgICAg
:::ICAgICAgdGltZS5zbGVlcCgzKSAgICMgcmVzcGlybyBlbnRyZSB2w61hcyAoZGVq
:::YXIgZW5mcmlhciBlbCA0MjkpCiAgICAgICAgICAgIF9BTlRJX0JPVFsnY29tYm8n
:::XSA9IG1vZG8KICAgICAgICAgICAgc2lndWllbnRlID0gKEVTQ0FMRVJBX1ZJQVNb
:::aSArIDFdWzFdCiAgICAgICAgICAgICAgICAgICAgICAgICBpZiBpICsgMSA8IGxl
:::bihFU0NBTEVSQV9WSUFTKSBlbHNlIE5vbmUpCiAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgIGFyY2hpdm8gPSBzZWxmLl9kZXNjYXJnYXJfdW5hKHVybCwg
:::Y2xhdmUsIGNhbGlkYWRfYXJnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgZW1iZWJlciwgZGVzdGlubywgY29sYSkKICAgICAg
:::ICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIFBhdGgoYXJjaGl2bykuZXhpc3RzKCk6
:::CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGFyY2hpdm8sIE5vbmUsICcnCiAg
:::ICAgICAgICAgICAgICB1bHRpbW8gPSAnZWwgYXJjaGl2byBmaW5hbCBubyBhcGFy
:::ZWNpw7MgZG9uZGUgc2UgZXNwZXJhYmEnCiAgICAgICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb24gYXMgZToKICAgICAgICAgICAgICAgIHVsdGltbyA9IHN0cihlKS5zdHJp
:::cCgpIG9yIHR5cGUoZSkuX19uYW1lX18KICAgICAgICAgICAgICAgIGlmIF9lc19y
:::ZXN0cmljY2lvbl9lZGFkKHVsdGltbyk6CiAgICAgICAgICAgICAgICAgICAgcmV0
:::dXJuIE5vbmUsICdlZGFkJywgdWx0aW1vCiAgICAgICAgICAgICAgICBpZiBzaWd1
:::aWVudGU6CiAgICAgICAgICAgICAgICAgICAgbW90aXZvID0gKCdZb3VUdWJlIHBp
:::ZGnDsyBjb25maXJtYWNpw7NuJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBpZiBfZXNfYmxvcXVlb19ib3QodWx0aW1vKQogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBlbHNlICdGYWxsw7MgcG9yICcgKyBub21icmUpCiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKG1vdGl2byArICc7IHByb2JhbmRvIHBvciAnICsgc2ln
:::dWllbnRlICsgJy4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycp
:::CiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBpZiBzaWd1aWVudGU6
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKCdObyBzYWxpw7MgcG9yICcgKyBub21i
:::cmUgKyAnOyBwcm9iYW5kbyBwb3IgJwogICAgICAgICAgICAgICAgICAgICAgICAr
:::IHNpZ3VpZW50ZSArICcuLi4nLCAnYXZpc28nKQogICAgICAgIHJldHVybiBOb25l
:::LCAoJ2JvdCcgaWYgX2VzX2Jsb3F1ZW9fYm90KHVsdGltbykgZWxzZSAnb3Rybycp
:::LCB1bHRpbW8KICAgIGZpbmFsbHk6CiAgICAgICAgX0FOVElfQk9UWydjb21ibydd
:::ID0gMAoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBvcGNpb25lcwpkZWYgb3B0c19iYXNl
:::KGNhcnBldGEsIGNvbGEpOgogICAgcHJvZ3Jlc28sIHBvc3Rwcm9jZXNvID0gaG9v
:::a3NfZ3VpKGNvbGEpCiAgICBvID0gewogICAgICAgICdvdXR0bXBsJzogc3RyKGNh
:::cnBldGEgLyAnJSh0aXRsZSlzLiUoZXh0KXMnKSwKICAgICAgICAncXVpZXQnOiBU
:::cnVlLAogICAgICAgICdub193YXJuaW5ncyc6IFRydWUsCiAgICAgICAgJ25vcHJv
:::Z3Jlc3MnOiBUcnVlLAogICAgICAgICdub3BsYXlsaXN0JzogVHJ1ZSwKICAgICAg
:::ICAnaWdub3JlZXJyb3JzJzogRmFsc2UsCiAgICAgICAgJ3JldHJpZXMnOiAxMCwK
:::ICAgICAgICAnZnJhZ21lbnRfcmV0cmllcyc6IDEwLAogICAgICAgICdzb2NrZXRf
:::dGltZW91dCc6IDMwLAogICAgICAgICdjb25jdXJyZW50X2ZyYWdtZW50X2Rvd25s
:::b2Fkcyc6IDQsCiAgICAgICAgJ3dpbmRvd3NmaWxlbmFtZXMnOiBUcnVlLAogICAg
:::ICAgICdvdmVyd3JpdGVzJzogRmFsc2UsCiAgICAgICAgJ2xvZ2dlcic6IFJFR0lT
:::VFJPLAogICAgICAgICdwcm9ncmVzc19ob29rcyc6IFtwcm9ncmVzb10sCiAgICAg
:::ICAgJ3Bvc3Rwcm9jZXNzb3JfaG9va3MnOiBbcG9zdHByb2Nlc29dLAogICAgfQog
:::ICAgaWYgRkZNUEVHOgogICAgICAgIG9bJ2ZmbXBlZ19sb2NhdGlvbiddID0gc3Ry
:::KEZGTVBFRy5wYXJlbnQpCiAgICBfYW50aV9ib3QobykKICAgIHJldHVybiBvCgoK
:::ZGVmIGNvbnZlcnRpcl9mZm1wZWcoY21kLCBldGlxdWV0YSwgY29sYSk6CiAgICAi
:::IiJFamVjdXRhIEZGbXBlZyAobGlzdGEgZGUgYXJndW1lbnRvcywgc2luIHNoZWxs
:::KSBjb24gbWFycXVlZS4iIiIKICAgIGNvbGEucHV0KCgncHJvZycsIE5vbmUsIGV0
:::aXF1ZXRhKSkKCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xh
:::LnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIHRyeToKICAgICAgICBwID0gc3VicHJv
:::Y2Vzcy5ydW4oY21kLCBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBzdGRlcnI9c3VicHJvY2Vzcy5QSVBFLCB0ZXh0PVRy
:::dWUsCiAgICAgICAgICAgICAgICAgICAgICAgICAgIGVuY29kaW5nPSd1dGYtOCcs
:::IGVycm9ycz0ncmVwbGFjZScpCiAgICBleGNlcHQgRmlsZU5vdEZvdW5kRXJyb3I6
:::CiAgICAgICAgcCA9IE5vbmUKICAgIGlmIHAgaXMgTm9uZSBvciBwLnJldHVybmNv
:::ZGUgIT0gMDoKICAgICAgICBsb2coJ+KcliBGRm1wZWcgZGV2b2x2acOzIHVuIGVy
:::cm9yOicsICdlcnJvcicpCiAgICAgICAgaWYgcCBpcyBub3QgTm9uZToKICAgICAg
:::ICAgICAgZm9yIGxuIGluIChwLnN0ZGVyciBvciAnJykuc3RyaXAoKS5zcGxpdGxp
:::bmVzKClbLTQ6XToKICAgICAgICAgICAgICAgIGxvZygnICAgJyArIGxuWzoxODBd
:::LCAnZ3JpcycpCiAgICAgICAgY29sYS5wdXQoKCdwcm9nJywgMCwgJycpKQogICAg
:::ICAgIHJldHVybiBGYWxzZQogICAgcmV0dXJuIFRydWUKCgpkZWYgYXJjaGl2b19m
:::aW5hbChpbmZvLCBjYXJwZXRhLCBleHQpOgogICAgIiIiTG9jYWxpemEgZWwgYXJj
:::aGl2byByZXN1bHRhbnRlICh5dC1kbHAgbG8gcmVwb3J0YTsgZmFsbGJhY2s6IG3D
:::oXMgbnVldm8pLiIiIgogICAgdHJ5OgogICAgICAgIGZvciBkIGluIChpbmZvLmdl
:::dCgncmVxdWVzdGVkX2Rvd25sb2FkcycpIG9yIFtdKToKICAgICAgICAgICAgZiA9
:::IGQuZ2V0KCdmaWxlcGF0aCcpCiAgICAgICAgICAgIGlmIGY6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gUGF0aChmKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICBwYXNzCiAgICBjYW5kID0gc29ydGVkKGNhcnBldGEuZ2xvYignKi4nICsgZXh0
:::KSwKICAgICAgICAgICAgICAgICAga2V5PWxhbWJkYSBwOiBwLnN0YXQoKS5zdF9t
:::dGltZSwgcmV2ZXJzZT1UcnVlKQogICAgcmV0dXJuIGNhbmRbMF0gaWYgY2FuZCBl
:::bHNlIE5vbmUKCgpkZWYgbGltcGlhcl9taW5pYXR1cmFzKGNhcnBldGEsIGFyY2hp
:::dm8pOgogICAgIiIiQm9ycmEgbWluaWF0dXJhcyBzdWVsdGFzIHF1ZSBFbWJlZFRo
:::dW1ibmFpbCBkZWphcmEgc2luIGluY3J1c3Rhci4iIiIKICAgIGZvciBleHQgaW4g
:::KCcud2VicCcsICcuanBnJywgJy5qcGVnJywgJy5wbmcnKToKICAgICAgICB0ID0g
:::YXJjaGl2by53aXRoX3N1ZmZpeChleHQpCiAgICAgICAgaWYgdC5leGlzdHMoKToK
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdC51bmxpbmsoKQogICAg
:::ICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKCgpk
:::ZWYgX21pbmlhdHVyYV9ieXRlcyhjYXJwZXRhLCBhcmNoaXZvKToKICAgICIiIkxl
:::ZSBsb3MgYnl0ZXMgZGUgbGEgbWluaWF0dXJhIHF1ZSB5dC1kbHAgZGVqbyBqdW50
:::byBhbCBhcmNoaXZvIGZpbmFsLiIiIgogICAgaWYgbm90IGFyY2hpdm86CiAgICAg
:::ICAgcmV0dXJuIE5vbmUKICAgIGZvciBleHQgaW4gKCcuanBnJywgJy5qcGVnJywg
:::Jy53ZWJwJywgJy5wbmcnKToKICAgICAgICB0ID0gYXJjaGl2by53aXRoX3N1ZmZp
:::eChleHQpCiAgICAgICAgaWYgdC5leGlzdHMoKToKICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgcmV0dXJuIHQucmVhZF9ieXRlcygpCiAgICAgICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwogICAgcmV0dXJu
:::IE5vbmUKCgpkZWYgX2VzX2pwZyhkYXRvcyk6CiAgICByZXR1cm4gYm9vbChkYXRv
:::cykgYW5kIGRhdG9zWzozXSA9PSBiJ1x4ZmZceGQ4XHhmZicKCgpkZWYgX2FfanBn
:::KGRhdG9zKToKICAgICIiIkNvbnZpZXJ0ZSBsb3MgYnl0ZXMgZGUgdW5hIGltYWdl
:::biAod2VicC9wbmcvLi4uKSBhIEpQRUcgY29uIEZGbXBlZy4KCiAgICBMb3MgcmVw
:::cm9kdWN0b3JlcyBiYXJhdG9zICh0aXBvIHNoZWlqdSkgc3VlbGVuIGxlZXIgc29s
:::byBKUEVHOiBsYQogICAgbWluaWF0dXJhIGRlIFlvdVR1YmUgdmllbmUgZW4gV2Vi
:::UCB5IEVtYmVkVGh1bWJuYWlsIGRlIHl0LWRscCBsYQogICAgY29udmllcnRlIGEg
:::UE5HICgiUE5HIGlzIHByZWZlcnJlZCBzaW5jZSBKUEVHIGlzIGxvc3N5IiksIGFz
:::aSBxdWUKICAgIGFxdWkgbm9zIGFzZWd1cmFtb3Mgbm9zb3Ryb3MgZGUgcXVlIGFj
:::YWJlIGVuIEpQRUcuIiIiCiAgICBpZiBub3QgZGF0b3Mgb3Igbm90IEZGTVBFRzoK
:::ICAgICAgICByZXR1cm4gTm9uZQogICAgYmFzZSA9IFBhdGgodGVtcGZpbGUuZ2V0
:::dGVtcGRpcigpKSAvICgnbXVzaWthbGFuX2NhcmF0dWxhXyVkJyAlIG9zLmdldHBp
:::ZCgpKQogICAgb3JpZ2VuLCBkZXN0aW5vID0gYmFzZS53aXRoX3N1ZmZpeCgnLm9y
:::aWcnKSwgYmFzZS53aXRoX3N1ZmZpeCgnLmpwZycpCiAgICB0cnk6CiAgICAgICAg
:::b3JpZ2VuLndyaXRlX2J5dGVzKGRhdG9zKQogICAgICAgIHIgPSBzdWJwcm9jZXNz
:::LnJ1bigKICAgICAgICAgICAgW3N0cihGRk1QRUcpLCAnLXknLCAnLWxvZ2xldmVs
:::JywgJ2Vycm9yJywgJy1pJywgc3RyKG9yaWdlbiksCiAgICAgICAgICAgICAnLXE6
:::dicsICcyJywgc3RyKGRlc3Rpbm8pXSwKICAgICAgICAgICAgc3Rkb3V0PXN1YnBy
:::b2Nlc3MuREVWTlVMTCwgc3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCkKICAgICAg
:::ICBpZiByLnJldHVybmNvZGUgPT0gMCBhbmQgZGVzdGluby5leGlzdHMoKToKICAg
:::ICAgICAgICAganBnID0gZGVzdGluby5yZWFkX2J5dGVzKCkKICAgICAgICAgICAg
:::aWYgX2VzX2pwZyhqcGcpOgogICAgICAgICAgICAgICAgcmV0dXJuIGpwZwogICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAg
:::ICAgIGZvciBmIGluIChvcmlnZW4sIGRlc3Rpbm8pOgogICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICBmLnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBP
:::U0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwogICAgcmV0dXJuIE5vbmUKCgpk
:::ZWYgX3dtX3BpY3R1cmUoanBnLCBkZXNjcmlwY2lvbj0nJyk6CiAgICAiIiJFbXBh
:::cXVldGEgdW5vcyBieXRlcyBKUEVHIGVuIGVsIGF0cmlidXRvIFdNL1BpY3R1cmUg
:::ZGVsIGNvbnRlbmVkb3IKICAgIEFTRiAodGlwbyAzID0gcG9ydGFkYSBmcm9udGFs
:::KSwgY29tbyBoYWNpYSBlbCBzY3JpcHQgYW50aWd1by4iIiIKICAgIGRlZiB1MTYo
:::cyk6CiAgICAgICAgcmV0dXJuIHN0cihzKS5lbmNvZGUoJ3V0Zi0xNi1sZScpICsg
:::YidceDAwXHgwMCcKCiAgICBtaW1lID0gdTE2KCdpbWFnZS9qcGVnJykKICAgIGRl
:::c2MgPSB1MTYoZGVzY3JpcGNpb24pCiAgICByZXR1cm4gKGInXHgwMycgKyBsZW4o
:::bWltZSkudG9fYnl0ZXMoNCwgJ2xpdHRsZScpICsgbWltZQogICAgICAgICAgICAr
:::IGxlbihkZXNjKS50b19ieXRlcyg0LCAnbGl0dGxlJykgKyBkZXNjICsganBnKQoK
:::CmRlZiBfbW9vdl9wcmltZXJvKHJ1dGEpOgogICAgIiIiVHJ1ZSBzaSBlbCBhdG9t
:::byAnbW9vdicgZXN0YSBBTlRFUyBxdWUgJ21kYXQnIGVudHJlIGxhcyBjYWphcwog
:::ICAgdG9wLWxldmVsIGRlbCBNUDQvTTRBIChlbCBvcmRlbiAnZmFzdHN0YXJ0JyBk
:::ZSBpVHVuZXMpLiBTb2xvIGxlZQogICAgbGEgY2FiZWNlcmEgKDQgTUIpIGNvbiB1
:::biBwYXNlIGRlIHRhbWFub3M6IG5vIGNhcmdhIGVsIGFyY2hpdm8uIiIiCiAgICB0
:::cnk6CiAgICAgICAgd2l0aCBvcGVuKHJ1dGEsICdyYicpIGFzIGZoOgogICAgICAg
:::ICAgICBjYWIgPSBmaC5yZWFkKDQgPDwgMjApCiAgICBleGNlcHQgT1NFcnJvcjoK
:::ICAgICAgICByZXR1cm4gRmFsc2UKICAgIHBvcywgZmluID0gMCwgbGVuKGNhYikK
:::ICAgIHdoaWxlIHBvcyArIDggPD0gZmluOgogICAgICAgIHRpcG8gPSBjYWJbcG9z
:::ICsgNDpwb3MgKyA4XQogICAgICAgIGlmIHRpcG8gaW4gKGInbW9vdicsIGInbWRh
:::dCcpOgogICAgICAgICAgICByZXR1cm4gdGlwbyA9PSBiJ21vb3YnCiAgICAgICAg
:::c2l6ZSA9IGludC5mcm9tX2J5dGVzKGNhYltwb3M6cG9zICsgNF0sICdiaWcnKQog
:::ICAgICAgIGlmIHNpemUgPT0gMTogICAgICAgICAgICAgICAgICAgICAgICMgbGFy
:::Z2VzaXplIGRlIDY0IGJpdHMKICAgICAgICAgICAgaWYgcG9zICsgMTYgPiBmaW46
:::CiAgICAgICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICAgICAgc2l6ZSA9
:::IGludC5mcm9tX2J5dGVzKGNhYltwb3MgKyA4OnBvcyArIDE2XSwgJ2JpZycpCiAg
:::ICAgICAgICAgIGlmIHNpemUgPCAxNjoKICAgICAgICAgICAgICAgIHJldHVybiBG
:::YWxzZQogICAgICAgIGVsaWYgc2l6ZSA8IDg6ICAgICAgICAgICAgICAgICAgICAg
:::ICMgY2FqYSByb3RhIG8gRU9GCiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAg
:::ICAgIHBvcyArPSBzaXplCiAgICByZXR1cm4gRmFsc2UKCgpkZWYgX21vb3ZfYWxf
:::cHJpbmNpcGlvKHApOgogICAgIiIidjIuODogZGVqYSBlbCBhdG9tbyBtb292IChx
:::dWUgbGxldmEgbGFzIGV0aXF1ZXRhcykgYWwgUFJJTkNJUElPCiAgICBkZWwgLm00
:::YSwgY29tbyBoYWNlIGlUdW5lcyAoJ2Zhc3RzdGFydCcpLgoKICAgIEZGbXBlZyBl
:::c2NyaWJlIGVsIE00QSBjb24gbW9vdiBBTCBGSU5BTCwgZGV0cmFzIGRlIHRvZG8g
:::ZWwgYXVkaW8KICAgIChtZGF0KS4gRWwgTVAzIGRlIHJlZmVyZW5jaWEgcXVlIGVs
:::IHJlcHJvZHVjdG9yIGRlbCB1c3VhcmlvIHNpIGxlZQogICAgbGxldmEgc3UgSUQz
:::djIgYWwgaW5pY2lvIGRlbCBhcmNoaXZvLCB5IGxvcyByZXByb2R1Y3RvcmVzIGJh
:::cmF0b3MKICAgIHN1ZWxlbiBidXNjYXIgbGFzIGV0aXF1ZXRhcyBlc2NhbmVhbmRv
:::IHNvbG8gbGEgY2FiZWNlcmEgZGVsCiAgICBhcmNoaXZvOiBwb3IgZXNvIG1vc3Ry
:::YWJhbiAndW5rbm93bicgYXVucXVlIGVsIE00QSBlc3R1dmllcmEKICAgIHBlcmZl
:::Y3RhbWVudGUgZXRpcXVldGFkbyAoYXRvbXMgaWxzdCBlc3RhbmRhciwgdmVyaWZp
:::Y2FkbyBlbgogICAgdjIuNykuIENvbiAtbW92ZmxhZ3MgK2Zhc3RzdGFydCBlbCBt
:::b292IGVudGVybyAoeSBkZW50cm8KICAgIG1vb3YudWR0YS5tZXRhLmlsc3QgY29u
:::IHRpdHVsby9hcnRpc3RhL2FsYnVtL2NvdnIpIHBhc2EgZGVsYW50ZQogICAgZGVs
:::IG1kYXQgU0lOIHJlY29kaWZpY2FyIG5hZGEgKC1jIGNvcHkpLiBTaSBhbGdvIGZh
:::bGxhIHNlIGRldnVlbHZlCiAgICBGYWxzZSB5IGVsIGFyY2hpdm8gcXVlZGEgY29t
:::byBlc3RhYmE6IGVzdG8gbnVuY2EgZGViZSByb21wZXIgbGEKICAgIGRlc2Nhcmdh
:::IG5pIGxhcyBldGlxdWV0YXMgeWEgZXNjcml0YXMuIiIiCiAgICBpZiBub3QgRkZN
:::UEVHIG9yIF9tb292X3ByaW1lcm8ocCk6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAg
:::ICB0bXAgPSBwLndpdGhfbmFtZShwLnN0ZW0gKyAnLmZhc3RzdGFydC5tNGEnKQog
:::ICAgdHJ5OgogICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAg
:::W3N0cihGRk1QRUcpLCAnLXknLCAnLWxvZ2xldmVsJywgJ2Vycm9yJywgJy1pJywg
:::c3RyKHApLAogICAgICAgICAgICAgJy1tYXAnLCAnMCcsICctYycsICdjb3B5Jywg
:::Jy1tb3ZmbGFncycsICcrZmFzdHN0YXJ0JywKICAgICAgICAgICAgIHN0cih0bXAp
:::XSwKICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwgc3RkZXJy
:::PXN1YnByb2Nlc3MuREVWTlVMTCkKICAgICAgICBpZiAoci5yZXR1cm5jb2RlID09
:::IDAgYW5kIHRtcC5leGlzdHMoKQogICAgICAgICAgICAgICAgYW5kIF9tb292X3By
:::aW1lcm8odG1wKQogICAgICAgICAgICAgICAgYW5kIHRtcC5zdGF0KCkuc3Rfc2l6
:::ZSAqIDEwMAogICAgICAgICAgICAgICAgPj0gcC5zdGF0KCkuc3Rfc2l6ZSAqIDkw
:::KToKICAgICAgICAgICAgb3MucmVwbGFjZSh0bXAsIHApCiAgICAgICAgICAgIHJl
:::dHVybiBUcnVlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAg
:::IGZpbmFsbHk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICB0bXAudW5saW5rKCkK
:::ICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgcmV0
:::dXJuIEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gSUQzIGRlbnRybyBkZWwgTTRBCiMgdjIuMTY6IGVs
:::IFNoZW5qdSBZUDMgbXVlc3RyYSBiaWVuIGxhcyBldGlxdWV0YXMgZGUgbG9zIE1Q
:::MyAoSUQzdjIuNCArCiMgVVRGLTE2IGNvbiBCT00sIHZlcmlmaWNhZG8gY29uIGVs
:::IE1QMyBkZSByZWZlcmVuY2lhIGRlIFNuYXB0dWJlKSwgcGVybwojIGlnbm9yYSBs
:::b3MgYXRvbW9zIE1QNCBlc3RhbmRhciBkZWwgLm00YSAocHJvYmFkbyBlbiB2Mi43
:::IGNvbiBpbHN0CiMgY29ycmVjdG9zIHkgZW4gdjIuOCBjb24gbW9vdiBhbCBwcmlu
:::Y2lwaW86IHNlZ3VpYSBtb3N0cmFuZG8gJ3Vua25vd24nKS4KIyBMYSBzb2x1Y2lv
:::biBxdWUgcGlkZSBlbCB1c3VhcmlvIGVzIGd1YXJkYXIgbG9zIGRhdG9zIGRlbCBN
:::NEEgRVhBQ1RPCiMgaWd1YWwgcXVlIGVuIGVsIE1QMzogZWwgbWlzbW8gdGFnIElE
:::My4gVW4gSUQzIGNydWRvIGFudGVzIGRlICdmdHlwJyBubwojIHZhbGUgKHByb2Jh
:::ZG86IGVsIGZpcm13YXJlIGV4aWdlIHF1ZSBlbCBhcmNoaXZvIEVNUElFQ0UgY29u
:::IHVuYSBjYWphCiMgTVA0IHZhbGlkYSB5IGRhYmEgImVycm9yIiBzaW4gcmVwcm9k
:::dWNpciBuYWRhKSwgYXNpIHF1ZSBlbCB0YWcgdmEKIyBERU5UUk8gZGUgdW5hIGNh
:::amEgJ2ZyZWUnIGRlbGFudGUgZGVsIGFyY2hpdm86IGZyZWUoSUQzKSAtPiBmdHlw
:::IC0+CiMgbW9vdiAtPiBtZGF0LiBMYSBjYWphICdmcmVlJyBsYSBzYWx0YSBjdWFs
:::cXVpZXIgcGFyc2VyIE1QNCwgZWwgYXJjaGl2bwojIHNpZ3VlIHNpZW5kbyAxMDAl
:::IGxlZ2FsLCB5IGxvcyBieXRlcyAnSUQzJyBxdWVkYW4gZGVzZGUgZWwgb2Zmc2V0
:::IDgsCiMgcG9yIHNpIGVsIGZpcm13YXJlIGJ1c2NhIGVsIHRhZyBlc2NhbmVhbmRv
:::IGxhIGNhYmVjZXJhIGNvbW8gaGFjZSBjb24KIyBsb3MgTVAzLiBBbCBtb3ZlciBi
:::eXRlcyBhbCBwcmluY2lwaW8gaGF5IHF1ZSByZWFqdXN0YXIgbGFzIHRhYmxhcwoj
:::IHN0Y28vY282NCAob2Zmc2V0cyBhYnNvbHV0b3MgZGUgbG9zIGNodW5rcyBkZSBh
:::dWRpbykgbyBlbCBhdWRpbyBkZWphCiMgZGUgZW5jb250cmFyc2UuCl9DT05URU5F
:::RE9SRVNfTVA0ID0gKGInbW9vdicsIGIndHJhaycsIGInbWRpYScsIGInbWluZics
:::IGInc3RibCcpCgoKZGVmIF9wYXJjaGVhcl9vZmZzZXRzX21wNChkYXRvcywgYmFz
:::ZSwgZmluLCBkZWx0YSk6CiAgICAiIiJTdW1hIGBkZWx0YWAgYSBjYWRhIG9mZnNl
:::dCBkZSBsYXMgdGFibGFzIHN0Y28vY282NCBxdWUgY3VlbGdhbiBkZWwKICAgIHJh
:::bmdvIFtiYXNlLCBmaW4pIGRlIHVuIE1QNC9NNEEgZW4gbWVtb3JpYSAoYnl0ZWFy
:::cmF5KS4gRGV2dWVsdmUgZWwKICAgIG51bWVybyBkZSB0YWJsYXMgcGFyY2hlYWRh
:::cy4gU29sbyBlbnRyYSBlbiBsYXMgY2FqYXMgY29udGVuZWRvcgogICAgKG1vb3Yv
:::dHJhay9tZGlhL21pbmYvc3RibCk6IG51bmNhIHRvY2EgZWwgbWRhdCwgZG9uZGUg
:::ZWwgYXVkaW8gY3J1ZG8KICAgIHBvZHJpYSAncGFyZWNlcicgdW5hIGNhamEgcG9y
:::IGNhc3VhbGlkYWQuIiIiCiAgICBuLCBwb3MgPSAwLCBiYXNlCiAgICB3aGlsZSBw
:::b3MgKyA4IDw9IGZpbjoKICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoZGF0
:::b3NbcG9zOnBvcyArIDRdLCAnYmlnJykKICAgICAgICB0aXBvID0gYnl0ZXMoZGF0
:::b3NbcG9zICsgNDpwb3MgKyA4XSkKICAgICAgICBpZiBzaXplID09IDE6ICAgICAg
:::ICAgICAgICAgICAgICAgICAjIGxhcmdlc2l6ZSBkZSA2NCBiaXRzCiAgICAgICAg
:::ICAgIGlmIHBvcyArIDE2ID4gZmluOgogICAgICAgICAgICAgICAgcmV0dXJuIG4K
:::ICAgICAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3BvcyArIDg6
:::cG9zICsgMTZdLCAnYmlnJykKICAgICAgICAgICAgaWYgc2l6ZSA8IDE2OgogICAg
:::ICAgICAgICAgICAgcmV0dXJuIG4KICAgICAgICBlbGlmIHNpemUgPCA4OiAgICAg
:::ICAgICAgICAgICAgICAgICAjIGNhamEgcm90YSBvIEVPRgogICAgICAgICAgICBy
:::ZXR1cm4gbgogICAgICAgIGlmIHRpcG8gaW4gX0NPTlRFTkVET1JFU19NUDQ6CiAg
:::ICAgICAgICAgIG4gKz0gX3BhcmNoZWFyX29mZnNldHNfbXA0KGRhdG9zLCBwb3Mg
:::KyA4LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBtaW4o
:::cG9zICsgc2l6ZSwgZmluKSwgZGVsdGEpCiAgICAgICAgZWxpZiB0aXBvID09IGIn
:::c3Rjbyc6CiAgICAgICAgICAgIGNvdW50ID0gaW50LmZyb21fYnl0ZXMoZGF0b3Nb
:::cG9zICsgMTI6cG9zICsgMTZdLCAnYmlnJykKICAgICAgICAgICAgcDIgPSBwb3Mg
:::KyAxNgogICAgICAgICAgICBpZiBjb3VudCBhbmQgcG9zICsgMTYgKyBjb3VudCAq
:::IDQgPD0gZmluOgogICAgICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoY291bnQp
:::OgogICAgICAgICAgICAgICAgICAgIG9mZiA9IGludC5mcm9tX2J5dGVzKGRhdG9z
:::W3AyOnAyICsgNF0sICdiaWcnKSArIGRlbHRhCiAgICAgICAgICAgICAgICAgICAg
:::ZGF0b3NbcDI6cDIgKyA0XSA9IG9mZi50b19ieXRlcyg0LCAnYmlnJykKICAgICAg
:::ICAgICAgICAgICAgICBwMiArPSA0CiAgICAgICAgICAgICAgICBuICs9IDEKICAg
:::ICAgICBlbGlmIHRpcG8gPT0gYidjbzY0JzoKICAgICAgICAgICAgY291bnQgPSBp
:::bnQuZnJvbV9ieXRlcyhkYXRvc1twb3MgKyAxMjpwb3MgKyAxNl0sICdiaWcnKQog
:::ICAgICAgICAgICBwMiA9IHBvcyArIDE2CiAgICAgICAgICAgIGlmIGNvdW50IGFu
:::ZCBwb3MgKyAxNiArIGNvdW50ICogOCA8PSBmaW46CiAgICAgICAgICAgICAgICBm
:::b3IgXyBpbiByYW5nZShjb3VudCk6CiAgICAgICAgICAgICAgICAgICAgb2ZmID0g
:::aW50LmZyb21fYnl0ZXMoZGF0b3NbcDI6cDIgKyA4XSwgJ2JpZycpICsgZGVsdGEK
:::ICAgICAgICAgICAgICAgICAgICBkYXRvc1twMjpwMiArIDhdID0gb2ZmLnRvX2J5
:::dGVzKDgsICdiaWcnKQogICAgICAgICAgICAgICAgICAgIHAyICs9IDgKICAgICAg
:::ICAgICAgICAgIG4gKz0gMQogICAgICAgIHBvcyArPSBzaXplCiAgICByZXR1cm4g
:::bgoKCmRlZiBfdmFsaWRhX200YShydXRhKToKICAgICIiIlRydWUgc2kgYHJ1dGFg
:::IHNpZ3VlIHNpZW5kbyB1biBNNEEgbGVnaWJsZSBkZXNwdWVzIGRlIHRvY2FybG86
:::CiAgICBtdXRhZ2VuIGRlYmUgYWJyaXJsbyAoZnR5cC9tb292IGludGFjdG9zKSB5
:::IEZGbXBlZyBkZW11eGVhciBlbCBhdWRpbwogICAgZW50ZXJvIGNvbiAtYyBjb3B5
:::IChwcnVlYmEgcXVlIGxvcyBvZmZzZXRzIHN0Y28vY282NCBhcHVudGFuIGJpZW4p
:::LgogICAgTnVuY2EgbGV2YW50YS4iIiIKICAgIHRyeToKICAgICAgICBmcm9tIG11
:::dGFnZW4ubXA0IGltcG9ydCBNUDQKICAgICAgICBNUDQoc3RyKHJ1dGEpKQogICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlmIEZG
:::TVBFRzoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1
:::bigKICAgICAgICAgICAgICAgIFtzdHIoRkZNUEVHKSwgJy12JywgJ2Vycm9yJywg
:::Jy1pJywgc3RyKHJ1dGEpLCAnLW1hcCcsCiAgICAgICAgICAgICAgICAgJzA6YScs
:::ICctYycsICdjb3B5JywgJy1mJywgJ251bGwnLCAnLSddLAogICAgICAgICAgICAg
:::ICAgc3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwgc3RkZXJyPXN1YnByb2Nlc3Mu
:::REVWTlVMTCwKICAgICAgICAgICAgICAgIHRpbWVvdXQ9MTIwKQogICAgICAgICAg
:::ICBpZiByLnJldHVybmNvZGUgIT0gMDoKICAgICAgICAgICAgICAgIHJldHVybiBG
:::YWxzZQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHJldHVy
:::biBGYWxzZQogICAgcmV0dXJuIFRydWUKCgpkZWYgX3F1aXRhcl9mcmVlX2lkMyhw
:::KToKICAgICIiInYyLjE2OiBzaSBlbCAubTRhIGVtcGllemEgY29uIE5VRVNUUkEg
:::Y2FqYSAnZnJlZScgcXVlIGVudnVlbHZlIGVsCiAgICBJRDMgKG1hcmNhOiBwYXls
:::b2FkIGFycmFuY2FuZG8gY29uIGxvcyBieXRlcyAnSUQzJyksIGxhIHF1aXRhIHkg
:::cmVzdGEKICAgIHN1IHRhbWFubyBhIGxhcyB0YWJsYXMgc3Rjby9jbzY0LiBBc2kg
:::cmVldGlxdWV0YXIgdW4gYXJjaGl2byBubwogICAgYWN1bXVsYSBjYWphcy4gRGV2
:::dWVsdmUgVHJ1ZSBzaSBzZSBxdWl0byBhbGdvOyBzaSBjdWFscXVpZXIgcGFzbwog
:::ICAgZmFsbGEgZGVqYSBlbCBhcmNoaXZvIHRhbCBjdWFsIChjb24gc3UgSUQzIHZp
:::ZWpvLCBxdWUgc2lndWUgc2llbmRvCiAgICB2YWxpZG8pLiIiIgogICAgdHJ5Ogog
:::ICAgICAgIGRhdG9zID0gYnl0ZWFycmF5KHAucmVhZF9ieXRlcygpKQogICAgICAg
:::IGlmIGxlbihkYXRvcykgPCAyNDoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAg
:::ICAgICAgaWYgYnl0ZXMoZGF0b3NbNDo4XSkgIT0gYidmcmVlJyBvciBieXRlcyhk
:::YXRvc1s4OjExXSkgIT0gYidJRDMnOgogICAgICAgICAgICByZXR1cm4gRmFsc2UK
:::ICAgICAgICB0YW0gPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1s6NF0sICdiaWcnKQog
:::ICAgICAgIGlmIHRhbSA8IDE4IG9yIHRhbSA+IGxlbihkYXRvcykgLSA4OgogICAg
:::ICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICByZXN0byA9IGJ5dGVhcnJheShk
:::YXRvc1t0YW06XSkKICAgICAgICBfcGFyY2hlYXJfb2Zmc2V0c19tcDQocmVzdG8s
:::IDAsIGxlbihyZXN0byksIC10YW0pCiAgICAgICAgdG1wID0gcC53aXRoX25hbWUo
:::cC5zdGVtICsgJy5zaW5pZDMubTRhJykKICAgICAgICB0bXAud3JpdGVfYnl0ZXMo
:::Ynl0ZXMocmVzdG8pKQogICAgICAgIGlmIF92YWxpZGFfbTRhKHRtcCk6CiAgICAg
:::ICAgICAgIG9zLnJlcGxhY2UodG1wLCBwKQogICAgICAgICAgICByZXR1cm4gVHJ1
:::ZQogICAgICAgIHRyeToKICAgICAgICAgICAgdG1wLnVubGluaygpCiAgICAgICAg
:::ZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgIHBhc3MKICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNl
:::CgoKZGVmIF9pZDNfYnl0ZXNfY29tb19tcDModGl0dWxvLCBhcnRpc3RhLCBhbGJ1
:::bSwgZmVjaGEsIGR1ciwgdXJsLCBwb3J0YWRhKToKICAgICIiInYyLjE2OiBzZXJp
:::YWxpemEgdW4gdGFnIElEM3YyLjQgSURFTlRJQ08gYWwgcXVlIGxsZXZhbiBsb3Mg
:::TVAzCiAgICAobWlzbW9zIGZyYW1lcyBUSVQyL1RQRTEvVFBFMi9UQUxCL1REUkMv
:::VExFTi9DT01NL0FQSUMsIGVuY29kaW5nPTEKICAgIFVURi0xNiBjb24gQk9NLCBB
:::UElDIGNvbiBtaW1lICdpbWFnZS9qcGcnLCB0aXBvIDMgPSBDT1ZFUl9GUk9OVCB5
:::CiAgICBkZXNjICdhdHRhY2hlZCBwaWN0dXJlJywgSlBFRyByZWFsKSB5IGRldnVl
:::bHZlIFNPTE8gc3VzIGJ5dGVzCiAgICBleGFjdG9zIChjYWJlY2VyYSBkZSAxMCAr
:::IHBheWxvYWQpLCBsaXN0b3MgcGFyYSBpbmNydXN0YXIgZW4gZWwKICAgIC5tNGEu
:::IFNpbiBkYXRvcyBzdWZpY2llbnRlcyBkZXZ1ZWx2ZSBOb25lLiIiIgogICAgZnJv
:::bSBtdXRhZ2VuLmlkMyBpbXBvcnQgKEFQSUMsIENPTU0sIElEMywgVEFMQiwgVERS
:::QywgVElUMiwgVExFTiwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBUUEUx
:::LCBUUEUyKQogICAgdHJ5OgogICAgICAgIHRhZ3MgPSBJRDMoKQogICAgICAgIGlm
:::IHRpdHVsbzoKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RJVDInLCBbVElUMihl
:::bmNvZGluZz0xLCB0ZXh0PVt0aXR1bG9dKV0pCiAgICAgICAgaWYgYXJ0aXN0YToK
:::ICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShlbmNvZGluZz0x
:::LCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICB0YWdzLnNldGFsbCgnVFBF
:::MicsIFtUUEUyKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAg
:::aWYgYWxidW06CiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUQUxCJywgW1RBTEIo
:::ZW5jb2Rpbmc9MSwgdGV4dD1bYWxidW1dKV0pCiAgICAgICAgaWYgZmVjaGE6CiAg
:::ICAgICAgICAgIHRhZ3Muc2V0YWxsKCdURFJDJywgW1REUkMoZW5jb2Rpbmc9MSwg
:::dGV4dD1bZmVjaGFdKV0pCiAgICAgICAgaWYgZHVyOgogICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVExFTicsIFtUTEVOKGVuY29k
:::aW5nPTAsIHRleHQ9WwogICAgICAgICAgICAgICAgICAgIHN0cihpbnQoZmxvYXQo
:::ZHVyKSAqIDEwMDApKV0pXSkKICAgICAgICAgICAgZXhjZXB0IChUeXBlRXJyb3Is
:::IFZhbHVlRXJyb3IpOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgIGlmIHVy
:::bDoKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0NPTU0nLCBbQ09NTShlbmNvZGlu
:::Zz0xLCBsYW5nPSdlbmcnLCBkZXNjPScnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHRleHQ9W3VybF0pXSkKICAgICAgICBkYXRvcyA9IHBv
:::cnRhZGEKICAgICAgICBpZiBkYXRvcyBhbmQgbm90IF9lc19qcGcoZGF0b3MpOgog
:::ICAgICAgICAgICBkYXRvcyA9IF9hX2pwZyhkYXRvcykKICAgICAgICBpZiBkYXRv
:::czoKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0FQSUMnLCBbQVBJQyhlbmNvZGlu
:::Zz0xLCBtaW1lPSdpbWFnZS9qcGcnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHR5cGU9MywgZGVzYz0nYXR0YWNoZWQgcGljdHVyZScsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGF0YT1kYXRvcyld
:::KQogICAgICAgIGlmIG5vdCBsaXN0KHRhZ3Mua2V5cygpKToKICAgICAgICAgICAg
:::cmV0dXJuIE5vbmUKICAgICAgICB0bXAgPSBQYXRoKHRlbXBmaWxlLmdldHRlbXBk
:::aXIoKSkgLyAoCiAgICAgICAgICAgICdtdXNpa2FsYW5faWQzXyVkLm1wMycgJSBv
:::cy5nZXRwaWQoKSkKICAgICAgICB0cnk6CiAgICAgICAgICAgIHRhZ3Muc2F2ZShz
:::dHIodG1wKSwgdjE9MCwgdjJfdmVyc2lvbj00KQogICAgICAgICAgICBkYXRhID0g
:::dG1wLnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBpZiBkYXRhWzozXSAhPSBiJ0lE
:::Myc6CiAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICBiID0g
:::ZGF0YVs2OjEwXSAgICAgICAgICAjIHRhbWFubyBzeW5jc2FmZSAoNyBiaXRzIHBv
:::ciBieXRlKQogICAgICAgICAgICB0YW0gPSAoKChiWzBdICYgMHg3RikgPDwgMjEp
:::IHwgKChiWzFdICYgMHg3RikgPDwgMTQpCiAgICAgICAgICAgICAgICAgICB8ICgo
:::YlsyXSAmIDB4N0YpIDw8IDcpIHwgKGJbM10gJiAweDdGKSkKICAgICAgICAgICAg
:::aWYgdGFtIDw9IDAgb3IgMTAgKyB0YW0gPiBsZW4oZGF0YSk6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICByZXR1cm4gZGF0YVs6MTAgKyB0
:::YW1dCiAgICAgICAgZmluYWxseToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgdG1wLnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgog
:::ICAgICAgICAgICAgICAgcGFzcwogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICByZXR1cm4gTm9uZQoKCmRlZiBfYW50ZXBvbmVyX2lkM19tNGEocCwgYmxvcXVl
:::KToKICAgICIiInYyLjE2OiBhbnRlcG9uZSBhbCAubTRhIGxhIGNhamEgJ2ZyZWUn
:::IGNvbiBlbCBJRDMgZGVudHJvLAogICAgcmVhanVzdGFuZG8gYW50ZXMgbGFzIHRh
:::YmxhcyBzdGNvL2NvNjQgKCt0YW1hbm8gZGUgbGEgY2FqYSkuIEVsCiAgICByZXN1
:::bHRhZG8gc2UgdmFsaWRhIChtdXRhZ2VuICsgZGVtdXggZGUgRkZtcGVnKSBBTlRF
:::UyBkZSByZWVtcGxhemFyCiAgICBlbCBhcmNoaXZvOiBzaSBhbGdvIGZhbGxhLCBl
:::bCAubTRhIHF1ZWRhIGNvbW8gZXN0YWJhIChjb24gc3VzCiAgICBhdG9tb3MgaWxz
:::dCkgeSBudW5jYSBzZSByb21wZSBsYSBkZXNjYXJnYS4gVHJ1ZSBzaSBzZSBlc2Ny
:::aWJpby4iIiIKICAgIGlmIG5vdCBibG9xdWU6CiAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICB0cnk6CiAgICAgICAgY2FqYSA9IChsZW4oYmxvcXVlKSArIDgpLnRvX2J5
:::dGVzKDQsICdiaWcnKSArIGInZnJlZScgKyBibG9xdWUKICAgICAgICBkYXRvcyA9
:::IGJ5dGVhcnJheShwLnJlYWRfYnl0ZXMoKSkKICAgICAgICBpZiBsZW4oZGF0b3Mp
:::IDwgMzIgb3IgYnl0ZXMoZGF0b3NbNDo4XSkgIT0gYidmdHlwJzoKICAgICAgICAg
:::ICAgcmV0dXJuIEZhbHNlCiAgICAgICAgaWYgX3BhcmNoZWFyX29mZnNldHNfbXA0
:::KGRhdG9zLCAwLCBsZW4oZGF0b3MpLCBsZW4oY2FqYSkpIDw9IDA6CiAgICAgICAg
:::ICAgIHJldHVybiBGYWxzZQogICAgICAgIHRtcCA9IHAud2l0aF9uYW1lKHAuc3Rl
:::bSArICcuY29uaWQzLm00YScpCiAgICAgICAgdHJ5OgogICAgICAgICAgICB0bXAu
:::d3JpdGVfYnl0ZXMoYnl0ZXMoY2FqYSkgKyBieXRlcyhkYXRvcykpCiAgICAgICAg
:::ICAgIGlmIF92YWxpZGFfbTRhKHRtcCk6CiAgICAgICAgICAgICAgICBvcy5yZXBs
:::YWNlKHRtcCwgcCkKICAgICAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAg
:::ZmluYWxseToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdG1wLnVu
:::bGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgIHJldHVybiBGYWxzZQogICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICByZXR1cm4gRmFsc2UKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXRp
:::cXVldGFzCmRlZiBfYXJ0aXN0YV9saW1waW8oaW5mbyk6CiAgICAiIiJOb21icmUg
:::ZGVsIGFydGlzdGEgbGVnaWJsZSBwYXJhIHJlcHJvZHVjdG9yZXMuCgogICAgTG9z
:::IGNhbmFsZXMgYXV0b21hdGljb3MgZGUgbXVzaWNhIGRlIFlvdVR1YmUgc2UgbGxh
:::bWFuICdYIC0gVG9waWMnOwogICAgZXNlIHN1ZmlqbyBzb2JyYSBjdWFuZG8gc2Ug
:::dmUgZW4gbGEgcGFudGFsbGEgZGUgdW4gcmVwcm9kdWN0b3IuIiIiCiAgICBhID0g
:::KGluZm8uZ2V0KCdhcnRpc3QnKSBvciBpbmZvLmdldCgnY3JlYXRvcicpCiAgICAg
:::ICAgIG9yIGluZm8uZ2V0KCd1cGxvYWRlcicpIG9yIGluZm8uZ2V0KCdjaGFubmVs
:::Jykgb3IgJycpCiAgICBhID0gc3RyKGEpLnN0cmlwKCkKICAgIGEgPSByZS5zdWIo
:::cidccyotXHMqVG9waWNccyokJywgJycsIGEsIGZsYWdzPXJlLkkpLnN0cmlwKCkK
:::ICAgIHJldHVybiBhCgoKZGVmIF9hbGJ1bV9kZShpbmZvKToKICAgICIiIkFsYnVt
:::IHBhcmEgZWwgYXJjaGl2byBmaW5hbC4KCiAgICB5dC1kbHAgc29sbyBlc2NyaWJl
:::IGFsYnVtIHNpIGVsIHByb3BpbyB2aWRlbyBsbyB0cmFlIChjYXNpIG51bmNhKToK
:::ICAgIHBvciBlc28gbG9zIHJlcHJvZHVjdG9yZXMgbW9zdHJhYmFuICdhbGJ1bSBk
:::ZXNjb25vY2lkbycuIE9yZGVuIGRlCiAgICBwcmVmZXJlbmNpYTogYWxidW0gcmVh
:::bCAtPiBub21icmUgZGUgbGEgcGxheWxpc3QgLT4gYXJ0aXN0YS4iIiIKICAgIGZv
:::ciBjbGF2ZSBpbiAoJ2FsYnVtJywgJ3BsYXlsaXN0X3RpdGxlJyk6CiAgICAgICAg
:::diA9IHN0cihpbmZvLmdldChjbGF2ZSkgb3IgJycpLnN0cmlwKCkKICAgICAgICBp
:::ZiB2OgogICAgICAgICAgICByZXR1cm4gdgogICAgcmV0dXJuIF9hcnRpc3RhX2xp
:::bXBpbyhpbmZvKSBvciAnWW91VHViZScKCgpkZWYgYXBsaWNhcl90YWdzKGluZm8s
:::IGFyY2hpdm8sIGxvZz1Ob25lLCBjYXJhdHVsYT1Ob25lKToKICAgICIiIkVzY3Jp
:::YmUgY29uIG11dGFnZW4gbGFzIGV0aXF1ZXRhcyBkZWwgYXJjaGl2byBmaW5hbC4K
:::CiAgICBHYXJhbnRpemEgcXVlIFRPRE9TIGxvcyByZXByb2R1Y3RvcmVzIG11ZXN0
:::cmVuIGFydGlzdGEgeSBhbGJ1bSwKICAgIGF1bnF1ZSBGRm1wZWdNZXRhZGF0YSBk
:::ZSB5dC1kbHAgbm8gbG9zIGhheWEgZXNjcml0by4gQ2FkYSBmb3JtYXRvCiAgICBj
:::b24gU1UgZm9ybWEgZXN0YW5kYXI6CiAgICAgIMK3IE1QMzogSUQzdjIuNCBjb24g
:::dGV4dG9zIFVURi0xNiAoZW5jb2Rpbmc9MSkgeSBBUElDKG1pbWUKICAgICAgICAn
:::aW1hZ2UvanBnJywgdGlwbyAzLCBkZXNjICdhdHRhY2hlZCBwaWN0dXJlJyksIGNh
:::bGNhZG8gZGVsCiAgICAgICAgTVAzIGRlIHJlZmVyZW5jaWEgcXVlIGVsIHJlcHJv
:::ZHVjdG9yIGRlbCB1c3VhcmlvIG11ZXN0cmEKICAgICAgICBiaWVuLiBFbCBwYXNl
:::IGFudGlndW8gdXNhYmEgZW5jb2Rpbmc9MyAoVVRGLTgpIGRlbnRybyBkZSB1bgog
:::ICAgICAgIHRhZyB2Mi4zOiBmdWVyYSBkZSBlc3BlY2lmaWNhY2lvbiwgeSBsb3Mg
:::cmVwcm9kdWN0b3JlcwogICAgICAgIGJhcmF0b3MgZGVzY2FydGFiYW4gbGEgZXRp
:::cXVldGEgRU5URVJBIChuaSBhcnRpc3RhLCBuaQogICAgICAgIGFsYnVtLCBuaSBw
:::b3J0YWRhKS4KICAgICAgwrcgTTRBOiBhdG9tb3MgTVA0IGVzdGFuZGFyICjCqW5h
:::bS/CqUFSVC9hQVJUL8KpYWxiL8KpZGF5L8KpY210KSB5CiAgICAgICAgY292ciBl
:::biBKUEVHLCBjb21vIGlUdW5lczsgYWRlbWFzICh2Mi44KSBlbCBhdG9tbyBtb292
:::IHF1ZWRhCiAgICAgICAgQUwgUFJJTkNJUElPIGRlbCBhcmNoaXZvIChmYXN0c3Rh
:::cnQpOiBmZm1wZWcgbG8gZXNjcmliZSBhbAogICAgICAgIGZpbmFsIHkgbG9zIHJl
:::cHJvZHVjdG9yZXMgYmFyYXRvcyBzb2xvIGVzY2FuZWFuIGxhIGNhYmVjZXJhLAog
:::ICAgICAgIHBvciBlc28gbW9zdHJhYmFuICd1bmtub3duJyBhdW5xdWUgbGFzIGV0
:::aXF1ZXRhcyBlc3R1dmllcmFuLgogICAgICAgIFkgZGVzZGUgbGEgdjIuMTYgVEFN
:::QklFTiBlbCBtaXNtbyB0YWcgSUQzdjIuNCBxdWUgbGxldmFuIGxvcwogICAgICAg
:::IE1QMyAodGV4dG9zIFVURi0xNiBjb24gQk9NICsgQVBJQyBKUEVHKSBkZW50cm8g
:::ZGUgdW5hIGNhamEKICAgICAgICAnZnJlZScgZGVsYW50ZSBkZSB0b2RvIChmcmVl
:::IC0+IGZ0eXAgLT4gbW9vdiAtPiBtZGF0KSwgY29uIGxvcwogICAgICAgIG9mZnNl
:::dHMgc3Rjby9jbzY0IHJlYWp1c3RhZG9zOiBlbCBTaGVuanUgaWdub3JhIGxvcyBh
:::dG9tb3MgTVA0CiAgICAgICAgcGVybyBsZWUgZWwgSUQzIGNvbW8gZW4gbG9zIE1Q
:::MyBxdWUgc2kgbXVlc3RyYS4gTGEgY2FqYSBzZQogICAgICAgIHZhbGlkYSAobXV0
:::YWdlbiArIGRlbXV4IGRlIEZGbXBlZykgYW50ZXMgZGUgcmVlbXBsYXphcjsgc2kK
:::ICAgICAgICBhbGdvIGZhbGxhIGVsIGFyY2hpdm8gcXVlZGEgc29sbyBjb24gbG9z
:::IGF0b21vcyBpbHN0LgogICAgICDCtyBXQVY6IElEMyBkZW50cm8gZGVsIFJJRkYg
:::KG11dGFnZW4ud2F2ZSksIGlndWFsIHF1ZSBlbCBNUDMsCiAgICAgICAgbWFzIEFQ
:::SUMgY29uIGxhIGNhcmF0dWxhIChudWV2byBlbiB2Mi43KS4KICAgICAgwrcgRkxB
:::QzogVm9yYmlzIGNvbW1lbnRzICsgUGljdHVyZSBlbiBKUEVHLgogICAgICDCtyBX
:::TUE6IEFTRiBUaXRsZS9BdXRob3IvV00vQWxidW1UaXRsZS9XTS9BdXRob3JVUkwg
:::KyBXTS9QaWN0dXJlLgogICAgICDCtyBsYSBjYXJhdHVsYSBTSUVNUFJFIGFjYWJh
:::IGVuIEpQRUcgeSBzZSBlc2NyaWJlIEFRVUkgY29uCiAgICAgICAgbXV0YWdlbjog
:::ZGVzZGUgdjIuNyBFbWJlZFRodW1ibmFpbCB5YSBubyB0b2NhIGxhIGNhcmF0dWxh
:::CiAgICAgICAgKHN1IG1ldG9kbyBjYW1iaWEgZW50cmUgdmVyc2lvbmVzIGRlIHl0
:::LWRscCB5IGFsZ3VuYQogICAgICAgIGNvbnZlcnNpb24gc3V5YSBkZWphYmEgUE5H
:::L1dlYlAgcXVlIGxvcyByZXByb2R1Y3RvcmVzCiAgICAgICAgYmFyYXRvcyBubyBs
:::ZWVuKTsKICAgICAgwrcgZWwgY29tZW50YXJpbyBndWFyZGEgbGEgVVJMIGRlbCB2
:::aWRlbyAoY29tbyBlbCBzY3JpcHQgYW50aWd1bykuCiAgICBgY2FyYXR1bGFgIHNv
:::biBsb3MgYnl0ZXMgZGUgbGEgbWluaWF0dXJhIGRlc2NhcmdhZGEgKG9wY2lvbmFs
:::KS4iIiIKICAgIHRyeToKICAgICAgICBwID0gUGF0aChhcmNoaXZvKQogICAgICAg
:::IGlmIG5vdCBwLmV4aXN0cygpOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBh
:::cnRpc3RhID0gX2FydGlzdGFfbGltcGlvKGluZm8pCiAgICAgICAgYWxidW0gPSBf
:::YWxidW1fZGUoaW5mbykKICAgICAgICB0aXR1bG8gPSBzdHIoaW5mby5nZXQoJ3Ry
:::YWNrJykgb3IgaW5mby5nZXQoJ3RpdGxlJykgb3IgJycpLnN0cmlwKCkKICAgICAg
:::ICBmZWNoYSA9IHN0cihpbmZvLmdldCgncmVsZWFzZV95ZWFyJykgb3IgJycpCiAg
:::ICAgICAgaWYgbm90IGZlY2hhOgogICAgICAgICAgICBmZWNoYSA9IHN0cihpbmZv
:::LmdldCgndXBsb2FkX2RhdGUnKSBvciAnJykKICAgICAgICAgICAgaWYgbGVuKGZl
:::Y2hhKSA9PSA4IGFuZCBmZWNoYS5pc2RpZ2l0KCk6CiAgICAgICAgICAgICAgICBm
:::ZWNoYSA9IGZlY2hhWzo0XQogICAgICAgIHVybCA9IHN0cihpbmZvLmdldCgnd2Vi
:::cGFnZV91cmwnKSBvciAnJykuc3RyaXAoKQogICAgICAgIGlmIGNhcmF0dWxhIGFu
:::ZCBub3QgX2VzX2pwZyhjYXJhdHVsYSk6CiAgICAgICAgICAgIGNhcmF0dWxhID0g
:::X2FfanBnKGNhcmF0dWxhKQogICAgICAgIGV4dCA9IHAuc3VmZml4Lmxvd2VyKCkK
:::ICAgICAgICBpZiBleHQgPT0gJy5tNGEnOgogICAgICAgICAgICAjIHYyLjE2OiBz
:::aSBlbCBhcmNoaXZvIHlhIGxsZXZhIGxhIGNhamEgZnJlZShJRDMpIGRlIHVuYQog
:::ICAgICAgICAgICAjIGV0aXF1ZXRhZGEgYW50ZXJpb3IsIHNlIHF1aXRhIHByaW1l
:::cm8gKHJlc3RhdXJhbmRvIG9mZnNldHMpCiAgICAgICAgICAgICMgcGFyYSBubyBh
:::Y3VtdWxhciBjYWphcyBhbCByZWV0aXF1ZXRhci4KICAgICAgICAgICAgX3F1aXRh
:::cl9mcmVlX2lkMyhwKQogICAgICAgICAgICAjIHYyLjg6IEFOVEVTIGRlIGV0aXF1
:::ZXRhciwgbW9vdiAodGl0dWxvL2FydGlzdGEvYWxidW0vY292cikKICAgICAgICAg
:::ICAgIyBhbCBwcmluY2lwaW8gZGVsIGFyY2hpdm87IG11dGFnZW4gY29uc2VydmEg
:::ZXNlIG9yZGVuLgogICAgICAgICAgICBpZiBfbW9vdl9hbF9wcmluY2lwaW8ocCkg
:::YW5kIGxvZzoKICAgICAgICAgICAgICAgIGxvZygnTTRBIHJlb3JkZW5hZG86IGV0
:::aXF1ZXRhcyBhbCBpbmljaW8gKGZhc3RzdGFydCwgJwogICAgICAgICAgICAgICAg
:::ICAgICdjb21vIGlUdW5lcyknLCAnZ3JpcycpCiAgICAgICAgICAgIGZyb20gbXV0
:::YWdlbi5tcDQgaW1wb3J0IE1QNCwgTVA0Q292ZXIKICAgICAgICAgICAgbSA9IE1Q
:::NChzdHIocCkpCiAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAg
:::IG1bJ1x4YTluYW0nXSA9IFt0aXR1bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6
:::CiAgICAgICAgICAgICAgICBtWydceGE5QVJUJ10gPSBbYXJ0aXN0YV0KICAgICAg
:::ICAgICAgICAgIG1bJ2FBUlQnXSA9IFthcnRpc3RhXQogICAgICAgICAgICBpZiBh
:::bGJ1bToKICAgICAgICAgICAgICAgIG1bJ1x4YTlhbGInXSA9IFthbGJ1bV0KICAg
:::ICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICBtWydceGE5ZGF5J10g
:::PSBbZmVjaGFdCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIG1b
:::J1x4YTljbXQnXSA9IFt1cmxdCiAgICAgICAgICAgICMgLS0gY2FyYXR1bGE6IGRl
:::c2RlIHYyLjcgbGEgZXNjcmliZSBTSUVNUFJFIGVzdGUgcGFzZSBjb24KICAgICAg
:::ICAgICAgIyAgICBtdXRhZ2VuIChFbWJlZFRodW1ibmFpbCB5YSBubyBwYXJ0aWNp
:::cGEpLiBBdG9tbwogICAgICAgICAgICAjICAgIGVzdGFuZGFyICdjb3ZyJyAoc2lu
:::IGVsIHByZWZpam8gKGMpKTsgZW4gbXV0YWdlbgogICAgICAgICAgICAjICAgIG1v
:::ZGVybm8gZXNjcmliaXIgJ1x4YTljb3ZyJyBsYW56YSBUeXBlRXJyb3IuCiAgICAg
:::ICAgICAgIHZpZWphcyA9IG0uZ2V0KCdjb3ZyJykgb3IgbS5nZXQoJ1x4YTljb3Zy
:::Jykgb3IgW10KICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9IE5vbmUKICAgICAg
:::ICAgICAgaWYgbm90IHZpZWphczoKICAgICAgICAgICAgICAgIGlmIGNhcmF0dWxh
:::OgogICAgICAgICAgICAgICAgICAgIG1bJ2NvdnInXSA9IFtNUDRDb3ZlcihjYXJh
:::dHVsYSwgTVA0Q292ZXIuRk9STUFUX0pQRUcpXQogICAgICAgICAgICAgICAgICAg
:::IHBvcnRhZGFfZmluYWwgPSBjYXJhdHVsYQogICAgICAgICAgICBlbGlmIGFsbChj
:::LmltYWdlZm9ybWF0ICE9IE1QNENvdmVyLkZPUk1BVF9KUEVHCiAgICAgICAgICAg
:::ICAgICAgICAgIGZvciBjIGluIHZpZWphcyk6CiAgICAgICAgICAgICAgICBudWV2
:::YSA9IF9hX2pwZyhieXRlcyh2aWVqYXNbMF0pKSBvciBjYXJhdHVsYQogICAgICAg
:::ICAgICAgICAgaWYgbnVldmE6CiAgICAgICAgICAgICAgICAgICAgbVsnY292cidd
:::ID0gW01QNENvdmVyKG51ZXZhLCBNUDRDb3Zlci5GT1JNQVRfSlBFRyldCiAgICAg
:::ICAgICAgICAgICAgICAgbS5wb3AoJ1x4YTljb3ZyJywgTm9uZSkKICAgICAgICAg
:::ICAgICAgICAgICBwb3J0YWRhX2ZpbmFsID0gbnVldmEKICAgICAgICAgICAgZWxp
:::ZiBtLmdldCgnXHhhOWNvdnInKToKICAgICAgICAgICAgICAgIG1bJ2NvdnInXSA9
:::IHZpZWphcwogICAgICAgICAgICAgICAgbS5wb3AoJ1x4YTljb3ZyJywgTm9uZSkK
:::ICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBieXRlcyh2aWVqYXNbMF0p
:::CiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBwb3J0YWRhX2ZpbmFs
:::ID0gYnl0ZXModmllamFzWzBdKQogICAgICAgICAgICBtLnNhdmUoKQogICAgICAg
:::ICAgICAjIC0tIHYyLjE2OiBlbCBTaGVuanUgaWdub3JhIGxvcyBhdG9tb3MgaWxz
:::dCBkZWwgTTRBIChwcm9iYWRvCiAgICAgICAgICAgICMgICAgZW4gdjIuNyBjb24g
:::aWxzdCBjb3JyZWN0b3MgeSBlbiB2Mi44IGNvbiBmYXN0c3RhcnQpIHBlcm8KICAg
:::ICAgICAgICAgIyAgICBsZWUgZWwgSUQzIGRlIGxvcyBNUDMuIFNlIGd1YXJkYW4g
:::bG9zIGRhdG9zIEVYQUNUTyBpZ3VhbAogICAgICAgICAgICAjICAgIHF1ZSBlbiBl
:::bCBNUDM6IGVsIG1pc21vIHRhZyBJRDN2Mi40IChVVEYtMTYgY29uIEJPTSArCiAg
:::ICAgICAgICAgICMgICAgQVBJQyBKUEVHKSBkZW50cm8gZGUgdW5hIGNhamEgJ2Zy
:::ZWUnIGRlbGFudGUgZGVsIGFyY2hpdm8KICAgICAgICAgICAgIyAgICAoZnJlZSAt
:::PiBmdHlwIC0+IG1vb3YgLT4gbWRhdCksIGNvbiBsb3Mgb2Zmc2V0cwogICAgICAg
:::ICAgICAjICAgIHN0Y28vY282NCByZWFqdXN0YWRvcy4gVW4gSUQzIGNydWRvIGFu
:::dGVzIGRlIGZ0eXAgZGFiYQogICAgICAgICAgICAjICAgICJlcnJvciIgZW4gZWwg
:::ZmlybXdhcmU7IGxhIGNhamEgJ2ZyZWUnIGVzIDEwMCUgbGVnYWwgeQogICAgICAg
:::ICAgICAjICAgIGN1YWxxdWllciBwYXJzZXIgbGEgc2FsdGEuIFNpIGxhIHZhbGlk
:::YWNpb24gZmFsbGEsIGVsCiAgICAgICAgICAgICMgICAgYXJjaGl2byBxdWVkYSBz
:::b2xvIGNvbiBsb3MgYXRvbW9zIGlsc3Q6IG51bmNhIHNlIHJvbXBlLgogICAgICAg
:::ICAgICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICBibG9x
:::dWUgPSBfaWQzX2J5dGVzX2NvbW9fbXAzKHRpdHVsbywgYXJ0aXN0YSwgYWxidW0s
:::IGZlY2hhLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGR1ciwgdXJsLCBwb3J0YWRhX2ZpbmFsKQogICAgICAgICAgICBpZiBibG9xdWUg
:::YW5kIF9hbnRlcG9uZXJfaWQzX200YShwLCBibG9xdWUpIGFuZCBsb2c6CiAgICAg
:::ICAgICAgICAgICBsb2coJ0V0aXF1ZXRhcyBJRDMgKGxhcyBtaXNtYXMgZGVsIE1Q
:::MykgYcOxYWRpZGFzIGFsICcKICAgICAgICAgICAgICAgICAgICAnaW5pY2lvIGRl
:::bCBNNEEnLCAnZ3JpcycpCiAgICAgICAgZWxpZiBleHQgPT0gJy5tcDMnOgogICAg
:::ICAgICAgICAjIEZvcm1hdG8gRVhBQ1RPIGRlbCBNUDMgZGUgcmVmZXJlbmNpYSAo
:::U25hcHR1YmUsIGVzY3JpdG8gcG9yCiAgICAgICAgICAgICMgRkZtcGVnL0xhdmYp
:::IHF1ZSBlbCByZXByb2R1Y3RvciBkZWwgdXN1YXJpbyBTSSBtdWVzdHJhOgogICAg
:::ICAgICAgICAjICAgSUQzdjIuNC4wICsgVElUMi9UUEUxL1RBTEIvQVBJQyBlbiBl
:::bmNvZGluZz0xIChVVEYtMTYgY29uCiAgICAgICAgICAgICMgICBCT00pICsgQVBJ
:::QyhtaW1lICdpbWFnZS9qcGcnLCB0aXBvIDMgPSBDT1ZFUl9GUk9OVCwgZGVzYwog
:::ICAgICAgICAgICAjICAgJ2F0dGFjaGVkIHBpY3R1cmUnLCBKUEVHIHJlYWwpLiBF
:::bCBwYXNlIGFudGVyaW9yIGVzY3JpYmlhCiAgICAgICAgICAgICMgICBlbmNvZGlu
:::Zz0zIChVVEYtOCkgZGVudHJvIGRlIHVuIHRhZyB2Mi4zOiBmdWVyYSBkZQogICAg
:::ICAgICAgICAjICAgZXNwZWNpZmljYWNpb24sIHkgbG9zIHJlcHJvZHVjdG9yZXMg
:::YmFyYXRvcyBkZXNjYXJ0YWJhbgogICAgICAgICAgICAjICAgbGEgZXRpcXVldGEg
:::ZW50ZXJhIChuaSBhcnRpc3RhLCBuaSBhbGJ1bSwgbmkgcG9ydGFkYSkuCiAgICAg
:::ICAgICAgIGZyb20gbXV0YWdlbi5pZDMgaW1wb3J0IChBUElDLCBDT01NLCBJRDMs
:::IFRBTEIsIFREUkMsIFRJVDIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBUTEVOLCBUUEUxLCBUUEUyKQogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICB0YWdzID0gSUQzKHN0cihwKSkKICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHRhZ3MgPSBJRDMoKQogICAgICAg
:::ICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVElU
:::MicsIFtUSVQyKGVuY29kaW5nPTEsIHRleHQ9W3RpdHVsb10pXSkKICAgICAgICAg
:::ICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUx
:::JywgW1RQRTEoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICAg
:::ICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUyJywgW1RQRTIoZW5jb2Rpbmc9MSwgdGV4
:::dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAg
:::ICAgICB0YWdzLnNldGFsbCgnVEFMQicsIFtUQUxCKGVuY29kaW5nPTEsIHRleHQ9
:::W2FsYnVtXSldKQogICAgICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAg
:::IHRhZ3Muc2V0YWxsKCdURFJDJywgW1REUkMoZW5jb2Rpbmc9MSwgdGV4dD1bZmVj
:::aGFdKV0pCiAgICAgICAgICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAg
:::ICAgICAgICAgIGlmIGR1cjoKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgICAgICB0YWdzLnNldGFsbCgnVExFTicsIFtUTEVOKGVuY29kaW5nPTAs
:::IHRleHQ9WwogICAgICAgICAgICAgICAgICAgICAgICBzdHIoaW50KGZsb2F0KGR1
:::cikgKiAxMDAwKSldKV0pCiAgICAgICAgICAgICAgICBleGNlcHQgKFR5cGVFcnJv
:::ciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAg
:::ICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnQ09NTScs
:::IFtDT01NKGVuY29kaW5nPTEsIGxhbmc9J2VuZycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGRlc2M9JycsIHRleHQ9W3VybF0pXSkK
:::ICAgICAgICAgICAgIyBQb3J0YWRhOiBtaXNtYXMgY29uc3RhbnRlcyBkZWwgYXJj
:::aGl2byBkZSByZWZlcmVuY2lhLgogICAgICAgICAgICAjIEJ5dGVzOiBgY2FyYXR1
:::bGFgIG8sIHNpIEVtYmVkVGh1bWJuYWlsIHlhIGluY3J1c3RvIGFsZ28sCiAgICAg
:::ICAgICAgICMgbG9zIGRhdG9zIGRlbCBBUElDIGV4aXN0ZW50ZTsgc2llbXByZSBh
:::Y2FiYW1vcyBlbiBKUEVHLgogICAgICAgICAgICBkYXRvcyA9IGNhcmF0dWxhCiAg
:::ICAgICAgICAgIGlmIG5vdCBkYXRvczoKICAgICAgICAgICAgICAgIGFwaWNzID0g
:::dGFncy5nZXRhbGwoJ0FQSUMnKQogICAgICAgICAgICAgICAgaWYgYXBpY3M6CiAg
:::ICAgICAgICAgICAgICAgICAgZGF0b3MgPSBhcGljc1swXS5kYXRhCiAgICAgICAg
:::ICAgIGlmIGRhdG9zIGFuZCBub3QgX2VzX2pwZyhkYXRvcyk6CiAgICAgICAgICAg
:::ICAgICBkYXRvcyA9IF9hX2pwZyhkYXRvcykKICAgICAgICAgICAgaWYgZGF0b3M6
:::CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnQVBJQycsIFtBUElDKGVuY29k
:::aW5nPTEsIG1pbWU9J2ltYWdlL2pwZycsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHR5cGU9MywgZGVzYz0nYXR0YWNoZWQgcGljdHVy
:::ZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRh
:::dGE9ZGF0b3MpXSkKICAgICAgICAgICAgIyB2Mi40ICsgVVRGLTE2OiBsYSBtaXNt
:::YSBjb21iaW5hY2lvbiBkZWwgYXJjaGl2byBkZQogICAgICAgICAgICAjIHJlZmVy
:::ZW5jaWEgKElEM3YyLjQuMCBlc2NyaXRvIHBvciBMYXZmNjAuMy4xMDApLgogICAg
:::ICAgICAgICB0YWdzLnNhdmUoc3RyKHApLCB2Ml92ZXJzaW9uPTQpCiAgICAgICAg
:::ZWxpZiBleHQgPT0gJy53YXYnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4uaWQz
:::IGltcG9ydCAoQVBJQywgQ09NTSwgVERSQywgVElUMiwgVExFTiwgVFBFMSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIFRQRTIsIFRBTEIpCiAg
:::ICAgICAgICAgIGZyb20gbXV0YWdlbi53YXZlIGltcG9ydCBXQVZFCiAgICAgICAg
:::ICAgIHcgPSBXQVZFKHN0cihwKSkKICAgICAgICAgICAgaWYgdy50YWdzIGlzIE5v
:::bmU6CiAgICAgICAgICAgICAgICB3LmFkZF90YWdzKCkKICAgICAgICAgICAgIyBl
:::bmNvZGluZz0xIChVVEYtMTYpLCBtaXNtYSByZWdsYSBxdWUgZW4gTVAzOiBsb3MK
:::ICAgICAgICAgICAgIyByZXByb2R1Y3RvcmVzIGJhcmF0b3Mgbm8gcGFyc2VhbiBm
:::cmFtZXMgVVRGLTguCiAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAg
:::ICAgIHcudGFncy5zZXRhbGwoJ1RJVDInLCBbVElUMihlbmNvZGluZz0xLCB0ZXh0
:::PVt0aXR1bG9dKV0pCiAgICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAg
:::ICAgICB3LnRhZ3Muc2V0YWxsKCdUUEUxJywgW1RQRTEoZW5jb2Rpbmc9MSwgdGV4
:::dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RQ
:::RTInLCBbVFBFMihlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAg
:::ICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RB
:::TEInLCBbVEFMQihlbmNvZGluZz0xLCB0ZXh0PVthbGJ1bV0pXSkKICAgICAgICAg
:::ICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdURFJD
:::JywgW1REUkMoZW5jb2Rpbmc9MSwgdGV4dD1bZmVjaGFdKV0pCiAgICAgICAgICAg
:::IGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAgIGlmIGR1cjoK
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB3LnRhZ3Mu
:::c2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rpbmc9MCwgdGV4dD1bCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIHN0cihpbnQoZmxvYXQoZHVyKSAqIDEwMDApKV0pXSkK
:::ICAgICAgICAgICAgICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9yKToK
:::ICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGlmIHVybDoKICAg
:::ICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ0NPTU0nLCBbQ09NTShlbmNvZGlu
:::Zz0xLCBsYW5nPSdlbmcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGRlc2M9JycsIHRleHQ9W3VybF0pXSkKICAgICAgICAgICAg
:::IyB2Mi43OiBjYXJhdHVsYSBlbiBlbCBJRDMgZGVsIFdBViAobWlzbWFzIGNvbnN0
:::YW50ZXMgcXVlCiAgICAgICAgICAgICMgZWwgTVAzIGRlIHJlZmVyZW5jaWEpLCBw
:::YXJhIGxvcyByZXByb2R1Y3RvcmVzIHF1ZSBsZWVuCiAgICAgICAgICAgICMgZWwg
:::Y2h1bmsgJ2lkMyAnIGRlbnRybyBkZWwgUklGRi4KICAgICAgICAgICAgZGF0b3Mg
:::PSBjYXJhdHVsYQogICAgICAgICAgICBpZiBub3QgZGF0b3M6CiAgICAgICAgICAg
:::ICAgICBhcGljcyA9IHcudGFncy5nZXRhbGwoJ0FQSUMnKQogICAgICAgICAgICAg
:::ICAgaWYgYXBpY3M6CiAgICAgICAgICAgICAgICAgICAgZGF0b3MgPSBhcGljc1sw
:::XS5kYXRhCiAgICAgICAgICAgIGlmIGRhdG9zIGFuZCBub3QgX2VzX2pwZyhkYXRv
:::cyk6CiAgICAgICAgICAgICAgICBkYXRvcyA9IF9hX2pwZyhkYXRvcykKICAgICAg
:::ICAgICAgaWYgZGF0b3M6CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdB
:::UElDJywgW0FQSUMoZW5jb2Rpbmc9MSwgbWltZT0naW1hZ2UvanBnJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB0eXBlPTMsIGRl
:::c2M9J2F0dGFjaGVkIHBpY3R1cmUnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGRhdGE9ZGF0b3MpXSkKICAgICAgICAgICAgdy5z
:::YXZlKCkKICAgICAgICBlbGlmIGV4dCA9PSAnLmZsYWMnOgogICAgICAgICAgICBm
:::cm9tIG11dGFnZW4uZmxhYyBpbXBvcnQgRkxBQywgUGljdHVyZQogICAgICAgICAg
:::ICBmID0gRkxBQyhzdHIocCkpCiAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAg
:::ICAgICAgICAgIGZbJ3RpdGxlJ10gPSBbdGl0dWxvXQogICAgICAgICAgICBpZiBh
:::cnRpc3RhOgogICAgICAgICAgICAgICAgZlsnYXJ0aXN0J10gPSBbYXJ0aXN0YV0K
:::ICAgICAgICAgICAgICAgIGZbJ2FsYnVtYXJ0aXN0J10gPSBbYXJ0aXN0YV0KICAg
:::ICAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAgICAgICBmWydhbGJ1bSddID0g
:::W2FsYnVtXQogICAgICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIGZb
:::J2RhdGUnXSA9IFtmZWNoYV0KICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAg
:::ICAgICAgZlsnY29tbWVudCddID0gW3VybF0KICAgICAgICAgICAgaWYgbm90IGYu
:::cGljdHVyZXM6CiAgICAgICAgICAgICAgICBpZiBjYXJhdHVsYToKICAgICAgICAg
:::ICAgICAgICAgICBwaWMgPSBQaWN0dXJlKCkKICAgICAgICAgICAgICAgICAgICBw
:::aWMubWltZSwgcGljLnR5cGUsIHBpYy5kZXNjID0gJ2ltYWdlL2pwZWcnLCAzLCAn
:::Q292ZXInCiAgICAgICAgICAgICAgICAgICAgcGljLmRhdGEgPSBjYXJhdHVsYQog
:::ICAgICAgICAgICAgICAgICAgIGYuYWRkX3BpY3R1cmUocGljKQogICAgICAgICAg
:::ICBlbGlmIGFsbChwaS5taW1lICE9ICdpbWFnZS9qcGVnJyBmb3IgcGkgaW4gZi5w
:::aWN0dXJlcyk6CiAgICAgICAgICAgICAgICBudWV2YSA9IF9hX2pwZyhmLnBpY3R1
:::cmVzWzBdLmRhdGEpIG9yIGNhcmF0dWxhCiAgICAgICAgICAgICAgICBpZiBudWV2
:::YToKICAgICAgICAgICAgICAgICAgICBmb3IgdmllamEgaW4gbGlzdChmLnBpY3R1
:::cmVzKToKICAgICAgICAgICAgICAgICAgICAgICAgZi5yZW1vdmVfcGljdHVyZSh2
:::aWVqYSkKICAgICAgICAgICAgICAgICAgICBwaWMgPSBQaWN0dXJlKCkKICAgICAg
:::ICAgICAgICAgICAgICBwaWMubWltZSwgcGljLnR5cGUsIHBpYy5kZXNjID0gJ2lt
:::YWdlL2pwZWcnLCAzLCAnQ292ZXInCiAgICAgICAgICAgICAgICAgICAgcGljLmRh
:::dGEgPSBudWV2YQogICAgICAgICAgICAgICAgICAgIGYuYWRkX3BpY3R1cmUocGlj
:::KQogICAgICAgICAgICBmLnNhdmUoKQogICAgICAgIGVsaWYgZXh0ID09ICcud21h
:::JzoKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmFzZiBpbXBvcnQgQVNGLCBBU0ZC
:::eXRlQXJyYXlBdHRyaWJ1dGUKICAgICAgICAgICAgYSA9IEFTRihzdHIocCkpCiAg
:::ICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIGFbJ1RpdGxlJ10g
:::PSBbdGl0dWxvXQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICAg
:::ICAgYVsnQXV0aG9yJ10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgICAgIGFbJ1dN
:::L0FsYnVtQXJ0aXN0J10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgaWYgYWxidW06
:::CiAgICAgICAgICAgICAgICBhWydXTS9BbGJ1bVRpdGxlJ10gPSBbYWxidW1dCiAg
:::ICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgYVsnV00vWWVhcidd
:::ID0gW2ZlY2hhXQogICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICBh
:::WydEZXNjcmlwdGlvbiddID0gW3VybF0KICAgICAgICAgICAgICAgIGFbJ1dNL0F1
:::dGhvclVSTCddID0gW3VybF0KICAgICAgICAgICAgaWYgY2FyYXR1bGE6CiAgICAg
:::ICAgICAgICAgICBhWydXTS9QaWN0dXJlJ10gPSBbQVNGQnl0ZUFycmF5QXR0cmli
:::dXRlKAogICAgICAgICAgICAgICAgICAgIF93bV9waWN0dXJlKGNhcmF0dWxhLCB0
:::aXR1bG8gb3IgJ0NvdmVyJykpXQogICAgICAgICAgICBhLnNhdmUoKQogICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgIHJldHVybgogICAgICAgIGlmIGxvZzoKICAgICAg
:::ICAgICAgZXh0cmEgPSAnIMK3IGNhcsOhdHVsYSBKUEVHJyBpZiBjYXJhdHVsYSBl
:::bHNlICcnCiAgICAgICAgICAgIGxvZygnRXRpcXVldGFzIGVzY3JpdGFzOiBhcnRp
:::c3RhIMKrJXPCuyDCtyDDoWxidW0gwqslc8K7JXMnCiAgICAgICAgICAgICAgICAl
:::IChhcnRpc3RhIG9yICfigJQnLCBhbGJ1bSBvciAn4oCUJywgZXh0cmEpLCAnZ3Jp
:::cycpCiAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgIyBsYXMgZXRp
:::cXVldGFzIG5vIHNvbiBjcml0aWNhczogbnVuY2EgZGViZW4gcm9tcGVyIGxhIGRl
:::c2NhcmdhCiAgICAgICAgaWYgbG9nOgogICAgICAgICAgICBsb2coJ05vIHNlIHB1
:::ZGllcm9uIGVzY3JpYmlyIHRvZGFzIGxhcyBldGlxdWV0YXM6ICVzJyAlIGUsCiAg
:::ICAgICAgICAgICAgICAnYXZpc28nKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBkZXNj
:::YXJnYXMKZGVmIGRlc2Nhcmdhcl9hdWRpbyh1cmwsIG5vbWJyZV9mbXQsIGNhbGlk
:::YWQsIGRlc3Rpbm8sIGVtYmViZXIsIGNvbGEpOgogICAgIiIiQUFDICgubTRhKSAv
:::IE1QMyAvIEZMQUMgLyBXQVYgdsOtYSBwb3N0cHJvY2VzYWRvcmVzIGRlIHl0LWRs
:::cC4KICAgIAogICAgdjIuMTc6IFNlbGVjY2nDs24gZXN0cmljdGEgZGUgY2FsaWRh
:::ZC4gU2UgaW50ZW50YSBkZXNjYXJnYXIgY29uIGVsIGJpdHJhdGUKICAgIGV4YWN0
:::byBwZWRpZG8gKGJlc3RhdWRpb1thYnI+PVhdKSwgY29uIGZhbGxiYWNrIHByb2dy
:::ZXNpdm8gc2kgbm8gZXN0w6EKICAgIGRpc3BvbmlibGUsIHkgdmVyaWZpY2FjacOz
:::biBmaW5hbCBjb24gZmZwcm9iZSBwYXJhIGdhcmFudGl6YXIgbGEgY2FsaWRhZC4K
:::ICAgIAogICAgeXQtZGxwIFNPTE8gYmFqYSwgY29udmllcnRlIHkgZXNjcmliZSBs
:::b3MgbWV0YWRhdG9zIGRlIHRleHRvCiAgICAoRkZtcGVnTWV0YWRhdGEpLiBMYSBj
:::YXLDoXR1bGEgTk8gbGEgaW5jcnVzdGEgRW1iZWRUaHVtYm5haWw6IGRlc2RlCiAg
:::ICB2Mi43IGxhIGVzY3JpYmUgYXBsaWNhcl90YWdzIGNvbiBtdXRhZ2VuIChjb3Zy
:::IGVuIG00YSwgQVBJQyBlbgogICAgbXAzL3dhdiwgUGljdHVyZSBlbiBmbGFjKSwg
:::c2llbXByZSBlbiBKUEVHIHkgY29uIGxhIGVzdHJ1Y3R1cmEKICAgIGV4YWN0YSBx
:::dWUgbGVlbiBsb3MgcmVwcm9kdWN0b3Jlcy4gQXPDrSBlbCByZXN1bHRhZG8gbm8g
:::ZGVwZW5kZSBkZQogICAgbG9zIG3DqXRvZG9zIGludGVybm9zIGRlIEVtYmVkVGh1
:::bWJuYWlsLCBxdWUgY2FtYmlhbiBlbnRyZQogICAgdmVyc2lvbmVzIGRlIHl0LWRs
:::cCAoYW50ZXMgY29udmVydMOtYSBsYSBwb3J0YWRhIGEgUE5HLCB5IHN1CiAgICBt
:::w6l0b2RvIGZmbXBlZyBhZGp1bnRhIGxhIGltYWdlbiBjb21vIHN0cmVhbSBkZSB2
:::w61kZW8pLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29s
:::YS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBmbXQgPSBGT1JNQVRPU1tub21icmVf
:::Zm10XQogICAgY2FycGV0YSA9IGRlc3Rpbm8gICAgICAgICAgIyB2Mi4zOiBzaW4g
:::c3ViY2FycGV0YXMgcG9yIGZvcm1hdG8KICAgIGNhcnBldGEubWtkaXIocGFyZW50
:::cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgY29kZWMgPSBmbXRbJ2V4dCddCiAg
:::ICBjb25fcG9ydGFkYSA9IGVtYmViZXIgYW5kIG5vbWJyZV9mbXQgaW4gKCdBQUMn
:::LCAnTVAzJywgJ0ZMQUMnLCAnV0FWJykKICAgIGNvbl90YWdzID0gZW1iZWJlcgog
:::ICAgCiAgICAjIFBhcnNlYXIgY2FsaWRhZCAoZWo6ICIxMjhrIiAtPiAxMjgpCiAg
:::ICBjYWxpZGFkX2ticHMgPSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihj
:::YWxpZGFkKSkpIGlmIGNhbGlkYWQgYW5kIGNhbGlkYWQgIT0gJzAnIGVsc2UgMAog
:::ICAgCiAgICAjIFBhcmEgZm9ybWF0b3Mgc2luIHDDqXJkaWRhLCB1c2FyIHNlbGVj
:::dG9yIHNpbXBsZQogICAgaWYgbm9tYnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FWJykg
:::b3IgY2FsaWRhZF9rYnBzID09IDA6CiAgICAgICAgIyBTaW4gcMOpcmRpZGE6IHNl
:::bGVjdG9yIHNpbXBsZSwgbm8gaGF5IHJlaW50ZW50b3MgZGUgY2FsaWRhZAogICAg
:::ICAgIG1heF9pbnRlbnRvcyA9IDEKICAgIGVsc2U6CiAgICAgICAgbWF4X2ludGVu
:::dG9zID0gMwogICAgCiAgICBwcHMgPSBbXQogICAgaWYgY29uX3BvcnRhZGE6CiAg
:::ICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdUaHVtYm5haWxzQ29udmVy
:::dG9yJywgJ2Zvcm1hdCc6ICdqcGcnLAogICAgICAgICAgICAgICAgICAgICd3aGVu
:::JzogJ2JlZm9yZV9kbCd9KQogICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdF
:::eHRyYWN0QXVkaW8nLCAncHJlZmVycmVkY29kZWMnOiBjb2RlYywKICAgICAgICAg
:::ICAgICAgICdwcmVmZXJyZWRxdWFsaXR5JzogY2FsaWRhZCBvciAnMCd9KQogICAg
:::aWYgY29uX3RhZ3M6CiAgICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdN
:::ZXRhZGF0YScsICdhZGRfbWV0YWRhdGEnOiBUcnVlfSkKICAgICMgdjIuNzogU0lO
:::IEVtYmVkVGh1bWJuYWlsLiBMYSBtaW5pYXR1cmEgKGRlamFkYSBlbiAuanBnIGp1
:::bnRvIGFsCiAgICAjIGFyY2hpdm8gcG9yIHdyaXRldGh1bWJuYWlsICsgQ29udmVy
:::dG9yKSBsYSBpbmNydXN0YSBhcGxpY2FyX3RhZ3MKICAgICMgY29uIG11dGFnZW46
:::IGVzdHJ1Y3R1cmEgZ2FyYW50aXphZGEgZW4gdG9kb3MgbG9zIGZvcm1hdG9zIHkg
:::c2luCiAgICAjIGRlcGVuZGVyIGRlIGxvcyBtw6l0b2RvcyBpbnRlcm5vcyBkZSB5
:::dC1kbHAuCiAgICAKICAgICMgSW50ZW50YXIgZGVzY2FyZ2EgY29uIHNlbGVjY2nD
:::s24gZXN0cmljdGEKICAgIGZvciBpbnRlbnRvIGluIHJhbmdlKG1heF9pbnRlbnRv
:::cyk6CiAgICAgICAgIyBTZWxlY3RvciBwcm9ncmVzaXZvIHNlZ8O6biBlbCBpbnRl
:::bnRvIChzb2xvIHBhcmEgZm9ybWF0b3MgY29uIGJpdHJhdGUpCiAgICAgICAgaWYg
:::bm9tYnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FWJykgb3IgY2FsaWRhZF9rYnBzID09
:::IDA6CiAgICAgICAgICAgIHNlbGVjdG9yID0gJ2Jlc3RhdWRpby9iZXN0JwogICAg
:::ICAgIGVsc2U6CiAgICAgICAgICAgIHNlbGVjdG9yID0gX3NlbGVjdG9yX2Zvcm1h
:::dG9fZXN0cmljdG8obm9tYnJlX2ZtdCwgY2FsaWRhZF9rYnBzLCBlc193bWE9RmFs
:::c2UsIGludGVudG89aW50ZW50bykKICAgICAgICAKICAgICAgICBvID0gb3B0c19i
:::YXNlKGNhcnBldGEsIGNvbGEpCiAgICAgICAgb1snZm9ybWF0J10gPSBzZWxlY3Rv
:::cgogICAgICAgIG9bJ3Bvc3Rwcm9jZXNzb3JzJ10gPSBwcHMKICAgICAgICBvWyd3
:::cml0ZXRodW1ibmFpbCddID0gY29uX3BvcnRhZGEKICAgICAgICAKICAgICAgICBp
:::ZiBpbnRlbnRvID4gMDoKICAgICAgICAgICAgbG9nKGYn4oa7IFJlaW50ZW50YW5k
:::byBkZXNjYXJnYSAoaW50ZW50byB7aW50ZW50byArIDF9L3ttYXhfaW50ZW50b3N9
:::KS4uLicsICdhdmlzbycpCiAgICAgICAgdHJ5OgogICAgICAgICAgICB3aXRoIFlU
:::X0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgaW5mbyA9
:::IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1UcnVlKQogICAgICAgICAg
:::ICBhcmNoaXZvID0gYXJjaGl2b19maW5hbChpbmZvLCBjYXJwZXRhLCBjb2RlYykK
:::ICAgICAgICAgICAgY2FyYXR1bGEgPSBfbWluaWF0dXJhX2J5dGVzKGNhcnBldGEs
:::IGFyY2hpdm8pCiAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIGNvbl9wb3J0YWRh
:::OgogICAgICAgICAgICAgICAgbGltcGlhcl9taW5pYXR1cmFzKGNhcnBldGEsIGFy
:::Y2hpdm8pCiAgICAgICAgICAgIGlmIGFyY2hpdm86CiAgICAgICAgICAgICAgICBh
:::cGxpY2FyX3RhZ3MoaW5mbywgYXJjaGl2bywgbG9nLCBjYXJhdHVsYSkKICAgICAg
:::ICAgICAgCiAgICAgICAgICAgICMgVmVyaWZpY2FyIGNhbGlkYWQgcmVhbCBzaSBl
:::cyBmb3JtYXRvIGNvbiBiaXRyYXRlCiAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5k
:::IG5vbWJyZV9mbXQgaW4gKCdBQUMnLCAnTVAzJykgYW5kIGNhbGlkYWRfa2JwcyA+
:::IDA6CiAgICAgICAgICAgICAgICBvaywgYml0cmF0ZV9yZWFsID0gX3ZlcmlmaWNh
:::cl9jYWxpZGFkX2Rlc2NhcmdhZGEoYXJjaGl2bywgY2FsaWRhZF9rYnBzLCBjb2xh
:::KQogICAgICAgICAgICAgICAgaWYgb2s6CiAgICAgICAgICAgICAgICAgICAgbG9n
:::KGYn4pyUIENhbGlkYWQgdmVyaWZpY2FkYToge2JpdHJhdGVfcmVhbH0ga2JwcyAo
:::cGVkaWRvOiB7Y2FsaWRhZF9rYnBzfWspJywgJ29rJykKICAgICAgICAgICAgICAg
:::ICAgICByZXR1cm4gaW5mbywgYXJjaGl2bwogICAgICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgICAgICBsb2coZifimqAgQ2FsaWRhZCBpbmZlcmlvcjog
:::e2JpdHJhdGVfcmVhbH0ga2JwcyB2cyB7Y2FsaWRhZF9rYnBzfWsgcGVkaWRvcycs
:::ICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgIyBFbGltaW5hciBhcmNoaXZv
:::IGRlIGJhamEgY2FsaWRhZCBwYXJhIHJlaW50ZW50YXIKICAgICAgICAgICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIGlmIGFyY2hpdm8uZXhp
:::c3RzKCk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBhcmNoaXZvLnVubGlu
:::aygpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICAgICAgICAgIGNvbnRp
:::bnVlICAjIFJlaW50ZW50YXIgY29uIHNlbGVjdG9yIG3DoXMgcGVybWlzaXZvCiAg
:::ICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICByZXR1cm4gaW5mbywgYXJj
:::aGl2bwogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAg
:::aWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSkgb3IgX2VzX3Jlc3RyaWNjaW9uX2Vk
:::YWQoc3RyKGUpKToKICAgICAgICAgICAgICAgIHJhaXNlICAjIEVzdG9zIGVycm9y
:::ZXMgbG9zIG1hbmVqYSBsYSBlc2NhbGVyYSBzdXBlcmlvcgogICAgICAgICAgICBp
:::ZiBpbnRlbnRvID09IG1heF9pbnRlbnRvcyAtIDE6CiAgICAgICAgICAgICAgICBy
:::YWlzZQogICAgICAgICAgICBsb2coZidJbnRlbnRvIHtpbnRlbnRvICsgMX0gZmFs
:::bMOzOiB7c3RyKGUpWzoxMDBdfScsICdhdmlzbycpCiAgICAKICAgICMgU2kgbGxl
:::Z2Ftb3MgYXF1w60sIGZhbGzDsyB0cmFzIHRvZG9zIGxvcyBpbnRlbnRvcwogICAg
:::cmFpc2UgUnVudGltZUVycm9yKGYnTm8gc2UgcHVkbyBjb25zZWd1aXIgbGEgY2Fs
:::aWRhZCB7Y2FsaWRhZF9rYnBzfWsgdHJhcyB7bWF4X2ludGVudG9zfSBpbnRlbnRv
:::cycpCgoKZGVmIGRlc2Nhcmdhcl93bWEodXJsLCBjYWxpZGFkLCBkZXN0aW5vLCBl
:::bWJlYmVyLCBjb2xhKToKICAgICIiIldNQSA5Ni8xMjgga2JwczogeXQtZGxwIG5v
:::IHNvcG9ydGEgd21hLCBhc8OtIHF1ZSBzZSBiYWphIGEgV0FWIChjb24KICAgIGV0
:::aXF1ZXRhcykgeSBsdWVnbyBGRm1wZWcgcmVjb2RpZmljYSBhIHdtYXYyIGRlbnRy
:::byBkZWwgLndtYSBmaW5hbC4KICAgIExhIGNhcsOhdHVsYSAoV00vUGljdHVyZSwg
:::ZW4gSlBFRykgeSBsYSBVUkwgKFdNL0F1dGhvclVSTCkgc2UKICAgIGluY3J1c3Rh
:::biBjb24gbXV0YWdlbiwgY29tbyBlbiBlbCBzY3JpcHQgYW50aWd1by4KICAgIAog
:::ICAgdjIuMTc6IFNlbGVjY2nDs24gZXN0cmljdGEgZGUgY2FsaWRhZCBlbiBsYSBk
:::ZXNjYXJnYSBpbmljaWFsIChXQVYpCiAgICB5IHZlcmlmaWNhY2nDs24gZGVsIFdN
:::QSBmaW5hbC4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNv
:::bGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgY2FycGV0YSA9IGRlc3Rpbm8gICAg
:::ICAgICAgIyB2Mi4zOiBzaW4gc3ViY2FycGV0YXMgcG9yIGZvcm1hdG8KICAgIHRt
:::cCA9IGNhcnBldGEgLyAnX3RtcCcKICAgIHNodXRpbC5ybXRyZWUodG1wLCBpZ25v
:::cmVfZXJyb3JzPVRydWUpCiAgICB0bXAubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgCiAgICAjIFBhcnNlYXIgY2FsaWRhZCAoZWo6ICIxMjhr
:::IiAtPiAxMjgpCiAgICBjYWxpZGFkX2ticHMgPSBpbnQocmUuc3ViKHInW14wLTld
:::JywgJycsIHN0cihjYWxpZGFkKSkpIGlmIGNhbGlkYWQgZWxzZSAwCiAgICAKICAg
:::IHBwcyA9IFt7J2tleSc6ICdGRm1wZWdFeHRyYWN0QXVkaW8nLCAncHJlZmVycmVk
:::Y29kZWMnOiAnd2F2JywKICAgICAgICAgICAgJ3ByZWZlcnJlZHF1YWxpdHknOiAn
:::MCd9XQogICAgaWYgZW1iZWJlcjoKICAgICAgICBwcHMuaW5zZXJ0KDAsIHsna2V5
:::JzogJ0ZGbXBlZ1RodW1ibmFpbHNDb252ZXJ0b3InLAogICAgICAgICAgICAgICAg
:::ICAgICAgICdmb3JtYXQnOiAnanBnJywgJ3doZW4nOiAnYmVmb3JlX2RsJ30pCiAg
:::ICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdNZXRhZGF0YScsICdhZGRf
:::bWV0YWRhdGEnOiBUcnVlfSkKICAgIAogICAgIyBJbnRlbnRhciBkZXNjYXJnYSBj
:::b24gc2VsZWNjacOzbiBlc3RyaWN0YSAobcOheCAzIGludGVudG9zKQogICAgbWF4
:::X2ludGVudG9zID0gMyBpZiBjYWxpZGFkX2ticHMgPiAwIGVsc2UgMQogICAgaW5m
:::byA9IE5vbmUKICAgIHdhdiA9IE5vbmUKICAgIGZvciBpbnRlbnRvIGluIHJhbmdl
:::KG1heF9pbnRlbnRvcyk6CiAgICAgICAgIyBTZWxlY3RvciBwcm9ncmVzaXZvIHNl
:::Z8O6biBlbCBpbnRlbnRvIChwYXJhIFdBViBpbmljaWFsKQogICAgICAgIHNlbGVj
:::dG9yID0gX3NlbGVjdG9yX2Zvcm1hdG9fZXN0cmljdG8oJ1dNQScsIGNhbGlkYWRf
:::a2JwcywgZXNfd21hPVRydWUsIGludGVudG89aW50ZW50bykKICAgICAgICAKICAg
:::ICAgICBvID0gb3B0c19iYXNlKHRtcCwgY29sYSkKICAgICAgICBvWydmb3JtYXQn
:::XSA9IHNlbGVjdG9yCiAgICAgICAgb1sncG9zdHByb2Nlc3NvcnMnXSA9IHBwcwog
:::ICAgICAgIG9bJ3dyaXRldGh1bWJuYWlsJ10gPSBlbWJlYmVyCiAgICAgICAgCiAg
:::ICAgICAgaWYgaW50ZW50byA+IDA6CiAgICAgICAgICAgIGxvZyhmJ+KGuyBSZWlu
:::dGVudGFuZG8gZGVzY2FyZ2EgV0FWIChpbnRlbnRvIHtpbnRlbnRvICsgMX0ve21h
:::eF9pbnRlbnRvc30pLi4uJywgJ2F2aXNvJykKICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAg
:::ICAgICBpbmZvID0geWRsLmV4dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPVRydWUp
:::CiAgICAgICAgICAgIHdhdiA9IGFyY2hpdm9fZmluYWwoaW5mbywgdG1wLCAnd2F2
:::JykKICAgICAgICAgICAgaWYgd2F2OgogICAgICAgICAgICAgICAgYnJlYWsKICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgIGlmIF9lc19i
:::bG9xdWVvX2JvdChzdHIoZSkpIG9yIF9lc19yZXN0cmljY2lvbl9lZGFkKHN0cihl
:::KSk6CiAgICAgICAgICAgICAgICByYWlzZQogICAgICAgICAgICBpZiBpbnRlbnRv
:::ID09IG1heF9pbnRlbnRvcyAtIDE6CiAgICAgICAgICAgICAgICByYWlzZQogICAg
:::ICAgICAgICBsb2coZidJbnRlbnRvIHtpbnRlbnRvICsgMX0gZmFsbMOzOiB7c3Ry
:::KGUpWzoxMDBdfScsICdhdmlzbycpCiAgICAKICAgIGlmIG5vdCB3YXY6CiAgICAg
:::ICAgcmFpc2UgUnVudGltZUVycm9yKCdObyBzZSBlbmNvbnRyw7MgZWwgV0FWIGlu
:::dGVybWVkaW8uJykKICAgIAogICAgbWV0YSA9IFtdCiAgICBpZiBlbWJlYmVyOgog
:::ICAgICAgIGFydGlzdGEgPSAoaW5mby5nZXQoJ2FydGlzdCcpIG9yIGluZm8uZ2V0
:::KCd1cGxvYWRlcicpCiAgICAgICAgICAgICAgICAgICBvciBpbmZvLmdldCgnY2hh
:::bm5lbCcpIG9yICcnKQogICAgICAgIGlmIGluZm8uZ2V0KCd0aXRsZScpOgogICAg
:::ICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ3RpdGxlPScgKyBzdHIoaW5m
:::b1sndGl0bGUnXSldCiAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgbWV0
:::YSArPSBbJy1tZXRhZGF0YScsICdhcnRpc3Q9JyArIHN0cihhcnRpc3RhKV0KICAg
:::IHdtYSA9IGNhcnBldGEgLyAobGltcGlhcl9ub21icmUoaW5mby5nZXQoJ3RpdGxl
:::Jykgb3IgJ2F1ZGlvJykgKyAnLndtYScpCiAgICBjbWQgPSBbc3RyKEZGTVBFRyks
:::ICcteScsICctaScsIHN0cih3YXYpLCAnLXZuJywKICAgICAgICAgICAnLWM6YScs
:::ICd3bWF2MicsICctYjphJywgZid7Y2FsaWRhZH1rJ10gKyBtZXRhICsgW3N0cih3
:::bWEpXQogICAgb2sgPSBjb252ZXJ0aXJfZmZtcGVnKAogICAgICAgIGNtZCwgZidD
:::b252aXJ0aWVuZG8gYSBXTUEgKHdtYXYyIMK3IHtjYWxpZGFkfSBrYnBzKScsIGNv
:::bGEpCiAgICBpZiBub3Qgb2s6CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9yKCdG
:::Rm1wZWcgbm8gcHVkbyBjcmVhciBlbCBhcmNoaXZvIFdNQS4nKQogICAgCiAgICAj
:::IFZlcmlmaWNhciBjYWxpZGFkIGRlbCBXTUEgZmluYWwKICAgIGlmIGNhbGlkYWRf
:::a2JwcyA+IDA6CiAgICAgICAgb2tfY2FsaWRhZCwgYml0cmF0ZV9yZWFsID0gX3Zl
:::cmlmaWNhcl9jYWxpZGFkX2Rlc2NhcmdhZGEod21hLCBjYWxpZGFkX2ticHMsIGNv
:::bGEpCiAgICAgICAgaWYgb2tfY2FsaWRhZDoKICAgICAgICAgICAgbG9nKGYn4pyU
:::IENhbGlkYWQgV01BIHZlcmlmaWNhZGE6IHtiaXRyYXRlX3JlYWx9IGticHMgKHBl
:::ZGlkbzoge2NhbGlkYWRfa2Jwc31rKScsICdvaycpCiAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgbG9nKGYn4pqgIENhbGlkYWQgV01BIGluZmVyaW9yOiB7Yml0cmF0
:::ZV9yZWFsfSBrYnBzIHZzIHtjYWxpZGFkX2ticHN9ayBwZWRpZG9zJywgJ2F2aXNv
:::JykKICAgIAogICAgY2FyYXR1bGEgPSBOb25lCiAgICBpZiBlbWJlYmVyOgogICAg
:::ICAgIGpwZ3MgPSBzb3J0ZWQodG1wLmdsb2IoJyouanBnJyksCiAgICAgICAgICAg
:::ICAgICAgICAgICBrZXk9bGFtYmRhIHE6IHEuc3RhdCgpLnN0X210aW1lLCByZXZl
:::cnNlPVRydWUpCiAgICAgICAgaWYganBnczoKICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgY2FyYXR1bGEgPSBqcGdzWzBdLnJlYWRfYnl0ZXMoKQogICAg
:::ICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIGNhcmF0dWxh
:::ID0gTm9uZQogICAgYXBsaWNhcl90YWdzKGluZm8sIHdtYSwgbG9nLCBjYXJhdHVs
:::YSkKICAgIHNodXRpbC5ybXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAg
:::ICByZXR1cm4gaW5mbywgd21hCgoKZGVmIG1ldGFfcmlmZl9pbmZvKGluZm8pOgog
:::ICAgIiIidjIuNzogYXJndW1lbnRvcyAtbWV0YWRhdGEgcGFyYSBsb3MgdGFncyBS
:::SUZGIElORk8gZGVsIEFWSS4KCiAgICBGRm1wZWcgbG9zIG1hcGVhIGEgSU5BTSAo
:::dGl0dWxvKSwgSUFSVCAoYXJ0aXN0YSksIElQUkQgKGFsYnVtKSwKICAgIElDUkQg
:::KGZlY2hhKSBlIElDTVQgKGNvbWVudGFyaW8pIGRlbnRybyBkZWwgY2h1bmsgTElT
:::VC9JTkZPIGRlbAogICAgUklGRiwgcXVlIGVzIGRvbmRlIGxvcyByZXByb2R1Y3Rv
:::cmVzIGJ1c2NhbiBsb3MgZGF0b3MgZGUgdW4gQVZJLiIiIgogICAgdGl0dWxvID0g
:::c3RyKGluZm8uZ2V0KCd0cmFjaycpIG9yIGluZm8uZ2V0KCd0aXRsZScpIG9yICcn
:::KS5zdHJpcCgpCiAgICBhcnRpc3RhID0gX2FydGlzdGFfbGltcGlvKGluZm8pCiAg
:::ICBhbGJ1bSA9IF9hbGJ1bV9kZShpbmZvKQogICAgZmVjaGEgPSBzdHIoaW5mby5n
:::ZXQoJ3JlbGVhc2VfeWVhcicpIG9yICcnKQogICAgaWYgbm90IGZlY2hhOgogICAg
:::ICAgIGZlY2hhID0gc3RyKGluZm8uZ2V0KCd1cGxvYWRfZGF0ZScpIG9yICcnKVs6
:::NF0KICAgIHVybCA9IHN0cihpbmZvLmdldCgnd2VicGFnZV91cmwnKSBvciAnJyku
:::c3RyaXAoKQogICAgbWV0YSA9IFtdCiAgICBpZiB0aXR1bG86CiAgICAgICAgbWV0
:::YSArPSBbJy1tZXRhZGF0YScsICd0aXRsZT0nICsgdGl0dWxvXQogICAgaWYgYXJ0
:::aXN0YToKICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2FydGlzdD0nICsg
:::YXJ0aXN0YV0KICAgIGlmIGFsYnVtOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRh
:::dGEnLCAnYWxidW09JyArIGFsYnVtXQogICAgaWYgZmVjaGE6CiAgICAgICAgbWV0
:::YSArPSBbJy1tZXRhZGF0YScsICdkYXRlPScgKyBmZWNoYV0KICAgIGlmIHVybDoK
:::ICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2NvbW1lbnQ9JyArIHVybF0K
:::ICAgIHJldHVybiBtZXRhCgoKIyBQYXLDoW1ldHJvcyBvZmljaWFsZXMgZGVsIHJl
:::cG8gZmRkNHMvcG9ydGFibGVfbXAzX3BsYXllcl92aWRlb19jb252ZXJ0ZXJfdG9v
:::bHMKIyAodmlkZW8yc2hlbmp1MTguc2gpOiBNSlBFRyAxNiBmcHMgKyBQQ00gMjIw
:::NTAgSHosIHJvdGFkb3MgcGFyYSBsYSBwYW50YWxsYQojIHZlcnRpY2FsIGRlIDEy
:::OHgxNjAgZGVsIHJlcHJvZHVjdG9yIHNoZWlqdSBkZSAxLjggcHVsZ2FkYXMuClZG
:::X1NIRUlKVSA9ICdzY2FsZT0tMjoxMjgsIGNyb3A9MTYwOjEyOCwgdHJhbnNwb3Nl
:::PTIsIHZmbGlwJwojIFZhcmlhbnRlIGEgcHJ1ZWJhIGRlIGJhbGFzIHBhcmEgdmlk
:::ZW9zIGN1YWRyYWRvcy92ZXJ0aWNhbGVzIChTaG9ydHMpLAojIGRvbmRlIGVsIHJl
:::Y29ydGUgMTYwOjEyOCBvcmlnaW5hbCBzZXLDrWEgaW1wb3NpYmxlOgpWRl9TRUdV
:::Uk8gPSAoJ3NjYWxlPTE2MDoxMjg6Zm9yY2Vfb3JpZ2luYWxfYXNwZWN0X3JhdGlv
:::PWRlY3JlYXNlLCcKICAgICAgICAgICAgICdwYWQ9MTYwOjEyODoob3ctaXcpLzI6
:::KG9oLWloKS8yLHRyYW5zcG9zZT0yLHZmbGlwJykKCgpkZWYgZGVzY2FyZ2FyX2F2
:::aSh1cmwsIGRlc3Rpbm8sIGNvbGEpOgogICAgIiIiVmlkZW8gQVZJIHBhcmEgZWwg
:::cmVwcm9kdWN0b3Igc2hlaWp1IDEuOCIgMTI4eDE2MC4iIiIKICAgIGRlZiBsb2co
:::bSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgog
:::ICAgY2FycGV0YSA9IGRlc3Rpbm8gICAgICAgICAgIyB2Mi4zOiBzaW4gc3ViY2Fy
:::cGV0YXMgcG9yIGZvcm1hdG8KICAgIHRtcCA9IGNhcnBldGEgLyAnX3RtcCcKICAg
:::IHNodXRpbC5ybXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICB0bXAu
:::bWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgbyA9IG9wdHNf
:::YmFzZSh0bXAsIGNvbGEpCiAgICAjIFBhcmEgdW5hIHBhbnRhbGxhIGRlIDEyOHgx
:::NjAgYmFzdGEgY29uIDQ4MHA6IGFob3JyYSBtdWNoYSBkZXNjYXJnYS4KICAgIG9b
:::J2Zvcm1hdCddID0gKCdiZXN0W2hlaWdodDw9NDgwXVtleHQ9bXA0XS9iZXN0W2hl
:::aWdodDw9NDgwXS8nCiAgICAgICAgICAgICAgICAgICAnYnYqW2hlaWdodDw9NDgw
:::XStiYS9iJykKICAgIG9bJ21lcmdlX291dHB1dF9mb3JtYXQnXSA9ICdtcDQnCiAg
:::ICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgIGluZm8g
:::PSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxvYWQ9VHJ1ZSkKICAgIG9yaWdl
:::biA9IGFyY2hpdm9fZmluYWwoaW5mbywgdG1wLCAnbXA0JykKICAgIGlmIG5vdCBv
:::cmlnZW46CiAgICAgICAgb3JpZ2VuID0gKGFyY2hpdm9fZmluYWwoaW5mbywgdG1w
:::LCAnbWt2JykKICAgICAgICAgICAgICAgICAgb3IgYXJjaGl2b19maW5hbChpbmZv
:::LCB0bXAsICd3ZWJtJykpCiAgICBpZiBub3Qgb3JpZ2VuOgogICAgICAgIHJhaXNl
:::IFJ1bnRpbWVFcnJvcignTm8gc2UgZW5jb250csOzIGVsIHZpZGVvIGRlc2Nhcmdh
:::ZG8uJykKICAgIGF2aSA9IGNhcnBldGEgLyAobGltcGlhcl9ub21icmUoaW5mby5n
:::ZXQoJ3RpdGxlJykgb3IgJ3ZpZGVvJykgKyAnLmF2aScpCiAgICAjIHYyLjc6IGV0
:::aXF1ZXRhcyBSSUZGIElORk8gZGVudHJvIGRlbCBBVkkgKHZlciBtZXRhX3JpZmZf
:::aW5mbykKICAgICMgcGFyYSBxdWUgZWwgdmlkZW8gdGFtYmllbiBtdWVzdHJlIHRp
:::dHVsbyB5IGFydGlzdGEgZG9uZGUgZWwKICAgICMgcmVwcm9kdWN0b3Igc2VwYSBs
:::ZWVybGFzLgogICAgbWV0YSA9IG1ldGFfcmlmZl9pbmZvKGluZm8pCiAgICBiYXNl
:::ID0gW3N0cihGRk1QRUcpLCAnLXknLCAnLWknLCBzdHIob3JpZ2VuKSwgJy1yJywg
:::JzE2JywKICAgICAgICAgICAgJy1hY29kZWMnLCAncGNtX3MxNmxlJywgJy1hYycs
:::ICcyJywgJy1hcicsICcyMjA1MCcsCiAgICAgICAgICAgICctcGl4X2ZtdCcsICd5
:::dXZqNDIwcCcsICctYzp2JywgJ21qcGVnJywgJy1xOnYnLCAnMiddICsgbWV0YQog
:::ICAgb2sgPSBjb252ZXJ0aXJfZmZtcGVnKGJhc2UgKyBbJy12ZicsIFZGX1NIRUlK
:::VSwgc3RyKGF2aSldLAogICAgICAgICAgICAgICAgICAgICAgICAgICdDb252aXJ0
:::aWVuZG8gYSBBVkkgMTI4eDE2MCAoc2hlaWp1IDEuOCIpJywgY29sYSkKICAgIGlm
:::IG5vdCBvazoKICAgICAgICBsb2coJ1ZpZGVvIGNvbiBwcm9wb3JjacOzbiBubyBl
:::c3TDoW5kYXI7ICcKICAgICAgICAgICAgJ3JlaW50ZW50YW5kbyBlbiBtb2RvIGNv
:::bXBhdGlibGUuLi4nLCAnYXZpc28nKQogICAgICAgIG9rID0gY29udmVydGlyX2Zm
:::bXBlZyhiYXNlICsgWyctdmYnLCBWRl9TRUdVUk8sIHN0cihhdmkpXSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ1JlY29udmlydGllbmRvIGEgQVZJIDEy
:::OHgxNjAnLCBjb2xhKQogICAgaWYgbm90IG9rOgogICAgICAgIHJhaXNlIFJ1bnRp
:::bWVFcnJvcignRkZtcGVnIG5vIHB1ZG8gY3JlYXIgZWwgYXJjaGl2byBBVkkuJykK
:::ICAgIHNodXRpbC5ybXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICBy
:::ZXR1cm4gaW5mbywgYXZpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGVzdGltYWNpw7Nu
:::CktCUFNfRVNUSU1BRE9TID0gewogICAgJ0FBQyc6IDEyOCwgICAgICMgdGVjaG8g
:::ZGVsIGZvcm1hdG8KICAgICdXTUEnOiAxMjgsCiAgICAnV0FWJzogMTQxMSwgICAg
:::IyBQQ00gNDQuMSBrSHogwrcgMTYgYml0IMK3IGVzdMOpcmVvCiAgICAnRkxBQyc6
:::IDk1MCwgICAgIyB0w61waWNvIGRlIG3DunNpY2EgcHJvY2VkZW50ZSBkZSBZb3VU
:::dWJlCiAgICAnQVZJJzogMTQ5MCwgICAgIyB+Nzg0IGticHMgTUpQRUcgMTZmcHMg
:::KyA3MDYga2JwcyBQQ00gMjIwNTAgZXN0w6lyZW8KfQoKCmRlZiBlc3RpbWFyX2J5
:::dGVzKGR1cmFjaW9uX3MsIGZvcm1hdG8sIGNhbGlkYWQsIGVtYmViZXIpOgogICAg
:::IiIiRXN0aW1hIGVsIHRhbWHDsW8gZmluYWwgZW4gYnl0ZXMgKGPDoWxjdWxvIHB1
:::cm8sIHRlc3RlYWJsZSkuIiIiCiAgICBpZiBmb3JtYXRvIGluICgnTVAzJywgJ0FB
:::QycsICdXTUEnKToKICAgICAgICBrYnBzID0gaW50KHJlLnN1YihyJ1teMC05XScs
:::ICcnLCBzdHIoY2FsaWRhZCkpIG9yIDApCiAgICAgICAgaWYgbm90IGticHM6CiAg
:::ICAgICAgICAgIGticHMgPSBLQlBTX0VTVElNQURPUy5nZXQoZm9ybWF0bywgMTI4
:::KQogICAgZWxzZToKICAgICAgICBrYnBzID0gS0JQU19FU1RJTUFET1MuZ2V0KGZv
:::cm1hdG8sIDEyOCkKICAgIGV4dHJhID0gMTIwXzAwMCBpZiAoZW1iZWJlciBhbmQg
:::Zm9ybWF0byBpbiAoJ0FBQycsICdNUDMnLCAnRkxBQycsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdXQVYnKSkgZWxzZSAw
:::CiAgICByZXR1cm4gZHVyYWNpb25fcyAqIGticHMgKiAxMDAwIC8gOCArIGV4dHJh
:::CgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIGNhbGlkYWQKZGVmIGNsYXNlX2NhbGlkYWQo
:::ZXh0LCBrYnBzKToKICAgICIiIkNsYXNpZmljYSB1biBhcmNoaXZvLiBEZXZ1ZWx2
:::ZSAodGV4dG8sIG5pdmVsKSBjb24gbml2ZWwgMD1vayAxPW1lZGlhIDI9YmFqYS4i
:::IiIKICAgIGlmIGV4dCA9PSAnLm1wMyc6CiAgICAgICAgaWYga2JwcyA+PSAzMTU6
:::CiAgICAgICAgICAgIHJldHVybiAnMzIwIGticHMnLCAwCiAgICAgICAgaWYga2Jw
:::cyA+PSAyNTA6CiAgICAgICAgICAgIHJldHVybiAnMjU2IGticHMnLCAwCiAgICAg
:::ICAgaWYga2JwcyA+PSAxODU6CiAgICAgICAgICAgIHJldHVybiAnMTkyIGticHMn
:::LCAwCiAgICAgICAgaWYga2JwcyA+PSAxMjA6CiAgICAgICAgICAgIHJldHVybiAn
:::MTI4IGticHMnLCAxCiAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKGJhamEp
:::JywgMgogICAgaWYgZXh0ID09ICcubTRhJzoKICAgICAgICBpZiBrYnBzID49IDEx
:::NToKICAgICAgICAgICAgcmV0dXJuICdFeGNlbGVudGUgKEFBQyDiiaQxMjhrKScs
:::IDAKICAgICAgICBpZiBrYnBzID49IDgyOgogICAgICAgICAgICByZXR1cm4gJzk2
:::IGticHMnLCAxCiAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKGJhamEpJywg
:::MgogICAgaWYgZXh0ID09ICcud21hJzoKICAgICAgICBpZiBrYnBzID49IDExNToK
:::ICAgICAgICAgICAgcmV0dXJuICcxMjgga2JwcycsIDAKICAgICAgICBpZiBrYnBz
:::ID49IDg4OgogICAgICAgICAgICByZXR1cm4gJzk2IGticHMnLCAxCiAgICAgICAg
:::cmV0dXJuIGYne2ticHN9IGticHMgKGJhamEpJywgMgogICAgaWYgZXh0IGluICgn
:::LmZsYWMnLCAnLndhdicpOgogICAgICAgIHJldHVybiAnU2luIHDDqXJkaWRhJywg
:::MAogICAgaWYgZXh0ID09ICcuYXZpJzoKICAgICAgICBpZiBrYnBzID49IDEyMDA6
:::CiAgICAgICAgICAgIHJldHVybiBmJ3trYnBzfSBrYnBzIChNSlBFRytQQ00gMTI4
:::eDE2MCknLCAwCiAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKGFsZ28gYmFq
:::byknLCAxCiAgICByZXR1cm4gZid7a2Jwc30ga2JwcycsIDEKCgojIC0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0gdGVtYXMKVEVNQVMgPSB7CiAgICAnT3NjdXJvJzogZGljdCgKICAg
:::ICAgICBmb25kbz0nIzFlMWYyMicsIGNhbXBvPScjMmEyZDMxJywgY2FtcG9fYm9y
:::ZGU9JyMzYTNlNDQnLAogICAgICAgIHRleHRvPScjZDhkYWRjJywgdGV4dG8yPScj
:::OWE5ZmE0JywKICAgICAgICBib3Rvbj0nIzNhM2Q0MicsIGJvdG9uX2FjdD0nIzRh
:::NGU1NScsIGJvdG9uX3R4dD0nI2U4ZWFlYycsCiAgICAgICAgbG9nPScjMTQxNTE4
:::JywgbG9nX3R4dD0nI2NmZDNkNycsIGFjZW50bz0nIzRmOWNmOScsCiAgICAgICAg
:::b2s9JyM3ZWM5N2YnLCBlcnJvcj0nI2U1NzM3MycsIGF2aXNvPScjZDhiNjRhJywg
:::dHJvdWdoPScjMjYyODJjJywKICAgICAgICBwbGFjZWhvbGRlcj0nIzc3N2M4Micp
:::LAogICAgJ0NsYXJvJzogZGljdCgKICAgICAgICBmb25kbz0nI2YyZjNmNScsIGNh
:::bXBvPScjZmZmZmZmJywgY2FtcG9fYm9yZGU9JyNjNGM4Y2QnLAogICAgICAgIHRl
:::eHRvPScjMjQyNzJhJywgdGV4dG8yPScjNmE3MDc2JywKICAgICAgICBib3Rvbj0n
:::I2UzZTVlOCcsIGJvdG9uX2FjdD0nI2QyZDVkYScsIGJvdG9uX3R4dD0nIzI0Mjcy
:::YScsCiAgICAgICAgbG9nPScjZmZmZmZmJywgbG9nX3R4dD0nIzJiMmUzMScsIGFj
:::ZW50bz0nIzFhNjZkNicsCiAgICAgICAgb2s9JyMxZTdlMzQnLCBlcnJvcj0nI2M2
:::MjgyOCcsIGF2aXNvPScjOWE2NzAwJywgdHJvdWdoPScjZGZlMWU0JywKICAgICAg
:::ICBwbGFjZWhvbGRlcj0nIzlhYTBhNicpLAp9CgpQTEFDRUhPTERFUl9VUkwgPSAn
:::aHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0uLi4nCgpGVUVOVEVfVUkg
:::PSAoJ1NlZ29lIFVJJywgOSkKRlVFTlRFX0JUTiA9ICgnU2Vnb2UgVUknLCAxMCkK
:::RlVFTlRFX0JUTl9HID0gKCdTZWdvZSBVSScsIDExKQpGVUVOVEVfTE9HID0gKCdD
:::b25zb2xhcycsIDEwKQoKCmlmIFRLX09LOgoKICAgIGNsYXNzIEFwcCh0ay5Uayk6
:::CiAgICAgICAgIiIiVmVudGFuYSBwcmluY2lwYWwgKGRpc2XDsW8gZXNwZWpvIGRl
:::bCBtb2NrdXA6IGdydXBvcyBvc2N1cm9zKS4iIiIKCiAgICAgICAgIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY29uc3Ry
:::dWNjacOzbgogICAgICAgIGRlZiBfX2luaXRfXyhzZWxmKToKICAgICAgICAgICAg
:::aWYgZ2V0YXR0cihzeXMsICdmcm96ZW4nLCBGYWxzZSk6CiAgICAgICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgICAgIHN1cGVyKCkuX19pbml0X18oKQogICAgICAgICAg
:::ICBzZWxmLnRpdGxlKCdNdXNpa0FMQU4nKQogICAgICAgICAgICBzZWxmLmdlb21l
:::dHJ5KCc4NjB4ODQwJykKICAgICAgICAgICAgc2VsZi5taW5zaXplKDcwMCwgNjYw
:::KQogICAgICAgICAgICBzZWxmLmNvbGEgPSBxdWV1ZS5RdWV1ZSgpCiAgICAgICAg
:::ICAgIHNlbGYuX29jdXBhZG8gPSBGYWxzZQogICAgICAgICAgICBzZWxmLl9lbl9w
:::bGFjZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgc2VsZi5fdGVtYV9hY3R1YWwg
:::PSBBSlVTVEVTLmdldCgndGVtYScsICdPc2N1cm8nKQogICAgICAgICAgICBpZiBz
:::ZWxmLl90ZW1hX2FjdHVhbCBub3QgaW4gVEVNQVM6CiAgICAgICAgICAgICAgICBz
:::ZWxmLl90ZW1hX2FjdHVhbCA9ICdPc2N1cm8nCgogICAgICAgICAgICBzZWxmLl9l
:::c3RpbG8gPSB0dGsuU3R5bGUoc2VsZikKICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgc2VsZi5fZXN0aWxvLnRoZW1lX3VzZSgnY2xhbScpCiAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICBwYXNzCgogICAg
:::ICAgICAgICBzZWxmLl9jb25zdHJ1aXIoKQogICAgICAgICAgICBzZWxmLl9hcGxp
:::Y2FyX3RlbWEoKQogICAgICAgICAgICBzZWxmLl9jb25lY3Rhcl9ldmVudG9zKCkK
:::ICAgICAgICAgICAgUkVHSVNUUk8ubG9nID0gbGFtYmRhIG0sIHQ9J2F2aXNvJzog
:::c2VsZi5jb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQogICAgICAgICAgICBzZWxmLmFm
:::dGVyKDgwLCBzZWxmLl9ib21iZWFyX2NvbGEpCiAgICAgICAgICAgIHNlbGYuYWZ0
:::ZXIoMTUwLCBzZWxmLl9hcnJhbnF1ZSkKCiAgICAgICAgZGVmIF9jb25zdHJ1aXIo
:::c2VsZik6CiAgICAgICAgICAgIHNlbGYuX3dnID0ge30gICAgICAgICAjIHJlZmVy
:::ZW5jaWFzIHBhcmEgZWwgdGVtYQogICAgICAgICAgICBzZWxmLl9idG5zID0gW10g
:::ICAgICAgIyBib3RvbmVzIHBsYW5vcyAocGFyYSBob3Zlci90ZW1hKQogICAgICAg
:::ICAgICBtYXJjbyA9IHRrLkZyYW1lKHNlbGYpCiAgICAgICAgICAgIG1hcmNvLnBh
:::Y2soZmlsbD0nYm90aCcsIGV4cGFuZD1UcnVlLCBwYWR4PTEwLCBwYWR5PTgpCiAg
:::ICAgICAgICAgIHNlbGYuX3dnWydtYXJjbyddID0gbWFyY28KICAgICAgICAgICAg
:::bWFyY28uY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQoKICAgICAgICAgICAg
:::IyAtLS0gZmlsYSBUZW1hIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBmMCA9IHRrLkZyYW1lKG1hcmNv
:::KQogICAgICAgICAgICBmMC5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdl
:::dycsIHBhZHk9KDAsIDYpKQogICAgICAgICAgICBzZWxmLl93Z1snZjAnXSA9IGYw
:::CiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfdGVtYSddID0gdGsuTGFiZWwoZjAs
:::IHRleHQ9J1RlbWE6JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydsYmxfdGVtYSddLnBhY2soc2lkZT0nbGVmdCcpCiAgICAgICAgICAgIHNl
:::bGYuY21iX3RlbWEgPSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAgICAgICBmMCwg
:::dmFsdWVzPWxpc3QoVEVNQVMpLCBzdGF0ZT0ncmVhZG9ubHknLCB3aWR0aD05LAog
:::ICAgICAgICAgICAgICAgZm9udD1GVUVOVEVfVUksIHN0eWxlPSdneC5UQ29tYm9i
:::b3gnKQogICAgICAgICAgICBzZWxmLmNtYl90ZW1hLnNldChzZWxmLl90ZW1hX2Fj
:::dHVhbCkKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5wYWNrKHNpZGU9J2xlZnQn
:::LCBwYWR4PSg4LCAwKSwgaXBhZHk9MikKCiAgICAgICAgICAgICMgLS0tIGdydXBv
:::OiBVUkwgZGUgWW91VHViZSAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0KICAgICAgICAgICAgZ3UgPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0
:::PSdVUkwgZGUgWW91VHViZScsIGZvbnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAg
:::ICAgIGd1LmdyaWQocm93PTEsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT01
:::KQogICAgICAgICAgICBzZWxmLl93Z1snZ3UnXSA9IGd1CiAgICAgICAgICAgIGd1
:::LmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAgICAgICAgICAgc2VsZi5l
:::bnRfdXJsID0gdGsuRW50cnkoZ3UsIGZvbnQ9RlVFTlRFX1VJLCByZWxpZWY9J2Zs
:::YXQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBoaWdobGln
:::aHR0aGlja25lc3M9MSkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmdyaWQocm93
:::PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcGFkeD04LCBwYWR5PTgsIGlwYWR5PTUpCiAgICAgICAgICAgIHNl
:::bGYuX3BvbmVyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgIyB2Mi4xMjogYm90
:::b24gUGVnYXIgKHBlZ2EgZWwgZW5sYWNlIGRlbCBwb3J0YXBhcGVsZXMpICsgWAog
:::ICAgICAgICAgICBzZWxmLmJ0bl9wZWdhciA9IHNlbGYuX2JvdG9uKGd1LCAnUGVn
:::YXInLCBzZWxmLl9wZWdhcl91cmwpCiAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2Fy
:::LmdyaWQocm93PTAsIGNvbHVtbj0xLCBzdGlja3k9J2UnLCBwYWR4PSgwLCA0KSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBpcGFkeT0zKQogICAgICAg
:::ICAgICBzZWxmLmJ0bl94ID0gc2VsZi5fYm90b24oZ3UsICdYJywgc2VsZi5fbGlt
:::cGlhcl91cmwsIHdpZHRoPTMpCiAgICAgICAgICAgIHNlbGYuYnRuX3guZ3JpZChy
:::b3c9MCwgY29sdW1uPTIsIHN0aWNreT0nZScsIHBhZHg9KDAsIDgpLCBpcGFkeT0z
:::KQoKICAgICAgICAgICAgIyAtLS0gZ3J1cG86IEZvcm1hdG8geSBjYWxpZGFkIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBnZiA9
:::IHRrLkxhYmVsRnJhbWUobWFyY28sIHRleHQ9J0Zvcm1hdG8geSBjYWxpZGFkJywg
:::Zm9udD1GVUVOVEVfVUksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBy
:::ZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ2YuZ3JpZChyb3c9Miwg
:::Y29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydnZiddID0gZ2YKICAgICAgICAgICAgZ2YuY29sdW1uY29uZmlndXJlKDEs
:::IHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2ZtdCddID0gdGsu
:::TGFiZWwoZ2YsIHRleHQ9J0Zvcm1hdG86JywgZm9udD1GVUVOVEVfVUkpCiAgICAg
:::ICAgICAgIHNlbGYuX3dnWydsYmxfZm10J10uZ3JpZChyb3c9MCwgY29sdW1uPTAs
:::IHN0aWNreT0ndycsIHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLmNt
:::Yl9mb3JtYXRvID0gdHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAgZ2YsIHZh
:::bHVlcz1bZlsndGV4dG8nXSBmb3IgZiBpbiBGT1JNQVRPUy52YWx1ZXMoKV0sCiAg
:::ICAgICAgICAgICAgICBzdGF0ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwg
:::c3R5bGU9J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX2Zvcm1h
:::dG8uZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIp
:::CiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY2FsJ10gPSB0ay5MYWJlbChnZiwg
:::dGV4dD0nQ2FsaWRhZDonLCBmb250PUZVRU5URV9VSSkKICAgICAgICAgICAgc2Vs
:::Zi5fd2dbJ2xibF9jYWwnXS5ncmlkKHJvdz0xLCBjb2x1bW49MCwgc3RpY2t5PSd3
:::JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQg
:::PSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAgICAgICBnZiwgc3RhdGU9J3JlYWRv
:::bmx5JywgZm9udD1GVUVOVEVfVUksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAg
:::ICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLmdyaWQocm93PTEsIGNvbHVtbj0xLCBz
:::dGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBh
:::ZHg9OCwgcGFkeT01LCBpcGFkeT0yKQogICAgICAgICAgICBzZWxmLl93Z1snbGJs
:::X2NhciddID0gdGsuTGFiZWwoZ2YsIHRleHQ9J0NhcnBldGE6JywgZm9udD1GVUVO
:::VEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY2FyJ10uZ3JpZChyb3c9
:::MiwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9OCwgcGFkeT01KQogICAgICAg
:::ICAgICBmYyA9IHRrLkZyYW1lKGdmKQogICAgICAgICAgICBmYy5ncmlkKHJvdz0y
:::LCBjb2x1bW49MSwgc3RpY2t5PSdldycsIHBhZHg9OCwgcGFkeT01KQogICAgICAg
:::ICAgICBzZWxmLl93Z1snZmMnXSA9IGZjCiAgICAgICAgICAgIGZjLmNvbHVtbmNv
:::bmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0
:::YSA9IHRrLkVudHJ5KGZjLCBmb250PUZVRU5URV9VSSwgcmVsaWVmPSdmbGF0JywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdo
:::dHRoaWNrbmVzcz0xKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmdyaWQo
:::cm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgaXBhZHk9NCkKICAgICAgICAg
:::ICAgc2VsZi5lbnRfY2FycGV0YS5pbnNlcnQoMCwgQUpVU1RFU1snZGVzdGlubydd
:::KQogICAgICAgICAgICBzZWxmLmJ0bl9jYW1iaWFyID0gc2VsZi5fYm90b24oZmMs
:::ICdDYW1iaWFyLi4uJywgc2VsZi5fY2FtYmlhcl9jYXJwZXRhKQogICAgICAgICAg
:::ICBzZWxmLmJ0bl9jYW1iaWFyLmdyaWQocm93PTAsIGNvbHVtbj0xLCBwYWR4PSg4
:::LCAwKSwgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5idG5fYWJyaXIgPSBzZWxm
:::Ll9ib3RvbihmYywgJ0FicmlyJywgc2VsZi5fYWJyaXJfZGVzdGlubywgd2lkdGg9
:::NSkKICAgICAgICAgICAgc2VsZi5idG5fYWJyaXIuZ3JpZChyb3c9MCwgY29sdW1u
:::PTIsIHBhZHg9KDYsIDApLCBpcGFkeT0zKQoKICAgICAgICAgICAgc2VsZi52YXJf
:::ZW1iZWJlciA9IHRrLkJvb2xlYW5WYXIodmFsdWU9Ym9vbChBSlVTVEVTLmdldCgn
:::ZW1iZWJlcicsIFRydWUpKSkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlciA9
:::IHRrLkNoZWNrYnV0dG9uKAogICAgICAgICAgICAgICAgZ2YsIHRleHQ9J0VtYmVi
:::ZXIgY2Fyw6F0dWxhLCBhcnRpc3RhIHkgw6FsYnVtJywKICAgICAgICAgICAgICAg
:::IHZhcmlhYmxlPXNlbGYudmFyX2VtYmViZXIsIGZvbnQ9RlVFTlRFX1VJLCBhbmNo
:::b3I9J3cnLAogICAgICAgICAgICAgICAgcmVsaWVmPSdmbGF0JywgaGlnaGxpZ2h0
:::dGhpY2tuZXNzPTAsIGJkPTApCiAgICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIu
:::Z3JpZChyb3c9MywgY29sdW1uPTAsIGNvbHVtbnNwYW49MiwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9
:::KDIsIDYpKQogICAgICAgICAgICAjIHYyLjk6IHbDrWEgYW50aS1ibG9xdWVvIChj
:::b29raWVzIGRlbCBuYXZlZ2Fkb3Igc2kgWW91VHViZQogICAgICAgICAgICAjIHBp
:::ZGUgdmVyaWZpY2FjacOzbikKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jb29r
:::aWVzJ10gPSB0ay5MYWJlbCgKICAgICAgICAgICAgICAgIGdmLCB0ZXh0PSdTaSBZ
:::b3VUdWJlIGJsb3F1ZWE6JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNl
:::bGYuX3dnWydsYmxfY29va2llcyddLmdyaWQocm93PTQsIGNvbHVtbj0wLCBzdGlj
:::a3k9J3cnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLmNtYl9jb29raWVzID0g
:::dHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAgZ2YsIHZhbHVlcz0oWydBdXRv
:::bcOhdGljbyAocmVjb21lbmRhZG8pJ10KICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICsgWydVc2FyIGNvb2tpZXMgZGUgJyArIG4uY2FwaXRhbGl6ZSgpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBmb3IgbiBpbiBOQVZFR0FET1JFU19D
:::T09LSUVTXSksCiAgICAgICAgICAgICAgICBzdGF0ZT0ncmVhZG9ubHknLCBmb250
:::PUZVRU5URV9VSSwgc3R5bGU9J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAgIHNl
:::bGYuY21iX2Nvb2tpZXMuZ3JpZChyb3c9NCwgY29sdW1uPTEsIHN0aWNreT0nZXcn
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5
:::PTUsIGlwYWR5PTIpCiAgICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuc2V0KCdB
:::dXRvbcOhdGljbyAocmVjb21lbmRhZG8pJykKCiAgICAgICAgICAgICMgLS0tIGdy
:::dXBvOiBlc3RpbWFjacOzbiAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tCiAgICAgICAgICAgIGdlID0gdGsuTGFiZWxGcmFtZShtYXJjbywg
:::dGV4dD0nRXN0aW1hY2nDs24nLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAg
:::ICAgICBnZS5ncmlkKHJvdz0zLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9
:::NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2dlJ10gPSBnZQogICAgICAgICAgICBn
:::ZS5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYu
:::bGJsX2VzdGltYWNpb24gPSB0ay5MYWJlbCgKICAgICAgICAgICAgICAgIGdlLCB0
:::ZXh0PSdJbnRyb2R1Y2UgdW5hIFVSTCB5IHB1bHNhIEVzdGltYXIuJywKICAgICAg
:::ICAgICAgICAgIGZvbnQ9RlVFTlRFX1VJLCBhbmNob3I9J3cnKQogICAgICAgICAg
:::ICBzZWxmLmxibF9lc3RpbWFjaW9uLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlj
:::a3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBh
:::ZHg9OCwgcGFkeT02KQogICAgICAgICAgICBzZWxmLmJ0bl9lc3RpbWFyID0gc2Vs
:::Zi5fYm90b24oZ2UsICdFc3RpbWFyIHRhbWFubycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25fZXN0aW1hcikK
:::ICAgICAgICAgICAgc2VsZi5idG5fZXN0aW1hci5ncmlkKHJvdz0wLCBjb2x1bW49
:::MSwgc3RpY2t5PSdlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHBhZHg9OCwgaXBhZHk9MykKCiAgICAgICAgICAgICMgLS0tIGJvdG9uZXMgZ3Jh
:::bmRlcyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0K
:::ICAgICAgICAgICAgc2VsZi5idG5fZGVzY2FyZ2FyID0gc2VsZi5fYm90b24obWFy
:::Y28sICdEZXNjYXJnYXIgeSBjb252ZXJ0aXInLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25fZGVzY2FyZ2Fy
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBm
:::dWVudGU9RlVFTlRFX0JUTl9HLCBhbHRvPTIpCiAgICAgICAgICAgIHNlbGYuYnRu
:::X2Rlc2Nhcmdhci5ncmlkKHJvdz00LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBh
:::ZHk9KDcsIDQpKQogICAgICAgICAgICBzZWxmLmJ0bl9jb21wcm9iYXIgPSBzZWxm
:::Ll9ib3RvbigKICAgICAgICAgICAgICAgIG1hcmNvLCAnQ29tcHJvYmFyIGNhbGlk
:::YWQgZGUgbGEgY2FycGV0YScsCiAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25f
:::Y29tcHJvYmFyLCBmdWVudGU9RlVFTlRFX0JUTikKICAgICAgICAgICAgc2VsZi5i
:::dG5fY29tcHJvYmFyLmdyaWQocm93PTUsIGNvbHVtbj0wLCBzdGlja3k9J2V3Jywg
:::cGFkeT0zKQoKICAgICAgICAgICAgIyAtLS0gZXN0YWRvICsgYmFycmEgZGUgcHJv
:::Z3Jlc28gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAg
:::ICAgc2VsZi5sYmxfZXN0YWRvID0gdGsuTGFiZWwobWFyY28sIHRleHQ9JycsIGZv
:::bnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBhbmNob3I9J3cnKQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uZ3Jp
:::ZChyb3c9NiwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PSg0LCAwKSkKICAg
:::ICAgICAgICAgc2VsZi5iYXJyYSA9IHR0ay5Qcm9ncmVzc2JhcigKICAgICAgICAg
:::ICAgICAgIG1hcmNvLCBtYXhpbXVtPTEwMCwgc3R5bGU9J2d4Lkhvcml6b250YWwu
:::VFByb2dyZXNzYmFyJykKICAgICAgICAgICAgc2VsZi5iYXJyYS5ncmlkKHJvdz03
:::LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDIsIDQpKQoKICAgICAgICAg
:::ICAgIyAtLS0gcmVnaXN0cm8gKGxvZykgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2VsZi50eHRfbG9nID0g
:::U2Nyb2xsZWRUZXh0KG1hcmNvLCBmb250PUZVRU5URV9MT0csIGhlaWdodD0xMiwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0n
:::ZmxhdCcsIGJkPTAsIHdyYXA9J3dvcmQnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgc3RhdGU9J2Rpc2FibGVkJykKICAgICAgICAgICAg
:::c2VsZi50eHRfbG9nLmdyaWQocm93PTgsIGNvbHVtbj0wLCBzdGlja3k9J25zZXcn
:::KQogICAgICAgICAgICBtYXJjby5yb3djb25maWd1cmUoOCwgd2VpZ2h0PTEpCiAg
:::ICAgICAgICAgIGZvciB0YWcsIGNvbmYgaW4gKAogICAgICAgICAgICAgICAgICAg
:::ICgnaW5mbycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ2dyaXMnLCB7fSks
:::CiAgICAgICAgICAgICAgICAgICAgKCd0aXR1bG8nLCB7fSksCiAgICAgICAgICAg
:::ICAgICAgICAgKCdvaycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ2F2aXNv
:::Jywge30pLAogICAgICAgICAgICAgICAgICAgICgnZXJyb3InLCB7fSkpOgogICAg
:::ICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUodGFnLCBjb25m
:::KQoKICAgICAgICAgICAgIyBzaW5jcm9uaXphciB2YWxvcmVzIGd1YXJkYWRvcwog
:::ICAgICAgICAgICBmbXQgPSBBSlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKQog
:::ICAgICAgICAgICBpZiBmbXQgbm90IGluIEZPUk1BVE9TOgogICAgICAgICAgICAg
:::ICAgZm10ID0gJ0FBQycKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0by5zZXQo
:::Rk9STUFUT1NbZm10XVsndGV4dG8nXSkKICAgICAgICAgICAgc2VsZi5fcmVjYXJn
:::YXJfY2FsaWRhZGVzKGZtdCwgQUpVU1RFUy5nZXQoJ2NhbGlkYWQnKSkKICAgICAg
:::ICAgICAgY29va2llcyA9IHN0cihBSlVTVEVTLmdldCgnY29va2llcycsICcnKSBv
:::ciAnJykuc3RyaXAoKS5sb3dlcigpCiAgICAgICAgICAgIGlmIGNvb2tpZXMgaW4g
:::TkFWRUdBRE9SRVNfQ09PS0lFUzoKICAgICAgICAgICAgICAgIHNlbGYuY21iX2Nv
:::b2tpZXMuc2V0KCdVc2FyIGNvb2tpZXMgZGUgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgKyBjb29raWVzLmNhcGl0YWxpemUoKSkKICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuc2V0
:::KCdBdXRvbcOhdGljbyAocmVjb21lbmRhZG8pJykKCiAgICAgICAgIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGVscGVy
:::cyB3aWRnZXRzCiAgICAgICAgZGVmIF9ib3RvbihzZWxmLCBwYWRyZSwgdGV4dG8s
:::IGNtZCwgd2lkdGg9Tm9uZSwgZnVlbnRlPUZVRU5URV9CVE4sCiAgICAgICAgICAg
:::ICAgICAgICBhbHRvPTEpOgogICAgICAgICAgICBiID0gdGsuQnV0dG9uKHBhZHJl
:::LCB0ZXh0PXRleHRvLCBjb21tYW5kPWNtZCwgZm9udD1mdWVudGUsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcmVsaWVmPSdmbGF0JywgYmQ9MCwgY3Vyc29yPSdo
:::YW5kMicsIGhlaWdodD1hbHRvLAogICAgICAgICAgICAgICAgICAgICAgICAgIGFj
:::dGl2ZWZvcmVncm91bmQ9JyNmZmZmZmYnLCB0YWtlZm9jdXM9MCkKICAgICAgICAg
:::ICAgaWYgd2lkdGg6CiAgICAgICAgICAgICAgICBiLmNvbmZpZ3VyZSh3aWR0aD13
:::aWR0aCkKICAgICAgICAgICAgYi5iaW5kKCc8RW50ZXI+JywgbGFtYmRhIGUsIHc9
:::Yjogdy5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz1URU1BU1tzZWxmLl90
:::ZW1hX2FjdHVhbF1bJ2JvdG9uX2FjdCddKSkKICAgICAgICAgICAgYi5iaW5kKCc8
:::TGVhdmU+JywgbGFtYmRhIGUsIHc9Yjogdy5jb25maWd1cmUoCiAgICAgICAgICAg
:::ICAgICBiZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ2JvdG9uJ10pKQogICAg
:::ICAgICAgICBzZWxmLl9idG5zLmFwcGVuZChiKQogICAgICAgICAgICByZXR1cm4g
:::YgoKICAgICAgICBkZWYgX3BvbmVyX3BsYWNlaG9sZGVyKHNlbGYpOgogICAgICAg
:::ICAgICBpZiBub3Qgc2VsZi5lbnRfdXJsLmdldCgpOgogICAgICAgICAgICAgICAg
:::c2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAgICAgICAgICAgICAgICBzZWxm
:::LmVudF91cmwuaW5zZXJ0KDAsIFBMQUNFSE9MREVSX1VSTCkKCiAgICAgICAgZGVm
:::IF9saW1waWFyX3VybChzZWxmKToKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRl
:::bGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmZvY3VzX3Nl
:::dCgpCgogICAgICAgIGRlZiBfcGVnYXJfdXJsKHNlbGYpOgogICAgICAgICAgICAi
:::IiJ2Mi4xMjogcGVnYSBlbiBlbCBjYW1wbyBsYSBVUkwgY29waWFkYSBhbCBwb3J0
:::YXBhcGVsZXMuCiAgICAgICAgICAgIFNpIGVsIHBvcnRhcGFwZWxlcyB0cmFlIHRl
:::eHRvIGNvbiB1biBlbmxhY2UgZGVudHJvIChwLiBlai4KICAgICAgICAgICAgJ21p
:::cmEgZXN0byBodHRwczovLy4uLicpLCBzZSBxdWVkYSBzb2xvIGNvbiBlbCBlbmxh
:::Y2UuIiIiCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRleHRvID0g
:::KHNlbGYuY2xpcGJvYXJkX2dldCgpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICB0ZXh0byA9ICcnCiAg
:::ICAgICAgICAgIGlmIG5vdCB0ZXh0bzoKICAgICAgICAgICAgICAgIHNlbGYuX2xv
:::ZygnRWwgcG9ydGFwYXBlbGVzIGVzdMOhIHZhY8OtbyBvIG5vIHRpZW5lIHRleHRv
:::LicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAg
:::ICAgICAgIHJldHVybgogICAgICAgICAgICBtID0gcmUuc2VhcmNoKHInaHR0cHM/
:::Oi8vW15ccyJcJ10rJywgdGV4dG8sIHJlLkkpCiAgICAgICAgICAgIGlmIG06CiAg
:::ICAgICAgICAgICAgICB0ZXh0byA9IG0uZ3JvdXAoMCkKICAgICAgICAgICAgc2Vs
:::Zi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRf
:::dXJsLmluc2VydCgwLCB0ZXh0bykKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vo
:::b2xkZXIgPSBGYWxzZQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vo
:::b2xkZXIoKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZm9jdXNfc2V0KCkKCiAg
:::ICAgICAgZGVmIF9yZXNldF91cmwoc2VsZik6CiAgICAgICAgICAgICIiIkRlamEg
:::ZWwgY2FtcG8gZGUgVVJMIHZhY8OtbyBjb24gc3UgcGxhY2Vob2xkZXIgKHRyYXMg
:::dW4gw6l4aXRvKS4iIiIKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgw
:::LCAnZW5kJykKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVl
:::CiAgICAgICAgICAgIHNlbGYuX3BvbmVyX3BsYWNlaG9sZGVyKCkKICAgICAgICAg
:::ICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKCiAgICAgICAgIyAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGVt
:::YQogICAgICAgIGRlZiBfYXBsaWNhcl90ZW1hKHNlbGYpOgogICAgICAgICAgICB0
:::ID0gVEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdCiAgICAgICAgICAgIHcgPSBzZWxm
:::Ll93ZwogICAgICAgICAgICBzZWxmLmNvbmZpZ3VyZShiZz10Wydmb25kbyddKQog
:::ICAgICAgICAgICBmb3Igbm9tYnJlIGluICgnbWFyY28nLCAnZjAnLCAnZ3UnLCAn
:::Z2YnLCAnZmMnLCAnZ2UnKToKICAgICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25m
:::aWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9yIGxmIGluICh3Wydn
:::dSddLCB3WydnZiddLCB3WydnZSddKToKICAgICAgICAgICAgICAgIGxmLmNvbmZp
:::Z3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAg
:::Zm9yIG5vbWJyZSBpbiAoJ2xibF90ZW1hJywgJ2xibF9mbXQnLCAnbGJsX2NhbCcs
:::ICdsYmxfY2FyJyk6CiAgICAgICAgICAgICAgICB3W25vbWJyZV0uY29uZmlndXJl
:::KGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYu
:::bGJsX2VzdGltYWNpb24uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3Rl
:::eHRvJ10pCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25maWd1cmUoYmc9
:::dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50
:::X3VybC5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz10WydjYW1wbyddLCBm
:::Zz10Wyd0ZXh0byddLCBpbnNlcnRiYWNrZ3JvdW5kPXRbJ3RleHRvJ10sCiAgICAg
:::ICAgICAgICAgICBoaWdobGlnaHRiYWNrZ3JvdW5kPXRbJ2NhbXBvX2JvcmRlJ10s
:::CiAgICAgICAgICAgICAgICBoaWdobGlnaHRjb2xvcj10WydhY2VudG8nXSwKICAg
:::ICAgICAgICAgICAgIGRpc2FibGVkYmFja2dyb3VuZD10WydjYW1wbyddLCBkaXNh
:::YmxlZGZvcmVncm91bmQ9dFsndGV4dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50
:::X2NhcnBldGEuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8n
:::XSwgZmc9dFsndGV4dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAog
:::ICAgICAgICAgICAgICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10WydjYW1wb19ib3Jk
:::ZSddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10p
:::CiAgICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIuY29uZmlndXJlKAogICAgICAg
:::ICAgICAgICAgYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSwgYWN0aXZlYmFj
:::a2dyb3VuZD10Wydmb25kbyddLAogICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdy
:::b3VuZD10Wyd0ZXh0byddLCBzZWxlY3Rjb2xvcj10WydjYW1wbyddKQogICAgICAg
:::ICAgICBmb3IgYiBpbiBzZWxmLl9idG5zOgogICAgICAgICAgICAgICAgYi5jb25m
:::aWd1cmUoYmc9dFsnYm90b24nXSwgZmc9dFsnYm90b25fdHh0J10sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBhY3RpdmViYWNrZ3JvdW5kPXRbJ2JvdG9uX2Fj
:::dCddLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3Vu
:::ZD10Wydib3Rvbl90eHQnXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZp
:::Z3VyZShiZz10Wydsb2cnXSwgZmc9dFsnbG9nX3R4dCddLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGluc2VydGJhY2tncm91bmQ9dFsnbG9nX3R4
:::dCddKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnaW5m
:::bycsIGZvcmVncm91bmQ9dFsnbG9nX3R4dCddKQogICAgICAgICAgICBzZWxmLnR4
:::dF9sb2cudGFnX2NvbmZpZ3VyZSgnZ3JpcycsIGZvcmVncm91bmQ9dFsndGV4dG8y
:::J10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCd0aXR1
:::bG8nLCBmb3JlZ3JvdW5kPXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGZvbnQ9KCdDb25zb2xhcycsIDEwLCAnYm9sZCcp
:::KQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnb2snLCBm
:::b3JlZ3JvdW5kPXRbJ29rJ10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdf
:::Y29uZmlndXJlKCdhdmlzbycsIGZvcmVncm91bmQ9dFsnYXZpc28nXSkKICAgICAg
:::ICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2Vycm9yJywgZm9yZWdy
:::b3VuZD10WydlcnJvciddKQogICAgICAgICAgICBlc3QgPSBzZWxmLl9lc3RpbG8K
:::ICAgICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnZ3guVENvbWJvYm94JywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBmaWVsZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwg
:::YmFja2dyb3VuZD10Wydib3RvbiddLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::IGZvcmVncm91bmQ9dFsndGV4dG8nXSwgYXJyb3djb2xvcj10Wyd0ZXh0byddLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGJvcmRlcmNvbG9yPXRbJ2NhbXBvX2Jv
:::cmRlJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgbGlnaHRjb2xvcj10Wydj
:::YW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xv
:::cj10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGlu
:::c2VydGNvbG9yPXRbJ3RleHRvJ10pCiAgICAgICAgICAgIGVzdC5tYXAoJ2d4LlRD
:::b21ib2JveCcsCiAgICAgICAgICAgICAgICAgICAgZmllbGRiYWNrZ3JvdW5kPVso
:::J3JlYWRvbmx5JywgdFsnY2FtcG8nXSldLAogICAgICAgICAgICAgICAgICAgIGZv
:::cmVncm91bmQ9WygncmVhZG9ubHknLCB0Wyd0ZXh0byddKV0pCiAgICAgICAgICAg
:::IGVzdC5jb25maWd1cmUoJ2d4Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICB0cm91Z2hjb2xvcj10Wyd0cm91Z2gnXSwg
:::YmFja2dyb3VuZD10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBib3JkZXJjb2xvcj10Wydmb25kbyddLCBsaWdodGNvbG9yPXRbJ2FjZW50bydd
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10WydhY2VudG8n
:::XSkKICAgICAgICAgICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Ri
:::b3guYmFja2dyb3VuZCcsIHRbJ2NhbXBvJ10pCiAgICAgICAgICAgIHNlbGYub3B0
:::aW9uX2FkZCgnKlRDb21ib2JveCpMaXN0Ym94LmZvcmVncm91bmQnLCB0Wyd0ZXh0
:::byddKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlz
:::dGJveC5zZWxlY3RCYWNrZ3JvdW5kJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRbJ2JvdG9uX2FjdCddKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQo
:::JypUQ29tYm9ib3gqTGlzdGJveC5zZWxlY3RGb3JlZ3JvdW5kJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRbJ2JvdG9uX3R4dCddKQogICAgICAgICAgICBz
:::ZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQoKICAgICAgICBkZWYgX3JlZnJl
:::c2Nhcl9wbGFjZWhvbGRlcihzZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFTW3Nl
:::bGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICBpZiBzZWxmLl9lbl9wbGFjZWhv
:::bGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUoZmc9
:::dFsncGxhY2Vob2xkZXInXSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAg
:::ICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUoZmc9dFsndGV4dG8nXSkKCiAgICAg
:::ICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0gZXZlbnRvcwogICAgICAgIGRlZiBfY29uZWN0YXJfZXZlbnRvcyhzZWxm
:::KToKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5iaW5kKCc8PENvbWJvYm94U2Vs
:::ZWN0ZWQ+PicsIHNlbGYuX29uX3RlbWEpCiAgICAgICAgICAgIHNlbGYuY21iX2Zv
:::cm1hdG8uYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBzZWxmLl9vbl9mb3Jt
:::YXRvKQogICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLmJpbmQoJzw8Q29tYm9i
:::b3hTZWxlY3RlZD4+JywgbGFtYmRhIGU6IHNlbGYuX2d1YXJkYXIoKSkKICAgICAg
:::ICAgICAgc2VsZi5jaGtfZW1iZWJlci5jb25maWd1cmUoY29tbWFuZD1zZWxmLl9n
:::dWFyZGFyKQogICAgICAgICAgICBzZWxmLmVudF91cmwuYmluZCgnPEZvY3VzSW4+
:::Jywgc2VsZi5fb25fZm9jdXNfdXJsX2luKQogICAgICAgICAgICBzZWxmLmVudF91
:::cmwuYmluZCgnPEZvY3VzT3V0PicsIHNlbGYuX29uX2ZvY3VzX3VybF9vdXQpCiAg
:::ICAgICAgICAgIHNlbGYuZW50X3VybC5iaW5kKCc8UmV0dXJuPicsIGxhbWJkYSBl
:::OiBzZWxmLl9hY2Npb25fZGVzY2FyZ2FyKCkpCiAgICAgICAgICAgIHNlbGYuZW50
:::X2NhcnBldGEuYmluZCgnPEZvY3VzT3V0PicsIHNlbGYuX29uX2NhcnBldGFfZXNj
:::cml0YSkKICAgICAgICAgICAgc2VsZi5wcm90b2NvbCgnV01fREVMRVRFX1dJTkRP
:::VycsIHNlbGYuX2FsX2NlcnJhcikKICAgICAgICAgICAgc2VsZi5iaW5kKCc8Q29u
:::dHJvbC11PicsIGxhbWJkYSBlOiBzZWxmLl9hY2Npb25fYWN0dWFsaXphcigpKQog
:::ICAgICAgICAgICBzZWxmLmJpbmQoJzxDb250cm9sLWw+JywgbGFtYmRhIGU6IHNl
:::bGYuX2xpbXBpYXJfbG9nKCkpCiAgICAgICAgICAgIHNlbGYuYmluZCgnPENvbnRy
:::b2wtVT4nLCBsYW1iZGEgZTogc2VsZi5fYWNjaW9uX2FjdHVhbGl6YXIoKSkKCiAg
:::ICAgICAgZGVmIF9vbl9mb2N1c191cmxfaW4oc2VsZiwgX2U9Tm9uZSk6CiAgICAg
:::ICAgICAgIGlmIHNlbGYuX2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAgICAgICAg
:::c2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgICAgIHNl
:::bGYuX2VuX3BsYWNlaG9sZGVyID0gRmFsc2UKICAgICAgICAgICAgICAgIHNlbGYu
:::X3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCgogICAgICAgIGRlZiBfb25fZm9jdXNf
:::dXJsX291dChzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgaWYgbm90IHNlbGYu
:::ZW50X3VybC5nZXQoKToKICAgICAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9s
:::ZGVyID0gVHJ1ZQogICAgICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xk
:::ZXIoKQogICAgICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVy
:::KCkKCiAgICAgICAgZGVmIF9vbl90ZW1hKHNlbGYsIF9lPU5vbmUpOgogICAgICAg
:::ICAgICBzZWxmLl90ZW1hX2FjdHVhbCA9IHNlbGYuY21iX3RlbWEuZ2V0KCkKICAg
:::ICAgICAgICAgQUpVU1RFU1sndGVtYSddID0gc2VsZi5fdGVtYV9hY3R1YWwKICAg
:::ICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAgICAgc2VsZi5fYXBs
:::aWNhcl90ZW1hKCkKCiAgICAgICAgZGVmIF9vbl9mb3JtYXRvKHNlbGYsIF9lPU5v
:::bmUpOgogICAgICAgICAgICBmbXQgPSBzZWxmLl9mbXRfYWN0dWFsKCkKICAgICAg
:::ICAgICAgc2VsZi5fcmVjYXJnYXJfY2FsaWRhZGVzKGZtdCkKICAgICAgICAgICAg
:::c2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24u
:::Y29uZmlndXJlKAogICAgICAgICAgICAgICAgdGV4dD0nSW50cm9kdWNlIHVuYSBV
:::UkwgeSBwdWxzYSBFc3RpbWFyLicsCiAgICAgICAgICAgICAgICBmZz1URU1BU1tz
:::ZWxmLl90ZW1hX2FjdHVhbF1bJ3RleHRvJ10pCgogICAgICAgIGRlZiBfZm10X2Fj
:::dHVhbChzZWxmKToKICAgICAgICAgICAgdGV4dG8gPSBzZWxmLmNtYl9mb3JtYXRv
:::LmdldCgpCiAgICAgICAgICAgIGZvciBjbGF2ZSwgZiBpbiBGT1JNQVRPUy5pdGVt
:::cygpOgogICAgICAgICAgICAgICAgaWYgZlsndGV4dG8nXSA9PSB0ZXh0bzoKICAg
:::ICAgICAgICAgICAgICAgICByZXR1cm4gY2xhdmUKICAgICAgICAgICAgcmV0dXJu
:::ICdBQUMnCgogICAgICAgIGRlZiBfcmVjYXJnYXJfY2FsaWRhZGVzKHNlbGYsIGNs
:::YXZlX2ZtdCwgY2FsaWRhZF9wcmV2aWE9Tm9uZSk6CiAgICAgICAgICAgIGYgPSBG
:::T1JNQVRPU1tjbGF2ZV9mbXRdCiAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWRb
:::J3ZhbHVlcyddID0gZlsnY2FsaWRhZGVzJ10KICAgICAgICAgICAgaWYgY2FsaWRh
:::ZF9wcmV2aWEgYW5kIGNhbGlkYWRfcHJldmlhIGluIGZbJ2NhbGlkYWRlcyddOgog
:::ICAgICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZC5zZXQoY2FsaWRhZF9wcmV2
:::aWEpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLmNtYl9j
:::YWxpZGFkLnNldChmWydkZWZlY3RvJ10pCiAgICAgICAgICAgIEFKVVNURVNbJ2Zv
:::cm1hdG8nXSA9IGNsYXZlX2ZtdAogICAgICAgICAgICBBSlVTVEVTWydjYWxpZGFk
:::J10gPSBzZWxmLmNtYl9jYWxpZGFkLmdldCgpCgogICAgICAgIGRlZiBfZ3VhcmRh
:::cihzZWxmKToKICAgICAgICAgICAgQUpVU1RFU1snZm9ybWF0byddID0gc2VsZi5f
:::Zm10X2FjdHVhbCgpCiAgICAgICAgICAgIEFKVVNURVNbJ2NhbGlkYWQnXSA9IHNl
:::bGYuY21iX2NhbGlkYWQuZ2V0KCkKICAgICAgICAgICAgQUpVU1RFU1snZW1iZWJl
:::ciddID0gYm9vbChzZWxmLnZhcl9lbWJlYmVyLmdldCgpKQogICAgICAgICAgICBB
:::SlVTVEVTWydkZXN0aW5vJ10gPSBzZWxmLmVudF9jYXJwZXRhLmdldCgpLnN0cmlw
:::KCkKICAgICAgICAgICAgdmFsID0gc2VsZi5jbWJfY29va2llcy5nZXQoKQogICAg
:::ICAgICAgICBBSlVTVEVTWydjb29raWVzJ10gPSAoJycgaWYgdmFsLnN0YXJ0c3dp
:::dGgoJ0F1dG9tw6F0aWNvJykgZWxzZQogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgdmFsLnJlcGxhY2UoJ1VzYXIgY29va2llcyBkZSAnLCAnJykKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIC5zdHJpcCgpLmxvd2VyKCkp
:::CiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3RlcygpCgogICAgICAgIGRlZiBfb25f
:::Y2FycGV0YV9lc2NyaXRhKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBwID0g
:::UGF0aChvcy5wYXRoLmV4cGFuZHZhcnMoCiAgICAgICAgICAgICAgICBzZWxmLmVu
:::dF9jYXJwZXRhLmdldCgpLnN0cmlwKCkuc3RyaXAoJyInKSkpCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgICAgICAgICAgICAgQUpVU1RFU1snZGVzdGlubyddID0g
:::c3RyKHApCiAgICAgICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAg
:::ICAgICBleGNlcHQgT1NFcnJvciBhcyBlOgogICAgICAgICAgICAgICAgc2VsZi5f
:::bG9nKGYnTm8gc2UgcHVkbyB1c2FyIGVzYSBjYXJwZXRhOiB7ZX0nLCAnZXJyb3In
:::KQoKICAgICAgICBkZWYgX2NhbWJpYXJfY2FycGV0YShzZWxmKToKICAgICAgICAg
:::ICAgYWN0dWFsID0gc2VsZi5lbnRfY2FycGV0YS5nZXQoKS5zdHJpcCgpIG9yIEFK
:::VVNURVNbJ2Rlc3Rpbm8nXQogICAgICAgICAgICBudWV2YSA9IGZpbGVkaWFsb2cu
:::YXNrZGlyZWN0b3J5KAogICAgICAgICAgICAgICAgdGl0bGU9J0VsaWdlIGxhIGNh
:::cnBldGEgZG9uZGUgZ3VhcmRhciBsYXMgZGVzY2FyZ2FzJywKICAgICAgICAgICAg
:::ICAgIGluaXRpYWxkaXI9YWN0dWFsIGlmIG9zLnBhdGguaXNkaXIoYWN0dWFsKSBl
:::bHNlIHN0cihQYXRoLmhvbWUoKSkpCiAgICAgICAgICAgIGlmIG5vdCBudWV2YToK
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBQYXRoKG51ZXZhKS5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29r
:::PVRydWUpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yIGFzIGU6CiAgICAgICAg
:::ICAgICAgICBtZXNzYWdlYm94LnNob3dlcnJvcignQ2FycGV0YSBubyB2w6FsaWRh
:::Jywgc3RyKGUpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNl
:::bGYuZW50X2NhcnBldGEuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxm
:::LmVudF9jYXJwZXRhLmluc2VydCgwLCBudWV2YSkKICAgICAgICAgICAgQUpVU1RF
:::U1snZGVzdGlubyddID0gbnVldmEKICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVz
:::KCkKICAgICAgICAgICAgc2VsZi5fbG9nKCdDYXJwZXRhIGRlIGd1YXJkYWRvOiAn
:::ICsgbnVldmEsICdncmlzJykKCiAgICAgICAgZGVmIF9hYnJpcl9kZXN0aW5vKHNl
:::bGYpOgogICAgICAgICAgICBwID0gUGF0aChvcy5wYXRoLmV4cGFuZHZhcnMoCiAg
:::ICAgICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmdldCgpLnN0cmlwKCkuc3Ry
:::aXAoJyInKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHAubWtk
:::aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAgICBleGNl
:::cHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgYWJy
:::aXJfY2FycGV0YShwKQoKICAgICAgICBkZWYgX2FsX2NlcnJhcihzZWxmKToKICAg
:::ICAgICAgICAgaWYgc2VsZi5fb2N1cGFkbyBhbmQgbm90IG1lc3NhZ2Vib3guYXNr
:::b2tjYW5jZWwoCiAgICAgICAgICAgICAgICAgICAgJ1NhbGlyJywgJ0hheSB1bmEg
:::dGFyZWEgZW4gY3Vyc28uICcKICAgICAgICAgICAgICAgICAgICAnwr9TZWd1cm8g
:::cXVlIHF1aWVyZXMgc2FsaXI/Jyk6CiAgICAgICAgICAgICAgICByZXR1cm4KICAg
:::ICAgICAgICAgc2VsZi5kZXN0cm95KCkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gcmVnaXN0cm8gKGxv
:::ZykKICAgICAgICBkZWYgX2xvZyhzZWxmLCBtc2csIHRhZz0naW5mbycpOgogICAg
:::ICAgICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdub3JtYWwnKQog
:::ICAgICAgICAgICBuX2xpbmVhcyA9IGludChzZWxmLnR4dF9sb2cuaW5kZXgoJ2Vu
:::ZC0xYycpLnNwbGl0KCcuJylbMF0pCiAgICAgICAgICAgIGlmIG5fbGluZWFzID4g
:::OTAwOgogICAgICAgICAgICAgICAgc2VsZi50eHRfbG9nLmRlbGV0ZSgnMS4wJywg
:::JzIwMC4wJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmluc2VydCgnZW5kJywg
:::c3RyKG1zZykgKyAnXG4nLCB0YWcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5z
:::ZWUoJ2VuZCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoc3Rh
:::dGU9J2Rpc2FibGVkJykKCiAgICAgICAgZGVmIF9saW1waWFyX2xvZyhzZWxmKToK
:::ICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nbm9ybWFs
:::JykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmRlbGV0ZSgnMS4wJywgJ2VuZCcp
:::CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoc3RhdGU9J2Rpc2Fi
:::bGVkJykKCiAgICAgICAgZGVmIF9ib21iZWFyX2NvbGEoc2VsZik6CiAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgIHdoaWxlIFRydWU6CiAgICAgICAgICAg
:::ICAgICAgICAgZXYgPSBzZWxmLmNvbGEuZ2V0X25vd2FpdCgpCiAgICAgICAgICAg
:::ICAgICAgICAgdGlwbyA9IGV2WzBdCiAgICAgICAgICAgICAgICAgICAgaWYgdGlw
:::byA9PSAnbG9nJzoKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fbG9nKGV2
:::WzFdLCBldlsyXSkKICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ3By
:::b2cnOgogICAgICAgICAgICAgICAgICAgICAgICBwY3QsIHRleHRvID0gZXZbMV0s
:::IGV2WzJdCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIHBjdCBpcyBOb25lOgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5zdG9wKCkKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKG1v
:::ZGU9J2luZGV0ZXJtaW5hdGUnKQogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5iYXJyYS5zdGFydCg2MCkKICAgICAgICAgICAgICAgICAgICAgICAgZWxz
:::ZToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuc3RvcCgp
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3Vy
:::ZShtb2RlPSdkZXRlcm1pbmF0ZScpCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBzZWxmLmJhcnJhLmNvbmZpZ3VyZSh2YWx1ZT1tYXgoMCwgbWluKDEwMCwgcGN0
:::KSkpCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25m
:::aWd1cmUodGV4dD10ZXh0bykKICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8g
:::PT0gJ2VzdGltYWNpb24nOgogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmxi
:::bF9lc3RpbWFjaW9uLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRleHQ9ZXZbMV0sIGZnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsnYWNl
:::bnRvJ10pCiAgICAgICAgICAgICAgICAgICAgZWxpZiB0aXBvID09ICdwcmVndW50
:::YXInOgogICAgICAgICAgICAgICAgICAgICAgICAjIHYyLjE0OiBlbCBoaWxvIGRl
:::IGRlc2NhcmdhIHBpZGUgdW5hIGRlY2lzaW9uIGFsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICMgdXN1YXJpbyAocmVpbnRlbnRhciBjb24gY2FsaWRhZCBtYXMgYmFq
:::YSkuIExhCiAgICAgICAgICAgICAgICAgICAgICAgICMgcmVzcHVlc3RhIHZpYWph
:::IHBvciBsYSBjb2xhIHF1ZSB0cmFlIGVsIGV2ZW50by4KICAgICAgICAgICAgICAg
:::ICAgICAgICAgXywgdGl0dWxvLCB0ZXh0bywgcmVzcCA9IGV2CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHIg
:::PSBtZXNzYWdlYm94LmFza3llc25vKHRpdHVsbywgdGV4dG8pCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICByID0gRmFsc2UKICAgICAgICAgICAgICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVzcC5wdXRfbm93YWl0KGJv
:::b2wocikpCiAgICAgICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgICAg
:::ICAgICAgZWxpZiB0aXBvID09ICdmaW4nOgogICAgICAgICAgICAgICAgICAgICAg
:::ICBzZWxmLl9maW5fdGFyZWEoZXZbMV0sIGV2WzJdLCBldlszXSBpZiBsZW4oZXYp
:::ID4gMyBlbHNlICcnKQogICAgICAgICAgICBleGNlcHQgcXVldWUuRW1wdHk6CiAg
:::ICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIHNlbGYuYWZ0ZXIoODAsIHNl
:::bGYuX2JvbWJlYXJfY29sYSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGFyZWFzCiAgICAgICAgZGVm
:::IF9oYWJpbGl0YXJfYWNjaW9uZXMoc2VsZiwgb24pOgogICAgICAgICAgICBlc3Rh
:::ZG8gPSAnbm9ybWFsJyBpZiBvbiBlbHNlICdkaXNhYmxlZCcKICAgICAgICAgICAg
:::Zm9yIGIgaW4gKHNlbGYuYnRuX2Rlc2Nhcmdhciwgc2VsZi5idG5fY29tcHJvYmFy
:::LAogICAgICAgICAgICAgICAgICAgICAgc2VsZi5idG5fZXN0aW1hciwgc2VsZi5i
:::dG5fY2FtYmlhciwgc2VsZi5idG5fYWJyaXIsCiAgICAgICAgICAgICAgICAgICAg
:::ICBzZWxmLmJ0bl9wZWdhciwgc2VsZi5idG5feCk6CiAgICAgICAgICAgICAgICBi
:::LmNvbmZpZ3VyZShzdGF0ZT1lc3RhZG8sIGN1cnNvcj0naGFuZDInIGlmIG9uIGVs
:::c2UgJ2Fycm93JykKCiAgICAgICAgZGVmIF9pbmljaWFyKHNlbGYsIG9iamV0aXZv
:::LCBjZmcsIHRleHRvKToKICAgICAgICAgICAgaWYgc2VsZi5fb2N1cGFkbzoKICAg
:::ICAgICAgICAgICAgIHNlbGYuX2xvZygnWWEgaGF5IHVuYSB0YXJlYSBlbiBjdXJz
:::bzsgZXNwZXJhIGEgcXVlIHRlcm1pbmUuJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAg
:::ICAgICAgIHNlbGYuX29jdXBhZG8gPSBUcnVlCiAgICAgICAgICAgIHNlbGYuX2hh
:::YmlsaXRhcl9hY2Npb25lcyhGYWxzZSkKICAgICAgICAgICAgc2VsZi5sYmxfZXN0
:::YWRvLmNvbmZpZ3VyZSh0ZXh0PXRleHRvKQogICAgICAgICAgICB0aHJlYWRpbmcu
:::VGhyZWFkKHRhcmdldD1vYmpldGl2bywgYXJncz0oY2ZnLCksIGRhZW1vbj1UcnVl
:::KS5zdGFydCgpCiAgICAgICAgICAgIHJldHVybiBUcnVlCgogICAgICAgIGRlZiBf
:::ZmluX3RhcmVhKHNlbGYsIHRpcG8sIG9rLCBtZW5zYWplPScnKToKICAgICAgICAg
:::ICAgc2VsZi5fb2N1cGFkbyA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX2hhYmls
:::aXRhcl9hY2Npb25lcyhUcnVlKQogICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3Ao
:::KQogICAgICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZShtb2RlPSdkZXRlcm1p
:::bmF0ZScpCiAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKHZhbHVlPTAp
:::CiAgICAgICAgICAgIGlmIHRpcG8gPT0gJ2Rlc2NhcmdhJyBhbmQgb2s6CiAgICAg
:::ICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0xpc3Rv
:::LicpCiAgICAgICAgICAgICAgICAjIExhIGRlc2NhcmdhIGZ1ZSBiaWVuOiBzZSBs
:::aW1waWEgbGEgVVJMIHBhcmEgbGEgc2lndWllbnRlLgogICAgICAgICAgICAgICAg
:::c2VsZi5fcmVzZXRfdXJsKCkKICAgICAgICAgICAgZWxpZiBub3Qgb2s6CiAgICAg
:::ICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J1Rlcm1p
:::bmFkbyBjb24gZXJyb3Jlcy4nKQogICAgICAgICAgICAgICAgaWYgdGlwbyA9PSAn
:::ZGVzY2FyZ2EnOgogICAgICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vy
:::cm9yKAogICAgICAgICAgICAgICAgICAgICAgICAnRXJyb3InLCBtZW5zYWplIG9y
:::ICdObyBzZSBwdWRvIGNvbXBsZXRhciBsYSB0YXJlYS4gJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAnUmV2aXNhIGVsIHJlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxl
:::cy4nKQoKICAgICAgICBkZWYgX3VybF92YWxpZGEoc2VsZik6CiAgICAgICAgICAg
:::IGlmIHNlbGYuX2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAgICAgICAgc2VsZi5f
:::bG9nKCdQcmltZXJvIHBlZ2EgbGEgVVJMIGRlbCB2aWRlbyBkZSBZb3VUdWJlLics
:::ICdhdmlzbycpCiAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAg
:::ICB1ID0gc2VsZi5lbnRfdXJsLmdldCgpLnN0cmlwKCkuc3RyaXAoJyInKS5zdHJp
:::cCgiJyIpCiAgICAgICAgICAgIGlmIG5vdCB1OgogICAgICAgICAgICAgICAgc2Vs
:::Zi5fbG9nKCdMYSBVUkwgZXN0w6EgdmFjw61hLicsICdhdmlzbycpCiAgICAgICAg
:::ICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICBpZiBub3QgcmUubWF0Y2go
:::cideaHR0cHM/Oi8vJywgdSwgcmUuSSk6CiAgICAgICAgICAgICAgICBpZiByZS5t
:::YXRjaChyJ153d3dcLicsIHUsIHJlLkkpOgogICAgICAgICAgICAgICAgICAgIHUg
:::PSAnaHR0cHM6Ly8nICsgdQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLl9sb2coJ0VzbyBubyBwYXJlY2UgdW5hIFVSTCAoZGVi
:::ZSBlbXBlemFyIHBvciAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdo
:::dHRwOi8vIG8gaHR0cHM6Ly8pJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAg
:::ICByZXR1cm4gTm9uZQogICAgICAgICAgICAjIE9KTzogYXF1w60gTk8gc2UgcXVp
:::dGEgbGlzdD07IHNpIGxhIFVSTCB0cmFlIHVuYSBwbGF5bGlzdCwKICAgICAgICAg
:::ICAgIyBfYWNjaW9uX2Rlc2NhcmdhciBwcmVndW50YXLDoSBxdcOpIGhhY2VyIGNv
:::biBlbGxhLgogICAgICAgICAgICByZXR1cm4gdQoKICAgICAgICBkZWYgX2FjY2lv
:::bl9lc3RpbWFyKHNlbGYpOgogICAgICAgICAgICB1cmwgPSBzZWxmLl91cmxfdmFs
:::aWRhKCkKICAgICAgICAgICAgaWYgbm90IHVybDoKICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAgICAgICAgICAgY2Zn
:::ID0geyd1cmwnOiB1cmx9CiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5f
:::aGlsb19lc3RpbWFyLCBjZmcsICdFc3RpbWFuZG8gdGFtYcOxby4uLicpCiAgICAg
:::ICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKAogICAgICAgICAg
:::ICAgICAgdGV4dD0nQ2FsY3VsYW5kby4uLicsIGZnPVRFTUFTW3NlbGYuX3RlbWFf
:::YWN0dWFsXVsndGV4dG8yJ10pCgogICAgICAgIGRlZiBfYWNjaW9uX2Rlc2Nhcmdh
:::cihzZWxmKToKICAgICAgICAgICAgdXJsID0gc2VsZi5fdXJsX3ZhbGlkYSgpCiAg
:::ICAgICAgICAgIGlmIG5vdCB1cmw6CiAgICAgICAgICAgICAgICByZXR1cm4KICAg
:::ICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgIHBsYXlsaXN0ID0g
:::RmFsc2UKICAgICAgICAgICAgaWYgZXNfdXJsX3BsYXlsaXN0KHVybCk6CiAgICAg
:::ICAgICAgICAgICByID0gbWVzc2FnZWJveC5hc2t5ZXNub2NhbmNlbCgKICAgICAg
:::ICAgICAgICAgICAgICAnTXVzaWtBTEFOIOKAlCBsaXN0YSBkZSByZXByb2R1Y2Np
:::w7NuJywKICAgICAgICAgICAgICAgICAgICAnRXN0YSBVUkwgcGVydGVuZWNlIGEg
:::dW5hIGxpc3RhIGRlIHJlcHJvZHVjY2nDs24uXG5cbicKICAgICAgICAgICAgICAg
:::ICAgICAnICBTw40gIOKGkiAgZGVzY2FyZ2FyIGxhIHBsYXlsaXN0IGNvbXBsZXRh
:::XG4nCiAgICAgICAgICAgICAgICAgICAgJyAgICAgICAgIChwYXVzYSBkZSAyIHMg
:::ZW50cmUgY2FuY2lvbmVzKVxuJwogICAgICAgICAgICAgICAgICAgICcgIE5PICDi
:::hpIgIGRlc2NhcmdhciBzb2xvIGVzdGEgY2FuY2nDs25cbicKICAgICAgICAgICAg
:::ICAgICAgICAnICBDYW5jZWxhciAg4oaSICBubyBkZXNjYXJnYXIgbmFkYScpCiAg
:::ICAgICAgICAgICAgICBpZiByIGlzIE5vbmU6CiAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5fbG9nKCdEZXNjYXJnYSBjYW5jZWxhZGEuJywgJ2dyaXMnKQogICAgICAg
:::ICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgaWYgcjoKICAgICAg
:::ICAgICAgICAgICAgICBwbGF5bGlzdCA9IFRydWUKICAgICAgICAgICAgICAgIGVs
:::aWYgZXNfc29sb19saXN0YSh1cmwpOgogICAgICAgICAgICAgICAgICAgICMgRXMg
:::dW5hIHBsYXlsaXN0IHB1cmE6IG5vIGhheSAidW5hIGNhbmNpw7NuIiBhaMOtCiAg
:::ICAgICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdFc2EgVVJMIGVzIHVuYSBsaXN0
:::YSBjb21wbGV0YTsgc2UgZGVzY2FyZ2Fyw6EgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnZW50ZXJhLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICAg
:::ICAgcGxheWxpc3QgPSBUcnVlCiAgICAgICAgICAgIGNmZyA9IHsndXJsJzogdXJs
:::LCAncGxheWxpc3QnOiBwbGF5bGlzdH0KICAgICAgICAgICAgc2VsZi5faW5pY2lh
:::cihzZWxmLl9oaWxvX2Rlc2NhcmdhciwgY2ZnLCAnRGVzY2FyZ2FuZG8uLi4nKQoK
:::ICAgICAgICBkZWYgX2FjY2lvbl9jb21wcm9iYXIoc2VsZik6CiAgICAgICAgICAg
:::IHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYu
:::X2hpbG9fY29tcHJvYmFyLCB7fSwKICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::Q29tcHJvYmFuZG8gbGEgY2FycGV0YS4uLicpCgogICAgICAgIGRlZiBfYWNjaW9u
:::X2FjdHVhbGl6YXIoc2VsZik6CiAgICAgICAgICAgIGlmIG5vdCBZVF9ETFA6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxh
:::ZG87IGVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdEZXNjYXJn
:::YWRvck11c2ljYS5iYXQuJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fYWN0dWFsaXph
:::ciwge30sICdBY3R1YWxpemFuZG8geXQtZGxwLi4uJykKCiAgICAgICAgIyAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGls
:::b3MKICAgICAgICBkZWYgX2hpbG9fZXN0aW1hcihzZWxmLCBjZmcpOgogICAgICAg
:::ICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9
:::J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkp
:::CgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpZiBZVF9ETFAgaXMg
:::Tm9uZToKICAgICAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBp
:::bnN0YWxhZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAnRGVz
:::Y2FyZ2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQog
:::ICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICd5dC1k
:::bHAgbm8gZGlzcG9uaWJsZScpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICAgICAgbG9nKCdPYnRlbmllbmRvIGluZm9ybWFjacOzbiBkZWwg
:::dmlkZW8uLi4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICBvID0geydxdWlldCc6
:::IFRydWUsICdub193YXJuaW5ncyc6IFRydWUsICdub3BsYXlsaXN0JzogVHJ1ZSwK
:::ICAgICAgICAgICAgICAgICAgICAgJ3NvY2tldF90aW1lb3V0JzogMzAsICdsb2dn
:::ZXInOiBSRUdJU1RST30KICAgICAgICAgICAgICAgIF9hbnRpX2JvdChvKQogICAg
:::ICAgICAgICAgICAgaWYgZXNfdXJsX3BsYXlsaXN0KGNmZ1sndXJsJ10pOgogICAg
:::ICAgICAgICAgICAgICAgIGxvZygnKGxhIFVSTCBjb250aWVuZSB1bmEgcGxheWxp
:::c3Q6IGxhIGVzdGltYWNpw7NuIGVzICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::J3NvbG8gZGVsIHZpZGVvIHBlZ2FkbyknLCAnZ3JpcycpCiAgICAgICAgICAgICAg
:::ICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAg
:::ICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKGNmZ1sndXJsJ10sIGRvd25s
:::b2FkPUZhbHNlKQogICAgICAgICAgICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0
:::aW9uJykKICAgICAgICAgICAgICAgIGlmIG5vdCBkdXI6CiAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCdObyBzZSBwdWRvIG9idGVuZXIgbGEgZHVyYWNpw7NuIGRlbCB2
:::aWRlby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::ZXN0aW1hY2lvbicsICdTaW4gZGF0b3MgcGFyYSBlc3RpbWFyJykpCiAgICAgICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBjbGF2ZSA9IHNlbGYu
:::X2ZtdF9hY3R1YWxfc29sbyhBSlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKSkK
:::ICAgICAgICAgICAgICAgIHRhbSA9IGVzdGltYXJfYnl0ZXMoZHVyLCBjbGF2ZSwg
:::QUpVU1RFUy5nZXQoJ2NhbGlkYWQnKSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgYm9vbChBSlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUpKSkK
:::ICAgICAgICAgICAgICAgIHRpdHVsbyA9IHN0cihpbmZvLmdldCgndGl0bGUnKSBv
:::ciAnJylbOjcwXQogICAgICAgICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygn4pmqICcgKyB0aXR1bG8sICd0aXR1bG8nKQogICAgICAg
:::ICAgICAgICAgdGV4dG8gPSAoZid+e3RhbSAvIDEwNDg1NzY6LjFmfSBNQiDCtyAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICBmJ2R1cmFjacOzbiB7Zm10X3RpZW0o
:::ZHVyKX0gwrcgJwogICAgICAgICAgICAgICAgICAgICAgICAgZid7Y2xhdmV9IHtB
:::SlVTVEVTLmdldCgiY2FsaWRhZCIsICIiKX0nLnJzdHJpcCgpKQogICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgdGV4dG8pKQogICAgICAgICAg
:::ICAgICAgbG9nKCdFc3RpbWFjacOzbjogJyArIHRleHRvLCAnb2snKQogICAgICAg
:::ICAgICAgICAgbG9nKCdFbCB0YW1hw7FvIHJlYWwgcHVlZGUgdmFyaWFyIGFsZ28g
:::c2Vnw7puIGxhIGZ1ZW50ZS4nLAogICAgICAgICAgICAgICAgICAgICdncmlzJykK
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAg
:::ICAgbG9nKGYnTm8gc2UgcHVkbyBlc3RpbWFyOiB7c2VsZi5fbXNnX2Vycm9yKGUp
:::fScsICdlcnJvcicpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNp
:::b24nLCAnTm8gc2UgcHVkbyBlc3RpbWFyJykpCiAgICAgICAgICAgIGZpbmFsbHk6
:::CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdlc3RpbWFjaW9uJywg
:::VHJ1ZSwgJycpKQoKICAgICAgICBkZWYgX2ZtdF9hY3R1YWxfc29sbyhzZWxmLCBj
:::bGF2ZSk6CiAgICAgICAgICAgIHJldHVybiBjbGF2ZSBpZiBjbGF2ZSBpbiBGT1JN
:::QVRPUyBlbHNlICdBQUMnCgogICAgICAgIGRlZiBfZGVzY2FyZ2FyX3VuYShzZWxm
:::LCB1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgY29sYSk6CiAgICAgICAgICAgICIiIkRl
:::c2NhcmdhIHkgY29udmllcnRlIFVOQSBVUkwuIERldnVlbHZlIGVsIFBhdGggZmlu
:::YWwgbyBOb25lLiIiIgogICAgICAgICAgICBpZiBjbGF2ZSA9PSAnV01BJzoKICAg
:::ICAgICAgICAgICAgIHJldHVybiBkZXNjYXJnYXJfd21hKHVybCwgY2FsaWRhZF9h
:::cmcsIGRlc3Rpbm8sIGVtYmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBjb2xhKVsxXQogICAgICAgICAgICBpZiBjbGF2ZSA9PSAnQVZJ
:::JzoKICAgICAgICAgICAgICAgIHJldHVybiBkZXNjYXJnYXJfYXZpKHVybCwgZGVz
:::dGlubywgY29sYSlbMV0KICAgICAgICAgICAgcmV0dXJuIGRlc2Nhcmdhcl9hdWRp
:::byh1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywgZGVzdGlubywgZW1iZWJlciwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKVsxXQoKICAgICAg
:::ICBkZWYgX2Rlc2Nhcmdhcl9wbGF5bGlzdChzZWxmLCB1cmwsIGNsYXZlLCBjYWxp
:::ZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBkZXN0aW5vLCBjb2xhKToKICAgICAgICAgICAgIiIiQmFqYSB1bmEgbGlzdGEg
:::ZW50ZXJhLCBjb24gMiBzIGRlIGRlc2NhbnNvIGVudHJlIGNhbmNpb25lcwogICAg
:::ICAgICAgICBwYXJhIG5vIHNhdHVyYXIgYSBZb3VUdWJlLiBEZXZ1ZWx2ZSAoZGVz
:::Y2FyZ2FkYXMsIHRvdGFsKS4iIiIKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdp
:::bmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoK
:::ICAgICAgICAgICAgbG9nKCdMZXllbmRvIGxhIGxpc3RhIGRlIHJlcHJvZHVjY2nD
:::s24uLi4nLCAnZ3JpcycpCiAgICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwg
:::J25vX3dhcm5pbmdzJzogVHJ1ZSwKICAgICAgICAgICAgICAgICAnZXh0cmFjdF9m
:::bGF0JzogJ2luX3BsYXlsaXN0JywgJ3NvY2tldF90aW1lb3V0JzogMzAsCiAgICAg
:::ICAgICAgICAgICAgJ2xvZ2dlcic6IFJFR0lTVFJPfQogICAgICAgICAgICBfYW50
:::aV9ib3QobykKICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8pIGFz
:::IHlkbDoKICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVy
:::bCwgZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgIGVudHJhZGFzID0gbGlzdChp
:::bmZvLmdldCgnZW50cmllcycpIG9yIFtdKQogICAgICAgICAgICBpZiBub3QgZW50
:::cmFkYXM6CiAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHZpbyBuaW5ndW5hIGNh
:::bmNpw7NuIGVuIGxhIGxpc3RhOyBzZSBpbnRlbnRhICcKICAgICAgICAgICAgICAg
:::ICAgICAnY29tbyB2aWRlbyBzdWVsdG8uJywgJ2F2aXNvJykKICAgICAgICAgICAg
:::ICAgIGFyY2hpdm8gPSBzZWxmLl9kZXNjYXJnYXJfdW5hKHNpbl9wbGF5bGlzdCh1
:::cmwpWzBdLCBjbGF2ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY29sYSkK
:::ICAgICAgICAgICAgICAgIHJldHVybiAoMSBpZiBhcmNoaXZvIGVsc2UgMCksIDEK
:::ICAgICAgICAgICAgdGl0dWxvX3BsID0gc3RyKGluZm8uZ2V0KCd0aXRsZScpIG9y
:::ICdsaXN0YScpWzo3MF0KICAgICAgICAgICAgdG90YWwgPSBsZW4oZW50cmFkYXMp
:::CiAgICAgICAgICAgIGxvZyhmJ1BsYXlsaXN0IMKre3RpdHVsb19wbH3CuyDigJQg
:::e3RvdGFsfSB2w61kZW8ocykuJywgJ3RpdHVsbycpCiAgICAgICAgICAgIG9rYXMg
:::PSAwCiAgICAgICAgICAgIGZhbGxvcyA9IFtdCiAgICAgICAgICAgIGZvciBpLCBl
:::IGluIGVudW1lcmF0ZShlbnRyYWRhcyk6CiAgICAgICAgICAgICAgICB1ID0gc3Ry
:::KGUuZ2V0KCd3ZWJwYWdlX3VybCcpIG9yIGUuZ2V0KCd1cmwnKSBvciAnJykKICAg
:::ICAgICAgICAgICAgIGlmIHUgYW5kIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToK
:::ICAgICAgICAgICAgICAgICAgICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29t
:::L3dhdGNoP3Y9JyArIHUKICAgICAgICAgICAgICAgIGlmIG5vdCB1IGFuZCBlLmdl
:::dCgnaWQnKToKICAgICAgICAgICAgICAgICAgICB1ID0gJ2h0dHBzOi8vd3d3Lnlv
:::dXR1YmUuY29tL3dhdGNoP3Y9JyArIHN0cihlWydpZCddKQogICAgICAgICAgICAg
:::ICAgdGl0ID0gc3RyKGUuZ2V0KCd0aXRsZScpIG9yIHUgb3IgJz8nKVs6NzBdCiAg
:::ICAgICAgICAgICAgICBpZiBpOgogICAgICAgICAgICAgICAgICAgIHRpbWUuc2xl
:::ZXAoMikgICAjIGRlc2NhbnNvIGVudHJlIGNhbmNpb25lcwogICAgICAgICAgICAg
:::ICAgbG9nKGYnW3tpICsgMX0ve3RvdGFsfV0g4pmqIHt0aXR9JywgJ3RpdHVsbycp
:::CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgYXJjaGl2
:::byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEodSwgY2xhdmUsIGNhbGlkYWRfYXJnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGVtYmViZXIsIGRlc3Rpbm8sIGNvbGEpCiAgICAgICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uIGFzIGUyOgogICAgICAgICAgICAgICAgICAgIGlmIF9lc19yZXN0
:::cmljY2lvbl9lZGFkKHN0cihlMikpOgogICAgICAgICAgICAgICAgICAgICAgICAj
:::IHYyLjE1OiB2aWRlbyByZXN0cmluZ2lkbyBwb3IgZWRhZDogbmluZ3VuYSB2w61h
:::CiAgICAgICAgICAgICAgICAgICAgICAgICMgc2lydmUgc2luIHNlc2nDs24gYWJp
:::ZXJ0YS4gU2Ugc2FsdGEgY29uIGF2aXNvCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICMgY2xhcm8geSBsYSBsaXN0YSBzaWd1ZSBjb24gbGFzIGRlbcOhcyBjYW5jaW9u
:::ZXMuCiAgICAgICAgICAgICAgICAgICAgICAgIGxvZyhmJ+KcliBbe2kgKyAxfS97
:::dG90YWx9XSB7dGl0fTogdGllbmUgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ1JFU1RSSUNDScOTTiBERSBFREFEOyBZb3VUdWJlIG5vIGRlamEgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2JhamFybGEgc2luIHNlc2nDs24gYWJp
:::ZXJ0YS4gQnVzY2Egb3RyYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::dmVyc2nDs24gc2luIGxhIHJlc3RyaWNjacOzbi4nLCAnZXJyb3InKQogICAgICAg
:::ICAgICAgICAgICAgICAgICBmYWxsb3MuYXBwZW5kKHRpdCArICcgKHJlc3RyaWNj
:::acOzbiBkZSBlZGFkKScpCiAgICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVl
:::CiAgICAgICAgICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlMikp
:::OgogICAgICAgICAgICAgICAgICAgICAgICAjIGJsb3F1ZW8gYW50aS1ib3Q6IGFi
:::b3J0YXIgcGFyYSBxdWUgZWwgcmVpbnRlbnRvCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICMgYXV0b23DoXRpY28gZGUgX2hpbG9fZGVzY2FyZ2FyIHNlIGVuY2FyZ3Vl
:::CiAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgICAgICAg
:::ICAgYXJjaGl2byA9IE5vbmUKICAgICAgICAgICAgICAgICAgICBsb2coZifinJYg
:::W3tpICsgMX0ve3RvdGFsfV0gRmFsbMOzOiB7c2VsZi5fbXNnX2Vycm9yKGUyKX0n
:::LAogICAgICAgICAgICAgICAgICAgICAgICAnZXJyb3InKQogICAgICAgICAgICAg
:::ICAgaWYgYXJjaGl2byBhbmQgUGF0aChhcmNoaXZvKS5leGlzdHMoKToKICAgICAg
:::ICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9
:::IGZtdF90YW0oUGF0aChhcmNoaXZvKS5zdGF0KCkuc3Rfc2l6ZSkKICAgICAgICAg
:::ICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgdGFtID0gJz8nCiAgICAgICAgICAgICAgICAgICAgbG9nKGYnICAg4pyUIHtQ
:::YXRoKGFyY2hpdm8pLm5hbWV9ICAoe3RhbX0pJwogICAgICAgICAgICAgICAgICAg
:::ICAgICBmJ3t0ZXh0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyl9JywgJ29r
:::JykKICAgICAgICAgICAgICAgICAgICBva2FzICs9IDEKICAgICAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgZmFsbG9zLmFwcGVuZCh0aXQpCiAg
:::ICAgICAgICAgIGxvZyhmJ1BsYXlsaXN0IHRlcm1pbmFkYToge29rYXN9IGRlIHt0
:::b3RhbH0gZGVzY2FyZ2FkYShzKS4nLAogICAgICAgICAgICAgICAgJ29rJyBpZiBu
:::b3QgZmFsbG9zIGVsc2UgJ2F2aXNvJykKICAgICAgICAgICAgaWYgZmFsbG9zOgog
:::ICAgICAgICAgICAgICAgbG9nKCdTaW4gZGVzY2FyZ2FyOiAnCiAgICAgICAgICAg
:::ICAgICAgICAgKyAnIMK3ICcuam9pbihmWzo0MF0gZm9yIGYgaW4gZmFsbG9zWzo4
:::XSkKICAgICAgICAgICAgICAgICAgICArICgnLi4uJyBpZiBsZW4oZmFsbG9zKSA+
:::IDggZWxzZSAnJyksICdncmlzJykKICAgICAgICAgICAgcmV0dXJuIG9rYXMsIHRv
:::dGFsCgogICAgICAgIGRlZiBfaGlsb19kZXNjYXJnYXIoc2VsZiwgY2ZnKToKICAg
:::ICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyht
:::LCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0s
:::IHQpKQoKICAgICAgICAgICAgdXJsID0gY2ZnWyd1cmwnXQogICAgICAgICAgICBj
:::bGF2ZSA9IHNlbGYuX2ZtdF9hY3R1YWxfc29sbyhBSlVTVEVTLmdldCgnZm9ybWF0
:::bycsICdBQUMnKSkKICAgICAgICAgICAgY2FsaWRhZCA9IEFKVVNURVMuZ2V0KCdj
:::YWxpZGFkJywgJzEyOGsnKQogICAgICAgICAgICBlbWJlYmVyID0gYm9vbChBSlVT
:::VEVTLmdldCgnZW1iZWJlcicsIFRydWUpKQogICAgICAgICAgICBkZXN0aW5vID0g
:::UGF0aChvcy5wYXRoLmV4cGFuZHZhcnMoCiAgICAgICAgICAgICAgICBzdHIoQUpV
:::U1RFUy5nZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVmZWN0bygpKSkpKQog
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9u
:::ZToKICAgICAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0
:::YWxhZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2Fy
:::Z2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAg
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFs
:::c2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICd5dC1kbHAgbm8gZXN0
:::w6EgaW5zdGFsYWRvLicpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICAgICAgZGVzdGluby5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29r
:::PVRydWUpCiAgICAgICAgICAgICAgICBpZiBjbGF2ZSBpbiAoJ0ZMQUMnLCAnV0FW
:::Jyk6CiAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcgPSAnMCcKICAgICAg
:::ICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcg
:::PSAocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBvciAoJzEyOCcgaWYgY2xhdmUgPT0g
:::J0FBQycgZWxzZSAnMzIwJykpCiAgICAgICAgICAgICAgICBpZiBjZmcuZ2V0KCdw
:::bGF5bGlzdCcpOgogICAgICAgICAgICAgICAgICAgIG9rYXMsIHRvdGFsID0gc2Vs
:::Zi5fZGVzY2FyZ2FyX3BsYXlsaXN0KAogICAgICAgICAgICAgICAgICAgICAgICB1
:::cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywgY29sYSkK
:::ICAgICAgICAgICAgICAgICAgICBpZiBva2FzIGFuZCBva2FzID09IHRvdGFsOgog
:::ICAgICAgICAgICAgICAgICAgICAgICBsb2coZidDYXJwZXRhOiB7ZGVzdGlub30n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmlu
:::JywgJ2Rlc2NhcmdhJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGYnU2UgZGVzY2FyZ2Fyb24ge29rYXN9
:::IGRlIHt0b3RhbH0gZGUgbGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J3BsYXlsaXN0LiBMYSBVUkwgbm8gc2UgaGEgYm9ycmFkbyBwb3Igc2kgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ3F1aWVyZXMgcmVpbnRlbnRhcmxvLicp
:::KQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgdXJs
:::X3VuaWNhID0gc2luX3BsYXlsaXN0KHVybClbMF0KICAgICAgICAgICAgICAgICMg
:::djIuMTU6IGVzY2FsZXJhIGF1dG9tw6F0aWNhIGRlIHJlaW50ZW50b3M6IHByaW1l
:::cm8gbGEKICAgICAgICAgICAgICAgICMgdsOtYSBjbMOhc2ljYSBkZSBsYSB2Mi44
:::OyBzaSBZb3VUdWJlIHBpZGUgY29uZmlybWFjacOzbiwKICAgICAgICAgICAgICAg
:::ICMgbGFzIHbDrWFzIG3Ds3ZpbGVzIGRlIGxhIHYyLjkuIExhIHJlc3RyaWNjacOz
:::biBkZSBlZGFkIHNlCiAgICAgICAgICAgICAgICAjIGRldGVjdGEgYXBhcnRlIChy
:::ZWludGVudGFyIG5vIHNpcnZlKSBjb24gc3UgYXZpc28uCiAgICAgICAgICAgICAg
:::ICBhcmNoaXZvLCBjbGFzZSwgbXNnX2VyciA9IGRlc2NhcmdhX2Nvbl9lc2NhbGVy
:::YSgKICAgICAgICAgICAgICAgICAgICBzZWxmLCB1cmxfdW5pY2EsIGNsYXZlLCBj
:::YWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAg
:::ICBjb2xhKQogICAgICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgUGF0aChhcmNo
:::aXZvKS5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0gUGF0
:::aChhcmNoaXZvKQogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgICAgICAgICAgdGFtID0gZm10X3RhbShhcmNoaXZvLnN0YXQoKS5zdF9zaXpl
:::KQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAg
:::ICAgICAgICAgICAgICB0YW0gPSAnPycKICAgICAgICAgICAgICAgICAgICBsb2co
:::ZifinJQgwqFMaXN0byEgIHthcmNoaXZvLm5hbWV9ICAoe3RhbX0pJwogICAgICAg
:::ICAgICAgICAgICAgICAgICBmJ3t0ZXh0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFk
:::X2FyZyl9JywgJ29rJykKICAgICAgICAgICAgICAgICAgICAjIHYyLjE0OiBzaSBx
:::dWVkbyBjb24gY2FsaWRhZCBtYXMgYmFqYSBxdWUgbGEgcGVkaWRhLAogICAgICAg
:::ICAgICAgICAgICAgICMgcHJlZ3VudGFyIHNpIHNlIHJlaW50ZW50YSBwb3Igb3Ry
:::YXMgdmlhcyAocXVlZGFyYQogICAgICAgICAgICAgICAgICAgICMgY29uIGxhIG1l
:::am9yIGRlIGxhcyBkb3MpIG8gc2UgY29uc2VydmEgZXN0YS4KICAgICAgICAgICAg
:::ICAgICAgICBhcmNoaXZvID0gcmVpbnRlbnRvX2NhbGlkYWQoCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYsIHVybF91bmljYSwgY2xhdmUsIGNhbGlkYWRfYXJn
:::LCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAgICBkZXN0aW5vLCBhcmNo
:::aXZvLCBjb2xhKQogICAgICAgICAgICAgICAgICAgIGxvZyhmJ0NhcnBldGE6IHth
:::cmNoaXZvLnBhcmVudH0nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBUcnVlLCAnJykpCiAgICAgICAgICAg
:::ICAgICBlbGlmIGNsYXNlID09ICdlZGFkJzoKICAgICAgICAgICAgICAgICAgICBs
:::b2coJ+KcliBObyBzZSBwdWVkZSBkZXNjYXJnYXI6IGVsIHZpZGVvIHRpZW5lICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ1JFU1RSSUNDScOTTiBERSBFREFELiBO
:::byBlcyB1biBmYWxsbyBkZSBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICdh
:::cHA6IFlvdVR1YmUgbm8gZGVqYSBiYWphciBlc2UgdmlkZW8gc2luIHVuYSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICdzZXNpw7NuIGFiaWVydGEuJywgJ2Vycm9y
:::JykKICAgICAgICAgICAgICAgICAgICBsb2coJ1F1w6kgaGFjZXI6IGJ1c2NhIG90
:::cmEgdmVyc2nDs24gZGUgbGEgY2FuY2nDs24gJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAnc2luIHJlc3RyaWNjacOzbiBkZSBlZGFkIChseXJpYyB2aWRlbywgcmFk
:::aW8gJwogICAgICAgICAgICAgICAgICAgICAgICAnZWRpdCwgb3RybyBjYW5hbCkg
:::eSBkZXNjYXJnYSBlc2EuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGxv
:::ZygnU2kgdGllbmVzIHNlc2nDs24gYWJpZXJ0YSBlbiB0dSBuYXZlZ2Fkb3IsICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2VsaWdlIMKrVXNhciBjb29raWVzIGRl
:::IC4uLsK7IGVuIMKrU2kgWW91VHViZSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdibG9xdWVhOsK7IHkgdnVlbHZlIGEgaW50ZW50YXJsbzogY29uIHR1IHNlc2nD
:::s24gJwogICAgICAgICAgICAgICAgICAgICAgICAnYWJpZXJ0YSBZb3VUdWJlIHN1
:::ZWxlIGRlamFyIGRlc2NhcmdhcmxvLicsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdncmlzJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdk
:::ZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::RWwgdmlkZW8gdGllbmUgcmVzdHJpY2Npw7NuIGRlIGVkYWQ6IG5vIHNlICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3B1ZWRlIGRlc2Nhcmdhci4gQnVz
:::Y2Egb3RybyB2aWRlbyBzaW4gbGEgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAncmVzdHJpY2Npw7NuLicpKQogICAgICAgICAgICAgICAgZWxpZiBjbGFz
:::ZSA9PSAnYm90JzoKICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBZb3VUdWJl
:::IHBpZGnDsyB2ZXJpZmljYWNpw7NuIHBvciB0b2RhcyBsYXMgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAndsOtYXM6ICcgKyAobXNnX2VyciBvciAnJylbOjI1MF0s
:::ICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgbG9nKCdTb2x1Y2nDs24gZmlh
:::YmxlOiBlbiDCq1NpIFlvdVR1YmUgYmxvcXVlYTrCuyAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICdlbGlnZSBVc2FyIGNvb2tpZXMgZGUgRmlyZWZveCAobyB0dSBu
:::YXZlZ2Fkb3IpICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3kgcmVpbnRlbnRh
:::OiBjb24gdHUgc2VzacOzbiBhYmllcnRhIFlvdVR1YmUgbm8gJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAndnVlbHZlIGEgcGVkaXIgdmVyaWZpY2FjacOzbi4nLCAn
:::Z3JpcycpCiAgICAgICAgICAgICAgICAgICAgbG9nKCdUYW1iacOpbiBzdWVsZW4g
:::ZnVuY2lvbmFyOiBlc3BlcmFyIHVub3MgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAnbWludXRvcywgcHVsc2FyIEN0cmwrVSAoYWN0dWFsaXphciB5dC1kbHApIG8g
:::JwogICAgICAgICAgICAgICAgICAgICAgICAncHJvYmFyIGNvbiBvdHJhIHJlZCAo
:::ZWwgd2lmaSBkZSBjYXNhKS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAg
:::Y29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRlc2Nh
:::cmdhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJyh2ZXJpZmljYWNp
:::w7NuIGRlIFlvdVR1YmUpLiBSZXZpc2EgZWwgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAncmVnaXN0cm8uJykpCiAgICAgICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIE5vIHNlIHB1ZG8gZGVzY2FyZ2Fy
:::OiAnICsgKG1zZ19lcnIgb3IgJycpCiAgICAgICAgICAgICAgICAgICAgICAgIFs6
:::MjUwXSwgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBsb2coJ1NlIHByb2LD
:::syBhdXRvbcOhdGljYW1lbnRlIHBvciB0b2RhcyBsYXMgdsOtYXMgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAnaW50ZXJuYXMuIENvbnNlam9zOiByZXZpc2EgbGEg
:::VVJMIHkgdHUgJwogICAgICAgICAgICAgICAgICAgICAgICAnY29uZXhpw7NuOyBz
:::aSBZb3VUdWJlIGNhbWJpw7MgYWxnbywgcHVsc2EgQ3RybCtVICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgJyhhY3R1YWxpemFyIHl0LWRscCkgeSByZWludGVudGEu
:::JywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywg
:::J2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdObyBzZSBwdWRvIGNvbXBsZXRhciBsYSBkZXNjYXJnYS4gUmV2aXNhICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VsIHJlZ2lzdHJvIHBhcmEgbcOh
:::cyBkZXRhbGxlcy4nKSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBl
:::OgogICAgICAgICAgICAgICAgbm9tYnJlX2V4YyA9IHR5cGUoZSkuX19uYW1lX18K
:::ICAgICAgICAgICAgICAgIGlmIG5vbWJyZV9leGMgPT0gJ0Rvd25sb2FkRXJyb3In
:::OgogICAgICAgICAgICAgICAgICAgIGxpbmVhcyA9IFtsIGZvciBsIGluIHN0cihl
:::KS5zdHJpcCgpLnNwbGl0bGluZXMoKSBpZiBsLnN0cmlwKCldCiAgICAgICAgICAg
:::ICAgICAgICAgbXNnID0gbGluZWFzWzBdWzozMDBdIGlmIGxpbmVhcyBlbHNlICdl
:::cnJvciBkZXNjb25vY2lkbycKICAgICAgICAgICAgICAgICAgICBpZiBfZXNfYmxv
:::cXVlb19ib3Qoc3RyKGUpKToKICAgICAgICAgICAgICAgICAgICAgICAgaWYgX0FO
:::VElfQk9UWydjb21ibyddID09IDA6CiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ1lvdVR1YmUgZXN0w6EgcGlkaWVuZG8gdmVyaWZpY2FjacOzbiAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2FudGktYm90IHBhcmEgZXN0
:::YSByZWQuIFJlaW50ZW50YW5kbyBjb24gJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICd1bmEgdsOtYSBpbnRlcm5hIGFsdGVybmF0aXZhLi4uJywgJ2F2
:::aXNvJykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIF9BTlRJX0JPVFsnY29t
:::Ym8nXSA9IDEKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICB0aW1lLnNsZWVwKDMpICAgIyByZXNw
:::aXJvIHBhcmEgZWwgNDI5CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5faGlsb19kZXNjYXJnYXIoY2ZnKQogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgICAgICAgICAgICAgZmlu
:::YWxseToKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBfQU5USV9CT1Rb
:::J2NvbWJvJ10gPSAwCiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIFlv
:::dVR1YmUgc2lndWUgcGlkaWVuZG8gdmVyaWZpY2FjacOzbjogJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgKyBtc2csICdlcnJvcicpCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGxvZygnU29sdWNpw7NuIGZpYWJsZTogZW4gwqtTaSBZb3VUdWJl
:::IGJsb3F1ZWE6wrsgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VsaWdl
:::IFVzYXIgY29va2llcyBkZSBGaXJlZm94IChvIHR1ICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICduYXZlZ2Fkb3IpIHkgcmVpbnRlbnRhOiBjb24gdHUgc2Vz
:::acOzbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYWJpZXJ0YSBZb3VU
:::dWJlIG5vIHZ1ZWx2ZSBhIHBlZGlyICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICd2ZXJpZmljYWNpw7NuLicsICdncmlzJykKICAgICAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCdUYW1iacOpbiBzdWVsZW4gZnVuY2lvbmFyOiBlc3BlcmFyIHVu
:::b3MgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ21pbnV0b3MsIHB1bHNh
:::ciBDdHJsK1UgKGFjdHVhbGl6YXIgeXQtZGxwKSAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnbyBwcm9iYXIgY29uIG90cmEgcmVkIChlbCB3aWZpIGRlIGNh
:::c2EpLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZ3JpcycpCiAgICAg
:::ICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAgbG9n
:::KCfinJYgTm8gc2UgcHVkbyBkZXNjYXJnYXI6ICcgKyBtc2csICdlcnJvcicpCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIGxvZygnQ29uc2Vqb3M6IHJldmlzYSBsYSBV
:::UkwgeSB0dSBjb25leGnDs247IHNpICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdZb3VUdWJlIGNhbWJpw7MgYWxnbywgcHVsc2EgQ3RybCtVICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICcoYWN0dWFsaXphciB5dC1kbHApIHkgcmVp
:::bnRlbnRhLicsICdncmlzJykKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKGYn4pyWIEVycm9yIGluZXNwZXJhZG8gKHtub21icmVf
:::ZXhjfSk6IHtlfScsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgdGIgPSB0
:::cmFjZWJhY2suZm9ybWF0X2V4YyhsaW1pdD0zKQogICAgICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgd2l0aCBvcGVuKExPR19FUlJP
:::UkVTLCAnYScsIGVuY29kaW5nPSd1dGYtOCcpIGFzIGZoOgogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgZmgud3JpdGUodGIgKyAnXG4nKQogICAgICAgICAgICAg
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHBhc3MKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2Nhcmdh
:::JywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ05vIHNlIHB1ZG8g
:::Y29tcGxldGFyIGxhIGRlc2NhcmdhLiBSZXZpc2EgZWwgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICdyZWdpc3RybyBwYXJhIG3DoXMgZGV0YWxsZXMuJykpCgog
:::ICAgICAgIGRlZiBfaGlsb19jb21wcm9iYXIoc2VsZiwgY2ZnKToKICAgICAgICAg
:::ICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdp
:::bmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoK
:::ICAgICAgICAgICAgY2FycGV0YSA9IFBhdGgob3MucGF0aC5leHBhbmR2YXJzKAog
:::ICAgICAgICAgICAgICAgc3RyKEFKVVNURVMuZ2V0KCdkZXN0aW5vJywgX2Rlc3Rp
:::bm9fcG9yX2RlZmVjdG8oKSkpKSkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgaWYgbm90IGNhcnBldGEuaXNfZGlyKCk6CiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKGYnTGEgY2FycGV0YSB0b2RhdsOtYSBubyBleGlzdGU6IHtjYXJwZXRh
:::fScsICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4n
:::LCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgICAg
:::IHJldHVybgogICAgICAgICAgICAgICAgaWYgRkZQUk9CRSBpcyBOb25lOgogICAg
:::ICAgICAgICAgICAgICAgIGxvZygnZmZwcm9iZSBubyBlc3TDoSBkaXNwb25pYmxl
:::ICh2aWVuZSBjb24gRkZtcGVnKS4gJwogICAgICAgICAgICAgICAgICAgICAgICAn
:::RWplY3V0YSBEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLics
:::CiAgICAgICAgICAgICAgICAgICAgICAgICdlcnJvcicpCiAgICAgICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycp
:::KQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgZXh0
:::cyA9ICgnLm00YScsICcubXAzJywgJy5mbGFjJywgJy53YXYnLCAnLndtYScsICcu
:::YXZpJykKICAgICAgICAgICAgICAgIGFyY2hpdm9zID0gW3AgZm9yIHAgaW4gc29y
:::dGVkKGNhcnBldGEucmdsb2IoJyonKSkKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGlmIHAuaXNfZmlsZSgpIGFuZCBwLnN1ZmZpeC5sb3dlcigpIGluIGV4dHMK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFuZCAnX3RtcCcgbm90IGluIHAu
:::cGFydHNdCiAgICAgICAgICAgICAgICBsb2coZidDb21wcm9iYW5kbyB7bGVuKGFy
:::Y2hpdm9zKX0gYXJjaGl2byhzKSBlbiAnCiAgICAgICAgICAgICAgICAgICAgZid7
:::Y2FycGV0YX0gLi4uJywgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICBpZiBub3Qg
:::YXJjaGl2b3M6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdObyBoYXkgYXJjaGl2
:::b3MgZGUgYXVkaW8gbyB2aWRlbyB0b2RhdsOtYS4nLCAnZ3JpcycpCiAgICAgICAg
:::ICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1
:::ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAg
:::ICAgdG90YWwgPSAwCiAgICAgICAgICAgICAgICBiYWphcyA9IDAKICAgICAgICAg
:::ICAgICAgIGZvciBwIGluIGFyY2hpdm9zOgogICAgICAgICAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgICAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgW3N0cihGRlBST0JFKSwgJy12Jywg
:::J2Vycm9yJywgJy1zaG93X2VudHJpZXMnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdmb3JtYXQ9Yml0X3JhdGUsZHVyYXRpb24sc2l6ZScsICctb2YnLCAn
:::anNvbicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RyKHApXSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUs
:::IHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICB0ZXh0PVRydWUsIGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFj
:::ZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0aW1lb3V0PTMwKQogICAg
:::ICAgICAgICAgICAgICAgICAgICBkYXRvcyA9IGpzb24ubG9hZHMoci5zdGRvdXQg
:::b3IgJ3t9JykuZ2V0KCdmb3JtYXQnLCB7fSkKICAgICAgICAgICAgICAgICAgICAg
:::ICAga2JwcyA9IGludChmbG9hdChkYXRvcy5nZXQoJ2JpdF9yYXRlJykgb3IgMCkg
:::LyAxMDAwKQogICAgICAgICAgICAgICAgICAgICAgICBkdXIgPSBmbG9hdChkYXRv
:::cy5nZXQoJ2R1cmF0aW9uJykgb3IgMCkKICAgICAgICAgICAgICAgICAgICAgICAg
:::dGFtID0gaW50KGZsb2F0KGRhdG9zLmdldCgnc2l6ZScpIG9yIDApKQogICAgICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGxvZyhmJ8K3IHtwLm5hbWVbOjYwXX0g4oCUIG5vIHNlIHB1ZG8gbGVl
:::cicsICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAg
:::ICAgICAgICAgICAgICAgICAgdG90YWwgKz0gdGFtCiAgICAgICAgICAgICAgICAg
:::ICAgdGV4dG8sIG5pdmVsID0gY2xhc2VfY2FsaWRhZChwLnN1ZmZpeC5sb3dlcigp
:::LCBrYnBzKQogICAgICAgICAgICAgICAgICAgIGlmIG5pdmVsID09IDI6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGJhamFzICs9IDEKICAgICAgICAgICAgICAgICAg
:::ICB0YWcgPSAoJ29rJyBpZiBuaXZlbCA9PSAwCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGVsc2UgKCdhdmlzbycgaWYgbml2ZWwgPT0gMSBlbHNlICdlcnJvcicp
:::KQogICAgICAgICAgICAgICAgICAgIGxvZyhmJ8K3IHtwLm5hbWVbOjU4XX0g4oCU
:::IHt0ZXh0b30gwrcge2ZtdF90aWVtKGR1cil9IMK3ICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgZid7Zm10X3RhbSh0YW0pfScsIHRhZykKICAgICAgICAgICAgICAg
:::IGxvZyhmJ1Jlc3VsdGFkbzoge2xlbihhcmNoaXZvcyl9IGFyY2hpdm8ocykgwrcg
:::JwogICAgICAgICAgICAgICAgICAgIGYne2ZtdF90YW0odG90YWwpfSBlbiB0b3Rh
:::bCDCtyB7YmFqYXN9IGNvbiBjYWxpZGFkIGJhamEnLAogICAgICAgICAgICAgICAg
:::ICAgICd0aXR1bG8nKQogICAgICAgICAgICAgICAgaWYgYmFqYXM6CiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKCdDb25zZWpvOiBsb3MgYXJjaGl2b3MgbWFyY2Fkb3Mg
:::ZW4gcm9qbyBzZSBwdWVkZW4gJwogICAgICAgICAgICAgICAgICAgICAgICAndm9s
:::dmVyIGEgZGVzY2FyZ2FyIGNvbiBtw6FzIGJpdHJhdGUuJywgJ2dyaXMnKQogICAg
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBs
:::b2coZidFcnJvciBhbCBjb21wcm9iYXIgbGEgY2FycGV0YToge2V9JywgJ2Vycm9y
:::JykKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnZmluJywgJ2NvbXByb2JhY2lvbicsIFRydWUsICcnKSkKCiAgICAgICAgZGVm
:::IF9oaWxvX2FjdHVhbGl6YXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29sYSA9
:::IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAg
:::ICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgbG9nKCdBY3R1YWxpemFuZG8geXQtZGxw
:::IHkgbXV0YWdlbi4uLicsICdncmlzJykKICAgICAgICAgICAgICAgIHAgPSBzdWJw
:::cm9jZXNzLnJ1bigKICAgICAgICAgICAgICAgICAgICBbc3lzLmV4ZWN1dGFibGUs
:::ICctbScsICdwaXAnLCAnaW5zdGFsbCcsICctLXVwZ3JhZGUnLAogICAgICAgICAg
:::ICAgICAgICAgICAnLS1uby13YXJuLXNjcmlwdC1sb2NhdGlvbicsICd5dC1kbHAn
:::LCAnbXV0YWdlbiddLAogICAgICAgICAgICAgICAgICAgIHN0ZG91dD1zdWJwcm9j
:::ZXNzLlBJUEUsIHN0ZGVycj1zdWJwcm9jZXNzLlNURE9VVCwKICAgICAgICAgICAg
:::ICAgICAgICB0ZXh0PVRydWUsIGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVw
:::bGFjZScsIHRpbWVvdXQ9NjAwKQogICAgICAgICAgICAgICAgZm9yIGxuIGluIChw
:::LnN0ZG91dCBvciAnJykuc3RyaXAoKS5zcGxpdGxpbmVzKClbLTY6XToKICAgICAg
:::ICAgICAgICAgICAgICBsb2coJyAgICcgKyBsbls6MTYwXSwgJ2dyaXMnKQogICAg
:::ICAgICAgICAgICAgaWYgcC5yZXR1cm5jb2RlID09IDA6CiAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCd5dC1kbHAgYWN0dWFsaXphZG8uIFJlaW5pY2lhIGxhIGFwbGlj
:::YWNpw7NuIHBhcmEgJwogICAgICAgICAgICAgICAgICAgICAgICAndXNhciBsYSB2
:::ZXJzacOzbiBudWV2YS4nLCAnb2snKQogICAgICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgICAgICBsb2coJ0xhIGFjdHVhbGl6YWNpw7NuIGZhbGzDsyAo
:::wr9zaW4gaW50ZXJuZXQ/KS4nLCAnZXJyb3InKQogICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBsb2coZidObyBzZSBwdWRv
:::IGVqZWN1dGFyIHBpcDoge2V9JywgJ2Vycm9yJykKICAgICAgICAgICAgZmluYWxs
:::eToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2FjdHVhbGl6YWNp
:::b24nLCBUcnVlLCAnJykpCgogICAgICAgIGRlZiBfbXNnX2Vycm9yKHNlbGYsIGUp
:::OgogICAgICAgICAgICBsaW5lYXMgPSBbbCBmb3IgbCBpbiBzdHIoZSkuc3RyaXAo
:::KS5zcGxpdGxpbmVzKCkgaWYgbC5zdHJpcCgpXQogICAgICAgICAgICByZXR1cm4g
:::KGxpbmVhc1swXVs6MjUwXSBpZiBsaW5lYXMKICAgICAgICAgICAgICAgICAgICBl
:::bHNlIGYne3R5cGUoZSkuX19uYW1lX199OiBzaW4gZGV0YWxsZXMnKQoKICAgICAg
:::ICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLSBhcnJhbnF1ZQogICAgICAgIGRlZiBfYXJyYW5xdWUoc2VsZik6CiAgICAg
:::ICAgICAgIHNlbGYuX2xvZyhmJ011c2lrQUxBTiB2e0FQUF9WfScsICd0aXR1bG8n
:::KQogICAgICAgICAgICBzZWxmLl9sb2coJ0N0cmwrVTogYWN0dWFsaXphciB5dC1k
:::bHAgwrcgQ3RybCtMOiBsaW1waWFyIHJlZ2lzdHJvJywKICAgICAgICAgICAgICAg
:::ICAgICAgICdncmlzJykKICAgICAgICAgICAgdGhyZWFkaW5nLlRocmVhZCh0YXJn
:::ZXQ9c2VsZi5faGlsb192ZXJzaW9uLCBkYWVtb249VHJ1ZSkuc3RhcnQoKQoKICAg
:::ICAgICBkZWYgX2hpbG9fdmVyc2lvbihzZWxmKToKICAgICAgICAgICAgY29sYSA9
:::IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAg
:::ICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAg
:::ICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsb2coJ3l0LWRs
:::cCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAg
:::ICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLicsICdl
:::cnJvcicpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICd2ZXJzaW9u
:::JywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIGluc3RhbGFkYSA9IFlUX0RMUC52ZXJzaW9u
:::Ll9fdmVyc2lvbl9fCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgICAgICBpbnN0YWxhZGEgPSAnPycKICAgICAgICAgICAgdWx0aW1hID0g
:::Tm9uZQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHVybG9w
:::ZW4oJ2h0dHBzOi8vcHlwaS5vcmcvcHlwaS95dC1kbHAvanNvbicsIHRpbWVvdXQ9
:::MTIpIGFzIHI6CiAgICAgICAgICAgICAgICAgICAgdWx0aW1hID0ganNvbi5sb2Fk
:::cyhyLnJlYWQoKS5kZWNvZGUoJ3V0Zi04JykpWydpbmZvJ11bJ3ZlcnNpb24nXQog
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgdWx0
:::aW1hID0gTm9uZQogICAgICAgICAgICBpZiB1bHRpbWEgaXMgTm9uZToKICAgICAg
:::ICAgICAgICAgIGxvZyhmJ3l0LWRscDogdmVyc2nDs24ge2luc3RhbGFkYX0gJwog
:::ICAgICAgICAgICAgICAgICAgICcobm8gc2UgcHVkbyBjb21wcm9iYXIgc2kgaGF5
:::IG5vdmVkYWRlcykuJywgJ2dyaXMnKQogICAgICAgICAgICBlbGlmIHN0cih1bHRp
:::bWEpID09IHN0cihpbnN0YWxhZGEpOgogICAgICAgICAgICAgICAgbG9nKGYneXQt
:::ZGxwOiBlbiBsYSB1bHRpbWEgdmVyc2lvbiAoe2luc3RhbGFkYX0pLicsICdpbmZv
:::JykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZyhmJ3l0LWRs
:::cDogaGF5IHZlcnNpb24gbnVldmEgKHt1bHRpbWF9KTsgaW5zdGFsYWRhOiAnCiAg
:::ICAgICAgICAgICAgICAgICAgZid7aW5zdGFsYWRhfS4gUHVsc2EgQ3RybCtVIHBh
:::cmEgYWN0dWFsaXphci4nLCAnYXZpc28nKQogICAgICAgICAgICBpZiBGRk1QRUcg
:::aXMgTm9uZToKICAgICAgICAgICAgICAgIGxvZygnRkZtcGVnOiBOTyBFTkNPTlRS
:::QURPIOKAlCBlamVjdXRhIERlc2NhcmdhZG9yTXVzaWNhLmJhdCAnCiAgICAgICAg
:::ICAgICAgICAgICAgJ3BhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAg
:::ICAgICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKGYnRkZtcGVnOiBPSyAoe0ZG
:::TVBFR30pJywgJ2dyaXMnKQogICAgICAgICAgICBsb2coJ0NhcnBldGEgZGUgZ3Vh
:::cmRhZG86ICcgKyBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nKSksICdncmlzJykK
:::ICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAndmVyc2lvbicsIFRydWUsICcn
:::KSkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gbWFpbgpkZWYgbWFpbigpOgogICAgX3Jl
:::Y29uZmlndXJhcl9zYWxpZGEoKQogICAgIyBbdjIuMjRdIFBhcsOhbWV0cm8gb3Bj
:::aW9uYWwgLS1hdmlzby1saXN0byBBUkNISVZPIChzb2xvIGxvIHBhc2EgZWwKICAg
:::ICMgaW5zdGFsYWRvciAuc2ggZGUgTGludXgpOiBlbiBjdWFudG8gbGEgdmVudGFu
:::YSBlc3TDoSBjcmVhZGEgeQogICAgIyBkaWJ1amFkYSwgc2UgZXNjcmliZSBBUkNI
:::SVZPLiBFbCAuc2ggZXNwZXJhIGVzZSBhcmNoaXZvIHksIGFsCiAgICAjIGFwYXJl
:::Y2VyLCBjaWVycmEgc3UgdGVybWluYWwgZGVqYW5kbyBsYSBHVUkgc29sYSAoaWd1
:::YWwgcXVlIGVsCiAgICAjIC5iYXQgZW4gV2luZG93cyBjb24gc3RhcnQgIiIgcHl0
:::aG9udy5leGUpLiBFbiBXaW5kb3dzIG5vIHNlIHBhc2EKICAgICMgeSBlc3RvIG5v
:::IHNlIHVzYS4KICAgIGFyY2hpdm9fbGlzdG8gPSBOb25lCiAgICBhcmdzID0gc3lz
:::LmFyZ3ZbMTpdCiAgICBpZiAnLS1hdmlzby1saXN0bycgaW4gYXJnczoKICAgICAg
:::ICBpID0gYXJncy5pbmRleCgnLS1hdmlzby1saXN0bycpCiAgICAgICAgaWYgaSAr
:::IDEgPCBsZW4oYXJncyk6CiAgICAgICAgICAgIGFyY2hpdm9fbGlzdG8gPSBhcmdz
:::W2kgKyAxXQogICAgaWYgbm90IFRLX09LOgogICAgICAgIHByaW50KCdFc3RhIGFw
:::bGljYWNpw7NuIG5lY2VzaXRhIFRraW50ZXIgKGludGVyZmF6IGdyw6FmaWNhKS4n
:::KQogICAgICAgIHByaW50KCdFbCBQeXRob24gYWN0dWFsIG5vIGxvIGluY2x1eWUu
:::JykKICAgICAgICBwcmludCgnVnVlbHZlIGEgZWplY3V0YXIgRGVzY2FyZ2Fkb3JN
:::dXNpY2EuYmF0IHBhcmEgaW5zdGFsYXIgZWwgJwogICAgICAgICAgICAgICdQeXRo
:::b24gYWRlY3VhZG8uJykKICAgICAgICByZXR1cm4gMQogICAgY29tcHJvYmFyX2Vu
:::dG9ybm8oKQogICAgYXBwID0gQXBwKCkKICAgIGlmIGFyY2hpdm9fbGlzdG86CiAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAjIERpYnVqYXIgbGEgdmVudGFuYSBZQSAo
:::YW50ZXMgZGUgbWFpbmxvb3ApIHBhcmEgcXVlIGVsIC5zaAogICAgICAgICAgICAj
:::IGNpZXJyZSBzdSB0ZXJtaW5hbCBlbiBlbCBtb21lbnRvIGV4YWN0bzogbmkgYW50
:::ZXMgKHF1ZWRhcsOtYQogICAgICAgICAgICAjIHVuIHZhY8OtbyBzaW4gdmVudGFu
:::YSkgbmkgZGVzcHXDqXMgKHNvYnJhcsOtYSB1biB0ZXJtaW5hbCkuCiAgICAgICAg
:::ICAgIGFwcC51cGRhdGVfaWRsZXRhc2tzKCkKICAgICAgICAgICAgYXBwLnVwZGF0
:::ZSgpCiAgICAgICAgICAgIHdpdGggb3BlbihhcmNoaXZvX2xpc3RvLCAndycsIGVu
:::Y29kaW5nPSd1dGYtOCcpIGFzIF9mOgogICAgICAgICAgICAgICAgX2Yud3JpdGUo
:::J29rJykKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNz
:::CiAgICBhcHAubWFpbmxvb3AoKQogICAgcmV0dXJuIDAKCgppZiBfX25hbWVfXyA9
:::PSAnX19tYWluX18nOgogICAgdHJ5OgogICAgICAgIHN5cy5leGl0KG1haW4oKSkK
:::ICAgIGV4Y2VwdCBTeXN0ZW1FeGl0OgogICAgICAgIHJhaXNlCiAgICBleGNlcHQg
:::QmFzZUV4Y2VwdGlvbjoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggb3Bl
:::bihMT0dfRVJST1JFUywgJ2EnLCBlbmNvZGluZz0ndXRmLTgnKSBhcyBmaDoKICAg
:::ICAgICAgICAgICAgIGZoLndyaXRlKHRyYWNlYmFjay5mb3JtYXRfZXhjKCkgKyAn
:::XG4nKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MK
:::ICAgICAgICByYWlzZQo=
