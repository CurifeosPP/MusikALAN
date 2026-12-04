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
V_LOCAL="2.32"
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
:::YXMgZGUgc2llbXByZS4gTGEgYnVzcXVlZGEgc2UgaGFjZSBlbgpZT1VUVUJFIE1V
:::U0lDIGNvbiBlbCBmaWx0cm8gb2ZpY2lhbCBkZSBDQU5DSU9ORVMgKG11c2ljLnlv
:::dXR1YmUuY29tCnZpYSB5dC1kbHA7IHNpIE11c2ljIG5vIHJlc3BvbmRlIG8gbm8g
:::dHJhZSBuYWRhLCByZXNwYWxkbyBlbgpZb3VUdWJlKSwgZWwgY2FuYWwgc2UgY29t
:::cGxldGEgY29uIGVsIGVuZHBvaW50IHB1YmxpY28gb2VtYmVkIHkgY2FkYQp0YXJl
:::YSBTT0xPIGRlc2FjdGl2YSBTVVMgYm90b25lcyAobGEgYnVzcXVlZGEgU0lFTVBS
:::RSBhdmlzYSBkZSBzdQpmaW4pLiBEZXNkZSBsYSB2Mi4yOCBhYnJpciBsYSBjYXJw
:::ZXRhIGVuIExpbnV4IHBydWViYSB2YXJpb3Mgdmlzb3JlcwooeGRnLW9wZW4sIGdp
:::bywga2RlLW9wZW4sIFBDTWFuRk0uLi4pIGV4cGFuZGllbmRvIH4sIHkgTUFOVEVO
:::RVIgZWwKY2xpYyBpenF1aWVyZG8gMyBzIHNvYnJlIHVuIHJlc3VsdGFkbyBhYnJl
:::IHN1IFVSTCBlbiBlbCBuYXZlZ2Fkb3IKcHJlZGV0ZXJtaW5hZG8gKGNvbiBiYXJy
:::YSBkZSBwcm9ncmVzbyBkZWwgY29sb3IgZGVsIHRlbWEgeSBjdWVudGEKYXRyYXMg
:::ZW4gZWwgZXN0YWRvOyBzb2x0YXIgYW50ZXMgZGUgdGllbXBvIGNhbmNlbGEpLiBE
:::ZXNkZSBsYSB2Mi4yNwplbCBncnVwbyBkZWwgYnVzY2Fkb3Igc2UgcHVlZGUgQ09M
:::QVBTQVIgeSB2b2x2ZXIgYSBtb3N0cmFyIGNvbiBlbApib3RvbiBkZSBsYSBmaWxh
:::IHN1cGVyaW9yIChzZSByZWN1ZXJkYSBlbiBhanVzdGVzLmpzb24pLiBEZXNkZSBs
:::YQp2Mi4zMSBsYSB2ZW50YW5hIGRlIE9wY2lvbmVzIHRyYWUgZWwgQ09NUExFVEFE
:::T1IgREUgTUVUQURBVE9TOiBwb25lCmFydGlzdGEsIHRpdHVsbywgYWxidW0geSBs
:::YSBVUkwgYSBsb3MgYXJjaGl2b3MgZGUgbGEgY2FycGV0YSBkZQpkZXNjYXJnYXMg
:::cXVlIG5vIGxsZXZhbiBldGlxdWV0YXMgKGxvcyBxdWUgeWEgbGFzIHRpZW5lbiBu
:::byBzZQp0b2NhbikuCgpIYXkgVFJFUyB0ZW1hcyB2aXN1YWxlczogQ2xhcm8sIE9z
:::Y3VybyB5IMKrQWxhbnMgVG91Y2jCuyAoZXN0aWxvIENSVC9QUzEKZGUgVGhlU3dv
:::cmRMYXVuY2hlcjogZm9uZG8gbmVncm8gcHVybywgcGFuZWxlcyAjMGQwZDBkLCBj
:::aW50YSByb2phCiNjYzMzNDQgeSB0aXBvZ3JhZmlhIG1vbm9lc3BhY2lhZGEpLiBF
:::bCB0ZW1hIHNlIGVsaWdlIGVuIGxhIGZpbGEKc3VwZXJpb3IgeSBzZSBndWFyZGEg
:::ZW4gYWp1c3Rlcy5qc29uLiBMYSBtaXNtYSBhcHAgc2lydmUgZW4gV2luZG93cyB5
:::CmVuIExpbnV4LgoiIiIKCmltcG9ydCBqc29uCmltcG9ydCBvcwppbXBvcnQgcXVl
:::dWUKaW1wb3J0IHJlCmltcG9ydCBzaHV0aWwKaW1wb3J0IHN1YnByb2Nlc3MKaW1w
:::b3J0IHN5cwppbXBvcnQgdGVtcGZpbGUKaW1wb3J0IHRocmVhZGluZwppbXBvcnQg
:::dGltZQppbXBvcnQgdHJhY2ViYWNrCmltcG9ydCB3ZWJicm93c2VyCmZyb20gcGF0
:::aGxpYiBpbXBvcnQgUGF0aApmcm9tIHVybGxpYi5wYXJzZSBpbXBvcnQgcGFyc2Vf
:::cXMsIHF1b3RlX3BsdXMsIHVybGVuY29kZSwgdXJscGFyc2UsIHVybHVucGFyc2UK
:::ZnJvbSB1cmxsaWIucmVxdWVzdCBpbXBvcnQgUmVxdWVzdCwgdXJsb3BlbgoKQVBQ
:::X1YgPSAnMi4zMicKQVBQX0RJUiA9IFBhdGgoX19maWxlX18pLnJlc29sdmUoKS5w
:::YXJlbnQKUlVUQV9BSlVTVEVTID0gQVBQX0RJUiAvICdhanVzdGVzLmpzb24nCkxP
:::R19FUlJPUkVTID0gQVBQX0RJUiAvICdkZXNjYXJnYWRvcl9lcnJvcmVzLmxvZycK
:::CiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLSBzYWxpZGEKIyBBbCBlamVjdXRhcnNlIGNvbiBw
:::eXRob253LmV4ZSAoc2luIGNvbnNvbGEpIHN0ZG91dC9zdGRlcnIgc29uIE5vbmU6
:::CiMgY3VhbHF1aWVyIHByaW50IGZhbGxhcmlhLiBMb3MgcmVkaXJpZ2ltb3MgYSB1
:::biBzaXRpbyBzZWd1cm8uCnRyeToKICAgIGlmIHN5cy5zdGRvdXQgaXMgTm9uZToK
:::ICAgICAgICBzeXMuc3Rkb3V0ID0gb3Blbihvcy5kZXZudWxsLCAndycsIGVuY29k
:::aW5nPSd1dGYtOCcpCmV4Y2VwdCBFeGNlcHRpb246CiAgICBwYXNzCnRyeToKICAg
:::IGlmIHN5cy5zdGRlcnIgaXMgTm9uZToKICAgICAgICBzeXMuc3RkZXJyID0gb3Bl
:::bihMT0dfRVJST1JFUywgJ2EnLCBlbmNvZGluZz0ndXRmLTgnKQpleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgcGFzcwoKCmRlZiBfcmVjb25maWd1cmFyX3NhbGlkYSgpOgog
:::ICAgIiIiRXZpdGEgY3Jhc2hlcyBwb3IgY2FyYWN0ZXJlcyByYXJvcyBzaSBsYSBz
:::YWxpZGEgc2UgcmVkaXJpZ2UuIiIiCiAgICBmb3IgcyBpbiAoc3lzLnN0ZG91dCwg
:::c3lzLnN0ZGVycik6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBpZiBzIGFuZCBo
:::YXNhdHRyKHMsICdyZWNvbmZpZ3VyZScpOgogICAgICAgICAgICAgICAgcy5yZWNv
:::bmZpZ3VyZShlcnJvcnM9J3JlcGxhY2UnKQogICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgICAgIHBhc3MKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGtpbnRl
:::cgp0cnk6CiAgICBpbXBvcnQgdGtpbnRlciBhcyB0awogICAgZnJvbSB0a2ludGVy
:::IGltcG9ydCBmaWxlZGlhbG9nLCBtZXNzYWdlYm94LCB0dGsKICAgIGZyb20gdGtp
:::bnRlci5zY3JvbGxlZHRleHQgaW1wb3J0IFNjcm9sbGVkVGV4dAogICAgVEtfT0sg
:::PSBUcnVlCmV4Y2VwdCBFeGNlcHRpb246CiAgICBUS19PSyA9IEZhbHNlCgoKIyAt
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tIGFqdXN0ZXMKZGVmIF9jYXJwZXRhX211c2ljYSgpOgog
:::ICAgIiIiQ2FycGV0YSAnTXVzaWNhJyByZWFsIGRlbCB1c3VhcmlvIChGT0xERVJJ
:::RF9NdXNpYyBkZSBXaW5kb3dzKS4iIiIKICAgIGlmIG9zLm5hbWUgPT0gJ250JzoK
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgIGltcG9ydCBjdHlwZXMKCiAgICAgICAg
:::ICAgIGNsYXNzIF9HVUlEKGN0eXBlcy5TdHJ1Y3R1cmUpOgogICAgICAgICAgICAg
:::ICAgX2ZpZWxkc18gPSBbKCdEMScsIGN0eXBlcy5jX3Vsb25nKSwgKCdEMicsIGN0
:::eXBlcy5jX3VzaG9ydCksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAoJ0Qz
:::JywgY3R5cGVzLmNfdXNob3J0KSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICgnRDQnLCBjdHlwZXMuY191Ynl0ZSAqIDgpXQoKICAgICAgICAgICAgbXVzaWNh
:::ID0gX0dVSUQoMHg0QkQ4RDU3MSwgMHg2RDE5LCAweDQ4RDMsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIChjdHlwZXMuY191Ynl0ZSAqIDgpKDB4QkUsIDB4OTcs
:::IDB4MDMsIDB4MzgsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIDB4NUYsIDB4N0YsIDB4QzUsIDB4Q0UpKQogICAgICAgICAg
:::ICBwdHIgPSBjdHlwZXMuY193Y2hhcl9wKCkKICAgICAgICAgICAgaWYgY3R5cGVz
:::LndpbmRsbC5zaGVsbDMyLlNIR2V0S25vd25Gb2xkZXJQYXRoKAogICAgICAgICAg
:::ICAgICAgICAgIGN0eXBlcy5ieXJlZihtdXNpY2EpLCAwLCBOb25lLAogICAgICAg
:::ICAgICAgICAgICAgIGN0eXBlcy5ieXJlZihwdHIpKSA9PSAwIGFuZCBwdHIudmFs
:::dWU6CiAgICAgICAgICAgICAgICBydXRhID0gcHRyLnZhbHVlCiAgICAgICAgICAg
:::ICAgICBjdHlwZXMud2luZGxsLm9sZTMyLkNvVGFza01lbUZyZWUocHRyKQogICAg
:::ICAgICAgICAgICAgcmV0dXJuIHJ1dGEKICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICBwYXNzCiAgICByZXR1cm4gc3RyKFBhdGguaG9tZSgpIC8g
:::J011c2ljJykKCgpkZWYgX2Rlc3Rpbm9fYXBwZGF0YV92aWVqbygpOgogICAgIiIi
:::Q2FycGV0YSBkZWwgcHJvZ3JhbWEgKGVyYSBlbCBkZXN0aW5vIHBvciBkZWZlY3Rv
:::IGVuIGxhIHYyLjIpLiIiIgogICAgYmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBE
:::QVRBJykgb3Igc3RyKFBhdGguaG9tZSgpIC8gJ0FwcERhdGEnIC8gJ1JvYW1pbmcn
:::KQogICAgcmV0dXJuIHN0cihQYXRoKGJhc2UpIC8gJ011c2lrQUxBTicpCgoKZGVm
:::IF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCk6CiAgICAiIiJMb3MgYXJjaGl2b3Mgc2Ug
:::Z3VhcmRhbiBlbiBsYSBjYXJwZXRhIE11c2ljYSBkZWwgdXN1YXJpby4iIiIKICAg
:::IHJldHVybiBfY2FycGV0YV9tdXNpY2EoKQoKCmRlZiBfbm9tYnJlX2luc3RhbGFk
:::b3IoKToKICAgICIiIk5vbWJyZSBkZWwgaW5zdGFsYWRvciBzZWd1biBlbCBzaXN0
:::ZW1hICh2Mi4zMik6IGxvcyBhdmlzb3MgZGUgbGEKICAgIEdVSSBkZWNpYW4gwqtE
:::ZXNjYXJnYWRvck11c2ljYS5iYXTCuyB0YW1iaWVuIGVuIExpbnV4LCBkb25kZSBl
:::bAogICAgaW5zdGFsYWRvciBlcyBNdXNpa0FMQU4uc2guIiIiCiAgICByZXR1cm4g
:::J0Rlc2NhcmdhZG9yTXVzaWNhLmJhdCcgaWYgb3MubmFtZSA9PSAnbnQnIGVsc2Ug
:::J011c2lrQUxBTi5zaCcKCgpBSlVTVEVTX0RFRkVDVE8gPSB7CiAgICAnZGVzdGlu
:::byc6IF9kZXN0aW5vX3Bvcl9kZWZlY3RvKCksCiAgICAndGVtYSc6ICdBbGFucyBU
:::b3VjaCcsICAgIyB2Mi4yNzogZWwgdGVtYSBkZSBsYSBjYXNhIHBvciBkZWZlY3Rv
:::CiAgICAnZm9ybWF0byc6ICdBQUMnLAogICAgJ2NhbGlkYWQnOiAnMTI4aycsCiAg
:::ICAnZW1iZWJlcic6IFRydWUsCiAgICAnY29va2llcyc6ICcnLCAgICAjIHYyLjk6
:::IG5hdmVnYWRvciBwYXJhIGNvb2tpZXM7IGRlc3BsZWdhYmxlIHJldGlyYWRvCiAg
:::ICAgICAgICAgICAgICAgICAgICAjIGVuIHYyLjI5LCBwZXJvIHNpIHF1ZWTDsyBn
:::dWFyZGFkbyBzZSBzaWd1ZSB1c2FuZG8KICAgICdidXNjYWRvcl9vY3VsdG8nOiBG
:::YWxzZSwgICMgdjIuMjc6IGdydXBvIMKrQnVzY2FyIGNhbmNpb25lc8K7IGNvbGFw
:::c2Fkbwp9CgoKZGVmIGNhcmdhcl9hanVzdGVzKCk6CiAgICBhID0gZGljdChBSlVT
:::VEVTX0RFRkVDVE8pCiAgICB0cnk6CiAgICAgICAgYS51cGRhdGUoanNvbi5sb2Fk
:::cyhSVVRBX0FKVVNURVMucmVhZF90ZXh0KGVuY29kaW5nPSd1dGYtOCcpKSkKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgYS5wb3AoJ25hdmVn
:::YWRvcicsIE5vbmUpICAjIHYyLjIgbyBhbnRlcmlvcjogbGEgc2VjY2lvbiBkZSBj
:::b29raWVzIHlhIG5vIGV4aXN0ZQogICAgIyBtaWdyYWNpb25lcyBkZWwgZGVzdGlu
:::byBkZSBndWFyZGFkbzoKICAgICMgIMK3IHYyLjAvMi4xIHVzYWJhIE11c2ljL1lU
:::RG93bmxvYWRlcgogICAgIyAgwrcgdjIuMiB1c2FiYSBsYSBjYXJwZXRhIGRlbCBw
:::cm9ncmFtYSAoQXBwRGF0YVxSb2FtaW5nXE11c2lrQUxBTikKICAgICMgRGVzZGUg
:::bGEgdjIuMyBlbCBkZXN0aW5vIHBvciBkZWZlY3RvIGVzIGxhIGNhcnBldGEgTXVz
:::aWNhIGRlbCB1c3VhcmlvLAogICAgIyBhc2kgcXVlIHNpIGVsIGFqdXN0ZSBhcHVu
:::dGEgYSBjdWFscXVpZXJhIGRlIGxvcyBkb3MsIHNlIGFjdHVhbGl6YS4KICAgIGRl
:::c3Rpbm8gPSBzdHIoYS5nZXQoJ2Rlc3Rpbm8nKSBvciAnJykucmVwbGFjZSgnXFwn
:::LCAnLycpLnJzdHJpcCgnLycpLmxvd2VyKCkKICAgIGlmICd5dGRvd25sb2FkZXIn
:::IGluIGRlc3Rpbm86CiAgICAgICAgYVsnZGVzdGlubyddID0gQUpVU1RFU19ERUZF
:::Q1RPWydkZXN0aW5vJ10KICAgIGVsc2U6CiAgICAgICAgdmllam8gPSBfZGVzdGlu
:::b19hcHBkYXRhX3ZpZWpvKCkucmVwbGFjZSgnXFwnLCAnLycpLnJzdHJpcCgnLycp
:::Lmxvd2VyKCkKICAgICAgICBpZiBkZXN0aW5vIGFuZCAoZGVzdGlubyA9PSB2aWVq
:::bwogICAgICAgICAgICAgICAgICAgICAgICBvciBkZXN0aW5vLnN0YXJ0c3dpdGgo
:::dmllam8gKyAnLycpKToKICAgICAgICAgICAgYVsnZGVzdGlubyddID0gQUpVU1RF
:::U19ERUZFQ1RPWydkZXN0aW5vJ10KICAgIHJldHVybiBhCgoKZGVmIGd1YXJkYXJf
:::YWp1c3RlcygpOgogICAgdHJ5OgogICAgICAgIFJVVEFfQUpVU1RFUy53cml0ZV90
:::ZXh0KAogICAgICAgICAgICBqc29uLmR1bXBzKEFKVVNURVMsIGVuc3VyZV9hc2Np
:::aT1GYWxzZSwgaW5kZW50PTIpLAogICAgICAgICAgICBlbmNvZGluZz0ndXRmLTgn
:::KQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoKQUpVU1RFUyA9
:::IGNhcmdhcl9hanVzdGVzKCkKCiMgdjIuMjc6IGVsIHRlbWEgcG9yIGRlZmVjdG8g
:::cGFzYSBhIHNlciDCq0FsYW5zIFRvdWNowrsuIFNpIGVsIGFqdXN0ZQojIGd1YXJk
:::YWRvIHNpZ3VlIHNpZW5kbyBlbCBhbnRpZ3VvIGRlZmVjdG8gKE9zY3VybykgeSBl
:::bCB1c3VhcmlvIGHDum4KIyBubyBoYSBlbGVnaWRvIHRlbWEgY29uIGVzdGEgdmVy
:::c2lvbiwgc2UgcGFzYSBVTkEgdW5pY2EgdmV6IGEgQWxhbnMKIyBUb3VjaDsgbGEg
:::bWFyY2EgdGVtYV9lbGVnaWRvX3YyNyBoYWNlIHF1ZSBkZXNwdWVzIHNlIHJlc3Bl
:::dGUgZWwKIyB0ZW1hIHF1ZSBlbCB1c3VhcmlvIGVsaWphIChPc2N1cm8gaW5jbHVp
:::ZG8pLgppZiAoQUpVU1RFUy5nZXQoJ3RlbWEnKSA9PSAnT3NjdXJvJwogICAgICAg
:::IGFuZCBub3QgQUpVU1RFUy5nZXQoJ3RlbWFfZWxlZ2lkb192MjcnKSk6CiAgICBB
:::SlVTVEVTWyd0ZW1hJ10gPSAnQWxhbnMgVG91Y2gnCiAgICBBSlVTVEVTWyd0ZW1h
:::X2VsZWdpZG9fdjI3J10gPSBUcnVlCiAgICBndWFyZGFyX2FqdXN0ZXMoKQoKCiMg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBkZXNpbnN0
:::YWxhY2nDs24gKHYyLjI1KQpkZWYgX2Rpcl9lc2NyaXRvcmlvX2xpbnV4KCk6CiAg
:::ICAiIiJDYXJwZXRhIGRlbCBFc2NyaXRvcmlvIHJlYWwgZGVsIHVzdWFyaW8gKHJl
:::c3BldGEgWERHKS4iIiIKICAgIGlmIG9zLm5hbWUgIT0gJ250JzoKICAgICAgICB0
:::cnk6CiAgICAgICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1bihbJ3hkZy11c2VyLWRp
:::cicsICdERVNLVE9QJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBz
:::dGRvdXQ9c3VicHJvY2Vzcy5QSVBFLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCwgdGV4dD1UcnVlLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgdGltZW91dD01KQogICAgICAgICAg
:::ICBkID0gKHIuc3Rkb3V0IG9yICcnKS5zdHJpcCgpCiAgICAgICAgICAgIGlmIGQg
:::YW5kIFBhdGgoZCkuaXNfZGlyKCk6CiAgICAgICAgICAgICAgICByZXR1cm4gUGF0
:::aChkKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MK
:::ICAgIHJldHVybiBQYXRoLmhvbWUoKSAvICdEZXNrdG9wJwoKCmRlZiBfZGVzaW5z
:::dGFsYXJfcHJvZ3JhbWEoKToKICAgICIiIkJvcnJhIFRPRE9TIGxvcyBhcmNoaXZv
:::cyBkZWwgUFJPR1JBTUEgKG51bmNhIGxhIG3DunNpY2EgZGVzY2FyZ2FkYSkuCiAg
:::ICBEZXZ1ZWx2ZSBsYSBsaXN0YSBkZSBjb3NhcyBxdWUgbm8gc2UgcHVkaWVyb24g
:::Ym9ycmFyIHlhIG1pc21vLgoKICAgIEVuIFdpbmRvd3MgZWwgcHl0aG9uIGVuIGVq
:::ZWN1Y2nDs24gdml2ZSBERU5UUk8gZGUgbGEgY2FycGV0YSBkZSBkYXRvcwogICAg
:::KCVBUFBEQVRBJVxcTXVzaWtBTEFOXFxydW50aW1lKSwgYXPDrSBxdWUgZXNhIGNh
:::cnBldGEgbm8gc2UgcHVlZGUKICAgIGJvcnJhciBlbnRlcmEgbWllbnRyYXMgbGEg
:::YXBwIGNvcnJlOiBzZSBib3JyYSBsbyBxdWUgc2UgcHVlZGEgeSBlbAogICAgcmVz
:::dG8gbG8gZWxpbWluYSB1biBjbWQgYXBhcnRlIHkgb2N1bHRvIChfbGltcGllemFf
:::ZGlmZXJpZGFfd2luZG93cykKICAgIGVuIGN1YW50byBsYSB2ZW50YW5hIHNlIGNp
:::ZXJyYS4iIiIKICAgIGZhbGxvcyA9IFtdCgogICAgZGVmIF9mYWxsYShwLCBlKToK
:::ICAgICAgICBmYWxsb3MuYXBwZW5kKGYne3B9ICh7dHlwZShlKS5fX25hbWVfX30p
:::JykKCiAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgYmFzZSA9IG9zLmVu
:::dmlyb24uZ2V0KCdBUFBEQVRBJykKICAgICAgICBhcHBkaXIgPSBQYXRoKGJhc2Up
:::IC8gJ011c2lrQUxBTicgaWYgYmFzZSBlbHNlIEFQUF9ESVIKICAgICAgICBpbnN0
:::YWxhZG9yID0gc3RyKEFKVVNURVMuZ2V0KCdpbnN0YWxhZG9yJykgb3IgJycpLnN0
:::cmlwKCkKICAgICAgICBpZiBpbnN0YWxhZG9yOgogICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICBQYXRoKGluc3RhbGFkb3IpLnVubGluaygpCiAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIF9mYWxs
:::YShpbnN0YWxhZG9yLCBlKQogICAgICAgIHRyeToKICAgICAgICAgICAgc2h1dGls
:::LnJtdHJlZShhcHBkaXIpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgZm9yIHAgaW4gc29ydGVkKGFwcGRpci5yZ2xvYignKicpLCByZXZlcnNl
:::PVRydWUpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAg
:::IGlmIHAuaXNfZmlsZSgpIG9yIHAuaXNfc3ltbGluaygpOgogICAgICAgICAgICAg
:::ICAgICAgICAgICBwLnVubGluaygpCiAgICAgICAgICAgICAgICAgICAgZWxpZiBw
:::LmlzX2RpcigpOgogICAgICAgICAgICAgICAgICAgICAgICBwLnJtZGlyKCkKICAg
:::ICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgIHJldHVybiBmYWxsb3MKCiAgICAjIC0tLS0gTGludXg6
:::IGVsIGluc3RhbGFkb3IgY3JlYSB0b2RvIGNvbiBub21icmVzIGZpam9zIC0tLS0K
:::ICAgIGhvbWUgPSBQYXRoLmhvbWUoKQogICAgY2ZnID0gUGF0aChvcy5lbnZpcm9u
:::LmdldCgnWERHX0NPTkZJR19IT01FJykgb3IgaG9tZSAvICcuY29uZmlnJykKICAg
:::IGluc3QgPSBzdHIoQUpVU1RFUy5nZXQoJ2luc3RhbGFkb3InKSBvciAnJykuc3Ry
:::aXAoKQogICAgY2FuZGlkYXRvcyA9IFsKICAgICAgICBob21lIC8gJ011c2lrQUxB
:::Ti5zaCcsCiAgICAgICAgaG9tZSAvICcubG9jYWwnIC8gJ3NoYXJlJyAvICdhcHBs
:::aWNhdGlvbnMnIC8gJ011c2lrQUxBTi5kZXNrdG9wJywKICAgICAgICBjZmcgLyAn
:::ZmlzaCcgLyAnZnVuY3Rpb25zJyAvICdtdXNpa2FsYW4uZmlzaCcsCiAgICAgICAg
:::aG9tZSAvICcubG9jYWwnIC8gJ2JpbicgLyAnbXVzaWthbGFuJywKICAgIF0KICAg
:::IGZvciBkIGluIHtzdHIoX2Rpcl9lc2NyaXRvcmlvX2xpbnV4KCkpLCBzdHIoaG9t
:::ZSAvICdEZXNrdG9wJyksCiAgICAgICAgICAgICAgc3RyKGhvbWUgLyAnRXNjcml0
:::b3JpbycpfToKICAgICAgICBjYW5kaWRhdG9zLmFwcGVuZChQYXRoKGQpIC8gJ011
:::c2lrQUxBTi5kZXNrdG9wJykKICAgIGlmIGluc3Q6CiAgICAgICAgY2FuZGlkYXRv
:::cy5hcHBlbmQoUGF0aChpbnN0KSkKICAgIHZpc3RvcyA9IHNldCgpCiAgICBmb3Ig
:::cCBpbiBjYW5kaWRhdG9zOgogICAgICAgIHNwID0gc3RyKHApCiAgICAgICAgaWYg
:::c3AgaW4gdmlzdG9zOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHZpc3Rv
:::cy5hZGQoc3ApCiAgICAgICAgdHJ5OgogICAgICAgICAgICBpZiBub3QgcC5leGlz
:::dHMoKSBhbmQgbm90IHAuaXNfc3ltbGluaygpOgogICAgICAgICAgICAgICAgY29u
:::dGludWUKICAgICAgICAgICAgaWYgcC5zdWZmaXggPT0gJy5zaCcgb3IgKGluc3Qg
:::YW5kIHNwID09IGluc3QpOgogICAgICAgICAgICAgICAgIyBQb3Igc2VndXJpZGFk
:::OiBzb2xvIGJvcnJhciBzaSBlbCBhcmNoaXZvIGVzIHJlYWxtZW50ZQogICAgICAg
:::ICAgICAgICAgIyBlbCBpbnN0YWxhZG9yIGRlIE11c2lrQUxBTiB5IG5vIG90cmEg
:::Y29zYSBjb24gZXNlIG5vbWJyZS4KICAgICAgICAgICAgICAgIGNhYiA9IHAucmVh
:::ZF90ZXh0KGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFjZScpWzo0MDBd
:::CiAgICAgICAgICAgICAgICBpZiAnbXVzaWthbGFuJyBub3QgaW4gY2FiLmxvd2Vy
:::KCk6CiAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgcC51
:::bmxpbmsoKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAg
:::ICAgX2ZhbGxhKHAsIGUpCiAgICBzaHV0aWwucm10cmVlKEFQUF9ESVIsIGlnbm9y
:::ZV9lcnJvcnM9VHJ1ZSkKICAgIGlmIEFQUF9ESVIuZXhpc3RzKCk6CiAgICAgICAg
:::ZmFsbG9zLmFwcGVuZChzdHIoQVBQX0RJUikgKyAnIChubyBzZSBwdWRvIGJvcnJh
:::ciBkZWwgdG9kbyknKQogICAgcmV0dXJuIGZhbGxvcwoKCmRlZiBfbGltcGllemFf
:::ZGlmZXJpZGFfd2luZG93cygpOgogICAgIiIiQ29tYW5kbyBhcGFydGUgeSBPQ1VM
:::VE8gcXVlIGJvcnJhIGxhIGNhcnBldGEgZGUgZGF0b3MgeSBlbCAuYmF0CiAgICBj
:::dWFuZG8gbGEgYXBwIHlhIHNlIGhhIGNlcnJhZG8gKHN1IHB5dGhvbncgYmxvcXVl
:::YSBsb3MgYXJjaGl2b3MKICAgIG1pZW50cmFzIGNvcnJlKS4gRXNwZXJhIDIgcywg
:::Ym9ycmEgeSByZWludGVudGEgdW5hIHZleiBtw6FzLiIiIgogICAgYmFzZSA9IG9z
:::LmVudmlyb24uZ2V0KCdBUFBEQVRBJykKICAgIGFwcGRpciA9IFBhdGgoYmFzZSkg
:::LyAnTXVzaWtBTEFOJyBpZiBiYXNlIGVsc2UgQVBQX0RJUgogICAgaW5zdGFsYWRv
:::ciA9IHN0cihBSlVTVEVTLmdldCgnaW5zdGFsYWRvcicpIG9yICcnKS5zdHJpcCgp
:::CiAgICBvcmRlbiA9ICgndGltZW91dCAvdCAyIC9ub2JyZWFrID5udWwgJiBybWRp
:::ciAvcyAvcSAiJwogICAgICAgICAgICAgKyBzdHIoYXBwZGlyKSArICciJwogICAg
:::ICAgICAgICAgJyAmIHBpbmcgLW4gMiAxMjcuMC4wLjEgPm51bCcKICAgICAgICAg
:::ICAgICcgJiBybWRpciAvcyAvcSAiJyArIHN0cihhcHBkaXIpICsgJyInKQogICAg
:::aWYgaW5zdGFsYWRvcjoKICAgICAgICBvcmRlbiArPSAnICYgZGVsIC9mIC9xICIn
:::ICsgaW5zdGFsYWRvciArICciJwogICAgdHJ5OgogICAgICAgICMgQ1JFQVRFX05P
:::X1dJTkRPVyAoMHgwODAwMDAwMCk6IHNpbiBjb25zb2xhIHBhcnBhZGVhbnRlCiAg
:::ICAgICAgc3VicHJvY2Vzcy5Qb3BlbihvcmRlbiwgc2hlbGw9VHJ1ZSwgY3JlYXRp
:::b25mbGFncz0weDA4MDAwMDAwKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICBwYXNzCgoKZGVmIF9ndWFyZGFyX2luc3RhbGFkb3JfZGVzZGVfZW50b3Jubygp
:::OgogICAgIiIiW3YyLjI1XSBFbCBpbnN0YWxhZG9yICguc2ggZGUgTGludXggLyAu
:::YmF0IGRlIFdpbmRvd3MpIGF2aXNhIGRlIHN1CiAgICBydXRhIGNvbiBsYSB2YXJp
:::YWJsZSBkZSBlbnRvcm5vIE1VU0lLQUxBTl9JTlNUQUxBRE9SOiBzZSBndWFyZGEg
:::ZW4KICAgIGxvcyBhanVzdGVzIHBhcmEgcXVlIE9wY2lvbmVzIHB1ZWRhIHJlaW5z
:::dGFsYXIvcmVwYXJhciB5IHBhcmEgcXVlIGxhCiAgICBkZXNpbnN0YWxhY2nDs24g
:::c2VwYSBkw7NuZGUgZXN0w6EgZWwgaW5zdGFsYWRvci4iIiIKICAgIGluc19lbnYg
:::PSBvcy5lbnZpcm9uLmdldCgnTVVTSUtBTEFOX0lOU1RBTEFET1InKSBvciAnJwog
:::ICAgaWYgaW5zX2VudiBhbmQgUGF0aChpbnNfZW52KS5pc19maWxlKCk6CiAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICBpbnNfcmVzID0gc3RyKFBhdGgoaW5zX2Vudiku
:::cmVzb2x2ZSgpKQogICAgICAgICAgICBpZiBBSlVTVEVTLmdldCgnaW5zdGFsYWRv
:::cicpICE9IGluc19yZXM6CiAgICAgICAgICAgICAgICBBSlVTVEVTWydpbnN0YWxh
:::ZG9yJ10gPSBpbnNfcmVzCiAgICAgICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMo
:::KQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKCgoj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gdXRpbHMKZGVmIGZtdF90YW0obik6CiAgICBpZiBu
:::b3QgbjoKICAgICAgICByZXR1cm4gJ+KAlCcKICAgIG4gPSBmbG9hdChuKQogICAg
:::Zm9yIHUgaW4gKCdCJywgJ0tpQicsICdNaUInLCAnR2lCJyk6CiAgICAgICAgaWYg
:::biA8IDEwMjQgb3IgdSA9PSAnR2lCJzoKICAgICAgICAgICAgcmV0dXJuIGYne2lu
:::dChuKX0ge3V9JyBpZiB1ID09ICdCJyBlbHNlIGYne246LjFmfSB7dX0nCiAgICAg
:::ICAgbiAvPSAxMDI0CgoKZGVmIGZtdF90aWVtKHMpOgogICAgaWYgcyBpcyBOb25l
:::OgogICAgICAgIHJldHVybiAn4oCUJwogICAgcyA9IGludChzKQogICAgaCwgciA9
:::IGRpdm1vZChzLCAzNjAwKQogICAgbSwgeCA9IGRpdm1vZChyLCA2MCkKICAgIHJl
:::dHVybiBmJ3tofTp7bTowMmR9Ont4OjAyZH0nIGlmIGggZWxzZSBmJ3ttOjAyZH06
:::e3g6MDJkfScKCgpkZWYgbGltcGlhcl9ub21icmUodCk6CiAgICB0ID0gcmUuc3Vi
:::KHInWzw+OiIvXFx8PypceDAwLVx4MWZdJywgJ18nLCBzdHIodCkpLnN0cmlwKCcg
:::LicpCiAgICByZXR1cm4gdFs6MTUwXSBvciAnc2luX3RpdHVsbycKCgpkZWYgc2lu
:::X3BsYXlsaXN0KHVybCk6CiAgICAiIiJRdWl0YSBlbCBwYXLDoW1ldHJvIGxpc3Q9
:::IGRlIGxhIFVSTCAobW9kbyBzb2xvIHZpZGVvKS4iIiIKICAgIHRyeToKICAgICAg
:::ICBwID0gdXJscGFyc2UodXJsKQogICAgICAgIHEgPSBwYXJzZV9xcyhwLnF1ZXJ5
:::KQogICAgICAgIGlmICdsaXN0JyBpbiBxOgogICAgICAgICAgICBkZWwgcVsnbGlz
:::dCddCiAgICAgICAgICAgIHJldHVybiB1cmx1bnBhcnNlKHAuX3JlcGxhY2UocXVl
:::cnk9dXJsZW5jb2RlKHEsIGRvc2VxPVRydWUpKSksIFRydWUKICAgIGV4Y2VwdCBF
:::eGNlcHRpb246CiAgICAgICAgcGFzcwogICAgcmV0dXJuIHVybCwgRmFsc2UKCgoj
:::IHYyLjI3OiBwYXJhbWV0cm8gwqtzcMK7IGRlbCBmaWx0cm8gb2ZpY2lhbCBkZSBD
:::QU5DSU9ORVMgZGUgbGEgYnVzcXVlZGEKIyBkZSBtdXNpYy55b3V0dWJlLmNvbSAo
:::dmlhIFlvdXR1YmVNdXNpY1NlYXJjaFVSTElFIGRlIHl0LWRscCkKU1BfQ0FOQ0lP
:::TkVTX1lUTSA9ICdFZ1dLQVFJSUFXb0tFQW9RQXhBRUVBa1FCUSUzRCUzRCcKCiMg
:::djIuMjg6IGNhZGEgdGFyZWEgU09MTyBkZXNhY3RpdmEgU1VTIGJvdG9uZXMuIEFu
:::dGVzIGN1YWxxdWllciB0YXJlYQojIChpbmNsdWlkYSBsYSBidXNxdWVkYSkgZGVz
:::YWN0aXZhYmEgVE9ETyBlbCBwYW5lbDogZGVzY2FyZ2FyLAojIGNvbXByb2Jhciwg
:::YWJyaXIvY2FtYmlhciBjYXJwZXRhIHkgb3BjaW9uZXMgc2UgcXVlZGFiYW4gbXVl
:::cnRvcywgeQojIGNvbiBlbCBmYWxsbyBkZWwgwqtmaW7CuyBkZSBsYSBidXNxdWVk
:::YSAodjIuMjcpIHNlIHF1ZWRhYmFuIG11ZXJ0b3MKIyBQQVJBIFNJRU1QUkUuIExv
:::cyBub21icmVzIHNvbiBhdHJpYnV0b3MgZGUgbGEgQXBwOyBsbyBxdWUgbm8gZXN0
:::ZQojIGVuIGxhIGxpc3RhIChjYXJwZXRhLCBvcGNpb25lcywgcGVnYXIuLi4pIE5V
:::TkNBIHNlIGRlc2FjdGl2YS4KR1JVUE9TX0FDQ0lPTiA9IHsKICAgICdidXNxdWVk
:::YSc6ICgnYnRuX2J1c2NhcicsICdidG5fYnVzcV94JyksCiAgICAnZGVzY2FyZ2En
:::OiAoJ2J0bl9kZXNjYXJnYXInLCAnYnRuX2Rlc2Nfc2VsJyksCiAgICAnZXN0aW1h
:::Y2lvbic6ICgnYnRuX2VzdGltYXInLCksCiAgICAnY29tcHJvYmFjaW9uJzogKCdi
:::dG5fY29tcHJvYmFyJywpLAogICAgJ2FjdHVhbGl6YWNpb24nOiAoKSwKICAgICMg
:::djIuMzE6IGVsIGNvbXBsZXRhZG9yIGRlIG1ldGFkYXRvcyBzb2xvIGRlc2FjdGl2
:::YSBTVSBib3RvbgogICAgJ21ldGFkYXRvcyc6ICgnYnRuX29wX21ldGEnLCksCn0K
:::CgpkZWYgX2NvbXBsZXRhcl9jYW5hbGVzKGl0ZW1zLCBoaWxvcz02KToKICAgICIi
:::InYyLjI3OiBsYSBiw7pzcXVlZGEgcGxhbmEgZGUgWW91VHViZSBNdXNpYyB0cmFl
:::IHNvbG8gaWQgeSB0w610dWxvCiAgICAoc2luIGNhbmFsKS4gRXN0byBjb21wbGV0
:::YSBlbCBDQU5BTCBkZSBjYWRhIHJlc3VsdGFkbyBjb24gZWwKICAgIGVuZHBvaW50
:::IHDDumJsaWNvIG9lbWJlZCBkZSBZb3VUdWJlOiB1bmEgcGV0aWNpw7NuIEhUVFAg
:::bGlnZXJhIHF1ZQogICAgTk8gcGFzYSBwb3IgbGEgdmVyaWZpY2FjacOzbiBhbnRp
:::LWJvdCBkZWwgcmVwcm9kdWN0b3IgKGEgZGlmZXJlbmNpYQogICAgZGUgZXh0cmFl
:::ciBjYWRhIHZpZGVvIGNvbiB5dC1kbHAsIHF1ZSBzw60gbGEgZGlzcGFyYSkuIFZh
:::IGVuCiAgICBwYXJhbGVsbyB5IGVzIGJlc3QtZWZmb3J0OiBsbyBxdWUgbm8gc2Ug
:::Y29tcGxldGUgc2UgbXVlc3RyYSBjb24KICAgIMKr4oCUwrsgeSBqYW3DoXMgcm9t
:::cGUgbGEgbGlzdGEgeWEgY29uc2VndWlkYS4iIiIKICAgIHRyeToKICAgICAgICBm
:::cm9tIGNvbmN1cnJlbnQuZnV0dXJlcyBpbXBvcnQgVGhyZWFkUG9vbEV4ZWN1dG9y
:::CiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybgoKICAgIGRlZiB0
:::cmFiYWpvKGl0KToKICAgICAgICB0cnk6CiAgICAgICAgICAgIHUgPSAoJ2h0dHBz
:::Oi8vd3d3LnlvdXR1YmUuY29tL29lbWJlZD91cmw9JwogICAgICAgICAgICAgICAg
:::ICsgJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIGl0WydpZCdd
:::CiAgICAgICAgICAgICAgICAgKyAnJmZvcm1hdD1qc29uJykKICAgICAgICAgICAg
:::ciA9IHVybG9wZW4oUmVxdWVzdCh1LCBoZWFkZXJzPXsnVXNlci1BZ2VudCc6ICdN
:::b3ppbGxhLzUuMCd9KSwKICAgICAgICAgICAgICAgICAgICAgICAgdGltZW91dD0x
:::MCkKICAgICAgICAgICAgZCA9IGpzb24ubG9hZHMoci5yZWFkKCkuZGVjb2RlKCd1
:::dGYtOCcpKQogICAgICAgICAgICBjYW5hbCA9IHN0cihkLmdldCgnYXV0aG9yX25h
:::bWUnKSBvciAnJykuc3RyaXAoKQogICAgICAgICAgICAjIGxvcyBjYW5hbGVzIGRl
:::IG3DunNpY2EgZGUgWW91VHViZSBsbGV2YW4gZWwgc3VmaWpvIMKrIC0gVG9waWPC
:::uwogICAgICAgICAgICBjYW5hbCA9IHJlLnN1YihyJ1xzKy1ccytUb3BpYyQnLCAn
:::JywgY2FuYWwpLnN0cmlwKCkKICAgICAgICAgICAgaWYgY2FuYWw6CiAgICAgICAg
:::ICAgICAgICBpdFsnY2FuYWwnXSA9IGNhbmFsWzozOF0KICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCgogICAgdHJ5OgogICAgICAgIHdp
:::dGggVGhyZWFkUG9vbEV4ZWN1dG9yKG1heF93b3JrZXJzPW1heCgxLCBoaWxvcykp
:::IGFzIHBvb2w6CiAgICAgICAgICAgIGxpc3QocG9vbC5tYXAodHJhYmFqbywgaXRl
:::bXMpKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCgoKZGVmIF9p
:::dGVtc19kZV9idXNxdWVkYShpbmZvKToKICAgICIiIkNvbnZpZXJ0ZSBsYXMgZW50
:::cmFkYXMgcGxhbmFzIGRlIHVuYSBidXNxdWVkYSAoZGUgWW91VHViZSBNdXNpYwog
:::ICAgbyBkZSBZb3VUdWJlKSBlbiBsYSBsaXN0YSBkZSBkaWN0cyBxdWUgcGludGEg
:::bGEgdGFibGEgZGVsIGJ1c2NhZG9yLgogICAgU2UgcXVlZGEgc29sbyBjb24gVklE
:::RU9TIGluZGl2aWR1YWxlcyAoZGVzY2FydGEgYWxidW1lcywgbGlzdGFzIHkKICAg
:::IGFydGlzdGFzIHF1ZSBjdWVsYW4gZW4gbGEgYnVzcXVlZGEgZGUgTXVzaWMpLCBx
:::dWl0YSBkdXBsaWNhZG9zIHkKICAgIG5vcm1hbGl6YSBsYXMgVVJMcyBhIHd3dy55
:::b3V0dWJlLmNvbS93YXRjaD92PS4uLiIiIgogICAgaXRlbXMgPSBbXQogICAgdmlz
:::dG9zID0gc2V0KCkKICAgIGZvciBlIGluIChpbmZvLmdldCgnZW50cmllcycpIG9y
:::IFtdKToKICAgICAgICB1ID0gc3RyKGUuZ2V0KCd1cmwnKSBvciBlLmdldCgnd2Vi
:::cGFnZV91cmwnKSBvciAnJykKICAgICAgICBlaWQgPSBzdHIoZS5nZXQoJ2lkJykg
:::b3IgJycpCiAgICAgICAgaWYgdSBhbmQgbm90IHUuc3RhcnRzd2l0aCgnaHR0cCcp
:::OgogICAgICAgICAgICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNo
:::P3Y9JyArIChlaWQgb3IgdSkKICAgICAgICBlbGlmIG5vdCB1IGFuZCBlaWQ6CiAg
:::ICAgICAgICAgIHUgPSAnaHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0n
:::ICsgZWlkCiAgICAgICAgaWYgbm90IHUuc3RhcnRzd2l0aCgnaHR0cCcpOgogICAg
:::ICAgICAgICBjb250aW51ZQogICAgICAgIGlmICcvd2F0Y2gnIG5vdCBpbiB1IGFu
:::ZCAneW91dHUuYmUvJyBub3QgaW4gdToKICAgICAgICAgICAgY29udGludWUgICMg
:::YWxidW0sIGxpc3RhIGRlIHJlcHJvZHVjY2lvbiBvIGFydGlzdGEKICAgICAgICBt
:::ID0gKHJlLnNlYXJjaChyJ1s/Jl12PShbQS1aYS16MC05Xy1dezYsfSknLCB1KQog
:::ICAgICAgICAgICAgb3IgcmUuc2VhcmNoKHIneW91dHVcLmJlLyhbQS1aYS16MC05
:::Xy1dezYsfSknLCB1KSkKICAgICAgICB2aWQgPSBtLmdyb3VwKDEpIGlmIG0gZWxz
:::ZSAoZWlkIG9yIE5vbmUpCiAgICAgICAgaWYgbm90IHZpZCBvciB2aWQgaW4gdmlz
:::dG9zOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIHZpc3Rvcy5hZGQodmlk
:::KQogICAgICAgIHUgPSByZS5zdWIocideaHR0cHM/Oi8vbXVzaWNcLnlvdXR1YmVc
:::LmNvbS8nLAogICAgICAgICAgICAgICAgICAgJ2h0dHBzOi8vd3d3LnlvdXR1YmUu
:::Y29tLycsIHUpCiAgICAgICAgZHVyID0gZS5nZXQoJ2R1cmF0aW9uJykKICAgICAg
:::ICBpdGVtcy5hcHBlbmQoZGljdCgKICAgICAgICAgICAgdXJsPXUsCiAgICAgICAg
:::ICAgIGlkPXZpZCwKICAgICAgICAgICAgdGl0dWxvPXN0cihlLmdldCgndGl0bGUn
:::KSBvciAnPycpWzo5MF0sCiAgICAgICAgICAgIGNhbmFsPXN0cihlLmdldCgnY2hh
:::bm5lbCcpIG9yIGUuZ2V0KCd1cGxvYWRlcicpIG9yICcnKVs6MzhdLAogICAgICAg
:::ICAgICBkdXI9KGludChkdXIpIGlmIGlzaW5zdGFuY2UoZHVyLCAoaW50LCBmbG9h
:::dCkpCiAgICAgICAgICAgICAgICAgYW5kIGR1ciBlbHNlIE5vbmUpKSkKICAgIHJl
:::dHVybiBpdGVtcwoKCmRlZiBlc191cmxfcGxheWxpc3QodXJsKToKICAgICIiIlRy
:::dWUgc2kgbGEgVVJMIHBlcnRlbmVjZSBhIHVuYSBsaXN0YSBkZSByZXByb2R1Y2Np
:::w7NuIChsbGV2YSBsaXN0PSkuIiIiCiAgICB0cnk6CiAgICAgICAgcmV0dXJuICds
:::aXN0JyBpbiBwYXJzZV9xcyh1cmxwYXJzZSh1cmwpLnF1ZXJ5KQogICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYgZXNfc29sb19s
:::aXN0YSh1cmwpOgogICAgIiIiVHJ1ZSBzaSBsYSBVUkwgZXMgdW5hIHBsYXlsaXN0
:::IHB1cmEsIHNpbiB2aWRlbyBpbmRpdmlkdWFsIChzaW4gdj0pLiIiIgogICAgdHJ5
:::OgogICAgICAgIHAgPSB1cmxwYXJzZSh1cmwpCiAgICAgICAgaWYgJ3YnIGluIHBh
:::cnNlX3FzKHAucXVlcnkpIG9yICd5b3V0dS5iZScgaW4gKHAubmV0bG9jIG9yICcn
:::KToKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgcmV0dXJuIChwLnBh
:::dGggb3IgJycpLnJzdHJpcCgnLycpLmVuZHN3aXRoKCcvcGxheWxpc3QnKQogICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYgcnV0
:::YV9leHBhbmQocCk6CiAgICAiIiJDb252aWVydGUgbG8gZXNjcml0byBlbiBlbCBj
:::YW1wbyBkZSBjYXJwZXRhIGVuIHVuYSBydXRhIGRlCiAgICB2ZXJkYWQ6IGV4cGFu
:::ZGUgfiB5IH51c3VhcmlvIChvcy5wYXRoLmV4cGFuZHZhcnMgTk8gbG9zIGV4cGFu
:::ZGUpCiAgICB5IGxhcyB2YXJpYWJsZXMgZGUgZW50b3JubywgeSBxdWl0YSBjb21p
:::bGxhcyBzb2JyYW50ZXMuIiIiCiAgICByZXR1cm4gUGF0aChvcy5wYXRoLmV4cGFu
:::ZHVzZXIoCiAgICAgICAgb3MucGF0aC5leHBhbmR2YXJzKHN0cihwKS5zdHJpcCgp
:::LnN0cmlwKCciJykpKSkKCgpkZWYgYWJyaXJfY2FycGV0YShydXRhKToKICAgICIi
:::IkFicmUgbGEgY2FycGV0YSBlbiBlbCBnZXN0b3IgZGUgYXJjaGl2b3MgZGVsIHNp
:::c3RlbWEuCiAgICBEZXZ1ZWx2ZSBUcnVlIHNpIHNlIGxhbnpvIGFsZ3VuIHZpc29y
:::ICh2Mi4yOCkuIEVuIExpbnV4IHhkZy1vcGVuCiAgICBhIHZlY2VzIG5vIGV4aXN0
:::ZSwgbyBleGlzdGUgcGVybyBubyBzYWJlIHF1ZSBoYWNlciBjb24gbGEgcnV0YQog
:::ICAgKHNpbiBHVmZzLCBzaW4gbmF2ZWdhZG9yIHBvciBkZWZlY3RvLi4uKSB5IHNh
:::bGlhIHNpbiBhYnJpciBOQURBIHkKICAgIHNpbiBhdmlzYXI6IGFob3JhIHNlIHBy
:::dWViYW4gdmFyaW9zIHZpc29yZXMgcG9yIG9yZGVuIHkgZWwgcXVlCiAgICBmYWxs
:::ZSByYXBpZG8gZGVqYSBwYXNvIGFsIHNpZ3VpZW50ZS4gV2luZG93cyBubyBjYW1i
:::aWEuIiIiCiAgICBwID0gc3RyKHJ1dGEpCiAgICBpZiBvcy5uYW1lID09ICdudCc6
:::CiAgICAgICAgdHJ5OgogICAgICAgICAgICBvcy5zdGFydGZpbGUocCkgICMgbm9x
:::YTogc29sbyBXaW5kb3dzCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAg
:::ZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICB2
:::aXNvcmVzID0gKAogICAgICAgIChbJ3hkZy1vcGVuJywgcF0sIFRydWUpLCAgICAg
:::ICMgZ2VuZXJpY286IG1pcmFyIHNpIGZhbGxhIHJhcGlkbwogICAgICAgIChbJ2dp
:::bycsICdvcGVuJywgcF0sIFRydWUpLAogICAgICAgIChbJ2tkZS1vcGVuNScsIHBd
:::LCBGYWxzZSksCiAgICAgICAgKFsna2RlLW9wZW4nLCBwXSwgRmFsc2UpLAogICAg
:::ICAgIChbJ3BjbWFuZm0tcXQnLCBwXSwgRmFsc2UpLAogICAgICAgIChbJ3RodW5h
:::cicsIHBdLCBGYWxzZSksCiAgICAgICAgKFsnbmF1dGlsdXMnLCBwXSwgRmFsc2Up
:::LAogICAgICAgIChbJ2RvbHBoaW4nLCBwXSwgRmFsc2UpLAogICAgKQogICAgZm9y
:::IGNtZCwgZXNwZXJhciBpbiB2aXNvcmVzOgogICAgICAgIGV4ZSA9IHNodXRpbC53
:::aGljaChjbWRbMF0pCiAgICAgICAgaWYgbm90IGV4ZToKICAgICAgICAgICAgY29u
:::dGludWUKICAgICAgICB0cnk6CiAgICAgICAgICAgIHByb2MgPSBzdWJwcm9jZXNz
:::LlBvcGVuKAogICAgICAgICAgICAgICAgY21kLCBzdGRvdXQ9c3VicHJvY2Vzcy5E
:::RVZOVUxMLAogICAgICAgICAgICAgICAgc3RkZXJyPXN1YnByb2Nlc3MuREVWTlVM
:::TCwgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uOgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGlmIG5vdCBlc3BlcmFy
:::OgogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgICMgTG9zIGdlbmVyaWNv
:::cyAoeGRnLW9wZW4vZ2lvKSBhIHZlY2VzIHNhbGVuIGFsIGluc3RhbnRlIGNvbiB1
:::bgogICAgICAgICMgZXJyb3IgKHNpbiBHVmZzLCBzaW4gbmFkYSBhc29jaWFkby4u
:::LikuIFNpIHNpZ3VlIHZpdm8gbyBzYWxpbwogICAgICAgICMgYmllbiwgZnVuY2lv
:::bm87IHNpIG5vLCBwcm9iYW1vcyBlbCBzaWd1aWVudGUgdmlzb3IuCiAgICAgICAg
:::dHJ5OgogICAgICAgICAgICB0aW1lLnNsZWVwKDAuNCkKICAgICAgICAgICAgaWYg
:::cHJvYy5wb2xsKCkgaXMgTm9uZSBvciBwcm9jLnBvbGwoKSA9PSAwOgogICAgICAg
:::ICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgog
:::ICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgcmV0dXJuIEZhbHNlCgoKIyAtLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tIGZmbXBlZwpkZWYgYnVzY2FyX2ZmbXBlZygpOgogICAgZXhl
:::ID0gc2h1dGlsLndoaWNoKCdmZm1wZWcnKQogICAgaWYgZXhlOgogICAgICAgIHJl
:::dHVybiBQYXRoKGV4ZSkKICAgIGNhbmRpZGF0b3MgPSBbCiAgICAgICAgQVBQX0RJ
:::UiAvICdmZm1wZWcnIC8gJ2JpbicgLyAnZmZtcGVnLmV4ZScsCiAgICAgICAgQVBQ
:::X0RJUiAvICdmZm1wZWcnIC8gJ2JpbicgLyAnZmZtcGVnJywKICAgICAgICBBUFBf
:::RElSIC8gJ3J1bnRpbWUnIC8gJ2ZmbXBlZy5leGUnLAogICAgXQogICAgZm9yIHAg
:::aW4gY2FuZGlkYXRvczoKICAgICAgICBpZiBwLmV4aXN0cygpOgogICAgICAgICAg
:::ICByZXR1cm4gcAogICAgcmV0dXJuIE5vbmUKCgpkZWYgYnVzY2FyX2ZmcHJvYmUo
:::ZmZtcGVnKToKICAgIGlmIGZmbXBlZyBpcyBOb25lOgogICAgICAgIHJldHVybiBz
:::aHV0aWwud2hpY2goJ2ZmcHJvYmUnKQogICAgcCA9IGZmbXBlZy53aXRoX25hbWUo
:::J2ZmcHJvYmUuZXhlJyBpZiBvcy5uYW1lID09ICdudCcgZWxzZSAnZmZwcm9iZScp
:::CiAgICBpZiBwLmV4aXN0cygpOgogICAgICAgIHJldHVybiBwCiAgICByZXR1cm4g
:::c2h1dGlsLndoaWNoKCdmZnByb2JlJykKCgpZVF9ETFAgPSBOb25lICAgIyBtw7Nk
:::dWxvIHl0X2RscDsgc2UgcmVsbGVuYSBlbiBjb21wcm9iYXJfZW50b3JubygpCkZG
:::TVBFRyA9IE5vbmUgICAjIHJ1dGEgZGUgZmZtcGVnCkZGUFJPQkUgPSBOb25lICAj
:::IHJ1dGEgZGUgZmZwcm9iZQoKCmRlZiBjb21wcm9iYXJfZW50b3JubygpOgogICAg
:::Z2xvYmFsIFlUX0RMUCwgRkZNUEVHLCBGRlBST0JFCiAgICB0cnk6CiAgICAgICAg
:::aW1wb3J0IHl0X2RscCBhcyBtb2QKICAgICAgICBZVF9ETFAgPSBtb2QKICAgIGV4
:::Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAgRkZNUEVHID0gYnVzY2Fy
:::X2ZmbXBlZygpCiAgICBGRlBST0JFID0gYnVzY2FyX2ZmcHJvYmUoRkZNUEVHKQoK
:::CmNsYXNzIFJlZ2lzdHJvOgogICAgIiIiTG9nZ2VyIHBhcmEgeXQtZGxwOiByZWVu
:::dsOtYSBhdmlzb3MvZXJyb3JlcyBhbCByZWdpc3RybyBkZSBsYSBHVUkuIiIiCgog
:::ICAgZGVmIF9faW5pdF9fKHNlbGYpOgogICAgICAgIHNlbGYubG9nID0gTm9uZSAg
:::IyBsYSBHVUkgbG8gY29uZWN0YTogbG9nKG1lbnNhamUsIGV0aXF1ZXRhKQoKICAg
:::IGRlZiBkZWJ1ZyhzZWxmLCBtKToKICAgICAgICBwYXNzCgogICAgIyBBdmlzb3Mg
:::aW50ZXJub3MgZGUgeXQtZGxwIHF1ZSBzb2xvIG1ldGVuIHJ1aWRvIGVuIGVsIHJl
:::Z2lzdHJvLgogICAgIyB2Mi4xMzogWW91VHViZSBlbWl0ZSB0cmVzIGF2aXNvcyBJ
:::TkZPUk1BVElWT1MgZW4gY2FzaSB0b2RhcyBsYXMKICAgICMgZGVzY2FyZ2FzIChl
:::eHBlcmltZW50b3MgU0FCUiB5IGRlbCBQTyBUb2tlbikuIE5vIGltcGlkZW4gYmFq
:::YXIgbGEKICAgICMgY2FuY2lvbiAtLSBsb3MgZm9ybWF0b3MgZGUgYW5kcm9pZC9p
:::b3Mgc2lndWVuIGZ1bmNpb25hbmRvIC0tIHBlcm8KICAgICMgZXNjcml0b3MgZW4g
:::YW1hcmlsbG8gYXN1c3RhbjogcGFyZWNlIHF1ZSBhbGdvIHNhbGlvIG1hbCBjdWFu
:::ZG8gZW4KICAgICMgcmVhbGlkYWQgdG9kbyBmdWUgYmllbi4gU2UgcXVlZGFuIGZ1
:::ZXJhIGRlbCByZWdpc3RybzoKICAgIEFWSVNPU19SVUlET1NPUyA9ICgKICAgICAg
:::ICAnTm8gc3VwcG9ydGVkIEphdmFTY3JpcHQgcnVudGltZScsICdFSlMnLAogICAg
:::ICAgICMgIi4uLiBZb3VUdWJlIG1heSBoYXZlIGVuYWJsZWQgdGhlIFNBQlItb25s
:::eSBzdHJlYW1pbmcgZXhwZXJpbWVudC4uLiIKICAgICAgICAnU0FCUicsCiAgICAg
:::ICAgIyAiU29tZSBhbmRyb2lkL2lvcy90diBjbGllbnQgaHR0cHMgZm9ybWF0cyBo
:::YXZlIGJlZW4gc2tpcHBlZC4uLiIKICAgICAgICAnZm9ybWF0cyBoYXZlIGJlZW4g
:::c2tpcHBlZCcsCiAgICAgICAgIyAibXdlYiBjbGllbnQgaHR0cHMgZm9ybWF0cyBy
:::ZXF1aXJlIGEgR1ZTIFBPIFRva2VuLi4uIgogICAgICAgICdQTyBUb2tlbicsCiAg
:::ICApCgogICAgZGVmIHdhcm5pbmcoc2VsZiwgbSk6CiAgICAgICAgbSA9IHN0ciht
:::KS5zdHJpcCgpCiAgICAgICAgaWYgbm90IG0gb3IgYW55KHggaW4gbSBmb3IgeCBp
:::biBzZWxmLkFWSVNPU19SVUlET1NPUyk6CiAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgIGlmIHNlbGYubG9nOgogICAgICAgICAgICBzZWxmLmxvZyhtLCAnYXZpc28n
:::KQoKICAgIGRlZiBlcnJvcihzZWxmLCBtKToKICAgICAgICBtID0gc3RyKG0pLnN0
:::cmlwKCkKICAgICAgICBpZiBtIGFuZCBzZWxmLmxvZzoKICAgICAgICAgICAgc2Vs
:::Zi5sb2cobSwgJ2Vycm9yJykKCgpSRUdJU1RSTyA9IFJlZ2lzdHJvKCkKCiMgdjIu
:::MTI6IGJpdHJhdGUgKGticHMpIGRlbCBhdWRpbyBxdWUgWW91VHViZSBlbnRyZWdv
:::IGVuIGxhIHVsdGltYQojIGRlc2NhcmdhIChsbyByZWxsZW5hIGVsIGhvb2sgZGUg
:::cHJvZ3Jlc28gYWwgdGVybWluYXIgZGUgYmFqYXIpLiBTaXJ2ZQojIHBhcmEgZGVj
:::aXIgZW4gZWwgbWVuc2FqZSBmaW5hbCBzaSBzZSBjb25zaWd1aW8gbGEgY2FsaWRh
:::ZCBwZWRpZGEgbyBzaQojIFlvdVR1YmUgc29sbyB0ZW5pYSB1bmEgZnVlbnRlIGFs
:::Z28gbWFzIGJhamEuCl9GVUVOVEUgPSB7J2Ficic6IE5vbmV9CgpOT01CUkVTX1BQ
:::ID0gewogICAgJ0ZGbXBlZ0V4dHJhY3RBdWRpbyc6ICdDb252aXJ0aWVuZG8gZWwg
:::YXVkaW8gY29uIEZGbXBlZycsCiAgICAnRXh0cmFjdEF1ZGlvJzogJ0NvbnZpcnRp
:::ZW5kbyBlbCBhdWRpbycsCiAgICAnRkZtcGVnVGh1bWJuYWlsc0NvbnZlcnRvcic6
:::ICdDb252aXJ0aWVuZG8gbGEgY2Fyw6F0dWxhIGEgSlBHJywKICAgICdUaHVtYm5h
:::aWxzQ29udmVydG9yJzogJ0NvbnZpcnRpZW5kbyBsYSBjYXLDoXR1bGEnLAogICAg
:::J0ZGbXBlZ01ldGFkYXRhJzogJ0VzY3JpYmllbmRvIGV0aXF1ZXRhcyAodMOtdHVs
:::by9hcnRpc3RhKScsCiAgICAnTWV0YWRhdGEnOiAnRXNjcmliaWVuZG8gZXRpcXVl
:::dGFzJywKICAgICdFbWJlZFRodW1ibmFpbCc6ICdJbmNydXN0YW5kbyBsYSBjYXLD
:::oXR1bGEnLAogICAgJ01vdmVGaWxlcyc6ICdPcmdhbml6YW5kbyBhcmNoaXZvcycs
:::CiAgICAnRkZtcGVnTWVyZ2VyJzogJ1VuaWVuZG8gcGlzdGFzIGRlIHZpZGVvIHkg
:::YXVkaW8nLAogICAgJ01lcmdlcic6ICdVbmllbmRvIHBpc3RhcycsCiAgICAnRkZt
:::cGVnVmlkZW9Db252ZXJ0b3InOiAnQ29udmlydGllbmRvIGVsIHZpZGVvJywKICAg
:::ICdWaWRlb0NvbnZlcnRvcic6ICdDb252aXJ0aWVuZG8gZWwgdmlkZW8nLAp9Cgoj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gZm9ybWF0b3MKRk9STUFUT1MgPSB7CiAgICAnQUFD
:::JzogZGljdCh0ZXh0bz0nQUFDICgubTRhKScsIGV4dD0nbTRhJywKICAgICAgICAg
:::ICAgICAgIGNhbGlkYWRlcz1bJzk2aycsICcxMjhrJ10sIGRlZmVjdG89JzEyOGsn
:::KSwKICAgICdNUDMnOiBkaWN0KHRleHRvPSdNUDMgKC5tcDMpJywgZXh0PSdtcDMn
:::LAogICAgICAgICAgICAgICAgY2FsaWRhZGVzPVsnOTZrJywgJzEyOGsnLCAnMTky
:::aycsICcyNTZrJywgJzMyMGsnXSwKICAgICAgICAgICAgICAgIGRlZmVjdG89JzMy
:::MGsnKSwKICAgICdGTEFDJzogZGljdCh0ZXh0bz0nRkxBQyAoLmZsYWMpJywgZXh0
:::PSdmbGFjJywKICAgICAgICAgICAgICAgICBjYWxpZGFkZXM9WydzaW4gcGVyZGlk
:::YSddLCBkZWZlY3RvPSdzaW4gcGVyZGlkYScpLAogICAgJ1dBVic6IGRpY3QodGV4
:::dG89J1dBViAoLndhdiknLCBleHQ9J3dhdicsCiAgICAgICAgICAgICAgICBjYWxp
:::ZGFkZXM9WydzaW4gcGVyZGlkYSddLCBkZWZlY3RvPSdzaW4gcGVyZGlkYScpLAog
:::ICAgJ1dNQSc6IGRpY3QodGV4dG89J1dNQSAoLndtYSknLCBleHQ9J3dtYScsCiAg
:::ICAgICAgICAgICAgICBjYWxpZGFkZXM9Wyc5NmsnLCAnMTI4ayddLCBkZWZlY3Rv
:::PScxMjhrJyksCiAgICAnQVZJJzogZGljdCh0ZXh0bz0nQVZJIC0gc2hlaWp1IDEu
:::OCIgKDEyOHgxNjApJywgZXh0PSdhdmknLAogICAgICAgICAgICAgICAgY2FsaWRh
:::ZGVzPVsnMTI4eDE2MCDCtyAxNiBmcHMnXSwgZGVmZWN0bz0nMTI4eDE2MCDCtyAx
:::NiBmcHMnKSwKfQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBwcm9ncmVzbwpkZWYgaG9v
:::a3NfZ3VpKGNvbGEpOgogICAgIiIiQ3JlYSBsb3MgaG9va3MgZGUgeXQtZGxwIHF1
:::ZSBwdWJsaWNhbiBldmVudG9zIGVuIGxhIGNvbGEgZGUgbGEgR1VJLiIiIgogICAg
:::ZXN0YWRvID0geyd0aXR1bG8nOiBGYWxzZSwgJ3BwX3VsdCc6IE5vbmV9CgogICAg
:::ZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBt
:::LCB0KSkKCiAgICBkZWYgcHJvZ3Jlc28oZCk6CiAgICAgICAgaWYgZFsnc3RhdHVz
:::J10gPT0gJ2Rvd25sb2FkaW5nJzoKICAgICAgICAgICAgaWYgbm90IGVzdGFkb1sn
:::dGl0dWxvJ106CiAgICAgICAgICAgICAgICBpbmZvID0gZC5nZXQoJ2luZm9fZGlj
:::dCcpIG9yIHt9CiAgICAgICAgICAgICAgICB0ID0gaW5mby5nZXQoJ3RpdGxlJykg
:::b3IgUGF0aChkLmdldCgnZmlsZW5hbWUnKSBvciAnJykuc3RlbQogICAgICAgICAg
:::ICAgICAgaWYgdDoKICAgICAgICAgICAgICAgICAgICBsb2coJ+KZqiAnICsgc3Ry
:::KHQpWzo5MF0sICd0aXR1bG8nKQogICAgICAgICAgICAgICAgICAgIGVzdGFkb1sn
:::dGl0dWxvJ10gPSBUcnVlCiAgICAgICAgICAgIHRvdGFsID0gZC5nZXQoJ3RvdGFs
:::X2J5dGVzJykgb3IgZC5nZXQoJ3RvdGFsX2J5dGVzX2VzdGltYXRlJykgb3IgMAog
:::ICAgICAgICAgICBkb25lID0gZC5nZXQoJ2Rvd25sb2FkZWRfYnl0ZXMnLCAwKQog
:::ICAgICAgICAgICB2ZWwgPSBkLmdldCgnc3BlZWQnKQogICAgICAgICAgICBldGEg
:::PSBkLmdldCgnZXRhJykKICAgICAgICAgICAgaWYgdG90YWw6CiAgICAgICAgICAg
:::ICAgICBwY3QgPSBkb25lIC8gdG90YWwgKiAxMDAKICAgICAgICAgICAgICAgIHRl
:::eHRvID0gZid7cGN0OjUuMWZ9JSDCtyB7Zm10X3RhbShkb25lKX0gLyB7Zm10X3Rh
:::bSh0b3RhbCl9JwogICAgICAgICAgICAgICAgaWYgdmVsOgogICAgICAgICAgICAg
:::ICAgICAgIHRleHRvICs9IGYnIMK3IHtmbXRfdGFtKHZlbCl9L3MnCiAgICAgICAg
:::ICAgICAgICBpZiBldGEgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICAgICAg
:::dGV4dG8gKz0gZicgwrcgcXVlZGFuIHtmbXRfdGllbShldGEpfScKICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgncHJvZycsIHBjdCwgdGV4dG8pKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgdiA9IGYne2ZtdF90YW0odmVsKX0vcycg
:::aWYgdmVsIGVsc2UgJycKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgncHJvZycs
:::IE5vbmUsIGYne2ZtdF90YW0oZG9uZSl9IMK3IHt2fScpKQogICAgICAgIGVsaWYg
:::ZFsnc3RhdHVzJ10gPT0gJ2ZpbmlzaGVkJzoKICAgICAgICAgICAgZXN0YWRvWydw
:::cF91bHQnXSA9IE5vbmUKICAgICAgICAgICAgIyB2Mi4xMjogcmVjb3JkYXIgbGEg
:::Y2FsaWRhZCBSRUFMIHF1ZSBZb3VUdWJlIGVudHJlZ28gKGVsCiAgICAgICAgICAg
:::ICMgZm9ybWF0byBlbGVnaWRvIHB1ZWRlIHNlciBtYXMgYmFqbyBxdWUgZWwgcGVk
:::aWRvKS4gU29sbyBzZQogICAgICAgICAgICAjIGFjZXB0YSBzaSB0cmFlIGJpdHJh
:::dGU6IGxhIG1pbmlhdHVyYSBubyBsbyB0cmFlIHkgbm8gZGViZQogICAgICAgICAg
:::ICAjIG1hY2hhY2FyIGVsIHZhbG9yLgogICAgICAgICAgICBpbmYgPSBkLmdldCgn
:::aW5mb19kaWN0Jykgb3Ige30KICAgICAgICAgICAgYWJyID0gaW5mLmdldCgnYWJy
:::Jykgb3IgaW5mLmdldCgndGJyJykKICAgICAgICAgICAgaWYgaXNpbnN0YW5jZShh
:::YnIsIChpbnQsIGZsb2F0KSkgYW5kIGFiciA+IDA6CiAgICAgICAgICAgICAgICBf
:::RlVFTlRFWydhYnInXSA9IGZsb2F0KGFicikKICAgICAgICAgICAgY29sYS5wdXQo
:::KCdsb2cnLCAnRGVzY2FyZ2EgcmVjaWJpZGEuIFByb2Nlc2FuZG8uLi4nLCAnZ3Jp
:::cycpKQogICAgICAgICAgICBjb2xhLnB1dCgoJ3Byb2cnLCAwLCAnUHJvY2VzYW5k
:::by4uLicpKQoKICAgIGRlZiBwb3N0cHJvY2VzbyhkKToKICAgICAgICBpZiBkWydz
:::dGF0dXMnXSA9PSAnc3RhcnRlZCc6CiAgICAgICAgICAgIG5vbSA9IChkLmdldCgn
:::cG9zdHByb2Nlc3Nvcl9uYW1lJykKICAgICAgICAgICAgICAgICAgIG9yIGQuZ2V0
:::KCdwb3N0cHJvY2Vzc29yJykgb3IgJ1Bvc3Rwcm9jZXNvJykKICAgICAgICAgICAg
:::aWYgbm9tID09IGVzdGFkb1sncHBfdWx0J106CiAgICAgICAgICAgICAgICByZXR1
:::cm4gICMgeXQtZGxwIGEgdmVjZXMgYW51bmNpYSBlbCBtaXNtbyBwYXNvIGRvcyB2
:::ZWNlcwogICAgICAgICAgICBlc3RhZG9bJ3BwX3VsdCddID0gbm9tCiAgICAgICAg
:::ICAgIHRleHRvID0gTk9NQlJFU19QUC5nZXQobm9tLCBub20pICsgJy4uLicKICAg
:::ICAgICAgICAgIyB2Mi4xMjogbG9zIHBhc29zIGludGVybm9zIHNvbG8gc2UgdmVu
:::IGVuIGxhIGJhcnJhIGRlCiAgICAgICAgICAgICMgcHJvZ3Jlc287IGVsIHJlZ2lz
:::dHJvIHNlIHF1ZWRhIGNvbiBsbyBpbXBvcnRhbnRlCiAgICAgICAgICAgIGNvbGEu
:::cHV0KCgncHJvZycsIE5vbmUsIHRleHRvKSkKCiAgICByZXR1cm4gcHJvZ3Jlc28s
:::IHBvc3Rwcm9jZXNvCgoKZGVmIHRleHRvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRf
:::YXJnKToKICAgICIiIlN1ZmlqbyBkZWwgbWVuc2FqZSBmaW5hbDogwr9zZSBjb25z
:::aWd1aW8gbGEgY2FsaWRhZCBwZWRpZGE/CiAgICBDb21wYXJhIGVsIGJpdHJhdGUg
:::ZGVsIGZvcm1hdG8gcXVlIFlvdVR1YmUgZW50cmVnbyAoX0ZVRU5URSwgcXVlCiAg
:::ICByZWxsZW5hIGVsIGhvb2sgZGUgcHJvZ3Jlc28pIGNvbiBsYSBjYWxpZGFkIHNl
:::bGVjY2lvbmFkYS4gU29sbwogICAgYXBsaWNhIGEgbG9zIGZvcm1hdG9zIGNvbiBi
:::aXRyYXRlOiBGTEFDL1dBViBubyB0aWVuZW4gJ2NhbGlkYWQnCiAgICBxdWUgY29t
:::cGFyYXIgeSBlbCBBVkkgZXMgdmlkZW8uIFNpIG5vIHNlIHB1ZG8gc2FiZXIgbGEg
:::ZnVlbnRlLAogICAgbm8gc2UgYW5hZGUgbmFkYSAobWVqb3IgY2FsbGFyIHF1ZSBp
:::bnZlbnRhcikuIiIiCiAgICBlc3RhZG8sIGZ1ZW50ZSwgcGVkaWRhID0gX3ZlcmVk
:::aWN0b19jYWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZykKICAgIGlmIGVzdGFkbyA9
:::PSAnYmFqYSc6CiAgICAgICAgcmV0dXJuICgnICDCtyAgY2FsaWRhZCBhbGdvIG3D
:::oXMgYmFqYTogWW91VHViZSBzb2xvIG9mcmVjw61hIH4nCiAgICAgICAgICAgICAg
:::ICBmJ3tpbnQocm91bmQoZnVlbnRlKSl9ayBkZSB7cGVkaWRhfWsnKQogICAgaWYg
:::ZXN0YWRvID09ICdvayc6CiAgICAgICAgcmV0dXJuIGYnICDCtyAge2NsYXZlfSB7
:::cGVkaWRhfWsgKGNhbGlkYWQgc2VsZWNjaW9uYWRhKScKICAgIHJldHVybiAnJwoK
:::CmRlZiBfdmVyZWRpY3RvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKToKICAg
:::ICIiInYyLjE0OiBzZXBhcmEgZWwganVpY2lvIGRlbCB0ZXh0by4gRGV2dWVsdmUg
:::KGVzdGFkbywgZnVlbnRlLAogICAgcGVkaWRhKSBjb24gZXN0YWRvIGVuOgogICAg
:::ICAnb2snICAgLT4gbGEgZnVlbnRlIGVudHJlZ2FkYSBhbGNhbnphIChvIGNhc2kp
:::IGxhIGNhbGlkYWQgcGVkaWRhCiAgICAgICdiYWphJyAtPiBZb3VUdWJlIHNvbG8g
:::b2ZyZWNpbyB1bmEgZnVlbnRlIGNsYXJhbWVudGUgbWFzIGJhamEKICAgICAgJycg
:::ICAgIC0+IG5vIHNlIHB1ZWRlIGp1emdhciAoZm9ybWF0byBzaW4gYml0cmF0ZSBv
:::IGZhbHRhIGVsIGRhdG8pIiIiCiAgICBpZiBjbGF2ZSBub3QgaW4gKCdBQUMnLCAn
:::TVAzJywgJ1dNQScpOgogICAgICAgIHJldHVybiAnJywgTm9uZSwgMAogICAgdHJ5
:::OgogICAgICAgIHBlZGlkYSA9IGludChyZS5zdWIocidbXjAtOV0nLCAnJywgc3Ry
:::KGNhbGlkYWRfYXJnKSkpCiAgICBleGNlcHQgVmFsdWVFcnJvcjoKICAgICAgICBy
:::ZXR1cm4gJycsIE5vbmUsIDAKICAgIGlmIHBlZGlkYSA8PSAwOgogICAgICAgIHJl
:::dHVybiAnJywgTm9uZSwgMAogICAgZnVlbnRlID0gX0ZVRU5URS5nZXQoJ2Ficicp
:::CiAgICBpZiBub3QgZnVlbnRlOgogICAgICAgIHJldHVybiAnJywgTm9uZSwgcGVk
:::aWRhCiAgICBpZiBmdWVudGUgPCBwZWRpZGEgKiAwLjk6CiAgICAgICAgcmV0dXJu
:::ICdiYWphJywgZmxvYXQoZnVlbnRlKSwgcGVkaWRhCiAgICByZXR1cm4gJ29rJywg
:::ZmxvYXQoZnVlbnRlKSwgcGVkaWRhCgoKZGVmIF9yZWVtcGxhemFyX2FyY2hpdm8o
:::dmllam8sIG51ZXZvLCBmaW5hbCk6CiAgICAiIiJ2Mi4xNDogc3VzdGl0dXllIGxh
:::IGRlc2NhcmdhIHZpZWphIHBvciBsYSBkZWwgcmVpbnRlbnRvLiBOdW5jYQogICAg
:::bGV2YW50YTogc2kgYWxnbyBmYWxsYSBzZSBjb25zZXJ2YSBsYSB2aWVqYSAobm8g
:::c2UgcGllcmRlIG5hZGEpLgogICAgRGV2dWVsdmUgVHJ1ZSBzaSBlbCByZWVtcGxh
:::em8gc2FsaW8gKHVzYXIgJ2ZpbmFsJykuIiIiCiAgICB0cnk6CiAgICAgICAgaWYg
:::dmllam8uZXhpc3RzKCk6CiAgICAgICAgICAgIHZpZWpvLnVubGluaygpCiAgICAg
:::ICAgc2h1dGlsLm1vdmUoc3RyKG51ZXZvKSwgc3RyKGZpbmFsKSkKICAgICAgICBy
:::ZXR1cm4gVHJ1ZQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICBpZiBudWV2by5leGlzdHMoKToKICAgICAgICAgICAgICAgIG51ZXZv
:::LnVubGluaygpCiAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgIHBh
:::c3MKICAgICAgICByZXR1cm4gRmFsc2UKCgpkZWYgcmVpbnRlbnRvX2NhbGlkYWQo
:::c2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8s
:::CiAgICAgICAgICAgICAgICAgICAgICBhcmNoaXZvLCBjb2xhKToKICAgICIiInYy
:::LjE0OiBzaSBsYSBjYW5jaW9uIHF1ZWRvIGNvbiB1bmEgY2FsaWRhZCBtYXMgYmFq
:::YSBxdWUgbGEKICAgIHNlbGVjY2lvbmFkYSwgcHJlZ3VudGEgYWwgdXN1YXJpbyBx
:::dWUgaGFjZXI6CiAgICAgIC0gUmVpbnRlbnRhcjogYmFqYSBvdHJhIHZleiBwb3Ig
:::b3RyYXMgdmlhcyAoY29tYm8gYW5kcm9pZF92ci8KICAgICAgICBhbmRyb2lkL2lv
:::cywgcXVlIGEgdmVjZXMgdGllbmUgbWVqb3JlcyBmdWVudGVzKSBhIHVuYSBjYXJw
:::ZXRhCiAgICAgICAgdGVtcG9yYWwgeSBzZSBxdWVkYSBjb24gbGEgTUVKT1IgZGUg
:::bGFzIGRvcyBkZXNjYXJnYXMuIFNpIGVsCiAgICAgICAgcmVpbnRlbnRvIGZhbGxh
:::LCBsYSBwcmltZXJhIG5vIHNlIHRvY2EuCiAgICAgIC0gQ29uc2VydmFyOiBkZWph
:::IGxhIGRlc2NhcmdhIHRhbCBjdWFsLgogICAgRGV2dWVsdmUgbGEgcnV0YSBmaW5h
:::bCAobGEgbWlzbWEgbyBsYSBtZWpvcmFkYSkuIiIiCiAgICBkZWYgbG9nKG0sIHQ9
:::J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIGVz
:::dGFkbywgZnVlbnRlMSwgcGVkaWRhID0gX3ZlcmVkaWN0b19jYWxpZGFkKGNsYXZl
:::LCBjYWxpZGFkX2FyZykKICAgIGlmIGVzdGFkbyAhPSAnYmFqYScgb3Igbm90IGFy
:::Y2hpdm86CiAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgIHJlc3AgPSBxdWV1ZS5R
:::dWV1ZSgpCiAgICBjb2xhLnB1dCgoJ3ByZWd1bnRhcicsICdNdXNpa0FMQU4g4oCU
:::IGNhbGlkYWQgbcOhcyBiYWphJywKICAgICAgICAgICAgICBmJ8Kre2FyY2hpdm8u
:::c3RlbVs6NjBdfcK7IHNlIGRlc2NhcmfDsyBjb24gdW5hIGZ1ZW50ZSBkZSAnCiAg
:::ICAgICAgICAgICAgZid+e2ludChyb3VuZChmdWVudGUxKSl9ayBlbiB2ZXogZGUg
:::bG9zIHtwZWRpZGF9ayAnCiAgICAgICAgICAgICAgJ3NlbGVjY2lvbmFkb3MuXG5c
:::bicKICAgICAgICAgICAgICAnwr9MbyBpbnRlbnRvIGRlIG51ZXZvIHBvciBzaSBh
:::aG9yYSBZb3VUdWJlIG9mcmVjZSBsYSAnCiAgICAgICAgICAgICAgJ2NhbGlkYWQg
:::c2VsZWNjaW9uYWRhP1xuXG4nCiAgICAgICAgICAgICAgJyAgU8ONICDihpIgIHJl
:::aW50ZW50YXIgeSBxdWVkYXJzZSBjb24gbGEgbWVqb3JcbicKICAgICAgICAgICAg
:::ICAnICBOTyAg4oaSICBjb25zZXJ2YXIgZXN0YSBkZXNjYXJnYScsIHJlc3ApKQog
:::ICAgdHJ5OgogICAgICAgIHF1aWVyZSA9IGJvb2wocmVzcC5nZXQodGltZW91dD02
:::MDApKQogICAgZXhjZXB0IHF1ZXVlLkVtcHR5OgogICAgICAgIHF1aWVyZSA9IEZh
:::bHNlCiAgICBpZiBub3QgcXVpZXJlOgogICAgICAgIGxvZygnU2UgY29uc2VydmEg
:::bGEgZGVzY2FyZ2EgY29uIGxhIGNhbGlkYWQgY29uc2VndWlkYS4nLCAnZ3Jpcycp
:::CiAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgIGxvZygn4oa7IFJlaW50ZW50YW5k
:::byBwb3Igb3RyYXMgdsOtYXMgcGFyYSBidXNjYXIgbGEgY2FsaWRhZCAnCiAgICAg
:::ICAgZidzZWxlY2Npb25hZGEgKHtwZWRpZGF9aykuLi4nLCAnaW5mbycpCiAgICB0
:::bXAgPSBkZXN0aW5vIC8gJy5tdXNpa2FsYW5fcmVpbnRlbnRvJwogICAgdHJ5Ogog
:::ICAgICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAg
:::ICBleGNlcHQgT1NFcnJvciBhcyBlOgogICAgICAgIGxvZygnTm8gc2UgcHVkbyBj
:::cmVhciBsYSBjYXJwZXRhIHRlbXBvcmFsIGRlbCByZWludGVudG86ICcKICAgICAg
:::ICAgICAgKyBzdHIoZSksICdhdmlzbycpCiAgICAgICAgcmV0dXJuIGFyY2hpdm8K
:::ICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDEgICAgIyBhbmRyb2lkX3ZyL2FuZHJv
:::aWQvaW9zOiBpbnZlbnRhcmlvIGRpc3RpbnRvCiAgICB0cnk6CiAgICAgICAgdHJ5
:::OgogICAgICAgICAgICBhcmNoaXZvMiA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEodXJs
:::LCBjbGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBlbWJlYmVyLCB0bXAsIGNvbGEpCiAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19i
:::b3Qoc3RyKGUpKToKICAgICAgICAgICAgICAgIGxvZygnRWwgcmVpbnRlbnRvIGNo
:::b2PDsyBjb24gbGEgdmVyaWZpY2FjacOzbiBhbnRpLWJvdCBkZSAnCiAgICAgICAg
:::ICAgICAgICAgICAgJ1lvdVR1YmUuIFNlIGNvbnNlcnZhIGxhIGRlc2NhcmdhIGFu
:::dGVyaW9yLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICBsb2coJ0NvbnNlam86
:::IGVzcGVyYSB1bm9zIG1pbnV0b3MgeSB2dWVsdmUgYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgJ2Rlc2NhcmdhciwgbyBwcnVlYmEgY29uIG90cmEgcmVkIChlbCB3aWZp
:::IGRlICcKICAgICAgICAgICAgICAgICAgICAnY2FzYSk6IGNvbiBsYSByZWQgbGlt
:::cGlhIHN1ZWxlIHNhbGlyIGxhIGNhbGlkYWQgJwogICAgICAgICAgICAgICAgICAg
:::ICdidWVuYS4nLCAnZ3JpcycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICBsb2coJ0VsIHJlaW50ZW50byBmYWxsw7M6ICcKICAgICAgICAgICAgICAg
:::ICAgICArIHN0cihzZWxmLl9tc2dfZXJyb3IoZSkpWzoxMjBdLCAnYXZpc28nKQog
:::ICAgICAgICAgICAgICAgbG9nKCdTZSBjb25zZXJ2YSBsYSBkZXNjYXJnYSBhbnRl
:::cmlvci4nLCAnZ3JpcycpCiAgICAgICAgICAgIHJldHVybiBhcmNoaXZvCiAgICAg
:::ICAgaWYgbm90IChhcmNoaXZvMiBhbmQgUGF0aChhcmNoaXZvMikuZXhpc3RzKCkp
:::OgogICAgICAgICAgICBsb2coJ0VsIHJlaW50ZW50byBubyBwcm9kdWpvIGFyY2hp
:::dm87IHNlIGNvbnNlcnZhIGxhICcKICAgICAgICAgICAgICAgICdkZXNjYXJnYSBh
:::bnRlcmlvci4nLCAnYXZpc28nKQogICAgICAgICAgICByZXR1cm4gYXJjaGl2bwog
:::ICAgICAgIGFyY2hpdm8yID0gUGF0aChhcmNoaXZvMikKICAgICAgICBmdWVudGUy
:::ID0gX0ZVRU5URS5nZXQoJ2FicicpIG9yIDAuMAogICAgICAgIGZpbmFsID0gZGVz
:::dGlubyAvIGFyY2hpdm8yLm5hbWUKICAgICAgICBpZiBmdWVudGUyID49IHBlZGlk
:::YSAqIDAuOToKICAgICAgICAgICAgaWYgX3JlZW1wbGF6YXJfYXJjaGl2byhhcmNo
:::aXZvLCBhcmNoaXZvMiwgZmluYWwpOgogICAgICAgICAgICAgICAgbG9nKGYn4pyU
:::IMKhQWhvcmEgc8OtISAge2ZpbmFsLm5hbWV9JwogICAgICAgICAgICAgICAgICAg
:::IGYne3RleHRvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKX0nLCAnb2snKQog
:::ICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRv
:::IHJlZW1wbGF6YXIgZWwgYXJjaGl2bzsgc2UgY29uc2VydmEgbGEgJwogICAgICAg
:::ICAgICAgICAgICAgICdkZXNjYXJnYSBhbnRlcmlvci4nLCAnYXZpc28nKQogICAg
:::ICAgICAgICByZXR1cm4gZmluYWwgaWYgZmluYWwuZXhpc3RzKCkgZWxzZSBhcmNo
:::aXZvCiAgICAgICAgaWYgZnVlbnRlMiA+IGZ1ZW50ZTEgKiAxLjA1OgogICAgICAg
:::ICAgICBpZiBfcmVlbXBsYXphcl9hcmNoaXZvKGFyY2hpdm8sIGFyY2hpdm8yLCBm
:::aW5hbCk6CiAgICAgICAgICAgICAgICBsb2coZifinJQgTWVqb3LDsyBhIH57aW50
:::KHJvdW5kKGZ1ZW50ZTIpKX1rLCBwZXJvIFlvdVR1YmUgJwogICAgICAgICAgICAg
:::ICAgICAgIGYnbm8gdGllbmUge3BlZGlkYX1rIGFob3JhOyBzZSBxdWVkw7MgY29u
:::IGxhIG1lam9yLicsCiAgICAgICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZygnTm8gc2UgcHVkbyByZWVt
:::cGxhemFyIGVsIGFyY2hpdm87IHNlIGNvbnNlcnZhIGxhICcKICAgICAgICAgICAg
:::ICAgICAgICAnZGVzY2FyZ2EgYW50ZXJpb3IuJywgJ2F2aXNvJykKICAgICAgICAg
:::ICAgcmV0dXJuIGZpbmFsIGlmIGZpbmFsLmV4aXN0cygpIGVsc2UgYXJjaGl2bwog
:::ICAgICAgIHRyeToKICAgICAgICAgICAgYXJjaGl2bzIudW5saW5rKCkKICAgICAg
:::ICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgcGFzcwogICAgICAgIGxvZyhm
:::J1lvdVR1YmUgc2lndWUgc2luIG9mcmVjZXIge3BlZGlkYX1rOyBzZSBjb25zZXJ2
:::YSBsYSAnCiAgICAgICAgICAgIGYnZGVzY2FyZ2EgKH57aW50KHJvdW5kKGZ1ZW50
:::ZTEpKX1rKS4nLCAnZ3JpcycpCiAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgIGZp
:::bmFsbHk6CiAgICAgICAgX0FOVElfQk9UWydjb21ibyddID0gMAogICAgICAgIHNo
:::dXRpbC5ybXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGFudGktYmxvcXVl
:::byBkZSBZb3VUdWJlICh2Mi45KQojIEN1YW5kbyBZb3VUdWJlIGRlc2NvbmbDrWEg
:::ZGUgdW5hIHJlZCAod2lmaSBjb21wYXJ0aWRvLCBkYXRvcyBtw7N2aWxlcywgVlBO
:::CiMgbyBtdWNoYXMgZGVzY2FyZ2FzIHNlZ3VpZGFzKSByZXNwb25kZSBhIGxvcyBj
:::bGllbnRlcyB3ZWIgY29uICJTaWduIGluIHRvCiMgY29uZmlybSB5b3UncmUgbm90
:::IGEgYm90IiBvIEhUVFAgNDI5LiBEZWZlbnNhIGVuIGNhcGFzOgojICAgMSkgUG9y
:::IGRlZmVjdG8gbG9zIGZvcm1hdG9zIHNlIHBpZGVuIGNvbiBsb3MgY2xpZW50ZXMg
:::ZGUgbGFzIEFQUFMKIyAgICAgIG3Ds3ZpbGVzIChhbmRyb2lkL2lvcy9td2ViKSwg
:::cXVlIGVuIGxhIG1heW9yw61hIGRlIGxhcyByZWRlcyBubyBwYXNhbgojICAgICAg
:::cG9yIGVzZSBjaGVxdWVvLgojICAgMikgU2kgYXVuIGFzw60gWW91VHViZSBpbnNp
:::c3RlLCBsYSBkZXNjYXJnYSBzZSByZWludGVudGEgVU5BIHZleiBzb2xhCiMgICAg
:::ICBjb24gZWwgY29tYm8gMiAoYW5kcm9pZF92ci9hbmRyb2lkL2lvcywgc2luIGNs
:::aWVudGVzIHdlYikgdHJhcyB1bmEKIyAgICAgIHBlcXVlw7FhIHBhdXNhIHBhcmEg
:::ZGVqYXIgZW5mcmlhciBlbCA0MjkuCiMgICAzKSDDmmx0aW1hIGzDrW5lYSAodjIu
:::MjkpOiBlbCBkZXNwbGVnYWJsZSBkZSBjb29raWVzIHNlIFJFVElSw5MgZGUgbGEK
:::IyAgICAgIHZlbnRhbmE7IHNpIGVuIGFqdXN0ZXMuanNvbiBxdWVkw7MgdW4gbmF2
:::ZWdhZG9yIGRlIHVuYSBjb25maWd1cmFjacOzbgojICAgICAgYW50ZXJpb3IsIHN1
:::cyBDT09LSUVTIHNlIHVzYW4gaWd1YWxtZW50ZSBhcXXDrSBlbiBzaWxlbmNpbyAo
:::Y29uCiMgICAgICBzZXNpw7NuIGFiaWVydGEgWW91VHViZSBubyBwaWRlIHZlcmlm
:::aWNhY2nDs24pLgpDT01CT1NfQU5USV9CT1QgPSAoCiAgICAoJ2FuZHJvaWQnLCAn
:::aW9zJywgJ213ZWInKSwKICAgICgnYW5kcm9pZF92cicsICdhbmRyb2lkJywgJ2lv
:::cycpLAopCk5BVkVHQURPUkVTX0NPT0tJRVMgPSAoJ2ZpcmVmb3gnLCAnY2hyb21l
:::JywgJ2VkZ2UnLCAnYnJhdmUnLCAnb3BlcmEnLAogICAgICAgICAgICAgICAgICAg
:::ICAgICd2aXZhbGRpJykKX0FOVElfQk9UID0geydjb21ibyc6IDB9ICAgICAgIyBj
:::b21ibyBlbiBjdXJzbyAoZGljdCBtdXRhYmxlID0gZ2xvYmFsKQoKCmRlZiBfYW50
:::aV9ib3Qobyk6CiAgICAiIiJJbnllY3RhIGVuIGxhcyBvcGNpb25lcyBkZSB5dC1k
:::bHAgbGEgdsOtYSBhbnRpLWJsb3F1ZW8gZW4gY3Vyc28uIiIiCiAgICBjb21ibyA9
:::IF9BTlRJX0JPVFsnY29tYm8nXQogICAgaWYgY29tYm8gPj0gMDoKICAgICAgICBv
:::WydleHRyYWN0b3JfYXJncyddID0geyd5b3V0dWJlJzogeydwbGF5ZXJfY2xpZW50
:::JzoKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgbGlzdChDT01CT1NfQU5U
:::SV9CT1RbY29tYm9dKX19CiAgICAgICAgb1snZm9yY2VpcHY0J10gPSBUcnVlCiAg
:::ICAjIHYyLjE1OiBjb21ibyAtMSA9IHbDrWEgY2zDoXNpY2EgZGUgbGEgdjIuODog
:::Y2xpZW50ZXMgcG9yIGRlZmVjdG8gZGUKICAgICMgeXQtZGxwLCBzaW4gZm9yemFy
:::IGNsaWVudGVzIG3Ds3ZpbGVzIG5pIElQdjQgKGxhcyBjb29raWVzLCBzaSBlbAog
:::ICAgIyB1c3VhcmlvIGxhcyBlbGlnacOzLCBzZSBzaWd1ZW4gdXNhbmRvOiBzb24g
:::ZGVjaXNpw7NuIGV4cGzDrWNpdGEgc3V5YSkuCiAgICBuYXZlZ2Fkb3IgPSBzdHIo
:::QUpVU1RFUy5nZXQoJ2Nvb2tpZXMnLCAnJykgb3IgJycpLnN0cmlwKCkubG93ZXIo
:::KQogICAgaWYgbmF2ZWdhZG9yIGluIE5BVkVHQURPUkVTX0NPT0tJRVM6CiAgICAg
:::ICAgb1snY29va2llc2Zyb21icm93c2VyJ10gPSAobmF2ZWdhZG9yLCkKICAgIHJl
:::dHVybiBvCgoKZGVmIF9lc19ibG9xdWVvX2JvdCh0ZXh0byk6CiAgICAiIiJUcnVl
:::IHNpIGVsIGVycm9yIGRlIHl0LWRscCBlcyBlbCBjaGVxdWVvIGFudGktYm90IG8g
:::dW4gNDI5LiIiIgogICAgdCA9ICh0ZXh0byBvciAnJykubG93ZXIoKQogICAgcmV0
:::dXJuICgnbm90IGEgYm90JyBpbiB0IG9yICdzaWduIGluIHRvIGNvbmZpcm0nIGlu
:::IHQKICAgICAgICAgICAgb3IgJ3RvbyBtYW55IHJlcXVlc3RzJyBpbiB0IG9yICdo
:::dHRwIGVycm9yIDQyOScgaW4gdAogICAgICAgICAgICBvciAnIGVycm9yIDQyOScg
:::aW4gdCkKCgojIHYyLjMyOiBsYSByZWZhY3Rvcml6YWNpb24gZGUgbGEgdjIuMTcg
:::UEVSRElPIGVzdGEgZnVuY2lvbiAoaW50cm9kdWNpZGEKIyBlbiBsYSB2Mi4xNSkg
:::cGVybyBkZWpvIHN1cyA0IGxsYW1hZGFzIHZpdmFzOiBjdWFscXVpZXIgZXJyb3Ig
:::bm9ybWFsIGRlCiMgZGVzY2FyZ2EgKHJlZCwgZm9ybWF0byBubyBkaXNwb25pYmxl
:::Li4uKSByZXZlbnRhYmEgY29uIE5hbWVFcnJvciBqdXN0bwojIGVuIGVsIGV4Y2Vw
:::dCwgbGEgZXNjYWxlcmEgZGUgcmVpbnRlbnRvcyBudW5jYSBsbGVnYWJhIGEgcHJv
:::YmFyIGxhIHZpYQojIHNpZ3VpZW50ZSB5IGVsIHVzdWFyaW8gdmVpYSDCq0Vycm9y
:::IGluZXNwZXJhZG8gKE5hbWVFcnJvcinCuyBlbiB2ZXogZGVsCiMgZmFsbG8gZGUg
:::dmVyZGFkICh5IGxvcyB2aWRlb3MgY29uIHJlc3RyaWNjaW9uIGRlIGVkYWQsIG1h
:::bCBhdmlzYWRvcykuCiMgUmVzdGF1cmFkYSB0YWwgY3VhbCBsYSBlc2NyaWJpbyBs
:::YSB2Mi4xNS4KZGVmIF9lc19yZXN0cmljY2lvbl9lZGFkKHRleHRvKToKICAgICIi
:::InYyLjE1OiBUcnVlIHNpIGVsIGVycm9yIGluZGljYSBxdWUgZWwgdmlkZW8gdGll
:::bmUgcmVzdHJpY2Npw7NuIGRlCiAgICBlZGFkLiBFbCBtZW5zYWplIGRlIFlvdVR1
:::YmUgZXMgcGFyZWNpZG8gYWwgZGVsIGNoZXF1ZW8gYW50aS1ib3QKICAgICgnU2ln
:::biBpbiB0byBjb25maXJtIHlvdXIgYWdlJyksIHBlcm8gbGEgc29sdWNpw7NuIGVz
:::IGRpc3RpbnRhOgogICAgcmVpbnRlbnRhciBwb3Igb3RyYXMgdsOtYXMgTk8gc2ly
:::dmUgKG5pbmd1bmEgdsOtYSBhbsOzbmltYSBwYXNhIGVsCiAgICBjb250cm9sIGRl
:::IGVkYWQpOyBoYXkgcXVlIHVzYXIgY29va2llcyBjb24gc2VzacOzbiBhYmllcnRh
:::IG8sIGNvbW8KICAgIHBpZGUgbGEgYXBwLCBidXNjYXIgb3RyYSB2ZXJzacOzbiBk
:::ZWwgdmlkZW8gc2luIGxhIHJlc3RyaWNjacOzbi4iIiIKICAgIHQgPSAodGV4dG8g
:::b3IgJycpLmxvd2VyKCkKICAgIHJldHVybiAoJ2NvbmZpcm0geW91ciBhZ2UnIGlu
:::IHQgb3IgJ2FnZS1yZXN0cmljdGVkJyBpbiB0CiAgICAgICAgICAgIG9yICdhZ2Ug
:::cmVzdHJpY3RlZCcgaW4gdAogICAgICAgICAgICBvciAnaW5hcHByb3ByaWF0ZSBm
:::b3Igc29tZSB1c2VycycgaW4gdCkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gc2VsZWNjacOzbiBlc3RyaWN0YSBk
:::ZSBjYWxpZGFkICh2Mi4xNykKZGVmIF9zZWxlY3Rvcl9mb3JtYXRvX2VzdHJpY3Rv
:::KG5vbWJyZV9mbXQsIGNhbGlkYWRfa2JwcywgZXNfd21hPUZhbHNlLCBpbnRlbnRv
:::PTApOgogICAgIiIiCiAgICBDb25zdHJ1eWUgZWwgc2VsZWN0b3IgZGUgZm9ybWF0
:::byBkZSB5dC1kbHAgcGFyYSBleGlnaXIgY2FsaWRhZCBtw61uaW1hLgogICAgCiAg
:::ICBBaG9yYSB1c2Egc2VsZWN0b3JlcyBwcm9ncmVzaXZvcyBzZWfDum4gZWwgaW50
:::ZW50bzoKICAgIC0gaW50ZW50byAwOiBiZXN0YXVkaW9bYWJyPj1YXSAgICAgKGV4
:::aWdlIGNhbGlkYWQgZXhhY3RhIG8gc3VwZXJpb3IpCiAgICAtIGludGVudG8gMTog
:::YmVzdGF1ZGlvW2Ficj49WCowLjk1XSAocGVybWl0ZSA1JSBtZW5vcykKICAgIC0g
:::aW50ZW50byAyOiBiZXN0YXVkaW9bYWJyPj1YKjAuODVdIChwZXJtaXRlIDE1JSBt
:::ZW5vcykKICAgIC0gaW50ZW50byAzKzogYmVzdGF1ZGlvL2Jlc3QgICAgICAgICAg
:::KGxvIG1lam9yIGRpc3BvbmlibGUpCiAgICAiIiIKICAgIGlmIG5vbWJyZV9mbXQg
:::aW4gKCdGTEFDJywgJ1dBVicsICdBVkknKToKICAgICAgICByZXR1cm4gJ2Jlc3Rh
:::dWRpby9iZXN0JyAgIyBzaW4gcMOpcmRpZGEgbyB2aWRlbywgbm8gYXBsaWNhIGJp
:::dHJhdGUKICAgIAogICAgIyBQYXJhIFdNQSwgbGEgY2FsaWRhZCBzZSBhcGxpY2Eg
:::ZW4gbGEgY29udmVyc2nDs24gRkZtcGVnLCBubyBlbiBsYSBkZXNjYXJnYQogICAg
:::aWYgZXNfd21hOgogICAgICAgIHJldHVybiAnYmVzdGF1ZGlvL2Jlc3QnCiAgICAK
:::ICAgIGticHMgPSBpbnQoY2FsaWRhZF9rYnBzKQogICAgIyBTZWxlY3RvcmVzIHBy
:::b2dyZXNpdm9zOiBjYWRhIGludGVudG8gZXMgbcOhcyBwZXJtaXNpdm8KICAgIGlm
:::IGludGVudG8gPT0gMDoKICAgICAgICAjIEludGVudG8gMTogZXhpZ2lyIGNhbGlk
:::YWQgZXhhY3RhIG8gc3VwZXJpb3IgKHNpbiB0b2xlcmFuY2lhKQogICAgICAgIHJl
:::dHVybiBmJ2Jlc3RhdWRpb1thYnI+PXtrYnBzfV0nCiAgICBlbGlmIGludGVudG8g
:::PT0gMToKICAgICAgICAjIEludGVudG8gMjogcGVybWl0aXIgNSUgbWVub3MKICAg
:::ICAgICByZXR1cm4gZidiZXN0YXVkaW9bYWJyPj17aW50KGticHMgKiAwLjk1KX1d
:::JwogICAgZWxpZiBpbnRlbnRvID09IDI6CiAgICAgICAgIyBJbnRlbnRvIDM6IHBl
:::cm1pdGlyIDE1JSBtZW5vcwogICAgICAgIHJldHVybiBmJ2Jlc3RhdWRpb1thYnI+
:::PXtpbnQoa2JwcyAqIDAuODUpfV0nCiAgICBlbHNlOgogICAgICAgICMgSW50ZW50
:::byA0KzogbG8gbWVqb3IgZGlzcG9uaWJsZSAoZmFsbGJhY2sgZmluYWwpCiAgICAg
:::ICAgcmV0dXJuICdiZXN0YXVkaW8vYmVzdCcKCgpkZWYgX3ZlcmlmaWNhcl9jYWxp
:::ZGFkX2Rlc2NhcmdhZGEoYXJjaGl2bywgY2FsaWRhZF9wZWRpZGFfa2JwcywgY29s
:::YSk6CiAgICAiIiIKICAgIFZlcmlmaWNhIGxhIGNhbGlkYWQgcmVhbCBkZWwgYXJj
:::aGl2byBkZXNjYXJnYWRvIHVzYW5kbyBmZnByb2JlLgogICAgUmV0b3JuYSAob2ss
:::IGJpdHJhdGVfcmVhbF9rYnBzKSBkb25kZSBvaz1UcnVlIHNpIGN1bXBsZSBvIHN1
:::cGVyYSBsbyBwZWRpZG8uCiAgICAiIiIKICAgIGlmIG5vdCBhcmNoaXZvIG9yIG5v
:::dCBhcmNoaXZvLmV4aXN0cygpIG9yIEZGUFJPQkUgaXMgTm9uZToKICAgICAgICBy
:::ZXR1cm4gRmFsc2UsIDAKICAgIAogICAgdHJ5OgogICAgICAgIHIgPSBzdWJwcm9j
:::ZXNzLnJ1bigKICAgICAgICAgICAgW3N0cihGRlBST0JFKSwgJy12JywgJ2Vycm9y
:::JywgJy1zaG93X2VudHJpZXMnLAogICAgICAgICAgICAgJ2Zvcm1hdD1iaXRfcmF0
:::ZScsICctb2YnLCAnanNvbicsIHN0cihhcmNoaXZvKV0sCiAgICAgICAgICAgIHN0
:::ZG91dD1zdWJwcm9jZXNzLlBJUEUsIHN0ZGVycj1zdWJwcm9jZXNzLlBJUEUsCiAg
:::ICAgICAgICAgIHRleHQ9VHJ1ZSwgZW5jb2Rpbmc9J3V0Zi04JywgZXJyb3JzPSdy
:::ZXBsYWNlJywgdGltZW91dD0xNSkKICAgICAgICBkYXRvcyA9IGpzb24ubG9hZHMo
:::ci5zdGRvdXQgb3IgJ3t9JykuZ2V0KCdmb3JtYXQnLCB7fSkKICAgICAgICBiaXRy
:::YXRlID0gaW50KGZsb2F0KGRhdG9zLmdldCgnYml0X3JhdGUnKSBvciAwKSAvIDEw
:::MDApCiAgICAgICAgIyBWZXJpZmljYWNpw7NuIGVzdHJpY3RhOiA5NSUgZGUgdG9s
:::ZXJhbmNpYSAoYW50ZXMgMTAlKQogICAgICAgIHJldHVybiBiaXRyYXRlID49IGlu
:::dChjYWxpZGFkX3BlZGlkYV9rYnBzICogMC45NSksIGJpdHJhdGUKICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlLCAwCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGVzY2Fs
:::ZXJhIGRlIHJlaW50ZW50b3MKIyB2Mi4xNTogc2kgdW5hIGRlc2NhcmdhIHN1ZWx0
:::YSBmYWxsYSwgc2UgcHJ1ZWJhIGF1dG9tw6F0aWNhbWVudGUgcG9yCiMgdmFyaWFz
:::IHbDrWFzIChzaWVtcHJlIHBpZGllbmRvIGxhIGNhbGlkYWQgc2VsZWNjaW9uYWRh
:::KSBhbnRlcyBkZSBkYXIgZWwKIyBmYWxsbyBwb3IgZGVmaW5pdGl2bzoKIyAgIDEp
:::IGxhIHbDrWEgY2zDoXNpY2EgZGUgbGEgdjIuODogY2xpZW50ZXMgcG9yIGRlZmVj
:::dG8gZGUgeXQtZGxwCiMgICAyKSBsb3MgY2xpZW50ZXMgbcOzdmlsZXMgZGUgbGEg
:::djIuOTogYW5kcm9pZC9pb3MvbXdlYgojICAgMykgbGEgdsOtYSBzaW4gY2xpZW50
:::ZXMgd2ViIGRlIGxhIHYyLjk6IGFuZHJvaWRfdnIvYW5kcm9pZC9pb3MKIyBTaSBZ
:::b3VUdWJlIHBpZGUgY29uZmlybWFjacOzbiAoYm90LzQyOSkgc2UgcGFzYSBhIGxh
:::IHbDrWEgc2lndWllbnRlLiBTaQojIGVsIHZpZGVvIHRpZW5lIHJlc3RyaWNjacOz
:::biBkZSBlZGFkLCBsYSBlc2NhbGVyYSBzZSBjb3J0YTogbmluZ3VuYSB2w61hCiMg
:::YW7Ds25pbWEgbGEgcGFzYS4KRVNDQUxFUkFfVklBUyA9ICgKICAgICgtMSwgJ2xh
:::IHbDrWEgY2zDoXNpY2EgKGNvbW8gbGEgdjIuOCknKSwKICAgICgwLCAnbG9zIGNs
:::aWVudGVzIG3Ds3ZpbGVzIChhbmRyb2lkL2lvcyknKSwKICAgICgxLCAnbGEgdsOt
:::YSBpbnRlcm5hIGFsdGVybmF0aXZhIChhbmRyb2lkX3ZyKScpLAopCgoKZGVmIGRl
:::c2NhcmdhX2Nvbl9lc2NhbGVyYShzZWxmLCB1cmwsIGNsYXZlLCBjYWxpZGFkX2Fy
:::ZywgZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAgICAgICAgICBj
:::b2xhKToKICAgICIiInYyLjE1OiBpbnRlbnRhIGxhIGRlc2NhcmdhIHBvciBsYXMg
:::dsOtYXMgZGUgRVNDQUxFUkFfVklBUyBlbiBvcmRlbgogICAgaGFzdGEgcXVlIHVu
:::YSBzYWxnYSwgc2llbXByZSBwaWRpZW5kbyBsYSBjYWxpZGFkIHNlbGVjY2lvbmFk
:::YS4KICAgIERldnVlbHZlIChhcmNoaXZvfE5vbmUsIGNsYXNlfE5vbmUsIG1lbnNh
:::amUpIGRvbmRlIGNsYXNlIE5vbmUgPQogICAgw6l4aXRvLCAnZWRhZCcgPSByZXN0
:::cmljY2nDs24gZGUgZWRhZCwgJ2JvdCcgPSBZb3VUdWJlIHBpZGnDswogICAgdmVy
:::aWZpY2FjacOzbiBwb3IgdG9kYXMgbGFzIHbDrWFzLCAnb3RybycgPSBmYWxsbyBu
:::b3JtYWwuIiIiCiAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xh
:::LnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIHVsdGltbyA9ICcnCiAgICB0cnk6CiAg
:::ICAgICAgZm9yIGksIChtb2RvLCBub21icmUpIGluIGVudW1lcmF0ZShFU0NBTEVS
:::QV9WSUFTKToKICAgICAgICAgICAgaWYgaToKICAgICAgICAgICAgICAgIHRpbWUu
:::c2xlZXAoMykgICAjIHJlc3Bpcm8gZW50cmUgdsOtYXMgKGRlamFyIGVuZnJpYXIg
:::ZWwgNDI5KQogICAgICAgICAgICBfQU5USV9CT1RbJ2NvbWJvJ10gPSBtb2RvCiAg
:::ICAgICAgICAgIHNpZ3VpZW50ZSA9IChFU0NBTEVSQV9WSUFTW2kgKyAxXVsxXQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgaWYgaSArIDEgPCBsZW4oRVNDQUxFUkFf
:::VklBUykgZWxzZSBOb25lKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAg
:::ICBhcmNoaXZvID0gc2VsZi5fZGVzY2FyZ2FyX3VuYSh1cmwsIGNsYXZlLCBjYWxp
:::ZGFkX2FyZywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGVtYmViZXIsIGRlc3Rpbm8sIGNvbGEpCiAgICAgICAgICAgICAgICBp
:::ZiBhcmNoaXZvIGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygpOgogICAgICAgICAg
:::ICAgICAgICAgIHJldHVybiBhcmNoaXZvLCBOb25lLCAnJwogICAgICAgICAgICAg
:::ICAgdWx0aW1vID0gJ2VsIGFyY2hpdm8gZmluYWwgbm8gYXBhcmVjacOzIGRvbmRl
:::IHNlIGVzcGVyYWJhJwogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6
:::CiAgICAgICAgICAgICAgICB1bHRpbW8gPSBzdHIoZSkuc3RyaXAoKSBvciB0eXBl
:::KGUpLl9fbmFtZV9fCiAgICAgICAgICAgICAgICBpZiBfZXNfcmVzdHJpY2Npb25f
:::ZWRhZCh1bHRpbW8pOgogICAgICAgICAgICAgICAgICAgIHJldHVybiBOb25lLCAn
:::ZWRhZCcsIHVsdGltbwogICAgICAgICAgICAgICAgaWYgc2lndWllbnRlOgogICAg
:::ICAgICAgICAgICAgICAgIG1vdGl2byA9ICgnWW91VHViZSBwaWRpw7MgY29uZmly
:::bWFjacOzbicKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaWYgX2VzX2Js
:::b3F1ZW9fYm90KHVsdGltbykKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ZWxzZSAnRmFsbMOzIHBvciAnICsgbm9tYnJlKQogICAgICAgICAgICAgICAgICAg
:::IGxvZyhtb3Rpdm8gKyAnOyBwcm9iYW5kbyBwb3IgJyArIHNpZ3VpZW50ZSArICcu
:::Li4nLAogICAgICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgaWYgc2lndWllbnRlOgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygnTm8gc2FsacOzIHBvciAnICsgbm9tYnJlICsgJzsgcHJv
:::YmFuZG8gcG9yICcKICAgICAgICAgICAgICAgICAgICAgICAgKyBzaWd1aWVudGUg
:::KyAnLi4uJywgJ2F2aXNvJykKICAgICAgICByZXR1cm4gTm9uZSwgKCdib3QnIGlm
:::IF9lc19ibG9xdWVvX2JvdCh1bHRpbW8pIGVsc2UgJ290cm8nKSwgdWx0aW1vCiAg
:::ICBmaW5hbGx5OgogICAgICAgIF9BTlRJX0JPVFsnY29tYm8nXSA9IDAKCgojIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0gb3BjaW9uZXMKZGVmIG9wdHNfYmFzZShjYXJwZXRhLCBj
:::b2xhKToKICAgIHByb2dyZXNvLCBwb3N0cHJvY2VzbyA9IGhvb2tzX2d1aShjb2xh
:::KQogICAgbyA9IHsKICAgICAgICAnb3V0dG1wbCc6IHN0cihjYXJwZXRhIC8gJyUo
:::dGl0bGUpcy4lKGV4dClzJyksCiAgICAgICAgJ3F1aWV0JzogVHJ1ZSwKICAgICAg
:::ICAnbm9fd2FybmluZ3MnOiBUcnVlLAogICAgICAgICdub3Byb2dyZXNzJzogVHJ1
:::ZSwKICAgICAgICAnbm9wbGF5bGlzdCc6IFRydWUsCiAgICAgICAgJ2lnbm9yZWVy
:::cm9ycyc6IEZhbHNlLAogICAgICAgICdyZXRyaWVzJzogMTAsCiAgICAgICAgJ2Zy
:::YWdtZW50X3JldHJpZXMnOiAxMCwKICAgICAgICAnc29ja2V0X3RpbWVvdXQnOiAz
:::MCwKICAgICAgICAnY29uY3VycmVudF9mcmFnbWVudF9kb3dubG9hZHMnOiA0LAog
:::ICAgICAgICd3aW5kb3dzZmlsZW5hbWVzJzogVHJ1ZSwKICAgICAgICAnb3Zlcndy
:::aXRlcyc6IEZhbHNlLAogICAgICAgICdsb2dnZXInOiBSRUdJU1RSTywKICAgICAg
:::ICAncHJvZ3Jlc3NfaG9va3MnOiBbcHJvZ3Jlc29dLAogICAgICAgICdwb3N0cHJv
:::Y2Vzc29yX2hvb2tzJzogW3Bvc3Rwcm9jZXNvXSwKICAgIH0KICAgIGlmIEZGTVBF
:::RzoKICAgICAgICBvWydmZm1wZWdfbG9jYXRpb24nXSA9IHN0cihGRk1QRUcucGFy
:::ZW50KQogICAgX2FudGlfYm90KG8pCiAgICByZXR1cm4gbwoKCmRlZiBjb252ZXJ0
:::aXJfZmZtcGVnKGNtZCwgZXRpcXVldGEsIGNvbGEpOgogICAgIiIiRWplY3V0YSBG
:::Rm1wZWcgKGxpc3RhIGRlIGFyZ3VtZW50b3MsIHNpbiBzaGVsbCkgY29uIG1hcnF1
:::ZWUuIiIiCiAgICBjb2xhLnB1dCgoJ3Byb2cnLCBOb25lLCBldGlxdWV0YSkpCgog
:::ICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cn
:::LCBtLCB0KSkKCiAgICB0cnk6CiAgICAgICAgcCA9IHN1YnByb2Nlc3MucnVuKGNt
:::ZCwgc3Rkb3V0PXN1YnByb2Nlc3MuUElQRSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc3RkZXJyPXN1YnByb2Nlc3MuUElQRSwgdGV4dD1UcnVlLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9J3Jl
:::cGxhY2UnKQogICAgZXhjZXB0IEZpbGVOb3RGb3VuZEVycm9yOgogICAgICAgIHAg
:::PSBOb25lCiAgICBpZiBwIGlzIE5vbmUgb3IgcC5yZXR1cm5jb2RlICE9IDA6CiAg
:::ICAgICAgbG9nKCfinJYgRkZtcGVnIGRldm9sdmnDsyB1biBlcnJvcjonLCAnZXJy
:::b3InKQogICAgICAgIGlmIHAgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGZvciBs
:::biBpbiAocC5zdGRlcnIgb3IgJycpLnN0cmlwKCkuc3BsaXRsaW5lcygpWy00Ol06
:::CiAgICAgICAgICAgICAgICBsb2coJyAgICcgKyBsbls6MTgwXSwgJ2dyaXMnKQog
:::ICAgICAgIGNvbGEucHV0KCgncHJvZycsIDAsICcnKSkKICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgIHJldHVybiBUcnVlCgoKZGVmIGFyY2hpdm9fZmluYWwoaW5mbywg
:::Y2FycGV0YSwgZXh0KToKICAgICIiIkxvY2FsaXphIGVsIGFyY2hpdm8gcmVzdWx0
:::YW50ZSAoeXQtZGxwIGxvIHJlcG9ydGE7IGZhbGxiYWNrOiBtw6FzIG51ZXZvKS4i
:::IiIKICAgIHRyeToKICAgICAgICBmb3IgZCBpbiAoaW5mby5nZXQoJ3JlcXVlc3Rl
:::ZF9kb3dubG9hZHMnKSBvciBbXSk6CiAgICAgICAgICAgIGYgPSBkLmdldCgnZmls
:::ZXBhdGgnKQogICAgICAgICAgICBpZiBmOgogICAgICAgICAgICAgICAgcmV0dXJu
:::IFBhdGgoZikKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcGFzcwogICAg
:::Y2FuZCA9IHNvcnRlZChjYXJwZXRhLmdsb2IoJyouJyArIGV4dCksCiAgICAgICAg
:::ICAgICAgICAgIGtleT1sYW1iZGEgcDogcC5zdGF0KCkuc3RfbXRpbWUsIHJldmVy
:::c2U9VHJ1ZSkKICAgIHJldHVybiBjYW5kWzBdIGlmIGNhbmQgZWxzZSBOb25lCgoK
:::ZGVmIGxpbXBpYXJfbWluaWF0dXJhcyhjYXJwZXRhLCBhcmNoaXZvKToKICAgICIi
:::IkJvcnJhIG1pbmlhdHVyYXMgc3VlbHRhcyBxdWUgRW1iZWRUaHVtYm5haWwgZGVq
:::YXJhIHNpbiBpbmNydXN0YXIuIiIiCiAgICBmb3IgZXh0IGluICgnLndlYnAnLCAn
:::LmpwZycsICcuanBlZycsICcucG5nJyk6CiAgICAgICAgdCA9IGFyY2hpdm8ud2l0
:::aF9zdWZmaXgoZXh0KQogICAgICAgIGlmIHQuZXhpc3RzKCk6CiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHQudW5saW5rKCkKICAgICAgICAgICAgZXhj
:::ZXB0IE9TRXJyb3I6CiAgICAgICAgICAgICAgICBwYXNzCgoKZGVmIF9taW5pYXR1
:::cmFfYnl0ZXMoY2FycGV0YSwgYXJjaGl2byk6CiAgICAiIiJMZWUgbG9zIGJ5dGVz
:::IGRlIGxhIG1pbmlhdHVyYSBxdWUgeXQtZGxwIGRlam8ganVudG8gYWwgYXJjaGl2
:::byBmaW5hbC4iIiIKICAgIGlmIG5vdCBhcmNoaXZvOgogICAgICAgIHJldHVybiBO
:::b25lCiAgICBmb3IgZXh0IGluICgnLmpwZycsICcuanBlZycsICcud2VicCcsICcu
:::cG5nJyk6CiAgICAgICAgdCA9IGFyY2hpdm8ud2l0aF9zdWZmaXgoZXh0KQogICAg
:::ICAgIGlmIHQuZXhpc3RzKCk6CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgIHJldHVybiB0LnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBleGNlcHQgT1NF
:::cnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBOb25lCgoKZGVm
:::IF9lc19qcGcoZGF0b3MpOgogICAgcmV0dXJuIGJvb2woZGF0b3MpIGFuZCBkYXRv
:::c1s6M10gPT0gYidceGZmXHhkOFx4ZmYnCgoKZGVmIF9hX2pwZyhkYXRvcyk6CiAg
:::ICAiIiJDb252aWVydGUgbG9zIGJ5dGVzIGRlIHVuYSBpbWFnZW4gKHdlYnAvcG5n
:::Ly4uLikgYSBKUEVHIGNvbiBGRm1wZWcuCgogICAgTG9zIHJlcHJvZHVjdG9yZXMg
:::YmFyYXRvcyAodGlwbyBzaGVpanUpIHN1ZWxlbiBsZWVyIHNvbG8gSlBFRzogbGEK
:::ICAgIG1pbmlhdHVyYSBkZSBZb3VUdWJlIHZpZW5lIGVuIFdlYlAgeSBFbWJlZFRo
:::dW1ibmFpbCBkZSB5dC1kbHAgbGEKICAgIGNvbnZpZXJ0ZSBhIFBORyAoIlBORyBp
:::cyBwcmVmZXJyZWQgc2luY2UgSlBFRyBpcyBsb3NzeSIpLCBhc2kgcXVlCiAgICBh
:::cXVpIG5vcyBhc2VndXJhbW9zIG5vc290cm9zIGRlIHF1ZSBhY2FiZSBlbiBKUEVH
:::LiIiIgogICAgaWYgbm90IGRhdG9zIG9yIG5vdCBGRk1QRUc6CiAgICAgICAgcmV0
:::dXJuIE5vbmUKICAgIGJhc2UgPSBQYXRoKHRlbXBmaWxlLmdldHRlbXBkaXIoKSkg
:::LyAoJ211c2lrYWxhbl9jYXJhdHVsYV8lZCcgJSBvcy5nZXRwaWQoKSkKICAgIG9y
:::aWdlbiwgZGVzdGlubyA9IGJhc2Uud2l0aF9zdWZmaXgoJy5vcmlnJyksIGJhc2Uu
:::d2l0aF9zdWZmaXgoJy5qcGcnKQogICAgdHJ5OgogICAgICAgIG9yaWdlbi53cml0
:::ZV9ieXRlcyhkYXRvcykKICAgICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAg
:::ICAgICAgIFtzdHIoRkZNUEVHKSwgJy15JywgJy1sb2dsZXZlbCcsICdlcnJvcics
:::ICctaScsIHN0cihvcmlnZW4pLAogICAgICAgICAgICAgJy1xOnYnLCAnMicsIHN0
:::cihkZXN0aW5vKV0sCiAgICAgICAgICAgIHN0ZG91dD1zdWJwcm9jZXNzLkRFVk5V
:::TEwsIHN0ZGVycj1zdWJwcm9jZXNzLkRFVk5VTEwpCiAgICAgICAgaWYgci5yZXR1
:::cm5jb2RlID09IDAgYW5kIGRlc3Rpbm8uZXhpc3RzKCk6CiAgICAgICAgICAgIGpw
:::ZyA9IGRlc3Rpbm8ucmVhZF9ieXRlcygpCiAgICAgICAgICAgIGlmIF9lc19qcGco
:::anBnKToKICAgICAgICAgICAgICAgIHJldHVybiBqcGcKICAgIGV4Y2VwdCBFeGNl
:::cHRpb246CiAgICAgICAgcGFzcwogICAgZmluYWxseToKICAgICAgICBmb3IgZiBp
:::biAob3JpZ2VuLCBkZXN0aW5vKToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgZi51bmxpbmsoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAg
:::ICAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBOb25lCgoKZGVmIF93bV9waWN0
:::dXJlKGpwZywgZGVzY3JpcGNpb249JycpOgogICAgIiIiRW1wYXF1ZXRhIHVub3Mg
:::Ynl0ZXMgSlBFRyBlbiBlbCBhdHJpYnV0byBXTS9QaWN0dXJlIGRlbCBjb250ZW5l
:::ZG9yCiAgICBBU0YgKHRpcG8gMyA9IHBvcnRhZGEgZnJvbnRhbCksIGNvbW8gaGFj
:::aWEgZWwgc2NyaXB0IGFudGlndW8uIiIiCiAgICBkZWYgdTE2KHMpOgogICAgICAg
:::IHJldHVybiBzdHIocykuZW5jb2RlKCd1dGYtMTYtbGUnKSArIGInXHgwMFx4MDAn
:::CgogICAgbWltZSA9IHUxNignaW1hZ2UvanBlZycpCiAgICBkZXNjID0gdTE2KGRl
:::c2NyaXBjaW9uKQogICAgcmV0dXJuIChiJ1x4MDMnICsgbGVuKG1pbWUpLnRvX2J5
:::dGVzKDQsICdsaXR0bGUnKSArIG1pbWUKICAgICAgICAgICAgKyBsZW4oZGVzYyku
:::dG9fYnl0ZXMoNCwgJ2xpdHRsZScpICsgZGVzYyArIGpwZykKCgpkZWYgX21vb3Zf
:::cHJpbWVybyhydXRhKToKICAgICIiIlRydWUgc2kgZWwgYXRvbW8gJ21vb3YnIGVz
:::dGEgQU5URVMgcXVlICdtZGF0JyBlbnRyZSBsYXMgY2FqYXMKICAgIHRvcC1sZXZl
:::bCBkZWwgTVA0L000QSAoZWwgb3JkZW4gJ2Zhc3RzdGFydCcgZGUgaVR1bmVzKS4g
:::U29sbyBsZWUKICAgIGxhIGNhYmVjZXJhICg0IE1CKSBjb24gdW4gcGFzZSBkZSB0
:::YW1hbm9zOiBubyBjYXJnYSBlbCBhcmNoaXZvLiIiIgogICAgdHJ5OgogICAgICAg
:::IHdpdGggb3BlbihydXRhLCAncmInKSBhcyBmaDoKICAgICAgICAgICAgY2FiID0g
:::ZmgucmVhZCg0IDw8IDIwKQogICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICBwb3MsIGZpbiA9IDAsIGxlbihjYWIpCiAgICB3aGlsZSBw
:::b3MgKyA4IDw9IGZpbjoKICAgICAgICB0aXBvID0gY2FiW3BvcyArIDQ6cG9zICsg
:::OF0KICAgICAgICBpZiB0aXBvIGluIChiJ21vb3YnLCBiJ21kYXQnKToKICAgICAg
:::ICAgICAgcmV0dXJuIHRpcG8gPT0gYidtb292JwogICAgICAgIHNpemUgPSBpbnQu
:::ZnJvbV9ieXRlcyhjYWJbcG9zOnBvcyArIDRdLCAnYmlnJykKICAgICAgICBpZiBz
:::aXplID09IDE6ICAgICAgICAgICAgICAgICAgICAgICAjIGxhcmdlc2l6ZSBkZSA2
:::NCBiaXRzCiAgICAgICAgICAgIGlmIHBvcyArIDE2ID4gZmluOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgICAgIHNpemUgPSBpbnQuZnJvbV9i
:::eXRlcyhjYWJbcG9zICsgODpwb3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBp
:::ZiBzaXplIDwgMTY6CiAgICAgICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAg
:::ICBlbGlmIHNpemUgPCA4OiAgICAgICAgICAgICAgICAgICAgICAjIGNhamEgcm90
:::YSBvIEVPRgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICBwb3MgKz0g
:::c2l6ZQogICAgcmV0dXJuIEZhbHNlCgoKZGVmIF9tb292X2FsX3ByaW5jaXBpbyhw
:::KToKICAgICIiInYyLjg6IGRlamEgZWwgYXRvbW8gbW9vdiAocXVlIGxsZXZhIGxh
:::cyBldGlxdWV0YXMpIGFsIFBSSU5DSVBJTwogICAgZGVsIC5tNGEsIGNvbW8gaGFj
:::ZSBpVHVuZXMgKCdmYXN0c3RhcnQnKS4KCiAgICBGRm1wZWcgZXNjcmliZSBlbCBN
:::NEEgY29uIG1vb3YgQUwgRklOQUwsIGRldHJhcyBkZSB0b2RvIGVsIGF1ZGlvCiAg
:::ICAobWRhdCkuIEVsIE1QMyBkZSByZWZlcmVuY2lhIHF1ZSBlbCByZXByb2R1Y3Rv
:::ciBkZWwgdXN1YXJpbyBzaSBsZWUKICAgIGxsZXZhIHN1IElEM3YyIGFsIGluaWNp
:::byBkZWwgYXJjaGl2bywgeSBsb3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9zCiAgICBz
:::dWVsZW4gYnVzY2FyIGxhcyBldGlxdWV0YXMgZXNjYW5lYW5kbyBzb2xvIGxhIGNh
:::YmVjZXJhIGRlbAogICAgYXJjaGl2bzogcG9yIGVzbyBtb3N0cmFiYW4gJ3Vua25v
:::d24nIGF1bnF1ZSBlbCBNNEEgZXN0dXZpZXJhCiAgICBwZXJmZWN0YW1lbnRlIGV0
:::aXF1ZXRhZG8gKGF0b21zIGlsc3QgZXN0YW5kYXIsIHZlcmlmaWNhZG8gZW4KICAg
:::IHYyLjcpLiBDb24gLW1vdmZsYWdzICtmYXN0c3RhcnQgZWwgbW9vdiBlbnRlcm8g
:::KHkgZGVudHJvCiAgICBtb292LnVkdGEubWV0YS5pbHN0IGNvbiB0aXR1bG8vYXJ0
:::aXN0YS9hbGJ1bS9jb3ZyKSBwYXNhIGRlbGFudGUKICAgIGRlbCBtZGF0IFNJTiBy
:::ZWNvZGlmaWNhciBuYWRhICgtYyBjb3B5KS4gU2kgYWxnbyBmYWxsYSBzZSBkZXZ1
:::ZWx2ZQogICAgRmFsc2UgeSBlbCBhcmNoaXZvIHF1ZWRhIGNvbW8gZXN0YWJhOiBl
:::c3RvIG51bmNhIGRlYmUgcm9tcGVyIGxhCiAgICBkZXNjYXJnYSBuaSBsYXMgZXRp
:::cXVldGFzIHlhIGVzY3JpdGFzLiIiIgogICAgaWYgbm90IEZGTVBFRyBvciBfbW9v
:::dl9wcmltZXJvKHApOgogICAgICAgIHJldHVybiBGYWxzZQogICAgdG1wID0gcC53
:::aXRoX25hbWUocC5zdGVtICsgJy5mYXN0c3RhcnQubTRhJykKICAgIHRyeToKICAg
:::ICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAgIFtzdHIoRkZNUEVH
:::KSwgJy15JywgJy1sb2dsZXZlbCcsICdlcnJvcicsICctaScsIHN0cihwKSwKICAg
:::ICAgICAgICAgICctbWFwJywgJzAnLCAnLWMnLCAnY29weScsICctbW92ZmxhZ3Mn
:::LCAnK2Zhc3RzdGFydCcsCiAgICAgICAgICAgICBzdHIodG1wKV0sCiAgICAgICAg
:::ICAgIHN0ZG91dD1zdWJwcm9jZXNzLkRFVk5VTEwsIHN0ZGVycj1zdWJwcm9jZXNz
:::LkRFVk5VTEwpCiAgICAgICAgaWYgKHIucmV0dXJuY29kZSA9PSAwIGFuZCB0bXAu
:::ZXhpc3RzKCkKICAgICAgICAgICAgICAgIGFuZCBfbW9vdl9wcmltZXJvKHRtcCkK
:::ICAgICAgICAgICAgICAgIGFuZCB0bXAuc3RhdCgpLnN0X3NpemUgKiAxMDAKICAg
:::ICAgICAgICAgICAgID49IHAuc3RhdCgpLnN0X3NpemUgKiA5MCk6CiAgICAgICAg
:::ICAgIG9zLnJlcGxhY2UodG1wLCBwKQogICAgICAgICAgICByZXR1cm4gVHJ1ZQog
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICBmaW5hbGx5Ogog
:::ICAgICAgIHRyeToKICAgICAgICAgICAgdG1wLnVubGluaygpCiAgICAgICAgZXhj
:::ZXB0IE9TRXJyb3I6CiAgICAgICAgICAgIHBhc3MKICAgIHJldHVybiBGYWxzZQoK
:::CiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tIElEMyBkZW50cm8gZGVsIE00QQojIHYyLjE2OiBlbCBTaGVuanUgWVAz
:::IG11ZXN0cmEgYmllbiBsYXMgZXRpcXVldGFzIGRlIGxvcyBNUDMgKElEM3YyLjQg
:::KwojIFVURi0xNiBjb24gQk9NLCB2ZXJpZmljYWRvIGNvbiBlbCBNUDMgZGUgcmVm
:::ZXJlbmNpYSBkZSBTbmFwdHViZSksIHBlcm8KIyBpZ25vcmEgbG9zIGF0b21vcyBN
:::UDQgZXN0YW5kYXIgZGVsIC5tNGEgKHByb2JhZG8gZW4gdjIuNyBjb24gaWxzdAoj
:::IGNvcnJlY3RvcyB5IGVuIHYyLjggY29uIG1vb3YgYWwgcHJpbmNpcGlvOiBzZWd1
:::aWEgbW9zdHJhbmRvICd1bmtub3duJykuCiMgTGEgc29sdWNpb24gcXVlIHBpZGUg
:::ZWwgdXN1YXJpbyBlcyBndWFyZGFyIGxvcyBkYXRvcyBkZWwgTTRBIEVYQUNUTwoj
:::IGlndWFsIHF1ZSBlbiBlbCBNUDM6IGVsIG1pc21vIHRhZyBJRDMuIFVuIElEMyBj
:::cnVkbyBhbnRlcyBkZSAnZnR5cCcgbm8KIyB2YWxlIChwcm9iYWRvOiBlbCBmaXJt
:::d2FyZSBleGlnZSBxdWUgZWwgYXJjaGl2byBFTVBJRUNFIGNvbiB1bmEgY2FqYQoj
:::IE1QNCB2YWxpZGEgeSBkYWJhICJlcnJvciIgc2luIHJlcHJvZHVjaXIgbmFkYSks
:::IGFzaSBxdWUgZWwgdGFnIHZhCiMgREVOVFJPIGRlIHVuYSBjYWphICdmcmVlJyBk
:::ZWxhbnRlIGRlbCBhcmNoaXZvOiBmcmVlKElEMykgLT4gZnR5cCAtPgojIG1vb3Yg
:::LT4gbWRhdC4gTGEgY2FqYSAnZnJlZScgbGEgc2FsdGEgY3VhbHF1aWVyIHBhcnNl
:::ciBNUDQsIGVsIGFyY2hpdm8KIyBzaWd1ZSBzaWVuZG8gMTAwJSBsZWdhbCwgeSBs
:::b3MgYnl0ZXMgJ0lEMycgcXVlZGFuIGRlc2RlIGVsIG9mZnNldCA4LAojIHBvciBz
:::aSBlbCBmaXJtd2FyZSBidXNjYSBlbCB0YWcgZXNjYW5lYW5kbyBsYSBjYWJlY2Vy
:::YSBjb21vIGhhY2UgY29uCiMgbG9zIE1QMy4gQWwgbW92ZXIgYnl0ZXMgYWwgcHJp
:::bmNpcGlvIGhheSBxdWUgcmVhanVzdGFyIGxhcyB0YWJsYXMKIyBzdGNvL2NvNjQg
:::KG9mZnNldHMgYWJzb2x1dG9zIGRlIGxvcyBjaHVua3MgZGUgYXVkaW8pIG8gZWwg
:::YXVkaW8gZGVqYQojIGRlIGVuY29udHJhcnNlLgpfQ09OVEVORURPUkVTX01QNCA9
:::IChiJ21vb3YnLCBiJ3RyYWsnLCBiJ21kaWEnLCBiJ21pbmYnLCBiJ3N0YmwnKQoK
:::CmRlZiBfcGFyY2hlYXJfb2Zmc2V0c19tcDQoZGF0b3MsIGJhc2UsIGZpbiwgZGVs
:::dGEpOgogICAgIiIiU3VtYSBgZGVsdGFgIGEgY2FkYSBvZmZzZXQgZGUgbGFzIHRh
:::YmxhcyBzdGNvL2NvNjQgcXVlIGN1ZWxnYW4gZGVsCiAgICByYW5nbyBbYmFzZSwg
:::ZmluKSBkZSB1biBNUDQvTTRBIGVuIG1lbW9yaWEgKGJ5dGVhcnJheSkuIERldnVl
:::bHZlIGVsCiAgICBudW1lcm8gZGUgdGFibGFzIHBhcmNoZWFkYXMuIFNvbG8gZW50
:::cmEgZW4gbGFzIGNhamFzIGNvbnRlbmVkb3IKICAgIChtb292L3RyYWsvbWRpYS9t
:::aW5mL3N0YmwpOiBudW5jYSB0b2NhIGVsIG1kYXQsIGRvbmRlIGVsIGF1ZGlvIGNy
:::dWRvCiAgICBwb2RyaWEgJ3BhcmVjZXInIHVuYSBjYWphIHBvciBjYXN1YWxpZGFk
:::LiIiIgogICAgbiwgcG9zID0gMCwgYmFzZQogICAgd2hpbGUgcG9zICsgOCA8PSBm
:::aW46CiAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3Bvczpwb3Mg
:::KyA0XSwgJ2JpZycpCiAgICAgICAgdGlwbyA9IGJ5dGVzKGRhdG9zW3BvcyArIDQ6
:::cG9zICsgOF0pCiAgICAgICAgaWYgc2l6ZSA9PSAxOiAgICAgICAgICAgICAgICAg
:::ICAgICAgIyBsYXJnZXNpemUgZGUgNjQgYml0cwogICAgICAgICAgICBpZiBwb3Mg
:::KyAxNiA+IGZpbjoKICAgICAgICAgICAgICAgIHJldHVybiBuCiAgICAgICAgICAg
:::IHNpemUgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3MgKyA4OnBvcyArIDE2XSwg
:::J2JpZycpCiAgICAgICAgICAgIGlmIHNpemUgPCAxNjoKICAgICAgICAgICAgICAg
:::IHJldHVybiBuCiAgICAgICAgZWxpZiBzaXplIDwgODogICAgICAgICAgICAgICAg
:::ICAgICAgIyBjYWphIHJvdGEgbyBFT0YKICAgICAgICAgICAgcmV0dXJuIG4KICAg
:::ICAgICBpZiB0aXBvIGluIF9DT05URU5FRE9SRVNfTVA0OgogICAgICAgICAgICBu
:::ICs9IF9wYXJjaGVhcl9vZmZzZXRzX21wNChkYXRvcywgcG9zICsgOCwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgbWluKHBvcyArIHNpemUs
:::IGZpbiksIGRlbHRhKQogICAgICAgIGVsaWYgdGlwbyA9PSBiJ3N0Y28nOgogICAg
:::ICAgICAgICBjb3VudCA9IGludC5mcm9tX2J5dGVzKGRhdG9zW3BvcyArIDEyOnBv
:::cyArIDE2XSwgJ2JpZycpCiAgICAgICAgICAgIHAyID0gcG9zICsgMTYKICAgICAg
:::ICAgICAgaWYgY291bnQgYW5kIHBvcyArIDE2ICsgY291bnQgKiA0IDw9IGZpbjoK
:::ICAgICAgICAgICAgICAgIGZvciBfIGluIHJhbmdlKGNvdW50KToKICAgICAgICAg
:::ICAgICAgICAgICBvZmYgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twMjpwMiArIDRd
:::LCAnYmlnJykgKyBkZWx0YQogICAgICAgICAgICAgICAgICAgIGRhdG9zW3AyOnAy
:::ICsgNF0gPSBvZmYudG9fYnl0ZXMoNCwgJ2JpZycpCiAgICAgICAgICAgICAgICAg
:::ICAgcDIgKz0gNAogICAgICAgICAgICAgICAgbiArPSAxCiAgICAgICAgZWxpZiB0
:::aXBvID09IGInY282NCc6CiAgICAgICAgICAgIGNvdW50ID0gaW50LmZyb21fYnl0
:::ZXMoZGF0b3NbcG9zICsgMTI6cG9zICsgMTZdLCAnYmlnJykKICAgICAgICAgICAg
:::cDIgPSBwb3MgKyAxNgogICAgICAgICAgICBpZiBjb3VudCBhbmQgcG9zICsgMTYg
:::KyBjb3VudCAqIDggPD0gZmluOgogICAgICAgICAgICAgICAgZm9yIF8gaW4gcmFu
:::Z2UoY291bnQpOgogICAgICAgICAgICAgICAgICAgIG9mZiA9IGludC5mcm9tX2J5
:::dGVzKGRhdG9zW3AyOnAyICsgOF0sICdiaWcnKSArIGRlbHRhCiAgICAgICAgICAg
:::ICAgICAgICAgZGF0b3NbcDI6cDIgKyA4XSA9IG9mZi50b19ieXRlcyg4LCAnYmln
:::JykKICAgICAgICAgICAgICAgICAgICBwMiArPSA4CiAgICAgICAgICAgICAgICBu
:::ICs9IDEKICAgICAgICBwb3MgKz0gc2l6ZQogICAgcmV0dXJuIG4KCgpkZWYgX3Zh
:::bGlkYV9tNGEocnV0YSk6CiAgICAiIiJUcnVlIHNpIGBydXRhYCBzaWd1ZSBzaWVu
:::ZG8gdW4gTTRBIGxlZ2libGUgZGVzcHVlcyBkZSB0b2NhcmxvOgogICAgbXV0YWdl
:::biBkZWJlIGFicmlybG8gKGZ0eXAvbW9vdiBpbnRhY3RvcykgeSBGRm1wZWcgZGVt
:::dXhlYXIgZWwgYXVkaW8KICAgIGVudGVybyBjb24gLWMgY29weSAocHJ1ZWJhIHF1
:::ZSBsb3Mgb2Zmc2V0cyBzdGNvL2NvNjQgYXB1bnRhbiBiaWVuKS4KICAgIE51bmNh
:::IGxldmFudGEuIiIiCiAgICB0cnk6CiAgICAgICAgZnJvbSBtdXRhZ2VuLm1wNCBp
:::bXBvcnQgTVA0CiAgICAgICAgTVA0KHN0cihydXRhKSkKICAgIGV4Y2VwdCBFeGNl
:::cHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBpZiBGRk1QRUc6CiAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICByID0gc3VicHJvY2Vzcy5ydW4oCiAgICAgICAg
:::ICAgICAgICBbc3RyKEZGTVBFRyksICctdicsICdlcnJvcicsICctaScsIHN0cihy
:::dXRhKSwgJy1tYXAnLAogICAgICAgICAgICAgICAgICcwOmEnLCAnLWMnLCAnY29w
:::eScsICctZicsICdudWxsJywgJy0nXSwKICAgICAgICAgICAgICAgIHN0ZG91dD1z
:::dWJwcm9jZXNzLkRFVk5VTEwsIHN0ZGVycj1zdWJwcm9jZXNzLkRFVk5VTEwsCiAg
:::ICAgICAgICAgICAgICB0aW1lb3V0PTEyMCkKICAgICAgICAgICAgaWYgci5yZXR1
:::cm5jb2RlICE9IDA6CiAgICAgICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAg
:::ICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAg
:::IHJldHVybiBUcnVlCgoKZGVmIF9xdWl0YXJfZnJlZV9pZDMocCk6CiAgICAiIiJ2
:::Mi4xNjogc2kgZWwgLm00YSBlbXBpZXphIGNvbiBOVUVTVFJBIGNhamEgJ2ZyZWUn
:::IHF1ZSBlbnZ1ZWx2ZSBlbAogICAgSUQzIChtYXJjYTogcGF5bG9hZCBhcnJhbmNh
:::bmRvIGNvbiBsb3MgYnl0ZXMgJ0lEMycpLCBsYSBxdWl0YSB5IHJlc3RhCiAgICBz
:::dSB0YW1hbm8gYSBsYXMgdGFibGFzIHN0Y28vY282NC4gQXNpIHJlZXRpcXVldGFy
:::IHVuIGFyY2hpdm8gbm8KICAgIGFjdW11bGEgY2FqYXMuIERldnVlbHZlIFRydWUg
:::c2kgc2UgcXVpdG8gYWxnbzsgc2kgY3VhbHF1aWVyIHBhc28KICAgIGZhbGxhIGRl
:::amEgZWwgYXJjaGl2byB0YWwgY3VhbCAoY29uIHN1IElEMyB2aWVqbywgcXVlIHNp
:::Z3VlIHNpZW5kbwogICAgdmFsaWRvKS4iIiIKICAgIHRyeToKICAgICAgICBkYXRv
:::cyA9IGJ5dGVhcnJheShwLnJlYWRfYnl0ZXMoKSkKICAgICAgICBpZiBsZW4oZGF0
:::b3MpIDwgMjQ6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIGlmIGJ5
:::dGVzKGRhdG9zWzQ6OF0pICE9IGInZnJlZScgb3IgYnl0ZXMoZGF0b3NbODoxMV0p
:::ICE9IGInSUQzJzoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgdGFt
:::ID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbOjRdLCAnYmlnJykKICAgICAgICBpZiB0
:::YW0gPCAxOCBvciB0YW0gPiBsZW4oZGF0b3MpIC0gODoKICAgICAgICAgICAgcmV0
:::dXJuIEZhbHNlCiAgICAgICAgcmVzdG8gPSBieXRlYXJyYXkoZGF0b3NbdGFtOl0p
:::CiAgICAgICAgX3BhcmNoZWFyX29mZnNldHNfbXA0KHJlc3RvLCAwLCBsZW4ocmVz
:::dG8pLCAtdGFtKQogICAgICAgIHRtcCA9IHAud2l0aF9uYW1lKHAuc3RlbSArICcu
:::c2luaWQzLm00YScpCiAgICAgICAgdG1wLndyaXRlX2J5dGVzKGJ5dGVzKHJlc3Rv
:::KSkKICAgICAgICBpZiBfdmFsaWRhX200YSh0bXApOgogICAgICAgICAgICBvcy5y
:::ZXBsYWNlKHRtcCwgcCkKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICB0
:::cnk6CiAgICAgICAgICAgIHRtcC51bmxpbmsoKQogICAgICAgIGV4Y2VwdCBPU0Vy
:::cm9yOgogICAgICAgICAgICBwYXNzCiAgICAgICAgcmV0dXJuIEZhbHNlCiAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBfaWQz
:::X2J5dGVzX2NvbW9fbXAzKHRpdHVsbywgYXJ0aXN0YSwgYWxidW0sIGZlY2hhLCBk
:::dXIsIHVybCwgcG9ydGFkYSk6CiAgICAiIiJ2Mi4xNjogc2VyaWFsaXphIHVuIHRh
:::ZyBJRDN2Mi40IElERU5USUNPIGFsIHF1ZSBsbGV2YW4gbG9zIE1QMwogICAgKG1p
:::c21vcyBmcmFtZXMgVElUMi9UUEUxL1RQRTIvVEFMQi9URFJDL1RMRU4vQ09NTS9B
:::UElDLCBlbmNvZGluZz0xCiAgICBVVEYtMTYgY29uIEJPTSwgQVBJQyBjb24gbWlt
:::ZSAnaW1hZ2UvanBnJywgdGlwbyAzID0gQ09WRVJfRlJPTlQgeQogICAgZGVzYyAn
:::YXR0YWNoZWQgcGljdHVyZScsIEpQRUcgcmVhbCkgeSBkZXZ1ZWx2ZSBTT0xPIHN1
:::cyBieXRlcwogICAgZXhhY3RvcyAoY2FiZWNlcmEgZGUgMTAgKyBwYXlsb2FkKSwg
:::bGlzdG9zIHBhcmEgaW5jcnVzdGFyIGVuIGVsCiAgICAubTRhLiBTaW4gZGF0b3Mg
:::c3VmaWNpZW50ZXMgZGV2dWVsdmUgTm9uZS4iIiIKICAgIGZyb20gbXV0YWdlbi5p
:::ZDMgaW1wb3J0IChBUElDLCBDT01NLCBJRDMsIFRBTEIsIFREUkMsIFRJVDIsIFRM
:::RU4sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgVFBFMSwgVFBFMikKICAg
:::IHRyeToKICAgICAgICB0YWdzID0gSUQzKCkKICAgICAgICBpZiB0aXR1bG86CiAg
:::ICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUSVQyJywgW1RJVDIoZW5jb2Rpbmc9MSwg
:::dGV4dD1bdGl0dWxvXSldKQogICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAg
:::IHRhZ3Muc2V0YWxsKCdUUEUxJywgW1RQRTEoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0
:::aXN0YV0pXSkKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTInLCBbVFBFMihl
:::bmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgIGlmIGFsYnVtOgog
:::ICAgICAgICAgICB0YWdzLnNldGFsbCgnVEFMQicsIFtUQUxCKGVuY29kaW5nPTEs
:::IHRleHQ9W2FsYnVtXSldKQogICAgICAgIGlmIGZlY2hhOgogICAgICAgICAgICB0
:::YWdzLnNldGFsbCgnVERSQycsIFtURFJDKGVuY29kaW5nPTEsIHRleHQ9W2ZlY2hh
:::XSldKQogICAgICAgIGlmIGR1cjoKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgdGFncy5zZXRhbGwoJ1RMRU4nLCBbVExFTihlbmNvZGluZz0wLCB0ZXh0
:::PVsKICAgICAgICAgICAgICAgICAgICBzdHIoaW50KGZsb2F0KGR1cikgKiAxMDAw
:::KSldKV0pCiAgICAgICAgICAgIGV4Y2VwdCAoVHlwZUVycm9yLCBWYWx1ZUVycm9y
:::KToKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICBpZiB1cmw6CiAgICAgICAg
:::ICAgIHRhZ3Muc2V0YWxsKCdDT01NJywgW0NPTU0oZW5jb2Rpbmc9MSwgbGFuZz0n
:::ZW5nJywgZGVzYz0nJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICB0ZXh0PVt1cmxdKV0pCiAgICAgICAgZGF0b3MgPSBwb3J0YWRhCiAgICAg
:::ICAgaWYgZGF0b3MgYW5kIG5vdCBfZXNfanBnKGRhdG9zKToKICAgICAgICAgICAg
:::ZGF0b3MgPSBfYV9qcGcoZGF0b3MpCiAgICAgICAgaWYgZGF0b3M6CiAgICAgICAg
:::ICAgIHRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMoZW5jb2Rpbmc9MSwgbWltZT0n
:::aW1hZ2UvanBnJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICB0eXBlPTMsIGRlc2M9J2F0dGFjaGVkIHBpY3R1cmUnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGRhdGE9ZGF0b3MpXSkKICAgICAgICBp
:::ZiBub3QgbGlzdCh0YWdzLmtleXMoKSk6CiAgICAgICAgICAgIHJldHVybiBOb25l
:::CiAgICAgICAgdG1wID0gUGF0aCh0ZW1wZmlsZS5nZXR0ZW1wZGlyKCkpIC8gKAog
:::ICAgICAgICAgICAnbXVzaWthbGFuX2lkM18lZC5tcDMnICUgb3MuZ2V0cGlkKCkp
:::CiAgICAgICAgdHJ5OgogICAgICAgICAgICB0YWdzLnNhdmUoc3RyKHRtcCksIHYx
:::PTAsIHYyX3ZlcnNpb249NCkKICAgICAgICAgICAgZGF0YSA9IHRtcC5yZWFkX2J5
:::dGVzKCkKICAgICAgICAgICAgaWYgZGF0YVs6M10gIT0gYidJRDMnOgogICAgICAg
:::ICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgYiA9IGRhdGFbNjoxMF0g
:::ICAgICAgICAgIyB0YW1hbm8gc3luY3NhZmUgKDcgYml0cyBwb3IgYnl0ZSkKICAg
:::ICAgICAgICAgdGFtID0gKCgoYlswXSAmIDB4N0YpIDw8IDIxKSB8ICgoYlsxXSAm
:::IDB4N0YpIDw8IDE0KQogICAgICAgICAgICAgICAgICAgfCAoKGJbMl0gJiAweDdG
:::KSA8PCA3KSB8IChiWzNdICYgMHg3RikpCiAgICAgICAgICAgIGlmIHRhbSA8PSAw
:::IG9yIDEwICsgdGFtID4gbGVuKGRhdGEpOgogICAgICAgICAgICAgICAgcmV0dXJu
:::IE5vbmUKICAgICAgICAgICAgcmV0dXJuIGRhdGFbOjEwICsgdGFtXQogICAgICAg
:::IGZpbmFsbHk6CiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRtcC51
:::bmxpbmsoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAg
:::ICAgIHBhc3MKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIE5v
:::bmUKCgpkZWYgX2FudGVwb25lcl9pZDNfbTRhKHAsIGJsb3F1ZSk6CiAgICAiIiJ2
:::Mi4xNjogYW50ZXBvbmUgYWwgLm00YSBsYSBjYWphICdmcmVlJyBjb24gZWwgSUQz
:::IGRlbnRybywKICAgIHJlYWp1c3RhbmRvIGFudGVzIGxhcyB0YWJsYXMgc3Rjby9j
:::bzY0ICgrdGFtYW5vIGRlIGxhIGNhamEpLiBFbAogICAgcmVzdWx0YWRvIHNlIHZh
:::bGlkYSAobXV0YWdlbiArIGRlbXV4IGRlIEZGbXBlZykgQU5URVMgZGUgcmVlbXBs
:::YXphcgogICAgZWwgYXJjaGl2bzogc2kgYWxnbyBmYWxsYSwgZWwgLm00YSBxdWVk
:::YSBjb21vIGVzdGFiYSAoY29uIHN1cwogICAgYXRvbW9zIGlsc3QpIHkgbnVuY2Eg
:::c2Ugcm9tcGUgbGEgZGVzY2FyZ2EuIFRydWUgc2kgc2UgZXNjcmliaW8uIiIiCiAg
:::ICBpZiBub3QgYmxvcXVlOgogICAgICAgIHJldHVybiBGYWxzZQogICAgdHJ5Ogog
:::ICAgICAgIGNhamEgPSAobGVuKGJsb3F1ZSkgKyA4KS50b19ieXRlcyg0LCAnYmln
:::JykgKyBiJ2ZyZWUnICsgYmxvcXVlCiAgICAgICAgZGF0b3MgPSBieXRlYXJyYXko
:::cC5yZWFkX2J5dGVzKCkpCiAgICAgICAgaWYgbGVuKGRhdG9zKSA8IDMyIG9yIGJ5
:::dGVzKGRhdG9zWzQ6OF0pICE9IGInZnR5cCc6CiAgICAgICAgICAgIHJldHVybiBG
:::YWxzZQogICAgICAgIGlmIF9wYXJjaGVhcl9vZmZzZXRzX21wNChkYXRvcywgMCwg
:::bGVuKGRhdG9zKSwgbGVuKGNhamEpKSA8PSAwOgogICAgICAgICAgICByZXR1cm4g
:::RmFsc2UKICAgICAgICB0bXAgPSBwLndpdGhfbmFtZShwLnN0ZW0gKyAnLmNvbmlk
:::My5tNGEnKQogICAgICAgIHRyeToKICAgICAgICAgICAgdG1wLndyaXRlX2J5dGVz
:::KGJ5dGVzKGNhamEpICsgYnl0ZXMoZGF0b3MpKQogICAgICAgICAgICBpZiBfdmFs
:::aWRhX200YSh0bXApOgogICAgICAgICAgICAgICAgb3MucmVwbGFjZSh0bXAsIHAp
:::CiAgICAgICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgIGZpbmFsbHk6CiAg
:::ICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHRtcC51bmxpbmsoKQogICAg
:::ICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgIHBhc3MKICAg
:::ICAgICByZXR1cm4gRmFsc2UKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::cmV0dXJuIEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGV0aXF1ZXRhcwpkZWYg
:::X2FydGlzdGFfbGltcGlvKGluZm8pOgogICAgIiIiTm9tYnJlIGRlbCBhcnRpc3Rh
:::IGxlZ2libGUgcGFyYSByZXByb2R1Y3RvcmVzLgoKICAgIExvcyBjYW5hbGVzIGF1
:::dG9tYXRpY29zIGRlIG11c2ljYSBkZSBZb3VUdWJlIHNlIGxsYW1hbiAnWCAtIFRv
:::cGljJzsKICAgIGVzZSBzdWZpam8gc29icmEgY3VhbmRvIHNlIHZlIGVuIGxhIHBh
:::bnRhbGxhIGRlIHVuIHJlcHJvZHVjdG9yLiIiIgogICAgYSA9IChpbmZvLmdldCgn
:::YXJ0aXN0Jykgb3IgaW5mby5nZXQoJ2NyZWF0b3InKQogICAgICAgICBvciBpbmZv
:::LmdldCgndXBsb2FkZXInKSBvciBpbmZvLmdldCgnY2hhbm5lbCcpIG9yICcnKQog
:::ICAgYSA9IHN0cihhKS5zdHJpcCgpCiAgICBhID0gcmUuc3ViKHInXHMqLVxzKlRv
:::cGljXHMqJCcsICcnLCBhLCBmbGFncz1yZS5JKS5zdHJpcCgpCiAgICByZXR1cm4g
:::YQoKCmRlZiBfYWxidW1fZGUoaW5mbyk6CiAgICAiIiJBbGJ1bSBwYXJhIGVsIGFy
:::Y2hpdm8gZmluYWwuCgogICAgeXQtZGxwIHNvbG8gZXNjcmliZSBhbGJ1bSBzaSBl
:::bCBwcm9waW8gdmlkZW8gbG8gdHJhZSAoY2FzaSBudW5jYSk6CiAgICBwb3IgZXNv
:::IGxvcyByZXByb2R1Y3RvcmVzIG1vc3RyYWJhbiAnYWxidW0gZGVzY29ub2NpZG8n
:::LiBPcmRlbiBkZQogICAgcHJlZmVyZW5jaWE6IGFsYnVtIHJlYWwgLT4gbm9tYnJl
:::IGRlIGxhIHBsYXlsaXN0IC0+IGFydGlzdGEuIiIiCiAgICBmb3IgY2xhdmUgaW4g
:::KCdhbGJ1bScsICdwbGF5bGlzdF90aXRsZScpOgogICAgICAgIHYgPSBzdHIoaW5m
:::by5nZXQoY2xhdmUpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgaWYgdjoKICAgICAg
:::ICAgICAgcmV0dXJuIHYKICAgIHJldHVybiBfYXJ0aXN0YV9saW1waW8oaW5mbykg
:::b3IgJ1lvdVR1YmUnCgoKZGVmIGFwbGljYXJfdGFncyhpbmZvLCBhcmNoaXZvLCBs
:::b2c9Tm9uZSwgY2FyYXR1bGE9Tm9uZSk6CiAgICAiIiJFc2NyaWJlIGNvbiBtdXRh
:::Z2VuIGxhcyBldGlxdWV0YXMgZGVsIGFyY2hpdm8gZmluYWwuCgogICAgR2FyYW50
:::aXphIHF1ZSBUT0RPUyBsb3MgcmVwcm9kdWN0b3JlcyBtdWVzdHJlbiBhcnRpc3Rh
:::IHkgYWxidW0sCiAgICBhdW5xdWUgRkZtcGVnTWV0YWRhdGEgZGUgeXQtZGxwIG5v
:::IGxvcyBoYXlhIGVzY3JpdG8uIENhZGEgZm9ybWF0bwogICAgY29uIFNVIGZvcm1h
:::IGVzdGFuZGFyOgogICAgICDCtyBNUDM6IElEM3YyLjQgY29uIHRleHRvcyBVVEYt
:::MTYgKGVuY29kaW5nPTEpIHkgQVBJQyhtaW1lCiAgICAgICAgJ2ltYWdlL2pwZycs
:::IHRpcG8gMywgZGVzYyAnYXR0YWNoZWQgcGljdHVyZScpLCBjYWxjYWRvIGRlbAog
:::ICAgICAgIE1QMyBkZSByZWZlcmVuY2lhIHF1ZSBlbCByZXByb2R1Y3RvciBkZWwg
:::dXN1YXJpbyBtdWVzdHJhCiAgICAgICAgYmllbi4gRWwgcGFzZSBhbnRpZ3VvIHVz
:::YWJhIGVuY29kaW5nPTMgKFVURi04KSBkZW50cm8gZGUgdW4KICAgICAgICB0YWcg
:::djIuMzogZnVlcmEgZGUgZXNwZWNpZmljYWNpb24sIHkgbG9zIHJlcHJvZHVjdG9y
:::ZXMKICAgICAgICBiYXJhdG9zIGRlc2NhcnRhYmFuIGxhIGV0aXF1ZXRhIEVOVEVS
:::QSAobmkgYXJ0aXN0YSwgbmkKICAgICAgICBhbGJ1bSwgbmkgcG9ydGFkYSkuCiAg
:::ICAgIMK3IE00QTogYXRvbW9zIE1QNCBlc3RhbmRhciAowqluYW0vwqlBUlQvYUFS
:::VC/CqWFsYi/CqWRheS/CqWNtdCkgeQogICAgICAgIGNvdnIgZW4gSlBFRywgY29t
:::byBpVHVuZXM7IGFkZW1hcyAodjIuOCkgZWwgYXRvbW8gbW9vdiBxdWVkYQogICAg
:::ICAgIEFMIFBSSU5DSVBJTyBkZWwgYXJjaGl2byAoZmFzdHN0YXJ0KTogZmZtcGVn
:::IGxvIGVzY3JpYmUgYWwKICAgICAgICBmaW5hbCB5IGxvcyByZXByb2R1Y3RvcmVz
:::IGJhcmF0b3Mgc29sbyBlc2NhbmVhbiBsYSBjYWJlY2VyYSwKICAgICAgICBwb3Ig
:::ZXNvIG1vc3RyYWJhbiAndW5rbm93bicgYXVucXVlIGxhcyBldGlxdWV0YXMgZXN0
:::dXZpZXJhbi4KICAgICAgICBZIGRlc2RlIGxhIHYyLjE2IFRBTUJJRU4gZWwgbWlz
:::bW8gdGFnIElEM3YyLjQgcXVlIGxsZXZhbiBsb3MKICAgICAgICBNUDMgKHRleHRv
:::cyBVVEYtMTYgY29uIEJPTSArIEFQSUMgSlBFRykgZGVudHJvIGRlIHVuYSBjYWph
:::CiAgICAgICAgJ2ZyZWUnIGRlbGFudGUgZGUgdG9kbyAoZnJlZSAtPiBmdHlwIC0+
:::IG1vb3YgLT4gbWRhdCksIGNvbiBsb3MKICAgICAgICBvZmZzZXRzIHN0Y28vY282
:::NCByZWFqdXN0YWRvczogZWwgU2hlbmp1IGlnbm9yYSBsb3MgYXRvbW9zIE1QNAog
:::ICAgICAgIHBlcm8gbGVlIGVsIElEMyBjb21vIGVuIGxvcyBNUDMgcXVlIHNpIG11
:::ZXN0cmEuIExhIGNhamEgc2UKICAgICAgICB2YWxpZGEgKG11dGFnZW4gKyBkZW11
:::eCBkZSBGRm1wZWcpIGFudGVzIGRlIHJlZW1wbGF6YXI7IHNpCiAgICAgICAgYWxn
:::byBmYWxsYSBlbCBhcmNoaXZvIHF1ZWRhIHNvbG8gY29uIGxvcyBhdG9tb3MgaWxz
:::dC4KICAgICAgwrcgV0FWOiBJRDMgZGVudHJvIGRlbCBSSUZGIChtdXRhZ2VuLndh
:::dmUpLCBpZ3VhbCBxdWUgZWwgTVAzLAogICAgICAgIG1hcyBBUElDIGNvbiBsYSBj
:::YXJhdHVsYSAobnVldm8gZW4gdjIuNykuCiAgICAgIMK3IEZMQUM6IFZvcmJpcyBj
:::b21tZW50cyArIFBpY3R1cmUgZW4gSlBFRy4KICAgICAgwrcgV01BOiBBU0YgVGl0
:::bGUvQXV0aG9yL1dNL0FsYnVtVGl0bGUvV00vQXV0aG9yVVJMICsgV00vUGljdHVy
:::ZS4KICAgICAgwrcgbGEgY2FyYXR1bGEgU0lFTVBSRSBhY2FiYSBlbiBKUEVHIHkg
:::c2UgZXNjcmliZSBBUVVJIGNvbgogICAgICAgIG11dGFnZW46IGRlc2RlIHYyLjcg
:::RW1iZWRUaHVtYm5haWwgeWEgbm8gdG9jYSBsYSBjYXJhdHVsYQogICAgICAgIChz
:::dSBtZXRvZG8gY2FtYmlhIGVudHJlIHZlcnNpb25lcyBkZSB5dC1kbHAgeSBhbGd1
:::bmEKICAgICAgICBjb252ZXJzaW9uIHN1eWEgZGVqYWJhIFBORy9XZWJQIHF1ZSBs
:::b3MgcmVwcm9kdWN0b3JlcwogICAgICAgIGJhcmF0b3Mgbm8gbGVlbik7CiAgICAg
:::IMK3IGVsIGNvbWVudGFyaW8gZ3VhcmRhIGxhIFVSTCBkZWwgdmlkZW8gKGNvbW8g
:::ZWwgc2NyaXB0IGFudGlndW8pLgogICAgYGNhcmF0dWxhYCBzb24gbG9zIGJ5dGVz
:::IGRlIGxhIG1pbmlhdHVyYSBkZXNjYXJnYWRhIChvcGNpb25hbCkuIiIiCiAgICB0
:::cnk6CiAgICAgICAgcCA9IFBhdGgoYXJjaGl2bykKICAgICAgICBpZiBub3QgcC5l
:::eGlzdHMoKToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgYXJ0aXN0YSA9IF9h
:::cnRpc3RhX2xpbXBpbyhpbmZvKQogICAgICAgIGFsYnVtID0gX2FsYnVtX2RlKGlu
:::Zm8pCiAgICAgICAgdGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0cmFjaycpIG9yIGlu
:::Zm8uZ2V0KCd0aXRsZScpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgZmVjaGEgPSBz
:::dHIoaW5mby5nZXQoJ3JlbGVhc2VfeWVhcicpIG9yICcnKQogICAgICAgIGlmIG5v
:::dCBmZWNoYToKICAgICAgICAgICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3VwbG9h
:::ZF9kYXRlJykgb3IgJycpCiAgICAgICAgICAgIGlmIGxlbihmZWNoYSkgPT0gOCBh
:::bmQgZmVjaGEuaXNkaWdpdCgpOgogICAgICAgICAgICAgICAgZmVjaGEgPSBmZWNo
:::YVs6NF0KICAgICAgICB1cmwgPSBzdHIoaW5mby5nZXQoJ3dlYnBhZ2VfdXJsJykg
:::b3IgJycpLnN0cmlwKCkKICAgICAgICBpZiBjYXJhdHVsYSBhbmQgbm90IF9lc19q
:::cGcoY2FyYXR1bGEpOgogICAgICAgICAgICBjYXJhdHVsYSA9IF9hX2pwZyhjYXJh
:::dHVsYSkKICAgICAgICBleHQgPSBwLnN1ZmZpeC5sb3dlcigpCiAgICAgICAgaWYg
:::ZXh0ID09ICcubTRhJzoKICAgICAgICAgICAgIyB2Mi4xNjogc2kgZWwgYXJjaGl2
:::byB5YSBsbGV2YSBsYSBjYWphIGZyZWUoSUQzKSBkZSB1bmEKICAgICAgICAgICAg
:::IyBldGlxdWV0YWRhIGFudGVyaW9yLCBzZSBxdWl0YSBwcmltZXJvIChyZXN0YXVy
:::YW5kbyBvZmZzZXRzKQogICAgICAgICAgICAjIHBhcmEgbm8gYWN1bXVsYXIgY2Fq
:::YXMgYWwgcmVldGlxdWV0YXIuCiAgICAgICAgICAgIF9xdWl0YXJfZnJlZV9pZDMo
:::cCkKICAgICAgICAgICAgIyB2Mi44OiBBTlRFUyBkZSBldGlxdWV0YXIsIG1vb3Yg
:::KHRpdHVsby9hcnRpc3RhL2FsYnVtL2NvdnIpCiAgICAgICAgICAgICMgYWwgcHJp
:::bmNpcGlvIGRlbCBhcmNoaXZvOyBtdXRhZ2VuIGNvbnNlcnZhIGVzZSBvcmRlbi4K
:::ICAgICAgICAgICAgaWYgX21vb3ZfYWxfcHJpbmNpcGlvKHApIGFuZCBsb2c6CiAg
:::ICAgICAgICAgICAgICBsb2coJ000QSByZW9yZGVuYWRvOiBldGlxdWV0YXMgYWwg
:::aW5pY2lvIChmYXN0c3RhcnQsICcKICAgICAgICAgICAgICAgICAgICAnY29tbyBp
:::VHVuZXMpJywgJ2dyaXMnKQogICAgICAgICAgICBmcm9tIG11dGFnZW4ubXA0IGlt
:::cG9ydCBNUDQsIE1QNENvdmVyCiAgICAgICAgICAgIG0gPSBNUDQoc3RyKHApKQog
:::ICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICBtWydceGE5bmFt
:::J10gPSBbdGl0dWxvXQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAg
:::ICAgICAgbVsnXHhhOUFSVCddID0gW2FydGlzdGFdCiAgICAgICAgICAgICAgICBt
:::WydhQVJUJ10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgaWYgYWxidW06CiAgICAg
:::ICAgICAgICAgICBtWydceGE5YWxiJ10gPSBbYWxidW1dCiAgICAgICAgICAgIGlm
:::IGZlY2hhOgogICAgICAgICAgICAgICAgbVsnXHhhOWRheSddID0gW2ZlY2hhXQog
:::ICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICBtWydceGE5Y210J10g
:::PSBbdXJsXQogICAgICAgICAgICAjIC0tIGNhcmF0dWxhOiBkZXNkZSB2Mi43IGxh
:::IGVzY3JpYmUgU0lFTVBSRSBlc3RlIHBhc2UgY29uCiAgICAgICAgICAgICMgICAg
:::bXV0YWdlbiAoRW1iZWRUaHVtYm5haWwgeWEgbm8gcGFydGljaXBhKS4gQXRvbW8K
:::ICAgICAgICAgICAgIyAgICBlc3RhbmRhciAnY292cicgKHNpbiBlbCBwcmVmaWpv
:::IChjKSk7IGVuIG11dGFnZW4KICAgICAgICAgICAgIyAgICBtb2Rlcm5vIGVzY3Jp
:::YmlyICdceGE5Y292cicgbGFuemEgVHlwZUVycm9yLgogICAgICAgICAgICB2aWVq
:::YXMgPSBtLmdldCgnY292cicpIG9yIG0uZ2V0KCdceGE5Y292cicpIG9yIFtdCiAg
:::ICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBOb25lCiAgICAgICAgICAgIGlmIG5v
:::dCB2aWVqYXM6CiAgICAgICAgICAgICAgICBpZiBjYXJhdHVsYToKICAgICAgICAg
:::ICAgICAgICAgICBtWydjb3ZyJ10gPSBbTVA0Q292ZXIoY2FyYXR1bGEsIE1QNENv
:::dmVyLkZPUk1BVF9KUEVHKV0KICAgICAgICAgICAgICAgICAgICBwb3J0YWRhX2Zp
:::bmFsID0gY2FyYXR1bGEKICAgICAgICAgICAgZWxpZiBhbGwoYy5pbWFnZWZvcm1h
:::dCAhPSBNUDRDb3Zlci5GT1JNQVRfSlBFRwogICAgICAgICAgICAgICAgICAgICBm
:::b3IgYyBpbiB2aWVqYXMpOgogICAgICAgICAgICAgICAgbnVldmEgPSBfYV9qcGco
:::Ynl0ZXModmllamFzWzBdKSkgb3IgY2FyYXR1bGEKICAgICAgICAgICAgICAgIGlm
:::IG51ZXZhOgogICAgICAgICAgICAgICAgICAgIG1bJ2NvdnInXSA9IFtNUDRDb3Zl
:::cihudWV2YSwgTVA0Q292ZXIuRk9STUFUX0pQRUcpXQogICAgICAgICAgICAgICAg
:::ICAgIG0ucG9wKCdceGE5Y292cicsIE5vbmUpCiAgICAgICAgICAgICAgICAgICAg
:::cG9ydGFkYV9maW5hbCA9IG51ZXZhCiAgICAgICAgICAgIGVsaWYgbS5nZXQoJ1x4
:::YTljb3ZyJyk6CiAgICAgICAgICAgICAgICBtWydjb3ZyJ10gPSB2aWVqYXMKICAg
:::ICAgICAgICAgICAgIG0ucG9wKCdceGE5Y292cicsIE5vbmUpCiAgICAgICAgICAg
:::ICAgICBwb3J0YWRhX2ZpbmFsID0gYnl0ZXModmllamFzWzBdKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgcG9ydGFkYV9maW5hbCA9IGJ5dGVzKHZp
:::ZWphc1swXSkKICAgICAgICAgICAgbS5zYXZlKCkKICAgICAgICAgICAgIyAtLSB2
:::Mi4xNjogZWwgU2hlbmp1IGlnbm9yYSBsb3MgYXRvbW9zIGlsc3QgZGVsIE00QSAo
:::cHJvYmFkbwogICAgICAgICAgICAjICAgIGVuIHYyLjcgY29uIGlsc3QgY29ycmVj
:::dG9zIHkgZW4gdjIuOCBjb24gZmFzdHN0YXJ0KSBwZXJvCiAgICAgICAgICAgICMg
:::ICAgbGVlIGVsIElEMyBkZSBsb3MgTVAzLiBTZSBndWFyZGFuIGxvcyBkYXRvcyBF
:::WEFDVE8gaWd1YWwKICAgICAgICAgICAgIyAgICBxdWUgZW4gZWwgTVAzOiBlbCBt
:::aXNtbyB0YWcgSUQzdjIuNCAoVVRGLTE2IGNvbiBCT00gKwogICAgICAgICAgICAj
:::ICAgIEFQSUMgSlBFRykgZGVudHJvIGRlIHVuYSBjYWphICdmcmVlJyBkZWxhbnRl
:::IGRlbCBhcmNoaXZvCiAgICAgICAgICAgICMgICAgKGZyZWUgLT4gZnR5cCAtPiBt
:::b292IC0+IG1kYXQpLCBjb24gbG9zIG9mZnNldHMKICAgICAgICAgICAgIyAgICBz
:::dGNvL2NvNjQgcmVhanVzdGFkb3MuIFVuIElEMyBjcnVkbyBhbnRlcyBkZSBmdHlw
:::IGRhYmEKICAgICAgICAgICAgIyAgICAiZXJyb3IiIGVuIGVsIGZpcm13YXJlOyBs
:::YSBjYWphICdmcmVlJyBlcyAxMDAlIGxlZ2FsIHkKICAgICAgICAgICAgIyAgICBj
:::dWFscXVpZXIgcGFyc2VyIGxhIHNhbHRhLiBTaSBsYSB2YWxpZGFjaW9uIGZhbGxh
:::LCBlbAogICAgICAgICAgICAjICAgIGFyY2hpdm8gcXVlZGEgc29sbyBjb24gbG9z
:::IGF0b21vcyBpbHN0OiBudW5jYSBzZSByb21wZS4KICAgICAgICAgICAgZHVyID0g
:::aW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAgYmxvcXVlID0gX2lkM19i
:::eXRlc19jb21vX21wMyh0aXR1bG8sIGFydGlzdGEsIGFsYnVtLCBmZWNoYSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBkdXIsIHVybCwg
:::cG9ydGFkYV9maW5hbCkKICAgICAgICAgICAgaWYgYmxvcXVlIGFuZCBfYW50ZXBv
:::bmVyX2lkM19tNGEocCwgYmxvcXVlKSBhbmQgbG9nOgogICAgICAgICAgICAgICAg
:::bG9nKCdFdGlxdWV0YXMgSUQzIChsYXMgbWlzbWFzIGRlbCBNUDMpIGHDsWFkaWRh
:::cyBhbCAnCiAgICAgICAgICAgICAgICAgICAgJ2luaWNpbyBkZWwgTTRBJywgJ2dy
:::aXMnKQogICAgICAgIGVsaWYgZXh0ID09ICcubXAzJzoKICAgICAgICAgICAgIyBG
:::b3JtYXRvIEVYQUNUTyBkZWwgTVAzIGRlIHJlZmVyZW5jaWEgKFNuYXB0dWJlLCBl
:::c2NyaXRvIHBvcgogICAgICAgICAgICAjIEZGbXBlZy9MYXZmKSBxdWUgZWwgcmVw
:::cm9kdWN0b3IgZGVsIHVzdWFyaW8gU0kgbXVlc3RyYToKICAgICAgICAgICAgIyAg
:::IElEM3YyLjQuMCArIFRJVDIvVFBFMS9UQUxCL0FQSUMgZW4gZW5jb2Rpbmc9MSAo
:::VVRGLTE2IGNvbgogICAgICAgICAgICAjICAgQk9NKSArIEFQSUMobWltZSAnaW1h
:::Z2UvanBnJywgdGlwbyAzID0gQ09WRVJfRlJPTlQsIGRlc2MKICAgICAgICAgICAg
:::IyAgICdhdHRhY2hlZCBwaWN0dXJlJywgSlBFRyByZWFsKS4gRWwgcGFzZSBhbnRl
:::cmlvciBlc2NyaWJpYQogICAgICAgICAgICAjICAgZW5jb2Rpbmc9MyAoVVRGLTgp
:::IGRlbnRybyBkZSB1biB0YWcgdjIuMzogZnVlcmEgZGUKICAgICAgICAgICAgIyAg
:::IGVzcGVjaWZpY2FjaW9uLCB5IGxvcyByZXByb2R1Y3RvcmVzIGJhcmF0b3MgZGVz
:::Y2FydGFiYW4KICAgICAgICAgICAgIyAgIGxhIGV0aXF1ZXRhIGVudGVyYSAobmkg
:::YXJ0aXN0YSwgbmkgYWxidW0sIG5pIHBvcnRhZGEpLgogICAgICAgICAgICBmcm9t
:::IG11dGFnZW4uaWQzIGltcG9ydCAoQVBJQywgQ09NTSwgSUQzLCBUQUxCLCBURFJD
:::LCBUSVQyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgVExF
:::TiwgVFBFMSwgVFBFMikKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::dGFncyA9IElEMyhzdHIocCkpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgICAgICB0YWdzID0gSUQzKCkKICAgICAgICAgICAgaWYgdGl0
:::dWxvOgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RJVDInLCBbVElUMihl
:::bmNvZGluZz0xLCB0ZXh0PVt0aXR1bG9dKV0pCiAgICAgICAgICAgIGlmIGFydGlz
:::dGE6CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVFBFMScsIFtUUEUxKGVu
:::Y29kaW5nPTEsIHRleHQ9W2FydGlzdGFdKV0pCiAgICAgICAgICAgICAgICB0YWdz
:::LnNldGFsbCgnVFBFMicsIFtUUEUyKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFd
:::KV0pCiAgICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAgICAgICAgdGFncy5z
:::ZXRhbGwoJ1RBTEInLCBbVEFMQihlbmNvZGluZz0xLCB0ZXh0PVthbGJ1bV0pXSkK
:::ICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICB0YWdzLnNldGFs
:::bCgnVERSQycsIFtURFJDKGVuY29kaW5nPTEsIHRleHQ9W2ZlY2hhXSldKQogICAg
:::ICAgICAgICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICBp
:::ZiBkdXI6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAg
:::dGFncy5zZXRhbGwoJ1RMRU4nLCBbVExFTihlbmNvZGluZz0wLCB0ZXh0PVsKICAg
:::ICAgICAgICAgICAgICAgICAgICAgc3RyKGludChmbG9hdChkdXIpICogMTAwMCkp
:::XSldKQogICAgICAgICAgICAgICAgZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJy
:::b3IpOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgaWYgdXJs
:::OgogICAgICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0NPTU0nLCBbQ09NTShlbmNv
:::ZGluZz0xLCBsYW5nPSdlbmcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBkZXNjPScnLCB0ZXh0PVt1cmxdKV0pCiAgICAgICAgICAg
:::ICMgUG9ydGFkYTogbWlzbWFzIGNvbnN0YW50ZXMgZGVsIGFyY2hpdm8gZGUgcmVm
:::ZXJlbmNpYS4KICAgICAgICAgICAgIyBCeXRlczogYGNhcmF0dWxhYCBvLCBzaSBF
:::bWJlZFRodW1ibmFpbCB5YSBpbmNydXN0byBhbGdvLAogICAgICAgICAgICAjIGxv
:::cyBkYXRvcyBkZWwgQVBJQyBleGlzdGVudGU7IHNpZW1wcmUgYWNhYmFtb3MgZW4g
:::SlBFRy4KICAgICAgICAgICAgZGF0b3MgPSBjYXJhdHVsYQogICAgICAgICAgICBp
:::ZiBub3QgZGF0b3M6CiAgICAgICAgICAgICAgICBhcGljcyA9IHRhZ3MuZ2V0YWxs
:::KCdBUElDJykKICAgICAgICAgICAgICAgIGlmIGFwaWNzOgogICAgICAgICAgICAg
:::ICAgICAgIGRhdG9zID0gYXBpY3NbMF0uZGF0YQogICAgICAgICAgICBpZiBkYXRv
:::cyBhbmQgbm90IF9lc19qcGcoZGF0b3MpOgogICAgICAgICAgICAgICAgZGF0b3Mg
:::PSBfYV9qcGcoZGF0b3MpCiAgICAgICAgICAgIGlmIGRhdG9zOgogICAgICAgICAg
:::ICAgICAgdGFncy5zZXRhbGwoJ0FQSUMnLCBbQVBJQyhlbmNvZGluZz0xLCBtaW1l
:::PSdpbWFnZS9qcGcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICB0eXBlPTMsIGRlc2M9J2F0dGFjaGVkIHBpY3R1cmUnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBkYXRhPWRhdG9zKV0p
:::CiAgICAgICAgICAgICMgdjIuNCArIFVURi0xNjogbGEgbWlzbWEgY29tYmluYWNp
:::b24gZGVsIGFyY2hpdm8gZGUKICAgICAgICAgICAgIyByZWZlcmVuY2lhIChJRDN2
:::Mi40LjAgZXNjcml0byBwb3IgTGF2ZjYwLjMuMTAwKS4KICAgICAgICAgICAgdGFn
:::cy5zYXZlKHN0cihwKSwgdjJfdmVyc2lvbj00KQogICAgICAgIGVsaWYgZXh0ID09
:::ICcud2F2JzoKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmlkMyBpbXBvcnQgKEFQ
:::SUMsIENPTU0sIFREUkMsIFRJVDIsIFRMRU4sIFRQRTEsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBUUEUyLCBUQUxCKQogICAgICAgICAgICBm
:::cm9tIG11dGFnZW4ud2F2ZSBpbXBvcnQgV0FWRQogICAgICAgICAgICB3ID0gV0FW
:::RShzdHIocCkpCiAgICAgICAgICAgIGlmIHcudGFncyBpcyBOb25lOgogICAgICAg
:::ICAgICAgICAgdy5hZGRfdGFncygpCiAgICAgICAgICAgICMgZW5jb2Rpbmc9MSAo
:::VVRGLTE2KSwgbWlzbWEgcmVnbGEgcXVlIGVuIE1QMzogbG9zCiAgICAgICAgICAg
:::ICMgcmVwcm9kdWN0b3JlcyBiYXJhdG9zIG5vIHBhcnNlYW4gZnJhbWVzIFVURi04
:::LgogICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICB3LnRhZ3Mu
:::c2V0YWxsKCdUSVQyJywgW1RJVDIoZW5jb2Rpbmc9MSwgdGV4dD1bdGl0dWxvXSld
:::KQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICAgICAgdy50YWdz
:::LnNldGFsbCgnVFBFMScsIFtUUEUxKGVuY29kaW5nPTEsIHRleHQ9W2FydGlzdGFd
:::KV0pCiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdUUEUyJywgW1RQRTIo
:::ZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgaWYgYWxi
:::dW06CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdUQUxCJywgW1RBTEIo
:::ZW5jb2Rpbmc9MSwgdGV4dD1bYWxidW1dKV0pCiAgICAgICAgICAgIGlmIGZlY2hh
:::OgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVERSQycsIFtURFJDKGVu
:::Y29kaW5nPTEsIHRleHQ9W2ZlY2hhXSldKQogICAgICAgICAgICBkdXIgPSBpbmZv
:::LmdldCgnZHVyYXRpb24nKQogICAgICAgICAgICBpZiBkdXI6CiAgICAgICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnVExF
:::TicsIFtUTEVOKGVuY29kaW5nPTAsIHRleHQ9WwogICAgICAgICAgICAgICAgICAg
:::ICAgICBzdHIoaW50KGZsb2F0KGR1cikgKiAxMDAwKSldKV0pCiAgICAgICAgICAg
:::ICAgICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAg
:::ICAgICAgICAgcGFzcwogICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAg
:::ICB3LnRhZ3Muc2V0YWxsKCdDT01NJywgW0NPTU0oZW5jb2Rpbmc9MSwgbGFuZz0n
:::ZW5nJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBkZXNjPScnLCB0ZXh0PVt1cmxdKV0pCiAgICAgICAgICAgICMgdjIuNzogY2Fy
:::YXR1bGEgZW4gZWwgSUQzIGRlbCBXQVYgKG1pc21hcyBjb25zdGFudGVzIHF1ZQog
:::ICAgICAgICAgICAjIGVsIE1QMyBkZSByZWZlcmVuY2lhKSwgcGFyYSBsb3MgcmVw
:::cm9kdWN0b3JlcyBxdWUgbGVlbgogICAgICAgICAgICAjIGVsIGNodW5rICdpZDMg
:::JyBkZW50cm8gZGVsIFJJRkYuCiAgICAgICAgICAgIGRhdG9zID0gY2FyYXR1bGEK
:::ICAgICAgICAgICAgaWYgbm90IGRhdG9zOgogICAgICAgICAgICAgICAgYXBpY3Mg
:::PSB3LnRhZ3MuZ2V0YWxsKCdBUElDJykKICAgICAgICAgICAgICAgIGlmIGFwaWNz
:::OgogICAgICAgICAgICAgICAgICAgIGRhdG9zID0gYXBpY3NbMF0uZGF0YQogICAg
:::ICAgICAgICBpZiBkYXRvcyBhbmQgbm90IF9lc19qcGcoZGF0b3MpOgogICAgICAg
:::ICAgICAgICAgZGF0b3MgPSBfYV9qcGcoZGF0b3MpCiAgICAgICAgICAgIGlmIGRh
:::dG9zOgogICAgICAgICAgICAgICAgdy50YWdzLnNldGFsbCgnQVBJQycsIFtBUElD
:::KGVuY29kaW5nPTEsIG1pbWU9J2ltYWdlL2pwZycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgdHlwZT0zLCBkZXNjPSdhdHRhY2hl
:::ZCBwaWN0dXJlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBkYXRhPWRhdG9zKV0pCiAgICAgICAgICAgIHcuc2F2ZSgpCiAgICAg
:::ICAgZWxpZiBleHQgPT0gJy5mbGFjJzoKICAgICAgICAgICAgZnJvbSBtdXRhZ2Vu
:::LmZsYWMgaW1wb3J0IEZMQUMsIFBpY3R1cmUKICAgICAgICAgICAgZiA9IEZMQUMo
:::c3RyKHApKQogICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICBm
:::Wyd0aXRsZSddID0gW3RpdHVsb10KICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAg
:::ICAgICAgICAgICAgIGZbJ2FydGlzdCddID0gW2FydGlzdGFdCiAgICAgICAgICAg
:::ICAgICBmWydhbGJ1bWFydGlzdCddID0gW2FydGlzdGFdCiAgICAgICAgICAgIGlm
:::IGFsYnVtOgogICAgICAgICAgICAgICAgZlsnYWxidW0nXSA9IFthbGJ1bV0KICAg
:::ICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICBmWydkYXRlJ10gPSBb
:::ZmVjaGFdCiAgICAgICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIGZbJ2Nv
:::bW1lbnQnXSA9IFt1cmxdCiAgICAgICAgICAgIGlmIG5vdCBmLnBpY3R1cmVzOgog
:::ICAgICAgICAgICAgICAgaWYgY2FyYXR1bGE6CiAgICAgICAgICAgICAgICAgICAg
:::cGljID0gUGljdHVyZSgpCiAgICAgICAgICAgICAgICAgICAgcGljLm1pbWUsIHBp
:::Yy50eXBlLCBwaWMuZGVzYyA9ICdpbWFnZS9qcGVnJywgMywgJ0NvdmVyJwogICAg
:::ICAgICAgICAgICAgICAgIHBpYy5kYXRhID0gY2FyYXR1bGEKICAgICAgICAgICAg
:::ICAgICAgICBmLmFkZF9waWN0dXJlKHBpYykKICAgICAgICAgICAgZWxpZiBhbGwo
:::cGkubWltZSAhPSAnaW1hZ2UvanBlZycgZm9yIHBpIGluIGYucGljdHVyZXMpOgog
:::ICAgICAgICAgICAgICAgbnVldmEgPSBfYV9qcGcoZi5waWN0dXJlc1swXS5kYXRh
:::KSBvciBjYXJhdHVsYQogICAgICAgICAgICAgICAgaWYgbnVldmE6CiAgICAgICAg
:::ICAgICAgICAgICAgZm9yIHZpZWphIGluIGxpc3QoZi5waWN0dXJlcyk6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGYucmVtb3ZlX3BpY3R1cmUodmllamEpCiAgICAg
:::ICAgICAgICAgICAgICAgcGljID0gUGljdHVyZSgpCiAgICAgICAgICAgICAgICAg
:::ICAgcGljLm1pbWUsIHBpYy50eXBlLCBwaWMuZGVzYyA9ICdpbWFnZS9qcGVnJywg
:::MywgJ0NvdmVyJwogICAgICAgICAgICAgICAgICAgIHBpYy5kYXRhID0gbnVldmEK
:::ICAgICAgICAgICAgICAgICAgICBmLmFkZF9waWN0dXJlKHBpYykKICAgICAgICAg
:::ICAgZi5zYXZlKCkKICAgICAgICBlbGlmIGV4dCA9PSAnLndtYSc6CiAgICAgICAg
:::ICAgIGZyb20gbXV0YWdlbi5hc2YgaW1wb3J0IEFTRiwgQVNGQnl0ZUFycmF5QXR0
:::cmlidXRlCiAgICAgICAgICAgIGEgPSBBU0Yoc3RyKHApKQogICAgICAgICAgICBp
:::ZiB0aXR1bG86CiAgICAgICAgICAgICAgICBhWydUaXRsZSddID0gW3RpdHVsb10K
:::ICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAgIGFbJ0F1dGhv
:::ciddID0gW2FydGlzdGFdCiAgICAgICAgICAgICAgICBhWydXTS9BbGJ1bUFydGlz
:::dCddID0gW2FydGlzdGFdCiAgICAgICAgICAgIGlmIGFsYnVtOgogICAgICAgICAg
:::ICAgICAgYVsnV00vQWxidW1UaXRsZSddID0gW2FsYnVtXQogICAgICAgICAgICBp
:::ZiBmZWNoYToKICAgICAgICAgICAgICAgIGFbJ1dNL1llYXInXSA9IFtmZWNoYV0K
:::ICAgICAgICAgICAgaWYgdXJsOgogICAgICAgICAgICAgICAgYVsnRGVzY3JpcHRp
:::b24nXSA9IFt1cmxdCiAgICAgICAgICAgICAgICBhWydXTS9BdXRob3JVUkwnXSA9
:::IFt1cmxdCiAgICAgICAgICAgIGlmIGNhcmF0dWxhOgogICAgICAgICAgICAgICAg
:::YVsnV00vUGljdHVyZSddID0gW0FTRkJ5dGVBcnJheUF0dHJpYnV0ZSgKICAgICAg
:::ICAgICAgICAgICAgICBfd21fcGljdHVyZShjYXJhdHVsYSwgdGl0dWxvIG9yICdD
:::b3ZlcicpKV0KICAgICAgICAgICAgYS5zYXZlKCkKICAgICAgICBlbHNlOgogICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICBpZiBsb2c6CiAgICAgICAgICAgIGV4dHJh
:::ID0gJyDCtyBjYXLDoXR1bGEgSlBFRycgaWYgY2FyYXR1bGEgZWxzZSAnJwogICAg
:::ICAgICAgICBsb2coJ0V0aXF1ZXRhcyBlc2NyaXRhczogYXJ0aXN0YSDCqyVzwrsg
:::wrcgw6FsYnVtIMKrJXPCuyVzJwogICAgICAgICAgICAgICAgJSAoYXJ0aXN0YSBv
:::ciAn4oCUJywgYWxidW0gb3IgJ+KAlCcsIGV4dHJhKSwgJ2dyaXMnKQogICAgZXhj
:::ZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICMgbGFzIGV0aXF1ZXRhcyBubyBz
:::b24gY3JpdGljYXM6IG51bmNhIGRlYmVuIHJvbXBlciBsYSBkZXNjYXJnYQogICAg
:::ICAgIGlmIGxvZzoKICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRpZXJvbiBlc2Ny
:::aWJpciB0b2RhcyBsYXMgZXRpcXVldGFzOiAlcycgJSBlLAogICAgICAgICAgICAg
:::ICAgJ2F2aXNvJykKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLSBtZXRhZGF0b3Mgdmllam9zICh2Mi4zMSkKIyBFeHRl
:::bnNpb25lcyBxdWUgZWwgY29tcGxldGFkb3IgZGUgbWV0YWRhdG9zIHJldmlzYSBl
:::biBsYSBjYXJwZXRhIGRlCiMgZGVzY2FyZ2FzIChsYXMgcXVlIHByb2R1Y2UgZWwg
:::cHJvZ3JhbWEgbWFzIGxhcyBjb211bmVzIGRlIG90cm9zCiMgcHJvZ3JhbWFzOyBB
:::Vkkgc2UgcXVlZGEgZnVlcmEgcG9ycXVlIGVzIHZpZGVvLCBubyBjYW5jaW9uKS4K
:::RVhUU19FVElRVUVUQUJMRVMgPSAoJy5tNGEnLCAnLm1wMycsICcuZmxhYycsICcu
:::d2F2JywgJy53bWEnLAogICAgICAgICAgICAgICAgICAgICAnLm9wdXMnLCAnLm9n
:::ZycpCgoKZGVmIF90YWdzX2RlX2FyY2hpdm8oYXJjaGl2byk6CiAgICAiIiJMZWUg
:::bGFzIGV0aXF1ZXRhcyBZQSBlc2NyaXRhcyBlbiB1biBhcmNoaXZvIGRlIGF1ZGlv
:::IChtdXRhZ2VuLAogICAgZWwgbWlzbW8gbW90b3IgcXVlIHVzYXIgbGFzIGRlc2Nh
:::cmdhcykuIERldnVlbHZlIHVuIGRpY3QgY29uCiAgICAnJyBlbiBjYWRhIGNhbXBv
:::IHF1ZSBubyB0cmFpZ2E6IHRpdHVsbywgYXJ0aXN0YSwgYWxidW0sIHVybC4KICAg
:::IFNpcnZlIHBhcmEgc2FiZXIgUVVFIGxlIGZhbHRhIGEgY2FkYSBjYW5jaW9uIGFu
:::dGVzIGRlIGV0aXF1ZXRhcmxhLAogICAgcGFyYSBubyBwaXNhciBsbyBxdWUgeWEg
:::ZXN0YSBiaWVuLiIiIgogICAgcCA9IFBhdGgoYXJjaGl2bykKICAgIGV4dCA9IHAu
:::c3VmZml4Lmxvd2VyKCkKICAgIG91dCA9IHsndGl0dWxvJzogJycsICdhcnRpc3Rh
:::JzogJycsICdhbGJ1bSc6ICcnLCAndXJsJzogJyd9CgogICAgZGVmIF91bm8odik6
:::CiAgICAgICAgdHJ5OgogICAgICAgICAgICByZXR1cm4gc3RyKCh2IG9yIFsnJ10p
:::WzBdIG9yICcnKS5zdHJpcCgpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAg
:::ICAgICAgICAgcmV0dXJuICcnCgogICAgZGVmIF9lc191cmwocyk6CiAgICAgICAg
:::cmV0dXJuIGJvb2wocykgYW5kIHMubG93ZXIoKS5zdGFydHN3aXRoKCdodHRwJykK
:::CiAgICB0cnk6CiAgICAgICAgaWYgZXh0ID09ICcubTRhJzoKICAgICAgICAgICAg
:::ZnJvbSBtdXRhZ2VuLm1wNCBpbXBvcnQgTVA0CiAgICAgICAgICAgIHQgPSBNUDQo
:::c3RyKHApKS50YWdzIG9yIHt9CiAgICAgICAgICAgIG91dFsndGl0dWxvJ10gPSBf
:::dW5vKHQuZ2V0KCdceGE5bmFtJykpCiAgICAgICAgICAgIG91dFsnYXJ0aXN0YSdd
:::ID0gX3Vubyh0LmdldCgnXHhhOUFSVCcpKQogICAgICAgICAgICBvdXRbJ2FsYnVt
:::J10gPSBfdW5vKHQuZ2V0KCdceGE5YWxiJykpCiAgICAgICAgICAgIHUgPSBfdW5v
:::KHQuZ2V0KCdceGE5Y210JykpCiAgICAgICAgICAgIGlmIF9lc191cmwodSk6CiAg
:::ICAgICAgICAgICAgICBvdXRbJ3VybCddID0gdQogICAgICAgIGVsaWYgZXh0IGlu
:::ICgnLm1wMycsICcud2F2Jyk6CiAgICAgICAgICAgIGlmIGV4dCA9PSAnLm1wMyc6
:::CiAgICAgICAgICAgICAgICBmcm9tIG11dGFnZW4uaWQzIGltcG9ydCBJRDMKICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB0ID0gSUQzKHN0
:::cihwKSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgICAgICAgICAgdCA9IE5vbmUKICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgIGZyb20gbXV0YWdlbi53YXZlIGltcG9ydCBXQVZFCiAgICAgICAgICAg
:::ICAgICB0ID0gV0FWRShzdHIocCkpLnRhZ3MKICAgICAgICAgICAgaWYgdCBpcyBu
:::b3QgTm9uZToKICAgICAgICAgICAgICAgIGZvciBjbGF2ZSwgbWFyY28gaW4gKCgn
:::dGl0dWxvJywgJ1RJVDInKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICgnYXJ0aXN0YScsICdUUEUxJyksCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAoJ2FsYnVtJywgJ1RBTEInKSk6CiAgICAgICAgICAg
:::ICAgICAgICAgZnIgPSB0LmdldGFsbChtYXJjbykKICAgICAgICAgICAgICAgICAg
:::ICBpZiBmcjoKICAgICAgICAgICAgICAgICAgICAgICAgb3V0W2NsYXZlXSA9IF91
:::bm8oZnJbMF0udGV4dCkKICAgICAgICAgICAgICAgIGNzID0gdC5nZXRhbGwoJ0NP
:::TU0nKQogICAgICAgICAgICAgICAgaWYgY3M6CiAgICAgICAgICAgICAgICAgICAg
:::dSA9IF91bm8oY3NbMF0udGV4dCkKICAgICAgICAgICAgICAgICAgICBpZiBfZXNf
:::dXJsKHUpOgogICAgICAgICAgICAgICAgICAgICAgICBvdXRbJ3VybCddID0gdQog
:::ICAgICAgIGVsaWYgZXh0ID09ICcuZmxhYyc6CiAgICAgICAgICAgIGZyb20gbXV0
:::YWdlbi5mbGFjIGltcG9ydCBGTEFDCiAgICAgICAgICAgIHQgPSBGTEFDKHN0cihw
:::KSkudGFncyBvciB7fQogICAgICAgICAgICBvdXRbJ3RpdHVsbyddID0gX3Vubyh0
:::LmdldCgndGl0bGUnKSkKICAgICAgICAgICAgb3V0WydhcnRpc3RhJ10gPSBfdW5v
:::KHQuZ2V0KCdhcnRpc3QnKSkKICAgICAgICAgICAgb3V0WydhbGJ1bSddID0gX3Vu
:::byh0LmdldCgnYWxidW0nKSkKICAgICAgICAgICAgdSA9IF91bm8odC5nZXQoJ2Nv
:::bW1lbnQnKSkKICAgICAgICAgICAgaWYgX2VzX3VybCh1KToKICAgICAgICAgICAg
:::ICAgIG91dFsndXJsJ10gPSB1CiAgICAgICAgZWxpZiBleHQgPT0gJy53bWEnOgog
:::ICAgICAgICAgICBmcm9tIG11dGFnZW4uYXNmIGltcG9ydCBBU0YKICAgICAgICAg
:::ICAgdCA9IEFTRihzdHIocCkpCiAgICAgICAgICAgIG91dFsndGl0dWxvJ10gPSBf
:::dW5vKHQuZ2V0KCdUaXRsZScpKQogICAgICAgICAgICBvdXRbJ2FydGlzdGEnXSA9
:::IF91bm8odC5nZXQoJ0F1dGhvcicpKQogICAgICAgICAgICBvdXRbJ2FsYnVtJ10g
:::PSBfdW5vKHQuZ2V0KCdXTS9BbGJ1bVRpdGxlJykpCiAgICAgICAgICAgIHUgPSBf
:::dW5vKHQuZ2V0KCdEZXNjcmlwdGlvbicpKQogICAgICAgICAgICBpZiBfZXNfdXJs
:::KHUpOgogICAgICAgICAgICAgICAgb3V0Wyd1cmwnXSA9IHUKICAgICAgICBlbGlm
:::IGV4dCBpbiAoJy5vcHVzJywgJy5vZ2cnKToKICAgICAgICAgICAgZnJvbSBtdXRh
:::Z2VuLm9nZ29wdXMgaW1wb3J0IE9nZ09wdXMKICAgICAgICAgICAgZnJvbSBtdXRh
:::Z2VuLm9nZ3ZvcmJpcyBpbXBvcnQgT2dnVm9yYmlzCiAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgIHQgPSBPZ2dPcHVzKHN0cihwKSkudGFncwogICAgICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgdCA9IE9nZ1Zv
:::cmJpcyhzdHIocCkpLnRhZ3MKICAgICAgICAgICAgdCA9IHQgb3Ige30KICAgICAg
:::ICAgICAgb3V0Wyd0aXR1bG8nXSA9IF91bm8odC5nZXQoJ3RpdGxlJykpCiAgICAg
:::ICAgICAgIG91dFsnYXJ0aXN0YSddID0gX3Vubyh0LmdldCgnYXJ0aXN0JykpCiAg
:::ICAgICAgICAgIG91dFsnYWxidW0nXSA9IF91bm8odC5nZXQoJ2FsYnVtJykpCiAg
:::ICAgICAgICAgIHUgPSBfdW5vKHQuZ2V0KCdjb21tZW50JykpCiAgICAgICAgICAg
:::IGlmIF9lc191cmwodSk6CiAgICAgICAgICAgICAgICBvdXRbJ3VybCddID0gdQog
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICByZXR1cm4gb3V0
:::CgoKZGVmIF9idXNjYXJfdW5hX2VuX3l0bShxKToKICAgICIiIkxhIE1JU01BIGJ1
:::c3F1ZWRhIGRlIGxhIHYyLjMwIChsYSBFWEFDVEEgZGUgbGEgdjIuMjc6IHZpYSB3
:::ZWIgZGUKICAgIFlvdVR1YmUgTXVzaWMgY29uIGVsIGZpbHRybyBvZmljaWFsIGRl
:::IENBTkNJT05FUywgcmVzcGFsZG8geXRzZWFyY2gKICAgIHNpIE11c2ljIG5vIHJl
:::c3BvbmRlKSBwZXJvIHBhcmEgVU5BIGNvbnN1bHRhIHkgZGV2b2x2aWVuZG8gc29s
:::byBlbAogICAgUFJJTUVSIHJlc3VsdGFkbywgcGFyYSBlbCBjb21wbGV0YWRvciBk
:::ZSBtZXRhZGF0b3MuIERldnVlbHZlIGVsCiAgICBkaWN0IHVybC9pZC90aXR1bG8v
:::Y2FuYWwvZHVyIGRlbCBwcmltZXIgcmVzdWx0YWRvIG8gTm9uZS4iIiIKICAgIGlm
:::IFlUX0RMUCBpcyBOb25lOgogICAgICAgIHJldHVybiBOb25lCiAgICBvID0geydx
:::dWlldCc6IFRydWUsICdub193YXJuaW5ncyc6IFRydWUsICdleHRyYWN0X2ZsYXQn
:::OiBUcnVlLAogICAgICAgICAnc29ja2V0X3RpbWVvdXQnOiAzMCwgJ2xvZ2dlcic6
:::IFJFR0lTVFJPLCAnc2tpcF9kb3dubG9hZCc6IFRydWV9CiAgICBfYW50aV9ib3Qo
:::bykKICAgIGl0ZW1zID0gW10KICAgIHRyeToKICAgICAgICB1cmxfbSA9ICgnaHR0
:::cHM6Ly9tdXNpYy55b3V0dWJlLmNvbS9zZWFyY2g/cT0nCiAgICAgICAgICAgICAg
:::ICAgKyBxdW90ZV9wbHVzKHEpICsgJyZzcD0nICsgU1BfQ0FOQ0lPTkVTX1lUTSkK
:::ICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAg
:::ICAgICBpbmZvID0geWRsLmV4dHJhY3RfaW5mbyh1cmxfbSwgZG93bmxvYWQ9RmFs
:::c2UpCiAgICAgICAgaXRlbXMgPSBfaXRlbXNfZGVfYnVzcXVlZGEoaW5mbykKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgaXRlbXMgPSBbXQogICAgaWYgbm90
:::IGl0ZW1zOgogICAgICAgIHRyeToKICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91
:::dHViZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0
:::cmFjdF9pbmZvKCd5dHNlYXJjaDEyOicgKyBxLCBkb3dubG9hZD1GYWxzZSkKICAg
:::ICAgICAgICAgaXRlbXMgPSBfaXRlbXNfZGVfYnVzcXVlZGEoaW5mbykKICAgICAg
:::ICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBpdGVtcyA9IFtdCiAgICBp
:::ZiBpdGVtczoKICAgICAgICAjIGVsIGNhbmFsIGRlIGxhIGJ1c3F1ZWRhIHBsYW5h
:::IGRlIE11c2ljIHZpZW5lIHZhY2lvOiBzZQogICAgICAgICMgY29tcGxldGEgY29u
:::IGVsIG9lbWJlZCBwdWJsaWNvIChlbCBtaXNtbyBkZWwgYnVzY2Fkb3IpCiAgICAg
:::ICAgaWYgbm90IGl0ZW1zWzBdWydjYW5hbCddOgogICAgICAgICAgICBfY29tcGxl
:::dGFyX2NhbmFsZXMoaXRlbXNbOjFdKQogICAgICAgIHJldHVybiBpdGVtc1swXQog
:::ICAgcmV0dXJuIE5vbmUKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZGVzY2FyZ2FzCmRl
:::ZiBkZXNjYXJnYXJfYXVkaW8odXJsLCBub21icmVfZm10LCBjYWxpZGFkLCBkZXN0
:::aW5vLCBlbWJlYmVyLCBjb2xhKToKICAgICIiIkFBQyAoLm00YSkgLyBNUDMgLyBG
:::TEFDIC8gV0FWIHbDrWEgcG9zdHByb2Nlc2Fkb3JlcyBkZSB5dC1kbHAuCiAgICAK
:::ICAgIHYyLjE3OiBTZWxlY2Npw7NuIGVzdHJpY3RhIGRlIGNhbGlkYWQuIFNlIGlu
:::dGVudGEgZGVzY2FyZ2FyIGNvbiBlbCBiaXRyYXRlCiAgICBleGFjdG8gcGVkaWRv
:::IChiZXN0YXVkaW9bYWJyPj1YXSksIGNvbiBmYWxsYmFjayBwcm9ncmVzaXZvIHNp
:::IG5vIGVzdMOhCiAgICBkaXNwb25pYmxlLCB5IHZlcmlmaWNhY2nDs24gZmluYWwg
:::Y29uIGZmcHJvYmUgcGFyYSBnYXJhbnRpemFyIGxhIGNhbGlkYWQuCiAgICB2Mi4z
:::MjogZWwgZmFsbGJhY2sgRklOQUwgKGJlc3RhdWRpby9iZXN0LCBpbnRlbnRvIDQp
:::IHZ1ZWx2ZSBhIHNlcgogICAgYWxjYW56YWJsZSDigJQgY29uIDMgaW50ZW50b3Ms
:::IE1QMyAxOTJrLzI1NmsvMzIwayBtb3LDrWEgc2llbXByZSBwb3JxdWUKICAgIFlv
:::dVR1YmUgY2FzaSBudW5jYSB0aWVuZSBmdWVudGVzIGRlIGVzZSBiaXRyYXRlOyBl
:::biBlbCDDumx0aW1vIGludGVudG8sCiAgICBhZGVtw6FzLCBlbCBhcmNoaXZvIE5V
:::TkNBIHNlIGJvcnJhIChtZWpvciBjb25zZXJ2YXIgcXVlIHBlcmRlciBsYQogICAg
:::Y2FuY2nDs247IGVsIHZlcmVkaWN0byBkZSBjYWxpZGFkIGRlIHNpZW1wcmUgaW5m
:::b3JtYSBlbiBlbCByZWdpc3RybykuCiAgICAKICAgIHl0LWRscCBTT0xPIGJhamEs
:::IGNvbnZpZXJ0ZSB5IGVzY3JpYmUgbG9zIG1ldGFkYXRvcyBkZSB0ZXh0bwogICAg
:::KEZGbXBlZ01ldGFkYXRhKS4gTGEgY2Fyw6F0dWxhIE5PIGxhIGluY3J1c3RhIEVt
:::YmVkVGh1bWJuYWlsOiBkZXNkZQogICAgdjIuNyBsYSBlc2NyaWJlIGFwbGljYXJf
:::dGFncyBjb24gbXV0YWdlbiAoY292ciBlbiBtNGEsIEFQSUMgZW4KICAgIG1wMy93
:::YXYsIFBpY3R1cmUgZW4gZmxhYyksIHNpZW1wcmUgZW4gSlBFRyB5IGNvbiBsYSBl
:::c3RydWN0dXJhCiAgICBleGFjdGEgcXVlIGxlZW4gbG9zIHJlcHJvZHVjdG9yZXMu
:::IEFzw60gZWwgcmVzdWx0YWRvIG5vIGRlcGVuZGUgZGUKICAgIGxvcyBtw6l0b2Rv
:::cyBpbnRlcm5vcyBkZSBFbWJlZFRodW1ibmFpbCwgcXVlIGNhbWJpYW4gZW50cmUK
:::ICAgIHZlcnNpb25lcyBkZSB5dC1kbHAgKGFudGVzIGNvbnZlcnTDrWEgbGEgcG9y
:::dGFkYSBhIFBORywgeSBzdQogICAgbcOpdG9kbyBmZm1wZWcgYWRqdW50YSBsYSBp
:::bWFnZW4gY29tbyBzdHJlYW0gZGUgdsOtZGVvKS4iIiIKICAgIGRlZiBsb2cobSwg
:::dD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAg
:::Zm10ID0gRk9STUFUT1Nbbm9tYnJlX2ZtdF0KICAgIGNhcnBldGEgPSBkZXN0aW5v
:::ICAgICAgICAgICMgdjIuMzogc2luIHN1YmNhcnBldGFzIHBvciBmb3JtYXRvCiAg
:::ICBjYXJwZXRhLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAg
:::IGNvZGVjID0gZm10WydleHQnXQogICAgY29uX3BvcnRhZGEgPSBlbWJlYmVyIGFu
:::ZCBub21icmVfZm10IGluICgnQUFDJywgJ01QMycsICdGTEFDJywgJ1dBVicpCiAg
:::ICBjb25fdGFncyA9IGVtYmViZXIKICAgIAogICAgIyBQYXJzZWFyIGNhbGlkYWQg
:::KGVqOiAiMTI4ayIgLT4gMTI4KQogICAgY2FsaWRhZF9rYnBzID0gaW50KHJlLnN1
:::YihyJ1teMC05XScsICcnLCBzdHIoY2FsaWRhZCkpKSBpZiBjYWxpZGFkIGFuZCBj
:::YWxpZGFkICE9ICcwJyBlbHNlIDAKICAgIAogICAgIyBQYXJhIGZvcm1hdG9zIHNp
:::biBww6lyZGlkYSwgdXNhciBzZWxlY3RvciBzaW1wbGUKICAgIGlmIG5vbWJyZV9m
:::bXQgaW4gKCdGTEFDJywgJ1dBVicpIG9yIGNhbGlkYWRfa2JwcyA9PSAwOgogICAg
:::ICAgICMgU2luIHDDqXJkaWRhOiBzZWxlY3RvciBzaW1wbGUsIG5vIGhheSByZWlu
:::dGVudG9zIGRlIGNhbGlkYWQKICAgICAgICBtYXhfaW50ZW50b3MgPSAxCiAgICBl
:::bHNlOgogICAgICAgICMgdjIuMzI6IDQgaW50ZW50b3MgcGFyYSBxdWUgZWwgcmVz
:::cGFsZG8gZmluYWwgJ2Jlc3RhdWRpby9iZXN0JwogICAgICAgICMgKGludGVudG8g
:::MysgZGUgX3NlbGVjdG9yX2Zvcm1hdG9fZXN0cmljdG8pIHNlYSBBTENBTlpBQkxF
:::LgogICAgICAgICMgQ29uIDMsIGVuIE1QMyAxOTJrLzI1NmsvMzIwayBUT0RPUyBs
:::b3Mgc2VsZWN0b3JlcyBleGlnaWFuCiAgICAgICAgIyBmdWVudGVzIHF1ZSBZb3VU
:::dWJlIGNhc2kgbnVuY2EgdGllbmUgKHN1IG1lam9yIGF1ZGlvIGFuZGEgcG9yCiAg
:::ICAgICAgIyB+MTYwIGticHMpOiBuaW5ndW5vIGNhc2FiYSwgbGEgZGVzY2FyZ2Eg
:::bW9yaWEgY29uIFJ1bnRpbWVFcnJvcgogICAgICAgICMgeSBsYSBjYW5jaW9uIE5V
:::TkNBIHNlIGJhamFiYS4gQWhvcmEsIHRyYXMgbG9zIDMgaW50ZW50b3MKICAgICAg
:::ICAjIGVzdHJpY3RvcywgZWwgNMK6IGJhamEgbG8gbWVqb3IgZGlzcG9uaWJsZSB5
:::IEZGbXBlZyBsbyBkZWphCiAgICAgICAgIyBjb252ZXJ0aWRhIGEgbGEgY2FsaWRh
:::ZCBwZWRpZGEgaWd1YWwgcXVlIHNpZW1wcmUuCiAgICAgICAgbWF4X2ludGVudG9z
:::ID0gNAogICAgCiAgICBwcHMgPSBbXQogICAgaWYgY29uX3BvcnRhZGE6CiAgICAg
:::ICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdUaHVtYm5haWxzQ29udmVydG9y
:::JywgJ2Zvcm1hdCc6ICdqcGcnLAogICAgICAgICAgICAgICAgICAgICd3aGVuJzog
:::J2JlZm9yZV9kbCd9KQogICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdFeHRy
:::YWN0QXVkaW8nLCAncHJlZmVycmVkY29kZWMnOiBjb2RlYywKICAgICAgICAgICAg
:::ICAgICdwcmVmZXJyZWRxdWFsaXR5JzogY2FsaWRhZCBvciAnMCd9KQogICAgaWYg
:::Y29uX3RhZ3M6CiAgICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdGRm1wZWdNZXRh
:::ZGF0YScsICdhZGRfbWV0YWRhdGEnOiBUcnVlfSkKICAgICMgdjIuNzogU0lOIEVt
:::YmVkVGh1bWJuYWlsLiBMYSBtaW5pYXR1cmEgKGRlamFkYSBlbiAuanBnIGp1bnRv
:::IGFsCiAgICAjIGFyY2hpdm8gcG9yIHdyaXRldGh1bWJuYWlsICsgQ29udmVydG9y
:::KSBsYSBpbmNydXN0YSBhcGxpY2FyX3RhZ3MKICAgICMgY29uIG11dGFnZW46IGVz
:::dHJ1Y3R1cmEgZ2FyYW50aXphZGEgZW4gdG9kb3MgbG9zIGZvcm1hdG9zIHkgc2lu
:::CiAgICAjIGRlcGVuZGVyIGRlIGxvcyBtw6l0b2RvcyBpbnRlcm5vcyBkZSB5dC1k
:::bHAuCiAgICAKICAgICMgSW50ZW50YXIgZGVzY2FyZ2EgY29uIHNlbGVjY2nDs24g
:::ZXN0cmljdGEKICAgIGZvciBpbnRlbnRvIGluIHJhbmdlKG1heF9pbnRlbnRvcyk6
:::CiAgICAgICAgIyBTZWxlY3RvciBwcm9ncmVzaXZvIHNlZ8O6biBlbCBpbnRlbnRv
:::IChzb2xvIHBhcmEgZm9ybWF0b3MgY29uIGJpdHJhdGUpCiAgICAgICAgaWYgbm9t
:::YnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FWJykgb3IgY2FsaWRhZF9rYnBzID09IDA6
:::CiAgICAgICAgICAgIHNlbGVjdG9yID0gJ2Jlc3RhdWRpby9iZXN0JwogICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgIHNlbGVjdG9yID0gX3NlbGVjdG9yX2Zvcm1hdG9f
:::ZXN0cmljdG8obm9tYnJlX2ZtdCwgY2FsaWRhZF9rYnBzLCBlc193bWE9RmFsc2Us
:::IGludGVudG89aW50ZW50bykKICAgICAgICAKICAgICAgICBvID0gb3B0c19iYXNl
:::KGNhcnBldGEsIGNvbGEpCiAgICAgICAgb1snZm9ybWF0J10gPSBzZWxlY3Rvcgog
:::ICAgICAgIG9bJ3Bvc3Rwcm9jZXNzb3JzJ10gPSBwcHMKICAgICAgICBvWyd3cml0
:::ZXRodW1ibmFpbCddID0gY29uX3BvcnRhZGEKICAgICAgICAKICAgICAgICBpZiBp
:::bnRlbnRvID4gMDoKICAgICAgICAgICAgbG9nKGYn4oa7IFJlaW50ZW50YW5kbyBk
:::ZXNjYXJnYSAoaW50ZW50byB7aW50ZW50byArIDF9L3ttYXhfaW50ZW50b3N9KS4u
:::LicsICdhdmlzbycpCiAgICAgICAgdHJ5OgogICAgICAgICAgICB3aXRoIFlUX0RM
:::UC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgaW5mbyA9IHlk
:::bC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1UcnVlKQogICAgICAgICAgICBh
:::cmNoaXZvID0gYXJjaGl2b19maW5hbChpbmZvLCBjYXJwZXRhLCBjb2RlYykKICAg
:::ICAgICAgICAgY2FyYXR1bGEgPSBfbWluaWF0dXJhX2J5dGVzKGNhcnBldGEsIGFy
:::Y2hpdm8pCiAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIGNvbl9wb3J0YWRhOgog
:::ICAgICAgICAgICAgICAgbGltcGlhcl9taW5pYXR1cmFzKGNhcnBldGEsIGFyY2hp
:::dm8pCiAgICAgICAgICAgIGlmIGFyY2hpdm86CiAgICAgICAgICAgICAgICBhcGxp
:::Y2FyX3RhZ3MoaW5mbywgYXJjaGl2bywgbG9nLCBjYXJhdHVsYSkKICAgICAgICAg
:::ICAgCiAgICAgICAgICAgICMgVmVyaWZpY2FyIGNhbGlkYWQgcmVhbCBzaSBlcyBm
:::b3JtYXRvIGNvbiBiaXRyYXRlCiAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIG5v
:::bWJyZV9mbXQgaW4gKCdBQUMnLCAnTVAzJykgYW5kIGNhbGlkYWRfa2JwcyA+IDA6
:::CiAgICAgICAgICAgICAgICBvaywgYml0cmF0ZV9yZWFsID0gX3ZlcmlmaWNhcl9j
:::YWxpZGFkX2Rlc2NhcmdhZGEoYXJjaGl2bywgY2FsaWRhZF9rYnBzLCBjb2xhKQog
:::ICAgICAgICAgICAgICAgaWYgb2s6CiAgICAgICAgICAgICAgICAgICAgbG9nKGYn
:::4pyUIENhbGlkYWQgdmVyaWZpY2FkYToge2JpdHJhdGVfcmVhbH0ga2JwcyAocGVk
:::aWRvOiB7Y2FsaWRhZF9rYnBzfWspJywgJ29rJykKICAgICAgICAgICAgICAgICAg
:::ICByZXR1cm4gaW5mbywgYXJjaGl2bwogICAgICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgICAgICBsb2coZifimqAgQ2FsaWRhZCBpbmZlcmlvcjoge2Jp
:::dHJhdGVfcmVhbH0ga2JwcyB2cyB7Y2FsaWRhZF9rYnBzfWsgcGVkaWRvcycsICdh
:::dmlzbycpCiAgICAgICAgICAgICAgICAgICAgaWYgaW50ZW50byA8IG1heF9pbnRl
:::bnRvcyAtIDE6CiAgICAgICAgICAgICAgICAgICAgICAgICMgUXVlZGFuIGludGVu
:::dG9zOiBzb2x0YXIgZWwgYXJjaGl2byB5IHJlaW50ZW50YXIKICAgICAgICAgICAg
:::ICAgICAgICAgICAgIyBjb24gdW4gc2VsZWN0b3IgbcOhcyBwZXJtaXNpdm8KICAg
:::ICAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgaWYgYXJjaGl2by5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBhcmNoaXZvLnVubGluaygpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlICAjIFJlaW50
:::ZW50YXIgY29uIHNlbGVjdG9yIG3DoXMgcGVybWlzaXZvCiAgICAgICAgICAgICAg
:::ICAgICAgIyB2Mi4zMjogw5pMVElNTyBpbnRlbnRvIOKAlCBsYSBjYW5jacOzbiB5
:::YSBlc3TDoSBiYWphZGEgeQogICAgICAgICAgICAgICAgICAgICMgRkZtcGVnIGxh
:::IGRlasOzIGEgbGEgY2FsaWRhZCBwZWRpZGE7IGJvcnJhcmxhIHNvbG8KICAgICAg
:::ICAgICAgICAgICAgICAjIHBhcmEgbGFuemFyIHVuIFJ1bnRpbWVFcnJvciBlcmEg
:::dGlyYXIgZWwgdHJhYmFqbwogICAgICAgICAgICAgICAgICAgICMgaGVjaG8geSBx
:::dWVkYXJzZSBTSU4gbGEgY2FuY2nDs24uIFNlIGNvbnNlcnZhLgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygnU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgY29uc2VndWlk
:::YS4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGluZm8sIGFy
:::Y2hpdm8KICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHJldHVybiBp
:::bmZvLCBhcmNoaXZvCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAg
:::ICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKSBvciBfZXNfcmVzdHJp
:::Y2Npb25fZWRhZChzdHIoZSkpOgogICAgICAgICAgICAgICAgcmFpc2UgICMgRXN0
:::b3MgZXJyb3JlcyBsb3MgbWFuZWphIGxhIGVzY2FsZXJhIHN1cGVyaW9yCiAgICAg
:::ICAgICAgIGlmIGludGVudG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAgICAgICAg
:::ICAgICAgIHJhaXNlCiAgICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2ludGVudG8g
:::KyAxfSBmYWxsw7M6IHtzdHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAgIAogICAg
:::IyBTaSBsbGVnYW1vcyBhcXXDrSwgZmFsbMOzIHRyYXMgdG9kb3MgbG9zIGludGVu
:::dG9zCiAgICByYWlzZSBSdW50aW1lRXJyb3IoZidObyBzZSBwdWRvIGNvbnNlZ3Vp
:::ciBsYSBjYWxpZGFkIHtjYWxpZGFkX2ticHN9ayB0cmFzIHttYXhfaW50ZW50b3N9
:::IGludGVudG9zJykKCgpkZWYgZGVzY2FyZ2FyX3dtYSh1cmwsIGNhbGlkYWQsIGRl
:::c3Rpbm8sIGVtYmViZXIsIGNvbGEpOgogICAgIiIiV01BIDk2LzEyOCBrYnBzOiB5
:::dC1kbHAgbm8gc29wb3J0YSB3bWEsIGFzw60gcXVlIHNlIGJhamEgYSBXQVYgKGNv
:::bgogICAgZXRpcXVldGFzKSB5IGx1ZWdvIEZGbXBlZyByZWNvZGlmaWNhIGEgd21h
:::djIgZGVudHJvIGRlbCAud21hIGZpbmFsLgogICAgTGEgY2Fyw6F0dWxhIChXTS9Q
:::aWN0dXJlLCBlbiBKUEVHKSB5IGxhIFVSTCAoV00vQXV0aG9yVVJMKSBzZQogICAg
:::aW5jcnVzdGFuIGNvbiBtdXRhZ2VuLCBjb21vIGVuIGVsIHNjcmlwdCBhbnRpZ3Vv
:::LgogICAgCiAgICB2Mi4xNzogU2VsZWNjacOzbiBlc3RyaWN0YSBkZSBjYWxpZGFk
:::IGVuIGxhIGRlc2NhcmdhIGluaWNpYWwgKFdBVikKICAgIHkgdmVyaWZpY2FjacOz
:::biBkZWwgV01BIGZpbmFsLiIiIgogICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAg
:::ICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBjYXJwZXRhID0gZGVz
:::dGlubyAgICAgICAgICAjIHYyLjM6IHNpbiBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0
:::bwogICAgdG1wID0gY2FycGV0YSAvICdfdG1wJwogICAgc2h1dGlsLnJtdHJlZSh0
:::bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKICAgIHRtcC5ta2RpcihwYXJlbnRzPVRy
:::dWUsIGV4aXN0X29rPVRydWUpCiAgICAKICAgICMgUGFyc2VhciBjYWxpZGFkIChl
:::ajogIjEyOGsiIC0+IDEyOCkKICAgIGNhbGlkYWRfa2JwcyA9IGludChyZS5zdWIo
:::cidbXjAtOV0nLCAnJywgc3RyKGNhbGlkYWQpKSkgaWYgY2FsaWRhZCBlbHNlIDAK
:::ICAgIAogICAgcHBzID0gW3sna2V5JzogJ0ZGbXBlZ0V4dHJhY3RBdWRpbycsICdw
:::cmVmZXJyZWRjb2RlYyc6ICd3YXYnLAogICAgICAgICAgICAncHJlZmVycmVkcXVh
:::bGl0eSc6ICcwJ31dCiAgICBpZiBlbWJlYmVyOgogICAgICAgIHBwcy5pbnNlcnQo
:::MCwgeydrZXknOiAnRkZtcGVnVGh1bWJuYWlsc0NvbnZlcnRvcicsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2Zvcm1hdCc6ICdqcGcnLCAnd2hlbic6ICdiZWZvcmVf
:::ZGwnfSkKICAgICAgICBwcHMuYXBwZW5kKHsna2V5JzogJ0ZGbXBlZ01ldGFkYXRh
:::JywgJ2FkZF9tZXRhZGF0YSc6IFRydWV9KQogICAgCiAgICAjIEludGVudGFyIGRl
:::c2NhcmdhIGNvbiBzZWxlY2Npw7NuIGVzdHJpY3RhIChtw6F4IDMgaW50ZW50b3Mp
:::CiAgICBtYXhfaW50ZW50b3MgPSAzIGlmIGNhbGlkYWRfa2JwcyA+IDAgZWxzZSAx
:::CiAgICBpbmZvID0gTm9uZQogICAgd2F2ID0gTm9uZQogICAgZm9yIGludGVudG8g
:::aW4gcmFuZ2UobWF4X2ludGVudG9zKToKICAgICAgICAjIFNlbGVjdG9yIHByb2dy
:::ZXNpdm8gc2Vnw7puIGVsIGludGVudG8gKHBhcmEgV0FWIGluaWNpYWwpCiAgICAg
:::ICAgc2VsZWN0b3IgPSBfc2VsZWN0b3JfZm9ybWF0b19lc3RyaWN0bygnV01BJywg
:::Y2FsaWRhZF9rYnBzLCBlc193bWE9VHJ1ZSwgaW50ZW50bz1pbnRlbnRvKQogICAg
:::ICAgIAogICAgICAgIG8gPSBvcHRzX2Jhc2UodG1wLCBjb2xhKQogICAgICAgIG9b
:::J2Zvcm1hdCddID0gc2VsZWN0b3IKICAgICAgICBvWydwb3N0cHJvY2Vzc29ycydd
:::ID0gcHBzCiAgICAgICAgb1snd3JpdGV0aHVtYm5haWwnXSA9IGVtYmViZXIKICAg
:::ICAgICAKICAgICAgICBpZiBpbnRlbnRvID4gMDoKICAgICAgICAgICAgbG9nKGYn
:::4oa7IFJlaW50ZW50YW5kbyBkZXNjYXJnYSBXQVYgKGludGVudG8ge2ludGVudG8g
:::KyAxfS97bWF4X2ludGVudG9zfSkuLi4nLCAnYXZpc28nKQogICAgICAgIHRyeToK
:::ICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAg
:::ICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxv
:::YWQ9VHJ1ZSkKICAgICAgICAgICAgd2F2ID0gYXJjaGl2b19maW5hbChpbmZvLCB0
:::bXAsICd3YXYnKQogICAgICAgICAgICBpZiB3YXY6CiAgICAgICAgICAgICAgICBi
:::cmVhawogICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAg
:::aWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSkgb3IgX2VzX3Jlc3RyaWNjaW9uX2Vk
:::YWQoc3RyKGUpKToKICAgICAgICAgICAgICAgIHJhaXNlCiAgICAgICAgICAgIGlm
:::IGludGVudG8gPT0gbWF4X2ludGVudG9zIC0gMToKICAgICAgICAgICAgICAgIHJh
:::aXNlCiAgICAgICAgICAgIGxvZyhmJ0ludGVudG8ge2ludGVudG8gKyAxfSBmYWxs
:::w7M6IHtzdHIoZSlbOjEwMF19JywgJ2F2aXNvJykKICAgIAogICAgaWYgbm90IHdh
:::djoKICAgICAgICByYWlzZSBSdW50aW1lRXJyb3IoJ05vIHNlIGVuY29udHLDsyBl
:::bCBXQVYgaW50ZXJtZWRpby4nKQogICAgCiAgICBtZXRhID0gW10KICAgIGlmIGVt
:::YmViZXI6CiAgICAgICAgYXJ0aXN0YSA9IChpbmZvLmdldCgnYXJ0aXN0Jykgb3Ig
:::aW5mby5nZXQoJ3VwbG9hZGVyJykKICAgICAgICAgICAgICAgICAgIG9yIGluZm8u
:::Z2V0KCdjaGFubmVsJykgb3IgJycpCiAgICAgICAgaWYgaW5mby5nZXQoJ3RpdGxl
:::Jyk6CiAgICAgICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAndGl0bGU9JyAr
:::IHN0cihpbmZvWyd0aXRsZSddKV0KICAgICAgICBpZiBhcnRpc3RhOgogICAgICAg
:::ICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2FydGlzdD0nICsgc3RyKGFydGlz
:::dGEpXQogICAgd21hID0gY2FycGV0YSAvIChsaW1waWFyX25vbWJyZShpbmZvLmdl
:::dCgndGl0bGUnKSBvciAnYXVkaW8nKSArICcud21hJykKICAgIGNtZCA9IFtzdHIo
:::RkZNUEVHKSwgJy15JywgJy1pJywgc3RyKHdhdiksICctdm4nLAogICAgICAgICAg
:::ICctYzphJywgJ3dtYXYyJywgJy1iOmEnLCBmJ3tjYWxpZGFkfWsnXSArIG1ldGEg
:::KyBbc3RyKHdtYSldCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoCiAgICAgICAg
:::Y21kLCBmJ0NvbnZpcnRpZW5kbyBhIFdNQSAod21hdjIgwrcge2NhbGlkYWR9IGti
:::cHMpJywgY29sYSkKICAgIGlmIG5vdCBvazoKICAgICAgICByYWlzZSBSdW50aW1l
:::RXJyb3IoJ0ZGbXBlZyBubyBwdWRvIGNyZWFyIGVsIGFyY2hpdm8gV01BLicpCiAg
:::ICAKICAgICMgVmVyaWZpY2FyIGNhbGlkYWQgZGVsIFdNQSBmaW5hbAogICAgaWYg
:::Y2FsaWRhZF9rYnBzID4gMDoKICAgICAgICBva19jYWxpZGFkLCBiaXRyYXRlX3Jl
:::YWwgPSBfdmVyaWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYSh3bWEsIGNhbGlkYWRf
:::a2JwcywgY29sYSkKICAgICAgICBpZiBva19jYWxpZGFkOgogICAgICAgICAgICBs
:::b2coZifinJQgQ2FsaWRhZCBXTUEgdmVyaWZpY2FkYToge2JpdHJhdGVfcmVhbH0g
:::a2JwcyAocGVkaWRvOiB7Y2FsaWRhZF9rYnBzfWspJywgJ29rJykKICAgICAgICBl
:::bHNlOgogICAgICAgICAgICBsb2coZifimqAgQ2FsaWRhZCBXTUEgaW5mZXJpb3I6
:::IHtiaXRyYXRlX3JlYWx9IGticHMgdnMge2NhbGlkYWRfa2Jwc31rIHBlZGlkb3Mn
:::LCAnYXZpc28nKQogICAgCiAgICBjYXJhdHVsYSA9IE5vbmUKICAgIGlmIGVtYmVi
:::ZXI6CiAgICAgICAganBncyA9IHNvcnRlZCh0bXAuZ2xvYignKi5qcGcnKSwKICAg
:::ICAgICAgICAgICAgICAgICAgIGtleT1sYW1iZGEgcTogcS5zdGF0KCkuc3RfbXRp
:::bWUsIHJldmVyc2U9VHJ1ZSkKICAgICAgICBpZiBqcGdzOgogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICBjYXJhdHVsYSA9IGpwZ3NbMF0ucmVhZF9ieXRl
:::cygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAg
:::Y2FyYXR1bGEgPSBOb25lCiAgICBhcGxpY2FyX3RhZ3MoaW5mbywgd21hLCBsb2cs
:::IGNhcmF0dWxhKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9
:::VHJ1ZSkKICAgIHJldHVybiBpbmZvLCB3bWEKCgpkZWYgbWV0YV9yaWZmX2luZm8o
:::aW5mbyk6CiAgICAiIiJ2Mi43OiBhcmd1bWVudG9zIC1tZXRhZGF0YSBwYXJhIGxv
:::cyB0YWdzIFJJRkYgSU5GTyBkZWwgQVZJLgoKICAgIEZGbXBlZyBsb3MgbWFwZWEg
:::YSBJTkFNICh0aXR1bG8pLCBJQVJUIChhcnRpc3RhKSwgSVBSRCAoYWxidW0pLAog
:::ICAgSUNSRCAoZmVjaGEpIGUgSUNNVCAoY29tZW50YXJpbykgZGVudHJvIGRlbCBj
:::aHVuayBMSVNUL0lORk8gZGVsCiAgICBSSUZGLCBxdWUgZXMgZG9uZGUgbG9zIHJl
:::cHJvZHVjdG9yZXMgYnVzY2FuIGxvcyBkYXRvcyBkZSB1biBBVkkuIiIiCiAgICB0
:::aXR1bG8gPSBzdHIoaW5mby5nZXQoJ3RyYWNrJykgb3IgaW5mby5nZXQoJ3RpdGxl
:::Jykgb3IgJycpLnN0cmlwKCkKICAgIGFydGlzdGEgPSBfYXJ0aXN0YV9saW1waW8o
:::aW5mbykKICAgIGFsYnVtID0gX2FsYnVtX2RlKGluZm8pCiAgICBmZWNoYSA9IHN0
:::cihpbmZvLmdldCgncmVsZWFzZV95ZWFyJykgb3IgJycpCiAgICBpZiBub3QgZmVj
:::aGE6CiAgICAgICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3VwbG9hZF9kYXRlJykg
:::b3IgJycpWzo0XQogICAgdXJsID0gc3RyKGluZm8uZ2V0KCd3ZWJwYWdlX3VybCcp
:::IG9yICcnKS5zdHJpcCgpCiAgICBtZXRhID0gW10KICAgIGlmIHRpdHVsbzoKICAg
:::ICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ3RpdGxlPScgKyB0aXR1bG9dCiAg
:::ICBpZiBhcnRpc3RhOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnYXJ0
:::aXN0PScgKyBhcnRpc3RhXQogICAgaWYgYWxidW06CiAgICAgICAgbWV0YSArPSBb
:::Jy1tZXRhZGF0YScsICdhbGJ1bT0nICsgYWxidW1dCiAgICBpZiBmZWNoYToKICAg
:::ICAgICBtZXRhICs9IFsnLW1ldGFkYXRhJywgJ2RhdGU9JyArIGZlY2hhXQogICAg
:::aWYgdXJsOgogICAgICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnY29tbWVudD0n
:::ICsgdXJsXQogICAgcmV0dXJuIG1ldGEKCgojIFBhcsOhbWV0cm9zIG9maWNpYWxl
:::cyBkZWwgcmVwbyBmZGQ0cy9wb3J0YWJsZV9tcDNfcGxheWVyX3ZpZGVvX2NvbnZl
:::cnRlcl90b29scwojICh2aWRlbzJzaGVuanUxOC5zaCk6IE1KUEVHIDE2IGZwcyAr
:::IFBDTSAyMjA1MCBIeiwgcm90YWRvcyBwYXJhIGxhIHBhbnRhbGxhCiMgdmVydGlj
:::YWwgZGUgMTI4eDE2MCBkZWwgcmVwcm9kdWN0b3Igc2hlaWp1IGRlIDEuOCBwdWxn
:::YWRhcy4KVkZfU0hFSUpVID0gJ3NjYWxlPS0yOjEyOCwgY3JvcD0xNjA6MTI4LCB0
:::cmFuc3Bvc2U9MiwgdmZsaXAnCiMgVmFyaWFudGUgYSBwcnVlYmEgZGUgYmFsYXMg
:::cGFyYSB2aWRlb3MgY3VhZHJhZG9zL3ZlcnRpY2FsZXMgKFNob3J0cyksCiMgZG9u
:::ZGUgZWwgcmVjb3J0ZSAxNjA6MTI4IG9yaWdpbmFsIHNlcsOtYSBpbXBvc2libGU6
:::ClZGX1NFR1VSTyA9ICgnc2NhbGU9MTYwOjEyODpmb3JjZV9vcmlnaW5hbF9hc3Bl
:::Y3RfcmF0aW89ZGVjcmVhc2UsJwogICAgICAgICAgICAgJ3BhZD0xNjA6MTI4Oihv
:::dy1pdykvMjoob2gtaWgpLzIsdHJhbnNwb3NlPTIsdmZsaXAnKQoKCmRlZiBkZXNj
:::YXJnYXJfYXZpKHVybCwgZGVzdGlubywgY29sYSk6CiAgICAiIiJWaWRlbyBBVkkg
:::cGFyYSBlbCByZXByb2R1Y3RvciBzaGVpanUgMS44IiAxMjh4MTYwLiIiIgogICAg
:::ZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBt
:::LCB0KSkKCiAgICBjYXJwZXRhID0gZGVzdGlubyAgICAgICAgICAjIHYyLjM6IHNp
:::biBzdWJjYXJwZXRhcyBwb3IgZm9ybWF0bwogICAgdG1wID0gY2FycGV0YSAvICdf
:::dG1wJwogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkK
:::ICAgIHRtcC5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICBv
:::ID0gb3B0c19iYXNlKHRtcCwgY29sYSkKICAgICMgUGFyYSB1bmEgcGFudGFsbGEg
:::ZGUgMTI4eDE2MCBiYXN0YSBjb24gNDgwcDogYWhvcnJhIG11Y2hhIGRlc2Nhcmdh
:::LgogICAgb1snZm9ybWF0J10gPSAoJ2Jlc3RbaGVpZ2h0PD00ODBdW2V4dD1tcDRd
:::L2Jlc3RbaGVpZ2h0PD00ODBdLycKICAgICAgICAgICAgICAgICAgICdidipbaGVp
:::Z2h0PD00ODBdK2JhL2InKQogICAgb1snbWVyZ2Vfb3V0cHV0X2Zvcm1hdCddID0g
:::J21wNCcKICAgIHdpdGggWVRfRExQLllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAg
:::ICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1UcnVlKQog
:::ICAgb3JpZ2VuID0gYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICdtcDQnKQogICAg
:::aWYgbm90IG9yaWdlbjoKICAgICAgICBvcmlnZW4gPSAoYXJjaGl2b19maW5hbChp
:::bmZvLCB0bXAsICdta3YnKQogICAgICAgICAgICAgICAgICBvciBhcmNoaXZvX2Zp
:::bmFsKGluZm8sIHRtcCwgJ3dlYm0nKSkKICAgIGlmIG5vdCBvcmlnZW46CiAgICAg
:::ICAgcmFpc2UgUnVudGltZUVycm9yKCdObyBzZSBlbmNvbnRyw7MgZWwgdmlkZW8g
:::ZGVzY2FyZ2Fkby4nKQogICAgYXZpID0gY2FycGV0YSAvIChsaW1waWFyX25vbWJy
:::ZShpbmZvLmdldCgndGl0bGUnKSBvciAndmlkZW8nKSArICcuYXZpJykKICAgICMg
:::djIuNzogZXRpcXVldGFzIFJJRkYgSU5GTyBkZW50cm8gZGVsIEFWSSAodmVyIG1l
:::dGFfcmlmZl9pbmZvKQogICAgIyBwYXJhIHF1ZSBlbCB2aWRlbyB0YW1iaWVuIG11
:::ZXN0cmUgdGl0dWxvIHkgYXJ0aXN0YSBkb25kZSBlbAogICAgIyByZXByb2R1Y3Rv
:::ciBzZXBhIGxlZXJsYXMuCiAgICBtZXRhID0gbWV0YV9yaWZmX2luZm8oaW5mbykK
:::ICAgIGJhc2UgPSBbc3RyKEZGTVBFRyksICcteScsICctaScsIHN0cihvcmlnZW4p
:::LCAnLXInLCAnMTYnLAogICAgICAgICAgICAnLWFjb2RlYycsICdwY21fczE2bGUn
:::LCAnLWFjJywgJzInLCAnLWFyJywgJzIyMDUwJywKICAgICAgICAgICAgJy1waXhf
:::Zm10JywgJ3l1dmo0MjBwJywgJy1jOnYnLCAnbWpwZWcnLCAnLXE6dicsICcyJ10g
:::KyBtZXRhCiAgICBvayA9IGNvbnZlcnRpcl9mZm1wZWcoYmFzZSArIFsnLXZmJywg
:::VkZfU0hFSUpVLCBzdHIoYXZpKV0sCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J0NvbnZpcnRpZW5kbyBhIEFWSSAxMjh4MTYwIChzaGVpanUgMS44IiknLCBjb2xh
:::KQogICAgaWYgbm90IG9rOgogICAgICAgIGxvZygnVmlkZW8gY29uIHByb3BvcmNp
:::w7NuIG5vIGVzdMOhbmRhcjsgJwogICAgICAgICAgICAncmVpbnRlbnRhbmRvIGVu
:::IG1vZG8gY29tcGF0aWJsZS4uLicsICdhdmlzbycpCiAgICAgICAgb2sgPSBjb252
:::ZXJ0aXJfZmZtcGVnKGJhc2UgKyBbJy12ZicsIFZGX1NFR1VSTywgc3RyKGF2aSld
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnUmVjb252aXJ0aWVuZG8g
:::YSBBVkkgMTI4eDE2MCcsIGNvbGEpCiAgICBpZiBub3Qgb2s6CiAgICAgICAgcmFp
:::c2UgUnVudGltZUVycm9yKCdGRm1wZWcgbm8gcHVkbyBjcmVhciBlbCBhcmNoaXZv
:::IEFWSS4nKQogICAgc2h1dGlsLnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1
:::ZSkKICAgIHJldHVybiBpbmZvLCBhdmkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXN0
:::aW1hY2nDs24KS0JQU19FU1RJTUFET1MgPSB7CiAgICAnQUFDJzogMTI4LCAgICAg
:::IyB0ZWNobyBkZWwgZm9ybWF0bwogICAgJ1dNQSc6IDEyOCwKICAgICdXQVYnOiAx
:::NDExLCAgICAjIFBDTSA0NC4xIGtIeiDCtyAxNiBiaXQgwrcgZXN0w6lyZW8KICAg
:::ICdGTEFDJzogOTUwLCAgICAjIHTDrXBpY28gZGUgbcO6c2ljYSBwcm9jZWRlbnRl
:::IGRlIFlvdVR1YmUKICAgICdBVkknOiAxNDkwLCAgICAjIH43ODQga2JwcyBNSlBF
:::RyAxNmZwcyArIDcwNiBrYnBzIFBDTSAyMjA1MCBlc3TDqXJlbwp9CgoKZGVmIGVz
:::dGltYXJfYnl0ZXMoZHVyYWNpb25fcywgZm9ybWF0bywgY2FsaWRhZCwgZW1iZWJl
:::cik6CiAgICAiIiJFc3RpbWEgZWwgdGFtYcOxbyBmaW5hbCBlbiBieXRlcyAoY8Oh
:::bGN1bG8gcHVybywgdGVzdGVhYmxlKS4iIiIKICAgIGlmIGZvcm1hdG8gaW4gKCdN
:::UDMnLCAnQUFDJywgJ1dNQScpOgogICAgICAgIGticHMgPSBpbnQocmUuc3ViKHIn
:::W14wLTldJywgJycsIHN0cihjYWxpZGFkKSkgb3IgMCkKICAgICAgICBpZiBub3Qg
:::a2JwczoKICAgICAgICAgICAga2JwcyA9IEtCUFNfRVNUSU1BRE9TLmdldChmb3Jt
:::YXRvLCAxMjgpCiAgICBlbHNlOgogICAgICAgIGticHMgPSBLQlBTX0VTVElNQURP
:::Uy5nZXQoZm9ybWF0bywgMTI4KQogICAgZXh0cmEgPSAxMjBfMDAwIGlmIChlbWJl
:::YmVyIGFuZCBmb3JtYXRvIGluICgnQUFDJywgJ01QMycsICdGTEFDJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1dBVicp
:::KSBlbHNlIDAKICAgIHJldHVybiBkdXJhY2lvbl9zICoga2JwcyAqIDEwMDAgLyA4
:::ICsgZXh0cmEKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gY2FsaWRhZApkZWYgY2xhc2Vf
:::Y2FsaWRhZChleHQsIGticHMpOgogICAgIiIiQ2xhc2lmaWNhIHVuIGFyY2hpdm8u
:::IERldnVlbHZlICh0ZXh0bywgbml2ZWwpIGNvbiBuaXZlbCAwPW9rIDE9bWVkaWEg
:::Mj1iYWphLiIiIgogICAgaWYgZXh0ID09ICcubXAzJzoKICAgICAgICBpZiBrYnBz
:::ID49IDMxNToKICAgICAgICAgICAgcmV0dXJuICczMjAga2JwcycsIDAKICAgICAg
:::ICBpZiBrYnBzID49IDI1MDoKICAgICAgICAgICAgcmV0dXJuICcyNTYga2Jwcycs
:::IDAKICAgICAgICBpZiBrYnBzID49IDE4NToKICAgICAgICAgICAgcmV0dXJuICcx
:::OTIga2JwcycsIDAKICAgICAgICBpZiBrYnBzID49IDEyMDoKICAgICAgICAgICAg
:::cmV0dXJuICcxMjgga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2Jw
:::cyAoYmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy5tNGEnOgogICAgICAgIGlmIGti
:::cHMgPj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJ0V4Y2VsZW50ZSAoQUFDIOKJ
:::pDEyOGspJywgMAogICAgICAgIGlmIGticHMgPj0gODI6CiAgICAgICAgICAgIHJl
:::dHVybiAnOTYga2JwcycsIDEKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAo
:::YmFqYSknLCAyCiAgICBpZiBleHQgPT0gJy53bWEnOgogICAgICAgIGlmIGticHMg
:::Pj0gMTE1OgogICAgICAgICAgICByZXR1cm4gJzEyOCBrYnBzJywgMAogICAgICAg
:::IGlmIGticHMgPj0gODg6CiAgICAgICAgICAgIHJldHVybiAnOTYga2JwcycsIDEK
:::ICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAoYmFqYSknLCAyCiAgICBpZiBl
:::eHQgaW4gKCcuZmxhYycsICcud2F2Jyk6CiAgICAgICAgcmV0dXJuICdTaW4gcMOp
:::cmRpZGEnLCAwCiAgICBpZiBleHQgPT0gJy5hdmknOgogICAgICAgIGlmIGticHMg
:::Pj0gMTIwMDoKICAgICAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKE1KUEVH
:::K1BDTSAxMjh4MTYwKScsIDAKICAgICAgICByZXR1cm4gZid7a2Jwc30ga2JwcyAo
:::YWxnbyBiYWpvKScsIDEKICAgIHJldHVybiBmJ3trYnBzfSBrYnBzJywgMQoKCiMg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLSB0ZW1hcwojIHYyLjI2OiBjbGF2ZXMgbnVldmFzICdw
:::YW5lbCcgKGNhYmVjZXJhcyBkZSB0YWJsYSksICdzZWxlY2Npb24nCiMgKGZpbGEg
:::ZWxlZ2lkYSBkZWwgYXJib2wgZGUgYnVzcXVlZGEpLCAnY2ludGEnIChsaW5lYSBy
:::b2phIHN1cGVyaW9yLAojIHNvbG8gQWxhbnMgVG91Y2gpIHkgJ21vbm8nICh0aXBv
:::Z3JhZmlhIG1vbm9lc3BhY2lhZGEpLgpURU1BUyA9IHsKICAgICdPc2N1cm8nOiBk
:::aWN0KAogICAgICAgIGZvbmRvPScjMWUxZjIyJywgY2FtcG89JyMyYTJkMzEnLCBj
:::YW1wb19ib3JkZT0nIzNhM2U0NCcsCiAgICAgICAgdGV4dG89JyNkOGRhZGMnLCB0
:::ZXh0bzI9JyM5YTlmYTQnLAogICAgICAgIGJvdG9uPScjM2EzZDQyJywgYm90b25f
:::YWN0PScjNGE0ZTU1JywgYm90b25fdHh0PScjZThlYWVjJywKICAgICAgICBsb2c9
:::JyMxNDE1MTgnLCBsb2dfdHh0PScjY2ZkM2Q3JywgYWNlbnRvPScjNGY5Y2Y5JywK
:::ICAgICAgICBvaz0nIzdlYzk3ZicsIGVycm9yPScjZTU3MzczJywgYXZpc289JyNk
:::OGI2NGEnLCB0cm91Z2g9JyMyNjI4MmMnLAogICAgICAgIHBsYWNlaG9sZGVyPScj
:::Nzc3YzgyJywgcGFuZWw9JyMyNjI4MmMnLCBzZWxlY2Npb249JyMzYTVmOGYnLAog
:::ICAgICAgIGNpbnRhPU5vbmUsIG1vbm89RmFsc2UsCiAgICAgICAgIyB2Mi4yOTog
:::YmFycmEgZGVsIMKrbWFudGVuZXIgY2xpYyAzIHPCuyAoYmxhbmNvIGVuIE9zY3Vy
:::bykKICAgICAgICBiYXJyYV9ob2xkPScjZmZmZmZmJyksCiAgICAnQ2xhcm8nOiBk
:::aWN0KAogICAgICAgIGZvbmRvPScjZjJmM2Y1JywgY2FtcG89JyNmZmZmZmYnLCBj
:::YW1wb19ib3JkZT0nI2M0YzhjZCcsCiAgICAgICAgdGV4dG89JyMyNDI3MmEnLCB0
:::ZXh0bzI9JyM2YTcwNzYnLAogICAgICAgIGJvdG9uPScjZTNlNWU4JywgYm90b25f
:::YWN0PScjZDJkNWRhJywgYm90b25fdHh0PScjMjQyNzJhJywKICAgICAgICBsb2c9
:::JyNmZmZmZmYnLCBsb2dfdHh0PScjMmIyZTMxJywgYWNlbnRvPScjMWE2NmQ2JywK
:::ICAgICAgICBvaz0nIzFlN2UzNCcsIGVycm9yPScjYzYyODI4JywgYXZpc289JyM5
:::YTY3MDAnLCB0cm91Z2g9JyNkZmUxZTQnLAogICAgICAgIHBsYWNlaG9sZGVyPScj
:::OWFhMGE2JywgcGFuZWw9JyNlM2U1ZTgnLCBzZWxlY2Npb249JyNiY2QyZjAnLAog
:::ICAgICAgIGNpbnRhPU5vbmUsIG1vbm89RmFsc2UsCiAgICAgICAgIyB2Mi4yOTog
:::YmFycmEgZGVsIMKrbWFudGVuZXIgY2xpYyAzIHPCuyAobmVncm8gZW4gQ2xhcm8p
:::CiAgICAgICAgYmFycmFfaG9sZD0nIzAwMDAwMCcpLAogICAgIyB2Mi4yNjogcGFs
:::ZXRhIENSVC9QUzEgZGUgVGhlU3dvcmRMYXVuY2hlcgogICAgIyAoY3VyaWZlb3Nw
:::cC5naXRodWIuaW8vVGhlU3dvcmRMYXVuY2hlcik6IG5lZ3JvIHB1cm8sIHBhbmVs
:::ZXMgY2FzaQogICAgIyBuZWdyb3MsIGFjZW50byByb2pvIHkgdGlwb2dyYWZpYSBt
:::b25vZXNwYWNpYWRhLiBFbiBsYSB2Mi4yNyBsb3MKICAgICMgZ3Jpc2VzIHNlIEFD
:::TEFSQVJPTiAodGV4dG8yICNhYWFhYWEgLT4gI2M5YzljOSwgbG9nICNiYmJiYmIg
:::LT4KICAgICMgI2QyZDJkMiwgcGxhY2Vob2xkZXIgIzY2NjY2NiAtPiAjOTk5OTk5
:::LCBib3JkZXMgIzJhMmEyYSAtPgogICAgIyAjMzgzODM4KSBwYXJhIHF1ZSBzZSBs
:::ZWFuIGJpZW4gc29icmUgZWwgZm9uZG8gbmVncm8uCiAgICAnQWxhbnMgVG91Y2gn
:::OiBkaWN0KAogICAgICAgIGZvbmRvPScjMDAwMDAwJywgY2FtcG89JyMwODA4MDgn
:::LCBjYW1wb19ib3JkZT0nIzM4MzgzOCcsCiAgICAgICAgdGV4dG89JyNmMGYwZjAn
:::LCB0ZXh0bzI9JyNjOWM5YzknLAogICAgICAgIGJvdG9uPScjMWExYTFhJywgYm90
:::b25fYWN0PScjMzMzMzMzJywgYm90b25fdHh0PScjZjBmMGYwJywKICAgICAgICBs
:::b2c9JyMwYTBhMGEnLCBsb2dfdHh0PScjZDJkMmQyJywgYWNlbnRvPScjY2MzMzQ0
:::JywKICAgICAgICBvaz0nIzhmZDY5NCcsIGVycm9yPScjZTA1NTY2JywgYXZpc289
:::JyNlMGMyNWMnLCB0cm91Z2g9JyMwZDBkMGQnLAogICAgICAgIHBsYWNlaG9sZGVy
:::PScjOTk5OTk5JywgcGFuZWw9JyMwZDBkMGQnLCBzZWxlY2Npb249JyNjYzMzNDQn
:::LAogICAgICAgIGNpbnRhPScjY2MzMzQ0JywgbW9ubz1UcnVlLAogICAgICAgICMg
:::djIuMjk6IGJhcnJhIGRlbCDCq21hbnRlbmVyIGNsaWMgMyBzwrsgZW4gZWwgcm9q
:::byBkZWwgdGVtYQogICAgICAgICMgKHYyLjMwOiBsb3MgQ09OVE9STk9TIHJvam9z
:::IGRlIGJvdG9uZXMgeSBjYWphcyBzZSBSRVRJUkFST04sCiAgICAgICAgIyBlbCB1
:::c3VhcmlvIG5vIHF1ZXJpYSB0b2RvIGVuIHJvam87IGxvcyBib3JkZXMgdnVlbHZl
:::biBhIHNlcgogICAgICAgICMgbG9zIGdyaXNlcyBkZSBzaWVtcHJlOiBjYW1wb19i
:::b3JkZSAjMzgzODM4KQogICAgICAgIGJhcnJhX2hvbGQ9JyNjYzMzNDQnKSwKfQoK
:::UExBQ0VIT0xERVJfVVJMID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNo
:::P3Y9Li4uJwpQTEFDRUhPTERFUl9CVVNRID0gKCdFc2NyaWJlIGVsIG5vbWJyZSBk
:::ZSB1bmEgY2FuY2nDs24sIGFydGlzdGEgbyAnCiAgICAgICAgICAgICAgICAgICAg
:::J8OhbGJ1bS4uLicpCgpGVUVOVEVfVUkgPSAoJ1NlZ29lIFVJJywgOSkKRlVFTlRF
:::X0JUTiA9ICgnU2Vnb2UgVUknLCAxMCkKRlVFTlRFX0JUTl9HID0gKCdTZWdvZSBV
:::SScsIDExKQpGVUVOVEVfTE9HID0gKCdDb25zb2xhcycsIDEwKQoKCmlmIFRLX09L
:::OgoKICAgIGNsYXNzIEFwcCh0ay5Uayk6CiAgICAgICAgIiIiVmVudGFuYSBwcmlu
:::Y2lwYWwgKGRpc2XDsW8gZXNwZWpvIGRlbCBtb2NrdXA6IGdydXBvcyBvc2N1cm9z
:::KS4iIiIKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gY29uc3RydWNjacOzbgogICAgICAgIGRlZiBfX2lu
:::aXRfXyhzZWxmKToKICAgICAgICAgICAgaWYgZ2V0YXR0cihzeXMsICdmcm96ZW4n
:::LCBGYWxzZSk6CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIHN1cGVy
:::KCkuX19pbml0X18oKQogICAgICAgICAgICBzZWxmLnRpdGxlKCdNdXNpa0FMQU4n
:::KQogICAgICAgICAgICBzZWxmLmdlb21ldHJ5KCc4NjB4OTIwJykKICAgICAgICAg
:::ICAgc2VsZi5taW5zaXplKDcwMCwgNzkwKQogICAgICAgICAgICBzZWxmLmNvbGEg
:::PSBxdWV1ZS5RdWV1ZSgpCiAgICAgICAgICAgIHNlbGYuX29jdXBhZG8gPSBGYWxz
:::ZQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAgICAg
:::ICAgICAgc2VsZi5fdGVtYV9hY3R1YWwgPSBBSlVTVEVTLmdldCgndGVtYScsICdB
:::bGFucyBUb3VjaCcpCiAgICAgICAgICAgIGlmIHNlbGYuX3RlbWFfYWN0dWFsIG5v
:::dCBpbiBURU1BUzoKICAgICAgICAgICAgICAgIHNlbGYuX3RlbWFfYWN0dWFsID0g
:::J0FsYW5zIFRvdWNoJwogICAgICAgICAgICAjIHYyLjI2OiByZXN1bHRhZG9zIGRl
:::IGxhIGJ1c3F1ZWRhIHkgZmFtaWxpYSBtb25vZXNwYWNpYWRhCiAgICAgICAgICAg
:::ICMgcGFyYSBlbCB0ZW1hIMKrQWxhbnMgVG91Y2jCuwogICAgICAgICAgICBzZWxm
:::Ll9yZXN1bHRhZG9zX2J1c3EgPSBbXQogICAgICAgICAgICAjIHYyLjI4OiBtYW50
:::ZW5lciBlbCBjbGljIGl6cXVpZXJkbyAzIHMgc29icmUgdW4gcmVzdWx0YWRvCiAg
:::ICAgICAgICAgICMgYWJyZSBzdSBVUkwgZW4gZWwgbmF2ZWdhZG9yIHByZWRldGVy
:::bWluYWRvCiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBOb25lCiAgICAg
:::ICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gRmFsc2UKICAgICAgICAgICAgc2Vs
:::Zi5faG9sZF9paWQgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2hvbGRfdXJsID0g
:::JycKICAgICAgICAgICAgc2VsZi5faG9sZF90aXR1bG8gPSAnJwogICAgICAgICAg
:::ICAjIHYyLjI5OiBiYXJyYSBkZSBwcm9ncmVzbyBzb2JyZSBsYSBmaWxhIHB1bHNh
:::ZGEgKG5lZ3JvIGVuCiAgICAgICAgICAgICMgQ2xhcm8sIGJsYW5jbyBlbiBPc2N1
:::cm8sIHJvam8gZW4gQWxhbnMgVG91Y2gpCiAgICAgICAgICAgIHNlbGYuX2hvbGRf
:::YmFyID0gTm9uZQogICAgICAgICAgICBzZWxmLl9ob2xkX21zID0gMAogICAgICAg
:::ICAgICBzZWxmLl9ob2xkX2Jhcl93ID0gTm9uZQogICAgICAgICAgICBzZWxmLl9o
:::b2xkX2luaSA9IDAuMAogICAgICAgICAgICBzZWxmLl9ob2xkX3F1ZWRhbl91bHQg
:::PSBOb25lCiAgICAgICAgICAgIHNlbGYuX2ZhbWlsaWFfbW9ub19mYW0gPSBzZWxm
:::Ll9mYW1pbGlhX21vbm8oKQoKICAgICAgICAgICAgc2VsZi5fZXN0aWxvID0gdHRr
:::LlN0eWxlKHNlbGYpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHNl
:::bGYuX2VzdGlsby50aGVtZV91c2UoJ2NsYW0nKQogICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcGFzcwoKICAgICAgICAgICAgc2Vs
:::Zi5fY29uc3RydWlyKCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNhcl90ZW1hKCkK
:::ICAgICAgICAgICAgc2VsZi5fY29uZWN0YXJfZXZlbnRvcygpCiAgICAgICAgICAg
:::IFJFR0lTVFJPLmxvZyA9IGxhbWJkYSBtLCB0PSdhdmlzbyc6IHNlbGYuY29sYS5w
:::dXQoKCdsb2cnLCBtLCB0KSkKICAgICAgICAgICAgc2VsZi5hZnRlcig4MCwgc2Vs
:::Zi5fYm9tYmVhcl9jb2xhKQogICAgICAgICAgICBzZWxmLmFmdGVyKDE1MCwgc2Vs
:::Zi5fYXJyYW5xdWUpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIGZ1ZW50ZXMgKHYyLjI2KQogICAgICAgIGRl
:::ZiBfZmFtaWxpYV9tb25vKHNlbGYpOgogICAgICAgICAgICAiIiJGYW1pbGlhIG1v
:::bm9lc3BhY2lhZGEgZGlzcG9uaWJsZSBwYXJhIGVsIHRlbWEgQWxhbnMgVG91Y2gu
:::CiAgICAgICAgICAgIEVuIFdpbmRvd3Mgc2VyYSBDb25zb2xhczsgZW4gTGludXgs
:::IGxhIG1lam9yIGluc3RhbGFkYS4iIiIKICAgICAgICAgICAgaW1wb3J0IHRraW50
:::ZXIuZm9udCBhcyB0a2ZvbnQKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAg
:::ICAgZmFtcyA9IHNldCh0a2ZvbnQuZmFtaWxpZXMoc2VsZikpCiAgICAgICAgICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICByZXR1cm4gJ0NvdXJp
:::ZXIgTmV3JwogICAgICAgICAgICBmb3IgZiBpbiAoJ0NvbnNvbGFzJywgJ1NoYXJl
:::IFRlY2ggTW9ubycsICdKZXRCcmFpbnMgTW9ubycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAnQ2FzY2FkaWEgTW9ubycsICdDYXNjYWRpYSBDb2RlJywgJ01lbmxvJywK
:::ICAgICAgICAgICAgICAgICAgICAgICdEZWphVnUgU2FucyBNb25vJywgJ0xpYmVy
:::YXRpb24gTW9ubycsCiAgICAgICAgICAgICAgICAgICAgICAnTm90byBTYW5zIE1v
:::bm8nLCAnQ291cmllciBOZXcnKToKICAgICAgICAgICAgICAgIGlmIGYgaW4gZmFt
:::czoKICAgICAgICAgICAgICAgICAgICByZXR1cm4gZgogICAgICAgICAgICByZXR1
:::cm4gJ0NvdXJpZXIgTmV3JwoKICAgICAgICBkZWYgX2Z1KHNlbGYsIHJvbD0ndWkn
:::KToKICAgICAgICAgICAgIiIiRnVlbnRlIGRlbCB0ZW1hIGFjdHVhbDogbW9ub2Vz
:::cGFjaWFkYSBlbiBBbGFucyBUb3VjaCAoY29tbwogICAgICAgICAgICBsYSB3ZWIg
:::ZGUgVGhlU3dvcmRMYXVuY2hlcikgeSBTZWdvZSBVSSBlbiBDbGFyby9Pc2N1cm8u
:::IiIiCiAgICAgICAgICAgIGlmIFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXS5nZXQo
:::J21vbm8nKToKICAgICAgICAgICAgICAgIGZhbSA9IGdldGF0dHIoc2VsZiwgJ19m
:::YW1pbGlhX21vbm9fZmFtJywgJ0NvbnNvbGFzJykKICAgICAgICAgICAgICAgIHRh
:::bSA9IHsndWknOiA5LCAnYnRuJzogMTAsICdidG5fZyc6IDExLAogICAgICAgICAg
:::ICAgICAgICAgICAgICdsb2cnOiAxMH0uZ2V0KHJvbCwgOSkKICAgICAgICAgICAg
:::ICAgIHJldHVybiAoZmFtLCB0YW0pCiAgICAgICAgICAgIHJldHVybiB7J3VpJzog
:::RlVFTlRFX1VJLCAnYnRuJzogRlVFTlRFX0JUTiwKICAgICAgICAgICAgICAgICAg
:::ICAnYnRuX2cnOiBGVUVOVEVfQlROX0csICdsb2cnOiBGVUVOVEVfTE9HfS5nZXQo
:::cm9sLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBGVUVOVEVfVUkpCgogICAgICAgIGRlZiBf
:::ZGVzY2VuZGllbnRlcyhzZWxmLCB3KToKICAgICAgICAgICAgb3V0ID0gW10KICAg
:::ICAgICAgICAgZm9yIGMgaW4gdy53aW5mb19jaGlsZHJlbigpOgogICAgICAgICAg
:::ICAgICAgb3V0LmFwcGVuZChjKQogICAgICAgICAgICAgICAgb3V0LmV4dGVuZChz
:::ZWxmLl9kZXNjZW5kaWVudGVzKGMpKQogICAgICAgICAgICByZXR1cm4gb3V0Cgog
:::ICAgICAgIGRlZiBfcmVnaXN0cmFyX2Z1ZW50ZXMoc2VsZiwgcmFpej1Ob25lKToK
:::ICAgICAgICAgICAgIiIiSW52ZW50YXJpbyBkZSBsb3Mgd2lkZ2V0cyBxdWUgbGxl
:::dmFuIGZ1ZW50ZSwgcGFyYSBwb2RlcgogICAgICAgICAgICBjYW1iaWFyIGxhIHRp
:::cG9ncmFmaWEgYWwgY2FtYmlhciBkZSB0ZW1hIChBbGFucyBUb3VjaCB1c2EKICAg
:::ICAgICAgICAgbW9ub2VzcGFjaWFkYSkuIEVsIHJvbCBzZSBkZWR1Y2UgZGVsIHRh
:::bWHDsW8gY29uIGVsIHF1ZSBzZQogICAgICAgICAgICBjcmVhcm9uICg5PXVpLCAx
:::MD1idG4sIDExPWJ0bl9nKSB5IGRlbCB0aXBvIChUZXh0PWxvZykuIExvcwogICAg
:::ICAgICAgICBjb21ib2JveCB0dGsgdmFuIGFwYXJ0ZSwgcmVnaXN0cmFkb3MgYSBt
:::YW5vLiIiIgogICAgICAgICAgICBsaXN0YSA9IGdldGF0dHIoc2VsZiwgJ19yZWdf
:::ZicsIE5vbmUpCiAgICAgICAgICAgIGlmIGxpc3RhIGlzIE5vbmU6CiAgICAgICAg
:::ICAgICAgICBsaXN0YSA9IHNlbGYuX3JlZ19mID0gW10KICAgICAgICAgICAgZm9y
:::IHcgaW4gc2VsZi5fZGVzY2VuZGllbnRlcyhyYWl6IG9yIHNlbGYpOgogICAgICAg
:::ICAgICAgICAgY2xzID0gdy53aW5mb19jbGFzcygpCiAgICAgICAgICAgICAgICBp
:::ZiBjbHMgaW4gKCdUQ29tYm9ib3gnLCAnVHJlZXZpZXcnLCAnU2Nyb2xsYmFyJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1Byb2dyZXNzYmFyJyk6CiAgICAg
:::ICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgICAgICBmID0gdy5jZ2V0KCdmb250JykKICAgICAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgY29udGlu
:::dWUKICAgICAgICAgICAgICAgIHRhbSA9IE5vbmUKICAgICAgICAgICAgICAgIGlm
:::IGlzaW5zdGFuY2UoZiwgKHR1cGxlLCBsaXN0KSk6CiAgICAgICAgICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSBpbnQoZlsxXSkK
:::ICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAg
:::ICAgICAgICAgICAgICB0YW0gPSBOb25lCiAgICAgICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgICAgIG0gPSByZS5tYXRjaChyJyg/Olx7W159XSpcfXxc
:::UyspKD86XHMrXFMrKSpccysoLT9cZCspJCcsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHN0cihmKS5zdHJpcCgpKQogICAgICAgICAgICAgICAgICAg
:::IGlmIG06CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9IGludChtLmdyb3Vw
:::KDEpKQogICAgICAgICAgICAgICAgaWYgdGFtIGlzIE5vbmU6CiAgICAgICAgICAg
:::ICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIGlmIGNscyA9PSAnVGV4
:::dCc6CiAgICAgICAgICAgICAgICAgICAgcm9sID0gJ2xvZycKICAgICAgICAgICAg
:::ICAgIGVsaWYgdGFtID49IDExOgogICAgICAgICAgICAgICAgICAgIHJvbCA9ICdi
:::dG5fZycKICAgICAgICAgICAgICAgIGVsaWYgdGFtIDw9IDk6CiAgICAgICAgICAg
:::ICAgICAgICAgcm9sID0gJ3VpJwogICAgICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgICAgICByb2wgPSAnYnRuJwogICAgICAgICAgICAgICAgbGlzdGEu
:::YXBwZW5kKCh3LCByb2wpKQoKICAgICAgICBkZWYgX2NvbnN0cnVpcihzZWxmKToK
:::ICAgICAgICAgICAgc2VsZi5fd2cgPSB7fSAgICAgICAgICMgcmVmZXJlbmNpYXMg
:::cGFyYSBlbCB0ZW1hCiAgICAgICAgICAgIHNlbGYuX2J0bnMgPSBbXSAgICAgICAj
:::IGJvdG9uZXMgcGxhbm9zIChwYXJhIGhvdmVyL3RlbWEpCiAgICAgICAgICAgIHNl
:::bGYuX3JlZ19mID0gW10gICAgICAjIHdpZGdldHMgY29uIGZ1ZW50ZSAocGFyYSBj
:::YW1iaWFyIHRlbWEpCiAgICAgICAgICAgIG1hcmNvID0gdGsuRnJhbWUoc2VsZikK
:::ICAgICAgICAgICAgbWFyY28ucGFjayhmaWxsPSdib3RoJywgZXhwYW5kPVRydWUs
:::IHBhZHg9MTAsIHBhZHk9OCkKICAgICAgICAgICAgc2VsZi5fd2dbJ21hcmNvJ10g
:::PSBtYXJjbwogICAgICAgICAgICBtYXJjby5jb2x1bW5jb25maWd1cmUoMCwgd2Vp
:::Z2h0PTEpCgogICAgICAgICAgICAjIC0tLSBmaWxhIFRlbWEgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAg
:::IGYwID0gdGsuRnJhbWUobWFyY28pCiAgICAgICAgICAgIGYwLmdyaWQocm93PTEs
:::IGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0oMCwgNikpCiAgICAgICAgICAg
:::IHNlbGYuX3dnWydmMCddID0gZjAKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF90
:::ZW1hJ10gPSB0ay5MYWJlbChmMCwgdGV4dD0nVGVtYTonLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3Vp
:::JykpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfdGVtYSddLnBhY2soc2lkZT0n
:::bGVmdCcpCiAgICAgICAgICAgIHNlbGYuY21iX3RlbWEgPSB0dGsuQ29tYm9ib3go
:::CiAgICAgICAgICAgICAgICBmMCwgdmFsdWVzPWxpc3QoVEVNQVMpLCBzdGF0ZT0n
:::cmVhZG9ubHknLCB3aWR0aD0xMywKICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5f
:::ZnUoJ3VpJyksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAgICAgICAgICBzZWxm
:::LmNtYl90ZW1hLnNldChzZWxmLl90ZW1hX2FjdHVhbCkKICAgICAgICAgICAgc2Vs
:::Zi5jbWJfdGVtYS5wYWNrKHNpZGU9J2xlZnQnLCBwYWR4PSg4LCAwKSwgaXBhZHk9
:::MikKICAgICAgICAgICAgIyB2Mi4yNTogYm90w7NuIE9wY2lvbmVzIChjYXJwZXRh
:::LCBhY3R1YWxpemFyL3JlcGFyYXIsCiAgICAgICAgICAgICMgZGVzaW5zdGFsYXIp
:::LiBJZ3VhbCBlbiBXaW5kb3dzIHkgTGludXggKG1pc21hIGFwcCkuCiAgICAgICAg
:::ICAgIHNlbGYuYnRuX29wY2lvbmVzID0gc2VsZi5fYm90b24oZjAsICdPcGNpb25l
:::cycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5fYWJyaXJfb3BjaW9uZXMpCiAgICAgICAgICAgIHNlbGYuYnRuX29wY2lv
:::bmVzLnBhY2soc2lkZT0ncmlnaHQnLCBpcGFkeT0zKQogICAgICAgICAgICAjIHYy
:::LjI3OiBjb2xhcHNhciAvIHZvbHZlciBhIG1vc3RyYXIgZWwgYnVzY2Fkb3IgZGUg
:::Y2FuY2lvbmVzCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c3FfdG9nZ2xlID0gc2Vs
:::Zi5fYm90b24oZjAsICdPY3VsdGFyIGJ1c2NhZG9yJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hbHRlcm5hcl9i
:::dXNjYWRvcikKICAgICAgICAgICAgc2VsZi5idG5fYnVzcV90b2dnbGUucGFjayhz
:::aWRlPSdyaWdodCcsIHBhZHg9KDAsIDgpLCBpcGFkeT0zKQogICAgICAgICAgICAj
:::IHYyLjI2OiBjaW50YSByb2phIHN1cGVyaW9yLCBpbWl0YSBlbCBib3JkZSBkZWwg
:::bmF2YmFyIGRlCiAgICAgICAgICAgICMgVGhlU3dvcmRMYXVuY2hlcjsgc29sbyBz
:::ZSB2ZSBlbiBlbCB0ZW1hIMKrQWxhbnMgVG91Y2jCuy4KICAgICAgICAgICAgIyB2
:::Mi4yNzogZmlsYSBwcm9waWEgZGVsIGdyaWQgKGZpbGEgMCksIG9jdXBhIFRPRE8g
:::ZWwgYW5jaG8KICAgICAgICAgICAgIyBkZSBsYSB2ZW50YW5hLCBjb21vIGVsIGJv
:::cmRlci1ib3R0b20gZGUgbGEgd2ViCiAgICAgICAgICAgIHNlbGYuY2ludGEgPSB0
:::ay5GcmFtZShtYXJjbywgaGVpZ2h0PTIsIGJkPTAsIGhpZ2hsaWdodHRoaWNrbmVz
:::cz0wKQogICAgICAgICAgICBzZWxmLmNpbnRhLmdyaWQocm93PTAsIGNvbHVtbj0w
:::LCBzdGlja3k9J2V3JykKICAgICAgICAgICAgc2VsZi5fd2dbJ2NpbnRhJ10gPSBz
:::ZWxmLmNpbnRhCgogICAgICAgICAgICAjIC0tLSBncnVwbzogVVJMIGRlIFlvdVR1
:::YmUgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAg
:::ICAgIGd1ID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nVVJMIGRlIFlvdVR1
:::YmUnLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBndS5ncmlkKHJv
:::dz0yLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAg
:::c2VsZi5fd2dbJ2d1J10gPSBndQogICAgICAgICAgICBndS5jb2x1bW5jb25maWd1
:::cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYuZW50X3VybCA9IHRrLkVu
:::dHJ5KGd1LCBmb250PUZVRU5URV9VSSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgaGlnaGxpZ2h0dGhpY2tuZXNzPTEp
:::CiAgICAgICAgICAgIHNlbGYuZW50X3VybC5ncmlkKHJvdz0wLCBjb2x1bW49MCwg
:::c3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9
:::OCwgcGFkeT04LCBpcGFkeT01KQogICAgICAgICAgICBzZWxmLl9wb25lcl9wbGFj
:::ZWhvbGRlcigpCiAgICAgICAgICAgICMgdjIuMTI6IGJvdG9uIFBlZ2FyIChwZWdh
:::IGVsIGVubGFjZSBkZWwgcG9ydGFwYXBlbGVzKSArIFgKICAgICAgICAgICAgc2Vs
:::Zi5idG5fcGVnYXIgPSBzZWxmLl9ib3RvbihndSwgJ1BlZ2FyJywgc2VsZi5fcGVn
:::YXJfdXJsKQogICAgICAgICAgICBzZWxmLmJ0bl9wZWdhci5ncmlkKHJvdz0wLCBj
:::b2x1bW49MSwgc3RpY2t5PSdlJywgcGFkeD0oMCwgNCksCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5idG5f
:::eCA9IHNlbGYuX2JvdG9uKGd1LCAnWCcsIHNlbGYuX2xpbXBpYXJfdXJsLCB3aWR0
:::aD0zKQogICAgICAgICAgICBzZWxmLmJ0bl94LmdyaWQocm93PTAsIGNvbHVtbj0y
:::LCBzdGlja3k9J2UnLCBwYWR4PSgwLCA4KSwgaXBhZHk9MykKCiAgICAgICAgICAg
:::ICMgLS0tIGdydXBvOiBCdXNjYXIgY2FuY2lvbmVzIGVuIFlvdVR1YmUgTXVzaWMg
:::KHYyLjI2LzI3KSAtLS0tLS0KICAgICAgICAgICAgIyBCdXNjYSBwb3Igbm9tYnJl
:::IGVuIG11c2ljLnlvdXR1YmUuY29tIChmaWx0cm8gb2ZpY2lhbCBkZQogICAgICAg
:::ICAgICAjIENBTkNJT05FUzsgc2kgbm8sIHJlaW50ZW50YSBlbiBZb3VUdWJlKSwg
:::c2luIHBlZ2FyIFVSTCBuaQogICAgICAgICAgICAjIGFicmlyIGVsIG5hdmVnYWRv
:::ci4gUmVzdWx0YWRvcyBlbiB0YWJsYTsgc2UgZWxpZ2VuIHVuYSBvCiAgICAgICAg
:::ICAgICMgdmFyaWFzIChDdHJsK2NsaWMpIHkgc2UgZGVzY2FyZ2FuIGVuIGNvbGEu
:::IEVsIGdydXBvIHNlCiAgICAgICAgICAgICMgcHVlZGUgY29sYXBzYXIgY29uIMKr
:::T2N1bHRhciBidXNjYWRvcsK7ICh2Mi4yNykuCiAgICAgICAgICAgIGdiID0gdGsu
:::TGFiZWxGcmFtZSgKICAgICAgICAgICAgICAgIG1hcmNvLAogICAgICAgICAgICAg
:::ICAgdGV4dD0nQnVzY2FyIGNhbmNpb25lcyBlbiBZb3VUdWJlIE11c2ljJywKICAg
:::ICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJyksIHJlbGllZj0nc29saWQn
:::LCBiZD0xKQogICAgICAgICAgICBnYi5ncmlkKHJvdz0zLCBjb2x1bW49MCwgc3Rp
:::Y2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2diJ10gPSBn
:::YgogICAgICAgICAgICBnYi5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAg
:::ICAgICAgICAgIGZidSA9IHRrLkZyYW1lKGdiKQogICAgICAgICAgICBmYnUuZ3Jp
:::ZChyb3c9MCwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSdldycsIHBh
:::ZHg9OCwKICAgICAgICAgICAgICAgICAgICAgcGFkeT0oOCwgNCkpCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydmYnUnXSA9IGZidQogICAgICAgICAgICBmYnUuY29sdW1u
:::Y29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmVudF9idXNx
:::ID0gdGsuRW50cnkoZmJ1LCBmb250PXNlbGYuX2Z1KCd1aScpLCByZWxpZWY9J2Zs
:::YXQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaGlnaGxp
:::Z2h0dGhpY2tuZXNzPTEpCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuZ3JpZChy
:::b3c9MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBpcGFkeT01KQogICAgICAgICAg
:::ICBzZWxmLl9lbl9waF9idXNxID0gVHJ1ZQogICAgICAgICAgICBzZWxmLl9wb25l
:::cl9waF9idXNxKCkKICAgICAgICAgICAgc2VsZi5idG5fYnVzY2FyID0gc2VsZi5f
:::Ym90b24oZmJ1LCAnQnVzY2FyJywgc2VsZi5fYWNjaW9uX2J1c2NhcikKICAgICAg
:::ICAgICAgc2VsZi5idG5fYnVzY2FyLmdyaWQocm93PTAsIGNvbHVtbj0xLCBzdGlj
:::a3k9J2UnLCBwYWR4PSg2LCAwKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5idG5fYnVzcV94ID0gc2Vs
:::Zi5fYm90b24oZmJ1LCAnWCcsIHNlbGYuX2xpbXBpYXJfYnVzcSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgd2lkdGg9MykKICAgICAg
:::ICAgICAgc2VsZi5idG5fYnVzcV94LmdyaWQocm93PTAsIGNvbHVtbj0yLCBzdGlj
:::a3k9J2UnLCBwYWR4PSg0LCAwKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgaXBhZHk9MykKICAgICAgICAgICAgZnJlcyA9IHRrLkZyYW1lKGdiKQog
:::ICAgICAgICAgICBmcmVzLmdyaWQocm93PTEsIGNvbHVtbj0wLCBjb2x1bW5zcGFu
:::PTIsIHN0aWNreT0nbnNldycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAgICAg
:::IHBhZHk9KDAsIDQpKQogICAgICAgICAgICBzZWxmLl93Z1snZnJlcyddID0gZnJl
:::cwogICAgICAgICAgICBmcmVzLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkK
:::ICAgICAgICAgICAgZnJlcy5yb3djb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAg
:::ICAgICAgIHNlbGYudHJ2X2J1c3EgPSB0dGsuVHJlZXZpZXcoCiAgICAgICAgICAg
:::ICAgICBmcmVzLCBjb2x1bW5zPSgndGl0dWxvJywgJ2NhbmFsJywgJ2R1cmFjaW9u
:::JyksCiAgICAgICAgICAgICAgICBzaG93PSdoZWFkaW5ncycsIGhlaWdodD01LCBz
:::ZWxlY3Rtb2RlPSdleHRlbmRlZCcsCiAgICAgICAgICAgICAgICBzdHlsZT0nUmVz
:::dWx0YWRvcy5UcmVldmlldycpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuaGVh
:::ZGluZygndGl0dWxvJywgdGV4dD0nQ2FuY2nDs24nKQogICAgICAgICAgICBzZWxm
:::LnRydl9idXNxLmhlYWRpbmcoJ2NhbmFsJywgdGV4dD0nQ2FuYWwnKQogICAgICAg
:::ICAgICBzZWxmLnRydl9idXNxLmhlYWRpbmcoJ2R1cmFjaW9uJywgdGV4dD0nRHVy
:::LicpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29sdW1uKCd0aXR1bG8nLCB3
:::aWR0aD0zODAsIGFuY2hvcj0ndycpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3Eu
:::Y29sdW1uKCdjYW5hbCcsIHdpZHRoPTE1MCwgYW5jaG9yPSd3JywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgc3RyZXRjaD1GYWxzZSkKICAgICAgICAg
:::ICAgc2VsZi50cnZfYnVzcS5jb2x1bW4oJ2R1cmFjaW9uJywgd2lkdGg9NjIsIGFu
:::Y2hvcj0nY2VudGVyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c3RyZXRjaD1GYWxzZSkKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5ncmlkKHJv
:::dz0wLCBjb2x1bW49MCwgc3RpY2t5PSduc2V3JykKICAgICAgICAgICAgc2IgPSB0
:::dGsuU2Nyb2xsYmFyKGZyZXMsIG9yaWVudD0ndmVydGljYWwnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgY29tbWFuZD1zZWxmLnRydl9idXNxLnl2aWV3
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3R5bGU9J2d4LlZlcnRp
:::Y2FsLlRTY3JvbGxiYXInKQogICAgICAgICAgICBzYi5ncmlkKHJvdz0wLCBjb2x1
:::bW49MSwgc3RpY2t5PSducycpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29u
:::ZmlndXJlKHlzY3JvbGxjb21tYW5kPXNiLnNldCkKICAgICAgICAgICAgZmFjYyA9
:::IHRrLkZyYW1lKGdiKQogICAgICAgICAgICBmYWNjLmdyaWQocm93PTIsIGNvbHVt
:::bj0wLCBjb2x1bW5zcGFuPTIsIHN0aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAg
:::ICAgICAgICAgICAgICBwYWR5PSgwLCA2KSkKICAgICAgICAgICAgc2VsZi5fd2db
:::J2ZhY2MnXSA9IGZhY2MKICAgICAgICAgICAgc2VsZi5idG5fZGVzY19zZWwgPSBz
:::ZWxmLl9ib3RvbihmYWNjLCAnRGVzY2FyZ2FyIHNlbGVjY2lvbmFkYXMnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2Fj
:::Y2lvbl9kZXNjX3NlbGVjY2lvbikKICAgICAgICAgICAgc2VsZi5idG5fZGVzY19z
:::ZWwuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIGlwYWR5PTMpCiAg
:::ICAgICAgICAgIHNlbGYuYnRuX3VzYXJfcmVzID0gc2VsZi5fYm90b24oZmFjYywg
:::J1BvbmVyIGVuIGxhIFVSTCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5fYWNjaW9uX3VzYXJfcmVzdWx0YWRvKQogICAg
:::ICAgICAgICBzZWxmLmJ0bl91c2FyX3Jlcy5ncmlkKHJvdz0wLCBjb2x1bW49MSwg
:::c3RpY2t5PSd3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBw
:::YWR4PSg4LCAwKSwgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5sYmxfYnVzcSA9
:::IHRrLkxhYmVsKAogICAgICAgICAgICAgICAgZmFjYywgdGV4dD0nQ3RybCtjbGlj
:::OiBlbGVnaXIgdmFyaWFzIMK3IGRvYmxlIGNsaWM6ICcKICAgICAgICAgICAgICAg
:::ICd2ZXJsYSBlbiBsYSBVUkwnLCBmb250PXNlbGYuX2Z1KCd1aScpLCBhbmNob3I9
:::J2UnKQogICAgICAgICAgICBzZWxmLmxibF9idXNxLmdyaWQocm93PTAsIGNvbHVt
:::bj0yLCBzdGlja3k9J2UnLCBwYWR4PSg4LCAwKSkKCiAgICAgICAgICAgICMgLS0t
:::IGdydXBvOiBGb3JtYXRvIHkgY2FsaWRhZCAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0KICAgICAgICAgICAgZ2YgPSB0ay5MYWJlbEZyYW1lKG1hcmNv
:::LCB0ZXh0PSdGb3JtYXRvIHkgY2FsaWRhZCcsIGZvbnQ9RlVFTlRFX1VJLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEp
:::CiAgICAgICAgICAgIGdmLmdyaWQocm93PTQsIGNvbHVtbj0wLCBzdGlja3k9J2V3
:::JywgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1snZ2YnXSA9IGdmCiAgICAg
:::ICAgICAgIGdmLmNvbHVtbmNvbmZpZ3VyZSgxLCB3ZWlnaHQ9MSkKICAgICAgICAg
:::ICAgc2VsZi5fd2dbJ2xibF9mbXQnXSA9IHRrLkxhYmVsKGdmLCB0ZXh0PSdGb3Jt
:::YXRvOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBzZWxmLl93Z1snbGJs
:::X2ZtdCddLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J3cnLCBwYWR4PTgs
:::IHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0byA9IHR0ay5Db21i
:::b2JveCgKICAgICAgICAgICAgICAgIGdmLCB2YWx1ZXM9W2ZbJ3RleHRvJ10gZm9y
:::IGYgaW4gRk9STUFUT1MudmFsdWVzKCldLAogICAgICAgICAgICAgICAgc3RhdGU9
:::J3JlYWRvbmx5JywgZm9udD1GVUVOVEVfVUksIHN0eWxlPSdneC5UQ29tYm9ib3gn
:::KQogICAgICAgICAgICBzZWxmLmNtYl9mb3JtYXRvLmdyaWQocm93PTAsIGNvbHVt
:::bj0xLCBzdGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHBhZHg9OCwgcGFkeT01LCBpcGFkeT0yKQogICAgICAgICAgICBzZWxmLl93
:::Z1snbGJsX2NhbCddID0gdGsuTGFiZWwoZ2YsIHRleHQ9J0NhbGlkYWQ6JywgZm9u
:::dD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY2FsJ10uZ3Jp
:::ZChyb3c9MSwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9OCwgcGFkeT01KQog
:::ICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkID0gdHRrLkNvbWJvYm94KAogICAg
:::ICAgICAgICAgICAgZ2YsIHN0YXRlPSdyZWFkb25seScsIGZvbnQ9RlVFTlRFX1VJ
:::LCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAgICAgICAgICAgc2VsZi5jbWJfY2Fs
:::aWRhZC5ncmlkKHJvdz0xLCBjb2x1bW49MSwgc3RpY2t5PSdldycsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9NSwgaXBhZHk9
:::MikKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYXInXSA9IHRrLkxhYmVsKGdm
:::LCB0ZXh0PSdDYXJwZXRhOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBz
:::ZWxmLl93Z1snbGJsX2NhciddLmdyaWQocm93PTIsIGNvbHVtbj0wLCBzdGlja3k9
:::J3cnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgZmMgPSB0ay5GcmFtZShn
:::ZikKICAgICAgICAgICAgZmMuZ3JpZChyb3c9MiwgY29sdW1uPTEsIHN0aWNreT0n
:::ZXcnLCBwYWR4PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2ZjJ10g
:::PSBmYwogICAgICAgICAgICBmYy5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEp
:::CiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEgPSB0ay5FbnRyeShmYywgZm9u
:::dD1GVUVOVEVfVUksIHJlbGllZj0nZmxhdCcsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHR0aGlja25lc3M9MSkKICAgICAg
:::ICAgICAgc2VsZi5lbnRfY2FycGV0YS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3Rp
:::Y2t5PSdldycsIGlwYWR5PTQpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEu
:::aW5zZXJ0KDAsIEFKVVNURVNbJ2Rlc3Rpbm8nXSkKICAgICAgICAgICAgc2VsZi5i
:::dG5fY2FtYmlhciA9IHNlbGYuX2JvdG9uKGZjLCAnQ2FtYmlhci4uLicsIHNlbGYu
:::X2NhbWJpYXJfY2FycGV0YSkKICAgICAgICAgICAgc2VsZi5idG5fY2FtYmlhci5n
:::cmlkKHJvdz0wLCBjb2x1bW49MSwgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAg
:::ICAgICAgIHNlbGYuYnRuX2FicmlyID0gc2VsZi5fYm90b24oZmMsICdBYnJpcics
:::IHNlbGYuX2FicmlyX2Rlc3Rpbm8sIHdpZHRoPTUpCiAgICAgICAgICAgIHNlbGYu
:::YnRuX2FicmlyLmdyaWQocm93PTAsIGNvbHVtbj0yLCBwYWR4PSg2LCAwKSwgaXBh
:::ZHk9MykKCiAgICAgICAgICAgIHNlbGYudmFyX2VtYmViZXIgPSB0ay5Cb29sZWFu
:::VmFyKHZhbHVlPWJvb2woQUpVU1RFUy5nZXQoJ2VtYmViZXInLCBUcnVlKSkpCiAg
:::ICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIgPSB0ay5DaGVja2J1dHRvbigKICAg
:::ICAgICAgICAgICAgIGdmLCB0ZXh0PSdFbWJlYmVyIGNhcsOhdHVsYSwgYXJ0aXN0
:::YSB5IMOhbGJ1bScsCiAgICAgICAgICAgICAgICB2YXJpYWJsZT1zZWxmLnZhcl9l
:::bWJlYmVyLCBmb250PUZVRU5URV9VSSwgYW5jaG9yPSd3JywKICAgICAgICAgICAg
:::ICAgIHJlbGllZj0nZmxhdCcsIGhpZ2hsaWdodHRoaWNrbmVzcz0wLCBiZD0wKQog
:::ICAgICAgICAgICBzZWxmLmNoa19lbWJlYmVyLmdyaWQocm93PTMsIGNvbHVtbj0w
:::LCBjb2x1bW5zcGFuPTIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5PSgyLCA2KSkKCiAgICAgICAgICAg
:::ICMgLS0tIGdydXBvOiBlc3RpbWFjacOzbiAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGdlID0gdGsuTGFiZWxGcmFt
:::ZShtYXJjbywgdGV4dD0nRXN0aW1hY2nDs24nLCBmb250PUZVRU5URV9VSSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0x
:::KQogICAgICAgICAgICBnZS5ncmlkKHJvdz01LCBjb2x1bW49MCwgc3RpY2t5PSdl
:::dycsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2dlJ10gPSBnZQogICAg
:::ICAgICAgICBnZS5jb2x1bW5jb25maWd1cmUoMCwgd2VpZ2h0PTEpCiAgICAgICAg
:::ICAgIHNlbGYubGJsX2VzdGltYWNpb24gPSB0ay5MYWJlbCgKICAgICAgICAgICAg
:::ICAgIGdlLCB0ZXh0PSdJbnRyb2R1Y2UgdW5hIFVSTCB5IHB1bHNhIEVzdGltYXIu
:::JywKICAgICAgICAgICAgICAgIGZvbnQ9RlVFTlRFX1VJLCBhbmNob3I9J3cnKQog
:::ICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uLmdyaWQocm93PTAsIGNvbHVt
:::bj0wLCBzdGlja3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHBhZHg9OCwgcGFkeT02KQogICAgICAgICAgICBzZWxmLmJ0bl9lc3Rp
:::bWFyID0gc2VsZi5fYm90b24oZ2UsICdFc3RpbWFyIHRhbWFubycsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25f
:::ZXN0aW1hcikKICAgICAgICAgICAgc2VsZi5idG5fZXN0aW1hci5ncmlkKHJvdz0w
:::LCBjb2x1bW49MSwgc3RpY2t5PSdlJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHBhZHg9OCwgaXBhZHk9MykKCiAgICAgICAgICAgICMgLS0tIGJv
:::dG9uZXMgZ3JhbmRlcyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0KICAgICAgICAgICAgc2VsZi5idG5fZGVzY2FyZ2FyID0gc2VsZi5f
:::Ym90b24obWFyY28sICdEZXNjYXJnYXIgeSBjb252ZXJ0aXInLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25f
:::ZGVzY2FyZ2FyLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmdWVudGU9RlVFTlRFX0JUTl9HLCBhbHRvPTIpCiAgICAgICAgICAg
:::IHNlbGYuYnRuX2Rlc2Nhcmdhci5ncmlkKHJvdz02LCBjb2x1bW49MCwgc3RpY2t5
:::PSdldycsIHBhZHk9KDcsIDQpKQogICAgICAgICAgICBzZWxmLmJ0bl9jb21wcm9i
:::YXIgPSBzZWxmLl9ib3RvbigKICAgICAgICAgICAgICAgIG1hcmNvLCAnQ29tcHJv
:::YmFyIGNhbGlkYWQgZGUgbGEgY2FycGV0YScsCiAgICAgICAgICAgICAgICBzZWxm
:::Ll9hY2Npb25fY29tcHJvYmFyLCBmdWVudGU9RlVFTlRFX0JUTikKICAgICAgICAg
:::ICAgc2VsZi5idG5fY29tcHJvYmFyLmdyaWQocm93PTcsIGNvbHVtbj0wLCBzdGlj
:::a3k9J2V3JywgcGFkeT0zKQoKICAgICAgICAgICAgIyAtLS0gZXN0YWRvICsgYmFy
:::cmEgZGUgcHJvZ3Jlc28gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0K
:::ICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvID0gdGsuTGFiZWwobWFyY28sIHRl
:::eHQ9JycsIGZvbnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBhbmNob3I9J3cnKQogICAgICAgICAgICBzZWxmLmxibF9l
:::c3RhZG8uZ3JpZChyb3c9OCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PSg0
:::LCAwKSkKICAgICAgICAgICAgc2VsZi5iYXJyYSA9IHR0ay5Qcm9ncmVzc2JhcigK
:::ICAgICAgICAgICAgICAgIG1hcmNvLCBtYXhpbXVtPTEwMCwgc3R5bGU9J2d4Lkhv
:::cml6b250YWwuVFByb2dyZXNzYmFyJykKICAgICAgICAgICAgc2VsZi5iYXJyYS5n
:::cmlkKHJvdz05LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDIsIDQpKQoK
:::ICAgICAgICAgICAgIyAtLS0gcmVnaXN0cm8gKGxvZykgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2VsZi50
:::eHRfbG9nID0gU2Nyb2xsZWRUZXh0KG1hcmNvLCBmb250PUZVRU5URV9MT0csIGhl
:::aWdodD0xMCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHJlbGllZj0nZmxhdCcsIGJkPTAsIHdyYXA9J3dvcmQnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RhdGU9J2Rpc2FibGVkJykKICAg
:::ICAgICAgICAgc2VsZi50eHRfbG9nLmdyaWQocm93PTEwLCBjb2x1bW49MCwgc3Rp
:::Y2t5PSduc2V3JykKICAgICAgICAgICAgbWFyY28ucm93Y29uZmlndXJlKDEwLCB3
:::ZWlnaHQ9MSkKICAgICAgICAgICAgZm9yIHRhZywgY29uZiBpbiAoCiAgICAgICAg
:::ICAgICAgICAgICAgKCdpbmZvJywge30pLAogICAgICAgICAgICAgICAgICAgICgn
:::Z3JpcycsIHt9KSwKICAgICAgICAgICAgICAgICAgICAoJ3RpdHVsbycsIHt9KSwK
:::ICAgICAgICAgICAgICAgICAgICAoJ29rJywge30pLAogICAgICAgICAgICAgICAg
:::ICAgICgnYXZpc28nLCB7fSksCiAgICAgICAgICAgICAgICAgICAgKCdlcnJvcics
:::IHt9KSk6CiAgICAgICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3Vy
:::ZSh0YWcsIGNvbmYpCgogICAgICAgICAgICAjIHNpbmNyb25pemFyIHZhbG9yZXMg
:::Z3VhcmRhZG9zCiAgICAgICAgICAgIGZtdCA9IEFKVVNURVMuZ2V0KCdmb3JtYXRv
:::JywgJ0FBQycpCiAgICAgICAgICAgIGlmIGZtdCBub3QgaW4gRk9STUFUT1M6CiAg
:::ICAgICAgICAgICAgICBmbXQgPSAnQUFDJwogICAgICAgICAgICBzZWxmLmNtYl9m
:::b3JtYXRvLnNldChGT1JNQVRPU1tmbXRdWyd0ZXh0byddKQogICAgICAgICAgICBz
:::ZWxmLl9yZWNhcmdhcl9jYWxpZGFkZXMoZm10LCBBSlVTVEVTLmdldCgnY2FsaWRh
:::ZCcpKQogICAgICAgICAgICAjIHYyLjI5OiBRVUlUQURPIGVsIGRlc3BsZWdhYmxl
:::IGRlIGNvb2tpZXMgKHNpIGVuIGFqdXN0ZXMuanNvbgogICAgICAgICAgICAjIHF1
:::ZWTDsyB1biBuYXZlZ2Fkb3IgZ3VhcmRhZG8gZGUgdmVyc2lvbmVzIGFudGVyaW9y
:::ZXMsCiAgICAgICAgICAgICMgX2FudGlfYm90IGxvIHNpZ3VlIHVzYW5kbyBlbiBz
:::aWxlbmNpbykKICAgICAgICAgICAgIyByZWdpc3RyYXIgY29tYm9ib3ggdHRrIChl
:::bCBpbnZlbnRhcmlvIGRlIGZ1ZW50ZXMgbG9zIHNhbHRhKQogICAgICAgICAgICBz
:::ZWxmLl9yZWdfZiArPSBbKHcsICd1aScpIGZvciB3IGluCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAoc2VsZi5jbWJfdGVtYSwgc2VsZi5jbWJfZm9ybWF0bywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkKV0K
:::ICAgICAgICAgICAgIyB2Mi4yNjogaW52ZW50YXJpbyBkZSBmdWVudGVzIGRlIGxh
:::IHZlbnRhbmEgcHJpbmNpcGFsCiAgICAgICAgICAgIHNlbGYuX3JlZ2lzdHJhcl9m
:::dWVudGVzKCkKICAgICAgICAgICAgIyB2Mi4yNzogcmVjdXBlcmFyIGVsIGVzdGFk
:::byBndWFyZGFkbyBkZWwgYnVzY2Fkb3IKICAgICAgICAgICAgc2VsZi5fdmVyX2J1
:::c2NhZG9yKG5vdCBBSlVTVEVTLmdldCgnYnVzY2Fkb3Jfb2N1bHRvJywgRmFsc2Up
:::KQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSBoZWxwZXJzIHdpZGdldHMKICAgICAgICBkZWYgX2JvdG9u
:::KHNlbGYsIHBhZHJlLCB0ZXh0bywgY21kLCB3aWR0aD1Ob25lLCBmdWVudGU9Tm9u
:::ZSwKICAgICAgICAgICAgICAgICAgIGFsdG89MSk6CiAgICAgICAgICAgIGlmIGZ1
:::ZW50ZSBpcyBOb25lOgogICAgICAgICAgICAgICAgZnVlbnRlID0gc2VsZi5fZnUo
:::J2J0bicpCiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0K
:::ICAgICAgICAgICAgIyB2Mi4zMTogbG9zIGJvdG9uZXMgbmFjZW4gWUEgY29uIHN1
:::IHBhbGV0YSBjb21wbGV0YSBkZWwgdGVtYS4KICAgICAgICAgICAgIyBBbnRlcyBz
:::ZSBjcmVhYmFuIGNvbiBsb3MgY29sb3JlcyBkZWwgc2lzdGVtYSAoZ3JpcyBjbGFy
:::bykgeQogICAgICAgICAgICAjIGRlcGVuZGlhbiBkZSBxdWUgX2FwbGljYXJfdGVt
:::YSBwYXNhcmEgZGVzcHVlczogZW4gbGEgdmVudGFuYQogICAgICAgICAgICAjIGRl
:::IE9wY2lvbmVzIG5vIHBhc2FiYSwgeSBsb3MgZW5sYWNlcyBFbnRlci9MZWF2ZSBh
:::IG1hbm8gbG9zCiAgICAgICAgICAgICMgZGVqYWJhbiB0ZcOxaWRvcyBkZWwgY29s
:::b3IgZGVsIHRlbWEgcGFyYSBzaWVtcHJlICh5IGNvbiBsYQogICAgICAgICAgICAj
:::IGxldHJhIGVuIGVsIGNvbG9yIGRlbCBzaXN0ZW1hOiBuZWdybyBzb2JyZSBjYXNp
:::IG5lZ3JvLCBlbAogICAgICAgICAgICAjIGJvdG9uIMKrc2UgcXVlZGFiYSBuZWdy
:::b8K7IGFsIHBhc2FyIGVsIHJhdMOzbikuCiAgICAgICAgICAgIGIgPSB0ay5CdXR0
:::b24ocGFkcmUsIHRleHQ9dGV4dG8sIGNvbW1hbmQ9Y21kLCBmb250PWZ1ZW50ZSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQnLCBiZD0wLCBj
:::dXJzb3I9J2hhbmQyJywgaGVpZ2h0PWFsdG8sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgYmc9dFsnYm90b24nXSwgZmc9dFsnYm90b25fdHh0J10sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgYWN0aXZlYmFja2dyb3VuZD10Wydib3Rvbl9hY3Qn
:::XSwKICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRb
:::J2JvdG9uX3R4dCddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGRpc2FibGVk
:::Zm9yZWdyb3VuZD10Wyd0ZXh0bzInXSwgdGFrZWZvY3VzPTApCiAgICAgICAgICAg
:::IGlmIHdpZHRoOgogICAgICAgICAgICAgICAgYi5jb25maWd1cmUod2lkdGg9d2lk
:::dGgpCiAgICAgICAgICAgICMgdjIuMzE6IFNJTiBlbmxhY2VzIDxFbnRlcj4vPExl
:::YXZlPiBhIG1hbm8uIEVsIHByb3BpbwogICAgICAgICAgICAjIHRrLkJ1dHRvbiBt
:::dWVzdHJhIGFjdGl2ZWJhY2tncm91bmQgYWwgcGFzYXIgZWwgcmF0w7NuIHkKICAg
:::ICAgICAgICAgIyBSRVNUQVVSQSBlbCBjb2xvciBub3JtYWwgYWwgc2FsaXIgKGxv
:::IGhhY2UgVGssIG5vIHNlIG9sdmlkYQogICAgICAgICAgICAjIG5pIHNlIHF1ZWRh
:::IGEgbWVkaWFzKS4gTG9zIGVubGFjZXMgYSBtYW5vIGRlIGFudGVzIGVyYW4gbGEK
:::ICAgICAgICAgICAgIyBjYXVzYSBkZSBxdWUgbG9zIGJvdG9uZXMgwqtzZSBxdWVk
:::YXJhbiBuZWdyb3PCuyB0cmFzIHBhc2FyCiAgICAgICAgICAgICMgZWwgcmF0w7Nu
:::IHBvciBlbmNpbWEuCiAgICAgICAgICAgIHNlbGYuX2J0bnMuYXBwZW5kKGIpCiAg
:::ICAgICAgICAgIHJldHVybiBiCgogICAgICAgIGRlZiBfcG9uZXJfcGxhY2Vob2xk
:::ZXIoc2VsZik6CiAgICAgICAgICAgIGlmIG5vdCBzZWxmLmVudF91cmwuZ2V0KCk6
:::CiAgICAgICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IFRydWUKICAg
:::ICAgICAgICAgICAgIHNlbGYuZW50X3VybC5pbnNlcnQoMCwgUExBQ0VIT0xERVJf
:::VVJMKQoKICAgICAgICBkZWYgX2xpbXBpYXJfdXJsKHNlbGYpOgogICAgICAgICAg
:::ICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxm
:::LmVudF91cmwuZm9jdXNfc2V0KCkKCiAgICAgICAgZGVmIF9wZWdhcl91cmwoc2Vs
:::Zik6CiAgICAgICAgICAgICIiInYyLjEyOiBwZWdhIGVuIGVsIGNhbXBvIGxhIFVS
:::TCBjb3BpYWRhIGFsIHBvcnRhcGFwZWxlcy4KICAgICAgICAgICAgU2kgZWwgcG9y
:::dGFwYXBlbGVzIHRyYWUgdGV4dG8gY29uIHVuIGVubGFjZSBkZW50cm8gKHAuIGVq
:::LgogICAgICAgICAgICAnbWlyYSBlc3RvIGh0dHBzOi8vLi4uJyksIHNlIHF1ZWRh
:::IHNvbG8gY29uIGVsIGVubGFjZS4iIiIKICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgdGV4dG8gPSAoc2VsZi5jbGlwYm9hcmRfZ2V0KCkgb3IgJycpLnN0
:::cmlwKCkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::ICAgIHRleHRvID0gJycKICAgICAgICAgICAgaWYgbm90IHRleHRvOgogICAgICAg
:::ICAgICAgICAgc2VsZi5fbG9nKCdFbCBwb3J0YXBhcGVsZXMgZXN0w6EgdmFjw61v
:::IG8gbm8gdGllbmUgdGV4dG8uJywKICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::YXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIG0gPSBy
:::ZS5zZWFyY2gocidodHRwcz86Ly9bXlxzIlwnXSsnLCB0ZXh0bywgcmUuSSkKICAg
:::ICAgICAgICAgaWYgbToKICAgICAgICAgICAgICAgIHRleHRvID0gbS5ncm91cCgw
:::KQogICAgICAgICAgICBzZWxmLmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAg
:::ICAgICAgICBzZWxmLmVudF91cmwuaW5zZXJ0KDAsIHRleHRvKQogICAgICAgICAg
:::ICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYu
:::X3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCiAgICAgICAgICAgIHNlbGYuZW50X3Vy
:::bC5mb2N1c19zZXQoKQoKICAgICAgICBkZWYgX3Jlc2V0X3VybChzZWxmKToKICAg
:::ICAgICAgICAgIiIiRGVqYSBlbCBjYW1wbyBkZSBVUkwgdmFjw61vIGNvbiBzdSBw
:::bGFjZWhvbGRlciAodHJhcyB1biDDqXhpdG8pLiIiIgogICAgICAgICAgICBzZWxm
:::LmVudF91cmwuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLl9lbl9w
:::bGFjZWhvbGRlciA9IFRydWUKICAgICAgICAgICAgc2VsZi5fcG9uZXJfcGxhY2Vo
:::b2xkZXIoKQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIo
:::KQoKICAgICAgICAjIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBi
:::w7pzcXVlZGEgKHYyLjI2KQogICAgICAgIGRlZiBfcG9uZXJfcGhfYnVzcShzZWxm
:::KToKICAgICAgICAgICAgaWYgbm90IHNlbGYuZW50X2J1c3EuZ2V0KCk6CiAgICAg
:::ICAgICAgICAgICBzZWxmLl9lbl9waF9idXNxID0gVHJ1ZQogICAgICAgICAgICAg
:::ICAgc2VsZi5lbnRfYnVzcS5pbnNlcnQoMCwgUExBQ0VIT0xERVJfQlVTUSkKICAg
:::ICAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9waF9idXNxKCkKCiAgICAgICAg
:::ZGVmIF9yZWZyZXNjYXJfcGhfYnVzcShzZWxmKToKICAgICAgICAgICAgdCA9IFRF
:::TUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICBpZiBnZXRhdHRyKHNl
:::bGYsICdfZW5fcGhfYnVzcScsIEZhbHNlKToKICAgICAgICAgICAgICAgIHNlbGYu
:::ZW50X2J1c3EuY29uZmlndXJlKGZnPXRbJ3BsYWNlaG9sZGVyJ10pCiAgICAgICAg
:::ICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLmVudF9idXNxLmNvbmZpZ3Vy
:::ZShmZz10Wyd0ZXh0byddKQoKICAgICAgICBkZWYgX2xpbXBpYXJfYnVzcShzZWxm
:::KToKICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5kZWxldGUoMCwgJ2VuZCcpCiAg
:::ICAgICAgICAgIHNlbGYuX2VuX3BoX2J1c3EgPSBGYWxzZQogICAgICAgICAgICBz
:::ZWxmLl9yZWZyZXNjYXJfcGhfYnVzcSgpCiAgICAgICAgICAgIHNlbGYuZW50X2J1
:::c3EuZm9jdXNfc2V0KCkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tIGNv
:::bGFwc2FyIGVsIGJ1c2NhZG9yICh2Mi4yNykKICAgICAgICBkZWYgX3Zlcl9idXNj
:::YWRvcihzZWxmLCB2aXNpYmxlKToKICAgICAgICAgICAgIiIiTXVlc3RyYSB1IG9j
:::dWx0YSBlbCBncnVwbyBkZWwgYnVzY2Fkb3IgZGUgY2FuY2lvbmVzLgogICAgICAg
:::ICAgICBncmlkX3JlbW92ZSByZWN1ZXJkYSBsYSBwb3NpY2lvbiwgYXNpIHF1ZSBn
:::cmlkKCkgbGEgcmVzdGF1cmEKICAgICAgICAgICAgdGFsIGN1YWwgYWwgdm9sdmVy
:::IGEgbW9zdHJhcmxvLiBFbCBlc3RhZG8gc2UgZ3VhcmRhIGVuCiAgICAgICAgICAg
:::IGFqdXN0ZXMuanNvbiAoYnVzY2Fkb3Jfb2N1bHRvKS4iIiIKICAgICAgICAgICAg
:::Z2IgPSBzZWxmLl93Zy5nZXQoJ2diJykKICAgICAgICAgICAgaWYgZ2IgaXMgTm9u
:::ZToKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBpZiB2aXNpYmxl
:::OgogICAgICAgICAgICAgICAgZ2IuZ3JpZCgpCiAgICAgICAgICAgICAgICBzZWxm
:::LmJ0bl9idXNxX3RvZ2dsZS5jb25maWd1cmUodGV4dD0nT2N1bHRhciBidXNjYWRv
:::cicpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBnYi5ncmlkX3Jl
:::bW92ZSgpCiAgICAgICAgICAgICAgICBzZWxmLmJ0bl9idXNxX3RvZ2dsZS5jb25m
:::aWd1cmUodGV4dD0nTW9zdHJhciBidXNjYWRvcicpCgogICAgICAgIGRlZiBfYWx0
:::ZXJuYXJfYnVzY2Fkb3Ioc2VsZik6CiAgICAgICAgICAgIG9jdWx0YXIgPSBub3Qg
:::Ym9vbChBSlVTVEVTLmdldCgnYnVzY2Fkb3Jfb2N1bHRvJywgRmFsc2UpKQogICAg
:::ICAgICAgICBBSlVTVEVTWydidXNjYWRvcl9vY3VsdG8nXSA9IG9jdWx0YXIKICAg
:::ICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAgICAgc2VsZi5fdmVy
:::X2J1c2NhZG9yKG5vdCBvY3VsdGFyKQoKICAgICAgICBkZWYgX29uX2J1c3FfaW4o
:::c2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGlmIGdldGF0dHIoc2VsZiwgJ19l
:::bl9waF9idXNxJywgRmFsc2UpOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfYnVz
:::cS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgICAgICBzZWxmLl9lbl9waF9i
:::dXNxID0gRmFsc2UKICAgICAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9waF9i
:::dXNxKCkKCiAgICAgICAgZGVmIF9vbl9idXNxX291dChzZWxmLCBfZT1Ob25lKToK
:::ICAgICAgICAgICAgaWYgbm90IHNlbGYuZW50X2J1c3EuZ2V0KCk6CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9lbl9waF9idXNxID0gVHJ1ZQogICAgICAgICAgICAgICAg
:::c2VsZi5fcG9uZXJfcGhfYnVzcSgpCgogICAgICAgIGRlZiBfYnVzcXVlZGFfdmFs
:::aWRhKHNlbGYpOgogICAgICAgICAgICBpZiBnZXRhdHRyKHNlbGYsICdfZW5fcGhf
:::YnVzcScsIEZhbHNlKToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRXNjcmli
:::ZSBhbnRlcyBlbCBub21icmUgZGUgbGEgY2FuY2nDs24gYSAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2J1c2Nhci4nLCAnYXZpc28nKQogICAgICAgICAgICAg
:::ICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgcSA9IHNlbGYuZW50X2J1c3EuZ2V0
:::KCkuc3RyaXAoKQogICAgICAgICAgICBpZiBub3QgcToKICAgICAgICAgICAgICAg
:::IHNlbGYuX2xvZygnTGEgYsO6c3F1ZWRhIGVzdMOhIHZhY8OtYS4nLCAnYXZpc28n
:::KQogICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgcmV0dXJu
:::IHEKCiAgICAgICAgZGVmIF9hY2Npb25fYnVzY2FyKHNlbGYpOgogICAgICAgICAg
:::ICBxID0gc2VsZi5fYnVzcXVlZGFfdmFsaWRhKCkKICAgICAgICAgICAgaWYgbm90
:::IHE6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5fZ3Vh
:::cmRhcigpCiAgICAgICAgICAgICMgdjIuMzA6IGxhIGJ1c3F1ZWRhIHZ1ZWx2ZSBh
:::IG5lY2VzaXRhciB5dC1kbHAgKGVzIGxhIGJ1c3F1ZWRhCiAgICAgICAgICAgICMg
:::RVhBQ1RBIGRlIGxhIHYyLjI3OiB2aWEgd2ViIGRlIE11c2ljLCBubyBsYSBBUEkg
:::aW50ZXJuYSkKICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVq
:::ZWN1dGEgZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdpbnN0YWxhZG9y
:::IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19idXNjYXIs
:::IHsncSc6IHF9LAogICAgICAgICAgICAgICAgICAgICAgICAgICdCdXNjYW5kbyBl
:::biBZb3VUdWJlIE11c2ljLi4uJywgJ2J1c3F1ZWRhJykKCiAgICAgICAgZGVmIF9o
:::aWxvX2J1c2NhcihzZWxmLCBjZmcpOgogICAgICAgICAgICAiIiJ2Mi4zMDogbGEg
:::YnVzcXVlZGEgdnVlbHZlIGEgc2VyIEVYQUNUQU1FTlRFIGxhIGRlIGxhIHYyLjI3
:::LAogICAgICAgICAgICBsYSBxdWUgZWwgdXN1YXJpbyBkaW8gcG9yIGJ1ZW5hIChs
:::YXMgcnV0YXMgcmFwaWRhcyBwb3IgbGEgQVBJCiAgICAgICAgICAgIGludGVybmEg
:::ZGUgbGEgdjIuMjgvMjkgdHJhaWFuIHJlc3VsdGFkb3MgcXVlIG5vIGVyYW4gbG9z
:::IGRlCiAgICAgICAgICAgIE11c2ljKS4gQnVzY2EgQ0FOQ0lPTkVTIGVuIFlvdVR1
:::YmUgTXVzaWMgKG11c2ljLnlvdXR1YmUuY29tCiAgICAgICAgICAgIGNvbiBlbCBm
:::aWx0cm8gb2ZpY2lhbCDCq0NhbmNpb25lc8K7LCB1bmEgc29sYSBwZXRpY2lvbiBw
:::bGFuYSBkZQogICAgICAgICAgICB5dC1kbHApIHkgcHVibGljYSAoJ3Jlc3VsdGFk
:::b3MnLCBpdGVtcywgY29uc3VsdGEpLiBTaSBNdXNpYwogICAgICAgICAgICBubyBy
:::ZXNwb25kZSBvIG5vIHRyYWUgbmFkYSwgcmVpbnRlbnRhIGVuIFlvdVR1YmUgKHl0
:::c2VhcmNoKQogICAgICAgICAgICBwYXJhIG5vIGRlamFyIGFsIHVzdWFyaW8gc2lu
:::IHJlc3VsdGFkb3MuCiAgICAgICAgICAgIElNUE9SVEFOVEU6IFNJRU1QUkUgdGVy
:::bWluYSBwb25pZW5kbyAoJ2ZpbicsJ2J1c3F1ZWRhJywuLi4pCiAgICAgICAgICAg
:::IGVuIGxhIGNvbGEgKGdhcmFudGlhIGRlIGxhIHYyLjI4OiBzaW4gZXNlICdmaW4n
:::IGxvcyBib3RvbmVzCiAgICAgICAgICAgIGRlIGJ1c3F1ZWRhIHF1ZWRhcmlhbiBi
:::bG9xdWVhZG9zIHBhcmEgc2llbXByZSkuIiIiCiAgICAgICAgICAgIGNvbGEgPSBz
:::ZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAg
:::ICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAg
:::IHEgPSBzdHIoY2ZnWydxJ10pCiAgICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1
:::ZSwgJ25vX3dhcm5pbmdzJzogVHJ1ZSwKICAgICAgICAgICAgICAgICAnZXh0cmFj
:::dF9mbGF0JzogVHJ1ZSwgJ3NvY2tldF90aW1lb3V0JzogMzAsCiAgICAgICAgICAg
:::ICAgICAgJ2xvZ2dlcic6IFJFR0lTVFJPLCAnc2tpcF9kb3dubG9hZCc6IFRydWV9
:::CiAgICAgICAgICAgIF9hbnRpX2JvdChvKQogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICBpdGVtcyA9IFtdCiAgICAgICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICAgICAgbG9nKCdCdXNjYW5kbyDCqycgKyBxWzo2MF0gKyAnwrsg
:::ZW4gWW91VHViZSBNdXNpYy4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgICdn
:::cmlzJykKICAgICAgICAgICAgICAgICAgICB1cmxfbSA9ICgnaHR0cHM6Ly9tdXNp
:::Yy55b3V0dWJlLmNvbS9zZWFyY2g/cT0nCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgKyBxdW90ZV9wbHVzKHEpICsgJyZzcD0nICsgU1BfQ0FOQ0lPTkVTX1lU
:::TSkKICAgICAgICAgICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykg
:::YXMgeWRsOgogICAgICAgICAgICAgICAgICAgICAgICBpbmZvID0geWRsLmV4dHJh
:::Y3RfaW5mbyh1cmxfbSwgZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgICAgICAg
:::ICAgaXRlbXMgPSBfaXRlbXNfZGVfYnVzcXVlZGEoaW5mbykKICAgICAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgICAgICBs
:::b2coJ1lvdVR1YmUgTXVzaWMgbm8gcmVzcG9uZGnDsyAoJwogICAgICAgICAgICAg
:::ICAgICAgICAgICArIHNlbGYuX21zZ19lcnJvcihlKVs6OTBdICsgJykuJywgJ2F2
:::aXNvJykKICAgICAgICAgICAgICAgIGlmIG5vdCBpdGVtczoKICAgICAgICAgICAg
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
:::ICAgICAgICAgICAgICAgICAgICAgICdiw7pzcXVlZGE6IGVzcGVyYSB1bm9zIG1p
:::bnV0b3MgeSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3Z1ZWx2
:::ZSBhIGludGVudGFybG8uJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgICAgICAjIHYyLjI3OiByZWxsZW5hciBlbCBjYW5hbCBx
:::dWUgbGEgYsO6c3F1ZWRhIHBsYW5hIGRlCiAgICAgICAgICAgICAgICAgICAgIyBN
:::dXNpYyBubyB0cmFlIChvZW1iZWQgcMO6YmxpY28sIGVuIHBhcmFsZWxvLAogICAg
:::ICAgICAgICAgICAgICAgICMgYmVzdC1lZmZvcnQ6IHNpIGZhbGxhLCBsYSBmaWxh
:::IHF1ZWRhIGNvbiDCq+KAlMK7KQogICAgICAgICAgICAgICAgICAgIGlmIGFueShu
:::b3QgaXRbJ2NhbmFsJ10gZm9yIGl0IGluIGl0ZW1zKToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgX2NvbXBsZXRhcl9jYW5hbGVzKGl0ZW1zWzoxMl0pCiAgICAgICAg
:::ICAgICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBpdGVtc1s6MTJdLCBxKSkK
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOiAgIyBuYWRhIGRlYmUg
:::ZGVqYXIgbGEgVUkgY29sZ2FkYQogICAgICAgICAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgJ0Vycm9yIGluZXNwZXJhZG8g
:::ZW4gbGEgYsO6c3F1ZWRhOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICsgc2VsZi5fbXNnX2Vycm9yKGUpLCAnZXJyb3InKSkKICAgICAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ3Jlc3VsdGFkb3MnLCBbXSwgcSkpCiAgICAgICAgICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MK
:::ICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::ZmluJywgJ2J1c3F1ZWRhJywgVHJ1ZSwgJycpKQoKICAgICAgICBkZWYgX21vc3Ry
:::YXJfcmVzdWx0YWRvcyhzZWxmLCBpdGVtcywgY29uc3VsdGEpOgogICAgICAgICAg
:::ICAjIHYyLjI3OiBzaSBlbCBidXNjYWRvciBlc3RhYmEgY29sYXBzYWRvLCBzZSB2
:::dWVsdmUgYSBtb3N0cmFyCiAgICAgICAgICAgIGlmIGl0ZW1zIGFuZCBBSlVTVEVT
:::LmdldCgnYnVzY2Fkb3Jfb2N1bHRvJyk6CiAgICAgICAgICAgICAgICBBSlVTVEVT
:::WydidXNjYWRvcl9vY3VsdG8nXSA9IEZhbHNlCiAgICAgICAgICAgICAgICBndWFy
:::ZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICAgICAgc2VsZi5fdmVyX2J1c2NhZG9y
:::KFRydWUpCiAgICAgICAgICAgIHNlbGYuX3Jlc3VsdGFkb3NfYnVzcSA9IGl0ZW1z
:::CiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuZGVsZXRlKCpzZWxmLnRydl9idXNx
:::LmdldF9jaGlsZHJlbigpKQogICAgICAgICAgICBmb3IgaSwgaXQgaW4gZW51bWVy
:::YXRlKGl0ZW1zKToKICAgICAgICAgICAgICAgIGR1ciA9IGZtdF90aWVtKGl0Wydk
:::dXInXSkgaWYgaXQuZ2V0KCdkdXInKSBlbHNlICfigJQnCiAgICAgICAgICAgICAg
:::ICBzZWxmLnRydl9idXNxLmluc2VydCgnJywgJ2VuZCcsIGlpZD1zdHIoaSksCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB2YWx1ZXM9KGl0Lmdl
:::dCgndGl0dWxvJywgJz8nKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgaXQuZ2V0KCdjYW5hbCcpIG9yICfigJQnLCBkdXIpKQog
:::ICAgICAgICAgICBpZiBpdGVtczoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZyhm
:::J3tsZW4oaXRlbXMpfSByZXN1bHRhZG9zIHBhcmEgwqt7Y29uc3VsdGF9wrs6ICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnc2VsZWNjaW9uYSB1bmEgKG8gdmFy
:::aWFzIGNvbiBDdHJsK2NsaWMpIHkgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdwdWxzYSDCq0Rlc2NhcmdhciBzZWxlY2Npb25hZGFzwrsuIERvYmxlIGNsaWMg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICdwb25lIGxhIFVSTCBhcnJpYmEg
:::eSBNQU5Uw4lOIGVsIGNsaWMgMyBzICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnc29icmUgdW5hIGZpbGEgcGFyYSBhYnJpcmxhIGVuIHR1IG5hdmVnYWRvci4n
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICdvaycpCiAgICAgICAgICAgICAg
:::ICBzZWxmLnRydl9idXNxLnNlbGVjdGlvbl9zZXQoJzAnKQogICAgICAgICAgICBl
:::bHNlOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdTaW4gcmVzdWx0YWRvcy4g
:::UHJ1ZWJhIGNvbiBvdHJhcyBwYWxhYnJhcy4nLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdhdmlzbycpCgogICAgICAgIGRlZiBfZmlsYXNfc2VsZWNjaW9uYWRh
:::cyhzZWxmKToKICAgICAgICAgICAgIiIiVVJMcyBkZSBsYXMgZmlsYXMgZWxlZ2lk
:::YXMgZGVsIGFyYm9sIGRlIGJ1c3F1ZWRhLiIiIgogICAgICAgICAgICB1cmxzID0g
:::W10KICAgICAgICAgICAgZm9yIGlpZCBpbiBzZWxmLnRydl9idXNxLnNlbGVjdGlv
:::bigpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHVy
:::bHMuYXBwZW5kKHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtpbnQoaWlkKV1bJ3VybCdd
:::KQogICAgICAgICAgICAgICAgZXhjZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwg
:::VmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAg
:::ICByZXR1cm4gdXJscwoKICAgICAgICBkZWYgX2FjY2lvbl9kZXNjX3NlbGVjY2lv
:::bihzZWxmKToKICAgICAgICAgICAgdXJscyA9IHNlbGYuX2ZpbGFzX3NlbGVjY2lv
:::bmFkYXMoKQogICAgICAgICAgICBpZiBub3QgdXJsczoKICAgICAgICAgICAgICAg
:::IHNlbGYuX2xvZygnU2VsZWNjaW9uYSBhbnRlcyB1bmEgY2FuY2nDs24gZGUgbGEg
:::bGlzdGEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICcoQ3RybCtjbGljIHBh
:::cmEgdmFyaWFzKS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuCiAg
:::ICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBpZiBZVF9ETFAg
:::aXMgTm9uZToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygneXQtZGxwIG5vIGVz
:::dMOhIGluc3RhbGFkby4gRWplY3V0YSBlbCAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2luc3RhbGFkb3IgcGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgbiA9IGxlbih1cmxzKQog
:::ICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fZGVzY2FyZ2FyLCB7
:::J2xvdGUnOiB1cmxzfSwKICAgICAgICAgICAgICAgICAgICAgICAgICBmJ0Rlc2Nh
:::cmdhbmRvIHtufSBjYW5jacOzbihlcykgZGUgbGEgYsO6c3F1ZWRhLi4uJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnZGVzY2FyZ2EnKQoKICAgICAgICBkZWYg
:::X2FjY2lvbl91c2FyX3Jlc3VsdGFkbyhzZWxmLCBfZT1Ob25lKToKICAgICAgICAg
:::ICAgc2VsID0gc2VsZi50cnZfYnVzcS5zZWxlY3Rpb24oKQogICAgICAgICAgICBp
:::ZiBub3Qgc2VsOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdTZWxlY2Npb25h
:::IHVuYSBjYW5jacOzbiBkZSBsYSBsaXN0YSBwcmltZXJvLicsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpdCA9IHNlbGYuX3Jlc3Vs
:::dGFkb3NfYnVzcVtpbnQoc2VsWzBdKV0KICAgICAgICAgICAgZXhjZXB0IChLZXlF
:::cnJvciwgSW5kZXhFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykK
:::ICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmluc2VydCgwLCBpdFsndXJsJ10pCiAg
:::ICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gRmFsc2UKICAgICAgICAg
:::ICAgc2VsZi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2Vs
:::Zi5fbG9nKCdVUkwgcHVlc3RhOiAnICsgc3RyKGl0LmdldCgndGl0dWxvJykgb3Ig
:::JycpLCAnZ3JpcycpCgogICAgICAgIGRlZiBfb25fZG9ibGVfY2xpY2tfcmVzKHNl
:::bGYsIF9lPU5vbmUpOgogICAgICAgICAgICBzZWxmLl9hY2Npb25fdXNhcl9yZXN1
:::bHRhZG8oKQoKICAgICAgICAjIC0tLS0tLS0tIG1hbnRlbmVyIGVsIGNsaWMgMyBz
:::IC0+IGFicmlyIGVuIGVsIG5hdmVnYWRvciAodjIuMjgpCiAgICAgICAgZGVmIF9v
:::bl9wcmVzc19yZXMoc2VsZiwgZSk6CiAgICAgICAgICAgICIiIkNsaWNrIGl6cXVp
:::ZXJkbyBQVUxTQURPIHNvYnJlIHVuYSBmaWxhOiBhcnJhbmNhIGxhIGN1ZW50YQog
:::ICAgICAgICAgICBhdHJhcyBkZSAzIHMuIEFsIHNvbHRhciBhbnRlcyBkZSB0aWVt
:::cG8gc2UgY2FuY2VsYS4iIiIKICAgICAgICAgICAgc2VsZi5fY2FuY2VsYXJfbWFu
:::dGVuZXIoKQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAjIGlkZW50
:::aWZ5KCdyZWdpb24nLCAuLi4pIGRldnVlbHZlIGVsIFRFWFRPICdjZWxsJy8naGVh
:::ZGluZycKICAgICAgICAgICAgICAgIHJlZ2lvbiA9IHNlbGYudHJ2X2J1c3EuaWRl
:::bnRpZnkoJ3JlZ2lvbicsIGUueCwgZS55KQogICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIGlpZCA9
:::IHNlbGYudHJ2X2J1c3EuaWRlbnRpZnlfcm93KGUueSkKICAgICAgICAgICAgaWYg
:::cmVnaW9uICE9ICdjZWxsJyBvciBub3QgaWlkOgogICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGl0ID0gc2VsZi5f
:::cmVzdWx0YWRvc19idXNxW2ludChpaWQpXQogICAgICAgICAgICBleGNlcHQgKEtl
:::eUVycm9yLCBJbmRleEVycm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAg
:::IHJldHVybgogICAgICAgICAgICB1cmwgPSBzdHIoaXQuZ2V0KCd1cmwnKSBvciAn
:::JykKICAgICAgICAgICAgaWYgbm90IHVybC5zdGFydHN3aXRoKCdodHRwJyk6CiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5faG9sZF9paWQg
:::PSBpaWQKICAgICAgICAgICAgc2VsZi5faG9sZF91cmwgPSB1cmwKICAgICAgICAg
:::ICAgc2VsZi5faG9sZF90aXR1bG8gPSBzdHIoaXQuZ2V0KCd0aXR1bG8nKSBvciAn
:::JykKICAgICAgICAgICAgc2VsZi5faG9sZF9tcyA9IDAKICAgICAgICAgICAgIyB2
:::Mi4yOTogZWwgb2JqZXRpdm8gZGUgMyBzIHNlIG1pZGUgZW4gUkVMT0ogUkVBTCAo
:::bW9ub3TDs25pY28pOgogICAgICAgICAgICAjIHNpIGxhIGludGVyZmF6IHZhIGNh
:::cmdhZGEgeSBsb3MgdGljcyBsbGVnYW4gdGFyZGUsIGxhIGJhcnJhCiAgICAgICAg
:::ICAgICMgc2UgZGlidWphIHNlZ8O6biBlbCB0aWVtcG8gcmVhbG1lbnRlIHBhc2Fk
:::byB5IGxhIGNhbmNpw7NuIHNlCiAgICAgICAgICAgICMgYWJyZSBhIGxvcyAzIHMg
:::ZGUgdmVyZGFkLCBubyBhIGxvcyA2MCB0aWNzCiAgICAgICAgICAgIHNlbGYuX2hv
:::bGRfaW5pID0gdGltZS5tb25vdG9uaWMoKQogICAgICAgICAgICBzZWxmLl9ob2xk
:::X3F1ZWRhbl91bHQgPSBOb25lCiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZv
:::ID0gVHJ1ZQogICAgICAgICAgICAjIHYyLjI5OiBiYXJyYSBkZSBwcm9ncmVzbyBF
:::TkNJTUEgZGUgbGEgZmlsYSBwdWxzYWRhLCBkZWwKICAgICAgICAgICAgIyBjb2xv
:::ciBkZWwgdGVtYSAobmVncm8gY2xhcm8gLyBibGFuY28gb3NjdXJvIC8gcm9qbyBB
:::bGFucyksCiAgICAgICAgICAgICMgcXVlIGNyZWNlIGhhc3RhIGVsIGFuY2hvIGRl
:::IGxhIGZpbGEgZW4gbG9zIDMgcwogICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93
:::ID0gTm9uZQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBiYm94ID0g
:::c2VsZi50cnZfYnVzcS5iYm94KGlpZCkgICMgKHgsIHksIGFuY2hvLCBhbHRvKQog
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgYmJv
:::eCA9IE5vbmUKICAgICAgICAgICAgaWYgYmJveCBhbmQgbGVuKGJib3gpID09IDQ6
:::CiAgICAgICAgICAgICAgICBzZWxmLl9ob2xkX2Jhcl93ID0gaW50KGJib3hbMl0p
:::CiAgICAgICAgICAgICAgICAjIGp1c3RvIEVOQ0lNQSBkZSBsYSBmaWxhIChib3Jk
:::ZSBzdXBlcmlvcik6IGFzw60gZWwgY29sb3IKICAgICAgICAgICAgICAgICMgZGVs
:::IHRlbWEgY29udHJhc3RhIGNvbiBlbCBmb25kbyBlbiBsb3MgdHJlcyB0ZW1hcyAo
:::ZW4KICAgICAgICAgICAgICAgICMgQWxhbnMgVG91Y2ggbGEgZmlsYSBzZWxlY2Np
:::b25hZGEgeWEgZXMgcm9qYSB5IHVuYSBiYXJyYQogICAgICAgICAgICAgICAgIyBz
:::dXBlcnB1ZXN0YSBzZSBjYW11ZmxhcsOtYSkKICAgICAgICAgICAgICAgIHNlbGYu
:::X21vc3RyYXJfYmFycmEoaW50KGJib3hbMV0pIC0gNCkKICAgICAgICAgICAgc2Vs
:::Zi5faG9sZF9hZnRlciA9IHNlbGYuYWZ0ZXIoNTAsIHNlbGYuX21hbnRlbmVyX3Rp
:::YykKCiAgICAgICAgZGVmIF9jb2xvcl9iYXJyYV9ob2xkKHNlbGYpOgogICAgICAg
:::ICAgICAiIiJDb2xvciBkZSBsYSBiYXJyYSBkZWwgwqttYW50ZW5lciBjbGljwrsg
:::c2Vnw7puIGVsIHRlbWEuIiIiCiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90
:::ZW1hX2FjdHVhbF0KICAgICAgICAgICAgcmV0dXJuIHQuZ2V0KCdiYXJyYV9ob2xk
:::Jykgb3IgdFsnYWNlbnRvJ10KCiAgICAgICAgZGVmIF9tb3N0cmFyX2JhcnJhKHNl
:::bGYsIHkpOgogICAgICAgICAgICAiIiJDb2xvY2EgbGEgYmFycmEgKGEgMCBweCBk
:::ZSBhbmNobykgc29icmUgZWwgYm9yZGUgc3VwZXJpb3IKICAgICAgICAgICAgZGUg
:::bGEgZmlsYSBwdWxzYWRhLiIiIgogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2Jh
:::ciBpcyBOb25lOgogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9iYXIgPSB0ay5D
:::YW52YXMoc2VsZi50cnZfYnVzcSwgaGlnaGxpZ2h0dGhpY2tuZXNzPTAsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBiZD0wKQogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBzZWxmLl9ob2xkX2Jhci5jb25m
:::aWd1cmUoYmc9c2VsZi5fY29sb3JfYmFycmFfaG9sZCgpKQogICAgICAgICAgICAg
:::ICAgc2VsZi5faG9sZF9iYXIucGxhY2UoeD0wLCB5PW1heCgwLCB5KSwgd2lkdGg9
:::MCwgaGVpZ2h0PTQpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgICAgICBzZWxmLl9ob2xkX2JhciA9IE5vbmUKCiAgICAgICAgZGVmIF9v
:::Y3VsdGFyX2JhcnJhKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2Jh
:::ciBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLl9ob2xkX2Jhci5wbGFjZV9mb3JnZXQoKQogICAgICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNz
:::CgogICAgICAgIGRlZiBfbWFudGVuZXJfdGljKHNlbGYpOgogICAgICAgICAgICAi
:::IiJVbiB0aWMgY2FkYSA1MCBtcyBtaWVudHJhcyBlbCBjbGljIHNpZ3VlIHB1bHNh
:::ZG86IGxhIGJhcnJhCiAgICAgICAgICAgIGNyZWNlIHNvYnJlIGxhIGZpbGEgeSBh
:::bCBsbGVnYXIgYSBsb3MgMyBzIChtZWRpZG9zIGVuIHJlbG9qCiAgICAgICAgICAg
:::IHJlYWwsIG5vIGVuIG7Dum1lcm8gZGUgdGljcykgc2UgYWJyZSBsYSBVUkwuIiIi
:::CiAgICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBOb25lCiAgICAgICAgICAg
:::IGlmIG5vdCBzZWxmLl9ob2xkX2FjdGl2bzoKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICBzZWxmLl9ob2xkX21zID0gaW50KCh0aW1lLm1vbm90b25p
:::YygpIC0gc2VsZi5faG9sZF9pbmkpICogMTAwMCkKICAgICAgICAgICAgaWYgc2Vs
:::Zi5faG9sZF9iYXIgaXMgbm90IE5vbmUgYW5kIHNlbGYuX2hvbGRfYmFyX3c6CiAg
:::ICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgYW5jaG8gPSBp
:::bnQoc2VsZi5faG9sZF9iYXJfdyAqCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgbWluKDEuMCwgc2VsZi5faG9sZF9tcyAvIDMwMDAuMCkpCiAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5faG9sZF9iYXIucGxhY2Uod2lkdGg9YW5jaG8sIGhl
:::aWdodD00KQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGlmIHNlbGYuX2hvbGRfbXMg
:::Pj0gMzAwMDoKICAgICAgICAgICAgICAgIHNlbGYuX2hvbGRfYWN0aXZvID0gRmFs
:::c2UKICAgICAgICAgICAgICAgIHNlbGYuX29jdWx0YXJfYmFycmEoKQogICAgICAg
:::ICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHdlYmJyb3dzZXIub3Bl
:::bl9uZXdfdGFiKHNlbGYuX2hvbGRfdXJsKQogICAgICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbiBhcyBleDoKICAgICAgICAgICAgICAgICAgICBzZWxmLl9sb2co
:::J05vIHNlIHB1ZG8gYWJyaXIgZWwgbmF2ZWdhZG9yOiAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICsgc2VsZi5fbXNnX2Vycm9yKGV4KSwgJ2F2aXNvJykK
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRl
:::eHQ9J0xpc3RvLicpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0FiaWVydGEg
:::ZW4gZWwgbmF2ZWdhZG9yLicpCiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0Fi
:::aWVydGEgZW4gdHUgbmF2ZWdhZG9yOiAnICsgc2VsZi5faG9sZF90aXR1bG8sCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ29rJykKICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICBxdWVkYW4gPSBtYXgoMSwgKDMwMDAgLSBzZWxmLl9o
:::b2xkX21zICsgOTk5KSAvLyAxMDAwKQogICAgICAgICAgICBpZiBxdWVkYW4gIT0g
:::c2VsZi5faG9sZF9xdWVkYW5fdWx0OgogICAgICAgICAgICAgICAgc2VsZi5faG9s
:::ZF9xdWVkYW5fdWx0ID0gcXVlZGFuCiAgICAgICAgICAgICAgICBzZWxmLmxibF9l
:::c3RhZG8uY29uZmlndXJlKAogICAgICAgICAgICAgICAgICAgIHRleHQ9J1NpZ3Vl
:::IHB1bHNhbmRvLi4uIHNlIGFicmUgZW4gZWwgbmF2ZWdhZG9yIGVuICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICsgc3RyKHF1ZWRhbikgKyAnIHMnKQogICAgICAg
:::ICAgICBzZWxmLl9ob2xkX2FmdGVyID0gc2VsZi5hZnRlcig1MCwgc2VsZi5fbWFu
:::dGVuZXJfdGljKQoKICAgICAgICBkZWYgX2NhbmNlbGFyX21hbnRlbmVyKHNlbGYp
:::OgogICAgICAgICAgICBpZiBzZWxmLl9ob2xkX2FmdGVyIGlzIG5vdCBOb25lOgog
:::ICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIHNlbGYuYWZ0
:::ZXJfY2FuY2VsKHNlbGYuX2hvbGRfYWZ0ZXIpCiAgICAgICAgICAgICAgICBleGNl
:::cHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAg
:::ICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBOb25lCiAgICAgICAgICAgICAgICAj
:::IHNlIHNvbHRvIGFudGVzIGRlIGxvcyAzIHM6IGRldm9sdmVyIGVsIGVzdGFkbwog
:::ICAgICAgICAgICAgICAgaWYgbm90IHNlbGYuX29jdXBhZG86CiAgICAgICAgICAg
:::ICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4n
:::KQogICAgICAgICAgICBzZWxmLl9ob2xkX2FjdGl2byA9IEZhbHNlCiAgICAgICAg
:::ICAgIHNlbGYuX29jdWx0YXJfYmFycmEoKSAgICMgdjIuMjk6IHF1aXRhciBsYSBi
:::YXJyYQogICAgICAgICAgICBzZWxmLl9ob2xkX21zID0gMAogICAgICAgICAgICBz
:::ZWxmLl9ob2xkX3F1ZWRhbl91bHQgPSBOb25lCgogICAgICAgIGRlZiBfb25fcmVs
:::ZWFzZV9yZXMoc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIHNlbGYuX2NhbmNl
:::bGFyX21hbnRlbmVyKCkKCiAgICAgICAgZGVmIF9vbl9tb3Rpb25fcmVzKHNlbGYs
:::IGUpOgogICAgICAgICAgICAjIHNpIGVsIGRlZG8gc2UgZGVzbGl6YSBhIE9UUkEg
:::ZmlsYSwgc2UgY2FuY2VsYTsgbW92ZXJzZQogICAgICAgICAgICAjIGRlbnRybyBk
:::ZSBsYSBtaXNtYSBmaWxhIG5vIHJvbXBlIGxhIGN1ZW50YQogICAgICAgICAgICBp
:::ZiBzZWxmLl9ob2xkX2FjdGl2byBhbmQgc2VsZi5faG9sZF9paWQ6CiAgICAgICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgaWYgc2VsZi50cnZfYnVz
:::cS5pZGVudGlmeV9yb3coZS55KSAhPSBzZWxmLl9ob2xkX2lpZDoKICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5fY2FuY2VsYXJfbWFudGVuZXIoKQogICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBz
:::ZWxmLl9jYW5jZWxhcl9tYW50ZW5lcigpCgogICAgICAgICMgLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRlbWEKICAgICAg
:::ICBkZWYgX2FwbGljYXJfdGVtYShzZWxmKToKICAgICAgICAgICAgdCA9IFRFTUFT
:::W3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICB3ID0gc2VsZi5fd2cKICAg
:::ICAgICAgICAgc2VsZi5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAg
:::ICAgZm9yIG5vbWJyZSBpbiAoJ21hcmNvJywgJ2YwJywgJ2d1JywgJ2dmJywgJ2Zj
:::JywgJ2dlJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2diJywgJ2ZidScs
:::ICdmcmVzJywgJ2ZhY2MnKToKICAgICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25m
:::aWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9yIGxmIGluICh3Wydn
:::dSddLCB3WydnZiddLCB3WydnZSddLCB3WydnYiddKToKICAgICAgICAgICAgICAg
:::IGxmLmNvbmZpZ3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAg
:::ICAgICAgICAgZm9yIG5vbWJyZSBpbiAoJ2xibF90ZW1hJywgJ2xibF9mbXQnLCAn
:::bGJsX2NhbCcsICdsYmxfY2FyJyk6CiAgICAgICAgICAgICAgICB3W25vbWJyZV0u
:::Y29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAg
:::ICAgIHNlbGYubGJsX2J1c3EuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRb
:::J3RleHRvMiddKQogICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uLmNvbmZp
:::Z3VyZShiZz10Wydmb25kbyddLCBmZz10Wyd0ZXh0byddKQogICAgICAgICAgICBz
:::ZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3Rl
:::eHRvMiddKQogICAgICAgICAgICBzZWxmLmVudF91cmwuY29uZmlndXJlKAogICAg
:::ICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9dFsndGV4dG8nXSwgaW5zZXJ0
:::YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0
:::YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgaGln
:::aGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10sCiAgICAgICAgICAgICAgICBkaXNhYmxl
:::ZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwgZGlzYWJsZWRmb3JlZ3JvdW5kPXRbJ3Rl
:::eHRvMiddKQogICAgICAgICAgICAjIHYyLjI3OiBlbCBjYW1wbyBkZWwgYnVzY2Fk
:::b3IgdGFtYmllbiBzZSBjb2xvcmVhIChhbnRlcyBzZQogICAgICAgICAgICAjIHF1
:::ZWRhYmEgY29uIGVsIGZvbmRvIGJsYW5jbyBkZWwgc2lzdGVtYSB5IGVsIHRleHRv
:::IGNsYXJvCiAgICAgICAgICAgICMgZGUgbG9zIHRlbWFzIE9zY3Vyby9BbGFucyBU
:::b3VjaCBlcmEgaW52aXNpYmxlKQogICAgICAgICAgICBzZWxmLmVudF9idXNxLmNv
:::bmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPXRbJ2NhbXBvJ10sIGZnPXRbJ3Rl
:::eHRvJ10sIGluc2VydGJhY2tncm91bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAg
:::ICAgIGhpZ2hsaWdodGJhY2tncm91bmQ9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAg
:::ICAgICAgICAgIGhpZ2hsaWdodGNvbG9yPXRbJ2FjZW50byddLAogICAgICAgICAg
:::ICAgICAgZGlzYWJsZWRiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sCiAgICAgICAgICAg
:::ICAgICBkaXNhYmxlZGZvcmVncm91bmQ9dFsndGV4dG8yJ10pCiAgICAgICAgICAg
:::IHNlbGYuZW50X2NhcnBldGEuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9
:::dFsnY2FtcG8nXSwgZmc9dFsndGV4dG8nXSwgaW5zZXJ0YmFja2dyb3VuZD10Wyd0
:::ZXh0byddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0YmFja2dyb3VuZD10Wydj
:::YW1wb19ib3JkZSddLAogICAgICAgICAgICAgICAgaGlnaGxpZ2h0Y29sb3I9dFsn
:::YWNlbnRvJ10pCiAgICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIuY29uZmlndXJl
:::KAogICAgICAgICAgICAgICAgYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8nXSwg
:::YWN0aXZlYmFja2dyb3VuZD10Wydmb25kbyddLAogICAgICAgICAgICAgICAgYWN0
:::aXZlZm9yZWdyb3VuZD10Wyd0ZXh0byddLCBzZWxlY3Rjb2xvcj10WydjYW1wbydd
:::KQogICAgICAgICAgICAjIHYyLjMyOiBsb3MgYm90b25lcyBkZSBsYSB2ZW50YW5h
:::IGRlIE9wY2lvbmVzIHZpdmVuIFRBTUJJRU4KICAgICAgICAgICAgIyBlbiBlc3Rh
:::IGxpc3RhIChsb3MgY3JlYSBfYm90b24pLiBTaSBlc2EgdmVudGFuYSBzZSBhYnJp
:::w7MgeQogICAgICAgICAgICAjIHNlIGNlcnLDsywgc3VzIGJvdG9uZXMgcXVlZGFu
:::IGRlc3RydWlkb3M6IGVsIHByaW1lciBib3TDs24KICAgICAgICAgICAgIyBtdWVy
:::dG8gcmV2aWVudGFiYSBlbCBidWNsZSBjb24gVGNsRXJyb3IgKMKraW52YWxpZCBj
:::b21tYW5kCiAgICAgICAgICAgICMgbmFtZcK7KSB5IF9hcGxpY2FyX3RlbWEgc2Ug
:::cXVlZGFiYSBBIE1FRElBUyDigJQgbGEgY2ludGEgcm9qYSwKICAgICAgICAgICAg
:::IyBsYSB0YWJsYSwgbG9zIGRlc3BsZWdhYmxlcywgZWwgcmVnaXN0cm8geSBsYSB0
:::aXBvZ3JhZsOtYQogICAgICAgICAgICAjIG1vbm8gc2VndcOtYW4gY29uIGVsIHRl
:::bWEgYW50ZXJpb3IgKMKraGFyZGNvZGVhZG9zwrspIGF1bnF1ZQogICAgICAgICAg
:::ICAjIGVsaWdpZXJhcyBDbGFybyB1IE9zY3Vyby4gQWhvcmEgbG9zIGJvdG9uZXMg
:::bXVlcnRvcyBzZQogICAgICAgICAgICAjIHNhY2FuIGRlIGxhIGxpc3RhIHkgZWwg
:::YnVjbGUgTlVOQ0Egc2UgYWJvcnRhLgogICAgICAgICAgICB2aXZvcyA9IFtdCiAg
:::ICAgICAgICAgIGZvciBiIGluIHNlbGYuX2J0bnM6CiAgICAgICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICAgICAgaWYgbm90IGIud2luZm9fZXhpc3RzKCk6
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAg
:::ICAgICAgYi5jb25maWd1cmUoYmc9dFsnYm90b24nXSwgZmc9dFsnYm90b25fdHh0
:::J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgYWN0aXZlYmFja2dy
:::b3VuZD10Wydib3Rvbl9hY3QnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBhY3RpdmVmb3JlZ3JvdW5kPXRbJ2JvdG9uX3R4dCddLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGRpc2FibGVkZm9yZWdyb3VuZD10Wyd0ZXh0
:::bzInXSkKICAgICAgICAgICAgICAgICAgICB2aXZvcy5hcHBlbmQoYikKICAgICAg
:::ICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAg
:::cGFzcwogICAgICAgICAgICBzZWxmLl9idG5zID0gdml2b3MKICAgICAgICAgICAg
:::IyB2Mi4yNi8yNzogY2ludGEgcm9qYSBzdXBlcmlvciBzb2xvIGVuIEFsYW5zIFRv
:::dWNoIChmaWxhIDAKICAgICAgICAgICAgIyBkZWwgZ3JpZCwgdG9kbyBlbCBhbmNo
:::bzsgZ3JpZF9yZW1vdmUgeSBncmlkKCkgcmVjdWVyZGFuIGxhCiAgICAgICAgICAg
:::ICMgcG9zaWNpw7NuIGFsIGNhbWJpYXIgZGUgdGVtYSkKICAgICAgICAgICAgaWYg
:::dC5nZXQoJ2NpbnRhJyk6CiAgICAgICAgICAgICAgICBzZWxmLmNpbnRhLmNvbmZp
:::Z3VyZShiZz10WydjaW50YSddLCBoZWlnaHQ9MikKICAgICAgICAgICAgICAgIHNl
:::bGYuY2ludGEuZ3JpZCgpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICBzZWxmLmNpbnRhLmdyaWRfcmVtb3ZlKCkKICAgICAgICAgICAgIyB2Mi4yNjog
:::dGlwb2dyYWZpYSBkZWwgdGVtYSAobW9ubyBlbiBBbGFucyBUb3VjaCkKICAgICAg
:::ICAgICAgZl9tYXAgPSB7J3VpJzogc2VsZi5fZnUoJ3VpJyksICdidG4nOiBzZWxm
:::Ll9mdSgnYnRuJyksCiAgICAgICAgICAgICAgICAgICAgICdidG5fZyc6IHNlbGYu
:::X2Z1KCdidG5fZycpLCAnbG9nJzogc2VsZi5fZnUoJ2xvZycpfQogICAgICAgICAg
:::ICAjIHYyLjMyOiBjb21vIGNvbiBsb3MgYm90b25lcywgbG9zIHJlZ2lzdHJvcyBk
:::ZSBmdWVudGVzIGRlCiAgICAgICAgICAgICMgdmVudGFuYXMgY2VycmFkYXMgKE9w
:::Y2lvbmVzKSBzZSBzYWNhbiBkZSBsYSBsaXN0YSBlbiB2ZXoKICAgICAgICAgICAg
:::IyBkZSBhY3VtdWxhcnNlIHBhcmEgc2llbXByZQogICAgICAgICAgICByZWdfZl92
:::aXZvcyA9IFtdCiAgICAgICAgICAgIGZvciB3ZGcsIHJvbCBpbiBsaXN0KGdldGF0
:::dHIoc2VsZiwgJ19yZWdfZicsIFtdKSk6CiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgaWYgbm90IHdkZy53aW5mb19leGlzdHMoKToKICAg
:::ICAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgICAg
:::ICB3ZGcuY29uZmlndXJlKGZvbnQ9Zl9tYXBbcm9sXSkKICAgICAgICAgICAgICAg
:::ICAgICByZWdfZl92aXZvcy5hcHBlbmQoKHdkZywgcm9sKSkKICAgICAgICAgICAg
:::ICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgcGFzcwog
:::ICAgICAgICAgICBzZWxmLl9yZWdfZiA9IHJlZ19mX3Zpdm9zCiAgICAgICAgICAg
:::IHNlbGYudHh0X2xvZy5jb25maWd1cmUoYmc9dFsnbG9nJ10sIGZnPXRbJ2xvZ190
:::eHQnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBpbnNlcnRi
:::YWNrZ3JvdW5kPXRbJ2xvZ190eHQnXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9n
:::LnRhZ19jb25maWd1cmUoJ2luZm8nLCBmb3JlZ3JvdW5kPXRbJ2xvZ190eHQnXSkK
:::ICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2dyaXMnLCBm
:::b3JlZ3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAgICAgICAjIHYyLjMyOiBsYSBm
:::dWVudGUgZGVsIHRpdHVsbyBkZWwgcmVnaXN0cm8gdXNhIGxhIGZhbWlsaWEKICAg
:::ICAgICAgICAgIyBkZWwgdGVtYSAoYW50ZXMgwqtDb25zb2xhc8K7IGZpamEsIHF1
:::ZSBlbiBMaW51eCBubyBleGlzdGUgeQogICAgICAgICAgICAjIFRrIGxhIHN1c3Rp
:::dHVpYSBhIGNpZWdhcykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25m
:::aWd1cmUoJ3RpdHVsbycsIGZvcmVncm91bmQ9dFsndGV4dG8nXSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZm9udD0oc2VsZi5fZnUoJ2xv
:::ZycpWzBdLCAxMCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2JvbGQnKSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19j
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
:::cnVwbzogTWV0YWRhdG9zICh2Mi4zMSkgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLQogICAgICAgICAgICAjIENvbXBsZXRhIGFydGlzdGEvdGl0dWxvL2Fs
:::YnVtL1VSTCBkZSBsYXMgY2FuY2lvbmVzIGRlIGxhCiAgICAgICAgICAgICMgY2Fy
:::cGV0YSBkZSBkZXNjYXJnYXMgcXVlIG5vIGxsZXZhbiBldGlxdWV0YXM7IGp1bnRv
:::IGEgZWwsCiAgICAgICAgICAgICMgbG9zIGJvdG9uZXMgZGUgYWJyaXIvY2FtYmlh
:::ciBFU0EgY2FycGV0YS4KICAgICAgICAgICAgZ20gPSB0ay5MYWJlbEZyYW1lKG1h
:::cmNvLCB0ZXh0PSdNZXRhZGF0b3MgZGUgbGFzIGNhbmNpb25lcycsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLCByZWxp
:::ZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ20ucGFjayhmaWxsPSd4Jywg
:::cGFkeT01KQogICAgICAgICAgICBzZWxmLl9vcF93Z1snZ20nXSA9IGdtCiAgICAg
:::ICAgICAgIGxtID0gdGsuTGFiZWwoZ20sIGFuY2hvcj0ndycsIGp1c3RpZnk9J2xl
:::ZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAgICAgICAgICAgICBm
:::b250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgIHRl
:::eHQ9J1BvbmUgYXJ0aXN0YSwgdGl0dWxvLCBhbGJ1bSB5IGxhIFVSTCBkZSBsYSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnY2FuY2lvbiAoZW4gZWwg
:::Y29tZW50YXJpbykgYSBsb3MgYXJjaGl2b3MgZGUgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2xhIGNhcnBldGEgZGUgZGVzY2FyZ2FzIHF1ZSBOTyBs
:::bGV2YW4gJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2V0aXF1ZXRh
:::cy4gTG9zIHF1ZSB5YSBsYXMgdGllbmVuIG5vIHNlICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICd0b2Nhbi4gQ2FkYSBhcmNoaXZvIHNlIGJ1c2NhIGVu
:::IFlvdVR1YmUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ011c2lj
:::IChsYSBtaXNtYSBidXNxdWVkYSBkZWwgYnVzY2Fkb3IpLCAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnYXNpIHF1ZSB0YXJkYSB1bm9zIHNlZ3VuZG9z
:::IHBvciBjYW5jaW9uLicpCiAgICAgICAgICAgIGxtLmdyaWQocm93PTAsIGNvbHVt
:::bj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNreT0ndycsIHBhZHg9OCwKICAgICAgICAg
:::ICAgICAgICAgICBwYWR5PSg4LCAyKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2db
:::J2xhYmVsc18yJ10uYXBwZW5kKGxtKQogICAgICAgICAgICBzZWxmLl9vcF9sYmxf
:::bWV0YSA9IHRrLkxhYmVsKGdtLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0JywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB3cmFwbGVu
:::Z3RoPTUyMCwgZm9udD1zZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgc2VsZi5f
:::b3BfbGJsX21ldGEuZ3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49MywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J2V3Jywg
:::cGFkeD04LCBwYWR5PSgyLCAyKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xh
:::YmVsc190J10uYXBwZW5kKHNlbGYuX29wX2xibF9tZXRhKQogICAgICAgICAgICBm
:::bWUgPSB0ay5GcmFtZShnbSwgYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm1l
:::LmdyaWQocm93PTIsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNreT0ndycs
:::IHBhZHg9OCwKICAgICAgICAgICAgICAgICAgICAgcGFkeT0oMiwgNCkpCiAgICAg
:::ICAgICAgIHNlbGYuX29wX3dnWydmbWUnXSA9IGZtZQogICAgICAgICAgICBzZWxm
:::LmJ0bl9vcF9tZXRhID0gc2VsZi5fYm90b24oCiAgICAgICAgICAgICAgICBmbWUs
:::ICdDb21wbGV0YXIgbWV0YWRhdG9zIGRlIGxhIGNhcnBldGEuLi4nLAogICAgICAg
:::ICAgICAgICAgc2VsZi5fb3BfY29tcGxldGFyX21ldGFkYXRvcykKICAgICAgICAg
:::ICAgc2VsZi5idG5fb3BfbWV0YS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5
:::PSd3JywgaXBhZHk9MykKICAgICAgICAgICAgc2VsZi5fYm90b24oZm1lLCAnQWJy
:::aXIgY2FycGV0YScsCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX29wX2Fi
:::cmlyX2NhcnBldGEpLmdyaWQocm93PTAsIGNvbHVtbj0xLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0n
:::dycsIGlwYWR5PTMsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD0oOCwgMCkpCiAgICAgICAgICAgIHNlbGYu
:::X2JvdG9uKGZtZSwgJ0NhbWJpYXIgY2FycGV0YS4uLicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIHNlbGYuX29wX2NhbWJpYXJfY2FycGV0YSkuZ3JpZChyb3c9MCwg
:::Y29sdW1uPTIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBzdGlja3k9J3cnLCBpcGFkeT0zLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFk
:::eD0oOCwgMCkpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogUHJvZ3JhbWEgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAg
:::IGdwID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nUHJvZ3JhbWEnLCBmb250
:::PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::cmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGdwLnBhY2soZmlsbD0n
:::eCcsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2dwJ10gPSBncAog
:::ICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdCA9IHRrLkxhYmVsKGdwLCBhbmNo
:::b3I9J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpKQog
:::ICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdC5ncmlkKHJvdz0wLCBjb2x1bW49
:::MCwgY29sdW1uc3Bhbj0yLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9KDgsIDIpKQogICAgICAgICAg
:::ICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQoc2VsZi5fb3BfbGJsX2lu
:::c3QpCiAgICAgICAgICAgIGZwciA9IHRrLkZyYW1lKGdwLCBiZz10Wydmb25kbydd
:::KQogICAgICAgICAgICBmcHIuZ3JpZChyb3c9MSwgY29sdW1uPTAsIGNvbHVtbnNw
:::YW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgICBw
:::YWR5PSgyLCA0KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2ZwciddID0gZnBy
:::CiAgICAgICAgICAgIHNlbGYuX2JvdG9uKGZwciwgJ0FjdHVhbGl6YXIgLyByZXBh
:::cmFyIHByb2dyYW1hLi4uJywKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5f
:::b3BjaW9uZXNfcmVpbnN0YWxhcikuZ3JpZChyb3c9MCwgY29sdW1uPTAsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgc3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAgICAgICAgbCA9IHRrLkxhYmVs
:::KGdwLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxlbmd0aD01MjAs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD0nQWJyZSBlbCBpbnN0YWxhZG9y
:::IGVuIHVuYSB2ZW50YW5hIG51ZXZhOiAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdidXNjYSB2ZXJzaW9uZXMgbnVldmFzLCBpbnN0YWxhIGxvIHF1ZSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdmYWx0ZSAoeXQtZGxwLCBG
:::Rm1wZWcuLi4pIHkgcmVwYXJhIGxvcyAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdpY29ub3MgeSBlbCBjb21hbmRvLiBFc3RhIHZlbnRhbmEgc2UgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnY2llcnJhIHkgZWwgcHJvZ3Jh
:::bWEgc2UgYWJyZSBkZSBudWV2byAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdzb2xvLicpCiAgICAgICAgICAgIGwuZ3JpZChyb3c9MiwgY29sdW1uPTAs
:::IGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAogICAgICAgICAgICAg
:::ICAgICAgcGFkeT0oMiwgOCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydsYWJl
:::bHNfMiddLmFwcGVuZChsKQoKICAgICAgICAgICAgIyAtLS0gZ3J1cG86IERlc2lu
:::c3RhbGFyIChTSUVNUFJFIGVsIMO6bHRpbW8pIC0tLS0tLS0tLS0tLS0tLS0KICAg
:::ICAgICAgICAgZ3ogPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdEZXNpbnN0
:::YWxhcicsIGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ3ou
:::cGFjayhmaWxsPSd4JywgcGFkeT0oNSwgMCkpCiAgICAgICAgICAgIHNlbGYuX29w
:::X3dnWydneiddID0gZ3oKICAgICAgICAgICAgYmRlcyA9IHRrLkJ1dHRvbihneiwg
:::dGV4dD0nRGVzaW5zdGFsYXIgTXVzaWtBTEFOLi4uJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBjb21tYW5kPXNlbGYuX29wY2lvbmVzX2Rlc2luc3RhbGFy
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ2J0
:::bicpLCByZWxpZWY9J2ZsYXQnLCBiZD0wLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGN1cnNvcj0naGFuZDInLCBiZz0nI2EwMzAzMCcsIGZnPScjZmZmZmZm
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmViYWNrZ3JvdW5k
:::PScjYzA0MzQzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhY3RpdmVm
:::b3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZvY3VzPTApCiAgICAgICAgICAgIGJk
:::ZXMuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9OCwgcGFk
:::eT0oOCwgMiksCiAgICAgICAgICAgICAgICAgICAgICBpcGFkeT0zLCBpcGFkeD04
:::KQogICAgICAgICAgICAjIHYyLjMxOiBzaW4gZW5sYWNlcyA8RW50ZXI+LzxMZWF2
:::ZT4gYSBtYW5vOyBlbAogICAgICAgICAgICAjIGFjdGl2ZWJhY2tncm91bmQgZGUg
:::YXJyaWJhIHlhIGlsdW1pbmEgYWwgcGFzYXIgZWwgcmF0w7NuIHkKICAgICAgICAg
:::ICAgIyBUayByZXN0YXVyYSBlbCByb2pvIG5vcm1hbCBhbCBzYWxpciAoYW50ZXMg
:::ZWwgPExlYXZlPiBhCiAgICAgICAgICAgICMgbWFubyBlcmEgZWwgcXVlIGRlamFi
:::YSBlbCBib3RvbiB0ZcOxaWRvKS4KICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAn
:::bnQnOgogICAgICAgICAgICAgICAgdHh0X2IgPSAoJ0JvcnJhIGVsIHByb2dyYW1h
:::IHkgc3VzIGRhdG9zIChpbmNsdWlkb3Mgc3UgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ1B5dGhvbiB5IHN1IEZGbXBlZyBwb3J0w6F0aWxlcykgeSBlbCBpbnN0
:::YWxhZG9yICcKICAgICAgICAgICAgICAgICAgICAgICAgICcuYmF0LiBUdSBtw7pz
:::aWNhIGRlc2NhcmdhZGEgTk8gc2UgdG9jYS4nKQogICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgdHh0X2IgPSAoJ0JvcnJhIGVsIHByb2dyYW1hLCBlbCBp
:::bnN0YWxhZG9yLCBlbCBpY29ubyBkZWwgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2VzY3JpdG9yaW8sIGxhIGVudHJhZGEgZGVsIG1lbsO6LCBlbCBjb21hbmRv
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICfCq211c2lrYWxhbsK7IHkgbG9z
:::IGFqdXN0ZXMuIFR1IG3DunNpY2EgZGVzY2FyZ2FkYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnTk8gc2UgdG9jYS4nKQogICAgICAgICAgICBsID0gdGsuTGFi
:::ZWwoZ3osIGFuY2hvcj0ndycsIGp1c3RpZnk9J2xlZnQnLCB3cmFwbGVuZ3RoPTUy
:::MCwKICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3VpJyks
:::CiAgICAgICAgICAgICAgICAgICAgICAgICB0ZXh0PXR4dF9iKQogICAgICAgICAg
:::ICBsLmdyaWQocm93PTEsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsIHN0aWNreT0n
:::dycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDgpKQogICAg
:::ICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQobCkKCiAgICAg
:::ICAgICAgIHNlbGYuX29wX3JlZnJlc2NhcigpCiAgICAgICAgICAgIHNlbGYuX2Fw
:::bGljYXJfdGVtYV9vcGNpb25lcygpCiAgICAgICAgICAgICMgdjIuMjY6IHJlZ2lz
:::dHJhciBsYXMgZnVlbnRlcyBkZSBlc3RhIHZlbnRhbmEgcGFyYSBlbCBjYW1iaW8K
:::ICAgICAgICAgICAgIyBkZSB0ZW1hIGVuIHZpdm8KICAgICAgICAgICAgc2VsZi5f
:::cmVnaXN0cmFyX2Z1ZW50ZXModykKCiAgICAgICAgZGVmIF9vcF9yZWZyZXNjYXIo
:::c2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdfd2luX29wJywg
:::Tm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBOb25lIG9yIG5vdCB3LndpbmZvX2V4
:::aXN0cygpOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYu
:::X29wX2xibF9jYXJwZXRhLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIHRleHQ9
:::J0NhcnBldGEgZGUgZGVzY2FyZ2FzIGFjdHVhbDpcbicKICAgICAgICAgICAgICAg
:::ICAgICAgKyBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nLCAnJykpKQogICAgICAg
:::ICAgICBpbnN0ID0gc2VsZi5fcnV0YV9pbnN0YWxhZG9yKCkKICAgICAgICAgICAg
:::c2VsZi5fb3BfbGJsX2luc3QuY29uZmlndXJlKAogICAgICAgICAgICAgICAgdGV4
:::dD0nSW5zdGFsYWRvcjogJyArIChpbnN0IGlmIGluc3QgZWxzZSAnbm8gZW5jb250
:::cmFkbycpKQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfbWV0YS5jb25maWd1cmUo
:::CiAgICAgICAgICAgICAgICB0ZXh0PSdDYXJwZXRhIGEgcmV2aXNhcjogJwogICAg
:::ICAgICAgICAgICAgICAgICArIHN0cihBSlVTVEVTLmdldCgnZGVzdGlubycsICcn
:::KSkpCgogICAgICAgIGRlZiBfb3BfYWJyaXJfY2FycGV0YShzZWxmKToKICAgICAg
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
:::Y2FyKCkKCiAgICAgICAgZGVmIF9vcF9jb21wbGV0YXJfbWV0YWRhdG9zKHNlbGYp
:::OgogICAgICAgICAgICAiIiJ2Mi4zMTogZXRpcXVldGEgbGFzIGNhbmNpb25lcyBk
:::ZSBsYSBjYXJwZXRhIGRlIGRlc2NhcmdhcwogICAgICAgICAgICBxdWUgbm8gbGxl
:::dmFuIG1ldGFkYXRvcyAoYXJ0aXN0YS90aXR1bG8vYWxidW0vVVJMKS4iIiIKICAg
:::ICAgICAgICAgaWYgc2VsZi5fb2N1cGFkbzoKICAgICAgICAgICAgICAgIHNlbGYu
:::X2xvZygnWWEgaGF5IHVuYSB0YXJlYSBlbiBjdXJzbzsgZXNwZXJhIGEgcXVlICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAndGVybWluZS4nLCAnYXZpc28nKQog
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIGNhcnBldGEgPSBzdHIo
:::QUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nKSBvciAnJykuc3RyaXAoKQogICAgICAgICAg
:::ICBpZiBub3QgY2FycGV0YSBvciBub3QgUGF0aChjYXJwZXRhKS5pc19kaXIoKToK
:::ICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnTGEgY2FycGV0YSBkZSBkZXNjYXJn
:::YXMgbm8gZXhpc3RlOiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgKyAoY2Fy
:::cGV0YSBvciAnKHZhY8OtYSknKSwgJ2Vycm9yJykKICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpbXBvcnQgbXV0
:::YWdlbiAgIyBub3FhOiBGNDAxIChlbCBtb3RvciBkZSBsYXMgZXRpcXVldGFzKQog
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgc2Vs
:::Zi5fbG9nKCdtdXRhZ2VuIG5vIGVzdMOhIGluc3RhbGFkbzsgZWplY3V0YSBlbCAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2luc3RhbGFkb3IgKEFjdHVhbGl6
:::YXIgLyByZXBhcmFyIHByb2dyYW1hKSAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ3kgcHJ1ZWJhIGRlIG51ZXZvLicsICdlcnJvcicpCiAgICAgICAgICAgICAg
:::ICByZXR1cm4KICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAg
:::ICAgICAgICBzZWxmLl9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG87IGVq
:::ZWN1dGEgZWwgJwogICAgICAgICAgICAgICAgICAgICAgICAgICdpbnN0YWxhZG9y
:::IChBY3R1YWxpemFyIC8gcmVwYXJhciBwcm9ncmFtYSkgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICd5IHBydWViYSBkZSBudWV2by4nLCAnZXJyb3InKQogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIGlmIG5vdCBtZXNzYWdlYm94
:::LmFza3llc25vKAogICAgICAgICAgICAgICAgICAgICdDb21wbGV0YXIgbWV0YWRh
:::dG9zJywKICAgICAgICAgICAgICAgICAgICAnU2UgdmFuIGEgcmV2aXNhciBsb3Mg
:::YXJjaGl2b3MgZGUgbcO6c2ljYSBkZTpcbicKICAgICAgICAgICAgICAgICAgICAr
:::IGNhcnBldGEKICAgICAgICAgICAgICAgICAgICArICdcblxuU29sbyBzZSBldGlx
:::dWV0YW4gbG9zIHF1ZSBOTyBsbGV2YW4gYXJ0aXN0YSBvICcKICAgICAgICAgICAg
:::ICAgICAgICAgICd0aXR1bG87IGxvcyBxdWUgeWEgbGFzIHRpZW5lbiBubyBzZSB0
:::b2Nhbi5cbicKICAgICAgICAgICAgICAgICAgICAgICfCv0NvbnRpbnVhcj8nKToK
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9pbmljaWFy
:::KHNlbGYuX2hpbG9fbWV0YWRhdG9zLCB7J2NhcnBldGEnOiBjYXJwZXRhfSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnQ29tcGxldGFuZG8gbWV0YWRhdG9zLi4u
:::JywgJ21ldGFkYXRvcycpCgogICAgICAgIGRlZiBfaGlsb19tZXRhZGF0b3Moc2Vs
:::ZiwgY2ZnKToKICAgICAgICAgICAgIiIidjIuMzE6IHJlY29ycmUgbGEgY2FycGV0
:::YSBkZSBkZXNjYXJnYXMsIHkgYSBjYWRhIGFyY2hpdm8gZGUKICAgICAgICAgICAg
:::YXVkaW8gcXVlIG5vIGxsZXZlIGFydGlzdGEgbyB0aXR1bG8gbGUgcG9uZSBzdXMg
:::bWV0YWRhdG9zOgogICAgICAgICAgICBhcnRpc3RhLCB0aXR1bG8sIGFsYnVtIHkg
:::bGEgVVJMIGRlIGxhIGNhbmNpb24gKGVuIGVsCiAgICAgICAgICAgIGNvbWVudGFy
:::aW8sIGNvbW8gZW4gbGFzIGRlc2NhcmdhcykuIFJFVVRJTElaQSBhcGxpY2FyX3Rh
:::Z3MKICAgICAgICAgICAgKGVsIG1pc21vIGVzY3JpdG9yIGRlIGV0aXF1ZXRhcyBk
:::ZSBsYXMgZGVzY2FyZ2FzLCBjb24gZWwKICAgICAgICAgICAgZmFzdHN0YXJ0IGRl
:::IGxvcyBNNEEgeSBlbCBJRDMgZGUgbGFzIGNhamFzIGZyZWUpIHkgbGEgTUlTTUEK
:::ICAgICAgICAgICAgYnVzcXVlZGEgZGUgWW91VHViZSBNdXNpYyBkZWwgYnVzY2Fk
:::b3IgKGxhIEVYQUNUQSBkZSBsYQogICAgICAgICAgICB2Mi4yNy8zMCkuIFNJRU1Q
:::UkUgdGVybWluYSBwb25pZW5kbyAoJ2ZpbicsJ21ldGFkYXRvcycsLi4uKQogICAg
:::ICAgICAgICBlbiBsYSBjb2xhLiIiIgogICAgICAgICAgICBjb2xhID0gc2VsZi5j
:::b2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBjYXJw
:::ZXRhID0gUGF0aChjZmdbJ2NhcnBldGEnXSkKICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgYXJjaGl2b3MgPSBzb3J0ZWQoCiAgICAgICAgICAgICAgICAg
:::ICAgYSBmb3IgYSBpbiBjYXJwZXRhLml0ZXJkaXIoKQogICAgICAgICAgICAgICAg
:::ICAgIGlmIGEuaXNfZmlsZSgpCiAgICAgICAgICAgICAgICAgICAgYW5kIGEuc3Vm
:::Zml4Lmxvd2VyKCkgaW4gRVhUU19FVElRVUVUQUJMRVMKICAgICAgICAgICAgICAg
:::ICAgICBhbmQgbm90IGEubmFtZS5lbmRzd2l0aCgnLnBhcnQnKSkKICAgICAgICAg
:::ICAgICAgIHBlbmRpZW50ZXMgPSBbXQogICAgICAgICAgICAgICAgZm9yIGEgaW4g
:::YXJjaGl2b3M6CiAgICAgICAgICAgICAgICAgICAgdGcgPSBfdGFnc19kZV9hcmNo
:::aXZvKGEpCiAgICAgICAgICAgICAgICAgICAgIyBmYWx0YSBDVUFMUVVJRVJBIGRl
:::IGxvcyBjdWF0cm8gKHRpdHVsbywgYXJ0aXN0YSwKICAgICAgICAgICAgICAgICAg
:::ICAjIGFsYnVtIG8gVVJMKSAtPiBlcyBkZSBsYXMgwqtxdWUgbm8gdGllbmVuwrs6
:::IHNlCiAgICAgICAgICAgICAgICAgICAgIyBjb21wbGV0YSBsbyBxdWUgZmFsdGUg
:::U0lOIHBpc2FyIGxvIHF1ZSB5YSBlc3RhCiAgICAgICAgICAgICAgICAgICAgaWYg
:::bm90ICh0Z1sndGl0dWxvJ10gYW5kIHRnWydhcnRpc3RhJ10KICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGFuZCB0Z1snYWxidW0nXSBhbmQgdGdbJ3VybCddKToK
:::ICAgICAgICAgICAgICAgICAgICAgICAgcGVuZGllbnRlcy5hcHBlbmQoKGEsIHRn
:::KSkKICAgICAgICAgICAgICAgIGxvZygnQ2FycGV0YSByZXZpc2FkYTogJWQgYXJj
:::aGl2byhzKSBkZSBtw7pzaWNhLCAlZCAnCiAgICAgICAgICAgICAgICAgICAgJ3Np
:::biBldGlxdWV0YXMgY29tcGxldGFzLicKICAgICAgICAgICAgICAgICAgICAlIChs
:::ZW4oYXJjaGl2b3MpLCBsZW4ocGVuZGllbnRlcykpLCAndGl0dWxvJykKICAgICAg
:::ICAgICAgICAgIGlmIG5vdCBwZW5kaWVudGVzOgogICAgICAgICAgICAgICAgICAg
:::IGxvZygnVG9kYXMgbGFzIGNhbmNpb25lcyB5YSBsbGV2YW4gc3VzIG1ldGFkYXRv
:::cyAnCiAgICAgICAgICAgICAgICAgICAgICAgICcodGl0dWxvLCBhcnRpc3RhLCBh
:::bGJ1bSB5IFVSTCkuIE5hZGEgcXVlIGhhY2VyLicsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICdvaycpCiAgICAgICAgICAgICAgICAgICAgIyBJTVBPUlRBTlRFOiB0
:::ZXJtaW5hciBTSUVNUFJFIGNvbiBlbCBldmVudG8gZGUgZmluLAogICAgICAgICAg
:::ICAgICAgICAgICMgc2kgbm8sIF9vY3VwYWRvIHNlIHF1ZWRhcmlhIGVuIFRydWUg
:::eSBuaW5ndW5hIHRhcmVhCiAgICAgICAgICAgICAgICAgICAgIyB2b2x2ZXJpYSBh
:::IGFycmFuY2FyIChsYSBnYXJhbnRpYSBkZSBsYSB2Mi4yOCkKICAgICAgICAgICAg
:::ICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdtZXRhZGF0b3MnLCBUcnVlLCAnJykp
:::CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAgICBsb2co
:::J0J1c2NhbmRvIGNhZGEgdW5hIGVuIFlvdVR1YmUgTXVzaWMgKHB1ZWRlIHRhcmRh
:::ciAnCiAgICAgICAgICAgICAgICAgICAgJ3Vub3Mgc2VndW5kb3MgcG9yIGFyY2hp
:::dm8pLi4uJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgaGVjaGFzID0gc2luX2Rh
:::dG9zID0gc2luX3JlcyA9IDAKICAgICAgICAgICAgICAgIHNpbl9zZWd1aWRhcyA9
:::IDAKICAgICAgICAgICAgICAgIGZvciBpLCAoYSwgdGcpIGluIGVudW1lcmF0ZShw
:::ZW5kaWVudGVzLCAxKToKICAgICAgICAgICAgICAgICAgICBsb2coJ1slZC8lZF0g
:::JXMnICUgKGksIGxlbihwZW5kaWVudGVzKSwgYS5uYW1lKSwgJ2dyaXMnKQogICAg
:::ICAgICAgICAgICAgICAgIHN0ZW0gPSBhLnN0ZW0KICAgICAgICAgICAgICAgICAg
:::ICBpZiAnIC0gJyBpbiBzdGVtOgogICAgICAgICAgICAgICAgICAgICAgICBhcnRf
:::bm9tLCB0aXRfbm9tID0gKHguc3RyaXAoKQogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGZvciB4IGluIHN0ZW0uc3BsaXQoJyAtICcs
:::IDEpKQogICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGFydF9ub20sIHRpdF9ub20gPSAnJywgc3RlbS5zdHJpcCgpCiAgICAg
:::ICAgICAgICAgICAgICAgaXRlbSA9IE5vbmUKICAgICAgICAgICAgICAgICAgICBp
:::ZiBub3QgKHRnWydhcnRpc3RhJ10gYW5kIHRnWyd1cmwnXSk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgICMgbGEgY29uc3VsdGEgdXNhIGxvIE1FSk9SIHF1ZSBoYXk6
:::IGV0aXF1ZXRhcwogICAgICAgICAgICAgICAgICAgICAgICAjIHlhIGVzY3JpdGFz
:::ID4gbm9tYnJlIGRlbCBhcmNoaXZvCiAgICAgICAgICAgICAgICAgICAgICAgIHEg
:::PSAoKHRnWydhcnRpc3RhJ10gb3IgYXJ0X25vbSkgKyAnICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICArICh0Z1sndGl0dWxvJ10gb3IgdGl0X25vbSkpLnN0
:::cmlwKCkgb3Igc3RlbQogICAgICAgICAgICAgICAgICAgICAgICBpdGVtID0gX2J1
:::c2Nhcl91bmFfZW5feXRtKHEpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIGl0
:::ZW0gaXMgTm9uZToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNpbl9zZWd1
:::aWRhcyArPSAxCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBsb2coJyAgc2lu
:::IHJlc3VsdGFkb3MgZW4gWW91VHViZSBNdXNpYyBwYXJhICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnwqsnICsgcVs6NjBdICsgJ8K7JywgJ2F2aXNv
:::JykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlmIHNpbl9zZWd1aWRhcyA+
:::PSAzOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJhaXNlIFJ1bnRp
:::bWVFcnJvcigKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1lv
:::dVR1YmUgTXVzaWMgbm8gcmVzcG9uZGUgKHZhcmlvcyAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdpbnRlbnRvcyBzZWd1aWRvcyk6IHNlIGRl
:::dGllbmUgcGFyYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdubyBpbnNpc3Rpci4gRXNwZXJhIHVub3MgbWludXRvcyB5ICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3Z1ZWx2ZSBhIGludGVudGFybG87
:::IGxvIGV0aXF1ZXRhZG8gJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnaGFzdGEgYXF1aSBxdWVkYSBiaWVuLicpCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzaW5fcmVzICs9IDEKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICAgICAgICAgIHNpbl9zZWd1aWRh
:::cyA9IDAKICAgICAgICAgICAgICAgICAgICAgICAgdGltZS5zbGVlcCgwLjQpICAg
:::IyBzdWF2ZSBjb24gWW91VHViZQogICAgICAgICAgICAgICAgICAgIGFydGlzdGEg
:::PSB0Z1snYXJ0aXN0YSddIG9yIGFydF9ub20KICAgICAgICAgICAgICAgICAgICB0
:::aXR1bG8gPSB0Z1sndGl0dWxvJ10gb3IgdGl0X25vbQogICAgICAgICAgICAgICAg
:::ICAgIHVybCA9IHRnWyd1cmwnXQogICAgICAgICAgICAgICAgICAgIGR1ciA9IE5v
:::bmUKICAgICAgICAgICAgICAgICAgICBpZiBpdGVtOgogICAgICAgICAgICAgICAg
:::ICAgICAgICBpZiBub3QgYXJ0aXN0YToKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGFydGlzdGEgPSBzdHIoaXRlbS5nZXQoJ2NhbmFsJykgb3IgJycpCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIGlmIG5vdCB0aXR1bG86CiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB0aXR1bG8gPSBzdHIoaXRlbS5nZXQoJ3RpdHVsbycpIG9y
:::ICcnKQogICAgICAgICAgICAgICAgICAgICAgICBpZiBub3QgdXJsOgogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgdXJsID0gc3RyKGl0ZW0uZ2V0KCd1cmwnKSBv
:::ciAnJykKICAgICAgICAgICAgICAgICAgICAgICAgZHVyID0gaXRlbS5nZXQoJ2R1
:::cicpCiAgICAgICAgICAgICAgICAgICAgYWxidW0gPSB0Z1snYWxidW0nXSBvciBh
:::cnRpc3RhIG9yICdZb3VUdWJlJwogICAgICAgICAgICAgICAgICAgIGlmIG5vdCBh
:::cnRpc3RhIGFuZCBub3QgdGl0dWxvOgogICAgICAgICAgICAgICAgICAgICAgICBs
:::b2coJyAgc2luIGRhdG9zIHN1ZmljaWVudGVzIChuaSBlbiBlbCBub21icmUgbmkg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2VuIFlvdVR1YmUgTXVzaWMp
:::OyBzZSBkZWphIGNvbW8gZXN0w6EuJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgICAgIHNpbl9kYXRvcyAr
:::PSAxCiAgICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAg
:::ICAgICAgICAgaW5mbyA9IHsndGl0bGUnOiB0aXR1bG8sICdhcnRpc3QnOiBhcnRp
:::c3RhLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2FsYnVtJzogYWxidW0s
:::ICd3ZWJwYWdlX3VybCc6IHVybH0KICAgICAgICAgICAgICAgICAgICBpZiBkdXI6
:::CiAgICAgICAgICAgICAgICAgICAgICAgIGluZm9bJ2R1cmF0aW9uJ10gPSBkdXIK
:::ICAgICAgICAgICAgICAgICAgICBhcGxpY2FyX3RhZ3MoaW5mbywgYSwgbG9nLCBj
:::YXJhdHVsYT1Ob25lKQogICAgICAgICAgICAgICAgICAgIGhlY2hhcyArPSAxCiAg
:::ICAgICAgICAgICAgICByZXN1bWVuID0gJ0xpc3RvOiAlZCBhcmNoaXZvKHMpIGV0
:::aXF1ZXRhZG9zJyAlIGhlY2hhcwogICAgICAgICAgICAgICAgaWYgc2luX3JlczoK
:::ICAgICAgICAgICAgICAgICAgICByZXN1bWVuICs9ICcsICVkIHNpbiByZXN1bHRh
:::ZG9zIGVuIFlvdVR1YmUgTXVzaWMnICUgc2luX3JlcwogICAgICAgICAgICAgICAg
:::aWYgc2luX2RhdG9zOgogICAgICAgICAgICAgICAgICAgIHJlc3VtZW4gKz0gJywg
:::JWQgc2luIGRhdG9zIHN1ZmljaWVudGVzJyAlIHNpbl9kYXRvcwogICAgICAgICAg
:::ICAgICAgcmVzdW1lbiArPSAnLicKICAgICAgICAgICAgICAgIGxvZyhyZXN1bWVu
:::LCAnb2snKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAg
:::ICAgICAgICAgICBsb2coJ01ldGFkYXRvcyBpbnRlcnJ1bXBpZG9zOiAnCiAgICAg
:::ICAgICAgICAgICAgICAgKyBzZWxmLl9tc2dfZXJyb3IoZSksICdlcnJvcicpCiAg
:::ICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdtZXRhZGF0b3MnLCBGYWxz
:::ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnTm8gc2UgcHVkaWVyb24gY29t
:::cGxldGFyIHRvZG9zIGxvcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ21l
:::dGFkYXRvcy4gUmV2aXNhIGVsIHJlZ2lzdHJvLicpKQogICAgICAgICAgICAgICAg
:::cmV0dXJuCiAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ21ldGFkYXRvcycs
:::IFRydWUsICcnKSkKCiAgICAgICAgZGVmIF9hcGxpY2FyX3RlbWFfb3BjaW9uZXMo
:::c2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdfd2luX29wJywg
:::Tm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBOb25lIG9yIG5vdCB3LndpbmZvX2V4
:::aXN0cygpOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHQgPSBU
:::RU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAgICAgd2cgPSBnZXRhdHRy
:::KHNlbGYsICdfb3Bfd2cnLCB7fSkKICAgICAgICAgICAgZm9yIGsgaW4gKCdtYXJj
:::bycsICdnZCcsICdncCcsICdneicsICdmb3AnLCAnZnByJywgJ2dtJywKICAgICAg
:::ICAgICAgICAgICAgICAgICdmbWUnKToKICAgICAgICAgICAgICAgIHRyeToKICAg
:::ICAgICAgICAgICAgICAgICB3Z1trXS5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkK
:::ICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAg
:::ICAgICAgcGFzcwogICAgICAgICAgICBmb3IgayBpbiAoJ2dkJywgJ2dwJywgJ2d6
:::Jyk6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgd2db
:::a10uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAg
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgICAgIGZvciBsYmwgaW4gd2cuZ2V0KCdsYWJlbHNfdCcs
:::ICgpKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBs
:::YmwuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAg
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAg
:::IHBhc3MKICAgICAgICAgICAgZm9yIGxibCBpbiB3Zy5nZXQoJ2xhYmVsc18yJywg
:::KCkpOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGxi
:::bC5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsndGV4dG8yJ10pCiAgICAg
:::ICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAg
:::IHBhc3MKCiAgICAgICAgZGVmIF9ydXRhX2luc3RhbGFkb3Ioc2VsZik6CiAgICAg
:::ICAgICAgIHAgPSBzdHIoQUpVU1RFUy5nZXQoJ2luc3RhbGFkb3InKSBvciAnJyku
:::c3RyaXAoKQogICAgICAgICAgICBpZiBwIGFuZCBQYXRoKHApLmlzX2ZpbGUoKToK
:::ICAgICAgICAgICAgICAgIHJldHVybiBwCiAgICAgICAgICAgIGlmIG9zLm5hbWUg
:::PT0gJ250JzoKICAgICAgICAgICAgICAgIGZvciBkIGluIChQYXRoLmhvbWUoKSAv
:::ICdEb3dubG9hZHMnLAogICAgICAgICAgICAgICAgICAgICAgICAgIFBhdGguaG9t
:::ZSgpIC8gJ0Rlc2NhcmdhcycsIFBhdGguaG9tZSgpKToKICAgICAgICAgICAgICAg
:::ICAgICBjID0gZCAvICdEZXNjYXJnYWRvck11c2ljYS5iYXQnCiAgICAgICAgICAg
:::ICAgICAgICAgaWYgYy5pc19maWxlKCk6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHJldHVybiBzdHIoYykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IGMgPSBQYXRoLmhvbWUoKSAvICdNdXNpa0FMQU4uc2gnCiAgICAgICAgICAgICAg
:::ICBpZiBjLmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgICAgICByZXR1cm4gc3Ry
:::KGMpCiAgICAgICAgICAgIHJldHVybiBOb25lCgogICAgICAgIGRlZiBfYnVzY2Fy
:::X3Rlcm1pbmFsKHNlbGYpOgogICAgICAgICAgICBmb3IgdCBpbiAoJ3F0ZXJtaW5h
:::bCcsICdrb25zb2xlJywgJ2dub21lLXRlcm1pbmFsJywKICAgICAgICAgICAgICAg
:::ICAgICAgICd4ZmNlNC10ZXJtaW5hbCcsICdtYXRlLXRlcm1pbmFsJywgJ2x4dGVy
:::bWluYWwnLAogICAgICAgICAgICAgICAgICAgICAgJ3Rlcm1pbmF0b3InLCAnYWxh
:::Y3JpdHR5JywgJ2tpdHR5JywgJ3RpbGl4JywgJ3h0ZXJtJywKICAgICAgICAgICAg
:::ICAgICAgICAgICd4LXRlcm1pbmFsLWVtdWxhdG9yJyk6CiAgICAgICAgICAgICAg
:::ICBwID0gc2h1dGlsLndoaWNoKHQpCiAgICAgICAgICAgICAgICBpZiBwOgogICAg
:::ICAgICAgICAgICAgICAgIHJldHVybiBwCiAgICAgICAgICAgIHJldHVybiBOb25l
:::CgogICAgICAgIGRlZiBfb3BjaW9uZXNfcmVpbnN0YWxhcihzZWxmKToKICAgICAg
:::ICAgICAgaW5zdCA9IHNlbGYuX3J1dGFfaW5zdGFsYWRvcigpCiAgICAgICAgICAg
:::IGlmIG5vdCBpbnN0OgogICAgICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJy
:::b3IoCiAgICAgICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywK
:::ICAgICAgICAgICAgICAgICAgICAnTm8gZW5jdWVudHJvIGVsIGluc3RhbGFkb3Ig
:::ZGUgTXVzaWtBTEFOLlxuXG4nCiAgICAgICAgICAgICAgICAgICAgKyAoJ1Z1ZWx2
:::ZSBhIGRlc2NhcmdhciBlbCBhcmNoaXZvICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0LicKICAgICAgICAgICAgICAgICAgICAg
:::ICBpZiBvcy5uYW1lID09ICdudCcgZWxzZQogICAgICAgICAgICAgICAgICAgICAg
:::ICdWdWVsdmUgYSBpbnN0YWxhcmxvIGNvbiBlbCBjb21hbmRvIGRlIHVuIHNvbG8g
:::JwogICAgICAgICAgICAgICAgICAgICAgICdwYXNvIGRlIGxhIHDDoWdpbmEgZGVs
:::IHByb3llY3RvLicpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAg
:::IHIgPSBtZXNzYWdlYm94LmFza3llc25vKAogICAgICAgICAgICAgICAgJ0FjdHVh
:::bGl6YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICdTZSBhYnJpcsOhIGVs
:::IGluc3RhbGFkb3IgZW4gdW5hIHZlbnRhbmEgbnVldmE6XG4nCiAgICAgICAgICAg
:::ICAgICArIGluc3QgKyAnXG5cbicKICAgICAgICAgICAgICAgICdDb21wcnVlYmEg
:::c2kgaGF5IHZlcnNpw7NuIG51ZXZhLCBpbnN0YWxhIGxvIHF1ZSBmYWx0ZSB5ICcK
:::ICAgICAgICAgICAgICAgICdyZXBhcmEgZWwgcHJvZ3JhbWEuIEFsIHRlcm1pbmFy
:::LCBNdXNpa0FMQU4gc2UgYWJyZSBkZSAnCiAgICAgICAgICAgICAgICAnbnVldm8g
:::eSBlc3RhIHZlbnRhbmEgc2UgY2llcnJhLlxuXG7Cv0NvbnRpbnVhcj8nKQogICAg
:::ICAgICAgICBpZiBub3QgcjoKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAg
:::ICAgICAgICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbJ2NtZCcsICcvYycs
:::ICdzdGFydCcsICcnLCBpbnN0XSwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGNsb3NlX2Zkcz1UcnVlKQogICAgICAgICAgICAgICAgZWxzZToK
:::ICAgICAgICAgICAgICAgICAgICB0ZXJtID0gc2VsZi5fYnVzY2FyX3Rlcm1pbmFs
:::KCkKICAgICAgICAgICAgICAgICAgICBpZiBub3QgdGVybToKICAgICAgICAgICAg
:::ICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnQWN0dWFsaXphciAvIHJlcGFyYXInLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ05vIHNlIGVuY29udHLDsyBuaW5ndW5hIHRlcm1p
:::bmFsLiDDgWJyZWxvICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdkZXNk
:::ZSB0dSB0ZXJtaW5hbDpcbiAgYmFzaCAiJyArIGluc3QgKyAnIicpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgICAgIG9yZGVu
:::ID0gKCdiYXNoICIkMCI7IHJjPSQ/OyBpZiBbICRyYyAtbmUgMCBdOyB0aGVuICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZWNobzsgcmVhZCAtciAtcCAi
:::W011c2lrQUxBTl0gUHVsc2EgRW50ZXIgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdwYXJhIGNlcnJhciBlc3RhIHZlbnRhbmEuLi4iIF87IGZpOyAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2V4aXQgJHJjJykKICAgICAgICAg
:::ICAgICAgICAgICBpZiBQYXRoKHRlcm0pLm5hbWUgPT0gJ2dub21lLXRlcm1pbmFs
:::JzoKICAgICAgICAgICAgICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3BlbihbdGVy
:::bSwgJy0tJywgJ2Jhc2gnLCAnLWMnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBvcmRlbiwgaW5zdF0sCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgc3RhcnRfbmV3X3Nlc3Npb249VHJ1ZSkK
:::ICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAg
:::ICBzdWJwcm9jZXNzLlBvcGVuKFt0ZXJtLCAnLWUnLCAnYmFzaCcsICctYycsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIG9yZGVuLCBp
:::bnN0XSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBz
:::dGFydF9uZXdfc2Vzc2lvbj1UcnVlKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0
:::aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3dlcnJvcign
:::QWN0dWFsaXphciAvIHJlcGFyYXInLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ05vIHNlIHB1ZG8gYWJyaXIgZWwgaW5zdGFsYWRvcjogJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgKyBzdHIoZSkpCiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5kZXN0cm95KCkK
:::ICAgICAgICAgICAgb3MuX2V4aXQoMCkKCiAgICAgICAgZGVmIF9vcGNpb25lc19k
:::ZXNpbnN0YWxhcihzZWxmKToKICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQn
:::OgogICAgICAgICAgICAgICAgYmFzZSA9IG9zLmVudmlyb24uZ2V0KCdBUFBEQVRB
:::Jykgb3Igc3RyKAogICAgICAgICAgICAgICAgICAgIFBhdGguaG9tZSgpIC8gJ0Fw
:::cERhdGEnIC8gJ1JvYW1pbmcnKQogICAgICAgICAgICAgICAgZGV0YWxsZSA9ICgn
:::IMK3IEVsIHByb2dyYW1hIHkgc3VzIGRhdG9zOiAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICsgc3RyKFBhdGgoYmFzZSkgLyAnTXVzaWtBTEFOJykKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgKyAnIChpbmNsdXllIHN1IFB5dGhvbiB5IHN1
:::IEZGbXBlZyBwb3J0w6F0aWxlcyknKQogICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgZGV0YWxsZSA9ICgnIMK3IEVsIHByb2dyYW1hOiAnICsgc3RyKEFQ
:::UF9ESVIpICsKICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1xuIMK3IEVsIGlu
:::c3RhbGFkb3I6ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgKyBzdHIoc2Vs
:::Zi5fcnV0YV9pbnN0YWxhZG9yKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgb3IgUGF0aC5ob21lKCkgLyAnTXVzaWtBTEFOLnNoJykgKwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnXG4gwrcgRWwgaWNvbm8gZGVsIGVzY3JpdG9y
:::aW8geSBsYSBlbnRyYWRhIGRlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdtZW7DuiBkZSBhcGxpY2FjaW9uZXMnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdcbiDCtyBFbCBjb21hbmRvIMKrbXVzaWthbGFuwrsgKGZpc2ggeSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICd+Ly5sb2NhbC9iaW4pJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnXG4gwrcgTG9zIGFqdXN0ZXMgZ3VhcmRhZG9z
:::JykKICAgICAgICAgICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm8oCiAgICAgICAg
:::ICAgICAgICAnRGVzaW5zdGFsYXIgTXVzaWtBTEFOJywKICAgICAgICAgICAgICAg
:::ICfCv1NlZ3VybyBxdWUgcXVpZXJlcyBERVNJTlNUQUxBUiBNdXNpa0FMQU4/XG5c
:::bicKICAgICAgICAgICAgICAgICdTZSBlbGltaW5hcsOhOlxuJyArIGRldGFsbGUg
:::KyAnXG5cbicKICAgICAgICAgICAgICAgICdUdSBtw7pzaWNhIGRlc2NhcmdhZGEg
:::Tk8gc2UgdG9jYS4gRXN0YSB2ZW50YW5hIHNlIGNlcnJhcsOhICcKICAgICAgICAg
:::ICAgICAgICdhbCB0ZXJtaW5hcjsgcGFyYSB2b2x2ZXIgYSB1c2FyIGVsIHByb2dy
:::YW1hLCBpbnN0w6FsYWxvICcKICAgICAgICAgICAgICAgICdkZSBudWV2byBjb21v
:::IGxhIHByaW1lcmEgdmV6LlxuXG7Cv0NvbnRpbnVhcj8nKQogICAgICAgICAgICBp
:::ZiBub3QgcjoKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBmYWxs
:::b3MgPSBfZGVzaW5zdGFsYXJfcHJvZ3JhbWEoKQogICAgICAgICAgICBpZiBmYWxs
:::b3MgYW5kIG9zLm5hbWUgIT0gJ250JzoKICAgICAgICAgICAgICAgIG1lc3NhZ2Vi
:::b3guc2hvd3dhcm5pbmcoCiAgICAgICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFk
:::byAoY29uIGF2aXNvcyknLAogICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4g
:::c2UgaGEgZGVzaW5zdGFsYWRvLCBwZXJvIG5vIHNlIHB1ZGllcm9uICcKICAgICAg
:::ICAgICAgICAgICAgICAnYm9ycmFyIGVzdG9zIGFyY2hpdm9zIChiw7NycmFsb3Mg
:::YSBtYW5vIHNpIHF1aWVyZXMpOlxuXG4nCiAgICAgICAgICAgICAgICAgICAgKyAn
:::XG4nLmpvaW4oJyDCtyAnICsgZiBmb3IgZiBpbiBmYWxsb3NbOjhdKSkKICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2luZm8o
:::CiAgICAgICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFkbycsCiAgICAgICAgICAg
:::ICAgICAgICAgJ011c2lrQUxBTiBzZSBoYSBkZXNpbnN0YWxhZG8uXG5cbsKhSGFz
:::dGEgcHJvbnRvIScpCiAgICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAg
:::ICAgICAgICAgICAgIF9saW1waWV6YV9kaWZlcmlkYV93aW5kb3dzKCkKICAgICAg
:::ICAgICAgc2VsZi5kZXN0cm95KCkKICAgICAgICAgICAgb3MuX2V4aXQoMCkKCiAg
:::ICAgICAgZGVmIF9hbF9jZXJyYXIoc2VsZik6CiAgICAgICAgICAgIGlmIHNlbGYu
:::X29jdXBhZG8gYW5kIG5vdCBtZXNzYWdlYm94LmFza29rY2FuY2VsKAogICAgICAg
:::ICAgICAgICAgICAgICdTYWxpcicsICdIYXkgdW5hIHRhcmVhIGVuIGN1cnNvLiAn
:::CiAgICAgICAgICAgICAgICAgICAgJ8K/U2VndXJvIHF1ZSBxdWllcmVzIHNhbGly
:::PycpOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZGVz
:::dHJveSgpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tIHJlZ2lzdHJvIChsb2cpCiAgICAgICAgZGVmIF9s
:::b2coc2VsZiwgbXNnLCB0YWc9J2luZm8nKToKICAgICAgICAgICAgc2VsZi50eHRf
:::bG9nLmNvbmZpZ3VyZShzdGF0ZT0nbm9ybWFsJykKICAgICAgICAgICAgbl9saW5l
:::YXMgPSBpbnQoc2VsZi50eHRfbG9nLmluZGV4KCdlbmQtMWMnKS5zcGxpdCgnLicp
:::WzBdKQogICAgICAgICAgICBpZiBuX2xpbmVhcyA+IDkwMDoKICAgICAgICAgICAg
:::ICAgIHNlbGYudHh0X2xvZy5kZWxldGUoJzEuMCcsICcyMDAuMCcpCiAgICAgICAg
:::ICAgIHNlbGYudHh0X2xvZy5pbnNlcnQoJ2VuZCcsIHN0cihtc2cpICsgJ1xuJywg
:::dGFnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuc2VlKCdlbmQnKQogICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdkaXNhYmxlZCcpCgog
:::ICAgICAgIGRlZiBfbGltcGlhcl9sb2coc2VsZik6CiAgICAgICAgICAgIHNlbGYu
:::dHh0X2xvZy5jb25maWd1cmUoc3RhdGU9J25vcm1hbCcpCiAgICAgICAgICAgIHNl
:::bGYudHh0X2xvZy5kZWxldGUoJzEuMCcsICdlbmQnKQogICAgICAgICAgICBzZWxm
:::LnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdkaXNhYmxlZCcpCgogICAgICAgIGRl
:::ZiBfYm9tYmVhcl9jb2xhKHNlbGYpOgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICB3aGlsZSBUcnVlOgogICAgICAgICAgICAgICAgICAgIGV2ID0gc2Vs
:::Zi5jb2xhLmdldF9ub3dhaXQoKQogICAgICAgICAgICAgICAgICAgIHRpcG8gPSBl
:::dlswXQogICAgICAgICAgICAgICAgICAgIGlmIHRpcG8gPT0gJ2xvZyc6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHNlbGYuX2xvZyhldlsxXSwgZXZbMl0pCiAgICAg
:::ICAgICAgICAgICAgICAgZWxpZiB0aXBvID09ICdwcm9nJzoKICAgICAgICAgICAg
:::ICAgICAgICAgICAgcGN0LCB0ZXh0byA9IGV2WzFdLCBldlsyXQogICAgICAgICAg
:::ICAgICAgICAgICAgICBpZiBwY3QgaXMgTm9uZToKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHNlbGYuYmFycmEuc3RvcCgpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZShtb2RlPSdpbmRldGVybWluYXRl
:::JykKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuc3RhcnQo
:::NjApCiAgICAgICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUobW9kZT0nZGV0ZXJtaW5h
:::dGUnKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25m
:::aWd1cmUodmFsdWU9bWF4KDAsIG1pbigxMDAsIHBjdCkpKQogICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9dGV4dG8p
:::CiAgICAgICAgICAgICAgICAgICAgZWxpZiB0aXBvID09ICdlc3RpbWFjaW9uJzoK
:::ICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5jb25m
:::aWd1cmUoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0ZXh0PWV2WzFdLCBm
:::Zz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ2FjZW50byddKQogICAgICAgICAg
:::ICAgICAgICAgIGVsaWYgdGlwbyA9PSAncmVzdWx0YWRvcyc6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgICMgdjIuMjY6IGxsZWdhbiBsb3MgcmVzdWx0YWRvcyBkZSBs
:::YSBidXNxdWVkYQogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9tb3N0cmFy
:::X3Jlc3VsdGFkb3MoZXZbMV0sIGV2WzJdKQogICAgICAgICAgICAgICAgICAgIGVs
:::aWYgdGlwbyA9PSAncHJlZ3VudGFyJzoKICAgICAgICAgICAgICAgICAgICAgICAg
:::IyB2Mi4xNDogZWwgaGlsbyBkZSBkZXNjYXJnYSBwaWRlIHVuYSBkZWNpc2lvbiBh
:::bAogICAgICAgICAgICAgICAgICAgICAgICAjIHVzdWFyaW8gKHJlaW50ZW50YXIg
:::Y29uIGNhbGlkYWQgbWFzIGJhamEpLiBMYQogICAgICAgICAgICAgICAgICAgICAg
:::ICAjIHJlc3B1ZXN0YSB2aWFqYSBwb3IgbGEgY29sYSBxdWUgdHJhZSBlbCBldmVu
:::dG8uCiAgICAgICAgICAgICAgICAgICAgICAgIF8sIHRpdHVsbywgdGV4dG8sIHJl
:::c3AgPSBldgogICAgICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICByID0gbWVzc2FnZWJveC5hc2t5ZXNubyh0aXR1bG8s
:::IHRleHRvKQogICAgICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgciA9IEZhbHNlCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHJlc3AucHV0X25vd2FpdChib29sKHIpKQogICAgICAgICAgICAgICAgICAgICAg
:::ICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::cGFzcwogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAnZmluJzoKICAg
:::ICAgICAgICAgICAgICAgICAgICAgc2VsZi5fZmluX3RhcmVhKGV2WzFdLCBldlsy
:::XSwgZXZbM10gaWYgbGVuKGV2KSA+IDMgZWxzZSAnJykKICAgICAgICAgICAgZXhj
:::ZXB0IHF1ZXVlLkVtcHR5OgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAg
:::ICBzZWxmLmFmdGVyKDgwLCBzZWxmLl9ib21iZWFyX2NvbGEpCgogICAgICAgICMg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::IHRhcmVhcwogICAgICAgIGRlZiBfaGFiaWxpdGFyX2FjY2lvbmVzKHNlbGYsIG9u
:::LCBncnVwbz1Ob25lKToKICAgICAgICAgICAgaWYgb246CiAgICAgICAgICAgICAg
:::ICAjIGZpbiBkZSB0YXJlYTogVE9ETyB2dWVsdmUgYSBlc3RhciBhY3Rpdm8KICAg
:::ICAgICAgICAgICAgIG5vbWJyZXMgPSBzZXQoKQogICAgICAgICAgICAgICAgZm9y
:::IGcgaW4gR1JVUE9TX0FDQ0lPTi52YWx1ZXMoKToKICAgICAgICAgICAgICAgICAg
:::ICBub21icmVzLnVwZGF0ZShnKQogICAgICAgICAgICAgICAgZXN0YWRvLCBjdXJz
:::b3IgPSAnbm9ybWFsJywgJ2hhbmQyJwogICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgbm9tYnJlcyA9IHNldChHUlVQT1NfQUNDSU9OLmdldChncnVwbywg
:::KCkpKQogICAgICAgICAgICAgICAgZXN0YWRvLCBjdXJzb3IgPSAnZGlzYWJsZWQn
:::LCAnYXJyb3cnCiAgICAgICAgICAgIGZvciBub21icmUgaW4gbm9tYnJlczoKICAg
:::ICAgICAgICAgICAgIGIgPSBnZXRhdHRyKHNlbGYsIG5vbWJyZSwgTm9uZSkKICAg
:::ICAgICAgICAgICAgIGlmIGIgaXMgbm90IE5vbmUgYW5kIGIud2luZm9fZXhpc3Rz
:::KCk6CiAgICAgICAgICAgICAgICAgICAgYi5jb25maWd1cmUoc3RhdGU9ZXN0YWRv
:::LCBjdXJzb3I9Y3Vyc29yKQoKICAgICAgICBkZWYgX2luaWNpYXIoc2VsZiwgb2Jq
:::ZXRpdm8sIGNmZywgdGV4dG8sIGdydXBvPSdkZXNjYXJnYScpOgogICAgICAgICAg
:::ICBpZiBzZWxmLl9vY3VwYWRvOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdZ
:::YSBoYXkgdW5hIHRhcmVhIGVuIGN1cnNvOyBlc3BlcmEgYSBxdWUgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICd0ZXJtaW5lLicsICdhdmlzbycpCiAgICAgICAg
:::ICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICAgICAgc2VsZi5fb2N1cGFkbyA9
:::IFRydWUKICAgICAgICAgICAgc2VsZi5faGFiaWxpdGFyX2FjY2lvbmVzKEZhbHNl
:::LCBncnVwbykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0
:::ZXh0PXRleHRvKQogICAgICAgICAgICB0aHJlYWRpbmcuVGhyZWFkKHRhcmdldD1v
:::YmpldGl2bywgYXJncz0oY2ZnLCksIGRhZW1vbj1UcnVlKS5zdGFydCgpCiAgICAg
:::ICAgICAgIHJldHVybiBUcnVlCgogICAgICAgIGRlZiBfZmluX3RhcmVhKHNlbGYs
:::IHRpcG8sIG9rLCBtZW5zYWplPScnKToKICAgICAgICAgICAgc2VsZi5fb2N1cGFk
:::byA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYuX2hhYmlsaXRhcl9hY2Npb25lcyhU
:::cnVlKQogICAgICAgICAgICBzZWxmLmJhcnJhLnN0b3AoKQogICAgICAgICAgICBz
:::ZWxmLmJhcnJhLmNvbmZpZ3VyZShtb2RlPSdkZXRlcm1pbmF0ZScpCiAgICAgICAg
:::ICAgIHNlbGYuYmFycmEuY29uZmlndXJlKHZhbHVlPTApCiAgICAgICAgICAgIGlm
:::IHRpcG8gPT0gJ2Rlc2NhcmdhJyBhbmQgb2s6CiAgICAgICAgICAgICAgICBzZWxm
:::LmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0xpc3RvLicpCiAgICAgICAgICAg
:::ICAgICAjIExhIGRlc2NhcmdhIGZ1ZSBiaWVuOiBzZSBsaW1waWEgbGEgVVJMIHBh
:::cmEgbGEgc2lndWllbnRlLgogICAgICAgICAgICAgICAgc2VsZi5fcmVzZXRfdXJs
:::KCkKICAgICAgICAgICAgZWxpZiB0aXBvID09ICdidXNxdWVkYScgYW5kIG9rOgog
:::ICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdM
:::aXN0by4nKQogICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ21ldGFkYXRvcycgYW5k
:::IG9rOgogICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0
:::ZXh0PSdNZXRhZGF0b3MgbGlzdG9zLicpCiAgICAgICAgICAgIGVsaWYgbm90IG9r
:::OgogICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0
:::PSdUZXJtaW5hZG8gY29uIGVycm9yZXMuJykKICAgICAgICAgICAgICAgIGlmIHRp
:::cG8gPT0gJ2Rlc2NhcmdhJzoKICAgICAgICAgICAgICAgICAgICBtZXNzYWdlYm94
:::LnNob3dlcnJvcigKICAgICAgICAgICAgICAgICAgICAgICAgJ0Vycm9yJywgbWVu
:::c2FqZSBvciAnTm8gc2UgcHVkbyBjb21wbGV0YXIgbGEgdGFyZWEuICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ1JldmlzYSBlbCByZWdpc3RybyBwYXJhIG3DoXMg
:::ZGV0YWxsZXMuJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICMg
:::djIuMzI6IGVsIHJlc3RvIGRlIHRhcmVhcyB0ZXJtaW5hZGFzIGVuIGxpbXBpbwog
:::ICAgICAgICAgICAgICAgIyAoZXN0aW1hY2lvbiwgY29tcHJvYmFjaW9uLCB2ZXJz
:::aW9uLCBhY3R1YWxpemFjaW9uKSBubwogICAgICAgICAgICAgICAgIyB0ZW5pYW4g
:::cmFtYSBwcm9waWEgeSBlbCBlc3RhZG8gc2UgcXVlZGFiYSBQRUdBRE8gZW4KICAg
:::ICAgICAgICAgICAgICMgwqtFc3RpbWFuZG8gdGFtYcOxby4uLsK7L8KrQ29tcHJv
:::YmFuZG8gbGEgY2FycGV0YS4uLsK7LwogICAgICAgICAgICAgICAgIyDCq0FjdHVh
:::bGl6YW5kbyB5dC1kbHAuLi7CuyBwYXJhIHNpZW1wcmUuCiAgICAgICAgICAgICAg
:::ICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J0xpc3RvLicpCgogICAg
:::ICAgIGRlZiBfdXJsX3ZhbGlkYShzZWxmKToKICAgICAgICAgICAgaWYgc2VsZi5f
:::ZW5fcGxhY2Vob2xkZXI6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ1ByaW1l
:::cm8gcGVnYSBsYSBVUkwgZGVsIHZpZGVvIGRlIFlvdVR1YmUuJywgJ2F2aXNvJykK
:::ICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIHUgPSBzZWxm
:::LmVudF91cmwuZ2V0KCkuc3RyaXAoKS5zdHJpcCgnIicpLnN0cmlwKCInIikKICAg
:::ICAgICAgICAgaWYgbm90IHU6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ0xh
:::IFVSTCBlc3TDoSB2YWPDrWEuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJl
:::dHVybiBOb25lCiAgICAgICAgICAgIGlmIG5vdCByZS5tYXRjaChyJ15odHRwcz86
:::Ly8nLCB1LCByZS5JKToKICAgICAgICAgICAgICAgIGlmIHJlLm1hdGNoKHInXnd3
:::d1wuJywgdSwgcmUuSSk6CiAgICAgICAgICAgICAgICAgICAgdSA9ICdodHRwczov
:::LycgKyB1CiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAg
:::IHNlbGYuX2xvZygnRXNvIG5vIHBhcmVjZSB1bmEgVVJMIChkZWJlIGVtcGV6YXIg
:::cG9yICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2h0dHA6Ly8gbyBo
:::dHRwczovLyknLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIHJldHVybiBO
:::b25lCiAgICAgICAgICAgICMgT0pPOiBhcXXDrSBOTyBzZSBxdWl0YSBsaXN0PTsg
:::c2kgbGEgVVJMIHRyYWUgdW5hIHBsYXlsaXN0LAogICAgICAgICAgICAjIF9hY2Np
:::b25fZGVzY2FyZ2FyIHByZWd1bnRhcsOhIHF1w6kgaGFjZXIgY29uIGVsbGEuCiAg
:::ICAgICAgICAgIHJldHVybiB1CgogICAgICAgIGRlZiBfYWNjaW9uX2VzdGltYXIo
:::c2VsZik6CiAgICAgICAgICAgIHVybCA9IHNlbGYuX3VybF92YWxpZGEoKQogICAg
:::ICAgICAgICBpZiBub3QgdXJsOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAg
:::ICAgICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICBjZmcgPSB7J3VybCc6
:::IHVybH0KICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2VzdGlt
:::YXIsIGNmZywgJ0VzdGltYW5kbyB0YW1hw7FvLi4uJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnZXN0aW1hY2lvbicpCiAgICAgICAgICAgIHNlbGYubGJsX2Vz
:::dGltYWNpb24uY29uZmlndXJlKAogICAgICAgICAgICAgICAgdGV4dD0nQ2FsY3Vs
:::YW5kby4uLicsIGZnPVRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXVsndGV4dG8yJ10p
:::CgogICAgICAgIGRlZiBfYWNjaW9uX2Rlc2NhcmdhcihzZWxmKToKICAgICAgICAg
:::ICAgdXJsID0gc2VsZi5fdXJsX3ZhbGlkYSgpCiAgICAgICAgICAgIGlmIG5vdCB1
:::cmw6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5fZ3Vh
:::cmRhcigpCiAgICAgICAgICAgIHBsYXlsaXN0ID0gRmFsc2UKICAgICAgICAgICAg
:::aWYgZXNfdXJsX3BsYXlsaXN0KHVybCk6CiAgICAgICAgICAgICAgICByID0gbWVz
:::c2FnZWJveC5hc2t5ZXNub2NhbmNlbCgKICAgICAgICAgICAgICAgICAgICAnTXVz
:::aWtBTEFOIOKAlCBsaXN0YSBkZSByZXByb2R1Y2Npw7NuJywKICAgICAgICAgICAg
:::ICAgICAgICAnRXN0YSBVUkwgcGVydGVuZWNlIGEgdW5hIGxpc3RhIGRlIHJlcHJv
:::ZHVjY2nDs24uXG5cbicKICAgICAgICAgICAgICAgICAgICAnICBTw40gIOKGkiAg
:::ZGVzY2FyZ2FyIGxhIHBsYXlsaXN0IGNvbXBsZXRhXG4nCiAgICAgICAgICAgICAg
:::ICAgICAgJyAgICAgICAgIChwYXVzYSBkZSAyIHMgZW50cmUgY2FuY2lvbmVzKVxu
:::JwogICAgICAgICAgICAgICAgICAgICcgIE5PICDihpIgIGRlc2NhcmdhciBzb2xv
:::IGVzdGEgY2FuY2nDs25cbicKICAgICAgICAgICAgICAgICAgICAnICBDYW5jZWxh
:::ciAg4oaSICBubyBkZXNjYXJnYXIgbmFkYScpCiAgICAgICAgICAgICAgICBpZiBy
:::IGlzIE5vbmU6CiAgICAgICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdEZXNjYXJn
:::YSBjYW5jZWxhZGEuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICAgICAgaWYgcjoKICAgICAgICAgICAgICAgICAgICBwbGF5
:::bGlzdCA9IFRydWUKICAgICAgICAgICAgICAgIGVsaWYgZXNfc29sb19saXN0YSh1
:::cmwpOgogICAgICAgICAgICAgICAgICAgICMgRXMgdW5hIHBsYXlsaXN0IHB1cmE6
:::IG5vIGhheSAidW5hIGNhbmNpw7NuIiBhaMOtCiAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5fbG9nKCdFc2EgVVJMIGVzIHVuYSBsaXN0YSBjb21wbGV0YTsgc2UgZGVz
:::Y2FyZ2Fyw6EgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZW50ZXJh
:::LicsICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgcGxheWxpc3QgPSBUcnVl
:::CiAgICAgICAgICAgIGNmZyA9IHsndXJsJzogdXJsLCAncGxheWxpc3QnOiBwbGF5
:::bGlzdH0KICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxvX2Rlc2Nh
:::cmdhciwgY2ZnLCAnRGVzY2FyZ2FuZG8uLi4nLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdkZXNjYXJnYScpCgogICAgICAgIGRlZiBfYWNjaW9uX2NvbXByb2Jh
:::cihzZWxmKToKICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAgICAg
:::IHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19jb21wcm9iYXIsIHt9LAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdDb21wcm9iYW5kbyBsYSBjYXJwZXRhLi4uJywg
:::J2NvbXByb2JhY2lvbicpCgogICAgICAgIGRlZiBfYWNjaW9uX2FjdHVhbGl6YXIo
:::c2VsZik6CiAgICAgICAgICAgIGlmIG5vdCBZVF9ETFA6CiAgICAgICAgICAgICAg
:::ICBzZWxmLl9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG87IGVqZWN1dGEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgIGYne19ub21icmVfaW5zdGFsYWRv
:::cigpfS4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgIHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19hY3R1YWxpemFyLCB7fSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnQWN0dWFsaXphbmRvIHl0LWRscC4uLics
:::ICdhY3R1YWxpemFjaW9uJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGlsb3MKICAgICAgICBkZWYg
:::X2hpbG9fZXN0aW1hcihzZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2Vs
:::Zi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAg
:::ICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1
:::dGEgJwogICAgICAgICAgICAgICAgICAgICAgICBmJ3tfbm9tYnJlX2luc3RhbGFk
:::b3IoKX0gcGFyYSBpbnN0YWxhcmxvLicsICdlcnJvcicpCiAgICAgICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywgJ3l0LWRscCBubyBkaXNwb25p
:::YmxlJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgICAg
:::ICBsb2coJ09idGVuaWVuZG8gaW5mb3JtYWNpw7NuIGRlbCB2aWRlby4uLicsICdn
:::cmlzJykKICAgICAgICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dh
:::cm5pbmdzJzogVHJ1ZSwgJ25vcGxheWxpc3QnOiBUcnVlLAogICAgICAgICAgICAg
:::ICAgICAgICAnc29ja2V0X3RpbWVvdXQnOiAzMCwgJ2xvZ2dlcic6IFJFR0lTVFJP
:::fQogICAgICAgICAgICAgICAgX2FudGlfYm90KG8pCiAgICAgICAgICAgICAgICBp
:::ZiBlc191cmxfcGxheWxpc3QoY2ZnWyd1cmwnXSk6CiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCcobGEgVVJMIGNvbnRpZW5lIHVuYSBwbGF5bGlzdDogbGEgZXN0aW1h
:::Y2nDs24gZXMgJwogICAgICAgICAgICAgICAgICAgICAgICAnc29sbyBkZWwgdmlk
:::ZW8gcGVnYWRvKScsICdncmlzJykKICAgICAgICAgICAgICAgIHdpdGggWVRfRExQ
:::LllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgICAgICAgICAgaW5mbyA9
:::IHlkbC5leHRyYWN0X2luZm8oY2ZnWyd1cmwnXSwgZG93bmxvYWQ9RmFsc2UpCiAg
:::ICAgICAgICAgICAgICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24nKQogICAgICAg
:::ICAgICAgICAgaWYgbm90IGR1cjoKICAgICAgICAgICAgICAgICAgICBsb2coJ05v
:::IHNlIHB1ZG8gb2J0ZW5lciBsYSBkdXJhY2nDs24gZGVsIHZpZGVvLicsICdlcnJv
:::cicpCiAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9uJywg
:::J1NpbiBkYXRvcyBwYXJhIGVzdGltYXInKSkKICAgICAgICAgICAgICAgICAgICBy
:::ZXR1cm4KICAgICAgICAgICAgICAgIGNsYXZlID0gc2VsZi5fZm10X2FjdHVhbF9z
:::b2xvKEFKVVNURVMuZ2V0KCdmb3JtYXRvJywgJ0FBQycpKQogICAgICAgICAgICAg
:::ICAgdGFtID0gZXN0aW1hcl9ieXRlcyhkdXIsIGNsYXZlLCBBSlVTVEVTLmdldCgn
:::Y2FsaWRhZCcpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBi
:::b29sKEFKVVNURVMuZ2V0KCdlbWJlYmVyJywgVHJ1ZSkpKQogICAgICAgICAgICAg
:::ICAgdGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0aXRsZScpIG9yICcnKVs6NzBdCiAg
:::ICAgICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAgICAgICAgbG9n
:::KCfimaogJyArIHRpdHVsbywgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICB0ZXh0
:::byA9IChmJ357dGFtIC8gMTA0ODU3NjouMWZ9IE1CIMK3ICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGYnZHVyYWNpw7NuIHtmbXRfdGllbShkdXIpfSDCtyAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICBmJ3tjbGF2ZX0ge0FKVVNURVMuZ2V0KCJj
:::YWxpZGFkIiwgIiIpfScucnN0cmlwKCkpCiAgICAgICAgICAgICAgICBjb2xhLnB1
:::dCgoJ2VzdGltYWNpb24nLCB0ZXh0bykpCiAgICAgICAgICAgICAgICBsb2coJ0Vz
:::dGltYWNpw7NuOiAnICsgdGV4dG8sICdvaycpCiAgICAgICAgICAgICAgICBsb2co
:::J0VsIHRhbWHDsW8gcmVhbCBwdWVkZSB2YXJpYXIgYWxnbyBzZWfDum4gbGEgZnVl
:::bnRlLicsCiAgICAgICAgICAgICAgICAgICAgJ2dyaXMnKQogICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBsb2coZidObyBz
:::ZSBwdWRvIGVzdGltYXI6IHtzZWxmLl9tc2dfZXJyb3IoZSl9JywgJ2Vycm9yJykK
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICdObyBzZSBw
:::dWRvIGVzdGltYXInKSkKICAgICAgICAgICAgZmluYWxseToKICAgICAgICAgICAg
:::ICAgIGNvbGEucHV0KCgnZmluJywgJ2VzdGltYWNpb24nLCBUcnVlLCAnJykpCgog
:::ICAgICAgIGRlZiBfZm10X2FjdHVhbF9zb2xvKHNlbGYsIGNsYXZlKToKICAgICAg
:::ICAgICAgcmV0dXJuIGNsYXZlIGlmIGNsYXZlIGluIEZPUk1BVE9TIGVsc2UgJ0FB
:::QycKCiAgICAgICAgZGVmIF9kZXNjYXJnYXJfdW5hKHNlbGYsIHVybCwgY2xhdmUs
:::IGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBjb2xhKToKICAgICAgICAgICAgIiIiRGVzY2FyZ2EgeSBjb252
:::aWVydGUgVU5BIFVSTC4gRGV2dWVsdmUgZWwgUGF0aCBmaW5hbCBvIE5vbmUuIiIi
:::CiAgICAgICAgICAgIGlmIGNsYXZlID09ICdXTUEnOgogICAgICAgICAgICAgICAg
:::cmV0dXJuIGRlc2Nhcmdhcl93bWEodXJsLCBjYWxpZGFkX2FyZywgZGVzdGlubywg
:::ZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNv
:::bGEpWzFdCiAgICAgICAgICAgIGlmIGNsYXZlID09ICdBVkknOgogICAgICAgICAg
:::ICAgICAgcmV0dXJuIGRlc2Nhcmdhcl9hdmkodXJsLCBkZXN0aW5vLCBjb2xhKVsx
:::XQogICAgICAgICAgICByZXR1cm4gZGVzY2FyZ2FyX2F1ZGlvKHVybCwgY2xhdmUs
:::IGNhbGlkYWRfYXJnLCBkZXN0aW5vLCBlbWJlYmVyLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGNvbGEpWzFdCgogICAgICAgIGRlZiBfZGVzY2Fy
:::Z2FyX2xvdGUoc2VsZiwgdXJscywgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVy
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgZGVzdGlubywgY29sYSwgdGl0
:::dWxvcz1Ob25lLCB0aXR1bG9fcGw9Tm9uZSk6CiAgICAgICAgICAgICIiIkJhamEg
:::dW5hIGxpc3RhIGRlIFVSTHMgdW5hIGEgdW5hLCBjb24gMiBzIGRlIGRlc2NhbnNv
:::IGVudHJlCiAgICAgICAgICAgIGNhbmNpb25lcyBwYXJhIG5vIHNhdHVyYXIgYSBZ
:::b3VUdWJlLiBTaXJ2ZSBhIGxhcyBwbGF5bGlzdHMKICAgICAgICAgICAgKHYyLjE1
:::KSB5IGEgbGFzIGRlc2NhcmdhcyBtdWx0aXBsZXMgZGUgbGEgYnVzcXVlZGEgKHYy
:::LjI2KS4KICAgICAgICAgICAgRGV2dWVsdmUgKGRlc2NhcmdhZGFzLCB0b3RhbCku
:::IiIiCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAg
:::ICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRvdGFs
:::ID0gbGVuKHVybHMpCiAgICAgICAgICAgIGlmIHRpdHVsb19wbDoKICAgICAgICAg
:::ICAgICAgIGxvZyhmJ1BsYXlsaXN0IMKre3RpdHVsb19wbH3CuyDigJQge3RvdGFs
:::fSB2w61kZW8ocykuJywgJ3RpdHVsbycpCiAgICAgICAgICAgIG9rYXMgPSAwCiAg
:::ICAgICAgICAgIGZhbGxvcyA9IFtdCiAgICAgICAgICAgIGZvciBpLCB1IGluIGVu
:::dW1lcmF0ZSh1cmxzKToKICAgICAgICAgICAgICAgIHRpdCA9ICh0aXR1bG9zW2ld
:::IGlmIHRpdHVsb3MgYW5kIGkgPCBsZW4odGl0dWxvcykKICAgICAgICAgICAgICAg
:::ICAgICAgICBhbmQgdGl0dWxvc1tpXSBlbHNlIHUpWzo3MF0KICAgICAgICAgICAg
:::ICAgIGlmIGk6CiAgICAgICAgICAgICAgICAgICAgdGltZS5zbGVlcCgyKSAgICMg
:::ZGVzY2Fuc28gZW50cmUgY2FuY2lvbmVzCiAgICAgICAgICAgICAgICBsb2coZidb
:::e2kgKyAxfS97dG90YWx9XSDimaoge3RpdH0nLCAndGl0dWxvJykKICAgICAgICAg
:::ICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0gc2VsZi5f
:::ZGVzY2FyZ2FyX3VuYSh1LCBjbGF2ZSwgY2FsaWRhZF9hcmcsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZW1iZWJlciwg
:::ZGVzdGlubywgY29sYSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24g
:::YXMgZTI6CiAgICAgICAgICAgICAgICAgICAgaWYgX2VzX3Jlc3RyaWNjaW9uX2Vk
:::YWQoc3RyKGUyKSk6CiAgICAgICAgICAgICAgICAgICAgICAgICMgdjIuMTU6IHZp
:::ZGVvIHJlc3RyaW5naWRvIHBvciBlZGFkOiBuaW5ndW5hIHbDrWEKICAgICAgICAg
:::ICAgICAgICAgICAgICAgIyBzaXJ2ZSBzaW4gc2VzacOzbiBhYmllcnRhLiBTZSBz
:::YWx0YSBjb24gYXZpc28KICAgICAgICAgICAgICAgICAgICAgICAgIyBjbGFybyB5
:::IGxhIGxpc3RhIHNpZ3VlIGNvbiBsYXMgZGVtw6FzIGNhbmNpb25lcy4KICAgICAg
:::ICAgICAgICAgICAgICAgICAgbG9nKGYn4pyWIFt7aSArIDF9L3t0b3RhbH1dIHt0
:::aXR9OiB0aWVuZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnUkVTVFJJ
:::Q0NJw5NOIERFIEVEQUQ7IFlvdVR1YmUgbm8gZGVqYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnYmFqYXJsYSBzaW4gc2VzacOzbiBhYmllcnRhLiBCdXNj
:::YSBvdHJhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICd2ZXJzacOzbiBz
:::aW4gbGEgcmVzdHJpY2Npw7NuLicsICdlcnJvcicpCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGZhbGxvcy5hcHBlbmQodGl0ICsgJyAocmVzdHJpY2Npw7NuIGRlIGVk
:::YWQpJykKICAgICAgICAgICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAg
:::ICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUyKSk6CiAgICAgICAg
:::ICAgICAgICAgICAgICAgICMgYmxvcXVlbyBhbnRpLWJvdDogYWJvcnRhciBwYXJh
:::IHF1ZSBlbCByZWludGVudG8KICAgICAgICAgICAgICAgICAgICAgICAgIyBhdXRv
:::bcOhdGljbyBkZSBfaGlsb19kZXNjYXJnYXIgc2UgZW5jYXJndWUKICAgICAgICAg
:::ICAgICAgICAgICAgICAgcmFpc2UKICAgICAgICAgICAgICAgICAgICBhcmNoaXZv
:::ID0gTm9uZQogICAgICAgICAgICAgICAgICAgIGxvZyhmJ+KcliBbe2kgKyAxfS97
:::dG90YWx9XSBGYWxsw7M6IHtzZWxmLl9tc2dfZXJyb3IoZTIpfScsCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICdlcnJvcicpCiAgICAgICAgICAgICAgICBpZiBhcmNo
:::aXZvIGFuZCBQYXRoKGFyY2hpdm8pLmV4aXN0cygpOgogICAgICAgICAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gZm10X3RhbShQ
:::YXRoKGFyY2hpdm8pLnN0YXQoKS5zdF9zaXplKQogICAgICAgICAgICAgICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSAn
:::PycKICAgICAgICAgICAgICAgICAgICBsb2coZicgICDinJQge1BhdGgoYXJjaGl2
:::bykubmFtZX0gICh7dGFtfSknCiAgICAgICAgICAgICAgICAgICAgICAgIGYne3Rl
:::eHRvX2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKX0nLCAnb2snKQogICAgICAg
:::ICAgICAgICAgICAgIG9rYXMgKz0gMQogICAgICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgICAgICBmYWxsb3MuYXBwZW5kKHRpdCkKICAgICAgICAgICAg
:::bG9nKGYnTGlzdGEgdGVybWluYWRhOiB7b2thc30gZGUge3RvdGFsfSBkZXNjYXJn
:::YWRhKHMpLicsCiAgICAgICAgICAgICAgICAnb2snIGlmIG5vdCBmYWxsb3MgZWxz
:::ZSAnYXZpc28nKQogICAgICAgICAgICBpZiBmYWxsb3M6CiAgICAgICAgICAgICAg
:::ICBsb2coJ1NpbiBkZXNjYXJnYXI6ICcKICAgICAgICAgICAgICAgICAgICArICcg
:::wrcgJy5qb2luKGZbOjQwXSBmb3IgZiBpbiBmYWxsb3NbOjhdKQogICAgICAgICAg
:::ICAgICAgICAgICsgKCcuLi4nIGlmIGxlbihmYWxsb3MpID4gOCBlbHNlICcnKSwg
:::J2dyaXMnKQogICAgICAgICAgICByZXR1cm4gb2thcywgdG90YWwKCiAgICAgICAg
:::ZGVmIF9kZXNjYXJnYXJfcGxheWxpc3Qoc2VsZiwgdXJsLCBjbGF2ZSwgY2FsaWRh
:::ZF9hcmcsIGVtYmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ZGVzdGlubywgY29sYSk6CiAgICAgICAgICAgICIiIkJhamEgdW5hIGxpc3RhIGVu
:::dGVyYSBkZSBZb3VUdWJlLCB1bmEgY2FuY2lvbiB0cmFzIG90cmEuCiAgICAgICAg
:::ICAgIERldnVlbHZlIChkZXNjYXJnYWRhcywgdG90YWwpLiIiIgogICAgICAgICAg
:::ICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICBsb2coJ0xleWVuZG8gbGEgbGlz
:::dGEgZGUgcmVwcm9kdWNjacOzbi4uLicsICdncmlzJykKICAgICAgICAgICAgbyA9
:::IHsncXVpZXQnOiBUcnVlLCAnbm9fd2FybmluZ3MnOiBUcnVlLAogICAgICAgICAg
:::ICAgICAgICdleHRyYWN0X2ZsYXQnOiAnaW5fcGxheWxpc3QnLCAnc29ja2V0X3Rp
:::bWVvdXQnOiAzMCwKICAgICAgICAgICAgICAgICAnbG9nZ2VyJzogUkVHSVNUUk99
:::CiAgICAgICAgICAgIF9hbnRpX2JvdChvKQogICAgICAgICAgICB3aXRoIFlUX0RM
:::UC5Zb3V0dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgaW5mbyA9IHlk
:::bC5leHRyYWN0X2luZm8odXJsLCBkb3dubG9hZD1GYWxzZSkKICAgICAgICAgICAg
:::ZW50cmFkYXMgPSBsaXN0KGluZm8uZ2V0KCdlbnRyaWVzJykgb3IgW10pCiAgICAg
:::ICAgICAgIGlmIG5vdCBlbnRyYWRhczoKICAgICAgICAgICAgICAgIGxvZygnTm8g
:::c2UgdmlvIG5pbmd1bmEgY2FuY2nDs24gZW4gbGEgbGlzdGE7IHNlIGludGVudGEg
:::JwogICAgICAgICAgICAgICAgICAgICdjb21vIHZpZGVvIHN1ZWx0by4nLCAnYXZp
:::c28nKQogICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91
:::bmEoc2luX3BsYXlsaXN0KHVybClbMF0sIGNsYXZlLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcsIGVtYmVi
:::ZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBjb2xhKQogICAgICAgICAgICAgICAgcmV0dXJuICgxIGlmIGFy
:::Y2hpdm8gZWxzZSAwKSwgMQogICAgICAgICAgICB0aXR1bG9fcGwgPSBzdHIoaW5m
:::by5nZXQoJ3RpdGxlJykgb3IgJ2xpc3RhJylbOjcwXQogICAgICAgICAgICB1cmxz
:::LCB0aXR1bG9zID0gW10sIFtdCiAgICAgICAgICAgIGZvciBlIGluIGVudHJhZGFz
:::OgogICAgICAgICAgICAgICAgdSA9IHN0cihlLmdldCgnd2VicGFnZV91cmwnKSBv
:::ciBlLmdldCgndXJsJykgb3IgJycpCiAgICAgICAgICAgICAgICBpZiB1IGFuZCBu
:::b3QgdS5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAgICAgICAgICAgICAgICAgdSA9
:::ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyB1CiAgICAgICAg
:::ICAgICAgICBpZiBub3QgdSBhbmQgZS5nZXQoJ2lkJyk6CiAgICAgICAgICAgICAg
:::ICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyBz
:::dHIoZVsnaWQnXSkKICAgICAgICAgICAgICAgIGlmIG5vdCB1LnN0YXJ0c3dpdGgo
:::J2h0dHAnKToKICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAg
:::ICAgICAgdXJscy5hcHBlbmQodSkKICAgICAgICAgICAgICAgIHRpdHVsb3MuYXBw
:::ZW5kKHN0cihlLmdldCgndGl0bGUnKSBvciB1IG9yICc/JylbOjcwXSkKICAgICAg
:::ICAgICAgcmV0dXJuIHNlbGYuX2Rlc2Nhcmdhcl9sb3RlKHVybHMsIGNsYXZlLCBj
:::YWxpZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGRlc3Rpbm8sIGNvbGEsIHRpdHVsb3M9dGl0dWxvcywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRpdHVsb19wbD10
:::aXR1bG9fcGwpCgogICAgICAgIGRlZiBfaGlsb19kZXNjYXJnYXIoc2VsZiwgY2Zn
:::KToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVm
:::IGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xv
:::ZycsIG0sIHQpKQoKICAgICAgICAgICAgIyB2Mi4yNjogY2ZnIHB1ZWRlIHRyYWVy
:::ICdsb3RlJyAoZGVzY2FyZ2FzIGRlIGxhIGJ1c3F1ZWRhKQogICAgICAgICAgICAj
:::IHNpbiAndXJsJyBpbmRpdmlkdWFsCiAgICAgICAgICAgIHVybCA9IGNmZy5nZXQo
:::J3VybCcsICcnKQogICAgICAgICAgICBjbGF2ZSA9IHNlbGYuX2ZtdF9hY3R1YWxf
:::c29sbyhBSlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKSkKICAgICAgICAgICAg
:::Y2FsaWRhZCA9IEFKVVNURVMuZ2V0KCdjYWxpZGFkJywgJzEyOGsnKQogICAgICAg
:::ICAgICBlbWJlYmVyID0gYm9vbChBSlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUp
:::KQogICAgICAgICAgICBkZXN0aW5vID0gcnV0YV9leHBhbmQoCiAgICAgICAgICAg
:::ICAgICBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVm
:::ZWN0bygpKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGlmIFlU
:::X0RMUCBpcyBOb25lOgogICAgICAgICAgICAgICAgICAgIGxvZygneXQtZGxwIG5v
:::IGVzdMOhIGluc3RhbGFkby4gRWplY3V0YSAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIGYne19ub21icmVfaW5zdGFsYWRvcigpfSBwYXJhIGluc3RhbGFybG8uJywg
:::J2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdk
:::ZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::eXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkby4nKSkKICAgICAgICAgICAgICAgICAg
:::ICByZXR1cm4KICAgICAgICAgICAgICAgIGRlc3Rpbm8ubWtkaXIocGFyZW50cz1U
:::cnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAgICAgICAgaWYgY2xhdmUgaW4g
:::KCdGTEFDJywgJ1dBVicpOgogICAgICAgICAgICAgICAgICAgIGNhbGlkYWRfYXJn
:::ID0gJzAnCiAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAg
:::IGNhbGlkYWRfYXJnID0gKHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIoY2FsaWRh
:::ZCkpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgb3IgKCcxMjgn
:::IGlmIGNsYXZlID09ICdBQUMnIGVsc2UgJzMyMCcpKQogICAgICAgICAgICAgICAg
:::aWYgY2ZnLmdldCgnbG90ZScpOgogICAgICAgICAgICAgICAgICAgICMgdjIuMjY6
:::IGRlc2NhcmdhIG11bHRpcGxlIGRlc2RlIGxhIGJ1c3F1ZWRhIChjb2xhIGRlCiAg
:::ICAgICAgICAgICAgICAgICAgIyBjYW5jaW9uZXMgZWxlZ2lkYXMgZW4gZWwgYXJi
:::b2wgZGUgcmVzdWx0YWRvcykKICAgICAgICAgICAgICAgICAgICBva2FzLCB0b3Rh
:::bCA9IHNlbGYuX2Rlc2Nhcmdhcl9sb3RlKAogICAgICAgICAgICAgICAgICAgICAg
:::ICBjZmdbJ2xvdGUnXSwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0
:::aW5vLAogICAgICAgICAgICAgICAgICAgICAgICBjb2xhKQogICAgICAgICAgICAg
:::ICAgICAgIGlmIG9rYXMgYW5kIG9rYXMgPT0gdG90YWw6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGxvZyhmJ0NhcnBldGE6IHtkZXN0aW5vfScsICdncmlzJykKICAg
:::ICAgICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2En
:::LCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBGYWxz
:::ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGYnU2UgZGVzY2Fy
:::Z2Fyb24ge29rYXN9IGRlIHt0b3RhbH0gZGUgbGEgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ3NlbGVjY2lvbi4gUmV2aXNhIGVsIHJlZ2lzdHJv
:::OyBsYXMgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2ZhbGxh
:::ZGFzIHNlIHB1ZWRlbiByZWludGVudGFyLicpKQogICAgICAgICAgICAgICAgICAg
:::IHJldHVybgogICAgICAgICAgICAgICAgaWYgY2ZnLmdldCgncGxheWxpc3QnKToK
:::ICAgICAgICAgICAgICAgICAgICBva2FzLCB0b3RhbCA9IHNlbGYuX2Rlc2Nhcmdh
:::cl9wbGF5bGlzdCgKICAgICAgICAgICAgICAgICAgICAgICAgdXJsLCBjbGF2ZSwg
:::Y2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sIGNvbGEpCiAgICAgICAgICAg
:::ICAgICAgICAgaWYgb2thcyBhbmQgb2thcyA9PSB0b3RhbDoKICAgICAgICAgICAg
:::ICAgICAgICAgICAgbG9nKGYnQ2FycGV0YToge2Rlc3Rpbm99JywgJ2dyaXMnKQog
:::ICAgICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJn
:::YScsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAg
:::ICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmJ1NlIGRlc2Nhcmdhcm9uIHtva2FzfSBkZSB7dG90YWx9
:::IGRlIGxhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdwbGF5bGlzdC4g
:::TGEgVVJMIG5vIHNlIGhhIGJvcnJhZG8gcG9yIHNpICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICdxdWllcmVzIHJlaW50ZW50YXJsby4nKSkKICAgICAgICAg
:::ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIHVybF91bmljYSA9IHNp
:::bl9wbGF5bGlzdCh1cmwpWzBdCiAgICAgICAgICAgICAgICAjIHYyLjE1OiBlc2Nh
:::bGVyYSBhdXRvbcOhdGljYSBkZSByZWludGVudG9zOiBwcmltZXJvIGxhCiAgICAg
:::ICAgICAgICAgICAjIHbDrWEgY2zDoXNpY2EgZGUgbGEgdjIuODsgc2kgWW91VHVi
:::ZSBwaWRlIGNvbmZpcm1hY2nDs24sCiAgICAgICAgICAgICAgICAjIGxhcyB2w61h
:::cyBtw7N2aWxlcyBkZSBsYSB2Mi45LiBMYSByZXN0cmljY2nDs24gZGUgZWRhZCBz
:::ZQogICAgICAgICAgICAgICAgIyBkZXRlY3RhIGFwYXJ0ZSAocmVpbnRlbnRhciBu
:::byBzaXJ2ZSkgY29uIHN1IGF2aXNvLgogICAgICAgICAgICAgICAgYXJjaGl2bywg
:::Y2xhc2UsIG1zZ19lcnIgPSBkZXNjYXJnYV9jb25fZXNjYWxlcmEoCiAgICAgICAg
:::ICAgICAgICAgICAgc2VsZiwgdXJsX3VuaWNhLCBjbGF2ZSwgY2FsaWRhZF9hcmcs
:::IGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAgICAgICAgICAgY29sYSkKICAg
:::ICAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIFBhdGgoYXJjaGl2bykuZXhpc3Rz
:::KCk6CiAgICAgICAgICAgICAgICAgICAgYXJjaGl2byA9IFBhdGgoYXJjaGl2bykK
:::ICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IHRhbSA9IGZtdF90YW0oYXJjaGl2by5zdGF0KCkuc3Rfc2l6ZSkKICAgICAgICAg
:::ICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAgICAgICAg
:::ICAgdGFtID0gJz8nCiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyUIMKhTGlz
:::dG8hICB7YXJjaGl2by5uYW1lfSAgKHt0YW19KScKICAgICAgICAgICAgICAgICAg
:::ICAgICAgZid7dGV4dG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpfScsICdv
:::aycpCiAgICAgICAgICAgICAgICAgICAgIyB2Mi4xNDogc2kgcXVlZG8gY29uIGNh
:::bGlkYWQgbWFzIGJhamEgcXVlIGxhIHBlZGlkYSwKICAgICAgICAgICAgICAgICAg
:::ICAjIHByZWd1bnRhciBzaSBzZSByZWludGVudGEgcG9yIG90cmFzIHZpYXMgKHF1
:::ZWRhcmEKICAgICAgICAgICAgICAgICAgICAjIGNvbiBsYSBtZWpvciBkZSBsYXMg
:::ZG9zKSBvIHNlIGNvbnNlcnZhIGVzdGEuCiAgICAgICAgICAgICAgICAgICAgYXJj
:::aGl2byA9IHJlaW50ZW50b19jYWxpZGFkKAogICAgICAgICAgICAgICAgICAgICAg
:::ICBzZWxmLCB1cmxfdW5pY2EsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgZGVzdGlubywgYXJjaGl2bywgY29sYSkK
:::ICAgICAgICAgICAgICAgICAgICBsb2coZidDYXJwZXRhOiB7YXJjaGl2by5wYXJl
:::bnR9JywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmlu
:::JywgJ2Rlc2NhcmdhJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgZWxpZiBj
:::bGFzZSA9PSAnZWRhZCc6CiAgICAgICAgICAgICAgICAgICAgbG9nKCfinJYgTm8g
:::c2UgcHVlZGUgZGVzY2FyZ2FyOiBlbCB2aWRlbyB0aWVuZSAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICdSRVNUUklDQ0nDk04gREUgRURBRC4gTm8gZXMgdW4gZmFs
:::bG8gZGUgbGEgJwogICAgICAgICAgICAgICAgICAgICAgICAnYXBwOiBZb3VUdWJl
:::IG5vIGRlamEgYmFqYXIgZXNlIHZpZGVvIHNpbiB1bmEgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAnc2VzacOzbiBhYmllcnRhLicsICdlcnJvcicpCiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKCdRdcOpIGhhY2VyOiBidXNjYSBvdHJhIHZlcnNpw7Nu
:::IGRlIGxhIGNhbmNpw7NuICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3NpbiBy
:::ZXN0cmljY2nDs24gZGUgZWRhZCAobHlyaWMgdmlkZW8sIHJhZGlvICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ2VkaXQsIG90cm8gY2FuYWwpIHkgZGVzY2FyZ2Eg
:::ZXNhLicsICdncmlzJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2Zp
:::bicsICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnRWwgdmlkZW8gdGllbmUgcmVzdHJpY2Npw7NuIGRlIGVkYWQ6IG5vIHNl
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3B1ZWRlIGRlc2Nhcmdh
:::ci4gQnVzY2Egb3RybyB2aWRlbyBzaW4gbGEgJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAncmVzdHJpY2Npw7NuLicpKQogICAgICAgICAgICAgICAgZWxp
:::ZiBjbGFzZSA9PSAnYm90JzoKICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBZ
:::b3VUdWJlIHBpZGnDsyB2ZXJpZmljYWNpw7NuIHBvciB0b2RhcyBsYXMgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAndsOtYXM6ICcgKyAobXNnX2VyciBvciAnJylb
:::OjI1MF0sICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgbG9nKCdTdWVsZW4g
:::ZnVuY2lvbmFyOiBlc3BlcmFyIHVub3MgbWludXRvcywgcHVsc2FyICcKICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ0N0cmwrVSAoYWN0dWFsaXphciB5dC1kbHApIG8g
:::cHJvYmFyIGNvbiBvdHJhICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3JlZCAo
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
:::ICAgICAgICAgIGxvZygnU3VlbGVuIGZ1bmNpb25hcjogZXNwZXJhciB1bm9zIG1p
:::bnV0b3MsICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdwdWxzYXIgQ3Ry
:::bCtVIChhY3R1YWxpemFyIHl0LWRscCkgbyBwcm9iYXIgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ2NvbiBvdHJhIHJlZCAoZWwgd2lmaSBkZSBjYXNhKS4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAg
:::ICAgICAgICAgICAgbG9nKCfinJYgTm8gc2UgcHVkbyBkZXNjYXJnYXI6ICcgKyBt
:::c2csICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgICAgIGxvZygnQ29uc2Vq
:::b3M6IHJldmlzYSBsYSBVUkwgeSB0dSBjb25leGnDs247IHNpICcKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdZb3VUdWJlIGNhbWJpw7MgYWxnbywgcHVsc2Eg
:::Q3RybCtVICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICcoYWN0dWFsaXph
:::ciB5dC1kbHApIHkgcmVpbnRlbnRhLicsICdncmlzJykKICAgICAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgbG9nKGYn4pyWIEVycm9yIGluZXNw
:::ZXJhZG8gKHtub21icmVfZXhjfSk6IHtlfScsICdlcnJvcicpCiAgICAgICAgICAg
:::ICAgICAgICAgdGIgPSB0cmFjZWJhY2suZm9ybWF0X2V4YyhsaW1pdD0zKQogICAg
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgd2l0
:::aCBvcGVuKExPR19FUlJPUkVTLCAnYScsIGVuY29kaW5nPSd1dGYtOCcpIGFzIGZo
:::OgogICAgICAgICAgICAgICAgICAgICAgICAgICAgZmgud3JpdGUodGIgKyAnXG4n
:::KQogICAgICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgn
:::ZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ05vIHNlIHB1ZG8gY29tcGxldGFyIGxhIGRlc2NhcmdhLiBSZXZpc2EgZWwg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICdyZWdpc3RybyBwYXJhIG3DoXMg
:::ZGV0YWxsZXMuJykpCgogICAgICAgIGRlZiBfaGlsb19jb21wcm9iYXIoc2VsZiwg
:::Y2ZnKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAgICAgICAg
:::ZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgo
:::J2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgY2FycGV0YSA9IHJ1dGFfZXhwYW5k
:::KAogICAgICAgICAgICAgICAgc3RyKEFKVVNURVMuZ2V0KCdkZXN0aW5vJywgX2Rl
:::c3Rpbm9fcG9yX2RlZmVjdG8oKSkpKQogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBpZiBub3QgY2FycGV0YS5pc19kaXIoKToKICAgICAgICAgICAgICAg
:::ICAgICBsb2coZidMYSBjYXJwZXRhIHRvZGF2w61hIG5vIGV4aXN0ZToge2NhcnBl
:::dGF9JywgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2Zp
:::bicsICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgICAgICAgICBpZiBGRlBST0JFIGlzIE5vbmU6CiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKCdmZnByb2JlIG5vIGVzdMOhIGRpc3Bvbmli
:::bGUgKHZpZW5lIGNvbiBGRm1wZWcpLiAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::IGYnRWplY3V0YSB7X25vbWJyZV9pbnN0YWxhZG9yKCl9IHBhcmEgaW5zdGFsYXJs
:::by4nLAogICAgICAgICAgICAgICAgICAgICAgICAnZXJyb3InKQogICAgICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXByb2JhY2lvbicsIFRydWUs
:::ICcnKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAg
:::IGV4dHMgPSAoJy5tNGEnLCAnLm1wMycsICcuZmxhYycsICcud2F2JywgJy53bWEn
:::LCAnLmF2aScpCiAgICAgICAgICAgICAgICBhcmNoaXZvcyA9IFtwIGZvciBwIGlu
:::IHNvcnRlZChjYXJwZXRhLnJnbG9iKCcqJykpCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBpZiBwLmlzX2ZpbGUoKSBhbmQgcC5zdWZmaXgubG93ZXIoKSBpbiBl
:::eHRzCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBhbmQgJ190bXAnIG5vdCBp
:::biBwLnBhcnRzXQogICAgICAgICAgICAgICAgbG9nKGYnQ29tcHJvYmFuZG8ge2xl
:::bihhcmNoaXZvcyl9IGFyY2hpdm8ocykgZW4gJwogICAgICAgICAgICAgICAgICAg
:::IGYne2NhcnBldGF9IC4uLicsICd0aXR1bG8nKQogICAgICAgICAgICAgICAgaWYg
:::bm90IGFyY2hpdm9zOgogICAgICAgICAgICAgICAgICAgIGxvZygnTm8gaGF5IGFy
:::Y2hpdm9zIGRlIGF1ZGlvIG8gdmlkZW8gdG9kYXbDrWEuJywgJ2dyaXMnKQogICAg
:::ICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXByb2JhY2lvbics
:::IFRydWUsICcnKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgICAgIHRvdGFsID0gMAogICAgICAgICAgICAgICAgYmFqYXMgPSAwCiAgICAg
:::ICAgICAgICAgICBmb3IgcCBpbiBhcmNoaXZvczoKICAgICAgICAgICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1
:::bigKICAgICAgICAgICAgICAgICAgICAgICAgICAgIFtzdHIoRkZQUk9CRSksICct
:::dicsICdlcnJvcicsICctc2hvd19lbnRyaWVzJywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnZm9ybWF0PWJpdF9yYXRlLGR1cmF0aW9uLHNpemUnLCAnLW9m
:::JywgJ2pzb24nLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0cihwKV0s
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5Q
:::SVBFLCBzdGRlcnI9c3VicHJvY2Vzcy5QSVBFLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgdGV4dD1UcnVlLCBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9J3Jl
:::cGxhY2UnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgdGltZW91dD0zMCkK
:::ICAgICAgICAgICAgICAgICAgICAgICAgZGF0b3MgPSBqc29uLmxvYWRzKHIuc3Rk
:::b3V0IG9yICd7fScpLmdldCgnZm9ybWF0Jywge30pCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGticHMgPSBpbnQoZmxvYXQoZGF0b3MuZ2V0KCdiaXRfcmF0ZScpIG9y
:::IDApIC8gMTAwMCkKICAgICAgICAgICAgICAgICAgICAgICAgZHVyID0gZmxvYXQo
:::ZGF0b3MuZ2V0KCdkdXJhdGlvbicpIG9yIDApCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIHRhbSA9IGludChmbG9hdChkYXRvcy5nZXQoJ3NpemUnKSBvciAwKSkKICAg
:::ICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgICAgICAgICBsb2coZifCtyB7cC5uYW1lWzo2MF19IOKAlCBubyBzZSBwdWRv
:::IGxlZXInLCAnYXZpc28nKQogICAgICAgICAgICAgICAgICAgICAgICBjb250aW51
:::ZQogICAgICAgICAgICAgICAgICAgIHRvdGFsICs9IHRhbQogICAgICAgICAgICAg
:::ICAgICAgIHRleHRvLCBuaXZlbCA9IGNsYXNlX2NhbGlkYWQocC5zdWZmaXgubG93
:::ZXIoKSwga2JwcykKICAgICAgICAgICAgICAgICAgICBpZiBuaXZlbCA9PSAyOgog
:::ICAgICAgICAgICAgICAgICAgICAgICBiYWphcyArPSAxCiAgICAgICAgICAgICAg
:::ICAgICAgdGFnID0gKCdvaycgaWYgbml2ZWwgPT0gMAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBlbHNlICgnYXZpc28nIGlmIG5pdmVsID09IDEgZWxzZSAnZXJy
:::b3InKSkKICAgICAgICAgICAgICAgICAgICBsb2coZifCtyB7cC5uYW1lWzo1OF19
:::IOKAlCB7dGV4dG99IMK3IHtmbXRfdGllbShkdXIpfSDCtyAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIGYne2ZtdF90YW0odGFtKX0nLCB0YWcpCiAgICAgICAgICAg
:::ICAgICBsb2coZidSZXN1bHRhZG86IHtsZW4oYXJjaGl2b3MpfSBhcmNoaXZvKHMp
:::IMK3ICcKICAgICAgICAgICAgICAgICAgICBmJ3tmbXRfdGFtKHRvdGFsKX0gZW4g
:::dG90YWwgwrcge2JhamFzfSBjb24gY2FsaWRhZCBiYWphJywKICAgICAgICAgICAg
:::ICAgICAgICAndGl0dWxvJykKICAgICAgICAgICAgICAgIGlmIGJhamFzOgogICAg
:::ICAgICAgICAgICAgICAgIGxvZygnQ29uc2VqbzogbG9zIGFyY2hpdm9zIG1hcmNh
:::ZG9zIGVuIHJvam8gc2UgcHVlZGVuICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::J3ZvbHZlciBhIGRlc2NhcmdhciBjb24gbcOhcyBiaXRyYXRlLicsICdncmlzJykK
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAg
:::ICAgbG9nKGYnRXJyb3IgYWwgY29tcHJvYmFyIGxhIGNhcnBldGE6IHtlfScsICdl
:::cnJvcicpCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAgICBjb2xh
:::LnB1dCgoJ2ZpbicsICdjb21wcm9iYWNpb24nLCBUcnVlLCAnJykpCgogICAgICAg
:::IGRlZiBfaGlsb19hY3R1YWxpemFyKHNlbGYsIGNmZyk6CiAgICAgICAgICAgIGNv
:::bGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycp
:::OgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAg
:::ICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGxvZygnQWN0dWFsaXphbmRvIHl0
:::LWRscCB5IG11dGFnZW4uLi4nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICBwID0g
:::c3VicHJvY2Vzcy5ydW4oCiAgICAgICAgICAgICAgICAgICAgW3N5cy5leGVjdXRh
:::YmxlLCAnLW0nLCAncGlwJywgJ2luc3RhbGwnLCAnLS11cGdyYWRlJywKICAgICAg
:::ICAgICAgICAgICAgICAgJy0tbm8td2Fybi1zY3JpcHQtbG9jYXRpb24nLCAneXQt
:::ZGxwJywgJ211dGFnZW4nXSwKICAgICAgICAgICAgICAgICAgICBzdGRvdXQ9c3Vi
:::cHJvY2Vzcy5QSVBFLCBzdGRlcnI9c3VicHJvY2Vzcy5TVERPVVQsCiAgICAgICAg
:::ICAgICAgICAgICAgdGV4dD1UcnVlLCBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9
:::J3JlcGxhY2UnLCB0aW1lb3V0PTYwMCkKICAgICAgICAgICAgICAgIGZvciBsbiBp
:::biAocC5zdGRvdXQgb3IgJycpLnN0cmlwKCkuc3BsaXRsaW5lcygpWy02Ol06CiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKCcgICAnICsgbG5bOjE2MF0sICdncmlzJykK
:::ICAgICAgICAgICAgICAgIGlmIHAucmV0dXJuY29kZSA9PSAwOgogICAgICAgICAg
:::ICAgICAgICAgIGxvZygneXQtZGxwIGFjdHVhbGl6YWRvLiBSZWluaWNpYSBsYSBh
:::cGxpY2FjacOzbiBwYXJhICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3VzYXIg
:::bGEgdmVyc2nDs24gbnVldmEuJywgJ29rJykKICAgICAgICAgICAgICAgIGVsc2U6
:::CiAgICAgICAgICAgICAgICAgICAgbG9nKCdMYSBhY3R1YWxpemFjacOzbiBmYWxs
:::w7MgKMK/c2luIGludGVybmV0PykuJywgJ2Vycm9yJykKICAgICAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgbG9nKGYnTm8gc2Ug
:::cHVkbyBlamVjdXRhciBwaXA6IHtlfScsICdlcnJvcicpCiAgICAgICAgICAgIGZp
:::bmFsbHk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdhY3R1YWxp
:::emFjaW9uJywgVHJ1ZSwgJycpKQoKICAgICAgICBkZWYgX21zZ19lcnJvcihzZWxm
:::LCBlKToKICAgICAgICAgICAgbGluZWFzID0gW2wgZm9yIGwgaW4gc3RyKGUpLnN0
:::cmlwKCkuc3BsaXRsaW5lcygpIGlmIGwuc3RyaXAoKV0KICAgICAgICAgICAgcmV0
:::dXJuIChsaW5lYXNbMF1bOjI1MF0gaWYgbGluZWFzCiAgICAgICAgICAgICAgICAg
:::ICAgZWxzZSBmJ3t0eXBlKGUpLl9fbmFtZV9ffTogc2luIGRldGFsbGVzJykKCiAg
:::ICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0gYXJyYW5xdWUKICAgICAgICBkZWYgX2FycmFucXVlKHNlbGYpOgog
:::ICAgICAgICAgICBzZWxmLl9sb2coZidNdXNpa0FMQU4gdntBUFBfVn0nLCAndGl0
:::dWxvJykKICAgICAgICAgICAgc2VsZi5fbG9nKCdOb3ZlZGFkZXMgdjIuMzI6IGVs
:::IHRlbWEgc2UgYXBsaWNhIENPTVBMRVRPIGFsICcKICAgICAgICAgICAgICAgICAg
:::ICAgICdjYW1iaWFybG8gYXVucXVlIGhheWFzIGFiaWVydG8gT3BjaW9uZXMgYW50
:::ZXMgJwogICAgICAgICAgICAgICAgICAgICAgJyhsYSBjaW50YSByb2phLCBsYSB0
:::YWJsYSwgbG9zIGRlc3BsZWdhYmxlcywgZWwgJwogICAgICAgICAgICAgICAgICAg
:::ICAgJ3JlZ2lzdHJvIHkgbGEgdGlwb2dyYWZpYSB5YSBubyBzZSBxdWVkYW4gZGVs
:::ICcKICAgICAgICAgICAgICAgICAgICAgICd0ZW1hIGFudGVyaW9yKSwgbGFzIGRl
:::c2NhcmdhcyBNUDMgMTkyay8yNTZrLycKICAgICAgICAgICAgICAgICAgICAgICcz
:::MjBrIHZ1ZWx2ZW4gYSBmdW5jaW9uYXIgeSBlbCBlc3RhZG8geWEgbm8gc2UgJwog
:::ICAgICAgICAgICAgICAgICAgICAgJ3F1ZWRhIHBlZ2FkbyBlbiDCq0VzdGltYW5k
:::by4uLsK7L8KrQ29tcHJvYmFuZG8uLi7Cuy4gJwogICAgICAgICAgICAgICAgICAg
:::ICAgJ0N0cmwrVTogYWN0dWFsaXphciB5dC1kbHAgwrcgQ3RybCtMOiBsaW1waWFy
:::ICcKICAgICAgICAgICAgICAgICAgICAgICdyZWdpc3RybycsICdncmlzJykKICAg
:::ICAgICAgICAgdGhyZWFkaW5nLlRocmVhZCh0YXJnZXQ9c2VsZi5faGlsb192ZXJz
:::aW9uLCBkYWVtb249VHJ1ZSkuc3RhcnQoKQoKICAgICAgICBkZWYgX2hpbG9fdmVy
:::c2lvbihzZWxmKToKICAgICAgICAgICAgY29sYSA9IHNlbGYuY29sYQoKICAgICAg
:::ICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xh
:::LnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgaWYgWVRfRExQIGlzIE5v
:::bmU6CiAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxh
:::ZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgIGYne19ub21icmVfaW5z
:::dGFsYWRvcigpfSBwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgnZmluJywgJ3ZlcnNpb24nLCBUcnVlLCAnJykpCiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgaW5zdGFsYWRhID0gWVRfRExQLnZlcnNpb24uX192ZXJzaW9uX18KICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIGluc3Rh
:::bGFkYSA9ICc/JwogICAgICAgICAgICB1bHRpbWEgPSBOb25lCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHdpdGggdXJsb3BlbignaHR0cHM6Ly9weXBp
:::Lm9yZy9weXBpL3l0LWRscC9qc29uJywgdGltZW91dD0xMikgYXMgcjoKICAgICAg
:::ICAgICAgICAgICAgICB1bHRpbWEgPSBqc29uLmxvYWRzKHIucmVhZCgpLmRlY29k
:::ZSgndXRmLTgnKSlbJ2luZm8nXVsndmVyc2lvbiddCiAgICAgICAgICAgIGV4Y2Vw
:::dCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICB1bHRpbWEgPSBOb25lCiAgICAg
:::ICAgICAgIGlmIHVsdGltYSBpcyBOb25lOgogICAgICAgICAgICAgICAgbG9nKGYn
:::eXQtZGxwOiB2ZXJzacOzbiB7aW5zdGFsYWRhfSAnCiAgICAgICAgICAgICAgICAg
:::ICAgJyhubyBzZSBwdWRvIGNvbXByb2JhciBzaSBoYXkgbm92ZWRhZGVzKS4nLCAn
:::Z3JpcycpCiAgICAgICAgICAgIGVsaWYgc3RyKHVsdGltYSkgPT0gc3RyKGluc3Rh
:::bGFkYSk6CiAgICAgICAgICAgICAgICBsb2coZid5dC1kbHA6IGVuIGxhIHVsdGlt
:::YSB2ZXJzaW9uICh7aW5zdGFsYWRhfSkuJywgJ2luZm8nKQogICAgICAgICAgICBl
:::bHNlOgogICAgICAgICAgICAgICAgbG9nKGYneXQtZGxwOiBoYXkgdmVyc2lvbiBu
:::dWV2YSAoe3VsdGltYX0pOyBpbnN0YWxhZGE6ICcKICAgICAgICAgICAgICAgICAg
:::ICBmJ3tpbnN0YWxhZGF9LiBQdWxzYSBDdHJsK1UgcGFyYSBhY3R1YWxpemFyLics
:::ICdhdmlzbycpCiAgICAgICAgICAgIGlmIEZGTVBFRyBpcyBOb25lOgogICAgICAg
:::ICAgICAgICAgbG9nKGYnRkZtcGVnOiBOTyBFTkNPTlRSQURPIOKAlCBlamVjdXRh
:::IHtfbm9tYnJlX2luc3RhbGFkb3IoKX0gJwogICAgICAgICAgICAgICAgICAgICdw
:::YXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAgICAgICAgZWxzZToKICAg
:::ICAgICAgICAgICAgIGxvZyhmJ0ZGbXBlZzogT0sgKHtGRk1QRUd9KScsICdncmlz
:::JykKICAgICAgICAgICAgbG9nKCdDYXJwZXRhIGRlIGd1YXJkYWRvOiAnICsgc3Ry
:::KEFKVVNURVMuZ2V0KCdkZXN0aW5vJykpLCAnZ3JpcycpCiAgICAgICAgICAgIGNv
:::bGEucHV0KCgnZmluJywgJ3ZlcnNpb24nLCBUcnVlLCAnJykpCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIG1haW4KZGVmIG1haW4oKToKICAgIF9yZWNvbmZpZ3VyYXJfc2Fs
:::aWRhKCkKICAgICMgW3YyLjI0XSBQYXLDoW1ldHJvIG9wY2lvbmFsIC0tYXZpc28t
:::bGlzdG8gQVJDSElWTyAoc29sbyBsbyBwYXNhIGVsCiAgICAjIGluc3RhbGFkb3Ig
:::LnNoIGRlIExpbnV4KTogZW4gY3VhbnRvIGxhIHZlbnRhbmEgZXN0w6EgY3JlYWRh
:::IHkKICAgICMgZGlidWphZGEsIHNlIGVzY3JpYmUgQVJDSElWTy4gRWwgLnNoIGVz
:::cGVyYSBlc2UgYXJjaGl2byB5LCBhbAogICAgIyBhcGFyZWNlciwgY2llcnJhIHN1
:::IHRlcm1pbmFsIGRlamFuZG8gbGEgR1VJIHNvbGEgKGlndWFsIHF1ZSBlbAogICAg
:::IyAuYmF0IGVuIFdpbmRvd3MgY29uIHN0YXJ0ICIiIHB5dGhvbncuZXhlKS4gRW4g
:::V2luZG93cyBubyBzZSBwYXNhCiAgICAjIHkgZXN0byBubyBzZSB1c2EuCiAgICBh
:::cmNoaXZvX2xpc3RvID0gTm9uZQogICAgYXJncyA9IHN5cy5hcmd2WzE6XQogICAg
:::aWYgJy0tYXZpc28tbGlzdG8nIGluIGFyZ3M6CiAgICAgICAgaSA9IGFyZ3MuaW5k
:::ZXgoJy0tYXZpc28tbGlzdG8nKQogICAgICAgIGlmIGkgKyAxIDwgbGVuKGFyZ3Mp
:::OgogICAgICAgICAgICBhcmNoaXZvX2xpc3RvID0gYXJnc1tpICsgMV0KICAgICMg
:::W3YyLjI1XSBHdWFyZGFyIGxhIHJ1dGEgZGVsIGluc3RhbGFkb3IgcXVlIG5vcyBo
:::YSBsYW56YWRvICh2ZXIKICAgICMgX2d1YXJkYXJfaW5zdGFsYWRvcl9kZXNkZV9l
:::bnRvcm5vKS4KICAgIF9ndWFyZGFyX2luc3RhbGFkb3JfZGVzZGVfZW50b3Jubygp
:::CiAgICBpZiBub3QgVEtfT0s6CiAgICAgICAgcHJpbnQoJ0VzdGEgYXBsaWNhY2nD
:::s24gbmVjZXNpdGEgVGtpbnRlciAoaW50ZXJmYXogZ3LDoWZpY2EpLicpCiAgICAg
:::ICAgcHJpbnQoJ0VsIFB5dGhvbiBhY3R1YWwgbm8gbG8gaW5jbHV5ZS4nKQogICAg
:::ICAgIHByaW50KCdWdWVsdmUgYSBlamVjdXRhciAnICsgX25vbWJyZV9pbnN0YWxh
:::ZG9yKCkKICAgICAgICAgICAgICArICcgcGFyYSBpbnN0YWxhciBlbCBQeXRob24g
:::YWRlY3VhZG8uJykKICAgICAgICByZXR1cm4gMQogICAgY29tcHJvYmFyX2VudG9y
:::bm8oKQogICAgYXBwID0gQXBwKCkKICAgIGlmIGFyY2hpdm9fbGlzdG86CiAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAjIERpYnVqYXIgbGEgdmVudGFuYSBZQSAoYW50
:::ZXMgZGUgbWFpbmxvb3ApIHBhcmEgcXVlIGVsIC5zaAogICAgICAgICAgICAjIGNp
:::ZXJyZSBzdSB0ZXJtaW5hbCBlbiBlbCBtb21lbnRvIGV4YWN0bzogbmkgYW50ZXMg
:::KHF1ZWRhcsOtYQogICAgICAgICAgICAjIHVuIHZhY8OtbyBzaW4gdmVudGFuYSkg
:::bmkgZGVzcHXDqXMgKHNvYnJhcsOtYSB1biB0ZXJtaW5hbCkuCiAgICAgICAgICAg
:::IGFwcC51cGRhdGVfaWRsZXRhc2tzKCkKICAgICAgICAgICAgYXBwLnVwZGF0ZSgp
:::CiAgICAgICAgICAgIHdpdGggb3BlbihhcmNoaXZvX2xpc3RvLCAndycsIGVuY29k
:::aW5nPSd1dGYtOCcpIGFzIF9mOgogICAgICAgICAgICAgICAgX2Yud3JpdGUoJ29r
:::JykKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBwYXNzCiAg
:::ICBhcHAubWFpbmxvb3AoKQogICAgcmV0dXJuIDAKCgppZiBfX25hbWVfXyA9PSAn
:::X19tYWluX18nOgogICAgdHJ5OgogICAgICAgIHN5cy5leGl0KG1haW4oKSkKICAg
:::IGV4Y2VwdCBTeXN0ZW1FeGl0OgogICAgICAgIHJhaXNlCiAgICBleGNlcHQgQmFz
:::ZUV4Y2VwdGlvbjoKICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggb3BlbihM
:::T0dfRVJST1JFUywgJ2EnLCBlbmNvZGluZz0ndXRmLTgnKSBhcyBmaDoKICAgICAg
:::ICAgICAgICAgIGZoLndyaXRlKHRyYWNlYmFjay5mb3JtYXRfZXhjKCkgKyAnXG4n
:::KQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKICAg
:::ICAgICByYWlzZQo=
