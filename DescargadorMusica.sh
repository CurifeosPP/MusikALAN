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
V_LOCAL="2.26"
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
:::cmFkYToKZWwgZ3J1cG8gwqtCdXNjYXIgZW4gWW91VHViZcK7IGJ1c2NhIGNhbmNp
:::b25lcyBwb3Igbm9tYnJlICh2aWEgeXRzZWFyY2gKZGUgeXQtZGxwLCBzaW4gYWJy
:::aXIgZWwgbmF2ZWdhZG9yKSwgbGFzIG11ZXN0cmEgZW4gdW5hIHRhYmxhIGNvbiBj
:::YW5hbApkdXJhY2lvbiwgcGVybWl0ZSBlbGVnaXIgdW5hIG8gdmFyaWFzIChDdHJs
:::K2NsaWMpIHkgZGVzY2FyZ2FybGFzIGVuCmNvbGEgY29uIGxhIG1pc21hIGNhbGlk
:::YWQvZm9ybWF0by9jYXJwZXRhcyBkZSBzaWVtcHJlLiBBZGVtYXMgaGF5ClRSRVMg
:::dGVtYXMgdmlzdWFsZXM6IENsYXJvLCBPc2N1cm8geSDCq0FsYW5zIFRvdWNowrsg
:::KGVzdGlsbyBDUlQvUFMxIGRlClRoZVN3b3JkTGF1bmNoZXI6IGZvbmRvIG5lZ3Jv
:::IHB1cm8sIHBhbmVsZXMgIzBkMGQwZCwgY2ludGEgcm9qYQojY2MzMzQ0IHkgdGlw
:::b2dyYWZpYSBtb25vZXNwYWNpYWRhKS4gRWwgdGVtYSBzZSBlbGlnZSBlbiBsYSBm
:::aWxhCnN1cGVyaW9yIHkgc2UgZ3VhcmRhIGVuIGFqdXN0ZXMuanNvbi4gTGEgbWlz
:::bWEgYXBwIHNpcnZlIGVuIFdpbmRvd3MgeQplbiBMaW51eC4KIiIiCgppbXBvcnQg
:::anNvbgppbXBvcnQgb3MKaW1wb3J0IHF1ZXVlCmltcG9ydCByZQppbXBvcnQgc2h1
:::dGlsCmltcG9ydCBzdWJwcm9jZXNzCmltcG9ydCBzeXMKaW1wb3J0IHRlbXBmaWxl
:::CmltcG9ydCB0aHJlYWRpbmcKaW1wb3J0IHRpbWUKaW1wb3J0IHRyYWNlYmFjawpm
:::cm9tIHBhdGhsaWIgaW1wb3J0IFBhdGgKZnJvbSB1cmxsaWIucGFyc2UgaW1wb3J0
:::IHBhcnNlX3FzLCB1cmxlbmNvZGUsIHVybHBhcnNlLCB1cmx1bnBhcnNlCmZyb20g
:::dXJsbGliLnJlcXVlc3QgaW1wb3J0IHVybG9wZW4KCkFQUF9WID0gJzIuMjYnCkFQ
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
:::LS0tLS0tLS0gZGVzaW5zdGFsYWNpw7NuICh2Mi4yNSkKZGVmIF9kaXJfZXNjcml0
:::b3Jpb19saW51eCgpOgogICAgIiIiQ2FycGV0YSBkZWwgRXNjcml0b3JpbyByZWFs
:::IGRlbCB1c3VhcmlvIChyZXNwZXRhIFhERykuIiIiCiAgICBpZiBvcy5uYW1lICE9
:::ICdudCc6CiAgICAgICAgdHJ5OgogICAgICAgICAgICByID0gc3VicHJvY2Vzcy5y
:::dW4oWyd4ZGctdXNlci1kaXInLCAnREVTS1RPUCddLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0ZGVycj1zdWJwcm9jZXNzLkRFVk5VTEws
:::IHRleHQ9VHJ1ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRpbWVv
:::dXQ9NSkKICAgICAgICAgICAgZCA9IChyLnN0ZG91dCBvciAnJykuc3RyaXAoKQog
:::ICAgICAgICAgICBpZiBkIGFuZCBQYXRoKGQpLmlzX2RpcigpOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIFBhdGgoZCkKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gUGF0aC5ob21lKCkgLyAnRGVza3Rv
:::cCcKCgpkZWYgX2Rlc2luc3RhbGFyX3Byb2dyYW1hKCk6CiAgICAiIiJCb3JyYSBU
:::T0RPUyBsb3MgYXJjaGl2b3MgZGVsIFBST0dSQU1BIChudW5jYSBsYSBtw7pzaWNh
:::IGRlc2NhcmdhZGEpLgogICAgRGV2dWVsdmUgbGEgbGlzdGEgZGUgY29zYXMgcXVl
:::IG5vIHNlIHB1ZGllcm9uIGJvcnJhciB5YSBtaXNtby4KCiAgICBFbiBXaW5kb3dz
:::IGVsIHB5dGhvbiBlbiBlamVjdWNpw7NuIHZpdmUgREVOVFJPIGRlIGxhIGNhcnBl
:::dGEgZGUgZGF0b3MKICAgICglQVBQREFUQSVcXE11c2lrQUxBTlxccnVudGltZSks
:::IGFzw60gcXVlIGVzYSBjYXJwZXRhIG5vIHNlIHB1ZWRlCiAgICBib3JyYXIgZW50
:::ZXJhIG1pZW50cmFzIGxhIGFwcCBjb3JyZTogc2UgYm9ycmEgbG8gcXVlIHNlIHB1
:::ZWRhIHkgZWwKICAgIHJlc3RvIGxvIGVsaW1pbmEgdW4gY21kIGFwYXJ0ZSB5IG9j
:::dWx0byAoX2xpbXBpZXphX2RpZmVyaWRhX3dpbmRvd3MpCiAgICBlbiBjdWFudG8g
:::bGEgdmVudGFuYSBzZSBjaWVycmEuIiIiCiAgICBmYWxsb3MgPSBbXQoKICAgIGRl
:::ZiBfZmFsbGEocCwgZSk6CiAgICAgICAgZmFsbG9zLmFwcGVuZChmJ3twfSAoe3R5
:::cGUoZSkuX19uYW1lX199KScpCgogICAgaWYgb3MubmFtZSA9PSAnbnQnOgogICAg
:::ICAgIGJhc2UgPSBvcy5lbnZpcm9uLmdldCgnQVBQREFUQScpCiAgICAgICAgYXBw
:::ZGlyID0gUGF0aChiYXNlKSAvICdNdXNpa0FMQU4nIGlmIGJhc2UgZWxzZSBBUFBf
:::RElSCiAgICAgICAgaW5zdGFsYWRvciA9IHN0cihBSlVTVEVTLmdldCgnaW5zdGFs
:::YWRvcicpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgaWYgaW5zdGFsYWRvcjoKICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgUGF0aChpbnN0YWxhZG9yKS51
:::bmxpbmsoKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAg
:::ICAgICAgICAgICBfZmFsbGEoaW5zdGFsYWRvciwgZSkKICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgIHNodXRpbC5ybXRyZWUoYXBwZGlyKQogICAgICAgIGV4Y2VwdCBF
:::eGNlcHRpb246CiAgICAgICAgICAgIGZvciBwIGluIHNvcnRlZChhcHBkaXIucmds
:::b2IoJyonKSwgcmV2ZXJzZT1UcnVlKToKICAgICAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgICAgICBpZiBwLmlzX2ZpbGUoKSBvciBwLmlzX3N5bWxpbmso
:::KToKICAgICAgICAgICAgICAgICAgICAgICAgcC51bmxpbmsoKQogICAgICAgICAg
:::ICAgICAgICAgIGVsaWYgcC5pc19kaXIoKToKICAgICAgICAgICAgICAgICAgICAg
:::ICAgcC5ybWRpcigpCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICByZXR1cm4gZmFsbG9zCgog
:::ICAgIyAtLS0tIExpbnV4OiBlbCBpbnN0YWxhZG9yIGNyZWEgdG9kbyBjb24gbm9t
:::YnJlcyBmaWpvcyAtLS0tCiAgICBob21lID0gUGF0aC5ob21lKCkKICAgIGNmZyA9
:::IFBhdGgob3MuZW52aXJvbi5nZXQoJ1hER19DT05GSUdfSE9NRScpIG9yIGhvbWUg
:::LyAnLmNvbmZpZycpCiAgICBpbnN0ID0gc3RyKEFKVVNURVMuZ2V0KCdpbnN0YWxh
:::ZG9yJykgb3IgJycpLnN0cmlwKCkKICAgIGNhbmRpZGF0b3MgPSBbCiAgICAgICAg
:::aG9tZSAvICdNdXNpa0FMQU4uc2gnLAogICAgICAgIGhvbWUgLyAnLmxvY2FsJyAv
:::ICdzaGFyZScgLyAnYXBwbGljYXRpb25zJyAvICdNdXNpa0FMQU4uZGVza3RvcCcs
:::CiAgICAgICAgY2ZnIC8gJ2Zpc2gnIC8gJ2Z1bmN0aW9ucycgLyAnbXVzaWthbGFu
:::LmZpc2gnLAogICAgICAgIGhvbWUgLyAnLmxvY2FsJyAvICdiaW4nIC8gJ211c2lr
:::YWxhbicsCiAgICBdCiAgICBmb3IgZCBpbiB7c3RyKF9kaXJfZXNjcml0b3Jpb19s
:::aW51eCgpKSwgc3RyKGhvbWUgLyAnRGVza3RvcCcpLAogICAgICAgICAgICAgIHN0
:::cihob21lIC8gJ0VzY3JpdG9yaW8nKX06CiAgICAgICAgY2FuZGlkYXRvcy5hcHBl
:::bmQoUGF0aChkKSAvICdNdXNpa0FMQU4uZGVza3RvcCcpCiAgICBpZiBpbnN0Ogog
:::ICAgICAgIGNhbmRpZGF0b3MuYXBwZW5kKFBhdGgoaW5zdCkpCiAgICB2aXN0b3Mg
:::PSBzZXQoKQogICAgZm9yIHAgaW4gY2FuZGlkYXRvczoKICAgICAgICBzcCA9IHN0
:::cihwKQogICAgICAgIGlmIHNwIGluIHZpc3RvczoKICAgICAgICAgICAgY29udGlu
:::dWUKICAgICAgICB2aXN0b3MuYWRkKHNwKQogICAgICAgIHRyeToKICAgICAgICAg
:::ICAgaWYgbm90IHAuZXhpc3RzKCkgYW5kIG5vdCBwLmlzX3N5bWxpbmsoKToKICAg
:::ICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgIGlmIHAuc3VmZml4ID09
:::ICcuc2gnIG9yIChpbnN0IGFuZCBzcCA9PSBpbnN0KToKICAgICAgICAgICAgICAg
:::ICMgUG9yIHNlZ3VyaWRhZDogc29sbyBib3JyYXIgc2kgZWwgYXJjaGl2byBlcyBy
:::ZWFsbWVudGUKICAgICAgICAgICAgICAgICMgZWwgaW5zdGFsYWRvciBkZSBNdXNp
:::a0FMQU4geSBubyBvdHJhIGNvc2EgY29uIGVzZSBub21icmUuCiAgICAgICAgICAg
:::ICAgICBjYWIgPSBwLnJlYWRfdGV4dChlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9
:::J3JlcGxhY2UnKVs6NDAwXQogICAgICAgICAgICAgICAgaWYgJ211c2lrYWxhbicg
:::bm90IGluIGNhYi5sb3dlcigpOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVl
:::CiAgICAgICAgICAgIHAudW5saW5rKCkKICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::IGFzIGU6CiAgICAgICAgICAgIF9mYWxsYShwLCBlKQogICAgc2h1dGlsLnJtdHJl
:::ZShBUFBfRElSLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICBpZiBBUFBfRElSLmV4
:::aXN0cygpOgogICAgICAgIGZhbGxvcy5hcHBlbmQoc3RyKEFQUF9ESVIpICsgJyAo
:::bm8gc2UgcHVkbyBib3JyYXIgZGVsIHRvZG8pJykKICAgIHJldHVybiBmYWxsb3MK
:::CgpkZWYgX2xpbXBpZXphX2RpZmVyaWRhX3dpbmRvd3MoKToKICAgICIiIkNvbWFu
:::ZG8gYXBhcnRlIHkgT0NVTFRPIHF1ZSBib3JyYSBsYSBjYXJwZXRhIGRlIGRhdG9z
:::IHkgZWwgLmJhdAogICAgY3VhbmRvIGxhIGFwcCB5YSBzZSBoYSBjZXJyYWRvIChz
:::dSBweXRob253IGJsb3F1ZWEgbG9zIGFyY2hpdm9zCiAgICBtaWVudHJhcyBjb3Jy
:::ZSkuIEVzcGVyYSAyIHMsIGJvcnJhIHkgcmVpbnRlbnRhIHVuYSB2ZXogbcOhcy4i
:::IiIKICAgIGJhc2UgPSBvcy5lbnZpcm9uLmdldCgnQVBQREFUQScpCiAgICBhcHBk
:::aXIgPSBQYXRoKGJhc2UpIC8gJ011c2lrQUxBTicgaWYgYmFzZSBlbHNlIEFQUF9E
:::SVIKICAgIGluc3RhbGFkb3IgPSBzdHIoQUpVU1RFUy5nZXQoJ2luc3RhbGFkb3In
:::KSBvciAnJykuc3RyaXAoKQogICAgb3JkZW4gPSAoJ3RpbWVvdXQgL3QgMiAvbm9i
:::cmVhayA+bnVsICYgcm1kaXIgL3MgL3EgIicKICAgICAgICAgICAgICsgc3RyKGFw
:::cGRpcikgKyAnIicKICAgICAgICAgICAgICcgJiBwaW5nIC1uIDIgMTI3LjAuMC4x
:::ID5udWwnCiAgICAgICAgICAgICAnICYgcm1kaXIgL3MgL3EgIicgKyBzdHIoYXBw
:::ZGlyKSArICciJykKICAgIGlmIGluc3RhbGFkb3I6CiAgICAgICAgb3JkZW4gKz0g
:::JyAmIGRlbCAvZiAvcSAiJyArIGluc3RhbGFkb3IgKyAnIicKICAgIHRyeToKICAg
:::ICAgICAjIENSRUFURV9OT19XSU5ET1cgKDB4MDgwMDAwMDApOiBzaW4gY29uc29s
:::YSBwYXJwYWRlYW50ZQogICAgICAgIHN1YnByb2Nlc3MuUG9wZW4ob3JkZW4sIHNo
:::ZWxsPVRydWUsIGNyZWF0aW9uZmxhZ3M9MHgwODAwMDAwMCkKICAgIGV4Y2VwdCBF
:::eGNlcHRpb246CiAgICAgICAgcGFzcwoKCmRlZiBfZ3VhcmRhcl9pbnN0YWxhZG9y
:::X2Rlc2RlX2VudG9ybm8oKToKICAgICIiIlt2Mi4yNV0gRWwgaW5zdGFsYWRvciAo
:::LnNoIGRlIExpbnV4IC8gLmJhdCBkZSBXaW5kb3dzKSBhdmlzYSBkZSBzdQogICAg
:::cnV0YSBjb24gbGEgdmFyaWFibGUgZGUgZW50b3JubyBNVVNJS0FMQU5fSU5TVEFM
:::QURPUjogc2UgZ3VhcmRhIGVuCiAgICBsb3MgYWp1c3RlcyBwYXJhIHF1ZSBPcGNp
:::b25lcyBwdWVkYSByZWluc3RhbGFyL3JlcGFyYXIgeSBwYXJhIHF1ZSBsYQogICAg
:::ZGVzaW5zdGFsYWNpw7NuIHNlcGEgZMOzbmRlIGVzdMOhIGVsIGluc3RhbGFkb3Iu
:::IiIiCiAgICBpbnNfZW52ID0gb3MuZW52aXJvbi5nZXQoJ01VU0lLQUxBTl9JTlNU
:::QUxBRE9SJykgb3IgJycKICAgIGlmIGluc19lbnYgYW5kIFBhdGgoaW5zX2Vudiku
:::aXNfZmlsZSgpOgogICAgICAgIHRyeToKICAgICAgICAgICAgaW5zX3JlcyA9IHN0
:::cihQYXRoKGluc19lbnYpLnJlc29sdmUoKSkKICAgICAgICAgICAgaWYgQUpVU1RF
:::Uy5nZXQoJ2luc3RhbGFkb3InKSAhPSBpbnNfcmVzOgogICAgICAgICAgICAgICAg
:::QUpVU1RFU1snaW5zdGFsYWRvciddID0gaW5zX3JlcwogICAgICAgICAgICAgICAg
:::Z3VhcmRhcl9hanVzdGVzKCkKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAg
:::ICAgICAgICBwYXNzCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHV0aWxzCmRlZiBmbXRf
:::dGFtKG4pOgogICAgaWYgbm90IG46CiAgICAgICAgcmV0dXJuICfigJQnCiAgICBu
:::ID0gZmxvYXQobikKICAgIGZvciB1IGluICgnQicsICdLaUInLCAnTWlCJywgJ0dp
:::QicpOgogICAgICAgIGlmIG4gPCAxMDI0IG9yIHUgPT0gJ0dpQic6CiAgICAgICAg
:::ICAgIHJldHVybiBmJ3tpbnQobil9IHt1fScgaWYgdSA9PSAnQicgZWxzZSBmJ3tu
:::Oi4xZn0ge3V9JwogICAgICAgIG4gLz0gMTAyNAoKCmRlZiBmbXRfdGllbShzKToK
:::ICAgIGlmIHMgaXMgTm9uZToKICAgICAgICByZXR1cm4gJ+KAlCcKICAgIHMgPSBp
:::bnQocykKICAgIGgsIHIgPSBkaXZtb2QocywgMzYwMCkKICAgIG0sIHggPSBkaXZt
:::b2QociwgNjApCiAgICByZXR1cm4gZid7aH06e206MDJkfTp7eDowMmR9JyBpZiBo
:::IGVsc2UgZid7bTowMmR9Ont4OjAyZH0nCgoKZGVmIGxpbXBpYXJfbm9tYnJlKHQp
:::OgogICAgdCA9IHJlLnN1YihyJ1s8PjoiL1xcfD8qXHgwMC1ceDFmXScsICdfJywg
:::c3RyKHQpKS5zdHJpcCgnIC4nKQogICAgcmV0dXJuIHRbOjE1MF0gb3IgJ3Npbl90
:::aXR1bG8nCgoKZGVmIHNpbl9wbGF5bGlzdCh1cmwpOgogICAgIiIiUXVpdGEgZWwg
:::cGFyw6FtZXRybyBsaXN0PSBkZSBsYSBVUkwgKG1vZG8gc29sbyB2aWRlbykuIiIi
:::CiAgICB0cnk6CiAgICAgICAgcCA9IHVybHBhcnNlKHVybCkKICAgICAgICBxID0g
:::cGFyc2VfcXMocC5xdWVyeSkKICAgICAgICBpZiAnbGlzdCcgaW4gcToKICAgICAg
:::ICAgICAgZGVsIHFbJ2xpc3QnXQogICAgICAgICAgICByZXR1cm4gdXJsdW5wYXJz
:::ZShwLl9yZXBsYWNlKHF1ZXJ5PXVybGVuY29kZShxLCBkb3NlcT1UcnVlKSkpLCBU
:::cnVlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKICAgIHJldHVy
:::biB1cmwsIEZhbHNlCgoKZGVmIGVzX3VybF9wbGF5bGlzdCh1cmwpOgogICAgIiIi
:::VHJ1ZSBzaSBsYSBVUkwgcGVydGVuZWNlIGEgdW5hIGxpc3RhIGRlIHJlcHJvZHVj
:::Y2nDs24gKGxsZXZhIGxpc3Q9KS4iIiIKICAgIHRyeToKICAgICAgICByZXR1cm4g
:::J2xpc3QnIGluIHBhcnNlX3FzKHVybHBhcnNlKHVybCkucXVlcnkpCiAgICBleGNl
:::cHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBlc19zb2xv
:::X2xpc3RhKHVybCk6CiAgICAiIiJUcnVlIHNpIGxhIFVSTCBlcyB1bmEgcGxheWxp
:::c3QgcHVyYSwgc2luIHZpZGVvIGluZGl2aWR1YWwgKHNpbiB2PSkuIiIiCiAgICB0
:::cnk6CiAgICAgICAgcCA9IHVybHBhcnNlKHVybCkKICAgICAgICBpZiAndicgaW4g
:::cGFyc2VfcXMocC5xdWVyeSkgb3IgJ3lvdXR1LmJlJyBpbiAocC5uZXRsb2Mgb3Ig
:::JycpOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICByZXR1cm4gKHAu
:::cGF0aCBvciAnJykucnN0cmlwKCcvJykuZW5kc3dpdGgoJy9wbGF5bGlzdCcpCiAg
:::ICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBh
:::YnJpcl9jYXJwZXRhKHJ1dGEpOgogICAgdHJ5OgogICAgICAgIGlmIG9zLm5hbWUg
:::PT0gJ250JzoKICAgICAgICAgICAgb3Muc3RhcnRmaWxlKHN0cihydXRhKSkgICMg
:::bm9xYTogc29sbyBXaW5kb3dzCiAgICAgICAgZWxzZToKICAgICAgICAgICAgc3Vi
:::cHJvY2Vzcy5Qb3BlbihbJ3hkZy1vcGVuJywgc3RyKHJ1dGEpXSkKICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgcGFzcwoKCiMgLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBm
:::Zm1wZWcKZGVmIGJ1c2Nhcl9mZm1wZWcoKToKICAgIGV4ZSA9IHNodXRpbC53aGlj
:::aCgnZmZtcGVnJykKICAgIGlmIGV4ZToKICAgICAgICByZXR1cm4gUGF0aChleGUp
:::CiAgICBjYW5kaWRhdG9zID0gWwogICAgICAgIEFQUF9ESVIgLyAnZmZtcGVnJyAv
:::ICdiaW4nIC8gJ2ZmbXBlZy5leGUnLAogICAgICAgIEFQUF9ESVIgLyAnZmZtcGVn
:::JyAvICdiaW4nIC8gJ2ZmbXBlZycsCiAgICAgICAgQVBQX0RJUiAvICdydW50aW1l
:::JyAvICdmZm1wZWcuZXhlJywKICAgIF0KICAgIGZvciBwIGluIGNhbmRpZGF0b3M6
:::CiAgICAgICAgaWYgcC5leGlzdHMoKToKICAgICAgICAgICAgcmV0dXJuIHAKICAg
:::IHJldHVybiBOb25lCgoKZGVmIGJ1c2Nhcl9mZnByb2JlKGZmbXBlZyk6CiAgICBp
:::ZiBmZm1wZWcgaXMgTm9uZToKICAgICAgICByZXR1cm4gc2h1dGlsLndoaWNoKCdm
:::ZnByb2JlJykKICAgIHAgPSBmZm1wZWcud2l0aF9uYW1lKCdmZnByb2JlLmV4ZScg
:::aWYgb3MubmFtZSA9PSAnbnQnIGVsc2UgJ2ZmcHJvYmUnKQogICAgaWYgcC5leGlz
:::dHMoKToKICAgICAgICByZXR1cm4gcAogICAgcmV0dXJuIHNodXRpbC53aGljaCgn
:::ZmZwcm9iZScpCgoKWVRfRExQID0gTm9uZSAgICMgbcOzZHVsbyB5dF9kbHA7IHNl
:::IHJlbGxlbmEgZW4gY29tcHJvYmFyX2VudG9ybm8oKQpGRk1QRUcgPSBOb25lICAg
:::IyBydXRhIGRlIGZmbXBlZwpGRlBST0JFID0gTm9uZSAgIyBydXRhIGRlIGZmcHJv
:::YmUKCgpkZWYgY29tcHJvYmFyX2VudG9ybm8oKToKICAgIGdsb2JhbCBZVF9ETFAs
:::IEZGTVBFRywgRkZQUk9CRQogICAgdHJ5OgogICAgICAgIGltcG9ydCB5dF9kbHAg
:::YXMgbW9kCiAgICAgICAgWVRfRExQID0gbW9kCiAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgIHBhc3MKICAgIEZGTVBFRyA9IGJ1c2Nhcl9mZm1wZWcoKQogICAg
:::RkZQUk9CRSA9IGJ1c2Nhcl9mZnByb2JlKEZGTVBFRykKCgpjbGFzcyBSZWdpc3Ry
:::bzoKICAgICIiIkxvZ2dlciBwYXJhIHl0LWRscDogcmVlbnbDrWEgYXZpc29zL2Vy
:::cm9yZXMgYWwgcmVnaXN0cm8gZGUgbGEgR1VJLiIiIgoKICAgIGRlZiBfX2luaXRf
:::XyhzZWxmKToKICAgICAgICBzZWxmLmxvZyA9IE5vbmUgICMgbGEgR1VJIGxvIGNv
:::bmVjdGE6IGxvZyhtZW5zYWplLCBldGlxdWV0YSkKCiAgICBkZWYgZGVidWcoc2Vs
:::ZiwgbSk6CiAgICAgICAgcGFzcwoKICAgICMgQXZpc29zIGludGVybm9zIGRlIHl0
:::LWRscCBxdWUgc29sbyBtZXRlbiBydWlkbyBlbiBlbCByZWdpc3Ryby4KICAgICMg
:::djIuMTM6IFlvdVR1YmUgZW1pdGUgdHJlcyBhdmlzb3MgSU5GT1JNQVRJVk9TIGVu
:::IGNhc2kgdG9kYXMgbGFzCiAgICAjIGRlc2NhcmdhcyAoZXhwZXJpbWVudG9zIFNB
:::QlIgeSBkZWwgUE8gVG9rZW4pLiBObyBpbXBpZGVuIGJhamFyIGxhCiAgICAjIGNh
:::bmNpb24gLS0gbG9zIGZvcm1hdG9zIGRlIGFuZHJvaWQvaW9zIHNpZ3VlbiBmdW5j
:::aW9uYW5kbyAtLSBwZXJvCiAgICAjIGVzY3JpdG9zIGVuIGFtYXJpbGxvIGFzdXN0
:::YW46IHBhcmVjZSBxdWUgYWxnbyBzYWxpbyBtYWwgY3VhbmRvIGVuCiAgICAjIHJl
:::YWxpZGFkIHRvZG8gZnVlIGJpZW4uIFNlIHF1ZWRhbiBmdWVyYSBkZWwgcmVnaXN0
:::cm86CiAgICBBVklTT1NfUlVJRE9TT1MgPSAoCiAgICAgICAgJ05vIHN1cHBvcnRl
:::ZCBKYXZhU2NyaXB0IHJ1bnRpbWUnLCAnRUpTJywKICAgICAgICAjICIuLi4gWW91
:::VHViZSBtYXkgaGF2ZSBlbmFibGVkIHRoZSBTQUJSLW9ubHkgc3RyZWFtaW5nIGV4
:::cGVyaW1lbnQuLi4iCiAgICAgICAgJ1NBQlInLAogICAgICAgICMgIlNvbWUgYW5k
:::cm9pZC9pb3MvdHYgY2xpZW50IGh0dHBzIGZvcm1hdHMgaGF2ZSBiZWVuIHNraXBw
:::ZWQuLi4iCiAgICAgICAgJ2Zvcm1hdHMgaGF2ZSBiZWVuIHNraXBwZWQnLAogICAg
:::ICAgICMgIm13ZWIgY2xpZW50IGh0dHBzIGZvcm1hdHMgcmVxdWlyZSBhIEdWUyBQ
:::TyBUb2tlbi4uLiIKICAgICAgICAnUE8gVG9rZW4nLAogICAgKQoKICAgIGRlZiB3
:::YXJuaW5nKHNlbGYsIG0pOgogICAgICAgIG0gPSBzdHIobSkuc3RyaXAoKQogICAg
:::ICAgIGlmIG5vdCBtIG9yIGFueSh4IGluIG0gZm9yIHggaW4gc2VsZi5BVklTT1Nf
:::UlVJRE9TT1MpOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBpZiBzZWxmLmxv
:::ZzoKICAgICAgICAgICAgc2VsZi5sb2cobSwgJ2F2aXNvJykKCiAgICBkZWYgZXJy
:::b3Ioc2VsZiwgbSk6CiAgICAgICAgbSA9IHN0cihtKS5zdHJpcCgpCiAgICAgICAg
:::aWYgbSBhbmQgc2VsZi5sb2c6CiAgICAgICAgICAgIHNlbGYubG9nKG0sICdlcnJv
:::cicpCgoKUkVHSVNUUk8gPSBSZWdpc3RybygpCgojIHYyLjEyOiBiaXRyYXRlIChr
:::YnBzKSBkZWwgYXVkaW8gcXVlIFlvdVR1YmUgZW50cmVnbyBlbiBsYSB1bHRpbWEK
:::IyBkZXNjYXJnYSAobG8gcmVsbGVuYSBlbCBob29rIGRlIHByb2dyZXNvIGFsIHRl
:::cm1pbmFyIGRlIGJhamFyKS4gU2lydmUKIyBwYXJhIGRlY2lyIGVuIGVsIG1lbnNh
:::amUgZmluYWwgc2kgc2UgY29uc2lndWlvIGxhIGNhbGlkYWQgcGVkaWRhIG8gc2kK
:::IyBZb3VUdWJlIHNvbG8gdGVuaWEgdW5hIGZ1ZW50ZSBhbGdvIG1hcyBiYWphLgpf
:::RlVFTlRFID0geydhYnInOiBOb25lfQoKTk9NQlJFU19QUCA9IHsKICAgICdGRm1w
:::ZWdFeHRyYWN0QXVkaW8nOiAnQ29udmlydGllbmRvIGVsIGF1ZGlvIGNvbiBGRm1w
:::ZWcnLAogICAgJ0V4dHJhY3RBdWRpbyc6ICdDb252aXJ0aWVuZG8gZWwgYXVkaW8n
:::LAogICAgJ0ZGbXBlZ1RodW1ibmFpbHNDb252ZXJ0b3InOiAnQ29udmlydGllbmRv
:::IGxhIGNhcsOhdHVsYSBhIEpQRycsCiAgICAnVGh1bWJuYWlsc0NvbnZlcnRvcic6
:::ICdDb252aXJ0aWVuZG8gbGEgY2Fyw6F0dWxhJywKICAgICdGRm1wZWdNZXRhZGF0
:::YSc6ICdFc2NyaWJpZW5kbyBldGlxdWV0YXMgKHTDrXR1bG8vYXJ0aXN0YSknLAog
:::ICAgJ01ldGFkYXRhJzogJ0VzY3JpYmllbmRvIGV0aXF1ZXRhcycsCiAgICAnRW1i
:::ZWRUaHVtYm5haWwnOiAnSW5jcnVzdGFuZG8gbGEgY2Fyw6F0dWxhJywKICAgICdN
:::b3ZlRmlsZXMnOiAnT3JnYW5pemFuZG8gYXJjaGl2b3MnLAogICAgJ0ZGbXBlZ01l
:::cmdlcic6ICdVbmllbmRvIHBpc3RhcyBkZSB2aWRlbyB5IGF1ZGlvJywKICAgICdN
:::ZXJnZXInOiAnVW5pZW5kbyBwaXN0YXMnLAogICAgJ0ZGbXBlZ1ZpZGVvQ29udmVy
:::dG9yJzogJ0NvbnZpcnRpZW5kbyBlbCB2aWRlbycsCiAgICAnVmlkZW9Db252ZXJ0
:::b3InOiAnQ29udmlydGllbmRvIGVsIHZpZGVvJywKfQoKIyAtLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tIGZvcm1hdG9zCkZPUk1BVE9TID0gewogICAgJ0FBQyc6IGRpY3QodGV4dG89
:::J0FBQyAoLm00YSknLCBleHQ9J200YScsCiAgICAgICAgICAgICAgICBjYWxpZGFk
:::ZXM9Wyc5NmsnLCAnMTI4ayddLCBkZWZlY3RvPScxMjhrJyksCiAgICAnTVAzJzog
:::ZGljdCh0ZXh0bz0nTVAzICgubXAzKScsIGV4dD0nbXAzJywKICAgICAgICAgICAg
:::ICAgIGNhbGlkYWRlcz1bJzk2aycsICcxMjhrJywgJzE5MmsnLCAnMjU2aycsICcz
:::MjBrJ10sCiAgICAgICAgICAgICAgICBkZWZlY3RvPSczMjBrJyksCiAgICAnRkxB
:::Qyc6IGRpY3QodGV4dG89J0ZMQUMgKC5mbGFjKScsIGV4dD0nZmxhYycsCiAgICAg
:::ICAgICAgICAgICAgY2FsaWRhZGVzPVsnc2luIHBlcmRpZGEnXSwgZGVmZWN0bz0n
:::c2luIHBlcmRpZGEnKSwKICAgICdXQVYnOiBkaWN0KHRleHRvPSdXQVYgKC53YXYp
:::JywgZXh0PSd3YXYnLAogICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsnc2luIHBl
:::cmRpZGEnXSwgZGVmZWN0bz0nc2luIHBlcmRpZGEnKSwKICAgICdXTUEnOiBkaWN0
:::KHRleHRvPSdXTUEgKC53bWEpJywgZXh0PSd3bWEnLAogICAgICAgICAgICAgICAg
:::Y2FsaWRhZGVzPVsnOTZrJywgJzEyOGsnXSwgZGVmZWN0bz0nMTI4aycpLAogICAg
:::J0FWSSc6IGRpY3QodGV4dG89J0FWSSAtIHNoZWlqdSAxLjgiICgxMjh4MTYwKScs
:::IGV4dD0nYXZpJywKICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1bJzEyOHgxNjAg
:::wrcgMTYgZnBzJ10sIGRlZmVjdG89JzEyOHgxNjAgwrcgMTYgZnBzJyksCn0KCgoj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gcHJvZ3Jlc28KZGVmIGhvb2tzX2d1aShjb2xhKToK
:::ICAgICIiIkNyZWEgbG9zIGhvb2tzIGRlIHl0LWRscCBxdWUgcHVibGljYW4gZXZl
:::bnRvcyBlbiBsYSBjb2xhIGRlIGxhIEdVSS4iIiIKICAgIGVzdGFkbyA9IHsndGl0
:::dWxvJzogRmFsc2UsICdwcF91bHQnOiBOb25lfQoKICAgIGRlZiBsb2cobSwgdD0n
:::aW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgZGVm
:::IHByb2dyZXNvKGQpOgogICAgICAgIGlmIGRbJ3N0YXR1cyddID09ICdkb3dubG9h
:::ZGluZyc6CiAgICAgICAgICAgIGlmIG5vdCBlc3RhZG9bJ3RpdHVsbyddOgogICAg
:::ICAgICAgICAgICAgaW5mbyA9IGQuZ2V0KCdpbmZvX2RpY3QnKSBvciB7fQogICAg
:::ICAgICAgICAgICAgdCA9IGluZm8uZ2V0KCd0aXRsZScpIG9yIFBhdGgoZC5nZXQo
:::J2ZpbGVuYW1lJykgb3IgJycpLnN0ZW0KICAgICAgICAgICAgICAgIGlmIHQ6CiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKCfimaogJyArIHN0cih0KVs6OTBdLCAndGl0
:::dWxvJykKICAgICAgICAgICAgICAgICAgICBlc3RhZG9bJ3RpdHVsbyddID0gVHJ1
:::ZQogICAgICAgICAgICB0b3RhbCA9IGQuZ2V0KCd0b3RhbF9ieXRlcycpIG9yIGQu
:::Z2V0KCd0b3RhbF9ieXRlc19lc3RpbWF0ZScpIG9yIDAKICAgICAgICAgICAgZG9u
:::ZSA9IGQuZ2V0KCdkb3dubG9hZGVkX2J5dGVzJywgMCkKICAgICAgICAgICAgdmVs
:::ID0gZC5nZXQoJ3NwZWVkJykKICAgICAgICAgICAgZXRhID0gZC5nZXQoJ2V0YScp
:::CiAgICAgICAgICAgIGlmIHRvdGFsOgogICAgICAgICAgICAgICAgcGN0ID0gZG9u
:::ZSAvIHRvdGFsICogMTAwCiAgICAgICAgICAgICAgICB0ZXh0byA9IGYne3BjdDo1
:::LjFmfSUgwrcge2ZtdF90YW0oZG9uZSl9IC8ge2ZtdF90YW0odG90YWwpfScKICAg
:::ICAgICAgICAgICAgIGlmIHZlbDoKICAgICAgICAgICAgICAgICAgICB0ZXh0byAr
:::PSBmJyDCtyB7Zm10X3RhbSh2ZWwpfS9zJwogICAgICAgICAgICAgICAgaWYgZXRh
:::IGlzIG5vdCBOb25lOgogICAgICAgICAgICAgICAgICAgIHRleHRvICs9IGYnIMK3
:::IHF1ZWRhbiB7Zm10X3RpZW0oZXRhKX0nCiAgICAgICAgICAgICAgICBjb2xhLnB1
:::dCgoJ3Byb2cnLCBwY3QsIHRleHRvKSkKICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgIHYgPSBmJ3tmbXRfdGFtKHZlbCl9L3MnIGlmIHZlbCBlbHNlICcn
:::CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCBOb25lLCBmJ3tmbXRf
:::dGFtKGRvbmUpfSDCtyB7dn0nKSkKICAgICAgICBlbGlmIGRbJ3N0YXR1cyddID09
:::ICdmaW5pc2hlZCc6CiAgICAgICAgICAgIGVzdGFkb1sncHBfdWx0J10gPSBOb25l
:::CiAgICAgICAgICAgICMgdjIuMTI6IHJlY29yZGFyIGxhIGNhbGlkYWQgUkVBTCBx
:::dWUgWW91VHViZSBlbnRyZWdvIChlbAogICAgICAgICAgICAjIGZvcm1hdG8gZWxl
:::Z2lkbyBwdWVkZSBzZXIgbWFzIGJham8gcXVlIGVsIHBlZGlkbykuIFNvbG8gc2UK
:::ICAgICAgICAgICAgIyBhY2VwdGEgc2kgdHJhZSBiaXRyYXRlOiBsYSBtaW5pYXR1
:::cmEgbm8gbG8gdHJhZSB5IG5vIGRlYmUKICAgICAgICAgICAgIyBtYWNoYWNhciBl
:::bCB2YWxvci4KICAgICAgICAgICAgaW5mID0gZC5nZXQoJ2luZm9fZGljdCcpIG9y
:::IHt9CiAgICAgICAgICAgIGFiciA9IGluZi5nZXQoJ2FicicpIG9yIGluZi5nZXQo
:::J3RicicpCiAgICAgICAgICAgIGlmIGlzaW5zdGFuY2UoYWJyLCAoaW50LCBmbG9h
:::dCkpIGFuZCBhYnIgPiAwOgogICAgICAgICAgICAgICAgX0ZVRU5URVsnYWJyJ10g
:::PSBmbG9hdChhYnIpCiAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgJ0Rlc2Nh
:::cmdhIHJlY2liaWRhLiBQcm9jZXNhbmRvLi4uJywgJ2dyaXMnKSkKICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdwcm9nJywgMCwgJ1Byb2Nlc2FuZG8uLi4nKSkKCiAgICBk
:::ZWYgcG9zdHByb2Nlc28oZCk6CiAgICAgICAgaWYgZFsnc3RhdHVzJ10gPT0gJ3N0
:::YXJ0ZWQnOgogICAgICAgICAgICBub20gPSAoZC5nZXQoJ3Bvc3Rwcm9jZXNzb3Jf
:::bmFtZScpCiAgICAgICAgICAgICAgICAgICBvciBkLmdldCgncG9zdHByb2Nlc3Nv
:::cicpIG9yICdQb3N0cHJvY2VzbycpCiAgICAgICAgICAgIGlmIG5vbSA9PSBlc3Rh
:::ZG9bJ3BwX3VsdCddOgogICAgICAgICAgICAgICAgcmV0dXJuICAjIHl0LWRscCBh
:::IHZlY2VzIGFudW5jaWEgZWwgbWlzbW8gcGFzbyBkb3MgdmVjZXMKICAgICAgICAg
:::ICAgZXN0YWRvWydwcF91bHQnXSA9IG5vbQogICAgICAgICAgICB0ZXh0byA9IE5P
:::TUJSRVNfUFAuZ2V0KG5vbSwgbm9tKSArICcuLi4nCiAgICAgICAgICAgICMgdjIu
:::MTI6IGxvcyBwYXNvcyBpbnRlcm5vcyBzb2xvIHNlIHZlbiBlbiBsYSBiYXJyYSBk
:::ZQogICAgICAgICAgICAjIHByb2dyZXNvOyBlbCByZWdpc3RybyBzZSBxdWVkYSBj
:::b24gbG8gaW1wb3J0YW50ZQogICAgICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCBO
:::b25lLCB0ZXh0bykpCgogICAgcmV0dXJuIHByb2dyZXNvLCBwb3N0cHJvY2VzbwoK
:::CmRlZiB0ZXh0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyk6CiAgICAiIiJT
:::dWZpam8gZGVsIG1lbnNhamUgZmluYWw6IMK/c2UgY29uc2lndWlvIGxhIGNhbGlk
:::YWQgcGVkaWRhPwogICAgQ29tcGFyYSBlbCBiaXRyYXRlIGRlbCBmb3JtYXRvIHF1
:::ZSBZb3VUdWJlIGVudHJlZ28gKF9GVUVOVEUsIHF1ZQogICAgcmVsbGVuYSBlbCBo
:::b29rIGRlIHByb2dyZXNvKSBjb24gbGEgY2FsaWRhZCBzZWxlY2Npb25hZGEuIFNv
:::bG8KICAgIGFwbGljYSBhIGxvcyBmb3JtYXRvcyBjb24gYml0cmF0ZTogRkxBQy9X
:::QVYgbm8gdGllbmVuICdjYWxpZGFkJwogICAgcXVlIGNvbXBhcmFyIHkgZWwgQVZJ
:::IGVzIHZpZGVvLiBTaSBubyBzZSBwdWRvIHNhYmVyIGxhIGZ1ZW50ZSwKICAgIG5v
:::IHNlIGFuYWRlIG5hZGEgKG1lam9yIGNhbGxhciBxdWUgaW52ZW50YXIpLiIiIgog
:::ICAgZXN0YWRvLCBmdWVudGUsIHBlZGlkYSA9IF92ZXJlZGljdG9fY2FsaWRhZChj
:::bGF2ZSwgY2FsaWRhZF9hcmcpCiAgICBpZiBlc3RhZG8gPT0gJ2JhamEnOgogICAg
:::ICAgIHJldHVybiAoJyAgwrcgIGNhbGlkYWQgYWxnbyBtw6FzIGJhamE6IFlvdVR1
:::YmUgc29sbyBvZnJlY8OtYSB+JwogICAgICAgICAgICAgICAgZid7aW50KHJvdW5k
:::KGZ1ZW50ZSkpfWsgZGUge3BlZGlkYX1rJykKICAgIGlmIGVzdGFkbyA9PSAnb2sn
:::OgogICAgICAgIHJldHVybiBmJyAgwrcgIHtjbGF2ZX0ge3BlZGlkYX1rIChjYWxp
:::ZGFkIHNlbGVjY2lvbmFkYSknCiAgICByZXR1cm4gJycKCgpkZWYgX3ZlcmVkaWN0
:::b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyk6CiAgICAiIiJ2Mi4xNDogc2Vw
:::YXJhIGVsIGp1aWNpbyBkZWwgdGV4dG8uIERldnVlbHZlIChlc3RhZG8sIGZ1ZW50
:::ZSwKICAgIHBlZGlkYSkgY29uIGVzdGFkbyBlbjoKICAgICAgJ29rJyAgIC0+IGxh
:::IGZ1ZW50ZSBlbnRyZWdhZGEgYWxjYW56YSAobyBjYXNpKSBsYSBjYWxpZGFkIHBl
:::ZGlkYQogICAgICAnYmFqYScgLT4gWW91VHViZSBzb2xvIG9mcmVjaW8gdW5hIGZ1
:::ZW50ZSBjbGFyYW1lbnRlIG1hcyBiYWphCiAgICAgICcnICAgICAtPiBubyBzZSBw
:::dWVkZSBqdXpnYXIgKGZvcm1hdG8gc2luIGJpdHJhdGUgbyBmYWx0YSBlbCBkYXRv
:::KSIiIgogICAgaWYgY2xhdmUgbm90IGluICgnQUFDJywgJ01QMycsICdXTUEnKToK
:::ICAgICAgICByZXR1cm4gJycsIE5vbmUsIDAKICAgIHRyeToKICAgICAgICBwZWRp
:::ZGEgPSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkX2FyZykp
:::KQogICAgZXhjZXB0IFZhbHVlRXJyb3I6CiAgICAgICAgcmV0dXJuICcnLCBOb25l
:::LCAwCiAgICBpZiBwZWRpZGEgPD0gMDoKICAgICAgICByZXR1cm4gJycsIE5vbmUs
:::IDAKICAgIGZ1ZW50ZSA9IF9GVUVOVEUuZ2V0KCdhYnInKQogICAgaWYgbm90IGZ1
:::ZW50ZToKICAgICAgICByZXR1cm4gJycsIE5vbmUsIHBlZGlkYQogICAgaWYgZnVl
:::bnRlIDwgcGVkaWRhICogMC45OgogICAgICAgIHJldHVybiAnYmFqYScsIGZsb2F0
:::KGZ1ZW50ZSksIHBlZGlkYQogICAgcmV0dXJuICdvaycsIGZsb2F0KGZ1ZW50ZSks
:::IHBlZGlkYQoKCmRlZiBfcmVlbXBsYXphcl9hcmNoaXZvKHZpZWpvLCBudWV2bywg
:::ZmluYWwpOgogICAgIiIidjIuMTQ6IHN1c3RpdHV5ZSBsYSBkZXNjYXJnYSB2aWVq
:::YSBwb3IgbGEgZGVsIHJlaW50ZW50by4gTnVuY2EKICAgIGxldmFudGE6IHNpIGFs
:::Z28gZmFsbGEgc2UgY29uc2VydmEgbGEgdmllamEgKG5vIHNlIHBpZXJkZSBuYWRh
:::KS4KICAgIERldnVlbHZlIFRydWUgc2kgZWwgcmVlbXBsYXpvIHNhbGlvICh1c2Fy
:::ICdmaW5hbCcpLiIiIgogICAgdHJ5OgogICAgICAgIGlmIHZpZWpvLmV4aXN0cygp
:::OgogICAgICAgICAgICB2aWVqby51bmxpbmsoKQogICAgICAgIHNodXRpbC5tb3Zl
:::KHN0cihudWV2byksIHN0cihmaW5hbCkpCiAgICAgICAgcmV0dXJuIFRydWUKICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHRyeToKICAgICAgICAgICAgaWYgbnVl
:::dm8uZXhpc3RzKCk6CiAgICAgICAgICAgICAgICBudWV2by51bmxpbmsoKQogICAg
:::ICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICBwYXNzCiAgICAgICAgcmV0
:::dXJuIEZhbHNlCgoKZGVmIHJlaW50ZW50b19jYWxpZGFkKHNlbGYsIHVybCwgY2xh
:::dmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAg
:::ICAgICAgICAgYXJjaGl2bywgY29sYSk6CiAgICAiIiJ2Mi4xNDogc2kgbGEgY2Fu
:::Y2lvbiBxdWVkbyBjb24gdW5hIGNhbGlkYWQgbWFzIGJhamEgcXVlIGxhCiAgICBz
:::ZWxlY2Npb25hZGEsIHByZWd1bnRhIGFsIHVzdWFyaW8gcXVlIGhhY2VyOgogICAg
:::ICAtIFJlaW50ZW50YXI6IGJhamEgb3RyYSB2ZXogcG9yIG90cmFzIHZpYXMgKGNv
:::bWJvIGFuZHJvaWRfdnIvCiAgICAgICAgYW5kcm9pZC9pb3MsIHF1ZSBhIHZlY2Vz
:::IHRpZW5lIG1lam9yZXMgZnVlbnRlcykgYSB1bmEgY2FycGV0YQogICAgICAgIHRl
:::bXBvcmFsIHkgc2UgcXVlZGEgY29uIGxhIE1FSk9SIGRlIGxhcyBkb3MgZGVzY2Fy
:::Z2FzLiBTaSBlbAogICAgICAgIHJlaW50ZW50byBmYWxsYSwgbGEgcHJpbWVyYSBu
:::byBzZSB0b2NhLgogICAgICAtIENvbnNlcnZhcjogZGVqYSBsYSBkZXNjYXJnYSB0
:::YWwgY3VhbC4KICAgIERldnVlbHZlIGxhIHJ1dGEgZmluYWwgKGxhIG1pc21hIG8g
:::bGEgbWVqb3JhZGEpLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAg
:::ICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBlc3RhZG8sIGZ1ZW50ZTEs
:::IHBlZGlkYSA9IF92ZXJlZGljdG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcp
:::CiAgICBpZiBlc3RhZG8gIT0gJ2JhamEnIG9yIG5vdCBhcmNoaXZvOgogICAgICAg
:::IHJldHVybiBhcmNoaXZvCiAgICByZXNwID0gcXVldWUuUXVldWUoKQogICAgY29s
:::YS5wdXQoKCdwcmVndW50YXInLCAnTXVzaWtBTEFOIOKAlCBjYWxpZGFkIG3DoXMg
:::YmFqYScsCiAgICAgICAgICAgICAgZifCq3thcmNoaXZvLnN0ZW1bOjYwXX3CuyBz
:::ZSBkZXNjYXJnw7MgY29uIHVuYSBmdWVudGUgZGUgJwogICAgICAgICAgICAgIGYn
:::fntpbnQocm91bmQoZnVlbnRlMSkpfWsgZW4gdmV6IGRlIGxvcyB7cGVkaWRhfWsg
:::JwogICAgICAgICAgICAgICdzZWxlY2Npb25hZG9zLlxuXG4nCiAgICAgICAgICAg
:::ICAgJ8K/TG8gaW50ZW50byBkZSBudWV2byBwb3Igc2kgYWhvcmEgWW91VHViZSBv
:::ZnJlY2UgbGEgJwogICAgICAgICAgICAgICdjYWxpZGFkIHNlbGVjY2lvbmFkYT9c
:::blxuJwogICAgICAgICAgICAgICcgIFPDjSAg4oaSICByZWludGVudGFyIHkgcXVl
:::ZGFyc2UgY29uIGxhIG1lam9yXG4nCiAgICAgICAgICAgICAgJyAgTk8gIOKGkiAg
:::Y29uc2VydmFyIGVzdGEgZGVzY2FyZ2EnLCByZXNwKSkKICAgIHRyeToKICAgICAg
:::ICBxdWllcmUgPSBib29sKHJlc3AuZ2V0KHRpbWVvdXQ9NjAwKSkKICAgIGV4Y2Vw
:::dCBxdWV1ZS5FbXB0eToKICAgICAgICBxdWllcmUgPSBGYWxzZQogICAgaWYgbm90
:::IHF1aWVyZToKICAgICAgICBsb2coJ1NlIGNvbnNlcnZhIGxhIGRlc2NhcmdhIGNv
:::biBsYSBjYWxpZGFkIGNvbnNlZ3VpZGEuJywgJ2dyaXMnKQogICAgICAgIHJldHVy
:::biBhcmNoaXZvCiAgICBsb2coJ+KGuyBSZWludGVudGFuZG8gcG9yIG90cmFzIHbD
:::rWFzIHBhcmEgYnVzY2FyIGxhIGNhbGlkYWQgJwogICAgICAgIGYnc2VsZWNjaW9u
:::YWRhICh7cGVkaWRhfWspLi4uJywgJ2luZm8nKQogICAgdG1wID0gZGVzdGlubyAv
:::ICcubXVzaWthbGFuX3JlaW50ZW50bycKICAgIHRyeToKICAgICAgICB0bXAubWtk
:::aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgZXhjZXB0IE9TRXJy
:::b3IgYXMgZToKICAgICAgICBsb2coJ05vIHNlIHB1ZG8gY3JlYXIgbGEgY2FycGV0
:::YSB0ZW1wb3JhbCBkZWwgcmVpbnRlbnRvOiAnCiAgICAgICAgICAgICsgc3RyKGUp
:::LCAnYXZpc28nKQogICAgICAgIHJldHVybiBhcmNoaXZvCiAgICBfQU5USV9CT1Rb
:::J2NvbWJvJ10gPSAxICAgICMgYW5kcm9pZF92ci9hbmRyb2lkL2lvczogaW52ZW50
:::YXJpbyBkaXN0aW50bwogICAgdHJ5OgogICAgICAgIHRyeToKICAgICAgICAgICAg
:::YXJjaGl2bzIgPSBzZWxmLl9kZXNjYXJnYXJfdW5hKHVybCwgY2xhdmUsIGNhbGlk
:::YWRfYXJnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgZW1iZWJlciwgdG1wLCBjb2xhKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24g
:::YXMgZToKICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSk6CiAg
:::ICAgICAgICAgICAgICBsb2coJ0VsIHJlaW50ZW50byBjaG9jw7MgY29uIGxhIHZl
:::cmlmaWNhY2nDs24gYW50aS1ib3QgZGUgJwogICAgICAgICAgICAgICAgICAgICdZ
:::b3VUdWJlLiBTZSBjb25zZXJ2YSBsYSBkZXNjYXJnYSBhbnRlcmlvci4nLCAnYXZp
:::c28nKQogICAgICAgICAgICAgICAgbG9nKCdDb25zZWpvOiBlbiDCq1NpIFlvdVR1
:::YmUgYmxvcXVlYTrCuyBlbGlnZSBVc2FyICcKICAgICAgICAgICAgICAgICAgICAn
:::Y29va2llcyBkZSB0dSBuYXZlZ2Fkb3IgeSB2dWVsdmUgYSBkZXNjYXJnYXI6IGNv
:::biAnCiAgICAgICAgICAgICAgICAgICAgJ3R1IHNlc2nDs24gYWJpZXJ0YSBzdWVs
:::ZSBkYXIgbGEgY2FsaWRhZCBidWVuYS4nLAogICAgICAgICAgICAgICAgICAgICdn
:::cmlzJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZygnRWwg
:::cmVpbnRlbnRvIGZhbGzDszogJwogICAgICAgICAgICAgICAgICAgICsgc3RyKHNl
:::bGYuX21zZ19lcnJvcihlKSlbOjEyMF0sICdhdmlzbycpCiAgICAgICAgICAgICAg
:::ICBsb2coJ1NlIGNvbnNlcnZhIGxhIGRlc2NhcmdhIGFudGVyaW9yLicsICdncmlz
:::JykKICAgICAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgICAgICBpZiBub3QgKGFy
:::Y2hpdm8yIGFuZCBQYXRoKGFyY2hpdm8yKS5leGlzdHMoKSk6CiAgICAgICAgICAg
:::IGxvZygnRWwgcmVpbnRlbnRvIG5vIHByb2R1am8gYXJjaGl2bzsgc2UgY29uc2Vy
:::dmEgbGEgJwogICAgICAgICAgICAgICAgJ2Rlc2NhcmdhIGFudGVyaW9yLicsICdh
:::dmlzbycpCiAgICAgICAgICAgIHJldHVybiBhcmNoaXZvCiAgICAgICAgYXJjaGl2
:::bzIgPSBQYXRoKGFyY2hpdm8yKQogICAgICAgIGZ1ZW50ZTIgPSBfRlVFTlRFLmdl
:::dCgnYWJyJykgb3IgMC4wCiAgICAgICAgZmluYWwgPSBkZXN0aW5vIC8gYXJjaGl2
:::bzIubmFtZQogICAgICAgIGlmIGZ1ZW50ZTIgPj0gcGVkaWRhICogMC45OgogICAg
:::ICAgICAgICBpZiBfcmVlbXBsYXphcl9hcmNoaXZvKGFyY2hpdm8sIGFyY2hpdm8y
:::LCBmaW5hbCk6CiAgICAgICAgICAgICAgICBsb2coZifinJQgwqFBaG9yYSBzw60h
:::ICB7ZmluYWwubmFtZX0nCiAgICAgICAgICAgICAgICAgICAgZid7dGV4dG9fY2Fs
:::aWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpfScsICdvaycpCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gcmVlbXBsYXphciBl
:::bCBhcmNoaXZvOyBzZSBjb25zZXJ2YSBsYSAnCiAgICAgICAgICAgICAgICAgICAg
:::J2Rlc2NhcmdhIGFudGVyaW9yLicsICdhdmlzbycpCiAgICAgICAgICAgIHJldHVy
:::biBmaW5hbCBpZiBmaW5hbC5leGlzdHMoKSBlbHNlIGFyY2hpdm8KICAgICAgICBp
:::ZiBmdWVudGUyID4gZnVlbnRlMSAqIDEuMDU6CiAgICAgICAgICAgIGlmIF9yZWVt
:::cGxhemFyX2FyY2hpdm8oYXJjaGl2bywgYXJjaGl2bzIsIGZpbmFsKToKICAgICAg
:::ICAgICAgICAgIGxvZyhmJ+KclCBNZWpvcsOzIGEgfntpbnQocm91bmQoZnVlbnRl
:::MikpfWssIHBlcm8gWW91VHViZSAnCiAgICAgICAgICAgICAgICAgICAgZidubyB0
:::aWVuZSB7cGVkaWRhfWsgYWhvcmE7IHNlIHF1ZWTDsyBjb24gbGEgbWVqb3IuJywK
:::ICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQogICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRvIHJlZW1wbGF6YXIgZWwgYXJj
:::aGl2bzsgc2UgY29uc2VydmEgbGEgJwogICAgICAgICAgICAgICAgICAgICdkZXNj
:::YXJnYSBhbnRlcmlvci4nLCAnYXZpc28nKQogICAgICAgICAgICByZXR1cm4gZmlu
:::YWwgaWYgZmluYWwuZXhpc3RzKCkgZWxzZSBhcmNoaXZvCiAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICBhcmNoaXZvMi51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBPU0Vy
:::cm9yOgogICAgICAgICAgICBwYXNzCiAgICAgICAgbG9nKGYnWW91VHViZSBzaWd1
:::ZSBzaW4gb2ZyZWNlciB7cGVkaWRhfWs7IHNlIGNvbnNlcnZhIGxhICcKICAgICAg
:::ICAgICAgZidkZXNjYXJnYSAofntpbnQocm91bmQoZnVlbnRlMSkpfWspLicsICdn
:::cmlzJykKICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgZmluYWxseToKICAgICAg
:::ICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAwCiAgICAgICAgc2h1dGlsLnJtdHJlZSh0
:::bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gYW50aS1ibG9xdWVvIGRlIFlvdVR1YmUg
:::KHYyLjkpCiMgQ3VhbmRvIFlvdVR1YmUgZGVzY29uZsOtYSBkZSB1bmEgcmVkICh3
:::aWZpIGNvbXBhcnRpZG8sIGRhdG9zIG3Ds3ZpbGVzLCBWUE4KIyBvIG11Y2hhcyBk
:::ZXNjYXJnYXMgc2VndWlkYXMpIHJlc3BvbmRlIGEgbG9zIGNsaWVudGVzIHdlYiBj
:::b24gIlNpZ24gaW4gdG8KIyBjb25maXJtIHlvdSdyZSBub3QgYSBib3QiIG8gSFRU
:::UCA0MjkuIERlZmVuc2EgZW4gY2FwYXM6CiMgICAxKSBQb3IgZGVmZWN0byBsb3Mg
:::Zm9ybWF0b3Mgc2UgcGlkZW4gY29uIGxvcyBjbGllbnRlcyBkZSBsYXMgQVBQUwoj
:::ICAgICAgbcOzdmlsZXMgKGFuZHJvaWQvaW9zL213ZWIpLCBxdWUgZW4gbGEgbWF5
:::b3LDrWEgZGUgbGFzIHJlZGVzIG5vIHBhc2FuCiMgICAgICBwb3IgZXNlIGNoZXF1
:::ZW8uCiMgICAyKSBTaSBhdW4gYXPDrSBZb3VUdWJlIGluc2lzdGUsIGxhIGRlc2Nh
:::cmdhIHNlIHJlaW50ZW50YSBVTkEgdmV6IHNvbGEKIyAgICAgIGNvbiBlbCBjb21i
:::byAyIChhbmRyb2lkX3ZyL2FuZHJvaWQvaW9zLCBzaW4gY2xpZW50ZXMgd2ViKSB0
:::cmFzIHVuYQojICAgICAgcGVxdWXDsWEgcGF1c2EgcGFyYSBkZWphciBlbmZyaWFy
:::IGVsIDQyOS4KIyAgIDMpIMOabHRpbWEgbMOtbmVhOiBlbCBkZXNwbGVnYWJsZSAi
:::U2kgWW91VHViZSBibG9xdWVhOiIgcGVybWl0ZSB1c2FyIGxhcwojICAgICAgQ09P
:::S0lFUyBkZWwgbmF2ZWdhZG9yIGRlbCB1c3VhcmlvIChjb24gc2VzacOzbiBhYmll
:::cnRhIFlvdVR1YmUgbm8KIyAgICAgIHBpZGUgdmVyaWZpY2FjacOzbikuIEVzIGxh
:::IHbDrWEgb2ZpY2lhbCByZWNvbWVuZGFkYSBwb3IgeXQtZGxwLgpDT01CT1NfQU5U
:::SV9CT1QgPSAoCiAgICAoJ2FuZHJvaWQnLCAnaW9zJywgJ213ZWInKSwKICAgICgn
:::YW5kcm9pZF92cicsICdhbmRyb2lkJywgJ2lvcycpLAopCk5BVkVHQURPUkVTX0NP
:::T0tJRVMgPSAoJ2ZpcmVmb3gnLCAnY2hyb21lJywgJ2VkZ2UnLCAnYnJhdmUnLCAn
:::b3BlcmEnLAogICAgICAgICAgICAgICAgICAgICAgICd2aXZhbGRpJykKX0FOVElf
:::Qk9UID0geydjb21ibyc6IDB9ICAgICAgIyBjb21ibyBlbiBjdXJzbyAoZGljdCBt
:::dXRhYmxlID0gZ2xvYmFsKQoKCmRlZiBfYW50aV9ib3Qobyk6CiAgICAiIiJJbnll
:::Y3RhIGVuIGxhcyBvcGNpb25lcyBkZSB5dC1kbHAgbGEgdsOtYSBhbnRpLWJsb3F1
:::ZW8gZW4gY3Vyc28uIiIiCiAgICBjb21ibyA9IF9BTlRJX0JPVFsnY29tYm8nXQog
:::ICAgaWYgY29tYm8gPj0gMDoKICAgICAgICBvWydleHRyYWN0b3JfYXJncyddID0g
:::eyd5b3V0dWJlJzogeydwbGF5ZXJfY2xpZW50JzoKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgbGlzdChDT01CT1NfQU5USV9CT1RbY29tYm9dKX19CiAgICAg
:::ICAgb1snZm9yY2VpcHY0J10gPSBUcnVlCiAgICAjIHYyLjE1OiBjb21ibyAtMSA9
:::IHbDrWEgY2zDoXNpY2EgZGUgbGEgdjIuODogY2xpZW50ZXMgcG9yIGRlZmVjdG8g
:::ZGUKICAgICMgeXQtZGxwLCBzaW4gZm9yemFyIGNsaWVudGVzIG3Ds3ZpbGVzIG5p
:::IElQdjQgKGxhcyBjb29raWVzLCBzaSBlbAogICAgIyB1c3VhcmlvIGxhcyBlbGln
:::acOzLCBzZSBzaWd1ZW4gdXNhbmRvOiBzb24gZGVjaXNpw7NuIGV4cGzDrWNpdGEg
:::c3V5YSkuCiAgICBuYXZlZ2Fkb3IgPSBzdHIoQUpVU1RFUy5nZXQoJ2Nvb2tpZXMn
:::LCAnJykgb3IgJycpLnN0cmlwKCkubG93ZXIoKQogICAgaWYgbmF2ZWdhZG9yIGlu
:::IE5BVkVHQURPUkVTX0NPT0tJRVM6CiAgICAgICAgb1snY29va2llc2Zyb21icm93
:::c2VyJ10gPSAobmF2ZWdhZG9yLCkKICAgIHJldHVybiBvCgoKZGVmIF9lc19ibG9x
:::dWVvX2JvdCh0ZXh0byk6CiAgICAiIiJUcnVlIHNpIGVsIGVycm9yIGRlIHl0LWRs
:::cCBlcyBlbCBjaGVxdWVvIGFudGktYm90IG8gdW4gNDI5LiIiIgogICAgdCA9ICh0
:::ZXh0byBvciAnJykubG93ZXIoKQogICAgcmV0dXJuICgnbm90IGEgYm90JyBpbiB0
:::IG9yICdzaWduIGluIHRvIGNvbmZpcm0nIGluIHQKICAgICAgICAgICAgb3IgJ3Rv
:::byBtYW55IHJlcXVlc3RzJyBpbiB0IG9yICdodHRwIGVycm9yIDQyOScgaW4gdAog
:::ICAgICAgICAgICBvciAnIGVycm9yIDQyOScgaW4gdCkKCgojIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gc2VsZWNjacOz
:::biBlc3RyaWN0YSBkZSBjYWxpZGFkICh2Mi4xNykKZGVmIF9zZWxlY3Rvcl9mb3Jt
:::YXRvX2VzdHJpY3RvKG5vbWJyZV9mbXQsIGNhbGlkYWRfa2JwcywgZXNfd21hPUZh
:::bHNlLCBpbnRlbnRvPTApOgogICAgIiIiCiAgICBDb25zdHJ1eWUgZWwgc2VsZWN0
:::b3IgZGUgZm9ybWF0byBkZSB5dC1kbHAgcGFyYSBleGlnaXIgY2FsaWRhZCBtw61u
:::aW1hLgogICAgCiAgICBBaG9yYSB1c2Egc2VsZWN0b3JlcyBwcm9ncmVzaXZvcyBz
:::ZWfDum4gZWwgaW50ZW50bzoKICAgIC0gaW50ZW50byAwOiBiZXN0YXVkaW9bYWJy
:::Pj1YXSAgICAgKGV4aWdlIGNhbGlkYWQgZXhhY3RhIG8gc3VwZXJpb3IpCiAgICAt
:::IGludGVudG8gMTogYmVzdGF1ZGlvW2Ficj49WCowLjk1XSAocGVybWl0ZSA1JSBt
:::ZW5vcykKICAgIC0gaW50ZW50byAyOiBiZXN0YXVkaW9bYWJyPj1YKjAuODVdIChw
:::ZXJtaXRlIDE1JSBtZW5vcykKICAgIC0gaW50ZW50byAzKzogYmVzdGF1ZGlvL2Jl
:::c3QgICAgICAgICAgKGxvIG1lam9yIGRpc3BvbmlibGUpCiAgICAiIiIKICAgIGlm
:::IG5vbWJyZV9mbXQgaW4gKCdGTEFDJywgJ1dBVicsICdBVkknKToKICAgICAgICBy
:::ZXR1cm4gJ2Jlc3RhdWRpby9iZXN0JyAgIyBzaW4gcMOpcmRpZGEgbyB2aWRlbywg
:::bm8gYXBsaWNhIGJpdHJhdGUKICAgIAogICAgIyBQYXJhIFdNQSwgbGEgY2FsaWRh
:::ZCBzZSBhcGxpY2EgZW4gbGEgY29udmVyc2nDs24gRkZtcGVnLCBubyBlbiBsYSBk
:::ZXNjYXJnYQogICAgaWYgZXNfd21hOgogICAgICAgIHJldHVybiAnYmVzdGF1ZGlv
:::L2Jlc3QnCiAgICAKICAgIGticHMgPSBpbnQoY2FsaWRhZF9rYnBzKQogICAgIyBT
:::ZWxlY3RvcmVzIHByb2dyZXNpdm9zOiBjYWRhIGludGVudG8gZXMgbcOhcyBwZXJt
:::aXNpdm8KICAgIGlmIGludGVudG8gPT0gMDoKICAgICAgICAjIEludGVudG8gMTog
:::ZXhpZ2lyIGNhbGlkYWQgZXhhY3RhIG8gc3VwZXJpb3IgKHNpbiB0b2xlcmFuY2lh
:::KQogICAgICAgIHJldHVybiBmJ2Jlc3RhdWRpb1thYnI+PXtrYnBzfV0nCiAgICBl
:::bGlmIGludGVudG8gPT0gMToKICAgICAgICAjIEludGVudG8gMjogcGVybWl0aXIg
:::NSUgbWVub3MKICAgICAgICByZXR1cm4gZidiZXN0YXVkaW9bYWJyPj17aW50KGti
:::cHMgKiAwLjk1KX1dJwogICAgZWxpZiBpbnRlbnRvID09IDI6CiAgICAgICAgIyBJ
:::bnRlbnRvIDM6IHBlcm1pdGlyIDE1JSBtZW5vcwogICAgICAgIHJldHVybiBmJ2Jl
:::c3RhdWRpb1thYnI+PXtpbnQoa2JwcyAqIDAuODUpfV0nCiAgICBlbHNlOgogICAg
:::ICAgICMgSW50ZW50byA0KzogbG8gbWVqb3IgZGlzcG9uaWJsZSAoZmFsbGJhY2sg
:::ZmluYWwpCiAgICAgICAgcmV0dXJuICdiZXN0YXVkaW8vYmVzdCcKCgpkZWYgX3Zl
:::cmlmaWNhcl9jYWxpZGFkX2Rlc2NhcmdhZGEoYXJjaGl2bywgY2FsaWRhZF9wZWRp
:::ZGFfa2JwcywgY29sYSk6CiAgICAiIiIKICAgIFZlcmlmaWNhIGxhIGNhbGlkYWQg
:::cmVhbCBkZWwgYXJjaGl2byBkZXNjYXJnYWRvIHVzYW5kbyBmZnByb2JlLgogICAg
:::UmV0b3JuYSAob2ssIGJpdHJhdGVfcmVhbF9rYnBzKSBkb25kZSBvaz1UcnVlIHNp
:::IGN1bXBsZSBvIHN1cGVyYSBsbyBwZWRpZG8uCiAgICAiIiIKICAgIGlmIG5vdCBh
:::cmNoaXZvIG9yIG5vdCBhcmNoaXZvLmV4aXN0cygpIG9yIEZGUFJPQkUgaXMgTm9u
:::ZToKICAgICAgICByZXR1cm4gRmFsc2UsIDAKICAgIAogICAgdHJ5OgogICAgICAg
:::IHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgW3N0cihGRlBST0JFKSwg
:::Jy12JywgJ2Vycm9yJywgJy1zaG93X2VudHJpZXMnLAogICAgICAgICAgICAgJ2Zv
:::cm1hdD1iaXRfcmF0ZScsICctb2YnLCAnanNvbicsIHN0cihhcmNoaXZvKV0sCiAg
:::ICAgICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLlBJUEUsIHN0ZGVycj1zdWJwcm9j
:::ZXNzLlBJUEUsCiAgICAgICAgICAgIHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0Zi04
:::JywgZXJyb3JzPSdyZXBsYWNlJywgdGltZW91dD0xNSkKICAgICAgICBkYXRvcyA9
:::IGpzb24ubG9hZHMoci5zdGRvdXQgb3IgJ3t9JykuZ2V0KCdmb3JtYXQnLCB7fSkK
:::ICAgICAgICBiaXRyYXRlID0gaW50KGZsb2F0KGRhdG9zLmdldCgnYml0X3JhdGUn
:::KSBvciAwKSAvIDEwMDApCiAgICAgICAgIyBWZXJpZmljYWNpw7NuIGVzdHJpY3Rh
:::OiA5NSUgZGUgdG9sZXJhbmNpYSAoYW50ZXMgMTAlKQogICAgICAgIHJldHVybiBi
:::aXRyYXRlID49IGludChjYWxpZGFkX3BlZGlkYV9rYnBzICogMC45NSksIGJpdHJh
:::dGUKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlLCAw
:::CgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tIGVzY2FsZXJhIGRlIHJlaW50ZW50b3MKIyB2Mi4xNTogc2kgdW5hIGRl
:::c2NhcmdhIHN1ZWx0YSBmYWxsYSwgc2UgcHJ1ZWJhIGF1dG9tw6F0aWNhbWVudGUg
:::cG9yCiMgdmFyaWFzIHbDrWFzIChzaWVtcHJlIHBpZGllbmRvIGxhIGNhbGlkYWQg
:::c2VsZWNjaW9uYWRhKSBhbnRlcyBkZSBkYXIgZWwKIyBmYWxsbyBwb3IgZGVmaW5p
:::dGl2bzoKIyAgIDEpIGxhIHbDrWEgY2zDoXNpY2EgZGUgbGEgdjIuODogY2xpZW50
:::ZXMgcG9yIGRlZmVjdG8gZGUgeXQtZGxwCiMgICAyKSBsb3MgY2xpZW50ZXMgbcOz
:::dmlsZXMgZGUgbGEgdjIuOTogYW5kcm9pZC9pb3MvbXdlYgojICAgMykgbGEgdsOt
:::YSBzaW4gY2xpZW50ZXMgd2ViIGRlIGxhIHYyLjk6IGFuZHJvaWRfdnIvYW5kcm9p
:::ZC9pb3MKIyBTaSBZb3VUdWJlIHBpZGUgY29uZmlybWFjacOzbiAoYm90LzQyOSkg
:::c2UgcGFzYSBhIGxhIHbDrWEgc2lndWllbnRlLiBTaQojIGVsIHZpZGVvIHRpZW5l
:::IHJlc3RyaWNjacOzbiBkZSBlZGFkLCBsYSBlc2NhbGVyYSBzZSBjb3J0YTogbmlu
:::Z3VuYSB2w61hCiMgYW7Ds25pbWEgbGEgcGFzYS4KRVNDQUxFUkFfVklBUyA9ICgK
:::ICAgICgtMSwgJ2xhIHbDrWEgY2zDoXNpY2EgKGNvbW8gbGEgdjIuOCknKSwKICAg
:::ICgwLCAnbG9zIGNsaWVudGVzIG3Ds3ZpbGVzIChhbmRyb2lkL2lvcyknKSwKICAg
:::ICgxLCAnbGEgdsOtYSBpbnRlcm5hIGFsdGVybmF0aXZhIChhbmRyb2lkX3ZyKScp
:::LAopCgoKZGVmIGRlc2NhcmdhX2Nvbl9lc2NhbGVyYShzZWxmLCB1cmwsIGNsYXZl
:::LCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBjb2xhKToKICAgICIiInYyLjE1OiBpbnRlbnRhIGxhIGRlc2Nh
:::cmdhIHBvciBsYXMgdsOtYXMgZGUgRVNDQUxFUkFfVklBUyBlbiBvcmRlbgogICAg
:::aGFzdGEgcXVlIHVuYSBzYWxnYSwgc2llbXByZSBwaWRpZW5kbyBsYSBjYWxpZGFk
:::IHNlbGVjY2lvbmFkYS4KICAgIERldnVlbHZlIChhcmNoaXZvfE5vbmUsIGNsYXNl
:::fE5vbmUsIG1lbnNhamUpIGRvbmRlIGNsYXNlIE5vbmUgPQogICAgw6l4aXRvLCAn
:::ZWRhZCcgPSByZXN0cmljY2nDs24gZGUgZWRhZCwgJ2JvdCcgPSBZb3VUdWJlIHBp
:::ZGnDswogICAgdmVyaWZpY2FjacOzbiBwb3IgdG9kYXMgbGFzIHbDrWFzLCAnb3Ry
:::bycgPSBmYWxsbyBub3JtYWwuIiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToK
:::ICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIHVsdGltbyA9ICcn
:::CiAgICB0cnk6CiAgICAgICAgZm9yIGksIChtb2RvLCBub21icmUpIGluIGVudW1l
:::cmF0ZShFU0NBTEVSQV9WSUFTKToKICAgICAgICAgICAgaWYgaToKICAgICAgICAg
:::ICAgICAgIHRpbWUuc2xlZXAoMykgICAjIHJlc3Bpcm8gZW50cmUgdsOtYXMgKGRl
:::amFyIGVuZnJpYXIgZWwgNDI5KQogICAgICAgICAgICBfQU5USV9CT1RbJ2NvbWJv
:::J10gPSBtb2RvCiAgICAgICAgICAgIHNpZ3VpZW50ZSA9IChFU0NBTEVSQV9WSUFT
:::W2kgKyAxXVsxXQogICAgICAgICAgICAgICAgICAgICAgICAgaWYgaSArIDEgPCBs
:::ZW4oRVNDQUxFUkFfVklBUykgZWxzZSBOb25lKQogICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICBhcmNoaXZvID0gc2VsZi5fZGVzY2FyZ2FyX3VuYSh1cmws
:::IGNsYXZlLCBjYWxpZGFkX2FyZywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGVtYmViZXIsIGRlc3Rpbm8sIGNvbGEpCiAgICAg
:::ICAgICAgICAgICBpZiBhcmNoaXZvIGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygp
:::OgogICAgICAgICAgICAgICAgICAgIHJldHVybiBhcmNoaXZvLCBOb25lLCAnJwog
:::ICAgICAgICAgICAgICAgdWx0aW1vID0gJ2VsIGFyY2hpdm8gZmluYWwgbm8gYXBh
:::cmVjacOzIGRvbmRlIHNlIGVzcGVyYWJhJwogICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICB1bHRpbW8gPSBzdHIoZSkuc3Ry
:::aXAoKSBvciB0eXBlKGUpLl9fbmFtZV9fCiAgICAgICAgICAgICAgICBpZiBfZXNf
:::cmVzdHJpY2Npb25fZWRhZCh1bHRpbW8pOgogICAgICAgICAgICAgICAgICAgIHJl
:::dHVybiBOb25lLCAnZWRhZCcsIHVsdGltbwogICAgICAgICAgICAgICAgaWYgc2ln
:::dWllbnRlOgogICAgICAgICAgICAgICAgICAgIG1vdGl2byA9ICgnWW91VHViZSBw
:::aWRpw7MgY29uZmlybWFjacOzbicKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHVsdGltbykKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZWxzZSAnRmFsbMOzIHBvciAnICsgbm9tYnJlKQogICAgICAg
:::ICAgICAgICAgICAgIGxvZyhtb3Rpdm8gKyAnOyBwcm9iYW5kbyBwb3IgJyArIHNp
:::Z3VpZW50ZSArICcuLi4nLAogICAgICAgICAgICAgICAgICAgICAgICAnYXZpc28n
:::KQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgaWYgc2lndWllbnRl
:::OgogICAgICAgICAgICAgICAgICAgIGxvZygnTm8gc2FsacOzIHBvciAnICsgbm9t
:::YnJlICsgJzsgcHJvYmFuZG8gcG9yICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::KyBzaWd1aWVudGUgKyAnLi4uJywgJ2F2aXNvJykKICAgICAgICByZXR1cm4gTm9u
:::ZSwgKCdib3QnIGlmIF9lc19ibG9xdWVvX2JvdCh1bHRpbW8pIGVsc2UgJ290cm8n
:::KSwgdWx0aW1vCiAgICBmaW5hbGx5OgogICAgICAgIF9BTlRJX0JPVFsnY29tYm8n
:::XSA9IDAKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gb3BjaW9uZXMKZGVmIG9wdHNfYmFz
:::ZShjYXJwZXRhLCBjb2xhKToKICAgIHByb2dyZXNvLCBwb3N0cHJvY2VzbyA9IGhv
:::b2tzX2d1aShjb2xhKQogICAgbyA9IHsKICAgICAgICAnb3V0dG1wbCc6IHN0cihj
:::YXJwZXRhIC8gJyUodGl0bGUpcy4lKGV4dClzJyksCiAgICAgICAgJ3F1aWV0Jzog
:::VHJ1ZSwKICAgICAgICAnbm9fd2FybmluZ3MnOiBUcnVlLAogICAgICAgICdub3By
:::b2dyZXNzJzogVHJ1ZSwKICAgICAgICAnbm9wbGF5bGlzdCc6IFRydWUsCiAgICAg
:::ICAgJ2lnbm9yZWVycm9ycyc6IEZhbHNlLAogICAgICAgICdyZXRyaWVzJzogMTAs
:::CiAgICAgICAgJ2ZyYWdtZW50X3JldHJpZXMnOiAxMCwKICAgICAgICAnc29ja2V0
:::X3RpbWVvdXQnOiAzMCwKICAgICAgICAnY29uY3VycmVudF9mcmFnbWVudF9kb3du
:::bG9hZHMnOiA0LAogICAgICAgICd3aW5kb3dzZmlsZW5hbWVzJzogVHJ1ZSwKICAg
:::ICAgICAnb3ZlcndyaXRlcyc6IEZhbHNlLAogICAgICAgICdsb2dnZXInOiBSRUdJ
:::U1RSTywKICAgICAgICAncHJvZ3Jlc3NfaG9va3MnOiBbcHJvZ3Jlc29dLAogICAg
:::ICAgICdwb3N0cHJvY2Vzc29yX2hvb2tzJzogW3Bvc3Rwcm9jZXNvXSwKICAgIH0K
:::ICAgIGlmIEZGTVBFRzoKICAgICAgICBvWydmZm1wZWdfbG9jYXRpb24nXSA9IHN0
:::cihGRk1QRUcucGFyZW50KQogICAgX2FudGlfYm90KG8pCiAgICByZXR1cm4gbwoK
:::CmRlZiBjb252ZXJ0aXJfZmZtcGVnKGNtZCwgZXRpcXVldGEsIGNvbGEpOgogICAg
:::IiIiRWplY3V0YSBGRm1wZWcgKGxpc3RhIGRlIGFyZ3VtZW50b3MsIHNpbiBzaGVs
:::bCkgY29uIG1hcnF1ZWUuIiIiCiAgICBjb2xhLnB1dCgoJ3Byb2cnLCBOb25lLCBl
:::dGlxdWV0YSkpCgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29s
:::YS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICB0cnk6CiAgICAgICAgcCA9IHN1YnBy
:::b2Nlc3MucnVuKGNtZCwgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgc3RkZXJyPXN1YnByb2Nlc3MuUElQRSwgdGV4dD1U
:::cnVlLAogICAgICAgICAgICAgICAgICAgICAgICAgICBlbmNvZGluZz0ndXRmLTgn
:::LCBlcnJvcnM9J3JlcGxhY2UnKQogICAgZXhjZXB0IEZpbGVOb3RGb3VuZEVycm9y
:::OgogICAgICAgIHAgPSBOb25lCiAgICBpZiBwIGlzIE5vbmUgb3IgcC5yZXR1cm5j
:::b2RlICE9IDA6CiAgICAgICAgbG9nKCfinJYgRkZtcGVnIGRldm9sdmnDsyB1biBl
:::cnJvcjonLCAnZXJyb3InKQogICAgICAgIGlmIHAgaXMgbm90IE5vbmU6CiAgICAg
:::ICAgICAgIGZvciBsbiBpbiAocC5zdGRlcnIgb3IgJycpLnN0cmlwKCkuc3BsaXRs
:::aW5lcygpWy00Ol06CiAgICAgICAgICAgICAgICBsb2coJyAgICcgKyBsbls6MTgw
:::XSwgJ2dyaXMnKQogICAgICAgIGNvbGEucHV0KCgncHJvZycsIDAsICcnKSkKICAg
:::ICAgICByZXR1cm4gRmFsc2UKICAgIHJldHVybiBUcnVlCgoKZGVmIGFyY2hpdm9f
:::ZmluYWwoaW5mbywgY2FycGV0YSwgZXh0KToKICAgICIiIkxvY2FsaXphIGVsIGFy
:::Y2hpdm8gcmVzdWx0YW50ZSAoeXQtZGxwIGxvIHJlcG9ydGE7IGZhbGxiYWNrOiBt
:::w6FzIG51ZXZvKS4iIiIKICAgIHRyeToKICAgICAgICBmb3IgZCBpbiAoaW5mby5n
:::ZXQoJ3JlcXVlc3RlZF9kb3dubG9hZHMnKSBvciBbXSk6CiAgICAgICAgICAgIGYg
:::PSBkLmdldCgnZmlsZXBhdGgnKQogICAgICAgICAgICBpZiBmOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIFBhdGgoZikKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgcGFzcwogICAgY2FuZCA9IHNvcnRlZChjYXJwZXRhLmdsb2IoJyouJyArIGV4
:::dCksCiAgICAgICAgICAgICAgICAgIGtleT1sYW1iZGEgcDogcC5zdGF0KCkuc3Rf
:::bXRpbWUsIHJldmVyc2U9VHJ1ZSkKICAgIHJldHVybiBjYW5kWzBdIGlmIGNhbmQg
:::ZWxzZSBOb25lCgoKZGVmIGxpbXBpYXJfbWluaWF0dXJhcyhjYXJwZXRhLCBhcmNo
:::aXZvKToKICAgICIiIkJvcnJhIG1pbmlhdHVyYXMgc3VlbHRhcyBxdWUgRW1iZWRU
:::aHVtYm5haWwgZGVqYXJhIHNpbiBpbmNydXN0YXIuIiIiCiAgICBmb3IgZXh0IGlu
:::ICgnLndlYnAnLCAnLmpwZycsICcuanBlZycsICcucG5nJyk6CiAgICAgICAgdCA9
:::IGFyY2hpdm8ud2l0aF9zdWZmaXgoZXh0KQogICAgICAgIGlmIHQuZXhpc3RzKCk6
:::CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHQudW5saW5rKCkKICAg
:::ICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCgoK
:::ZGVmIF9taW5pYXR1cmFfYnl0ZXMoY2FycGV0YSwgYXJjaGl2byk6CiAgICAiIiJM
:::ZWUgbG9zIGJ5dGVzIGRlIGxhIG1pbmlhdHVyYSBxdWUgeXQtZGxwIGRlam8ganVu
:::dG8gYWwgYXJjaGl2byBmaW5hbC4iIiIKICAgIGlmIG5vdCBhcmNoaXZvOgogICAg
:::ICAgIHJldHVybiBOb25lCiAgICBmb3IgZXh0IGluICgnLmpwZycsICcuanBlZycs
:::ICcud2VicCcsICcucG5nJyk6CiAgICAgICAgdCA9IGFyY2hpdm8ud2l0aF9zdWZm
:::aXgoZXh0KQogICAgICAgIGlmIHQuZXhpc3RzKCk6CiAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgIHJldHVybiB0LnJlYWRfYnl0ZXMoKQogICAgICAgICAg
:::ICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKICAgIHJldHVy
:::biBOb25lCgoKZGVmIF9lc19qcGcoZGF0b3MpOgogICAgcmV0dXJuIGJvb2woZGF0
:::b3MpIGFuZCBkYXRvc1s6M10gPT0gYidceGZmXHhkOFx4ZmYnCgoKZGVmIF9hX2pw
:::ZyhkYXRvcyk6CiAgICAiIiJDb252aWVydGUgbG9zIGJ5dGVzIGRlIHVuYSBpbWFn
:::ZW4gKHdlYnAvcG5nLy4uLikgYSBKUEVHIGNvbiBGRm1wZWcuCgogICAgTG9zIHJl
:::cHJvZHVjdG9yZXMgYmFyYXRvcyAodGlwbyBzaGVpanUpIHN1ZWxlbiBsZWVyIHNv
:::bG8gSlBFRzogbGEKICAgIG1pbmlhdHVyYSBkZSBZb3VUdWJlIHZpZW5lIGVuIFdl
:::YlAgeSBFbWJlZFRodW1ibmFpbCBkZSB5dC1kbHAgbGEKICAgIGNvbnZpZXJ0ZSBh
:::IFBORyAoIlBORyBpcyBwcmVmZXJyZWQgc2luY2UgSlBFRyBpcyBsb3NzeSIpLCBh
:::c2kgcXVlCiAgICBhcXVpIG5vcyBhc2VndXJhbW9zIG5vc290cm9zIGRlIHF1ZSBh
:::Y2FiZSBlbiBKUEVHLiIiIgogICAgaWYgbm90IGRhdG9zIG9yIG5vdCBGRk1QRUc6
:::CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIGJhc2UgPSBQYXRoKHRlbXBmaWxlLmdl
:::dHRlbXBkaXIoKSkgLyAoJ211c2lrYWxhbl9jYXJhdHVsYV8lZCcgJSBvcy5nZXRw
:::aWQoKSkKICAgIG9yaWdlbiwgZGVzdGlubyA9IGJhc2Uud2l0aF9zdWZmaXgoJy5v
:::cmlnJyksIGJhc2Uud2l0aF9zdWZmaXgoJy5qcGcnKQogICAgdHJ5OgogICAgICAg
:::IG9yaWdlbi53cml0ZV9ieXRlcyhkYXRvcykKICAgICAgICByID0gc3VicHJvY2Vz
:::cy5ydW4oCiAgICAgICAgICAgIFtzdHIoRkZNUEVHKSwgJy15JywgJy1sb2dsZXZl
:::bCcsICdlcnJvcicsICctaScsIHN0cihvcmlnZW4pLAogICAgICAgICAgICAgJy1x
:::OnYnLCAnMicsIHN0cihkZXN0aW5vKV0sCiAgICAgICAgICAgIHN0ZG91dD1zdWJw
:::cm9jZXNzLkRFVk5VTEwsIHN0ZGVycj1zdWJwcm9jZXNzLkRFVk5VTEwpCiAgICAg
:::ICAgaWYgci5yZXR1cm5jb2RlID09IDAgYW5kIGRlc3Rpbm8uZXhpc3RzKCk6CiAg
:::ICAgICAgICAgIGpwZyA9IGRlc3Rpbm8ucmVhZF9ieXRlcygpCiAgICAgICAgICAg
:::IGlmIF9lc19qcGcoanBnKToKICAgICAgICAgICAgICAgIHJldHVybiBqcGcKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgZmluYWxseToKICAg
:::ICAgICBmb3IgZiBpbiAob3JpZ2VuLCBkZXN0aW5vKToKICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgZi51bmxpbmsoKQogICAgICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBOb25lCgoK
:::ZGVmIF93bV9waWN0dXJlKGpwZywgZGVzY3JpcGNpb249JycpOgogICAgIiIiRW1w
:::YXF1ZXRhIHVub3MgYnl0ZXMgSlBFRyBlbiBlbCBhdHJpYnV0byBXTS9QaWN0dXJl
:::IGRlbCBjb250ZW5lZG9yCiAgICBBU0YgKHRpcG8gMyA9IHBvcnRhZGEgZnJvbnRh
:::bCksIGNvbW8gaGFjaWEgZWwgc2NyaXB0IGFudGlndW8uIiIiCiAgICBkZWYgdTE2
:::KHMpOgogICAgICAgIHJldHVybiBzdHIocykuZW5jb2RlKCd1dGYtMTYtbGUnKSAr
:::IGInXHgwMFx4MDAnCgogICAgbWltZSA9IHUxNignaW1hZ2UvanBlZycpCiAgICBk
:::ZXNjID0gdTE2KGRlc2NyaXBjaW9uKQogICAgcmV0dXJuIChiJ1x4MDMnICsgbGVu
:::KG1pbWUpLnRvX2J5dGVzKDQsICdsaXR0bGUnKSArIG1pbWUKICAgICAgICAgICAg
:::KyBsZW4oZGVzYykudG9fYnl0ZXMoNCwgJ2xpdHRsZScpICsgZGVzYyArIGpwZykK
:::CgpkZWYgX21vb3ZfcHJpbWVybyhydXRhKToKICAgICIiIlRydWUgc2kgZWwgYXRv
:::bW8gJ21vb3YnIGVzdGEgQU5URVMgcXVlICdtZGF0JyBlbnRyZSBsYXMgY2FqYXMK
:::ICAgIHRvcC1sZXZlbCBkZWwgTVA0L000QSAoZWwgb3JkZW4gJ2Zhc3RzdGFydCcg
:::ZGUgaVR1bmVzKS4gU29sbyBsZWUKICAgIGxhIGNhYmVjZXJhICg0IE1CKSBjb24g
:::dW4gcGFzZSBkZSB0YW1hbm9zOiBubyBjYXJnYSBlbCBhcmNoaXZvLiIiIgogICAg
:::dHJ5OgogICAgICAgIHdpdGggb3BlbihydXRhLCAncmInKSBhcyBmaDoKICAgICAg
:::ICAgICAgY2FiID0gZmgucmVhZCg0IDw8IDIwKQogICAgZXhjZXB0IE9TRXJyb3I6
:::CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBwb3MsIGZpbiA9IDAsIGxlbihjYWIp
:::CiAgICB3aGlsZSBwb3MgKyA4IDw9IGZpbjoKICAgICAgICB0aXBvID0gY2FiW3Bv
:::cyArIDQ6cG9zICsgOF0KICAgICAgICBpZiB0aXBvIGluIChiJ21vb3YnLCBiJ21k
:::YXQnKToKICAgICAgICAgICAgcmV0dXJuIHRpcG8gPT0gYidtb292JwogICAgICAg
:::IHNpemUgPSBpbnQuZnJvbV9ieXRlcyhjYWJbcG9zOnBvcyArIDRdLCAnYmlnJykK
:::ICAgICAgICBpZiBzaXplID09IDE6ICAgICAgICAgICAgICAgICAgICAgICAjIGxh
:::cmdlc2l6ZSBkZSA2NCBiaXRzCiAgICAgICAgICAgIGlmIHBvcyArIDE2ID4gZmlu
:::OgogICAgICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgICAgIHNpemUg
:::PSBpbnQuZnJvbV9ieXRlcyhjYWJbcG9zICsgODpwb3MgKyAxNl0sICdiaWcnKQog
:::ICAgICAgICAgICBpZiBzaXplIDwgMTY6CiAgICAgICAgICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgICAgICBlbGlmIHNpemUgPCA4OiAgICAgICAgICAgICAgICAgICAg
:::ICAjIGNhamEgcm90YSBvIEVPRgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAg
:::ICAgICBwb3MgKz0gc2l6ZQogICAgcmV0dXJuIEZhbHNlCgoKZGVmIF9tb292X2Fs
:::X3ByaW5jaXBpbyhwKToKICAgICIiInYyLjg6IGRlamEgZWwgYXRvbW8gbW9vdiAo
:::cXVlIGxsZXZhIGxhcyBldGlxdWV0YXMpIGFsIFBSSU5DSVBJTwogICAgZGVsIC5t
:::NGEsIGNvbW8gaGFjZSBpVHVuZXMgKCdmYXN0c3RhcnQnKS4KCiAgICBGRm1wZWcg
:::ZXNjcmliZSBlbCBNNEEgY29uIG1vb3YgQUwgRklOQUwsIGRldHJhcyBkZSB0b2Rv
:::IGVsIGF1ZGlvCiAgICAobWRhdCkuIEVsIE1QMyBkZSByZWZlcmVuY2lhIHF1ZSBl
:::bCByZXByb2R1Y3RvciBkZWwgdXN1YXJpbyBzaSBsZWUKICAgIGxsZXZhIHN1IElE
:::M3YyIGFsIGluaWNpbyBkZWwgYXJjaGl2bywgeSBsb3MgcmVwcm9kdWN0b3JlcyBi
:::YXJhdG9zCiAgICBzdWVsZW4gYnVzY2FyIGxhcyBldGlxdWV0YXMgZXNjYW5lYW5k
:::byBzb2xvIGxhIGNhYmVjZXJhIGRlbAogICAgYXJjaGl2bzogcG9yIGVzbyBtb3N0
:::cmFiYW4gJ3Vua25vd24nIGF1bnF1ZSBlbCBNNEEgZXN0dXZpZXJhCiAgICBwZXJm
:::ZWN0YW1lbnRlIGV0aXF1ZXRhZG8gKGF0b21zIGlsc3QgZXN0YW5kYXIsIHZlcmlm
:::aWNhZG8gZW4KICAgIHYyLjcpLiBDb24gLW1vdmZsYWdzICtmYXN0c3RhcnQgZWwg
:::bW9vdiBlbnRlcm8gKHkgZGVudHJvCiAgICBtb292LnVkdGEubWV0YS5pbHN0IGNv
:::biB0aXR1bG8vYXJ0aXN0YS9hbGJ1bS9jb3ZyKSBwYXNhIGRlbGFudGUKICAgIGRl
:::bCBtZGF0IFNJTiByZWNvZGlmaWNhciBuYWRhICgtYyBjb3B5KS4gU2kgYWxnbyBm
:::YWxsYSBzZSBkZXZ1ZWx2ZQogICAgRmFsc2UgeSBlbCBhcmNoaXZvIHF1ZWRhIGNv
:::bW8gZXN0YWJhOiBlc3RvIG51bmNhIGRlYmUgcm9tcGVyIGxhCiAgICBkZXNjYXJn
:::YSBuaSBsYXMgZXRpcXVldGFzIHlhIGVzY3JpdGFzLiIiIgogICAgaWYgbm90IEZG
:::TVBFRyBvciBfbW9vdl9wcmltZXJvKHApOgogICAgICAgIHJldHVybiBGYWxzZQog
:::ICAgdG1wID0gcC53aXRoX25hbWUocC5zdGVtICsgJy5mYXN0c3RhcnQubTRhJykK
:::ICAgIHRyeToKICAgICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAg
:::IFtzdHIoRkZNUEVHKSwgJy15JywgJy1sb2dsZXZlbCcsICdlcnJvcicsICctaScs
:::IHN0cihwKSwKICAgICAgICAgICAgICctbWFwJywgJzAnLCAnLWMnLCAnY29weScs
:::ICctbW92ZmxhZ3MnLCAnK2Zhc3RzdGFydCcsCiAgICAgICAgICAgICBzdHIodG1w
:::KV0sCiAgICAgICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLkRFVk5VTEwsIHN0ZGVy
:::cj1zdWJwcm9jZXNzLkRFVk5VTEwpCiAgICAgICAgaWYgKHIucmV0dXJuY29kZSA9
:::PSAwIGFuZCB0bXAuZXhpc3RzKCkKICAgICAgICAgICAgICAgIGFuZCBfbW9vdl9w
:::cmltZXJvKHRtcCkKICAgICAgICAgICAgICAgIGFuZCB0bXAuc3RhdCgpLnN0X3Np
:::emUgKiAxMDAKICAgICAgICAgICAgICAgID49IHAuc3RhdCgpLnN0X3NpemUgKiA5
:::MCk6CiAgICAgICAgICAgIG9zLnJlcGxhY2UodG1wLCBwKQogICAgICAgICAgICBy
:::ZXR1cm4gVHJ1ZQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAg
:::ICBmaW5hbGx5OgogICAgICAgIHRyeToKICAgICAgICAgICAgdG1wLnVubGluaygp
:::CiAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgIHBhc3MKICAgIHJl
:::dHVybiBGYWxzZQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tIElEMyBkZW50cm8gZGVsIE00QQojIHYyLjE2OiBl
:::bCBTaGVuanUgWVAzIG11ZXN0cmEgYmllbiBsYXMgZXRpcXVldGFzIGRlIGxvcyBN
:::UDMgKElEM3YyLjQgKwojIFVURi0xNiBjb24gQk9NLCB2ZXJpZmljYWRvIGNvbiBl
:::bCBNUDMgZGUgcmVmZXJlbmNpYSBkZSBTbmFwdHViZSksIHBlcm8KIyBpZ25vcmEg
:::bG9zIGF0b21vcyBNUDQgZXN0YW5kYXIgZGVsIC5tNGEgKHByb2JhZG8gZW4gdjIu
:::NyBjb24gaWxzdAojIGNvcnJlY3RvcyB5IGVuIHYyLjggY29uIG1vb3YgYWwgcHJp
:::bmNpcGlvOiBzZWd1aWEgbW9zdHJhbmRvICd1bmtub3duJykuCiMgTGEgc29sdWNp
:::b24gcXVlIHBpZGUgZWwgdXN1YXJpbyBlcyBndWFyZGFyIGxvcyBkYXRvcyBkZWwg
:::TTRBIEVYQUNUTwojIGlndWFsIHF1ZSBlbiBlbCBNUDM6IGVsIG1pc21vIHRhZyBJ
:::RDMuIFVuIElEMyBjcnVkbyBhbnRlcyBkZSAnZnR5cCcgbm8KIyB2YWxlIChwcm9i
:::YWRvOiBlbCBmaXJtd2FyZSBleGlnZSBxdWUgZWwgYXJjaGl2byBFTVBJRUNFIGNv
:::biB1bmEgY2FqYQojIE1QNCB2YWxpZGEgeSBkYWJhICJlcnJvciIgc2luIHJlcHJv
:::ZHVjaXIgbmFkYSksIGFzaSBxdWUgZWwgdGFnIHZhCiMgREVOVFJPIGRlIHVuYSBj
:::YWphICdmcmVlJyBkZWxhbnRlIGRlbCBhcmNoaXZvOiBmcmVlKElEMykgLT4gZnR5
:::cCAtPgojIG1vb3YgLT4gbWRhdC4gTGEgY2FqYSAnZnJlZScgbGEgc2FsdGEgY3Vh
:::bHF1aWVyIHBhcnNlciBNUDQsIGVsIGFyY2hpdm8KIyBzaWd1ZSBzaWVuZG8gMTAw
:::JSBsZWdhbCwgeSBsb3MgYnl0ZXMgJ0lEMycgcXVlZGFuIGRlc2RlIGVsIG9mZnNl
:::dCA4LAojIHBvciBzaSBlbCBmaXJtd2FyZSBidXNjYSBlbCB0YWcgZXNjYW5lYW5k
:::byBsYSBjYWJlY2VyYSBjb21vIGhhY2UgY29uCiMgbG9zIE1QMy4gQWwgbW92ZXIg
:::Ynl0ZXMgYWwgcHJpbmNpcGlvIGhheSBxdWUgcmVhanVzdGFyIGxhcyB0YWJsYXMK
:::IyBzdGNvL2NvNjQgKG9mZnNldHMgYWJzb2x1dG9zIGRlIGxvcyBjaHVua3MgZGUg
:::YXVkaW8pIG8gZWwgYXVkaW8gZGVqYQojIGRlIGVuY29udHJhcnNlLgpfQ09OVEVO
:::RURPUkVTX01QNCA9IChiJ21vb3YnLCBiJ3RyYWsnLCBiJ21kaWEnLCBiJ21pbmYn
:::LCBiJ3N0YmwnKQoKCmRlZiBfcGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3MsIGJh
:::c2UsIGZpbiwgZGVsdGEpOgogICAgIiIiU3VtYSBgZGVsdGFgIGEgY2FkYSBvZmZz
:::ZXQgZGUgbGFzIHRhYmxhcyBzdGNvL2NvNjQgcXVlIGN1ZWxnYW4gZGVsCiAgICBy
:::YW5nbyBbYmFzZSwgZmluKSBkZSB1biBNUDQvTTRBIGVuIG1lbW9yaWEgKGJ5dGVh
:::cnJheSkuIERldnVlbHZlIGVsCiAgICBudW1lcm8gZGUgdGFibGFzIHBhcmNoZWFk
:::YXMuIFNvbG8gZW50cmEgZW4gbGFzIGNhamFzIGNvbnRlbmVkb3IKICAgIChtb292
:::L3RyYWsvbWRpYS9taW5mL3N0YmwpOiBudW5jYSB0b2NhIGVsIG1kYXQsIGRvbmRl
:::IGVsIGF1ZGlvIGNydWRvCiAgICBwb2RyaWEgJ3BhcmVjZXInIHVuYSBjYWphIHBv
:::ciBjYXN1YWxpZGFkLiIiIgogICAgbiwgcG9zID0gMCwgYmFzZQogICAgd2hpbGUg
:::cG9zICsgOCA8PSBmaW46CiAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5dGVzKGRh
:::dG9zW3Bvczpwb3MgKyA0XSwgJ2JpZycpCiAgICAgICAgdGlwbyA9IGJ5dGVzKGRh
:::dG9zW3BvcyArIDQ6cG9zICsgOF0pCiAgICAgICAgaWYgc2l6ZSA9PSAxOiAgICAg
:::ICAgICAgICAgICAgICAgICAgIyBsYXJnZXNpemUgZGUgNjQgYml0cwogICAgICAg
:::ICAgICBpZiBwb3MgKyAxNiA+IGZpbjoKICAgICAgICAgICAgICAgIHJldHVybiBu
:::CiAgICAgICAgICAgIHNpemUgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3MgKyA4
:::OnBvcyArIDE2XSwgJ2JpZycpCiAgICAgICAgICAgIGlmIHNpemUgPCAxNjoKICAg
:::ICAgICAgICAgICAgIHJldHVybiBuCiAgICAgICAgZWxpZiBzaXplIDwgODogICAg
:::ICAgICAgICAgICAgICAgICAgIyBjYWphIHJvdGEgbyBFT0YKICAgICAgICAgICAg
:::cmV0dXJuIG4KICAgICAgICBpZiB0aXBvIGluIF9DT05URU5FRE9SRVNfTVA0Ogog
:::ICAgICAgICAgICBuICs9IF9wYXJjaGVhcl9vZmZzZXRzX21wNChkYXRvcywgcG9z
:::ICsgOCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgbWlu
:::KHBvcyArIHNpemUsIGZpbiksIGRlbHRhKQogICAgICAgIGVsaWYgdGlwbyA9PSBi
:::J3N0Y28nOgogICAgICAgICAgICBjb3VudCA9IGludC5mcm9tX2J5dGVzKGRhdG9z
:::W3BvcyArIDEyOnBvcyArIDE2XSwgJ2JpZycpCiAgICAgICAgICAgIHAyID0gcG9z
:::ICsgMTYKICAgICAgICAgICAgaWYgY291bnQgYW5kIHBvcyArIDE2ICsgY291bnQg
:::KiA0IDw9IGZpbjoKICAgICAgICAgICAgICAgIGZvciBfIGluIHJhbmdlKGNvdW50
:::KToKICAgICAgICAgICAgICAgICAgICBvZmYgPSBpbnQuZnJvbV9ieXRlcyhkYXRv
:::c1twMjpwMiArIDRdLCAnYmlnJykgKyBkZWx0YQogICAgICAgICAgICAgICAgICAg
:::IGRhdG9zW3AyOnAyICsgNF0gPSBvZmYudG9fYnl0ZXMoNCwgJ2JpZycpCiAgICAg
:::ICAgICAgICAgICAgICAgcDIgKz0gNAogICAgICAgICAgICAgICAgbiArPSAxCiAg
:::ICAgICAgZWxpZiB0aXBvID09IGInY282NCc6CiAgICAgICAgICAgIGNvdW50ID0g
:::aW50LmZyb21fYnl0ZXMoZGF0b3NbcG9zICsgMTI6cG9zICsgMTZdLCAnYmlnJykK
:::ICAgICAgICAgICAgcDIgPSBwb3MgKyAxNgogICAgICAgICAgICBpZiBjb3VudCBh
:::bmQgcG9zICsgMTYgKyBjb3VudCAqIDggPD0gZmluOgogICAgICAgICAgICAgICAg
:::Zm9yIF8gaW4gcmFuZ2UoY291bnQpOgogICAgICAgICAgICAgICAgICAgIG9mZiA9
:::IGludC5mcm9tX2J5dGVzKGRhdG9zW3AyOnAyICsgOF0sICdiaWcnKSArIGRlbHRh
:::CiAgICAgICAgICAgICAgICAgICAgZGF0b3NbcDI6cDIgKyA4XSA9IG9mZi50b19i
:::eXRlcyg4LCAnYmlnJykKICAgICAgICAgICAgICAgICAgICBwMiArPSA4CiAgICAg
:::ICAgICAgICAgICBuICs9IDEKICAgICAgICBwb3MgKz0gc2l6ZQogICAgcmV0dXJu
:::IG4KCgpkZWYgX3ZhbGlkYV9tNGEocnV0YSk6CiAgICAiIiJUcnVlIHNpIGBydXRh
:::YCBzaWd1ZSBzaWVuZG8gdW4gTTRBIGxlZ2libGUgZGVzcHVlcyBkZSB0b2Nhcmxv
:::OgogICAgbXV0YWdlbiBkZWJlIGFicmlybG8gKGZ0eXAvbW9vdiBpbnRhY3Rvcykg
:::eSBGRm1wZWcgZGVtdXhlYXIgZWwgYXVkaW8KICAgIGVudGVybyBjb24gLWMgY29w
:::eSAocHJ1ZWJhIHF1ZSBsb3Mgb2Zmc2V0cyBzdGNvL2NvNjQgYXB1bnRhbiBiaWVu
:::KS4KICAgIE51bmNhIGxldmFudGEuIiIiCiAgICB0cnk6CiAgICAgICAgZnJvbSBt
:::dXRhZ2VuLm1wNCBpbXBvcnQgTVA0CiAgICAgICAgTVA0KHN0cihydXRhKSkKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiBG
:::Rk1QRUc6CiAgICAgICAgdHJ5OgogICAgICAgICAgICByID0gc3VicHJvY2Vzcy5y
:::dW4oCiAgICAgICAgICAgICAgICBbc3RyKEZGTVBFRyksICctdicsICdlcnJvcics
:::ICctaScsIHN0cihydXRhKSwgJy1tYXAnLAogICAgICAgICAgICAgICAgICcwOmEn
:::LCAnLWMnLCAnY29weScsICctZicsICdudWxsJywgJy0nXSwKICAgICAgICAgICAg
:::ICAgIHN0ZG91dD1zdWJwcm9jZXNzLkRFVk5VTEwsIHN0ZGVycj1zdWJwcm9jZXNz
:::LkRFVk5VTEwsCiAgICAgICAgICAgICAgICB0aW1lb3V0PTEyMCkKICAgICAgICAg
:::ICAgaWYgci5yZXR1cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICByZXR1
:::cm4gRmFsc2UKICAgIHJldHVybiBUcnVlCgoKZGVmIF9xdWl0YXJfZnJlZV9pZDMo
:::cCk6CiAgICAiIiJ2Mi4xNjogc2kgZWwgLm00YSBlbXBpZXphIGNvbiBOVUVTVFJB
:::IGNhamEgJ2ZyZWUnIHF1ZSBlbnZ1ZWx2ZSBlbAogICAgSUQzIChtYXJjYTogcGF5
:::bG9hZCBhcnJhbmNhbmRvIGNvbiBsb3MgYnl0ZXMgJ0lEMycpLCBsYSBxdWl0YSB5
:::IHJlc3RhCiAgICBzdSB0YW1hbm8gYSBsYXMgdGFibGFzIHN0Y28vY282NC4gQXNp
:::IHJlZXRpcXVldGFyIHVuIGFyY2hpdm8gbm8KICAgIGFjdW11bGEgY2FqYXMuIERl
:::dnVlbHZlIFRydWUgc2kgc2UgcXVpdG8gYWxnbzsgc2kgY3VhbHF1aWVyIHBhc28K
:::ICAgIGZhbGxhIGRlamEgZWwgYXJjaGl2byB0YWwgY3VhbCAoY29uIHN1IElEMyB2
:::aWVqbywgcXVlIHNpZ3VlIHNpZW5kbwogICAgdmFsaWRvKS4iIiIKICAgIHRyeToK
:::ICAgICAgICBkYXRvcyA9IGJ5dGVhcnJheShwLnJlYWRfYnl0ZXMoKSkKICAgICAg
:::ICBpZiBsZW4oZGF0b3MpIDwgMjQ6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQog
:::ICAgICAgIGlmIGJ5dGVzKGRhdG9zWzQ6OF0pICE9IGInZnJlZScgb3IgYnl0ZXMo
:::ZGF0b3NbODoxMV0pICE9IGInSUQzJzoKICAgICAgICAgICAgcmV0dXJuIEZhbHNl
:::CiAgICAgICAgdGFtID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbOjRdLCAnYmlnJykK
:::ICAgICAgICBpZiB0YW0gPCAxOCBvciB0YW0gPiBsZW4oZGF0b3MpIC0gODoKICAg
:::ICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgcmVzdG8gPSBieXRlYXJyYXko
:::ZGF0b3NbdGFtOl0pCiAgICAgICAgX3BhcmNoZWFyX29mZnNldHNfbXA0KHJlc3Rv
:::LCAwLCBsZW4ocmVzdG8pLCAtdGFtKQogICAgICAgIHRtcCA9IHAud2l0aF9uYW1l
:::KHAuc3RlbSArICcuc2luaWQzLm00YScpCiAgICAgICAgdG1wLndyaXRlX2J5dGVz
:::KGJ5dGVzKHJlc3RvKSkKICAgICAgICBpZiBfdmFsaWRhX200YSh0bXApOgogICAg
:::ICAgICAgICBvcy5yZXBsYWNlKHRtcCwgcCkKICAgICAgICAgICAgcmV0dXJuIFRy
:::dWUKICAgICAgICB0cnk6CiAgICAgICAgICAgIHRtcC51bmxpbmsoKQogICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICBwYXNzCiAgICAgICAgcmV0dXJu
:::IEZhbHNlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxz
:::ZQoKCmRlZiBfaWQzX2J5dGVzX2NvbW9fbXAzKHRpdHVsbywgYXJ0aXN0YSwgYWxi
:::dW0sIGZlY2hhLCBkdXIsIHVybCwgcG9ydGFkYSk6CiAgICAiIiJ2Mi4xNjogc2Vy
:::aWFsaXphIHVuIHRhZyBJRDN2Mi40IElERU5USUNPIGFsIHF1ZSBsbGV2YW4gbG9z
:::IE1QMwogICAgKG1pc21vcyBmcmFtZXMgVElUMi9UUEUxL1RQRTIvVEFMQi9URFJD
:::L1RMRU4vQ09NTS9BUElDLCBlbmNvZGluZz0xCiAgICBVVEYtMTYgY29uIEJPTSwg
:::QVBJQyBjb24gbWltZSAnaW1hZ2UvanBnJywgdGlwbyAzID0gQ09WRVJfRlJPTlQg
:::eQogICAgZGVzYyAnYXR0YWNoZWQgcGljdHVyZScsIEpQRUcgcmVhbCkgeSBkZXZ1
:::ZWx2ZSBTT0xPIHN1cyBieXRlcwogICAgZXhhY3RvcyAoY2FiZWNlcmEgZGUgMTAg
:::KyBwYXlsb2FkKSwgbGlzdG9zIHBhcmEgaW5jcnVzdGFyIGVuIGVsCiAgICAubTRh
:::LiBTaW4gZGF0b3Mgc3VmaWNpZW50ZXMgZGV2dWVsdmUgTm9uZS4iIiIKICAgIGZy
:::b20gbXV0YWdlbi5pZDMgaW1wb3J0IChBUElDLCBDT01NLCBJRDMsIFRBTEIsIFRE
:::UkMsIFRJVDIsIFRMRU4sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgVFBF
:::MSwgVFBFMikKICAgIHRyeToKICAgICAgICB0YWdzID0gSUQzKCkKICAgICAgICBp
:::ZiB0aXR1bG86CiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUSVQyJywgW1RJVDIo
:::ZW5jb2Rpbmc9MSwgdGV4dD1bdGl0dWxvXSldKQogICAgICAgIGlmIGFydGlzdGE6
:::CiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUxJywgW1RQRTEoZW5jb2Rpbmc9
:::MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQ
:::RTInLCBbVFBFMihlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAg
:::IGlmIGFsYnVtOgogICAgICAgICAgICB0YWdzLnNldGFsbCgnVEFMQicsIFtUQUxC
:::KGVuY29kaW5nPTEsIHRleHQ9W2FsYnVtXSldKQogICAgICAgIGlmIGZlY2hhOgog
:::ICAgICAgICAgICB0YWdzLnNldGFsbCgnVERSQycsIFtURFJDKGVuY29kaW5nPTEs
:::IHRleHQ9W2ZlY2hhXSldKQogICAgICAgIGlmIGR1cjoKICAgICAgICAgICAgdHJ5
:::OgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RMRU4nLCBbVExFTihlbmNv
:::ZGluZz0wLCB0ZXh0PVsKICAgICAgICAgICAgICAgICAgICBzdHIoaW50KGZsb2F0
:::KGR1cikgKiAxMDAwKSldKV0pCiAgICAgICAgICAgIGV4Y2VwdCAoVHlwZUVycm9y
:::LCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICBpZiB1
:::cmw6CiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdDT01NJywgW0NPTU0oZW5jb2Rp
:::bmc9MSwgbGFuZz0nZW5nJywgZGVzYz0nJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICB0ZXh0PVt1cmxdKV0pCiAgICAgICAgZGF0b3MgPSBw
:::b3J0YWRhCiAgICAgICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9zKToK
:::ICAgICAgICAgICAgZGF0b3MgPSBfYV9qcGcoZGF0b3MpCiAgICAgICAgaWYgZGF0
:::b3M6CiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMoZW5jb2Rp
:::bmc9MSwgbWltZT0naW1hZ2UvanBnJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB0eXBlPTMsIGRlc2M9J2F0dGFjaGVkIHBpY3R1cmUnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRhdGE9ZGF0b3Mp
:::XSkKICAgICAgICBpZiBub3QgbGlzdCh0YWdzLmtleXMoKSk6CiAgICAgICAgICAg
:::IHJldHVybiBOb25lCiAgICAgICAgdG1wID0gUGF0aCh0ZW1wZmlsZS5nZXR0ZW1w
:::ZGlyKCkpIC8gKAogICAgICAgICAgICAnbXVzaWthbGFuX2lkM18lZC5tcDMnICUg
:::b3MuZ2V0cGlkKCkpCiAgICAgICAgdHJ5OgogICAgICAgICAgICB0YWdzLnNhdmUo
:::c3RyKHRtcCksIHYxPTAsIHYyX3ZlcnNpb249NCkKICAgICAgICAgICAgZGF0YSA9
:::IHRtcC5yZWFkX2J5dGVzKCkKICAgICAgICAgICAgaWYgZGF0YVs6M10gIT0gYidJ
:::RDMnOgogICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgYiA9
:::IGRhdGFbNjoxMF0gICAgICAgICAgIyB0YW1hbm8gc3luY3NhZmUgKDcgYml0cyBw
:::b3IgYnl0ZSkKICAgICAgICAgICAgdGFtID0gKCgoYlswXSAmIDB4N0YpIDw8IDIx
:::KSB8ICgoYlsxXSAmIDB4N0YpIDw8IDE0KQogICAgICAgICAgICAgICAgICAgfCAo
:::KGJbMl0gJiAweDdGKSA8PCA3KSB8IChiWzNdICYgMHg3RikpCiAgICAgICAgICAg
:::IGlmIHRhbSA8PSAwIG9yIDEwICsgdGFtID4gbGVuKGRhdGEpOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgcmV0dXJuIGRhdGFbOjEwICsg
:::dGFtXQogICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgIHRtcC51bmxpbmsoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoK
:::ICAgICAgICAgICAgICAgIHBhc3MKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgcmV0dXJuIE5vbmUKCgpkZWYgX2FudGVwb25lcl9pZDNfbTRhKHAsIGJsb3F1
:::ZSk6CiAgICAiIiJ2Mi4xNjogYW50ZXBvbmUgYWwgLm00YSBsYSBjYWphICdmcmVl
:::JyBjb24gZWwgSUQzIGRlbnRybywKICAgIHJlYWp1c3RhbmRvIGFudGVzIGxhcyB0
:::YWJsYXMgc3Rjby9jbzY0ICgrdGFtYW5vIGRlIGxhIGNhamEpLiBFbAogICAgcmVz
:::dWx0YWRvIHNlIHZhbGlkYSAobXV0YWdlbiArIGRlbXV4IGRlIEZGbXBlZykgQU5U
:::RVMgZGUgcmVlbXBsYXphcgogICAgZWwgYXJjaGl2bzogc2kgYWxnbyBmYWxsYSwg
:::ZWwgLm00YSBxdWVkYSBjb21vIGVzdGFiYSAoY29uIHN1cwogICAgYXRvbW9zIGls
:::c3QpIHkgbnVuY2Egc2Ugcm9tcGUgbGEgZGVzY2FyZ2EuIFRydWUgc2kgc2UgZXNj
:::cmliaW8uIiIiCiAgICBpZiBub3QgYmxvcXVlOgogICAgICAgIHJldHVybiBGYWxz
:::ZQogICAgdHJ5OgogICAgICAgIGNhamEgPSAobGVuKGJsb3F1ZSkgKyA4KS50b19i
:::eXRlcyg0LCAnYmlnJykgKyBiJ2ZyZWUnICsgYmxvcXVlCiAgICAgICAgZGF0b3Mg
:::PSBieXRlYXJyYXkocC5yZWFkX2J5dGVzKCkpCiAgICAgICAgaWYgbGVuKGRhdG9z
:::KSA8IDMyIG9yIGJ5dGVzKGRhdG9zWzQ6OF0pICE9IGInZnR5cCc6CiAgICAgICAg
:::ICAgIHJldHVybiBGYWxzZQogICAgICAgIGlmIF9wYXJjaGVhcl9vZmZzZXRzX21w
:::NChkYXRvcywgMCwgbGVuKGRhdG9zKSwgbGVuKGNhamEpKSA8PSAwOgogICAgICAg
:::ICAgICByZXR1cm4gRmFsc2UKICAgICAgICB0bXAgPSBwLndpdGhfbmFtZShwLnN0
:::ZW0gKyAnLmNvbmlkMy5tNGEnKQogICAgICAgIHRyeToKICAgICAgICAgICAgdG1w
:::LndyaXRlX2J5dGVzKGJ5dGVzKGNhamEpICsgYnl0ZXMoZGF0b3MpKQogICAgICAg
:::ICAgICBpZiBfdmFsaWRhX200YSh0bXApOgogICAgICAgICAgICAgICAgb3MucmVw
:::bGFjZSh0bXAsIHApCiAgICAgICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAg
:::IGZpbmFsbHk6CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRtcC51
:::bmxpbmsoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAg
:::ICAgIHBhc3MKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgcmV0dXJuIEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGV0
:::aXF1ZXRhcwpkZWYgX2FydGlzdGFfbGltcGlvKGluZm8pOgogICAgIiIiTm9tYnJl
:::IGRlbCBhcnRpc3RhIGxlZ2libGUgcGFyYSByZXByb2R1Y3RvcmVzLgoKICAgIExv
:::cyBjYW5hbGVzIGF1dG9tYXRpY29zIGRlIG11c2ljYSBkZSBZb3VUdWJlIHNlIGxs
:::YW1hbiAnWCAtIFRvcGljJzsKICAgIGVzZSBzdWZpam8gc29icmEgY3VhbmRvIHNl
:::IHZlIGVuIGxhIHBhbnRhbGxhIGRlIHVuIHJlcHJvZHVjdG9yLiIiIgogICAgYSA9
:::IChpbmZvLmdldCgnYXJ0aXN0Jykgb3IgaW5mby5nZXQoJ2NyZWF0b3InKQogICAg
:::ICAgICBvciBpbmZvLmdldCgndXBsb2FkZXInKSBvciBpbmZvLmdldCgnY2hhbm5l
:::bCcpIG9yICcnKQogICAgYSA9IHN0cihhKS5zdHJpcCgpCiAgICBhID0gcmUuc3Vi
:::KHInXHMqLVxzKlRvcGljXHMqJCcsICcnLCBhLCBmbGFncz1yZS5JKS5zdHJpcCgp
:::CiAgICByZXR1cm4gYQoKCmRlZiBfYWxidW1fZGUoaW5mbyk6CiAgICAiIiJBbGJ1
:::bSBwYXJhIGVsIGFyY2hpdm8gZmluYWwuCgogICAgeXQtZGxwIHNvbG8gZXNjcmli
:::ZSBhbGJ1bSBzaSBlbCBwcm9waW8gdmlkZW8gbG8gdHJhZSAoY2FzaSBudW5jYSk6
:::CiAgICBwb3IgZXNvIGxvcyByZXByb2R1Y3RvcmVzIG1vc3RyYWJhbiAnYWxidW0g
:::ZGVzY29ub2NpZG8nLiBPcmRlbiBkZQogICAgcHJlZmVyZW5jaWE6IGFsYnVtIHJl
:::YWwgLT4gbm9tYnJlIGRlIGxhIHBsYXlsaXN0IC0+IGFydGlzdGEuIiIiCiAgICBm
:::b3IgY2xhdmUgaW4gKCdhbGJ1bScsICdwbGF5bGlzdF90aXRsZScpOgogICAgICAg
:::IHYgPSBzdHIoaW5mby5nZXQoY2xhdmUpIG9yICcnKS5zdHJpcCgpCiAgICAgICAg
:::aWYgdjoKICAgICAgICAgICAgcmV0dXJuIHYKICAgIHJldHVybiBfYXJ0aXN0YV9s
:::aW1waW8oaW5mbykgb3IgJ1lvdVR1YmUnCgoKZGVmIGFwbGljYXJfdGFncyhpbmZv
:::LCBhcmNoaXZvLCBsb2c9Tm9uZSwgY2FyYXR1bGE9Tm9uZSk6CiAgICAiIiJFc2Ny
:::aWJlIGNvbiBtdXRhZ2VuIGxhcyBldGlxdWV0YXMgZGVsIGFyY2hpdm8gZmluYWwu
:::CgogICAgR2FyYW50aXphIHF1ZSBUT0RPUyBsb3MgcmVwcm9kdWN0b3JlcyBtdWVz
:::dHJlbiBhcnRpc3RhIHkgYWxidW0sCiAgICBhdW5xdWUgRkZtcGVnTWV0YWRhdGEg
:::ZGUgeXQtZGxwIG5vIGxvcyBoYXlhIGVzY3JpdG8uIENhZGEgZm9ybWF0bwogICAg
:::Y29uIFNVIGZvcm1hIGVzdGFuZGFyOgogICAgICDCtyBNUDM6IElEM3YyLjQgY29u
:::IHRleHRvcyBVVEYtMTYgKGVuY29kaW5nPTEpIHkgQVBJQyhtaW1lCiAgICAgICAg
:::J2ltYWdlL2pwZycsIHRpcG8gMywgZGVzYyAnYXR0YWNoZWQgcGljdHVyZScpLCBj
:::YWxjYWRvIGRlbAogICAgICAgIE1QMyBkZSByZWZlcmVuY2lhIHF1ZSBlbCByZXBy
:::b2R1Y3RvciBkZWwgdXN1YXJpbyBtdWVzdHJhCiAgICAgICAgYmllbi4gRWwgcGFz
:::ZSBhbnRpZ3VvIHVzYWJhIGVuY29kaW5nPTMgKFVURi04KSBkZW50cm8gZGUgdW4K
:::ICAgICAgICB0YWcgdjIuMzogZnVlcmEgZGUgZXNwZWNpZmljYWNpb24sIHkgbG9z
:::IHJlcHJvZHVjdG9yZXMKICAgICAgICBiYXJhdG9zIGRlc2NhcnRhYmFuIGxhIGV0
:::aXF1ZXRhIEVOVEVSQSAobmkgYXJ0aXN0YSwgbmkKICAgICAgICBhbGJ1bSwgbmkg
:::cG9ydGFkYSkuCiAgICAgIMK3IE00QTogYXRvbW9zIE1QNCBlc3RhbmRhciAowqlu
:::YW0vwqlBUlQvYUFSVC/CqWFsYi/CqWRheS/CqWNtdCkgeQogICAgICAgIGNvdnIg
:::ZW4gSlBFRywgY29tbyBpVHVuZXM7IGFkZW1hcyAodjIuOCkgZWwgYXRvbW8gbW9v
:::diBxdWVkYQogICAgICAgIEFMIFBSSU5DSVBJTyBkZWwgYXJjaGl2byAoZmFzdHN0
:::YXJ0KTogZmZtcGVnIGxvIGVzY3JpYmUgYWwKICAgICAgICBmaW5hbCB5IGxvcyBy
:::ZXByb2R1Y3RvcmVzIGJhcmF0b3Mgc29sbyBlc2NhbmVhbiBsYSBjYWJlY2VyYSwK
:::ICAgICAgICBwb3IgZXNvIG1vc3RyYWJhbiAndW5rbm93bicgYXVucXVlIGxhcyBl
:::dGlxdWV0YXMgZXN0dXZpZXJhbi4KICAgICAgICBZIGRlc2RlIGxhIHYyLjE2IFRB
:::TUJJRU4gZWwgbWlzbW8gdGFnIElEM3YyLjQgcXVlIGxsZXZhbiBsb3MKICAgICAg
:::ICBNUDMgKHRleHRvcyBVVEYtMTYgY29uIEJPTSArIEFQSUMgSlBFRykgZGVudHJv
:::IGRlIHVuYSBjYWphCiAgICAgICAgJ2ZyZWUnIGRlbGFudGUgZGUgdG9kbyAoZnJl
:::ZSAtPiBmdHlwIC0+IG1vb3YgLT4gbWRhdCksIGNvbiBsb3MKICAgICAgICBvZmZz
:::ZXRzIHN0Y28vY282NCByZWFqdXN0YWRvczogZWwgU2hlbmp1IGlnbm9yYSBsb3Mg
:::YXRvbW9zIE1QNAogICAgICAgIHBlcm8gbGVlIGVsIElEMyBjb21vIGVuIGxvcyBN
:::UDMgcXVlIHNpIG11ZXN0cmEuIExhIGNhamEgc2UKICAgICAgICB2YWxpZGEgKG11
:::dGFnZW4gKyBkZW11eCBkZSBGRm1wZWcpIGFudGVzIGRlIHJlZW1wbGF6YXI7IHNp
:::CiAgICAgICAgYWxnbyBmYWxsYSBlbCBhcmNoaXZvIHF1ZWRhIHNvbG8gY29uIGxv
:::cyBhdG9tb3MgaWxzdC4KICAgICAgwrcgV0FWOiBJRDMgZGVudHJvIGRlbCBSSUZG
:::IChtdXRhZ2VuLndhdmUpLCBpZ3VhbCBxdWUgZWwgTVAzLAogICAgICAgIG1hcyBB
:::UElDIGNvbiBsYSBjYXJhdHVsYSAobnVldm8gZW4gdjIuNykuCiAgICAgIMK3IEZM
:::QUM6IFZvcmJpcyBjb21tZW50cyArIFBpY3R1cmUgZW4gSlBFRy4KICAgICAgwrcg
:::V01BOiBBU0YgVGl0bGUvQXV0aG9yL1dNL0FsYnVtVGl0bGUvV00vQXV0aG9yVVJM
:::ICsgV00vUGljdHVyZS4KICAgICAgwrcgbGEgY2FyYXR1bGEgU0lFTVBSRSBhY2Fi
:::YSBlbiBKUEVHIHkgc2UgZXNjcmliZSBBUVVJIGNvbgogICAgICAgIG11dGFnZW46
:::IGRlc2RlIHYyLjcgRW1iZWRUaHVtYm5haWwgeWEgbm8gdG9jYSBsYSBjYXJhdHVs
:::YQogICAgICAgIChzdSBtZXRvZG8gY2FtYmlhIGVudHJlIHZlcnNpb25lcyBkZSB5
:::dC1kbHAgeSBhbGd1bmEKICAgICAgICBjb252ZXJzaW9uIHN1eWEgZGVqYWJhIFBO
:::Ry9XZWJQIHF1ZSBsb3MgcmVwcm9kdWN0b3JlcwogICAgICAgIGJhcmF0b3Mgbm8g
:::bGVlbik7CiAgICAgIMK3IGVsIGNvbWVudGFyaW8gZ3VhcmRhIGxhIFVSTCBkZWwg
:::dmlkZW8gKGNvbW8gZWwgc2NyaXB0IGFudGlndW8pLgogICAgYGNhcmF0dWxhYCBz
:::b24gbG9zIGJ5dGVzIGRlIGxhIG1pbmlhdHVyYSBkZXNjYXJnYWRhIChvcGNpb25h
:::bCkuIiIiCiAgICB0cnk6CiAgICAgICAgcCA9IFBhdGgoYXJjaGl2bykKICAgICAg
:::ICBpZiBub3QgcC5leGlzdHMoKToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::YXJ0aXN0YSA9IF9hcnRpc3RhX2xpbXBpbyhpbmZvKQogICAgICAgIGFsYnVtID0g
:::X2FsYnVtX2RlKGluZm8pCiAgICAgICAgdGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0
:::cmFjaycpIG9yIGluZm8uZ2V0KCd0aXRsZScpIG9yICcnKS5zdHJpcCgpCiAgICAg
:::ICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3JlbGVhc2VfeWVhcicpIG9yICcnKQog
:::ICAgICAgIGlmIG5vdCBmZWNoYToKICAgICAgICAgICAgZmVjaGEgPSBzdHIoaW5m
:::by5nZXQoJ3VwbG9hZF9kYXRlJykgb3IgJycpCiAgICAgICAgICAgIGlmIGxlbihm
:::ZWNoYSkgPT0gOCBhbmQgZmVjaGEuaXNkaWdpdCgpOgogICAgICAgICAgICAgICAg
:::ZmVjaGEgPSBmZWNoYVs6NF0KICAgICAgICB1cmwgPSBzdHIoaW5mby5nZXQoJ3dl
:::YnBhZ2VfdXJsJykgb3IgJycpLnN0cmlwKCkKICAgICAgICBpZiBjYXJhdHVsYSBh
:::bmQgbm90IF9lc19qcGcoY2FyYXR1bGEpOgogICAgICAgICAgICBjYXJhdHVsYSA9
:::IF9hX2pwZyhjYXJhdHVsYSkKICAgICAgICBleHQgPSBwLnN1ZmZpeC5sb3dlcigp
:::CiAgICAgICAgaWYgZXh0ID09ICcubTRhJzoKICAgICAgICAgICAgIyB2Mi4xNjog
:::c2kgZWwgYXJjaGl2byB5YSBsbGV2YSBsYSBjYWphIGZyZWUoSUQzKSBkZSB1bmEK
:::ICAgICAgICAgICAgIyBldGlxdWV0YWRhIGFudGVyaW9yLCBzZSBxdWl0YSBwcmlt
:::ZXJvIChyZXN0YXVyYW5kbyBvZmZzZXRzKQogICAgICAgICAgICAjIHBhcmEgbm8g
:::YWN1bXVsYXIgY2FqYXMgYWwgcmVldGlxdWV0YXIuCiAgICAgICAgICAgIF9xdWl0
:::YXJfZnJlZV9pZDMocCkKICAgICAgICAgICAgIyB2Mi44OiBBTlRFUyBkZSBldGlx
:::dWV0YXIsIG1vb3YgKHRpdHVsby9hcnRpc3RhL2FsYnVtL2NvdnIpCiAgICAgICAg
:::ICAgICMgYWwgcHJpbmNpcGlvIGRlbCBhcmNoaXZvOyBtdXRhZ2VuIGNvbnNlcnZh
:::IGVzZSBvcmRlbi4KICAgICAgICAgICAgaWYgX21vb3ZfYWxfcHJpbmNpcGlvKHAp
:::IGFuZCBsb2c6CiAgICAgICAgICAgICAgICBsb2coJ000QSByZW9yZGVuYWRvOiBl
:::dGlxdWV0YXMgYWwgaW5pY2lvIChmYXN0c3RhcnQsICcKICAgICAgICAgICAgICAg
:::ICAgICAnY29tbyBpVHVuZXMpJywgJ2dyaXMnKQogICAgICAgICAgICBmcm9tIG11
:::dGFnZW4ubXA0IGltcG9ydCBNUDQsIE1QNENvdmVyCiAgICAgICAgICAgIG0gPSBN
:::UDQoc3RyKHApKQogICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAg
:::ICBtWydceGE5bmFtJ10gPSBbdGl0dWxvXQogICAgICAgICAgICBpZiBhcnRpc3Rh
:::OgogICAgICAgICAgICAgICAgbVsnXHhhOUFSVCddID0gW2FydGlzdGFdCiAgICAg
:::ICAgICAgICAgICBtWydhQVJUJ10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgaWYg
:::YWxidW06CiAgICAgICAgICAgICAgICBtWydceGE5YWxiJ10gPSBbYWxidW1dCiAg
:::ICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgbVsnXHhhOWRheSdd
:::ID0gW2ZlY2hhXQogICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICBt
:::WydceGE5Y210J10gPSBbdXJsXQogICAgICAgICAgICAjIC0tIGNhcmF0dWxhOiBk
:::ZXNkZSB2Mi43IGxhIGVzY3JpYmUgU0lFTVBSRSBlc3RlIHBhc2UgY29uCiAgICAg
:::ICAgICAgICMgICAgbXV0YWdlbiAoRW1iZWRUaHVtYm5haWwgeWEgbm8gcGFydGlj
:::aXBhKS4gQXRvbW8KICAgICAgICAgICAgIyAgICBlc3RhbmRhciAnY292cicgKHNp
:::biBlbCBwcmVmaWpvIChjKSk7IGVuIG11dGFnZW4KICAgICAgICAgICAgIyAgICBt
:::b2Rlcm5vIGVzY3JpYmlyICdceGE5Y292cicgbGFuemEgVHlwZUVycm9yLgogICAg
:::ICAgICAgICB2aWVqYXMgPSBtLmdldCgnY292cicpIG9yIG0uZ2V0KCdceGE5Y292
:::cicpIG9yIFtdCiAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBOb25lCiAgICAg
:::ICAgICAgIGlmIG5vdCB2aWVqYXM6CiAgICAgICAgICAgICAgICBpZiBjYXJhdHVs
:::YToKICAgICAgICAgICAgICAgICAgICBtWydjb3ZyJ10gPSBbTVA0Q292ZXIoY2Fy
:::YXR1bGEsIE1QNENvdmVyLkZPUk1BVF9KUEVHKV0KICAgICAgICAgICAgICAgICAg
:::ICBwb3J0YWRhX2ZpbmFsID0gY2FyYXR1bGEKICAgICAgICAgICAgZWxpZiBhbGwo
:::Yy5pbWFnZWZvcm1hdCAhPSBNUDRDb3Zlci5GT1JNQVRfSlBFRwogICAgICAgICAg
:::ICAgICAgICAgICBmb3IgYyBpbiB2aWVqYXMpOgogICAgICAgICAgICAgICAgbnVl
:::dmEgPSBfYV9qcGcoYnl0ZXModmllamFzWzBdKSkgb3IgY2FyYXR1bGEKICAgICAg
:::ICAgICAgICAgIGlmIG51ZXZhOgogICAgICAgICAgICAgICAgICAgIG1bJ2NvdnIn
:::XSA9IFtNUDRDb3ZlcihudWV2YSwgTVA0Q292ZXIuRk9STUFUX0pQRUcpXQogICAg
:::ICAgICAgICAgICAgICAgIG0ucG9wKCdceGE5Y292cicsIE5vbmUpCiAgICAgICAg
:::ICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9IG51ZXZhCiAgICAgICAgICAgIGVs
:::aWYgbS5nZXQoJ1x4YTljb3ZyJyk6CiAgICAgICAgICAgICAgICBtWydjb3ZyJ10g
:::PSB2aWVqYXMKICAgICAgICAgICAgICAgIG0ucG9wKCdceGE5Y292cicsIE5vbmUp
:::CiAgICAgICAgICAgICAgICBwb3J0YWRhX2ZpbmFsID0gYnl0ZXModmllamFzWzBd
:::KQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgcG9ydGFkYV9maW5h
:::bCA9IGJ5dGVzKHZpZWphc1swXSkKICAgICAgICAgICAgbS5zYXZlKCkKICAgICAg
:::ICAgICAgIyAtLSB2Mi4xNjogZWwgU2hlbmp1IGlnbm9yYSBsb3MgYXRvbW9zIGls
:::c3QgZGVsIE00QSAocHJvYmFkbwogICAgICAgICAgICAjICAgIGVuIHYyLjcgY29u
:::IGlsc3QgY29ycmVjdG9zIHkgZW4gdjIuOCBjb24gZmFzdHN0YXJ0KSBwZXJvCiAg
:::ICAgICAgICAgICMgICAgbGVlIGVsIElEMyBkZSBsb3MgTVAzLiBTZSBndWFyZGFu
:::IGxvcyBkYXRvcyBFWEFDVE8gaWd1YWwKICAgICAgICAgICAgIyAgICBxdWUgZW4g
:::ZWwgTVAzOiBlbCBtaXNtbyB0YWcgSUQzdjIuNCAoVVRGLTE2IGNvbiBCT00gKwog
:::ICAgICAgICAgICAjICAgIEFQSUMgSlBFRykgZGVudHJvIGRlIHVuYSBjYWphICdm
:::cmVlJyBkZWxhbnRlIGRlbCBhcmNoaXZvCiAgICAgICAgICAgICMgICAgKGZyZWUg
:::LT4gZnR5cCAtPiBtb292IC0+IG1kYXQpLCBjb24gbG9zIG9mZnNldHMKICAgICAg
:::ICAgICAgIyAgICBzdGNvL2NvNjQgcmVhanVzdGFkb3MuIFVuIElEMyBjcnVkbyBh
:::bnRlcyBkZSBmdHlwIGRhYmEKICAgICAgICAgICAgIyAgICAiZXJyb3IiIGVuIGVs
:::IGZpcm13YXJlOyBsYSBjYWphICdmcmVlJyBlcyAxMDAlIGxlZ2FsIHkKICAgICAg
:::ICAgICAgIyAgICBjdWFscXVpZXIgcGFyc2VyIGxhIHNhbHRhLiBTaSBsYSB2YWxp
:::ZGFjaW9uIGZhbGxhLCBlbAogICAgICAgICAgICAjICAgIGFyY2hpdm8gcXVlZGEg
:::c29sbyBjb24gbG9zIGF0b21vcyBpbHN0OiBudW5jYSBzZSByb21wZS4KICAgICAg
:::ICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAgYmxv
:::cXVlID0gX2lkM19ieXRlc19jb21vX21wMyh0aXR1bG8sIGFydGlzdGEsIGFsYnVt
:::LCBmZWNoYSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBkdXIsIHVybCwgcG9ydGFkYV9maW5hbCkKICAgICAgICAgICAgaWYgYmxvcXVl
:::IGFuZCBfYW50ZXBvbmVyX2lkM19tNGEocCwgYmxvcXVlKSBhbmQgbG9nOgogICAg
:::ICAgICAgICAgICAgbG9nKCdFdGlxdWV0YXMgSUQzIChsYXMgbWlzbWFzIGRlbCBN
:::UDMpIGHDsWFkaWRhcyBhbCAnCiAgICAgICAgICAgICAgICAgICAgJ2luaWNpbyBk
:::ZWwgTTRBJywgJ2dyaXMnKQogICAgICAgIGVsaWYgZXh0ID09ICcubXAzJzoKICAg
:::ICAgICAgICAgIyBGb3JtYXRvIEVYQUNUTyBkZWwgTVAzIGRlIHJlZmVyZW5jaWEg
:::KFNuYXB0dWJlLCBlc2NyaXRvIHBvcgogICAgICAgICAgICAjIEZGbXBlZy9MYXZm
:::KSBxdWUgZWwgcmVwcm9kdWN0b3IgZGVsIHVzdWFyaW8gU0kgbXVlc3RyYToKICAg
:::ICAgICAgICAgIyAgIElEM3YyLjQuMCArIFRJVDIvVFBFMS9UQUxCL0FQSUMgZW4g
:::ZW5jb2Rpbmc9MSAoVVRGLTE2IGNvbgogICAgICAgICAgICAjICAgQk9NKSArIEFQ
:::SUMobWltZSAnaW1hZ2UvanBnJywgdGlwbyAzID0gQ09WRVJfRlJPTlQsIGRlc2MK
:::ICAgICAgICAgICAgIyAgICdhdHRhY2hlZCBwaWN0dXJlJywgSlBFRyByZWFsKS4g
:::RWwgcGFzZSBhbnRlcmlvciBlc2NyaWJpYQogICAgICAgICAgICAjICAgZW5jb2Rp
:::bmc9MyAoVVRGLTgpIGRlbnRybyBkZSB1biB0YWcgdjIuMzogZnVlcmEgZGUKICAg
:::ICAgICAgICAgIyAgIGVzcGVjaWZpY2FjaW9uLCB5IGxvcyByZXByb2R1Y3RvcmVz
:::IGJhcmF0b3MgZGVzY2FydGFiYW4KICAgICAgICAgICAgIyAgIGxhIGV0aXF1ZXRh
:::IGVudGVyYSAobmkgYXJ0aXN0YSwgbmkgYWxidW0sIG5pIHBvcnRhZGEpLgogICAg
:::ICAgICAgICBmcm9tIG11dGFnZW4uaWQzIGltcG9ydCAoQVBJQywgQ09NTSwgSUQz
:::LCBUQUxCLCBURFJDLCBUSVQyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgVExFTiwgVFBFMSwgVFBFMikKICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgdGFncyA9IElEMyhzdHIocCkpCiAgICAgICAgICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICB0YWdzID0gSUQzKCkKICAgICAg
:::ICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RJ
:::VDInLCBbVElUMihlbmNvZGluZz0xLCB0ZXh0PVt0aXR1bG9dKV0pCiAgICAgICAg
:::ICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVFBF
:::MScsIFtUUEUxKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAg
:::ICAgICAgICB0YWdzLnNldGFsbCgnVFBFMicsIFtUUEUyKGVuY29kaW5nPTEsIHRl
:::eHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAg
:::ICAgICAgdGFncy5zZXRhbGwoJ1RBTEInLCBbVEFMQihlbmNvZGluZz0xLCB0ZXh0
:::PVthbGJ1bV0pXSkKICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAg
:::ICB0YWdzLnNldGFsbCgnVERSQycsIFtURFJDKGVuY29kaW5nPTEsIHRleHQ9W2Zl
:::Y2hhXSldKQogICAgICAgICAgICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQog
:::ICAgICAgICAgICBpZiBkdXI6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RMRU4nLCBbVExFTihlbmNvZGluZz0w
:::LCB0ZXh0PVsKICAgICAgICAgICAgICAgICAgICAgICAgc3RyKGludChmbG9hdChk
:::dXIpICogMTAwMCkpXSldKQogICAgICAgICAgICAgICAgZXhjZXB0IChUeXBlRXJy
:::b3IsIFZhbHVlRXJyb3IpOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAg
:::ICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0NPTU0n
:::LCBbQ09NTShlbmNvZGluZz0xLCBsYW5nPSdlbmcnLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBkZXNjPScnLCB0ZXh0PVt1cmxdKV0p
:::CiAgICAgICAgICAgICMgUG9ydGFkYTogbWlzbWFzIGNvbnN0YW50ZXMgZGVsIGFy
:::Y2hpdm8gZGUgcmVmZXJlbmNpYS4KICAgICAgICAgICAgIyBCeXRlczogYGNhcmF0
:::dWxhYCBvLCBzaSBFbWJlZFRodW1ibmFpbCB5YSBpbmNydXN0byBhbGdvLAogICAg
:::ICAgICAgICAjIGxvcyBkYXRvcyBkZWwgQVBJQyBleGlzdGVudGU7IHNpZW1wcmUg
:::YWNhYmFtb3MgZW4gSlBFRy4KICAgICAgICAgICAgZGF0b3MgPSBjYXJhdHVsYQog
:::ICAgICAgICAgICBpZiBub3QgZGF0b3M6CiAgICAgICAgICAgICAgICBhcGljcyA9
:::IHRhZ3MuZ2V0YWxsKCdBUElDJykKICAgICAgICAgICAgICAgIGlmIGFwaWNzOgog
:::ICAgICAgICAgICAgICAgICAgIGRhdG9zID0gYXBpY3NbMF0uZGF0YQogICAgICAg
:::ICAgICBpZiBkYXRvcyBhbmQgbm90IF9lc19qcGcoZGF0b3MpOgogICAgICAgICAg
:::ICAgICAgZGF0b3MgPSBfYV9qcGcoZGF0b3MpCiAgICAgICAgICAgIGlmIGRhdG9z
:::OgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0FQSUMnLCBbQVBJQyhlbmNv
:::ZGluZz0xLCBtaW1lPSdpbWFnZS9qcGcnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICB0eXBlPTMsIGRlc2M9J2F0dGFjaGVkIHBpY3R1
:::cmUnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBk
:::YXRhPWRhdG9zKV0pCiAgICAgICAgICAgICMgdjIuNCArIFVURi0xNjogbGEgbWlz
:::bWEgY29tYmluYWNpb24gZGVsIGFyY2hpdm8gZGUKICAgICAgICAgICAgIyByZWZl
:::cmVuY2lhIChJRDN2Mi40LjAgZXNjcml0byBwb3IgTGF2ZjYwLjMuMTAwKS4KICAg
:::ICAgICAgICAgdGFncy5zYXZlKHN0cihwKSwgdjJfdmVyc2lvbj00KQogICAgICAg
:::IGVsaWYgZXh0ID09ICcud2F2JzoKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmlk
:::MyBpbXBvcnQgKEFQSUMsIENPTU0sIFREUkMsIFRJVDIsIFRMRU4sIFRQRTEsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBUUEUyLCBUQUxCKQog
:::ICAgICAgICAgICBmcm9tIG11dGFnZW4ud2F2ZSBpbXBvcnQgV0FWRQogICAgICAg
:::ICAgICB3ID0gV0FWRShzdHIocCkpCiAgICAgICAgICAgIGlmIHcudGFncyBpcyBO
:::b25lOgogICAgICAgICAgICAgICAgdy5hZGRfdGFncygpCiAgICAgICAgICAgICMg
:::ZW5jb2Rpbmc9MSAoVVRGLTE2KSwgbWlzbWEgcmVnbGEgcXVlIGVuIE1QMzogbG9z
:::CiAgICAgICAgICAgICMgcmVwcm9kdWN0b3JlcyBiYXJhdG9zIG5vIHBhcnNlYW4g
:::ZnJhbWVzIFVURi04LgogICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAg
:::ICAgICB3LnRhZ3Muc2V0YWxsKCdUSVQyJywgW1RJVDIoZW5jb2Rpbmc9MSwgdGV4
:::dD1bdGl0dWxvXSldKQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAg
:::ICAgICAgdy50YWdzLnNldGFsbCgnVFBFMScsIFtUUEUxKGVuY29kaW5nPTEsIHRl
:::eHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdU
:::UEUyJywgW1RQRTIoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAg
:::ICAgICAgaWYgYWxidW06CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdU
:::QUxCJywgW1RBTEIoZW5jb2Rpbmc9MSwgdGV4dD1bYWxidW1dKV0pCiAgICAgICAg
:::ICAgIGlmIGZlY2hhOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVERS
:::QycsIFtURFJDKGVuY29kaW5nPTEsIHRleHQ9W2ZlY2hhXSldKQogICAgICAgICAg
:::ICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICBpZiBkdXI6
:::CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgdy50YWdz
:::LnNldGFsbCgnVExFTicsIFtUTEVOKGVuY29kaW5nPTAsIHRleHQ9WwogICAgICAg
:::ICAgICAgICAgICAgICAgICBzdHIoaW50KGZsb2F0KGR1cikgKiAxMDAwKSldKV0p
:::CiAgICAgICAgICAgICAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6
:::CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBpZiB1cmw6CiAg
:::ICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdDT01NJywgW0NPTU0oZW5jb2Rp
:::bmc9MSwgbGFuZz0nZW5nJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBkZXNjPScnLCB0ZXh0PVt1cmxdKV0pCiAgICAgICAgICAg
:::ICMgdjIuNzogY2FyYXR1bGEgZW4gZWwgSUQzIGRlbCBXQVYgKG1pc21hcyBjb25z
:::dGFudGVzIHF1ZQogICAgICAgICAgICAjIGVsIE1QMyBkZSByZWZlcmVuY2lhKSwg
:::cGFyYSBsb3MgcmVwcm9kdWN0b3JlcyBxdWUgbGVlbgogICAgICAgICAgICAjIGVs
:::IGNodW5rICdpZDMgJyBkZW50cm8gZGVsIFJJRkYuCiAgICAgICAgICAgIGRhdG9z
:::ID0gY2FyYXR1bGEKICAgICAgICAgICAgaWYgbm90IGRhdG9zOgogICAgICAgICAg
:::ICAgICAgYXBpY3MgPSB3LnRhZ3MuZ2V0YWxsKCdBUElDJykKICAgICAgICAgICAg
:::ICAgIGlmIGFwaWNzOgogICAgICAgICAgICAgICAgICAgIGRhdG9zID0gYXBpY3Nb
:::MF0uZGF0YQogICAgICAgICAgICBpZiBkYXRvcyBhbmQgbm90IF9lc19qcGcoZGF0
:::b3MpOgogICAgICAgICAgICAgICAgZGF0b3MgPSBfYV9qcGcoZGF0b3MpCiAgICAg
:::ICAgICAgIGlmIGRhdG9zOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgn
:::QVBJQycsIFtBUElDKGVuY29kaW5nPTEsIG1pbWU9J2ltYWdlL2pwZycsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdHlwZT0zLCBk
:::ZXNjPSdhdHRhY2hlZCBwaWN0dXJlJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBkYXRhPWRhdG9zKV0pCiAgICAgICAgICAgIHcu
:::c2F2ZSgpCiAgICAgICAgZWxpZiBleHQgPT0gJy5mbGFjJzoKICAgICAgICAgICAg
:::ZnJvbSBtdXRhZ2VuLmZsYWMgaW1wb3J0IEZMQUMsIFBpY3R1cmUKICAgICAgICAg
:::ICAgZiA9IEZMQUMoc3RyKHApKQogICAgICAgICAgICBpZiB0aXR1bG86CiAgICAg
:::ICAgICAgICAgICBmWyd0aXRsZSddID0gW3RpdHVsb10KICAgICAgICAgICAgaWYg
:::YXJ0aXN0YToKICAgICAgICAgICAgICAgIGZbJ2FydGlzdCddID0gW2FydGlzdGFd
:::CiAgICAgICAgICAgICAgICBmWydhbGJ1bWFydGlzdCddID0gW2FydGlzdGFdCiAg
:::ICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAgICAgICAgZlsnYWxidW0nXSA9
:::IFthbGJ1bV0KICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICBm
:::WydkYXRlJ10gPSBbZmVjaGFdCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAg
:::ICAgICAgIGZbJ2NvbW1lbnQnXSA9IFt1cmxdCiAgICAgICAgICAgIGlmIG5vdCBm
:::LnBpY3R1cmVzOgogICAgICAgICAgICAgICAgaWYgY2FyYXR1bGE6CiAgICAgICAg
:::ICAgICAgICAgICAgcGljID0gUGljdHVyZSgpCiAgICAgICAgICAgICAgICAgICAg
:::cGljLm1pbWUsIHBpYy50eXBlLCBwaWMuZGVzYyA9ICdpbWFnZS9qcGVnJywgMywg
:::J0NvdmVyJwogICAgICAgICAgICAgICAgICAgIHBpYy5kYXRhID0gY2FyYXR1bGEK
:::ICAgICAgICAgICAgICAgICAgICBmLmFkZF9waWN0dXJlKHBpYykKICAgICAgICAg
:::ICAgZWxpZiBhbGwocGkubWltZSAhPSAnaW1hZ2UvanBlZycgZm9yIHBpIGluIGYu
:::cGljdHVyZXMpOgogICAgICAgICAgICAgICAgbnVldmEgPSBfYV9qcGcoZi5waWN0
:::dXJlc1swXS5kYXRhKSBvciBjYXJhdHVsYQogICAgICAgICAgICAgICAgaWYgbnVl
:::dmE6CiAgICAgICAgICAgICAgICAgICAgZm9yIHZpZWphIGluIGxpc3QoZi5waWN0
:::dXJlcyk6CiAgICAgICAgICAgICAgICAgICAgICAgIGYucmVtb3ZlX3BpY3R1cmUo
:::dmllamEpCiAgICAgICAgICAgICAgICAgICAgcGljID0gUGljdHVyZSgpCiAgICAg
:::ICAgICAgICAgICAgICAgcGljLm1pbWUsIHBpYy50eXBlLCBwaWMuZGVzYyA9ICdp
:::bWFnZS9qcGVnJywgMywgJ0NvdmVyJwogICAgICAgICAgICAgICAgICAgIHBpYy5k
:::YXRhID0gbnVldmEKICAgICAgICAgICAgICAgICAgICBmLmFkZF9waWN0dXJlKHBp
:::YykKICAgICAgICAgICAgZi5zYXZlKCkKICAgICAgICBlbGlmIGV4dCA9PSAnLndt
:::YSc6CiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5hc2YgaW1wb3J0IEFTRiwgQVNG
:::Qnl0ZUFycmF5QXR0cmlidXRlCiAgICAgICAgICAgIGEgPSBBU0Yoc3RyKHApKQog
:::ICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICBhWydUaXRsZSdd
:::ID0gW3RpdHVsb10KICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAg
:::ICAgIGFbJ0F1dGhvciddID0gW2FydGlzdGFdCiAgICAgICAgICAgICAgICBhWydX
:::TS9BbGJ1bUFydGlzdCddID0gW2FydGlzdGFdCiAgICAgICAgICAgIGlmIGFsYnVt
:::OgogICAgICAgICAgICAgICAgYVsnV00vQWxidW1UaXRsZSddID0gW2FsYnVtXQog
:::ICAgICAgICAgICBpZiBmZWNoYToKICAgICAgICAgICAgICAgIGFbJ1dNL1llYXIn
:::XSA9IFtmZWNoYV0KICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAg
:::YVsnRGVzY3JpcHRpb24nXSA9IFt1cmxdCiAgICAgICAgICAgICAgICBhWydXTS9B
:::dXRob3JVUkwnXSA9IFt1cmxdCiAgICAgICAgICAgIGlmIGNhcmF0dWxhOgogICAg
:::ICAgICAgICAgICAgYVsnV00vUGljdHVyZSddID0gW0FTRkJ5dGVBcnJheUF0dHJp
:::YnV0ZSgKICAgICAgICAgICAgICAgICAgICBfd21fcGljdHVyZShjYXJhdHVsYSwg
:::dGl0dWxvIG9yICdDb3ZlcicpKV0KICAgICAgICAgICAgYS5zYXZlKCkKICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICByZXR1cm4KICAgICAgICBpZiBsb2c6CiAgICAg
:::ICAgICAgIGV4dHJhID0gJyDCtyBjYXLDoXR1bGEgSlBFRycgaWYgY2FyYXR1bGEg
:::ZWxzZSAnJwogICAgICAgICAgICBsb2coJ0V0aXF1ZXRhcyBlc2NyaXRhczogYXJ0
:::aXN0YSDCqyVzwrsgwrcgw6FsYnVtIMKrJXPCuyVzJwogICAgICAgICAgICAgICAg
:::JSAoYXJ0aXN0YSBvciAn4oCUJywgYWxidW0gb3IgJ+KAlCcsIGV4dHJhKSwgJ2dy
:::aXMnKQogICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICMgbGFzIGV0
:::aXF1ZXRhcyBubyBzb24gY3JpdGljYXM6IG51bmNhIGRlYmVuIHJvbXBlciBsYSBk
:::ZXNjYXJnYQogICAgICAgIGlmIGxvZzoKICAgICAgICAgICAgbG9nKCdObyBzZSBw
:::dWRpZXJvbiBlc2NyaWJpciB0b2RhcyBsYXMgZXRpcXVldGFzOiAlcycgJSBlLAog
:::ICAgICAgICAgICAgICAgJ2F2aXNvJykKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZGVz
:::Y2FyZ2FzCmRlZiBkZXNjYXJnYXJfYXVkaW8odXJsLCBub21icmVfZm10LCBjYWxp
:::ZGFkLCBkZXN0aW5vLCBlbWJlYmVyLCBjb2xhKToKICAgICIiIkFBQyAoLm00YSkg
:::LyBNUDMgLyBGTEFDIC8gV0FWIHbDrWEgcG9zdHByb2Nlc2Fkb3JlcyBkZSB5dC1k
:::bHAuCiAgICAKICAgIHYyLjE3OiBTZWxlY2Npw7NuIGVzdHJpY3RhIGRlIGNhbGlk
:::YWQuIFNlIGludGVudGEgZGVzY2FyZ2FyIGNvbiBlbCBiaXRyYXRlCiAgICBleGFj
:::dG8gcGVkaWRvIChiZXN0YXVkaW9bYWJyPj1YXSksIGNvbiBmYWxsYmFjayBwcm9n
:::cmVzaXZvIHNpIG5vIGVzdMOhCiAgICBkaXNwb25pYmxlLCB5IHZlcmlmaWNhY2nD
:::s24gZmluYWwgY29uIGZmcHJvYmUgcGFyYSBnYXJhbnRpemFyIGxhIGNhbGlkYWQu
:::CiAgICAKICAgIHl0LWRscCBTT0xPIGJhamEsIGNvbnZpZXJ0ZSB5IGVzY3JpYmUg
:::bG9zIG1ldGFkYXRvcyBkZSB0ZXh0bwogICAgKEZGbXBlZ01ldGFkYXRhKS4gTGEg
:::Y2Fyw6F0dWxhIE5PIGxhIGluY3J1c3RhIEVtYmVkVGh1bWJuYWlsOiBkZXNkZQog
:::ICAgdjIuNyBsYSBlc2NyaWJlIGFwbGljYXJfdGFncyBjb24gbXV0YWdlbiAoY292
:::ciBlbiBtNGEsIEFQSUMgZW4KICAgIG1wMy93YXYsIFBpY3R1cmUgZW4gZmxhYyks
:::IHNpZW1wcmUgZW4gSlBFRyB5IGNvbiBsYSBlc3RydWN0dXJhCiAgICBleGFjdGEg
:::cXVlIGxlZW4gbG9zIHJlcHJvZHVjdG9yZXMuIEFzw60gZWwgcmVzdWx0YWRvIG5v
:::IGRlcGVuZGUgZGUKICAgIGxvcyBtw6l0b2RvcyBpbnRlcm5vcyBkZSBFbWJlZFRo
:::dW1ibmFpbCwgcXVlIGNhbWJpYW4gZW50cmUKICAgIHZlcnNpb25lcyBkZSB5dC1k
:::bHAgKGFudGVzIGNvbnZlcnTDrWEgbGEgcG9ydGFkYSBhIFBORywgeSBzdQogICAg
:::bcOpdG9kbyBmZm1wZWcgYWRqdW50YSBsYSBpbWFnZW4gY29tbyBzdHJlYW0gZGUg
:::dsOtZGVvKS4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNv
:::bGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgZm10ID0gRk9STUFUT1Nbbm9tYnJl
:::X2ZtdF0KICAgIGNhcnBldGEgPSBkZXN0aW5vICAgICAgICAgICMgdjIuMzogc2lu
:::IHN1YmNhcnBldGFzIHBvciBmb3JtYXRvCiAgICBjYXJwZXRhLm1rZGlyKHBhcmVu
:::dHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIGNvZGVjID0gZm10WydleHQnXQog
:::ICAgY29uX3BvcnRhZGEgPSBlbWJlYmVyIGFuZCBub21icmVfZm10IGluICgnQUFD
:::JywgJ01QMycsICdGTEFDJywgJ1dBVicpCiAgICBjb25fdGFncyA9IGVtYmViZXIK
:::ICAgIAogICAgIyBQYXJzZWFyIGNhbGlkYWQgKGVqOiAiMTI4ayIgLT4gMTI4KQog
:::ICAgY2FsaWRhZF9rYnBzID0gaW50KHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIo
:::Y2FsaWRhZCkpKSBpZiBjYWxpZGFkIGFuZCBjYWxpZGFkICE9ICcwJyBlbHNlIDAK
:::ICAgIAogICAgIyBQYXJhIGZvcm1hdG9zIHNpbiBww6lyZGlkYSwgdXNhciBzZWxl
:::Y3RvciBzaW1wbGUKICAgIGlmIG5vbWJyZV9mbXQgaW4gKCdGTEFDJywgJ1dBVicp
:::IG9yIGNhbGlkYWRfa2JwcyA9PSAwOgogICAgICAgICMgU2luIHDDqXJkaWRhOiBz
:::ZWxlY3RvciBzaW1wbGUsIG5vIGhheSByZWludGVudG9zIGRlIGNhbGlkYWQKICAg
:::ICAgICBtYXhfaW50ZW50b3MgPSAxCiAgICBlbHNlOgogICAgICAgIG1heF9pbnRl
:::bnRvcyA9IDMKICAgIAogICAgcHBzID0gW10KICAgIGlmIGNvbl9wb3J0YWRhOgog
:::ICAgICAgIHBwcy5hcHBlbmQoeydrZXknOiAnRkZtcGVnVGh1bWJuYWlsc0NvbnZl
:::cnRvcicsICdmb3JtYXQnOiAnanBnJywKICAgICAgICAgICAgICAgICAgICAnd2hl
:::bic6ICdiZWZvcmVfZGwnfSkKICAgIHBwcy5hcHBlbmQoeydrZXknOiAnRkZtcGVn
:::RXh0cmFjdEF1ZGlvJywgJ3ByZWZlcnJlZGNvZGVjJzogY29kZWMsCiAgICAgICAg
:::ICAgICAgICAncHJlZmVycmVkcXVhbGl0eSc6IGNhbGlkYWQgb3IgJzAnfSkKICAg
:::IGlmIGNvbl90YWdzOgogICAgICAgIHBwcy5hcHBlbmQoeydrZXknOiAnRkZtcGVn
:::TWV0YWRhdGEnLCAnYWRkX21ldGFkYXRhJzogVHJ1ZX0pCiAgICAjIHYyLjc6IFNJ
:::TiBFbWJlZFRodW1ibmFpbC4gTGEgbWluaWF0dXJhIChkZWphZGEgZW4gLmpwZyBq
:::dW50byBhbAogICAgIyBhcmNoaXZvIHBvciB3cml0ZXRodW1ibmFpbCArIENvbnZl
:::cnRvcikgbGEgaW5jcnVzdGEgYXBsaWNhcl90YWdzCiAgICAjIGNvbiBtdXRhZ2Vu
:::OiBlc3RydWN0dXJhIGdhcmFudGl6YWRhIGVuIHRvZG9zIGxvcyBmb3JtYXRvcyB5
:::IHNpbgogICAgIyBkZXBlbmRlciBkZSBsb3MgbcOpdG9kb3MgaW50ZXJub3MgZGUg
:::eXQtZGxwLgogICAgCiAgICAjIEludGVudGFyIGRlc2NhcmdhIGNvbiBzZWxlY2Np
:::w7NuIGVzdHJpY3RhCiAgICBmb3IgaW50ZW50byBpbiByYW5nZShtYXhfaW50ZW50
:::b3MpOgogICAgICAgICMgU2VsZWN0b3IgcHJvZ3Jlc2l2byBzZWfDum4gZWwgaW50
:::ZW50byAoc29sbyBwYXJhIGZvcm1hdG9zIGNvbiBiaXRyYXRlKQogICAgICAgIGlm
:::IG5vbWJyZV9mbXQgaW4gKCdGTEFDJywgJ1dBVicpIG9yIGNhbGlkYWRfa2JwcyA9
:::PSAwOgogICAgICAgICAgICBzZWxlY3RvciA9ICdiZXN0YXVkaW8vYmVzdCcKICAg
:::ICAgICBlbHNlOgogICAgICAgICAgICBzZWxlY3RvciA9IF9zZWxlY3Rvcl9mb3Jt
:::YXRvX2VzdHJpY3RvKG5vbWJyZV9mbXQsIGNhbGlkYWRfa2JwcywgZXNfd21hPUZh
:::bHNlLCBpbnRlbnRvPWludGVudG8pCiAgICAgICAgCiAgICAgICAgbyA9IG9wdHNf
:::YmFzZShjYXJwZXRhLCBjb2xhKQogICAgICAgIG9bJ2Zvcm1hdCddID0gc2VsZWN0
:::b3IKICAgICAgICBvWydwb3N0cHJvY2Vzc29ycyddID0gcHBzCiAgICAgICAgb1sn
:::d3JpdGV0aHVtYm5haWwnXSA9IGNvbl9wb3J0YWRhCiAgICAgICAgCiAgICAgICAg
:::aWYgaW50ZW50byA+IDA6CiAgICAgICAgICAgIGxvZyhmJ+KGuyBSZWludGVudGFu
:::ZG8gZGVzY2FyZ2EgKGludGVudG8ge2ludGVudG8gKyAxfS97bWF4X2ludGVudG9z
:::fSkuLi4nLCAnYXZpc28nKQogICAgICAgIHRyeToKICAgICAgICAgICAgd2l0aCBZ
:::VF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgIGluZm8g
:::PSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxvYWQ9VHJ1ZSkKICAgICAgICAg
:::ICAgYXJjaGl2byA9IGFyY2hpdm9fZmluYWwoaW5mbywgY2FycGV0YSwgY29kZWMp
:::CiAgICAgICAgICAgIGNhcmF0dWxhID0gX21pbmlhdHVyYV9ieXRlcyhjYXJwZXRh
:::LCBhcmNoaXZvKQogICAgICAgICAgICBpZiBhcmNoaXZvIGFuZCBjb25fcG9ydGFk
:::YToKICAgICAgICAgICAgICAgIGxpbXBpYXJfbWluaWF0dXJhcyhjYXJwZXRhLCBh
:::cmNoaXZvKQogICAgICAgICAgICBpZiBhcmNoaXZvOgogICAgICAgICAgICAgICAg
:::YXBsaWNhcl90YWdzKGluZm8sIGFyY2hpdm8sIGxvZywgY2FyYXR1bGEpCiAgICAg
:::ICAgICAgIAogICAgICAgICAgICAjIFZlcmlmaWNhciBjYWxpZGFkIHJlYWwgc2kg
:::ZXMgZm9ybWF0byBjb24gYml0cmF0ZQogICAgICAgICAgICBpZiBhcmNoaXZvIGFu
:::ZCBub21icmVfZm10IGluICgnQUFDJywgJ01QMycpIGFuZCBjYWxpZGFkX2ticHMg
:::PiAwOgogICAgICAgICAgICAgICAgb2ssIGJpdHJhdGVfcmVhbCA9IF92ZXJpZmlj
:::YXJfY2FsaWRhZF9kZXNjYXJnYWRhKGFyY2hpdm8sIGNhbGlkYWRfa2JwcywgY29s
:::YSkKICAgICAgICAgICAgICAgIGlmIG9rOgogICAgICAgICAgICAgICAgICAgIGxv
:::ZyhmJ+KclCBDYWxpZGFkIHZlcmlmaWNhZGE6IHtiaXRyYXRlX3JlYWx9IGticHMg
:::KHBlZGlkbzoge2NhbGlkYWRfa2Jwc31rKScsICdvaycpCiAgICAgICAgICAgICAg
:::ICAgICAgcmV0dXJuIGluZm8sIGFyY2hpdm8KICAgICAgICAgICAgICAgIGVsc2U6
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pqgIENhbGlkYWQgaW5mZXJpb3I6
:::IHtiaXRyYXRlX3JlYWx9IGticHMgdnMge2NhbGlkYWRfa2Jwc31rIHBlZGlkb3Mn
:::LCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgICMgRWxpbWluYXIgYXJjaGl2
:::byBkZSBiYWphIGNhbGlkYWQgcGFyYSByZWludGVudGFyCiAgICAgICAgICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICBpZiBhcmNoaXZvLmV4
:::aXN0cygpOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgYXJjaGl2by51bmxp
:::bmsoKQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgICAgICAgICBjb250
:::aW51ZSAgIyBSZWludGVudGFyIGNvbiBzZWxlY3RvciBtw6FzIHBlcm1pc2l2bwog
:::ICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgcmV0dXJuIGluZm8sIGFy
:::Y2hpdm8KICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAg
:::IGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZSkpIG9yIF9lc19yZXN0cmljY2lvbl9l
:::ZGFkKHN0cihlKSk6CiAgICAgICAgICAgICAgICByYWlzZSAgIyBFc3RvcyBlcnJv
:::cmVzIGxvcyBtYW5lamEgbGEgZXNjYWxlcmEgc3VwZXJpb3IKICAgICAgICAgICAg
:::aWYgaW50ZW50byA9PSBtYXhfaW50ZW50b3MgLSAxOgogICAgICAgICAgICAgICAg
:::cmFpc2UKICAgICAgICAgICAgbG9nKGYnSW50ZW50byB7aW50ZW50byArIDF9IGZh
:::bGzDszoge3N0cihlKVs6MTAwXX0nLCAnYXZpc28nKQogICAgCiAgICAjIFNpIGxs
:::ZWdhbW9zIGFxdcOtLCBmYWxsw7MgdHJhcyB0b2RvcyBsb3MgaW50ZW50b3MKICAg
:::IHJhaXNlIFJ1bnRpbWVFcnJvcihmJ05vIHNlIHB1ZG8gY29uc2VndWlyIGxhIGNh
:::bGlkYWQge2NhbGlkYWRfa2Jwc31rIHRyYXMge21heF9pbnRlbnRvc30gaW50ZW50
:::b3MnKQoKCmRlZiBkZXNjYXJnYXJfd21hKHVybCwgY2FsaWRhZCwgZGVzdGlubywg
:::ZW1iZWJlciwgY29sYSk6CiAgICAiIiJXTUEgOTYvMTI4IGticHM6IHl0LWRscCBu
:::byBzb3BvcnRhIHdtYSwgYXPDrSBxdWUgc2UgYmFqYSBhIFdBViAoY29uCiAgICBl
:::dGlxdWV0YXMpIHkgbHVlZ28gRkZtcGVnIHJlY29kaWZpY2EgYSB3bWF2MiBkZW50
:::cm8gZGVsIC53bWEgZmluYWwuCiAgICBMYSBjYXLDoXR1bGEgKFdNL1BpY3R1cmUs
:::IGVuIEpQRUcpIHkgbGEgVVJMIChXTS9BdXRob3JVUkwpIHNlCiAgICBpbmNydXN0
:::YW4gY29uIG11dGFnZW4sIGNvbW8gZW4gZWwgc2NyaXB0IGFudGlndW8uCiAgICAK
:::ICAgIHYyLjE3OiBTZWxlY2Npw7NuIGVzdHJpY3RhIGRlIGNhbGlkYWQgZW4gbGEg
:::ZGVzY2FyZ2EgaW5pY2lhbCAoV0FWKQogICAgeSB2ZXJpZmljYWNpw7NuIGRlbCBX
:::TUEgZmluYWwuIiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBj
:::b2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIGNhcnBldGEgPSBkZXN0aW5vICAg
:::ICAgICAgICMgdjIuMzogc2luIHN1YmNhcnBldGFzIHBvciBmb3JtYXRvCiAgICB0
:::bXAgPSBjYXJwZXRhIC8gJ190bXAnCiAgICBzaHV0aWwucm10cmVlKHRtcCwgaWdu
:::b3JlX2Vycm9ycz1UcnVlKQogICAgdG1wLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhp
:::c3Rfb2s9VHJ1ZSkKICAgIAogICAgIyBQYXJzZWFyIGNhbGlkYWQgKGVqOiAiMTI4
:::ayIgLT4gMTI4KQogICAgY2FsaWRhZF9rYnBzID0gaW50KHJlLnN1YihyJ1teMC05
:::XScsICcnLCBzdHIoY2FsaWRhZCkpKSBpZiBjYWxpZGFkIGVsc2UgMAogICAgCiAg
:::ICBwcHMgPSBbeydrZXknOiAnRkZtcGVnRXh0cmFjdEF1ZGlvJywgJ3ByZWZlcnJl
:::ZGNvZGVjJzogJ3dhdicsCiAgICAgICAgICAgICdwcmVmZXJyZWRxdWFsaXR5Jzog
:::JzAnfV0KICAgIGlmIGVtYmViZXI6CiAgICAgICAgcHBzLmluc2VydCgwLCB7J2tl
:::eSc6ICdGRm1wZWdUaHVtYm5haWxzQ29udmVydG9yJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAnZm9ybWF0JzogJ2pwZycsICd3aGVuJzogJ2JlZm9yZV9kbCd9KQog
:::ICAgICAgIHBwcy5hcHBlbmQoeydrZXknOiAnRkZtcGVnTWV0YWRhdGEnLCAnYWRk
:::X21ldGFkYXRhJzogVHJ1ZX0pCiAgICAKICAgICMgSW50ZW50YXIgZGVzY2FyZ2Eg
:::Y29uIHNlbGVjY2nDs24gZXN0cmljdGEgKG3DoXggMyBpbnRlbnRvcykKICAgIG1h
:::eF9pbnRlbnRvcyA9IDMgaWYgY2FsaWRhZF9rYnBzID4gMCBlbHNlIDEKICAgIGlu
:::Zm8gPSBOb25lCiAgICB3YXYgPSBOb25lCiAgICBmb3IgaW50ZW50byBpbiByYW5n
:::ZShtYXhfaW50ZW50b3MpOgogICAgICAgICMgU2VsZWN0b3IgcHJvZ3Jlc2l2byBz
:::ZWfDum4gZWwgaW50ZW50byAocGFyYSBXQVYgaW5pY2lhbCkKICAgICAgICBzZWxl
:::Y3RvciA9IF9zZWxlY3Rvcl9mb3JtYXRvX2VzdHJpY3RvKCdXTUEnLCBjYWxpZGFk
:::X2ticHMsIGVzX3dtYT1UcnVlLCBpbnRlbnRvPWludGVudG8pCiAgICAgICAgCiAg
:::ICAgICAgbyA9IG9wdHNfYmFzZSh0bXAsIGNvbGEpCiAgICAgICAgb1snZm9ybWF0
:::J10gPSBzZWxlY3RvcgogICAgICAgIG9bJ3Bvc3Rwcm9jZXNzb3JzJ10gPSBwcHMK
:::ICAgICAgICBvWyd3cml0ZXRodW1ibmFpbCddID0gZW1iZWJlcgogICAgICAgIAog
:::ICAgICAgIGlmIGludGVudG8gPiAwOgogICAgICAgICAgICBsb2coZifihrsgUmVp
:::bnRlbnRhbmRvIGRlc2NhcmdhIFdBViAoaW50ZW50byB7aW50ZW50byArIDF9L3tt
:::YXhfaW50ZW50b3N9KS4uLicsICdhdmlzbycpCiAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAg
:::ICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1UcnVl
:::KQogICAgICAgICAgICB3YXYgPSBhcmNoaXZvX2ZpbmFsKGluZm8sIHRtcCwgJ3dh
:::dicpCiAgICAgICAgICAgIGlmIHdhdjoKICAgICAgICAgICAgICAgIGJyZWFrCiAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICBpZiBfZXNf
:::YmxvcXVlb19ib3Qoc3RyKGUpKSBvciBfZXNfcmVzdHJpY2Npb25fZWRhZChzdHIo
:::ZSkpOgogICAgICAgICAgICAgICAgcmFpc2UKICAgICAgICAgICAgaWYgaW50ZW50
:::byA9PSBtYXhfaW50ZW50b3MgLSAxOgogICAgICAgICAgICAgICAgcmFpc2UKICAg
:::ICAgICAgICAgbG9nKGYnSW50ZW50byB7aW50ZW50byArIDF9IGZhbGzDszoge3N0
:::cihlKVs6MTAwXX0nLCAnYXZpc28nKQogICAgCiAgICBpZiBub3Qgd2F2OgogICAg
:::ICAgIHJhaXNlIFJ1bnRpbWVFcnJvcignTm8gc2UgZW5jb250csOzIGVsIFdBViBp
:::bnRlcm1lZGlvLicpCiAgICAKICAgIG1ldGEgPSBbXQogICAgaWYgZW1iZWJlcjoK
:::ICAgICAgICBhcnRpc3RhID0gKGluZm8uZ2V0KCdhcnRpc3QnKSBvciBpbmZvLmdl
:::dCgndXBsb2FkZXInKQogICAgICAgICAgICAgICAgICAgb3IgaW5mby5nZXQoJ2No
:::YW5uZWwnKSBvciAnJykKICAgICAgICBpZiBpbmZvLmdldCgndGl0bGUnKToKICAg
:::ICAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICd0aXRsZT0nICsgc3RyKGlu
:::Zm9bJ3RpdGxlJ10pXQogICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgIG1l
:::dGEgKz0gWyctbWV0YWRhdGEnLCAnYXJ0aXN0PScgKyBzdHIoYXJ0aXN0YSldCiAg
:::ICB3bWEgPSBjYXJwZXRhIC8gKGxpbXBpYXJfbm9tYnJlKGluZm8uZ2V0KCd0aXRs
:::ZScpIG9yICdhdWRpbycpICsgJy53bWEnKQogICAgY21kID0gW3N0cihGRk1QRUcp
:::LCAnLXknLCAnLWknLCBzdHIod2F2KSwgJy12bicsCiAgICAgICAgICAgJy1jOmEn
:::LCAnd21hdjInLCAnLWI6YScsIGYne2NhbGlkYWR9ayddICsgbWV0YSArIFtzdHIo
:::d21hKV0KICAgIG9rID0gY29udmVydGlyX2ZmbXBlZygKICAgICAgICBjbWQsIGYn
:::Q29udmlydGllbmRvIGEgV01BICh3bWF2MiDCtyB7Y2FsaWRhZH0ga2JwcyknLCBj
:::b2xhKQogICAgaWYgbm90IG9rOgogICAgICAgIHJhaXNlIFJ1bnRpbWVFcnJvcign
:::RkZtcGVnIG5vIHB1ZG8gY3JlYXIgZWwgYXJjaGl2byBXTUEuJykKICAgIAogICAg
:::IyBWZXJpZmljYXIgY2FsaWRhZCBkZWwgV01BIGZpbmFsCiAgICBpZiBjYWxpZGFk
:::X2ticHMgPiAwOgogICAgICAgIG9rX2NhbGlkYWQsIGJpdHJhdGVfcmVhbCA9IF92
:::ZXJpZmljYXJfY2FsaWRhZF9kZXNjYXJnYWRhKHdtYSwgY2FsaWRhZF9rYnBzLCBj
:::b2xhKQogICAgICAgIGlmIG9rX2NhbGlkYWQ6CiAgICAgICAgICAgIGxvZyhmJ+Kc
:::lCBDYWxpZGFkIFdNQSB2ZXJpZmljYWRhOiB7Yml0cmF0ZV9yZWFsfSBrYnBzIChw
:::ZWRpZG86IHtjYWxpZGFkX2ticHN9ayknLCAnb2snKQogICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgIGxvZyhmJ+KaoCBDYWxpZGFkIFdNQSBpbmZlcmlvcjoge2JpdHJh
:::dGVfcmVhbH0ga2JwcyB2cyB7Y2FsaWRhZF9rYnBzfWsgcGVkaWRvcycsICdhdmlz
:::bycpCiAgICAKICAgIGNhcmF0dWxhID0gTm9uZQogICAgaWYgZW1iZWJlcjoKICAg
:::ICAgICBqcGdzID0gc29ydGVkKHRtcC5nbG9iKCcqLmpwZycpLAogICAgICAgICAg
:::ICAgICAgICAgICAga2V5PWxhbWJkYSBxOiBxLnN0YXQoKS5zdF9tdGltZSwgcmV2
:::ZXJzZT1UcnVlKQogICAgICAgIGlmIGpwZ3M6CiAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgIGNhcmF0dWxhID0ganBnc1swXS5yZWFkX2J5dGVzKCkKICAg
:::ICAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBjYXJhdHVs
:::YSA9IE5vbmUKICAgIGFwbGljYXJfdGFncyhpbmZvLCB3bWEsIGxvZywgY2FyYXR1
:::bGEpCiAgICBzaHV0aWwucm10cmVlKHRtcCwgaWdub3JlX2Vycm9ycz1UcnVlKQog
:::ICAgcmV0dXJuIGluZm8sIHdtYQoKCmRlZiBtZXRhX3JpZmZfaW5mbyhpbmZvKToK
:::ICAgICIiInYyLjc6IGFyZ3VtZW50b3MgLW1ldGFkYXRhIHBhcmEgbG9zIHRhZ3Mg
:::UklGRiBJTkZPIGRlbCBBVkkuCgogICAgRkZtcGVnIGxvcyBtYXBlYSBhIElOQU0g
:::KHRpdHVsbyksIElBUlQgKGFydGlzdGEpLCBJUFJEIChhbGJ1bSksCiAgICBJQ1JE
:::IChmZWNoYSkgZSBJQ01UIChjb21lbnRhcmlvKSBkZW50cm8gZGVsIGNodW5rIExJ
:::U1QvSU5GTyBkZWwKICAgIFJJRkYsIHF1ZSBlcyBkb25kZSBsb3MgcmVwcm9kdWN0
:::b3JlcyBidXNjYW4gbG9zIGRhdG9zIGRlIHVuIEFWSS4iIiIKICAgIHRpdHVsbyA9
:::IHN0cihpbmZvLmdldCgndHJhY2snKSBvciBpbmZvLmdldCgndGl0bGUnKSBvciAn
:::Jykuc3RyaXAoKQogICAgYXJ0aXN0YSA9IF9hcnRpc3RhX2xpbXBpbyhpbmZvKQog
:::ICAgYWxidW0gPSBfYWxidW1fZGUoaW5mbykKICAgIGZlY2hhID0gc3RyKGluZm8u
:::Z2V0KCdyZWxlYXNlX3llYXInKSBvciAnJykKICAgIGlmIG5vdCBmZWNoYToKICAg
:::ICAgICBmZWNoYSA9IHN0cihpbmZvLmdldCgndXBsb2FkX2RhdGUnKSBvciAnJylb
:::OjRdCiAgICB1cmwgPSBzdHIoaW5mby5nZXQoJ3dlYnBhZ2VfdXJsJykgb3IgJycp
:::LnN0cmlwKCkKICAgIG1ldGEgPSBbXQogICAgaWYgdGl0dWxvOgogICAgICAgIG1l
:::dGEgKz0gWyctbWV0YWRhdGEnLCAndGl0bGU9JyArIHRpdHVsb10KICAgIGlmIGFy
:::dGlzdGE6CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICdhcnRpc3Q9JyAr
:::IGFydGlzdGFdCiAgICBpZiBhbGJ1bToKICAgICAgICBtZXRhICs9IFsnLW1ldGFk
:::YXRhJywgJ2FsYnVtPScgKyBhbGJ1bV0KICAgIGlmIGZlY2hhOgogICAgICAgIG1l
:::dGEgKz0gWyctbWV0YWRhdGEnLCAnZGF0ZT0nICsgZmVjaGFdCiAgICBpZiB1cmw6
:::CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICdjb21tZW50PScgKyB1cmxd
:::CiAgICByZXR1cm4gbWV0YQoKCiMgUGFyw6FtZXRyb3Mgb2ZpY2lhbGVzIGRlbCBy
:::ZXBvIGZkZDRzL3BvcnRhYmxlX21wM19wbGF5ZXJfdmlkZW9fY29udmVydGVyX3Rv
:::b2xzCiMgKHZpZGVvMnNoZW5qdTE4LnNoKTogTUpQRUcgMTYgZnBzICsgUENNIDIy
:::MDUwIEh6LCByb3RhZG9zIHBhcmEgbGEgcGFudGFsbGEKIyB2ZXJ0aWNhbCBkZSAx
:::Mjh4MTYwIGRlbCByZXByb2R1Y3RvciBzaGVpanUgZGUgMS44IHB1bGdhZGFzLgpW
:::Rl9TSEVJSlUgPSAnc2NhbGU9LTI6MTI4LCBjcm9wPTE2MDoxMjgsIHRyYW5zcG9z
:::ZT0yLCB2ZmxpcCcKIyBWYXJpYW50ZSBhIHBydWViYSBkZSBiYWxhcyBwYXJhIHZp
:::ZGVvcyBjdWFkcmFkb3MvdmVydGljYWxlcyAoU2hvcnRzKSwKIyBkb25kZSBlbCBy
:::ZWNvcnRlIDE2MDoxMjggb3JpZ2luYWwgc2Vyw61hIGltcG9zaWJsZToKVkZfU0VH
:::VVJPID0gKCdzY2FsZT0xNjA6MTI4OmZvcmNlX29yaWdpbmFsX2FzcGVjdF9yYXRp
:::bz1kZWNyZWFzZSwnCiAgICAgICAgICAgICAncGFkPTE2MDoxMjg6KG93LWl3KS8y
:::OihvaC1paCkvMix0cmFuc3Bvc2U9Mix2ZmxpcCcpCgoKZGVmIGRlc2Nhcmdhcl9h
:::dmkodXJsLCBkZXN0aW5vLCBjb2xhKToKICAgICIiIlZpZGVvIEFWSSBwYXJhIGVs
:::IHJlcHJvZHVjdG9yIHNoZWlqdSAxLjgiIDEyOHgxNjAuIiIiCiAgICBkZWYgbG9n
:::KG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoK
:::ICAgIGNhcnBldGEgPSBkZXN0aW5vICAgICAgICAgICMgdjIuMzogc2luIHN1YmNh
:::cnBldGFzIHBvciBmb3JtYXRvCiAgICB0bXAgPSBjYXJwZXRhIC8gJ190bXAnCiAg
:::ICBzaHV0aWwucm10cmVlKHRtcCwgaWdub3JlX2Vycm9ycz1UcnVlKQogICAgdG1w
:::Lm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIG8gPSBvcHRz
:::X2Jhc2UodG1wLCBjb2xhKQogICAgIyBQYXJhIHVuYSBwYW50YWxsYSBkZSAxMjh4
:::MTYwIGJhc3RhIGNvbiA0ODBwOiBhaG9ycmEgbXVjaGEgZGVzY2FyZ2EuCiAgICBv
:::Wydmb3JtYXQnXSA9ICgnYmVzdFtoZWlnaHQ8PTQ4MF1bZXh0PW1wNF0vYmVzdFto
:::ZWlnaHQ8PTQ4MF0vJwogICAgICAgICAgICAgICAgICAgJ2J2KltoZWlnaHQ8PTQ4
:::MF0rYmEvYicpCiAgICBvWydtZXJnZV9vdXRwdXRfZm9ybWF0J10gPSAnbXA0Jwog
:::ICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICBpbmZv
:::ID0geWRsLmV4dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPVRydWUpCiAgICBvcmln
:::ZW4gPSBhcmNoaXZvX2ZpbmFsKGluZm8sIHRtcCwgJ21wNCcpCiAgICBpZiBub3Qg
:::b3JpZ2VuOgogICAgICAgIG9yaWdlbiA9IChhcmNoaXZvX2ZpbmFsKGluZm8sIHRt
:::cCwgJ21rdicpCiAgICAgICAgICAgICAgICAgIG9yIGFyY2hpdm9fZmluYWwoaW5m
:::bywgdG1wLCAnd2VibScpKQogICAgaWYgbm90IG9yaWdlbjoKICAgICAgICByYWlz
:::ZSBSdW50aW1lRXJyb3IoJ05vIHNlIGVuY29udHLDsyBlbCB2aWRlbyBkZXNjYXJn
:::YWRvLicpCiAgICBhdmkgPSBjYXJwZXRhIC8gKGxpbXBpYXJfbm9tYnJlKGluZm8u
:::Z2V0KCd0aXRsZScpIG9yICd2aWRlbycpICsgJy5hdmknKQogICAgIyB2Mi43OiBl
:::dGlxdWV0YXMgUklGRiBJTkZPIGRlbnRybyBkZWwgQVZJICh2ZXIgbWV0YV9yaWZm
:::X2luZm8pCiAgICAjIHBhcmEgcXVlIGVsIHZpZGVvIHRhbWJpZW4gbXVlc3RyZSB0
:::aXR1bG8geSBhcnRpc3RhIGRvbmRlIGVsCiAgICAjIHJlcHJvZHVjdG9yIHNlcGEg
:::bGVlcmxhcy4KICAgIG1ldGEgPSBtZXRhX3JpZmZfaW5mbyhpbmZvKQogICAgYmFz
:::ZSA9IFtzdHIoRkZNUEVHKSwgJy15JywgJy1pJywgc3RyKG9yaWdlbiksICctcics
:::ICcxNicsCiAgICAgICAgICAgICctYWNvZGVjJywgJ3BjbV9zMTZsZScsICctYWMn
:::LCAnMicsICctYXInLCAnMjIwNTAnLAogICAgICAgICAgICAnLXBpeF9mbXQnLCAn
:::eXV2ajQyMHAnLCAnLWM6dicsICdtanBlZycsICctcTp2JywgJzInXSArIG1ldGEK
:::ICAgIG9rID0gY29udmVydGlyX2ZmbXBlZyhiYXNlICsgWyctdmYnLCBWRl9TSEVJ
:::SlUsIHN0cihhdmkpXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnQ29udmly
:::dGllbmRvIGEgQVZJIDEyOHgxNjAgKHNoZWlqdSAxLjgiKScsIGNvbGEpCiAgICBp
:::ZiBub3Qgb2s6CiAgICAgICAgbG9nKCdWaWRlbyBjb24gcHJvcG9yY2nDs24gbm8g
:::ZXN0w6FuZGFyOyAnCiAgICAgICAgICAgICdyZWludGVudGFuZG8gZW4gbW9kbyBj
:::b21wYXRpYmxlLi4uJywgJ2F2aXNvJykKICAgICAgICBvayA9IGNvbnZlcnRpcl9m
:::Zm1wZWcoYmFzZSArIFsnLXZmJywgVkZfU0VHVVJPLCBzdHIoYXZpKV0sCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdSZWNvbnZpcnRpZW5kbyBhIEFWSSAx
:::Mjh4MTYwJywgY29sYSkKICAgIGlmIG5vdCBvazoKICAgICAgICByYWlzZSBSdW50
:::aW1lRXJyb3IoJ0ZGbXBlZyBubyBwdWRvIGNyZWFyIGVsIGFyY2hpdm8gQVZJLicp
:::CiAgICBzaHV0aWwucm10cmVlKHRtcCwgaWdub3JlX2Vycm9ycz1UcnVlKQogICAg
:::cmV0dXJuIGluZm8sIGF2aQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBlc3RpbWFjacOz
:::bgpLQlBTX0VTVElNQURPUyA9IHsKICAgICdBQUMnOiAxMjgsICAgICAjIHRlY2hv
:::IGRlbCBmb3JtYXRvCiAgICAnV01BJzogMTI4LAogICAgJ1dBVic6IDE0MTEsICAg
:::ICMgUENNIDQ0LjEga0h6IMK3IDE2IGJpdCDCtyBlc3TDqXJlbwogICAgJ0ZMQUMn
:::OiA5NTAsICAgICMgdMOtcGljbyBkZSBtw7pzaWNhIHByb2NlZGVudGUgZGUgWW91
:::VHViZQogICAgJ0FWSSc6IDE0OTAsICAgICMgfjc4NCBrYnBzIE1KUEVHIDE2ZnBz
:::ICsgNzA2IGticHMgUENNIDIyMDUwIGVzdMOpcmVvCn0KCgpkZWYgZXN0aW1hcl9i
:::eXRlcyhkdXJhY2lvbl9zLCBmb3JtYXRvLCBjYWxpZGFkLCBlbWJlYmVyKToKICAg
:::ICIiIkVzdGltYSBlbCB0YW1hw7FvIGZpbmFsIGVuIGJ5dGVzIChjw6FsY3VsbyBw
:::dXJvLCB0ZXN0ZWFibGUpLiIiIgogICAgaWYgZm9ybWF0byBpbiAoJ01QMycsICdB
:::QUMnLCAnV01BJyk6CiAgICAgICAga2JwcyA9IGludChyZS5zdWIocidbXjAtOV0n
:::LCAnJywgc3RyKGNhbGlkYWQpKSBvciAwKQogICAgICAgIGlmIG5vdCBrYnBzOgog
:::ICAgICAgICAgICBrYnBzID0gS0JQU19FU1RJTUFET1MuZ2V0KGZvcm1hdG8sIDEy
:::OCkKICAgIGVsc2U6CiAgICAgICAga2JwcyA9IEtCUFNfRVNUSU1BRE9TLmdldChm
:::b3JtYXRvLCAxMjgpCiAgICBleHRyYSA9IDEyMF8wMDAgaWYgKGVtYmViZXIgYW5k
:::IGZvcm1hdG8gaW4gKCdBQUMnLCAnTVAzJywgJ0ZMQUMnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnV0FWJykpIGVsc2Ug
:::MAogICAgcmV0dXJuIGR1cmFjaW9uX3MgKiBrYnBzICogMTAwMCAvIDggKyBleHRy
:::YQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBjYWxpZGFkCmRlZiBjbGFzZV9jYWxpZGFk
:::KGV4dCwga2Jwcyk6CiAgICAiIiJDbGFzaWZpY2EgdW4gYXJjaGl2by4gRGV2dWVs
:::dmUgKHRleHRvLCBuaXZlbCkgY29uIG5pdmVsIDA9b2sgMT1tZWRpYSAyPWJhamEu
:::IiIiCiAgICBpZiBleHQgPT0gJy5tcDMnOgogICAgICAgIGlmIGticHMgPj0gMzE1
:::OgogICAgICAgICAgICByZXR1cm4gJzMyMCBrYnBzJywgMAogICAgICAgIGlmIGti
:::cHMgPj0gMjUwOgogICAgICAgICAgICByZXR1cm4gJzI1NiBrYnBzJywgMAogICAg
:::ICAgIGlmIGticHMgPj0gMTg1OgogICAgICAgICAgICByZXR1cm4gJzE5MiBrYnBz
:::JywgMAogICAgICAgIGlmIGticHMgPj0gMTIwOgogICAgICAgICAgICByZXR1cm4g
:::JzEyOCBrYnBzJywgMQogICAgICAgIHJldHVybiBmJ3trYnBzfSBrYnBzIChiYWph
:::KScsIDIKICAgIGlmIGV4dCA9PSAnLm00YSc6CiAgICAgICAgaWYga2JwcyA+PSAx
:::MTU6CiAgICAgICAgICAgIHJldHVybiAnRXhjZWxlbnRlIChBQUMg4omkMTI4aykn
:::LCAwCiAgICAgICAgaWYga2JwcyA+PSA4MjoKICAgICAgICAgICAgcmV0dXJuICc5
:::NiBrYnBzJywgMQogICAgICAgIHJldHVybiBmJ3trYnBzfSBrYnBzIChiYWphKScs
:::IDIKICAgIGlmIGV4dCA9PSAnLndtYSc6CiAgICAgICAgaWYga2JwcyA+PSAxMTU6
:::CiAgICAgICAgICAgIHJldHVybiAnMTI4IGticHMnLCAwCiAgICAgICAgaWYga2Jw
:::cyA+PSA4ODoKICAgICAgICAgICAgcmV0dXJuICc5NiBrYnBzJywgMQogICAgICAg
:::IHJldHVybiBmJ3trYnBzfSBrYnBzIChiYWphKScsIDIKICAgIGlmIGV4dCBpbiAo
:::Jy5mbGFjJywgJy53YXYnKToKICAgICAgICByZXR1cm4gJ1NpbiBww6lyZGlkYScs
:::IDAKICAgIGlmIGV4dCA9PSAnLmF2aSc6CiAgICAgICAgaWYga2JwcyA+PSAxMjAw
:::OgogICAgICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoTUpQRUcrUENNIDEy
:::OHgxNjApJywgMAogICAgICAgIHJldHVybiBmJ3trYnBzfSBrYnBzIChhbGdvIGJh
:::am8pJywgMQogICAgcmV0dXJuIGYne2ticHN9IGticHMnLCAxCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIHRlbWFzCiMgdjIuMjY6IGNsYXZlcyBudWV2YXMgJ3BhbmVsJyAo
:::Y2FiZWNlcmFzIGRlIHRhYmxhKSwgJ3NlbGVjY2lvbicKIyAoZmlsYSBlbGVnaWRh
:::IGRlbCBhcmJvbCBkZSBidXNxdWVkYSksICdjaW50YScgKGxpbmVhIHJvamEgc3Vw
:::ZXJpb3IsCiMgc29sbyBBbGFucyBUb3VjaCkgeSAnbW9ubycgKHRpcG9ncmFmaWEg
:::bW9ub2VzcGFjaWFkYSkuClRFTUFTID0gewogICAgJ09zY3Vybyc6IGRpY3QoCiAg
:::ICAgICAgZm9uZG89JyMxZTFmMjInLCBjYW1wbz0nIzJhMmQzMScsIGNhbXBvX2Jv
:::cmRlPScjM2EzZTQ0JywKICAgICAgICB0ZXh0bz0nI2Q4ZGFkYycsIHRleHRvMj0n
:::IzlhOWZhNCcsCiAgICAgICAgYm90b249JyMzYTNkNDInLCBib3Rvbl9hY3Q9JyM0
:::YTRlNTUnLCBib3Rvbl90eHQ9JyNlOGVhZWMnLAogICAgICAgIGxvZz0nIzE0MTUx
:::OCcsIGxvZ190eHQ9JyNjZmQzZDcnLCBhY2VudG89JyM0ZjljZjknLAogICAgICAg
:::IG9rPScjN2VjOTdmJywgZXJyb3I9JyNlNTczNzMnLCBhdmlzbz0nI2Q4YjY0YScs
:::IHRyb3VnaD0nIzI2MjgyYycsCiAgICAgICAgcGxhY2Vob2xkZXI9JyM3NzdjODIn
:::LCBwYW5lbD0nIzI2MjgyYycsIHNlbGVjY2lvbj0nIzNhNWY4ZicsCiAgICAgICAg
:::Y2ludGE9Tm9uZSwgbW9ubz1GYWxzZSksCiAgICAnQ2xhcm8nOiBkaWN0KAogICAg
:::ICAgIGZvbmRvPScjZjJmM2Y1JywgY2FtcG89JyNmZmZmZmYnLCBjYW1wb19ib3Jk
:::ZT0nI2M0YzhjZCcsCiAgICAgICAgdGV4dG89JyMyNDI3MmEnLCB0ZXh0bzI9JyM2
:::YTcwNzYnLAogICAgICAgIGJvdG9uPScjZTNlNWU4JywgYm90b25fYWN0PScjZDJk
:::NWRhJywgYm90b25fdHh0PScjMjQyNzJhJywKICAgICAgICBsb2c9JyNmZmZmZmYn
:::LCBsb2dfdHh0PScjMmIyZTMxJywgYWNlbnRvPScjMWE2NmQ2JywKICAgICAgICBv
:::az0nIzFlN2UzNCcsIGVycm9yPScjYzYyODI4JywgYXZpc289JyM5YTY3MDAnLCB0
:::cm91Z2g9JyNkZmUxZTQnLAogICAgICAgIHBsYWNlaG9sZGVyPScjOWFhMGE2Jywg
:::cGFuZWw9JyNlM2U1ZTgnLCBzZWxlY2Npb249JyNiY2QyZjAnLAogICAgICAgIGNp
:::bnRhPU5vbmUsIG1vbm89RmFsc2UpLAogICAgIyB2Mi4yNjogcGFsZXRhIENSVC9Q
:::UzEgZGUgVGhlU3dvcmRMYXVuY2hlcgogICAgIyAoY3VyaWZlb3NwcC5naXRodWIu
:::aW8vVGhlU3dvcmRMYXVuY2hlcik6IG5lZ3JvIHB1cm8sIHBhbmVsZXMgY2FzaQog
:::ICAgIyBuZWdyb3MsIGFjZW50byByb2pvIHkgdGlwb2dyYWZpYSBtb25vZXNwYWNp
:::YWRhLiBFbCByb2pvIGRlIGVycm9yCiAgICAjIHNlIGFjbGFyYSB1biBwb2NvICgj
:::ZTA1NTY2KSBwYXJhIHF1ZSBzZSBsZWEgYmllbiBzb2JyZSBuZWdyby4KICAgICdB
:::bGFucyBUb3VjaCc6IGRpY3QoCiAgICAgICAgZm9uZG89JyMwMDAwMDAnLCBjYW1w
:::bz0nIzA4MDgwOCcsIGNhbXBvX2JvcmRlPScjMmEyYTJhJywKICAgICAgICB0ZXh0
:::bz0nI2YwZjBmMCcsIHRleHRvMj0nI2FhYWFhYScsCiAgICAgICAgYm90b249JyMx
:::YTFhMWEnLCBib3Rvbl9hY3Q9JyMzMzMzMzMnLCBib3Rvbl90eHQ9JyNmMGYwZjAn
:::LAogICAgICAgIGxvZz0nIzBhMGEwYScsIGxvZ190eHQ9JyNiYmJiYmInLCBhY2Vu
:::dG89JyNjYzMzNDQnLAogICAgICAgIG9rPScjN2VjOTdmJywgZXJyb3I9JyNlMDU1
:::NjYnLCBhdmlzbz0nI2Q4YjY0YScsIHRyb3VnaD0nIzBkMGQwZCcsCiAgICAgICAg
:::cGxhY2Vob2xkZXI9JyM2NjY2NjYnLCBwYW5lbD0nIzBkMGQwZCcsIHNlbGVjY2lv
:::bj0nI2NjMzM0NCcsCiAgICAgICAgY2ludGE9JyNjYzMzNDQnLCBtb25vPVRydWUp
:::LAp9CgpQTEFDRUhPTERFUl9VUkwgPSAnaHR0cHM6Ly93d3cueW91dHViZS5jb20v
:::d2F0Y2g/dj0uLi4nClBMQUNFSE9MREVSX0JVU1EgPSAoJ0VzY3JpYmUgZWwgbm9t
:::YnJlIGRlIHVuYSBjYW5jacOzbiwgYXJ0aXN0YSBvICcKICAgICAgICAgICAgICAg
:::ICAgICAndmlkZW8uLi4nKQoKRlVFTlRFX1VJID0gKCdTZWdvZSBVSScsIDkpCkZV
:::RU5URV9CVE4gPSAoJ1NlZ29lIFVJJywgMTApCkZVRU5URV9CVE5fRyA9ICgnU2Vn
:::b2UgVUknLCAxMSkKRlVFTlRFX0xPRyA9ICgnQ29uc29sYXMnLCAxMCkKCgppZiBU
:::S19PSzoKCiAgICBjbGFzcyBBcHAodGsuVGspOgogICAgICAgICIiIlZlbnRhbmEg
:::cHJpbmNpcGFsIChkaXNlw7FvIGVzcGVqbyBkZWwgbW9ja3VwOiBncnVwb3Mgb3Nj
:::dXJvcykuIiIiCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIGNvbnN0cnVjY2nDs24KICAgICAgICBkZWYg
:::X19pbml0X18oc2VsZik6CiAgICAgICAgICAgIGlmIGdldGF0dHIoc3lzLCAnZnJv
:::emVuJywgRmFsc2UpOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBz
:::dXBlcigpLl9faW5pdF9fKCkKICAgICAgICAgICAgc2VsZi50aXRsZSgnTXVzaWtB
:::TEFOJykKICAgICAgICAgICAgc2VsZi5nZW9tZXRyeSgnODYweDkyMCcpCiAgICAg
:::ICAgICAgIHNlbGYubWluc2l6ZSg3MDAsIDc5MCkKICAgICAgICAgICAgc2VsZi5j
:::b2xhID0gcXVldWUuUXVldWUoKQogICAgICAgICAgICBzZWxmLl9vY3VwYWRvID0g
:::RmFsc2UKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAg
:::ICAgICAgICAgIHNlbGYuX3RlbWFfYWN0dWFsID0gQUpVU1RFUy5nZXQoJ3RlbWEn
:::LCAnT3NjdXJvJykKICAgICAgICAgICAgaWYgc2VsZi5fdGVtYV9hY3R1YWwgbm90
:::IGluIFRFTUFTOgogICAgICAgICAgICAgICAgc2VsZi5fdGVtYV9hY3R1YWwgPSAn
:::T3NjdXJvJwogICAgICAgICAgICAjIHYyLjI2OiByZXN1bHRhZG9zIGRlIGxhIGJ1
:::c3F1ZWRhIHkgZmFtaWxpYSBtb25vZXNwYWNpYWRhCiAgICAgICAgICAgICMgcGFy
:::YSBlbCB0ZW1hIMKrQWxhbnMgVG91Y2jCuwogICAgICAgICAgICBzZWxmLl9yZXN1
:::bHRhZG9zX2J1c3EgPSBbXQogICAgICAgICAgICBzZWxmLl9mYW1pbGlhX21vbm9f
:::ZmFtID0gc2VsZi5fZmFtaWxpYV9tb25vKCkKCiAgICAgICAgICAgIHNlbGYuX2Vz
:::dGlsbyA9IHR0ay5TdHlsZShzZWxmKQogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9lc3RpbG8udGhlbWVfdXNlKCdjbGFtJykKICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHBhc3MKCiAgICAg
:::ICAgICAgIHNlbGYuX2NvbnN0cnVpcigpCiAgICAgICAgICAgIHNlbGYuX2FwbGlj
:::YXJfdGVtYSgpCiAgICAgICAgICAgIHNlbGYuX2NvbmVjdGFyX2V2ZW50b3MoKQog
:::ICAgICAgICAgICBSRUdJU1RSTy5sb2cgPSBsYW1iZGEgbSwgdD0nYXZpc28nOiBz
:::ZWxmLmNvbGEucHV0KCgnbG9nJywgbSwgdCkpCiAgICAgICAgICAgIHNlbGYuYWZ0
:::ZXIoODAsIHNlbGYuX2JvbWJlYXJfY29sYSkKICAgICAgICAgICAgc2VsZi5hZnRl
:::cigxNTAsIHNlbGYuX2FycmFucXVlKQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBmdWVudGVzICh2Mi4yNikK
:::ICAgICAgICBkZWYgX2ZhbWlsaWFfbW9ubyhzZWxmKToKICAgICAgICAgICAgIiIi
:::RmFtaWxpYSBtb25vZXNwYWNpYWRhIGRpc3BvbmlibGUgcGFyYSBlbCB0ZW1hIEFs
:::YW5zIFRvdWNoLgogICAgICAgICAgICBFbiBXaW5kb3dzIHNlcmEgQ29uc29sYXM7
:::IGVuIExpbnV4LCBsYSBtZWpvciBpbnN0YWxhZGEuIiIiCiAgICAgICAgICAgIGlt
:::cG9ydCB0a2ludGVyLmZvbnQgYXMgdGtmb250CiAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgIGZhbXMgPSBzZXQodGtmb250LmZhbWlsaWVzKHNlbGYpKQog
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcmV0
:::dXJuICdDb3VyaWVyIE5ldycKICAgICAgICAgICAgZm9yIGYgaW4gKCdDb25zb2xh
:::cycsICdTaGFyZSBUZWNoIE1vbm8nLCAnSmV0QnJhaW5zIE1vbm8nLAogICAgICAg
:::ICAgICAgICAgICAgICAgJ0Nhc2NhZGlhIE1vbm8nLCAnQ2FzY2FkaWEgQ29kZScs
:::ICdNZW5sbycsCiAgICAgICAgICAgICAgICAgICAgICAnRGVqYVZ1IFNhbnMgTW9u
:::bycsICdMaWJlcmF0aW9uIE1vbm8nLAogICAgICAgICAgICAgICAgICAgICAgJ05v
:::dG8gU2FucyBNb25vJywgJ0NvdXJpZXIgTmV3Jyk6CiAgICAgICAgICAgICAgICBp
:::ZiBmIGluIGZhbXM6CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGYKICAgICAg
:::ICAgICAgcmV0dXJuICdDb3VyaWVyIE5ldycKCiAgICAgICAgZGVmIF9mdShzZWxm
:::LCByb2w9J3VpJyk6CiAgICAgICAgICAgICIiIkZ1ZW50ZSBkZWwgdGVtYSBhY3R1
:::YWw6IG1vbm9lc3BhY2lhZGEgZW4gQWxhbnMgVG91Y2ggKGNvbW8KICAgICAgICAg
:::ICAgbGEgd2ViIGRlIFRoZVN3b3JkTGF1bmNoZXIpIHkgU2Vnb2UgVUkgZW4gQ2xh
:::cm8vT3NjdXJvLiIiIgogICAgICAgICAgICBpZiBURU1BU1tzZWxmLl90ZW1hX2Fj
:::dHVhbF0uZ2V0KCdtb25vJyk6CiAgICAgICAgICAgICAgICBmYW0gPSBnZXRhdHRy
:::KHNlbGYsICdfZmFtaWxpYV9tb25vX2ZhbScsICdDb25zb2xhcycpCiAgICAgICAg
:::ICAgICAgICB0YW0gPSB7J3VpJzogOSwgJ2J0bic6IDEwLCAnYnRuX2cnOiAxMSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAnbG9nJzogMTB9LmdldChyb2wsIDkpCiAg
:::ICAgICAgICAgICAgICByZXR1cm4gKGZhbSwgdGFtKQogICAgICAgICAgICByZXR1
:::cm4geyd1aSc6IEZVRU5URV9VSSwgJ2J0bic6IEZVRU5URV9CVE4sCiAgICAgICAg
:::ICAgICAgICAgICAgJ2J0bl9nJzogRlVFTlRFX0JUTl9HLCAnbG9nJzogRlVFTlRF
:::X0xPR30uZ2V0KHJvbCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgRlVFTlRFX1VJKQoKICAg
:::ICAgICBkZWYgX2Rlc2NlbmRpZW50ZXMoc2VsZiwgdyk6CiAgICAgICAgICAgIG91
:::dCA9IFtdCiAgICAgICAgICAgIGZvciBjIGluIHcud2luZm9fY2hpbGRyZW4oKToK
:::ICAgICAgICAgICAgICAgIG91dC5hcHBlbmQoYykKICAgICAgICAgICAgICAgIG91
:::dC5leHRlbmQoc2VsZi5fZGVzY2VuZGllbnRlcyhjKSkKICAgICAgICAgICAgcmV0
:::dXJuIG91dAoKICAgICAgICBkZWYgX3JlZ2lzdHJhcl9mdWVudGVzKHNlbGYsIHJh
:::aXo9Tm9uZSk6CiAgICAgICAgICAgICIiIkludmVudGFyaW8gZGUgbG9zIHdpZGdl
:::dHMgcXVlIGxsZXZhbiBmdWVudGUsIHBhcmEgcG9kZXIKICAgICAgICAgICAgY2Ft
:::YmlhciBsYSB0aXBvZ3JhZmlhIGFsIGNhbWJpYXIgZGUgdGVtYSAoQWxhbnMgVG91
:::Y2ggdXNhCiAgICAgICAgICAgIG1vbm9lc3BhY2lhZGEpLiBFbCByb2wgc2UgZGVk
:::dWNlIGRlbCB0YW1hw7FvIGNvbiBlbCBxdWUgc2UKICAgICAgICAgICAgY3JlYXJv
:::biAoOT11aSwgMTA9YnRuLCAxMT1idG5fZykgeSBkZWwgdGlwbyAoVGV4dD1sb2cp
:::LiBMb3MKICAgICAgICAgICAgY29tYm9ib3ggdHRrIHZhbiBhcGFydGUsIHJlZ2lz
:::dHJhZG9zIGEgbWFuby4iIiIKICAgICAgICAgICAgbGlzdGEgPSBnZXRhdHRyKHNl
:::bGYsICdfcmVnX2YnLCBOb25lKQogICAgICAgICAgICBpZiBsaXN0YSBpcyBOb25l
:::OgogICAgICAgICAgICAgICAgbGlzdGEgPSBzZWxmLl9yZWdfZiA9IFtdCiAgICAg
:::ICAgICAgIGZvciB3IGluIHNlbGYuX2Rlc2NlbmRpZW50ZXMocmFpeiBvciBzZWxm
:::KToKICAgICAgICAgICAgICAgIGNscyA9IHcud2luZm9fY2xhc3MoKQogICAgICAg
:::ICAgICAgICAgaWYgY2xzIGluICgnVENvbWJvYm94JywgJ1RyZWV2aWV3JywgJ1Nj
:::cm9sbGJhcicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdQcm9ncmVzc2Jh
:::cicpOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICAgICAgZiA9IHcuY2dldCgnZm9udCcpCiAg
:::ICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAg
:::ICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICB0YW0gPSBOb25lCiAgICAgICAg
:::ICAgICAgICBpZiBpc2luc3RhbmNlKGYsICh0dXBsZSwgbGlzdCkpOgogICAgICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0g
:::aW50KGZbMV0pCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoK
:::ICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gTm9uZQogICAgICAgICAgICAg
:::ICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBtID0gcmUubWF0Y2gocicoPzpc
:::e1tefV0qXH18XFMrKSg/OlxzK1xTKykqXHMrKC0/XGQrKSQnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBzdHIoZikuc3RyaXAoKSkKICAgICAgICAg
:::ICAgICAgICAgICBpZiBtOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBp
:::bnQobS5ncm91cCgxKSkKICAgICAgICAgICAgICAgIGlmIHRhbSBpcyBOb25lOgog
:::ICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICBpZiBj
:::bHMgPT0gJ1RleHQnOgogICAgICAgICAgICAgICAgICAgIHJvbCA9ICdsb2cnCiAg
:::ICAgICAgICAgICAgICBlbGlmIHRhbSA+PSAxMToKICAgICAgICAgICAgICAgICAg
:::ICByb2wgPSAnYnRuX2cnCiAgICAgICAgICAgICAgICBlbGlmIHRhbSA8PSA5Ogog
:::ICAgICAgICAgICAgICAgICAgIHJvbCA9ICd1aScKICAgICAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICAgICAgcm9sID0gJ2J0bicKICAgICAgICAgICAg
:::ICAgIGxpc3RhLmFwcGVuZCgodywgcm9sKSkKCiAgICAgICAgZGVmIF9jb25zdHJ1
:::aXIoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX3dnID0ge30gICAgICAgICAjIHJl
:::ZmVyZW5jaWFzIHBhcmEgZWwgdGVtYQogICAgICAgICAgICBzZWxmLl9idG5zID0g
:::W10gICAgICAgIyBib3RvbmVzIHBsYW5vcyAocGFyYSBob3Zlci90ZW1hKQogICAg
:::ICAgICAgICBzZWxmLl9yZWdfZiA9IFtdICAgICAgIyB3aWRnZXRzIGNvbiBmdWVu
:::dGUgKHBhcmEgY2FtYmlhciB0ZW1hKQogICAgICAgICAgICBtYXJjbyA9IHRrLkZy
:::YW1lKHNlbGYpCiAgICAgICAgICAgIG1hcmNvLnBhY2soZmlsbD0nYm90aCcsIGV4
:::cGFuZD1UcnVlLCBwYWR4PTEwLCBwYWR5PTgpCiAgICAgICAgICAgIHNlbGYuX3dn
:::WydtYXJjbyddID0gbWFyY28KICAgICAgICAgICAgbWFyY28uY29sdW1uY29uZmln
:::dXJlKDAsIHdlaWdodD0xKQoKICAgICAgICAgICAgIyAtLS0gZmlsYSBUZW1hIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQog
:::ICAgICAgICAgICBmMCA9IHRrLkZyYW1lKG1hcmNvKQogICAgICAgICAgICBmMC5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDAsIDYpKQog
:::ICAgICAgICAgICBzZWxmLl93Z1snZjAnXSA9IGYwCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydsYmxfdGVtYSddID0gdGsuTGFiZWwoZjAsIHRleHQ9J1RlbWE6JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNl
:::bGYuX2Z1KCd1aScpKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX3RlbWEnXS5w
:::YWNrKHNpZGU9J2xlZnQnKQogICAgICAgICAgICBzZWxmLmNtYl90ZW1hID0gdHRr
:::LkNvbWJvYm94KAogICAgICAgICAgICAgICAgZjAsIHZhbHVlcz1saXN0KFRFTUFT
:::KSwgc3RhdGU9J3JlYWRvbmx5Jywgd2lkdGg9MTMsCiAgICAgICAgICAgICAgICBm
:::b250PXNlbGYuX2Z1KCd1aScpLCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAgICAg
:::ICAgICAgc2VsZi5jbWJfdGVtYS5zZXQoc2VsZi5fdGVtYV9hY3R1YWwpCiAgICAg
:::ICAgICAgIHNlbGYuY21iX3RlbWEucGFjayhzaWRlPSdsZWZ0JywgcGFkeD0oOCwg
:::MCksIGlwYWR5PTIpCiAgICAgICAgICAgICMgdjIuMjU6IGJvdMOzbiBPcGNpb25l
:::cyAoY2FycGV0YSwgYWN0dWFsaXphci9yZXBhcmFyLAogICAgICAgICAgICAjIGRl
:::c2luc3RhbGFyKS4gSWd1YWwgZW4gV2luZG93cyB5IExpbnV4IChtaXNtYSBhcHAp
:::LgogICAgICAgICAgICBzZWxmLmJ0bl9vcGNpb25lcyA9IHNlbGYuX2JvdG9uKGYw
:::LCAnT3BjaW9uZXMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHNlbGYuX2FicmlyX29wY2lvbmVzKQogICAgICAgICAgICBzZWxm
:::LmJ0bl9vcGNpb25lcy5wYWNrKHNpZGU9J3JpZ2h0JywgaXBhZHk9MykKICAgICAg
:::ICAgICAgIyB2Mi4yNjogY2ludGEgcm9qYSBzdXBlcmlvciwgaW1pdGEgZWwgYm9y
:::ZGUgZGVsIG5hdmJhciBkZQogICAgICAgICAgICAjIFRoZVN3b3JkTGF1bmNoZXI7
:::IHNvbG8gc2UgdmUgZW4gZWwgdGVtYSDCq0FsYW5zIFRvdWNowrsKICAgICAgICAg
:::ICAgc2VsZi5jaW50YSA9IHRrLkZyYW1lKGYwLCBoZWlnaHQ9MiwgYmQ9MCwgaGln
:::aGxpZ2h0dGhpY2tuZXNzPTApCiAgICAgICAgICAgIHNlbGYuX3dnWydjaW50YSdd
:::ID0gc2VsZi5jaW50YQoKICAgICAgICAgICAgIyAtLS0gZ3J1cG86IFVSTCBkZSBZ
:::b3VUdWJlIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAg
:::ICAgICAgICBndSA9IHRrLkxhYmVsRnJhbWUobWFyY28sIHRleHQ9J1VSTCBkZSBZ
:::b3VUdWJlJywgZm9udD1GVUVOVEVfVUksCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ3UuZ3Jp
:::ZChyb3c9MSwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydndSddID0gZ3UKICAgICAgICAgICAgZ3UuY29sdW1uY29u
:::ZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmVudF91cmwgPSB0
:::ay5FbnRyeShndSwgZm9udD1GVUVOVEVfVUksIHJlbGllZj0nZmxhdCcsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVz
:::cz0xKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZ3JpZChyb3c9MCwgY29sdW1u
:::PTAsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICBw
:::YWR4PTgsIHBhZHk9OCwgaXBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fcG9uZXJf
:::cGxhY2Vob2xkZXIoKQogICAgICAgICAgICAjIHYyLjEyOiBib3RvbiBQZWdhciAo
:::cGVnYSBlbCBlbmxhY2UgZGVsIHBvcnRhcGFwZWxlcykgKyBYCiAgICAgICAgICAg
:::IHNlbGYuYnRuX3BlZ2FyID0gc2VsZi5fYm90b24oZ3UsICdQZWdhcicsIHNlbGYu
:::X3BlZ2FyX3VybCkKICAgICAgICAgICAgc2VsZi5idG5fcGVnYXIuZ3JpZChyb3c9
:::MCwgY29sdW1uPTEsIHN0aWNreT0nZScsIHBhZHg9KDAsIDQpLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYu
:::YnRuX3ggPSBzZWxmLl9ib3RvbihndSwgJ1gnLCBzZWxmLl9saW1waWFyX3VybCwg
:::d2lkdGg9MykKICAgICAgICAgICAgc2VsZi5idG5feC5ncmlkKHJvdz0wLCBjb2x1
:::bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oMCwgOCksIGlwYWR5PTMpCgogICAgICAg
:::ICAgICAjIC0tLSBncnVwbzogQnVzY2FyIGVuIFlvdVR1YmUgKHYyLjI2KSAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICAjIEJ1c2NhIHBvciBu
:::b21icmUgY29uIHl0c2VhcmNoIGRlIHl0LWRscCwgc2luIHBlZ2FyIFVSTCBuaQog
:::ICAgICAgICAgICAjIGFicmlyIGVsIG5hdmVnYWRvci4gUmVzdWx0YWRvcyBlbiB0
:::YWJsYTsgc2UgZWxpZ2VuIHVuYSBvCiAgICAgICAgICAgICMgdmFyaWFzIChDdHJs
:::K2NsaWMpIHkgc2UgZGVzY2FyZ2FuIGVuIGNvbGEuCiAgICAgICAgICAgIGdiID0g
:::dGsuTGFiZWxGcmFtZSgKICAgICAgICAgICAgICAgIG1hcmNvLAogICAgICAgICAg
:::ICAgICAgdGV4dD0nQnVzY2FyIGVuIFlvdVR1YmUgKGVzY3JpYmUgZWwgbm9tYnJl
:::IHkgcHVsc2EgQnVzY2FyKScsCiAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1
:::KCd1aScpLCByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ2IuZ3Jp
:::ZChyb3c9MiwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydnYiddID0gZ2IKICAgICAgICAgICAgZ2IuY29sdW1uY29u
:::ZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBmYnUgPSB0ay5GcmFtZShn
:::YikKICAgICAgICAgICAgZmJ1LmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5z
:::cGFuPTIsIHN0aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAg
:::IHBhZHk9KDgsIDQpKQogICAgICAgICAgICBzZWxmLl93Z1snZmJ1J10gPSBmYnUK
:::ICAgICAgICAgICAgZmJ1LmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAg
:::ICAgICAgICAgc2VsZi5lbnRfYnVzcSA9IHRrLkVudHJ5KGZidSwgZm9udD1zZWxm
:::Ll9mdSgndWknKSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQogICAgICAgICAg
:::ICBzZWxmLmVudF9idXNxLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3
:::JywgaXBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IFRydWUK
:::ICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGhfYnVzcSgpCiAgICAgICAgICAgIHNl
:::bGYuYnRuX2J1c2NhciA9IHNlbGYuX2JvdG9uKGZidSwgJ0J1c2NhcicsIHNlbGYu
:::X2FjY2lvbl9idXNjYXIpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c2Nhci5ncmlk
:::KHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywgcGFkeD0oNiwgMCksCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAg
:::IHNlbGYuYnRuX2J1c3FfeCA9IHNlbGYuX2JvdG9uKGZidSwgJ1gnLCBzZWxmLl9s
:::aW1waWFyX2J1c3EsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHdpZHRoPTMpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c3FfeC5ncmlk
:::KHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oNCwgMCksCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAg
:::IGZyZXMgPSB0ay5GcmFtZShnYikKICAgICAgICAgICAgZnJlcy5ncmlkKHJvdz0x
:::LCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J25zZXcnLCBwYWR4PTgs
:::CiAgICAgICAgICAgICAgICAgICAgICBwYWR5PSgwLCA0KSkKICAgICAgICAgICAg
:::c2VsZi5fd2dbJ2ZyZXMnXSA9IGZyZXMKICAgICAgICAgICAgZnJlcy5jb2x1bW5j
:::b25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZyZXMucm93Y29uZmln
:::dXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLnRydl9idXNxID0gdHRr
:::LlRyZWV2aWV3KAogICAgICAgICAgICAgICAgZnJlcywgY29sdW1ucz0oJ3RpdHVs
:::bycsICdjYW5hbCcsICdkdXJhY2lvbicpLAogICAgICAgICAgICAgICAgc2hvdz0n
:::aGVhZGluZ3MnLCBoZWlnaHQ9NSwgc2VsZWN0bW9kZT0nZXh0ZW5kZWQnLAogICAg
:::ICAgICAgICAgICAgc3R5bGU9J1Jlc3VsdGFkb3MuVHJlZXZpZXcnKQogICAgICAg
:::ICAgICBzZWxmLnRydl9idXNxLmhlYWRpbmcoJ3RpdHVsbycsIHRleHQ9J0NhbmNp
:::w7NuIC8gdmlkZW8nKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmhlYWRpbmco
:::J2NhbmFsJywgdGV4dD0nQ2FuYWwnKQogICAgICAgICAgICBzZWxmLnRydl9idXNx
:::LmhlYWRpbmcoJ2R1cmFjaW9uJywgdGV4dD0nRHVyLicpCiAgICAgICAgICAgIHNl
:::bGYudHJ2X2J1c3EuY29sdW1uKCd0aXR1bG8nLCB3aWR0aD0zODAsIGFuY2hvcj0n
:::dycpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29sdW1uKCdjYW5hbCcsIHdp
:::ZHRoPTE1MCwgYW5jaG9yPSd3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RyZXRjaD1GYWxzZSkKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5j
:::b2x1bW4oJ2R1cmFjaW9uJywgd2lkdGg9NjIsIGFuY2hvcj0nY2VudGVyJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RyZXRjaD1GYWxzZSkKICAg
:::ICAgICAgICAgc2VsZi50cnZfYnVzcS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3Rp
:::Y2t5PSduc2V3JykKICAgICAgICAgICAgc2IgPSB0dGsuU2Nyb2xsYmFyKGZyZXMs
:::IG9yaWVudD0ndmVydGljYWwnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgY29tbWFuZD1zZWxmLnRydl9idXNxLnl2aWV3LAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc3R5bGU9J2d4LlZlcnRpY2FsLlRTY3JvbGxiYXInKQog
:::ICAgICAgICAgICBzYi5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSducycp
:::CiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29uZmlndXJlKHlzY3JvbGxjb21t
:::YW5kPXNiLnNldCkKICAgICAgICAgICAgZmFjYyA9IHRrLkZyYW1lKGdiKQogICAg
:::ICAgICAgICBmYWNjLmdyaWQocm93PTIsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIs
:::IHN0aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgICBwYWR5
:::PSgwLCA2KSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2ZhY2MnXSA9IGZhY2MKICAg
:::ICAgICAgICAgc2VsZi5idG5fZGVzY19zZWwgPSBzZWxmLl9ib3RvbihmYWNjLCAn
:::RGVzY2FyZ2FyIHNlbGVjY2lvbmFkYXMnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FjY2lvbl9kZXNjX3NlbGVjY2lv
:::bikKICAgICAgICAgICAgc2VsZi5idG5fZGVzY19zZWwuZ3JpZChyb3c9MCwgY29s
:::dW1uPTAsIHN0aWNreT0ndycsIGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYuYnRu
:::X3VzYXJfcmVzID0gc2VsZi5fYm90b24oZmFjYywgJ1BvbmVyIGVuIGxhIFVSTCcs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5fYWNjaW9uX3VzYXJfcmVzdWx0YWRvKQogICAgICAgICAgICBzZWxmLmJ0bl91
:::c2FyX3Jlcy5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSd3JywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PSg4LCAwKSwgaXBhZHk9
:::MykKICAgICAgICAgICAgc2VsZi5sYmxfYnVzcSA9IHRrLkxhYmVsKAogICAgICAg
:::ICAgICAgICAgZmFjYywgdGV4dD0nQ3RybCtjbGljOiBlbGVnaXIgdmFyaWFzIMK3
:::IGRvYmxlIGNsaWM6ICcKICAgICAgICAgICAgICAgICd2ZXJsYSBlbiBsYSBVUkwn
:::LCBmb250PXNlbGYuX2Z1KCd1aScpLCBhbmNob3I9J2UnKQogICAgICAgICAgICBz
:::ZWxmLmxibF9idXNxLmdyaWQocm93PTAsIGNvbHVtbj0yLCBzdGlja3k9J2UnLCBw
:::YWR4PSg4LCAwKSkKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBGb3JtYXRvIHkg
:::Y2FsaWRhZCAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAg
:::ICAgICAgZ2YgPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdGb3JtYXRvIHkg
:::Y2FsaWRhZCcsIGZvbnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdmLmdy
:::aWQocm93PTMsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT01KQogICAgICAg
:::ICAgICBzZWxmLl93Z1snZ2YnXSA9IGdmCiAgICAgICAgICAgIGdmLmNvbHVtbmNv
:::bmZpZ3VyZSgxLCB3ZWlnaHQ9MSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9m
:::bXQnXSA9IHRrLkxhYmVsKGdmLCB0ZXh0PSdGb3JtYXRvOicsIGZvbnQ9RlVFTlRF
:::X1VJKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2ZtdCddLmdyaWQocm93PTAs
:::IGNvbHVtbj0wLCBzdGlja3k9J3cnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAg
:::ICAgc2VsZi5jbWJfZm9ybWF0byA9IHR0ay5Db21ib2JveCgKICAgICAgICAgICAg
:::ICAgIGdmLCB2YWx1ZXM9W2ZbJ3RleHRvJ10gZm9yIGYgaW4gRk9STUFUT1MudmFs
:::dWVzKCldLAogICAgICAgICAgICAgICAgc3RhdGU9J3JlYWRvbmx5JywgZm9udD1G
:::VUVOVEVfVUksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAgICAgICAgICBzZWxm
:::LmNtYl9mb3JtYXRvLmdyaWQocm93PTAsIGNvbHVtbj0xLCBzdGlja3k9J2V3JywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT01
:::LCBpcGFkeT0yKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2NhbCddID0gdGsu
:::TGFiZWwoZ2YsIHRleHQ9J0NhbGlkYWQ6JywgZm9udD1GVUVOVEVfVUkpCiAgICAg
:::ICAgICAgIHNlbGYuX3dnWydsYmxfY2FsJ10uZ3JpZChyb3c9MSwgY29sdW1uPTAs
:::IHN0aWNreT0ndycsIHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLmNt
:::Yl9jYWxpZGFkID0gdHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAgZ2YsIHN0
:::YXRlPSdyZWFkb25seScsIGZvbnQ9RlVFTlRFX1VJLCBzdHlsZT0nZ3guVENvbWJv
:::Ym94JykKICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZC5ncmlkKHJvdz0xLCBj
:::b2x1bW49MSwgc3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBwYWR4PTgsIHBhZHk9NSwgaXBhZHk9MikKICAgICAgICAgICAgc2Vs
:::Zi5fd2dbJ2xibF9jYXInXSA9IHRrLkxhYmVsKGdmLCB0ZXh0PSdDYXJwZXRhOics
:::IGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2Nhcidd
:::LmdyaWQocm93PTIsIGNvbHVtbj0wLCBzdGlja3k9J3cnLCBwYWR4PTgsIHBhZHk9
:::NSkKICAgICAgICAgICAgZmMgPSB0ay5GcmFtZShnZikKICAgICAgICAgICAgZmMu
:::Z3JpZChyb3c9MiwgY29sdW1uPTEsIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9
:::NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2ZjJ10gPSBmYwogICAgICAgICAgICBm
:::Yy5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYu
:::ZW50X2NhcnBldGEgPSB0ay5FbnRyeShmYywgZm9udD1GVUVOVEVfVUksIHJlbGll
:::Zj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBoaWdobGlnaHR0aGlja25lc3M9MSkKICAgICAgICAgICAgc2VsZi5lbnRfY2Fy
:::cGV0YS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIGlwYWR5PTQp
:::CiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuaW5zZXJ0KDAsIEFKVVNURVNb
:::J2Rlc3Rpbm8nXSkKICAgICAgICAgICAgc2VsZi5idG5fY2FtYmlhciA9IHNlbGYu
:::X2JvdG9uKGZjLCAnQ2FtYmlhci4uLicsIHNlbGYuX2NhbWJpYXJfY2FycGV0YSkK
:::ICAgICAgICAgICAgc2VsZi5idG5fY2FtYmlhci5ncmlkKHJvdz0wLCBjb2x1bW49
:::MSwgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYuYnRuX2Fi
:::cmlyID0gc2VsZi5fYm90b24oZmMsICdBYnJpcicsIHNlbGYuX2FicmlyX2Rlc3Rp
:::bm8sIHdpZHRoPTUpCiAgICAgICAgICAgIHNlbGYuYnRuX2FicmlyLmdyaWQocm93
:::PTAsIGNvbHVtbj0yLCBwYWR4PSg2LCAwKSwgaXBhZHk9MykKCiAgICAgICAgICAg
:::IHNlbGYudmFyX2VtYmViZXIgPSB0ay5Cb29sZWFuVmFyKHZhbHVlPWJvb2woQUpV
:::U1RFUy5nZXQoJ2VtYmViZXInLCBUcnVlKSkpCiAgICAgICAgICAgIHNlbGYuY2hr
:::X2VtYmViZXIgPSB0ay5DaGVja2J1dHRvbigKICAgICAgICAgICAgICAgIGdmLCB0
:::ZXh0PSdFbWJlYmVyIGNhcsOhdHVsYSwgYXJ0aXN0YSB5IMOhbGJ1bScsCiAgICAg
:::ICAgICAgICAgICB2YXJpYWJsZT1zZWxmLnZhcl9lbWJlYmVyLCBmb250PUZVRU5U
:::RV9VSSwgYW5jaG9yPSd3JywKICAgICAgICAgICAgICAgIHJlbGllZj0nZmxhdCcs
:::IGhpZ2hsaWdodHRoaWNrbmVzcz0wLCBiZD0wKQogICAgICAgICAgICBzZWxmLmNo
:::a19lbWJlYmVyLmdyaWQocm93PTMsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J2V3JywgcGFk
:::eD04LCBwYWR5PSgyLCA2KSkKICAgICAgICAgICAgIyB2Mi45OiB2w61hIGFudGkt
:::YmxvcXVlbyAoY29va2llcyBkZWwgbmF2ZWdhZG9yIHNpIFlvdVR1YmUKICAgICAg
:::ICAgICAgIyBwaWRlIHZlcmlmaWNhY2nDs24pCiAgICAgICAgICAgIHNlbGYuX3dn
:::WydsYmxfY29va2llcyddID0gdGsuTGFiZWwoCiAgICAgICAgICAgICAgICBnZiwg
:::dGV4dD0nU2kgWW91VHViZSBibG9xdWVhOicsIGZvbnQ9RlVFTlRFX1VJKQogICAg
:::ICAgICAgICBzZWxmLl93Z1snbGJsX2Nvb2tpZXMnXS5ncmlkKHJvdz00LCBjb2x1
:::bW49MCwgc3RpY2t5PSd3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5jbWJf
:::Y29va2llcyA9IHR0ay5Db21ib2JveCgKICAgICAgICAgICAgICAgIGdmLCB2YWx1
:::ZXM9KFsnQXV0b23DoXRpY28gKHJlY29tZW5kYWRvKSddCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICArIFsnVXNhciBjb29raWVzIGRlICcgKyBuLmNhcGl0YWxp
:::emUoKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZm9yIG4gaW4gTkFW
:::RUdBRE9SRVNfQ09PS0lFU10pLAogICAgICAgICAgICAgICAgc3RhdGU9J3JlYWRv
:::bmx5JywgZm9udD1GVUVOVEVfVUksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAg
:::ICAgICAgICBzZWxmLmNtYl9jb29raWVzLmdyaWQocm93PTQsIGNvbHVtbj0xLCBz
:::dGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBh
:::ZHg9OCwgcGFkeT01LCBpcGFkeT0yKQogICAgICAgICAgICBzZWxmLmNtYl9jb29r
:::aWVzLnNldCgnQXV0b23DoXRpY28gKHJlY29tZW5kYWRvKScpCgogICAgICAgICAg
:::ICAjIC0tLSBncnVwbzogZXN0aW1hY2nDs24gLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBnZSA9IHRrLkxhYmVsRnJh
:::bWUobWFyY28sIHRleHQ9J0VzdGltYWNpw7NuJywgZm9udD1GVUVOVEVfVUksCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9
:::MSkKICAgICAgICAgICAgZ2UuZ3JpZChyb3c9NCwgY29sdW1uPTAsIHN0aWNreT0n
:::ZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydnZSddID0gZ2UKICAg
:::ICAgICAgICAgZ2UuY29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAg
:::ICAgICBzZWxmLmxibF9lc3RpbWFjaW9uID0gdGsuTGFiZWwoCiAgICAgICAgICAg
:::ICAgICBnZSwgdGV4dD0nSW50cm9kdWNlIHVuYSBVUkwgeSBwdWxzYSBFc3RpbWFy
:::LicsCiAgICAgICAgICAgICAgICBmb250PUZVRU5URV9VSSwgYW5jaG9yPSd3JykK
:::ICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5ncmlkKHJvdz0wLCBjb2x1
:::bW49MCwgc3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBwYWR4PTgsIHBhZHk9NikKICAgICAgICAgICAgc2VsZi5idG5fZXN0
:::aW1hciA9IHNlbGYuX2JvdG9uKGdlLCAnRXN0aW1hciB0YW1hbm8nLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fYWNjaW9u
:::X2VzdGltYXIpCiAgICAgICAgICAgIHNlbGYuYnRuX2VzdGltYXIuZ3JpZChyb3c9
:::MCwgY29sdW1uPTEsIHN0aWNreT0nZScsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBwYWR4PTgsIGlwYWR5PTMpCgogICAgICAgICAgICAjIC0tLSBi
:::b3RvbmVzIGdyYW5kZXMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tCiAgICAgICAgICAgIHNlbGYuYnRuX2Rlc2NhcmdhciA9IHNlbGYu
:::X2JvdG9uKG1hcmNvLCAnRGVzY2FyZ2FyIHkgY29udmVydGlyJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fYWNjaW9u
:::X2Rlc2NhcmdhciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZnVlbnRlPUZVRU5URV9CVE5fRywgYWx0bz0yKQogICAgICAgICAg
:::ICBzZWxmLmJ0bl9kZXNjYXJnYXIuZ3JpZChyb3c9NSwgY29sdW1uPTAsIHN0aWNr
:::eT0nZXcnLCBwYWR5PSg3LCA0KSkKICAgICAgICAgICAgc2VsZi5idG5fY29tcHJv
:::YmFyID0gc2VsZi5fYm90b24oCiAgICAgICAgICAgICAgICBtYXJjbywgJ0NvbXBy
:::b2JhciBjYWxpZGFkIGRlIGxhIGNhcnBldGEnLAogICAgICAgICAgICAgICAgc2Vs
:::Zi5fYWNjaW9uX2NvbXByb2JhciwgZnVlbnRlPUZVRU5URV9CVE4pCiAgICAgICAg
:::ICAgIHNlbGYuYnRuX2NvbXByb2Jhci5ncmlkKHJvdz02LCBjb2x1bW49MCwgc3Rp
:::Y2t5PSdldycsIHBhZHk9MykKCiAgICAgICAgICAgICMgLS0tIGVzdGFkbyArIGJh
:::cnJhIGRlIHByb2dyZXNvIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::CiAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkbyA9IHRrLkxhYmVsKG1hcmNvLCB0
:::ZXh0PScnLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgYW5jaG9yPSd3JykKICAgICAgICAgICAgc2VsZi5sYmxf
:::ZXN0YWRvLmdyaWQocm93PTcsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0o
:::NCwgMCkpCiAgICAgICAgICAgIHNlbGYuYmFycmEgPSB0dGsuUHJvZ3Jlc3NiYXIo
:::CiAgICAgICAgICAgICAgICBtYXJjbywgbWF4aW11bT0xMDAsIHN0eWxlPSdneC5I
:::b3Jpem9udGFsLlRQcm9ncmVzc2JhcicpCiAgICAgICAgICAgIHNlbGYuYmFycmEu
:::Z3JpZChyb3c9OCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PSgyLCA0KSkK
:::CiAgICAgICAgICAgICMgLS0tIHJlZ2lzdHJvIChsb2cpIC0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIHNlbGYu
:::dHh0X2xvZyA9IFNjcm9sbGVkVGV4dChtYXJjbywgZm9udD1GVUVOVEVfTE9HLCBo
:::ZWlnaHQ9MTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICByZWxpZWY9J2ZsYXQnLCBiZD0wLCB3cmFwPSd3b3JkJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0YXRlPSdkaXNhYmxlZCcpCiAg
:::ICAgICAgICAgIHNlbGYudHh0X2xvZy5ncmlkKHJvdz05LCBjb2x1bW49MCwgc3Rp
:::Y2t5PSduc2V3JykKICAgICAgICAgICAgbWFyY28ucm93Y29uZmlndXJlKDksIHdl
:::aWdodD0xKQogICAgICAgICAgICBmb3IgdGFnLCBjb25mIGluICgKICAgICAgICAg
:::ICAgICAgICAgICAoJ2luZm8nLCB7fSksCiAgICAgICAgICAgICAgICAgICAgKCdn
:::cmlzJywge30pLAogICAgICAgICAgICAgICAgICAgICgndGl0dWxvJywge30pLAog
:::ICAgICAgICAgICAgICAgICAgICgnb2snLCB7fSksCiAgICAgICAgICAgICAgICAg
:::ICAgKCdhdmlzbycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ2Vycm9yJywg
:::e30pKToKICAgICAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJl
:::KHRhZywgY29uZikKCiAgICAgICAgICAgICMgc2luY3Jvbml6YXIgdmFsb3JlcyBn
:::dWFyZGFkb3MKICAgICAgICAgICAgZm10ID0gQUpVU1RFUy5nZXQoJ2Zvcm1hdG8n
:::LCAnQUFDJykKICAgICAgICAgICAgaWYgZm10IG5vdCBpbiBGT1JNQVRPUzoKICAg
:::ICAgICAgICAgICAgIGZtdCA9ICdBQUMnCiAgICAgICAgICAgIHNlbGYuY21iX2Zv
:::cm1hdG8uc2V0KEZPUk1BVE9TW2ZtdF1bJ3RleHRvJ10pCiAgICAgICAgICAgIHNl
:::bGYuX3JlY2FyZ2FyX2NhbGlkYWRlcyhmbXQsIEFKVVNURVMuZ2V0KCdjYWxpZGFk
:::JykpCiAgICAgICAgICAgIGNvb2tpZXMgPSBzdHIoQUpVU1RFUy5nZXQoJ2Nvb2tp
:::ZXMnLCAnJykgb3IgJycpLnN0cmlwKCkubG93ZXIoKQogICAgICAgICAgICBpZiBj
:::b29raWVzIGluIE5BVkVHQURPUkVTX0NPT0tJRVM6CiAgICAgICAgICAgICAgICBz
:::ZWxmLmNtYl9jb29raWVzLnNldCgnVXNhciBjb29raWVzIGRlICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgY29va2llcy5jYXBpdGFsaXpl
:::KCkpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLmNtYl9j
:::b29raWVzLnNldCgnQXV0b23DoXRpY28gKHJlY29tZW5kYWRvKScpCiAgICAgICAg
:::ICAgICMgcmVnaXN0cmFyIGNvbWJvYm94IHR0ayAoZWwgaW52ZW50YXJpbyBkZSBm
:::dWVudGVzIGxvcyBzYWx0YSkKICAgICAgICAgICAgc2VsZi5fcmVnX2YgKz0gWyh3
:::LCAndWknKSBmb3IgdyBpbgogICAgICAgICAgICAgICAgICAgICAgICAgICAgKHNl
:::bGYuY21iX3RlbWEsIHNlbGYuY21iX2Zvcm1hdG8sCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZCwgc2VsZi5jbWJfY29va2llcyld
:::CiAgICAgICAgICAgICMgdjIuMjY6IGludmVudGFyaW8gZGUgZnVlbnRlcyBkZSBs
:::YSB2ZW50YW5hIHByaW5jaXBhbAogICAgICAgICAgICBzZWxmLl9yZWdpc3RyYXJf
:::ZnVlbnRlcygpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIGhlbHBlcnMgd2lkZ2V0cwogICAgICAgIGRl
:::ZiBfYm90b24oc2VsZiwgcGFkcmUsIHRleHRvLCBjbWQsIHdpZHRoPU5vbmUsIGZ1
:::ZW50ZT1Ob25lLAogICAgICAgICAgICAgICAgICAgYWx0bz0xKToKICAgICAgICAg
:::ICAgaWYgZnVlbnRlIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBmdWVudGUgPSBz
:::ZWxmLl9mdSgnYnRuJykKICAgICAgICAgICAgYiA9IHRrLkJ1dHRvbihwYWRyZSwg
:::dGV4dD10ZXh0bywgY29tbWFuZD1jbWQsIGZvbnQ9ZnVlbnRlLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgIHJlbGllZj0nZmxhdCcsIGJkPTAsIGN1cnNvcj0naGFu
:::ZDInLCBoZWlnaHQ9YWx0bywKICAgICAgICAgICAgICAgICAgICAgICAgICBhY3Rp
:::dmVmb3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZvY3VzPTApCiAgICAgICAgICAg
:::IGlmIHdpZHRoOgogICAgICAgICAgICAgICAgYi5jb25maWd1cmUod2lkdGg9d2lk
:::dGgpCiAgICAgICAgICAgIGIuYmluZCgnPEVudGVyPicsIGxhbWJkYSBlLCB3PWI6
:::IHcuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9VEVNQVNbc2VsZi5fdGVt
:::YV9hY3R1YWxdWydib3Rvbl9hY3QnXSkpCiAgICAgICAgICAgIGIuYmluZCgnPExl
:::YXZlPicsIGxhbWJkYSBlLCB3PWI6IHcuY29uZmlndXJlKAogICAgICAgICAgICAg
:::ICAgYmc9VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdWydib3RvbiddKSkKICAgICAg
:::ICAgICAgc2VsZi5fYnRucy5hcHBlbmQoYikKICAgICAgICAgICAgcmV0dXJuIGIK
:::CiAgICAgICAgZGVmIF9wb25lcl9wbGFjZWhvbGRlcihzZWxmKToKICAgICAgICAg
:::ICAgaWYgbm90IHNlbGYuZW50X3VybC5nZXQoKToKICAgICAgICAgICAgICAgIHNl
:::bGYuX2VuX3BsYWNlaG9sZGVyID0gVHJ1ZQogICAgICAgICAgICAgICAgc2VsZi5l
:::bnRfdXJsLmluc2VydCgwLCBQTEFDRUhPTERFUl9VUkwpCgogICAgICAgIGRlZiBf
:::bGltcGlhcl91cmwoc2VsZik6CiAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxl
:::dGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5mb2N1c19zZXQo
:::KQoKICAgICAgICBkZWYgX3BlZ2FyX3VybChzZWxmKToKICAgICAgICAgICAgIiIi
:::djIuMTI6IHBlZ2EgZW4gZWwgY2FtcG8gbGEgVVJMIGNvcGlhZGEgYWwgcG9ydGFw
:::YXBlbGVzLgogICAgICAgICAgICBTaSBlbCBwb3J0YXBhcGVsZXMgdHJhZSB0ZXh0
:::byBjb24gdW4gZW5sYWNlIGRlbnRybyAocC4gZWouCiAgICAgICAgICAgICdtaXJh
:::IGVzdG8gaHR0cHM6Ly8uLi4nKSwgc2UgcXVlZGEgc29sbyBjb24gZWwgZW5sYWNl
:::LiIiIgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0ZXh0byA9IChz
:::ZWxmLmNsaXBib2FyZF9nZXQoKSBvciAnJykuc3RyaXAoKQogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgdGV4dG8gPSAnJwogICAg
:::ICAgICAgICBpZiBub3QgdGV4dG86CiAgICAgICAgICAgICAgICBzZWxmLl9sb2co
:::J0VsIHBvcnRhcGFwZWxlcyBlc3TDoSB2YWPDrW8gbyBubyB0aWVuZSB0ZXh0by4n
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAg
:::ICAgICByZXR1cm4KICAgICAgICAgICAgbSA9IHJlLnNlYXJjaChyJ2h0dHBzPzov
:::L1teXHMiXCddKycsIHRleHRvLCByZS5JKQogICAgICAgICAgICBpZiBtOgogICAg
:::ICAgICAgICAgICAgdGV4dG8gPSBtLmdyb3VwKDApCiAgICAgICAgICAgIHNlbGYu
:::ZW50X3VybC5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuZW50X3Vy
:::bC5pbnNlcnQoMCwgdGV4dG8pCiAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9s
:::ZGVyID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9s
:::ZGVyKCkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmZvY3VzX3NldCgpCgogICAg
:::ICAgIGRlZiBfcmVzZXRfdXJsKHNlbGYpOgogICAgICAgICAgICAiIiJEZWphIGVs
:::IGNhbXBvIGRlIFVSTCB2YWPDrW8gY29uIHN1IHBsYWNlaG9sZGVyICh0cmFzIHVu
:::IMOpeGl0bykuIiIiCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxldGUoMCwg
:::J2VuZCcpCiAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gVHJ1ZQog
:::ICAgICAgICAgICBzZWxmLl9wb25lcl9wbGFjZWhvbGRlcigpCiAgICAgICAgICAg
:::IHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCgogICAgICAgICMgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGLDunNxdWVkYSAodjIuMjYpCiAg
:::ICAgICAgZGVmIF9wb25lcl9waF9idXNxKHNlbGYpOgogICAgICAgICAgICBpZiBu
:::b3Qgc2VsZi5lbnRfYnVzcS5nZXQoKToKICAgICAgICAgICAgICAgIHNlbGYuX2Vu
:::X3BoX2J1c3EgPSBUcnVlCiAgICAgICAgICAgICAgICBzZWxmLmVudF9idXNxLmlu
:::c2VydCgwLCBQTEFDRUhPTERFUl9CVVNRKQogICAgICAgICAgICAgICAgc2VsZi5f
:::cmVmcmVzY2FyX3BoX2J1c3EoKQoKICAgICAgICBkZWYgX3JlZnJlc2Nhcl9waF9i
:::dXNxKHNlbGYpOgogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5fdGVtYV9hY3R1
:::YWxdCiAgICAgICAgICAgIGlmIGdldGF0dHIoc2VsZiwgJ19lbl9waF9idXNxJywg
:::RmFsc2UpOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5jb25maWd1cmUo
:::Zmc9dFsncGxhY2Vob2xkZXInXSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgIHNlbGYuZW50X2J1c3EuY29uZmlndXJlKGZnPXRbJ3RleHRvJ10pCgog
:::ICAgICAgIGRlZiBfbGltcGlhcl9idXNxKHNlbGYpOgogICAgICAgICAgICBzZWxm
:::LmVudF9idXNxLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5fZW5f
:::cGhfYnVzcSA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9waF9i
:::dXNxKCkKICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5mb2N1c19zZXQoKQoKICAg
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
:::ICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgIGlmIFlUX0RM
:::UCBpcyBOb25lOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCd5dC1kbHAgbm8g
:::ZXN0w6EgaW5zdGFsYWRvLiBFamVjdXRhIGVsICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnaW5zdGFsYWRvciBwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykK
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9pbmljaWFy
:::KHNlbGYuX2hpbG9fYnVzY2FyLCB7J3EnOiBxfSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnQnVzY2FuZG8gZW4gWW91VHViZS4uLicpCgogICAgICAgIGRlZiBf
:::aGlsb19idXNjYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgIiIidjIuMjY6IGJ1
:::c2NhIGVuIFlvdVR1YmUgY29uIHl0c2VhcmNoIGRlIHl0LWRscCAoZmxhdDogdW5h
:::CiAgICAgICAgICAgIHNvbGEgcGV0aWNpb24pIHkgcHVibGljYSAoJ3Jlc3VsdGFk
:::b3MnLCBpdGVtcywgY29uc3VsdGEpLiIiIgogICAgICAgICAgICBjb2xhID0gc2Vs
:::Zi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICBsb2coJ0J1c2NhbmRvIMKrJyArIHN0cihjZmdb
:::J3EnXSlbOjYwXSArICfCuyBlbiBZb3VUdWJlLi4uJywKICAgICAgICAgICAgICAg
:::ICAgICAnZ3JpcycpCiAgICAgICAgICAgICAgICBvID0geydxdWlldCc6IFRydWUs
:::ICdub193YXJuaW5ncyc6IFRydWUsCiAgICAgICAgICAgICAgICAgICAgICdleHRy
:::YWN0X2ZsYXQnOiBUcnVlLCAnc29ja2V0X3RpbWVvdXQnOiAzMCwKICAgICAgICAg
:::ICAgICAgICAgICAgJ2xvZ2dlcic6IFJFR0lTVFJPLCAnc2tpcF9kb3dubG9hZCc6
:::IFRydWV9CiAgICAgICAgICAgICAgICBfYW50aV9ib3QobykKICAgICAgICAgICAg
:::ICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAg
:::ICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8oJ3l0c2VhcmNoMTI6JyAr
:::IHN0cihjZmdbJ3EnXSksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgICAgICBpdGVt
:::cyA9IFtdCiAgICAgICAgICAgICAgICBmb3IgZSBpbiAoaW5mby5nZXQoJ2VudHJp
:::ZXMnKSBvciBbXSk6CiAgICAgICAgICAgICAgICAgICAgdSA9IHN0cihlLmdldCgn
:::dXJsJykgb3IgZS5nZXQoJ3dlYnBhZ2VfdXJsJykgb3IgJycpCiAgICAgICAgICAg
:::ICAgICAgICAgZWlkID0gZS5nZXQoJ2lkJykKICAgICAgICAgICAgICAgICAgICBp
:::ZiB1IGFuZCBub3QgdS5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgIHUgPSAoJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgKHN0cihlaWQpIGlmIGVp
:::ZCBlbHNlIHUpKQogICAgICAgICAgICAgICAgICAgIGVsaWYgbm90IHUgYW5kIGVp
:::ZDoKICAgICAgICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0
:::dWJlLmNvbS93YXRjaD92PScgKyBzdHIoZWlkKQogICAgICAgICAgICAgICAgICAg
:::IGlmIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAgICAgICAgICAg
:::ICAgICAgY29udGludWUKICAgICAgICAgICAgICAgICAgICBkdXIgPSBlLmdldCgn
:::ZHVyYXRpb24nKQogICAgICAgICAgICAgICAgICAgIGl0ZW1zLmFwcGVuZChkaWN0
:::KAogICAgICAgICAgICAgICAgICAgICAgICB1cmw9dSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgdGl0dWxvPXN0cihlLmdldCgndGl0bGUnKSBvciAnPycpWzo5MF0s
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGNhbmFsPXN0cihlLmdldCgnY2hhbm5l
:::bCcpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBvciBlLmdldCgn
:::dXBsb2FkZXInKSBvciAnJylbOjM4XSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ZHVyPShpbnQoZHVyKSBpZiBpc2luc3RhbmNlKGR1ciwgKGludCwgZmxvYXQpKQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFuZCBkdXIgZWxzZSBOb25lKSkp
:::CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBpdGVtc1s6
:::MTJdLCBzdHIoY2ZnWydxJ10pKSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::biBhcyBlOgogICAgICAgICAgICAgICAgbG9nKCdMYSBiw7pzcXVlZGEgZmFsbMOz
:::OiAnICsgc2VsZi5fbXNnX2Vycm9yKGUpLCAnZXJyb3InKQogICAgICAgICAgICAg
:::ICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSk6CiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCdZb3VUdWJlIHBpZGnDsyB2ZXJpZmljYWNpw7NuIGEgbGEgYsO6c3F1
:::ZWRhOiBlbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICfCq1NpIFlvdVR1YmUg
:::YmxvcXVlYTrCuyBlbGlnZSBVc2FyIGNvb2tpZXMgZGUgdHUgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAnbmF2ZWdhZG9yIHkgcmVpbnRlbnRhLicsICdncmlzJykK
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgncmVzdWx0YWRvcycsIFtdLCBzdHIo
:::Y2ZnWydxJ10pKSkKCiAgICAgICAgZGVmIF9tb3N0cmFyX3Jlc3VsdGFkb3Moc2Vs
:::ZiwgaXRlbXMsIGNvbnN1bHRhKToKICAgICAgICAgICAgc2VsZi5fcmVzdWx0YWRv
:::c19idXNxID0gaXRlbXMKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5kZWxldGUo
:::KnNlbGYudHJ2X2J1c3EuZ2V0X2NoaWxkcmVuKCkpCiAgICAgICAgICAgIGZvciBp
:::LCBpdCBpbiBlbnVtZXJhdGUoaXRlbXMpOgogICAgICAgICAgICAgICAgZHVyID0g
:::Zm10X3RpZW0oaXRbJ2R1ciddKSBpZiBpdC5nZXQoJ2R1cicpIGVsc2UgJ+KAlCcK
:::ICAgICAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuaW5zZXJ0KCcnLCAnZW5kJywg
:::aWlkPXN0cihpKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHZhbHVlcz0oaXQuZ2V0KCd0aXR1bG8nLCAnPycpLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBpdC5nZXQoJ2NhbmFsJywgJycp
:::LCBkdXIpKQogICAgICAgICAgICBpZiBpdGVtczoKICAgICAgICAgICAgICAgIHNl
:::bGYuX2xvZyhmJ3tsZW4oaXRlbXMpfSByZXN1bHRhZG9zIHBhcmEgwqt7Y29uc3Vs
:::dGF9wrs6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAnc2VsZWNjaW9uYSB1
:::bmEgKG8gdmFyaWFzIGNvbiBDdHJsK2NsaWMpIHkgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdwdWxzYSDCq0Rlc2NhcmdhciBzZWxlY2Npb25hZGFzwrsuJywg
:::J29rJykKICAgICAgICAgICAgICAgIHNlbGYudHJ2X2J1c3Euc2VsZWN0aW9uX3Nl
:::dCgnMCcpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLl9s
:::b2coJ1NpbiByZXN1bHRhZG9zLiBQcnVlYmEgY29uIG90cmFzIHBhbGFicmFzLics
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKCiAgICAgICAgZGVm
:::IF9maWxhc19zZWxlY2Npb25hZGFzKHNlbGYpOgogICAgICAgICAgICAiIiJVUkxz
:::IGRlIGxhcyBmaWxhcyBlbGVnaWRhcyBkZWwgYXJib2wgZGUgYnVzcXVlZGEuIiIi
:::CiAgICAgICAgICAgIHVybHMgPSBbXQogICAgICAgICAgICBmb3IgaWlkIGluIHNl
:::bGYudHJ2X2J1c3Euc2VsZWN0aW9uKCk6CiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgdXJscy5hcHBlbmQoc2VsZi5fcmVzdWx0YWRvc19i
:::dXNxW2ludChpaWQpXVsndXJsJ10pCiAgICAgICAgICAgICAgICBleGNlcHQgKEtl
:::eUVycm9yLCBJbmRleEVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAg
:::ICAgICBwYXNzCiAgICAgICAgICAgIHJldHVybiB1cmxzCgogICAgICAgIGRlZiBf
:::YWNjaW9uX2Rlc2Nfc2VsZWNjaW9uKHNlbGYpOgogICAgICAgICAgICB1cmxzID0g
:::c2VsZi5fZmlsYXNfc2VsZWNjaW9uYWRhcygpCiAgICAgICAgICAgIGlmIG5vdCB1
:::cmxzOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdTZWxlY2Npb25hIGFudGVz
:::IHVuYSBjYW5jacOzbiBkZSBsYSBsaXN0YSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJyhDdHJsK2NsaWMgcGFyYSB2YXJpYXMpLicsICdhdmlzbycpCiAgICAg
:::ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAg
:::ICAgICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAgc2Vs
:::Zi5fbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvLiBFamVjdXRhIGVsICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnaW5zdGFsYWRvciBwYXJhIGluc3Rh
:::bGFybG8uJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAg
:::ICAgICBuID0gbGVuKHVybHMpCiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2Vs
:::Zi5faGlsb19kZXNjYXJnYXIsIHsnbG90ZSc6IHVybHN9LAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGYnRGVzY2FyZ2FuZG8ge259IGNhbmNpw7NuKGVzKSBkZSBs
:::YSBiw7pzcXVlZGEuLi4nKQoKICAgICAgICBkZWYgX2FjY2lvbl91c2FyX3Jlc3Vs
:::dGFkbyhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgc2VsID0gc2VsZi50cnZf
:::YnVzcS5zZWxlY3Rpb24oKQogICAgICAgICAgICBpZiBub3Qgc2VsOgogICAgICAg
:::ICAgICAgICAgc2VsZi5fbG9nKCdTZWxlY2Npb25hIHVuYSBjYW5jacOzbiBkZSBs
:::YSBsaXN0YSBwcmltZXJvLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2F2
:::aXNvJykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICBpdCA9IHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtpbnQoc2Vs
:::WzBdKV0KICAgICAgICAgICAgZXhjZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwg
:::VmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAg
:::c2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAgICAgc2VsZi5l
:::bnRfdXJsLmluc2VydCgwLCBpdFsndXJsJ10pCiAgICAgICAgICAgIHNlbGYuX2Vu
:::X3BsYWNlaG9sZGVyID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2Fy
:::X3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5fbG9nKCdVUkwgcHVlc3Rh
:::OiAnICsgc3RyKGl0LmdldCgndGl0dWxvJykgb3IgJycpLCAnZ3JpcycpCgogICAg
:::ICAgIGRlZiBfb25fZG9ibGVfY2xpY2tfcmVzKHNlbGYsIF9lPU5vbmUpOgogICAg
:::ICAgICAgICBzZWxmLl9hY2Npb25fdXNhcl9yZXN1bHRhZG8oKQoKICAgICAgICAj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LSB0ZW1hCiAgICAgICAgZGVmIF9hcGxpY2FyX3RlbWEoc2VsZik6CiAgICAgICAg
:::ICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAgICAgdyA9
:::IHNlbGYuX3dnCiAgICAgICAgICAgIHNlbGYuY29uZmlndXJlKGJnPXRbJ2ZvbmRv
:::J10pCiAgICAgICAgICAgIGZvciBub21icmUgaW4gKCdtYXJjbycsICdmMCcsICdn
:::dScsICdnZicsICdmYycsICdnZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdnYicsICdmYnUnLCAnZnJlcycsICdmYWNjJyk6CiAgICAgICAgICAgICAgICB3
:::W25vbWJyZV0uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIGZv
:::ciBsZiBpbiAod1snZ3UnXSwgd1snZ2YnXSwgd1snZ2UnXSwgd1snZ2InXSk6CiAg
:::ICAgICAgICAgICAgICBsZi5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsn
:::dGV4dG8yJ10pCiAgICAgICAgICAgIGZvciBub21icmUgaW4gKCdsYmxfdGVtYScs
:::ICdsYmxfZm10JywgJ2xibF9jYWwnLCAnbGJsX2NhcicpOgogICAgICAgICAgICAg
:::ICAgd1tub21icmVdLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0
:::byddKQogICAgICAgICAgICBzZWxmLmxibF9idXNxLmNvbmZpZ3VyZShiZz10Wydm
:::b25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgc2VsZi5sYmxfZXN0
:::aW1hY2lvbi5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSkK
:::ICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZShiZz10Wydmb25k
:::byddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmNv
:::bmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPXRbJ2NhbXBvJ10sIGZnPXRbJ3Rl
:::eHRvJ10sIGluc2VydGJhY2tncm91bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAg
:::ICAgIGhpZ2hsaWdodGJhY2tncm91bmQ9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAg
:::ICAgICAgICAgIGhpZ2hsaWdodGNvbG9yPXRbJ2FjZW50byddLAogICAgICAgICAg
:::ICAgICAgZGlzYWJsZWRiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sIGRpc2FibGVkZm9y
:::ZWdyb3VuZD10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0
:::YS5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz10WydjYW1wbyddLCBmZz10
:::Wyd0ZXh0byddLCBpbnNlcnRiYWNrZ3JvdW5kPXRbJ3RleHRvJ10sCiAgICAgICAg
:::ICAgICAgICBoaWdobGlnaHRiYWNrZ3JvdW5kPXRbJ2NhbXBvX2JvcmRlJ10sCiAg
:::ICAgICAgICAgICAgICBoaWdobGlnaHRjb2xvcj10WydhY2VudG8nXSkKICAgICAg
:::ICAgICAgc2VsZi5jaGtfZW1iZWJlci5jb25maWd1cmUoCiAgICAgICAgICAgICAg
:::ICBiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0byddLCBhY3RpdmViYWNrZ3JvdW5k
:::PXRbJ2ZvbmRvJ10sCiAgICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRb
:::J3RleHRvJ10sIHNlbGVjdGNvbG9yPXRbJ2NhbXBvJ10pCiAgICAgICAgICAgIGZv
:::ciBiIGluIHNlbGYuX2J0bnM6CiAgICAgICAgICAgICAgICBiLmNvbmZpZ3VyZShi
:::Zz10Wydib3RvbiddLCBmZz10Wydib3Rvbl90eHQnXSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGFjdGl2ZWJhY2tncm91bmQ9dFsnYm90b25fYWN0J10sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRbJ2Jv
:::dG9uX3R4dCddKQogICAgICAgICAgICAjIHYyLjI2OiBjaW50YSByb2phIHN1cGVy
:::aW9yIHNvbG8gZW4gQWxhbnMgVG91Y2gKICAgICAgICAgICAgaWYgdC5nZXQoJ2Np
:::bnRhJyk6CiAgICAgICAgICAgICAgICBzZWxmLmNpbnRhLmNvbmZpZ3VyZShiZz10
:::WydjaW50YSddKQogICAgICAgICAgICAgICAgc2VsZi5jaW50YS5wYWNrKHNpZGU9
:::J2JvdHRvbScsIGZpbGw9J3gnKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAg
:::ICAgICAgc2VsZi5jaW50YS5wYWNrX2ZvcmdldCgpCiAgICAgICAgICAgICMgdjIu
:::MjY6IHRpcG9ncmFmaWEgZGVsIHRlbWEgKG1vbm8gZW4gQWxhbnMgVG91Y2gpCiAg
:::ICAgICAgICAgIGZfbWFwID0geyd1aSc6IHNlbGYuX2Z1KCd1aScpLCAnYnRuJzog
:::c2VsZi5fZnUoJ2J0bicpLAogICAgICAgICAgICAgICAgICAgICAnYnRuX2cnOiBz
:::ZWxmLl9mdSgnYnRuX2cnKSwgJ2xvZyc6IHNlbGYuX2Z1KCdsb2cnKX0KICAgICAg
:::ICAgICAgZm9yIHdkZywgcm9sIGluIGxpc3QoZ2V0YXR0cihzZWxmLCAnX3JlZ19m
:::JywgW10pKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAg
:::ICBpZiB3ZGcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHdkZy5jb25maWd1cmUoZm9udD1mX21hcFtyb2xdKQogICAgICAgICAgICAgICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAg
:::ICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoYmc9dFsnbG9nJ10sIGZnPXRb
:::J2xvZ190eHQnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBp
:::bnNlcnRiYWNrZ3JvdW5kPXRbJ2xvZ190eHQnXSkKICAgICAgICAgICAgc2VsZi50
:::eHRfbG9nLnRhZ19jb25maWd1cmUoJ2luZm8nLCBmb3JlZ3JvdW5kPXRbJ2xvZ190
:::eHQnXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2dy
:::aXMnLCBmb3JlZ3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAgICAgICBzZWxmLnR4
:::dF9sb2cudGFnX2NvbmZpZ3VyZSgndGl0dWxvJywgZm9yZWdyb3VuZD10Wyd0ZXh0
:::byddLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PSgnQ29uc29sYXMnLCAxMCwgJ2JvbGQnKSkKICAgICAgICAgICAgc2VsZi50eHRf
:::bG9nLnRhZ19jb25maWd1cmUoJ29rJywgZm9yZWdyb3VuZD10WydvayddKQogICAg
:::ICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnYXZpc28nLCBmb3Jl
:::Z3JvdW5kPXRbJ2F2aXNvJ10pCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdf
:::Y29uZmlndXJlKCdlcnJvcicsIGZvcmVncm91bmQ9dFsnZXJyb3InXSkKICAgICAg
:::ICAgICAgZXN0ID0gc2VsZi5fZXN0aWxvCiAgICAgICAgICAgIGVzdC5jb25maWd1
:::cmUoJ2d4LlRDb21ib2JveCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgZmll
:::bGRiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sIGJhY2tncm91bmQ9dFsnYm90b24nXSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPXRbJ3RleHRvJ10s
:::IGFycm93Y29sb3I9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBib3JkZXJjb2xvcj10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGxpZ2h0Y29sb3I9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBkYXJrY29sb3I9dFsnY2FtcG9fYm9yZGUnXSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBpbnNlcnRjb2xvcj10Wyd0ZXh0byddKQog
:::ICAgICAgICAgICBlc3QubWFwKCdneC5UQ29tYm9ib3gnLAogICAgICAgICAgICAg
:::ICAgICAgIGZpZWxkYmFja2dyb3VuZD1bKCdyZWFkb25seScsIHRbJ2NhbXBvJ10p
:::XSwKICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPVsoJ3JlYWRvbmx5Jywg
:::dFsndGV4dG8nXSldKQogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdneC5Ib3Jp
:::em9udGFsLlRQcm9ncmVzc2JhcicsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::dHJvdWdoY29sb3I9dFsndHJvdWdoJ10sIGJhY2tncm91bmQ9dFsnYWNlbnRvJ10s
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgYm9yZGVyY29sb3I9dFsnZm9uZG8n
:::XSwgbGlnaHRjb2xvcj10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBkYXJrY29sb3I9dFsnYWNlbnRvJ10pCiAgICAgICAgICAgICMgdjIuMjY6
:::IGVzdGlsbyBkZWwgYXJib2wgZGUgcmVzdWx0YWRvcyBkZSBidXNxdWVkYQogICAg
:::ICAgICAgICBlc3QuY29uZmlndXJlKCdSZXN1bHRhZG9zLlRyZWV2aWV3JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sIGZp
:::ZWxkYmFja2dyb3VuZD10WydjYW1wbyddLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGZvcmVncm91bmQ9dFsndGV4dG8nXSwgcm93aGVpZ2h0PTIyLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJykpCiAgICAgICAg
:::ICAgIGVzdC5jb25maWd1cmUoJ1Jlc3VsdGFkb3MuVHJlZXZpZXcuSGVhZGluZycs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgYmFja2dyb3VuZD10LmdldCgncGFu
:::ZWwnLCB0Wydib3RvbiddKSwKICAgICAgICAgICAgICAgICAgICAgICAgICBmb3Jl
:::Z3JvdW5kPXRbJ3RleHRvJ10sIHJlbGllZj0nZmxhdCcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgZXN0
:::Lm1hcCgnUmVzdWx0YWRvcy5UcmVldmlldycsCiAgICAgICAgICAgICAgICAgICAg
:::YmFja2dyb3VuZD1bKCdzZWxlY3RlZCcsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHQuZ2V0KCdzZWxlY2Npb24nLCB0WydhY2VudG8nXSkpXSwKICAg
:::ICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPVsoJ3NlbGVjdGVkJywgdFsnYm90
:::b25fdHh0J10pXSkKICAgICAgICAgICAgZXN0Lm1hcCgnUmVzdWx0YWRvcy5UcmVl
:::dmlldy5IZWFkaW5nJywKICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPVso
:::J2FjdGl2ZScsIHRbJ2JvdG9uX2FjdCddKV0pCiAgICAgICAgICAgICMgdjIuMjY6
:::IHNjcm9sbGJhciBhIGp1ZWdvIGNvbiBlbCB0ZW1hCiAgICAgICAgICAgIGVzdC5j
:::b25maWd1cmUoJ2d4LlZlcnRpY2FsLlRTY3JvbGxiYXInLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHRyb3VnaGNvbG9yPXRbJ3Ryb3VnaCddLCBiYWNrZ3JvdW5k
:::PXRbJ2JvdG9uJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgYm9yZGVyY29s
:::b3I9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBh
:::cnJvd2NvbG9yPXRbJ3RleHRvJ10sIGxpZ2h0Y29sb3I9dFsnYm90b24nXSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBkYXJrY29sb3I9dFsnYm90b24nXSkKICAg
:::ICAgICAgICAgZXN0Lm1hcCgnZ3guVmVydGljYWwuVFNjcm9sbGJhcicsCiAgICAg
:::ICAgICAgICAgICAgICAgYmFja2dyb3VuZD1bKCdhY3RpdmUnLCB0Wydib3Rvbl9h
:::Y3QnXSldKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gq
:::TGlzdGJveC5iYWNrZ3JvdW5kJywgdFsnY2FtcG8nXSkKICAgICAgICAgICAgc2Vs
:::Zi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guZm9yZWdyb3VuZCcsIHRb
:::J3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYub3B0aW9uX2FkZCgnKlRDb21ib2Jv
:::eCpMaXN0Ym94LmZvbnQnLCBzZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgc2Vs
:::Zi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guc2VsZWN0QmFja2dyb3Vu
:::ZCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0Wydib3Rvbl9hY3QnXSkK
:::ICAgICAgICAgICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3gu
:::c2VsZWN0Rm9yZWdyb3VuZCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0
:::Wydib3Rvbl90eHQnXSkKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNl
:::aG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BoX2J1c3EoKQog
:::ICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWFfb3BjaW9uZXMoKQoKICAgICAg
:::ICBkZWYgX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcihzZWxmKToKICAgICAgICAgICAg
:::dCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICBpZiBzZWxm
:::Ll9lbl9wbGFjZWhvbGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5j
:::b25maWd1cmUoZmc9dFsncGxhY2Vob2xkZXInXSkKICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUoZmc9dFsndGV4
:::dG8nXSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gZXZlbnRvcwogICAgICAgIGRlZiBfY29uZWN0YXJf
:::ZXZlbnRvcyhzZWxmKToKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5iaW5kKCc8
:::PENvbWJvYm94U2VsZWN0ZWQ+PicsIHNlbGYuX29uX3RlbWEpCiAgICAgICAgICAg
:::IHNlbGYuY21iX2Zvcm1hdG8uYmluZCgnPDxDb21ib2JveFNlbGVjdGVkPj4nLCBz
:::ZWxmLl9vbl9mb3JtYXRvKQogICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLmJp
:::bmQoJzw8Q29tYm9ib3hTZWxlY3RlZD4+JywgbGFtYmRhIGU6IHNlbGYuX2d1YXJk
:::YXIoKSkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlci5jb25maWd1cmUoY29t
:::bWFuZD1zZWxmLl9ndWFyZGFyKQogICAgICAgICAgICBzZWxmLmVudF91cmwuYmlu
:::ZCgnPEZvY3VzSW4+Jywgc2VsZi5fb25fZm9jdXNfdXJsX2luKQogICAgICAgICAg
:::ICBzZWxmLmVudF91cmwuYmluZCgnPEZvY3VzT3V0PicsIHNlbGYuX29uX2ZvY3Vz
:::X3VybF9vdXQpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5iaW5kKCc8UmV0dXJu
:::PicsIGxhbWJkYSBlOiBzZWxmLl9hY2Npb25fZGVzY2FyZ2FyKCkpCiAgICAgICAg
:::ICAgICMgdjIuMjY6IGJ1c3F1ZWRhCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3Eu
:::YmluZCgnPEZvY3VzSW4+Jywgc2VsZi5fb25fYnVzcV9pbikKICAgICAgICAgICAg
:::c2VsZi5lbnRfYnVzcS5iaW5kKCc8Rm9jdXNPdXQ+Jywgc2VsZi5fb25fYnVzcV9v
:::dXQpCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuYmluZCgnPFJldHVybj4nLCBs
:::YW1iZGEgZTogc2VsZi5fYWNjaW9uX2J1c2NhcigpKQogICAgICAgICAgICBzZWxm
:::LnRydl9idXNxLmJpbmQoJzxEb3VibGUtMT4nLCBzZWxmLl9vbl9kb2JsZV9jbGlj
:::a19yZXMpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuYmluZCgnPEZvY3Vz
:::T3V0PicsIHNlbGYuX29uX2NhcnBldGFfZXNjcml0YSkKICAgICAgICAgICAgc2Vs
:::Zi5wcm90b2NvbCgnV01fREVMRVRFX1dJTkRPVycsIHNlbGYuX2FsX2NlcnJhcikK
:::ICAgICAgICAgICAgc2VsZi5iaW5kKCc8Q29udHJvbC11PicsIGxhbWJkYSBlOiBz
:::ZWxmLl9hY2Npb25fYWN0dWFsaXphcigpKQogICAgICAgICAgICBzZWxmLmJpbmQo
:::JzxDb250cm9sLWw+JywgbGFtYmRhIGU6IHNlbGYuX2xpbXBpYXJfbG9nKCkpCiAg
:::ICAgICAgICAgIHNlbGYuYmluZCgnPENvbnRyb2wtVT4nLCBsYW1iZGEgZTogc2Vs
:::Zi5fYWNjaW9uX2FjdHVhbGl6YXIoKSkKCiAgICAgICAgZGVmIF9vbl9mb2N1c191
:::cmxfaW4oc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGlmIHNlbGYuX2VuX3Bs
:::YWNlaG9sZGVyOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgw
:::LCAnZW5kJykKICAgICAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0g
:::RmFsc2UKICAgICAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRl
:::cigpCgogICAgICAgIGRlZiBfb25fZm9jdXNfdXJsX291dChzZWxmLCBfZT1Ob25l
:::KToKICAgICAgICAgICAgaWYgbm90IHNlbGYuZW50X3VybC5nZXQoKToKICAgICAg
:::ICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gVHJ1ZQogICAgICAgICAg
:::ICAgICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICAgICAg
:::c2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKCiAgICAgICAgZGVmIF9vbl90
:::ZW1hKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBzZWxmLl90ZW1hX2FjdHVh
:::bCA9IHNlbGYuY21iX3RlbWEuZ2V0KCkKICAgICAgICAgICAgQUpVU1RFU1sndGVt
:::YSddID0gc2VsZi5fdGVtYV9hY3R1YWwKICAgICAgICAgICAgZ3VhcmRhcl9hanVz
:::dGVzKCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNhcl90ZW1hKCkKCiAgICAgICAg
:::ZGVmIF9vbl9mb3JtYXRvKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBmbXQg
:::PSBzZWxmLl9mbXRfYWN0dWFsKCkKICAgICAgICAgICAgc2VsZi5fcmVjYXJnYXJf
:::Y2FsaWRhZGVzKGZtdCkKICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAg
:::ICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKAogICAgICAgICAg
:::ICAgICAgdGV4dD0nSW50cm9kdWNlIHVuYSBVUkwgeSBwdWxzYSBFc3RpbWFyLics
:::CiAgICAgICAgICAgICAgICBmZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ3Rl
:::eHRvJ10pCgogICAgICAgIGRlZiBfZm10X2FjdHVhbChzZWxmKToKICAgICAgICAg
:::ICAgdGV4dG8gPSBzZWxmLmNtYl9mb3JtYXRvLmdldCgpCiAgICAgICAgICAgIGZv
:::ciBjbGF2ZSwgZiBpbiBGT1JNQVRPUy5pdGVtcygpOgogICAgICAgICAgICAgICAg
:::aWYgZlsndGV4dG8nXSA9PSB0ZXh0bzoKICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4gY2xhdmUKICAgICAgICAgICAgcmV0dXJuICdBQUMnCgogICAgICAgIGRlZiBf
:::cmVjYXJnYXJfY2FsaWRhZGVzKHNlbGYsIGNsYXZlX2ZtdCwgY2FsaWRhZF9wcmV2
:::aWE9Tm9uZSk6CiAgICAgICAgICAgIGYgPSBGT1JNQVRPU1tjbGF2ZV9mbXRdCiAg
:::ICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWRbJ3ZhbHVlcyddID0gZlsnY2FsaWRh
:::ZGVzJ10KICAgICAgICAgICAgaWYgY2FsaWRhZF9wcmV2aWEgYW5kIGNhbGlkYWRf
:::cHJldmlhIGluIGZbJ2NhbGlkYWRlcyddOgogICAgICAgICAgICAgICAgc2VsZi5j
:::bWJfY2FsaWRhZC5zZXQoY2FsaWRhZF9wcmV2aWEpCiAgICAgICAgICAgIGVsc2U6
:::CiAgICAgICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLnNldChmWydkZWZlY3Rv
:::J10pCiAgICAgICAgICAgIEFKVVNURVNbJ2Zvcm1hdG8nXSA9IGNsYXZlX2ZtdAog
:::ICAgICAgICAgICBBSlVTVEVTWydjYWxpZGFkJ10gPSBzZWxmLmNtYl9jYWxpZGFk
:::LmdldCgpCgogICAgICAgIGRlZiBfZ3VhcmRhcihzZWxmKToKICAgICAgICAgICAg
:::QUpVU1RFU1snZm9ybWF0byddID0gc2VsZi5fZm10X2FjdHVhbCgpCiAgICAgICAg
:::ICAgIEFKVVNURVNbJ2NhbGlkYWQnXSA9IHNlbGYuY21iX2NhbGlkYWQuZ2V0KCkK
:::ICAgICAgICAgICAgQUpVU1RFU1snZW1iZWJlciddID0gYm9vbChzZWxmLnZhcl9l
:::bWJlYmVyLmdldCgpKQogICAgICAgICAgICBBSlVTVEVTWydkZXN0aW5vJ10gPSBz
:::ZWxmLmVudF9jYXJwZXRhLmdldCgpLnN0cmlwKCkKICAgICAgICAgICAgdmFsID0g
:::c2VsZi5jbWJfY29va2llcy5nZXQoKQogICAgICAgICAgICBBSlVTVEVTWydjb29r
:::aWVzJ10gPSAoJycgaWYgdmFsLnN0YXJ0c3dpdGgoJ0F1dG9tw6F0aWNvJykgZWxz
:::ZQogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdmFsLnJlcGxhY2Uo
:::J1VzYXIgY29va2llcyBkZSAnLCAnJykKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIC5zdHJpcCgpLmxvd2VyKCkpCiAgICAgICAgICAgIGd1YXJkYXJf
:::YWp1c3RlcygpCgogICAgICAgIGRlZiBfb25fY2FycGV0YV9lc2NyaXRhKHNlbGYs
:::IF9lPU5vbmUpOgogICAgICAgICAgICBwID0gUGF0aChvcy5wYXRoLmV4cGFuZHZh
:::cnMoCiAgICAgICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmdldCgpLnN0cmlw
:::KCkuc3RyaXAoJyInKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::IHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAg
:::ICAgICAgQUpVU1RFU1snZGVzdGlubyddID0gc3RyKHApCiAgICAgICAgICAgICAg
:::ICBndWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvciBh
:::cyBlOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKGYnTm8gc2UgcHVkbyB1c2Fy
:::IGVzYSBjYXJwZXRhOiB7ZX0nLCAnZXJyb3InKQoKICAgICAgICBkZWYgX2NhbWJp
:::YXJfY2FycGV0YShzZWxmKToKICAgICAgICAgICAgYWN0dWFsID0gc2VsZi5lbnRf
:::Y2FycGV0YS5nZXQoKS5zdHJpcCgpIG9yIEFKVVNURVNbJ2Rlc3Rpbm8nXQogICAg
:::ICAgICAgICBudWV2YSA9IGZpbGVkaWFsb2cuYXNrZGlyZWN0b3J5KAogICAgICAg
:::ICAgICAgICAgdGl0bGU9J0VsaWdlIGxhIGNhcnBldGEgZG9uZGUgZ3VhcmRhciBs
:::YXMgZGVzY2FyZ2FzJywKICAgICAgICAgICAgICAgIGluaXRpYWxkaXI9YWN0dWFs
:::IGlmIG9zLnBhdGguaXNkaXIoYWN0dWFsKSBlbHNlIHN0cihQYXRoLmhvbWUoKSkp
:::CiAgICAgICAgICAgIGlmIG5vdCBudWV2YToKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBQYXRoKG51ZXZhKS5t
:::a2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAgICAgICAgIGV4
:::Y2VwdCBPU0Vycm9yIGFzIGU6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNo
:::b3dlcnJvcignQ2FycGV0YSBubyB2w6FsaWRhJywgc3RyKGUpKQogICAgICAgICAg
:::ICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZGVsZXRl
:::KDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgw
:::LCBudWV2YSkKICAgICAgICAgICAgQUpVU1RFU1snZGVzdGlubyddID0gbnVldmEK
:::ICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAgICAgc2VsZi5f
:::bG9nKCdDYXJwZXRhIGRlIGd1YXJkYWRvOiAnICsgbnVldmEsICdncmlzJykKCiAg
:::ICAgICAgZGVmIF9hYnJpcl9kZXN0aW5vKHNlbGYpOgogICAgICAgICAgICBwID0g
:::UGF0aChvcy5wYXRoLmV4cGFuZHZhcnMoCiAgICAgICAgICAgICAgICBzZWxmLmVu
:::dF9jYXJwZXRhLmdldCgpLnN0cmlwKCkuc3RyaXAoJyInKSkpCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlz
:::dF9vaz1UcnVlKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAg
:::ICAgICAgIHBhc3MKICAgICAgICAgICAgYWJyaXJfY2FycGV0YShwKQoKICAgICAg
:::ICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBvcGNpb25l
:::cyAodjIuMjUsIGFtYm9zIFNPKQogICAgICAgIGRlZiBfYWJyaXJfb3BjaW9uZXMo
:::c2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdfd2luX29wJywg
:::Tm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBub3QgTm9uZSBhbmQgdy53aW5mb19l
:::eGlzdHMoKToKICAgICAgICAgICAgICAgIHcuZGVpY29uaWZ5KCkKICAgICAgICAg
:::ICAgICAgIHcubGlmdCgpCiAgICAgICAgICAgICAgICB3LmZvY3VzX2ZvcmNlKCkK
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0ID0gVEVNQVNbc2Vs
:::Zi5fdGVtYV9hY3R1YWxdCiAgICAgICAgICAgIHcgPSB0ay5Ub3BsZXZlbChzZWxm
:::KQogICAgICAgICAgICBzZWxmLl93aW5fb3AgPSB3CiAgICAgICAgICAgIHNlbGYu
:::X29wX3dnID0geydsYWJlbHNfdCc6IFtdLCAnbGFiZWxzXzInOiBbXX0KICAgICAg
:::ICAgICAgdy50aXRsZSgnT3BjaW9uZXMgZGUgTXVzaWtBTEFOJykKICAgICAgICAg
:::ICAgdy5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgdy5yZXNp
:::emFibGUoRmFsc2UsIEZhbHNlKQogICAgICAgICAgICB3LnRyYW5zaWVudChzZWxm
:::KQogICAgICAgICAgICBtYXJjbyA9IHRrLkZyYW1lKHcsIGJnPXRbJ2ZvbmRvJ10p
:::CiAgICAgICAgICAgIG1hcmNvLnBhY2soZmlsbD0nYm90aCcsIGV4cGFuZD1UcnVl
:::LCBwYWR4PTE0LCBwYWR5PTEyKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbWFy
:::Y28nXSA9IG1hcmNvCgogICAgICAgICAgICBsID0gdGsuTGFiZWwobWFyY28sIHRl
:::eHQ9J09wY2lvbmVzJywgZm9udD1zZWxmLl9mdSgnYnRuX2cnKSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGFuY2hvcj0ndycpCiAgICAgICAgICAgIGwucGFjayhh
:::bmNob3I9J3cnKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzX3QnXS5h
:::cHBlbmQobCkKICAgICAgICAgICAgbCA9IHRrLkxhYmVsKG1hcmNvLCBhbmNob3I9
:::J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgdGV4dD1mJ011c2lrQUxBTiB2e0FQUF9WfSAgIMK3ICAgcHJv
:::Z3JhbWEgZW46ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZid7QVBQ
:::X0RJUn0nKQogICAgICAgICAgICBsLnBhY2soYW5jaG9yPSd3JywgcGFkeT0oMiwg
:::MTApKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQo
:::bCkKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBEZXNjYXJnYXMgLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ2QgPSB0
:::ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdEZXNjYXJnYXMnLCBmb250PXNlbGYu
:::X2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVm
:::PSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdkLnBhY2soZmlsbD0neCcsIHBh
:::ZHk9NSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2dkJ10gPSBnZAogICAgICAg
:::ICAgICBzZWxmLl9vcF9sYmxfY2FycGV0YSA9IHRrLkxhYmVsKGdkLCBhbmNob3I9
:::J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScp
:::KQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfY2FycGV0YS5ncmlkKHJvdz0wLCBj
:::b2x1bW49MCwgY29sdW1uc3Bhbj0zLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9KDgsIDIpKQog
:::ICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzX3QnXS5hcHBlbmQoc2VsZi5f
:::b3BfbGJsX2NhcnBldGEpCiAgICAgICAgICAgIGZvcCA9IHRrLkZyYW1lKGdkLCBi
:::Zz10Wydmb25kbyddKQogICAgICAgICAgICBmb3AuZ3JpZChyb3c9MSwgY29sdW1u
:::PTAsIGNvbHVtbnNwYW49Mywgc3RpY2t5PSdldycsIHBhZHg9OCwKICAgICAgICAg
:::ICAgICAgICAgICAgcGFkeT0oMiwgNCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dn
:::Wydmb3AnXSA9IGZvcAogICAgICAgICAgICBzZWxmLl9ib3Rvbihmb3AsICdBYnJp
:::ciBjYXJwZXRhIGRlIG3DunNpY2EnLAogICAgICAgICAgICAgICAgICAgICAgICBz
:::ZWxmLl9vcF9hYnJpcl9jYXJwZXRhKS5ncmlkKHJvdz0wLCBjb2x1bW49MCwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBzdGlja3k9J3cnLCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLl9ib3Rvbihm
:::b3AsICdDYW1iaWFyIGNhcnBldGEgZGUgZGVzY2FyZ2FzLi4uJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5fb3BfY2FtYmlhcl9jYXJwZXRhKS5ncmlkKHJv
:::dz0wLCBjb2x1bW49MSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0ndycsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PSg4
:::LCAwKSwgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5fYm90b24oZm9wLCAnUmVz
:::dGFibGVjZXIgY2FycGV0YSBwb3IgZGVmZWN0bycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIHNlbGYuX29wX3Jlc2V0X2NhcnBldGEpLmdyaWQocm93PTEsIGNvbHVt
:::bj0wLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGNvbHVtbnNwYW49MiwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J3cnLCBpcGFkeT0z
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHBhZHk9KDgsIDApKQogICAgICAgICAgICBsID0gdGsuTGFiZWwoZ2Qs
:::IGFuY2hvcj0ndycsIGp1c3RpZnk9J2xlZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICB0ZXh0PSdMYSBtw7pzaWNhIHNlIGd1YXJkYSBk
:::aXJlY3RhbWVudGUgZW4gZXNhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2NhcnBldGEsIHNpbiBzdWJjYXJwZXRhcy4nKQogICAgICAgICAgICBsLmdy
:::aWQocm93PTIsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNreT0ndycsIHBh
:::ZHg9OCwKICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDgpKQogICAgICAgICAg
:::ICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQobCkKCiAgICAgICAgICAg
:::ICMgLS0tIGdydXBvOiBQcm9ncmFtYSAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ3AgPSB0ay5MYWJlbEZyYW1lKG1h
:::cmNvLCB0ZXh0PSdQcm9ncmFtYScsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkK
:::ICAgICAgICAgICAgZ3AucGFjayhmaWxsPSd4JywgcGFkeT01KQogICAgICAgICAg
:::ICBzZWxmLl9vcF93Z1snZ3AnXSA9IGdwCiAgICAgICAgICAgIHNlbGYuX29wX2xi
:::bF9pbnN0ID0gdGsuTGFiZWwoZ3AsIGFuY2hvcj0ndycsIGp1c3RpZnk9J2xlZnQn
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHdyYXBs
:::ZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJykpCiAgICAgICAgICAgIHNlbGYuX29wX2xi
:::bF9pbnN0LmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSdldycsIHBhZHg9
:::OCwgcGFkeT0oOCwgMikpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydsYWJlbHNf
:::MiddLmFwcGVuZChzZWxmLl9vcF9sYmxfaW5zdCkKICAgICAgICAgICAgZnByID0g
:::dGsuRnJhbWUoZ3AsIGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIGZwci5ncmlk
:::KHJvdz0xLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J3cnLCBwYWR4
:::PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDQpKQogICAgICAgICAg
:::ICBzZWxmLl9vcF93Z1snZnByJ10gPSBmcHIKICAgICAgICAgICAgc2VsZi5fYm90
:::b24oZnByLCAnQWN0dWFsaXphciAvIHJlcGFyYXIgcHJvZ3JhbWEuLi4nLAogICAg
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcGNpb25lc19yZWluc3RhbGFyKS5n
:::cmlkKHJvdz0wLCBjb2x1bW49MCwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J3cnLCBpcGFkeT0z
:::KQogICAgICAgICAgICBsID0gdGsuTGFiZWwoZ3AsIGFuY2hvcj0ndycsIGp1c3Rp
:::Znk9J2xlZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICB0ZXh0PSdBYnJlIGVsIGluc3RhbGFkb3IgZW4gdW5hIHZlbnRhbmEgbnVldmE6
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2J1c2NhIHZlcnNpb25l
:::cyBudWV2YXMsIGluc3RhbGEgbG8gcXVlICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2ZhbHRlICh5dC1kbHAsIEZGbXBlZy4uLikgeSByZXBhcmEgbG9z
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2ljb25vcyB5IGVsIGNv
:::bWFuZG8uIEVzdGEgdmVudGFuYSBzZSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdjaWVycmEgeSBlbCBwcm9ncmFtYSBzZSBhYnJlIGRlIG51ZXZvICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3NvbG8uJykKICAgICAgICAg
:::ICAgbC5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9
:::J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICBwYWR5PSgyLCA4KSkKICAg
:::ICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGwpCgogICAg
:::ICAgICAgICAjIC0tLSBncnVwbzogRGVzaW5zdGFsYXIgKFNJRU1QUkUgZWwgw7ps
:::dGltbykgLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBneiA9IHRrLkxhYmVs
:::RnJhbWUobWFyY28sIHRleHQ9J0Rlc2luc3RhbGFyJywgZm9udD1zZWxmLl9mdSgn
:::dWknKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29s
:::aWQnLCBiZD0xKQogICAgICAgICAgICBnei5wYWNrKGZpbGw9J3gnLCBwYWR5PSg1
:::LCAwKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2d6J10gPSBnegogICAgICAg
:::ICAgICBiZGVzID0gdGsuQnV0dG9uKGd6LCB0ZXh0PSdEZXNpbnN0YWxhciBNdXNp
:::a0FMQU4uLi4nLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbW1hbmQ9
:::c2VsZi5fb3BjaW9uZXNfZGVzaW5zdGFsYXIsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZm9udD1zZWxmLl9mdSgnYnRuJyksIHJlbGllZj0nZmxhdCcsIGJk
:::PTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY3Vyc29yPSdoYW5kMics
:::IGJnPScjYTAzMDMwJywgZmc9JyNmZmZmZmYnLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGFjdGl2ZWJhY2tncm91bmQ9JyNjMDQzNDMnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGFjdGl2ZWZvcmVncm91bmQ9JyNmZmZmZmYnLCB0
:::YWtlZm9jdXM9MCkKICAgICAgICAgICAgYmRlcy5ncmlkKHJvdz0wLCBjb2x1bW49
:::MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PSg4LCAyKSwKICAgICAgICAgICAg
:::ICAgICAgICAgIGlwYWR5PTMsIGlwYWR4PTgpCiAgICAgICAgICAgIGJkZXMuYmlu
:::ZCgnPEVudGVyPicsIGxhbWJkYSBlLCBiPWJkZXM6IGIuY29uZmlndXJlKGJnPScj
:::YzA0MzQzJykpCiAgICAgICAgICAgIGJkZXMuYmluZCgnPExlYXZlPicsIGxhbWJk
:::YSBlLCBiPWJkZXM6IGIuY29uZmlndXJlKGJnPScjYTAzMDMwJykpCiAgICAgICAg
:::ICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAgICAgICAgIHR4dF9iID0g
:::KCdCb3JyYSBlbCBwcm9ncmFtYSB5IHN1cyBkYXRvcyAoaW5jbHVpZG9zIHN1ICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdQeXRob24geSBzdSBGRm1wZWcgcG9y
:::dMOhdGlsZXMpIHkgZWwgaW5zdGFsYWRvciAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnLmJhdC4gVHUgbcO6c2ljYSBkZXNjYXJnYWRhIE5PIHNlIHRvY2EuJykK
:::ICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHR4dF9iID0gKCdCb3Jy
:::YSBlbCBwcm9ncmFtYSwgZWwgaW5zdGFsYWRvciwgZWwgaWNvbm8gZGVsICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdlc2NyaXRvcmlvLCBsYSBlbnRyYWRhIGRl
:::bCBtZW7DuiwgZWwgY29tYW5kbyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAn
:::wqttdXNpa2FsYW7CuyB5IGxvcyBhanVzdGVzLiBUdSBtw7pzaWNhIGRlc2Nhcmdh
:::ZGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgJ05PIHNlIHRvY2EuJykKICAg
:::ICAgICAgICAgbCA9IHRrLkxhYmVsKGd6LCBhbmNob3I9J3cnLCBqdXN0aWZ5PSds
:::ZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBm
:::b250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4
:::dD10eHRfYikKICAgICAgICAgICAgbC5ncmlkKHJvdz0xLCBjb2x1bW49MCwgY29s
:::dW1uc3Bhbj0yLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAg
:::ICBwYWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18y
:::J10uYXBwZW5kKGwpCgogICAgICAgICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQog
:::ICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWFfb3BjaW9uZXMoKQogICAgICAg
:::ICAgICAjIHYyLjI2OiByZWdpc3RyYXIgbGFzIGZ1ZW50ZXMgZGUgZXN0YSB2ZW50
:::YW5hIHBhcmEgZWwgY2FtYmlvCiAgICAgICAgICAgICMgZGUgdGVtYSBlbiB2aXZv
:::CiAgICAgICAgICAgIHNlbGYuX3JlZ2lzdHJhcl9mdWVudGVzKHcpCgogICAgICAg
:::IGRlZiBfb3BfcmVmcmVzY2FyKHNlbGYpOgogICAgICAgICAgICB3ID0gZ2V0YXR0
:::cihzZWxmLCAnX3dpbl9vcCcsIE5vbmUpCiAgICAgICAgICAgIGlmIHcgaXMgTm9u
:::ZSBvciBub3Qgdy53aW5mb19leGlzdHMoKToKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICBzZWxmLl9vcF9sYmxfY2FycGV0YS5jb25maWd1cmUoCiAg
:::ICAgICAgICAgICAgICB0ZXh0PSdDYXJwZXRhIGRlIGRlc2NhcmdhcyBhY3R1YWw6
:::XG4nCiAgICAgICAgICAgICAgICAgICAgICsgc3RyKEFKVVNURVMuZ2V0KCdkZXN0
:::aW5vJywgJycpKSkKICAgICAgICAgICAgaW5zdCA9IHNlbGYuX3J1dGFfaW5zdGFs
:::YWRvcigpCiAgICAgICAgICAgIHNlbGYuX29wX2xibF9pbnN0LmNvbmZpZ3VyZSgK
:::ICAgICAgICAgICAgICAgIHRleHQ9J0luc3RhbGFkb3I6ICcgKyAoaW5zdCBpZiBp
:::bnN0IGVsc2UgJ25vIGVuY29udHJhZG8nKSkKCiAgICAgICAgZGVmIF9vcF9hYnJp
:::cl9jYXJwZXRhKHNlbGYpOgogICAgICAgICAgICBzZWxmLl9hYnJpcl9kZXN0aW5v
:::KCkKICAgICAgICAgICAgc2VsZi5fb3BfcmVmcmVzY2FyKCkKCiAgICAgICAgZGVm
:::IF9vcF9jYW1iaWFyX2NhcnBldGEoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX2Nh
:::bWJpYXJfY2FycGV0YSgpCiAgICAgICAgICAgIHNlbGYuX29wX3JlZnJlc2Nhcigp
:::CgogICAgICAgIGRlZiBfb3BfcmVzZXRfY2FycGV0YShzZWxmKToKICAgICAgICAg
:::ICAgcG9yX2RlZmVjdG8gPSBfZGVzdGlub19wb3JfZGVmZWN0bygpCiAgICAgICAg
:::ICAgIEFKVVNURVNbJ2Rlc3Rpbm8nXSA9IHN0cihwb3JfZGVmZWN0bykKICAgICAg
:::ICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAgICAgc2VsZi5lbnRfY2Fy
:::cGV0YS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBl
:::dGEuaW5zZXJ0KDAsIHN0cihwb3JfZGVmZWN0bykpCiAgICAgICAgICAgIHNlbGYu
:::X2xvZygnQ2FycGV0YSBkZSBndWFyZGFkbyByZXN0YWJsZWNpZGE6ICcKICAgICAg
:::ICAgICAgICAgICAgICAgICsgc3RyKHBvcl9kZWZlY3RvKSwgJ2dyaXMnKQogICAg
:::ICAgICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQoKICAgICAgICBkZWYgX2FwbGlj
:::YXJfdGVtYV9vcGNpb25lcyhzZWxmKToKICAgICAgICAgICAgdyA9IGdldGF0dHIo
:::c2VsZiwgJ193aW5fb3AnLCBOb25lKQogICAgICAgICAgICBpZiB3IGlzIE5vbmUg
:::b3Igbm90IHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAg
:::ICAgICB3ZyA9IGdldGF0dHIoc2VsZiwgJ19vcF93ZycsIHt9KQogICAgICAgICAg
:::ICBmb3IgayBpbiAoJ21hcmNvJywgJ2dkJywgJ2dwJywgJ2d6JywgJ2ZvcCcsICdm
:::cHInKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB3
:::Z1trXS5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAg
:::ICAgICBmb3IgayBpbiAoJ2dkJywgJ2dwJywgJ2d6Jyk6CiAgICAgICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICAgICAgd2dba10uY29uZmlndXJlKGJnPXRb
:::J2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAg
:::IGZvciBsYmwgaW4gd2cuZ2V0KCdsYWJlbHNfdCcsICgpKToKICAgICAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBsYmwuY29uZmlndXJlKGJnPXRb
:::J2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAg
:::Zm9yIGxibCBpbiB3Zy5nZXQoJ2xhYmVsc18yJywgKCkpOgogICAgICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGxibC5jb25maWd1cmUoYmc9dFsn
:::Zm9uZG8nXSwgZmc9dFsndGV4dG8yJ10pCiAgICAgICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKCiAgICAgICAgZGVm
:::IF9ydXRhX2luc3RhbGFkb3Ioc2VsZik6CiAgICAgICAgICAgIHAgPSBzdHIoQUpV
:::U1RFUy5nZXQoJ2luc3RhbGFkb3InKSBvciAnJykuc3RyaXAoKQogICAgICAgICAg
:::ICBpZiBwIGFuZCBQYXRoKHApLmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgIHJl
:::dHVybiBwCiAgICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAg
:::ICAgICAgIGZvciBkIGluIChQYXRoLmhvbWUoKSAvICdEb3dubG9hZHMnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgIFBhdGguaG9tZSgpIC8gJ0Rlc2Nhcmdhcycs
:::IFBhdGguaG9tZSgpKToKICAgICAgICAgICAgICAgICAgICBjID0gZCAvICdEZXNj
:::YXJnYWRvck11c2ljYS5iYXQnCiAgICAgICAgICAgICAgICAgICAgaWYgYy5pc19m
:::aWxlKCk6CiAgICAgICAgICAgICAgICAgICAgICAgIHJldHVybiBzdHIoYykKICAg
:::ICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGMgPSBQYXRoLmhvbWUoKSAv
:::ICdNdXNpa0FMQU4uc2gnCiAgICAgICAgICAgICAgICBpZiBjLmlzX2ZpbGUoKToK
:::ICAgICAgICAgICAgICAgICAgICByZXR1cm4gc3RyKGMpCiAgICAgICAgICAgIHJl
:::dHVybiBOb25lCgogICAgICAgIGRlZiBfYnVzY2FyX3Rlcm1pbmFsKHNlbGYpOgog
:::ICAgICAgICAgICBmb3IgdCBpbiAoJ3F0ZXJtaW5hbCcsICdrb25zb2xlJywgJ2du
:::b21lLXRlcm1pbmFsJywKICAgICAgICAgICAgICAgICAgICAgICd4ZmNlNC10ZXJt
:::aW5hbCcsICdtYXRlLXRlcm1pbmFsJywgJ2x4dGVybWluYWwnLAogICAgICAgICAg
:::ICAgICAgICAgICAgJ3Rlcm1pbmF0b3InLCAnYWxhY3JpdHR5JywgJ2tpdHR5Jywg
:::J3RpbGl4JywgJ3h0ZXJtJywKICAgICAgICAgICAgICAgICAgICAgICd4LXRlcm1p
:::bmFsLWVtdWxhdG9yJyk6CiAgICAgICAgICAgICAgICBwID0gc2h1dGlsLndoaWNo
:::KHQpCiAgICAgICAgICAgICAgICBpZiBwOgogICAgICAgICAgICAgICAgICAgIHJl
:::dHVybiBwCiAgICAgICAgICAgIHJldHVybiBOb25lCgogICAgICAgIGRlZiBfb3Bj
:::aW9uZXNfcmVpbnN0YWxhcihzZWxmKToKICAgICAgICAgICAgaW5zdCA9IHNlbGYu
:::X3J1dGFfaW5zdGFsYWRvcigpCiAgICAgICAgICAgIGlmIG5vdCBpbnN0OgogICAg
:::ICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAg
:::ICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICAg
:::ICAnTm8gZW5jdWVudHJvIGVsIGluc3RhbGFkb3IgZGUgTXVzaWtBTEFOLlxuXG4n
:::CiAgICAgICAgICAgICAgICAgICAgKyAoJ1Z1ZWx2ZSBhIGRlc2NhcmdhciBlbCBh
:::cmNoaXZvICcKICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNp
:::Y2EuYmF0LicKICAgICAgICAgICAgICAgICAgICAgICBpZiBvcy5uYW1lID09ICdu
:::dCcgZWxzZQogICAgICAgICAgICAgICAgICAgICAgICdWdWVsdmUgYSBpbnN0YWxh
:::cmxvIGNvbiBlbCBjb21hbmRvIGRlIHVuIHNvbG8gJwogICAgICAgICAgICAgICAg
:::ICAgICAgICdwYXNvIGRlIGxhIHDDoWdpbmEgZGVsIHByb3llY3RvLicpKQogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHIgPSBtZXNzYWdlYm94LmFz
:::a3llc25vKAogICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywK
:::ICAgICAgICAgICAgICAgICdTZSBhYnJpcsOhIGVsIGluc3RhbGFkb3IgZW4gdW5h
:::IHZlbnRhbmEgbnVldmE6XG4nCiAgICAgICAgICAgICAgICArIGluc3QgKyAnXG5c
:::bicKICAgICAgICAgICAgICAgICdDb21wcnVlYmEgc2kgaGF5IHZlcnNpw7NuIG51
:::ZXZhLCBpbnN0YWxhIGxvIHF1ZSBmYWx0ZSB5ICcKICAgICAgICAgICAgICAgICdy
:::ZXBhcmEgZWwgcHJvZ3JhbWEuIEFsIHRlcm1pbmFyLCBNdXNpa0FMQU4gc2UgYWJy
:::ZSBkZSAnCiAgICAgICAgICAgICAgICAnbnVldm8geSBlc3RhIHZlbnRhbmEgc2Ug
:::Y2llcnJhLlxuXG7Cv0NvbnRpbnVhcj8nKQogICAgICAgICAgICBpZiBub3QgcjoK
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICAgICAg
:::c3VicHJvY2Vzcy5Qb3BlbihbJ2NtZCcsICcvYycsICdzdGFydCcsICcnLCBpbnN0
:::XSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNsb3NlX2Zk
:::cz1UcnVlKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAg
:::ICB0ZXJtID0gc2VsZi5fYnVzY2FyX3Rlcm1pbmFsKCkKICAgICAgICAgICAgICAg
:::ICAgICBpZiBub3QgdGVybToKICAgICAgICAgICAgICAgICAgICAgICAgbWVzc2Fn
:::ZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnQWN0
:::dWFsaXphciAvIHJlcGFyYXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J05vIHNlIGVuY29udHLDsyBuaW5ndW5hIHRlcm1pbmFsLiDDgWJyZWxvICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdkZXNkZSB0dSB0ZXJtaW5hbDpcbiAg
:::YmFzaCAiJyArIGluc3QgKyAnIicpCiAgICAgICAgICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICAgICAgICAgIG9yZGVuID0gKCdiYXNoICIkMCI7IHJj
:::PSQ/OyBpZiBbICRyYyAtbmUgMCBdOyB0aGVuICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnZWNobzsgcmVhZCAtciAtcCAiW011c2lrQUxBTl0gUHVsc2Eg
:::RW50ZXIgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICdwYXJhIGNlcnJh
:::ciBlc3RhIHZlbnRhbmEuLi4iIF87IGZpOyAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2V4aXQgJHJjJykKICAgICAgICAgICAgICAgICAgICBpZiBQYXRo
:::KHRlcm0pLm5hbWUgPT0gJ2dub21lLXRlcm1pbmFsJzoKICAgICAgICAgICAgICAg
:::ICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbdGVybSwgJy0tJywgJ2Jhc2gnLCAn
:::LWMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBv
:::cmRlbiwgaW5zdF0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAgICAgICAgICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICBzdWJwcm9jZXNzLlBvcGVu
:::KFt0ZXJtLCAnLWUnLCAnYmFzaCcsICctYycsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIG9yZGVuLCBpbnN0XSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGFydF9uZXdfc2Vzc2lvbj1U
:::cnVlKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAg
:::ICAgICAgICBtZXNzYWdlYm94LnNob3dlcnJvcignQWN0dWFsaXphciAvIHJlcGFy
:::YXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ05vIHNl
:::IHB1ZG8gYWJyaXIgZWwgaW5zdGFsYWRvcjogJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgKyBzdHIoZSkpCiAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgc2VsZi5kZXN0cm95KCkKICAgICAgICAgICAgb3MuX2V4
:::aXQoMCkKCiAgICAgICAgZGVmIF9vcGNpb25lc19kZXNpbnN0YWxhcihzZWxmKToK
:::ICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgICAgICAgICAg
:::YmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRBJykgb3Igc3RyKAogICAgICAg
:::ICAgICAgICAgICAgIFBhdGguaG9tZSgpIC8gJ0FwcERhdGEnIC8gJ1JvYW1pbmcn
:::KQogICAgICAgICAgICAgICAgZGV0YWxsZSA9ICgnIMK3IEVsIHByb2dyYW1hIHkg
:::c3VzIGRhdG9zOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc3RyKFBh
:::dGgoYmFzZSkgLyAnTXVzaWtBTEFOJykKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgKyAnIChpbmNsdXllIHN1IFB5dGhvbiB5IHN1IEZGbXBlZyBwb3J0w6F0aWxl
:::cyknKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgZGV0YWxsZSA9
:::ICgnIMK3IEVsIHByb2dyYW1hOiAnICsgc3RyKEFQUF9ESVIpICsKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ1xuIMK3IEVsIGluc3RhbGFkb3I6ICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgKyBzdHIoc2VsZi5fcnV0YV9pbnN0YWxhZG9y
:::KCkKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgb3IgUGF0aC5ob21l
:::KCkgLyAnTXVzaWtBTEFOLnNoJykgKwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnXG4gwrcgRWwgaWNvbm8gZGVsIGVzY3JpdG9yaW8geSBsYSBlbnRyYWRhIGRl
:::bCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdtZW7DuiBkZSBhcGxpY2Fj
:::aW9uZXMnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdcbiDCtyBFbCBjb21h
:::bmRvIMKrbXVzaWthbGFuwrsgKGZpc2ggeSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICd+Ly5sb2NhbC9iaW4pJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnXG4gwrcgTG9zIGFqdXN0ZXMgZ3VhcmRhZG9zJykKICAgICAgICAgICAgciA9
:::IG1lc3NhZ2Vib3guYXNreWVzbm8oCiAgICAgICAgICAgICAgICAnRGVzaW5zdGFs
:::YXIgTXVzaWtBTEFOJywKICAgICAgICAgICAgICAgICfCv1NlZ3VybyBxdWUgcXVp
:::ZXJlcyBERVNJTlNUQUxBUiBNdXNpa0FMQU4/XG5cbicKICAgICAgICAgICAgICAg
:::ICdTZSBlbGltaW5hcsOhOlxuJyArIGRldGFsbGUgKyAnXG5cbicKICAgICAgICAg
:::ICAgICAgICdUdSBtw7pzaWNhIGRlc2NhcmdhZGEgTk8gc2UgdG9jYS4gRXN0YSB2
:::ZW50YW5hIHNlIGNlcnJhcsOhICcKICAgICAgICAgICAgICAgICdhbCB0ZXJtaW5h
:::cjsgcGFyYSB2b2x2ZXIgYSB1c2FyIGVsIHByb2dyYW1hLCBpbnN0w6FsYWxvICcK
:::ICAgICAgICAgICAgICAgICdkZSBudWV2byBjb21vIGxhIHByaW1lcmEgdmV6Llxu
:::XG7Cv0NvbnRpbnVhcj8nKQogICAgICAgICAgICBpZiBub3QgcjoKICAgICAgICAg
:::ICAgICAgIHJldHVybgogICAgICAgICAgICBmYWxsb3MgPSBfZGVzaW5zdGFsYXJf
:::cHJvZ3JhbWEoKQogICAgICAgICAgICBpZiBmYWxsb3MgYW5kIG9zLm5hbWUgIT0g
:::J250JzoKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd3dhcm5pbmcoCiAg
:::ICAgICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFkbyAoY29uIGF2aXNvcyknLAog
:::ICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4gc2UgaGEgZGVzaW5zdGFsYWRv
:::LCBwZXJvIG5vIHNlIHB1ZGllcm9uICcKICAgICAgICAgICAgICAgICAgICAnYm9y
:::cmFyIGVzdG9zIGFyY2hpdm9zIChiw7NycmFsb3MgYSBtYW5vIHNpIHF1aWVyZXMp
:::OlxuXG4nCiAgICAgICAgICAgICAgICAgICAgKyAnXG4nLmpvaW4oJyDCtyAnICsg
:::ZiBmb3IgZiBpbiBmYWxsb3NbOjhdKSkKICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2luZm8oCiAgICAgICAgICAgICAgICAg
:::ICAgJ0Rlc2luc3RhbGFkbycsCiAgICAgICAgICAgICAgICAgICAgJ011c2lrQUxB
:::TiBzZSBoYSBkZXNpbnN0YWxhZG8uXG5cbsKhSGFzdGEgcHJvbnRvIScpCiAgICAg
:::ICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAgICAgICAgIF9saW1w
:::aWV6YV9kaWZlcmlkYV93aW5kb3dzKCkKICAgICAgICAgICAgc2VsZi5kZXN0cm95
:::KCkKICAgICAgICAgICAgb3MuX2V4aXQoMCkKCiAgICAgICAgZGVmIF9hbF9jZXJy
:::YXIoc2VsZik6CiAgICAgICAgICAgIGlmIHNlbGYuX29jdXBhZG8gYW5kIG5vdCBt
:::ZXNzYWdlYm94LmFza29rY2FuY2VsKAogICAgICAgICAgICAgICAgICAgICdTYWxp
:::cicsICdIYXkgdW5hIHRhcmVhIGVuIGN1cnNvLiAnCiAgICAgICAgICAgICAgICAg
:::ICAgJ8K/U2VndXJvIHF1ZSBxdWllcmVzIHNhbGlyPycpOgogICAgICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgpCgogICAgICAgICMg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::IHJlZ2lzdHJvIChsb2cpCiAgICAgICAgZGVmIF9sb2coc2VsZiwgbXNnLCB0YWc9
:::J2luZm8nKToKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0
:::ZT0nbm9ybWFsJykKICAgICAgICAgICAgbl9saW5lYXMgPSBpbnQoc2VsZi50eHRf
:::bG9nLmluZGV4KCdlbmQtMWMnKS5zcGxpdCgnLicpWzBdKQogICAgICAgICAgICBp
:::ZiBuX2xpbmVhcyA+IDkwMDoKICAgICAgICAgICAgICAgIHNlbGYudHh0X2xvZy5k
:::ZWxldGUoJzEuMCcsICcyMDAuMCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5p
:::bnNlcnQoJ2VuZCcsIHN0cihtc2cpICsgJ1xuJywgdGFnKQogICAgICAgICAgICBz
:::ZWxmLnR4dF9sb2cuc2VlKCdlbmQnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cu
:::Y29uZmlndXJlKHN0YXRlPSdkaXNhYmxlZCcpCgogICAgICAgIGRlZiBfbGltcGlh
:::cl9sb2coc2VsZik6CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUo
:::c3RhdGU9J25vcm1hbCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5kZWxldGUo
:::JzEuMCcsICdlbmQnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJl
:::KHN0YXRlPSdkaXNhYmxlZCcpCgogICAgICAgIGRlZiBfYm9tYmVhcl9jb2xhKHNl
:::bGYpOgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aGlsZSBUcnVl
:::OgogICAgICAgICAgICAgICAgICAgIGV2ID0gc2VsZi5jb2xhLmdldF9ub3dhaXQo
:::KQogICAgICAgICAgICAgICAgICAgIHRpcG8gPSBldlswXQogICAgICAgICAgICAg
:::ICAgICAgIGlmIHRpcG8gPT0gJ2xvZyc6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHNlbGYuX2xvZyhldlsxXSwgZXZbMl0pCiAgICAgICAgICAgICAgICAgICAgZWxp
:::ZiB0aXBvID09ICdwcm9nJzoKICAgICAgICAgICAgICAgICAgICAgICAgcGN0LCB0
:::ZXh0byA9IGV2WzFdLCBldlsyXQogICAgICAgICAgICAgICAgICAgICAgICBpZiBw
:::Y3QgaXMgTm9uZToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFy
:::cmEuc3RvcCgpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJh
:::LmNvbmZpZ3VyZShtb2RlPSdpbmRldGVybWluYXRlJykKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuYmFycmEuc3RhcnQoNjApCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxm
:::LmJhcnJhLnN0b3AoKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5i
:::YXJyYS5jb25maWd1cmUobW9kZT0nZGV0ZXJtaW5hdGUnKQogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUodmFsdWU9bWF4KDAs
:::IG1pbigxMDAsIHBjdCkpKQogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmxi
:::bF9lc3RhZG8uY29uZmlndXJlKHRleHQ9dGV4dG8pCiAgICAgICAgICAgICAgICAg
:::ICAgZWxpZiB0aXBvID09ICdlc3RpbWFjaW9uJzoKICAgICAgICAgICAgICAgICAg
:::ICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5jb25maWd1cmUoCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICB0ZXh0PWV2WzFdLCBmZz1URU1BU1tzZWxmLl90ZW1h
:::X2FjdHVhbF1bJ2FjZW50byddKQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlw
:::byA9PSAncmVzdWx0YWRvcyc6CiAgICAgICAgICAgICAgICAgICAgICAgICMgdjIu
:::MjY6IGxsZWdhbiBsb3MgcmVzdWx0YWRvcyBkZSBsYSBidXNxdWVkYQogICAgICAg
:::ICAgICAgICAgICAgICAgICBzZWxmLl9tb3N0cmFyX3Jlc3VsdGFkb3MoZXZbMV0s
:::IGV2WzJdKQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAncHJlZ3Vu
:::dGFyJzoKICAgICAgICAgICAgICAgICAgICAgICAgIyB2Mi4xNDogZWwgaGlsbyBk
:::ZSBkZXNjYXJnYSBwaWRlIHVuYSBkZWNpc2lvbiBhbAogICAgICAgICAgICAgICAg
:::ICAgICAgICAjIHVzdWFyaW8gKHJlaW50ZW50YXIgY29uIGNhbGlkYWQgbWFzIGJh
:::amEpLiBMYQogICAgICAgICAgICAgICAgICAgICAgICAjIHJlc3B1ZXN0YSB2aWFq
:::YSBwb3IgbGEgY29sYSBxdWUgdHJhZSBlbCBldmVudG8uCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIF8sIHRpdHVsbywgdGV4dG8sIHJlc3AgPSBldgogICAgICAgICAg
:::ICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBy
:::ID0gbWVzc2FnZWJveC5hc2t5ZXNubyh0aXR1bG8sIHRleHRvKQogICAgICAgICAg
:::ICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgciA9IEZhbHNlCiAgICAgICAgICAgICAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlc3AucHV0X25vd2FpdChi
:::b29sKHIpKQogICAgICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICAg
:::ICAgICAgIGVsaWYgdGlwbyA9PSAnZmluJzoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgc2VsZi5fZmluX3RhcmVhKGV2WzFdLCBldlsyXSwgZXZbM10gaWYgbGVuKGV2
:::KSA+IDMgZWxzZSAnJykKICAgICAgICAgICAgZXhjZXB0IHF1ZXVlLkVtcHR5Ogog
:::ICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBzZWxmLmFmdGVyKDgwLCBz
:::ZWxmLl9ib21iZWFyX2NvbGEpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRhcmVhcwogICAgICAgIGRl
:::ZiBfaGFiaWxpdGFyX2FjY2lvbmVzKHNlbGYsIG9uKToKICAgICAgICAgICAgZXN0
:::YWRvID0gJ25vcm1hbCcgaWYgb24gZWxzZSAnZGlzYWJsZWQnCiAgICAgICAgICAg
:::IGZvciBiIGluIChzZWxmLmJ0bl9kZXNjYXJnYXIsIHNlbGYuYnRuX2NvbXByb2Jh
:::ciwKICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYnRuX2VzdGltYXIsIHNlbGYu
:::YnRuX2NhbWJpYXIsIHNlbGYuYnRuX2FicmlyLAogICAgICAgICAgICAgICAgICAg
:::ICAgc2VsZi5idG5fcGVnYXIsIHNlbGYuYnRuX3gsIHNlbGYuYnRuX29wY2lvbmVz
:::LAogICAgICAgICAgICAgICAgICAgICAgc2VsZi5idG5fYnVzY2FyLCBzZWxmLmJ0
:::bl9idXNxX3gsCiAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJ0bl9kZXNjX3Nl
:::bCwgc2VsZi5idG5fdXNhcl9yZXMpOgogICAgICAgICAgICAgICAgYi5jb25maWd1
:::cmUoc3RhdGU9ZXN0YWRvLCBjdXJzb3I9J2hhbmQyJyBpZiBvbiBlbHNlICdhcnJv
:::dycpCgogICAgICAgIGRlZiBfaW5pY2lhcihzZWxmLCBvYmpldGl2bywgY2ZnLCB0
:::ZXh0byk6CiAgICAgICAgICAgIGlmIHNlbGYuX29jdXBhZG86CiAgICAgICAgICAg
:::ICAgICBzZWxmLl9sb2coJ1lhIGhheSB1bmEgdGFyZWEgZW4gY3Vyc287IGVzcGVy
:::YSBhIHF1ZSB0ZXJtaW5lLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2F2
:::aXNvJykKICAgICAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgICAgICBz
:::ZWxmLl9vY3VwYWRvID0gVHJ1ZQogICAgICAgICAgICBzZWxmLl9oYWJpbGl0YXJf
:::YWNjaW9uZXMoRmFsc2UpCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25m
:::aWd1cmUodGV4dD10ZXh0bykKICAgICAgICAgICAgdGhyZWFkaW5nLlRocmVhZCh0
:::YXJnZXQ9b2JqZXRpdm8sIGFyZ3M9KGNmZywpLCBkYWVtb249VHJ1ZSkuc3RhcnQo
:::KQogICAgICAgICAgICByZXR1cm4gVHJ1ZQoKICAgICAgICBkZWYgX2Zpbl90YXJl
:::YShzZWxmLCB0aXBvLCBvaywgbWVuc2FqZT0nJyk6CiAgICAgICAgICAgIHNlbGYu
:::X29jdXBhZG8gPSBGYWxzZQogICAgICAgICAgICBzZWxmLl9oYWJpbGl0YXJfYWNj
:::aW9uZXMoVHJ1ZSkKICAgICAgICAgICAgc2VsZi5iYXJyYS5zdG9wKCkKICAgICAg
:::ICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0nZGV0ZXJtaW5hdGUnKQog
:::ICAgICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZSh2YWx1ZT0wKQogICAgICAg
:::ICAgICBpZiB0aXBvID09ICdkZXNjYXJnYScgYW5kIG9rOgogICAgICAgICAgICAg
:::ICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQogICAg
:::ICAgICAgICAgICAgIyBMYSBkZXNjYXJnYSBmdWUgYmllbjogc2UgbGltcGlhIGxh
:::IFVSTCBwYXJhIGxhIHNpZ3VpZW50ZS4KICAgICAgICAgICAgICAgIHNlbGYuX3Jl
:::c2V0X3VybCgpCiAgICAgICAgICAgIGVsaWYgbm90IG9rOgogICAgICAgICAgICAg
:::ICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdUZXJtaW5hZG8gY29u
:::IGVycm9yZXMuJykKICAgICAgICAgICAgICAgIGlmIHRpcG8gPT0gJ2Rlc2Nhcmdh
:::JzoKICAgICAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3dlcnJvcigKICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ0Vycm9yJywgbWVuc2FqZSBvciAnTm8gc2Ug
:::cHVkbyBjb21wbGV0YXIgbGEgdGFyZWEuICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ1JldmlzYSBlbCByZWdpc3RybyBwYXJhIG3DoXMgZGV0YWxsZXMuJykKCiAg
:::ICAgICAgZGVmIF91cmxfdmFsaWRhKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxm
:::Ll9lbl9wbGFjZWhvbGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnUHJp
:::bWVybyBwZWdhIGxhIFVSTCBkZWwgdmlkZW8gZGUgWW91VHViZS4nLCAnYXZpc28n
:::KQogICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgdSA9IHNl
:::bGYuZW50X3VybC5nZXQoKS5zdHJpcCgpLnN0cmlwKCciJykuc3RyaXAoIiciKQog
:::ICAgICAgICAgICBpZiBub3QgdToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygn
:::TGEgVVJMIGVzdMOhIHZhY8OtYS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAg
:::cmV0dXJuIE5vbmUKICAgICAgICAgICAgaWYgbm90IHJlLm1hdGNoKHInXmh0dHBz
:::PzovLycsIHUsIHJlLkkpOgogICAgICAgICAgICAgICAgaWYgcmUubWF0Y2gocide
:::d3d3XC4nLCB1LCByZS5JKToKICAgICAgICAgICAgICAgICAgICB1ID0gJ2h0dHBz
:::Oi8vJyArIHUKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAg
:::ICAgc2VsZi5fbG9nKCdFc28gbm8gcGFyZWNlIHVuYSBVUkwgKGRlYmUgZW1wZXph
:::ciBwb3IgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnaHR0cDovLyBv
:::IGh0dHBzOi8vKScsICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::IE5vbmUKICAgICAgICAgICAgIyBPSk86IGFxdcOtIE5PIHNlIHF1aXRhIGxpc3Q9
:::OyBzaSBsYSBVUkwgdHJhZSB1bmEgcGxheWxpc3QsCiAgICAgICAgICAgICMgX2Fj
:::Y2lvbl9kZXNjYXJnYXIgcHJlZ3VudGFyw6EgcXXDqSBoYWNlciBjb24gZWxsYS4K
:::ICAgICAgICAgICAgcmV0dXJuIHUKCiAgICAgICAgZGVmIF9hY2Npb25fZXN0aW1h
:::cihzZWxmKToKICAgICAgICAgICAgdXJsID0gc2VsZi5fdXJsX3ZhbGlkYSgpCiAg
:::ICAgICAgICAgIGlmIG5vdCB1cmw6CiAgICAgICAgICAgICAgICByZXR1cm4KICAg
:::ICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAgIGNmZyA9IHsndXJs
:::JzogdXJsfQogICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fZXN0
:::aW1hciwgY2ZnLCAnRXN0aW1hbmRvIHRhbWHDsW8uLi4nKQogICAgICAgICAgICBz
:::ZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIHRl
:::eHQ9J0NhbGN1bGFuZG8uLi4nLCBmZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1b
:::J3RleHRvMiddKQoKICAgICAgICBkZWYgX2FjY2lvbl9kZXNjYXJnYXIoc2VsZik6
:::CiAgICAgICAgICAgIHVybCA9IHNlbGYuX3VybF92YWxpZGEoKQogICAgICAgICAg
:::ICBpZiBub3QgdXJsOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAg
:::IHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBwbGF5bGlzdCA9IEZhbHNlCiAg
:::ICAgICAgICAgIGlmIGVzX3VybF9wbGF5bGlzdCh1cmwpOgogICAgICAgICAgICAg
:::ICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm9jYW5jZWwoCiAgICAgICAgICAgICAg
:::ICAgICAgJ011c2lrQUxBTiDigJQgbGlzdGEgZGUgcmVwcm9kdWNjacOzbicsCiAg
:::ICAgICAgICAgICAgICAgICAgJ0VzdGEgVVJMIHBlcnRlbmVjZSBhIHVuYSBsaXN0
:::YSBkZSByZXByb2R1Y2Npw7NuLlxuXG4nCiAgICAgICAgICAgICAgICAgICAgJyAg
:::U8ONICDihpIgIGRlc2NhcmdhciBsYSBwbGF5bGlzdCBjb21wbGV0YVxuJwogICAg
:::ICAgICAgICAgICAgICAgICcgICAgICAgICAocGF1c2EgZGUgMiBzIGVudHJlIGNh
:::bmNpb25lcylcbicKICAgICAgICAgICAgICAgICAgICAnICBOTyAg4oaSICBkZXNj
:::YXJnYXIgc29sbyBlc3RhIGNhbmNpw7NuXG4nCiAgICAgICAgICAgICAgICAgICAg
:::JyAgQ2FuY2VsYXIgIOKGkiAgbm8gZGVzY2FyZ2FyIG5hZGEnKQogICAgICAgICAg
:::ICAgICAgaWYgciBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIHNlbGYuX2xv
:::ZygnRGVzY2FyZ2EgY2FuY2VsYWRhLicsICdncmlzJykKICAgICAgICAgICAgICAg
:::ICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGlmIHI6CiAgICAgICAgICAgICAg
:::ICAgICAgcGxheWxpc3QgPSBUcnVlCiAgICAgICAgICAgICAgICBlbGlmIGVzX3Nv
:::bG9fbGlzdGEodXJsKToKICAgICAgICAgICAgICAgICAgICAjIEVzIHVuYSBwbGF5
:::bGlzdCBwdXJhOiBubyBoYXkgInVuYSBjYW5jacOzbiIgYWjDrQogICAgICAgICAg
:::ICAgICAgICAgIHNlbGYuX2xvZygnRXNhIFVSTCBlcyB1bmEgbGlzdGEgY29tcGxl
:::dGE7IHNlIGRlc2NhcmdhcsOhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2VudGVyYS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgIHBsYXls
:::aXN0ID0gVHJ1ZQogICAgICAgICAgICBjZmcgPSB7J3VybCc6IHVybCwgJ3BsYXls
:::aXN0JzogcGxheWxpc3R9CiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5f
:::aGlsb19kZXNjYXJnYXIsIGNmZywgJ0Rlc2NhcmdhbmRvLi4uJykKCiAgICAgICAg
:::ZGVmIF9hY2Npb25fY29tcHJvYmFyKHNlbGYpOgogICAgICAgICAgICBzZWxmLl9n
:::dWFyZGFyKCkKICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2Nv
:::bXByb2Jhciwge30sCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ0NvbXByb2Jh
:::bmRvIGxhIGNhcnBldGEuLi4nKQoKICAgICAgICBkZWYgX2FjY2lvbl9hY3R1YWxp
:::emFyKHNlbGYpOgogICAgICAgICAgICBpZiBub3QgWVRfRExQOgogICAgICAgICAg
:::ICAgICAgc2VsZi5fbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvOyBlamVj
:::dXRhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNp
:::Y2EuYmF0LicsICdlcnJvcicpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
:::ICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2FjdHVhbGl6YXIsIHt9LCAn
:::QWN0dWFsaXphbmRvIHl0LWRscC4uLicpCgogICAgICAgICMgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGhpbG9zCiAgICAg
:::ICAgZGVmIF9oaWxvX2VzdGltYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29s
:::YSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6
:::CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5vbmU6CiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRv
:::LiBFamVjdXRhICcKICAgICAgICAgICAgICAgICAgICAgICAgJ0Rlc2NhcmdhZG9y
:::TXVzaWNhLmJhdCBwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNpb24nLCAneXQtZGxwIG5vIGRp
:::c3BvbmlibGUnKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgICAgIGxvZygnT2J0ZW5pZW5kbyBpbmZvcm1hY2nDs24gZGVsIHZpZGVvLi4u
:::JywgJ2dyaXMnKQogICAgICAgICAgICAgICAgbyA9IHsncXVpZXQnOiBUcnVlLCAn
:::bm9fd2FybmluZ3MnOiBUcnVlLCAnbm9wbGF5bGlzdCc6IFRydWUsCiAgICAgICAg
:::ICAgICAgICAgICAgICdzb2NrZXRfdGltZW91dCc6IDMwLCAnbG9nZ2VyJzogUkVH
:::SVNUUk99CiAgICAgICAgICAgICAgICBfYW50aV9ib3QobykKICAgICAgICAgICAg
:::ICAgIGlmIGVzX3VybF9wbGF5bGlzdChjZmdbJ3VybCddKToKICAgICAgICAgICAg
:::ICAgICAgICBsb2coJyhsYSBVUkwgY29udGllbmUgdW5hIHBsYXlsaXN0OiBsYSBl
:::c3RpbWFjacOzbiBlcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdzb2xvIGRl
:::bCB2aWRlbyBwZWdhZG8pJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgd2l0aCBZ
:::VF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgICAgICBp
:::bmZvID0geWRsLmV4dHJhY3RfaW5mbyhjZmdbJ3VybCddLCBkb3dubG9hZD1GYWxz
:::ZSkKICAgICAgICAgICAgICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAg
:::ICAgICAgICAgICAgICBpZiBub3QgZHVyOgogICAgICAgICAgICAgICAgICAgIGxv
:::ZygnTm8gc2UgcHVkbyBvYnRlbmVyIGxhIGR1cmFjacOzbiBkZWwgdmlkZW8uJywg
:::J2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNp
:::b24nLCAnU2luIGRhdG9zIHBhcmEgZXN0aW1hcicpKQogICAgICAgICAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgICAgICAgICAgY2xhdmUgPSBzZWxmLl9mbXRfYWN0
:::dWFsX3NvbG8oQUpVU1RFUy5nZXQoJ2Zvcm1hdG8nLCAnQUFDJykpCiAgICAgICAg
:::ICAgICAgICB0YW0gPSBlc3RpbWFyX2J5dGVzKGR1ciwgY2xhdmUsIEFKVVNURVMu
:::Z2V0KCdjYWxpZGFkJyksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGJvb2woQUpVU1RFUy5nZXQoJ2VtYmViZXInLCBUcnVlKSkpCiAgICAgICAg
:::ICAgICAgICB0aXR1bG8gPSBzdHIoaW5mby5nZXQoJ3RpdGxlJykgb3IgJycpWzo3
:::MF0KICAgICAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ+KZqiAnICsgdGl0dWxvLCAndGl0dWxvJykKICAgICAgICAgICAgICAg
:::IHRleHRvID0gKGYnfnt0YW0gLyAxMDQ4NTc2Oi4xZn0gTUIgwrcgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgZidkdXJhY2nDs24ge2ZtdF90aWVtKGR1cil9IMK3
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgIGYne2NsYXZlfSB7QUpVU1RFUy5n
:::ZXQoImNhbGlkYWQiLCAiIil9Jy5yc3RyaXAoKSkKICAgICAgICAgICAgICAgIGNv
:::bGEucHV0KCgnZXN0aW1hY2lvbicsIHRleHRvKSkKICAgICAgICAgICAgICAgIGxv
:::ZygnRXN0aW1hY2nDs246ICcgKyB0ZXh0bywgJ29rJykKICAgICAgICAgICAgICAg
:::IGxvZygnRWwgdGFtYcOxbyByZWFsIHB1ZWRlIHZhcmlhciBhbGdvIHNlZ8O6biBs
:::YSBmdWVudGUuJywKICAgICAgICAgICAgICAgICAgICAnZ3JpcycpCiAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIGxvZyhm
:::J05vIHNlIHB1ZG8gZXN0aW1hcjoge3NlbGYuX21zZ19lcnJvcihlKX0nLCAnZXJy
:::b3InKQogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ05v
:::IHNlIHB1ZG8gZXN0aW1hcicpKQogICAgICAgICAgICBmaW5hbGx5OgogICAgICAg
:::ICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZXN0aW1hY2lvbicsIFRydWUsICcn
:::KSkKCiAgICAgICAgZGVmIF9mbXRfYWN0dWFsX3NvbG8oc2VsZiwgY2xhdmUpOgog
:::ICAgICAgICAgICByZXR1cm4gY2xhdmUgaWYgY2xhdmUgaW4gRk9STUFUT1MgZWxz
:::ZSAnQUFDJwoKICAgICAgICBkZWYgX2Rlc2Nhcmdhcl91bmEoc2VsZiwgdXJsLCBj
:::bGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbGEpOgogICAgICAgICAgICAiIiJEZXNjYXJnYSB5
:::IGNvbnZpZXJ0ZSBVTkEgVVJMLiBEZXZ1ZWx2ZSBlbCBQYXRoIGZpbmFsIG8gTm9u
:::ZS4iIiIKICAgICAgICAgICAgaWYgY2xhdmUgPT0gJ1dNQSc6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gZGVzY2FyZ2FyX3dtYSh1cmwsIGNhbGlkYWRfYXJnLCBkZXN0
:::aW5vLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgY29sYSlbMV0KICAgICAgICAgICAgaWYgY2xhdmUgPT0gJ0FWSSc6CiAgICAg
:::ICAgICAgICAgICByZXR1cm4gZGVzY2FyZ2FyX2F2aSh1cmwsIGRlc3Rpbm8sIGNv
:::bGEpWzFdCiAgICAgICAgICAgIHJldHVybiBkZXNjYXJnYXJfYXVkaW8odXJsLCBj
:::bGF2ZSwgY2FsaWRhZF9hcmcsIGRlc3Rpbm8sIGVtYmViZXIsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgY29sYSlbMV0KCiAgICAgICAgZGVmIF9k
:::ZXNjYXJnYXJfbG90ZShzZWxmLCB1cmxzLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVt
:::YmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBkZXN0aW5vLCBjb2xh
:::LCB0aXR1bG9zPU5vbmUsIHRpdHVsb19wbD1Ob25lKToKICAgICAgICAgICAgIiIi
:::QmFqYSB1bmEgbGlzdGEgZGUgVVJMcyB1bmEgYSB1bmEsIGNvbiAyIHMgZGUgZGVz
:::Y2Fuc28gZW50cmUKICAgICAgICAgICAgY2FuY2lvbmVzIHBhcmEgbm8gc2F0dXJh
:::ciBhIFlvdVR1YmUuIFNpcnZlIGEgbGFzIHBsYXlsaXN0cwogICAgICAgICAgICAo
:::djIuMTUpIHkgYSBsYXMgZGVzY2FyZ2FzIG11bHRpcGxlcyBkZSBsYSBidXNxdWVk
:::YSAodjIuMjYpLgogICAgICAgICAgICBEZXZ1ZWx2ZSAoZGVzY2FyZ2FkYXMsIHRv
:::dGFsKS4iIiIKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAg
:::dG90YWwgPSBsZW4odXJscykKICAgICAgICAgICAgaWYgdGl0dWxvX3BsOgogICAg
:::ICAgICAgICAgICAgbG9nKGYnUGxheWxpc3Qgwqt7dGl0dWxvX3BsfcK7IOKAlCB7
:::dG90YWx9IHbDrWRlbyhzKS4nLCAndGl0dWxvJykKICAgICAgICAgICAgb2thcyA9
:::IDAKICAgICAgICAgICAgZmFsbG9zID0gW10KICAgICAgICAgICAgZm9yIGksIHUg
:::aW4gZW51bWVyYXRlKHVybHMpOgogICAgICAgICAgICAgICAgdGl0ID0gKHRpdHVs
:::b3NbaV0gaWYgdGl0dWxvcyBhbmQgaSA8IGxlbih0aXR1bG9zKQogICAgICAgICAg
:::ICAgICAgICAgICAgIGFuZCB0aXR1bG9zW2ldIGVsc2UgdSlbOjcwXQogICAgICAg
:::ICAgICAgICAgaWYgaToKICAgICAgICAgICAgICAgICAgICB0aW1lLnNsZWVwKDIp
:::ICAgIyBkZXNjYW5zbyBlbnRyZSBjYW5jaW9uZXMKICAgICAgICAgICAgICAgIGxv
:::ZyhmJ1t7aSArIDF9L3t0b3RhbH1dIOKZqiB7dGl0fScsICd0aXR1bG8nKQogICAg
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGFyY2hpdm8gPSBz
:::ZWxmLl9kZXNjYXJnYXJfdW5hKHUsIGNsYXZlLCBjYWxpZGFkX2FyZywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBlbWJl
:::YmVyLCBkZXN0aW5vLCBjb2xhKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2Vw
:::dGlvbiBhcyBlMjoKICAgICAgICAgICAgICAgICAgICBpZiBfZXNfcmVzdHJpY2Np
:::b25fZWRhZChzdHIoZTIpKToKICAgICAgICAgICAgICAgICAgICAgICAgIyB2Mi4x
:::NTogdmlkZW8gcmVzdHJpbmdpZG8gcG9yIGVkYWQ6IG5pbmd1bmEgdsOtYQogICAg
:::ICAgICAgICAgICAgICAgICAgICAjIHNpcnZlIHNpbiBzZXNpw7NuIGFiaWVydGEu
:::IFNlIHNhbHRhIGNvbiBhdmlzbwogICAgICAgICAgICAgICAgICAgICAgICAjIGNs
:::YXJvIHkgbGEgbGlzdGEgc2lndWUgY29uIGxhcyBkZW3DoXMgY2FuY2lvbmVzLgog
:::ICAgICAgICAgICAgICAgICAgICAgICBsb2coZifinJYgW3tpICsgMX0ve3RvdGFs
:::fV0ge3RpdH06IHRpZW5lICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdS
:::RVNUUklDQ0nDk04gREUgRURBRDsgWW91VHViZSBubyBkZWphICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdiYWphcmxhIHNpbiBzZXNpw7NuIGFiaWVydGEu
:::IEJ1c2NhIG90cmEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3ZlcnNp
:::w7NuIHNpbiBsYSByZXN0cmljY2nDs24uJywgJ2Vycm9yJykKICAgICAgICAgICAg
:::ICAgICAgICAgICAgZmFsbG9zLmFwcGVuZCh0aXQgKyAnIChyZXN0cmljY2nDs24g
:::ZGUgZWRhZCknKQogICAgICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAg
:::ICAgICAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZTIpKToKICAg
:::ICAgICAgICAgICAgICAgICAgICAgIyBibG9xdWVvIGFudGktYm90OiBhYm9ydGFy
:::IHBhcmEgcXVlIGVsIHJlaW50ZW50bwogICAgICAgICAgICAgICAgICAgICAgICAj
:::IGF1dG9tw6F0aWNvIGRlIF9oaWxvX2Rlc2NhcmdhciBzZSBlbmNhcmd1ZQogICAg
:::ICAgICAgICAgICAgICAgICAgICByYWlzZQogICAgICAgICAgICAgICAgICAgIGFy
:::Y2hpdm8gPSBOb25lCiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyWIFt7aSAr
:::IDF9L3t0b3RhbH1dIEZhbGzDszoge3NlbGYuX21zZ19lcnJvcihlMil9JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ2Vycm9yJykKICAgICAgICAgICAgICAgIGlm
:::IGFyY2hpdm8gYW5kIFBhdGgoYXJjaGl2bykuZXhpc3RzKCk6CiAgICAgICAgICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBmbXRf
:::dGFtKFBhdGgoYXJjaGl2bykuc3RhdCgpLnN0X3NpemUpCiAgICAgICAgICAgICAg
:::ICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICAgICAgICAgIHRh
:::bSA9ICc/JwogICAgICAgICAgICAgICAgICAgIGxvZyhmJyAgIOKclCB7UGF0aChh
:::cmNoaXZvKS5uYW1lfSAgKHt0YW19KScKICAgICAgICAgICAgICAgICAgICAgICAg
:::Zid7dGV4dG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpfScsICdvaycpCiAg
:::ICAgICAgICAgICAgICAgICAgb2thcyArPSAxCiAgICAgICAgICAgICAgICBlbHNl
:::OgogICAgICAgICAgICAgICAgICAgIGZhbGxvcy5hcHBlbmQodGl0KQogICAgICAg
:::ICAgICBsb2coZidMaXN0YSB0ZXJtaW5hZGE6IHtva2FzfSBkZSB7dG90YWx9IGRl
:::c2NhcmdhZGEocykuJywKICAgICAgICAgICAgICAgICdvaycgaWYgbm90IGZhbGxv
:::cyBlbHNlICdhdmlzbycpCiAgICAgICAgICAgIGlmIGZhbGxvczoKICAgICAgICAg
:::ICAgICAgIGxvZygnU2luIGRlc2NhcmdhcjogJwogICAgICAgICAgICAgICAgICAg
:::ICsgJyDCtyAnLmpvaW4oZls6NDBdIGZvciBmIGluIGZhbGxvc1s6OF0pCiAgICAg
:::ICAgICAgICAgICAgICAgKyAoJy4uLicgaWYgbGVuKGZhbGxvcykgPiA4IGVsc2Ug
:::JycpLCAnZ3JpcycpCiAgICAgICAgICAgIHJldHVybiBva2FzLCB0b3RhbAoKICAg
:::ICAgICBkZWYgX2Rlc2Nhcmdhcl9wbGF5bGlzdChzZWxmLCB1cmwsIGNsYXZlLCBj
:::YWxpZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBkZXN0aW5vLCBjb2xhKToKICAgICAgICAgICAgIiIiQmFqYSB1bmEgbGlz
:::dGEgZW50ZXJhIGRlIFlvdVR1YmUsIHVuYSBjYW5jaW9uIHRyYXMgb3RyYS4KICAg
:::ICAgICAgICAgRGV2dWVsdmUgKGRlc2NhcmdhZGFzLCB0b3RhbCkuIiIiCiAgICAg
:::ICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIGxvZygnTGV5ZW5kbyBs
:::YSBsaXN0YSBkZSByZXByb2R1Y2Npw7NuLi4uJywgJ2dyaXMnKQogICAgICAgICAg
:::ICBvID0geydxdWlldCc6IFRydWUsICdub193YXJuaW5ncyc6IFRydWUsCiAgICAg
:::ICAgICAgICAgICAgJ2V4dHJhY3RfZmxhdCc6ICdpbl9wbGF5bGlzdCcsICdzb2Nr
:::ZXRfdGltZW91dCc6IDMwLAogICAgICAgICAgICAgICAgICdsb2dnZXInOiBSRUdJ
:::U1RST30KICAgICAgICAgICAgX2FudGlfYm90KG8pCiAgICAgICAgICAgIHdpdGgg
:::WVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICBpbmZv
:::ID0geWRsLmV4dHJhY3RfaW5mbyh1cmwsIGRvd25sb2FkPUZhbHNlKQogICAgICAg
:::ICAgICBlbnRyYWRhcyA9IGxpc3QoaW5mby5nZXQoJ2VudHJpZXMnKSBvciBbXSkK
:::ICAgICAgICAgICAgaWYgbm90IGVudHJhZGFzOgogICAgICAgICAgICAgICAgbG9n
:::KCdObyBzZSB2aW8gbmluZ3VuYSBjYW5jacOzbiBlbiBsYSBsaXN0YTsgc2UgaW50
:::ZW50YSAnCiAgICAgICAgICAgICAgICAgICAgJ2NvbW8gdmlkZW8gc3VlbHRvLics
:::ICdhdmlzbycpCiAgICAgICAgICAgICAgICBhcmNoaXZvID0gc2VsZi5fZGVzY2Fy
:::Z2FyX3VuYShzaW5fcGxheWxpc3QodXJsKVswXSwgY2xhdmUsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjYWxpZGFkX2FyZywg
:::ZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbGEpCiAgICAgICAgICAgICAgICByZXR1cm4gKDEg
:::aWYgYXJjaGl2byBlbHNlIDApLCAxCiAgICAgICAgICAgIHRpdHVsb19wbCA9IHN0
:::cihpbmZvLmdldCgndGl0bGUnKSBvciAnbGlzdGEnKVs6NzBdCiAgICAgICAgICAg
:::IHVybHMsIHRpdHVsb3MgPSBbXSwgW10KICAgICAgICAgICAgZm9yIGUgaW4gZW50
:::cmFkYXM6CiAgICAgICAgICAgICAgICB1ID0gc3RyKGUuZ2V0KCd3ZWJwYWdlX3Vy
:::bCcpIG9yIGUuZ2V0KCd1cmwnKSBvciAnJykKICAgICAgICAgICAgICAgIGlmIHUg
:::YW5kIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAgICAgICAgICAg
:::ICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIHUKICAg
:::ICAgICAgICAgICAgIGlmIG5vdCB1IGFuZCBlLmdldCgnaWQnKToKICAgICAgICAg
:::ICAgICAgICAgICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9
:::JyArIHN0cihlWydpZCddKQogICAgICAgICAgICAgICAgaWYgbm90IHUuc3RhcnRz
:::d2l0aCgnaHR0cCcpOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAg
:::ICAgICAgICAgICB1cmxzLmFwcGVuZCh1KQogICAgICAgICAgICAgICAgdGl0dWxv
:::cy5hcHBlbmQoc3RyKGUuZ2V0KCd0aXRsZScpIG9yIHUgb3IgJz8nKVs6NzBdKQog
:::ICAgICAgICAgICByZXR1cm4gc2VsZi5fZGVzY2FyZ2FyX2xvdGUodXJscywgY2xh
:::dmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgZGVzdGlubywgY29sYSwgdGl0dWxvcz10aXR1bG9z
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdGl0dWxv
:::X3BsPXRpdHVsb19wbCkKCiAgICAgICAgZGVmIF9oaWxvX2Rlc2NhcmdhcihzZWxm
:::LCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAg
:::ICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICAjIHYyLjI2OiBjZmcgcHVlZGUg
:::dHJhZXIgJ2xvdGUnIChkZXNjYXJnYXMgZGUgbGEgYnVzcXVlZGEpCiAgICAgICAg
:::ICAgICMgc2luICd1cmwnIGluZGl2aWR1YWwKICAgICAgICAgICAgdXJsID0gY2Zn
:::LmdldCgndXJsJywgJycpCiAgICAgICAgICAgIGNsYXZlID0gc2VsZi5fZm10X2Fj
:::dHVhbF9zb2xvKEFKVVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FBQycpKQogICAgICAg
:::ICAgICBjYWxpZGFkID0gQUpVU1RFUy5nZXQoJ2NhbGlkYWQnLCAnMTI4aycpCiAg
:::ICAgICAgICAgIGVtYmViZXIgPSBib29sKEFKVVNURVMuZ2V0KCdlbWJlYmVyJywg
:::VHJ1ZSkpCiAgICAgICAgICAgIGRlc3Rpbm8gPSBQYXRoKG9zLnBhdGguZXhwYW5k
:::dmFycygKICAgICAgICAgICAgICAgIHN0cihBSlVTVEVTLmdldCgnZGVzdGlubycs
:::IF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCkpKSkpCiAgICAgICAgICAgIHRyeToKICAg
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
:::ICAgbG9nKCdTaSB0aWVuZXMgc2VzacOzbiBhYmllcnRhIGVuIHR1IG5hdmVnYWRv
:::ciwgJwogICAgICAgICAgICAgICAgICAgICAgICAnZWxpZ2UgwqtVc2FyIGNvb2tp
:::ZXMgZGUgLi4uwrsgZW4gwqtTaSBZb3VUdWJlICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2Jsb3F1ZWE6wrsgeSB2dWVsdmUgYSBpbnRlbnRhcmxvOiBjb24gdHUg
:::c2VzacOzbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICdhYmllcnRhIFlvdVR1
:::YmUgc3VlbGUgZGVqYXIgZGVzY2FyZ2FybG8uJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmlu
:::JywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdFbCB2aWRlbyB0aWVuZSByZXN0cmljY2nDs24gZGUgZWRhZDogbm8gc2Ug
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAncHVlZGUgZGVzY2FyZ2Fy
:::LiBCdXNjYSBvdHJvIHZpZGVvIHNpbiBsYSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdyZXN0cmljY2nDs24uJykpCiAgICAgICAgICAgICAgICBlbGlm
:::IGNsYXNlID09ICdib3QnOgogICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIFlv
:::dVR1YmUgcGlkacOzIHZlcmlmaWNhY2nDs24gcG9yIHRvZGFzIGxhcyAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICd2w61hczogJyArIChtc2dfZXJyIG9yICcnKVs6
:::MjUwXSwgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBsb2coJ1NvbHVjacOz
:::biBmaWFibGU6IGVuIMKrU2kgWW91VHViZSBibG9xdWVhOsK7ICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2VsaWdlIFVzYXIgY29va2llcyBkZSBGaXJlZm94IChv
:::IHR1IG5hdmVnYWRvcikgJwogICAgICAgICAgICAgICAgICAgICAgICAneSByZWlu
:::dGVudGE6IGNvbiB0dSBzZXNpw7NuIGFiaWVydGEgWW91VHViZSBubyAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICd2dWVsdmUgYSBwZWRpciB2ZXJpZmljYWNpw7Nu
:::LicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICBsb2coJ1RhbWJpw6luIHN1
:::ZWxlbiBmdW5jaW9uYXI6IGVzcGVyYXIgdW5vcyAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICdtaW51dG9zLCBwdWxzYXIgQ3RybCtVIChhY3R1YWxpemFyIHl0LWRs
:::cCkgbyAnCiAgICAgICAgICAgICAgICAgICAgICAgICdwcm9iYXIgY29uIG90cmEg
:::cmVkIChlbCB3aWZpIGRlIGNhc2EpLicsICdncmlzJykKICAgICAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnTm8gc2UgcHVkbyBjb21wbGV0YXIgbGEg
:::ZGVzY2FyZ2EgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnKHZlcmlm
:::aWNhY2nDs24gZGUgWW91VHViZSkuIFJldmlzYSBlbCAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdyZWdpc3Ryby4nKSkKICAgICAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICAgICAgbG9nKCfinJYgTm8gc2UgcHVkbyBkZXNj
:::YXJnYXI6ICcgKyAobXNnX2VyciBvciAnJykKICAgICAgICAgICAgICAgICAgICAg
:::ICAgWzoyNTBdLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGxvZygnU2Ug
:::cHJvYsOzIGF1dG9tw6F0aWNhbWVudGUgcG9yIHRvZGFzIGxhcyB2w61hcyAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICdpbnRlcm5hcy4gQ29uc2Vqb3M6IHJldmlz
:::YSBsYSBVUkwgeSB0dSAnCiAgICAgICAgICAgICAgICAgICAgICAgICdjb25leGnD
:::s247IHNpIFlvdVR1YmUgY2FtYmnDsyBhbGdvLCBwdWxzYSBDdHJsK1UgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAnKGFjdHVhbGl6YXIgeXQtZGxwKSB5IHJlaW50
:::ZW50YS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdm
:::aW4nLCAnZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRlc2NhcmdhLiBSZXZpc2Eg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZWwgcmVnaXN0cm8gcGFy
:::YSBtw6FzIGRldGFsbGVzLicpKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::IGFzIGU6CiAgICAgICAgICAgICAgICBub21icmVfZXhjID0gdHlwZShlKS5fX25h
:::bWVfXwogICAgICAgICAgICAgICAgaWYgbm9tYnJlX2V4YyA9PSAnRG93bmxvYWRF
:::cnJvcic6CiAgICAgICAgICAgICAgICAgICAgbGluZWFzID0gW2wgZm9yIGwgaW4g
:::c3RyKGUpLnN0cmlwKCkuc3BsaXRsaW5lcygpIGlmIGwuc3RyaXAoKV0KICAgICAg
:::ICAgICAgICAgICAgICBtc2cgPSBsaW5lYXNbMF1bOjMwMF0gaWYgbGluZWFzIGVs
:::c2UgJ2Vycm9yIGRlc2Nvbm9jaWRvJwogICAgICAgICAgICAgICAgICAgIGlmIF9l
:::c19ibG9xdWVvX2JvdChzdHIoZSkpOgogICAgICAgICAgICAgICAgICAgICAgICBp
:::ZiBfQU5USV9CT1RbJ2NvbWJvJ10gPT0gMDoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGxvZygnWW91VHViZSBlc3TDoSBwaWRpZW5kbyB2ZXJpZmljYWNpw7Nu
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYW50aS1ib3QgcGFy
:::YSBlc3RhIHJlZC4gUmVpbnRlbnRhbmRvIGNvbiAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ3VuYSB2w61hIGludGVybmEgYWx0ZXJuYXRpdmEuLi4n
:::LCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgX0FOVElfQk9U
:::Wydjb21ibyddID0gMQogICAgICAgICAgICAgICAgICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRpbWUuc2xlZXAoMykgICAj
:::IHJlc3Bpcm8gcGFyYSBlbCA0MjkKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLl9oaWxvX2Rlc2NhcmdhcihjZmcpCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBmaW5hbGx5OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIF9BTlRJ
:::X0JPVFsnY29tYm8nXSA9IDAKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCfi
:::nJYgWW91VHViZSBzaWd1ZSBwaWRpZW5kbyB2ZXJpZmljYWNpw7NuOiAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICArIG1zZywgJ2Vycm9yJykKICAgICAgICAg
:::ICAgICAgICAgICAgICAgbG9nKCdTb2x1Y2nDs24gZmlhYmxlOiBlbiDCq1NpIFlv
:::dVR1YmUgYmxvcXVlYTrCuyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::ZWxpZ2UgVXNhciBjb29raWVzIGRlIEZpcmVmb3ggKG8gdHUgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ25hdmVnYWRvcikgeSByZWludGVudGE6IGNvbiB0
:::dSBzZXNpw7NuICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdhYmllcnRh
:::IFlvdVR1YmUgbm8gdnVlbHZlIGEgcGVkaXIgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ3ZlcmlmaWNhY2nDs24uJywgJ2dyaXMnKQogICAgICAgICAgICAg
:::ICAgICAgICAgICBsb2coJ1RhbWJpw6luIHN1ZWxlbiBmdW5jaW9uYXI6IGVzcGVy
:::YXIgdW5vcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnbWludXRvcywg
:::cHVsc2FyIEN0cmwrVSAoYWN0dWFsaXphciB5dC1kbHApICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdvIHByb2JhciBjb24gb3RyYSByZWQgKGVsIHdpZmkg
:::ZGUgY2FzYSkuJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdncmlzJykK
:::ICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ+KcliBObyBzZSBwdWRvIGRlc2NhcmdhcjogJyArIG1zZywgJ2Vycm9y
:::JykKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKCdDb25zZWpvczogcmV2aXNh
:::IGxhIFVSTCB5IHR1IGNvbmV4acOzbjsgc2kgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ1lvdVR1YmUgY2FtYmnDsyBhbGdvLCBwdWxzYSBDdHJsK1UgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJyhhY3R1YWxpemFyIHl0LWRscCkg
:::eSByZWludGVudGEuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgICAgICBsb2coZifinJYgRXJyb3IgaW5lc3BlcmFkbyAoe25v
:::bWJyZV9leGN9KToge2V9JywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICB0
:::YiA9IHRyYWNlYmFjay5mb3JtYXRfZXhjKGxpbWl0PTMpCiAgICAgICAgICAgICAg
:::ICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB3aXRoIG9wZW4oTE9H
:::X0VSUk9SRVMsICdhJywgZW5jb2Rpbmc9J3V0Zi04JykgYXMgZmg6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBmaC53cml0ZSh0YiArICdcbicpCiAgICAgICAg
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAg
:::ICAgICAgcGFzcwogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVz
:::Y2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnTm8gc2Ug
:::cHVkbyBjb21wbGV0YXIgbGEgZGVzY2FyZ2EuIFJldmlzYSBlbCAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ3JlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxlcy4n
:::KSkKCiAgICAgICAgZGVmIF9oaWxvX2NvbXByb2JhcihzZWxmLCBjZmcpOgogICAg
:::ICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0s
:::IHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwg
:::dCkpCgogICAgICAgICAgICBjYXJwZXRhID0gUGF0aChvcy5wYXRoLmV4cGFuZHZh
:::cnMoCiAgICAgICAgICAgICAgICBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nLCBf
:::ZGVzdGlub19wb3JfZGVmZWN0bygpKSkpKQogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICBpZiBub3QgY2FycGV0YS5pc19kaXIoKToKICAgICAgICAgICAg
:::ICAgICAgICBsb2coZidMYSBjYXJwZXRhIHRvZGF2w61hIG5vIGV4aXN0ZToge2Nh
:::cnBldGF9JywgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgo
:::J2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAg
:::ICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBpZiBGRlBST0JFIGlzIE5vbmU6
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKCdmZnByb2JlIG5vIGVzdMOhIGRpc3Bv
:::bmlibGUgKHZpZW5lIGNvbiBGRm1wZWcpLiAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICdFamVjdXRhIERlc2NhcmdhZG9yTXVzaWNhLmJhdCBwYXJhIGluc3RhbGFy
:::bG8uJywKICAgICAgICAgICAgICAgICAgICAgICAgJ2Vycm9yJykKICAgICAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVl
:::LCAnJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAg
:::ICBleHRzID0gKCcubTRhJywgJy5tcDMnLCAnLmZsYWMnLCAnLndhdicsICcud21h
:::JywgJy5hdmknKQogICAgICAgICAgICAgICAgYXJjaGl2b3MgPSBbcCBmb3IgcCBp
:::biBzb3J0ZWQoY2FycGV0YS5yZ2xvYignKicpKQogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgaWYgcC5pc19maWxlKCkgYW5kIHAuc3VmZml4Lmxvd2VyKCkgaW4g
:::ZXh0cwogICAgICAgICAgICAgICAgICAgICAgICAgICAgYW5kICdfdG1wJyBub3Qg
:::aW4gcC5wYXJ0c10KICAgICAgICAgICAgICAgIGxvZyhmJ0NvbXByb2JhbmRvIHts
:::ZW4oYXJjaGl2b3MpfSBhcmNoaXZvKHMpIGVuICcKICAgICAgICAgICAgICAgICAg
:::ICBmJ3tjYXJwZXRhfSAuLi4nLCAndGl0dWxvJykKICAgICAgICAgICAgICAgIGlm
:::IG5vdCBhcmNoaXZvczoKICAgICAgICAgICAgICAgICAgICBsb2coJ05vIGhheSBh
:::cmNoaXZvcyBkZSBhdWRpbyBvIHZpZGVvIHRvZGF2w61hLicsICdncmlzJykKICAg
:::ICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24n
:::LCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgICAgICB0b3RhbCA9IDAKICAgICAgICAgICAgICAgIGJhamFzID0gMAogICAg
:::ICAgICAgICAgICAgZm9yIHAgaW4gYXJjaGl2b3M6CiAgICAgICAgICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICByID0gc3VicHJvY2Vzcy5y
:::dW4oCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBbc3RyKEZGUFJPQkUpLCAn
:::LXYnLCAnZXJyb3InLCAnLXNob3dfZW50cmllcycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2Zvcm1hdD1iaXRfcmF0ZSxkdXJhdGlvbixzaXplJywgJy1v
:::ZicsICdqc29uJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdHIocCld
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3Mu
:::UElQRSwgc3RkZXJyPXN1YnByb2Nlc3MuUElQRSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdy
:::ZXBsYWNlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRpbWVvdXQ9MzAp
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGRhdG9zID0ganNvbi5sb2FkcyhyLnN0
:::ZG91dCBvciAne30nKS5nZXQoJ2Zvcm1hdCcsIHt9KQogICAgICAgICAgICAgICAg
:::ICAgICAgICBrYnBzID0gaW50KGZsb2F0KGRhdG9zLmdldCgnYml0X3JhdGUnKSBv
:::ciAwKSAvIDEwMDApCiAgICAgICAgICAgICAgICAgICAgICAgIGR1ciA9IGZsb2F0
:::KGRhdG9zLmdldCgnZHVyYXRpb24nKSBvciAwKQogICAgICAgICAgICAgICAgICAg
:::ICAgICB0YW0gPSBpbnQoZmxvYXQoZGF0b3MuZ2V0KCdzaXplJykgb3IgMCkpCiAg
:::ICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::ICAgICAgICAgICAgbG9nKGYnwrcge3AubmFtZVs6NjBdfSDigJQgbm8gc2UgcHVk
:::byBsZWVyJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICAgICAgY29udGlu
:::dWUKICAgICAgICAgICAgICAgICAgICB0b3RhbCArPSB0YW0KICAgICAgICAgICAg
:::ICAgICAgICB0ZXh0bywgbml2ZWwgPSBjbGFzZV9jYWxpZGFkKHAuc3VmZml4Lmxv
:::d2VyKCksIGticHMpCiAgICAgICAgICAgICAgICAgICAgaWYgbml2ZWwgPT0gMjoK
:::ICAgICAgICAgICAgICAgICAgICAgICAgYmFqYXMgKz0gMQogICAgICAgICAgICAg
:::ICAgICAgIHRhZyA9ICgnb2snIGlmIG5pdmVsID09IDAKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgZWxzZSAoJ2F2aXNvJyBpZiBuaXZlbCA9PSAxIGVsc2UgJ2Vy
:::cm9yJykpCiAgICAgICAgICAgICAgICAgICAgbG9nKGYnwrcge3AubmFtZVs6NThd
:::fSDigJQge3RleHRvfSDCtyB7Zm10X3RpZW0oZHVyKX0gwrcgJwogICAgICAgICAg
:::ICAgICAgICAgICAgICBmJ3tmbXRfdGFtKHRhbSl9JywgdGFnKQogICAgICAgICAg
:::ICAgICAgbG9nKGYnUmVzdWx0YWRvOiB7bGVuKGFyY2hpdm9zKX0gYXJjaGl2byhz
:::KSDCtyAnCiAgICAgICAgICAgICAgICAgICAgZid7Zm10X3RhbSh0b3RhbCl9IGVu
:::IHRvdGFsIMK3IHtiYWphc30gY29uIGNhbGlkYWQgYmFqYScsCiAgICAgICAgICAg
:::ICAgICAgICAgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICBpZiBiYWphczoKICAg
:::ICAgICAgICAgICAgICAgICBsb2coJ0NvbnNlam86IGxvcyBhcmNoaXZvcyBtYXJj
:::YWRvcyBlbiByb2pvIHNlIHB1ZWRlbiAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICd2b2x2ZXIgYSBkZXNjYXJnYXIgY29uIG3DoXMgYml0cmF0ZS4nLCAnZ3Jpcycp
:::CiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAg
:::ICAgIGxvZyhmJ0Vycm9yIGFsIGNvbXByb2JhciBsYSBjYXJwZXRhOiB7ZX0nLCAn
:::ZXJyb3InKQogICAgICAgICAgICBmaW5hbGx5OgogICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdmaW4nLCAnY29tcHJvYmFjaW9uJywgVHJ1ZSwgJycpKQoKICAgICAg
:::ICBkZWYgX2hpbG9fYWN0dWFsaXphcihzZWxmLCBjZmcpOgogICAgICAgICAgICBj
:::b2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8n
:::KToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBsb2coJ0FjdHVhbGl6YW5kbyB5
:::dC1kbHAgeSBtdXRhZ2VuLi4uJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgcCA9
:::IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAgICAgICAgICAgIFtzeXMuZXhlY3V0
:::YWJsZSwgJy1tJywgJ3BpcCcsICdpbnN0YWxsJywgJy0tdXBncmFkZScsCiAgICAg
:::ICAgICAgICAgICAgICAgICctLW5vLXdhcm4tc2NyaXB0LWxvY2F0aW9uJywgJ3l0
:::LWRscCcsICdtdXRhZ2VuJ10sCiAgICAgICAgICAgICAgICAgICAgc3Rkb3V0PXN1
:::YnByb2Nlc3MuUElQRSwgc3RkZXJyPXN1YnByb2Nlc3MuU1RET1VULAogICAgICAg
:::ICAgICAgICAgICAgIHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3Jz
:::PSdyZXBsYWNlJywgdGltZW91dD02MDApCiAgICAgICAgICAgICAgICBmb3IgbG4g
:::aW4gKHAuc3Rkb3V0IG9yICcnKS5zdHJpcCgpLnNwbGl0bGluZXMoKVstNjpdOgog
:::ICAgICAgICAgICAgICAgICAgIGxvZygnICAgJyArIGxuWzoxNjBdLCAnZ3Jpcycp
:::CiAgICAgICAgICAgICAgICBpZiBwLnJldHVybmNvZGUgPT0gMDoKICAgICAgICAg
:::ICAgICAgICAgICBsb2coJ3l0LWRscCBhY3R1YWxpemFkby4gUmVpbmljaWEgbGEg
:::YXBsaWNhY2nDs24gcGFyYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICd1c2Fy
:::IGxhIHZlcnNpw7NuIG51ZXZhLicsICdvaycpCiAgICAgICAgICAgICAgICBlbHNl
:::OgogICAgICAgICAgICAgICAgICAgIGxvZygnTGEgYWN0dWFsaXphY2nDs24gZmFs
:::bMOzICjCv3NpbiBpbnRlcm5ldD8pLicsICdlcnJvcicpCiAgICAgICAgICAgIGV4
:::Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIGxvZyhmJ05vIHNl
:::IHB1ZG8gZWplY3V0YXIgcGlwOiB7ZX0nLCAnZXJyb3InKQogICAgICAgICAgICBm
:::aW5hbGx5OgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnYWN0dWFs
:::aXphY2lvbicsIFRydWUsICcnKSkKCiAgICAgICAgZGVmIF9tc2dfZXJyb3Ioc2Vs
:::ZiwgZSk6CiAgICAgICAgICAgIGxpbmVhcyA9IFtsIGZvciBsIGluIHN0cihlKS5z
:::dHJpcCgpLnNwbGl0bGluZXMoKSBpZiBsLnN0cmlwKCldCiAgICAgICAgICAgIHJl
:::dHVybiAobGluZWFzWzBdWzoyNTBdIGlmIGxpbmVhcwogICAgICAgICAgICAgICAg
:::ICAgIGVsc2UgZid7dHlwZShlKS5fX25hbWVfX306IHNpbiBkZXRhbGxlcycpCgog
:::ICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIGFycmFucXVlCiAgICAgICAgZGVmIF9hcnJhbnF1ZShzZWxmKToK
:::ICAgICAgICAgICAgc2VsZi5fbG9nKGYnTXVzaWtBTEFOIHZ7QVBQX1Z9JywgJ3Rp
:::dHVsbycpCiAgICAgICAgICAgIHNlbGYuX2xvZygnTm92ZWRhZGVzIHYyLjI2OiBi
:::dXNjYSBjYW5jaW9uZXMgcG9yIG5vbWJyZSBlbiBlbCAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAnZ3J1cG8gwqtCdXNjYXIgZW4gWW91VHViZcK7IChzaW4gcGVnYXIg
:::VVJMKSwgZWxpZ2UgJwogICAgICAgICAgICAgICAgICAgICAgJ3ZhcmlhcyBjb24g
:::Q3RybCtjbGljIHkgZGVzY8OhcmdhbGFzIGVuIGNvbGE7IHkgZWwgJwogICAgICAg
:::ICAgICAgICAgICAgICAgJ3RlbWEgbnVldm8gwqtBbGFucyBUb3VjaMK7LiBDdHJs
:::K1U6IGFjdHVhbGl6YXIgJwogICAgICAgICAgICAgICAgICAgICAgJ3l0LWRscCDC
:::tyBDdHJsK0w6IGxpbXBpYXIgcmVnaXN0cm8nLCAnZ3JpcycpCiAgICAgICAgICAg
:::IHRocmVhZGluZy5UaHJlYWQodGFyZ2V0PXNlbGYuX2hpbG9fdmVyc2lvbiwgZGFl
:::bW9uPVRydWUpLnN0YXJ0KCkKCiAgICAgICAgZGVmIF9oaWxvX3ZlcnNpb24oc2Vs
:::Zik6CiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRl
:::ZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCds
:::b2cnLCBtLCB0KSkKCiAgICAgICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAg
:::ICAgICAgICAgICAgbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvLiBFamVj
:::dXRhICcKICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0
:::IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgY29s
:::YS5wdXQoKCdmaW4nLCAndmVyc2lvbicsIFRydWUsICcnKSkKICAgICAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpbnN0
:::YWxhZGEgPSBZVF9ETFAudmVyc2lvbi5fX3ZlcnNpb25fXwogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgaW5zdGFsYWRhID0gJz8n
:::CiAgICAgICAgICAgIHVsdGltYSA9IE5vbmUKICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgd2l0aCB1cmxvcGVuKCdodHRwczovL3B5cGkub3JnL3B5cGkv
:::eXQtZGxwL2pzb24nLCB0aW1lb3V0PTEyKSBhcyByOgogICAgICAgICAgICAgICAg
:::ICAgIHVsdGltYSA9IGpzb24ubG9hZHMoci5yZWFkKCkuZGVjb2RlKCd1dGYtOCcp
:::KVsnaW5mbyddWyd2ZXJzaW9uJ10KICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgIHVsdGltYSA9IE5vbmUKICAgICAgICAgICAgaWYg
:::dWx0aW1hIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsb2coZid5dC1kbHA6IHZl
:::cnNpw7NuIHtpbnN0YWxhZGF9ICcKICAgICAgICAgICAgICAgICAgICAnKG5vIHNl
:::IHB1ZG8gY29tcHJvYmFyIHNpIGhheSBub3ZlZGFkZXMpLicsICdncmlzJykKICAg
:::ICAgICAgICAgZWxpZiBzdHIodWx0aW1hKSA9PSBzdHIoaW5zdGFsYWRhKToKICAg
:::ICAgICAgICAgICAgIGxvZyhmJ3l0LWRscDogZW4gbGEgdWx0aW1hIHZlcnNpb24g
:::KHtpbnN0YWxhZGF9KS4nLCAnaW5mbycpCiAgICAgICAgICAgIGVsc2U6CiAgICAg
:::ICAgICAgICAgICBsb2coZid5dC1kbHA6IGhheSB2ZXJzaW9uIG51ZXZhICh7dWx0
:::aW1hfSk7IGluc3RhbGFkYTogJwogICAgICAgICAgICAgICAgICAgIGYne2luc3Rh
:::bGFkYX0uIFB1bHNhIEN0cmwrVSBwYXJhIGFjdHVhbGl6YXIuJywgJ2F2aXNvJykK
:::ICAgICAgICAgICAgaWYgRkZNUEVHIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBs
:::b2coJ0ZGbXBlZzogTk8gRU5DT05UUkFETyDigJQgZWplY3V0YSBEZXNjYXJnYWRv
:::ck11c2ljYS5iYXQgJwogICAgICAgICAgICAgICAgICAgICdwYXJhIGluc3RhbGFy
:::bG8uJywgJ2Vycm9yJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IGxvZyhmJ0ZGbXBlZzogT0sgKHtGRk1QRUd9KScsICdncmlzJykKICAgICAgICAg
:::ICAgbG9nKCdDYXJwZXRhIGRlIGd1YXJkYWRvOiAnICsgc3RyKEFKVVNURVMuZ2V0
:::KCdkZXN0aW5vJykpLCAnZ3JpcycpCiAgICAgICAgICAgIGNvbGEucHV0KCgnZmlu
:::JywgJ3ZlcnNpb24nLCBUcnVlLCAnJykpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIG1h
:::aW4KZGVmIG1haW4oKToKICAgIF9yZWNvbmZpZ3VyYXJfc2FsaWRhKCkKICAgICMg
:::W3YyLjI0XSBQYXLDoW1ldHJvIG9wY2lvbmFsIC0tYXZpc28tbGlzdG8gQVJDSElW
:::TyAoc29sbyBsbyBwYXNhIGVsCiAgICAjIGluc3RhbGFkb3IgLnNoIGRlIExpbnV4
:::KTogZW4gY3VhbnRvIGxhIHZlbnRhbmEgZXN0w6EgY3JlYWRhIHkKICAgICMgZGli
:::dWphZGEsIHNlIGVzY3JpYmUgQVJDSElWTy4gRWwgLnNoIGVzcGVyYSBlc2UgYXJj
:::aGl2byB5LCBhbAogICAgIyBhcGFyZWNlciwgY2llcnJhIHN1IHRlcm1pbmFsIGRl
:::amFuZG8gbGEgR1VJIHNvbGEgKGlndWFsIHF1ZSBlbAogICAgIyAuYmF0IGVuIFdp
:::bmRvd3MgY29uIHN0YXJ0ICIiIHB5dGhvbncuZXhlKS4gRW4gV2luZG93cyBubyBz
:::ZSBwYXNhCiAgICAjIHkgZXN0byBubyBzZSB1c2EuCiAgICBhcmNoaXZvX2xpc3Rv
:::ID0gTm9uZQogICAgYXJncyA9IHN5cy5hcmd2WzE6XQogICAgaWYgJy0tYXZpc28t
:::bGlzdG8nIGluIGFyZ3M6CiAgICAgICAgaSA9IGFyZ3MuaW5kZXgoJy0tYXZpc28t
:::bGlzdG8nKQogICAgICAgIGlmIGkgKyAxIDwgbGVuKGFyZ3MpOgogICAgICAgICAg
:::ICBhcmNoaXZvX2xpc3RvID0gYXJnc1tpICsgMV0KICAgICMgW3YyLjI1XSBHdWFy
:::ZGFyIGxhIHJ1dGEgZGVsIGluc3RhbGFkb3IgcXVlIG5vcyBoYSBsYW56YWRvICh2
:::ZXIKICAgICMgX2d1YXJkYXJfaW5zdGFsYWRvcl9kZXNkZV9lbnRvcm5vKS4KICAg
:::IF9ndWFyZGFyX2luc3RhbGFkb3JfZGVzZGVfZW50b3JubygpCiAgICBpZiBub3Qg
:::VEtfT0s6CiAgICAgICAgcHJpbnQoJ0VzdGEgYXBsaWNhY2nDs24gbmVjZXNpdGEg
:::VGtpbnRlciAoaW50ZXJmYXogZ3LDoWZpY2EpLicpCiAgICAgICAgcHJpbnQoJ0Vs
:::IFB5dGhvbiBhY3R1YWwgbm8gbG8gaW5jbHV5ZS4nKQogICAgICAgIHByaW50KCdW
:::dWVsdmUgYSBlamVjdXRhciBEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0
:::YWxhciBlbCAnCiAgICAgICAgICAgICAgJ1B5dGhvbiBhZGVjdWFkby4nKQogICAg
:::ICAgIHJldHVybiAxCiAgICBjb21wcm9iYXJfZW50b3JubygpCiAgICBhcHAgPSBB
:::cHAoKQogICAgaWYgYXJjaGl2b19saXN0bzoKICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICMgRGlidWphciBsYSB2ZW50YW5hIFlBIChhbnRlcyBkZSBtYWlubG9vcCkg
:::cGFyYSBxdWUgZWwgLnNoCiAgICAgICAgICAgICMgY2llcnJlIHN1IHRlcm1pbmFs
:::IGVuIGVsIG1vbWVudG8gZXhhY3RvOiBuaSBhbnRlcyAocXVlZGFyw61hCiAgICAg
:::ICAgICAgICMgdW4gdmFjw61vIHNpbiB2ZW50YW5hKSBuaSBkZXNwdcOpcyAoc29i
:::cmFyw61hIHVuIHRlcm1pbmFsKS4KICAgICAgICAgICAgYXBwLnVwZGF0ZV9pZGxl
:::dGFza3MoKQogICAgICAgICAgICBhcHAudXBkYXRlKCkKICAgICAgICAgICAgd2l0
:::aCBvcGVuKGFyY2hpdm9fbGlzdG8sICd3JywgZW5jb2Rpbmc9J3V0Zi04JykgYXMg
:::X2Y6CiAgICAgICAgICAgICAgICBfZi53cml0ZSgnb2snKQogICAgICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKICAgIGFwcC5tYWlubG9vcCgp
:::CiAgICByZXR1cm4gMAoKCmlmIF9fbmFtZV9fID09ICdfX21haW5fXyc6CiAgICB0
:::cnk6CiAgICAgICAgc3lzLmV4aXQobWFpbigpKQogICAgZXhjZXB0IFN5c3RlbUV4
:::aXQ6CiAgICAgICAgcmFpc2UKICAgIGV4Y2VwdCBCYXNlRXhjZXB0aW9uOgogICAg
:::ICAgIHRyeToKICAgICAgICAgICAgd2l0aCBvcGVuKExPR19FUlJPUkVTLCAnYScs
:::IGVuY29kaW5nPSd1dGYtOCcpIGFzIGZoOgogICAgICAgICAgICAgICAgZmgud3Jp
:::dGUodHJhY2ViYWNrLmZvcm1hdF9leGMoKSArICdcbicpCiAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcGFzcwogICAgICAgIHJhaXNlCg==
