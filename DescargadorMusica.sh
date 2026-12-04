#!/bin/bash
# ================================================================
# MUSIKALAN - instalador y lanzador todo-en-uno para Linux
# ================================================================
# Si se ejecuta con doble clic (sin terminal), se relanza en una terminal.
# Detecta terminales comunes: gnome-terminal, konsole, qterminal (la de
# LXQt: CachyOS, Lubuntu, Mint LXQt...), xfce4-terminal, mate-terminal,
# lxterminal, terminator, alacritty, kitty, xterm, x-terminal-emulator
# y tilix. En la primera instalacion crea ademas un ICONO «MusikALAN» en
# el escritorio y en el menu de aplicaciones: desde entonces el programa
# se abre con doble clic en cualquier entorno, igual que el .bat en
# Windows.
if [[ -t 0 && -t 1 && -t 2 ]]; then
    : # Ya estamos en terminal, continuar normal
else
    # Ruta absoluta del propio script: algunos gestores (y el lanzador
    # .desktop) arrancan con ruta relativa, y la terminal nueva puede
    # empezar en otra carpeta: sin esto, el relevo perderia el script
    LAUNCH="$0"
    case "$LAUNCH" in
        /*) : ;;
        *)  LAUNCH="$PWD/$LAUNCH" ;;
    esac
    # Envoltorio: corre el script y, si TODO fue bien (rc 0), deja que la
    # ventana del terminal se cierre sola cuando la GUI ya está abierta
    # (v2.24, como el .bat en Windows); la pausa final solo se muestra si
    # hubo error, para dar tiempo a leerlo (portable: no depende de
    # opciones --hold que no todos los emuladores soportan)
    WRAP='bash "$0" "$@"; rc=$?; if [ $rc -ne 0 ]; then echo; read -r -p "[MusikALAN] Pulsa Enter para cerrar esta ventana..." _ </dev/tty 2>/dev/null || true; fi; exit $rc'
    # Buscar terminal disponible. qterminal pasa los argumentos tras -e
    # sin reinterpretarlos (TerminalConfig recibe la lista tal cual), asi
    # que la misma invocacion que las demas vale para LXQt.
    for term in gnome-terminal konsole qterminal xfce4-terminal mate-terminal lxterminal terminator alacritty kitty xterm x-terminal-emulator tilix; do
        if command -v "$term" &>/dev/null; then
            if [[ "$term" == "gnome-terminal" ]]; then
                exec "$term" -- bash -c "$WRAP" "$LAUNCH" "$@"
            else
                exec "$term" -e bash -c "$WRAP" "$LAUNCH" "$@"
            fi
        fi
    done
    # Si no hay terminal, mostrar error gráfico con zenity/kdialog
    if command -v zenity &>/dev/null; then
        zenity --error --title="MusikALAN" --text="No se encontró ninguna terminal. Instala gnome-terminal, konsole, xfce4-terminal, xterm, etc."
    elif command -v kdialog &>/dev/null; then
        kdialog --error "No se encontró ninguna terminal. Instala konsole, xterm, etc."
    else
        echo "ERROR: No terminal found. Please run from a terminal." >&2
    fi
    exit 1
fi

# ================================================================
# MUSIKALAN - instalador y lanzador todo-en-uno para Linux
# ----------------------------------------------------------------
# Este único archivo .sh:
#   [1] Comprueba si hay una versión más reciente en GitHub; si la hay,
#       se descarga y se reemplaza a sí mismo (conservando Python,
#       dependencias y ajustes) y se reinicia solo
#   [2] Comprueba Python 3.9+ con Tkinter; si falta, lo instala
#   [3] Instala yt-dlp y mutagen con pip si no están
#   [4] Comprueba FFmpeg; si falta, lo instala
#   [5] Abre la ventana de descargas (YouTube Downloader)
#   [6] Crea el icono «MusikALAN» en el escritorio y el menu de
#       aplicaciones (doble clic como el .bat de Windows)
#   [7] Crea el COMANDO de terminal «musikalan» (función de fish y
#       lanzador en ~/.local/bin): desde entonces se abre escribiendo
#       musikalan desde cualquier carpeta
# Requisitos: Linux con gestor de paquetes apt/dnf/pacman/zypper
# Internet solo la primera vez (o al actualizar).
# Desde la v2.18 el .sh se auto-actualiza solo al arrancar; desde la
# v2.19 verifica el codec WMA de FFmpeg; desde la v2.20, en la primera
# instalacion crea un icono «MusikALAN» en el escritorio y en el menu:
# el programa se abre con doble clic como el .bat en Windows. Desde la
# v2.21 se detecta tambien qterminal (la terminal de LXQt, la de CachyOS)
# y el relevo a terminal usa siempre la ruta absoluta del script. Desde la
# v2.22 la forma recomendada de instalar es UN comando de terminal que
# descarga este .sh a ~/MusikALAN.sh, le da permiso de ejecucion y lo
# arranca (se explica en el README y en las notas del release). Desde la
# v2.23 se crea además el comando de terminal «musikalan»: fish no busca
# comandos en la carpeta actual (por eso «MusikALAN.sh» a secas daba
# «Unknown command»: un script de la carpeta actual necesita ./ delante),
# y en fish la función autoload se carga al usarse, sin tocar el PATH.
# Desde la v2.24 el arranque es como el .bat en Windows (start pythonw):
# la ventana se abre desacoplada del terminal (nohup + --aviso-listo del
# .py) y el terminal se cierra solo en cuanto la ventana está dibujada;
# la pausa del envoltorio de doble clic solo se queda abierta si hubo
# error, y la salida de la GUI queda en ~/.local/share/MusikALAN/gui.log.
# Desde la v2.25, escribir «musikalan» en fish CIERRA LA VENTANA DEL
# TERMINAL en cuanto la del programa está abierta (la función fish
# termina la sesión solo si todo fue bien; si hubo error, el prompt se
# queda con el mensaje). Y la app estrena un apartado de OPCIONES
# (botón «Opciones», igual en Windows y Linux): carpeta de descargas,
# actualizar/reparar con el instalador y, lo último, DESINSTALAR
# MusikALAN (borra el programa, iconos, comando y ajustes; la música
# descargada no se toca).
# Parámetros opcionales:
#    --reinstalar   fuerza a re-extraer descargador.py
#    --sin-buscar   se salta la comprobación de actualizaciones
# ================================================================

set -euo pipefail

# --- Configuración ---
REPO="CurifeosPP/MusikALAN"
V_LOCAL="2.28"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
APPDIR="$HOME/.local/share/MusikALAN"
RUNTIME="$APPDIR/runtime"
SCRIPT_PY="$APPDIR/descargador.py"
AJUSTES="$APPDIR/ajustes.json"
TMPDIR="$APPDIR/_instalacion_tmp"

# Colores ANSI
if [[ -t 1 ]]; then
    C_TIT=$'\033[1;96m'
    C_OK=$'\033[92m'
    C_INFO=$'\033[96m'
    C_AVI=$'\033[93m'
    C_ERR=$'\033[1;91m'
    C_GRI=$'\033[90m'
    C_FIN=$'\033[0m'
else
    C_TIT="" C_OK="" C_INFO="" C_AVI="" C_ERR="" C_GRI="" C_FIN=""
fi

# --- Utilidades ---
log_tit() { echo -e " ${C_TIT}$*${C_FIN}"; }
log_ok() { echo -e "   ${C_OK}OK${C_FIN} $*"; }
log_info() { echo -e " ${C_INFO}[INFO]${C_FIN} $*"; }
log_avi() { echo -e " ${C_AVI}[AVISO]${C_FIN} $*"; }
log_err() { echo -e " ${C_ERR}[ERROR]${C_FIN} $*"; }
log_gri() { echo -e " ${C_GRI}$*${C_FIN}"; }

banner() {
    clear
    echo
    log_tit " __  __ _   _ ___ ___ _  __   _   _      _   _  _"
    log_tit "|  \/  | | | / __|_ _| |/ /  /_\ | |    /_\ | \| |"
    log_tit "| |\/| | |_| \__ \| || ' <  / _ \| |__ / _ \| .\` |"
    log_tit "|_|  |_|\___/|___/___|_|\_\/_/ \_\____/_/ \_\_|\_|"
    echo
    log_gri "--------------------------------------------------------------------"
    log_tit "MusikALAN v$V_LOCAL - preparando el entorno"
    echo "    Instalador portable: no necesita root (usa gestor de paquetes del sistema)."
    echo "    Si falta algo (Python, yt-dlp, FFmpeg) se instala aquí."
    log_gri "--------------------------------------------------------------------"
    echo "    Sistema : $(uname -s) $(uname -m)"
    echo "    Datos   : $APPDIR"
    echo "    Música  : se guarda en \$HOME/Música (cambiable en Opciones)"
    echo
}

# --- Detectar gestor de paquetes ---
detect_pkg_mgr() {
    if command -v apt-get &>/dev/null; then echo "apt"; return; fi
    if command -v dnf &>/dev/null; then echo "dnf"; return; fi
    if command -v pacman &>/dev/null; then echo "pacman"; return; fi
    if command -v zypper &>/dev/null; then echo "zypper"; return; fi
    log_err "No se encontró gestor de paquetes soportado (apt/dnf/pacman/zypper)."
    exit 1
}
PKG_MGR=$(detect_pkg_mgr)

# --- Comparar versiones ---
# Devuelve 0 si v1 > v2, 1 si v1 <= v2
version_gt() {
    local v1="$1" v2="$2"
    [[ "$v1" == "$v2" ]] && return 1
    local IFS=.
    local i a1=($v1) a2=($v2)
    for i in 0 1 2; do
        local n1=${a1[i]:-0} n2=${a2[i]:-0}
        (( n1 > n2 )) && return 0
        (( n1 < n2 )) && return 1
    done
    return 1
}

# --- [1/7] Comprobar actualizaciones ---
comprobar_actualizacion() {
    [[ "${1:-}" == "--sin-buscar" ]] && return 2
    log_info "[1/7] Buscando actualizaciones..."
    
    local api_url="https://api.github.com/repos/$REPO/releases/latest"
    local version_nueva
    version_nueva=$(curl -fsSL -H "Accept: application/vnd.github.v3+json" "$api_url" 2>/dev/null \
        | grep -o '"tag_name"[[:space:]]*:[[:space:]]*"[^"]*"' \
        | head -1 | sed 's/.*"tag_name"[[:space:]]*:[[:space:]]*"v\?\([^"]*\)".*/\1/')
    
    if [[ -z "$version_nueva" ]]; then
        log_gri "  (no se pudo comprobar; se continúa con la v$V_LOCAL)"
        return 2
    fi
    
    if version_gt "$version_nueva" "$V_LOCAL"; then
        echo "    Nueva versión v$version_nueva disponible (tienes la v$V_LOCAL)."
        return 1
    else
        log_ok "tienes la versión más reciente (v$V_LOCAL)."
        return 0
    fi
}

# --- Descargar y validar nuevo instalador ---
descargar_actualizacion() {
    local version_nueva="$1"
    log_info "Descargando el instalador actualizado..."
    
    local url="https://github.com/$REPO/releases/latest/download/DescargadorMusica.sh"
    local destino="$TMPDIR/MusikALAN_nueva.sh"
    
    mkdir -p "$TMPDIR"
    if ! curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$destino" "$url"; then
        log_err "Fallo la descarga."
        return 1
    fi
    
    # Validar: tamaño mínimo, que sea script, que tenga versión
    [[ -s "$destino" ]] || { log_err "Archivo vacío."; return 1; }
    [[ $(stat -c%s "$destino" 2>/dev/null || stat -f%z "$destino") -gt 10000 ]] || { log_err "Archivo demasiado pequeño."; return 1; }
    head -1 "$destino" | grep -q '^#!/bin/bash' || { log_err "No es un script bash válido."; return 1; }
    
    local v_desc
    v_desc=$(grep -m1 '^V_LOCAL=' "$destino" | cut -d'"' -f2)
    [[ -n "$v_desc" ]] || { log_err "No se encontró versión en el nuevo instalador."; return 1; }
    version_gt "$v_desc" "$V_LOCAL" || { log_gri "La versión descargada no es mayor."; return 1; }
    
    log_ok "Validación correcta (v$v_desc)."
    
    # Crear script de reemplazo
    cat > "$TMPDIR/actualizar.sh" << REPLACE_SCRIPT
#!/bin/bash
sleep 2
mv -f "$destino" "$SELF"
chmod +x "$SELF"
exec "$SELF"
REPLACE_SCRIPT
    chmod +x "$TMPDIR/actualizar.sh"
    
    log_ok "Todo listo. El instalador se reinicia solo en unos segundos..."
    # El relevo corre SIN terminal (su salida iría a /dev/null): se
    # apunta al registro de la GUI por si el nuevo instalador fallara
    # en sus comprobaciones y la ventana no llegara a abrirse.
    mkdir -p "$APPDIR" 2>/dev/null || true
    nohup "$TMPDIR/actualizar.sh" >> "$APPDIR/gui.log" 2>&1 &
    exit 0
}

# --- [2/7] Python ---
instalar_python() {
    log_info "[2/7] Buscando Python 3.9+ con Tkinter..."
    
    # Verificar si ya tenemos Python válido
    if command -v python3 &>/dev/null; then
        local py_ver
        py_ver=$(python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>/dev/null || echo "0.0")
        if python3 -c "import tkinter" &>/dev/null && version_gt "$py_ver" "3.8"; then
            PYEXE="python3"
            GUIEXE="python3"
            log_ok "Python del sistema encontrado ($py_ver) con Tkinter."
            return 0
        fi
    fi
    
    log_avi "Python 3.9+ con Tkinter no encontrado. Instalando..."
    
    case "$PKG_MGR" in
        apt)
            sudo apt-get update && sudo apt-get install -y python3 python3-tk python3-venv python3-pip
            ;;
        dnf)
            sudo dnf install -y python3 python3-tkinter python3-venv python3-pip
            ;;
        pacman)
            sudo pacman -S --needed --noconfirm python tk python-pip
            ;;
        zypper)
            sudo zypper install -y python3 python3-tk python3-venv python3-pip
            ;;
    esac
    
    if command -v python3 &>/dev/null && python3 -c "import tkinter" &>/dev/null; then
        PYEXE="python3"
        GUIEXE="python3"
        log_ok "Python instalado correctamente."
    else
        log_err "No se pudo instalar Python con Tkinter."
        exit 1
    fi
}

# --- [3/7] yt-dlp y mutagen ---
instalar_yt_dlp() {
    log_info "[3/7] Verificando yt-dlp y mutagen..."
    
    if "$PYEXE" -c "import yt_dlp, mutagen" &>/dev/null; then
        log_ok "yt-dlp y mutagen ya están instalados."
        return 0
    fi
    
    log_info "Instalando yt-dlp y mutagen..."
    "$PYEXE" -m pip install --upgrade --no-warn-script-location yt-dlp mutagen || {
        log_err "Fallo instalando yt-dlp/mutagen. ¿Internet?"
        exit 1
    }
    log_ok "yt-dlp y mutagen listos."
}

# --- [4/7] FFmpeg ---
instalar_ffmpeg() {
    log_info "[4/7] Buscando FFmpeg..."
    
    if command -v ffmpeg &>/dev/null && command -v ffprobe &>/dev/null; then
        FFMPEG=$(command -v ffmpeg)
        FFPROBE=$(command -v ffprobe)
        # Verificar que FFmpeg tiene los codecs necesarios (wmav2 para WMA)
        if "$FFMPEG" -encoders 2>/dev/null | grep -q "wmav2"; then
            log_ok "FFmpeg del sistema encontrado ($FFMPEG) con codecs completos."
            return 0
        else
            log_avi "FFmpeg encontrado pero sin codec wmav2 (necesario para WMA). Reinstalando..."
        fi
    fi
    
    log_avi "FFmpeg no encontrado. Instalando..."
    
    case "$PKG_MGR" in
        apt)
            # Ubuntu/Debian: ffmpeg package includes all codecs
            sudo apt-get update && sudo apt-get install -y ffmpeg
            ;;
        dnf)
            # Fedora: need rpmfusion for full ffmpeg
            if ! sudo dnf install -y ffmpeg; then
                log_avi "Instalando rpmfusion-free para FFmpeg completo..."
                sudo dnf install -y "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" 2>/dev/null || true
                sudo dnf install -y ffmpeg
            fi
            ;;
        pacman)
            # Arch: ffmpeg in extra has all codecs
            sudo pacman -S --needed --noconfirm ffmpeg
            ;;
        zypper)
            # openSUSE: need packman for full ffmpeg
            if ! sudo zypper install -y ffmpeg; then
                log_avi "Añadiendo repositorio Packman para FFmpeg completo..."
                sudo zypper addrepo -f "https://ftp.gwdg.de/pub/linux/misc/packman/suse/openSUSE_$(source /etc/os-release && echo $VERSION_ID)/" packman 2>/dev/null || true
                sudo zypper install -y ffmpeg
            fi
            ;;
    esac
    
    if command -v ffmpeg &>/dev/null && command -v ffprobe &>/dev/null; then
        FFMPEG=$(command -v ffmpeg)
        FFPROBE=$(command -v ffprobe)
        # Re-verificar wmav2 tras la instalación (v2.19): aviso, no fatal
        if ! "$FFMPEG" -encoders 2>/dev/null | grep -q "wmav2"; then
            log_avi "FFmpeg instalado pero sin codec wmav2: el formato WMA no estará disponible (los demás formatos funcionan)."
        else
            log_ok "FFmpeg instalado ($FFMPEG) con codecs completos."
        fi
    else
        log_err "No se pudo instalar FFmpeg."
        exit 1
    fi
}

# --- [5/7] Preparar aplicación ---
preparar_app() {
    log_info "[5/7] Preparando la aplicación..."
    
    mkdir -p "$APPDIR"
    
    # Extraer script Python embebido (buscar líneas que empiecen con :::)
    if [[ "${1:-}" == "--reinstalar" ]] || [[ ! -f "$SCRIPT_PY" ]]; then
        log_info "Extrayendo script Python embebido..."
        grep '^:::' "$SELF" | sed 's/^::://' | base64 -d > "$SCRIPT_PY" 2>/dev/null || {
            log_err "No se pudo extraer el script embebido."
            exit 1
        }
        log_ok "Script extraído (v$V_LOCAL)."
    else
        log_ok "Script ya existe (se usa el embebido en cada arranque)."
        # Siempre sobrescribir para que coincida con el instalador (filosofía v2.11)
        grep '^:::' "$SELF" | sed 's/^::://' | base64 -d > "$SCRIPT_PY" 2>/dev/null
    fi
}

# --- [6/7] Integración con el escritorio (icono de doble clic, v2.20) ---
integrar_escritorio() {
    log_info "[6/7] Creando el icono «MusikALAN» (escritorio y menu)..."
    
    # Icono embebido en el propio .sh (lineas que empiezan por ::I:)
    local icono="$APPDIR/icono.png"
    grep '^::I:' "$SELF" | sed 's/^::I://' | base64 -d > "$icono" 2>/dev/null || true
    
    # Ruta del Escritorio (respeta la localizacion configurada en el sistema)
    local escritorio=""
    if command -v xdg-user-dir &>/dev/null; then
        escritorio=$(xdg-user-dir DESKTOP 2>/dev/null || true)
    fi
    [[ -z "$escritorio" ]] && [[ -d "$HOME/Desktop" ]] && escritorio="$HOME/Desktop"
    
    # Exec con comillas por si la ruta tiene espacios (escape de " por la
    # especificacion de la clave Exec)
    local exec_self="/bin/bash \"${SELF//\"/\\\"}\""
    local contenido="[Desktop Entry]
Type=Application
Name=MusikALAN
GenericName=Descargador de música de YouTube
Comment=Descarga música y videos de YouTube (AAC/MP3/FLAC/WAV/WMA/AVI)
Exec=$exec_self"
    if [[ -s "$icono" ]]; then
        contenido+=$'\nIcon='"$icono"
    fi
    contenido+=$'\nTerminal=true
Categories=AudioVideo;Audio;
StartupNotify=true'
    
    local destino_menu="$HOME/.local/share/applications/MusikALAN.desktop"
    mkdir -p "$HOME/.local/share/applications"
    printf '%s\n' "$contenido" > "$destino_menu"
    chmod +x "$destino_menu" 2>/dev/null || true
    command -v update-desktop-database &>/dev/null && \
        update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
    
    if [[ -n "$escritorio" ]]; then
        local destino_desk="$escritorio/MusikALAN.desktop"
        printf '%s\n' "$contenido" > "$destino_desk"
        chmod +x "$destino_desk" 2>/dev/null || true
        # Marcar como confiado para que GNOME/Nautilus no pida confirmacion
        command -v gio &>/dev/null && gio set "$destino_desk" metadata::trusted true 2>/dev/null || true
        log_ok "Icono creado en el escritorio ($destino_desk)."
    fi
    log_ok "Entrada en el menu de aplicaciones creada ($destino_menu)."
    log_gri "   Desde ahora, abre MusikALAN con doble clic en su icono,"
    log_gri "   igual que un .bat en Windows. (El archivo .sh ya no hace falta"
    log_gri "   tocarlo más: se actualiza solo.)"
}

# --- [7/7] Comando de terminal «musikalan» (v2.23, cierre v2.25) ---
# Crea el comando para abrir el programa escribiendo «musikalan» desde
# cualquier carpeta:
#   · fish (la terminal por defecto de CachyOS): función autoload en
#     ~/.config/fish/functions/musikalan.fish. Fish NO busca comandos en
#     la carpeta actual (por eso «MusikALAN.sh» a secas daba «Unknown
#     command»: hace falta ./MusikALAN.sh), pero una función fish se
#     carga al usarse, AL INSTANTE y sin tocar el PATH ni reiniciar nada.
#     Desde la v2.25 la función acaba en «; and exit»: cuando el script
#     sale 0 (ventana del programa ya abierta), la sesión fish TERMINA y
#     la ventana del terminal se cierra, igual que el doble clic (si
#     hubo error, el prompt se queda con el mensaje). Quien quiera
#     conservar su terminal puede seguir usando bash ~/MusikALAN.sh.
#   · bash/zsh y otros: lanzador ejecutable en ~/.local/bin/musikalan
#     (estándar XDG; la mayoría de distribuciones lo meten en el PATH).
#     Ahí el script corre como hijo de la terminal del usuario: al
#     terminar, el prompt vuelve (no se puede cerrar la ventana ajena
#     sin matar su shell, igual que un .bat desde cmd).
# Se recrea en cada arranque: si el usuario mueve el .sh, el comando se
# re-apunta solo. La auto-actualización reemplaza $SELF sin cambiar la
# ruta, así que el comando sigue valiendo tras actualizar.
instalar_comando() {
    log_info "[7/7] Creando el comando de terminal «musikalan»..."

    local self_q="${SELF//\"/\\\"}"

    # (a) fish: función autoload (vale ya, incluso en sesiones abiertas).
    # El «and exit» cierra la ventana del terminal cuando todo fue bien.
    local fish_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/functions"
    mkdir -p "$fish_dir"
    printf 'function musikalan --description "MusikALAN: descargador de música de YouTube"\n    bash "%s" $argv; and exit\nend\n' "$self_q" > "$fish_dir/musikalan.fish"

    # (b) bash/zsh: lanzador ejecutable en ~/.local/bin
    local bin_dir="$HOME/.local/bin"
    mkdir -p "$bin_dir"
    printf '#!/bin/bash\nexec bash "%s" "$@"\n' "$self_q" > "$bin_dir/musikalan"
    chmod +x "$bin_dir/musikalan"

    log_ok "Comando «musikalan» creado: abre el programa desde cualquier carpeta."
    log_gri "   En fish, al abrirse la ventana del programa, la terminal se"
    log_gri "   cierra sola (igual que el doble clic en el icono). En"
    log_gri "   bash/zsh, si no te lo reconoce, abre otra terminal"
    log_gri "   (~/.local/bin y el PATH)."
}

# --- Lanzar aplicación ---
# [v2.24] Igual que el .bat en Windows (start "" pythonw.exe): la GUI se
# DESACOPLA del terminal (nohup, salida al log gui.log) y, cuando la
# ventana ya está creada y dibujada (el .py lo avisa escribiendo el
# archivo --aviso-listo justo antes de mainloop), este terminal se
# CIERRA SOLO y queda abierta únicamente la ventana de MusikALAN. Si lo
# arrancaste tú (musikalan o ./MusikALAN.sh), el prompt vuelve en cuanto
# la ventana está; si fue doble clic, la ventana del terminal desaparece.
# Solo si algo falla el terminal se queda abierto con el error.
# [v2.25] Se exporta MUSIKALAN_INSTALADOR: la GUI guarda la ruta del
# instalador en sus ajustes para poder reinstalar/reparar y para saber
# qué borrar al desinstalar.
lanzar_app() {
    echo
    log_gri "--------------------------------------------------------------------"
    log_ok "Instalación completada"
    echo "    El programa vive en: $APPDIR"
    echo "    La música se guarda en \$HOME/Música (se puede cambiar en"
    echo "    Opciones, el botón de la esquina de la ventana)."
    echo "    El instalador vive en: $SELF (vale doble clic o terminal;"
    echo "    se actualiza solo). Desde ahora, doble clic en su icono o"
    echo "    escribe el comando: musikalan (en fish, al instante; en bash"
    echo "    puede hacer falta abrir otra terminal)."
    log_gri "    En cuanto la ventana del programa se abra, esta terminal se"
    log_gri "    cierra sola, igual que el .bat en Windows."
    log_gri "--------------------------------------------------------------------"

    local aviso="$APPDIR/_ventana_lista"
    rm -f "$aviso"
    cd "$APPDIR"
    export PATH="$PATH:$(dirname "$FFMPEG")"
    export MUSIKALAN_INSTALADOR="$SELF"

    log_gri "Abriendo la ventana de MusikALAN..."
    nohup "$GUIEXE" "$SCRIPT_PY" --aviso-listo "$aviso" </dev/null >> "$APPDIR/gui.log" 2>&1 &
    local pid=$!

    # Esperar a que la ventana esté de verdad abierta (el .py escribe el
    # archivo-aviso justo antes de mainloop) o a que el proceso muera
    # (enseñar el error ANTES de cerrar el terminal). Máximo 20 s.
    local i
    for i in $(seq 1 80); do
        if [[ -f "$aviso" ]]; then break; fi
        if ! kill -0 "$pid" 2>/dev/null; then break; fi
        sleep 0.25
    done

    if [[ -f "$aviso" ]]; then
        exit 0   # ventana lista: el terminal se cierra (o devuelve el prompt)
    fi
    if kill -0 "$pid" 2>/dev/null; then
        # Vivo tras 20 s sin aviso: no dejar el terminal colgado; el log
        # queda por si la ventana no llegara a abrirse nunca.
        log_gri "   (la ventana tarda más de lo normal; si no llegara a abrirse,"
        log_gri "    revisa $APPDIR/gui.log)"
        exit 0
    fi

    # El proceso murió sin crear la ventana: enseñar por qué y NO cerrar
    local rc=0
    wait "$pid" 2>/dev/null || rc=$?
    log_err "La ventana no llegó a abrirse (salió con código $rc)."
    log_gri "   Últimas líneas del registro ($APPDIR/gui.log):"
    tail -n 15 "$APPDIR/gui.log" 2>/dev/null || true
    return 1
}

# ================================================================
# MAIN
# ================================================================
banner

# Parámetros
REINSTALAR=false
SIN_BUSCAR=false
for arg in "$@"; do
    case "$arg" in
        --reinstalar) REINSTALAR=true ;;
        --sin-buscar) SIN_BUSCAR=true ;;
    esac
done

# [1/6] Actualizaciones
UPD_RESULT=0
if [[ "$SIN_BUSCAR" != "true" ]]; then
    comprobar_actualizacion || UPD_RESULT=$?
    if [[ $UPD_RESULT -eq 1 ]]; then
        # Hay actualización, obtener versión y descargar
        VERSION_NUEVA=$(curl -fsSL -H "Accept: application/vnd.github.v3+json" \
            "https://api.github.com/repos/$REPO/releases/latest" 2>/dev/null \
            | grep -o '"tag_name"[[:space:]]*:[[:space:]]*"[^"]*"' \
            | head -1 | sed 's/.*"tag_name"[[:space:]]*:[[:space:]]*"v\?\([^"]*\)".*/\1/')
        descargar_actualizacion "$VERSION_NUEVA"
    fi
fi

# Migración de instalación antigua (si existía junto al .sh)
[[ -f "$SCRIPT_DIR/descargador.py" && ! -f "$SCRIPT_PY" ]] && mv "$SCRIPT_DIR/descargador.py" "$SCRIPT_PY"
[[ -f "$SCRIPT_DIR/ajustes.json" && ! -f "$AJUSTES" ]] && mv "$SCRIPT_DIR/ajustes.json" "$AJUSTES"

# [2/6] Python
instalar_python

# [3/6] yt-dlp + mutagen
instalar_yt_dlp

# [4/6] FFmpeg
instalar_ffmpeg

# [5/6] Preparar app
preparar_app "$REINSTALAR"

# Limpiar temporales
rm -rf "$TMPDIR"

# [6/7] Icono en escritorio y menu (doble clic como el .bat de Windows)
integrar_escritorio

# [7/7] Comando de terminal «musikalan» (desde cualquier carpeta)
instalar_comando

# Lanzar
lanzar_app

#
# --- ICONO del acceso directo (base64; lo usa [6/7] integrar_escritorio) ---
#
# NOTA: estas lineas no son codigo bash; quedan despues de lanzar_app
# (que termina con exec) y nunca se ejecutan. No empiezan por ":::"
# para no confundir a la extraccion del script Python. No editar.
#
::I:iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAACIElEQVR42u3dO3LC
::I:MBQFUK+EipY9pM4Ssv8FUKdxUoTOnthGn6enc2deSQH3jEAaPFoWERERERGRprnd
::I:PtaZBwAA5s7j8bXOPAAAAAAAAAAAAAAAAABApHk+vwGYHcDeADA5gFIYAEgA4B0I
::I:ACQCcAUBAMkAnEUAQEIAZxAAkBTAUQQABN7evQvgCAIAAAAAAAAAACAngP8QAJD0
::I:jN82EAAAAAAAAAAAGBLA68GFjH/DigSg9lx+AAUAAAAAAAAAAAAAAAAAAAAAAAAA
::I:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
::I:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
::I:AAB2SgQgOYBaV7UBEBxAqfv69goFICiAksVfvRASgA4Aaha/VTAAgQC0LL/EXb8A
::I:JC4fgIYASi/dAAwEoFQRACQF0PJrJONJZ2gANQqBAAAAMgCIeGwMgBUAgGi//mvs
::I:BgAIsgK03gVYATrnfv9ct+bIm9t77dnpWdAye86UVKpwAAYEUHMAmBhA7+9oAAAA
::I:YNbyAegIIMo2DYCJywfgNzW3d9HLB+APQOmDnRGKB2ADQA0I0Y9qAah01DvKWT0A
::I:Fz+4kUoGoAKALAMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAwQV4PLsw6AAAgIiIi
::I:IiLSMD+h2ED+/mrQ/wAAAABJRU5ErkJggg==
# ============ SCRIPT PYTHON EMBEBIDO (generado; no editar) ============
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
:::dWVzdCBpbXBvcnQgUmVxdWVzdCwgdXJsb3BlbgoKQVBQX1YgPSAnMi4yOCcKQVBQ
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
:::ZWdhZG9yIGN1eWFzIGNvb2tpZXMgdXNhciBzaSBZb3VUdWJlIGJsb3F1ZWEKICAg
:::ICdidXNjYWRvcl9vY3VsdG8nOiBGYWxzZSwgICMgdjIuMjc6IGdydXBvIMKrQnVz
:::Y2FyIGNhbmNpb25lc8K7IGNvbGFwc2Fkbwp9CgoKZGVmIGNhcmdhcl9hanVzdGVz
:::KCk6CiAgICBhID0gZGljdChBSlVTVEVTX0RFRkVDVE8pCiAgICB0cnk6CiAgICAg
:::ICAgYS51cGRhdGUoanNvbi5sb2FkcyhSVVRBX0FKVVNURVMucmVhZF90ZXh0KGVu
:::Y29kaW5nPSd1dGYtOCcpKSkKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::cGFzcwogICAgYS5wb3AoJ25hdmVnYWRvcicsIE5vbmUpICAjIHYyLjIgbyBhbnRl
:::cmlvcjogbGEgc2VjY2lvbiBkZSBjb29raWVzIHlhIG5vIGV4aXN0ZQogICAgIyBt
:::aWdyYWNpb25lcyBkZWwgZGVzdGlubyBkZSBndWFyZGFkbzoKICAgICMgIMK3IHYy
:::LjAvMi4xIHVzYWJhIE11c2ljL1lURG93bmxvYWRlcgogICAgIyAgwrcgdjIuMiB1
:::c2FiYSBsYSBjYXJwZXRhIGRlbCBwcm9ncmFtYSAoQXBwRGF0YVxSb2FtaW5nXE11
:::c2lrQUxBTikKICAgICMgRGVzZGUgbGEgdjIuMyBlbCBkZXN0aW5vIHBvciBkZWZl
:::Y3RvIGVzIGxhIGNhcnBldGEgTXVzaWNhIGRlbCB1c3VhcmlvLAogICAgIyBhc2kg
:::cXVlIHNpIGVsIGFqdXN0ZSBhcHVudGEgYSBjdWFscXVpZXJhIGRlIGxvcyBkb3Ms
:::IHNlIGFjdHVhbGl6YS4KICAgIGRlc3Rpbm8gPSBzdHIoYS5nZXQoJ2Rlc3Rpbm8n
:::KSBvciAnJykucmVwbGFjZSgnXFwnLCAnLycpLnJzdHJpcCgnLycpLmxvd2VyKCkK
:::ICAgIGlmICd5dGRvd25sb2FkZXInIGluIGRlc3Rpbm86CiAgICAgICAgYVsnZGVz
:::dGlubyddID0gQUpVU1RFU19ERUZFQ1RPWydkZXN0aW5vJ10KICAgIGVsc2U6CiAg
:::ICAgICAgdmllam8gPSBfZGVzdGlub19hcHBkYXRhX3ZpZWpvKCkucmVwbGFjZSgn
:::XFwnLCAnLycpLnJzdHJpcCgnLycpLmxvd2VyKCkKICAgICAgICBpZiBkZXN0aW5v
:::IGFuZCAoZGVzdGlubyA9PSB2aWVqbwogICAgICAgICAgICAgICAgICAgICAgICBv
:::ciBkZXN0aW5vLnN0YXJ0c3dpdGgodmllam8gKyAnLycpKToKICAgICAgICAgICAg
:::YVsnZGVzdGlubyddID0gQUpVU1RFU19ERUZFQ1RPWydkZXN0aW5vJ10KICAgIHJl
:::dHVybiBhCgoKZGVmIGd1YXJkYXJfYWp1c3RlcygpOgogICAgdHJ5OgogICAgICAg
:::IFJVVEFfQUpVU1RFUy53cml0ZV90ZXh0KAogICAgICAgICAgICBqc29uLmR1bXBz
:::KEFKVVNURVMsIGVuc3VyZV9hc2NpaT1GYWxzZSwgaW5kZW50PTIpLAogICAgICAg
:::ICAgICBlbmNvZGluZz0ndXRmLTgnKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::ICAgICBwYXNzCgoKQUpVU1RFUyA9IGNhcmdhcl9hanVzdGVzKCkKCiMgdjIuMjc6
:::IGVsIHRlbWEgcG9yIGRlZmVjdG8gcGFzYSBhIHNlciDCq0FsYW5zIFRvdWNowrsu
:::IFNpIGVsIGFqdXN0ZQojIGd1YXJkYWRvIHNpZ3VlIHNpZW5kbyBlbCBhbnRpZ3Vv
:::IGRlZmVjdG8gKE9zY3VybykgeSBlbCB1c3VhcmlvIGHDum4KIyBubyBoYSBlbGVn
:::aWRvIHRlbWEgY29uIGVzdGEgdmVyc2lvbiwgc2UgcGFzYSBVTkEgdW5pY2EgdmV6
:::IGEgQWxhbnMKIyBUb3VjaDsgbGEgbWFyY2EgdGVtYV9lbGVnaWRvX3YyNyBoYWNl
:::IHF1ZSBkZXNwdWVzIHNlIHJlc3BldGUgZWwKIyB0ZW1hIHF1ZSBlbCB1c3Vhcmlv
:::IGVsaWphIChPc2N1cm8gaW5jbHVpZG8pLgppZiAoQUpVU1RFUy5nZXQoJ3RlbWEn
:::KSA9PSAnT3NjdXJvJwogICAgICAgIGFuZCBub3QgQUpVU1RFUy5nZXQoJ3RlbWFf
:::ZWxlZ2lkb192MjcnKSk6CiAgICBBSlVTVEVTWyd0ZW1hJ10gPSAnQWxhbnMgVG91
:::Y2gnCiAgICBBSlVTVEVTWyd0ZW1hX2VsZWdpZG9fdjI3J10gPSBUcnVlCiAgICBn
:::dWFyZGFyX2FqdXN0ZXMoKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSBkZXNpbnN0YWxhY2nDs24gKHYyLjI1KQpkZWYgX2Rpcl9l
:::c2NyaXRvcmlvX2xpbnV4KCk6CiAgICAiIiJDYXJwZXRhIGRlbCBFc2NyaXRvcmlv
:::IHJlYWwgZGVsIHVzdWFyaW8gKHJlc3BldGEgWERHKS4iIiIKICAgIGlmIG9zLm5h
:::bWUgIT0gJ250JzoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHIgPSBzdWJwcm9j
:::ZXNzLnJ1bihbJ3hkZy11c2VyLWRpcicsICdERVNLVE9QJ10sCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RkZXJyPXN1YnByb2Nlc3MuREVW
:::TlVMTCwgdGV4dD1UcnVlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::dGltZW91dD01KQogICAgICAgICAgICBkID0gKHIuc3Rkb3V0IG9yICcnKS5zdHJp
:::cCgpCiAgICAgICAgICAgIGlmIGQgYW5kIFBhdGgoZCkuaXNfZGlyKCk6CiAgICAg
:::ICAgICAgICAgICByZXR1cm4gUGF0aChkKQogICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBQYXRoLmhvbWUoKSAvICdE
:::ZXNrdG9wJwoKCmRlZiBfZGVzaW5zdGFsYXJfcHJvZ3JhbWEoKToKICAgICIiIkJv
:::cnJhIFRPRE9TIGxvcyBhcmNoaXZvcyBkZWwgUFJPR1JBTUEgKG51bmNhIGxhIG3D
:::unNpY2EgZGVzY2FyZ2FkYSkuCiAgICBEZXZ1ZWx2ZSBsYSBsaXN0YSBkZSBjb3Nh
:::cyBxdWUgbm8gc2UgcHVkaWVyb24gYm9ycmFyIHlhIG1pc21vLgoKICAgIEVuIFdp
:::bmRvd3MgZWwgcHl0aG9uIGVuIGVqZWN1Y2nDs24gdml2ZSBERU5UUk8gZGUgbGEg
:::Y2FycGV0YSBkZSBkYXRvcwogICAgKCVBUFBEQVRBJVxcTXVzaWtBTEFOXFxydW50
:::aW1lKSwgYXPDrSBxdWUgZXNhIGNhcnBldGEgbm8gc2UgcHVlZGUKICAgIGJvcnJh
:::ciBlbnRlcmEgbWllbnRyYXMgbGEgYXBwIGNvcnJlOiBzZSBib3JyYSBsbyBxdWUg
:::c2UgcHVlZGEgeSBlbAogICAgcmVzdG8gbG8gZWxpbWluYSB1biBjbWQgYXBhcnRl
:::IHkgb2N1bHRvIChfbGltcGllemFfZGlmZXJpZGFfd2luZG93cykKICAgIGVuIGN1
:::YW50byBsYSB2ZW50YW5hIHNlIGNpZXJyYS4iIiIKICAgIGZhbGxvcyA9IFtdCgog
:::ICAgZGVmIF9mYWxsYShwLCBlKToKICAgICAgICBmYWxsb3MuYXBwZW5kKGYne3B9
:::ICh7dHlwZShlKS5fX25hbWVfX30pJykKCiAgICBpZiBvcy5uYW1lID09ICdudCc6
:::CiAgICAgICAgYmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykKICAgICAg
:::ICBhcHBkaXIgPSBQYXRoKGJhc2UpIC8gJ011c2lrQUxBTicgaWYgYmFzZSBlbHNl
:::IEFQUF9ESVIKICAgICAgICBpbnN0YWxhZG9yID0gc3RyKEFKVVNURVMuZ2V0KCdp
:::bnN0YWxhZG9yJykgb3IgJycpLnN0cmlwKCkKICAgICAgICBpZiBpbnN0YWxhZG9y
:::OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBQYXRoKGluc3RhbGFk
:::b3IpLnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToK
:::ICAgICAgICAgICAgICAgIF9mYWxsYShpbnN0YWxhZG9yLCBlKQogICAgICAgIHRy
:::eToKICAgICAgICAgICAgc2h1dGlsLnJtdHJlZShhcHBkaXIpCiAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgZm9yIHAgaW4gc29ydGVkKGFwcGRp
:::ci5yZ2xvYignKicpLCByZXZlcnNlPVRydWUpOgogICAgICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgICAgIGlmIHAuaXNfZmlsZSgpIG9yIHAuaXNfc3lt
:::bGluaygpOgogICAgICAgICAgICAgICAgICAgICAgICBwLnVubGluaygpCiAgICAg
:::ICAgICAgICAgICAgICAgZWxpZiBwLmlzX2RpcigpOgogICAgICAgICAgICAgICAg
:::ICAgICAgICBwLnJtZGlyKCkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgIHJldHVybiBmYWxs
:::b3MKCiAgICAjIC0tLS0gTGludXg6IGVsIGluc3RhbGFkb3IgY3JlYSB0b2RvIGNv
:::biBub21icmVzIGZpam9zIC0tLS0KICAgIGhvbWUgPSBQYXRoLmhvbWUoKQogICAg
:::Y2ZnID0gUGF0aChvcy5lbnZpcm9uLmdldCgnWERHX0NPTkZJR19IT01FJykgb3Ig
:::aG9tZSAvICcuY29uZmlnJykKICAgIGluc3QgPSBzdHIoQUpVU1RFUy5nZXQoJ2lu
:::c3RhbGFkb3InKSBvciAnJykuc3RyaXAoKQogICAgY2FuZGlkYXRvcyA9IFsKICAg
:::ICAgICBob21lIC8gJ011c2lrQUxBTi5zaCcsCiAgICAgICAgaG9tZSAvICcubG9j
:::YWwnIC8gJ3NoYXJlJyAvICdhcHBsaWNhdGlvbnMnIC8gJ011c2lrQUxBTi5kZXNr
:::dG9wJywKICAgICAgICBjZmcgLyAnZmlzaCcgLyAnZnVuY3Rpb25zJyAvICdtdXNp
:::a2FsYW4uZmlzaCcsCiAgICAgICAgaG9tZSAvICcubG9jYWwnIC8gJ2JpbicgLyAn
:::bXVzaWthbGFuJywKICAgIF0KICAgIGZvciBkIGluIHtzdHIoX2Rpcl9lc2NyaXRv
:::cmlvX2xpbnV4KCkpLCBzdHIoaG9tZSAvICdEZXNrdG9wJyksCiAgICAgICAgICAg
:::ICAgc3RyKGhvbWUgLyAnRXNjcml0b3JpbycpfToKICAgICAgICBjYW5kaWRhdG9z
:::LmFwcGVuZChQYXRoKGQpIC8gJ011c2lrQUxBTi5kZXNrdG9wJykKICAgIGlmIGlu
:::c3Q6CiAgICAgICAgY2FuZGlkYXRvcy5hcHBlbmQoUGF0aChpbnN0KSkKICAgIHZp
:::c3RvcyA9IHNldCgpCiAgICBmb3IgcCBpbiBjYW5kaWRhdG9zOgogICAgICAgIHNw
:::ID0gc3RyKHApCiAgICAgICAgaWYgc3AgaW4gdmlzdG9zOgogICAgICAgICAgICBj
:::b250aW51ZQogICAgICAgIHZpc3Rvcy5hZGQoc3ApCiAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICBpZiBub3QgcC5leGlzdHMoKSBhbmQgbm90IHAuaXNfc3ltbGluaygp
:::OgogICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgaWYgcC5zdWZm
:::aXggPT0gJy5zaCcgb3IgKGluc3QgYW5kIHNwID09IGluc3QpOgogICAgICAgICAg
:::ICAgICAgIyBQb3Igc2VndXJpZGFkOiBzb2xvIGJvcnJhciBzaSBlbCBhcmNoaXZv
:::IGVzIHJlYWxtZW50ZQogICAgICAgICAgICAgICAgIyBlbCBpbnN0YWxhZG9yIGRl
:::IE11c2lrQUxBTiB5IG5vIG90cmEgY29zYSBjb24gZXNlIG5vbWJyZS4KICAgICAg
:::ICAgICAgICAgIGNhYiA9IHAucmVhZF90ZXh0KGVuY29kaW5nPSd1dGYtOCcsIGVy
:::cm9ycz0ncmVwbGFjZScpWzo0MDBdCiAgICAgICAgICAgICAgICBpZiAnbXVzaWth
:::bGFuJyBub3QgaW4gY2FiLmxvd2VyKCk6CiAgICAgICAgICAgICAgICAgICAgY29u
:::dGludWUKICAgICAgICAgICAgcC51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb24gYXMgZToKICAgICAgICAgICAgX2ZhbGxhKHAsIGUpCiAgICBzaHV0aWwu
:::cm10cmVlKEFQUF9ESVIsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIGlmIEFQUF9E
:::SVIuZXhpc3RzKCk6CiAgICAgICAgZmFsbG9zLmFwcGVuZChzdHIoQVBQX0RJUikg
:::KyAnIChubyBzZSBwdWRvIGJvcnJhciBkZWwgdG9kbyknKQogICAgcmV0dXJuIGZh
:::bGxvcwoKCmRlZiBfbGltcGllemFfZGlmZXJpZGFfd2luZG93cygpOgogICAgIiIi
:::Q29tYW5kbyBhcGFydGUgeSBPQ1VMVE8gcXVlIGJvcnJhIGxhIGNhcnBldGEgZGUg
:::ZGF0b3MgeSBlbCAuYmF0CiAgICBjdWFuZG8gbGEgYXBwIHlhIHNlIGhhIGNlcnJh
:::ZG8gKHN1IHB5dGhvbncgYmxvcXVlYSBsb3MgYXJjaGl2b3MKICAgIG1pZW50cmFz
:::IGNvcnJlKS4gRXNwZXJhIDIgcywgYm9ycmEgeSByZWludGVudGEgdW5hIHZleiBt
:::w6FzLiIiIgogICAgYmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykKICAg
:::IGFwcGRpciA9IFBhdGgoYmFzZSkgLyAnTXVzaWtBTEFOJyBpZiBiYXNlIGVsc2Ug
:::QVBQX0RJUgogICAgaW5zdGFsYWRvciA9IHN0cihBSlVTVEVTLmdldCgnaW5zdGFs
:::YWRvcicpIG9yICcnKS5zdHJpcCgpCiAgICBvcmRlbiA9ICgndGltZW91dCAvdCAy
:::IC9ub2JyZWFrID5udWwgJiBybWRpciAvcyAvcSAiJwogICAgICAgICAgICAgKyBz
:::dHIoYXBwZGlyKSArICciJwogICAgICAgICAgICAgJyAmIHBpbmcgLW4gMiAxMjcu
:::MC4wLjEgPm51bCcKICAgICAgICAgICAgICcgJiBybWRpciAvcyAvcSAiJyArIHN0
:::cihhcHBkaXIpICsgJyInKQogICAgaWYgaW5zdGFsYWRvcjoKICAgICAgICBvcmRl
:::biArPSAnICYgZGVsIC9mIC9xICInICsgaW5zdGFsYWRvciArICciJwogICAgdHJ5
:::OgogICAgICAgICMgQ1JFQVRFX05PX1dJTkRPVyAoMHgwODAwMDAwMCk6IHNpbiBj
:::b25zb2xhIHBhcnBhZGVhbnRlCiAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihvcmRl
:::biwgc2hlbGw9VHJ1ZSwgY3JlYXRpb25mbGFncz0weDA4MDAwMDAwKQogICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoKZGVmIF9ndWFyZGFyX2luc3Rh
:::bGFkb3JfZGVzZGVfZW50b3JubygpOgogICAgIiIiW3YyLjI1XSBFbCBpbnN0YWxh
:::ZG9yICguc2ggZGUgTGludXggLyAuYmF0IGRlIFdpbmRvd3MpIGF2aXNhIGRlIHN1
:::CiAgICBydXRhIGNvbiBsYSB2YXJpYWJsZSBkZSBlbnRvcm5vIE1VU0lLQUxBTl9J
:::TlNUQUxBRE9SOiBzZSBndWFyZGEgZW4KICAgIGxvcyBhanVzdGVzIHBhcmEgcXVl
:::IE9wY2lvbmVzIHB1ZWRhIHJlaW5zdGFsYXIvcmVwYXJhciB5IHBhcmEgcXVlIGxh
:::CiAgICBkZXNpbnN0YWxhY2nDs24gc2VwYSBkw7NuZGUgZXN0w6EgZWwgaW5zdGFs
:::YWRvci4iIiIKICAgIGluc19lbnYgPSBvcy5lbnZpcm9uLmdldCgnTVVTSUtBTEFO
:::X0lOU1RBTEFET1InKSBvciAnJwogICAgaWYgaW5zX2VudiBhbmQgUGF0aChpbnNf
:::ZW52KS5pc19maWxlKCk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBpbnNfcmVz
:::ID0gc3RyKFBhdGgoaW5zX2VudikucmVzb2x2ZSgpKQogICAgICAgICAgICBpZiBB
:::SlVTVEVTLmdldCgnaW5zdGFsYWRvcicpICE9IGluc19yZXM6CiAgICAgICAgICAg
:::ICAgICBBSlVTVEVTWydpbnN0YWxhZG9yJ10gPSBpbnNfcmVzCiAgICAgICAgICAg
:::ICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgIHBhc3MKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdXRpbHMKZGVm
:::IGZtdF90YW0obik6CiAgICBpZiBub3QgbjoKICAgICAgICByZXR1cm4gJ+KAlCcK
:::ICAgIG4gPSBmbG9hdChuKQogICAgZm9yIHUgaW4gKCdCJywgJ0tpQicsICdNaUIn
:::LCAnR2lCJyk6CiAgICAgICAgaWYgbiA8IDEwMjQgb3IgdSA9PSAnR2lCJzoKICAg
:::ICAgICAgICAgcmV0dXJuIGYne2ludChuKX0ge3V9JyBpZiB1ID09ICdCJyBlbHNl
:::IGYne246LjFmfSB7dX0nCiAgICAgICAgbiAvPSAxMDI0CgoKZGVmIGZtdF90aWVt
:::KHMpOgogICAgaWYgcyBpcyBOb25lOgogICAgICAgIHJldHVybiAn4oCUJwogICAg
:::cyA9IGludChzKQogICAgaCwgciA9IGRpdm1vZChzLCAzNjAwKQogICAgbSwgeCA9
:::IGRpdm1vZChyLCA2MCkKICAgIHJldHVybiBmJ3tofTp7bTowMmR9Ont4OjAyZH0n
:::IGlmIGggZWxzZSBmJ3ttOjAyZH06e3g6MDJkfScKCgpkZWYgbGltcGlhcl9ub21i
:::cmUodCk6CiAgICB0ID0gcmUuc3ViKHInWzw+OiIvXFx8PypceDAwLVx4MWZdJywg
:::J18nLCBzdHIodCkpLnN0cmlwKCcgLicpCiAgICByZXR1cm4gdFs6MTUwXSBvciAn
:::c2luX3RpdHVsbycKCgpkZWYgc2luX3BsYXlsaXN0KHVybCk6CiAgICAiIiJRdWl0
:::YSBlbCBwYXLDoW1ldHJvIGxpc3Q9IGRlIGxhIFVSTCAobW9kbyBzb2xvIHZpZGVv
:::KS4iIiIKICAgIHRyeToKICAgICAgICBwID0gdXJscGFyc2UodXJsKQogICAgICAg
:::IHEgPSBwYXJzZV9xcyhwLnF1ZXJ5KQogICAgICAgIGlmICdsaXN0JyBpbiBxOgog
:::ICAgICAgICAgICBkZWwgcVsnbGlzdCddCiAgICAgICAgICAgIHJldHVybiB1cmx1
:::bnBhcnNlKHAuX3JlcGxhY2UocXVlcnk9dXJsZW5jb2RlKHEsIGRvc2VxPVRydWUp
:::KSksIFRydWUKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAg
:::cmV0dXJuIHVybCwgRmFsc2UKCgojIHYyLjI3OiBwYXJhbWV0cm8gwqtzcMK7IGRl
:::bCBmaWx0cm8gb2ZpY2lhbCBkZSBDQU5DSU9ORVMgZGUgbGEgYnVzcXVlZGEKIyBk
:::ZSBtdXNpYy55b3V0dWJlLmNvbSAodmlhIFlvdXR1YmVNdXNpY1NlYXJjaFVSTElF
:::IGRlIHl0LWRscCkKU1BfQ0FOQ0lPTkVTX1lUTSA9ICdFZ1dLQVFJSUFXb0tFQW9R
:::QXhBRUVBa1FCUSUzRCUzRCcKCiMgdjIuMjg6IGNhZGEgdGFyZWEgU09MTyBkZXNh
:::Y3RpdmEgU1VTIGJvdG9uZXMuIEFudGVzIGN1YWxxdWllciB0YXJlYQojIChpbmNs
:::dWlkYSBsYSBidXNxdWVkYSkgZGVzYWN0aXZhYmEgVE9ETyBlbCBwYW5lbDogZGVz
:::Y2FyZ2FyLAojIGNvbXByb2JhciwgYWJyaXIvY2FtYmlhciBjYXJwZXRhIHkgb3Bj
:::aW9uZXMgc2UgcXVlZGFiYW4gbXVlcnRvcywgeQojIGNvbiBlbCBmYWxsbyBkZWwg
:::wqtmaW7CuyBkZSBsYSBidXNxdWVkYSAodjIuMjcpIHNlIHF1ZWRhYmFuIG11ZXJ0
:::b3MKIyBQQVJBIFNJRU1QUkUuIExvcyBub21icmVzIHNvbiBhdHJpYnV0b3MgZGUg
:::bGEgQXBwOyBsbyBxdWUgbm8gZXN0ZQojIGVuIGxhIGxpc3RhIChjYXJwZXRhLCBv
:::cGNpb25lcywgcGVnYXIuLi4pIE5VTkNBIHNlIGRlc2FjdGl2YS4KR1JVUE9TX0FD
:::Q0lPTiA9IHsKICAgICdidXNxdWVkYSc6ICgnYnRuX2J1c2NhcicsICdidG5fYnVz
:::cV94JyksCiAgICAnZGVzY2FyZ2EnOiAoJ2J0bl9kZXNjYXJnYXInLCAnYnRuX2Rl
:::c2Nfc2VsJyksCiAgICAnZXN0aW1hY2lvbic6ICgnYnRuX2VzdGltYXInLCksCiAg
:::ICAnY29tcHJvYmFjaW9uJzogKCdidG5fY29tcHJvYmFyJywpLAogICAgJ2FjdHVh
:::bGl6YWNpb24nOiAoKSwKfQoKCmRlZiBfY29tcGxldGFyX2NhbmFsZXMoaXRlbXMs
:::IGhpbG9zPTYpOgogICAgIiIidjIuMjc6IGxhIGLDunNxdWVkYSBwbGFuYSBkZSBZ
:::b3VUdWJlIE11c2ljIHRyYWUgc29sbyBpZCB5IHTDrXR1bG8KICAgIChzaW4gY2Fu
:::YWwpLiBFc3RvIGNvbXBsZXRhIGVsIENBTkFMIGRlIGNhZGEgcmVzdWx0YWRvIGNv
:::biBlbAogICAgZW5kcG9pbnQgcMO6YmxpY28gb2VtYmVkIGRlIFlvdVR1YmU6IHVu
:::YSBwZXRpY2nDs24gSFRUUCBsaWdlcmEgcXVlCiAgICBOTyBwYXNhIHBvciBsYSB2
:::ZXJpZmljYWNpw7NuIGFudGktYm90IGRlbCByZXByb2R1Y3RvciAoYSBkaWZlcmVu
:::Y2lhCiAgICBkZSBleHRyYWVyIGNhZGEgdmlkZW8gY29uIHl0LWRscCwgcXVlIHPD
:::rSBsYSBkaXNwYXJhKS4gVmEgZW4KICAgIHBhcmFsZWxvIHkgZXMgYmVzdC1lZmZv
:::cnQ6IGxvIHF1ZSBubyBzZSBjb21wbGV0ZSBzZSBtdWVzdHJhIGNvbgogICAgwqvi
:::gJTCuyB5IGphbcOhcyByb21wZSBsYSBsaXN0YSB5YSBjb25zZWd1aWRhLiIiIgog
:::ICAgdHJ5OgogICAgICAgIGZyb20gY29uY3VycmVudC5mdXR1cmVzIGltcG9ydCBU
:::aHJlYWRQb29sRXhlY3V0b3IKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::cmV0dXJuCgogICAgZGVmIHRyYWJham8oaXQpOgogICAgICAgIHRyeToKICAgICAg
:::ICAgICAgdSA9ICgnaHR0cHM6Ly93d3cueW91dHViZS5jb20vb2VtYmVkP3VybD0n
:::CiAgICAgICAgICAgICAgICAgKyAnaHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0
:::Y2g/dj0nICsgaXRbJ2lkJ10KICAgICAgICAgICAgICAgICArICcmZm9ybWF0PWpz
:::b24nKQogICAgICAgICAgICByID0gdXJsb3BlbihSZXF1ZXN0KHUsIGhlYWRlcnM9
:::eydVc2VyLUFnZW50JzogJ01vemlsbGEvNS4wJ30pLAogICAgICAgICAgICAgICAg
:::ICAgICAgICB0aW1lb3V0PTEwKQogICAgICAgICAgICBkID0ganNvbi5sb2Fkcyhy
:::LnJlYWQoKS5kZWNvZGUoJ3V0Zi04JykpCiAgICAgICAgICAgIGNhbmFsID0gc3Ry
:::KGQuZ2V0KCdhdXRob3JfbmFtZScpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgICAg
:::ICMgbG9zIGNhbmFsZXMgZGUgbcO6c2ljYSBkZSBZb3VUdWJlIGxsZXZhbiBlbCBz
:::dWZpam8gwqsgLSBUb3BpY8K7CiAgICAgICAgICAgIGNhbmFsID0gcmUuc3ViKHIn
:::XHMrLVxzK1RvcGljJCcsICcnLCBjYW5hbCkuc3RyaXAoKQogICAgICAgICAgICBp
:::ZiBjYW5hbDoKICAgICAgICAgICAgICAgIGl0WydjYW5hbCddID0gY2FuYWxbOjM4
:::XQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKCiAg
:::ICB0cnk6CiAgICAgICAgd2l0aCBUaHJlYWRQb29sRXhlY3V0b3IobWF4X3dvcmtl
:::cnM9bWF4KDEsIGhpbG9zKSkgYXMgcG9vbDoKICAgICAgICAgICAgbGlzdChwb29s
:::Lm1hcCh0cmFiYWpvLCBpdGVtcykpCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAg
:::ICAgIHBhc3MKCgpkZWYgX2l0ZW1zX2RlX2J1c3F1ZWRhKGluZm8pOgogICAgIiIi
:::Q29udmllcnRlIGxhcyBlbnRyYWRhcyBwbGFuYXMgZGUgdW5hIGJ1c3F1ZWRhIChk
:::ZSBZb3VUdWJlIE11c2ljCiAgICBvIGRlIFlvdVR1YmUpIGVuIGxhIGxpc3RhIGRl
:::IGRpY3RzIHF1ZSBwaW50YSBsYSB0YWJsYSBkZWwgYnVzY2Fkb3IuCiAgICBTZSBx
:::dWVkYSBzb2xvIGNvbiBWSURFT1MgaW5kaXZpZHVhbGVzIChkZXNjYXJ0YSBhbGJ1
:::bWVzLCBsaXN0YXMgeQogICAgYXJ0aXN0YXMgcXVlIGN1ZWxhbiBlbiBsYSBidXNx
:::dWVkYSBkZSBNdXNpYyksIHF1aXRhIGR1cGxpY2Fkb3MgeQogICAgbm9ybWFsaXph
:::IGxhcyBVUkxzIGEgd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9Li4uIiIiCiAgICBp
:::dGVtcyA9IFtdCiAgICB2aXN0b3MgPSBzZXQoKQogICAgZm9yIGUgaW4gKGluZm8u
:::Z2V0KCdlbnRyaWVzJykgb3IgW10pOgogICAgICAgIHUgPSBzdHIoZS5nZXQoJ3Vy
:::bCcpIG9yIGUuZ2V0KCd3ZWJwYWdlX3VybCcpIG9yICcnKQogICAgICAgIGVpZCA9
:::IHN0cihlLmdldCgnaWQnKSBvciAnJykKICAgICAgICBpZiB1IGFuZCBub3QgdS5z
:::dGFydHN3aXRoKCdodHRwJyk6CiAgICAgICAgICAgIHUgPSAnaHR0cHM6Ly93d3cu
:::eW91dHViZS5jb20vd2F0Y2g/dj0nICsgKGVpZCBvciB1KQogICAgICAgIGVsaWYg
:::bm90IHUgYW5kIGVpZDoKICAgICAgICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0
:::dWJlLmNvbS93YXRjaD92PScgKyBlaWQKICAgICAgICBpZiBub3QgdS5zdGFydHN3
:::aXRoKCdodHRwJyk6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaWYgJy93
:::YXRjaCcgbm90IGluIHUgYW5kICd5b3V0dS5iZS8nIG5vdCBpbiB1OgogICAgICAg
:::ICAgICBjb250aW51ZSAgIyBhbGJ1bSwgbGlzdGEgZGUgcmVwcm9kdWNjaW9uIG8g
:::YXJ0aXN0YQogICAgICAgIG0gPSAocmUuc2VhcmNoKHInWz8mXXY9KFtBLVphLXow
:::LTlfLV17Nix9KScsIHUpCiAgICAgICAgICAgICBvciByZS5zZWFyY2gocid5b3V0
:::dVwuYmUvKFtBLVphLXowLTlfLV17Nix9KScsIHUpKQogICAgICAgIHZpZCA9IG0u
:::Z3JvdXAoMSkgaWYgbSBlbHNlIChlaWQgb3IgTm9uZSkKICAgICAgICBpZiBub3Qg
:::dmlkIG9yIHZpZCBpbiB2aXN0b3M6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
:::ICAgdmlzdG9zLmFkZCh2aWQpCiAgICAgICAgdSA9IHJlLnN1YihyJ15odHRwcz86
:::Ly9tdXNpY1wueW91dHViZVwuY29tLycsCiAgICAgICAgICAgICAgICAgICAnaHR0
:::cHM6Ly93d3cueW91dHViZS5jb20vJywgdSkKICAgICAgICBkdXIgPSBlLmdldCgn
:::ZHVyYXRpb24nKQogICAgICAgIGl0ZW1zLmFwcGVuZChkaWN0KAogICAgICAgICAg
:::ICB1cmw9dSwKICAgICAgICAgICAgaWQ9dmlkLAogICAgICAgICAgICB0aXR1bG89
:::c3RyKGUuZ2V0KCd0aXRsZScpIG9yICc/JylbOjkwXSwKICAgICAgICAgICAgY2Fu
:::YWw9c3RyKGUuZ2V0KCdjaGFubmVsJykgb3IgZS5nZXQoJ3VwbG9hZGVyJykgb3Ig
:::JycpWzozOF0sCiAgICAgICAgICAgIGR1cj0oaW50KGR1cikgaWYgaXNpbnN0YW5j
:::ZShkdXIsIChpbnQsIGZsb2F0KSkKICAgICAgICAgICAgICAgICBhbmQgZHVyIGVs
:::c2UgTm9uZSkpKQogICAgcmV0dXJuIGl0ZW1zCgoKZGVmIF9idXNjYXJfeXRtX3Jh
:::cGlkYShxLCBsaW1pdGU9MTIsIHRpbWVvdXQ9OCk6CiAgICAiIiJ2Mi4yODogYnVz
:::cXVlZGEgZGUgQ0FOQ0lPTkVTIHBvciBsYSBBUEkgaW50ZXJuYSBkZSBZb3VUdWJl
:::IE11c2ljCiAgICAoSW5uZXJUdWJlLCBsYSBtaXNtYSBxdWUgdXNhIGxhIHByb3Bp
:::YSB3ZWIgZGUgbXVzaWMueW91dHViZS5jb20pOgogICAgVU5BIHNvbGEgcGV0aWNp
:::b24gUE9TVCBkZSB+MCw1IHMg4oCUIGZyZW50ZSBhIGxvcyAxMC0zMCBzIGRlIGxh
:::IHZpYQogICAgYW50ZXJpb3IgKHl0LWRscCBleHRyYXllbmRvIGxhIHBhZ2luYSB3
:::ZWIgZGUgcmVzdWx0YWRvcywgY29uIHN1CiAgICB2ZXJpZmljYWNpb24gYW50aS1i
:::b3QpIOKAlCB5IHNpbiB5dC1kbHAsIHNpbiBjb29raWVzIHkgc2luIEpTLgogICAg
:::RGV2dWVsdmUgbGEgbWlzbWEgbGlzdGEgZGUgZGljdHMgcXVlIF9pdGVtc19kZV9i
:::dXNxdWVkYTsgc2kgbGEgQVBJCiAgICBjYW1iaWEgbyBubyByZXNwb25kZSBsYW56
:::YSBleGNlcGNpb24geSBlbCBsbGFtYWRvciB1c2EgbGEgdmlhCiAgICBsZW50YSBj
:::b21vIHJlc3BhbGRvLiBFbCBjYW5hbCBzYWxlIGRlbCBydW4gcXVlIGVubGF6YSBh
:::bCBjYW5hbCB5CiAgICBsYSBkdXJhY2lvbiBkZSBsb3MgVklERU9TIHZpZW5lIGFs
:::IGZpbmFsIGRlbCBzdWJ0aXR1bG8gKMKrQXJ0aXN0YSDigKIKICAgIDk2IE0gZGUg
:::dmlzdWFsaXphY2lvbmVzIOKAoiA0OjMzwrspOyBlbiBsYXMgQ0FOQ0lPTkVTIE11
:::c2ljIG5vIGxhIGRhOgogICAgbGEgZmlsYSBsYSBtdWVzdHJhIGNvbiDCq+KAlMK7
:::LiIiIgogICAgY3VlcnBvID0ganNvbi5kdW1wcyh7CiAgICAgICAgJ2NvbnRleHQn
:::OiB7J2NsaWVudCc6IHsKICAgICAgICAgICAgJ2NsaWVudE5hbWUnOiAnV0VCX1JF
:::TUlYJywKICAgICAgICAgICAgJ2NsaWVudFZlcnNpb24nOiAnMS4yMDI0MDQwMS4w
:::MS4wMCcsCiAgICAgICAgICAgICdobCc6ICdlcycsICdnbCc6ICdVUycsCiAgICAg
:::ICAgfX0sCiAgICAgICAgJ3F1ZXJ5Jzogc3RyKHEpLAogICAgICAgICdwYXJhbXMn
:::OiAnRWdJUUFRPT0nLCAgIyBmaWx0cm8gb2ZpY2lhbCDCq0NhbmNpb25lc8K7IGRl
:::IE11c2ljCiAgICB9KS5lbmNvZGUoJ3V0Zi04JykKICAgIHBldGljaW9uID0gUmVx
:::dWVzdCgKICAgICAgICAnaHR0cHM6Ly9tdXNpYy55b3V0dWJlLmNvbS95b3V0dWJl
:::aS92MS9zZWFyY2g/cHJldHR5UHJpbnQ9ZmFsc2UnLAogICAgICAgIGRhdGE9Y3Vl
:::cnBvLAogICAgICAgIGhlYWRlcnM9ewogICAgICAgICAgICAnQ29udGVudC1UeXBl
:::JzogJ2FwcGxpY2F0aW9uL2pzb24nLAogICAgICAgICAgICAnVXNlci1BZ2VudCc6
:::ICdNb3ppbGxhLzUuMCAoWDExOyBMaW51eCB4ODZfNjQ7IHJ2OjEyOC4wKSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ0dlY2tvLzIwMTAwMTAxIEZpcmVmb3gv
:::MTI4LjAnLAogICAgICAgICAgICAnWC1Zb3VUdWJlLUNsaWVudC1OYW1lJzogJzY3
:::JywKICAgICAgICAgICAgJ1gtWW91VHViZS1DbGllbnQtVmVyc2lvbic6ICcxLjIw
:::MjQwNDAxLjAxLjAwJywKICAgICAgICAgICAgJ09yaWdpbic6ICdodHRwczovL211
:::c2ljLnlvdXR1YmUuY29tJywKICAgICAgICAgICAgJ1JlZmVyZXInOiAnaHR0cHM6
:::Ly9tdXNpYy55b3V0dWJlLmNvbS8nLAogICAgICAgIH0pCiAgICB3aXRoIHVybG9w
:::ZW4ocGV0aWNpb24sIHRpbWVvdXQ9dGltZW91dCkgYXMgcjoKICAgICAgICBkID0g
:::anNvbi5sb2FkcyhyLnJlYWQoKS5kZWNvZGUoJ3V0Zi04JykpCgogICAgZmlsYXMg
:::PSBbXQoKICAgIGRlZiBjb2dlcihub2RvKToKICAgICAgICAjIFJlY29nZSBUT0RP
:::UyBsb3MgbXVzaWNSZXNwb25zaXZlTGlzdEl0ZW1SZW5kZXJlciBxdWUgY3VlbGd1
:::ZW4KICAgICAgICAjIGRlIGxhIHJlc3B1ZXN0YSwgc2VhIGN1YWwgc2VhIGxhIGRp
:::c3Bvc2ljaW9uIChwb3Igc2VjY2lvbmVzLAogICAgICAgICMgcG9yIGVzdGFudGUg
:::bXVzaWNTaGVsZlJlbmRlcmVyIG8gY2FyZCBkZSDCq21lam9yIHJlc3VsdGFkb8K7
:::KS4KICAgICAgICBpZiBpc2luc3RhbmNlKG5vZG8sIGRpY3QpOgogICAgICAgICAg
:::ICBsciA9IG5vZG8uZ2V0KCdtdXNpY1Jlc3BvbnNpdmVMaXN0SXRlbVJlbmRlcmVy
:::JykKICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShsciwgZGljdCk6CiAgICAgICAg
:::ICAgICAgICBmaWxhcy5hcHBlbmQobHIpCiAgICAgICAgICAgIGZvciB2IGluIG5v
:::ZG8udmFsdWVzKCk6CiAgICAgICAgICAgICAgICBjb2dlcih2KQogICAgICAgIGVs
:::aWYgaXNpbnN0YW5jZShub2RvLCBsaXN0KToKICAgICAgICAgICAgZm9yIHYgaW4g
:::bm9kbzoKICAgICAgICAgICAgICAgIGNvZ2VyKHYpCgogICAgY29nZXIoZC5nZXQo
:::J2NvbnRlbnRzJykgb3Ige30pCgogICAgZGVmIF9ydW5zKGNvbCk6CiAgICAgICAg
:::ZmMgPSBjb2wuZ2V0KCdtdXNpY1Jlc3BvbnNpdmVMaXN0SXRlbUZsZXhDb2x1bW5S
:::ZW5kZXJlcicpIG9yIHt9CiAgICAgICAgcmV0dXJuICgoZmMuZ2V0KCd0ZXh0Jykg
:::b3Ige30pLmdldCgncnVucycpKSBvciBbXQoKICAgIGl0ZW1zID0gW10KICAgIHZp
:::c3RvcyA9IHNldCgpCiAgICBmb3IgbHIgaW4gZmlsYXM6CiAgICAgICAgY29scyA9
:::IGxyLmdldCgnZmxleENvbHVtbnMnKSBvciBbXQogICAgICAgIGlmIG5vdCBjb2xz
:::OgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHIwID0gX3J1bnMoY29sc1sw
:::XSkKICAgICAgICBpZiBub3QgcjA6CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
:::ICAgdmlkID0gTm9uZQogICAgICAgIGZvciBlcCBpbiAocjBbMF0uZ2V0KCduYXZp
:::Z2F0aW9uRW5kcG9pbnQnKSBvciB7fSwpOgogICAgICAgICAgICB3ZSA9IGVwLmdl
:::dCgnd2F0Y2hFbmRwb2ludCcpIG9yIHt9CiAgICAgICAgICAgIGlmIHdlLmdldCgn
:::dmlkZW9JZCcpOgogICAgICAgICAgICAgICAgdmlkID0gc3RyKHdlWyd2aWRlb0lk
:::J10pCiAgICAgICAgICAgICAgICBicmVhawogICAgICAgIGlmIG5vdCB2aWQ6CiAg
:::ICAgICAgICAgIGNvbnRpbnVlICAjIGFsYnVtLCBhcnRpc3RhIG8gbGlzdGE6IG5v
:::IGVzIHVuIHZpZGVvIGRlc2NhcmdhYmxlCiAgICAgICAgaWYgdmlkIGluIHZpc3Rv
:::czoKICAgICAgICAgICAgY29udGludWUKICAgICAgICB0aXR1bG8gPSAnJy5qb2lu
:::KHguZ2V0KCd0ZXh0JywgJycpIGZvciB4IGluIHIwKS5zdHJpcCgpCiAgICAgICAg
:::aWYgbm90IHRpdHVsbzoKICAgICAgICAgICAgY29udGludWUKICAgICAgICB2aXN0
:::b3MuYWRkKHZpZCkKICAgICAgICBjYW5hbCA9ICcnCiAgICAgICAgZHVyID0gTm9u
:::ZQogICAgICAgIGlmIGxlbihjb2xzKSA+IDE6CiAgICAgICAgICAgIHJzMSA9IF9y
:::dW5zKGNvbHNbMV0pCiAgICAgICAgICAgICMgQ2FuYWw6IGVsIHJ1biBxdWUgRU5M
:::QVpBIGEgdW4gY2FuYWwgKGJyb3dzZUlkIFVDLi4uKS4gRW4KICAgICAgICAgICAg
:::IyBNdXNpYyBsYXMgY2FuY2lvbmVzIHZpZW5lbiBjb21vIMKrQ2FuY2nDs24g4oCi
:::IEFydGlzdGHCuyB5IGxvcwogICAgICAgICAgICAjIHZpZGVvcyBjb21vIMKrQXJ0
:::aXN0YSDigKIgOTYgTSBkZSB2aXN1YWxpemFjaW9uZXMg4oCiIDQ6MzPCuywKICAg
:::ICAgICAgICAgIyBhc2kgcXVlIGVsIHRyb3pvIGRlIHRleHRvIG5vIGJhc3RhIChz
:::YWxlbiBsYXMgdmlzdGFzKS4KICAgICAgICAgICAgZm9yIHggaW4gcnMxOgogICAg
:::ICAgICAgICAgICAgbmF2ID0gKHguZ2V0KCduYXZpZ2F0aW9uRW5kcG9pbnQnKSBv
:::ciB7fSkKICAgICAgICAgICAgICAgIGJlID0gKG5hdi5nZXQoJ2Jyb3dzZUVuZHBv
:::aW50Jykgb3Ige30pCiAgICAgICAgICAgICAgICBiaWQgPSBzdHIoYmUuZ2V0KCdi
:::cm93c2VJZCcpIG9yICcnKQogICAgICAgICAgICAgICAgaWYgYmlkLnN0YXJ0c3dp
:::dGgoJ1VDJykgYW5kIHguZ2V0KCd0ZXh0Jyk6CiAgICAgICAgICAgICAgICAgICAg
:::Y2FuYWwgPSBzdHIoeFsndGV4dCddKS5zdHJpcCgpCiAgICAgICAgICAgICAgICAg
:::ICAgYnJlYWsKICAgICAgICAgICAgIyBEdXJhY2lvbjogZWwgdWx0aW1vIHRyb3pv
:::IGNvbiBmb3JtYSBkZSB0aWVtcG8gKDQ6MzMsCiAgICAgICAgICAgICMgMTowMjoz
:::MCk7IGVuIGxhcyBjYW5jaW9uZXMgTXVzaWMgbm8gbGEgdHJhZQogICAgICAgICAg
:::ICBmb3IgeCBpbiByZXZlcnNlZChyczEpOgogICAgICAgICAgICAgICAgbW0gPSBy
:::ZS5tYXRjaChyJ14oXGQrKTooXGRcZCkoPzo6KFxkXGQpKT8kJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RyKHguZ2V0KCd0ZXh0Jykgb3IgJycpLnN0
:::cmlwKCkpCiAgICAgICAgICAgICAgICBpZiBtbToKICAgICAgICAgICAgICAgICAg
:::ICBhLCBiLCBjID0gbW0uZ3JvdXBzKCkKICAgICAgICAgICAgICAgICAgICBkdXIg
:::PSAoKGludChhKSAqIDM2MDAgKyBpbnQoYikgKiA2MCArIGludChjKSkgaWYgYwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBlbHNlIChpbnQoYSkgKiA2MCArIGlu
:::dChiKSkpCiAgICAgICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICAgICAgIyBS
:::ZXNwYWxkbyBwb3IgdGV4dG8gc2kgbm8gaGFiaWEgZW5sYWNlIGFsIGNhbmFsCiAg
:::ICAgICAgICAgIGlmIG5vdCBjYW5hbDoKICAgICAgICAgICAgICAgIHRvZG8gPSAn
:::Jy5qb2luKHguZ2V0KCd0ZXh0JywgJycpIGZvciB4IGluIHJzMSkKICAgICAgICAg
:::ICAgICAgIHBhcnRlcyA9IHRvZG8uc3BsaXQoJyDigKIgJykKICAgICAgICAgICAg
:::ICAgIGNhbmFsID0gKHBhcnRlc1sxXSBpZiBsZW4ocGFydGVzKSA+PSAyCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICBlbHNlIHBhcnRlc1swXSkuc3RyaXAoKQogICAg
:::ICAgICAgICBjYW5hbCA9IHJlLnN1YihyJ1xzKy1ccytUb3BpYyQnLCAnJywgY2Fu
:::YWwpLnN0cmlwKCkKICAgICAgICBpdGVtcy5hcHBlbmQoZGljdCgKICAgICAgICAg
:::ICAgdXJsPSdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyB2aWQs
:::CiAgICAgICAgICAgIGlkPXZpZCwKICAgICAgICAgICAgdGl0dWxvPXRpdHVsb1s6
:::OTBdLAogICAgICAgICAgICBjYW5hbD1jYW5hbFs6MzhdLAogICAgICAgICAgICBk
:::dXI9ZHVyKSkKICAgICAgICBpZiBsZW4oaXRlbXMpID49IGxpbWl0ZToKICAgICAg
:::ICAgICAgYnJlYWsKICAgIHJldHVybiBpdGVtcwoKCmRlZiBlc191cmxfcGxheWxp
:::c3QodXJsKToKICAgICIiIlRydWUgc2kgbGEgVVJMIHBlcnRlbmVjZSBhIHVuYSBs
:::aXN0YSBkZSByZXByb2R1Y2Npw7NuIChsbGV2YSBsaXN0PSkuIiIiCiAgICB0cnk6
:::CiAgICAgICAgcmV0dXJuICdsaXN0JyBpbiBwYXJzZV9xcyh1cmxwYXJzZSh1cmwp
:::LnF1ZXJ5KQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFs
:::c2UKCgpkZWYgZXNfc29sb19saXN0YSh1cmwpOgogICAgIiIiVHJ1ZSBzaSBsYSBV
:::UkwgZXMgdW5hIHBsYXlsaXN0IHB1cmEsIHNpbiB2aWRlbyBpbmRpdmlkdWFsIChz
:::aW4gdj0pLiIiIgogICAgdHJ5OgogICAgICAgIHAgPSB1cmxwYXJzZSh1cmwpCiAg
:::ICAgICAgaWYgJ3YnIGluIHBhcnNlX3FzKHAucXVlcnkpIG9yICd5b3V0dS5iZScg
:::aW4gKHAubmV0bG9jIG9yICcnKToKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAg
:::ICAgICAgcmV0dXJuIChwLnBhdGggb3IgJycpLnJzdHJpcCgnLycpLmVuZHN3aXRo
:::KCcvcGxheWxpc3QnKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1
:::cm4gRmFsc2UKCgpkZWYgcnV0YV9leHBhbmQocCk6CiAgICAiIiJDb252aWVydGUg
:::bG8gZXNjcml0byBlbiBlbCBjYW1wbyBkZSBjYXJwZXRhIGVuIHVuYSBydXRhIGRl
:::CiAgICB2ZXJkYWQ6IGV4cGFuZGUgfiB5IH51c3VhcmlvIChvcy5wYXRoLmV4cGFu
:::ZHZhcnMgTk8gbG9zIGV4cGFuZGUpCiAgICB5IGxhcyB2YXJpYWJsZXMgZGUgZW50
:::b3JubywgeSBxdWl0YSBjb21pbGxhcyBzb2JyYW50ZXMuIiIiCiAgICByZXR1cm4g
:::UGF0aChvcy5wYXRoLmV4cGFuZHVzZXIoCiAgICAgICAgb3MucGF0aC5leHBhbmR2
:::YXJzKHN0cihwKS5zdHJpcCgpLnN0cmlwKCciJykpKSkKCgpkZWYgYWJyaXJfY2Fy
:::cGV0YShydXRhKToKICAgICIiIkFicmUgbGEgY2FycGV0YSBlbiBlbCBnZXN0b3Ig
:::ZGUgYXJjaGl2b3MgZGVsIHNpc3RlbWEuCiAgICBEZXZ1ZWx2ZSBUcnVlIHNpIHNl
:::IGxhbnpvIGFsZ3VuIHZpc29yICh2Mi4yOCkuIEVuIExpbnV4IHhkZy1vcGVuCiAg
:::ICBhIHZlY2VzIG5vIGV4aXN0ZSwgbyBleGlzdGUgcGVybyBubyBzYWJlIHF1ZSBo
:::YWNlciBjb24gbGEgcnV0YQogICAgKHNpbiBHVmZzLCBzaW4gbmF2ZWdhZG9yIHBv
:::ciBkZWZlY3RvLi4uKSB5IHNhbGlhIHNpbiBhYnJpciBOQURBIHkKICAgIHNpbiBh
:::dmlzYXI6IGFob3JhIHNlIHBydWViYW4gdmFyaW9zIHZpc29yZXMgcG9yIG9yZGVu
:::IHkgZWwgcXVlCiAgICBmYWxsZSByYXBpZG8gZGVqYSBwYXNvIGFsIHNpZ3VpZW50
:::ZS4gV2luZG93cyBubyBjYW1iaWEuIiIiCiAgICBwID0gc3RyKHJ1dGEpCiAgICBp
:::ZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBvcy5z
:::dGFydGZpbGUocCkgICMgbm9xYTogc29sbyBXaW5kb3dzCiAgICAgICAgICAgIHJl
:::dHVybiBUcnVlCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::cmV0dXJuIEZhbHNlCiAgICB2aXNvcmVzID0gKAogICAgICAgIChbJ3hkZy1vcGVu
:::JywgcF0sIFRydWUpLCAgICAgICMgZ2VuZXJpY286IG1pcmFyIHNpIGZhbGxhIHJh
:::cGlkbwogICAgICAgIChbJ2dpbycsICdvcGVuJywgcF0sIFRydWUpLAogICAgICAg
:::IChbJ2tkZS1vcGVuNScsIHBdLCBGYWxzZSksCiAgICAgICAgKFsna2RlLW9wZW4n
:::LCBwXSwgRmFsc2UpLAogICAgICAgIChbJ3BjbWFuZm0tcXQnLCBwXSwgRmFsc2Up
:::LAogICAgICAgIChbJ3RodW5hcicsIHBdLCBGYWxzZSksCiAgICAgICAgKFsnbmF1
:::dGlsdXMnLCBwXSwgRmFsc2UpLAogICAgICAgIChbJ2RvbHBoaW4nLCBwXSwgRmFs
:::c2UpLAogICAgKQogICAgZm9yIGNtZCwgZXNwZXJhciBpbiB2aXNvcmVzOgogICAg
:::ICAgIGV4ZSA9IHNodXRpbC53aGljaChjbWRbMF0pCiAgICAgICAgaWYgbm90IGV4
:::ZToKICAgICAgICAgICAgY29udGludWUKICAgICAgICB0cnk6CiAgICAgICAgICAg
:::IHByb2MgPSBzdWJwcm9jZXNzLlBvcGVuKAogICAgICAgICAgICAgICAgY21kLCBz
:::dGRvdXQ9c3VicHJvY2Vzcy5ERVZOVUxMLAogICAgICAgICAgICAgICAgc3RkZXJy
:::PXN1YnByb2Nlc3MuREVWTlVMTCwgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBjb250aW51ZQogICAg
:::ICAgIGlmIG5vdCBlc3BlcmFyOgogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAg
:::ICAgICMgTG9zIGdlbmVyaWNvcyAoeGRnLW9wZW4vZ2lvKSBhIHZlY2VzIHNhbGVu
:::IGFsIGluc3RhbnRlIGNvbiB1bgogICAgICAgICMgZXJyb3IgKHNpbiBHVmZzLCBz
:::aW4gbmFkYSBhc29jaWFkby4uLikuIFNpIHNpZ3VlIHZpdm8gbyBzYWxpbwogICAg
:::ICAgICMgYmllbiwgZnVuY2lvbm87IHNpIG5vLCBwcm9iYW1vcyBlbCBzaWd1aWVu
:::dGUgdmlzb3IuCiAgICAgICAgdHJ5OgogICAgICAgICAgICB0aW1lLnNsZWVwKDAu
:::NCkKICAgICAgICAgICAgaWYgcHJvYy5wb2xsKCkgaXMgTm9uZSBvciBwcm9jLnBv
:::bGwoKSA9PSAwOgogICAgICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgcmV0
:::dXJuIEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGZmbXBlZwpkZWYgYnVzY2Fy
:::X2ZmbXBlZygpOgogICAgZXhlID0gc2h1dGlsLndoaWNoKCdmZm1wZWcnKQogICAg
:::aWYgZXhlOgogICAgICAgIHJldHVybiBQYXRoKGV4ZSkKICAgIGNhbmRpZGF0b3Mg
:::PSBbCiAgICAgICAgQVBQX0RJUiAvICdmZm1wZWcnIC8gJ2JpbicgLyAnZmZtcGVn
:::LmV4ZScsCiAgICAgICAgQVBQX0RJUiAvICdmZm1wZWcnIC8gJ2JpbicgLyAnZmZt
:::cGVnJywKICAgICAgICBBUFBfRElSIC8gJ3J1bnRpbWUnIC8gJ2ZmbXBlZy5leGUn
:::LAogICAgXQogICAgZm9yIHAgaW4gY2FuZGlkYXRvczoKICAgICAgICBpZiBwLmV4
:::aXN0cygpOgogICAgICAgICAgICByZXR1cm4gcAogICAgcmV0dXJuIE5vbmUKCgpk
:::ZWYgYnVzY2FyX2ZmcHJvYmUoZmZtcGVnKToKICAgIGlmIGZmbXBlZyBpcyBOb25l
:::OgogICAgICAgIHJldHVybiBzaHV0aWwud2hpY2goJ2ZmcHJvYmUnKQogICAgcCA9
:::IGZmbXBlZy53aXRoX25hbWUoJ2ZmcHJvYmUuZXhlJyBpZiBvcy5uYW1lID09ICdu
:::dCcgZWxzZSAnZmZwcm9iZScpCiAgICBpZiBwLmV4aXN0cygpOgogICAgICAgIHJl
:::dHVybiBwCiAgICByZXR1cm4gc2h1dGlsLndoaWNoKCdmZnByb2JlJykKCgpZVF9E
:::TFAgPSBOb25lICAgIyBtw7NkdWxvIHl0X2RscDsgc2UgcmVsbGVuYSBlbiBjb21w
:::cm9iYXJfZW50b3JubygpCkZGTVBFRyA9IE5vbmUgICAjIHJ1dGEgZGUgZmZtcGVn
:::CkZGUFJPQkUgPSBOb25lICAjIHJ1dGEgZGUgZmZwcm9iZQoKCmRlZiBjb21wcm9i
:::YXJfZW50b3JubygpOgogICAgZ2xvYmFsIFlUX0RMUCwgRkZNUEVHLCBGRlBST0JF
:::CiAgICB0cnk6CiAgICAgICAgaW1wb3J0IHl0X2RscCBhcyBtb2QKICAgICAgICBZ
:::VF9ETFAgPSBtb2QKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwog
:::ICAgRkZNUEVHID0gYnVzY2FyX2ZmbXBlZygpCiAgICBGRlBST0JFID0gYnVzY2Fy
:::X2ZmcHJvYmUoRkZNUEVHKQoKCmNsYXNzIFJlZ2lzdHJvOgogICAgIiIiTG9nZ2Vy
:::IHBhcmEgeXQtZGxwOiByZWVudsOtYSBhdmlzb3MvZXJyb3JlcyBhbCByZWdpc3Ry
:::byBkZSBsYSBHVUkuIiIiCgogICAgZGVmIF9faW5pdF9fKHNlbGYpOgogICAgICAg
:::IHNlbGYubG9nID0gTm9uZSAgIyBsYSBHVUkgbG8gY29uZWN0YTogbG9nKG1lbnNh
:::amUsIGV0aXF1ZXRhKQoKICAgIGRlZiBkZWJ1ZyhzZWxmLCBtKToKICAgICAgICBw
:::YXNzCgogICAgIyBBdmlzb3MgaW50ZXJub3MgZGUgeXQtZGxwIHF1ZSBzb2xvIG1l
:::dGVuIHJ1aWRvIGVuIGVsIHJlZ2lzdHJvLgogICAgIyB2Mi4xMzogWW91VHViZSBl
:::bWl0ZSB0cmVzIGF2aXNvcyBJTkZPUk1BVElWT1MgZW4gY2FzaSB0b2RhcyBsYXMK
:::ICAgICMgZGVzY2FyZ2FzIChleHBlcmltZW50b3MgU0FCUiB5IGRlbCBQTyBUb2tl
:::bikuIE5vIGltcGlkZW4gYmFqYXIgbGEKICAgICMgY2FuY2lvbiAtLSBsb3MgZm9y
:::bWF0b3MgZGUgYW5kcm9pZC9pb3Mgc2lndWVuIGZ1bmNpb25hbmRvIC0tIHBlcm8K
:::ICAgICMgZXNjcml0b3MgZW4gYW1hcmlsbG8gYXN1c3RhbjogcGFyZWNlIHF1ZSBh
:::bGdvIHNhbGlvIG1hbCBjdWFuZG8gZW4KICAgICMgcmVhbGlkYWQgdG9kbyBmdWUg
:::Ymllbi4gU2UgcXVlZGFuIGZ1ZXJhIGRlbCByZWdpc3RybzoKICAgIEFWSVNPU19S
:::VUlET1NPUyA9ICgKICAgICAgICAnTm8gc3VwcG9ydGVkIEphdmFTY3JpcHQgcnVu
:::dGltZScsICdFSlMnLAogICAgICAgICMgIi4uLiBZb3VUdWJlIG1heSBoYXZlIGVu
:::YWJsZWQgdGhlIFNBQlItb25seSBzdHJlYW1pbmcgZXhwZXJpbWVudC4uLiIKICAg
:::ICAgICAnU0FCUicsCiAgICAgICAgIyAiU29tZSBhbmRyb2lkL2lvcy90diBjbGll
:::bnQgaHR0cHMgZm9ybWF0cyBoYXZlIGJlZW4gc2tpcHBlZC4uLiIKICAgICAgICAn
:::Zm9ybWF0cyBoYXZlIGJlZW4gc2tpcHBlZCcsCiAgICAgICAgIyAibXdlYiBjbGll
:::bnQgaHR0cHMgZm9ybWF0cyByZXF1aXJlIGEgR1ZTIFBPIFRva2VuLi4uIgogICAg
:::ICAgICdQTyBUb2tlbicsCiAgICApCgogICAgZGVmIHdhcm5pbmcoc2VsZiwgbSk6
:::CiAgICAgICAgbSA9IHN0cihtKS5zdHJpcCgpCiAgICAgICAgaWYgbm90IG0gb3Ig
:::YW55KHggaW4gbSBmb3IgeCBpbiBzZWxmLkFWSVNPU19SVUlET1NPUyk6CiAgICAg
:::ICAgICAgIHJldHVybgogICAgICAgIGlmIHNlbGYubG9nOgogICAgICAgICAgICBz
:::ZWxmLmxvZyhtLCAnYXZpc28nKQoKICAgIGRlZiBlcnJvcihzZWxmLCBtKToKICAg
:::ICAgICBtID0gc3RyKG0pLnN0cmlwKCkKICAgICAgICBpZiBtIGFuZCBzZWxmLmxv
:::ZzoKICAgICAgICAgICAgc2VsZi5sb2cobSwgJ2Vycm9yJykKCgpSRUdJU1RSTyA9
:::IFJlZ2lzdHJvKCkKCiMgdjIuMTI6IGJpdHJhdGUgKGticHMpIGRlbCBhdWRpbyBx
:::dWUgWW91VHViZSBlbnRyZWdvIGVuIGxhIHVsdGltYQojIGRlc2NhcmdhIChsbyBy
:::ZWxsZW5hIGVsIGhvb2sgZGUgcHJvZ3Jlc28gYWwgdGVybWluYXIgZGUgYmFqYXIp
:::LiBTaXJ2ZQojIHBhcmEgZGVjaXIgZW4gZWwgbWVuc2FqZSBmaW5hbCBzaSBzZSBj
:::b25zaWd1aW8gbGEgY2FsaWRhZCBwZWRpZGEgbyBzaQojIFlvdVR1YmUgc29sbyB0
:::ZW5pYSB1bmEgZnVlbnRlIGFsZ28gbWFzIGJhamEuCl9GVUVOVEUgPSB7J2Ficic6
:::IE5vbmV9CgpOT01CUkVTX1BQID0gewogICAgJ0ZGbXBlZ0V4dHJhY3RBdWRpbyc6
:::ICdDb252aXJ0aWVuZG8gZWwgYXVkaW8gY29uIEZGbXBlZycsCiAgICAnRXh0cmFj
:::dEF1ZGlvJzogJ0NvbnZpcnRpZW5kbyBlbCBhdWRpbycsCiAgICAnRkZtcGVnVGh1
:::bWJuYWlsc0NvbnZlcnRvcic6ICdDb252aXJ0aWVuZG8gbGEgY2Fyw6F0dWxhIGEg
:::SlBHJywKICAgICdUaHVtYm5haWxzQ29udmVydG9yJzogJ0NvbnZpcnRpZW5kbyBs
:::YSBjYXLDoXR1bGEnLAogICAgJ0ZGbXBlZ01ldGFkYXRhJzogJ0VzY3JpYmllbmRv
:::IGV0aXF1ZXRhcyAodMOtdHVsby9hcnRpc3RhKScsCiAgICAnTWV0YWRhdGEnOiAn
:::RXNjcmliaWVuZG8gZXRpcXVldGFzJywKICAgICdFbWJlZFRodW1ibmFpbCc6ICdJ
:::bmNydXN0YW5kbyBsYSBjYXLDoXR1bGEnLAogICAgJ01vdmVGaWxlcyc6ICdPcmdh
:::bml6YW5kbyBhcmNoaXZvcycsCiAgICAnRkZtcGVnTWVyZ2VyJzogJ1VuaWVuZG8g
:::cGlzdGFzIGRlIHZpZGVvIHkgYXVkaW8nLAogICAgJ01lcmdlcic6ICdVbmllbmRv
:::IHBpc3RhcycsCiAgICAnRkZtcGVnVmlkZW9Db252ZXJ0b3InOiAnQ29udmlydGll
:::bmRvIGVsIHZpZGVvJywKICAgICdWaWRlb0NvbnZlcnRvcic6ICdDb252aXJ0aWVu
:::ZG8gZWwgdmlkZW8nLAp9CgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZm9ybWF0b3MKRk9S
:::TUFUT1MgPSB7CiAgICAnQUFDJzogZGljdCh0ZXh0bz0nQUFDICgubTRhKScsIGV4
:::dD0nbTRhJywKICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1bJzk2aycsICcxMjhr
:::J10sIGRlZmVjdG89JzEyOGsnKSwKICAgICdNUDMnOiBkaWN0KHRleHRvPSdNUDMg
:::KC5tcDMpJywgZXh0PSdtcDMnLAogICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsn
:::OTZrJywgJzEyOGsnLCAnMTkyaycsICcyNTZrJywgJzMyMGsnXSwKICAgICAgICAg
:::ICAgICAgIGRlZmVjdG89JzMyMGsnKSwKICAgICdGTEFDJzogZGljdCh0ZXh0bz0n
:::RkxBQyAoLmZsYWMpJywgZXh0PSdmbGFjJywKICAgICAgICAgICAgICAgICBjYWxp
:::ZGFkZXM9WydzaW4gcGVyZGlkYSddLCBkZWZlY3RvPSdzaW4gcGVyZGlkYScpLAog
:::ICAgJ1dBVic6IGRpY3QodGV4dG89J1dBViAoLndhdiknLCBleHQ9J3dhdicsCiAg
:::ICAgICAgICAgICAgICBjYWxpZGFkZXM9WydzaW4gcGVyZGlkYSddLCBkZWZlY3Rv
:::PSdzaW4gcGVyZGlkYScpLAogICAgJ1dNQSc6IGRpY3QodGV4dG89J1dNQSAoLndt
:::YSknLCBleHQ9J3dtYScsCiAgICAgICAgICAgICAgICBjYWxpZGFkZXM9Wyc5Nmsn
:::LCAnMTI4ayddLCBkZWZlY3RvPScxMjhrJyksCiAgICAnQVZJJzogZGljdCh0ZXh0
:::bz0nQVZJIC0gc2hlaWp1IDEuOCIgKDEyOHgxNjApJywgZXh0PSdhdmknLAogICAg
:::ICAgICAgICAgICAgY2FsaWRhZGVzPVsnMTI4eDE2MCDCtyAxNiBmcHMnXSwgZGVm
:::ZWN0bz0nMTI4eDE2MCDCtyAxNiBmcHMnKSwKfQoKCiMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSBwcm9ncmVzbwpkZWYgaG9va3NfZ3VpKGNvbGEpOgogICAgIiIiQ3JlYSBsb3Mg
:::aG9va3MgZGUgeXQtZGxwIHF1ZSBwdWJsaWNhbiBldmVudG9zIGVuIGxhIGNvbGEg
:::ZGUgbGEgR1VJLiIiIgogICAgZXN0YWRvID0geyd0aXR1bG8nOiBGYWxzZSwgJ3Bw
:::X3VsdCc6IE5vbmV9CgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAg
:::Y29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBkZWYgcHJvZ3Jlc28oZCk6CiAg
:::ICAgICAgaWYgZFsnc3RhdHVzJ10gPT0gJ2Rvd25sb2FkaW5nJzoKICAgICAgICAg
:::ICAgaWYgbm90IGVzdGFkb1sndGl0dWxvJ106CiAgICAgICAgICAgICAgICBpbmZv
:::ID0gZC5nZXQoJ2luZm9fZGljdCcpIG9yIHt9CiAgICAgICAgICAgICAgICB0ID0g
:::aW5mby5nZXQoJ3RpdGxlJykgb3IgUGF0aChkLmdldCgnZmlsZW5hbWUnKSBvciAn
:::Jykuc3RlbQogICAgICAgICAgICAgICAgaWYgdDoKICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ+KZqiAnICsgc3RyKHQpWzo5MF0sICd0aXR1bG8nKQogICAgICAgICAg
:::ICAgICAgICAgIGVzdGFkb1sndGl0dWxvJ10gPSBUcnVlCiAgICAgICAgICAgIHRv
:::dGFsID0gZC5nZXQoJ3RvdGFsX2J5dGVzJykgb3IgZC5nZXQoJ3RvdGFsX2J5dGVz
:::X2VzdGltYXRlJykgb3IgMAogICAgICAgICAgICBkb25lID0gZC5nZXQoJ2Rvd25s
:::b2FkZWRfYnl0ZXMnLCAwKQogICAgICAgICAgICB2ZWwgPSBkLmdldCgnc3BlZWQn
:::KQogICAgICAgICAgICBldGEgPSBkLmdldCgnZXRhJykKICAgICAgICAgICAgaWYg
:::dG90YWw6CiAgICAgICAgICAgICAgICBwY3QgPSBkb25lIC8gdG90YWwgKiAxMDAK
:::ICAgICAgICAgICAgICAgIHRleHRvID0gZid7cGN0OjUuMWZ9JSDCtyB7Zm10X3Rh
:::bShkb25lKX0gLyB7Zm10X3RhbSh0b3RhbCl9JwogICAgICAgICAgICAgICAgaWYg
:::dmVsOgogICAgICAgICAgICAgICAgICAgIHRleHRvICs9IGYnIMK3IHtmbXRfdGFt
:::KHZlbCl9L3MnCiAgICAgICAgICAgICAgICBpZiBldGEgaXMgbm90IE5vbmU6CiAg
:::ICAgICAgICAgICAgICAgICAgdGV4dG8gKz0gZicgwrcgcXVlZGFuIHtmbXRfdGll
:::bShldGEpfScKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgncHJvZycsIHBjdCwg
:::dGV4dG8pKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgdiA9IGYn
:::e2ZtdF90YW0odmVsKX0vcycgaWYgdmVsIGVsc2UgJycKICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgncHJvZycsIE5vbmUsIGYne2ZtdF90YW0oZG9uZSl9IMK3IHt2
:::fScpKQogICAgICAgIGVsaWYgZFsnc3RhdHVzJ10gPT0gJ2ZpbmlzaGVkJzoKICAg
:::ICAgICAgICAgZXN0YWRvWydwcF91bHQnXSA9IE5vbmUKICAgICAgICAgICAgIyB2
:::Mi4xMjogcmVjb3JkYXIgbGEgY2FsaWRhZCBSRUFMIHF1ZSBZb3VUdWJlIGVudHJl
:::Z28gKGVsCiAgICAgICAgICAgICMgZm9ybWF0byBlbGVnaWRvIHB1ZWRlIHNlciBt
:::YXMgYmFqbyBxdWUgZWwgcGVkaWRvKS4gU29sbyBzZQogICAgICAgICAgICAjIGFj
:::ZXB0YSBzaSB0cmFlIGJpdHJhdGU6IGxhIG1pbmlhdHVyYSBubyBsbyB0cmFlIHkg
:::bm8gZGViZQogICAgICAgICAgICAjIG1hY2hhY2FyIGVsIHZhbG9yLgogICAgICAg
:::ICAgICBpbmYgPSBkLmdldCgnaW5mb19kaWN0Jykgb3Ige30KICAgICAgICAgICAg
:::YWJyID0gaW5mLmdldCgnYWJyJykgb3IgaW5mLmdldCgndGJyJykKICAgICAgICAg
:::ICAgaWYgaXNpbnN0YW5jZShhYnIsIChpbnQsIGZsb2F0KSkgYW5kIGFiciA+IDA6
:::CiAgICAgICAgICAgICAgICBfRlVFTlRFWydhYnInXSA9IGZsb2F0KGFicikKICAg
:::ICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCAnRGVzY2FyZ2EgcmVjaWJpZGEuIFBy
:::b2Nlc2FuZG8uLi4nLCAnZ3JpcycpKQogICAgICAgICAgICBjb2xhLnB1dCgoJ3By
:::b2cnLCAwLCAnUHJvY2VzYW5kby4uLicpKQoKICAgIGRlZiBwb3N0cHJvY2Vzbyhk
:::KToKICAgICAgICBpZiBkWydzdGF0dXMnXSA9PSAnc3RhcnRlZCc6CiAgICAgICAg
:::ICAgIG5vbSA9IChkLmdldCgncG9zdHByb2Nlc3Nvcl9uYW1lJykKICAgICAgICAg
:::ICAgICAgICAgIG9yIGQuZ2V0KCdwb3N0cHJvY2Vzc29yJykgb3IgJ1Bvc3Rwcm9j
:::ZXNvJykKICAgICAgICAgICAgaWYgbm9tID09IGVzdGFkb1sncHBfdWx0J106CiAg
:::ICAgICAgICAgICAgICByZXR1cm4gICMgeXQtZGxwIGEgdmVjZXMgYW51bmNpYSBl
:::bCBtaXNtbyBwYXNvIGRvcyB2ZWNlcwogICAgICAgICAgICBlc3RhZG9bJ3BwX3Vs
:::dCddID0gbm9tCiAgICAgICAgICAgIHRleHRvID0gTk9NQlJFU19QUC5nZXQobm9t
:::LCBub20pICsgJy4uLicKICAgICAgICAgICAgIyB2Mi4xMjogbG9zIHBhc29zIGlu
:::dGVybm9zIHNvbG8gc2UgdmVuIGVuIGxhIGJhcnJhIGRlCiAgICAgICAgICAgICMg
:::cHJvZ3Jlc287IGVsIHJlZ2lzdHJvIHNlIHF1ZWRhIGNvbiBsbyBpbXBvcnRhbnRl
:::CiAgICAgICAgICAgIGNvbGEucHV0KCgncHJvZycsIE5vbmUsIHRleHRvKSkKCiAg
:::ICByZXR1cm4gcHJvZ3Jlc28sIHBvc3Rwcm9jZXNvCgoKZGVmIHRleHRvX2NhbGlk
:::YWQoY2xhdmUsIGNhbGlkYWRfYXJnKToKICAgICIiIlN1ZmlqbyBkZWwgbWVuc2Fq
:::ZSBmaW5hbDogwr9zZSBjb25zaWd1aW8gbGEgY2FsaWRhZCBwZWRpZGE/CiAgICBD
:::b21wYXJhIGVsIGJpdHJhdGUgZGVsIGZvcm1hdG8gcXVlIFlvdVR1YmUgZW50cmVn
:::byAoX0ZVRU5URSwgcXVlCiAgICByZWxsZW5hIGVsIGhvb2sgZGUgcHJvZ3Jlc28p
:::IGNvbiBsYSBjYWxpZGFkIHNlbGVjY2lvbmFkYS4gU29sbwogICAgYXBsaWNhIGEg
:::bG9zIGZvcm1hdG9zIGNvbiBiaXRyYXRlOiBGTEFDL1dBViBubyB0aWVuZW4gJ2Nh
:::bGlkYWQnCiAgICBxdWUgY29tcGFyYXIgeSBlbCBBVkkgZXMgdmlkZW8uIFNpIG5v
:::IHNlIHB1ZG8gc2FiZXIgbGEgZnVlbnRlLAogICAgbm8gc2UgYW5hZGUgbmFkYSAo
:::bWVqb3IgY2FsbGFyIHF1ZSBpbnZlbnRhcikuIiIiCiAgICBlc3RhZG8sIGZ1ZW50
:::ZSwgcGVkaWRhID0gX3ZlcmVkaWN0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2Fy
:::ZykKICAgIGlmIGVzdGFkbyA9PSAnYmFqYSc6CiAgICAgICAgcmV0dXJuICgnICDC
:::tyAgY2FsaWRhZCBhbGdvIG3DoXMgYmFqYTogWW91VHViZSBzb2xvIG9mcmVjw61h
:::IH4nCiAgICAgICAgICAgICAgICBmJ3tpbnQocm91bmQoZnVlbnRlKSl9ayBkZSB7
:::cGVkaWRhfWsnKQogICAgaWYgZXN0YWRvID09ICdvayc6CiAgICAgICAgcmV0dXJu
:::IGYnICDCtyAge2NsYXZlfSB7cGVkaWRhfWsgKGNhbGlkYWQgc2VsZWNjaW9uYWRh
:::KScKICAgIHJldHVybiAnJwoKCmRlZiBfdmVyZWRpY3RvX2NhbGlkYWQoY2xhdmUs
:::IGNhbGlkYWRfYXJnKToKICAgICIiInYyLjE0OiBzZXBhcmEgZWwganVpY2lvIGRl
:::bCB0ZXh0by4gRGV2dWVsdmUgKGVzdGFkbywgZnVlbnRlLAogICAgcGVkaWRhKSBj
:::b24gZXN0YWRvIGVuOgogICAgICAnb2snICAgLT4gbGEgZnVlbnRlIGVudHJlZ2Fk
:::YSBhbGNhbnphIChvIGNhc2kpIGxhIGNhbGlkYWQgcGVkaWRhCiAgICAgICdiYWph
:::JyAtPiBZb3VUdWJlIHNvbG8gb2ZyZWNpbyB1bmEgZnVlbnRlIGNsYXJhbWVudGUg
:::bWFzIGJhamEKICAgICAgJycgICAgIC0+IG5vIHNlIHB1ZWRlIGp1emdhciAoZm9y
:::bWF0byBzaW4gYml0cmF0ZSBvIGZhbHRhIGVsIGRhdG8pIiIiCiAgICBpZiBjbGF2
:::ZSBub3QgaW4gKCdBQUMnLCAnTVAzJywgJ1dNQScpOgogICAgICAgIHJldHVybiAn
:::JywgTm9uZSwgMAogICAgdHJ5OgogICAgICAgIHBlZGlkYSA9IGludChyZS5zdWIo
:::cidbXjAtOV0nLCAnJywgc3RyKGNhbGlkYWRfYXJnKSkpCiAgICBleGNlcHQgVmFs
:::dWVFcnJvcjoKICAgICAgICByZXR1cm4gJycsIE5vbmUsIDAKICAgIGlmIHBlZGlk
:::YSA8PSAwOgogICAgICAgIHJldHVybiAnJywgTm9uZSwgMAogICAgZnVlbnRlID0g
:::X0ZVRU5URS5nZXQoJ2FicicpCiAgICBpZiBub3QgZnVlbnRlOgogICAgICAgIHJl
:::dHVybiAnJywgTm9uZSwgcGVkaWRhCiAgICBpZiBmdWVudGUgPCBwZWRpZGEgKiAw
:::Ljk6CiAgICAgICAgcmV0dXJuICdiYWphJywgZmxvYXQoZnVlbnRlKSwgcGVkaWRh
:::CiAgICByZXR1cm4gJ29rJywgZmxvYXQoZnVlbnRlKSwgcGVkaWRhCgoKZGVmIF9y
:::ZWVtcGxhemFyX2FyY2hpdm8odmllam8sIG51ZXZvLCBmaW5hbCk6CiAgICAiIiJ2
:::Mi4xNDogc3VzdGl0dXllIGxhIGRlc2NhcmdhIHZpZWphIHBvciBsYSBkZWwgcmVp
:::bnRlbnRvLiBOdW5jYQogICAgbGV2YW50YTogc2kgYWxnbyBmYWxsYSBzZSBjb25z
:::ZXJ2YSBsYSB2aWVqYSAobm8gc2UgcGllcmRlIG5hZGEpLgogICAgRGV2dWVsdmUg
:::VHJ1ZSBzaSBlbCByZWVtcGxhem8gc2FsaW8gKHVzYXIgJ2ZpbmFsJykuIiIiCiAg
:::ICB0cnk6CiAgICAgICAgaWYgdmllam8uZXhpc3RzKCk6CiAgICAgICAgICAgIHZp
:::ZWpvLnVubGluaygpCiAgICAgICAgc2h1dGlsLm1vdmUoc3RyKG51ZXZvKSwgc3Ry
:::KGZpbmFsKSkKICAgICAgICByZXR1cm4gVHJ1ZQogICAgZXhjZXB0IE9TRXJyb3I6
:::CiAgICAgICAgdHJ5OgogICAgICAgICAgICBpZiBudWV2by5leGlzdHMoKToKICAg
:::ICAgICAgICAgICAgIG51ZXZvLnVubGluaygpCiAgICAgICAgZXhjZXB0IE9TRXJy
:::b3I6CiAgICAgICAgICAgIHBhc3MKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYg
:::cmVpbnRlbnRvX2NhbGlkYWQoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcs
:::IGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICBhcmNoaXZv
:::LCBjb2xhKToKICAgICIiInYyLjE0OiBzaSBsYSBjYW5jaW9uIHF1ZWRvIGNvbiB1
:::bmEgY2FsaWRhZCBtYXMgYmFqYSBxdWUgbGEKICAgIHNlbGVjY2lvbmFkYSwgcHJl
:::Z3VudGEgYWwgdXN1YXJpbyBxdWUgaGFjZXI6CiAgICAgIC0gUmVpbnRlbnRhcjog
:::YmFqYSBvdHJhIHZleiBwb3Igb3RyYXMgdmlhcyAoY29tYm8gYW5kcm9pZF92ci8K
:::ICAgICAgICBhbmRyb2lkL2lvcywgcXVlIGEgdmVjZXMgdGllbmUgbWVqb3JlcyBm
:::dWVudGVzKSBhIHVuYSBjYXJwZXRhCiAgICAgICAgdGVtcG9yYWwgeSBzZSBxdWVk
:::YSBjb24gbGEgTUVKT1IgZGUgbGFzIGRvcyBkZXNjYXJnYXMuIFNpIGVsCiAgICAg
:::ICAgcmVpbnRlbnRvIGZhbGxhLCBsYSBwcmltZXJhIG5vIHNlIHRvY2EuCiAgICAg
:::IC0gQ29uc2VydmFyOiBkZWphIGxhIGRlc2NhcmdhIHRhbCBjdWFsLgogICAgRGV2
:::dWVsdmUgbGEgcnV0YSBmaW5hbCAobGEgbWlzbWEgbyBsYSBtZWpvcmFkYSkuIiIi
:::CiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xv
:::ZycsIG0sIHQpKQoKICAgIGVzdGFkbywgZnVlbnRlMSwgcGVkaWRhID0gX3ZlcmVk
:::aWN0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZykKICAgIGlmIGVzdGFkbyAh
:::PSAnYmFqYScgb3Igbm90IGFyY2hpdm86CiAgICAgICAgcmV0dXJuIGFyY2hpdm8K
:::ICAgIHJlc3AgPSBxdWV1ZS5RdWV1ZSgpCiAgICBjb2xhLnB1dCgoJ3ByZWd1bnRh
:::cicsICdNdXNpa0FMQU4g4oCUIGNhbGlkYWQgbcOhcyBiYWphJywKICAgICAgICAg
:::ICAgICBmJ8Kre2FyY2hpdm8uc3RlbVs6NjBdfcK7IHNlIGRlc2NhcmfDsyBjb24g
:::dW5hIGZ1ZW50ZSBkZSAnCiAgICAgICAgICAgICAgZid+e2ludChyb3VuZChmdWVu
:::dGUxKSl9ayBlbiB2ZXogZGUgbG9zIHtwZWRpZGF9ayAnCiAgICAgICAgICAgICAg
:::J3NlbGVjY2lvbmFkb3MuXG5cbicKICAgICAgICAgICAgICAnwr9MbyBpbnRlbnRv
:::IGRlIG51ZXZvIHBvciBzaSBhaG9yYSBZb3VUdWJlIG9mcmVjZSBsYSAnCiAgICAg
:::ICAgICAgICAgJ2NhbGlkYWQgc2VsZWNjaW9uYWRhP1xuXG4nCiAgICAgICAgICAg
:::ICAgJyAgU8ONICDihpIgIHJlaW50ZW50YXIgeSBxdWVkYXJzZSBjb24gbGEgbWVq
:::b3JcbicKICAgICAgICAgICAgICAnICBOTyAg4oaSICBjb25zZXJ2YXIgZXN0YSBk
:::ZXNjYXJnYScsIHJlc3ApKQogICAgdHJ5OgogICAgICAgIHF1aWVyZSA9IGJvb2wo
:::cmVzcC5nZXQodGltZW91dD02MDApKQogICAgZXhjZXB0IHF1ZXVlLkVtcHR5Ogog
:::ICAgICAgIHF1aWVyZSA9IEZhbHNlCiAgICBpZiBub3QgcXVpZXJlOgogICAgICAg
:::IGxvZygnU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgY29uIGxhIGNhbGlkYWQgY29u
:::c2VndWlkYS4nLCAnZ3JpcycpCiAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgIGxv
:::Zygn4oa7IFJlaW50ZW50YW5kbyBwb3Igb3RyYXMgdsOtYXMgcGFyYSBidXNjYXIg
:::bGEgY2FsaWRhZCAnCiAgICAgICAgZidzZWxlY2Npb25hZGEgKHtwZWRpZGF9ayku
:::Li4nLCAnaW5mbycpCiAgICB0bXAgPSBkZXN0aW5vIC8gJy5tdXNpa2FsYW5fcmVp
:::bnRlbnRvJwogICAgdHJ5OgogICAgICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUs
:::IGV4aXN0X29rPVRydWUpCiAgICBleGNlcHQgT1NFcnJvciBhcyBlOgogICAgICAg
:::IGxvZygnTm8gc2UgcHVkbyBjcmVhciBsYSBjYXJwZXRhIHRlbXBvcmFsIGRlbCBy
:::ZWludGVudG86ICcKICAgICAgICAgICAgKyBzdHIoZSksICdhdmlzbycpCiAgICAg
:::ICAgcmV0dXJuIGFyY2hpdm8KICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDEgICAg
:::IyBhbmRyb2lkX3ZyL2FuZHJvaWQvaW9zOiBpbnZlbnRhcmlvIGRpc3RpbnRvCiAg
:::ICB0cnk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBhcmNoaXZvMiA9IHNlbGYu
:::X2Rlc2Nhcmdhcl91bmEodXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBlbWJlYmVyLCB0bXAs
:::IGNvbGEpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAg
:::ICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKToKICAgICAgICAgICAgICAgIGxv
:::ZygnRWwgcmVpbnRlbnRvIGNob2PDsyBjb24gbGEgdmVyaWZpY2FjacOzbiBhbnRp
:::LWJvdCBkZSAnCiAgICAgICAgICAgICAgICAgICAgJ1lvdVR1YmUuIFNlIGNvbnNl
:::cnZhIGxhIGRlc2NhcmdhIGFudGVyaW9yLicsICdhdmlzbycpCiAgICAgICAgICAg
:::ICAgICBsb2coJ0NvbnNlam86IGVuIMKrU2kgWW91VHViZSBibG9xdWVhOsK7IGVs
:::aWdlIFVzYXIgJwogICAgICAgICAgICAgICAgICAgICdjb29raWVzIGRlIHR1IG5h
:::dmVnYWRvciB5IHZ1ZWx2ZSBhIGRlc2NhcmdhcjogY29uICcKICAgICAgICAgICAg
:::ICAgICAgICAndHUgc2VzacOzbiBhYmllcnRhIHN1ZWxlIGRhciBsYSBjYWxpZGFk
:::IGJ1ZW5hLicsCiAgICAgICAgICAgICAgICAgICAgJ2dyaXMnKQogICAgICAgICAg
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
:::w5psdGltYSBsw61uZWE6IGVsIGRlc3BsZWdhYmxlICJTaSBZb3VUdWJlIGJsb3F1
:::ZWE6IiBwZXJtaXRlIHVzYXIgbGFzCiMgICAgICBDT09LSUVTIGRlbCBuYXZlZ2Fk
:::b3IgZGVsIHVzdWFyaW8gKGNvbiBzZXNpw7NuIGFiaWVydGEgWW91VHViZSBubwoj
:::ICAgICAgcGlkZSB2ZXJpZmljYWNpw7NuKS4gRXMgbGEgdsOtYSBvZmljaWFsIHJl
:::Y29tZW5kYWRhIHBvciB5dC1kbHAuCkNPTUJPU19BTlRJX0JPVCA9ICgKICAgICgn
:::YW5kcm9pZCcsICdpb3MnLCAnbXdlYicpLAogICAgKCdhbmRyb2lkX3ZyJywgJ2Fu
:::ZHJvaWQnLCAnaW9zJyksCikKTkFWRUdBRE9SRVNfQ09PS0lFUyA9ICgnZmlyZWZv
:::eCcsICdjaHJvbWUnLCAnZWRnZScsICdicmF2ZScsICdvcGVyYScsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgJ3ZpdmFsZGknKQpfQU5USV9CT1QgPSB7J2NvbWJvJzog
:::MH0gICAgICAjIGNvbWJvIGVuIGN1cnNvIChkaWN0IG11dGFibGUgPSBnbG9iYWwp
:::CgoKZGVmIF9hbnRpX2JvdChvKToKICAgICIiIklueWVjdGEgZW4gbGFzIG9wY2lv
:::bmVzIGRlIHl0LWRscCBsYSB2w61hIGFudGktYmxvcXVlbyBlbiBjdXJzby4iIiIK
:::ICAgIGNvbWJvID0gX0FOVElfQk9UWydjb21ibyddCiAgICBpZiBjb21ibyA+PSAw
:::OgogICAgICAgIG9bJ2V4dHJhY3Rvcl9hcmdzJ10gPSB7J3lvdXR1YmUnOiB7J3Bs
:::YXllcl9jbGllbnQnOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICBsaXN0
:::KENPTUJPU19BTlRJX0JPVFtjb21ib10pfX0KICAgICAgICBvWydmb3JjZWlwdjQn
:::XSA9IFRydWUKICAgICMgdjIuMTU6IGNvbWJvIC0xID0gdsOtYSBjbMOhc2ljYSBk
:::ZSBsYSB2Mi44OiBjbGllbnRlcyBwb3IgZGVmZWN0byBkZQogICAgIyB5dC1kbHAs
:::IHNpbiBmb3J6YXIgY2xpZW50ZXMgbcOzdmlsZXMgbmkgSVB2NCAobGFzIGNvb2tp
:::ZXMsIHNpIGVsCiAgICAjIHVzdWFyaW8gbGFzIGVsaWdpw7MsIHNlIHNpZ3VlbiB1
:::c2FuZG86IHNvbiBkZWNpc2nDs24gZXhwbMOtY2l0YSBzdXlhKS4KICAgIG5hdmVn
:::YWRvciA9IHN0cihBSlVTVEVTLmdldCgnY29va2llcycsICcnKSBvciAnJykuc3Ry
:::aXAoKS5sb3dlcigpCiAgICBpZiBuYXZlZ2Fkb3IgaW4gTkFWRUdBRE9SRVNfQ09P
:::S0lFUzoKICAgICAgICBvWydjb29raWVzZnJvbWJyb3dzZXInXSA9IChuYXZlZ2Fk
:::b3IsKQogICAgcmV0dXJuIG8KCgpkZWYgX2VzX2Jsb3F1ZW9fYm90KHRleHRvKToK
:::ICAgICIiIlRydWUgc2kgZWwgZXJyb3IgZGUgeXQtZGxwIGVzIGVsIGNoZXF1ZW8g
:::YW50aS1ib3QgbyB1biA0MjkuIiIiCiAgICB0ID0gKHRleHRvIG9yICcnKS5sb3dl
:::cigpCiAgICByZXR1cm4gKCdub3QgYSBib3QnIGluIHQgb3IgJ3NpZ24gaW4gdG8g
:::Y29uZmlybScgaW4gdAogICAgICAgICAgICBvciAndG9vIG1hbnkgcmVxdWVzdHMn
:::IGluIHQgb3IgJ2h0dHAgZXJyb3IgNDI5JyBpbiB0CiAgICAgICAgICAgIG9yICcg
:::ZXJyb3IgNDI5JyBpbiB0KQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBzZWxlY2Npw7NuIGVzdHJpY3RhIGRlIGNh
:::bGlkYWQgKHYyLjE3KQpkZWYgX3NlbGVjdG9yX2Zvcm1hdG9fZXN0cmljdG8obm9t
:::YnJlX2ZtdCwgY2FsaWRhZF9rYnBzLCBlc193bWE9RmFsc2UsIGludGVudG89MCk6
:::CiAgICAiIiIKICAgIENvbnN0cnV5ZSBlbCBzZWxlY3RvciBkZSBmb3JtYXRvIGRl
:::IHl0LWRscCBwYXJhIGV4aWdpciBjYWxpZGFkIG3DrW5pbWEuCiAgICAKICAgIEFo
:::b3JhIHVzYSBzZWxlY3RvcmVzIHByb2dyZXNpdm9zIHNlZ8O6biBlbCBpbnRlbnRv
:::OgogICAgLSBpbnRlbnRvIDA6IGJlc3RhdWRpb1thYnI+PVhdICAgICAoZXhpZ2Ug
:::Y2FsaWRhZCBleGFjdGEgbyBzdXBlcmlvcikKICAgIC0gaW50ZW50byAxOiBiZXN0
:::YXVkaW9bYWJyPj1YKjAuOTVdIChwZXJtaXRlIDUlIG1lbm9zKQogICAgLSBpbnRl
:::bnRvIDI6IGJlc3RhdWRpb1thYnI+PVgqMC44NV0gKHBlcm1pdGUgMTUlIG1lbm9z
:::KQogICAgLSBpbnRlbnRvIDMrOiBiZXN0YXVkaW8vYmVzdCAgICAgICAgICAobG8g
:::bWVqb3IgZGlzcG9uaWJsZSkKICAgICIiIgogICAgaWYgbm9tYnJlX2ZtdCBpbiAo
:::J0ZMQUMnLCAnV0FWJywgJ0FWSScpOgogICAgICAgIHJldHVybiAnYmVzdGF1ZGlv
:::L2Jlc3QnICAjIHNpbiBww6lyZGlkYSBvIHZpZGVvLCBubyBhcGxpY2EgYml0cmF0
:::ZQogICAgCiAgICAjIFBhcmEgV01BLCBsYSBjYWxpZGFkIHNlIGFwbGljYSBlbiBs
:::YSBjb252ZXJzacOzbiBGRm1wZWcsIG5vIGVuIGxhIGRlc2NhcmdhCiAgICBpZiBl
:::c193bWE6CiAgICAgICAgcmV0dXJuICdiZXN0YXVkaW8vYmVzdCcKICAgIAogICAg
:::a2JwcyA9IGludChjYWxpZGFkX2ticHMpCiAgICAjIFNlbGVjdG9yZXMgcHJvZ3Jl
:::c2l2b3M6IGNhZGEgaW50ZW50byBlcyBtw6FzIHBlcm1pc2l2bwogICAgaWYgaW50
:::ZW50byA9PSAwOgogICAgICAgICMgSW50ZW50byAxOiBleGlnaXIgY2FsaWRhZCBl
:::eGFjdGEgbyBzdXBlcmlvciAoc2luIHRvbGVyYW5jaWEpCiAgICAgICAgcmV0dXJu
:::IGYnYmVzdGF1ZGlvW2Ficj49e2ticHN9XScKICAgIGVsaWYgaW50ZW50byA9PSAx
:::OgogICAgICAgICMgSW50ZW50byAyOiBwZXJtaXRpciA1JSBtZW5vcwogICAgICAg
:::IHJldHVybiBmJ2Jlc3RhdWRpb1thYnI+PXtpbnQoa2JwcyAqIDAuOTUpfV0nCiAg
:::ICBlbGlmIGludGVudG8gPT0gMjoKICAgICAgICAjIEludGVudG8gMzogcGVybWl0
:::aXIgMTUlIG1lbm9zCiAgICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlvW2Ficj49e2lu
:::dChrYnBzICogMC44NSl9XScKICAgIGVsc2U6CiAgICAgICAgIyBJbnRlbnRvIDQr
:::OiBsbyBtZWpvciBkaXNwb25pYmxlIChmYWxsYmFjayBmaW5hbCkKICAgICAgICBy
:::ZXR1cm4gJ2Jlc3RhdWRpby9iZXN0JwoKCmRlZiBfdmVyaWZpY2FyX2NhbGlkYWRf
:::ZGVzY2FyZ2FkYShhcmNoaXZvLCBjYWxpZGFkX3BlZGlkYV9rYnBzLCBjb2xhKToK
:::ICAgICIiIgogICAgVmVyaWZpY2EgbGEgY2FsaWRhZCByZWFsIGRlbCBhcmNoaXZv
:::IGRlc2NhcmdhZG8gdXNhbmRvIGZmcHJvYmUuCiAgICBSZXRvcm5hIChvaywgYml0
:::cmF0ZV9yZWFsX2ticHMpIGRvbmRlIG9rPVRydWUgc2kgY3VtcGxlIG8gc3VwZXJh
:::IGxvIHBlZGlkby4KICAgICIiIgogICAgaWYgbm90IGFyY2hpdm8gb3Igbm90IGFy
:::Y2hpdm8uZXhpc3RzKCkgb3IgRkZQUk9CRSBpcyBOb25lOgogICAgICAgIHJldHVy
:::biBGYWxzZSwgMAogICAgCiAgICB0cnk6CiAgICAgICAgciA9IHN1YnByb2Nlc3Mu
:::cnVuKAogICAgICAgICAgICBbc3RyKEZGUFJPQkUpLCAnLXYnLCAnZXJyb3InLCAn
:::LXNob3dfZW50cmllcycsCiAgICAgICAgICAgICAnZm9ybWF0PWJpdF9yYXRlJywg
:::Jy1vZicsICdqc29uJywgc3RyKGFyY2hpdm8pXSwKICAgICAgICAgICAgc3Rkb3V0
:::PXN1YnByb2Nlc3MuUElQRSwgc3RkZXJyPXN1YnByb2Nlc3MuUElQRSwKICAgICAg
:::ICAgICAgdGV4dD1UcnVlLCBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9J3JlcGxh
:::Y2UnLCB0aW1lb3V0PTE1KQogICAgICAgIGRhdG9zID0ganNvbi5sb2FkcyhyLnN0
:::ZG91dCBvciAne30nKS5nZXQoJ2Zvcm1hdCcsIHt9KQogICAgICAgIGJpdHJhdGUg
:::PSBpbnQoZmxvYXQoZGF0b3MuZ2V0KCdiaXRfcmF0ZScpIG9yIDApIC8gMTAwMCkK
:::ICAgICAgICAjIFZlcmlmaWNhY2nDs24gZXN0cmljdGE6IDk1JSBkZSB0b2xlcmFu
:::Y2lhIChhbnRlcyAxMCUpCiAgICAgICAgcmV0dXJuIGJpdHJhdGUgPj0gaW50KGNh
:::bGlkYWRfcGVkaWRhX2ticHMgKiAwLjk1KSwgYml0cmF0ZQogICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UsIDAKCgojIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXNjYWxlcmEg
:::ZGUgcmVpbnRlbnRvcwojIHYyLjE1OiBzaSB1bmEgZGVzY2FyZ2Egc3VlbHRhIGZh
:::bGxhLCBzZSBwcnVlYmEgYXV0b23DoXRpY2FtZW50ZSBwb3IKIyB2YXJpYXMgdsOt
:::YXMgKHNpZW1wcmUgcGlkaWVuZG8gbGEgY2FsaWRhZCBzZWxlY2Npb25hZGEpIGFu
:::dGVzIGRlIGRhciBlbAojIGZhbGxvIHBvciBkZWZpbml0aXZvOgojICAgMSkgbGEg
:::dsOtYSBjbMOhc2ljYSBkZSBsYSB2Mi44OiBjbGllbnRlcyBwb3IgZGVmZWN0byBk
:::ZSB5dC1kbHAKIyAgIDIpIGxvcyBjbGllbnRlcyBtw7N2aWxlcyBkZSBsYSB2Mi45
:::OiBhbmRyb2lkL2lvcy9td2ViCiMgICAzKSBsYSB2w61hIHNpbiBjbGllbnRlcyB3
:::ZWIgZGUgbGEgdjIuOTogYW5kcm9pZF92ci9hbmRyb2lkL2lvcwojIFNpIFlvdVR1
:::YmUgcGlkZSBjb25maXJtYWNpw7NuIChib3QvNDI5KSBzZSBwYXNhIGEgbGEgdsOt
:::YSBzaWd1aWVudGUuIFNpCiMgZWwgdmlkZW8gdGllbmUgcmVzdHJpY2Npw7NuIGRl
:::IGVkYWQsIGxhIGVzY2FsZXJhIHNlIGNvcnRhOiBuaW5ndW5hIHbDrWEKIyBhbsOz
:::bmltYSBsYSBwYXNhLgpFU0NBTEVSQV9WSUFTID0gKAogICAgKC0xLCAnbGEgdsOt
:::YSBjbMOhc2ljYSAoY29tbyBsYSB2Mi44KScpLAogICAgKDAsICdsb3MgY2xpZW50
:::ZXMgbcOzdmlsZXMgKGFuZHJvaWQvaW9zKScpLAogICAgKDEsICdsYSB2w61hIGlu
:::dGVybmEgYWx0ZXJuYXRpdmEgKGFuZHJvaWRfdnIpJyksCikKCgpkZWYgZGVzY2Fy
:::Z2FfY29uX2VzY2FsZXJhKHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBl
:::bWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEp
:::OgogICAgIiIidjIuMTU6IGludGVudGEgbGEgZGVzY2FyZ2EgcG9yIGxhcyB2w61h
:::cyBkZSBFU0NBTEVSQV9WSUFTIGVuIG9yZGVuCiAgICBoYXN0YSBxdWUgdW5hIHNh
:::bGdhLCBzaWVtcHJlIHBpZGllbmRvIGxhIGNhbGlkYWQgc2VsZWNjaW9uYWRhLgog
:::ICAgRGV2dWVsdmUgKGFyY2hpdm98Tm9uZSwgY2xhc2V8Tm9uZSwgbWVuc2FqZSkg
:::ZG9uZGUgY2xhc2UgTm9uZSA9CiAgICDDqXhpdG8sICdlZGFkJyA9IHJlc3RyaWNj
:::acOzbiBkZSBlZGFkLCAnYm90JyA9IFlvdVR1YmUgcGlkacOzCiAgICB2ZXJpZmlj
:::YWNpw7NuIHBvciB0b2RhcyBsYXMgdsOtYXMsICdvdHJvJyA9IGZhbGxvIG5vcm1h
:::bC4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0
:::KCgnbG9nJywgbSwgdCkpCgogICAgdWx0aW1vID0gJycKICAgIHRyeToKICAgICAg
:::ICBmb3IgaSwgKG1vZG8sIG5vbWJyZSkgaW4gZW51bWVyYXRlKEVTQ0FMRVJBX1ZJ
:::QVMpOgogICAgICAgICAgICBpZiBpOgogICAgICAgICAgICAgICAgdGltZS5zbGVl
:::cCgzKSAgICMgcmVzcGlybyBlbnRyZSB2w61hcyAoZGVqYXIgZW5mcmlhciBlbCA0
:::MjkpCiAgICAgICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IG1vZG8KICAgICAg
:::ICAgICAgc2lndWllbnRlID0gKEVTQ0FMRVJBX1ZJQVNbaSArIDFdWzFdCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICBpZiBpICsgMSA8IGxlbihFU0NBTEVSQV9WSUFT
:::KSBlbHNlIE5vbmUpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGFy
:::Y2hpdm8gPSBzZWxmLl9kZXNjYXJnYXJfdW5hKHVybCwgY2xhdmUsIGNhbGlkYWRf
:::YXJnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgZW1iZWJlciwgZGVzdGlubywgY29sYSkKICAgICAgICAgICAgICAgIGlmIGFy
:::Y2hpdm8gYW5kIFBhdGgoYXJjaGl2bykuZXhpc3RzKCk6CiAgICAgICAgICAgICAg
:::ICAgICAgcmV0dXJuIGFyY2hpdm8sIE5vbmUsICcnCiAgICAgICAgICAgICAgICB1
:::bHRpbW8gPSAnZWwgYXJjaGl2byBmaW5hbCBubyBhcGFyZWNpw7MgZG9uZGUgc2Ug
:::ZXNwZXJhYmEnCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAg
:::ICAgICAgICAgICAgIHVsdGltbyA9IHN0cihlKS5zdHJpcCgpIG9yIHR5cGUoZSku
:::X19uYW1lX18KICAgICAgICAgICAgICAgIGlmIF9lc19yZXN0cmljY2lvbl9lZGFk
:::KHVsdGltbyk6CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUsICdlZGFk
:::JywgdWx0aW1vCiAgICAgICAgICAgICAgICBpZiBzaWd1aWVudGU6CiAgICAgICAg
:::ICAgICAgICAgICAgbW90aXZvID0gKCdZb3VUdWJlIHBpZGnDsyBjb25maXJtYWNp
:::w7NuJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBfZXNfYmxvcXVl
:::b19ib3QodWx0aW1vKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICBlbHNl
:::ICdGYWxsw7MgcG9yICcgKyBub21icmUpCiAgICAgICAgICAgICAgICAgICAgbG9n
:::KG1vdGl2byArICc7IHByb2JhbmRvIHBvciAnICsgc2lndWllbnRlICsgJy4uLics
:::CiAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICBpZiBzaWd1aWVudGU6CiAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCdObyBzYWxpw7MgcG9yICcgKyBub21icmUgKyAnOyBwcm9iYW5k
:::byBwb3IgJwogICAgICAgICAgICAgICAgICAgICAgICArIHNpZ3VpZW50ZSArICcu
:::Li4nLCAnYXZpc28nKQogICAgICAgIHJldHVybiBOb25lLCAoJ2JvdCcgaWYgX2Vz
:::X2Jsb3F1ZW9fYm90KHVsdGltbykgZWxzZSAnb3RybycpLCB1bHRpbW8KICAgIGZp
:::bmFsbHk6CiAgICAgICAgX0FOVElfQk9UWydjb21ibyddID0gMAoKCiMgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLSBvcGNpb25lcwpkZWYgb3B0c19iYXNlKGNhcnBldGEsIGNvbGEp
:::OgogICAgcHJvZ3Jlc28sIHBvc3Rwcm9jZXNvID0gaG9va3NfZ3VpKGNvbGEpCiAg
:::ICBvID0gewogICAgICAgICdvdXR0bXBsJzogc3RyKGNhcnBldGEgLyAnJSh0aXRs
:::ZSlzLiUoZXh0KXMnKSwKICAgICAgICAncXVpZXQnOiBUcnVlLAogICAgICAgICdu
:::b193YXJuaW5ncyc6IFRydWUsCiAgICAgICAgJ25vcHJvZ3Jlc3MnOiBUcnVlLAog
:::ICAgICAgICdub3BsYXlsaXN0JzogVHJ1ZSwKICAgICAgICAnaWdub3JlZXJyb3Jz
:::JzogRmFsc2UsCiAgICAgICAgJ3JldHJpZXMnOiAxMCwKICAgICAgICAnZnJhZ21l
:::bnRfcmV0cmllcyc6IDEwLAogICAgICAgICdzb2NrZXRfdGltZW91dCc6IDMwLAog
:::ICAgICAgICdjb25jdXJyZW50X2ZyYWdtZW50X2Rvd25sb2Fkcyc6IDQsCiAgICAg
:::ICAgJ3dpbmRvd3NmaWxlbmFtZXMnOiBUcnVlLAogICAgICAgICdvdmVyd3JpdGVz
:::JzogRmFsc2UsCiAgICAgICAgJ2xvZ2dlcic6IFJFR0lTVFJPLAogICAgICAgICdw
:::cm9ncmVzc19ob29rcyc6IFtwcm9ncmVzb10sCiAgICAgICAgJ3Bvc3Rwcm9jZXNz
:::b3JfaG9va3MnOiBbcG9zdHByb2Nlc29dLAogICAgfQogICAgaWYgRkZNUEVHOgog
:::ICAgICAgIG9bJ2ZmbXBlZ19sb2NhdGlvbiddID0gc3RyKEZGTVBFRy5wYXJlbnQp
:::CiAgICBfYW50aV9ib3QobykKICAgIHJldHVybiBvCgoKZGVmIGNvbnZlcnRpcl9m
:::Zm1wZWcoY21kLCBldGlxdWV0YSwgY29sYSk6CiAgICAiIiJFamVjdXRhIEZGbXBl
:::ZyAobGlzdGEgZGUgYXJndW1lbnRvcywgc2luIHNoZWxsKSBjb24gbWFycXVlZS4i
:::IiIKICAgIGNvbGEucHV0KCgncHJvZycsIE5vbmUsIGV0aXF1ZXRhKSkKCiAgICBk
:::ZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0s
:::IHQpKQoKICAgIHRyeToKICAgICAgICBwID0gc3VicHJvY2Vzcy5ydW4oY21kLCBz
:::dGRvdXQ9c3VicHJvY2Vzcy5QSVBFLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBzdGRlcnI9c3VicHJvY2Vzcy5QSVBFLCB0ZXh0PVRydWUsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFj
:::ZScpCiAgICBleGNlcHQgRmlsZU5vdEZvdW5kRXJyb3I6CiAgICAgICAgcCA9IE5v
:::bmUKICAgIGlmIHAgaXMgTm9uZSBvciBwLnJldHVybmNvZGUgIT0gMDoKICAgICAg
:::ICBsb2coJ+KcliBGRm1wZWcgZGV2b2x2acOzIHVuIGVycm9yOicsICdlcnJvcicp
:::CiAgICAgICAgaWYgcCBpcyBub3QgTm9uZToKICAgICAgICAgICAgZm9yIGxuIGlu
:::IChwLnN0ZGVyciBvciAnJykuc3RyaXAoKS5zcGxpdGxpbmVzKClbLTQ6XToKICAg
:::ICAgICAgICAgICAgIGxvZygnICAgJyArIGxuWzoxODBdLCAnZ3JpcycpCiAgICAg
:::ICAgY29sYS5wdXQoKCdwcm9nJywgMCwgJycpKQogICAgICAgIHJldHVybiBGYWxz
:::ZQogICAgcmV0dXJuIFRydWUKCgpkZWYgYXJjaGl2b19maW5hbChpbmZvLCBjYXJw
:::ZXRhLCBleHQpOgogICAgIiIiTG9jYWxpemEgZWwgYXJjaGl2byByZXN1bHRhbnRl
:::ICh5dC1kbHAgbG8gcmVwb3J0YTsgZmFsbGJhY2s6IG3DoXMgbnVldm8pLiIiIgog
:::ICAgdHJ5OgogICAgICAgIGZvciBkIGluIChpbmZvLmdldCgncmVxdWVzdGVkX2Rv
:::d25sb2FkcycpIG9yIFtdKToKICAgICAgICAgICAgZiA9IGQuZ2V0KCdmaWxlcGF0
:::aCcpCiAgICAgICAgICAgIGlmIGY6CiAgICAgICAgICAgICAgICByZXR1cm4gUGF0
:::aChmKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICBjYW5k
:::ID0gc29ydGVkKGNhcnBldGEuZ2xvYignKi4nICsgZXh0KSwKICAgICAgICAgICAg
:::ICAgICAga2V5PWxhbWJkYSBwOiBwLnN0YXQoKS5zdF9tdGltZSwgcmV2ZXJzZT1U
:::cnVlKQogICAgcmV0dXJuIGNhbmRbMF0gaWYgY2FuZCBlbHNlIE5vbmUKCgpkZWYg
:::bGltcGlhcl9taW5pYXR1cmFzKGNhcnBldGEsIGFyY2hpdm8pOgogICAgIiIiQm9y
:::cmEgbWluaWF0dXJhcyBzdWVsdGFzIHF1ZSBFbWJlZFRodW1ibmFpbCBkZWphcmEg
:::c2luIGluY3J1c3Rhci4iIiIKICAgIGZvciBleHQgaW4gKCcud2VicCcsICcuanBn
:::JywgJy5qcGVnJywgJy5wbmcnKToKICAgICAgICB0ID0gYXJjaGl2by53aXRoX3N1
:::ZmZpeChleHQpCiAgICAgICAgaWYgdC5leGlzdHMoKToKICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgdC51bmxpbmsoKQogICAgICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKCgpkZWYgX21pbmlhdHVyYV9i
:::eXRlcyhjYXJwZXRhLCBhcmNoaXZvKToKICAgICIiIkxlZSBsb3MgYnl0ZXMgZGUg
:::bGEgbWluaWF0dXJhIHF1ZSB5dC1kbHAgZGVqbyBqdW50byBhbCBhcmNoaXZvIGZp
:::bmFsLiIiIgogICAgaWYgbm90IGFyY2hpdm86CiAgICAgICAgcmV0dXJuIE5vbmUK
:::ICAgIGZvciBleHQgaW4gKCcuanBnJywgJy5qcGVnJywgJy53ZWJwJywgJy5wbmcn
:::KToKICAgICAgICB0ID0gYXJjaGl2by53aXRoX3N1ZmZpeChleHQpCiAgICAgICAg
:::aWYgdC5leGlzdHMoKToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::cmV0dXJuIHQucmVhZF9ieXRlcygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9y
:::OgogICAgICAgICAgICAgICAgcGFzcwogICAgcmV0dXJuIE5vbmUKCgpkZWYgX2Vz
:::X2pwZyhkYXRvcyk6CiAgICByZXR1cm4gYm9vbChkYXRvcykgYW5kIGRhdG9zWzoz
:::XSA9PSBiJ1x4ZmZceGQ4XHhmZicKCgpkZWYgX2FfanBnKGRhdG9zKToKICAgICIi
:::IkNvbnZpZXJ0ZSBsb3MgYnl0ZXMgZGUgdW5hIGltYWdlbiAod2VicC9wbmcvLi4u
:::KSBhIEpQRUcgY29uIEZGbXBlZy4KCiAgICBMb3MgcmVwcm9kdWN0b3JlcyBiYXJh
:::dG9zICh0aXBvIHNoZWlqdSkgc3VlbGVuIGxlZXIgc29sbyBKUEVHOiBsYQogICAg
:::bWluaWF0dXJhIGRlIFlvdVR1YmUgdmllbmUgZW4gV2ViUCB5IEVtYmVkVGh1bWJu
:::YWlsIGRlIHl0LWRscCBsYQogICAgY29udmllcnRlIGEgUE5HICgiUE5HIGlzIHBy
:::ZWZlcnJlZCBzaW5jZSBKUEVHIGlzIGxvc3N5IiksIGFzaSBxdWUKICAgIGFxdWkg
:::bm9zIGFzZWd1cmFtb3Mgbm9zb3Ryb3MgZGUgcXVlIGFjYWJlIGVuIEpQRUcuIiIi
:::CiAgICBpZiBub3QgZGF0b3Mgb3Igbm90IEZGTVBFRzoKICAgICAgICByZXR1cm4g
:::Tm9uZQogICAgYmFzZSA9IFBhdGgodGVtcGZpbGUuZ2V0dGVtcGRpcigpKSAvICgn
:::bXVzaWthbGFuX2NhcmF0dWxhXyVkJyAlIG9zLmdldHBpZCgpKQogICAgb3JpZ2Vu
:::LCBkZXN0aW5vID0gYmFzZS53aXRoX3N1ZmZpeCgnLm9yaWcnKSwgYmFzZS53aXRo
:::X3N1ZmZpeCgnLmpwZycpCiAgICB0cnk6CiAgICAgICAgb3JpZ2VuLndyaXRlX2J5
:::dGVzKGRhdG9zKQogICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAg
:::ICAgW3N0cihGRk1QRUcpLCAnLXknLCAnLWxvZ2xldmVsJywgJ2Vycm9yJywgJy1p
:::Jywgc3RyKG9yaWdlbiksCiAgICAgICAgICAgICAnLXE6dicsICcyJywgc3RyKGRl
:::c3Rpbm8pXSwKICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwg
:::c3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCkKICAgICAgICBpZiByLnJldHVybmNv
:::ZGUgPT0gMCBhbmQgZGVzdGluby5leGlzdHMoKToKICAgICAgICAgICAganBnID0g
:::ZGVzdGluby5yZWFkX2J5dGVzKCkKICAgICAgICAgICAgaWYgX2VzX2pwZyhqcGcp
:::OgogICAgICAgICAgICAgICAgcmV0dXJuIGpwZwogICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5OgogICAgICAgIGZvciBmIGluIChv
:::cmlnZW4sIGRlc3Rpbm8pOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAg
:::ICBmLnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAg
:::ICAgICAgICAgcGFzcwogICAgcmV0dXJuIE5vbmUKCgpkZWYgX3dtX3BpY3R1cmUo
:::anBnLCBkZXNjcmlwY2lvbj0nJyk6CiAgICAiIiJFbXBhcXVldGEgdW5vcyBieXRl
:::cyBKUEVHIGVuIGVsIGF0cmlidXRvIFdNL1BpY3R1cmUgZGVsIGNvbnRlbmVkb3IK
:::ICAgIEFTRiAodGlwbyAzID0gcG9ydGFkYSBmcm9udGFsKSwgY29tbyBoYWNpYSBl
:::bCBzY3JpcHQgYW50aWd1by4iIiIKICAgIGRlZiB1MTYocyk6CiAgICAgICAgcmV0
:::dXJuIHN0cihzKS5lbmNvZGUoJ3V0Zi0xNi1sZScpICsgYidceDAwXHgwMCcKCiAg
:::ICBtaW1lID0gdTE2KCdpbWFnZS9qcGVnJykKICAgIGRlc2MgPSB1MTYoZGVzY3Jp
:::cGNpb24pCiAgICByZXR1cm4gKGInXHgwMycgKyBsZW4obWltZSkudG9fYnl0ZXMo
:::NCwgJ2xpdHRsZScpICsgbWltZQogICAgICAgICAgICArIGxlbihkZXNjKS50b19i
:::eXRlcyg0LCAnbGl0dGxlJykgKyBkZXNjICsganBnKQoKCmRlZiBfbW9vdl9wcmlt
:::ZXJvKHJ1dGEpOgogICAgIiIiVHJ1ZSBzaSBlbCBhdG9tbyAnbW9vdicgZXN0YSBB
:::TlRFUyBxdWUgJ21kYXQnIGVudHJlIGxhcyBjYWphcwogICAgdG9wLWxldmVsIGRl
:::bCBNUDQvTTRBIChlbCBvcmRlbiAnZmFzdHN0YXJ0JyBkZSBpVHVuZXMpLiBTb2xv
:::IGxlZQogICAgbGEgY2FiZWNlcmEgKDQgTUIpIGNvbiB1biBwYXNlIGRlIHRhbWFu
:::b3M6IG5vIGNhcmdhIGVsIGFyY2hpdm8uIiIiCiAgICB0cnk6CiAgICAgICAgd2l0
:::aCBvcGVuKHJ1dGEsICdyYicpIGFzIGZoOgogICAgICAgICAgICBjYWIgPSBmaC5y
:::ZWFkKDQgPDwgMjApCiAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgIHBvcywgZmluID0gMCwgbGVuKGNhYikKICAgIHdoaWxlIHBvcyAr
:::IDggPD0gZmluOgogICAgICAgIHRpcG8gPSBjYWJbcG9zICsgNDpwb3MgKyA4XQog
:::ICAgICAgIGlmIHRpcG8gaW4gKGInbW9vdicsIGInbWRhdCcpOgogICAgICAgICAg
:::ICByZXR1cm4gdGlwbyA9PSBiJ21vb3YnCiAgICAgICAgc2l6ZSA9IGludC5mcm9t
:::X2J5dGVzKGNhYltwb3M6cG9zICsgNF0sICdiaWcnKQogICAgICAgIGlmIHNpemUg
:::PT0gMTogICAgICAgICAgICAgICAgICAgICAgICMgbGFyZ2VzaXplIGRlIDY0IGJp
:::dHMKICAgICAgICAgICAgaWYgcG9zICsgMTYgPiBmaW46CiAgICAgICAgICAgICAg
:::ICByZXR1cm4gRmFsc2UKICAgICAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5dGVz
:::KGNhYltwb3MgKyA4OnBvcyArIDE2XSwgJ2JpZycpCiAgICAgICAgICAgIGlmIHNp
:::emUgPCAxNjoKICAgICAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIGVs
:::aWYgc2l6ZSA8IDg6ICAgICAgICAgICAgICAgICAgICAgICMgY2FqYSByb3RhIG8g
:::RU9GCiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHBvcyArPSBzaXpl
:::CiAgICByZXR1cm4gRmFsc2UKCgpkZWYgX21vb3ZfYWxfcHJpbmNpcGlvKHApOgog
:::ICAgIiIidjIuODogZGVqYSBlbCBhdG9tbyBtb292IChxdWUgbGxldmEgbGFzIGV0
:::aXF1ZXRhcykgYWwgUFJJTkNJUElPCiAgICBkZWwgLm00YSwgY29tbyBoYWNlIGlU
:::dW5lcyAoJ2Zhc3RzdGFydCcpLgoKICAgIEZGbXBlZyBlc2NyaWJlIGVsIE00QSBj
:::b24gbW9vdiBBTCBGSU5BTCwgZGV0cmFzIGRlIHRvZG8gZWwgYXVkaW8KICAgICht
:::ZGF0KS4gRWwgTVAzIGRlIHJlZmVyZW5jaWEgcXVlIGVsIHJlcHJvZHVjdG9yIGRl
:::bCB1c3VhcmlvIHNpIGxlZQogICAgbGxldmEgc3UgSUQzdjIgYWwgaW5pY2lvIGRl
:::bCBhcmNoaXZvLCB5IGxvcyByZXByb2R1Y3RvcmVzIGJhcmF0b3MKICAgIHN1ZWxl
:::biBidXNjYXIgbGFzIGV0aXF1ZXRhcyBlc2NhbmVhbmRvIHNvbG8gbGEgY2FiZWNl
:::cmEgZGVsCiAgICBhcmNoaXZvOiBwb3IgZXNvIG1vc3RyYWJhbiAndW5rbm93bicg
:::YXVucXVlIGVsIE00QSBlc3R1dmllcmEKICAgIHBlcmZlY3RhbWVudGUgZXRpcXVl
:::dGFkbyAoYXRvbXMgaWxzdCBlc3RhbmRhciwgdmVyaWZpY2FkbyBlbgogICAgdjIu
:::NykuIENvbiAtbW92ZmxhZ3MgK2Zhc3RzdGFydCBlbCBtb292IGVudGVybyAoeSBk
:::ZW50cm8KICAgIG1vb3YudWR0YS5tZXRhLmlsc3QgY29uIHRpdHVsby9hcnRpc3Rh
:::L2FsYnVtL2NvdnIpIHBhc2EgZGVsYW50ZQogICAgZGVsIG1kYXQgU0lOIHJlY29k
:::aWZpY2FyIG5hZGEgKC1jIGNvcHkpLiBTaSBhbGdvIGZhbGxhIHNlIGRldnVlbHZl
:::CiAgICBGYWxzZSB5IGVsIGFyY2hpdm8gcXVlZGEgY29tbyBlc3RhYmE6IGVzdG8g
:::bnVuY2EgZGViZSByb21wZXIgbGEKICAgIGRlc2NhcmdhIG5pIGxhcyBldGlxdWV0
:::YXMgeWEgZXNjcml0YXMuIiIiCiAgICBpZiBub3QgRkZNUEVHIG9yIF9tb292X3By
:::aW1lcm8ocCk6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICB0bXAgPSBwLndpdGhf
:::bmFtZShwLnN0ZW0gKyAnLmZhc3RzdGFydC5tNGEnKQogICAgdHJ5OgogICAgICAg
:::IHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgW3N0cihGRk1QRUcpLCAn
:::LXknLCAnLWxvZ2xldmVsJywgJ2Vycm9yJywgJy1pJywgc3RyKHApLAogICAgICAg
:::ICAgICAgJy1tYXAnLCAnMCcsICctYycsICdjb3B5JywgJy1tb3ZmbGFncycsICcr
:::ZmFzdHN0YXJ0JywKICAgICAgICAgICAgIHN0cih0bXApXSwKICAgICAgICAgICAg
:::c3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwgc3RkZXJyPXN1YnByb2Nlc3MuREVW
:::TlVMTCkKICAgICAgICBpZiAoci5yZXR1cm5jb2RlID09IDAgYW5kIHRtcC5leGlz
:::dHMoKQogICAgICAgICAgICAgICAgYW5kIF9tb292X3ByaW1lcm8odG1wKQogICAg
:::ICAgICAgICAgICAgYW5kIHRtcC5zdGF0KCkuc3Rfc2l6ZSAqIDEwMAogICAgICAg
:::ICAgICAgICAgPj0gcC5zdGF0KCkuc3Rfc2l6ZSAqIDkwKToKICAgICAgICAgICAg
:::b3MucmVwbGFjZSh0bXAsIHApCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAgIGZpbmFsbHk6CiAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICB0bXAudW5saW5rKCkKICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgcmV0dXJuIEZhbHNlCgoKIyAt
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0gSUQzIGRlbnRybyBkZWwgTTRBCiMgdjIuMTY6IGVsIFNoZW5qdSBZUDMgbXVl
:::c3RyYSBiaWVuIGxhcyBldGlxdWV0YXMgZGUgbG9zIE1QMyAoSUQzdjIuNCArCiMg
:::VVRGLTE2IGNvbiBCT00sIHZlcmlmaWNhZG8gY29uIGVsIE1QMyBkZSByZWZlcmVu
:::Y2lhIGRlIFNuYXB0dWJlKSwgcGVybwojIGlnbm9yYSBsb3MgYXRvbW9zIE1QNCBl
:::c3RhbmRhciBkZWwgLm00YSAocHJvYmFkbyBlbiB2Mi43IGNvbiBpbHN0CiMgY29y
:::cmVjdG9zIHkgZW4gdjIuOCBjb24gbW9vdiBhbCBwcmluY2lwaW86IHNlZ3VpYSBt
:::b3N0cmFuZG8gJ3Vua25vd24nKS4KIyBMYSBzb2x1Y2lvbiBxdWUgcGlkZSBlbCB1
:::c3VhcmlvIGVzIGd1YXJkYXIgbG9zIGRhdG9zIGRlbCBNNEEgRVhBQ1RPCiMgaWd1
:::YWwgcXVlIGVuIGVsIE1QMzogZWwgbWlzbW8gdGFnIElEMy4gVW4gSUQzIGNydWRv
:::IGFudGVzIGRlICdmdHlwJyBubwojIHZhbGUgKHByb2JhZG86IGVsIGZpcm13YXJl
:::IGV4aWdlIHF1ZSBlbCBhcmNoaXZvIEVNUElFQ0UgY29uIHVuYSBjYWphCiMgTVA0
:::IHZhbGlkYSB5IGRhYmEgImVycm9yIiBzaW4gcmVwcm9kdWNpciBuYWRhKSwgYXNp
:::IHF1ZSBlbCB0YWcgdmEKIyBERU5UUk8gZGUgdW5hIGNhamEgJ2ZyZWUnIGRlbGFu
:::dGUgZGVsIGFyY2hpdm86IGZyZWUoSUQzKSAtPiBmdHlwIC0+CiMgbW9vdiAtPiBt
:::ZGF0LiBMYSBjYWphICdmcmVlJyBsYSBzYWx0YSBjdWFscXVpZXIgcGFyc2VyIE1Q
:::NCwgZWwgYXJjaGl2bwojIHNpZ3VlIHNpZW5kbyAxMDAlIGxlZ2FsLCB5IGxvcyBi
:::eXRlcyAnSUQzJyBxdWVkYW4gZGVzZGUgZWwgb2Zmc2V0IDgsCiMgcG9yIHNpIGVs
:::IGZpcm13YXJlIGJ1c2NhIGVsIHRhZyBlc2NhbmVhbmRvIGxhIGNhYmVjZXJhIGNv
:::bW8gaGFjZSBjb24KIyBsb3MgTVAzLiBBbCBtb3ZlciBieXRlcyBhbCBwcmluY2lw
:::aW8gaGF5IHF1ZSByZWFqdXN0YXIgbGFzIHRhYmxhcwojIHN0Y28vY282NCAob2Zm
:::c2V0cyBhYnNvbHV0b3MgZGUgbG9zIGNodW5rcyBkZSBhdWRpbykgbyBlbCBhdWRp
:::byBkZWphCiMgZGUgZW5jb250cmFyc2UuCl9DT05URU5FRE9SRVNfTVA0ID0gKGIn
:::bW9vdicsIGIndHJhaycsIGInbWRpYScsIGInbWluZicsIGInc3RibCcpCgoKZGVm
:::IF9wYXJjaGVhcl9vZmZzZXRzX21wNChkYXRvcywgYmFzZSwgZmluLCBkZWx0YSk6
:::CiAgICAiIiJTdW1hIGBkZWx0YWAgYSBjYWRhIG9mZnNldCBkZSBsYXMgdGFibGFz
:::IHN0Y28vY282NCBxdWUgY3VlbGdhbiBkZWwKICAgIHJhbmdvIFtiYXNlLCBmaW4p
:::IGRlIHVuIE1QNC9NNEEgZW4gbWVtb3JpYSAoYnl0ZWFycmF5KS4gRGV2dWVsdmUg
:::ZWwKICAgIG51bWVybyBkZSB0YWJsYXMgcGFyY2hlYWRhcy4gU29sbyBlbnRyYSBl
:::biBsYXMgY2FqYXMgY29udGVuZWRvcgogICAgKG1vb3YvdHJhay9tZGlhL21pbmYv
:::c3RibCk6IG51bmNhIHRvY2EgZWwgbWRhdCwgZG9uZGUgZWwgYXVkaW8gY3J1ZG8K
:::ICAgIHBvZHJpYSAncGFyZWNlcicgdW5hIGNhamEgcG9yIGNhc3VhbGlkYWQuIiIi
:::CiAgICBuLCBwb3MgPSAwLCBiYXNlCiAgICB3aGlsZSBwb3MgKyA4IDw9IGZpbjoK
:::ICAgICAgICBzaXplID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcG9zOnBvcyArIDRd
:::LCAnYmlnJykKICAgICAgICB0aXBvID0gYnl0ZXMoZGF0b3NbcG9zICsgNDpwb3Mg
:::KyA4XSkKICAgICAgICBpZiBzaXplID09IDE6ICAgICAgICAgICAgICAgICAgICAg
:::ICAjIGxhcmdlc2l6ZSBkZSA2NCBiaXRzCiAgICAgICAgICAgIGlmIHBvcyArIDE2
:::ID4gZmluOgogICAgICAgICAgICAgICAgcmV0dXJuIG4KICAgICAgICAgICAgc2l6
:::ZSA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3BvcyArIDg6cG9zICsgMTZdLCAnYmln
:::JykKICAgICAgICAgICAgaWYgc2l6ZSA8IDE2OgogICAgICAgICAgICAgICAgcmV0
:::dXJuIG4KICAgICAgICBlbGlmIHNpemUgPCA4OiAgICAgICAgICAgICAgICAgICAg
:::ICAjIGNhamEgcm90YSBvIEVPRgogICAgICAgICAgICByZXR1cm4gbgogICAgICAg
:::IGlmIHRpcG8gaW4gX0NPTlRFTkVET1JFU19NUDQ6CiAgICAgICAgICAgIG4gKz0g
:::X3BhcmNoZWFyX29mZnNldHNfbXA0KGRhdG9zLCBwb3MgKyA4LAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBtaW4ocG9zICsgc2l6ZSwgZmlu
:::KSwgZGVsdGEpCiAgICAgICAgZWxpZiB0aXBvID09IGInc3Rjbyc6CiAgICAgICAg
:::ICAgIGNvdW50ID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcG9zICsgMTI6cG9zICsg
:::MTZdLCAnYmlnJykKICAgICAgICAgICAgcDIgPSBwb3MgKyAxNgogICAgICAgICAg
:::ICBpZiBjb3VudCBhbmQgcG9zICsgMTYgKyBjb3VudCAqIDQgPD0gZmluOgogICAg
:::ICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoY291bnQpOgogICAgICAgICAgICAg
:::ICAgICAgIG9mZiA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3AyOnAyICsgNF0sICdi
:::aWcnKSArIGRlbHRhCiAgICAgICAgICAgICAgICAgICAgZGF0b3NbcDI6cDIgKyA0
:::XSA9IG9mZi50b19ieXRlcyg0LCAnYmlnJykKICAgICAgICAgICAgICAgICAgICBw
:::MiArPSA0CiAgICAgICAgICAgICAgICBuICs9IDEKICAgICAgICBlbGlmIHRpcG8g
:::PT0gYidjbzY0JzoKICAgICAgICAgICAgY291bnQgPSBpbnQuZnJvbV9ieXRlcyhk
:::YXRvc1twb3MgKyAxMjpwb3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBwMiA9
:::IHBvcyArIDE2CiAgICAgICAgICAgIGlmIGNvdW50IGFuZCBwb3MgKyAxNiArIGNv
:::dW50ICogOCA8PSBmaW46CiAgICAgICAgICAgICAgICBmb3IgXyBpbiByYW5nZShj
:::b3VudCk6CiAgICAgICAgICAgICAgICAgICAgb2ZmID0gaW50LmZyb21fYnl0ZXMo
:::ZGF0b3NbcDI6cDIgKyA4XSwgJ2JpZycpICsgZGVsdGEKICAgICAgICAgICAgICAg
:::ICAgICBkYXRvc1twMjpwMiArIDhdID0gb2ZmLnRvX2J5dGVzKDgsICdiaWcnKQog
:::ICAgICAgICAgICAgICAgICAgIHAyICs9IDgKICAgICAgICAgICAgICAgIG4gKz0g
:::MQogICAgICAgIHBvcyArPSBzaXplCiAgICByZXR1cm4gbgoKCmRlZiBfdmFsaWRh
:::X200YShydXRhKToKICAgICIiIlRydWUgc2kgYHJ1dGFgIHNpZ3VlIHNpZW5kbyB1
:::biBNNEEgbGVnaWJsZSBkZXNwdWVzIGRlIHRvY2FybG86CiAgICBtdXRhZ2VuIGRl
:::YmUgYWJyaXJsbyAoZnR5cC9tb292IGludGFjdG9zKSB5IEZGbXBlZyBkZW11eGVh
:::ciBlbCBhdWRpbwogICAgZW50ZXJvIGNvbiAtYyBjb3B5IChwcnVlYmEgcXVlIGxv
:::cyBvZmZzZXRzIHN0Y28vY282NCBhcHVudGFuIGJpZW4pLgogICAgTnVuY2EgbGV2
:::YW50YS4iIiIKICAgIHRyeToKICAgICAgICBmcm9tIG11dGFnZW4ubXA0IGltcG9y
:::dCBNUDQKICAgICAgICBNUDQoc3RyKHJ1dGEpKQogICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGlmIEZGTVBFRzoKICAgICAgICB0
:::cnk6CiAgICAgICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAg
:::ICAgIFtzdHIoRkZNUEVHKSwgJy12JywgJ2Vycm9yJywgJy1pJywgc3RyKHJ1dGEp
:::LCAnLW1hcCcsCiAgICAgICAgICAgICAgICAgJzA6YScsICctYycsICdjb3B5Jywg
:::Jy1mJywgJ251bGwnLCAnLSddLAogICAgICAgICAgICAgICAgc3Rkb3V0PXN1YnBy
:::b2Nlc3MuREVWTlVMTCwgc3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCwKICAgICAg
:::ICAgICAgICAgIHRpbWVvdXQ9MTIwKQogICAgICAgICAgICBpZiByLnJldHVybmNv
:::ZGUgIT0gMDoKICAgICAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgcmV0
:::dXJuIFRydWUKCgpkZWYgX3F1aXRhcl9mcmVlX2lkMyhwKToKICAgICIiInYyLjE2
:::OiBzaSBlbCAubTRhIGVtcGllemEgY29uIE5VRVNUUkEgY2FqYSAnZnJlZScgcXVl
:::IGVudnVlbHZlIGVsCiAgICBJRDMgKG1hcmNhOiBwYXlsb2FkIGFycmFuY2FuZG8g
:::Y29uIGxvcyBieXRlcyAnSUQzJyksIGxhIHF1aXRhIHkgcmVzdGEKICAgIHN1IHRh
:::bWFubyBhIGxhcyB0YWJsYXMgc3Rjby9jbzY0LiBBc2kgcmVldGlxdWV0YXIgdW4g
:::YXJjaGl2byBubwogICAgYWN1bXVsYSBjYWphcy4gRGV2dWVsdmUgVHJ1ZSBzaSBz
:::ZSBxdWl0byBhbGdvOyBzaSBjdWFscXVpZXIgcGFzbwogICAgZmFsbGEgZGVqYSBl
:::bCBhcmNoaXZvIHRhbCBjdWFsIChjb24gc3UgSUQzIHZpZWpvLCBxdWUgc2lndWUg
:::c2llbmRvCiAgICB2YWxpZG8pLiIiIgogICAgdHJ5OgogICAgICAgIGRhdG9zID0g
:::Ynl0ZWFycmF5KHAucmVhZF9ieXRlcygpKQogICAgICAgIGlmIGxlbihkYXRvcykg
:::PCAyNDoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgaWYgYnl0ZXMo
:::ZGF0b3NbNDo4XSkgIT0gYidmcmVlJyBvciBieXRlcyhkYXRvc1s4OjExXSkgIT0g
:::YidJRDMnOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICB0YW0gPSBp
:::bnQuZnJvbV9ieXRlcyhkYXRvc1s6NF0sICdiaWcnKQogICAgICAgIGlmIHRhbSA8
:::IDE4IG9yIHRhbSA+IGxlbihkYXRvcykgLSA4OgogICAgICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgICAgICByZXN0byA9IGJ5dGVhcnJheShkYXRvc1t0YW06XSkKICAg
:::ICAgICBfcGFyY2hlYXJfb2Zmc2V0c19tcDQocmVzdG8sIDAsIGxlbihyZXN0byks
:::IC10YW0pCiAgICAgICAgdG1wID0gcC53aXRoX25hbWUocC5zdGVtICsgJy5zaW5p
:::ZDMubTRhJykKICAgICAgICB0bXAud3JpdGVfYnl0ZXMoYnl0ZXMocmVzdG8pKQog
:::ICAgICAgIGlmIF92YWxpZGFfbTRhKHRtcCk6CiAgICAgICAgICAgIG9zLnJlcGxh
:::Y2UodG1wLCBwKQogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgIHRyeToK
:::ICAgICAgICAgICAgdG1wLnVubGluaygpCiAgICAgICAgZXhjZXB0IE9TRXJyb3I6
:::CiAgICAgICAgICAgIHBhc3MKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIF9pZDNfYnl0
:::ZXNfY29tb19tcDModGl0dWxvLCBhcnRpc3RhLCBhbGJ1bSwgZmVjaGEsIGR1ciwg
:::dXJsLCBwb3J0YWRhKToKICAgICIiInYyLjE2OiBzZXJpYWxpemEgdW4gdGFnIElE
:::M3YyLjQgSURFTlRJQ08gYWwgcXVlIGxsZXZhbiBsb3MgTVAzCiAgICAobWlzbW9z
:::IGZyYW1lcyBUSVQyL1RQRTEvVFBFMi9UQUxCL1REUkMvVExFTi9DT01NL0FQSUMs
:::IGVuY29kaW5nPTEKICAgIFVURi0xNiBjb24gQk9NLCBBUElDIGNvbiBtaW1lICdp
:::bWFnZS9qcGcnLCB0aXBvIDMgPSBDT1ZFUl9GUk9OVCB5CiAgICBkZXNjICdhdHRh
:::Y2hlZCBwaWN0dXJlJywgSlBFRyByZWFsKSB5IGRldnVlbHZlIFNPTE8gc3VzIGJ5
:::dGVzCiAgICBleGFjdG9zIChjYWJlY2VyYSBkZSAxMCArIHBheWxvYWQpLCBsaXN0
:::b3MgcGFyYSBpbmNydXN0YXIgZW4gZWwKICAgIC5tNGEuIFNpbiBkYXRvcyBzdWZp
:::Y2llbnRlcyBkZXZ1ZWx2ZSBOb25lLiIiIgogICAgZnJvbSBtdXRhZ2VuLmlkMyBp
:::bXBvcnQgKEFQSUMsIENPTU0sIElEMywgVEFMQiwgVERSQywgVElUMiwgVExFTiwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBUUEUxLCBUUEUyKQogICAgdHJ5
:::OgogICAgICAgIHRhZ3MgPSBJRDMoKQogICAgICAgIGlmIHRpdHVsbzoKICAgICAg
:::ICAgICAgdGFncy5zZXRhbGwoJ1RJVDInLCBbVElUMihlbmNvZGluZz0xLCB0ZXh0
:::PVt0aXR1bG9dKV0pCiAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgdGFn
:::cy5zZXRhbGwoJ1RQRTEnLCBbVFBFMShlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3Rh
:::XSldKQogICAgICAgICAgICB0YWdzLnNldGFsbCgnVFBFMicsIFtUUEUyKGVuY29k
:::aW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAgaWYgYWxidW06CiAgICAg
:::ICAgICAgIHRhZ3Muc2V0YWxsKCdUQUxCJywgW1RBTEIoZW5jb2Rpbmc9MSwgdGV4
:::dD1bYWxidW1dKV0pCiAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgIHRhZ3Mu
:::c2V0YWxsKCdURFJDJywgW1REUkMoZW5jb2Rpbmc9MSwgdGV4dD1bZmVjaGFdKV0p
:::CiAgICAgICAgaWYgZHVyOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAg
:::ICB0YWdzLnNldGFsbCgnVExFTicsIFtUTEVOKGVuY29kaW5nPTAsIHRleHQ9Wwog
:::ICAgICAgICAgICAgICAgICAgIHN0cihpbnQoZmxvYXQoZHVyKSAqIDEwMDApKV0p
:::XSkKICAgICAgICAgICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgog
:::ICAgICAgICAgICAgICAgcGFzcwogICAgICAgIGlmIHVybDoKICAgICAgICAgICAg
:::dGFncy5zZXRhbGwoJ0NPTU0nLCBbQ09NTShlbmNvZGluZz0xLCBsYW5nPSdlbmcn
:::LCBkZXNjPScnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHRleHQ9W3VybF0pXSkKICAgICAgICBkYXRvcyA9IHBvcnRhZGEKICAgICAgICBp
:::ZiBkYXRvcyBhbmQgbm90IF9lc19qcGcoZGF0b3MpOgogICAgICAgICAgICBkYXRv
:::cyA9IF9hX2pwZyhkYXRvcykKICAgICAgICBpZiBkYXRvczoKICAgICAgICAgICAg
:::dGFncy5zZXRhbGwoJ0FQSUMnLCBbQVBJQyhlbmNvZGluZz0xLCBtaW1lPSdpbWFn
:::ZS9qcGcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHR5
:::cGU9MywgZGVzYz0nYXR0YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZGF0YT1kYXRvcyldKQogICAgICAgIGlmIG5v
:::dCBsaXN0KHRhZ3Mua2V5cygpKToKICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAg
:::ICAgICB0bXAgPSBQYXRoKHRlbXBmaWxlLmdldHRlbXBkaXIoKSkgLyAoCiAgICAg
:::ICAgICAgICdtdXNpa2FsYW5faWQzXyVkLm1wMycgJSBvcy5nZXRwaWQoKSkKICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgIHRhZ3Muc2F2ZShzdHIodG1wKSwgdjE9MCwg
:::djJfdmVyc2lvbj00KQogICAgICAgICAgICBkYXRhID0gdG1wLnJlYWRfYnl0ZXMo
:::KQogICAgICAgICAgICBpZiBkYXRhWzozXSAhPSBiJ0lEMyc6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICBiID0gZGF0YVs2OjEwXSAgICAg
:::ICAgICAjIHRhbWFubyBzeW5jc2FmZSAoNyBiaXRzIHBvciBieXRlKQogICAgICAg
:::ICAgICB0YW0gPSAoKChiWzBdICYgMHg3RikgPDwgMjEpIHwgKChiWzFdICYgMHg3
:::RikgPDwgMTQpCiAgICAgICAgICAgICAgICAgICB8ICgoYlsyXSAmIDB4N0YpIDw8
:::IDcpIHwgKGJbM10gJiAweDdGKSkKICAgICAgICAgICAgaWYgdGFtIDw9IDAgb3Ig
:::MTAgKyB0YW0gPiBsZW4oZGF0YSk6CiAgICAgICAgICAgICAgICByZXR1cm4gTm9u
:::ZQogICAgICAgICAgICByZXR1cm4gZGF0YVs6MTAgKyB0YW1dCiAgICAgICAgZmlu
:::YWxseToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdG1wLnVubGlu
:::aygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAg
:::cGFzcwogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gTm9uZQoK
:::CmRlZiBfYW50ZXBvbmVyX2lkM19tNGEocCwgYmxvcXVlKToKICAgICIiInYyLjE2
:::OiBhbnRlcG9uZSBhbCAubTRhIGxhIGNhamEgJ2ZyZWUnIGNvbiBlbCBJRDMgZGVu
:::dHJvLAogICAgcmVhanVzdGFuZG8gYW50ZXMgbGFzIHRhYmxhcyBzdGNvL2NvNjQg
:::KCt0YW1hbm8gZGUgbGEgY2FqYSkuIEVsCiAgICByZXN1bHRhZG8gc2UgdmFsaWRh
:::IChtdXRhZ2VuICsgZGVtdXggZGUgRkZtcGVnKSBBTlRFUyBkZSByZWVtcGxhemFy
:::CiAgICBlbCBhcmNoaXZvOiBzaSBhbGdvIGZhbGxhLCBlbCAubTRhIHF1ZWRhIGNv
:::bW8gZXN0YWJhIChjb24gc3VzCiAgICBhdG9tb3MgaWxzdCkgeSBudW5jYSBzZSBy
:::b21wZSBsYSBkZXNjYXJnYS4gVHJ1ZSBzaSBzZSBlc2NyaWJpby4iIiIKICAgIGlm
:::IG5vdCBibG9xdWU6CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICB0cnk6CiAgICAg
:::ICAgY2FqYSA9IChsZW4oYmxvcXVlKSArIDgpLnRvX2J5dGVzKDQsICdiaWcnKSAr
:::IGInZnJlZScgKyBibG9xdWUKICAgICAgICBkYXRvcyA9IGJ5dGVhcnJheShwLnJl
:::YWRfYnl0ZXMoKSkKICAgICAgICBpZiBsZW4oZGF0b3MpIDwgMzIgb3IgYnl0ZXMo
:::ZGF0b3NbNDo4XSkgIT0gYidmdHlwJzoKICAgICAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICAgICAgaWYgX3BhcmNoZWFyX29mZnNldHNfbXA0KGRhdG9zLCAwLCBsZW4o
:::ZGF0b3MpLCBsZW4oY2FqYSkpIDw9IDA6CiAgICAgICAgICAgIHJldHVybiBGYWxz
:::ZQogICAgICAgIHRtcCA9IHAud2l0aF9uYW1lKHAuc3RlbSArICcuY29uaWQzLm00
:::YScpCiAgICAgICAgdHJ5OgogICAgICAgICAgICB0bXAud3JpdGVfYnl0ZXMoYnl0
:::ZXMoY2FqYSkgKyBieXRlcyhkYXRvcykpCiAgICAgICAgICAgIGlmIF92YWxpZGFf
:::bTRhKHRtcCk6CiAgICAgICAgICAgICAgICBvcy5yZXBsYWNlKHRtcCwgcCkKICAg
:::ICAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAgZmluYWxseToKICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdG1wLnVubGluaygpCiAgICAgICAg
:::ICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAg
:::IHJldHVybiBGYWxzZQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1
:::cm4gRmFsc2UKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXRpcXVldGFzCmRlZiBfYXJ0
:::aXN0YV9saW1waW8oaW5mbyk6CiAgICAiIiJOb21icmUgZGVsIGFydGlzdGEgbGVn
:::aWJsZSBwYXJhIHJlcHJvZHVjdG9yZXMuCgogICAgTG9zIGNhbmFsZXMgYXV0b21h
:::dGljb3MgZGUgbXVzaWNhIGRlIFlvdVR1YmUgc2UgbGxhbWFuICdYIC0gVG9waWMn
:::OwogICAgZXNlIHN1ZmlqbyBzb2JyYSBjdWFuZG8gc2UgdmUgZW4gbGEgcGFudGFs
:::bGEgZGUgdW4gcmVwcm9kdWN0b3IuIiIiCiAgICBhID0gKGluZm8uZ2V0KCdhcnRp
:::c3QnKSBvciBpbmZvLmdldCgnY3JlYXRvcicpCiAgICAgICAgIG9yIGluZm8uZ2V0
:::KCd1cGxvYWRlcicpIG9yIGluZm8uZ2V0KCdjaGFubmVsJykgb3IgJycpCiAgICBh
:::ID0gc3RyKGEpLnN0cmlwKCkKICAgIGEgPSByZS5zdWIocidccyotXHMqVG9waWNc
:::cyokJywgJycsIGEsIGZsYWdzPXJlLkkpLnN0cmlwKCkKICAgIHJldHVybiBhCgoK
:::ZGVmIF9hbGJ1bV9kZShpbmZvKToKICAgICIiIkFsYnVtIHBhcmEgZWwgYXJjaGl2
:::byBmaW5hbC4KCiAgICB5dC1kbHAgc29sbyBlc2NyaWJlIGFsYnVtIHNpIGVsIHBy
:::b3BpbyB2aWRlbyBsbyB0cmFlIChjYXNpIG51bmNhKToKICAgIHBvciBlc28gbG9z
:::IHJlcHJvZHVjdG9yZXMgbW9zdHJhYmFuICdhbGJ1bSBkZXNjb25vY2lkbycuIE9y
:::ZGVuIGRlCiAgICBwcmVmZXJlbmNpYTogYWxidW0gcmVhbCAtPiBub21icmUgZGUg
:::bGEgcGxheWxpc3QgLT4gYXJ0aXN0YS4iIiIKICAgIGZvciBjbGF2ZSBpbiAoJ2Fs
:::YnVtJywgJ3BsYXlsaXN0X3RpdGxlJyk6CiAgICAgICAgdiA9IHN0cihpbmZvLmdl
:::dChjbGF2ZSkgb3IgJycpLnN0cmlwKCkKICAgICAgICBpZiB2OgogICAgICAgICAg
:::ICByZXR1cm4gdgogICAgcmV0dXJuIF9hcnRpc3RhX2xpbXBpbyhpbmZvKSBvciAn
:::WW91VHViZScKCgpkZWYgYXBsaWNhcl90YWdzKGluZm8sIGFyY2hpdm8sIGxvZz1O
:::b25lLCBjYXJhdHVsYT1Ob25lKToKICAgICIiIkVzY3JpYmUgY29uIG11dGFnZW4g
:::bGFzIGV0aXF1ZXRhcyBkZWwgYXJjaGl2byBmaW5hbC4KCiAgICBHYXJhbnRpemEg
:::cXVlIFRPRE9TIGxvcyByZXByb2R1Y3RvcmVzIG11ZXN0cmVuIGFydGlzdGEgeSBh
:::bGJ1bSwKICAgIGF1bnF1ZSBGRm1wZWdNZXRhZGF0YSBkZSB5dC1kbHAgbm8gbG9z
:::IGhheWEgZXNjcml0by4gQ2FkYSBmb3JtYXRvCiAgICBjb24gU1UgZm9ybWEgZXN0
:::YW5kYXI6CiAgICAgIMK3IE1QMzogSUQzdjIuNCBjb24gdGV4dG9zIFVURi0xNiAo
:::ZW5jb2Rpbmc9MSkgeSBBUElDKG1pbWUKICAgICAgICAnaW1hZ2UvanBnJywgdGlw
:::byAzLCBkZXNjICdhdHRhY2hlZCBwaWN0dXJlJyksIGNhbGNhZG8gZGVsCiAgICAg
:::ICAgTVAzIGRlIHJlZmVyZW5jaWEgcXVlIGVsIHJlcHJvZHVjdG9yIGRlbCB1c3Vh
:::cmlvIG11ZXN0cmEKICAgICAgICBiaWVuLiBFbCBwYXNlIGFudGlndW8gdXNhYmEg
:::ZW5jb2Rpbmc9MyAoVVRGLTgpIGRlbnRybyBkZSB1bgogICAgICAgIHRhZyB2Mi4z
:::OiBmdWVyYSBkZSBlc3BlY2lmaWNhY2lvbiwgeSBsb3MgcmVwcm9kdWN0b3Jlcwog
:::ICAgICAgIGJhcmF0b3MgZGVzY2FydGFiYW4gbGEgZXRpcXVldGEgRU5URVJBIChu
:::aSBhcnRpc3RhLCBuaQogICAgICAgIGFsYnVtLCBuaSBwb3J0YWRhKS4KICAgICAg
:::wrcgTTRBOiBhdG9tb3MgTVA0IGVzdGFuZGFyICjCqW5hbS/CqUFSVC9hQVJUL8Kp
:::YWxiL8KpZGF5L8KpY210KSB5CiAgICAgICAgY292ciBlbiBKUEVHLCBjb21vIGlU
:::dW5lczsgYWRlbWFzICh2Mi44KSBlbCBhdG9tbyBtb292IHF1ZWRhCiAgICAgICAg
:::QUwgUFJJTkNJUElPIGRlbCBhcmNoaXZvIChmYXN0c3RhcnQpOiBmZm1wZWcgbG8g
:::ZXNjcmliZSBhbAogICAgICAgIGZpbmFsIHkgbG9zIHJlcHJvZHVjdG9yZXMgYmFy
:::YXRvcyBzb2xvIGVzY2FuZWFuIGxhIGNhYmVjZXJhLAogICAgICAgIHBvciBlc28g
:::bW9zdHJhYmFuICd1bmtub3duJyBhdW5xdWUgbGFzIGV0aXF1ZXRhcyBlc3R1dmll
:::cmFuLgogICAgICAgIFkgZGVzZGUgbGEgdjIuMTYgVEFNQklFTiBlbCBtaXNtbyB0
:::YWcgSUQzdjIuNCBxdWUgbGxldmFuIGxvcwogICAgICAgIE1QMyAodGV4dG9zIFVU
:::Ri0xNiBjb24gQk9NICsgQVBJQyBKUEVHKSBkZW50cm8gZGUgdW5hIGNhamEKICAg
:::ICAgICAnZnJlZScgZGVsYW50ZSBkZSB0b2RvIChmcmVlIC0+IGZ0eXAgLT4gbW9v
:::diAtPiBtZGF0KSwgY29uIGxvcwogICAgICAgIG9mZnNldHMgc3Rjby9jbzY0IHJl
:::YWp1c3RhZG9zOiBlbCBTaGVuanUgaWdub3JhIGxvcyBhdG9tb3MgTVA0CiAgICAg
:::ICAgcGVybyBsZWUgZWwgSUQzIGNvbW8gZW4gbG9zIE1QMyBxdWUgc2kgbXVlc3Ry
:::YS4gTGEgY2FqYSBzZQogICAgICAgIHZhbGlkYSAobXV0YWdlbiArIGRlbXV4IGRl
:::IEZGbXBlZykgYW50ZXMgZGUgcmVlbXBsYXphcjsgc2kKICAgICAgICBhbGdvIGZh
:::bGxhIGVsIGFyY2hpdm8gcXVlZGEgc29sbyBjb24gbG9zIGF0b21vcyBpbHN0Lgog
:::ICAgICDCtyBXQVY6IElEMyBkZW50cm8gZGVsIFJJRkYgKG11dGFnZW4ud2F2ZSks
:::IGlndWFsIHF1ZSBlbCBNUDMsCiAgICAgICAgbWFzIEFQSUMgY29uIGxhIGNhcmF0
:::dWxhIChudWV2byBlbiB2Mi43KS4KICAgICAgwrcgRkxBQzogVm9yYmlzIGNvbW1l
:::bnRzICsgUGljdHVyZSBlbiBKUEVHLgogICAgICDCtyBXTUE6IEFTRiBUaXRsZS9B
:::dXRob3IvV00vQWxidW1UaXRsZS9XTS9BdXRob3JVUkwgKyBXTS9QaWN0dXJlLgog
:::ICAgICDCtyBsYSBjYXJhdHVsYSBTSUVNUFJFIGFjYWJhIGVuIEpQRUcgeSBzZSBl
:::c2NyaWJlIEFRVUkgY29uCiAgICAgICAgbXV0YWdlbjogZGVzZGUgdjIuNyBFbWJl
:::ZFRodW1ibmFpbCB5YSBubyB0b2NhIGxhIGNhcmF0dWxhCiAgICAgICAgKHN1IG1l
:::dG9kbyBjYW1iaWEgZW50cmUgdmVyc2lvbmVzIGRlIHl0LWRscCB5IGFsZ3VuYQog
:::ICAgICAgIGNvbnZlcnNpb24gc3V5YSBkZWphYmEgUE5HL1dlYlAgcXVlIGxvcyBy
:::ZXByb2R1Y3RvcmVzCiAgICAgICAgYmFyYXRvcyBubyBsZWVuKTsKICAgICAgwrcg
:::ZWwgY29tZW50YXJpbyBndWFyZGEgbGEgVVJMIGRlbCB2aWRlbyAoY29tbyBlbCBz
:::Y3JpcHQgYW50aWd1bykuCiAgICBgY2FyYXR1bGFgIHNvbiBsb3MgYnl0ZXMgZGUg
:::bGEgbWluaWF0dXJhIGRlc2NhcmdhZGEgKG9wY2lvbmFsKS4iIiIKICAgIHRyeToK
:::ICAgICAgICBwID0gUGF0aChhcmNoaXZvKQogICAgICAgIGlmIG5vdCBwLmV4aXN0
:::cygpOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBhcnRpc3RhID0gX2FydGlz
:::dGFfbGltcGlvKGluZm8pCiAgICAgICAgYWxidW0gPSBfYWxidW1fZGUoaW5mbykK
:::ICAgICAgICB0aXR1bG8gPSBzdHIoaW5mby5nZXQoJ3RyYWNrJykgb3IgaW5mby5n
:::ZXQoJ3RpdGxlJykgb3IgJycpLnN0cmlwKCkKICAgICAgICBmZWNoYSA9IHN0cihp
:::bmZvLmdldCgncmVsZWFzZV95ZWFyJykgb3IgJycpCiAgICAgICAgaWYgbm90IGZl
:::Y2hhOgogICAgICAgICAgICBmZWNoYSA9IHN0cihpbmZvLmdldCgndXBsb2FkX2Rh
:::dGUnKSBvciAnJykKICAgICAgICAgICAgaWYgbGVuKGZlY2hhKSA9PSA4IGFuZCBm
:::ZWNoYS5pc2RpZ2l0KCk6CiAgICAgICAgICAgICAgICBmZWNoYSA9IGZlY2hhWzo0
:::XQogICAgICAgIHVybCA9IHN0cihpbmZvLmdldCgnd2VicGFnZV91cmwnKSBvciAn
:::Jykuc3RyaXAoKQogICAgICAgIGlmIGNhcmF0dWxhIGFuZCBub3QgX2VzX2pwZyhj
:::YXJhdHVsYSk6CiAgICAgICAgICAgIGNhcmF0dWxhID0gX2FfanBnKGNhcmF0dWxh
:::KQogICAgICAgIGV4dCA9IHAuc3VmZml4Lmxvd2VyKCkKICAgICAgICBpZiBleHQg
:::PT0gJy5tNGEnOgogICAgICAgICAgICAjIHYyLjE2OiBzaSBlbCBhcmNoaXZvIHlh
:::IGxsZXZhIGxhIGNhamEgZnJlZShJRDMpIGRlIHVuYQogICAgICAgICAgICAjIGV0
:::aXF1ZXRhZGEgYW50ZXJpb3IsIHNlIHF1aXRhIHByaW1lcm8gKHJlc3RhdXJhbmRv
:::IG9mZnNldHMpCiAgICAgICAgICAgICMgcGFyYSBubyBhY3VtdWxhciBjYWphcyBh
:::bCByZWV0aXF1ZXRhci4KICAgICAgICAgICAgX3F1aXRhcl9mcmVlX2lkMyhwKQog
:::ICAgICAgICAgICAjIHYyLjg6IEFOVEVTIGRlIGV0aXF1ZXRhciwgbW9vdiAodGl0
:::dWxvL2FydGlzdGEvYWxidW0vY292cikKICAgICAgICAgICAgIyBhbCBwcmluY2lw
:::aW8gZGVsIGFyY2hpdm87IG11dGFnZW4gY29uc2VydmEgZXNlIG9yZGVuLgogICAg
:::ICAgICAgICBpZiBfbW9vdl9hbF9wcmluY2lwaW8ocCkgYW5kIGxvZzoKICAgICAg
:::ICAgICAgICAgIGxvZygnTTRBIHJlb3JkZW5hZG86IGV0aXF1ZXRhcyBhbCBpbmlj
:::aW8gKGZhc3RzdGFydCwgJwogICAgICAgICAgICAgICAgICAgICdjb21vIGlUdW5l
:::cyknLCAnZ3JpcycpCiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5tcDQgaW1wb3J0
:::IE1QNCwgTVA0Q292ZXIKICAgICAgICAgICAgbSA9IE1QNChzdHIocCkpCiAgICAg
:::ICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIG1bJ1x4YTluYW0nXSA9
:::IFt0aXR1bG9dCiAgICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAg
:::ICBtWydceGE5QVJUJ10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgICAgIG1bJ2FB
:::UlQnXSA9IFthcnRpc3RhXQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAg
:::ICAgICAgIG1bJ1x4YTlhbGInXSA9IFthbGJ1bV0KICAgICAgICAgICAgaWYgZmVj
:::aGE6CiAgICAgICAgICAgICAgICBtWydceGE5ZGF5J10gPSBbZmVjaGFdCiAgICAg
:::ICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIG1bJ1x4YTljbXQnXSA9IFt1
:::cmxdCiAgICAgICAgICAgICMgLS0gY2FyYXR1bGE6IGRlc2RlIHYyLjcgbGEgZXNj
:::cmliZSBTSUVNUFJFIGVzdGUgcGFzZSBjb24KICAgICAgICAgICAgIyAgICBtdXRh
:::Z2VuIChFbWJlZFRodW1ibmFpbCB5YSBubyBwYXJ0aWNpcGEpLiBBdG9tbwogICAg
:::ICAgICAgICAjICAgIGVzdGFuZGFyICdjb3ZyJyAoc2luIGVsIHByZWZpam8gKGMp
:::KTsgZW4gbXV0YWdlbgogICAgICAgICAgICAjICAgIG1vZGVybm8gZXNjcmliaXIg
:::J1x4YTljb3ZyJyBsYW56YSBUeXBlRXJyb3IuCiAgICAgICAgICAgIHZpZWphcyA9
:::IG0uZ2V0KCdjb3ZyJykgb3IgbS5nZXQoJ1x4YTljb3ZyJykgb3IgW10KICAgICAg
:::ICAgICAgcG9ydGFkYV9maW5hbCA9IE5vbmUKICAgICAgICAgICAgaWYgbm90IHZp
:::ZWphczoKICAgICAgICAgICAgICAgIGlmIGNhcmF0dWxhOgogICAgICAgICAgICAg
:::ICAgICAgIG1bJ2NvdnInXSA9IFtNUDRDb3ZlcihjYXJhdHVsYSwgTVA0Q292ZXIu
:::Rk9STUFUX0pQRUcpXQogICAgICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwg
:::PSBjYXJhdHVsYQogICAgICAgICAgICBlbGlmIGFsbChjLmltYWdlZm9ybWF0ICE9
:::IE1QNENvdmVyLkZPUk1BVF9KUEVHCiAgICAgICAgICAgICAgICAgICAgIGZvciBj
:::IGluIHZpZWphcyk6CiAgICAgICAgICAgICAgICBudWV2YSA9IF9hX2pwZyhieXRl
:::cyh2aWVqYXNbMF0pKSBvciBjYXJhdHVsYQogICAgICAgICAgICAgICAgaWYgbnVl
:::dmE6CiAgICAgICAgICAgICAgICAgICAgbVsnY292ciddID0gW01QNENvdmVyKG51
:::ZXZhLCBNUDRDb3Zlci5GT1JNQVRfSlBFRyldCiAgICAgICAgICAgICAgICAgICAg
:::bS5wb3AoJ1x4YTljb3ZyJywgTm9uZSkKICAgICAgICAgICAgICAgICAgICBwb3J0
:::YWRhX2ZpbmFsID0gbnVldmEKICAgICAgICAgICAgZWxpZiBtLmdldCgnXHhhOWNv
:::dnInKToKICAgICAgICAgICAgICAgIG1bJ2NvdnInXSA9IHZpZWphcwogICAgICAg
:::ICAgICAgICAgbS5wb3AoJ1x4YTljb3ZyJywgTm9uZSkKICAgICAgICAgICAgICAg
:::IHBvcnRhZGFfZmluYWwgPSBieXRlcyh2aWVqYXNbMF0pCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICBwb3J0YWRhX2ZpbmFsID0gYnl0ZXModmllamFz
:::WzBdKQogICAgICAgICAgICBtLnNhdmUoKQogICAgICAgICAgICAjIC0tIHYyLjE2
:::OiBlbCBTaGVuanUgaWdub3JhIGxvcyBhdG9tb3MgaWxzdCBkZWwgTTRBIChwcm9i
:::YWRvCiAgICAgICAgICAgICMgICAgZW4gdjIuNyBjb24gaWxzdCBjb3JyZWN0b3Mg
:::eSBlbiB2Mi44IGNvbiBmYXN0c3RhcnQpIHBlcm8KICAgICAgICAgICAgIyAgICBs
:::ZWUgZWwgSUQzIGRlIGxvcyBNUDMuIFNlIGd1YXJkYW4gbG9zIGRhdG9zIEVYQUNU
:::TyBpZ3VhbAogICAgICAgICAgICAjICAgIHF1ZSBlbiBlbCBNUDM6IGVsIG1pc21v
:::IHRhZyBJRDN2Mi40IChVVEYtMTYgY29uIEJPTSArCiAgICAgICAgICAgICMgICAg
:::QVBJQyBKUEVHKSBkZW50cm8gZGUgdW5hIGNhamEgJ2ZyZWUnIGRlbGFudGUgZGVs
:::IGFyY2hpdm8KICAgICAgICAgICAgIyAgICAoZnJlZSAtPiBmdHlwIC0+IG1vb3Yg
:::LT4gbWRhdCksIGNvbiBsb3Mgb2Zmc2V0cwogICAgICAgICAgICAjICAgIHN0Y28v
:::Y282NCByZWFqdXN0YWRvcy4gVW4gSUQzIGNydWRvIGFudGVzIGRlIGZ0eXAgZGFi
:::YQogICAgICAgICAgICAjICAgICJlcnJvciIgZW4gZWwgZmlybXdhcmU7IGxhIGNh
:::amEgJ2ZyZWUnIGVzIDEwMCUgbGVnYWwgeQogICAgICAgICAgICAjICAgIGN1YWxx
:::dWllciBwYXJzZXIgbGEgc2FsdGEuIFNpIGxhIHZhbGlkYWNpb24gZmFsbGEsIGVs
:::CiAgICAgICAgICAgICMgICAgYXJjaGl2byBxdWVkYSBzb2xvIGNvbiBsb3MgYXRv
:::bW9zIGlsc3Q6IG51bmNhIHNlIHJvbXBlLgogICAgICAgICAgICBkdXIgPSBpbmZv
:::LmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICBibG9xdWUgPSBfaWQzX2J5dGVz
:::X2NvbW9fbXAzKHRpdHVsbywgYXJ0aXN0YSwgYWxidW0sIGZlY2hhLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGR1ciwgdXJsLCBwb3J0
:::YWRhX2ZpbmFsKQogICAgICAgICAgICBpZiBibG9xdWUgYW5kIF9hbnRlcG9uZXJf
:::aWQzX200YShwLCBibG9xdWUpIGFuZCBsb2c6CiAgICAgICAgICAgICAgICBsb2co
:::J0V0aXF1ZXRhcyBJRDMgKGxhcyBtaXNtYXMgZGVsIE1QMykgYcOxYWRpZGFzIGFs
:::ICcKICAgICAgICAgICAgICAgICAgICAnaW5pY2lvIGRlbCBNNEEnLCAnZ3Jpcycp
:::CiAgICAgICAgZWxpZiBleHQgPT0gJy5tcDMnOgogICAgICAgICAgICAjIEZvcm1h
:::dG8gRVhBQ1RPIGRlbCBNUDMgZGUgcmVmZXJlbmNpYSAoU25hcHR1YmUsIGVzY3Jp
:::dG8gcG9yCiAgICAgICAgICAgICMgRkZtcGVnL0xhdmYpIHF1ZSBlbCByZXByb2R1
:::Y3RvciBkZWwgdXN1YXJpbyBTSSBtdWVzdHJhOgogICAgICAgICAgICAjICAgSUQz
:::djIuNC4wICsgVElUMi9UUEUxL1RBTEIvQVBJQyBlbiBlbmNvZGluZz0xIChVVEYt
:::MTYgY29uCiAgICAgICAgICAgICMgICBCT00pICsgQVBJQyhtaW1lICdpbWFnZS9q
:::cGcnLCB0aXBvIDMgPSBDT1ZFUl9GUk9OVCwgZGVzYwogICAgICAgICAgICAjICAg
:::J2F0dGFjaGVkIHBpY3R1cmUnLCBKUEVHIHJlYWwpLiBFbCBwYXNlIGFudGVyaW9y
:::IGVzY3JpYmlhCiAgICAgICAgICAgICMgICBlbmNvZGluZz0zIChVVEYtOCkgZGVu
:::dHJvIGRlIHVuIHRhZyB2Mi4zOiBmdWVyYSBkZQogICAgICAgICAgICAjICAgZXNw
:::ZWNpZmljYWNpb24sIHkgbG9zIHJlcHJvZHVjdG9yZXMgYmFyYXRvcyBkZXNjYXJ0
:::YWJhbgogICAgICAgICAgICAjICAgbGEgZXRpcXVldGEgZW50ZXJhIChuaSBhcnRp
:::c3RhLCBuaSBhbGJ1bSwgbmkgcG9ydGFkYSkuCiAgICAgICAgICAgIGZyb20gbXV0
:::YWdlbi5pZDMgaW1wb3J0IChBUElDLCBDT01NLCBJRDMsIFRBTEIsIFREUkMsIFRJ
:::VDIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBUTEVOLCBU
:::UEUxLCBUUEUyKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0YWdz
:::ID0gSUQzKHN0cihwKSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::ICAgICAgICAgICAgIHRhZ3MgPSBJRDMoKQogICAgICAgICAgICBpZiB0aXR1bG86
:::CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVuY29k
:::aW5nPTEsIHRleHQ9W3RpdHVsb10pXSkKICAgICAgICAgICAgaWYgYXJ0aXN0YToK
:::ICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUxJywgW1RQRTEoZW5jb2Rp
:::bmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgICAgIHRhZ3Muc2V0
:::YWxsKCdUUEUyJywgW1RQRTIoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkK
:::ICAgICAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAgICAgICB0YWdzLnNldGFs
:::bCgnVEFMQicsIFtUQUxCKGVuY29kaW5nPTEsIHRleHQ9W2FsYnVtXSldKQogICAg
:::ICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdU
:::RFJDJywgW1REUkMoZW5jb2Rpbmc9MSwgdGV4dD1bZmVjaGFdKV0pCiAgICAgICAg
:::ICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAgIGlmIGR1
:::cjoKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB0YWdz
:::LnNldGFsbCgnVExFTicsIFtUTEVOKGVuY29kaW5nPTAsIHRleHQ9WwogICAgICAg
:::ICAgICAgICAgICAgICAgICBzdHIoaW50KGZsb2F0KGR1cikgKiAxMDAwKSldKV0p
:::CiAgICAgICAgICAgICAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6
:::CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBpZiB1cmw6CiAg
:::ICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVuY29kaW5n
:::PTEsIGxhbmc9J2VuZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGRlc2M9JycsIHRleHQ9W3VybF0pXSkKICAgICAgICAgICAgIyBQ
:::b3J0YWRhOiBtaXNtYXMgY29uc3RhbnRlcyBkZWwgYXJjaGl2byBkZSByZWZlcmVu
:::Y2lhLgogICAgICAgICAgICAjIEJ5dGVzOiBgY2FyYXR1bGFgIG8sIHNpIEVtYmVk
:::VGh1bWJuYWlsIHlhIGluY3J1c3RvIGFsZ28sCiAgICAgICAgICAgICMgbG9zIGRh
:::dG9zIGRlbCBBUElDIGV4aXN0ZW50ZTsgc2llbXByZSBhY2FiYW1vcyBlbiBKUEVH
:::LgogICAgICAgICAgICBkYXRvcyA9IGNhcmF0dWxhCiAgICAgICAgICAgIGlmIG5v
:::dCBkYXRvczoKICAgICAgICAgICAgICAgIGFwaWNzID0gdGFncy5nZXRhbGwoJ0FQ
:::SUMnKQogICAgICAgICAgICAgICAgaWYgYXBpY3M6CiAgICAgICAgICAgICAgICAg
:::ICAgZGF0b3MgPSBhcGljc1swXS5kYXRhCiAgICAgICAgICAgIGlmIGRhdG9zIGFu
:::ZCBub3QgX2VzX2pwZyhkYXRvcyk6CiAgICAgICAgICAgICAgICBkYXRvcyA9IF9h
:::X2pwZyhkYXRvcykKICAgICAgICAgICAgaWYgZGF0b3M6CiAgICAgICAgICAgICAg
:::ICB0YWdzLnNldGFsbCgnQVBJQycsIFtBUElDKGVuY29kaW5nPTEsIG1pbWU9J2lt
:::YWdlL2pwZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHR5cGU9MywgZGVzYz0nYXR0YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRhdGE9ZGF0b3MpXSkKICAg
:::ICAgICAgICAgIyB2Mi40ICsgVVRGLTE2OiBsYSBtaXNtYSBjb21iaW5hY2lvbiBk
:::ZWwgYXJjaGl2byBkZQogICAgICAgICAgICAjIHJlZmVyZW5jaWEgKElEM3YyLjQu
:::MCBlc2NyaXRvIHBvciBMYXZmNjAuMy4xMDApLgogICAgICAgICAgICB0YWdzLnNh
:::dmUoc3RyKHApLCB2Ml92ZXJzaW9uPTQpCiAgICAgICAgZWxpZiBleHQgPT0gJy53
:::YXYnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4uaWQzIGltcG9ydCAoQVBJQywg
:::Q09NTSwgVERSQywgVElUMiwgVExFTiwgVFBFMSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIFRQRTIsIFRBTEIpCiAgICAgICAgICAgIGZyb20g
:::bXV0YWdlbi53YXZlIGltcG9ydCBXQVZFCiAgICAgICAgICAgIHcgPSBXQVZFKHN0
:::cihwKSkKICAgICAgICAgICAgaWYgdy50YWdzIGlzIE5vbmU6CiAgICAgICAgICAg
:::ICAgICB3LmFkZF90YWdzKCkKICAgICAgICAgICAgIyBlbmNvZGluZz0xIChVVEYt
:::MTYpLCBtaXNtYSByZWdsYSBxdWUgZW4gTVAzOiBsb3MKICAgICAgICAgICAgIyBy
:::ZXByb2R1Y3RvcmVzIGJhcmF0b3Mgbm8gcGFyc2VhbiBmcmFtZXMgVVRGLTguCiAg
:::ICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIHcudGFncy5zZXRh
:::bGwoJ1RJVDInLCBbVElUMihlbmNvZGluZz0xLCB0ZXh0PVt0aXR1bG9dKV0pCiAg
:::ICAgICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0
:::YWxsKCdUUEUxJywgW1RQRTEoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkK
:::ICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RQRTInLCBbVFBFMihlbmNv
:::ZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAgICBpZiBhbGJ1bToK
:::ICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RBTEInLCBbVEFMQihlbmNv
:::ZGluZz0xLCB0ZXh0PVthbGJ1bV0pXSkKICAgICAgICAgICAgaWYgZmVjaGE6CiAg
:::ICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdURFJDJywgW1REUkMoZW5jb2Rp
:::bmc9MSwgdGV4dD1bZmVjaGFdKV0pCiAgICAgICAgICAgIGR1ciA9IGluZm8uZ2V0
:::KCdkdXJhdGlvbicpCiAgICAgICAgICAgIGlmIGR1cjoKICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdUTEVOJywg
:::W1RMRU4oZW5jb2Rpbmc9MCwgdGV4dD1bCiAgICAgICAgICAgICAgICAgICAgICAg
:::IHN0cihpbnQoZmxvYXQoZHVyKSAqIDEwMDApKV0pXSkKICAgICAgICAgICAgICAg
:::IGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAg
:::ICAgICBwYXNzCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIHcu
:::dGFncy5zZXRhbGwoJ0NPTU0nLCBbQ09NTShlbmNvZGluZz0xLCBsYW5nPSdlbmcn
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRl
:::c2M9JycsIHRleHQ9W3VybF0pXSkKICAgICAgICAgICAgIyB2Mi43OiBjYXJhdHVs
:::YSBlbiBlbCBJRDMgZGVsIFdBViAobWlzbWFzIGNvbnN0YW50ZXMgcXVlCiAgICAg
:::ICAgICAgICMgZWwgTVAzIGRlIHJlZmVyZW5jaWEpLCBwYXJhIGxvcyByZXByb2R1
:::Y3RvcmVzIHF1ZSBsZWVuCiAgICAgICAgICAgICMgZWwgY2h1bmsgJ2lkMyAnIGRl
:::bnRybyBkZWwgUklGRi4KICAgICAgICAgICAgZGF0b3MgPSBjYXJhdHVsYQogICAg
:::ICAgICAgICBpZiBub3QgZGF0b3M6CiAgICAgICAgICAgICAgICBhcGljcyA9IHcu
:::dGFncy5nZXRhbGwoJ0FQSUMnKQogICAgICAgICAgICAgICAgaWYgYXBpY3M6CiAg
:::ICAgICAgICAgICAgICAgICAgZGF0b3MgPSBhcGljc1swXS5kYXRhCiAgICAgICAg
:::ICAgIGlmIGRhdG9zIGFuZCBub3QgX2VzX2pwZyhkYXRvcyk6CiAgICAgICAgICAg
:::ICAgICBkYXRvcyA9IF9hX2pwZyhkYXRvcykKICAgICAgICAgICAgaWYgZGF0b3M6
:::CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMoZW5j
:::b2Rpbmc9MSwgbWltZT0naW1hZ2UvanBnJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICB0eXBlPTMsIGRlc2M9J2F0dGFjaGVkIHBp
:::Y3R1cmUnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGRhdGE9ZGF0b3MpXSkKICAgICAgICAgICAgdy5zYXZlKCkKICAgICAgICBl
:::bGlmIGV4dCA9PSAnLmZsYWMnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4uZmxh
:::YyBpbXBvcnQgRkxBQywgUGljdHVyZQogICAgICAgICAgICBmID0gRkxBQyhzdHIo
:::cCkpCiAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIGZbJ3Rp
:::dGxlJ10gPSBbdGl0dWxvXQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAg
:::ICAgICAgICAgZlsnYXJ0aXN0J10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgICAg
:::IGZbJ2FsYnVtYXJ0aXN0J10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgaWYgYWxi
:::dW06CiAgICAgICAgICAgICAgICBmWydhbGJ1bSddID0gW2FsYnVtXQogICAgICAg
:::ICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIGZbJ2RhdGUnXSA9IFtmZWNo
:::YV0KICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAgZlsnY29tbWVu
:::dCddID0gW3VybF0KICAgICAgICAgICAgaWYgbm90IGYucGljdHVyZXM6CiAgICAg
:::ICAgICAgICAgICBpZiBjYXJhdHVsYToKICAgICAgICAgICAgICAgICAgICBwaWMg
:::PSBQaWN0dXJlKCkKICAgICAgICAgICAgICAgICAgICBwaWMubWltZSwgcGljLnR5
:::cGUsIHBpYy5kZXNjID0gJ2ltYWdlL2pwZWcnLCAzLCAnQ292ZXInCiAgICAgICAg
:::ICAgICAgICAgICAgcGljLmRhdGEgPSBjYXJhdHVsYQogICAgICAgICAgICAgICAg
:::ICAgIGYuYWRkX3BpY3R1cmUocGljKQogICAgICAgICAgICBlbGlmIGFsbChwaS5t
:::aW1lICE9ICdpbWFnZS9qcGVnJyBmb3IgcGkgaW4gZi5waWN0dXJlcyk6CiAgICAg
:::ICAgICAgICAgICBudWV2YSA9IF9hX2pwZyhmLnBpY3R1cmVzWzBdLmRhdGEpIG9y
:::IGNhcmF0dWxhCiAgICAgICAgICAgICAgICBpZiBudWV2YToKICAgICAgICAgICAg
:::ICAgICAgICBmb3IgdmllamEgaW4gbGlzdChmLnBpY3R1cmVzKToKICAgICAgICAg
:::ICAgICAgICAgICAgICAgZi5yZW1vdmVfcGljdHVyZSh2aWVqYSkKICAgICAgICAg
:::ICAgICAgICAgICBwaWMgPSBQaWN0dXJlKCkKICAgICAgICAgICAgICAgICAgICBw
:::aWMubWltZSwgcGljLnR5cGUsIHBpYy5kZXNjID0gJ2ltYWdlL2pwZWcnLCAzLCAn
:::Q292ZXInCiAgICAgICAgICAgICAgICAgICAgcGljLmRhdGEgPSBudWV2YQogICAg
:::ICAgICAgICAgICAgICAgIGYuYWRkX3BpY3R1cmUocGljKQogICAgICAgICAgICBm
:::LnNhdmUoKQogICAgICAgIGVsaWYgZXh0ID09ICcud21hJzoKICAgICAgICAgICAg
:::ZnJvbSBtdXRhZ2VuLmFzZiBpbXBvcnQgQVNGLCBBU0ZCeXRlQXJyYXlBdHRyaWJ1
:::dGUKICAgICAgICAgICAgYSA9IEFTRihzdHIocCkpCiAgICAgICAgICAgIGlmIHRp
:::dHVsbzoKICAgICAgICAgICAgICAgIGFbJ1RpdGxlJ10gPSBbdGl0dWxvXQogICAg
:::ICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICAgICAgYVsnQXV0aG9yJ10g
:::PSBbYXJ0aXN0YV0KICAgICAgICAgICAgICAgIGFbJ1dNL0FsYnVtQXJ0aXN0J10g
:::PSBbYXJ0aXN0YV0KICAgICAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAgICAg
:::ICBhWydXTS9BbGJ1bVRpdGxlJ10gPSBbYWxidW1dCiAgICAgICAgICAgIGlmIGZl
:::Y2hhOgogICAgICAgICAgICAgICAgYVsnV00vWWVhciddID0gW2ZlY2hhXQogICAg
:::ICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICBhWydEZXNjcmlwdGlvbidd
:::ID0gW3VybF0KICAgICAgICAgICAgICAgIGFbJ1dNL0F1dGhvclVSTCddID0gW3Vy
:::bF0KICAgICAgICAgICAgaWYgY2FyYXR1bGE6CiAgICAgICAgICAgICAgICBhWydX
:::TS9QaWN0dXJlJ10gPSBbQVNGQnl0ZUFycmF5QXR0cmlidXRlKAogICAgICAgICAg
:::ICAgICAgICAgIF93bV9waWN0dXJlKGNhcmF0dWxhLCB0aXR1bG8gb3IgJ0NvdmVy
:::JykpXQogICAgICAgICAgICBhLnNhdmUoKQogICAgICAgIGVsc2U6CiAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgIGlmIGxvZzoKICAgICAgICAgICAgZXh0cmEgPSAn
:::IMK3IGNhcsOhdHVsYSBKUEVHJyBpZiBjYXJhdHVsYSBlbHNlICcnCiAgICAgICAg
:::ICAgIGxvZygnRXRpcXVldGFzIGVzY3JpdGFzOiBhcnRpc3RhIMKrJXPCuyDCtyDD
:::oWxidW0gwqslc8K7JXMnCiAgICAgICAgICAgICAgICAlIChhcnRpc3RhIG9yICfi
:::gJQnLCBhbGJ1bSBvciAn4oCUJywgZXh0cmEpLCAnZ3JpcycpCiAgICBleGNlcHQg
:::RXhjZXB0aW9uIGFzIGU6CiAgICAgICAgIyBsYXMgZXRpcXVldGFzIG5vIHNvbiBj
:::cml0aWNhczogbnVuY2EgZGViZW4gcm9tcGVyIGxhIGRlc2NhcmdhCiAgICAgICAg
:::aWYgbG9nOgogICAgICAgICAgICBsb2coJ05vIHNlIHB1ZGllcm9uIGVzY3JpYmly
:::IHRvZGFzIGxhcyBldGlxdWV0YXM6ICVzJyAlIGUsCiAgICAgICAgICAgICAgICAn
:::YXZpc28nKQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBkZXNjYXJnYXMKZGVmIGRlc2Nh
:::cmdhcl9hdWRpbyh1cmwsIG5vbWJyZV9mbXQsIGNhbGlkYWQsIGRlc3Rpbm8sIGVt
:::YmViZXIsIGNvbGEpOgogICAgIiIiQUFDICgubTRhKSAvIE1QMyAvIEZMQUMgLyBX
:::QVYgdsOtYSBwb3N0cHJvY2VzYWRvcmVzIGRlIHl0LWRscC4KICAgIAogICAgdjIu
:::MTc6IFNlbGVjY2nDs24gZXN0cmljdGEgZGUgY2FsaWRhZC4gU2UgaW50ZW50YSBk
:::ZXNjYXJnYXIgY29uIGVsIGJpdHJhdGUKICAgIGV4YWN0byBwZWRpZG8gKGJlc3Rh
:::dWRpb1thYnI+PVhdKSwgY29uIGZhbGxiYWNrIHByb2dyZXNpdm8gc2kgbm8gZXN0
:::w6EKICAgIGRpc3BvbmlibGUsIHkgdmVyaWZpY2FjacOzbiBmaW5hbCBjb24gZmZw
:::cm9iZSBwYXJhIGdhcmFudGl6YXIgbGEgY2FsaWRhZC4KICAgIAogICAgeXQtZGxw
:::IFNPTE8gYmFqYSwgY29udmllcnRlIHkgZXNjcmliZSBsb3MgbWV0YWRhdG9zIGRl
:::IHRleHRvCiAgICAoRkZtcGVnTWV0YWRhdGEpLiBMYSBjYXLDoXR1bGEgTk8gbGEg
:::aW5jcnVzdGEgRW1iZWRUaHVtYm5haWw6IGRlc2RlCiAgICB2Mi43IGxhIGVzY3Jp
:::YmUgYXBsaWNhcl90YWdzIGNvbiBtdXRhZ2VuIChjb3ZyIGVuIG00YSwgQVBJQyBl
:::bgogICAgbXAzL3dhdiwgUGljdHVyZSBlbiBmbGFjKSwgc2llbXByZSBlbiBKUEVH
:::IHkgY29uIGxhIGVzdHJ1Y3R1cmEKICAgIGV4YWN0YSBxdWUgbGVlbiBsb3MgcmVw
:::cm9kdWN0b3Jlcy4gQXPDrSBlbCByZXN1bHRhZG8gbm8gZGVwZW5kZSBkZQogICAg
:::bG9zIG3DqXRvZG9zIGludGVybm9zIGRlIEVtYmVkVGh1bWJuYWlsLCBxdWUgY2Ft
:::YmlhbiBlbnRyZQogICAgdmVyc2lvbmVzIGRlIHl0LWRscCAoYW50ZXMgY29udmVy
:::dMOtYSBsYSBwb3J0YWRhIGEgUE5HLCB5IHN1CiAgICBtw6l0b2RvIGZmbXBlZyBh
:::ZGp1bnRhIGxhIGltYWdlbiBjb21vIHN0cmVhbSBkZSB2w61kZW8pLiIiIgogICAg
:::ZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBt
:::LCB0KSkKCiAgICBmbXQgPSBGT1JNQVRPU1tub21icmVfZm10XQogICAgY2FycGV0
:::YSA9IGRlc3Rpbm8gICAgICAgICAgIyB2Mi4zOiBzaW4gc3ViY2FycGV0YXMgcG9y
:::IGZvcm1hdG8KICAgIGNhcnBldGEubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9v
:::az1UcnVlKQogICAgY29kZWMgPSBmbXRbJ2V4dCddCiAgICBjb25fcG9ydGFkYSA9
:::IGVtYmViZXIgYW5kIG5vbWJyZV9mbXQgaW4gKCdBQUMnLCAnTVAzJywgJ0ZMQUMn
:::LCAnV0FWJykKICAgIGNvbl90YWdzID0gZW1iZWJlcgogICAgCiAgICAjIFBhcnNl
:::YXIgY2FsaWRhZCAoZWo6ICIxMjhrIiAtPiAxMjgpCiAgICBjYWxpZGFkX2ticHMg
:::PSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkpIGlmIGNh
:::bGlkYWQgYW5kIGNhbGlkYWQgIT0gJzAnIGVsc2UgMAogICAgCiAgICAjIFBhcmEg
:::Zm9ybWF0b3Mgc2luIHDDqXJkaWRhLCB1c2FyIHNlbGVjdG9yIHNpbXBsZQogICAg
:::aWYgbm9tYnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FWJykgb3IgY2FsaWRhZF9rYnBz
:::ID09IDA6CiAgICAgICAgIyBTaW4gcMOpcmRpZGE6IHNlbGVjdG9yIHNpbXBsZSwg
:::bm8gaGF5IHJlaW50ZW50b3MgZGUgY2FsaWRhZAogICAgICAgIG1heF9pbnRlbnRv
:::cyA9IDEKICAgIGVsc2U6CiAgICAgICAgbWF4X2ludGVudG9zID0gMwogICAgCiAg
:::ICBwcHMgPSBbXQogICAgaWYgY29uX3BvcnRhZGE6CiAgICAgICAgcHBzLmFwcGVu
:::ZCh7J2tleSc6ICdGRm1wZWdUaHVtYm5haWxzQ29udmVydG9yJywgJ2Zvcm1hdCc6
:::ICdqcGcnLAogICAgICAgICAgICAgICAgICAgICd3aGVuJzogJ2JlZm9yZV9kbCd9
:::KQogICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdFeHRyYWN0QXVkaW8nLCAn
:::cHJlZmVycmVkY29kZWMnOiBjb2RlYywKICAgICAgICAgICAgICAgICdwcmVmZXJy
:::ZWRxdWFsaXR5JzogY2FsaWRhZCBvciAnMCd9KQogICAgaWYgY29uX3RhZ3M6CiAg
:::ICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdNZXRhZGF0YScsICdhZGRf
:::bWV0YWRhdGEnOiBUcnVlfSkKICAgICMgdjIuNzogU0lOIEVtYmVkVGh1bWJuYWls
:::LiBMYSBtaW5pYXR1cmEgKGRlamFkYSBlbiAuanBnIGp1bnRvIGFsCiAgICAjIGFy
:::Y2hpdm8gcG9yIHdyaXRldGh1bWJuYWlsICsgQ29udmVydG9yKSBsYSBpbmNydXN0
:::YSBhcGxpY2FyX3RhZ3MKICAgICMgY29uIG11dGFnZW46IGVzdHJ1Y3R1cmEgZ2Fy
:::YW50aXphZGEgZW4gdG9kb3MgbG9zIGZvcm1hdG9zIHkgc2luCiAgICAjIGRlcGVu
:::ZGVyIGRlIGxvcyBtw6l0b2RvcyBpbnRlcm5vcyBkZSB5dC1kbHAuCiAgICAKICAg
:::ICMgSW50ZW50YXIgZGVzY2FyZ2EgY29uIHNlbGVjY2nDs24gZXN0cmljdGEKICAg
:::IGZvciBpbnRlbnRvIGluIHJhbmdlKG1heF9pbnRlbnRvcyk6CiAgICAgICAgIyBT
:::ZWxlY3RvciBwcm9ncmVzaXZvIHNlZ8O6biBlbCBpbnRlbnRvIChzb2xvIHBhcmEg
:::Zm9ybWF0b3MgY29uIGJpdHJhdGUpCiAgICAgICAgaWYgbm9tYnJlX2ZtdCBpbiAo
:::J0ZMQUMnLCAnV0FWJykgb3IgY2FsaWRhZF9rYnBzID09IDA6CiAgICAgICAgICAg
:::IHNlbGVjdG9yID0gJ2Jlc3RhdWRpby9iZXN0JwogICAgICAgIGVsc2U6CiAgICAg
:::ICAgICAgIHNlbGVjdG9yID0gX3NlbGVjdG9yX2Zvcm1hdG9fZXN0cmljdG8obm9t
:::YnJlX2ZtdCwgY2FsaWRhZF9rYnBzLCBlc193bWE9RmFsc2UsIGludGVudG89aW50
:::ZW50bykKICAgICAgICAKICAgICAgICBvID0gb3B0c19iYXNlKGNhcnBldGEsIGNv
:::bGEpCiAgICAgICAgb1snZm9ybWF0J10gPSBzZWxlY3RvcgogICAgICAgIG9bJ3Bv
:::c3Rwcm9jZXNzb3JzJ10gPSBwcHMKICAgICAgICBvWyd3cml0ZXRodW1ibmFpbCdd
:::ID0gY29uX3BvcnRhZGEKICAgICAgICAKICAgICAgICBpZiBpbnRlbnRvID4gMDoK
:::ICAgICAgICAgICAgbG9nKGYn4oa7IFJlaW50ZW50YW5kbyBkZXNjYXJnYSAoaW50
:::ZW50byB7aW50ZW50byArIDF9L3ttYXhfaW50ZW50b3N9KS4uLicsICdhdmlzbycp
:::CiAgICAgICAgdHJ5OgogICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwo
:::bykgYXMgeWRsOgogICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2lu
:::Zm8odXJsLCBkb3dubG9hZD1UcnVlKQogICAgICAgICAgICBhcmNoaXZvID0gYXJj
:::aGl2b19maW5hbChpbmZvLCBjYXJwZXRhLCBjb2RlYykKICAgICAgICAgICAgY2Fy
:::YXR1bGEgPSBfbWluaWF0dXJhX2J5dGVzKGNhcnBldGEsIGFyY2hpdm8pCiAgICAg
:::ICAgICAgIGlmIGFyY2hpdm8gYW5kIGNvbl9wb3J0YWRhOgogICAgICAgICAgICAg
:::ICAgbGltcGlhcl9taW5pYXR1cmFzKGNhcnBldGEsIGFyY2hpdm8pCiAgICAgICAg
:::ICAgIGlmIGFyY2hpdm86CiAgICAgICAgICAgICAgICBhcGxpY2FyX3RhZ3MoaW5m
:::bywgYXJjaGl2bywgbG9nLCBjYXJhdHVsYSkKICAgICAgICAgICAgCiAgICAgICAg
:::ICAgICMgVmVyaWZpY2FyIGNhbGlkYWQgcmVhbCBzaSBlcyBmb3JtYXRvIGNvbiBi
:::aXRyYXRlCiAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIG5vbWJyZV9mbXQgaW4g
:::KCdBQUMnLCAnTVAzJykgYW5kIGNhbGlkYWRfa2JwcyA+IDA6CiAgICAgICAgICAg
:::ICAgICBvaywgYml0cmF0ZV9yZWFsID0gX3ZlcmlmaWNhcl9jYWxpZGFkX2Rlc2Nh
:::cmdhZGEoYXJjaGl2bywgY2FsaWRhZF9rYnBzLCBjb2xhKQogICAgICAgICAgICAg
:::ICAgaWYgb2s6CiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyUIENhbGlkYWQg
:::dmVyaWZpY2FkYToge2JpdHJhdGVfcmVhbH0ga2JwcyAocGVkaWRvOiB7Y2FsaWRh
:::ZF9rYnBzfWspJywgJ29rJykKICAgICAgICAgICAgICAgICAgICByZXR1cm4gaW5m
:::bywgYXJjaGl2bwogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::ICAgICBsb2coZifimqAgQ2FsaWRhZCBpbmZlcmlvcjoge2JpdHJhdGVfcmVhbH0g
:::a2JwcyB2cyB7Y2FsaWRhZF9rYnBzfWsgcGVkaWRvcycsICdhdmlzbycpCiAgICAg
:::ICAgICAgICAgICAgICAgIyBFbGltaW5hciBhcmNoaXZvIGRlIGJhamEgY2FsaWRh
:::ZCBwYXJhIHJlaW50ZW50YXIKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGlmIGFyY2hpdm8uZXhpc3RzKCk6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBhcmNoaXZvLnVubGluaygpCiAgICAgICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlICAjIFJlaW50ZW50
:::YXIgY29uIHNlbGVjdG9yIG3DoXMgcGVybWlzaXZvCiAgICAgICAgICAgIGVsc2U6
:::CiAgICAgICAgICAgICAgICByZXR1cm4gaW5mbywgYXJjaGl2bwogICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9f
:::Ym90KHN0cihlKSkgb3IgX2VzX3Jlc3RyaWNjaW9uX2VkYWQoc3RyKGUpKToKICAg
:::ICAgICAgICAgICAgIHJhaXNlICAjIEVzdG9zIGVycm9yZXMgbG9zIG1hbmVqYSBs
:::YSBlc2NhbGVyYSBzdXBlcmlvcgogICAgICAgICAgICBpZiBpbnRlbnRvID09IG1h
:::eF9pbnRlbnRvcyAtIDE6CiAgICAgICAgICAgICAgICByYWlzZQogICAgICAgICAg
:::ICBsb2coZidJbnRlbnRvIHtpbnRlbnRvICsgMX0gZmFsbMOzOiB7c3RyKGUpWzox
:::MDBdfScsICdhdmlzbycpCiAgICAKICAgICMgU2kgbGxlZ2Ftb3MgYXF1w60sIGZh
:::bGzDsyB0cmFzIHRvZG9zIGxvcyBpbnRlbnRvcwogICAgcmFpc2UgUnVudGltZUVy
:::cm9yKGYnTm8gc2UgcHVkbyBjb25zZWd1aXIgbGEgY2FsaWRhZCB7Y2FsaWRhZF9r
:::YnBzfWsgdHJhcyB7bWF4X2ludGVudG9zfSBpbnRlbnRvcycpCgoKZGVmIGRlc2Nh
:::cmdhcl93bWEodXJsLCBjYWxpZGFkLCBkZXN0aW5vLCBlbWJlYmVyLCBjb2xhKToK
:::ICAgICIiIldNQSA5Ni8xMjgga2JwczogeXQtZGxwIG5vIHNvcG9ydGEgd21hLCBh
:::c8OtIHF1ZSBzZSBiYWphIGEgV0FWIChjb24KICAgIGV0aXF1ZXRhcykgeSBsdWVn
:::byBGRm1wZWcgcmVjb2RpZmljYSBhIHdtYXYyIGRlbnRybyBkZWwgLndtYSBmaW5h
:::bC4KICAgIExhIGNhcsOhdHVsYSAoV00vUGljdHVyZSwgZW4gSlBFRykgeSBsYSBV
:::UkwgKFdNL0F1dGhvclVSTCkgc2UKICAgIGluY3J1c3RhbiBjb24gbXV0YWdlbiwg
:::Y29tbyBlbiBlbCBzY3JpcHQgYW50aWd1by4KICAgIAogICAgdjIuMTc6IFNlbGVj
:::Y2nDs24gZXN0cmljdGEgZGUgY2FsaWRhZCBlbiBsYSBkZXNjYXJnYSBpbmljaWFs
:::IChXQVYpCiAgICB5IHZlcmlmaWNhY2nDs24gZGVsIFdNQSBmaW5hbC4iIiIKICAg
:::IGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywg
:::bSwgdCkpCgogICAgY2FycGV0YSA9IGRlc3Rpbm8gICAgICAgICAgIyB2Mi4zOiBz
:::aW4gc3ViY2FycGV0YXMgcG9yIGZvcm1hdG8KICAgIHRtcCA9IGNhcnBldGEgLyAn
:::X3RtcCcKICAgIHNodXRpbC5ybXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUp
:::CiAgICB0bXAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAg
:::CiAgICAjIFBhcnNlYXIgY2FsaWRhZCAoZWo6ICIxMjhrIiAtPiAxMjgpCiAgICBj
:::YWxpZGFkX2ticHMgPSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxp
:::ZGFkKSkpIGlmIGNhbGlkYWQgZWxzZSAwCiAgICAKICAgIHBwcyA9IFt7J2tleSc6
:::ICdGRm1wZWdFeHRyYWN0QXVkaW8nLCAncHJlZmVycmVkY29kZWMnOiAnd2F2JywK
:::ICAgICAgICAgICAgJ3ByZWZlcnJlZHF1YWxpdHknOiAnMCd9XQogICAgaWYgZW1i
:::ZWJlcjoKICAgICAgICBwcHMuaW5zZXJ0KDAsIHsna2V5JzogJ0ZGbXBlZ1RodW1i
:::bmFpbHNDb252ZXJ0b3InLAogICAgICAgICAgICAgICAgICAgICAgICdmb3JtYXQn
:::OiAnanBnJywgJ3doZW4nOiAnYmVmb3JlX2RsJ30pCiAgICAgICAgcHBzLmFwcGVu
:::ZCh7J2tleSc6ICdGRm1wZWdNZXRhZGF0YScsICdhZGRfbWV0YWRhdGEnOiBUcnVl
:::fSkKICAgIAogICAgIyBJbnRlbnRhciBkZXNjYXJnYSBjb24gc2VsZWNjacOzbiBl
:::c3RyaWN0YSAobcOheCAzIGludGVudG9zKQogICAgbWF4X2ludGVudG9zID0gMyBp
:::ZiBjYWxpZGFkX2ticHMgPiAwIGVsc2UgMQogICAgaW5mbyA9IE5vbmUKICAgIHdh
:::diA9IE5vbmUKICAgIGZvciBpbnRlbnRvIGluIHJhbmdlKG1heF9pbnRlbnRvcyk6
:::CiAgICAgICAgIyBTZWxlY3RvciBwcm9ncmVzaXZvIHNlZ8O6biBlbCBpbnRlbnRv
:::IChwYXJhIFdBViBpbmljaWFsKQogICAgICAgIHNlbGVjdG9yID0gX3NlbGVjdG9y
:::X2Zvcm1hdG9fZXN0cmljdG8oJ1dNQScsIGNhbGlkYWRfa2JwcywgZXNfd21hPVRy
:::dWUsIGludGVudG89aW50ZW50bykKICAgICAgICAKICAgICAgICBvID0gb3B0c19i
:::YXNlKHRtcCwgY29sYSkKICAgICAgICBvWydmb3JtYXQnXSA9IHNlbGVjdG9yCiAg
:::ICAgICAgb1sncG9zdHByb2Nlc3NvcnMnXSA9IHBwcwogICAgICAgIG9bJ3dyaXRl
:::dGh1bWJuYWlsJ10gPSBlbWJlYmVyCiAgICAgICAgCiAgICAgICAgaWYgaW50ZW50
:::byA+IDA6CiAgICAgICAgICAgIGxvZyhmJ+KGuyBSZWludGVudGFuZG8gZGVzY2Fy
:::Z2EgV0FWIChpbnRlbnRvIHtpbnRlbnRvICsgMX0ve21heF9pbnRlbnRvc30pLi4u
:::JywgJ2F2aXNvJykKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggWVRfRExQ
:::LllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICBpbmZvID0geWRs
:::LmV4dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPVRydWUpCiAgICAgICAgICAgIHdh
:::diA9IGFyY2hpdm9fZmluYWwoaW5mbywgdG1wLCAnd2F2JykKICAgICAgICAgICAg
:::aWYgd2F2OgogICAgICAgICAgICAgICAgYnJlYWsKICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uIGFzIGU6CiAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIo
:::ZSkpIG9yIF9lc19yZXN0cmljY2lvbl9lZGFkKHN0cihlKSk6CiAgICAgICAgICAg
:::ICAgICByYWlzZQogICAgICAgICAgICBpZiBpbnRlbnRvID09IG1heF9pbnRlbnRv
:::cyAtIDE6CiAgICAgICAgICAgICAgICByYWlzZQogICAgICAgICAgICBsb2coZidJ
:::bnRlbnRvIHtpbnRlbnRvICsgMX0gZmFsbMOzOiB7c3RyKGUpWzoxMDBdfScsICdh
:::dmlzbycpCiAgICAKICAgIGlmIG5vdCB3YXY6CiAgICAgICAgcmFpc2UgUnVudGlt
:::ZUVycm9yKCdObyBzZSBlbmNvbnRyw7MgZWwgV0FWIGludGVybWVkaW8uJykKICAg
:::IAogICAgbWV0YSA9IFtdCiAgICBpZiBlbWJlYmVyOgogICAgICAgIGFydGlzdGEg
:::PSAoaW5mby5nZXQoJ2FydGlzdCcpIG9yIGluZm8uZ2V0KCd1cGxvYWRlcicpCiAg
:::ICAgICAgICAgICAgICAgICBvciBpbmZvLmdldCgnY2hhbm5lbCcpIG9yICcnKQog
:::ICAgICAgIGlmIGluZm8uZ2V0KCd0aXRsZScpOgogICAgICAgICAgICBtZXRhICs9
:::IFsnLW1ldGFkYXRhJywgJ3RpdGxlPScgKyBzdHIoaW5mb1sndGl0bGUnXSldCiAg
:::ICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0
:::YScsICdhcnRpc3Q9JyArIHN0cihhcnRpc3RhKV0KICAgIHdtYSA9IGNhcnBldGEg
:::LyAobGltcGlhcl9ub21icmUoaW5mby5nZXQoJ3RpdGxlJykgb3IgJ2F1ZGlvJykg
:::KyAnLndtYScpCiAgICBjbWQgPSBbc3RyKEZGTVBFRyksICcteScsICctaScsIHN0
:::cih3YXYpLCAnLXZuJywKICAgICAgICAgICAnLWM6YScsICd3bWF2MicsICctYjph
:::JywgZid7Y2FsaWRhZH1rJ10gKyBtZXRhICsgW3N0cih3bWEpXQogICAgb2sgPSBj
:::b252ZXJ0aXJfZmZtcGVnKAogICAgICAgIGNtZCwgZidDb252aXJ0aWVuZG8gYSBX
:::TUEgKHdtYXYyIMK3IHtjYWxpZGFkfSBrYnBzKScsIGNvbGEpCiAgICBpZiBub3Qg
:::b2s6CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9yKCdGRm1wZWcgbm8gcHVkbyBj
:::cmVhciBlbCBhcmNoaXZvIFdNQS4nKQogICAgCiAgICAjIFZlcmlmaWNhciBjYWxp
:::ZGFkIGRlbCBXTUEgZmluYWwKICAgIGlmIGNhbGlkYWRfa2JwcyA+IDA6CiAgICAg
:::ICAgb2tfY2FsaWRhZCwgYml0cmF0ZV9yZWFsID0gX3ZlcmlmaWNhcl9jYWxpZGFk
:::X2Rlc2NhcmdhZGEod21hLCBjYWxpZGFkX2ticHMsIGNvbGEpCiAgICAgICAgaWYg
:::b2tfY2FsaWRhZDoKICAgICAgICAgICAgbG9nKGYn4pyUIENhbGlkYWQgV01BIHZl
:::cmlmaWNhZGE6IHtiaXRyYXRlX3JlYWx9IGticHMgKHBlZGlkbzoge2NhbGlkYWRf
:::a2Jwc31rKScsICdvaycpCiAgICAgICAgZWxzZToKICAgICAgICAgICAgbG9nKGYn
:::4pqgIENhbGlkYWQgV01BIGluZmVyaW9yOiB7Yml0cmF0ZV9yZWFsfSBrYnBzIHZz
:::IHtjYWxpZGFkX2ticHN9ayBwZWRpZG9zJywgJ2F2aXNvJykKICAgIAogICAgY2Fy
:::YXR1bGEgPSBOb25lCiAgICBpZiBlbWJlYmVyOgogICAgICAgIGpwZ3MgPSBzb3J0
:::ZWQodG1wLmdsb2IoJyouanBnJyksCiAgICAgICAgICAgICAgICAgICAgICBrZXk9
:::bGFtYmRhIHE6IHEuc3RhdCgpLnN0X210aW1lLCByZXZlcnNlPVRydWUpCiAgICAg
:::ICAgaWYganBnczoKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgY2Fy
:::YXR1bGEgPSBqcGdzWzBdLnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgICAgIGNhcmF0dWxhID0gTm9uZQogICAgYXBs
:::aWNhcl90YWdzKGluZm8sIHdtYSwgbG9nLCBjYXJhdHVsYSkKICAgIHNodXRpbC5y
:::bXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICByZXR1cm4gaW5mbywg
:::d21hCgoKZGVmIG1ldGFfcmlmZl9pbmZvKGluZm8pOgogICAgIiIidjIuNzogYXJn
:::dW1lbnRvcyAtbWV0YWRhdGEgcGFyYSBsb3MgdGFncyBSSUZGIElORk8gZGVsIEFW
:::SS4KCiAgICBGRm1wZWcgbG9zIG1hcGVhIGEgSU5BTSAodGl0dWxvKSwgSUFSVCAo
:::YXJ0aXN0YSksIElQUkQgKGFsYnVtKSwKICAgIElDUkQgKGZlY2hhKSBlIElDTVQg
:::KGNvbWVudGFyaW8pIGRlbnRybyBkZWwgY2h1bmsgTElTVC9JTkZPIGRlbAogICAg
:::UklGRiwgcXVlIGVzIGRvbmRlIGxvcyByZXByb2R1Y3RvcmVzIGJ1c2NhbiBsb3Mg
:::ZGF0b3MgZGUgdW4gQVZJLiIiIgogICAgdGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0
:::cmFjaycpIG9yIGluZm8uZ2V0KCd0aXRsZScpIG9yICcnKS5zdHJpcCgpCiAgICBh
:::cnRpc3RhID0gX2FydGlzdGFfbGltcGlvKGluZm8pCiAgICBhbGJ1bSA9IF9hbGJ1
:::bV9kZShpbmZvKQogICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3JlbGVhc2VfeWVh
:::cicpIG9yICcnKQogICAgaWYgbm90IGZlY2hhOgogICAgICAgIGZlY2hhID0gc3Ry
:::KGluZm8uZ2V0KCd1cGxvYWRfZGF0ZScpIG9yICcnKVs6NF0KICAgIHVybCA9IHN0
:::cihpbmZvLmdldCgnd2VicGFnZV91cmwnKSBvciAnJykuc3RyaXAoKQogICAgbWV0
:::YSA9IFtdCiAgICBpZiB0aXR1bG86CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0
:::YScsICd0aXRsZT0nICsgdGl0dWxvXQogICAgaWYgYXJ0aXN0YToKICAgICAgICBt
:::ZXRhICs9IFsnLW1ldGFkYXRhJywgJ2FydGlzdD0nICsgYXJ0aXN0YV0KICAgIGlm
:::IGFsYnVtOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnYWxidW09JyAr
:::IGFsYnVtXQogICAgaWYgZmVjaGE6CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0
:::YScsICdkYXRlPScgKyBmZWNoYV0KICAgIGlmIHVybDoKICAgICAgICBtZXRhICs9
:::IFsnLW1ldGFkYXRhJywgJ2NvbW1lbnQ9JyArIHVybF0KICAgIHJldHVybiBtZXRh
:::CgoKIyBQYXLDoW1ldHJvcyBvZmljaWFsZXMgZGVsIHJlcG8gZmRkNHMvcG9ydGFi
:::bGVfbXAzX3BsYXllcl92aWRlb19jb252ZXJ0ZXJfdG9vbHMKIyAodmlkZW8yc2hl
:::bmp1MTguc2gpOiBNSlBFRyAxNiBmcHMgKyBQQ00gMjIwNTAgSHosIHJvdGFkb3Mg
:::cGFyYSBsYSBwYW50YWxsYQojIHZlcnRpY2FsIGRlIDEyOHgxNjAgZGVsIHJlcHJv
:::ZHVjdG9yIHNoZWlqdSBkZSAxLjggcHVsZ2FkYXMuClZGX1NIRUlKVSA9ICdzY2Fs
:::ZT0tMjoxMjgsIGNyb3A9MTYwOjEyOCwgdHJhbnNwb3NlPTIsIHZmbGlwJwojIFZh
:::cmlhbnRlIGEgcHJ1ZWJhIGRlIGJhbGFzIHBhcmEgdmlkZW9zIGN1YWRyYWRvcy92
:::ZXJ0aWNhbGVzIChTaG9ydHMpLAojIGRvbmRlIGVsIHJlY29ydGUgMTYwOjEyOCBv
:::cmlnaW5hbCBzZXLDrWEgaW1wb3NpYmxlOgpWRl9TRUdVUk8gPSAoJ3NjYWxlPTE2
:::MDoxMjg6Zm9yY2Vfb3JpZ2luYWxfYXNwZWN0X3JhdGlvPWRlY3JlYXNlLCcKICAg
:::ICAgICAgICAgICdwYWQ9MTYwOjEyODoob3ctaXcpLzI6KG9oLWloKS8yLHRyYW5z
:::cG9zZT0yLHZmbGlwJykKCgpkZWYgZGVzY2FyZ2FyX2F2aSh1cmwsIGRlc3Rpbm8s
:::IGNvbGEpOgogICAgIiIiVmlkZW8gQVZJIHBhcmEgZWwgcmVwcm9kdWN0b3Igc2hl
:::aWp1IDEuOCIgMTI4eDE2MC4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgog
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgY2FycGV0YSA9IGRl
:::c3Rpbm8gICAgICAgICAgIyB2Mi4zOiBzaW4gc3ViY2FycGV0YXMgcG9yIGZvcm1h
:::dG8KICAgIHRtcCA9IGNhcnBldGEgLyAnX3RtcCcKICAgIHNodXRpbC5ybXRyZWUo
:::dG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICB0bXAubWtkaXIocGFyZW50cz1U
:::cnVlLCBleGlzdF9vaz1UcnVlKQogICAgbyA9IG9wdHNfYmFzZSh0bXAsIGNvbGEp
:::CiAgICAjIFBhcmEgdW5hIHBhbnRhbGxhIGRlIDEyOHgxNjAgYmFzdGEgY29uIDQ4
:::MHA6IGFob3JyYSBtdWNoYSBkZXNjYXJnYS4KICAgIG9bJ2Zvcm1hdCddID0gKCdi
:::ZXN0W2hlaWdodDw9NDgwXVtleHQ9bXA0XS9iZXN0W2hlaWdodDw9NDgwXS8nCiAg
:::ICAgICAgICAgICAgICAgICAnYnYqW2hlaWdodDw9NDgwXStiYS9iJykKICAgIG9b
:::J21lcmdlX291dHB1dF9mb3JtYXQnXSA9ICdtcDQnCiAgICB3aXRoIFlUX0RMUC5Z
:::b3V0dWJlREwobykgYXMgeWRsOgogICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9p
:::bmZvKHVybCwgZG93bmxvYWQ9VHJ1ZSkKICAgIG9yaWdlbiA9IGFyY2hpdm9fZmlu
:::YWwoaW5mbywgdG1wLCAnbXA0JykKICAgIGlmIG5vdCBvcmlnZW46CiAgICAgICAg
:::b3JpZ2VuID0gKGFyY2hpdm9fZmluYWwoaW5mbywgdG1wLCAnbWt2JykKICAgICAg
:::ICAgICAgICAgICAgb3IgYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICd3ZWJtJykp
:::CiAgICBpZiBub3Qgb3JpZ2VuOgogICAgICAgIHJhaXNlIFJ1bnRpbWVFcnJvcign
:::Tm8gc2UgZW5jb250csOzIGVsIHZpZGVvIGRlc2NhcmdhZG8uJykKICAgIGF2aSA9
:::IGNhcnBldGEgLyAobGltcGlhcl9ub21icmUoaW5mby5nZXQoJ3RpdGxlJykgb3Ig
:::J3ZpZGVvJykgKyAnLmF2aScpCiAgICAjIHYyLjc6IGV0aXF1ZXRhcyBSSUZGIElO
:::Rk8gZGVudHJvIGRlbCBBVkkgKHZlciBtZXRhX3JpZmZfaW5mbykKICAgICMgcGFy
:::YSBxdWUgZWwgdmlkZW8gdGFtYmllbiBtdWVzdHJlIHRpdHVsbyB5IGFydGlzdGEg
:::ZG9uZGUgZWwKICAgICMgcmVwcm9kdWN0b3Igc2VwYSBsZWVybGFzLgogICAgbWV0
:::YSA9IG1ldGFfcmlmZl9pbmZvKGluZm8pCiAgICBiYXNlID0gW3N0cihGRk1QRUcp
:::LCAnLXknLCAnLWknLCBzdHIob3JpZ2VuKSwgJy1yJywgJzE2JywKICAgICAgICAg
:::ICAgJy1hY29kZWMnLCAncGNtX3MxNmxlJywgJy1hYycsICcyJywgJy1hcicsICcy
:::MjA1MCcsCiAgICAgICAgICAgICctcGl4X2ZtdCcsICd5dXZqNDIwcCcsICctYzp2
:::JywgJ21qcGVnJywgJy1xOnYnLCAnMiddICsgbWV0YQogICAgb2sgPSBjb252ZXJ0
:::aXJfZmZtcGVnKGJhc2UgKyBbJy12ZicsIFZGX1NIRUlKVSwgc3RyKGF2aSldLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdDb252aXJ0aWVuZG8gYSBBVkkgMTI4
:::eDE2MCAoc2hlaWp1IDEuOCIpJywgY29sYSkKICAgIGlmIG5vdCBvazoKICAgICAg
:::ICBsb2coJ1ZpZGVvIGNvbiBwcm9wb3JjacOzbiBubyBlc3TDoW5kYXI7ICcKICAg
:::ICAgICAgICAgJ3JlaW50ZW50YW5kbyBlbiBtb2RvIGNvbXBhdGlibGUuLi4nLCAn
:::YXZpc28nKQogICAgICAgIG9rID0gY29udmVydGlyX2ZmbXBlZyhiYXNlICsgWyct
:::dmYnLCBWRl9TRUdVUk8sIHN0cihhdmkpXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ1JlY29udmlydGllbmRvIGEgQVZJIDEyOHgxNjAnLCBjb2xhKQog
:::ICAgaWYgbm90IG9rOgogICAgICAgIHJhaXNlIFJ1bnRpbWVFcnJvcignRkZtcGVn
:::IG5vIHB1ZG8gY3JlYXIgZWwgYXJjaGl2byBBVkkuJykKICAgIHNodXRpbC5ybXRy
:::ZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICByZXR1cm4gaW5mbywgYXZp
:::CgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIGVzdGltYWNpw7NuCktCUFNfRVNUSU1BRE9T
:::ID0gewogICAgJ0FBQyc6IDEyOCwgICAgICMgdGVjaG8gZGVsIGZvcm1hdG8KICAg
:::ICdXTUEnOiAxMjgsCiAgICAnV0FWJzogMTQxMSwgICAgIyBQQ00gNDQuMSBrSHog
:::wrcgMTYgYml0IMK3IGVzdMOpcmVvCiAgICAnRkxBQyc6IDk1MCwgICAgIyB0w61w
:::aWNvIGRlIG3DunNpY2EgcHJvY2VkZW50ZSBkZSBZb3VUdWJlCiAgICAnQVZJJzog
:::MTQ5MCwgICAgIyB+Nzg0IGticHMgTUpQRUcgMTZmcHMgKyA3MDYga2JwcyBQQ00g
:::MjIwNTAgZXN0w6lyZW8KfQoKCmRlZiBlc3RpbWFyX2J5dGVzKGR1cmFjaW9uX3Ms
:::IGZvcm1hdG8sIGNhbGlkYWQsIGVtYmViZXIpOgogICAgIiIiRXN0aW1hIGVsIHRh
:::bWHDsW8gZmluYWwgZW4gYnl0ZXMgKGPDoWxjdWxvIHB1cm8sIHRlc3RlYWJsZSku
:::IiIiCiAgICBpZiBmb3JtYXRvIGluICgnTVAzJywgJ0FBQycsICdXTUEnKToKICAg
:::ICAgICBrYnBzID0gaW50KHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIoY2FsaWRh
:::ZCkpIG9yIDApCiAgICAgICAgaWYgbm90IGticHM6CiAgICAgICAgICAgIGticHMg
:::PSBLQlBTX0VTVElNQURPUy5nZXQoZm9ybWF0bywgMTI4KQogICAgZWxzZToKICAg
:::ICAgICBrYnBzID0gS0JQU19FU1RJTUFET1MuZ2V0KGZvcm1hdG8sIDEyOCkKICAg
:::IGV4dHJhID0gMTIwXzAwMCBpZiAoZW1iZWJlciBhbmQgZm9ybWF0byBpbiAoJ0FB
:::QycsICdNUDMnLCAnRkxBQycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdXQVYnKSkgZWxzZSAwCiAgICByZXR1cm4gZHVy
:::YWNpb25fcyAqIGticHMgKiAxMDAwIC8gOCArIGV4dHJhCgoKIyAtLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tIGNhbGlkYWQKZGVmIGNsYXNlX2NhbGlkYWQoZXh0LCBrYnBzKToKICAg
:::ICIiIkNsYXNpZmljYSB1biBhcmNoaXZvLiBEZXZ1ZWx2ZSAodGV4dG8sIG5pdmVs
:::KSBjb24gbml2ZWwgMD1vayAxPW1lZGlhIDI9YmFqYS4iIiIKICAgIGlmIGV4dCA9
:::PSAnLm1wMyc6CiAgICAgICAgaWYga2JwcyA+PSAzMTU6CiAgICAgICAgICAgIHJl
:::dHVybiAnMzIwIGticHMnLCAwCiAgICAgICAgaWYga2JwcyA+PSAyNTA6CiAgICAg
:::ICAgICAgIHJldHVybiAnMjU2IGticHMnLCAwCiAgICAgICAgaWYga2JwcyA+PSAx
:::ODU6CiAgICAgICAgICAgIHJldHVybiAnMTkyIGticHMnLCAwCiAgICAgICAgaWYg
:::a2JwcyA+PSAxMjA6CiAgICAgICAgICAgIHJldHVybiAnMTI4IGticHMnLCAxCiAg
:::ICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKGJhamEpJywgMgogICAgaWYgZXh0
:::ID09ICcubTRhJzoKICAgICAgICBpZiBrYnBzID49IDExNToKICAgICAgICAgICAg
:::cmV0dXJuICdFeGNlbGVudGUgKEFBQyDiiaQxMjhrKScsIDAKICAgICAgICBpZiBr
:::YnBzID49IDgyOgogICAgICAgICAgICByZXR1cm4gJzk2IGticHMnLCAxCiAgICAg
:::ICAgcmV0dXJuIGYne2ticHN9IGticHMgKGJhamEpJywgMgogICAgaWYgZXh0ID09
:::ICcud21hJzoKICAgICAgICBpZiBrYnBzID49IDExNToKICAgICAgICAgICAgcmV0
:::dXJuICcxMjgga2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDg4OgogICAgICAg
:::ICAgICByZXR1cm4gJzk2IGticHMnLCAxCiAgICAgICAgcmV0dXJuIGYne2ticHN9
:::IGticHMgKGJhamEpJywgMgogICAgaWYgZXh0IGluICgnLmZsYWMnLCAnLndhdicp
:::OgogICAgICAgIHJldHVybiAnU2luIHDDqXJkaWRhJywgMAogICAgaWYgZXh0ID09
:::ICcuYXZpJzoKICAgICAgICBpZiBrYnBzID49IDEyMDA6CiAgICAgICAgICAgIHJl
:::dHVybiBmJ3trYnBzfSBrYnBzIChNSlBFRytQQ00gMTI4eDE2MCknLCAwCiAgICAg
:::ICAgcmV0dXJuIGYne2ticHN9IGticHMgKGFsZ28gYmFqbyknLCAxCiAgICByZXR1
:::cm4gZid7a2Jwc30ga2JwcycsIDEKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGVtYXMK
:::IyB2Mi4yNjogY2xhdmVzIG51ZXZhcyAncGFuZWwnIChjYWJlY2VyYXMgZGUgdGFi
:::bGEpLCAnc2VsZWNjaW9uJwojIChmaWxhIGVsZWdpZGEgZGVsIGFyYm9sIGRlIGJ1
:::c3F1ZWRhKSwgJ2NpbnRhJyAobGluZWEgcm9qYSBzdXBlcmlvciwKIyBzb2xvIEFs
:::YW5zIFRvdWNoKSB5ICdtb25vJyAodGlwb2dyYWZpYSBtb25vZXNwYWNpYWRhKS4K
:::VEVNQVMgPSB7CiAgICAnT3NjdXJvJzogZGljdCgKICAgICAgICBmb25kbz0nIzFl
:::MWYyMicsIGNhbXBvPScjMmEyZDMxJywgY2FtcG9fYm9yZGU9JyMzYTNlNDQnLAog
:::ICAgICAgIHRleHRvPScjZDhkYWRjJywgdGV4dG8yPScjOWE5ZmE0JywKICAgICAg
:::ICBib3Rvbj0nIzNhM2Q0MicsIGJvdG9uX2FjdD0nIzRhNGU1NScsIGJvdG9uX3R4
:::dD0nI2U4ZWFlYycsCiAgICAgICAgbG9nPScjMTQxNTE4JywgbG9nX3R4dD0nI2Nm
:::ZDNkNycsIGFjZW50bz0nIzRmOWNmOScsCiAgICAgICAgb2s9JyM3ZWM5N2YnLCBl
:::cnJvcj0nI2U1NzM3MycsIGF2aXNvPScjZDhiNjRhJywgdHJvdWdoPScjMjYyODJj
:::JywKICAgICAgICBwbGFjZWhvbGRlcj0nIzc3N2M4MicsIHBhbmVsPScjMjYyODJj
:::Jywgc2VsZWNjaW9uPScjM2E1ZjhmJywKICAgICAgICBjaW50YT1Ob25lLCBtb25v
:::PUZhbHNlKSwKICAgICdDbGFybyc6IGRpY3QoCiAgICAgICAgZm9uZG89JyNmMmYz
:::ZjUnLCBjYW1wbz0nI2ZmZmZmZicsIGNhbXBvX2JvcmRlPScjYzRjOGNkJywKICAg
:::ICAgICB0ZXh0bz0nIzI0MjcyYScsIHRleHRvMj0nIzZhNzA3NicsCiAgICAgICAg
:::Ym90b249JyNlM2U1ZTgnLCBib3Rvbl9hY3Q9JyNkMmQ1ZGEnLCBib3Rvbl90eHQ9
:::JyMyNDI3MmEnLAogICAgICAgIGxvZz0nI2ZmZmZmZicsIGxvZ190eHQ9JyMyYjJl
:::MzEnLCBhY2VudG89JyMxYTY2ZDYnLAogICAgICAgIG9rPScjMWU3ZTM0JywgZXJy
:::b3I9JyNjNjI4MjgnLCBhdmlzbz0nIzlhNjcwMCcsIHRyb3VnaD0nI2RmZTFlNCcs
:::CiAgICAgICAgcGxhY2Vob2xkZXI9JyM5YWEwYTYnLCBwYW5lbD0nI2UzZTVlOCcs
:::IHNlbGVjY2lvbj0nI2JjZDJmMCcsCiAgICAgICAgY2ludGE9Tm9uZSwgbW9ubz1G
:::YWxzZSksCiAgICAjIHYyLjI2OiBwYWxldGEgQ1JUL1BTMSBkZSBUaGVTd29yZExh
:::dW5jaGVyCiAgICAjIChjdXJpZmVvc3BwLmdpdGh1Yi5pby9UaGVTd29yZExhdW5j
:::aGVyKTogbmVncm8gcHVybywgcGFuZWxlcyBjYXNpCiAgICAjIG5lZ3JvcywgYWNl
:::bnRvIHJvam8geSB0aXBvZ3JhZmlhIG1vbm9lc3BhY2lhZGEuIEVuIGxhIHYyLjI3
:::IGxvcwogICAgIyBncmlzZXMgc2UgQUNMQVJBUk9OICh0ZXh0bzIgI2FhYWFhYSAt
:::PiAjYzljOWM5LCBsb2cgI2JiYmJiYiAtPgogICAgIyAjZDJkMmQyLCBwbGFjZWhv
:::bGRlciAjNjY2NjY2IC0+ICM5OTk5OTksIGJvcmRlcyAjMmEyYTJhIC0+CiAgICAj
:::ICMzODM4MzgpIHBhcmEgcXVlIHNlIGxlYW4gYmllbiBzb2JyZSBlbCBmb25kbyBu
:::ZWdyby4KICAgICdBbGFucyBUb3VjaCc6IGRpY3QoCiAgICAgICAgZm9uZG89JyMw
:::MDAwMDAnLCBjYW1wbz0nIzA4MDgwOCcsIGNhbXBvX2JvcmRlPScjMzgzODM4JywK
:::ICAgICAgICB0ZXh0bz0nI2YwZjBmMCcsIHRleHRvMj0nI2M5YzljOScsCiAgICAg
:::ICAgYm90b249JyMxYTFhMWEnLCBib3Rvbl9hY3Q9JyMzMzMzMzMnLCBib3Rvbl90
:::eHQ9JyNmMGYwZjAnLAogICAgICAgIGxvZz0nIzBhMGEwYScsIGxvZ190eHQ9JyNk
:::MmQyZDInLCBhY2VudG89JyNjYzMzNDQnLAogICAgICAgIG9rPScjOGZkNjk0Jywg
:::ZXJyb3I9JyNlMDU1NjYnLCBhdmlzbz0nI2UwYzI1YycsIHRyb3VnaD0nIzBkMGQw
:::ZCcsCiAgICAgICAgcGxhY2Vob2xkZXI9JyM5OTk5OTknLCBwYW5lbD0nIzBkMGQw
:::ZCcsIHNlbGVjY2lvbj0nI2NjMzM0NCcsCiAgICAgICAgY2ludGE9JyNjYzMzNDQn
:::LCBtb25vPVRydWUpLAp9CgpQTEFDRUhPTERFUl9VUkwgPSAnaHR0cHM6Ly93d3cu
:::eW91dHViZS5jb20vd2F0Y2g/dj0uLi4nClBMQUNFSE9MREVSX0JVU1EgPSAoJ0Vz
:::Y3JpYmUgZWwgbm9tYnJlIGRlIHVuYSBjYW5jacOzbiwgYXJ0aXN0YSBvICcKICAg
:::ICAgICAgICAgICAgICAgICAnw6FsYnVtLi4uJykKCkZVRU5URV9VSSA9ICgnU2Vn
:::b2UgVUknLCA5KQpGVUVOVEVfQlROID0gKCdTZWdvZSBVSScsIDEwKQpGVUVOVEVf
:::QlROX0cgPSAoJ1NlZ29lIFVJJywgMTEpCkZVRU5URV9MT0cgPSAoJ0NvbnNvbGFz
:::JywgMTApCgoKaWYgVEtfT0s6CgogICAgY2xhc3MgQXBwKHRrLlRrKToKICAgICAg
:::ICAiIiJWZW50YW5hIHByaW5jaXBhbCAoZGlzZcOxbyBlc3Blam8gZGVsIG1vY2t1
:::cDogZ3J1cG9zIG9zY3Vyb3MpLiIiIgoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBjb25zdHJ1Y2Npw7Nu
:::CiAgICAgICAgZGVmIF9faW5pdF9fKHNlbGYpOgogICAgICAgICAgICBpZiBnZXRh
:::dHRyKHN5cywgJ2Zyb3plbicsIEZhbHNlKToKICAgICAgICAgICAgICAgIHBhc3MK
:::ICAgICAgICAgICAgc3VwZXIoKS5fX2luaXRfXygpCiAgICAgICAgICAgIHNlbGYu
:::dGl0bGUoJ011c2lrQUxBTicpCiAgICAgICAgICAgIHNlbGYuZ2VvbWV0cnkoJzg2
:::MHg5MjAnKQogICAgICAgICAgICBzZWxmLm1pbnNpemUoNzAwLCA3OTApCiAgICAg
:::ICAgICAgIHNlbGYuY29sYSA9IHF1ZXVlLlF1ZXVlKCkKICAgICAgICAgICAgc2Vs
:::Zi5fb2N1cGFkbyA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9s
:::ZGVyID0gVHJ1ZQogICAgICAgICAgICBzZWxmLl90ZW1hX2FjdHVhbCA9IEFKVVNU
:::RVMuZ2V0KCd0ZW1hJywgJ0FsYW5zIFRvdWNoJykKICAgICAgICAgICAgaWYgc2Vs
:::Zi5fdGVtYV9hY3R1YWwgbm90IGluIFRFTUFTOgogICAgICAgICAgICAgICAgc2Vs
:::Zi5fdGVtYV9hY3R1YWwgPSAnQWxhbnMgVG91Y2gnCiAgICAgICAgICAgICMgdjIu
:::MjY6IHJlc3VsdGFkb3MgZGUgbGEgYnVzcXVlZGEgeSBmYW1pbGlhIG1vbm9lc3Bh
:::Y2lhZGEKICAgICAgICAgICAgIyBwYXJhIGVsIHRlbWEgwqtBbGFucyBUb3VjaMK7
:::CiAgICAgICAgICAgIHNlbGYuX3Jlc3VsdGFkb3NfYnVzcSA9IFtdCiAgICAgICAg
:::ICAgICMgdjIuMjg6IG1hbnRlbmVyIGVsIGNsaWMgaXpxdWllcmRvIDMgcyBzb2Jy
:::ZSB1biByZXN1bHRhZG8KICAgICAgICAgICAgIyBhYnJlIHN1IFVSTCBlbiBlbCBu
:::YXZlZ2Fkb3IgcHJlZGV0ZXJtaW5hZG8KICAgICAgICAgICAgc2VsZi5faG9sZF9h
:::ZnRlciA9IE5vbmUKICAgICAgICAgICAgc2VsZi5faG9sZF9hY3Rpdm8gPSBGYWxz
:::ZQogICAgICAgICAgICBzZWxmLl9ob2xkX2lpZCA9IE5vbmUKICAgICAgICAgICAg
:::c2VsZi5faG9sZF91cmwgPSAnJwogICAgICAgICAgICBzZWxmLl9ob2xkX3RpdHVs
:::byA9ICcnCiAgICAgICAgICAgIHNlbGYuX2hvbGRfc2VnID0gMAogICAgICAgICAg
:::ICBzZWxmLl9mYW1pbGlhX21vbm9fZmFtID0gc2VsZi5fZmFtaWxpYV9tb25vKCkK
:::CiAgICAgICAgICAgIHNlbGYuX2VzdGlsbyA9IHR0ay5TdHlsZShzZWxmKQogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBzZWxmLl9lc3RpbG8udGhlbWVf
:::dXNlKCdjbGFtJykKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgIHBhc3MKCiAgICAgICAgICAgIHNlbGYuX2NvbnN0cnVpcigpCiAg
:::ICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVtYSgpCiAgICAgICAgICAgIHNlbGYu
:::X2NvbmVjdGFyX2V2ZW50b3MoKQogICAgICAgICAgICBSRUdJU1RSTy5sb2cgPSBs
:::YW1iZGEgbSwgdD0nYXZpc28nOiBzZWxmLmNvbGEucHV0KCgnbG9nJywgbSwgdCkp
:::CiAgICAgICAgICAgIHNlbGYuYWZ0ZXIoODAsIHNlbGYuX2JvbWJlYXJfY29sYSkK
:::ICAgICAgICAgICAgc2VsZi5hZnRlcigxNTAsIHNlbGYuX2FycmFucXVlKQoKICAg
:::ICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLSBmdWVudGVzICh2Mi4yNikKICAgICAgICBkZWYgX2ZhbWlsaWFfbW9ubyhz
:::ZWxmKToKICAgICAgICAgICAgIiIiRmFtaWxpYSBtb25vZXNwYWNpYWRhIGRpc3Bv
:::bmlibGUgcGFyYSBlbCB0ZW1hIEFsYW5zIFRvdWNoLgogICAgICAgICAgICBFbiBX
:::aW5kb3dzIHNlcmEgQ29uc29sYXM7IGVuIExpbnV4LCBsYSBtZWpvciBpbnN0YWxh
:::ZGEuIiIiCiAgICAgICAgICAgIGltcG9ydCB0a2ludGVyLmZvbnQgYXMgdGtmb250
:::CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGZhbXMgPSBzZXQodGtm
:::b250LmZhbWlsaWVzKHNlbGYpKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgcmV0dXJuICdDb3VyaWVyIE5ldycKICAgICAgICAg
:::ICAgZm9yIGYgaW4gKCdDb25zb2xhcycsICdTaGFyZSBUZWNoIE1vbm8nLCAnSmV0
:::QnJhaW5zIE1vbm8nLAogICAgICAgICAgICAgICAgICAgICAgJ0Nhc2NhZGlhIE1v
:::bm8nLCAnQ2FzY2FkaWEgQ29kZScsICdNZW5sbycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAnRGVqYVZ1IFNhbnMgTW9ubycsICdMaWJlcmF0aW9uIE1vbm8nLAogICAg
:::ICAgICAgICAgICAgICAgICAgJ05vdG8gU2FucyBNb25vJywgJ0NvdXJpZXIgTmV3
:::Jyk6CiAgICAgICAgICAgICAgICBpZiBmIGluIGZhbXM6CiAgICAgICAgICAgICAg
:::ICAgICAgcmV0dXJuIGYKICAgICAgICAgICAgcmV0dXJuICdDb3VyaWVyIE5ldycK
:::CiAgICAgICAgZGVmIF9mdShzZWxmLCByb2w9J3VpJyk6CiAgICAgICAgICAgICIi
:::IkZ1ZW50ZSBkZWwgdGVtYSBhY3R1YWw6IG1vbm9lc3BhY2lhZGEgZW4gQWxhbnMg
:::VG91Y2ggKGNvbW8KICAgICAgICAgICAgbGEgd2ViIGRlIFRoZVN3b3JkTGF1bmNo
:::ZXIpIHkgU2Vnb2UgVUkgZW4gQ2xhcm8vT3NjdXJvLiIiIgogICAgICAgICAgICBp
:::ZiBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0uZ2V0KCdtb25vJyk6CiAgICAgICAg
:::ICAgICAgICBmYW0gPSBnZXRhdHRyKHNlbGYsICdfZmFtaWxpYV9tb25vX2ZhbScs
:::ICdDb25zb2xhcycpCiAgICAgICAgICAgICAgICB0YW0gPSB7J3VpJzogOSwgJ2J0
:::bic6IDEwLCAnYnRuX2cnOiAxMSwKICAgICAgICAgICAgICAgICAgICAgICAnbG9n
:::JzogMTB9LmdldChyb2wsIDkpCiAgICAgICAgICAgICAgICByZXR1cm4gKGZhbSwg
:::dGFtKQogICAgICAgICAgICByZXR1cm4geyd1aSc6IEZVRU5URV9VSSwgJ2J0bic6
:::IEZVRU5URV9CVE4sCiAgICAgICAgICAgICAgICAgICAgJ2J0bl9nJzogRlVFTlRF
:::X0JUTl9HLCAnbG9nJzogRlVFTlRFX0xPR30uZ2V0KHJvbCwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgRlVFTlRFX1VJKQoKICAgICAgICBkZWYgX2Rlc2NlbmRpZW50ZXMoc2Vs
:::Ziwgdyk6CiAgICAgICAgICAgIG91dCA9IFtdCiAgICAgICAgICAgIGZvciBjIGlu
:::IHcud2luZm9fY2hpbGRyZW4oKToKICAgICAgICAgICAgICAgIG91dC5hcHBlbmQo
:::YykKICAgICAgICAgICAgICAgIG91dC5leHRlbmQoc2VsZi5fZGVzY2VuZGllbnRl
:::cyhjKSkKICAgICAgICAgICAgcmV0dXJuIG91dAoKICAgICAgICBkZWYgX3JlZ2lz
:::dHJhcl9mdWVudGVzKHNlbGYsIHJhaXo9Tm9uZSk6CiAgICAgICAgICAgICIiIklu
:::dmVudGFyaW8gZGUgbG9zIHdpZGdldHMgcXVlIGxsZXZhbiBmdWVudGUsIHBhcmEg
:::cG9kZXIKICAgICAgICAgICAgY2FtYmlhciBsYSB0aXBvZ3JhZmlhIGFsIGNhbWJp
:::YXIgZGUgdGVtYSAoQWxhbnMgVG91Y2ggdXNhCiAgICAgICAgICAgIG1vbm9lc3Bh
:::Y2lhZGEpLiBFbCByb2wgc2UgZGVkdWNlIGRlbCB0YW1hw7FvIGNvbiBlbCBxdWUg
:::c2UKICAgICAgICAgICAgY3JlYXJvbiAoOT11aSwgMTA9YnRuLCAxMT1idG5fZykg
:::eSBkZWwgdGlwbyAoVGV4dD1sb2cpLiBMb3MKICAgICAgICAgICAgY29tYm9ib3gg
:::dHRrIHZhbiBhcGFydGUsIHJlZ2lzdHJhZG9zIGEgbWFuby4iIiIKICAgICAgICAg
:::ICAgbGlzdGEgPSBnZXRhdHRyKHNlbGYsICdfcmVnX2YnLCBOb25lKQogICAgICAg
:::ICAgICBpZiBsaXN0YSBpcyBOb25lOgogICAgICAgICAgICAgICAgbGlzdGEgPSBz
:::ZWxmLl9yZWdfZiA9IFtdCiAgICAgICAgICAgIGZvciB3IGluIHNlbGYuX2Rlc2Nl
:::bmRpZW50ZXMocmFpeiBvciBzZWxmKToKICAgICAgICAgICAgICAgIGNscyA9IHcu
:::d2luZm9fY2xhc3MoKQogICAgICAgICAgICAgICAgaWYgY2xzIGluICgnVENvbWJv
:::Ym94JywgJ1RyZWV2aWV3JywgJ1Njcm9sbGJhcicsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdQcm9ncmVzc2JhcicpOgogICAgICAgICAgICAgICAgICAgIGNv
:::bnRpbnVlCiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAg
:::ZiA9IHcuY2dldCgnZm9udCcpCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAg
:::ICB0YW0gPSBOb25lCiAgICAgICAgICAgICAgICBpZiBpc2luc3RhbmNlKGYsICh0
:::dXBsZSwgbGlzdCkpOgogICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgICAgICAgICAgdGFtID0gaW50KGZbMV0pCiAgICAgICAgICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAgdGFt
:::ID0gTm9uZQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAg
:::ICBtID0gcmUubWF0Y2gocicoPzpce1tefV0qXH18XFMrKSg/OlxzK1xTKykqXHMr
:::KC0/XGQrKSQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdHIo
:::Zikuc3RyaXAoKSkKICAgICAgICAgICAgICAgICAgICBpZiBtOgogICAgICAgICAg
:::ICAgICAgICAgICAgICB0YW0gPSBpbnQobS5ncm91cCgxKSkKICAgICAgICAgICAg
:::ICAgIGlmIHRhbSBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVl
:::CiAgICAgICAgICAgICAgICBpZiBjbHMgPT0gJ1RleHQnOgogICAgICAgICAgICAg
:::ICAgICAgIHJvbCA9ICdsb2cnCiAgICAgICAgICAgICAgICBlbGlmIHRhbSA+PSAx
:::MToKICAgICAgICAgICAgICAgICAgICByb2wgPSAnYnRuX2cnCiAgICAgICAgICAg
:::ICAgICBlbGlmIHRhbSA8PSA5OgogICAgICAgICAgICAgICAgICAgIHJvbCA9ICd1
:::aScKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgcm9s
:::ID0gJ2J0bicKICAgICAgICAgICAgICAgIGxpc3RhLmFwcGVuZCgodywgcm9sKSkK
:::CiAgICAgICAgZGVmIF9jb25zdHJ1aXIoc2VsZik6CiAgICAgICAgICAgIHNlbGYu
:::X3dnID0ge30gICAgICAgICAjIHJlZmVyZW5jaWFzIHBhcmEgZWwgdGVtYQogICAg
:::ICAgICAgICBzZWxmLl9idG5zID0gW10gICAgICAgIyBib3RvbmVzIHBsYW5vcyAo
:::cGFyYSBob3Zlci90ZW1hKQogICAgICAgICAgICBzZWxmLl9yZWdfZiA9IFtdICAg
:::ICAgIyB3aWRnZXRzIGNvbiBmdWVudGUgKHBhcmEgY2FtYmlhciB0ZW1hKQogICAg
:::ICAgICAgICBtYXJjbyA9IHRrLkZyYW1lKHNlbGYpCiAgICAgICAgICAgIG1hcmNv
:::LnBhY2soZmlsbD0nYm90aCcsIGV4cGFuZD1UcnVlLCBwYWR4PTEwLCBwYWR5PTgp
:::CiAgICAgICAgICAgIHNlbGYuX3dnWydtYXJjbyddID0gbWFyY28KICAgICAgICAg
:::ICAgbWFyY28uY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQoKICAgICAgICAg
:::ICAgIyAtLS0gZmlsYSBUZW1hIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBmMCA9IHRrLkZyYW1lKG1h
:::cmNvKQogICAgICAgICAgICBmMC5ncmlkKHJvdz0xLCBjb2x1bW49MCwgc3RpY2t5
:::PSdldycsIHBhZHk9KDAsIDYpKQogICAgICAgICAgICBzZWxmLl93Z1snZjAnXSA9
:::IGYwCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfdGVtYSddID0gdGsuTGFiZWwo
:::ZjAsIHRleHQ9J1RlbWE6JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBz
:::ZWxmLl93Z1snbGJsX3RlbWEnXS5wYWNrKHNpZGU9J2xlZnQnKQogICAgICAgICAg
:::ICBzZWxmLmNtYl90ZW1hID0gdHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAg
:::ZjAsIHZhbHVlcz1saXN0KFRFTUFTKSwgc3RhdGU9J3JlYWRvbmx5Jywgd2lkdGg9
:::MTMsCiAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLCBzdHlsZT0n
:::Z3guVENvbWJvYm94JykKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5zZXQoc2Vs
:::Zi5fdGVtYV9hY3R1YWwpCiAgICAgICAgICAgIHNlbGYuY21iX3RlbWEucGFjayhz
:::aWRlPSdsZWZ0JywgcGFkeD0oOCwgMCksIGlwYWR5PTIpCiAgICAgICAgICAgICMg
:::djIuMjU6IGJvdMOzbiBPcGNpb25lcyAoY2FycGV0YSwgYWN0dWFsaXphci9yZXBh
:::cmFyLAogICAgICAgICAgICAjIGRlc2luc3RhbGFyKS4gSWd1YWwgZW4gV2luZG93
:::cyB5IExpbnV4IChtaXNtYSBhcHApLgogICAgICAgICAgICBzZWxmLmJ0bl9vcGNp
:::b25lcyA9IHNlbGYuX2JvdG9uKGYwLCAnT3BjaW9uZXMnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FicmlyX29wY2lv
:::bmVzKQogICAgICAgICAgICBzZWxmLmJ0bl9vcGNpb25lcy5wYWNrKHNpZGU9J3Jp
:::Z2h0JywgaXBhZHk9MykKICAgICAgICAgICAgIyB2Mi4yNzogY29sYXBzYXIgLyB2
:::b2x2ZXIgYSBtb3N0cmFyIGVsIGJ1c2NhZG9yIGRlIGNhbmNpb25lcwogICAgICAg
:::ICAgICBzZWxmLmJ0bl9idXNxX3RvZ2dsZSA9IHNlbGYuX2JvdG9uKGYwLCAnT2N1
:::bHRhciBidXNjYWRvcicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5fYWx0ZXJuYXJfYnVzY2Fkb3IpCiAgICAgICAg
:::ICAgIHNlbGYuYnRuX2J1c3FfdG9nZ2xlLnBhY2soc2lkZT0ncmlnaHQnLCBwYWR4
:::PSgwLCA4KSwgaXBhZHk9MykKICAgICAgICAgICAgIyB2Mi4yNjogY2ludGEgcm9q
:::YSBzdXBlcmlvciwgaW1pdGEgZWwgYm9yZGUgZGVsIG5hdmJhciBkZQogICAgICAg
:::ICAgICAjIFRoZVN3b3JkTGF1bmNoZXI7IHNvbG8gc2UgdmUgZW4gZWwgdGVtYSDC
:::q0FsYW5zIFRvdWNowrsuCiAgICAgICAgICAgICMgdjIuMjc6IGZpbGEgcHJvcGlh
:::IGRlbCBncmlkIChmaWxhIDApLCBvY3VwYSBUT0RPIGVsIGFuY2hvCiAgICAgICAg
:::ICAgICMgZGUgbGEgdmVudGFuYSwgY29tbyBlbCBib3JkZXItYm90dG9tIGRlIGxh
:::IHdlYgogICAgICAgICAgICBzZWxmLmNpbnRhID0gdGsuRnJhbWUobWFyY28sIGhl
:::aWdodD0yLCBiZD0wLCBoaWdobGlnaHR0aGlja25lc3M9MCkKICAgICAgICAgICAg
:::c2VsZi5jaW50YS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycpCiAg
:::ICAgICAgICAgIHNlbGYuX3dnWydjaW50YSddID0gc2VsZi5jaW50YQoKICAgICAg
:::ICAgICAgIyAtLS0gZ3J1cG86IFVSTCBkZSBZb3VUdWJlIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBndSA9IHRrLkxhYmVs
:::RnJhbWUobWFyY28sIHRleHQ9J1VSTCBkZSBZb3VUdWJlJywgZm9udD1GVUVOVEVf
:::VUksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlk
:::JywgYmQ9MSkKICAgICAgICAgICAgZ3UuZ3JpZChyb3c9MiwgY29sdW1uPTAsIHN0
:::aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydndSddID0g
:::Z3UKICAgICAgICAgICAgZ3UuY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQog
:::ICAgICAgICAgICBzZWxmLmVudF91cmwgPSB0ay5FbnRyeShndSwgZm9udD1GVUVO
:::VEVfVUksIHJlbGllZj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQogICAgICAgICAgICBzZWxm
:::LmVudF91cmwuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9OCwgaXBhZHk9
:::NSkKICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAg
:::ICAgICAjIHYyLjEyOiBib3RvbiBQZWdhciAocGVnYSBlbCBlbmxhY2UgZGVsIHBv
:::cnRhcGFwZWxlcykgKyBYCiAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyID0gc2Vs
:::Zi5fYm90b24oZ3UsICdQZWdhcicsIHNlbGYuX3BlZ2FyX3VybCkKICAgICAgICAg
:::ICAgc2VsZi5idG5fcGVnYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0n
:::ZScsIHBhZHg9KDAsIDQpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYuYnRuX3ggPSBzZWxmLl9ib3Rvbihn
:::dSwgJ1gnLCBzZWxmLl9saW1waWFyX3VybCwgd2lkdGg9MykKICAgICAgICAgICAg
:::c2VsZi5idG5feC5ncmlkKHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFk
:::eD0oMCwgOCksIGlwYWR5PTMpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogQnVz
:::Y2FyIGNhbmNpb25lcyBlbiBZb3VUdWJlIE11c2ljICh2Mi4yNi8yNykgLS0tLS0t
:::CiAgICAgICAgICAgICMgQnVzY2EgcG9yIG5vbWJyZSBlbiBtdXNpYy55b3V0dWJl
:::LmNvbSAoZmlsdHJvIG9maWNpYWwgZGUKICAgICAgICAgICAgIyBDQU5DSU9ORVM7
:::IHNpIG5vLCByZWludGVudGEgZW4gWW91VHViZSksIHNpbiBwZWdhciBVUkwgbmkK
:::ICAgICAgICAgICAgIyBhYnJpciBlbCBuYXZlZ2Fkb3IuIFJlc3VsdGFkb3MgZW4g
:::dGFibGE7IHNlIGVsaWdlbiB1bmEgbwogICAgICAgICAgICAjIHZhcmlhcyAoQ3Ry
:::bCtjbGljKSB5IHNlIGRlc2NhcmdhbiBlbiBjb2xhLiBFbCBncnVwbyBzZQogICAg
:::ICAgICAgICAjIHB1ZWRlIGNvbGFwc2FyIGNvbiDCq09jdWx0YXIgYnVzY2Fkb3LC
:::uyAodjIuMjcpLgogICAgICAgICAgICBnYiA9IHRrLkxhYmVsRnJhbWUoCiAgICAg
:::ICAgICAgICAgICBtYXJjbywKICAgICAgICAgICAgICAgIHRleHQ9J0J1c2NhciBj
:::YW5jaW9uZXMgZW4gWW91VHViZSBNdXNpYycsCiAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpLCByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAg
:::ICAgZ2IuZ3JpZChyb3c9MywgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUp
:::CiAgICAgICAgICAgIHNlbGYuX3dnWydnYiddID0gZ2IKICAgICAgICAgICAgZ2Iu
:::Y29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBmYnUgPSB0
:::ay5GcmFtZShnYikKICAgICAgICAgICAgZmJ1LmdyaWQocm93PTAsIGNvbHVtbj0w
:::LCBjb2x1bW5zcGFuPTIsIHN0aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAg
:::ICAgICAgICAgIHBhZHk9KDgsIDQpKQogICAgICAgICAgICBzZWxmLl93Z1snZmJ1
:::J10gPSBmYnUKICAgICAgICAgICAgZmJ1LmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWln
:::aHQ9MSkKICAgICAgICAgICAgc2VsZi5lbnRfYnVzcSA9IHRrLkVudHJ5KGZidSwg
:::Zm9udD1zZWxmLl9mdSgndWknKSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQog
:::ICAgICAgICAgICBzZWxmLmVudF9idXNxLmdyaWQocm93PTAsIGNvbHVtbj0wLCBz
:::dGlja3k9J2V3JywgaXBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVz
:::cSA9IFRydWUKICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGhfYnVzcSgpCiAgICAg
:::ICAgICAgIHNlbGYuYnRuX2J1c2NhciA9IHNlbGYuX2JvdG9uKGZidSwgJ0J1c2Nh
:::cicsIHNlbGYuX2FjY2lvbl9idXNjYXIpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1
:::c2Nhci5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywgcGFkeD0oNiwg
:::MCksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAg
:::ICAgICAgICAgIHNlbGYuYnRuX2J1c3FfeCA9IHNlbGYuX2JvdG9uKGZidSwgJ1gn
:::LCBzZWxmLl9saW1waWFyX2J1c3EsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHdpZHRoPTMpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1
:::c3FfeC5ncmlkKHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oNCwg
:::MCksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAg
:::ICAgICAgICAgIGZyZXMgPSB0ay5GcmFtZShnYikKICAgICAgICAgICAgZnJlcy5n
:::cmlkKHJvdz0xLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J25zZXcn
:::LCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgICBwYWR5PSgwLCA0KSkKICAg
:::ICAgICAgICAgc2VsZi5fd2dbJ2ZyZXMnXSA9IGZyZXMKICAgICAgICAgICAgZnJl
:::cy5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZyZXMu
:::cm93Y29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLnRydl9i
:::dXNxID0gdHRrLlRyZWV2aWV3KAogICAgICAgICAgICAgICAgZnJlcywgY29sdW1u
:::cz0oJ3RpdHVsbycsICdjYW5hbCcsICdkdXJhY2lvbicpLAogICAgICAgICAgICAg
:::ICAgc2hvdz0naGVhZGluZ3MnLCBoZWlnaHQ9NSwgc2VsZWN0bW9kZT0nZXh0ZW5k
:::ZWQnLAogICAgICAgICAgICAgICAgc3R5bGU9J1Jlc3VsdGFkb3MuVHJlZXZpZXcn
:::KQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmhlYWRpbmcoJ3RpdHVsbycsIHRl
:::eHQ9J0NhbmNpw7NuJykKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5oZWFkaW5n
:::KCdjYW5hbCcsIHRleHQ9J0NhbmFsJykKICAgICAgICAgICAgc2VsZi50cnZfYnVz
:::cS5oZWFkaW5nKCdkdXJhY2lvbicsIHRleHQ9J0R1ci4nKQogICAgICAgICAgICBz
:::ZWxmLnRydl9idXNxLmNvbHVtbigndGl0dWxvJywgd2lkdGg9MzgwLCBhbmNob3I9
:::J3cnKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmNvbHVtbignY2FuYWwnLCB3
:::aWR0aD0xNTAsIGFuY2hvcj0ndycsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHN0cmV0Y2g9RmFsc2UpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3Eu
:::Y29sdW1uKCdkdXJhY2lvbicsIHdpZHRoPTYyLCBhbmNob3I9J2NlbnRlcicsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0cmV0Y2g9RmFsc2UpCiAg
:::ICAgICAgICAgIHNlbGYudHJ2X2J1c3EuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0
:::aWNreT0nbnNldycpCiAgICAgICAgICAgIHNiID0gdHRrLlNjcm9sbGJhcihmcmVz
:::LCBvcmllbnQ9J3ZlcnRpY2FsJywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGNvbW1hbmQ9c2VsZi50cnZfYnVzcS55dmlldywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHN0eWxlPSdneC5WZXJ0aWNhbC5UU2Nyb2xsYmFyJykK
:::ICAgICAgICAgICAgc2IuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nbnMn
:::KQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmNvbmZpZ3VyZSh5c2Nyb2xsY29t
:::bWFuZD1zYi5zZXQpCiAgICAgICAgICAgIGZhY2MgPSB0ay5GcmFtZShnYikKICAg
:::ICAgICAgICAgZmFjYy5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0y
:::LCBzdGlja3k9J2V3JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgICAgcGFk
:::eT0oMCwgNikpCiAgICAgICAgICAgIHNlbGYuX3dnWydmYWNjJ10gPSBmYWNjCiAg
:::ICAgICAgICAgIHNlbGYuYnRuX2Rlc2Nfc2VsID0gc2VsZi5fYm90b24oZmFjYywg
:::J0Rlc2NhcmdhciBzZWxlY2Npb25hZGFzJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25fZGVzY19zZWxlY2Np
:::b24pCiAgICAgICAgICAgIHNlbGYuYnRuX2Rlc2Nfc2VsLmdyaWQocm93PTAsIGNv
:::bHVtbj0wLCBzdGlja3k9J3cnLCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0
:::bl91c2FyX3JlcyA9IHNlbGYuX2JvdG9uKGZhY2MsICdQb25lciBlbiBsYSBVUkwn
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNl
:::bGYuX2FjY2lvbl91c2FyX3Jlc3VsdGFkbykKICAgICAgICAgICAgc2VsZi5idG5f
:::dXNhcl9yZXMuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0ndycsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD0oOCwgMCksIGlwYWR5
:::PTMpCiAgICAgICAgICAgIHNlbGYubGJsX2J1c3EgPSB0ay5MYWJlbCgKICAgICAg
:::ICAgICAgICAgIGZhY2MsIHRleHQ9J0N0cmwrY2xpYzogZWxlZ2lyIHZhcmlhcyDC
:::tyBkb2JsZSBjbGljOiAnCiAgICAgICAgICAgICAgICAndmVybGEgZW4gbGEgVVJM
:::JywgZm9udD1zZWxmLl9mdSgndWknKSwgYW5jaG9yPSdlJykKICAgICAgICAgICAg
:::c2VsZi5sYmxfYnVzcS5ncmlkKHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywg
:::cGFkeD0oOCwgMCkpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogRm9ybWF0byB5
:::IGNhbGlkYWQgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAg
:::ICAgICAgIGdmID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRm9ybWF0byB5
:::IGNhbGlkYWQnLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBnZi5n
:::cmlkKHJvdz00LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAg
:::ICAgICAgc2VsZi5fd2dbJ2dmJ10gPSBnZgogICAgICAgICAgICBnZi5jb2x1bW5j
:::b25maWd1cmUoMSwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxf
:::Zm10J10gPSB0ay5MYWJlbChnZiwgdGV4dD0nRm9ybWF0bzonLCBmb250PUZVRU5U
:::RV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9mbXQnXS5ncmlkKHJvdz0w
:::LCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAg
:::ICAgIHNlbGYuY21iX2Zvcm1hdG8gPSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAg
:::ICAgICBnZiwgdmFsdWVzPVtmWyd0ZXh0byddIGZvciBmIGluIEZPUk1BVE9TLnZh
:::bHVlcygpXSwKICAgICAgICAgICAgICAgIHN0YXRlPSdyZWFkb25seScsIGZvbnQ9
:::RlVFTlRFX1VJLCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAgICAgICAgICAgc2Vs
:::Zi5jbWJfZm9ybWF0by5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdldycs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9
:::NSwgaXBhZHk9MikKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYWwnXSA9IHRr
:::LkxhYmVsKGdmLCB0ZXh0PSdDYWxpZGFkOicsIGZvbnQ9RlVFTlRFX1VJKQogICAg
:::ICAgICAgICBzZWxmLl93Z1snbGJsX2NhbCddLmdyaWQocm93PTEsIGNvbHVtbj0w
:::LCBzdGlja3k9J3cnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5j
:::bWJfY2FsaWRhZCA9IHR0ay5Db21ib2JveCgKICAgICAgICAgICAgICAgIGdmLCBz
:::dGF0ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwgc3R5bGU9J2d4LlRDb21i
:::b2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQuZ3JpZChyb3c9MSwg
:::Y29sdW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIpCiAgICAgICAgICAgIHNl
:::bGYuX3dnWydsYmxfY2FyJ10gPSB0ay5MYWJlbChnZiwgdGV4dD0nQ2FycGV0YTon
:::LCBmb250PUZVRU5URV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYXIn
:::XS5ncmlkKHJvdz0yLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5
:::PTUpCiAgICAgICAgICAgIGZjID0gdGsuRnJhbWUoZ2YpCiAgICAgICAgICAgIGZj
:::LmdyaWQocm93PTIsIGNvbHVtbj0xLCBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5
:::PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydmYyddID0gZmMKICAgICAgICAgICAg
:::ZmMuY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxm
:::LmVudF9jYXJwZXRhID0gdGsuRW50cnkoZmMsIGZvbnQ9RlVFTlRFX1VJLCByZWxp
:::ZWY9J2ZsYXQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgaGlnaGxpZ2h0dGhpY2tuZXNzPTEpCiAgICAgICAgICAgIHNlbGYuZW50X2Nh
:::cnBldGEuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBpcGFkeT00
:::KQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgwLCBBSlVTVEVT
:::WydkZXN0aW5vJ10pCiAgICAgICAgICAgIHNlbGYuYnRuX2NhbWJpYXIgPSBzZWxm
:::Ll9ib3RvbihmYywgJ0NhbWJpYXIuLi4nLCBzZWxmLl9jYW1iaWFyX2NhcnBldGEp
:::CiAgICAgICAgICAgIHNlbGYuYnRuX2NhbWJpYXIuZ3JpZChyb3c9MCwgY29sdW1u
:::PTEsIHBhZHg9KDgsIDApLCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl9h
:::YnJpciA9IHNlbGYuX2JvdG9uKGZjLCAnQWJyaXInLCBzZWxmLl9hYnJpcl9kZXN0
:::aW5vLCB3aWR0aD01KQogICAgICAgICAgICBzZWxmLmJ0bl9hYnJpci5ncmlkKHJv
:::dz0wLCBjb2x1bW49MiwgcGFkeD0oNiwgMCksIGlwYWR5PTMpCgogICAgICAgICAg
:::ICBzZWxmLnZhcl9lbWJlYmVyID0gdGsuQm9vbGVhblZhcih2YWx1ZT1ib29sKEFK
:::VVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAgICBzZWxmLmNo
:::a19lbWJlYmVyID0gdGsuQ2hlY2tidXR0b24oCiAgICAgICAgICAgICAgICBnZiwg
:::dGV4dD0nRW1iZWJlciBjYXLDoXR1bGEsIGFydGlzdGEgeSDDoWxidW0nLAogICAg
:::ICAgICAgICAgICAgdmFyaWFibGU9c2VsZi52YXJfZW1iZWJlciwgZm9udD1GVUVO
:::VEVfVUksIGFuY2hvcj0ndycsCiAgICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQn
:::LCBoaWdobGlnaHR0aGlja25lc3M9MCwgYmQ9MCkKICAgICAgICAgICAgc2VsZi5j
:::aGtfZW1iZWJlci5ncmlkKHJvdz0zLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSdldycsIHBh
:::ZHg9OCwgcGFkeT0oMiwgNikpCiAgICAgICAgICAgICMgdjIuOTogdsOtYSBhbnRp
:::LWJsb3F1ZW8gKGNvb2tpZXMgZGVsIG5hdmVnYWRvciBzaSBZb3VUdWJlCiAgICAg
:::ICAgICAgICMgcGlkZSB2ZXJpZmljYWNpw7NuKQogICAgICAgICAgICBzZWxmLl93
:::Z1snbGJsX2Nvb2tpZXMnXSA9IHRrLkxhYmVsKAogICAgICAgICAgICAgICAgZ2Ys
:::IHRleHQ9J1NpIFlvdVR1YmUgYmxvcXVlYTonLCBmb250PUZVRU5URV9VSSkKICAg
:::ICAgICAgICAgc2VsZi5fd2dbJ2xibF9jb29raWVzJ10uZ3JpZChyb3c9NCwgY29s
:::dW1uPTAsIHN0aWNreT0ndycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuY21i
:::X2Nvb2tpZXMgPSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAgICAgICBnZiwgdmFs
:::dWVzPShbJ0F1dG9tw6F0aWNvIChyZWNvbWVuZGFkbyknXQogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgKyBbJ1VzYXIgY29va2llcyBkZSAnICsgbi5jYXBpdGFs
:::aXplKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvciBuIGluIE5B
:::VkVHQURPUkVTX0NPT0tJRVNdKSwKICAgICAgICAgICAgICAgIHN0YXRlPSdyZWFk
:::b25seScsIGZvbnQ9RlVFTlRFX1VJLCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAg
:::ICAgICAgICAgc2VsZi5jbWJfY29va2llcy5ncmlkKHJvdz00LCBjb2x1bW49MSwg
:::c3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBw
:::YWR4PTgsIHBhZHk9NSwgaXBhZHk9MikKICAgICAgICAgICAgc2VsZi5jbWJfY29v
:::a2llcy5zZXQoJ0F1dG9tw6F0aWNvIChyZWNvbWVuZGFkbyknKQoKICAgICAgICAg
:::ICAgIyAtLS0gZ3J1cG86IGVzdGltYWNpw7NuIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ2UgPSB0ay5MYWJlbEZy
:::YW1lKG1hcmNvLCB0ZXh0PSdFc3RpbWFjacOzbicsIGZvbnQ9RlVFTlRFX1VJLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJk
:::PTEpCiAgICAgICAgICAgIGdlLmdyaWQocm93PTUsIGNvbHVtbj0wLCBzdGlja3k9
:::J2V3JywgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1snZ2UnXSA9IGdlCiAg
:::ICAgICAgICAgIGdlLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAgICAg
:::ICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbiA9IHRrLkxhYmVsKAogICAgICAgICAg
:::ICAgICAgZ2UsIHRleHQ9J0ludHJvZHVjZSB1bmEgVVJMIHkgcHVsc2EgRXN0aW1h
:::ci4nLAogICAgICAgICAgICAgICAgZm9udD1GVUVOVEVfVUksIGFuY2hvcj0ndycp
:::CiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uZ3JpZChyb3c9MCwgY29s
:::dW1uPTAsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcGFkeD04LCBwYWR5PTYpCiAgICAgICAgICAgIHNlbGYuYnRuX2Vz
:::dGltYXIgPSBzZWxmLl9ib3RvbihnZSwgJ0VzdGltYXIgdGFtYW5vJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FjY2lv
:::bl9lc3RpbWFyKQogICAgICAgICAgICBzZWxmLmJ0bl9lc3RpbWFyLmdyaWQocm93
:::PTAsIGNvbHVtbj0xLCBzdGlja3k9J2UnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgcGFkeD04LCBpcGFkeT0zKQoKICAgICAgICAgICAgIyAtLS0g
:::Ym90b25lcyBncmFuZGVzIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLQogICAgICAgICAgICBzZWxmLmJ0bl9kZXNjYXJnYXIgPSBzZWxm
:::Ll9ib3RvbihtYXJjbywgJ0Rlc2NhcmdhciB5IGNvbnZlcnRpcicsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FjY2lv
:::bl9kZXNjYXJnYXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGZ1ZW50ZT1GVUVOVEVfQlROX0csIGFsdG89MikKICAgICAgICAg
:::ICAgc2VsZi5idG5fZGVzY2FyZ2FyLmdyaWQocm93PTYsIGNvbHVtbj0wLCBzdGlj
:::a3k9J2V3JywgcGFkeT0oNywgNCkpCiAgICAgICAgICAgIHNlbGYuYnRuX2NvbXBy
:::b2JhciA9IHNlbGYuX2JvdG9uKAogICAgICAgICAgICAgICAgbWFyY28sICdDb21w
:::cm9iYXIgY2FsaWRhZCBkZSBsYSBjYXJwZXRhJywKICAgICAgICAgICAgICAgIHNl
:::bGYuX2FjY2lvbl9jb21wcm9iYXIsIGZ1ZW50ZT1GVUVOVEVfQlROKQogICAgICAg
:::ICAgICBzZWxmLmJ0bl9jb21wcm9iYXIuZ3JpZChyb3c9NywgY29sdW1uPTAsIHN0
:::aWNreT0nZXcnLCBwYWR5PTMpCgogICAgICAgICAgICAjIC0tLSBlc3RhZG8gKyBi
:::YXJyYSBkZSBwcm9ncmVzbyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8gPSB0ay5MYWJlbChtYXJjbywg
:::dGV4dD0nJywgZm9udD1GVUVOVEVfVUksCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGFuY2hvcj0ndycpCiAgICAgICAgICAgIHNlbGYubGJs
:::X2VzdGFkby5ncmlkKHJvdz04LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9
:::KDQsIDApKQogICAgICAgICAgICBzZWxmLmJhcnJhID0gdHRrLlByb2dyZXNzYmFy
:::KAogICAgICAgICAgICAgICAgbWFyY28sIG1heGltdW09MTAwLCBzdHlsZT0nZ3gu
:::SG9yaXpvbnRhbC5UUHJvZ3Jlc3NiYXInKQogICAgICAgICAgICBzZWxmLmJhcnJh
:::LmdyaWQocm93PTksIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0oMiwgNCkp
:::CgogICAgICAgICAgICAjIC0tLSByZWdpc3RybyAobG9nKSAtLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBzZWxm
:::LnR4dF9sb2cgPSBTY3JvbGxlZFRleHQobWFyY28sIGZvbnQ9RlVFTlRFX0xPRywg
:::aGVpZ2h0PTEwLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgcmVsaWVmPSdmbGF0JywgYmQ9MCwgd3JhcD0nd29yZCcsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGF0ZT0nZGlzYWJsZWQnKQog
:::ICAgICAgICAgICBzZWxmLnR4dF9sb2cuZ3JpZChyb3c9MTAsIGNvbHVtbj0wLCBz
:::dGlja3k9J25zZXcnKQogICAgICAgICAgICBtYXJjby5yb3djb25maWd1cmUoMTAs
:::IHdlaWdodD0xKQogICAgICAgICAgICBmb3IgdGFnLCBjb25mIGluICgKICAgICAg
:::ICAgICAgICAgICAgICAoJ2luZm8nLCB7fSksCiAgICAgICAgICAgICAgICAgICAg
:::KCdncmlzJywge30pLAogICAgICAgICAgICAgICAgICAgICgndGl0dWxvJywge30p
:::LAogICAgICAgICAgICAgICAgICAgICgnb2snLCB7fSksCiAgICAgICAgICAgICAg
:::ICAgICAgKCdhdmlzbycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ2Vycm9y
:::Jywge30pKToKICAgICAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmln
:::dXJlKHRhZywgY29uZikKCiAgICAgICAgICAgICMgc2luY3Jvbml6YXIgdmFsb3Jl
:::cyBndWFyZGFkb3MKICAgICAgICAgICAgZm10ID0gQUpVU1RFUy5nZXQoJ2Zvcm1h
:::dG8nLCAnQUFDJykKICAgICAgICAgICAgaWYgZm10IG5vdCBpbiBGT1JNQVRPUzoK
:::ICAgICAgICAgICAgICAgIGZtdCA9ICdBQUMnCiAgICAgICAgICAgIHNlbGYuY21i
:::X2Zvcm1hdG8uc2V0KEZPUk1BVE9TW2ZtdF1bJ3RleHRvJ10pCiAgICAgICAgICAg
:::IHNlbGYuX3JlY2FyZ2FyX2NhbGlkYWRlcyhmbXQsIEFKVVNURVMuZ2V0KCdjYWxp
:::ZGFkJykpCiAgICAgICAgICAgIGNvb2tpZXMgPSBzdHIoQUpVU1RFUy5nZXQoJ2Nv
:::b2tpZXMnLCAnJykgb3IgJycpLnN0cmlwKCkubG93ZXIoKQogICAgICAgICAgICBp
:::ZiBjb29raWVzIGluIE5BVkVHQURPUkVTX0NPT0tJRVM6CiAgICAgICAgICAgICAg
:::ICBzZWxmLmNtYl9jb29raWVzLnNldCgnVXNhciBjb29raWVzIGRlICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgY29va2llcy5jYXBpdGFs
:::aXplKCkpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLmNt
:::Yl9jb29raWVzLnNldCgnQXV0b23DoXRpY28gKHJlY29tZW5kYWRvKScpCiAgICAg
:::ICAgICAgICMgcmVnaXN0cmFyIGNvbWJvYm94IHR0ayAoZWwgaW52ZW50YXJpbyBk
:::ZSBmdWVudGVzIGxvcyBzYWx0YSkKICAgICAgICAgICAgc2VsZi5fcmVnX2YgKz0g
:::Wyh3LCAndWknKSBmb3IgdyBpbgogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::KHNlbGYuY21iX3RlbWEsIHNlbGYuY21iX2Zvcm1hdG8sCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZCwgc2VsZi5jbWJfY29va2ll
:::cyldCiAgICAgICAgICAgICMgdjIuMjY6IGludmVudGFyaW8gZGUgZnVlbnRlcyBk
:::ZSBsYSB2ZW50YW5hIHByaW5jaXBhbAogICAgICAgICAgICBzZWxmLl9yZWdpc3Ry
:::YXJfZnVlbnRlcygpCiAgICAgICAgICAgICMgdjIuMjc6IHJlY3VwZXJhciBlbCBl
:::c3RhZG8gZ3VhcmRhZG8gZGVsIGJ1c2NhZG9yCiAgICAgICAgICAgIHNlbGYuX3Zl
:::cl9idXNjYWRvcihub3QgQUpVU1RFUy5nZXQoJ2J1c2NhZG9yX29jdWx0bycsIEZh
:::bHNlKSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gaGVscGVycyB3aWRnZXRzCiAgICAgICAgZGVmIF9i
:::b3RvbihzZWxmLCBwYWRyZSwgdGV4dG8sIGNtZCwgd2lkdGg9Tm9uZSwgZnVlbnRl
:::PU5vbmUsCiAgICAgICAgICAgICAgICAgICBhbHRvPTEpOgogICAgICAgICAgICBp
:::ZiBmdWVudGUgaXMgTm9uZToKICAgICAgICAgICAgICAgIGZ1ZW50ZSA9IHNlbGYu
:::X2Z1KCdidG4nKQogICAgICAgICAgICBiID0gdGsuQnV0dG9uKHBhZHJlLCB0ZXh0
:::PXRleHRvLCBjb21tYW5kPWNtZCwgZm9udD1mdWVudGUsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgcmVsaWVmPSdmbGF0JywgYmQ9MCwgY3Vyc29yPSdoYW5kMics
:::IGhlaWdodD1hbHRvLAogICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWZv
:::cmVncm91bmQ9JyNmZmZmZmYnLCB0YWtlZm9jdXM9MCkKICAgICAgICAgICAgaWYg
:::d2lkdGg6CiAgICAgICAgICAgICAgICBiLmNvbmZpZ3VyZSh3aWR0aD13aWR0aCkK
:::ICAgICAgICAgICAgYi5iaW5kKCc8RW50ZXI+JywgbGFtYmRhIGUsIHc9Yjogdy5j
:::b25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz1URU1BU1tzZWxmLl90ZW1hX2Fj
:::dHVhbF1bJ2JvdG9uX2FjdCddKSkKICAgICAgICAgICAgYi5iaW5kKCc8TGVhdmU+
:::JywgbGFtYmRhIGUsIHc9Yjogdy5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBi
:::Zz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ2JvdG9uJ10pKQogICAgICAgICAg
:::ICBzZWxmLl9idG5zLmFwcGVuZChiKQogICAgICAgICAgICByZXR1cm4gYgoKICAg
:::ICAgICBkZWYgX3BvbmVyX3BsYWNlaG9sZGVyKHNlbGYpOgogICAgICAgICAgICBp
:::ZiBub3Qgc2VsZi5lbnRfdXJsLmdldCgpOgogICAgICAgICAgICAgICAgc2VsZi5f
:::ZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAgICAgICAgICAgICAgICBzZWxmLmVudF91
:::cmwuaW5zZXJ0KDAsIFBMQUNFSE9MREVSX1VSTCkKCiAgICAgICAgZGVmIF9saW1w
:::aWFyX3VybChzZWxmKToKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgw
:::LCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmZvY3VzX3NldCgpCgog
:::ICAgICAgIGRlZiBfcGVnYXJfdXJsKHNlbGYpOgogICAgICAgICAgICAiIiJ2Mi4x
:::MjogcGVnYSBlbiBlbCBjYW1wbyBsYSBVUkwgY29waWFkYSBhbCBwb3J0YXBhcGVs
:::ZXMuCiAgICAgICAgICAgIFNpIGVsIHBvcnRhcGFwZWxlcyB0cmFlIHRleHRvIGNv
:::biB1biBlbmxhY2UgZGVudHJvIChwLiBlai4KICAgICAgICAgICAgJ21pcmEgZXN0
:::byBodHRwczovLy4uLicpLCBzZSBxdWVkYSBzb2xvIGNvbiBlbCBlbmxhY2UuIiIi
:::CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRleHRvID0gKHNlbGYu
:::Y2xpcGJvYXJkX2dldCgpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICB0ZXh0byA9ICcnCiAgICAgICAg
:::ICAgIGlmIG5vdCB0ZXh0bzoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRWwg
:::cG9ydGFwYXBlbGVzIGVzdMOhIHZhY8OtbyBvIG5vIHRpZW5lIHRleHRvLicsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgICAg
:::IHJldHVybgogICAgICAgICAgICBtID0gcmUuc2VhcmNoKHInaHR0cHM/Oi8vW15c
:::cyJcJ10rJywgdGV4dG8sIHJlLkkpCiAgICAgICAgICAgIGlmIG06CiAgICAgICAg
:::ICAgICAgICB0ZXh0byA9IG0uZ3JvdXAoMCkKICAgICAgICAgICAgc2VsZi5lbnRf
:::dXJsLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmlu
:::c2VydCgwLCB0ZXh0bykKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIg
:::PSBGYWxzZQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIo
:::KQogICAgICAgICAgICBzZWxmLmVudF91cmwuZm9jdXNfc2V0KCkKCiAgICAgICAg
:::ZGVmIF9yZXNldF91cmwoc2VsZik6CiAgICAgICAgICAgICIiIkRlamEgZWwgY2Ft
:::cG8gZGUgVVJMIHZhY8OtbyBjb24gc3UgcGxhY2Vob2xkZXIgKHRyYXMgdW4gw6l4
:::aXRvKS4iIiIKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5k
:::JykKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAgICAg
:::ICAgICAgIHNlbGYuX3BvbmVyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2Vs
:::Zi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKCiAgICAgICAgIyAtLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gYsO6c3F1ZWRhICh2Mi4yNikKICAgICAg
:::ICBkZWYgX3BvbmVyX3BoX2J1c3Eoc2VsZik6CiAgICAgICAgICAgIGlmIG5vdCBz
:::ZWxmLmVudF9idXNxLmdldCgpOgogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGhf
:::YnVzcSA9IFRydWUKICAgICAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuaW5zZXJ0
:::KDAsIFBMQUNFSE9MREVSX0JVU1EpCiAgICAgICAgICAgICAgICBzZWxmLl9yZWZy
:::ZXNjYXJfcGhfYnVzcSgpCgogICAgICAgIGRlZiBfcmVmcmVzY2FyX3BoX2J1c3Eo
:::c2VsZik6CiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0K
:::ICAgICAgICAgICAgaWYgZ2V0YXR0cihzZWxmLCAnX2VuX3BoX2J1c3EnLCBGYWxz
:::ZSk6CiAgICAgICAgICAgICAgICBzZWxmLmVudF9idXNxLmNvbmZpZ3VyZShmZz10
:::WydwbGFjZWhvbGRlciddKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAg
:::ICAgc2VsZi5lbnRfYnVzcS5jb25maWd1cmUoZmc9dFsndGV4dG8nXSkKCiAgICAg
:::ICAgZGVmIF9saW1waWFyX2J1c3Eoc2VsZik6CiAgICAgICAgICAgIHNlbGYuZW50
:::X2J1c3EuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLl9lbl9waF9i
:::dXNxID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BoX2J1c3Eo
:::KQogICAgICAgICAgICBzZWxmLmVudF9idXNxLmZvY3VzX3NldCgpCgogICAgICAg
:::ICMgLS0tLS0tLS0tLS0tLS0tLS0tLSBjb2xhcHNhciBlbCBidXNjYWRvciAodjIu
:::MjcpCiAgICAgICAgZGVmIF92ZXJfYnVzY2Fkb3Ioc2VsZiwgdmlzaWJsZSk6CiAg
:::ICAgICAgICAgICIiIk11ZXN0cmEgdSBvY3VsdGEgZWwgZ3J1cG8gZGVsIGJ1c2Nh
:::ZG9yIGRlIGNhbmNpb25lcy4KICAgICAgICAgICAgZ3JpZF9yZW1vdmUgcmVjdWVy
:::ZGEgbGEgcG9zaWNpb24sIGFzaSBxdWUgZ3JpZCgpIGxhIHJlc3RhdXJhCiAgICAg
:::ICAgICAgIHRhbCBjdWFsIGFsIHZvbHZlciBhIG1vc3RyYXJsby4gRWwgZXN0YWRv
:::IHNlIGd1YXJkYSBlbgogICAgICAgICAgICBhanVzdGVzLmpzb24gKGJ1c2NhZG9y
:::X29jdWx0bykuIiIiCiAgICAgICAgICAgIGdiID0gc2VsZi5fd2cuZ2V0KCdnYicp
:::CiAgICAgICAgICAgIGlmIGdiIGlzIE5vbmU6CiAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgaWYgdmlzaWJsZToKICAgICAgICAgICAgICAgIGdiLmdy
:::aWQoKQogICAgICAgICAgICAgICAgc2VsZi5idG5fYnVzcV90b2dnbGUuY29uZmln
:::dXJlKHRleHQ9J09jdWx0YXIgYnVzY2Fkb3InKQogICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgZ2IuZ3JpZF9yZW1vdmUoKQogICAgICAgICAgICAgICAg
:::c2VsZi5idG5fYnVzcV90b2dnbGUuY29uZmlndXJlKHRleHQ9J01vc3RyYXIgYnVz
:::Y2Fkb3InKQoKICAgICAgICBkZWYgX2FsdGVybmFyX2J1c2NhZG9yKHNlbGYpOgog
:::ICAgICAgICAgICBvY3VsdGFyID0gbm90IGJvb2woQUpVU1RFUy5nZXQoJ2J1c2Nh
:::ZG9yX29jdWx0bycsIEZhbHNlKSkKICAgICAgICAgICAgQUpVU1RFU1snYnVzY2Fk
:::b3Jfb2N1bHRvJ10gPSBvY3VsdGFyCiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3Rl
:::cygpCiAgICAgICAgICAgIHNlbGYuX3Zlcl9idXNjYWRvcihub3Qgb2N1bHRhcikK
:::CiAgICAgICAgZGVmIF9vbl9idXNxX2luKHNlbGYsIF9lPU5vbmUpOgogICAgICAg
:::ICAgICBpZiBnZXRhdHRyKHNlbGYsICdfZW5fcGhfYnVzcScsIEZhbHNlKToKICAg
:::ICAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuZGVsZXRlKDAsICdlbmQnKQogICAg
:::ICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IEZhbHNlCiAgICAgICAgICAg
:::ICAgICBzZWxmLl9yZWZyZXNjYXJfcGhfYnVzcSgpCgogICAgICAgIGRlZiBfb25f
:::YnVzcV9vdXQoc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGlmIG5vdCBzZWxm
:::LmVudF9idXNxLmdldCgpOgogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVz
:::cSA9IFRydWUKICAgICAgICAgICAgICAgIHNlbGYuX3BvbmVyX3BoX2J1c3EoKQoK
:::ICAgICAgICBkZWYgX2J1c3F1ZWRhX3ZhbGlkYShzZWxmKToKICAgICAgICAgICAg
:::aWYgZ2V0YXR0cihzZWxmLCAnX2VuX3BoX2J1c3EnLCBGYWxzZSk6CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9sb2coJ0VzY3JpYmUgYW50ZXMgZWwgbm9tYnJlIGRlIGxh
:::IGNhbmNpw7NuIGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdidXNjYXIu
:::JywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAg
:::ICAgIHEgPSBzZWxmLmVudF9idXNxLmdldCgpLnN0cmlwKCkKICAgICAgICAgICAg
:::aWYgbm90IHE6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0xhIGLDunNxdWVk
:::YSBlc3TDoSB2YWPDrWEuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVy
:::biBOb25lCiAgICAgICAgICAgIHJldHVybiBxCgogICAgICAgIGRlZiBfYWNjaW9u
:::X2J1c2NhcihzZWxmKToKICAgICAgICAgICAgcSA9IHNlbGYuX2J1c3F1ZWRhX3Zh
:::bGlkYSgpCiAgICAgICAgICAgIGlmIG5vdCBxOgogICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICAjIHYy
:::LjI4OiB5YSBOTyBzZSBleGlnZSB5dC1kbHAgcGFyYSBidXNjYXIg4oCUIGxhIHJ1
:::dGEgcsOhcGlkYQogICAgICAgICAgICAjIChBUEkgaW50ZXJuYSBkZSBNdXNpYykg
:::bm8gbG8gbmVjZXNpdGE7IHNvbG8gbG9zIHJlc3BhbGRvcwogICAgICAgICAgICBz
:::ZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fYnVzY2FyLCB7J3EnOiBxfSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnQnVzY2FuZG8gZW4gWW91VHViZSBNdXNpYy4u
:::LicsICdidXNxdWVkYScpCgogICAgICAgIGRlZiBfaGlsb19idXNjYXIoc2VsZiwg
:::Y2ZnKToKICAgICAgICAgICAgIiIidjIuMjg6IGJ1c2NhIENBTkNJT05FUyBlbiBZ
:::b3VUdWJlIE11c2ljLiBSdXRhIFJBUElEQSBwb3IKICAgICAgICAgICAgbGEgQVBJ
:::IGludGVybmEgKElubmVyVHViZSk6IHVuYSBwZXRpY2lvbiwgfjEgcyAoYW50ZXMg
:::aWJhbgogICAgICAgICAgICAxMC0zMCBzIHBvcnF1ZSB5dC1kbHAgZXh0cmFpYSBs
:::YSBwYWdpbmEgd2ViIGRlIE11c2ljKS4gU2kKICAgICAgICAgICAgbGEgcnV0YSBy
:::YXBpZGEgbm8gcmVzcG9uZGUsIHJlc3BhbGRvIHBvciBsYSBwYWdpbmEgd2ViIGRl
:::CiAgICAgICAgICAgIE11c2ljIGNvbiB5dC1kbHAgeSwgc2kgdGFtcG9jbyBoYXkg
:::bmFkYSwgcmVpbnRlbnRhIGVuCiAgICAgICAgICAgIFlvdVR1YmUgKHl0c2VhcmNo
:::KSBwYXJhIG5vIGRlamFyIGFsIHVzdWFyaW8gc2luIHJlc3VsdGFkb3MuCiAgICAg
:::ICAgICAgIElNUE9SVEFOVEU6IFNJRU1QUkUgdGVybWluYSBwb25pZW5kbyAoJ2Zp
:::bicsJ2J1c3F1ZWRhJywuLi4pCiAgICAgICAgICAgIGVuIGxhIGNvbGEgKHYyLjI3
:::IG5vIGxvIHBvbmlhIHkgbG9zIGJvdG9uZXMgcXVlZGFiYW4KICAgICAgICAgICAg
:::YmxvcXVlYWRvcyBwYXJhIHNpZW1wcmUgdHJhcyBsYSBwcmltZXJhIGJ1c3F1ZWRh
:::KS4iIiIKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAg
:::ZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgo
:::J2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgcSA9IHN0cihjZmdbJ3EnXSkKICAg
:::ICAgICAgICAgbyA9IHsncXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3MnOiBUcnVl
:::LAogICAgICAgICAgICAgICAgICdleHRyYWN0X2ZsYXQnOiBUcnVlLCAnc29ja2V0
:::X3RpbWVvdXQnOiAzMCwKICAgICAgICAgICAgICAgICAnbG9nZ2VyJzogUkVHSVNU
:::Uk8sICdza2lwX2Rvd25sb2FkJzogVHJ1ZX0KICAgICAgICAgICAgX2FudGlfYm90
:::KG8pCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGl0ZW1zID0gW10K
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB0MCA9IHRp
:::bWUudGltZSgpCiAgICAgICAgICAgICAgICAgICAgbG9nKCdCdXNjYW5kbyDCqycg
:::KyBxWzo2MF0gKyAnwrsgZW4gWW91VHViZSBNdXNpYy4uLicsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdncmlzJykKICAgICAgICAgICAgICAgICAgICBpdGVtcyA9
:::IF9idXNjYXJfeXRtX3JhcGlkYShxKQogICAgICAgICAgICAgICAgICAgIGxvZyhm
:::Jyh7dGltZS50aW1lKCkgLSB0MDouMWZ9IHMpJywgJ2dyaXMnKQogICAgICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgICAg
:::IGxvZygnTGEgcnV0YSByw6FwaWRhIGRlIE11c2ljIG5vIHJlc3BvbmRpw7MgKCcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgKyBzZWxmLl9tc2dfZXJyb3IoZSlbOjkw
:::XQogICAgICAgICAgICAgICAgICAgICAgICArICcpOyBwcnVlYm8gcG9yIGxhIHbD
:::rWEgd2ViLi4uJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIGlmIG5vdCBpdGVt
:::cyBhbmQgWVRfRExQIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgICAgICAgICAgdXJsX20gPSAoJ2h0dHBzOi8vbXVz
:::aWMueW91dHViZS5jb20vc2VhcmNoP3E9JwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICArIHF1b3RlX3BsdXMocSkKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgKyAnJnNwPScgKyBTUF9DQU5DSU9ORVNfWVRNKQogICAgICAg
:::ICAgICAgICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRs
:::OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0
:::X2luZm8odXJsX20sIGRvd25sb2FkPUZhbHNlKQogICAgICAgICAgICAgICAgICAg
:::ICAgICBpdGVtcyA9IF9pdGVtc19kZV9idXNxdWVkYShpbmZvKQogICAgICAgICAg
:::ICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgbG9nKCdZb3VUdWJlIE11c2ljIG5vIHJlc3BvbmRpw7MgKCcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICsgc2VsZi5fbXNnX2Vycm9yKGUpWzo5
:::MF0gKyAnKS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgIGlmIGl0ZW1z
:::IGFuZCBhbnkobm90IGl0WydjYW5hbCddIGZvciBpdCBpbiBpdGVtcyk6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgICMgdjIuMjc6IHJlbGxlbmFyIGVsIGNhbmFsIHF1
:::ZSBsYSBiw7pzcXVlZGEgcGxhbmEKICAgICAgICAgICAgICAgICAgICAgICAgIyBk
:::ZSBNdXNpYyBubyB0cmFlIChvZW1iZWQgcMO6YmxpY28sIGVuIHBhcmFsZWxvLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAjIGJlc3QtZWZmb3J0OyBsYSBydXRhIHLD
:::oXBpZGEgeWEgdHJhZSBlbCBjYW5hbCkKICAgICAgICAgICAgICAgICAgICAgICAg
:::X2NvbXBsZXRhcl9jYW5hbGVzKGl0ZW1zWzoxMl0pCiAgICAgICAgICAgICAgICBp
:::ZiBub3QgaXRlbXMgYW5kIFlUX0RMUCBpcyBub3QgTm9uZToKICAgICAgICAgICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygnUHJ1ZWJv
:::IGxhIGLDunNxdWVkYSBlbiBZb3VUdWJlLi4uJywgJ2dyaXMnKQogICAgICAgICAg
:::ICAgICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2lu
:::Zm8oJ3l0c2VhcmNoMTI6JyArIHEsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBkb3dubG9hZD1GYWxzZSkKICAgICAg
:::ICAgICAgICAgICAgICAgICAgaXRlbXMgPSBfaXRlbXNfZGVfYnVzcXVlZGEoaW5m
:::bykKICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAg
:::ICAgICAgICAgICAgICAgICAgICAgIGxvZygnTGEgYsO6c3F1ZWRhIGZhbGzDszog
:::JyArIHNlbGYuX21zZ19lcnJvcihlKSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIF9lc19ibG9x
:::dWVvX2JvdChzdHIoZSkpOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgbG9n
:::KCdZb3VUdWJlIHBpZGnDsyB2ZXJpZmljYWNpw7NuIGEgbGEgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdiw7pzcXVlZGE6IGVuIMKrU2kgWW91VHVi
:::ZSBibG9xdWVhOsK7ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::ZWxpZ2UgVXNhciBjb29raWVzIGRlIHR1IG5hdmVnYWRvciB5ICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAncmVpbnRlbnRhLicsICdncmlzJykKICAg
:::ICAgICAgICAgICAgIGVsaWYgbm90IGl0ZW1zOgogICAgICAgICAgICAgICAgICAg
:::IGxvZygnU2luIHJlc3BhbGRvOiB5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvIChz
:::b2xvICcKICAgICAgICAgICAgICAgICAgICAgICAgJ2Rlc2NhcmdhcykuIEVqZWN1
:::dGEgZWwgaW5zdGFsYWRvciBzaSBxdWllcmVzICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ3RhbWJpw6luIGVsIHJlc3BhbGRvIHBvciBsYSB2w61hIHdlYi4nLCAn
:::Z3JpcycpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBp
:::dGVtc1s6MTJdLCBxKSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBl
:::OiAgIyBuYWRhIGRlYmUgZGVqYXIgbGEgVUkgY29sZ2FkYQogICAgICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgJ0Vy
:::cm9yIGluZXNwZXJhZG8gZW4gbGEgYsO6c3F1ZWRhOiAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICsgc2VsZi5fbXNnX2Vycm9yKGUpLCAnZXJyb3InKSkK
:::ICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBbXSwg
:::cSkpCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICAgICAgICAgIHBhc3MKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAg
:::ICAgIGNvbGEucHV0KCgnZmluJywgJ2J1c3F1ZWRhJywgVHJ1ZSwgJycpKQoKICAg
:::ICAgICBkZWYgX21vc3RyYXJfcmVzdWx0YWRvcyhzZWxmLCBpdGVtcywgY29uc3Vs
:::dGEpOgogICAgICAgICAgICAjIHYyLjI3OiBzaSBlbCBidXNjYWRvciBlc3RhYmEg
:::Y29sYXBzYWRvLCBzZSB2dWVsdmUgYSBtb3N0cmFyCiAgICAgICAgICAgIGlmIGl0
:::ZW1zIGFuZCBBSlVTVEVTLmdldCgnYnVzY2Fkb3Jfb2N1bHRvJyk6CiAgICAgICAg
:::ICAgICAgICBBSlVTVEVTWydidXNjYWRvcl9vY3VsdG8nXSA9IEZhbHNlCiAgICAg
:::ICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICAgICAgc2Vs
:::Zi5fdmVyX2J1c2NhZG9yKFRydWUpCiAgICAgICAgICAgIHNlbGYuX3Jlc3VsdGFk
:::b3NfYnVzcSA9IGl0ZW1zCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuZGVsZXRl
:::KCpzZWxmLnRydl9idXNxLmdldF9jaGlsZHJlbigpKQogICAgICAgICAgICBmb3Ig
:::aSwgaXQgaW4gZW51bWVyYXRlKGl0ZW1zKToKICAgICAgICAgICAgICAgIGR1ciA9
:::IGZtdF90aWVtKGl0WydkdXInXSkgaWYgaXQuZ2V0KCdkdXInKSBlbHNlICfigJQn
:::CiAgICAgICAgICAgICAgICBzZWxmLnRydl9idXNxLmluc2VydCgnJywgJ2VuZCcs
:::IGlpZD1zdHIoaSksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICB2YWx1ZXM9KGl0LmdldCgndGl0dWxvJywgJz8nKSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaXQuZ2V0KCdjYW5hbCcpIG9y
:::ICfigJQnLCBkdXIpKQogICAgICAgICAgICBpZiBpdGVtczoKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2xvZyhmJ3tsZW4oaXRlbXMpfSByZXN1bHRhZG9zIHBhcmEgwqt7
:::Y29uc3VsdGF9wrs6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAnc2VsZWNj
:::aW9uYSB1bmEgKG8gdmFyaWFzIGNvbiBDdHJsK2NsaWMpIHkgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdwdWxzYSDCq0Rlc2NhcmdhciBzZWxlY2Npb25hZGFz
:::wrsuIERvYmxlIGNsaWMgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdwb25l
:::IGxhIFVSTCBhcnJpYmEgeSBNQU5Uw4lOIGVsIGNsaWMgMyBzICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnc29icmUgdW5hIGZpbGEgcGFyYSBhYnJpcmxhIGVu
:::IHR1IG5hdmVnYWRvci4nLAogICAgICAgICAgICAgICAgICAgICAgICAgICdvaycp
:::CiAgICAgICAgICAgICAgICBzZWxmLnRydl9idXNxLnNlbGVjdGlvbl9zZXQoJzAn
:::KQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdT
:::aW4gcmVzdWx0YWRvcy4gUHJ1ZWJhIGNvbiBvdHJhcyBwYWxhYnJhcy4nLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCgogICAgICAgIGRlZiBfZmls
:::YXNfc2VsZWNjaW9uYWRhcyhzZWxmKToKICAgICAgICAgICAgIiIiVVJMcyBkZSBs
:::YXMgZmlsYXMgZWxlZ2lkYXMgZGVsIGFyYm9sIGRlIGJ1c3F1ZWRhLiIiIgogICAg
:::ICAgICAgICB1cmxzID0gW10KICAgICAgICAgICAgZm9yIGlpZCBpbiBzZWxmLnRy
:::dl9idXNxLnNlbGVjdGlvbigpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgICAgIHVybHMuYXBwZW5kKHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtp
:::bnQoaWlkKV1bJ3VybCddKQogICAgICAgICAgICAgICAgZXhjZXB0IChLZXlFcnJv
:::ciwgSW5kZXhFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICAgICAg
:::cGFzcwogICAgICAgICAgICByZXR1cm4gdXJscwoKICAgICAgICBkZWYgX2FjY2lv
:::bl9kZXNjX3NlbGVjY2lvbihzZWxmKToKICAgICAgICAgICAgdXJscyA9IHNlbGYu
:::X2ZpbGFzX3NlbGVjY2lvbmFkYXMoKQogICAgICAgICAgICBpZiBub3QgdXJsczoK
:::ICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnU2VsZWNjaW9uYSBhbnRlcyB1bmEg
:::Y2FuY2nDs24gZGUgbGEgbGlzdGEgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICcoQ3RybCtjbGljIHBhcmEgdmFyaWFzKS4nLCAnYXZpc28nKQogICAgICAgICAg
:::ICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAg
:::ICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAgICAgICAgIHNlbGYuX2xv
:::ZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSBlbCAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2luc3RhbGFkb3IgcGFyYSBpbnN0YWxhcmxv
:::LicsICdlcnJvcicpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAg
:::biA9IGxlbih1cmxzKQogICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hp
:::bG9fZGVzY2FyZ2FyLCB7J2xvdGUnOiB1cmxzfSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmJ0Rlc2NhcmdhbmRvIHtufSBjYW5jacOzbihlcykgZGUgbGEgYsO6
:::c3F1ZWRhLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAgICAnZGVzY2FyZ2En
:::KQoKICAgICAgICBkZWYgX2FjY2lvbl91c2FyX3Jlc3VsdGFkbyhzZWxmLCBfZT1O
:::b25lKToKICAgICAgICAgICAgc2VsID0gc2VsZi50cnZfYnVzcS5zZWxlY3Rpb24o
:::KQogICAgICAgICAgICBpZiBub3Qgc2VsOgogICAgICAgICAgICAgICAgc2VsZi5f
:::bG9nKCdTZWxlY2Npb25hIHVuYSBjYW5jacOzbiBkZSBsYSBsaXN0YSBwcmltZXJv
:::LicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAg
:::ICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBp
:::dCA9IHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtpbnQoc2VsWzBdKV0KICAgICAgICAg
:::ICAgZXhjZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwgVmFsdWVFcnJvcik6CiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRl
:::bGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmluc2VydCgw
:::LCBpdFsndXJsJ10pCiAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0g
:::RmFsc2UKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkK
:::ICAgICAgICAgICAgc2VsZi5fbG9nKCdVUkwgcHVlc3RhOiAnICsgc3RyKGl0Lmdl
:::dCgndGl0dWxvJykgb3IgJycpLCAnZ3JpcycpCgogICAgICAgIGRlZiBfb25fZG9i
:::bGVfY2xpY2tfcmVzKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBzZWxmLl9h
:::Y2Npb25fdXNhcl9yZXN1bHRhZG8oKQoKICAgICAgICAjIC0tLS0tLS0tIG1hbnRl
:::bmVyIGVsIGNsaWMgMyBzIC0+IGFicmlyIGVuIGVsIG5hdmVnYWRvciAodjIuMjgp
:::CiAgICAgICAgZGVmIF9vbl9wcmVzc19yZXMoc2VsZiwgZSk6CiAgICAgICAgICAg
:::ICIiIkNsaWNrIGl6cXVpZXJkbyBQVUxTQURPIHNvYnJlIHVuYSBmaWxhOiBhcnJh
:::bmNhIGxhIGN1ZW50YQogICAgICAgICAgICBhdHJhcyBkZSAzIHMuIEFsIHNvbHRh
:::ciBhbnRlcyBkZSB0aWVtcG8gc2UgY2FuY2VsYS4iIiIKICAgICAgICAgICAgc2Vs
:::Zi5fY2FuY2VsYXJfbWFudGVuZXIoKQogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICAjIGlkZW50aWZ5KCdyZWdpb24nLCAuLi4pIGRldnVlbHZlIGVsIFRF
:::WFRPICdjZWxsJy8naGVhZGluZycKICAgICAgICAgICAgICAgIHJlZ2lvbiA9IHNl
:::bGYudHJ2X2J1c3EuaWRlbnRpZnkoJ3JlZ2lvbicsIGUueCwgZS55KQogICAgICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcmV0dXJuCiAg
:::ICAgICAgICAgIGlpZCA9IHNlbGYudHJ2X2J1c3EuaWRlbnRpZnlfcm93KGUueSkK
:::ICAgICAgICAgICAgaWYgcmVnaW9uICE9ICdjZWxsJyBvciBub3QgaWlkOgogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgIGl0ID0gc2VsZi5fcmVzdWx0YWRvc19idXNxW2ludChpaWQpXQogICAgICAg
:::ICAgICBleGNlcHQgKEtleUVycm9yLCBJbmRleEVycm9yLCBWYWx1ZUVycm9yKToK
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB1cmwgPSBzdHIoaXQu
:::Z2V0KCd1cmwnKSBvciAnJykKICAgICAgICAgICAgaWYgbm90IHVybC5zdGFydHN3
:::aXRoKCdodHRwJyk6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAg
:::c2VsZi5faG9sZF9paWQgPSBpaWQKICAgICAgICAgICAgc2VsZi5faG9sZF91cmwg
:::PSB1cmwKICAgICAgICAgICAgc2VsZi5faG9sZF90aXR1bG8gPSBzdHIoaXQuZ2V0
:::KCd0aXR1bG8nKSBvciAnJykKICAgICAgICAgICAgc2VsZi5faG9sZF9zZWcgPSAz
:::CiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gVHJ1ZQogICAgICAgICAg
:::ICBzZWxmLl9ob2xkX2FmdGVyID0gc2VsZi5hZnRlcigxMDAwLCBzZWxmLl9tYW50
:::ZW5lcl90aWMpCgogICAgICAgIGRlZiBfbWFudGVuZXJfdGljKHNlbGYpOgogICAg
:::ICAgICAgICAiIiJVbiB0aWMgcG9yIHNlZ3VuZG8gbWllbnRyYXMgZWwgY2xpY2sg
:::c2lndWUgcHVsc2Fkby4iIiIKICAgICAgICAgICAgc2VsZi5faG9sZF9hZnRlciA9
:::IE5vbmUKICAgICAgICAgICAgaWYgbm90IHNlbGYuX2hvbGRfYWN0aXZvOgogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2hvbGRfc2VnIC09
:::IDEKICAgICAgICAgICAgaWYgc2VsZi5faG9sZF9zZWcgPD0gMDoKICAgICAgICAg
:::ICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gRmFsc2UKICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICB3ZWJicm93c2VyLm9wZW5fbmV3X3Rh
:::YihzZWxmLl9ob2xkX3VybCkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b24gYXMgZXg6CiAgICAgICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdObyBzZSBw
:::dWRvIGFicmlyIGVsIG5hdmVnYWRvcjogJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICArIHNlbGYuX21zZ19lcnJvcihleCksICdhdmlzbycpCiAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0
:::by4nKQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAg
:::c2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdBYmllcnRhIGVuIGVsIG5h
:::dmVnYWRvci4nKQogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdBYmllcnRhIGVu
:::IHR1IG5hdmVnYWRvcjogJyArIHNlbGYuX2hvbGRfdGl0dWxvLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdvaycpCiAgICAgICAgICAgICAgICByZXR1cm4KICAg
:::ICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSgKICAgICAgICAgICAg
:::ICAgIHRleHQ9J1NpZ3VlIHB1bHNhbmRvLi4uIHNlIGFicmUgZW4gZWwgbmF2ZWdh
:::ZG9yIGVuICcKICAgICAgICAgICAgICAgICAgICAgKyBzdHIoc2VsZi5faG9sZF9z
:::ZWcpICsgJyBzJykKICAgICAgICAgICAgc2VsZi5faG9sZF9hZnRlciA9IHNlbGYu
:::YWZ0ZXIoMTAwMCwgc2VsZi5fbWFudGVuZXJfdGljKQoKICAgICAgICBkZWYgX2Nh
:::bmNlbGFyX21hbnRlbmVyKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxmLl9ob2xk
:::X2FmdGVyIGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuYWZ0ZXJfY2FuY2VsKHNlbGYuX2hvbGRfYWZ0ZXIp
:::CiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBO
:::b25lCiAgICAgICAgICAgICAgICAjIHNlIHNvbHRvIGFudGVzIGRlIGxvcyAzIHM6
:::IGRldm9sdmVyIGVsIGVzdGFkbwogICAgICAgICAgICAgICAgaWYgbm90IHNlbGYu
:::X29jdXBhZG86CiAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNv
:::bmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQogICAgICAgICAgICBzZWxmLl9ob2xkX2Fj
:::dGl2byA9IEZhbHNlCgogICAgICAgIGRlZiBfb25fcmVsZWFzZV9yZXMoc2VsZiwg
:::X2U9Tm9uZSk6CiAgICAgICAgICAgIHNlbGYuX2NhbmNlbGFyX21hbnRlbmVyKCkK
:::CiAgICAgICAgZGVmIF9vbl9tb3Rpb25fcmVzKHNlbGYsIGUpOgogICAgICAgICAg
:::ICAjIHNpIGVsIGRlZG8gc2UgZGVzbGl6YSBhIE9UUkEgZmlsYSwgc2UgY2FuY2Vs
:::YTsgbW92ZXJzZQogICAgICAgICAgICAjIGRlbnRybyBkZSBsYSBtaXNtYSBmaWxh
:::IG5vIHJvbXBlIGxhIGN1ZW50YQogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2Fj
:::dGl2byBhbmQgc2VsZi5faG9sZF9paWQ6CiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgaWYgc2VsZi50cnZfYnVzcS5pZGVudGlmeV9yb3co
:::ZS55KSAhPSBzZWxmLl9ob2xkX2lpZDoKICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5fY2FuY2VsYXJfbWFudGVuZXIoKQogICAgICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBzZWxmLl9jYW5jZWxhcl9t
:::YW50ZW5lcigpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRlbWEKICAgICAgICBkZWYgX2FwbGljYXJf
:::dGVtYShzZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0
:::dWFsXQogICAgICAgICAgICB3ID0gc2VsZi5fd2cKICAgICAgICAgICAgc2VsZi5j
:::b25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9yIG5vbWJyZSBp
:::biAoJ21hcmNvJywgJ2YwJywgJ2d1JywgJ2dmJywgJ2ZjJywgJ2dlJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2diJywgJ2ZidScsICdmcmVzJywgJ2ZhY2Mn
:::KToKICAgICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25maWd1cmUoYmc9dFsnZm9u
:::ZG8nXSkKICAgICAgICAgICAgZm9yIGxmIGluICh3WydndSddLCB3WydnZiddLCB3
:::WydnZSddLCB3WydnYiddKToKICAgICAgICAgICAgICAgIGxmLmNvbmZpZ3VyZShi
:::Zz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgZm9yIG5v
:::bWJyZSBpbiAoJ2xibF90ZW1hJywgJ2xibF9mbXQnLCAnbGJsX2NhbCcsICdsYmxf
:::Y2FyJyk6CiAgICAgICAgICAgICAgICB3W25vbWJyZV0uY29uZmlndXJlKGJnPXRb
:::J2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYubGJsX2J1
:::c3EuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAg
:::ICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZpZ3VyZShiZz10Wydmb25k
:::byddLCBmZz10Wyd0ZXh0byddKQogICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8u
:::Y29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAg
:::ICAgICBzZWxmLmVudF91cmwuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9
:::dFsnY2FtcG8nXSwgZmc9dFsndGV4dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0
:::ZXh0byddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10Wydj
:::YW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsn
:::YWNlbnRvJ10sCiAgICAgICAgICAgICAgICBkaXNhYmxlZGJhY2tncm91bmQ9dFsn
:::Y2FtcG8nXSwgZGlzYWJsZWRmb3JlZ3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAg
:::ICAgICAjIHYyLjI3OiBlbCBjYW1wbyBkZWwgYnVzY2Fkb3IgdGFtYmllbiBzZSBj
:::b2xvcmVhIChhbnRlcyBzZQogICAgICAgICAgICAjIHF1ZWRhYmEgY29uIGVsIGZv
:::bmRvIGJsYW5jbyBkZWwgc2lzdGVtYSB5IGVsIHRleHRvIGNsYXJvCiAgICAgICAg
:::ICAgICMgZGUgbG9zIHRlbWFzIE9zY3Vyby9BbGFucyBUb3VjaCBlcmEgaW52aXNp
:::YmxlKQogICAgICAgICAgICBzZWxmLmVudF9idXNxLmNvbmZpZ3VyZSgKICAgICAg
:::ICAgICAgICAgIGJnPXRbJ2NhbXBvJ10sIGZnPXRbJ3RleHRvJ10sIGluc2VydGJh
:::Y2tncm91bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGJh
:::Y2tncm91bmQ9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgIGhpZ2hs
:::aWdodGNvbG9yPXRbJ2FjZW50byddLAogICAgICAgICAgICAgICAgZGlzYWJsZWRi
:::YWNrZ3JvdW5kPXRbJ2NhbXBvJ10sCiAgICAgICAgICAgICAgICBkaXNhYmxlZGZv
:::cmVncm91bmQ9dFsndGV4dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBl
:::dGEuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9
:::dFsndGV4dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAg
:::ICAgICAgICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAog
:::ICAgICAgICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10pCiAgICAg
:::ICAgICAgIHNlbGYuY2hrX2VtYmViZXIuY29uZmlndXJlKAogICAgICAgICAgICAg
:::ICAgYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSwgYWN0aXZlYmFja2dyb3Vu
:::ZD10Wydmb25kbyddLAogICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10
:::Wyd0ZXh0byddLCBzZWxlY3Rjb2xvcj10WydjYW1wbyddKQogICAgICAgICAgICBm
:::b3IgYiBpbiBzZWxmLl9idG5zOgogICAgICAgICAgICAgICAgYi5jb25maWd1cmUo
:::Ymc9dFsnYm90b24nXSwgZmc9dFsnYm90b25fdHh0J10sCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBhY3RpdmViYWNrZ3JvdW5kPXRbJ2JvdG9uX2FjdCddLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10Wydi
:::b3Rvbl90eHQnXSkKICAgICAgICAgICAgIyB2Mi4yNi8yNzogY2ludGEgcm9qYSBz
:::dXBlcmlvciBzb2xvIGVuIEFsYW5zIFRvdWNoIChmaWxhIDAKICAgICAgICAgICAg
:::IyBkZWwgZ3JpZCwgdG9kbyBlbCBhbmNobzsgZ3JpZF9yZW1vdmUgeSBncmlkKCkg
:::cmVjdWVyZGFuIGxhCiAgICAgICAgICAgICMgcG9zaWNpw7NuIGFsIGNhbWJpYXIg
:::ZGUgdGVtYSkKICAgICAgICAgICAgaWYgdC5nZXQoJ2NpbnRhJyk6CiAgICAgICAg
:::ICAgICAgICBzZWxmLmNpbnRhLmNvbmZpZ3VyZShiZz10WydjaW50YSddLCBoZWln
:::aHQ9MikKICAgICAgICAgICAgICAgIHNlbGYuY2ludGEuZ3JpZCgpCiAgICAgICAg
:::ICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLmNpbnRhLmdyaWRfcmVtb3Zl
:::KCkKICAgICAgICAgICAgIyB2Mi4yNjogdGlwb2dyYWZpYSBkZWwgdGVtYSAobW9u
:::byBlbiBBbGFucyBUb3VjaCkKICAgICAgICAgICAgZl9tYXAgPSB7J3VpJzogc2Vs
:::Zi5fZnUoJ3VpJyksICdidG4nOiBzZWxmLl9mdSgnYnRuJyksCiAgICAgICAgICAg
:::ICAgICAgICAgICdidG5fZyc6IHNlbGYuX2Z1KCdidG5fZycpLCAnbG9nJzogc2Vs
:::Zi5fZnUoJ2xvZycpfQogICAgICAgICAgICBmb3Igd2RnLCByb2wgaW4gbGlzdChn
:::ZXRhdHRyKHNlbGYsICdfcmVnX2YnLCBbXSkpOgogICAgICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgICAgIGlmIHdkZy53aW5mb19leGlzdHMoKToKICAg
:::ICAgICAgICAgICAgICAgICAgICAgd2RnLmNvbmZpZ3VyZShmb250PWZfbWFwW3Jv
:::bF0pCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICAgICAgICAgIHBhc3MKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3Vy
:::ZShiZz10Wydsb2cnXSwgZmc9dFsnbG9nX3R4dCddLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGluc2VydGJhY2tncm91bmQ9dFsnbG9nX3R4dCdd
:::KQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnaW5mbycs
:::IGZvcmVncm91bmQ9dFsnbG9nX3R4dCddKQogICAgICAgICAgICBzZWxmLnR4dF9s
:::b2cudGFnX2NvbmZpZ3VyZSgnZ3JpcycsIGZvcmVncm91bmQ9dFsndGV4dG8yJ10p
:::CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCd0aXR1bG8n
:::LCBmb3JlZ3JvdW5kPXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGZvbnQ9KCdDb25zb2xhcycsIDEwLCAnYm9sZCcpKQog
:::ICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnb2snLCBmb3Jl
:::Z3JvdW5kPXRbJ29rJ10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29u
:::ZmlndXJlKCdhdmlzbycsIGZvcmVncm91bmQ9dFsnYXZpc28nXSkKICAgICAgICAg
:::ICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2Vycm9yJywgZm9yZWdyb3Vu
:::ZD10WydlcnJvciddKQogICAgICAgICAgICBlc3QgPSBzZWxmLl9lc3RpbG8KICAg
:::ICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnZ3guVENvbWJvYm94JywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBmaWVsZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwgYmFj
:::a2dyb3VuZD10Wydib3RvbiddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZv
:::cmVncm91bmQ9dFsndGV4dG8nXSwgYXJyb3djb2xvcj10Wyd0ZXh0byddLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGJvcmRlcmNvbG9yPXRbJ2NhbXBvX2JvcmRl
:::J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgbGlnaHRjb2xvcj10WydjYW1w
:::b19ib3JkZSddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10
:::WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGluc2Vy
:::dGNvbG9yPXRbJ3RleHRvJ10pCiAgICAgICAgICAgIGVzdC5tYXAoJ2d4LlRDb21i
:::b2JveCcsCiAgICAgICAgICAgICAgICAgICAgZmllbGRiYWNrZ3JvdW5kPVsoJ3Jl
:::YWRvbmx5JywgdFsnY2FtcG8nXSldLAogICAgICAgICAgICAgICAgICAgIGZvcmVn
:::cm91bmQ9WygncmVhZG9ubHknLCB0Wyd0ZXh0byddKV0pCiAgICAgICAgICAgIGVz
:::dC5jb25maWd1cmUoJ2d4Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICB0cm91Z2hjb2xvcj10Wyd0cm91Z2gnXSwgYmFj
:::a2dyb3VuZD10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBi
:::b3JkZXJjb2xvcj10Wydmb25kbyddLCBsaWdodGNvbG9yPXRbJ2FjZW50byddLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10WydhY2VudG8nXSkK
:::ICAgICAgICAgICAgIyB2Mi4yNjogZXN0aWxvIGRlbCBhcmJvbCBkZSByZXN1bHRh
:::ZG9zIGRlIGJ1c3F1ZWRhCiAgICAgICAgICAgIGVzdC5jb25maWd1cmUoJ1Jlc3Vs
:::dGFkb3MuVHJlZXZpZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgIGJhY2tn
:::cm91bmQ9dFsnY2FtcG8nXSwgZmllbGRiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgZm9yZWdyb3VuZD10Wyd0ZXh0byddLCBy
:::b3doZWlnaHQ9MjIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxm
:::Ll9mdSgndWknKSkKICAgICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnUmVzdWx0YWRv
:::cy5UcmVldmlldy5IZWFkaW5nJywKICAgICAgICAgICAgICAgICAgICAgICAgICBi
:::YWNrZ3JvdW5kPXQuZ2V0KCdwYW5lbCcsIHRbJ2JvdG9uJ10pLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9dFsndGV4dG8nXSwgcmVsaWVmPSdm
:::bGF0JywKICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1
:::aScpKQogICAgICAgICAgICBlc3QubWFwKCdSZXN1bHRhZG9zLlRyZWV2aWV3JywK
:::ICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPVsoJ3NlbGVjdGVkJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdC5nZXQoJ3NlbGVjY2lvbics
:::IHRbJ2FjZW50byddKSldLAogICAgICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9
:::Wygnc2VsZWN0ZWQnLCB0Wydib3Rvbl90eHQnXSldKQogICAgICAgICAgICBlc3Qu
:::bWFwKCdSZXN1bHRhZG9zLlRyZWV2aWV3LkhlYWRpbmcnLAogICAgICAgICAgICAg
:::ICAgICAgIGJhY2tncm91bmQ9WygnYWN0aXZlJywgdFsnYm90b25fYWN0J10pXSkK
:::ICAgICAgICAgICAgIyB2Mi4yNjogc2Nyb2xsYmFyIGEganVlZ28gY29uIGVsIHRl
:::bWEKICAgICAgICAgICAgZXN0LmNvbmZpZ3VyZSgnZ3guVmVydGljYWwuVFNjcm9s
:::bGJhcicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgdHJvdWdoY29sb3I9dFsn
:::dHJvdWdoJ10sIGJhY2tncm91bmQ9dFsnYm90b24nXSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBib3JkZXJjb2xvcj10WydjYW1wb19ib3JkZSddLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGFycm93Y29sb3I9dFsndGV4dG8nXSwgbGlnaHRj
:::b2xvcj10Wydib3RvbiddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGRhcmtj
:::b2xvcj10Wydib3RvbiddKQogICAgICAgICAgICBlc3QubWFwKCdneC5WZXJ0aWNh
:::bC5UU2Nyb2xsYmFyJywKICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPVso
:::J2FjdGl2ZScsIHRbJ2JvdG9uX2FjdCddKV0pCiAgICAgICAgICAgIHNlbGYub3B0
:::aW9uX2FkZCgnKlRDb21ib2JveCpMaXN0Ym94LmJhY2tncm91bmQnLCB0WydjYW1w
:::byddKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlz
:::dGJveC5mb3JlZ3JvdW5kJywgdFsndGV4dG8nXSkKICAgICAgICAgICAgc2VsZi5v
:::cHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guZm9udCcsIHNlbGYuX2Z1KCd1
:::aScpKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlz
:::dGJveC5zZWxlY3RCYWNrZ3JvdW5kJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRbJ2JvdG9uX2FjdCddKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQo
:::JypUQ29tYm9ib3gqTGlzdGJveC5zZWxlY3RGb3JlZ3JvdW5kJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRbJ2JvdG9uX3R4dCddKQogICAgICAgICAgICBz
:::ZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICBzZWxmLl9y
:::ZWZyZXNjYXJfcGhfYnVzcSgpCiAgICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVt
:::YV9vcGNpb25lcygpCgogICAgICAgIGRlZiBfcmVmcmVzY2FyX3BsYWNlaG9sZGVy
:::KHNlbGYpOgogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxd
:::CiAgICAgICAgICAgIGlmIHNlbGYuX2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAg
:::ICAgICAgc2VsZi5lbnRfdXJsLmNvbmZpZ3VyZShmZz10WydwbGFjZWhvbGRlcidd
:::KQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfdXJs
:::LmNvbmZpZ3VyZShmZz10Wyd0ZXh0byddKQoKICAgICAgICAjIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBldmVudG9zCiAg
:::ICAgICAgZGVmIF9jb25lY3Rhcl9ldmVudG9zKHNlbGYpOgogICAgICAgICAgICBz
:::ZWxmLmNtYl90ZW1hLmJpbmQoJzw8Q29tYm9ib3hTZWxlY3RlZD4+Jywgc2VsZi5f
:::b25fdGVtYSkKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0by5iaW5kKCc8PENv
:::bWJvYm94U2VsZWN0ZWQ+PicsIHNlbGYuX29uX2Zvcm1hdG8pCiAgICAgICAgICAg
:::IHNlbGYuY21iX2NhbGlkYWQuYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBs
:::YW1iZGEgZTogc2VsZi5fZ3VhcmRhcigpKQogICAgICAgICAgICBzZWxmLmNoa19l
:::bWJlYmVyLmNvbmZpZ3VyZShjb21tYW5kPXNlbGYuX2d1YXJkYXIpCiAgICAgICAg
:::ICAgIHNlbGYuZW50X3VybC5iaW5kKCc8Rm9jdXNJbj4nLCBzZWxmLl9vbl9mb2N1
:::c191cmxfaW4pCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5iaW5kKCc8Rm9jdXNP
:::dXQ+Jywgc2VsZi5fb25fZm9jdXNfdXJsX291dCkKICAgICAgICAgICAgc2VsZi5l
:::bnRfdXJsLmJpbmQoJzxSZXR1cm4+JywgbGFtYmRhIGU6IHNlbGYuX2FjY2lvbl9k
:::ZXNjYXJnYXIoKSkKICAgICAgICAgICAgIyB2Mi4yNjogYnVzcXVlZGEKICAgICAg
:::ICAgICAgc2VsZi5lbnRfYnVzcS5iaW5kKCc8Rm9jdXNJbj4nLCBzZWxmLl9vbl9i
:::dXNxX2luKQogICAgICAgICAgICBzZWxmLmVudF9idXNxLmJpbmQoJzxGb2N1c091
:::dD4nLCBzZWxmLl9vbl9idXNxX291dCkKICAgICAgICAgICAgc2VsZi5lbnRfYnVz
:::cS5iaW5kKCc8UmV0dXJuPicsIGxhbWJkYSBlOiBzZWxmLl9hY2Npb25fYnVzY2Fy
:::KCkpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuYmluZCgnPERvdWJsZS0xPics
:::IHNlbGYuX29uX2RvYmxlX2NsaWNrX3JlcykKICAgICAgICAgICAgIyB2Mi4yODog
:::bWFudGVuZXIgZWwgY2xpYyBpenF1aWVyZG8gMyBzIHNvYnJlIHVuYSBmaWxhCiAg
:::ICAgICAgICAgICMgYWJyZSBzdSBVUkwgZW4gZWwgbmF2ZWdhZG9yIHByZWRldGVy
:::bWluYWRvCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuYmluZCgnPEJ1dHRvblBy
:::ZXNzLTE+Jywgc2VsZi5fb25fcHJlc3NfcmVzKQogICAgICAgICAgICAjIFRrIGVu
:::dHJlZ2EgY29tbyDCq2RvYmxlwrsgbGEgc2VndW5kYSBwdWxzYWNpb24gcXVlIGxs
:::ZWdhCiAgICAgICAgICAgICMgcmFwaWRvICh0YW1iaWVuIGNvbiBldmVudG9zIHNp
:::bnRldGljb3MpOiBtYW50ZW5lciAzIHMKICAgICAgICAgICAgIyB0cmFzIHVuIGRv
:::YmxlIGNsaWMgZGViZSBmdW5jaW9uYXIgaWd1YWwKICAgICAgICAgICAgc2VsZi50
:::cnZfYnVzcS5iaW5kKCc8RG91YmxlLUJ1dHRvblByZXNzLTE+Jywgc2VsZi5fb25f
:::cHJlc3NfcmVzKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmJpbmQoJzxCdXR0
:::b25SZWxlYXNlLTE+Jywgc2VsZi5fb25fcmVsZWFzZV9yZXMpCiAgICAgICAgICAg
:::IHNlbGYudHJ2X2J1c3EuYmluZCgnPEIxLU1vdGlvbj4nLCBzZWxmLl9vbl9tb3Rp
:::b25fcmVzKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmJpbmQoJzxGb2N1
:::c091dD4nLCBzZWxmLl9vbl9jYXJwZXRhX2VzY3JpdGEpCiAgICAgICAgICAgIHNl
:::bGYucHJvdG9jb2woJ1dNX0RFTEVURV9XSU5ET1cnLCBzZWxmLl9hbF9jZXJyYXIp
:::CiAgICAgICAgICAgIHNlbGYuYmluZCgnPENvbnRyb2wtdT4nLCBsYW1iZGEgZTog
:::c2VsZi5fYWNjaW9uX2FjdHVhbGl6YXIoKSkKICAgICAgICAgICAgc2VsZi5iaW5k
:::KCc8Q29udHJvbC1sPicsIGxhbWJkYSBlOiBzZWxmLl9saW1waWFyX2xvZygpKQog
:::ICAgICAgICAgICBzZWxmLmJpbmQoJzxDb250cm9sLVU+JywgbGFtYmRhIGU6IHNl
:::bGYuX2FjY2lvbl9hY3R1YWxpemFyKCkpCgogICAgICAgIGRlZiBfb25fZm9jdXNf
:::dXJsX2luKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBpZiBzZWxmLl9lbl9w
:::bGFjZWhvbGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxldGUo
:::MCwgJ2VuZCcpCiAgICAgICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9
:::IEZhbHNlCiAgICAgICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xk
:::ZXIoKQoKICAgICAgICBkZWYgX29uX2ZvY3VzX3VybF9vdXQoc2VsZiwgX2U9Tm9u
:::ZSk6CiAgICAgICAgICAgIGlmIG5vdCBzZWxmLmVudF91cmwuZ2V0KCk6CiAgICAg
:::ICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAgICAgICAg
:::ICAgICAgIHNlbGYuX3BvbmVyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgICAg
:::IHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCgogICAgICAgIGRlZiBfb25f
:::dGVtYShzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgc2VsZi5fdGVtYV9hY3R1
:::YWwgPSBzZWxmLmNtYl90ZW1hLmdldCgpCiAgICAgICAgICAgIEFKVVNURVNbJ3Rl
:::bWEnXSA9IHNlbGYuX3RlbWFfYWN0dWFsCiAgICAgICAgICAgIGd1YXJkYXJfYWp1
:::c3RlcygpCiAgICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVtYSgpCgogICAgICAg
:::IGRlZiBfb25fZm9ybWF0byhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgZm10
:::ID0gc2VsZi5fZm10X2FjdHVhbCgpCiAgICAgICAgICAgIHNlbGYuX3JlY2FyZ2Fy
:::X2NhbGlkYWRlcyhmbXQpCiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAg
:::ICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZpZ3VyZSgKICAgICAgICAg
:::ICAgICAgIHRleHQ9J0ludHJvZHVjZSB1bmEgVVJMIHkgcHVsc2EgRXN0aW1hci4n
:::LAogICAgICAgICAgICAgICAgZmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWyd0
:::ZXh0byddKQoKICAgICAgICBkZWYgX2ZtdF9hY3R1YWwoc2VsZik6CiAgICAgICAg
:::ICAgIHRleHRvID0gc2VsZi5jbWJfZm9ybWF0by5nZXQoKQogICAgICAgICAgICBm
:::b3IgY2xhdmUsIGYgaW4gRk9STUFUT1MuaXRlbXMoKToKICAgICAgICAgICAgICAg
:::IGlmIGZbJ3RleHRvJ10gPT0gdGV4dG86CiAgICAgICAgICAgICAgICAgICAgcmV0
:::dXJuIGNsYXZlCiAgICAgICAgICAgIHJldHVybiAnQUFDJwoKICAgICAgICBkZWYg
:::X3JlY2FyZ2FyX2NhbGlkYWRlcyhzZWxmLCBjbGF2ZV9mbXQsIGNhbGlkYWRfcHJl
:::dmlhPU5vbmUpOgogICAgICAgICAgICBmID0gRk9STUFUT1NbY2xhdmVfZm10XQog
:::ICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkWyd2YWx1ZXMnXSA9IGZbJ2NhbGlk
:::YWRlcyddCiAgICAgICAgICAgIGlmIGNhbGlkYWRfcHJldmlhIGFuZCBjYWxpZGFk
:::X3ByZXZpYSBpbiBmWydjYWxpZGFkZXMnXToKICAgICAgICAgICAgICAgIHNlbGYu
:::Y21iX2NhbGlkYWQuc2V0KGNhbGlkYWRfcHJldmlhKQogICAgICAgICAgICBlbHNl
:::OgogICAgICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZC5zZXQoZlsnZGVmZWN0
:::byddKQogICAgICAgICAgICBBSlVTVEVTWydmb3JtYXRvJ10gPSBjbGF2ZV9mbXQK
:::ICAgICAgICAgICAgQUpVU1RFU1snY2FsaWRhZCddID0gc2VsZi5jbWJfY2FsaWRh
:::ZC5nZXQoKQoKICAgICAgICBkZWYgX2d1YXJkYXIoc2VsZik6CiAgICAgICAgICAg
:::IEFKVVNURVNbJ2Zvcm1hdG8nXSA9IHNlbGYuX2ZtdF9hY3R1YWwoKQogICAgICAg
:::ICAgICBBSlVTVEVTWydjYWxpZGFkJ10gPSBzZWxmLmNtYl9jYWxpZGFkLmdldCgp
:::CiAgICAgICAgICAgIEFKVVNURVNbJ2VtYmViZXInXSA9IGJvb2woc2VsZi52YXJf
:::ZW1iZWJlci5nZXQoKSkKICAgICAgICAgICAgQUpVU1RFU1snZGVzdGlubyddID0g
:::c2VsZi5lbnRfY2FycGV0YS5nZXQoKS5zdHJpcCgpCiAgICAgICAgICAgIHZhbCA9
:::IHNlbGYuY21iX2Nvb2tpZXMuZ2V0KCkKICAgICAgICAgICAgQUpVU1RFU1snY29v
:::a2llcyddID0gKCcnIGlmIHZhbC5zdGFydHN3aXRoKCdBdXRvbcOhdGljbycpIGVs
:::c2UKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHZhbC5yZXBsYWNl
:::KCdVc2FyIGNvb2tpZXMgZGUgJywgJycpCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAuc3RyaXAoKS5sb3dlcigpKQogICAgICAgICAgICBndWFyZGFy
:::X2FqdXN0ZXMoKQoKICAgICAgICBkZWYgX29uX2NhcnBldGFfZXNjcml0YShzZWxm
:::LCBfZT1Ob25lKToKICAgICAgICAgICAgcCA9IHJ1dGFfZXhwYW5kKHNlbGYuZW50
:::X2NhcnBldGEuZ2V0KCkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::IHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAg
:::ICAgICAgQUpVU1RFU1snZGVzdGlubyddID0gc3RyKHApCiAgICAgICAgICAgICAg
:::ICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvciBh
:::cyBlOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKGYnTm8gc2UgcHVkbyB1c2Fy
:::IGVzYSBjYXJwZXRhOiB7ZX0nLCAnZXJyb3InKQoKICAgICAgICBkZWYgX2NhbWJp
:::YXJfY2FycGV0YShzZWxmKToKICAgICAgICAgICAgYWN0dWFsID0gc2VsZi5lbnRf
:::Y2FycGV0YS5nZXQoKS5zdHJpcCgpIG9yIEFKVVNURVNbJ2Rlc3Rpbm8nXQogICAg
:::ICAgICAgICBhY3QgPSBydXRhX2V4cGFuZChhY3R1YWwpCiAgICAgICAgICAgIG51
:::ZXZhID0gZmlsZWRpYWxvZy5hc2tkaXJlY3RvcnkoCiAgICAgICAgICAgICAgICB0
:::aXRsZT0nRWxpZ2UgbGEgY2FycGV0YSBkb25kZSBndWFyZGFyIGxhcyBkZXNjYXJn
:::YXMnLAogICAgICAgICAgICAgICAgaW5pdGlhbGRpcj1hY3QgaWYgYWN0LmlzX2Rp
:::cigpIGVsc2Ugc3RyKFBhdGguaG9tZSgpKSkKICAgICAgICAgICAgaWYgbm90IG51
:::ZXZhOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgIFBhdGgobnVldmEpLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhp
:::c3Rfb2s9VHJ1ZSkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3IgYXMgZToKICAg
:::ICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKCdDYXJwZXRhIG5vIHbD
:::oWxpZGEnLCBzdHIoZSkpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgc2VsZi5lbnRfY2FycGV0YS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAg
:::IHNlbGYuZW50X2NhcnBldGEuaW5zZXJ0KDAsIG51ZXZhKQogICAgICAgICAgICBB
:::SlVTVEVTWydkZXN0aW5vJ10gPSBudWV2YQogICAgICAgICAgICBndWFyZGFyX2Fq
:::dXN0ZXMoKQogICAgICAgICAgICBzZWxmLl9sb2coJ0NhcnBldGEgZGUgZ3VhcmRh
:::ZG86ICcgKyBudWV2YSwgJ2dyaXMnKQoKICAgICAgICBkZWYgX2FicmlyX2Rlc3Rp
:::bm8oc2VsZik6CiAgICAgICAgICAgICMgdjIuMjg6IGV4cGFuZGlyIH4geSB2YXJp
:::YWJsZXMgZGUgZW50b3JubyAoYW50ZXMgdW5hIHJ1dGEKICAgICAgICAgICAgIyBj
:::b24gfiBjcmVhYmEgdW5hIGNhcnBldGEgbGl0ZXJhbCDCq34vLi4uwrsgcmVsYXRp
:::dmEgeSBuYWRhCiAgICAgICAgICAgICMgc2UgYWJyaWEpIHkgYXZpc2FyIHNpIGVs
:::IGdlc3RvciBkZSBhcmNoaXZvcyBubyBzZSBhYnJpby4KICAgICAgICAgICAgcCA9
:::IHJ1dGFfZXhwYW5kKHNlbGYuZW50X2NhcnBldGEuZ2V0KCkpCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgaWYgYWJyaXJfY2FycGV0YShwKToKICAg
:::ICAgICAgICAgICAgIHNlbGYuX2xvZygnQ2FycGV0YSBhYmllcnRhOiAnICsgc3Ry
:::KHApLCAnZ3JpcycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBz
:::ZWxmLl9sb2coJ05vIHNlIHB1ZG8gYWJyaXIgbGEgY2FycGV0YSDCqycgKyBzdHIo
:::cCkKICAgICAgICAgICAgICAgICAgICAgICAgICArICfCuzogbm8gaGF5IHhkZy1v
:::cGVuL2dpbyBuaSBnZXN0b3IgZGUgYXJjaGl2b3MuICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnQWJyZSBsYSBydXRhIGEgbWFubzsgbGFzIGRlc2NhcmdhcyBO
:::TyBzZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ3ZlbiBhZmVjdGFkYXMu
:::JywgJ2F2aXNvJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0gb3BjaW9uZXMgKHYyLjI1LCBhbWJvcyBTTykKICAgICAgICBk
:::ZWYgX2FicmlyX29wY2lvbmVzKHNlbGYpOgogICAgICAgICAgICB3ID0gZ2V0YXR0
:::cihzZWxmLCAnX3dpbl9vcCcsIE5vbmUpCiAgICAgICAgICAgIGlmIHcgaXMgbm90
:::IE5vbmUgYW5kIHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICB3LmRl
:::aWNvbmlmeSgpCiAgICAgICAgICAgICAgICB3LmxpZnQoKQogICAgICAgICAgICAg
:::ICAgdy5mb2N1c19mb3JjZSgpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
:::ICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICB3
:::ID0gdGsuVG9wbGV2ZWwoc2VsZikKICAgICAgICAgICAgc2VsZi5fd2luX29wID0g
:::dwogICAgICAgICAgICBzZWxmLl9vcF93ZyA9IHsnbGFiZWxzX3QnOiBbXSwgJ2xh
:::YmVsc18yJzogW119CiAgICAgICAgICAgIHcudGl0bGUoJ09wY2lvbmVzIGRlIE11
:::c2lrQUxBTicpCiAgICAgICAgICAgIHcuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10p
:::CiAgICAgICAgICAgIHcucmVzaXphYmxlKEZhbHNlLCBGYWxzZSkKICAgICAgICAg
:::ICAgdy50cmFuc2llbnQoc2VsZikKICAgICAgICAgICAgbWFyY28gPSB0ay5GcmFt
:::ZSh3LCBiZz10Wydmb25kbyddKQogICAgICAgICAgICBtYXJjby5wYWNrKGZpbGw9
:::J2JvdGgnLCBleHBhbmQ9VHJ1ZSwgcGFkeD0xNCwgcGFkeT0xMikKICAgICAgICAg
:::ICAgc2VsZi5fb3Bfd2dbJ21hcmNvJ10gPSBtYXJjbwoKICAgICAgICAgICAgbCA9
:::IHRrLkxhYmVsKG1hcmNvLCB0ZXh0PSdPcGNpb25lcycsIGZvbnQ9c2VsZi5fZnUo
:::J2J0bl9nJyksCiAgICAgICAgICAgICAgICAgICAgICAgICBhbmNob3I9J3cnKQog
:::ICAgICAgICAgICBsLnBhY2soYW5jaG9yPSd3JykKICAgICAgICAgICAgc2VsZi5f
:::b3Bfd2dbJ2xhYmVsc190J10uYXBwZW5kKGwpCiAgICAgICAgICAgIGwgPSB0ay5M
:::YWJlbChtYXJjbywgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsIHdyYXBsZW5n
:::dGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgn
:::dWknKSwKICAgICAgICAgICAgICAgICAgICAgICAgIHRleHQ9ZidNdXNpa0FMQU4g
:::dntBUFBfVn0gICDCtyAgIHByb2dyYW1hIGVuOiAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGYne0FQUF9ESVJ9JykKICAgICAgICAgICAgbC5wYWNrKGFu
:::Y2hvcj0ndycsIHBhZHk9KDIsIDEwKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2db
:::J2xhYmVsc18yJ10uYXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBncnVwbzog
:::RGVzY2FyZ2FzIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::CiAgICAgICAgICAgIGdkID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRGVz
:::Y2FyZ2FzJywgZm9udD1zZWxmLl9mdSgndWknKSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBn
:::ZC5wYWNrKGZpbGw9J3gnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX29wX3dn
:::WydnZCddID0gZ2QKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2NhcnBldGEgPSB0
:::ay5MYWJlbChnZCwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgd3JhcGxlbmd0aD01
:::MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::Zm9udD1zZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2Nh
:::cnBldGEuZ3JpZChyb3c9MCwgY29sdW1uPTAsIGNvbHVtbnNwYW49MywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J2V3JywgcGFk
:::eD04LCBwYWR5PSg4LCAyKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVs
:::c190J10uYXBwZW5kKHNlbGYuX29wX2xibF9jYXJwZXRhKQogICAgICAgICAgICBm
:::b3AgPSB0ay5GcmFtZShnZCwgYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9w
:::LmdyaWQocm93PTEsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNreT0nZXcn
:::LCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDQpKQogICAg
:::ICAgICAgICBzZWxmLl9vcF93Z1snZm9wJ10gPSBmb3AKICAgICAgICAgICAgc2Vs
:::Zi5fYm90b24oZm9wLCAnQWJyaXIgY2FycGV0YSBkZSBtw7pzaWNhJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgc2VsZi5fb3BfYWJyaXJfY2FycGV0YSkuZ3JpZChy
:::b3c9MCwgY29sdW1uPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAg
:::ICAgICAgc2VsZi5fYm90b24oZm9wLCAnQ2FtYmlhciBjYXJwZXRhIGRlIGRlc2Nh
:::cmdhcy4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX29wX2NhbWJp
:::YXJfY2FycGV0YSkuZ3JpZChyb3c9MCwgY29sdW1uPTEsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9
:::J3cnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAgICAgICAgIHNl
:::bGYuX2JvdG9uKGZvcCwgJ1Jlc3RhYmxlY2VyIGNhcnBldGEgcG9yIGRlZmVjdG8n
:::LAogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcF9yZXNldF9jYXJwZXRh
:::KS5ncmlkKHJvdz0xLCBjb2x1bW49MCwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2x1bW5zcGFuPTIsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c3RpY2t5PSd3JywgaXBhZHk9MywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR5PSg4LCAwKSkKICAgICAgICAg
:::ICAgbCA9IHRrLkxhYmVsKGdkLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0Jywg
:::d3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNl
:::bGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD0nTGEg
:::bcO6c2ljYSBzZSBndWFyZGEgZGlyZWN0YW1lbnRlIGVuIGVzYSAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdjYXJwZXRhLCBzaW4gc3ViY2FycGV0YXMu
:::JykKICAgICAgICAgICAgbC5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1uc3Bh
:::bj0zLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICBwYWR5
:::PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10uYXBw
:::ZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogUHJvZ3JhbWEgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGdw
:::ID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nUHJvZ3JhbWEnLCBmb250PXNl
:::bGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVs
:::aWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdwLnBhY2soZmlsbD0neCcs
:::IHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2dwJ10gPSBncAogICAg
:::ICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdCA9IHRrLkxhYmVsKGdwLCBhbmNob3I9
:::J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpKQogICAg
:::ICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdC5ncmlkKHJvdz0wLCBjb2x1bW49MCwg
:::Y29sdW1uc3Bhbj0yLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9KDgsIDIpKQogICAgICAgICAgICBz
:::ZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQoc2VsZi5fb3BfbGJsX2luc3Qp
:::CiAgICAgICAgICAgIGZwciA9IHRrLkZyYW1lKGdwLCBiZz10Wydmb25kbyddKQog
:::ICAgICAgICAgICBmcHIuZ3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49
:::Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgICBwYWR5
:::PSgyLCA0KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2ZwciddID0gZnByCiAg
:::ICAgICAgICAgIHNlbGYuX2JvdG9uKGZwciwgJ0FjdHVhbGl6YXIgLyByZXBhcmFy
:::IHByb2dyYW1hLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fb3Bj
:::aW9uZXNfcmVpbnN0YWxhcikuZ3JpZChyb3c9MCwgY29sdW1uPTAsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAgICAgICAgbCA9IHRrLkxhYmVsKGdw
:::LCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgdGV4dD0nQWJyZSBlbCBpbnN0YWxhZG9yIGVu
:::IHVuYSB2ZW50YW5hIG51ZXZhOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdidXNjYSB2ZXJzaW9uZXMgbnVldmFzLCBpbnN0YWxhIGxvIHF1ZSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdmYWx0ZSAoeXQtZGxwLCBGRm1w
:::ZWcuLi4pIHkgcmVwYXJhIGxvcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdpY29ub3MgeSBlbCBjb21hbmRvLiBFc3RhIHZlbnRhbmEgc2UgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnY2llcnJhIHkgZWwgcHJvZ3JhbWEg
:::c2UgYWJyZSBkZSBudWV2byAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdzb2xvLicpCiAgICAgICAgICAgIGwuZ3JpZChyb3c9MiwgY29sdW1uPTAsIGNv
:::bHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAgICAgICAg
:::ICAgcGFkeT0oMiwgOCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydsYWJlbHNf
:::MiddLmFwcGVuZChsKQoKICAgICAgICAgICAgIyAtLS0gZ3J1cG86IERlc2luc3Rh
:::bGFyIChTSUVNUFJFIGVsIMO6bHRpbW8pIC0tLS0tLS0tLS0tLS0tLS0KICAgICAg
:::ICAgICAgZ3ogPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdEZXNpbnN0YWxh
:::cicsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ3oucGFj
:::ayhmaWxsPSd4JywgcGFkeT0oNSwgMCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dn
:::WydneiddID0gZ3oKICAgICAgICAgICAgYmRlcyA9IHRrLkJ1dHRvbihneiwgdGV4
:::dD0nRGVzaW5zdGFsYXIgTXVzaWtBTEFOLi4uJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBjb21tYW5kPXNlbGYuX29wY2lvbmVzX2Rlc2luc3RhbGFyLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ2J0bicp
:::LCByZWxpZWY9J2ZsYXQnLCBiZD0wLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGN1cnNvcj0naGFuZDInLCBiZz0nI2EwMzAzMCcsIGZnPScjZmZmZmZmJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmViYWNrZ3JvdW5kPScj
:::YzA0MzQzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmVmb3Jl
:::Z3JvdW5kPScjZmZmZmZmJywgdGFrZWZvY3VzPTApCiAgICAgICAgICAgIGJkZXMu
:::Z3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9OCwgcGFkeT0o
:::OCwgMiksCiAgICAgICAgICAgICAgICAgICAgICBpcGFkeT0zLCBpcGFkeD04KQog
:::ICAgICAgICAgICBiZGVzLmJpbmQoJzxFbnRlcj4nLCBsYW1iZGEgZSwgYj1iZGVz
:::OiBiLmNvbmZpZ3VyZShiZz0nI2MwNDM0MycpKQogICAgICAgICAgICBiZGVzLmJp
:::bmQoJzxMZWF2ZT4nLCBsYW1iZGEgZSwgYj1iZGVzOiBiLmNvbmZpZ3VyZShiZz0n
:::I2EwMzAzMCcpKQogICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAg
:::ICAgICAgICAgICB0eHRfYiA9ICgnQm9ycmEgZWwgcHJvZ3JhbWEgeSBzdXMgZGF0
:::b3MgKGluY2x1aWRvcyBzdSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAnUHl0
:::aG9uIHkgc3UgRkZtcGVnIHBvcnTDoXRpbGVzKSB5IGVsIGluc3RhbGFkb3IgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgJy5iYXQuIFR1IG3DunNpY2EgZGVzY2Fy
:::Z2FkYSBOTyBzZSB0b2NhLicpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICB0eHRfYiA9ICgnQm9ycmEgZWwgcHJvZ3JhbWEsIGVsIGluc3RhbGFkb3Is
:::IGVsIGljb25vIGRlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAnZXNjcml0
:::b3JpbywgbGEgZW50cmFkYSBkZWwgbWVuw7osIGVsIGNvbWFuZG8gJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ8KrbXVzaWthbGFuwrsgeSBsb3MgYWp1c3Rlcy4g
:::VHUgbcO6c2ljYSBkZXNjYXJnYWRhICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdOTyBzZSB0b2NhLicpCiAgICAgICAgICAgIGwgPSB0ay5MYWJlbChneiwgYW5j
:::aG9yPSd3JywganVzdGlmeT0nbGVmdCcsIHdyYXBsZW5ndGg9NTIwLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHRleHQ9dHh0X2IpCiAgICAgICAgICAgIGwuZ3JpZChy
:::b3c9MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04
:::LAogICAgICAgICAgICAgICAgICAgcGFkeT0oMiwgOCkpCiAgICAgICAgICAgIHNl
:::bGYuX29wX3dnWydsYWJlbHNfMiddLmFwcGVuZChsKQoKICAgICAgICAgICAgc2Vs
:::Zi5fb3BfcmVmcmVzY2FyKCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNhcl90ZW1h
:::X29wY2lvbmVzKCkKICAgICAgICAgICAgIyB2Mi4yNjogcmVnaXN0cmFyIGxhcyBm
:::dWVudGVzIGRlIGVzdGEgdmVudGFuYSBwYXJhIGVsIGNhbWJpbwogICAgICAgICAg
:::ICAjIGRlIHRlbWEgZW4gdml2bwogICAgICAgICAgICBzZWxmLl9yZWdpc3RyYXJf
:::ZnVlbnRlcyh3KQoKICAgICAgICBkZWYgX29wX3JlZnJlc2NhcihzZWxmKToKICAg
:::ICAgICAgICAgdyA9IGdldGF0dHIoc2VsZiwgJ193aW5fb3AnLCBOb25lKQogICAg
:::ICAgICAgICBpZiB3IGlzIE5vbmUgb3Igbm90IHcud2luZm9fZXhpc3RzKCk6CiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2Nh
:::cnBldGEuY29uZmlndXJlKAogICAgICAgICAgICAgICAgdGV4dD0nQ2FycGV0YSBk
:::ZSBkZXNjYXJnYXMgYWN0dWFsOlxuJwogICAgICAgICAgICAgICAgICAgICArIHN0
:::cihBSlVTVEVTLmdldCgnZGVzdGlubycsICcnKSkpCiAgICAgICAgICAgIGluc3Qg
:::PSBzZWxmLl9ydXRhX2luc3RhbGFkb3IoKQogICAgICAgICAgICBzZWxmLl9vcF9s
:::YmxfaW5zdC5jb25maWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdJbnN0YWxh
:::ZG9yOiAnICsgKGluc3QgaWYgaW5zdCBlbHNlICdubyBlbmNvbnRyYWRvJykpCgog
:::ICAgICAgIGRlZiBfb3BfYWJyaXJfY2FycGV0YShzZWxmKToKICAgICAgICAgICAg
:::c2VsZi5fYWJyaXJfZGVzdGlubygpCiAgICAgICAgICAgIHNlbGYuX29wX3JlZnJl
:::c2NhcigpCgogICAgICAgIGRlZiBfb3BfY2FtYmlhcl9jYXJwZXRhKHNlbGYpOgog
:::ICAgICAgICAgICBzZWxmLl9jYW1iaWFyX2NhcnBldGEoKQogICAgICAgICAgICBz
:::ZWxmLl9vcF9yZWZyZXNjYXIoKQoKICAgICAgICBkZWYgX29wX3Jlc2V0X2NhcnBl
:::dGEoc2VsZik6CiAgICAgICAgICAgIHBvcl9kZWZlY3RvID0gX2Rlc3Rpbm9fcG9y
:::X2RlZmVjdG8oKQogICAgICAgICAgICBBSlVTVEVTWydkZXN0aW5vJ10gPSBzdHIo
:::cG9yX2RlZmVjdG8pCiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3RlcygpCiAgICAg
:::ICAgICAgIHNlbGYuZW50X2NhcnBldGEuZGVsZXRlKDAsICdlbmQnKQogICAgICAg
:::ICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgwLCBzdHIocG9yX2RlZmVjdG8p
:::KQogICAgICAgICAgICBzZWxmLl9sb2coJ0NhcnBldGEgZGUgZ3VhcmRhZG8gcmVz
:::dGFibGVjaWRhOiAnCiAgICAgICAgICAgICAgICAgICAgICArIHN0cihwb3JfZGVm
:::ZWN0byksICdncmlzJykKICAgICAgICAgICAgc2VsZi5fb3BfcmVmcmVzY2FyKCkK
:::CiAgICAgICAgZGVmIF9hcGxpY2FyX3RlbWFfb3BjaW9uZXMoc2VsZik6CiAgICAg
:::ICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdfd2luX29wJywgTm9uZSkKICAgICAg
:::ICAgICAgaWYgdyBpcyBOb25lIG9yIG5vdCB3LndpbmZvX2V4aXN0cygpOgogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90
:::ZW1hX2FjdHVhbF0KICAgICAgICAgICAgd2cgPSBnZXRhdHRyKHNlbGYsICdfb3Bf
:::d2cnLCB7fSkKICAgICAgICAgICAgZm9yIGsgaW4gKCdtYXJjbycsICdnZCcsICdn
:::cCcsICdneicsICdmb3AnLCAnZnByJyk6CiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgd2dba10uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10p
:::CiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgZm9yIGsgaW4gKCdnZCcsICdncCcsICdn
:::eicpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHdn
:::W2tdLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgICAgICBmb3IgbGJsIGluIHdnLmdldCgnbGFiZWxzX3Qn
:::LCAoKSk6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAg
:::bGJsLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0byddKQogICAg
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgICAgIGZvciBsYmwgaW4gd2cuZ2V0KCdsYWJlbHNfMics
:::ICgpKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBs
:::YmwuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAg
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAg
:::ICBwYXNzCgogICAgICAgIGRlZiBfcnV0YV9pbnN0YWxhZG9yKHNlbGYpOgogICAg
:::ICAgICAgICBwID0gc3RyKEFKVVNURVMuZ2V0KCdpbnN0YWxhZG9yJykgb3IgJycp
:::LnN0cmlwKCkKICAgICAgICAgICAgaWYgcCBhbmQgUGF0aChwKS5pc19maWxlKCk6
:::CiAgICAgICAgICAgICAgICByZXR1cm4gcAogICAgICAgICAgICBpZiBvcy5uYW1l
:::ID09ICdudCc6CiAgICAgICAgICAgICAgICBmb3IgZCBpbiAoUGF0aC5ob21lKCkg
:::LyAnRG93bmxvYWRzJywKICAgICAgICAgICAgICAgICAgICAgICAgICBQYXRoLmhv
:::bWUoKSAvICdEZXNjYXJnYXMnLCBQYXRoLmhvbWUoKSk6CiAgICAgICAgICAgICAg
:::ICAgICAgYyA9IGQgLyAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0JwogICAgICAgICAg
:::ICAgICAgICAgIGlmIGMuaXNfZmlsZSgpOgogICAgICAgICAgICAgICAgICAgICAg
:::ICByZXR1cm4gc3RyKGMpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICBjID0gUGF0aC5ob21lKCkgLyAnTXVzaWtBTEFOLnNoJwogICAgICAgICAgICAg
:::ICAgaWYgYy5pc19maWxlKCk6CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIHN0
:::cihjKQogICAgICAgICAgICByZXR1cm4gTm9uZQoKICAgICAgICBkZWYgX2J1c2Nh
:::cl90ZXJtaW5hbChzZWxmKToKICAgICAgICAgICAgZm9yIHQgaW4gKCdxdGVybWlu
:::YWwnLCAna29uc29sZScsICdnbm9tZS10ZXJtaW5hbCcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAneGZjZTQtdGVybWluYWwnLCAnbWF0ZS10ZXJtaW5hbCcsICdseHRl
:::cm1pbmFsJywKICAgICAgICAgICAgICAgICAgICAgICd0ZXJtaW5hdG9yJywgJ2Fs
:::YWNyaXR0eScsICdraXR0eScsICd0aWxpeCcsICd4dGVybScsCiAgICAgICAgICAg
:::ICAgICAgICAgICAneC10ZXJtaW5hbC1lbXVsYXRvcicpOgogICAgICAgICAgICAg
:::ICAgcCA9IHNodXRpbC53aGljaCh0KQogICAgICAgICAgICAgICAgaWYgcDoKICAg
:::ICAgICAgICAgICAgICAgICByZXR1cm4gcAogICAgICAgICAgICByZXR1cm4gTm9u
:::ZQoKICAgICAgICBkZWYgX29wY2lvbmVzX3JlaW5zdGFsYXIoc2VsZik6CiAgICAg
:::ICAgICAgIGluc3QgPSBzZWxmLl9ydXRhX2luc3RhbGFkb3IoKQogICAgICAgICAg
:::ICBpZiBub3QgaW5zdDoKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vy
:::cm9yKAogICAgICAgICAgICAgICAgICAgICdBY3R1YWxpemFyIC8gcmVwYXJhcics
:::CiAgICAgICAgICAgICAgICAgICAgJ05vIGVuY3VlbnRybyBlbCBpbnN0YWxhZG9y
:::IGRlIE11c2lrQUxBTi5cblxuJwogICAgICAgICAgICAgICAgICAgICsgKCdWdWVs
:::dmUgYSBkZXNjYXJnYXIgZWwgYXJjaGl2byAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdC4nCiAgICAgICAgICAgICAgICAgICAg
:::ICAgaWYgb3MubmFtZSA9PSAnbnQnIGVsc2UKICAgICAgICAgICAgICAgICAgICAg
:::ICAnVnVlbHZlIGEgaW5zdGFsYXJsbyBjb24gZWwgY29tYW5kbyBkZSB1biBzb2xv
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAncGFzbyBkZSBsYSBww6FnaW5hIGRl
:::bCBwcm95ZWN0by4nKSkKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAg
:::ICByID0gbWVzc2FnZWJveC5hc2t5ZXNubygKICAgICAgICAgICAgICAgICdBY3R1
:::YWxpemFyIC8gcmVwYXJhcicsCiAgICAgICAgICAgICAgICAnU2UgYWJyaXLDoSBl
:::bCBpbnN0YWxhZG9yIGVuIHVuYSB2ZW50YW5hIG51ZXZhOlxuJwogICAgICAgICAg
:::ICAgICAgKyBpbnN0ICsgJ1xuXG4nCiAgICAgICAgICAgICAgICAnQ29tcHJ1ZWJh
:::IHNpIGhheSB2ZXJzacOzbiBudWV2YSwgaW5zdGFsYSBsbyBxdWUgZmFsdGUgeSAn
:::CiAgICAgICAgICAgICAgICAncmVwYXJhIGVsIHByb2dyYW1hLiBBbCB0ZXJtaW5h
:::ciwgTXVzaWtBTEFOIHNlIGFicmUgZGUgJwogICAgICAgICAgICAgICAgJ251ZXZv
:::IHkgZXN0YSB2ZW50YW5hIHNlIGNpZXJyYS5cblxuwr9Db250aW51YXI/JykKICAg
:::ICAgICAgICAgaWYgbm90IHI6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQnOgog
:::ICAgICAgICAgICAgICAgICAgIHN1YnByb2Nlc3MuUG9wZW4oWydjbWQnLCAnL2Mn
:::LCAnc3RhcnQnLCAnJywgaW5zdF0sCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBjbG9zZV9mZHM9VHJ1ZSkKICAgICAgICAgICAgICAgIGVsc2U6
:::CiAgICAgICAgICAgICAgICAgICAgdGVybSA9IHNlbGYuX2J1c2Nhcl90ZXJtaW5h
:::bCgpCiAgICAgICAgICAgICAgICAgICAgaWYgbm90IHRlcm06CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdObyBzZSBlbmNvbnRyw7MgbmluZ3VuYSB0ZXJt
:::aW5hbC4gw4FicmVsbyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZGVz
:::ZGUgdHUgdGVybWluYWw6XG4gIGJhc2ggIicgKyBpbnN0ICsgJyInKQogICAgICAg
:::ICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgICAgICBvcmRl
:::biA9ICgnYmFzaCAiJDAiOyByYz0kPzsgaWYgWyAkcmMgLW5lIDAgXTsgdGhlbiAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VjaG87IHJlYWQgLXIgLXAg
:::IltNdXNpa0FMQU5dIFB1bHNhIEVudGVyICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAncGFyYSBjZXJyYXIgZXN0YSB2ZW50YW5hLi4uIiBfOyBmaTsgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdleGl0ICRyYycpCiAgICAgICAg
:::ICAgICAgICAgICAgaWYgUGF0aCh0ZXJtKS5uYW1lID09ICdnbm9tZS10ZXJtaW5h
:::bCc6CiAgICAgICAgICAgICAgICAgICAgICAgIHN1YnByb2Nlc3MuUG9wZW4oW3Rl
:::cm0sICctLScsICdiYXNoJywgJy1jJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgb3JkZW4sIGluc3RdLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHN0YXJ0X25ld19zZXNzaW9uPVRydWUp
:::CiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICAg
:::ICAgc3VicHJvY2Vzcy5Qb3BlbihbdGVybSwgJy1lJywgJ2Jhc2gnLCAnLWMnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBvcmRlbiwg
:::aW5zdF0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2Vw
:::dGlvbiBhcyBlOgogICAgICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3Io
:::J0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICdObyBzZSBwdWRvIGFicmlyIGVsIGluc3RhbGFkb3I6ICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc3RyKGUpKQog
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgp
:::CiAgICAgICAgICAgIG9zLl9leGl0KDApCgogICAgICAgIGRlZiBfb3BjaW9uZXNf
:::ZGVzaW5zdGFsYXIoc2VsZik6CiAgICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250
:::JzoKICAgICAgICAgICAgICAgIGJhc2UgPSBvcy5lbnZpcm9uLmdldCgnQVBQREFU
:::QScpIG9yIHN0cigKICAgICAgICAgICAgICAgICAgICBQYXRoLmhvbWUoKSAvICdB
:::cHBEYXRhJyAvICdSb2FtaW5nJykKICAgICAgICAgICAgICAgIGRldGFsbGUgPSAo
:::JyDCtyBFbCBwcm9ncmFtYSB5IHN1cyBkYXRvczogJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICArIHN0cihQYXRoKGJhc2UpIC8gJ011c2lrQUxBTicpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICsgJyAoaW5jbHV5ZSBzdSBQeXRob24geSBz
:::dSBGRm1wZWcgcG9ydMOhdGlsZXMpJykKICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgIGRldGFsbGUgPSAoJyDCtyBFbCBwcm9ncmFtYTogJyArIHN0cihB
:::UFBfRElSKSArCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdcbiDCtyBFbCBp
:::bnN0YWxhZG9yOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc3RyKHNl
:::bGYuX3J1dGFfaW5zdGFsYWRvcigpCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIG9yIFBhdGguaG9tZSgpIC8gJ011c2lrQUxBTi5zaCcpICsKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3IEVsIGljb25vIGRlbCBlc2NyaXRv
:::cmlvIHkgbGEgZW50cmFkYSBkZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnbWVuw7ogZGUgYXBsaWNhY2lvbmVzJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnXG4gwrcgRWwgY29tYW5kbyDCq211c2lrYWxhbsK7IChmaXNoIHkgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnfi8ubG9jYWwvYmluKScKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3IExvcyBhanVzdGVzIGd1YXJkYWRv
:::cycpCiAgICAgICAgICAgIHIgPSBtZXNzYWdlYm94LmFza3llc25vKAogICAgICAg
:::ICAgICAgICAgJ0Rlc2luc3RhbGFyIE11c2lrQUxBTicsCiAgICAgICAgICAgICAg
:::ICAnwr9TZWd1cm8gcXVlIHF1aWVyZXMgREVTSU5TVEFMQVIgTXVzaWtBTEFOP1xu
:::XG4nCiAgICAgICAgICAgICAgICAnU2UgZWxpbWluYXLDoTpcbicgKyBkZXRhbGxl
:::ICsgJ1xuXG4nCiAgICAgICAgICAgICAgICAnVHUgbcO6c2ljYSBkZXNjYXJnYWRh
:::IE5PIHNlIHRvY2EuIEVzdGEgdmVudGFuYSBzZSBjZXJyYXLDoSAnCiAgICAgICAg
:::ICAgICAgICAnYWwgdGVybWluYXI7IHBhcmEgdm9sdmVyIGEgdXNhciBlbCBwcm9n
:::cmFtYSwgaW5zdMOhbGFsbyAnCiAgICAgICAgICAgICAgICAnZGUgbnVldm8gY29t
:::byBsYSBwcmltZXJhIHZlei5cblxuwr9Db250aW51YXI/JykKICAgICAgICAgICAg
:::aWYgbm90IHI6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgZmFs
:::bG9zID0gX2Rlc2luc3RhbGFyX3Byb2dyYW1hKCkKICAgICAgICAgICAgaWYgZmFs
:::bG9zIGFuZCBvcy5uYW1lICE9ICdudCc6CiAgICAgICAgICAgICAgICBtZXNzYWdl
:::Ym94LnNob3d3YXJuaW5nKAogICAgICAgICAgICAgICAgICAgICdEZXNpbnN0YWxh
:::ZG8gKGNvbiBhdmlzb3MpJywKICAgICAgICAgICAgICAgICAgICAnTXVzaWtBTEFO
:::IHNlIGhhIGRlc2luc3RhbGFkbywgcGVybyBubyBzZSBwdWRpZXJvbiAnCiAgICAg
:::ICAgICAgICAgICAgICAgJ2JvcnJhciBlc3RvcyBhcmNoaXZvcyAoYsOzcnJhbG9z
:::IGEgbWFubyBzaSBxdWllcmVzKTpcblxuJwogICAgICAgICAgICAgICAgICAgICsg
:::J1xuJy5qb2luKCcgwrcgJyArIGYgZm9yIGYgaW4gZmFsbG9zWzo4XSkpCiAgICAg
:::ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3dpbmZv
:::KAogICAgICAgICAgICAgICAgICAgICdEZXNpbnN0YWxhZG8nLAogICAgICAgICAg
:::ICAgICAgICAgICdNdXNpa0FMQU4gc2UgaGEgZGVzaW5zdGFsYWRvLlxuXG7CoUhh
:::c3RhIHByb250byEnKQogICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAg
:::ICAgICAgICAgICAgICBfbGltcGllemFfZGlmZXJpZGFfd2luZG93cygpCiAgICAg
:::ICAgICAgIHNlbGYuZGVzdHJveSgpCiAgICAgICAgICAgIG9zLl9leGl0KDApCgog
:::ICAgICAgIGRlZiBfYWxfY2VycmFyKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxm
:::Ll9vY3VwYWRvIGFuZCBub3QgbWVzc2FnZWJveC5hc2tva2NhbmNlbCgKICAgICAg
:::ICAgICAgICAgICAgICAnU2FsaXInLCAnSGF5IHVuYSB0YXJlYSBlbiBjdXJzby4g
:::JwogICAgICAgICAgICAgICAgICAgICfCv1NlZ3VybyBxdWUgcXVpZXJlcyBzYWxp
:::cj8nKToKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLmRl
:::c3Ryb3koKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLSByZWdpc3RybyAobG9nKQogICAgICAgIGRlZiBf
:::bG9nKHNlbGYsIG1zZywgdGFnPSdpbmZvJyk6CiAgICAgICAgICAgIHNlbGYudHh0
:::X2xvZy5jb25maWd1cmUoc3RhdGU9J25vcm1hbCcpCiAgICAgICAgICAgIG5fbGlu
:::ZWFzID0gaW50KHNlbGYudHh0X2xvZy5pbmRleCgnZW5kLTFjJykuc3BsaXQoJy4n
:::KVswXSkKICAgICAgICAgICAgaWYgbl9saW5lYXMgPiA5MDA6CiAgICAgICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cuZGVsZXRlKCcxLjAnLCAnMjAwLjAnKQogICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cuaW5zZXJ0KCdlbmQnLCBzdHIobXNnKSArICdcbics
:::IHRhZykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnNlZSgnZW5kJykKICAgICAg
:::ICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nZGlzYWJsZWQnKQoK
:::ICAgICAgICBkZWYgX2xpbXBpYXJfbG9nKHNlbGYpOgogICAgICAgICAgICBzZWxm
:::LnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdub3JtYWwnKQogICAgICAgICAgICBz
:::ZWxmLnR4dF9sb2cuZGVsZXRlKCcxLjAnLCAnZW5kJykKICAgICAgICAgICAgc2Vs
:::Zi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nZGlzYWJsZWQnKQoKICAgICAgICBk
:::ZWYgX2JvbWJlYXJfY29sYShzZWxmKToKICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgd2hpbGUgVHJ1ZToKICAgICAgICAgICAgICAgICAgICBldiA9IHNl
:::bGYuY29sYS5nZXRfbm93YWl0KCkKICAgICAgICAgICAgICAgICAgICB0aXBvID0g
:::ZXZbMF0KICAgICAgICAgICAgICAgICAgICBpZiB0aXBvID09ICdsb2cnOgogICAg
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2coZXZbMV0sIGV2WzJdKQogICAg
:::ICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAncHJvZyc6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHBjdCwgdGV4dG8gPSBldlsxXSwgZXZbMl0KICAgICAgICAg
:::ICAgICAgICAgICAgICAgaWYgcGN0IGlzIE5vbmU6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0naW5kZXRlcm1pbmF0
:::ZScpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLnN0YXJ0
:::KDYwKQogICAgICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5zdG9wKCkKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKG1vZGU9J2RldGVybWlu
:::YXRlJykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuY29u
:::ZmlndXJlKHZhbHVlPW1heCgwLCBtaW4oMTAwLCBwY3QpKSkKICAgICAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PXRleHRv
:::KQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAnZXN0aW1hY2lvbic6
:::CiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29u
:::ZmlndXJlKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1ldlsxXSwg
:::Zmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWydhY2VudG8nXSkKICAgICAgICAg
:::ICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ3Jlc3VsdGFkb3MnOgogICAgICAgICAg
:::ICAgICAgICAgICAgICAjIHYyLjI2OiBsbGVnYW4gbG9zIHJlc3VsdGFkb3MgZGUg
:::bGEgYnVzcXVlZGEKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fbW9zdHJh
:::cl9yZXN1bHRhZG9zKGV2WzFdLCBldlsyXSkKICAgICAgICAgICAgICAgICAgICBl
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
:::biwgZ3J1cG89Tm9uZSk6CiAgICAgICAgICAgIGlmIG9uOgogICAgICAgICAgICAg
:::ICAgIyBmaW4gZGUgdGFyZWE6IFRPRE8gdnVlbHZlIGEgZXN0YXIgYWN0aXZvCiAg
:::ICAgICAgICAgICAgICBub21icmVzID0gc2V0KCkKICAgICAgICAgICAgICAgIGZv
:::ciBnIGluIEdSVVBPU19BQ0NJT04udmFsdWVzKCk6CiAgICAgICAgICAgICAgICAg
:::ICAgbm9tYnJlcy51cGRhdGUoZykKICAgICAgICAgICAgICAgIGVzdGFkbywgY3Vy
:::c29yID0gJ25vcm1hbCcsICdoYW5kMicKICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgIG5vbWJyZXMgPSBzZXQoR1JVUE9TX0FDQ0lPTi5nZXQoZ3J1cG8s
:::ICgpKSkKICAgICAgICAgICAgICAgIGVzdGFkbywgY3Vyc29yID0gJ2Rpc2FibGVk
:::JywgJ2Fycm93JwogICAgICAgICAgICBmb3Igbm9tYnJlIGluIG5vbWJyZXM6CiAg
:::ICAgICAgICAgICAgICBiID0gZ2V0YXR0cihzZWxmLCBub21icmUsIE5vbmUpCiAg
:::ICAgICAgICAgICAgICBpZiBiIGlzIG5vdCBOb25lIGFuZCBiLndpbmZvX2V4aXN0
:::cygpOgogICAgICAgICAgICAgICAgICAgIGIuY29uZmlndXJlKHN0YXRlPWVzdGFk
:::bywgY3Vyc29yPWN1cnNvcikKCiAgICAgICAgZGVmIF9pbmljaWFyKHNlbGYsIG9i
:::amV0aXZvLCBjZmcsIHRleHRvLCBncnVwbz0nZGVzY2FyZ2EnKToKICAgICAgICAg
:::ICAgaWYgc2VsZi5fb2N1cGFkbzoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygn
:::WWEgaGF5IHVuYSB0YXJlYSBlbiBjdXJzbzsgZXNwZXJhIGEgcXVlICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAndGVybWluZS4nLCAnYXZpc28nKQogICAgICAg
:::ICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgICAgIHNlbGYuX29jdXBhZG8g
:::PSBUcnVlCiAgICAgICAgICAgIHNlbGYuX2hhYmlsaXRhcl9hY2Npb25lcyhGYWxz
:::ZSwgZ3J1cG8pCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25maWd1cmUo
:::dGV4dD10ZXh0bykKICAgICAgICAgICAgdGhyZWFkaW5nLlRocmVhZCh0YXJnZXQ9
:::b2JqZXRpdm8sIGFyZ3M9KGNmZywpLCBkYWVtb249VHJ1ZSkuc3RhcnQoKQogICAg
:::ICAgICAgICByZXR1cm4gVHJ1ZQoKICAgICAgICBkZWYgX2Zpbl90YXJlYShzZWxm
:::LCB0aXBvLCBvaywgbWVuc2FqZT0nJyk6CiAgICAgICAgICAgIHNlbGYuX29jdXBh
:::ZG8gPSBGYWxzZQogICAgICAgICAgICBzZWxmLl9oYWJpbGl0YXJfYWNjaW9uZXMo
:::VHJ1ZSkKICAgICAgICAgICAgc2VsZi5iYXJyYS5zdG9wKCkKICAgICAgICAgICAg
:::c2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0nZGV0ZXJtaW5hdGUnKQogICAgICAg
:::ICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZSh2YWx1ZT0wKQogICAgICAgICAgICBp
:::ZiB0aXBvID09ICdkZXNjYXJnYScgYW5kIG9rOgogICAgICAgICAgICAgICAgc2Vs
:::Zi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQogICAgICAgICAg
:::ICAgICAgIyBMYSBkZXNjYXJnYSBmdWUgYmllbjogc2UgbGltcGlhIGxhIFVSTCBw
:::YXJhIGxhIHNpZ3VpZW50ZS4KICAgICAgICAgICAgICAgIHNlbGYuX3Jlc2V0X3Vy
:::bCgpCiAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAnYnVzcXVlZGEnIGFuZCBvazoK
:::ICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25maWd1cmUodGV4dD0n
:::TGlzdG8uJykKICAgICAgICAgICAgZWxpZiBub3Qgb2s6CiAgICAgICAgICAgICAg
:::ICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J1Rlcm1pbmFkbyBjb24g
:::ZXJyb3Jlcy4nKQogICAgICAgICAgICAgICAgaWYgdGlwbyA9PSAnZGVzY2FyZ2En
:::OgogICAgICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKAogICAg
:::ICAgICAgICAgICAgICAgICAgICAnRXJyb3InLCBtZW5zYWplIG9yICdObyBzZSBw
:::dWRvIGNvbXBsZXRhciBsYSB0YXJlYS4gJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAnUmV2aXNhIGVsIHJlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxlcy4nKQoKICAg
:::ICAgICBkZWYgX3VybF92YWxpZGEoc2VsZik6CiAgICAgICAgICAgIGlmIHNlbGYu
:::X2VuX3BsYWNlaG9sZGVyOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdQcmlt
:::ZXJvIHBlZ2EgbGEgVVJMIGRlbCB2aWRlbyBkZSBZb3VUdWJlLicsICdhdmlzbycp
:::CiAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICB1ID0gc2Vs
:::Zi5lbnRfdXJsLmdldCgpLnN0cmlwKCkuc3RyaXAoJyInKS5zdHJpcCgiJyIpCiAg
:::ICAgICAgICAgIGlmIG5vdCB1OgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdM
:::YSBVUkwgZXN0w6EgdmFjw61hLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICBy
:::ZXR1cm4gTm9uZQogICAgICAgICAgICBpZiBub3QgcmUubWF0Y2gocideaHR0cHM/
:::Oi8vJywgdSwgcmUuSSk6CiAgICAgICAgICAgICAgICBpZiByZS5tYXRjaChyJ153
:::d3dcLicsIHUsIHJlLkkpOgogICAgICAgICAgICAgICAgICAgIHUgPSAnaHR0cHM6
:::Ly8nICsgdQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAg
:::ICBzZWxmLl9sb2coJ0VzbyBubyBwYXJlY2UgdW5hIFVSTCAoZGViZSBlbXBlemFy
:::IHBvciAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdodHRwOi8vIG8g
:::aHR0cHM6Ly8pJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICByZXR1cm4g
:::Tm9uZQogICAgICAgICAgICAjIE9KTzogYXF1w60gTk8gc2UgcXVpdGEgbGlzdD07
:::IHNpIGxhIFVSTCB0cmFlIHVuYSBwbGF5bGlzdCwKICAgICAgICAgICAgIyBfYWNj
:::aW9uX2Rlc2NhcmdhciBwcmVndW50YXLDoSBxdcOpIGhhY2VyIGNvbiBlbGxhLgog
:::ICAgICAgICAgICByZXR1cm4gdQoKICAgICAgICBkZWYgX2FjY2lvbl9lc3RpbWFy
:::KHNlbGYpOgogICAgICAgICAgICB1cmwgPSBzZWxmLl91cmxfdmFsaWRhKCkKICAg
:::ICAgICAgICAgaWYgbm90IHVybDoKICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAgICAgICAgICAgY2ZnID0geyd1cmwn
:::OiB1cmx9CiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19lc3Rp
:::bWFyLCBjZmcsICdFc3RpbWFuZG8gdGFtYcOxby4uLicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2VzdGltYWNpb24nKQogICAgICAgICAgICBzZWxmLmxibF9l
:::c3RpbWFjaW9uLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIHRleHQ9J0NhbGN1
:::bGFuZG8uLi4nLCBmZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ3RleHRvMidd
:::KQoKICAgICAgICBkZWYgX2FjY2lvbl9kZXNjYXJnYXIoc2VsZik6CiAgICAgICAg
:::ICAgIHVybCA9IHNlbGYuX3VybF92YWxpZGEoKQogICAgICAgICAgICBpZiBub3Qg
:::dXJsOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2d1
:::YXJkYXIoKQogICAgICAgICAgICBwbGF5bGlzdCA9IEZhbHNlCiAgICAgICAgICAg
:::IGlmIGVzX3VybF9wbGF5bGlzdCh1cmwpOgogICAgICAgICAgICAgICAgciA9IG1l
:::c3NhZ2Vib3guYXNreWVzbm9jYW5jZWwoCiAgICAgICAgICAgICAgICAgICAgJ011
:::c2lrQUxBTiDigJQgbGlzdGEgZGUgcmVwcm9kdWNjacOzbicsCiAgICAgICAgICAg
:::ICAgICAgICAgJ0VzdGEgVVJMIHBlcnRlbmVjZSBhIHVuYSBsaXN0YSBkZSByZXBy
:::b2R1Y2Npw7NuLlxuXG4nCiAgICAgICAgICAgICAgICAgICAgJyAgU8ONICDihpIg
:::IGRlc2NhcmdhciBsYSBwbGF5bGlzdCBjb21wbGV0YVxuJwogICAgICAgICAgICAg
:::ICAgICAgICcgICAgICAgICAocGF1c2EgZGUgMiBzIGVudHJlIGNhbmNpb25lcylc
:::bicKICAgICAgICAgICAgICAgICAgICAnICBOTyAg4oaSICBkZXNjYXJnYXIgc29s
:::byBlc3RhIGNhbmNpw7NuXG4nCiAgICAgICAgICAgICAgICAgICAgJyAgQ2FuY2Vs
:::YXIgIOKGkiAgbm8gZGVzY2FyZ2FyIG5hZGEnKQogICAgICAgICAgICAgICAgaWYg
:::ciBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRGVzY2Fy
:::Z2EgY2FuY2VsYWRhLicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgICAgIGlmIHI6CiAgICAgICAgICAgICAgICAgICAgcGxh
:::eWxpc3QgPSBUcnVlCiAgICAgICAgICAgICAgICBlbGlmIGVzX3NvbG9fbGlzdGEo
:::dXJsKToKICAgICAgICAgICAgICAgICAgICAjIEVzIHVuYSBwbGF5bGlzdCBwdXJh
:::OiBubyBoYXkgInVuYSBjYW5jacOzbiIgYWjDrQogICAgICAgICAgICAgICAgICAg
:::IHNlbGYuX2xvZygnRXNhIFVSTCBlcyB1bmEgbGlzdGEgY29tcGxldGE7IHNlIGRl
:::c2NhcmdhcsOhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VudGVy
:::YS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgIHBsYXlsaXN0ID0gVHJ1
:::ZQogICAgICAgICAgICBjZmcgPSB7J3VybCc6IHVybCwgJ3BsYXlsaXN0JzogcGxh
:::eWxpc3R9CiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19kZXNj
:::YXJnYXIsIGNmZywgJ0Rlc2NhcmdhbmRvLi4uJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnZGVzY2FyZ2EnKQoKICAgICAgICBkZWYgX2FjY2lvbl9jb21wcm9i
:::YXIoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAg
:::ICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fY29tcHJvYmFyLCB7fSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnQ29tcHJvYmFuZG8gbGEgY2FycGV0YS4uLics
:::ICdjb21wcm9iYWNpb24nKQoKICAgICAgICBkZWYgX2FjY2lvbl9hY3R1YWxpemFy
:::KHNlbGYpOgogICAgICAgICAgICBpZiBub3QgWVRfRExQOgogICAgICAgICAgICAg
:::ICAgc2VsZi5fbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvOyBlamVjdXRh
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2Eu
:::YmF0LicsICdlcnJvcicpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2FjdHVhbGl6YXIsIHt9LAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdBY3R1YWxpemFuZG8geXQtZGxwLi4uJywg
:::J2FjdHVhbGl6YWNpb24nKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBoaWxvcwogICAgICAgIGRlZiBf
:::aGlsb19lc3RpbWFyKHNlbGYsIGNmZyk6CiAgICAgICAgICAgIGNvbGEgPSBzZWxm
:::LmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAg
:::ICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4gRWplY3V0
:::YSAnCiAgICAgICAgICAgICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5i
:::YXQgcGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ3l0LWRscCBubyBkaXNwb25pYmxl
:::JykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBs
:::b2coJ09idGVuaWVuZG8gaW5mb3JtYWNpw7NuIGRlbCB2aWRlby4uLicsICdncmlz
:::JykKICAgICAgICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dhcm5p
:::bmdzJzogVHJ1ZSwgJ25vcGxheWxpc3QnOiBUcnVlLAogICAgICAgICAgICAgICAg
:::ICAgICAnc29ja2V0X3RpbWVvdXQnOiAzMCwgJ2xvZ2dlcic6IFJFR0lTVFJPfQog
:::ICAgICAgICAgICAgICAgX2FudGlfYm90KG8pCiAgICAgICAgICAgICAgICBpZiBl
:::c191cmxfcGxheWxpc3QoY2ZnWyd1cmwnXSk6CiAgICAgICAgICAgICAgICAgICAg
:::bG9nKCcobGEgVVJMIGNvbnRpZW5lIHVuYSBwbGF5bGlzdDogbGEgZXN0aW1hY2nD
:::s24gZXMgJwogICAgICAgICAgICAgICAgICAgICAgICAnc29sbyBkZWwgdmlkZW8g
:::cGVnYWRvKScsICdncmlzJykKICAgICAgICAgICAgICAgIHdpdGggWVRfRExQLllv
:::dXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICAgICAgaW5mbyA9IHlk
:::bC5leHRyYWN0X2luZm8oY2ZnWyd1cmwnXSwgZG93bmxvYWQ9RmFsc2UpCiAgICAg
:::ICAgICAgICAgICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAgICAg
:::ICAgICAgaWYgbm90IGR1cjoKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIHNl
:::IHB1ZG8gb2J0ZW5lciBsYSBkdXJhY2nDs24gZGVsIHZpZGVvLicsICdlcnJvcicp
:::CiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ1Np
:::biBkYXRvcyBwYXJhIGVzdGltYXInKSkKICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgICAgIGNsYXZlID0gc2VsZi5fZm10X2FjdHVhbF9zb2xv
:::KEFKVVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FBQycpKQogICAgICAgICAgICAgICAg
:::dGFtID0gZXN0aW1hcl9ieXRlcyhkdXIsIGNsYXZlLCBBSlVTVEVTLmdldCgnY2Fs
:::aWRhZCcpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBib29s
:::KEFKVVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAgICAgICAg
:::dGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0aXRsZScpIG9yICcnKVs6NzBdCiAgICAg
:::ICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICAgICAgbG9nKCfi
:::maogJyArIHRpdHVsbywgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICB0ZXh0byA9
:::IChmJ357dGFtIC8gMTA0ODU3NjouMWZ9IE1CIMK3ICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGYnZHVyYWNpw7NuIHtmbXRfdGllbShkdXIpfSDCtyAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICBmJ3tjbGF2ZX0ge0FKVVNURVMuZ2V0KCJjYWxp
:::ZGFkIiwgIiIpfScucnN0cmlwKCkpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgo
:::J2VzdGltYWNpb24nLCB0ZXh0bykpCiAgICAgICAgICAgICAgICBsb2coJ0VzdGlt
:::YWNpw7NuOiAnICsgdGV4dG8sICdvaycpCiAgICAgICAgICAgICAgICBsb2coJ0Vs
:::IHRhbWHDsW8gcmVhbCBwdWVkZSB2YXJpYXIgYWxnbyBzZWfDum4gbGEgZnVlbnRl
:::LicsCiAgICAgICAgICAgICAgICAgICAgJ2dyaXMnKQogICAgICAgICAgICBleGNl
:::cHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBsb2coZidObyBzZSBw
:::dWRvIGVzdGltYXI6IHtzZWxmLl9tc2dfZXJyb3IoZSl9JywgJ2Vycm9yJykKICAg
:::ICAgICAgICAgICAgIGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICdObyBzZSBwdWRv
:::IGVzdGltYXInKSkKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnZmluJywgJ2VzdGltYWNpb24nLCBUcnVlLCAnJykpCgogICAg
:::ICAgIGRlZiBfZm10X2FjdHVhbF9zb2xvKHNlbGYsIGNsYXZlKToKICAgICAgICAg
:::ICAgcmV0dXJuIGNsYXZlIGlmIGNsYXZlIGluIEZPUk1BVE9TIGVsc2UgJ0FBQycK
:::CiAgICAgICAgZGVmIF9kZXNjYXJnYXJfdW5hKHNlbGYsIHVybCwgY2xhdmUsIGNh
:::bGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBjb2xhKToKICAgICAgICAgICAgIiIiRGVzY2FyZ2EgeSBjb252aWVy
:::dGUgVU5BIFVSTC4gRGV2dWVsdmUgZWwgUGF0aCBmaW5hbCBvIE5vbmUuIiIiCiAg
:::ICAgICAgICAgIGlmIGNsYXZlID09ICdXTUEnOgogICAgICAgICAgICAgICAgcmV0
:::dXJuIGRlc2Nhcmdhcl93bWEodXJsLCBjYWxpZGFkX2FyZywgZGVzdGlubywgZW1i
:::ZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEp
:::WzFdCiAgICAgICAgICAgIGlmIGNsYXZlID09ICdBVkknOgogICAgICAgICAgICAg
:::ICAgcmV0dXJuIGRlc2Nhcmdhcl9hdmkodXJsLCBkZXN0aW5vLCBjb2xhKVsxXQog
:::ICAgICAgICAgICByZXR1cm4gZGVzY2FyZ2FyX2F1ZGlvKHVybCwgY2xhdmUsIGNh
:::bGlkYWRfYXJnLCBkZXN0aW5vLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbGEpWzFdCgogICAgICAgIGRlZiBfZGVzY2FyZ2Fy
:::X2xvdGUoc2VsZiwgdXJscywgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVzdGlubywgY29sYSwgdGl0dWxv
:::cz1Ob25lLCB0aXR1bG9fcGw9Tm9uZSk6CiAgICAgICAgICAgICIiIkJhamEgdW5h
:::IGxpc3RhIGRlIFVSTHMgdW5hIGEgdW5hLCBjb24gMiBzIGRlIGRlc2NhbnNvIGVu
:::dHJlCiAgICAgICAgICAgIGNhbmNpb25lcyBwYXJhIG5vIHNhdHVyYXIgYSBZb3VU
:::dWJlLiBTaXJ2ZSBhIGxhcyBwbGF5bGlzdHMKICAgICAgICAgICAgKHYyLjE1KSB5
:::IGEgbGFzIGRlc2NhcmdhcyBtdWx0aXBsZXMgZGUgbGEgYnVzcXVlZGEgKHYyLjI2
:::KS4KICAgICAgICAgICAgRGV2dWVsdmUgKGRlc2NhcmdhZGFzLCB0b3RhbCkuIiIi
:::CiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRvdGFsID0g
:::bGVuKHVybHMpCiAgICAgICAgICAgIGlmIHRpdHVsb19wbDoKICAgICAgICAgICAg
:::ICAgIGxvZyhmJ1BsYXlsaXN0IMKre3RpdHVsb19wbH3CuyDigJQge3RvdGFsfSB2
:::w61kZW8ocykuJywgJ3RpdHVsbycpCiAgICAgICAgICAgIG9rYXMgPSAwCiAgICAg
:::ICAgICAgIGZhbGxvcyA9IFtdCiAgICAgICAgICAgIGZvciBpLCB1IGluIGVudW1l
:::cmF0ZSh1cmxzKToKICAgICAgICAgICAgICAgIHRpdCA9ICh0aXR1bG9zW2ldIGlm
:::IHRpdHVsb3MgYW5kIGkgPCBsZW4odGl0dWxvcykKICAgICAgICAgICAgICAgICAg
:::ICAgICBhbmQgdGl0dWxvc1tpXSBlbHNlIHUpWzo3MF0KICAgICAgICAgICAgICAg
:::IGlmIGk6CiAgICAgICAgICAgICAgICAgICAgdGltZS5zbGVlcCgyKSAgICMgZGVz
:::Y2Fuc28gZW50cmUgY2FuY2lvbmVzCiAgICAgICAgICAgICAgICBsb2coZidbe2kg
:::KyAxfS97dG90YWx9XSDimaoge3RpdH0nLCAndGl0dWxvJykKICAgICAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0gc2VsZi5fZGVz
:::Y2FyZ2FyX3VuYSh1LCBjbGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZW1iZWJlciwgZGVz
:::dGlubywgY29sYSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMg
:::ZTI6CiAgICAgICAgICAgICAgICAgICAgaWYgX2VzX3Jlc3RyaWNjaW9uX2VkYWQo
:::c3RyKGUyKSk6CiAgICAgICAgICAgICAgICAgICAgICAgICMgdjIuMTU6IHZpZGVv
:::IHJlc3RyaW5naWRvIHBvciBlZGFkOiBuaW5ndW5hIHbDrWEKICAgICAgICAgICAg
:::ICAgICAgICAgICAgIyBzaXJ2ZSBzaW4gc2VzacOzbiBhYmllcnRhLiBTZSBzYWx0
:::YSBjb24gYXZpc28KICAgICAgICAgICAgICAgICAgICAgICAgIyBjbGFybyB5IGxh
:::IGxpc3RhIHNpZ3VlIGNvbiBsYXMgZGVtw6FzIGNhbmNpb25lcy4KICAgICAgICAg
:::ICAgICAgICAgICAgICAgbG9nKGYn4pyWIFt7aSArIDF9L3t0b3RhbH1dIHt0aXR9
:::OiB0aWVuZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnUkVTVFJJQ0NJ
:::w5NOIERFIEVEQUQ7IFlvdVR1YmUgbm8gZGVqYSAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnYmFqYXJsYSBzaW4gc2VzacOzbiBhYmllcnRhLiBCdXNjYSBv
:::dHJhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICd2ZXJzacOzbiBzaW4g
:::bGEgcmVzdHJpY2Npw7NuLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIGZhbGxvcy5hcHBlbmQodGl0ICsgJyAocmVzdHJpY2Npw7NuIGRlIGVkYWQp
:::JykKICAgICAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAg
:::ICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUyKSk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgICMgYmxvcXVlbyBhbnRpLWJvdDogYWJvcnRhciBwYXJhIHF1
:::ZSBlbCByZWludGVudG8KICAgICAgICAgICAgICAgICAgICAgICAgIyBhdXRvbcOh
:::dGljbyBkZSBfaGlsb19kZXNjYXJnYXIgc2UgZW5jYXJndWUKICAgICAgICAgICAg
:::ICAgICAgICAgICAgcmFpc2UKICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0g
:::Tm9uZQogICAgICAgICAgICAgICAgICAgIGxvZyhmJ+KcliBbe2kgKyAxfS97dG90
:::YWx9XSBGYWxsw7M6IHtzZWxmLl9tc2dfZXJyb3IoZTIpfScsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdlcnJvcicpCiAgICAgICAgICAgICAgICBpZiBhcmNoaXZv
:::IGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygpOgogICAgICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gZm10X3RhbShQYXRo
:::KGFyY2hpdm8pLnN0YXQoKS5zdF9zaXplKQogICAgICAgICAgICAgICAgICAgIGV4
:::Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSAnPycK
:::ICAgICAgICAgICAgICAgICAgICBsb2coZicgICDinJQge1BhdGgoYXJjaGl2byku
:::bmFtZX0gICh7dGFtfSknCiAgICAgICAgICAgICAgICAgICAgICAgIGYne3RleHRv
:::X2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKX0nLCAnb2snKQogICAgICAgICAg
:::ICAgICAgICAgIG9rYXMgKz0gMQogICAgICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgICAgICBmYWxsb3MuYXBwZW5kKHRpdCkKICAgICAgICAgICAgbG9n
:::KGYnTGlzdGEgdGVybWluYWRhOiB7b2thc30gZGUge3RvdGFsfSBkZXNjYXJnYWRh
:::KHMpLicsCiAgICAgICAgICAgICAgICAnb2snIGlmIG5vdCBmYWxsb3MgZWxzZSAn
:::YXZpc28nKQogICAgICAgICAgICBpZiBmYWxsb3M6CiAgICAgICAgICAgICAgICBs
:::b2coJ1NpbiBkZXNjYXJnYXI6ICcKICAgICAgICAgICAgICAgICAgICArICcgwrcg
:::Jy5qb2luKGZbOjQwXSBmb3IgZiBpbiBmYWxsb3NbOjhdKQogICAgICAgICAgICAg
:::ICAgICAgICsgKCcuLi4nIGlmIGxlbihmYWxsb3MpID4gOCBlbHNlICcnKSwgJ2dy
:::aXMnKQogICAgICAgICAgICByZXR1cm4gb2thcywgdG90YWwKCiAgICAgICAgZGVm
:::IF9kZXNjYXJnYXJfcGxheWxpc3Qoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRhZF9h
:::cmcsIGVtYmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVz
:::dGlubywgY29sYSk6CiAgICAgICAgICAgICIiIkJhamEgdW5hIGxpc3RhIGVudGVy
:::YSBkZSBZb3VUdWJlLCB1bmEgY2FuY2lvbiB0cmFzIG90cmEuCiAgICAgICAgICAg
:::IERldnVlbHZlIChkZXNjYXJnYWRhcywgdG90YWwpLiIiIgogICAgICAgICAgICBk
:::ZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::bG9nJywgbSwgdCkpCgogICAgICAgICAgICBsb2coJ0xleWVuZG8gbGEgbGlzdGEg
:::ZGUgcmVwcm9kdWNjacOzbi4uLicsICdncmlzJykKICAgICAgICAgICAgbyA9IHsn
:::cXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3MnOiBUcnVlLAogICAgICAgICAgICAg
:::ICAgICdleHRyYWN0X2ZsYXQnOiAnaW5fcGxheWxpc3QnLCAnc29ja2V0X3RpbWVv
:::dXQnOiAzMCwKICAgICAgICAgICAgICAgICAnbG9nZ2VyJzogUkVHSVNUUk99CiAg
:::ICAgICAgICAgIF9hbnRpX2JvdChvKQogICAgICAgICAgICB3aXRoIFlUX0RMUC5Z
:::b3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5l
:::eHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1GYWxzZSkKICAgICAgICAgICAgZW50
:::cmFkYXMgPSBsaXN0KGluZm8uZ2V0KCdlbnRyaWVzJykgb3IgW10pCiAgICAgICAg
:::ICAgIGlmIG5vdCBlbnRyYWRhczoKICAgICAgICAgICAgICAgIGxvZygnTm8gc2Ug
:::dmlvIG5pbmd1bmEgY2FuY2nDs24gZW4gbGEgbGlzdGE7IHNlIGludGVudGEgJwog
:::ICAgICAgICAgICAgICAgICAgICdjb21vIHZpZGVvIHN1ZWx0by4nLCAnYXZpc28n
:::KQogICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEo
:::c2luX3BsYXlsaXN0KHVybClbMF0sIGNsYXZlLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcsIGVtYmViZXIs
:::IGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBjb2xhKQogICAgICAgICAgICAgICAgcmV0dXJuICgxIGlmIGFyY2hp
:::dm8gZWxzZSAwKSwgMQogICAgICAgICAgICB0aXR1bG9fcGwgPSBzdHIoaW5mby5n
:::ZXQoJ3RpdGxlJykgb3IgJ2xpc3RhJylbOjcwXQogICAgICAgICAgICB1cmxzLCB0
:::aXR1bG9zID0gW10sIFtdCiAgICAgICAgICAgIGZvciBlIGluIGVudHJhZGFzOgog
:::ICAgICAgICAgICAgICAgdSA9IHN0cihlLmdldCgnd2VicGFnZV91cmwnKSBvciBl
:::LmdldCgndXJsJykgb3IgJycpCiAgICAgICAgICAgICAgICBpZiB1IGFuZCBub3Qg
:::dS5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAgICAgICAgICAgICAgICAgdSA9ICdo
:::dHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyB1CiAgICAgICAgICAg
:::ICAgICBpZiBub3QgdSBhbmQgZS5nZXQoJ2lkJyk6CiAgICAgICAgICAgICAgICAg
:::ICAgdSA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyBzdHIo
:::ZVsnaWQnXSkKICAgICAgICAgICAgICAgIGlmIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0
:::dHAnKToKICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAg
:::ICAgdXJscy5hcHBlbmQodSkKICAgICAgICAgICAgICAgIHRpdHVsb3MuYXBwZW5k
:::KHN0cihlLmdldCgndGl0bGUnKSBvciB1IG9yICc/JylbOjcwXSkKICAgICAgICAg
:::ICAgcmV0dXJuIHNlbGYuX2Rlc2Nhcmdhcl9sb3RlKHVybHMsIGNsYXZlLCBjYWxp
:::ZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGRlc3Rpbm8sIGNvbGEsIHRpdHVsb3M9dGl0dWxvcywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRpdHVsb19wbD10aXR1
:::bG9fcGwpCgogICAgICAgIGRlZiBfaGlsb19kZXNjYXJnYXIoc2VsZiwgY2ZnKToK
:::ICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxv
:::ZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycs
:::IG0sIHQpKQoKICAgICAgICAgICAgIyB2Mi4yNjogY2ZnIHB1ZWRlIHRyYWVyICds
:::b3RlJyAoZGVzY2FyZ2FzIGRlIGxhIGJ1c3F1ZWRhKQogICAgICAgICAgICAjIHNp
:::biAndXJsJyBpbmRpdmlkdWFsCiAgICAgICAgICAgIHVybCA9IGNmZy5nZXQoJ3Vy
:::bCcsICcnKQogICAgICAgICAgICBjbGF2ZSA9IHNlbGYuX2ZtdF9hY3R1YWxfc29s
:::byhBSlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKSkKICAgICAgICAgICAgY2Fs
:::aWRhZCA9IEFKVVNURVMuZ2V0KCdjYWxpZGFkJywgJzEyOGsnKQogICAgICAgICAg
:::ICBlbWJlYmVyID0gYm9vbChBSlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUpKQog
:::ICAgICAgICAgICBkZXN0aW5vID0gcnV0YV9leHBhbmQoCiAgICAgICAgICAgICAg
:::ICBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVmZWN0
:::bygpKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGlmIFlUX0RM
:::UCBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxvZygneXQtZGxwIG5vIGVz
:::dMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLicsICdlcnJv
:::cicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2Fy
:::Z2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3l0LWRs
:::cCBubyBlc3TDoSBpbnN0YWxhZG8uJykpCiAgICAgICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgICAgICBkZXN0aW5vLm1rZGlyKHBhcmVudHM9VHJ1ZSwg
:::ZXhpc3Rfb2s9VHJ1ZSkKICAgICAgICAgICAgICAgIGlmIGNsYXZlIGluICgnRkxB
:::QycsICdXQVYnKToKICAgICAgICAgICAgICAgICAgICBjYWxpZGFkX2FyZyA9ICcw
:::JwogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBjYWxp
:::ZGFkX2FyZyA9IChyZS5zdWIocidbXjAtOV0nLCAnJywgc3RyKGNhbGlkYWQpKQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIG9yICgnMTI4JyBpZiBj
:::bGF2ZSA9PSAnQUFDJyBlbHNlICczMjAnKSkKICAgICAgICAgICAgICAgIGlmIGNm
:::Zy5nZXQoJ2xvdGUnKToKICAgICAgICAgICAgICAgICAgICAjIHYyLjI2OiBkZXNj
:::YXJnYSBtdWx0aXBsZSBkZXNkZSBsYSBidXNxdWVkYSAoY29sYSBkZQogICAgICAg
:::ICAgICAgICAgICAgICMgY2FuY2lvbmVzIGVsZWdpZGFzIGVuIGVsIGFyYm9sIGRl
:::IHJlc3VsdGFkb3MpCiAgICAgICAgICAgICAgICAgICAgb2thcywgdG90YWwgPSBz
:::ZWxmLl9kZXNjYXJnYXJfbG90ZSgKICAgICAgICAgICAgICAgICAgICAgICAgY2Zn
:::Wydsb3RlJ10sIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgY29sYSkKICAgICAgICAgICAgICAgICAg
:::ICBpZiBva2FzIGFuZCBva2FzID09IHRvdGFsOgogICAgICAgICAgICAgICAgICAg
:::ICAgICBsb2coZidDYXJwZXRhOiB7ZGVzdGlub30nLCAnZ3JpcycpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgVHJ1
:::ZSwgJycpKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmJ1NlIGRlc2Nhcmdhcm9u
:::IHtva2FzfSBkZSB7dG90YWx9IGRlIGxhICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICdzZWxlY2Npb24uIFJldmlzYSBlbCByZWdpc3RybzsgbGFz
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdmYWxsYWRhcyBz
:::ZSBwdWVkZW4gcmVpbnRlbnRhci4nKSkKICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgICAgIGlmIGNmZy5nZXQoJ3BsYXlsaXN0Jyk6CiAgICAg
:::ICAgICAgICAgICAgICAgb2thcywgdG90YWwgPSBzZWxmLl9kZXNjYXJnYXJfcGxh
:::eWxpc3QoCiAgICAgICAgICAgICAgICAgICAgICAgIHVybCwgY2xhdmUsIGNhbGlk
:::YWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLCBjb2xhKQogICAgICAgICAgICAgICAg
:::ICAgIGlmIG9rYXMgYW5kIG9rYXMgPT0gdG90YWw6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGxvZyhmJ0NhcnBldGE6IHtkZXN0aW5vfScsICdncmlzJykKICAgICAg
:::ICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBU
:::cnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAg
:::ICAgICAgICAgICAgY29sYS5wdXQoKAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZidTZSBkZXNjYXJnYXJvbiB7b2thc30gZGUge3RvdGFsfSBkZSBs
:::YSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAncGxheWxpc3QuIExhIFVS
:::TCBubyBzZSBoYSBib3JyYWRvIHBvciBzaSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAncXVpZXJlcyByZWludGVudGFybG8uJykpCiAgICAgICAgICAgICAg
:::ICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICB1cmxfdW5pY2EgPSBzaW5fcGxh
:::eWxpc3QodXJsKVswXQogICAgICAgICAgICAgICAgIyB2Mi4xNTogZXNjYWxlcmEg
:::YXV0b23DoXRpY2EgZGUgcmVpbnRlbnRvczogcHJpbWVybyBsYQogICAgICAgICAg
:::ICAgICAgIyB2w61hIGNsw6FzaWNhIGRlIGxhIHYyLjg7IHNpIFlvdVR1YmUgcGlk
:::ZSBjb25maXJtYWNpw7NuLAogICAgICAgICAgICAgICAgIyBsYXMgdsOtYXMgbcOz
:::dmlsZXMgZGUgbGEgdjIuOS4gTGEgcmVzdHJpY2Npw7NuIGRlIGVkYWQgc2UKICAg
:::ICAgICAgICAgICAgICMgZGV0ZWN0YSBhcGFydGUgKHJlaW50ZW50YXIgbm8gc2ly
:::dmUpIGNvbiBzdSBhdmlzby4KICAgICAgICAgICAgICAgIGFyY2hpdm8sIGNsYXNl
:::LCBtc2dfZXJyID0gZGVzY2FyZ2FfY29uX2VzY2FsZXJhKAogICAgICAgICAgICAg
:::ICAgICAgIHNlbGYsIHVybF91bmljYSwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJl
:::YmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAgIGNvbGEpCiAgICAgICAg
:::ICAgICAgICBpZiBhcmNoaXZvIGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygpOgog
:::ICAgICAgICAgICAgICAgICAgIGFyY2hpdm8gPSBQYXRoKGFyY2hpdm8pCiAgICAg
:::ICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB0YW0g
:::PSBmbXRfdGFtKGFyY2hpdm8uc3RhdCgpLnN0X3NpemUpCiAgICAgICAgICAgICAg
:::ICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICAgICAgICAgIHRh
:::bSA9ICc/JwogICAgICAgICAgICAgICAgICAgIGxvZyhmJ+KclCDCoUxpc3RvISAg
:::e2FyY2hpdm8ubmFtZX0gICh7dGFtfSknCiAgICAgICAgICAgICAgICAgICAgICAg
:::IGYne3RleHRvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKX0nLCAnb2snKQog
:::ICAgICAgICAgICAgICAgICAgICMgdjIuMTQ6IHNpIHF1ZWRvIGNvbiBjYWxpZGFk
:::IG1hcyBiYWphIHF1ZSBsYSBwZWRpZGEsCiAgICAgICAgICAgICAgICAgICAgIyBw
:::cmVndW50YXIgc2kgc2UgcmVpbnRlbnRhIHBvciBvdHJhcyB2aWFzIChxdWVkYXJh
:::CiAgICAgICAgICAgICAgICAgICAgIyBjb24gbGEgbWVqb3IgZGUgbGFzIGRvcykg
:::byBzZSBjb25zZXJ2YSBlc3RhLgogICAgICAgICAgICAgICAgICAgIGFyY2hpdm8g
:::PSByZWludGVudG9fY2FsaWRhZCgKICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::ZiwgdXJsX3VuaWNhLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGRlc3Rpbm8sIGFyY2hpdm8sIGNvbGEpCiAgICAg
:::ICAgICAgICAgICAgICAgbG9nKGYnQ2FycGV0YToge2FyY2hpdm8ucGFyZW50fScs
:::ICdncmlzJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdk
:::ZXNjYXJnYScsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgIGVsaWYgY2xhc2Ug
:::PT0gJ2VkYWQnOgogICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIE5vIHNlIHB1
:::ZWRlIGRlc2NhcmdhcjogZWwgdmlkZW8gdGllbmUgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAnUkVTVFJJQ0NJw5NOIERFIEVEQUQuIE5vIGVzIHVuIGZhbGxvIGRl
:::IGxhICcKICAgICAgICAgICAgICAgICAgICAgICAgJ2FwcDogWW91VHViZSBubyBk
:::ZWphIGJhamFyIGVzZSB2aWRlbyBzaW4gdW5hICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ3Nlc2nDs24gYWJpZXJ0YS4nLCAnZXJyb3InKQogICAgICAgICAgICAg
:::ICAgICAgIGxvZygnUXXDqSBoYWNlcjogYnVzY2Egb3RyYSB2ZXJzacOzbiBkZSBs
:::YSBjYW5jacOzbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICdzaW4gcmVzdHJp
:::Y2Npw7NuIGRlIGVkYWQgKGx5cmljIHZpZGVvLCByYWRpbyAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdlZGl0LCBvdHJvIGNhbmFsKSB5IGRlc2NhcmdhIGVzYS4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgbG9nKCdTaSB0aWVuZXMgc2Vz
:::acOzbiBhYmllcnRhIGVuIHR1IG5hdmVnYWRvciwgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAnZWxpZ2UgwqtVc2FyIGNvb2tpZXMgZGUgLi4uwrsgZW4gwqtTaSBZ
:::b3VUdWJlICcKICAgICAgICAgICAgICAgICAgICAgICAgJ2Jsb3F1ZWE6wrsgeSB2
:::dWVsdmUgYSBpbnRlbnRhcmxvOiBjb24gdHUgc2VzacOzbiAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdhYmllcnRhIFlvdVR1YmUgc3VlbGUgZGVqYXIgZGVzY2Fy
:::Z2FybG8uJywKICAgICAgICAgICAgICAgICAgICAgICAgJ2dyaXMnKQogICAgICAg
:::ICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2Us
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdFbCB2aWRlbyB0aWVuZSBy
:::ZXN0cmljY2nDs24gZGUgZWRhZDogbm8gc2UgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAncHVlZGUgZGVzY2FyZ2FyLiBCdXNjYSBvdHJvIHZpZGVvIHNp
:::biBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdyZXN0cmljY2nD
:::s24uJykpCiAgICAgICAgICAgICAgICBlbGlmIGNsYXNlID09ICdib3QnOgogICAg
:::ICAgICAgICAgICAgICAgIGxvZygn4pyWIFlvdVR1YmUgcGlkacOzIHZlcmlmaWNh
:::Y2nDs24gcG9yIHRvZGFzIGxhcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICd2
:::w61hczogJyArIChtc2dfZXJyIG9yICcnKVs6MjUwXSwgJ2Vycm9yJykKICAgICAg
:::ICAgICAgICAgICAgICBsb2coJ1NvbHVjacOzbiBmaWFibGU6IGVuIMKrU2kgWW91
:::VHViZSBibG9xdWVhOsK7ICcKICAgICAgICAgICAgICAgICAgICAgICAgJ2VsaWdl
:::IFVzYXIgY29va2llcyBkZSBGaXJlZm94IChvIHR1IG5hdmVnYWRvcikgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAneSByZWludGVudGE6IGNvbiB0dSBzZXNpw7Nu
:::IGFiaWVydGEgWW91VHViZSBubyAnCiAgICAgICAgICAgICAgICAgICAgICAgICd2
:::dWVsdmUgYSBwZWRpciB2ZXJpZmljYWNpw7NuLicsICdncmlzJykKICAgICAgICAg
:::ICAgICAgICAgICBsb2coJ1RhbWJpw6luIHN1ZWxlbiBmdW5jaW9uYXI6IGVzcGVy
:::YXIgdW5vcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdtaW51dG9zLCBwdWxz
:::YXIgQ3RybCtVIChhY3R1YWxpemFyIHl0LWRscCkgbyAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICdwcm9iYXIgY29uIG90cmEgcmVkIChlbCB3aWZpIGRlIGNhc2Ep
:::LicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2Zpbics
:::ICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnTm8gc2UgcHVkbyBjb21wbGV0YXIgbGEgZGVzY2FyZ2EgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnKHZlcmlmaWNhY2nDs24gZGUgWW91VHViZSku
:::IFJldmlzYSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdyZWdp
:::c3Ryby4nKSkKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCfinJYgTm8gc2UgcHVkbyBkZXNjYXJnYXI6ICcgKyAobXNnX2VyciBv
:::ciAnJykKICAgICAgICAgICAgICAgICAgICAgICAgWzoyNTBdLCAnZXJyb3InKQog
:::ICAgICAgICAgICAgICAgICAgIGxvZygnU2UgcHJvYsOzIGF1dG9tw6F0aWNhbWVu
:::dGUgcG9yIHRvZGFzIGxhcyB2w61hcyAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICdpbnRlcm5hcy4gQ29uc2Vqb3M6IHJldmlzYSBsYSBVUkwgeSB0dSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICdjb25leGnDs247IHNpIFlvdVR1YmUgY2FtYmnD
:::syBhbGdvLCBwdWxzYSBDdHJsK1UgJwogICAgICAgICAgICAgICAgICAgICAgICAn
:::KGFjdHVhbGl6YXIgeXQtZGxwKSB5IHJlaW50ZW50YS4nLCAnZ3JpcycpCiAgICAg
:::ICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxz
:::ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ05vIHNlIHB1ZG8gY29t
:::cGxldGFyIGxhIGRlc2NhcmdhLiBSZXZpc2EgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnZWwgcmVnaXN0cm8gcGFyYSBtw6FzIGRldGFsbGVzLicpKQog
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAg
:::ICBub21icmVfZXhjID0gdHlwZShlKS5fX25hbWVfXwogICAgICAgICAgICAgICAg
:::aWYgbm9tYnJlX2V4YyA9PSAnRG93bmxvYWRFcnJvcic6CiAgICAgICAgICAgICAg
:::ICAgICAgbGluZWFzID0gW2wgZm9yIGwgaW4gc3RyKGUpLnN0cmlwKCkuc3BsaXRs
:::aW5lcygpIGlmIGwuc3RyaXAoKV0KICAgICAgICAgICAgICAgICAgICBtc2cgPSBs
:::aW5lYXNbMF1bOjMwMF0gaWYgbGluZWFzIGVsc2UgJ2Vycm9yIGRlc2Nvbm9jaWRv
:::JwogICAgICAgICAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZSkp
:::OgogICAgICAgICAgICAgICAgICAgICAgICBpZiBfQU5USV9CT1RbJ2NvbWJvJ10g
:::PT0gMDoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGxvZygnWW91VHViZSBl
:::c3TDoSBwaWRpZW5kbyB2ZXJpZmljYWNpw7NuICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnYW50aS1ib3QgcGFyYSBlc3RhIHJlZC4gUmVpbnRlbnRh
:::bmRvIGNvbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3VuYSB2
:::w61hIGludGVybmEgYWx0ZXJuYXRpdmEuLi4nLCAnYXZpc28nKQogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgX0FOVElfQk9UWydjb21ibyddID0gMQogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHRpbWUuc2xlZXAoMykgICAjIHJlc3Bpcm8gcGFyYSBlbCA0MjkK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9oaWxvX2Rlc2Nh
:::cmdhcihjZmcpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBmaW5hbGx5OgogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDAKICAg
:::ICAgICAgICAgICAgICAgICAgICAgbG9nKCfinJYgWW91VHViZSBzaWd1ZSBwaWRp
:::ZW5kbyB2ZXJpZmljYWNpw7NuOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICArIG1zZywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdT
:::b2x1Y2nDs24gZmlhYmxlOiBlbiDCq1NpIFlvdVR1YmUgYmxvcXVlYTrCuyAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnZWxpZ2UgVXNhciBjb29raWVzIGRl
:::IEZpcmVmb3ggKG8gdHUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ25h
:::dmVnYWRvcikgeSByZWludGVudGE6IGNvbiB0dSBzZXNpw7NuICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdhYmllcnRhIFlvdVR1YmUgbm8gdnVlbHZlIGEg
:::cGVkaXIgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3ZlcmlmaWNhY2nD
:::s24uJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgICAgICBsb2coJ1RhbWJp
:::w6luIHN1ZWxlbiBmdW5jaW9uYXI6IGVzcGVyYXIgdW5vcyAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnbWludXRvcywgcHVsc2FyIEN0cmwrVSAoYWN0dWFs
:::aXphciB5dC1kbHApICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdvIHBy
:::b2JhciBjb24gb3RyYSByZWQgKGVsIHdpZmkgZGUgY2FzYSkuJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdncmlzJykKICAgICAgICAgICAgICAgICAgICBl
:::bHNlOgogICAgICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBObyBzZSBwdWRv
:::IGRlc2NhcmdhcjogJyArIG1zZywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAg
:::ICAgICAgbG9nKCdDb25zZWpvczogcmV2aXNhIGxhIFVSTCB5IHR1IGNvbmV4acOz
:::bjsgc2kgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1lvdVR1YmUgY2Ft
:::YmnDsyBhbGdvLCBwdWxzYSBDdHJsK1UgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJyhhY3R1YWxpemFyIHl0LWRscCkgeSByZWludGVudGEuJywgJ2dyaXMn
:::KQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBsb2co
:::ZifinJYgRXJyb3IgaW5lc3BlcmFkbyAoe25vbWJyZV9leGN9KToge2V9JywgJ2Vy
:::cm9yJykKICAgICAgICAgICAgICAgICAgICB0YiA9IHRyYWNlYmFjay5mb3JtYXRf
:::ZXhjKGxpbWl0PTMpCiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgICAgICAgICB3aXRoIG9wZW4oTE9HX0VSUk9SRVMsICdhJywgZW5jb2Rp
:::bmc9J3V0Zi04JykgYXMgZmg6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBm
:::aC53cml0ZSh0YiArICdcbicpCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnTm8gc2UgcHVkbyBjb21wbGV0YXIgbGEgZGVz
:::Y2FyZ2EuIFJldmlzYSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ3Jl
:::Z2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxlcy4nKSkKCiAgICAgICAgZGVmIF9oaWxv
:::X2NvbXByb2JhcihzZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5j
:::b2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBjYXJw
:::ZXRhID0gcnV0YV9leHBhbmQoCiAgICAgICAgICAgICAgICBzdHIoQUpVU1RFUy5n
:::ZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVmZWN0bygpKSkpCiAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgIGlmIG5vdCBjYXJwZXRhLmlzX2Rpcigp
:::OgogICAgICAgICAgICAgICAgICAgIGxvZyhmJ0xhIGNhcnBldGEgdG9kYXbDrWEg
:::bm8gZXhpc3RlOiB7Y2FycGV0YX0nLCAnYXZpc28nKQogICAgICAgICAgICAgICAg
:::ICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXByb2JhY2lvbicsIFRydWUsICcnKSkK
:::ICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGlmIEZG
:::UFJPQkUgaXMgTm9uZToKICAgICAgICAgICAgICAgICAgICBsb2coJ2ZmcHJvYmUg
:::bm8gZXN0w6EgZGlzcG9uaWJsZSAodmllbmUgY29uIEZGbXBlZykuICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ0VqZWN1dGEgRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0
:::IHBhcmEgaW5zdGFsYXJsby4nLAogICAgICAgICAgICAgICAgICAgICAgICAnZXJy
:::b3InKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXBy
:::b2JhY2lvbicsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgICAgIGV4dHMgPSAoJy5tNGEnLCAnLm1wMycsICcuZmxhYycs
:::ICcud2F2JywgJy53bWEnLCAnLmF2aScpCiAgICAgICAgICAgICAgICBhcmNoaXZv
:::cyA9IFtwIGZvciBwIGluIHNvcnRlZChjYXJwZXRhLnJnbG9iKCcqJykpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBpZiBwLmlzX2ZpbGUoKSBhbmQgcC5zdWZm
:::aXgubG93ZXIoKSBpbiBleHRzCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBh
:::bmQgJ190bXAnIG5vdCBpbiBwLnBhcnRzXQogICAgICAgICAgICAgICAgbG9nKGYn
:::Q29tcHJvYmFuZG8ge2xlbihhcmNoaXZvcyl9IGFyY2hpdm8ocykgZW4gJwogICAg
:::ICAgICAgICAgICAgICAgIGYne2NhcnBldGF9IC4uLicsICd0aXR1bG8nKQogICAg
:::ICAgICAgICAgICAgaWYgbm90IGFyY2hpdm9zOgogICAgICAgICAgICAgICAgICAg
:::IGxvZygnTm8gaGF5IGFyY2hpdm9zIGRlIGF1ZGlvIG8gdmlkZW8gdG9kYXbDrWEu
:::JywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywg
:::J2NvbXByb2JhY2lvbicsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgICAgIHRvdGFsID0gMAogICAgICAgICAgICAgICAg
:::YmFqYXMgPSAwCiAgICAgICAgICAgICAgICBmb3IgcCBpbiBhcmNoaXZvczoKICAg
:::ICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIHIg
:::PSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgICAgICAgICAgICAgICAgIFtz
:::dHIoRkZQUk9CRSksICctdicsICdlcnJvcicsICctc2hvd19lbnRyaWVzJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnZm9ybWF0PWJpdF9yYXRlLGR1cmF0
:::aW9uLHNpemUnLCAnLW9mJywgJ2pzb24nLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHN0cihwKV0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGRv
:::dXQ9c3VicHJvY2Vzcy5QSVBFLCBzdGRlcnI9c3VicHJvY2Vzcy5QSVBFLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1UcnVlLCBlbmNvZGluZz0ndXRm
:::LTgnLCBlcnJvcnM9J3JlcGxhY2UnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgdGltZW91dD0zMCkKICAgICAgICAgICAgICAgICAgICAgICAgZGF0b3MgPSBq
:::c29uLmxvYWRzKHIuc3Rkb3V0IG9yICd7fScpLmdldCgnZm9ybWF0Jywge30pCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIGticHMgPSBpbnQoZmxvYXQoZGF0b3MuZ2V0
:::KCdiaXRfcmF0ZScpIG9yIDApIC8gMTAwMCkKICAgICAgICAgICAgICAgICAgICAg
:::ICAgZHVyID0gZmxvYXQoZGF0b3MuZ2V0KCdkdXJhdGlvbicpIG9yIDApCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRhbSA9IGludChmbG9hdChkYXRvcy5nZXQoJ3Np
:::emUnKSBvciAwKSkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgICAgICAgICBsb2coZifCtyB7cC5uYW1lWzo2MF19
:::IOKAlCBubyBzZSBwdWRvIGxlZXInLCAnYXZpc28nKQogICAgICAgICAgICAgICAg
:::ICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAgICAgIHRvdGFsICs9IHRh
:::bQogICAgICAgICAgICAgICAgICAgIHRleHRvLCBuaXZlbCA9IGNsYXNlX2NhbGlk
:::YWQocC5zdWZmaXgubG93ZXIoKSwga2JwcykKICAgICAgICAgICAgICAgICAgICBp
:::ZiBuaXZlbCA9PSAyOgogICAgICAgICAgICAgICAgICAgICAgICBiYWphcyArPSAx
:::CiAgICAgICAgICAgICAgICAgICAgdGFnID0gKCdvaycgaWYgbml2ZWwgPT0gMAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBlbHNlICgnYXZpc28nIGlmIG5pdmVs
:::ID09IDEgZWxzZSAnZXJyb3InKSkKICAgICAgICAgICAgICAgICAgICBsb2coZifC
:::tyB7cC5uYW1lWzo1OF19IOKAlCB7dGV4dG99IMK3IHtmbXRfdGllbShkdXIpfSDC
:::tyAnCiAgICAgICAgICAgICAgICAgICAgICAgIGYne2ZtdF90YW0odGFtKX0nLCB0
:::YWcpCiAgICAgICAgICAgICAgICBsb2coZidSZXN1bHRhZG86IHtsZW4oYXJjaGl2
:::b3MpfSBhcmNoaXZvKHMpIMK3ICcKICAgICAgICAgICAgICAgICAgICBmJ3tmbXRf
:::dGFtKHRvdGFsKX0gZW4gdG90YWwgwrcge2JhamFzfSBjb24gY2FsaWRhZCBiYWph
:::JywKICAgICAgICAgICAgICAgICAgICAndGl0dWxvJykKICAgICAgICAgICAgICAg
:::IGlmIGJhamFzOgogICAgICAgICAgICAgICAgICAgIGxvZygnQ29uc2VqbzogbG9z
:::IGFyY2hpdm9zIG1hcmNhZG9zIGVuIHJvam8gc2UgcHVlZGVuICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ3ZvbHZlciBhIGRlc2NhcmdhciBjb24gbcOhcyBiaXRy
:::YXRlLicsICdncmlzJykKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBl
:::OgogICAgICAgICAgICAgICAgbG9nKGYnRXJyb3IgYWwgY29tcHJvYmFyIGxhIGNh
:::cnBldGE6IHtlfScsICdlcnJvcicpCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVl
:::LCAnJykpCgogICAgICAgIGRlZiBfaGlsb19hY3R1YWxpemFyKHNlbGYsIGNmZyk6
:::CiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBs
:::b2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cn
:::LCBtLCB0KSkKCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGxvZygn
:::QWN0dWFsaXphbmRvIHl0LWRscCB5IG11dGFnZW4uLi4nLCAnZ3JpcycpCiAgICAg
:::ICAgICAgICAgICBwID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAgICAgICAg
:::ICAgW3N5cy5leGVjdXRhYmxlLCAnLW0nLCAncGlwJywgJ2luc3RhbGwnLCAnLS11
:::cGdyYWRlJywKICAgICAgICAgICAgICAgICAgICAgJy0tbm8td2Fybi1zY3JpcHQt
:::bG9jYXRpb24nLCAneXQtZGxwJywgJ211dGFnZW4nXSwKICAgICAgICAgICAgICAg
:::ICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLCBzdGRlcnI9c3VicHJvY2Vzcy5T
:::VERPVVQsCiAgICAgICAgICAgICAgICAgICAgdGV4dD1UcnVlLCBlbmNvZGluZz0n
:::dXRmLTgnLCBlcnJvcnM9J3JlcGxhY2UnLCB0aW1lb3V0PTYwMCkKICAgICAgICAg
:::ICAgICAgIGZvciBsbiBpbiAocC5zdGRvdXQgb3IgJycpLnN0cmlwKCkuc3BsaXRs
:::aW5lcygpWy02Ol06CiAgICAgICAgICAgICAgICAgICAgbG9nKCcgICAnICsgbG5b
:::OjE2MF0sICdncmlzJykKICAgICAgICAgICAgICAgIGlmIHAucmV0dXJuY29kZSA9
:::PSAwOgogICAgICAgICAgICAgICAgICAgIGxvZygneXQtZGxwIGFjdHVhbGl6YWRv
:::LiBSZWluaWNpYSBsYSBhcGxpY2FjacOzbiBwYXJhICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ3VzYXIgbGEgdmVyc2nDs24gbnVldmEuJywgJ29rJykKICAgICAg
:::ICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdMYSBhY3R1
:::YWxpemFjacOzbiBmYWxsw7MgKMK/c2luIGludGVybmV0PykuJywgJ2Vycm9yJykK
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAg
:::ICAgbG9nKGYnTm8gc2UgcHVkbyBlamVjdXRhciBwaXA6IHtlfScsICdlcnJvcicp
:::CiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgo
:::J2ZpbicsICdhY3R1YWxpemFjaW9uJywgVHJ1ZSwgJycpKQoKICAgICAgICBkZWYg
:::X21zZ19lcnJvcihzZWxmLCBlKToKICAgICAgICAgICAgbGluZWFzID0gW2wgZm9y
:::IGwgaW4gc3RyKGUpLnN0cmlwKCkuc3BsaXRsaW5lcygpIGlmIGwuc3RyaXAoKV0K
:::ICAgICAgICAgICAgcmV0dXJuIChsaW5lYXNbMF1bOjI1MF0gaWYgbGluZWFzCiAg
:::ICAgICAgICAgICAgICAgICAgZWxzZSBmJ3t0eXBlKGUpLl9fbmFtZV9ffTogc2lu
:::IGRldGFsbGVzJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gYXJyYW5xdWUKICAgICAgICBkZWYgX2Fy
:::cmFucXVlKHNlbGYpOgogICAgICAgICAgICBzZWxmLl9sb2coZidNdXNpa0FMQU4g
:::dntBUFBfVn0nLCAndGl0dWxvJykKICAgICAgICAgICAgc2VsZi5fbG9nKCdOb3Zl
:::ZGFkZXMgdjIuMjY6IGJ1c2NhIGNhbmNpb25lcyBwb3Igbm9tYnJlIGVuIGVsICcK
:::ICAgICAgICAgICAgICAgICAgICAgICdncnVwbyDCq0J1c2NhciBlbiBZb3VUdWJl
:::wrsgKHNpbiBwZWdhciBVUkwpLCBlbGlnZSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAndmFyaWFzIGNvbiBDdHJsK2NsaWMgeSBkZXNjw6FyZ2FsYXMgZW4gY29sYTsg
:::eSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAndGVtYSBudWV2byDCq0FsYW5z
:::IFRvdWNowrsuIEN0cmwrVTogYWN0dWFsaXphciAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAneXQtZGxwIMK3IEN0cmwrTDogbGltcGlhciByZWdpc3RybycsICdncmlz
:::JykKICAgICAgICAgICAgdGhyZWFkaW5nLlRocmVhZCh0YXJnZXQ9c2VsZi5faGls
:::b192ZXJzaW9uLCBkYWVtb249VHJ1ZSkuc3RhcnQoKQoKICAgICAgICBkZWYgX2hp
:::bG9fdmVyc2lvbihzZWxmKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoK
:::ICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgaWYgWVRfRExQ
:::IGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBp
:::bnN0YWxhZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICdEZXNjYXJn
:::YWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICd2ZXJzaW9uJywgVHJ1ZSwgJycp
:::KQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIGluc3RhbGFkYSA9IFlUX0RMUC52ZXJzaW9uLl9fdmVyc2lvbl9f
:::CiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICBp
:::bnN0YWxhZGEgPSAnPycKICAgICAgICAgICAgdWx0aW1hID0gTm9uZQogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHVybG9wZW4oJ2h0dHBzOi8v
:::cHlwaS5vcmcvcHlwaS95dC1kbHAvanNvbicsIHRpbWVvdXQ9MTIpIGFzIHI6CiAg
:::ICAgICAgICAgICAgICAgICAgdWx0aW1hID0ganNvbi5sb2FkcyhyLnJlYWQoKS5k
:::ZWNvZGUoJ3V0Zi04JykpWydpbmZvJ11bJ3ZlcnNpb24nXQogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgdWx0aW1hID0gTm9uZQog
:::ICAgICAgICAgICBpZiB1bHRpbWEgaXMgTm9uZToKICAgICAgICAgICAgICAgIGxv
:::ZyhmJ3l0LWRscDogdmVyc2nDs24ge2luc3RhbGFkYX0gJwogICAgICAgICAgICAg
:::ICAgICAgICcobm8gc2UgcHVkbyBjb21wcm9iYXIgc2kgaGF5IG5vdmVkYWRlcyku
:::JywgJ2dyaXMnKQogICAgICAgICAgICBlbGlmIHN0cih1bHRpbWEpID09IHN0cihp
:::bnN0YWxhZGEpOgogICAgICAgICAgICAgICAgbG9nKGYneXQtZGxwOiBlbiBsYSB1
:::bHRpbWEgdmVyc2lvbiAoe2luc3RhbGFkYX0pLicsICdpbmZvJykKICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZyhmJ3l0LWRscDogaGF5IHZlcnNp
:::b24gbnVldmEgKHt1bHRpbWF9KTsgaW5zdGFsYWRhOiAnCiAgICAgICAgICAgICAg
:::ICAgICAgZid7aW5zdGFsYWRhfS4gUHVsc2EgQ3RybCtVIHBhcmEgYWN0dWFsaXph
:::ci4nLCAnYXZpc28nKQogICAgICAgICAgICBpZiBGRk1QRUcgaXMgTm9uZToKICAg
:::ICAgICAgICAgICAgIGxvZygnRkZtcGVnOiBOTyBFTkNPTlRSQURPIOKAlCBlamVj
:::dXRhIERlc2NhcmdhZG9yTXVzaWNhLmJhdCAnCiAgICAgICAgICAgICAgICAgICAg
:::J3BhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgbG9nKGYnRkZtcGVnOiBPSyAoe0ZGTVBFR30pJywgJ2dy
:::aXMnKQogICAgICAgICAgICBsb2coJ0NhcnBldGEgZGUgZ3VhcmRhZG86ICcgKyBz
:::dHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nKSksICdncmlzJykKICAgICAgICAgICAg
:::Y29sYS5wdXQoKCdmaW4nLCAndmVyc2lvbicsIFRydWUsICcnKSkKCgojIC0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0gbWFpbgpkZWYgbWFpbigpOgogICAgX3JlY29uZmlndXJhcl9z
:::YWxpZGEoKQogICAgIyBbdjIuMjRdIFBhcsOhbWV0cm8gb3BjaW9uYWwgLS1hdmlz
:::by1saXN0byBBUkNISVZPIChzb2xvIGxvIHBhc2EgZWwKICAgICMgaW5zdGFsYWRv
:::ciAuc2ggZGUgTGludXgpOiBlbiBjdWFudG8gbGEgdmVudGFuYSBlc3TDoSBjcmVh
:::ZGEgeQogICAgIyBkaWJ1amFkYSwgc2UgZXNjcmliZSBBUkNISVZPLiBFbCAuc2gg
:::ZXNwZXJhIGVzZSBhcmNoaXZvIHksIGFsCiAgICAjIGFwYXJlY2VyLCBjaWVycmEg
:::c3UgdGVybWluYWwgZGVqYW5kbyBsYSBHVUkgc29sYSAoaWd1YWwgcXVlIGVsCiAg
:::ICAjIC5iYXQgZW4gV2luZG93cyBjb24gc3RhcnQgIiIgcHl0aG9udy5leGUpLiBF
:::biBXaW5kb3dzIG5vIHNlIHBhc2EKICAgICMgeSBlc3RvIG5vIHNlIHVzYS4KICAg
:::IGFyY2hpdm9fbGlzdG8gPSBOb25lCiAgICBhcmdzID0gc3lzLmFyZ3ZbMTpdCiAg
:::ICBpZiAnLS1hdmlzby1saXN0bycgaW4gYXJnczoKICAgICAgICBpID0gYXJncy5p
:::bmRleCgnLS1hdmlzby1saXN0bycpCiAgICAgICAgaWYgaSArIDEgPCBsZW4oYXJn
:::cyk6CiAgICAgICAgICAgIGFyY2hpdm9fbGlzdG8gPSBhcmdzW2kgKyAxXQogICAg
:::IyBbdjIuMjVdIEd1YXJkYXIgbGEgcnV0YSBkZWwgaW5zdGFsYWRvciBxdWUgbm9z
:::IGhhIGxhbnphZG8gKHZlcgogICAgIyBfZ3VhcmRhcl9pbnN0YWxhZG9yX2Rlc2Rl
:::X2VudG9ybm8pLgogICAgX2d1YXJkYXJfaW5zdGFsYWRvcl9kZXNkZV9lbnRvcm5v
:::KCkKICAgIGlmIG5vdCBUS19PSzoKICAgICAgICBwcmludCgnRXN0YSBhcGxpY2Fj
:::acOzbiBuZWNlc2l0YSBUa2ludGVyIChpbnRlcmZheiBncsOhZmljYSkuJykKICAg
:::ICAgICBwcmludCgnRWwgUHl0aG9uIGFjdHVhbCBubyBsbyBpbmNsdXllLicpCiAg
:::ICAgICAgcHJpbnQoJ1Z1ZWx2ZSBhIGVqZWN1dGFyIERlc2NhcmdhZG9yTXVzaWNh
:::LmJhdCBwYXJhIGluc3RhbGFyIGVsICcKICAgICAgICAgICAgICAnUHl0aG9uIGFk
:::ZWN1YWRvLicpCiAgICAgICAgcmV0dXJuIDEKICAgIGNvbXByb2Jhcl9lbnRvcm5v
:::KCkKICAgIGFwcCA9IEFwcCgpCiAgICBpZiBhcmNoaXZvX2xpc3RvOgogICAgICAg
:::IHRyeToKICAgICAgICAgICAgIyBEaWJ1amFyIGxhIHZlbnRhbmEgWUEgKGFudGVz
:::IGRlIG1haW5sb29wKSBwYXJhIHF1ZSBlbCAuc2gKICAgICAgICAgICAgIyBjaWVy
:::cmUgc3UgdGVybWluYWwgZW4gZWwgbW9tZW50byBleGFjdG86IG5pIGFudGVzIChx
:::dWVkYXLDrWEKICAgICAgICAgICAgIyB1biB2YWPDrW8gc2luIHZlbnRhbmEpIG5p
:::IGRlc3B1w6lzIChzb2JyYXLDrWEgdW4gdGVybWluYWwpLgogICAgICAgICAgICBh
:::cHAudXBkYXRlX2lkbGV0YXNrcygpCiAgICAgICAgICAgIGFwcC51cGRhdGUoKQog
:::ICAgICAgICAgICB3aXRoIG9wZW4oYXJjaGl2b19saXN0bywgJ3cnLCBlbmNvZGlu
:::Zz0ndXRmLTgnKSBhcyBfZjoKICAgICAgICAgICAgICAgIF9mLndyaXRlKCdvaycp
:::CiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwogICAg
:::YXBwLm1haW5sb29wKCkKICAgIHJldHVybiAwCgoKaWYgX19uYW1lX18gPT0gJ19f
:::bWFpbl9fJzoKICAgIHRyeToKICAgICAgICBzeXMuZXhpdChtYWluKCkpCiAgICBl
:::eGNlcHQgU3lzdGVtRXhpdDoKICAgICAgICByYWlzZQogICAgZXhjZXB0IEJhc2VF
:::eGNlcHRpb246CiAgICAgICAgdHJ5OgogICAgICAgICAgICB3aXRoIG9wZW4oTE9H
:::X0VSUk9SRVMsICdhJywgZW5jb2Rpbmc9J3V0Zi04JykgYXMgZmg6CiAgICAgICAg
:::ICAgICAgICBmaC53cml0ZSh0cmFjZWJhY2suZm9ybWF0X2V4YygpICsgJ1xuJykK
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCiAgICAg
:::ICAgcmFpc2UK
