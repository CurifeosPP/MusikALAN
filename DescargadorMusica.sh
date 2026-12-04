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
V_LOCAL="2.31"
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
:::dWVzdCBpbXBvcnQgUmVxdWVzdCwgdXJsb3BlbgoKQVBQX1YgPSAnMi4zMScKQVBQ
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
:::b21wcm9iYXInLCksCiAgICAnYWN0dWFsaXphY2lvbic6ICgpLAogICAgIyB2Mi4z
:::MTogZWwgY29tcGxldGFkb3IgZGUgbWV0YWRhdG9zIHNvbG8gZGVzYWN0aXZhIFNV
:::IGJvdG9uCiAgICAnbWV0YWRhdG9zJzogKCdidG5fb3BfbWV0YScsKSwKfQoKCmRl
:::ZiBfY29tcGxldGFyX2NhbmFsZXMoaXRlbXMsIGhpbG9zPTYpOgogICAgIiIidjIu
:::Mjc6IGxhIGLDunNxdWVkYSBwbGFuYSBkZSBZb3VUdWJlIE11c2ljIHRyYWUgc29s
:::byBpZCB5IHTDrXR1bG8KICAgIChzaW4gY2FuYWwpLiBFc3RvIGNvbXBsZXRhIGVs
:::IENBTkFMIGRlIGNhZGEgcmVzdWx0YWRvIGNvbiBlbAogICAgZW5kcG9pbnQgcMO6
:::YmxpY28gb2VtYmVkIGRlIFlvdVR1YmU6IHVuYSBwZXRpY2nDs24gSFRUUCBsaWdl
:::cmEgcXVlCiAgICBOTyBwYXNhIHBvciBsYSB2ZXJpZmljYWNpw7NuIGFudGktYm90
:::IGRlbCByZXByb2R1Y3RvciAoYSBkaWZlcmVuY2lhCiAgICBkZSBleHRyYWVyIGNh
:::ZGEgdmlkZW8gY29uIHl0LWRscCwgcXVlIHPDrSBsYSBkaXNwYXJhKS4gVmEgZW4K
:::ICAgIHBhcmFsZWxvIHkgZXMgYmVzdC1lZmZvcnQ6IGxvIHF1ZSBubyBzZSBjb21w
:::bGV0ZSBzZSBtdWVzdHJhIGNvbgogICAgwqvigJTCuyB5IGphbcOhcyByb21wZSBs
:::YSBsaXN0YSB5YSBjb25zZWd1aWRhLiIiIgogICAgdHJ5OgogICAgICAgIGZyb20g
:::Y29uY3VycmVudC5mdXR1cmVzIGltcG9ydCBUaHJlYWRQb29sRXhlY3V0b3IKICAg
:::IGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuCgogICAgZGVmIHRyYWJh
:::am8oaXQpOgogICAgICAgIHRyeToKICAgICAgICAgICAgdSA9ICgnaHR0cHM6Ly93
:::d3cueW91dHViZS5jb20vb2VtYmVkP3VybD0nCiAgICAgICAgICAgICAgICAgKyAn
:::aHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0nICsgaXRbJ2lkJ10KICAg
:::ICAgICAgICAgICAgICArICcmZm9ybWF0PWpzb24nKQogICAgICAgICAgICByID0g
:::dXJsb3BlbihSZXF1ZXN0KHUsIGhlYWRlcnM9eydVc2VyLUFnZW50JzogJ01vemls
:::bGEvNS4wJ30pLAogICAgICAgICAgICAgICAgICAgICAgICB0aW1lb3V0PTEwKQog
:::ICAgICAgICAgICBkID0ganNvbi5sb2FkcyhyLnJlYWQoKS5kZWNvZGUoJ3V0Zi04
:::JykpCiAgICAgICAgICAgIGNhbmFsID0gc3RyKGQuZ2V0KCdhdXRob3JfbmFtZScp
:::IG9yICcnKS5zdHJpcCgpCiAgICAgICAgICAgICMgbG9zIGNhbmFsZXMgZGUgbcO6
:::c2ljYSBkZSBZb3VUdWJlIGxsZXZhbiBlbCBzdWZpam8gwqsgLSBUb3BpY8K7CiAg
:::ICAgICAgICAgIGNhbmFsID0gcmUuc3ViKHInXHMrLVxzK1RvcGljJCcsICcnLCBj
:::YW5hbCkuc3RyaXAoKQogICAgICAgICAgICBpZiBjYW5hbDoKICAgICAgICAgICAg
:::ICAgIGl0WydjYW5hbCddID0gY2FuYWxbOjM4XQogICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb246CiAgICAgICAgICAgIHBhc3MKCiAgICB0cnk6CiAgICAgICAgd2l0aCBU
:::aHJlYWRQb29sRXhlY3V0b3IobWF4X3dvcmtlcnM9bWF4KDEsIGhpbG9zKSkgYXMg
:::cG9vbDoKICAgICAgICAgICAgbGlzdChwb29sLm1hcCh0cmFiYWpvLCBpdGVtcykp
:::CiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHBhc3MKCgpkZWYgX2l0ZW1z
:::X2RlX2J1c3F1ZWRhKGluZm8pOgogICAgIiIiQ29udmllcnRlIGxhcyBlbnRyYWRh
:::cyBwbGFuYXMgZGUgdW5hIGJ1c3F1ZWRhIChkZSBZb3VUdWJlIE11c2ljCiAgICBv
:::IGRlIFlvdVR1YmUpIGVuIGxhIGxpc3RhIGRlIGRpY3RzIHF1ZSBwaW50YSBsYSB0
:::YWJsYSBkZWwgYnVzY2Fkb3IuCiAgICBTZSBxdWVkYSBzb2xvIGNvbiBWSURFT1Mg
:::aW5kaXZpZHVhbGVzIChkZXNjYXJ0YSBhbGJ1bWVzLCBsaXN0YXMgeQogICAgYXJ0
:::aXN0YXMgcXVlIGN1ZWxhbiBlbiBsYSBidXNxdWVkYSBkZSBNdXNpYyksIHF1aXRh
:::IGR1cGxpY2Fkb3MgeQogICAgbm9ybWFsaXphIGxhcyBVUkxzIGEgd3d3LnlvdXR1
:::YmUuY29tL3dhdGNoP3Y9Li4uIiIiCiAgICBpdGVtcyA9IFtdCiAgICB2aXN0b3Mg
:::PSBzZXQoKQogICAgZm9yIGUgaW4gKGluZm8uZ2V0KCdlbnRyaWVzJykgb3IgW10p
:::OgogICAgICAgIHUgPSBzdHIoZS5nZXQoJ3VybCcpIG9yIGUuZ2V0KCd3ZWJwYWdl
:::X3VybCcpIG9yICcnKQogICAgICAgIGVpZCA9IHN0cihlLmdldCgnaWQnKSBvciAn
:::JykKICAgICAgICBpZiB1IGFuZCBub3QgdS5zdGFydHN3aXRoKCdodHRwJyk6CiAg
:::ICAgICAgICAgIHUgPSAnaHR0cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0n
:::ICsgKGVpZCBvciB1KQogICAgICAgIGVsaWYgbm90IHUgYW5kIGVpZDoKICAgICAg
:::ICAgICAgdSA9ICdodHRwczovL3d3dy55b3V0dWJlLmNvbS93YXRjaD92PScgKyBl
:::aWQKICAgICAgICBpZiBub3QgdS5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAgICAg
:::ICAgIGNvbnRpbnVlCiAgICAgICAgaWYgJy93YXRjaCcgbm90IGluIHUgYW5kICd5
:::b3V0dS5iZS8nIG5vdCBpbiB1OgogICAgICAgICAgICBjb250aW51ZSAgIyBhbGJ1
:::bSwgbGlzdGEgZGUgcmVwcm9kdWNjaW9uIG8gYXJ0aXN0YQogICAgICAgIG0gPSAo
:::cmUuc2VhcmNoKHInWz8mXXY9KFtBLVphLXowLTlfLV17Nix9KScsIHUpCiAgICAg
:::ICAgICAgICBvciByZS5zZWFyY2gocid5b3V0dVwuYmUvKFtBLVphLXowLTlfLV17
:::Nix9KScsIHUpKQogICAgICAgIHZpZCA9IG0uZ3JvdXAoMSkgaWYgbSBlbHNlIChl
:::aWQgb3IgTm9uZSkKICAgICAgICBpZiBub3QgdmlkIG9yIHZpZCBpbiB2aXN0b3M6
:::CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgdmlzdG9zLmFkZCh2aWQpCiAg
:::ICAgICAgdSA9IHJlLnN1YihyJ15odHRwcz86Ly9tdXNpY1wueW91dHViZVwuY29t
:::LycsCiAgICAgICAgICAgICAgICAgICAnaHR0cHM6Ly93d3cueW91dHViZS5jb20v
:::JywgdSkKICAgICAgICBkdXIgPSBlLmdldCgnZHVyYXRpb24nKQogICAgICAgIGl0
:::ZW1zLmFwcGVuZChkaWN0KAogICAgICAgICAgICB1cmw9dSwKICAgICAgICAgICAg
:::aWQ9dmlkLAogICAgICAgICAgICB0aXR1bG89c3RyKGUuZ2V0KCd0aXRsZScpIG9y
:::ICc/JylbOjkwXSwKICAgICAgICAgICAgY2FuYWw9c3RyKGUuZ2V0KCdjaGFubmVs
:::Jykgb3IgZS5nZXQoJ3VwbG9hZGVyJykgb3IgJycpWzozOF0sCiAgICAgICAgICAg
:::IGR1cj0oaW50KGR1cikgaWYgaXNpbnN0YW5jZShkdXIsIChpbnQsIGZsb2F0KSkK
:::ICAgICAgICAgICAgICAgICBhbmQgZHVyIGVsc2UgTm9uZSkpKQogICAgcmV0dXJu
:::IGl0ZW1zCgoKZGVmIGVzX3VybF9wbGF5bGlzdCh1cmwpOgogICAgIiIiVHJ1ZSBz
:::aSBsYSBVUkwgcGVydGVuZWNlIGEgdW5hIGxpc3RhIGRlIHJlcHJvZHVjY2nDs24g
:::KGxsZXZhIGxpc3Q9KS4iIiIKICAgIHRyeToKICAgICAgICByZXR1cm4gJ2xpc3Qn
:::IGluIHBhcnNlX3FzKHVybHBhcnNlKHVybCkucXVlcnkpCiAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBlc19zb2xvX2xpc3Rh
:::KHVybCk6CiAgICAiIiJUcnVlIHNpIGxhIFVSTCBlcyB1bmEgcGxheWxpc3QgcHVy
:::YSwgc2luIHZpZGVvIGluZGl2aWR1YWwgKHNpbiB2PSkuIiIiCiAgICB0cnk6CiAg
:::ICAgICAgcCA9IHVybHBhcnNlKHVybCkKICAgICAgICBpZiAndicgaW4gcGFyc2Vf
:::cXMocC5xdWVyeSkgb3IgJ3lvdXR1LmJlJyBpbiAocC5uZXRsb2Mgb3IgJycpOgog
:::ICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICByZXR1cm4gKHAucGF0aCBv
:::ciAnJykucnN0cmlwKCcvJykuZW5kc3dpdGgoJy9wbGF5bGlzdCcpCiAgICBleGNl
:::cHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiBydXRhX2V4
:::cGFuZChwKToKICAgICIiIkNvbnZpZXJ0ZSBsbyBlc2NyaXRvIGVuIGVsIGNhbXBv
:::IGRlIGNhcnBldGEgZW4gdW5hIHJ1dGEgZGUKICAgIHZlcmRhZDogZXhwYW5kZSB+
:::IHkgfnVzdWFyaW8gKG9zLnBhdGguZXhwYW5kdmFycyBOTyBsb3MgZXhwYW5kZSkK
:::ICAgIHkgbGFzIHZhcmlhYmxlcyBkZSBlbnRvcm5vLCB5IHF1aXRhIGNvbWlsbGFz
:::IHNvYnJhbnRlcy4iIiIKICAgIHJldHVybiBQYXRoKG9zLnBhdGguZXhwYW5kdXNl
:::cigKICAgICAgICBvcy5wYXRoLmV4cGFuZHZhcnMoc3RyKHApLnN0cmlwKCkuc3Ry
:::aXAoJyInKSkpKQoKCmRlZiBhYnJpcl9jYXJwZXRhKHJ1dGEpOgogICAgIiIiQWJy
:::ZSBsYSBjYXJwZXRhIGVuIGVsIGdlc3RvciBkZSBhcmNoaXZvcyBkZWwgc2lzdGVt
:::YS4KICAgIERldnVlbHZlIFRydWUgc2kgc2UgbGFuem8gYWxndW4gdmlzb3IgKHYy
:::LjI4KS4gRW4gTGludXggeGRnLW9wZW4KICAgIGEgdmVjZXMgbm8gZXhpc3RlLCBv
:::IGV4aXN0ZSBwZXJvIG5vIHNhYmUgcXVlIGhhY2VyIGNvbiBsYSBydXRhCiAgICAo
:::c2luIEdWZnMsIHNpbiBuYXZlZ2Fkb3IgcG9yIGRlZmVjdG8uLi4pIHkgc2FsaWEg
:::c2luIGFicmlyIE5BREEgeQogICAgc2luIGF2aXNhcjogYWhvcmEgc2UgcHJ1ZWJh
:::biB2YXJpb3Mgdmlzb3JlcyBwb3Igb3JkZW4geSBlbCBxdWUKICAgIGZhbGxlIHJh
:::cGlkbyBkZWphIHBhc28gYWwgc2lndWllbnRlLiBXaW5kb3dzIG5vIGNhbWJpYS4i
:::IiIKICAgIHAgPSBzdHIocnV0YSkKICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgIG9zLnN0YXJ0ZmlsZShwKSAgIyBub3FhOiBz
:::b2xvIFdpbmRvd3MKICAgICAgICAgICAgcmV0dXJuIFRydWUKICAgICAgICBleGNl
:::cHQgRXhjZXB0aW9uOgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgIHZpc29y
:::ZXMgPSAoCiAgICAgICAgKFsneGRnLW9wZW4nLCBwXSwgVHJ1ZSksICAgICAgIyBn
:::ZW5lcmljbzogbWlyYXIgc2kgZmFsbGEgcmFwaWRvCiAgICAgICAgKFsnZ2lvJywg
:::J29wZW4nLCBwXSwgVHJ1ZSksCiAgICAgICAgKFsna2RlLW9wZW41JywgcF0sIEZh
:::bHNlKSwKICAgICAgICAoWydrZGUtb3BlbicsIHBdLCBGYWxzZSksCiAgICAgICAg
:::KFsncGNtYW5mbS1xdCcsIHBdLCBGYWxzZSksCiAgICAgICAgKFsndGh1bmFyJywg
:::cF0sIEZhbHNlKSwKICAgICAgICAoWyduYXV0aWx1cycsIHBdLCBGYWxzZSksCiAg
:::ICAgICAgKFsnZG9scGhpbicsIHBdLCBGYWxzZSksCiAgICApCiAgICBmb3IgY21k
:::LCBlc3BlcmFyIGluIHZpc29yZXM6CiAgICAgICAgZXhlID0gc2h1dGlsLndoaWNo
:::KGNtZFswXSkKICAgICAgICBpZiBub3QgZXhlOgogICAgICAgICAgICBjb250aW51
:::ZQogICAgICAgIHRyeToKICAgICAgICAgICAgcHJvYyA9IHN1YnByb2Nlc3MuUG9w
:::ZW4oCiAgICAgICAgICAgICAgICBjbWQsIHN0ZG91dD1zdWJwcm9jZXNzLkRFVk5V
:::TEwsCiAgICAgICAgICAgICAgICBzdGRlcnI9c3VicHJvY2Vzcy5ERVZOVUxMLCBz
:::dGFydF9uZXdfc2Vzc2lvbj1UcnVlKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgaWYgbm90IGVzcGVyYXI6CiAg
:::ICAgICAgICAgIHJldHVybiBUcnVlCiAgICAgICAgIyBMb3MgZ2VuZXJpY29zICh4
:::ZGctb3Blbi9naW8pIGEgdmVjZXMgc2FsZW4gYWwgaW5zdGFudGUgY29uIHVuCiAg
:::ICAgICAgIyBlcnJvciAoc2luIEdWZnMsIHNpbiBuYWRhIGFzb2NpYWRvLi4uKS4g
:::U2kgc2lndWUgdml2byBvIHNhbGlvCiAgICAgICAgIyBiaWVuLCBmdW5jaW9ubzsg
:::c2kgbm8sIHByb2JhbW9zIGVsIHNpZ3VpZW50ZSB2aXNvci4KICAgICAgICB0cnk6
:::CiAgICAgICAgICAgIHRpbWUuc2xlZXAoMC40KQogICAgICAgICAgICBpZiBwcm9j
:::LnBvbGwoKSBpcyBOb25lIG9yIHByb2MucG9sbCgpID09IDA6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gVHJ1ZQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAg
:::ICAgICAgIHJldHVybiBUcnVlCiAgICByZXR1cm4gRmFsc2UKCgojIC0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0gZmZtcGVnCmRlZiBidXNjYXJfZmZtcGVnKCk6CiAgICBleGUgPSBz
:::aHV0aWwud2hpY2goJ2ZmbXBlZycpCiAgICBpZiBleGU6CiAgICAgICAgcmV0dXJu
:::IFBhdGgoZXhlKQogICAgY2FuZGlkYXRvcyA9IFsKICAgICAgICBBUFBfRElSIC8g
:::J2ZmbXBlZycgLyAnYmluJyAvICdmZm1wZWcuZXhlJywKICAgICAgICBBUFBfRElS
:::IC8gJ2ZmbXBlZycgLyAnYmluJyAvICdmZm1wZWcnLAogICAgICAgIEFQUF9ESVIg
:::LyAncnVudGltZScgLyAnZmZtcGVnLmV4ZScsCiAgICBdCiAgICBmb3IgcCBpbiBj
:::YW5kaWRhdG9zOgogICAgICAgIGlmIHAuZXhpc3RzKCk6CiAgICAgICAgICAgIHJl
:::dHVybiBwCiAgICByZXR1cm4gTm9uZQoKCmRlZiBidXNjYXJfZmZwcm9iZShmZm1w
:::ZWcpOgogICAgaWYgZmZtcGVnIGlzIE5vbmU6CiAgICAgICAgcmV0dXJuIHNodXRp
:::bC53aGljaCgnZmZwcm9iZScpCiAgICBwID0gZmZtcGVnLndpdGhfbmFtZSgnZmZw
:::cm9iZS5leGUnIGlmIG9zLm5hbWUgPT0gJ250JyBlbHNlICdmZnByb2JlJykKICAg
:::IGlmIHAuZXhpc3RzKCk6CiAgICAgICAgcmV0dXJuIHAKICAgIHJldHVybiBzaHV0
:::aWwud2hpY2goJ2ZmcHJvYmUnKQoKCllUX0RMUCA9IE5vbmUgICAjIG3Ds2R1bG8g
:::eXRfZGxwOyBzZSByZWxsZW5hIGVuIGNvbXByb2Jhcl9lbnRvcm5vKCkKRkZNUEVH
:::ID0gTm9uZSAgICMgcnV0YSBkZSBmZm1wZWcKRkZQUk9CRSA9IE5vbmUgICMgcnV0
:::YSBkZSBmZnByb2JlCgoKZGVmIGNvbXByb2Jhcl9lbnRvcm5vKCk6CiAgICBnbG9i
:::YWwgWVRfRExQLCBGRk1QRUcsIEZGUFJPQkUKICAgIHRyeToKICAgICAgICBpbXBv
:::cnQgeXRfZGxwIGFzIG1vZAogICAgICAgIFlUX0RMUCA9IG1vZAogICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICBGRk1QRUcgPSBidXNjYXJfZmZt
:::cGVnKCkKICAgIEZGUFJPQkUgPSBidXNjYXJfZmZwcm9iZShGRk1QRUcpCgoKY2xh
:::c3MgUmVnaXN0cm86CiAgICAiIiJMb2dnZXIgcGFyYSB5dC1kbHA6IHJlZW52w61h
:::IGF2aXNvcy9lcnJvcmVzIGFsIHJlZ2lzdHJvIGRlIGxhIEdVSS4iIiIKCiAgICBk
:::ZWYgX19pbml0X18oc2VsZik6CiAgICAgICAgc2VsZi5sb2cgPSBOb25lICAjIGxh
:::IEdVSSBsbyBjb25lY3RhOiBsb2cobWVuc2FqZSwgZXRpcXVldGEpCgogICAgZGVm
:::IGRlYnVnKHNlbGYsIG0pOgogICAgICAgIHBhc3MKCiAgICAjIEF2aXNvcyBpbnRl
:::cm5vcyBkZSB5dC1kbHAgcXVlIHNvbG8gbWV0ZW4gcnVpZG8gZW4gZWwgcmVnaXN0
:::cm8uCiAgICAjIHYyLjEzOiBZb3VUdWJlIGVtaXRlIHRyZXMgYXZpc29zIElORk9S
:::TUFUSVZPUyBlbiBjYXNpIHRvZGFzIGxhcwogICAgIyBkZXNjYXJnYXMgKGV4cGVy
:::aW1lbnRvcyBTQUJSIHkgZGVsIFBPIFRva2VuKS4gTm8gaW1waWRlbiBiYWphciBs
:::YQogICAgIyBjYW5jaW9uIC0tIGxvcyBmb3JtYXRvcyBkZSBhbmRyb2lkL2lvcyBz
:::aWd1ZW4gZnVuY2lvbmFuZG8gLS0gcGVybwogICAgIyBlc2NyaXRvcyBlbiBhbWFy
:::aWxsbyBhc3VzdGFuOiBwYXJlY2UgcXVlIGFsZ28gc2FsaW8gbWFsIGN1YW5kbyBl
:::bgogICAgIyByZWFsaWRhZCB0b2RvIGZ1ZSBiaWVuLiBTZSBxdWVkYW4gZnVlcmEg
:::ZGVsIHJlZ2lzdHJvOgogICAgQVZJU09TX1JVSURPU09TID0gKAogICAgICAgICdO
:::byBzdXBwb3J0ZWQgSmF2YVNjcmlwdCBydW50aW1lJywgJ0VKUycsCiAgICAgICAg
:::IyAiLi4uIFlvdVR1YmUgbWF5IGhhdmUgZW5hYmxlZCB0aGUgU0FCUi1vbmx5IHN0
:::cmVhbWluZyBleHBlcmltZW50Li4uIgogICAgICAgICdTQUJSJywKICAgICAgICAj
:::ICJTb21lIGFuZHJvaWQvaW9zL3R2IGNsaWVudCBodHRwcyBmb3JtYXRzIGhhdmUg
:::YmVlbiBza2lwcGVkLi4uIgogICAgICAgICdmb3JtYXRzIGhhdmUgYmVlbiBza2lw
:::cGVkJywKICAgICAgICAjICJtd2ViIGNsaWVudCBodHRwcyBmb3JtYXRzIHJlcXVp
:::cmUgYSBHVlMgUE8gVG9rZW4uLi4iCiAgICAgICAgJ1BPIFRva2VuJywKICAgICkK
:::CiAgICBkZWYgd2FybmluZyhzZWxmLCBtKToKICAgICAgICBtID0gc3RyKG0pLnN0
:::cmlwKCkKICAgICAgICBpZiBub3QgbSBvciBhbnkoeCBpbiBtIGZvciB4IGluIHNl
:::bGYuQVZJU09TX1JVSURPU09TKToKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::aWYgc2VsZi5sb2c6CiAgICAgICAgICAgIHNlbGYubG9nKG0sICdhdmlzbycpCgog
:::ICAgZGVmIGVycm9yKHNlbGYsIG0pOgogICAgICAgIG0gPSBzdHIobSkuc3RyaXAo
:::KQogICAgICAgIGlmIG0gYW5kIHNlbGYubG9nOgogICAgICAgICAgICBzZWxmLmxv
:::ZyhtLCAnZXJyb3InKQoKClJFR0lTVFJPID0gUmVnaXN0cm8oKQoKIyB2Mi4xMjog
:::Yml0cmF0ZSAoa2JwcykgZGVsIGF1ZGlvIHF1ZSBZb3VUdWJlIGVudHJlZ28gZW4g
:::bGEgdWx0aW1hCiMgZGVzY2FyZ2EgKGxvIHJlbGxlbmEgZWwgaG9vayBkZSBwcm9n
:::cmVzbyBhbCB0ZXJtaW5hciBkZSBiYWphcikuIFNpcnZlCiMgcGFyYSBkZWNpciBl
:::biBlbCBtZW5zYWplIGZpbmFsIHNpIHNlIGNvbnNpZ3VpbyBsYSBjYWxpZGFkIHBl
:::ZGlkYSBvIHNpCiMgWW91VHViZSBzb2xvIHRlbmlhIHVuYSBmdWVudGUgYWxnbyBt
:::YXMgYmFqYS4KX0ZVRU5URSA9IHsnYWJyJzogTm9uZX0KCk5PTUJSRVNfUFAgPSB7
:::CiAgICAnRkZtcGVnRXh0cmFjdEF1ZGlvJzogJ0NvbnZpcnRpZW5kbyBlbCBhdWRp
:::byBjb24gRkZtcGVnJywKICAgICdFeHRyYWN0QXVkaW8nOiAnQ29udmlydGllbmRv
:::IGVsIGF1ZGlvJywKICAgICdGRm1wZWdUaHVtYm5haWxzQ29udmVydG9yJzogJ0Nv
:::bnZpcnRpZW5kbyBsYSBjYXLDoXR1bGEgYSBKUEcnLAogICAgJ1RodW1ibmFpbHND
:::b252ZXJ0b3InOiAnQ29udmlydGllbmRvIGxhIGNhcsOhdHVsYScsCiAgICAnRkZt
:::cGVnTWV0YWRhdGEnOiAnRXNjcmliaWVuZG8gZXRpcXVldGFzICh0w610dWxvL2Fy
:::dGlzdGEpJywKICAgICdNZXRhZGF0YSc6ICdFc2NyaWJpZW5kbyBldGlxdWV0YXMn
:::LAogICAgJ0VtYmVkVGh1bWJuYWlsJzogJ0luY3J1c3RhbmRvIGxhIGNhcsOhdHVs
:::YScsCiAgICAnTW92ZUZpbGVzJzogJ09yZ2FuaXphbmRvIGFyY2hpdm9zJywKICAg
:::ICdGRm1wZWdNZXJnZXInOiAnVW5pZW5kbyBwaXN0YXMgZGUgdmlkZW8geSBhdWRp
:::bycsCiAgICAnTWVyZ2VyJzogJ1VuaWVuZG8gcGlzdGFzJywKICAgICdGRm1wZWdW
:::aWRlb0NvbnZlcnRvcic6ICdDb252aXJ0aWVuZG8gZWwgdmlkZW8nLAogICAgJ1Zp
:::ZGVvQ29udmVydG9yJzogJ0NvbnZpcnRpZW5kbyBlbCB2aWRlbycsCn0KCiMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLSBmb3JtYXRvcwpGT1JNQVRPUyA9IHsKICAgICdBQUMnOiBk
:::aWN0KHRleHRvPSdBQUMgKC5tNGEpJywgZXh0PSdtNGEnLAogICAgICAgICAgICAg
:::ICAgY2FsaWRhZGVzPVsnOTZrJywgJzEyOGsnXSwgZGVmZWN0bz0nMTI4aycpLAog
:::ICAgJ01QMyc6IGRpY3QodGV4dG89J01QMyAoLm1wMyknLCBleHQ9J21wMycsCiAg
:::ICAgICAgICAgICAgICBjYWxpZGFkZXM9Wyc5NmsnLCAnMTI4aycsICcxOTJrJywg
:::JzI1NmsnLCAnMzIwayddLAogICAgICAgICAgICAgICAgZGVmZWN0bz0nMzIwaycp
:::LAogICAgJ0ZMQUMnOiBkaWN0KHRleHRvPSdGTEFDICguZmxhYyknLCBleHQ9J2Zs
:::YWMnLAogICAgICAgICAgICAgICAgIGNhbGlkYWRlcz1bJ3NpbiBwZXJkaWRhJ10s
:::IGRlZmVjdG89J3NpbiBwZXJkaWRhJyksCiAgICAnV0FWJzogZGljdCh0ZXh0bz0n
:::V0FWICgud2F2KScsIGV4dD0nd2F2JywKICAgICAgICAgICAgICAgIGNhbGlkYWRl
:::cz1bJ3NpbiBwZXJkaWRhJ10sIGRlZmVjdG89J3NpbiBwZXJkaWRhJyksCiAgICAn
:::V01BJzogZGljdCh0ZXh0bz0nV01BICgud21hKScsIGV4dD0nd21hJywKICAgICAg
:::ICAgICAgICAgIGNhbGlkYWRlcz1bJzk2aycsICcxMjhrJ10sIGRlZmVjdG89JzEy
:::OGsnKSwKICAgICdBVkknOiBkaWN0KHRleHRvPSdBVkkgLSBzaGVpanUgMS44IiAo
:::MTI4eDE2MCknLCBleHQ9J2F2aScsCiAgICAgICAgICAgICAgICBjYWxpZGFkZXM9
:::WycxMjh4MTYwIMK3IDE2IGZwcyddLCBkZWZlY3RvPScxMjh4MTYwIMK3IDE2IGZw
:::cycpLAp9CgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHByb2dyZXNvCmRlZiBob29rc19n
:::dWkoY29sYSk6CiAgICAiIiJDcmVhIGxvcyBob29rcyBkZSB5dC1kbHAgcXVlIHB1
:::YmxpY2FuIGV2ZW50b3MgZW4gbGEgY29sYSBkZSBsYSBHVUkuIiIiCiAgICBlc3Rh
:::ZG8gPSB7J3RpdHVsbyc6IEZhbHNlLCAncHBfdWx0JzogTm9uZX0KCiAgICBkZWYg
:::bG9nKG0sIHQ9J2luZm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQp
:::KQoKICAgIGRlZiBwcm9ncmVzbyhkKToKICAgICAgICBpZiBkWydzdGF0dXMnXSA9
:::PSAnZG93bmxvYWRpbmcnOgogICAgICAgICAgICBpZiBub3QgZXN0YWRvWyd0aXR1
:::bG8nXToKICAgICAgICAgICAgICAgIGluZm8gPSBkLmdldCgnaW5mb19kaWN0Jykg
:::b3Ige30KICAgICAgICAgICAgICAgIHQgPSBpbmZvLmdldCgndGl0bGUnKSBvciBQ
:::YXRoKGQuZ2V0KCdmaWxlbmFtZScpIG9yICcnKS5zdGVtCiAgICAgICAgICAgICAg
:::ICBpZiB0OgogICAgICAgICAgICAgICAgICAgIGxvZygn4pmqICcgKyBzdHIodClb
:::OjkwXSwgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICAgICAgZXN0YWRvWyd0aXR1
:::bG8nXSA9IFRydWUKICAgICAgICAgICAgdG90YWwgPSBkLmdldCgndG90YWxfYnl0
:::ZXMnKSBvciBkLmdldCgndG90YWxfYnl0ZXNfZXN0aW1hdGUnKSBvciAwCiAgICAg
:::ICAgICAgIGRvbmUgPSBkLmdldCgnZG93bmxvYWRlZF9ieXRlcycsIDApCiAgICAg
:::ICAgICAgIHZlbCA9IGQuZ2V0KCdzcGVlZCcpCiAgICAgICAgICAgIGV0YSA9IGQu
:::Z2V0KCdldGEnKQogICAgICAgICAgICBpZiB0b3RhbDoKICAgICAgICAgICAgICAg
:::IHBjdCA9IGRvbmUgLyB0b3RhbCAqIDEwMAogICAgICAgICAgICAgICAgdGV4dG8g
:::PSBmJ3twY3Q6NS4xZn0lIMK3IHtmbXRfdGFtKGRvbmUpfSAvIHtmbXRfdGFtKHRv
:::dGFsKX0nCiAgICAgICAgICAgICAgICBpZiB2ZWw6CiAgICAgICAgICAgICAgICAg
:::ICAgdGV4dG8gKz0gZicgwrcge2ZtdF90YW0odmVsKX0vcycKICAgICAgICAgICAg
:::ICAgIGlmIGV0YSBpcyBub3QgTm9uZToKICAgICAgICAgICAgICAgICAgICB0ZXh0
:::byArPSBmJyDCtyBxdWVkYW4ge2ZtdF90aWVtKGV0YSl9JwogICAgICAgICAgICAg
:::ICAgY29sYS5wdXQoKCdwcm9nJywgcGN0LCB0ZXh0bykpCiAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICB2ID0gZid7Zm10X3RhbSh2ZWwpfS9zJyBpZiB2
:::ZWwgZWxzZSAnJwogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdwcm9nJywgTm9u
:::ZSwgZid7Zm10X3RhbShkb25lKX0gwrcge3Z9JykpCiAgICAgICAgZWxpZiBkWydz
:::dGF0dXMnXSA9PSAnZmluaXNoZWQnOgogICAgICAgICAgICBlc3RhZG9bJ3BwX3Vs
:::dCddID0gTm9uZQogICAgICAgICAgICAjIHYyLjEyOiByZWNvcmRhciBsYSBjYWxp
:::ZGFkIFJFQUwgcXVlIFlvdVR1YmUgZW50cmVnbyAoZWwKICAgICAgICAgICAgIyBm
:::b3JtYXRvIGVsZWdpZG8gcHVlZGUgc2VyIG1hcyBiYWpvIHF1ZSBlbCBwZWRpZG8p
:::LiBTb2xvIHNlCiAgICAgICAgICAgICMgYWNlcHRhIHNpIHRyYWUgYml0cmF0ZTog
:::bGEgbWluaWF0dXJhIG5vIGxvIHRyYWUgeSBubyBkZWJlCiAgICAgICAgICAgICMg
:::bWFjaGFjYXIgZWwgdmFsb3IuCiAgICAgICAgICAgIGluZiA9IGQuZ2V0KCdpbmZv
:::X2RpY3QnKSBvciB7fQogICAgICAgICAgICBhYnIgPSBpbmYuZ2V0KCdhYnInKSBv
:::ciBpbmYuZ2V0KCd0YnInKQogICAgICAgICAgICBpZiBpc2luc3RhbmNlKGFiciwg
:::KGludCwgZmxvYXQpKSBhbmQgYWJyID4gMDoKICAgICAgICAgICAgICAgIF9GVUVO
:::VEVbJ2FiciddID0gZmxvYXQoYWJyKQogICAgICAgICAgICBjb2xhLnB1dCgoJ2xv
:::ZycsICdEZXNjYXJnYSByZWNpYmlkYS4gUHJvY2VzYW5kby4uLicsICdncmlzJykp
:::CiAgICAgICAgICAgIGNvbGEucHV0KCgncHJvZycsIDAsICdQcm9jZXNhbmRvLi4u
:::JykpCgogICAgZGVmIHBvc3Rwcm9jZXNvKGQpOgogICAgICAgIGlmIGRbJ3N0YXR1
:::cyddID09ICdzdGFydGVkJzoKICAgICAgICAgICAgbm9tID0gKGQuZ2V0KCdwb3N0
:::cHJvY2Vzc29yX25hbWUnKQogICAgICAgICAgICAgICAgICAgb3IgZC5nZXQoJ3Bv
:::c3Rwcm9jZXNzb3InKSBvciAnUG9zdHByb2Nlc28nKQogICAgICAgICAgICBpZiBu
:::b20gPT0gZXN0YWRvWydwcF91bHQnXToKICAgICAgICAgICAgICAgIHJldHVybiAg
:::IyB5dC1kbHAgYSB2ZWNlcyBhbnVuY2lhIGVsIG1pc21vIHBhc28gZG9zIHZlY2Vz
:::CiAgICAgICAgICAgIGVzdGFkb1sncHBfdWx0J10gPSBub20KICAgICAgICAgICAg
:::dGV4dG8gPSBOT01CUkVTX1BQLmdldChub20sIG5vbSkgKyAnLi4uJwogICAgICAg
:::ICAgICAjIHYyLjEyOiBsb3MgcGFzb3MgaW50ZXJub3Mgc29sbyBzZSB2ZW4gZW4g
:::bGEgYmFycmEgZGUKICAgICAgICAgICAgIyBwcm9ncmVzbzsgZWwgcmVnaXN0cm8g
:::c2UgcXVlZGEgY29uIGxvIGltcG9ydGFudGUKICAgICAgICAgICAgY29sYS5wdXQo
:::KCdwcm9nJywgTm9uZSwgdGV4dG8pKQoKICAgIHJldHVybiBwcm9ncmVzbywgcG9z
:::dHByb2Nlc28KCgpkZWYgdGV4dG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcp
:::OgogICAgIiIiU3VmaWpvIGRlbCBtZW5zYWplIGZpbmFsOiDCv3NlIGNvbnNpZ3Vp
:::byBsYSBjYWxpZGFkIHBlZGlkYT8KICAgIENvbXBhcmEgZWwgYml0cmF0ZSBkZWwg
:::Zm9ybWF0byBxdWUgWW91VHViZSBlbnRyZWdvIChfRlVFTlRFLCBxdWUKICAgIHJl
:::bGxlbmEgZWwgaG9vayBkZSBwcm9ncmVzbykgY29uIGxhIGNhbGlkYWQgc2VsZWNj
:::aW9uYWRhLiBTb2xvCiAgICBhcGxpY2EgYSBsb3MgZm9ybWF0b3MgY29uIGJpdHJh
:::dGU6IEZMQUMvV0FWIG5vIHRpZW5lbiAnY2FsaWRhZCcKICAgIHF1ZSBjb21wYXJh
:::ciB5IGVsIEFWSSBlcyB2aWRlby4gU2kgbm8gc2UgcHVkbyBzYWJlciBsYSBmdWVu
:::dGUsCiAgICBubyBzZSBhbmFkZSBuYWRhIChtZWpvciBjYWxsYXIgcXVlIGludmVu
:::dGFyKS4iIiIKICAgIGVzdGFkbywgZnVlbnRlLCBwZWRpZGEgPSBfdmVyZWRpY3Rv
:::X2NhbGlkYWQoY2xhdmUsIGNhbGlkYWRfYXJnKQogICAgaWYgZXN0YWRvID09ICdi
:::YWphJzoKICAgICAgICByZXR1cm4gKCcgIMK3ICBjYWxpZGFkIGFsZ28gbcOhcyBi
:::YWphOiBZb3VUdWJlIHNvbG8gb2ZyZWPDrWEgficKICAgICAgICAgICAgICAgIGYn
:::e2ludChyb3VuZChmdWVudGUpKX1rIGRlIHtwZWRpZGF9aycpCiAgICBpZiBlc3Rh
:::ZG8gPT0gJ29rJzoKICAgICAgICByZXR1cm4gZicgIMK3ICB7Y2xhdmV9IHtwZWRp
:::ZGF9ayAoY2FsaWRhZCBzZWxlY2Npb25hZGEpJwogICAgcmV0dXJuICcnCgoKZGVm
:::IF92ZXJlZGljdG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpOgogICAgIiIi
:::djIuMTQ6IHNlcGFyYSBlbCBqdWljaW8gZGVsIHRleHRvLiBEZXZ1ZWx2ZSAoZXN0
:::YWRvLCBmdWVudGUsCiAgICBwZWRpZGEpIGNvbiBlc3RhZG8gZW46CiAgICAgICdv
:::aycgICAtPiBsYSBmdWVudGUgZW50cmVnYWRhIGFsY2FuemEgKG8gY2FzaSkgbGEg
:::Y2FsaWRhZCBwZWRpZGEKICAgICAgJ2JhamEnIC0+IFlvdVR1YmUgc29sbyBvZnJl
:::Y2lvIHVuYSBmdWVudGUgY2xhcmFtZW50ZSBtYXMgYmFqYQogICAgICAnJyAgICAg
:::LT4gbm8gc2UgcHVlZGUganV6Z2FyIChmb3JtYXRvIHNpbiBiaXRyYXRlIG8gZmFs
:::dGEgZWwgZGF0bykiIiIKICAgIGlmIGNsYXZlIG5vdCBpbiAoJ0FBQycsICdNUDMn
:::LCAnV01BJyk6CiAgICAgICAgcmV0dXJuICcnLCBOb25lLCAwCiAgICB0cnk6CiAg
:::ICAgICAgcGVkaWRhID0gaW50KHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIoY2Fs
:::aWRhZF9hcmcpKSkKICAgIGV4Y2VwdCBWYWx1ZUVycm9yOgogICAgICAgIHJldHVy
:::biAnJywgTm9uZSwgMAogICAgaWYgcGVkaWRhIDw9IDA6CiAgICAgICAgcmV0dXJu
:::ICcnLCBOb25lLCAwCiAgICBmdWVudGUgPSBfRlVFTlRFLmdldCgnYWJyJykKICAg
:::IGlmIG5vdCBmdWVudGU6CiAgICAgICAgcmV0dXJuICcnLCBOb25lLCBwZWRpZGEK
:::ICAgIGlmIGZ1ZW50ZSA8IHBlZGlkYSAqIDAuOToKICAgICAgICByZXR1cm4gJ2Jh
:::amEnLCBmbG9hdChmdWVudGUpLCBwZWRpZGEKICAgIHJldHVybiAnb2snLCBmbG9h
:::dChmdWVudGUpLCBwZWRpZGEKCgpkZWYgX3JlZW1wbGF6YXJfYXJjaGl2byh2aWVq
:::bywgbnVldm8sIGZpbmFsKToKICAgICIiInYyLjE0OiBzdXN0aXR1eWUgbGEgZGVz
:::Y2FyZ2EgdmllamEgcG9yIGxhIGRlbCByZWludGVudG8uIE51bmNhCiAgICBsZXZh
:::bnRhOiBzaSBhbGdvIGZhbGxhIHNlIGNvbnNlcnZhIGxhIHZpZWphIChubyBzZSBw
:::aWVyZGUgbmFkYSkuCiAgICBEZXZ1ZWx2ZSBUcnVlIHNpIGVsIHJlZW1wbGF6byBz
:::YWxpbyAodXNhciAnZmluYWwnKS4iIiIKICAgIHRyeToKICAgICAgICBpZiB2aWVq
:::by5leGlzdHMoKToKICAgICAgICAgICAgdmllam8udW5saW5rKCkKICAgICAgICBz
:::aHV0aWwubW92ZShzdHIobnVldm8pLCBzdHIoZmluYWwpKQogICAgICAgIHJldHVy
:::biBUcnVlCiAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgIGlmIG51ZXZvLmV4aXN0cygpOgogICAgICAgICAgICAgICAgbnVldm8udW5s
:::aW5rKCkKICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgcGFzcwog
:::ICAgICAgIHJldHVybiBGYWxzZQoKCmRlZiByZWludGVudG9fY2FsaWRhZChzZWxm
:::LCB1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywKICAg
:::ICAgICAgICAgICAgICAgICAgIGFyY2hpdm8sIGNvbGEpOgogICAgIiIidjIuMTQ6
:::IHNpIGxhIGNhbmNpb24gcXVlZG8gY29uIHVuYSBjYWxpZGFkIG1hcyBiYWphIHF1
:::ZSBsYQogICAgc2VsZWNjaW9uYWRhLCBwcmVndW50YSBhbCB1c3VhcmlvIHF1ZSBo
:::YWNlcjoKICAgICAgLSBSZWludGVudGFyOiBiYWphIG90cmEgdmV6IHBvciBvdHJh
:::cyB2aWFzIChjb21ibyBhbmRyb2lkX3ZyLwogICAgICAgIGFuZHJvaWQvaW9zLCBx
:::dWUgYSB2ZWNlcyB0aWVuZSBtZWpvcmVzIGZ1ZW50ZXMpIGEgdW5hIGNhcnBldGEK
:::ICAgICAgICB0ZW1wb3JhbCB5IHNlIHF1ZWRhIGNvbiBsYSBNRUpPUiBkZSBsYXMg
:::ZG9zIGRlc2Nhcmdhcy4gU2kgZWwKICAgICAgICByZWludGVudG8gZmFsbGEsIGxh
:::IHByaW1lcmEgbm8gc2UgdG9jYS4KICAgICAgLSBDb25zZXJ2YXI6IGRlamEgbGEg
:::ZGVzY2FyZ2EgdGFsIGN1YWwuCiAgICBEZXZ1ZWx2ZSBsYSBydXRhIGZpbmFsIChs
:::YSBtaXNtYSBvIGxhIG1lam9yYWRhKS4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5m
:::bycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgZXN0YWRv
:::LCBmdWVudGUxLCBwZWRpZGEgPSBfdmVyZWRpY3RvX2NhbGlkYWQoY2xhdmUsIGNh
:::bGlkYWRfYXJnKQogICAgaWYgZXN0YWRvICE9ICdiYWphJyBvciBub3QgYXJjaGl2
:::bzoKICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgcmVzcCA9IHF1ZXVlLlF1ZXVl
:::KCkKICAgIGNvbGEucHV0KCgncHJlZ3VudGFyJywgJ011c2lrQUxBTiDigJQgY2Fs
:::aWRhZCBtw6FzIGJhamEnLAogICAgICAgICAgICAgIGYnwqt7YXJjaGl2by5zdGVt
:::Wzo2MF19wrsgc2UgZGVzY2FyZ8OzIGNvbiB1bmEgZnVlbnRlIGRlICcKICAgICAg
:::ICAgICAgICBmJ357aW50KHJvdW5kKGZ1ZW50ZTEpKX1rIGVuIHZleiBkZSBsb3Mg
:::e3BlZGlkYX1rICcKICAgICAgICAgICAgICAnc2VsZWNjaW9uYWRvcy5cblxuJwog
:::ICAgICAgICAgICAgICfCv0xvIGludGVudG8gZGUgbnVldm8gcG9yIHNpIGFob3Jh
:::IFlvdVR1YmUgb2ZyZWNlIGxhICcKICAgICAgICAgICAgICAnY2FsaWRhZCBzZWxl
:::Y2Npb25hZGE/XG5cbicKICAgICAgICAgICAgICAnICBTw40gIOKGkiAgcmVpbnRl
:::bnRhciB5IHF1ZWRhcnNlIGNvbiBsYSBtZWpvclxuJwogICAgICAgICAgICAgICcg
:::IE5PICDihpIgIGNvbnNlcnZhciBlc3RhIGRlc2NhcmdhJywgcmVzcCkpCiAgICB0
:::cnk6CiAgICAgICAgcXVpZXJlID0gYm9vbChyZXNwLmdldCh0aW1lb3V0PTYwMCkp
:::CiAgICBleGNlcHQgcXVldWUuRW1wdHk6CiAgICAgICAgcXVpZXJlID0gRmFsc2UK
:::ICAgIGlmIG5vdCBxdWllcmU6CiAgICAgICAgbG9nKCdTZSBjb25zZXJ2YSBsYSBk
:::ZXNjYXJnYSBjb24gbGEgY2FsaWRhZCBjb25zZWd1aWRhLicsICdncmlzJykKICAg
:::ICAgICByZXR1cm4gYXJjaGl2bwogICAgbG9nKCfihrsgUmVpbnRlbnRhbmRvIHBv
:::ciBvdHJhcyB2w61hcyBwYXJhIGJ1c2NhciBsYSBjYWxpZGFkICcKICAgICAgICBm
:::J3NlbGVjY2lvbmFkYSAoe3BlZGlkYX1rKS4uLicsICdpbmZvJykKICAgIHRtcCA9
:::IGRlc3Rpbm8gLyAnLm11c2lrYWxhbl9yZWludGVudG8nCiAgICB0cnk6CiAgICAg
:::ICAgdG1wLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9VHJ1ZSkKICAgIGV4
:::Y2VwdCBPU0Vycm9yIGFzIGU6CiAgICAgICAgbG9nKCdObyBzZSBwdWRvIGNyZWFy
:::IGxhIGNhcnBldGEgdGVtcG9yYWwgZGVsIHJlaW50ZW50bzogJwogICAgICAgICAg
:::ICArIHN0cihlKSwgJ2F2aXNvJykKICAgICAgICByZXR1cm4gYXJjaGl2bwogICAg
:::X0FOVElfQk9UWydjb21ibyddID0gMSAgICAjIGFuZHJvaWRfdnIvYW5kcm9pZC9p
:::b3M6IGludmVudGFyaW8gZGlzdGludG8KICAgIHRyeToKICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgIGFyY2hpdm8yID0gc2VsZi5fZGVzY2FyZ2FyX3VuYSh1cmwsIGNs
:::YXZlLCBjYWxpZGFkX2FyZywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIGVtYmViZXIsIHRtcCwgY29sYSkKICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChz
:::dHIoZSkpOgogICAgICAgICAgICAgICAgbG9nKCdFbCByZWludGVudG8gY2hvY8Oz
:::IGNvbiBsYSB2ZXJpZmljYWNpw7NuIGFudGktYm90IGRlICcKICAgICAgICAgICAg
:::ICAgICAgICAnWW91VHViZS4gU2UgY29uc2VydmEgbGEgZGVzY2FyZ2EgYW50ZXJp
:::b3IuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIGxvZygnQ29uc2VqbzogZXNw
:::ZXJhIHVub3MgbWludXRvcyB5IHZ1ZWx2ZSBhICcKICAgICAgICAgICAgICAgICAg
:::ICAnZGVzY2FyZ2FyLCBvIHBydWViYSBjb24gb3RyYSByZWQgKGVsIHdpZmkgZGUg
:::JwogICAgICAgICAgICAgICAgICAgICdjYXNhKTogY29uIGxhIHJlZCBsaW1waWEg
:::c3VlbGUgc2FsaXIgbGEgY2FsaWRhZCAnCiAgICAgICAgICAgICAgICAgICAgJ2J1
:::ZW5hLicsICdncmlzJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IGxvZygnRWwgcmVpbnRlbnRvIGZhbGzDszogJwogICAgICAgICAgICAgICAgICAg
:::ICsgc3RyKHNlbGYuX21zZ19lcnJvcihlKSlbOjEyMF0sICdhdmlzbycpCiAgICAg
:::ICAgICAgICAgICBsb2coJ1NlIGNvbnNlcnZhIGxhIGRlc2NhcmdhIGFudGVyaW9y
:::LicsICdncmlzJykKICAgICAgICAgICAgcmV0dXJuIGFyY2hpdm8KICAgICAgICBp
:::ZiBub3QgKGFyY2hpdm8yIGFuZCBQYXRoKGFyY2hpdm8yKS5leGlzdHMoKSk6CiAg
:::ICAgICAgICAgIGxvZygnRWwgcmVpbnRlbnRvIG5vIHByb2R1am8gYXJjaGl2bzsg
:::c2UgY29uc2VydmEgbGEgJwogICAgICAgICAgICAgICAgJ2Rlc2NhcmdhIGFudGVy
:::aW9yLicsICdhdmlzbycpCiAgICAgICAgICAgIHJldHVybiBhcmNoaXZvCiAgICAg
:::ICAgYXJjaGl2bzIgPSBQYXRoKGFyY2hpdm8yKQogICAgICAgIGZ1ZW50ZTIgPSBf
:::RlVFTlRFLmdldCgnYWJyJykgb3IgMC4wCiAgICAgICAgZmluYWwgPSBkZXN0aW5v
:::IC8gYXJjaGl2bzIubmFtZQogICAgICAgIGlmIGZ1ZW50ZTIgPj0gcGVkaWRhICog
:::MC45OgogICAgICAgICAgICBpZiBfcmVlbXBsYXphcl9hcmNoaXZvKGFyY2hpdm8s
:::IGFyY2hpdm8yLCBmaW5hbCk6CiAgICAgICAgICAgICAgICBsb2coZifinJQgwqFB
:::aG9yYSBzw60hICB7ZmluYWwubmFtZX0nCiAgICAgICAgICAgICAgICAgICAgZid7
:::dGV4dG9fY2FsaWRhZChjbGF2ZSwgY2FsaWRhZF9hcmcpfScsICdvaycpCiAgICAg
:::ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHB1ZG8gcmVl
:::bXBsYXphciBlbCBhcmNoaXZvOyBzZSBjb25zZXJ2YSBsYSAnCiAgICAgICAgICAg
:::ICAgICAgICAgJ2Rlc2NhcmdhIGFudGVyaW9yLicsICdhdmlzbycpCiAgICAgICAg
:::ICAgIHJldHVybiBmaW5hbCBpZiBmaW5hbC5leGlzdHMoKSBlbHNlIGFyY2hpdm8K
:::ICAgICAgICBpZiBmdWVudGUyID4gZnVlbnRlMSAqIDEuMDU6CiAgICAgICAgICAg
:::IGlmIF9yZWVtcGxhemFyX2FyY2hpdm8oYXJjaGl2bywgYXJjaGl2bzIsIGZpbmFs
:::KToKICAgICAgICAgICAgICAgIGxvZyhmJ+KclCBNZWpvcsOzIGEgfntpbnQocm91
:::bmQoZnVlbnRlMikpfWssIHBlcm8gWW91VHViZSAnCiAgICAgICAgICAgICAgICAg
:::ICAgZidubyB0aWVuZSB7cGVkaWRhfWsgYWhvcmE7IHNlIHF1ZWTDsyBjb24gbGEg
:::bWVqb3IuJywKICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQogICAgICAgICAg
:::ICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRvIHJlZW1wbGF6
:::YXIgZWwgYXJjaGl2bzsgc2UgY29uc2VydmEgbGEgJwogICAgICAgICAgICAgICAg
:::ICAgICdkZXNjYXJnYSBhbnRlcmlvci4nLCAnYXZpc28nKQogICAgICAgICAgICBy
:::ZXR1cm4gZmluYWwgaWYgZmluYWwuZXhpc3RzKCkgZWxzZSBhcmNoaXZvCiAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICBhcmNoaXZvMi51bmxpbmsoKQogICAgICAgIGV4
:::Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICBwYXNzCiAgICAgICAgbG9nKGYnWW91
:::VHViZSBzaWd1ZSBzaW4gb2ZyZWNlciB7cGVkaWRhfWs7IHNlIGNvbnNlcnZhIGxh
:::ICcKICAgICAgICAgICAgZidkZXNjYXJnYSAofntpbnQocm91bmQoZnVlbnRlMSkp
:::fWspLicsICdncmlzJykKICAgICAgICByZXR1cm4gYXJjaGl2bwogICAgZmluYWxs
:::eToKICAgICAgICBfQU5USV9CT1RbJ2NvbWJvJ10gPSAwCiAgICAgICAgc2h1dGls
:::LnJtdHJlZSh0bXAsIGlnbm9yZV9lcnJvcnM9VHJ1ZSkKCgojIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gYW50aS1ibG9xdWVvIGRl
:::IFlvdVR1YmUgKHYyLjkpCiMgQ3VhbmRvIFlvdVR1YmUgZGVzY29uZsOtYSBkZSB1
:::bmEgcmVkICh3aWZpIGNvbXBhcnRpZG8sIGRhdG9zIG3Ds3ZpbGVzLCBWUE4KIyBv
:::IG11Y2hhcyBkZXNjYXJnYXMgc2VndWlkYXMpIHJlc3BvbmRlIGEgbG9zIGNsaWVu
:::dGVzIHdlYiBjb24gIlNpZ24gaW4gdG8KIyBjb25maXJtIHlvdSdyZSBub3QgYSBi
:::b3QiIG8gSFRUUCA0MjkuIERlZmVuc2EgZW4gY2FwYXM6CiMgICAxKSBQb3IgZGVm
:::ZWN0byBsb3MgZm9ybWF0b3Mgc2UgcGlkZW4gY29uIGxvcyBjbGllbnRlcyBkZSBs
:::YXMgQVBQUwojICAgICAgbcOzdmlsZXMgKGFuZHJvaWQvaW9zL213ZWIpLCBxdWUg
:::ZW4gbGEgbWF5b3LDrWEgZGUgbGFzIHJlZGVzIG5vIHBhc2FuCiMgICAgICBwb3Ig
:::ZXNlIGNoZXF1ZW8uCiMgICAyKSBTaSBhdW4gYXPDrSBZb3VUdWJlIGluc2lzdGUs
:::IGxhIGRlc2NhcmdhIHNlIHJlaW50ZW50YSBVTkEgdmV6IHNvbGEKIyAgICAgIGNv
:::biBlbCBjb21ibyAyIChhbmRyb2lkX3ZyL2FuZHJvaWQvaW9zLCBzaW4gY2xpZW50
:::ZXMgd2ViKSB0cmFzIHVuYQojICAgICAgcGVxdWXDsWEgcGF1c2EgcGFyYSBkZWph
:::ciBlbmZyaWFyIGVsIDQyOS4KIyAgIDMpIMOabHRpbWEgbMOtbmVhICh2Mi4yOSk6
:::IGVsIGRlc3BsZWdhYmxlIGRlIGNvb2tpZXMgc2UgUkVUSVLDkyBkZSBsYQojICAg
:::ICAgdmVudGFuYTsgc2kgZW4gYWp1c3Rlcy5qc29uIHF1ZWTDsyB1biBuYXZlZ2Fk
:::b3IgZGUgdW5hIGNvbmZpZ3VyYWNpw7NuCiMgICAgICBhbnRlcmlvciwgc3VzIENP
:::T0tJRVMgc2UgdXNhbiBpZ3VhbG1lbnRlIGFxdcOtIGVuIHNpbGVuY2lvIChjb24K
:::IyAgICAgIHNlc2nDs24gYWJpZXJ0YSBZb3VUdWJlIG5vIHBpZGUgdmVyaWZpY2Fj
:::acOzbikuCkNPTUJPU19BTlRJX0JPVCA9ICgKICAgICgnYW5kcm9pZCcsICdpb3Mn
:::LCAnbXdlYicpLAogICAgKCdhbmRyb2lkX3ZyJywgJ2FuZHJvaWQnLCAnaW9zJyks
:::CikKTkFWRUdBRE9SRVNfQ09PS0lFUyA9ICgnZmlyZWZveCcsICdjaHJvbWUnLCAn
:::ZWRnZScsICdicmF2ZScsICdvcGVyYScsCiAgICAgICAgICAgICAgICAgICAgICAg
:::J3ZpdmFsZGknKQpfQU5USV9CT1QgPSB7J2NvbWJvJzogMH0gICAgICAjIGNvbWJv
:::IGVuIGN1cnNvIChkaWN0IG11dGFibGUgPSBnbG9iYWwpCgoKZGVmIF9hbnRpX2Jv
:::dChvKToKICAgICIiIklueWVjdGEgZW4gbGFzIG9wY2lvbmVzIGRlIHl0LWRscCBs
:::YSB2w61hIGFudGktYmxvcXVlbyBlbiBjdXJzby4iIiIKICAgIGNvbWJvID0gX0FO
:::VElfQk9UWydjb21ibyddCiAgICBpZiBjb21ibyA+PSAwOgogICAgICAgIG9bJ2V4
:::dHJhY3Rvcl9hcmdzJ10gPSB7J3lvdXR1YmUnOiB7J3BsYXllcl9jbGllbnQnOgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBsaXN0KENPTUJPU19BTlRJX0JP
:::VFtjb21ib10pfX0KICAgICAgICBvWydmb3JjZWlwdjQnXSA9IFRydWUKICAgICMg
:::djIuMTU6IGNvbWJvIC0xID0gdsOtYSBjbMOhc2ljYSBkZSBsYSB2Mi44OiBjbGll
:::bnRlcyBwb3IgZGVmZWN0byBkZQogICAgIyB5dC1kbHAsIHNpbiBmb3J6YXIgY2xp
:::ZW50ZXMgbcOzdmlsZXMgbmkgSVB2NCAobGFzIGNvb2tpZXMsIHNpIGVsCiAgICAj
:::IHVzdWFyaW8gbGFzIGVsaWdpw7MsIHNlIHNpZ3VlbiB1c2FuZG86IHNvbiBkZWNp
:::c2nDs24gZXhwbMOtY2l0YSBzdXlhKS4KICAgIG5hdmVnYWRvciA9IHN0cihBSlVT
:::VEVTLmdldCgnY29va2llcycsICcnKSBvciAnJykuc3RyaXAoKS5sb3dlcigpCiAg
:::ICBpZiBuYXZlZ2Fkb3IgaW4gTkFWRUdBRE9SRVNfQ09PS0lFUzoKICAgICAgICBv
:::Wydjb29raWVzZnJvbWJyb3dzZXInXSA9IChuYXZlZ2Fkb3IsKQogICAgcmV0dXJu
:::IG8KCgpkZWYgX2VzX2Jsb3F1ZW9fYm90KHRleHRvKToKICAgICIiIlRydWUgc2kg
:::ZWwgZXJyb3IgZGUgeXQtZGxwIGVzIGVsIGNoZXF1ZW8gYW50aS1ib3QgbyB1biA0
:::MjkuIiIiCiAgICB0ID0gKHRleHRvIG9yICcnKS5sb3dlcigpCiAgICByZXR1cm4g
:::KCdub3QgYSBib3QnIGluIHQgb3IgJ3NpZ24gaW4gdG8gY29uZmlybScgaW4gdAog
:::ICAgICAgICAgICBvciAndG9vIG1hbnkgcmVxdWVzdHMnIGluIHQgb3IgJ2h0dHAg
:::ZXJyb3IgNDI5JyBpbiB0CiAgICAgICAgICAgIG9yICcgZXJyb3IgNDI5JyBpbiB0
:::KQoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLSBzZWxlY2Npw7NuIGVzdHJpY3RhIGRlIGNhbGlkYWQgKHYyLjE3KQpk
:::ZWYgX3NlbGVjdG9yX2Zvcm1hdG9fZXN0cmljdG8obm9tYnJlX2ZtdCwgY2FsaWRh
:::ZF9rYnBzLCBlc193bWE9RmFsc2UsIGludGVudG89MCk6CiAgICAiIiIKICAgIENv
:::bnN0cnV5ZSBlbCBzZWxlY3RvciBkZSBmb3JtYXRvIGRlIHl0LWRscCBwYXJhIGV4
:::aWdpciBjYWxpZGFkIG3DrW5pbWEuCiAgICAKICAgIEFob3JhIHVzYSBzZWxlY3Rv
:::cmVzIHByb2dyZXNpdm9zIHNlZ8O6biBlbCBpbnRlbnRvOgogICAgLSBpbnRlbnRv
:::IDA6IGJlc3RhdWRpb1thYnI+PVhdICAgICAoZXhpZ2UgY2FsaWRhZCBleGFjdGEg
:::byBzdXBlcmlvcikKICAgIC0gaW50ZW50byAxOiBiZXN0YXVkaW9bYWJyPj1YKjAu
:::OTVdIChwZXJtaXRlIDUlIG1lbm9zKQogICAgLSBpbnRlbnRvIDI6IGJlc3RhdWRp
:::b1thYnI+PVgqMC44NV0gKHBlcm1pdGUgMTUlIG1lbm9zKQogICAgLSBpbnRlbnRv
:::IDMrOiBiZXN0YXVkaW8vYmVzdCAgICAgICAgICAobG8gbWVqb3IgZGlzcG9uaWJs
:::ZSkKICAgICIiIgogICAgaWYgbm9tYnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FWJywg
:::J0FWSScpOgogICAgICAgIHJldHVybiAnYmVzdGF1ZGlvL2Jlc3QnICAjIHNpbiBw
:::w6lyZGlkYSBvIHZpZGVvLCBubyBhcGxpY2EgYml0cmF0ZQogICAgCiAgICAjIFBh
:::cmEgV01BLCBsYSBjYWxpZGFkIHNlIGFwbGljYSBlbiBsYSBjb252ZXJzacOzbiBG
:::Rm1wZWcsIG5vIGVuIGxhIGRlc2NhcmdhCiAgICBpZiBlc193bWE6CiAgICAgICAg
:::cmV0dXJuICdiZXN0YXVkaW8vYmVzdCcKICAgIAogICAga2JwcyA9IGludChjYWxp
:::ZGFkX2ticHMpCiAgICAjIFNlbGVjdG9yZXMgcHJvZ3Jlc2l2b3M6IGNhZGEgaW50
:::ZW50byBlcyBtw6FzIHBlcm1pc2l2bwogICAgaWYgaW50ZW50byA9PSAwOgogICAg
:::ICAgICMgSW50ZW50byAxOiBleGlnaXIgY2FsaWRhZCBleGFjdGEgbyBzdXBlcmlv
:::ciAoc2luIHRvbGVyYW5jaWEpCiAgICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlvW2Fi
:::cj49e2ticHN9XScKICAgIGVsaWYgaW50ZW50byA9PSAxOgogICAgICAgICMgSW50
:::ZW50byAyOiBwZXJtaXRpciA1JSBtZW5vcwogICAgICAgIHJldHVybiBmJ2Jlc3Rh
:::dWRpb1thYnI+PXtpbnQoa2JwcyAqIDAuOTUpfV0nCiAgICBlbGlmIGludGVudG8g
:::PT0gMjoKICAgICAgICAjIEludGVudG8gMzogcGVybWl0aXIgMTUlIG1lbm9zCiAg
:::ICAgICAgcmV0dXJuIGYnYmVzdGF1ZGlvW2Ficj49e2ludChrYnBzICogMC44NSl9
:::XScKICAgIGVsc2U6CiAgICAgICAgIyBJbnRlbnRvIDQrOiBsbyBtZWpvciBkaXNw
:::b25pYmxlIChmYWxsYmFjayBmaW5hbCkKICAgICAgICByZXR1cm4gJ2Jlc3RhdWRp
:::by9iZXN0JwoKCmRlZiBfdmVyaWZpY2FyX2NhbGlkYWRfZGVzY2FyZ2FkYShhcmNo
:::aXZvLCBjYWxpZGFkX3BlZGlkYV9rYnBzLCBjb2xhKToKICAgICIiIgogICAgVmVy
:::aWZpY2EgbGEgY2FsaWRhZCByZWFsIGRlbCBhcmNoaXZvIGRlc2NhcmdhZG8gdXNh
:::bmRvIGZmcHJvYmUuCiAgICBSZXRvcm5hIChvaywgYml0cmF0ZV9yZWFsX2ticHMp
:::IGRvbmRlIG9rPVRydWUgc2kgY3VtcGxlIG8gc3VwZXJhIGxvIHBlZGlkby4KICAg
:::ICIiIgogICAgaWYgbm90IGFyY2hpdm8gb3Igbm90IGFyY2hpdm8uZXhpc3RzKCkg
:::b3IgRkZQUk9CRSBpcyBOb25lOgogICAgICAgIHJldHVybiBGYWxzZSwgMAogICAg
:::CiAgICB0cnk6CiAgICAgICAgciA9IHN1YnByb2Nlc3MucnVuKAogICAgICAgICAg
:::ICBbc3RyKEZGUFJPQkUpLCAnLXYnLCAnZXJyb3InLCAnLXNob3dfZW50cmllcycs
:::CiAgICAgICAgICAgICAnZm9ybWF0PWJpdF9yYXRlJywgJy1vZicsICdqc29uJywg
:::c3RyKGFyY2hpdm8pXSwKICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuUElQ
:::RSwgc3RkZXJyPXN1YnByb2Nlc3MuUElQRSwKICAgICAgICAgICAgdGV4dD1UcnVl
:::LCBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9J3JlcGxhY2UnLCB0aW1lb3V0PTE1
:::KQogICAgICAgIGRhdG9zID0ganNvbi5sb2FkcyhyLnN0ZG91dCBvciAne30nKS5n
:::ZXQoJ2Zvcm1hdCcsIHt9KQogICAgICAgIGJpdHJhdGUgPSBpbnQoZmxvYXQoZGF0
:::b3MuZ2V0KCdiaXRfcmF0ZScpIG9yIDApIC8gMTAwMCkKICAgICAgICAjIFZlcmlm
:::aWNhY2nDs24gZXN0cmljdGE6IDk1JSBkZSB0b2xlcmFuY2lhIChhbnRlcyAxMCUp
:::CiAgICAgICAgcmV0dXJuIGJpdHJhdGUgPj0gaW50KGNhbGlkYWRfcGVkaWRhX2ti
:::cHMgKiAwLjk1KSwgYml0cmF0ZQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICByZXR1cm4gRmFsc2UsIDAKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXNjYWxlcmEgZGUgcmVpbnRlbnRvcwoj
:::IHYyLjE1OiBzaSB1bmEgZGVzY2FyZ2Egc3VlbHRhIGZhbGxhLCBzZSBwcnVlYmEg
:::YXV0b23DoXRpY2FtZW50ZSBwb3IKIyB2YXJpYXMgdsOtYXMgKHNpZW1wcmUgcGlk
:::aWVuZG8gbGEgY2FsaWRhZCBzZWxlY2Npb25hZGEpIGFudGVzIGRlIGRhciBlbAoj
:::IGZhbGxvIHBvciBkZWZpbml0aXZvOgojICAgMSkgbGEgdsOtYSBjbMOhc2ljYSBk
:::ZSBsYSB2Mi44OiBjbGllbnRlcyBwb3IgZGVmZWN0byBkZSB5dC1kbHAKIyAgIDIp
:::IGxvcyBjbGllbnRlcyBtw7N2aWxlcyBkZSBsYSB2Mi45OiBhbmRyb2lkL2lvcy9t
:::d2ViCiMgICAzKSBsYSB2w61hIHNpbiBjbGllbnRlcyB3ZWIgZGUgbGEgdjIuOTog
:::YW5kcm9pZF92ci9hbmRyb2lkL2lvcwojIFNpIFlvdVR1YmUgcGlkZSBjb25maXJt
:::YWNpw7NuIChib3QvNDI5KSBzZSBwYXNhIGEgbGEgdsOtYSBzaWd1aWVudGUuIFNp
:::CiMgZWwgdmlkZW8gdGllbmUgcmVzdHJpY2Npw7NuIGRlIGVkYWQsIGxhIGVzY2Fs
:::ZXJhIHNlIGNvcnRhOiBuaW5ndW5hIHbDrWEKIyBhbsOzbmltYSBsYSBwYXNhLgpF
:::U0NBTEVSQV9WSUFTID0gKAogICAgKC0xLCAnbGEgdsOtYSBjbMOhc2ljYSAoY29t
:::byBsYSB2Mi44KScpLAogICAgKDAsICdsb3MgY2xpZW50ZXMgbcOzdmlsZXMgKGFu
:::ZHJvaWQvaW9zKScpLAogICAgKDEsICdsYSB2w61hIGludGVybmEgYWx0ZXJuYXRp
:::dmEgKGFuZHJvaWRfdnIpJyksCikKCgpkZWYgZGVzY2FyZ2FfY29uX2VzY2FsZXJh
:::KHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5v
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgIGNvbGEpOgogICAgIiIidjIuMTU6
:::IGludGVudGEgbGEgZGVzY2FyZ2EgcG9yIGxhcyB2w61hcyBkZSBFU0NBTEVSQV9W
:::SUFTIGVuIG9yZGVuCiAgICBoYXN0YSBxdWUgdW5hIHNhbGdhLCBzaWVtcHJlIHBp
:::ZGllbmRvIGxhIGNhbGlkYWQgc2VsZWNjaW9uYWRhLgogICAgRGV2dWVsdmUgKGFy
:::Y2hpdm98Tm9uZSwgY2xhc2V8Tm9uZSwgbWVuc2FqZSkgZG9uZGUgY2xhc2UgTm9u
:::ZSA9CiAgICDDqXhpdG8sICdlZGFkJyA9IHJlc3RyaWNjacOzbiBkZSBlZGFkLCAn
:::Ym90JyA9IFlvdVR1YmUgcGlkacOzCiAgICB2ZXJpZmljYWNpw7NuIHBvciB0b2Rh
:::cyBsYXMgdsOtYXMsICdvdHJvJyA9IGZhbGxvIG5vcm1hbC4iIiIKICAgIGRlZiBs
:::b2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkp
:::CgogICAgdWx0aW1vID0gJycKICAgIHRyeToKICAgICAgICBmb3IgaSwgKG1vZG8s
:::IG5vbWJyZSkgaW4gZW51bWVyYXRlKEVTQ0FMRVJBX1ZJQVMpOgogICAgICAgICAg
:::ICBpZiBpOgogICAgICAgICAgICAgICAgdGltZS5zbGVlcCgzKSAgICMgcmVzcGly
:::byBlbnRyZSB2w61hcyAoZGVqYXIgZW5mcmlhciBlbCA0MjkpCiAgICAgICAgICAg
:::IF9BTlRJX0JPVFsnY29tYm8nXSA9IG1vZG8KICAgICAgICAgICAgc2lndWllbnRl
:::ID0gKEVTQ0FMRVJBX1ZJQVNbaSArIDFdWzFdCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICBpZiBpICsgMSA8IGxlbihFU0NBTEVSQV9WSUFTKSBlbHNlIE5vbmUpCiAg
:::ICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGFyY2hpdm8gPSBzZWxmLl9k
:::ZXNjYXJnYXJfdW5hKHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZW1iZWJlciwgZGVz
:::dGlubywgY29sYSkKICAgICAgICAgICAgICAgIGlmIGFyY2hpdm8gYW5kIFBhdGgo
:::YXJjaGl2bykuZXhpc3RzKCk6CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGFy
:::Y2hpdm8sIE5vbmUsICcnCiAgICAgICAgICAgICAgICB1bHRpbW8gPSAnZWwgYXJj
:::aGl2byBmaW5hbCBubyBhcGFyZWNpw7MgZG9uZGUgc2UgZXNwZXJhYmEnCiAgICAg
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZToKICAgICAgICAgICAgICAgIHVs
:::dGltbyA9IHN0cihlKS5zdHJpcCgpIG9yIHR5cGUoZSkuX19uYW1lX18KICAgICAg
:::ICAgICAgICAgIGlmIF9lc19yZXN0cmljY2lvbl9lZGFkKHVsdGltbyk6CiAgICAg
:::ICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUsICdlZGFkJywgdWx0aW1vCiAgICAg
:::ICAgICAgICAgICBpZiBzaWd1aWVudGU6CiAgICAgICAgICAgICAgICAgICAgbW90
:::aXZvID0gKCdZb3VUdWJlIHBpZGnDsyBjb25maXJtYWNpw7NuJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBpZiBfZXNfYmxvcXVlb19ib3QodWx0aW1vKQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBlbHNlICdGYWxsw7MgcG9yICcg
:::KyBub21icmUpCiAgICAgICAgICAgICAgICAgICAgbG9nKG1vdGl2byArICc7IHBy
:::b2JhbmRvIHBvciAnICsgc2lndWllbnRlICsgJy4uLicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICBpZiBzaWd1aWVudGU6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdObyBz
:::YWxpw7MgcG9yICcgKyBub21icmUgKyAnOyBwcm9iYW5kbyBwb3IgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICArIHNpZ3VpZW50ZSArICcuLi4nLCAnYXZpc28nKQog
:::ICAgICAgIHJldHVybiBOb25lLCAoJ2JvdCcgaWYgX2VzX2Jsb3F1ZW9fYm90KHVs
:::dGltbykgZWxzZSAnb3RybycpLCB1bHRpbW8KICAgIGZpbmFsbHk6CiAgICAgICAg
:::X0FOVElfQk9UWydjb21ibyddID0gMAoKCiMgLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBvcGNp
:::b25lcwpkZWYgb3B0c19iYXNlKGNhcnBldGEsIGNvbGEpOgogICAgcHJvZ3Jlc28s
:::IHBvc3Rwcm9jZXNvID0gaG9va3NfZ3VpKGNvbGEpCiAgICBvID0gewogICAgICAg
:::ICdvdXR0bXBsJzogc3RyKGNhcnBldGEgLyAnJSh0aXRsZSlzLiUoZXh0KXMnKSwK
:::ICAgICAgICAncXVpZXQnOiBUcnVlLAogICAgICAgICdub193YXJuaW5ncyc6IFRy
:::dWUsCiAgICAgICAgJ25vcHJvZ3Jlc3MnOiBUcnVlLAogICAgICAgICdub3BsYXls
:::aXN0JzogVHJ1ZSwKICAgICAgICAnaWdub3JlZXJyb3JzJzogRmFsc2UsCiAgICAg
:::ICAgJ3JldHJpZXMnOiAxMCwKICAgICAgICAnZnJhZ21lbnRfcmV0cmllcyc6IDEw
:::LAogICAgICAgICdzb2NrZXRfdGltZW91dCc6IDMwLAogICAgICAgICdjb25jdXJy
:::ZW50X2ZyYWdtZW50X2Rvd25sb2Fkcyc6IDQsCiAgICAgICAgJ3dpbmRvd3NmaWxl
:::bmFtZXMnOiBUcnVlLAogICAgICAgICdvdmVyd3JpdGVzJzogRmFsc2UsCiAgICAg
:::ICAgJ2xvZ2dlcic6IFJFR0lTVFJPLAogICAgICAgICdwcm9ncmVzc19ob29rcyc6
:::IFtwcm9ncmVzb10sCiAgICAgICAgJ3Bvc3Rwcm9jZXNzb3JfaG9va3MnOiBbcG9z
:::dHByb2Nlc29dLAogICAgfQogICAgaWYgRkZNUEVHOgogICAgICAgIG9bJ2ZmbXBl
:::Z19sb2NhdGlvbiddID0gc3RyKEZGTVBFRy5wYXJlbnQpCiAgICBfYW50aV9ib3Qo
:::bykKICAgIHJldHVybiBvCgoKZGVmIGNvbnZlcnRpcl9mZm1wZWcoY21kLCBldGlx
:::dWV0YSwgY29sYSk6CiAgICAiIiJFamVjdXRhIEZGbXBlZyAobGlzdGEgZGUgYXJn
:::dW1lbnRvcywgc2luIHNoZWxsKSBjb24gbWFycXVlZS4iIiIKICAgIGNvbGEucHV0
:::KCgncHJvZycsIE5vbmUsIGV0aXF1ZXRhKSkKCiAgICBkZWYgbG9nKG0sIHQ9J2lu
:::Zm8nKToKICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgIHRyeToK
:::ICAgICAgICBwID0gc3VicHJvY2Vzcy5ydW4oY21kLCBzdGRvdXQ9c3VicHJvY2Vz
:::cy5QSVBFLAogICAgICAgICAgICAgICAgICAgICAgICAgICBzdGRlcnI9c3VicHJv
:::Y2Vzcy5QSVBFLCB0ZXh0PVRydWUsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGVuY29kaW5nPSd1dGYtOCcsIGVycm9ycz0ncmVwbGFjZScpCiAgICBleGNlcHQg
:::RmlsZU5vdEZvdW5kRXJyb3I6CiAgICAgICAgcCA9IE5vbmUKICAgIGlmIHAgaXMg
:::Tm9uZSBvciBwLnJldHVybmNvZGUgIT0gMDoKICAgICAgICBsb2coJ+KcliBGRm1w
:::ZWcgZGV2b2x2acOzIHVuIGVycm9yOicsICdlcnJvcicpCiAgICAgICAgaWYgcCBp
:::cyBub3QgTm9uZToKICAgICAgICAgICAgZm9yIGxuIGluIChwLnN0ZGVyciBvciAn
:::Jykuc3RyaXAoKS5zcGxpdGxpbmVzKClbLTQ6XToKICAgICAgICAgICAgICAgIGxv
:::ZygnICAgJyArIGxuWzoxODBdLCAnZ3JpcycpCiAgICAgICAgY29sYS5wdXQoKCdw
:::cm9nJywgMCwgJycpKQogICAgICAgIHJldHVybiBGYWxzZQogICAgcmV0dXJuIFRy
:::dWUKCgpkZWYgYXJjaGl2b19maW5hbChpbmZvLCBjYXJwZXRhLCBleHQpOgogICAg
:::IiIiTG9jYWxpemEgZWwgYXJjaGl2byByZXN1bHRhbnRlICh5dC1kbHAgbG8gcmVw
:::b3J0YTsgZmFsbGJhY2s6IG3DoXMgbnVldm8pLiIiIgogICAgdHJ5OgogICAgICAg
:::IGZvciBkIGluIChpbmZvLmdldCgncmVxdWVzdGVkX2Rvd25sb2FkcycpIG9yIFtd
:::KToKICAgICAgICAgICAgZiA9IGQuZ2V0KCdmaWxlcGF0aCcpCiAgICAgICAgICAg
:::IGlmIGY6CiAgICAgICAgICAgICAgICByZXR1cm4gUGF0aChmKQogICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICBwYXNzCiAgICBjYW5kID0gc29ydGVkKGNhcnBl
:::dGEuZ2xvYignKi4nICsgZXh0KSwKICAgICAgICAgICAgICAgICAga2V5PWxhbWJk
:::YSBwOiBwLnN0YXQoKS5zdF9tdGltZSwgcmV2ZXJzZT1UcnVlKQogICAgcmV0dXJu
:::IGNhbmRbMF0gaWYgY2FuZCBlbHNlIE5vbmUKCgpkZWYgbGltcGlhcl9taW5pYXR1
:::cmFzKGNhcnBldGEsIGFyY2hpdm8pOgogICAgIiIiQm9ycmEgbWluaWF0dXJhcyBz
:::dWVsdGFzIHF1ZSBFbWJlZFRodW1ibmFpbCBkZWphcmEgc2luIGluY3J1c3Rhci4i
:::IiIKICAgIGZvciBleHQgaW4gKCcud2VicCcsICcuanBnJywgJy5qcGVnJywgJy5w
:::bmcnKToKICAgICAgICB0ID0gYXJjaGl2by53aXRoX3N1ZmZpeChleHQpCiAgICAg
:::ICAgaWYgdC5leGlzdHMoKToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAg
:::ICAgdC51bmxpbmsoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAg
:::ICAgICAgICAgIHBhc3MKCgpkZWYgX21pbmlhdHVyYV9ieXRlcyhjYXJwZXRhLCBh
:::cmNoaXZvKToKICAgICIiIkxlZSBsb3MgYnl0ZXMgZGUgbGEgbWluaWF0dXJhIHF1
:::ZSB5dC1kbHAgZGVqbyBqdW50byBhbCBhcmNoaXZvIGZpbmFsLiIiIgogICAgaWYg
:::bm90IGFyY2hpdm86CiAgICAgICAgcmV0dXJuIE5vbmUKICAgIGZvciBleHQgaW4g
:::KCcuanBnJywgJy5qcGVnJywgJy53ZWJwJywgJy5wbmcnKToKICAgICAgICB0ID0g
:::YXJjaGl2by53aXRoX3N1ZmZpeChleHQpCiAgICAgICAgaWYgdC5leGlzdHMoKToK
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgcmV0dXJuIHQucmVhZF9i
:::eXRlcygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAg
:::ICAgcGFzcwogICAgcmV0dXJuIE5vbmUKCgpkZWYgX2VzX2pwZyhkYXRvcyk6CiAg
:::ICByZXR1cm4gYm9vbChkYXRvcykgYW5kIGRhdG9zWzozXSA9PSBiJ1x4ZmZceGQ4
:::XHhmZicKCgpkZWYgX2FfanBnKGRhdG9zKToKICAgICIiIkNvbnZpZXJ0ZSBsb3Mg
:::Ynl0ZXMgZGUgdW5hIGltYWdlbiAod2VicC9wbmcvLi4uKSBhIEpQRUcgY29uIEZG
:::bXBlZy4KCiAgICBMb3MgcmVwcm9kdWN0b3JlcyBiYXJhdG9zICh0aXBvIHNoZWlq
:::dSkgc3VlbGVuIGxlZXIgc29sbyBKUEVHOiBsYQogICAgbWluaWF0dXJhIGRlIFlv
:::dVR1YmUgdmllbmUgZW4gV2ViUCB5IEVtYmVkVGh1bWJuYWlsIGRlIHl0LWRscCBs
:::YQogICAgY29udmllcnRlIGEgUE5HICgiUE5HIGlzIHByZWZlcnJlZCBzaW5jZSBK
:::UEVHIGlzIGxvc3N5IiksIGFzaSBxdWUKICAgIGFxdWkgbm9zIGFzZWd1cmFtb3Mg
:::bm9zb3Ryb3MgZGUgcXVlIGFjYWJlIGVuIEpQRUcuIiIiCiAgICBpZiBub3QgZGF0
:::b3Mgb3Igbm90IEZGTVBFRzoKICAgICAgICByZXR1cm4gTm9uZQogICAgYmFzZSA9
:::IFBhdGgodGVtcGZpbGUuZ2V0dGVtcGRpcigpKSAvICgnbXVzaWthbGFuX2NhcmF0
:::dWxhXyVkJyAlIG9zLmdldHBpZCgpKQogICAgb3JpZ2VuLCBkZXN0aW5vID0gYmFz
:::ZS53aXRoX3N1ZmZpeCgnLm9yaWcnKSwgYmFzZS53aXRoX3N1ZmZpeCgnLmpwZycp
:::CiAgICB0cnk6CiAgICAgICAgb3JpZ2VuLndyaXRlX2J5dGVzKGRhdG9zKQogICAg
:::ICAgIHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgW3N0cihGRk1QRUcp
:::LCAnLXknLCAnLWxvZ2xldmVsJywgJ2Vycm9yJywgJy1pJywgc3RyKG9yaWdlbiks
:::CiAgICAgICAgICAgICAnLXE6dicsICcyJywgc3RyKGRlc3Rpbm8pXSwKICAgICAg
:::ICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwgc3RkZXJyPXN1YnByb2Nl
:::c3MuREVWTlVMTCkKICAgICAgICBpZiByLnJldHVybmNvZGUgPT0gMCBhbmQgZGVz
:::dGluby5leGlzdHMoKToKICAgICAgICAgICAganBnID0gZGVzdGluby5yZWFkX2J5
:::dGVzKCkKICAgICAgICAgICAgaWYgX2VzX2pwZyhqcGcpOgogICAgICAgICAgICAg
:::ICAgcmV0dXJuIGpwZwogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICBwYXNz
:::CiAgICBmaW5hbGx5OgogICAgICAgIGZvciBmIGluIChvcmlnZW4sIGRlc3Rpbm8p
:::OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBmLnVubGluaygpCiAg
:::ICAgICAgICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwog
:::ICAgcmV0dXJuIE5vbmUKCgpkZWYgX3dtX3BpY3R1cmUoanBnLCBkZXNjcmlwY2lv
:::bj0nJyk6CiAgICAiIiJFbXBhcXVldGEgdW5vcyBieXRlcyBKUEVHIGVuIGVsIGF0
:::cmlidXRvIFdNL1BpY3R1cmUgZGVsIGNvbnRlbmVkb3IKICAgIEFTRiAodGlwbyAz
:::ID0gcG9ydGFkYSBmcm9udGFsKSwgY29tbyBoYWNpYSBlbCBzY3JpcHQgYW50aWd1
:::by4iIiIKICAgIGRlZiB1MTYocyk6CiAgICAgICAgcmV0dXJuIHN0cihzKS5lbmNv
:::ZGUoJ3V0Zi0xNi1sZScpICsgYidceDAwXHgwMCcKCiAgICBtaW1lID0gdTE2KCdp
:::bWFnZS9qcGVnJykKICAgIGRlc2MgPSB1MTYoZGVzY3JpcGNpb24pCiAgICByZXR1
:::cm4gKGInXHgwMycgKyBsZW4obWltZSkudG9fYnl0ZXMoNCwgJ2xpdHRsZScpICsg
:::bWltZQogICAgICAgICAgICArIGxlbihkZXNjKS50b19ieXRlcyg0LCAnbGl0dGxl
:::JykgKyBkZXNjICsganBnKQoKCmRlZiBfbW9vdl9wcmltZXJvKHJ1dGEpOgogICAg
:::IiIiVHJ1ZSBzaSBlbCBhdG9tbyAnbW9vdicgZXN0YSBBTlRFUyBxdWUgJ21kYXQn
:::IGVudHJlIGxhcyBjYWphcwogICAgdG9wLWxldmVsIGRlbCBNUDQvTTRBIChlbCBv
:::cmRlbiAnZmFzdHN0YXJ0JyBkZSBpVHVuZXMpLiBTb2xvIGxlZQogICAgbGEgY2Fi
:::ZWNlcmEgKDQgTUIpIGNvbiB1biBwYXNlIGRlIHRhbWFub3M6IG5vIGNhcmdhIGVs
:::IGFyY2hpdm8uIiIiCiAgICB0cnk6CiAgICAgICAgd2l0aCBvcGVuKHJ1dGEsICdy
:::YicpIGFzIGZoOgogICAgICAgICAgICBjYWIgPSBmaC5yZWFkKDQgPDwgMjApCiAg
:::ICBleGNlcHQgT1NFcnJvcjoKICAgICAgICByZXR1cm4gRmFsc2UKICAgIHBvcywg
:::ZmluID0gMCwgbGVuKGNhYikKICAgIHdoaWxlIHBvcyArIDggPD0gZmluOgogICAg
:::ICAgIHRpcG8gPSBjYWJbcG9zICsgNDpwb3MgKyA4XQogICAgICAgIGlmIHRpcG8g
:::aW4gKGInbW9vdicsIGInbWRhdCcpOgogICAgICAgICAgICByZXR1cm4gdGlwbyA9
:::PSBiJ21vb3YnCiAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5dGVzKGNhYltwb3M6
:::cG9zICsgNF0sICdiaWcnKQogICAgICAgIGlmIHNpemUgPT0gMTogICAgICAgICAg
:::ICAgICAgICAgICAgICMgbGFyZ2VzaXplIGRlIDY0IGJpdHMKICAgICAgICAgICAg
:::aWYgcG9zICsgMTYgPiBmaW46CiAgICAgICAgICAgICAgICByZXR1cm4gRmFsc2UK
:::ICAgICAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5dGVzKGNhYltwb3MgKyA4OnBv
:::cyArIDE2XSwgJ2JpZycpCiAgICAgICAgICAgIGlmIHNpemUgPCAxNjoKICAgICAg
:::ICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIGVsaWYgc2l6ZSA8IDg6ICAg
:::ICAgICAgICAgICAgICAgICAgICMgY2FqYSByb3RhIG8gRU9GCiAgICAgICAgICAg
:::IHJldHVybiBGYWxzZQogICAgICAgIHBvcyArPSBzaXplCiAgICByZXR1cm4gRmFs
:::c2UKCgpkZWYgX21vb3ZfYWxfcHJpbmNpcGlvKHApOgogICAgIiIidjIuODogZGVq
:::YSBlbCBhdG9tbyBtb292IChxdWUgbGxldmEgbGFzIGV0aXF1ZXRhcykgYWwgUFJJ
:::TkNJUElPCiAgICBkZWwgLm00YSwgY29tbyBoYWNlIGlUdW5lcyAoJ2Zhc3RzdGFy
:::dCcpLgoKICAgIEZGbXBlZyBlc2NyaWJlIGVsIE00QSBjb24gbW9vdiBBTCBGSU5B
:::TCwgZGV0cmFzIGRlIHRvZG8gZWwgYXVkaW8KICAgIChtZGF0KS4gRWwgTVAzIGRl
:::IHJlZmVyZW5jaWEgcXVlIGVsIHJlcHJvZHVjdG9yIGRlbCB1c3VhcmlvIHNpIGxl
:::ZQogICAgbGxldmEgc3UgSUQzdjIgYWwgaW5pY2lvIGRlbCBhcmNoaXZvLCB5IGxv
:::cyByZXByb2R1Y3RvcmVzIGJhcmF0b3MKICAgIHN1ZWxlbiBidXNjYXIgbGFzIGV0
:::aXF1ZXRhcyBlc2NhbmVhbmRvIHNvbG8gbGEgY2FiZWNlcmEgZGVsCiAgICBhcmNo
:::aXZvOiBwb3IgZXNvIG1vc3RyYWJhbiAndW5rbm93bicgYXVucXVlIGVsIE00QSBl
:::c3R1dmllcmEKICAgIHBlcmZlY3RhbWVudGUgZXRpcXVldGFkbyAoYXRvbXMgaWxz
:::dCBlc3RhbmRhciwgdmVyaWZpY2FkbyBlbgogICAgdjIuNykuIENvbiAtbW92Zmxh
:::Z3MgK2Zhc3RzdGFydCBlbCBtb292IGVudGVybyAoeSBkZW50cm8KICAgIG1vb3Yu
:::dWR0YS5tZXRhLmlsc3QgY29uIHRpdHVsby9hcnRpc3RhL2FsYnVtL2NvdnIpIHBh
:::c2EgZGVsYW50ZQogICAgZGVsIG1kYXQgU0lOIHJlY29kaWZpY2FyIG5hZGEgKC1j
:::IGNvcHkpLiBTaSBhbGdvIGZhbGxhIHNlIGRldnVlbHZlCiAgICBGYWxzZSB5IGVs
:::IGFyY2hpdm8gcXVlZGEgY29tbyBlc3RhYmE6IGVzdG8gbnVuY2EgZGViZSByb21w
:::ZXIgbGEKICAgIGRlc2NhcmdhIG5pIGxhcyBldGlxdWV0YXMgeWEgZXNjcml0YXMu
:::IiIiCiAgICBpZiBub3QgRkZNUEVHIG9yIF9tb292X3ByaW1lcm8ocCk6CiAgICAg
:::ICAgcmV0dXJuIEZhbHNlCiAgICB0bXAgPSBwLndpdGhfbmFtZShwLnN0ZW0gKyAn
:::LmZhc3RzdGFydC5tNGEnKQogICAgdHJ5OgogICAgICAgIHIgPSBzdWJwcm9jZXNz
:::LnJ1bigKICAgICAgICAgICAgW3N0cihGRk1QRUcpLCAnLXknLCAnLWxvZ2xldmVs
:::JywgJ2Vycm9yJywgJy1pJywgc3RyKHApLAogICAgICAgICAgICAgJy1tYXAnLCAn
:::MCcsICctYycsICdjb3B5JywgJy1tb3ZmbGFncycsICcrZmFzdHN0YXJ0JywKICAg
:::ICAgICAgICAgIHN0cih0bXApXSwKICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nl
:::c3MuREVWTlVMTCwgc3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCkKICAgICAgICBp
:::ZiAoci5yZXR1cm5jb2RlID09IDAgYW5kIHRtcC5leGlzdHMoKQogICAgICAgICAg
:::ICAgICAgYW5kIF9tb292X3ByaW1lcm8odG1wKQogICAgICAgICAgICAgICAgYW5k
:::IHRtcC5zdGF0KCkuc3Rfc2l6ZSAqIDEwMAogICAgICAgICAgICAgICAgPj0gcC5z
:::dGF0KCkuc3Rfc2l6ZSAqIDkwKToKICAgICAgICAgICAgb3MucmVwbGFjZSh0bXAs
:::IHApCiAgICAgICAgICAgIHJldHVybiBUcnVlCiAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgIHBhc3MKICAgIGZpbmFsbHk6CiAgICAgICAgdHJ5OgogICAgICAg
:::ICAgICB0bXAudW5saW5rKCkKICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAg
:::ICAgICAgcGFzcwogICAgcmV0dXJuIEZhbHNlCgoKIyAtLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gSUQzIGRlbnRybyBk
:::ZWwgTTRBCiMgdjIuMTY6IGVsIFNoZW5qdSBZUDMgbXVlc3RyYSBiaWVuIGxhcyBl
:::dGlxdWV0YXMgZGUgbG9zIE1QMyAoSUQzdjIuNCArCiMgVVRGLTE2IGNvbiBCT00s
:::IHZlcmlmaWNhZG8gY29uIGVsIE1QMyBkZSByZWZlcmVuY2lhIGRlIFNuYXB0dWJl
:::KSwgcGVybwojIGlnbm9yYSBsb3MgYXRvbW9zIE1QNCBlc3RhbmRhciBkZWwgLm00
:::YSAocHJvYmFkbyBlbiB2Mi43IGNvbiBpbHN0CiMgY29ycmVjdG9zIHkgZW4gdjIu
:::OCBjb24gbW9vdiBhbCBwcmluY2lwaW86IHNlZ3VpYSBtb3N0cmFuZG8gJ3Vua25v
:::d24nKS4KIyBMYSBzb2x1Y2lvbiBxdWUgcGlkZSBlbCB1c3VhcmlvIGVzIGd1YXJk
:::YXIgbG9zIGRhdG9zIGRlbCBNNEEgRVhBQ1RPCiMgaWd1YWwgcXVlIGVuIGVsIE1Q
:::MzogZWwgbWlzbW8gdGFnIElEMy4gVW4gSUQzIGNydWRvIGFudGVzIGRlICdmdHlw
:::JyBubwojIHZhbGUgKHByb2JhZG86IGVsIGZpcm13YXJlIGV4aWdlIHF1ZSBlbCBh
:::cmNoaXZvIEVNUElFQ0UgY29uIHVuYSBjYWphCiMgTVA0IHZhbGlkYSB5IGRhYmEg
:::ImVycm9yIiBzaW4gcmVwcm9kdWNpciBuYWRhKSwgYXNpIHF1ZSBlbCB0YWcgdmEK
:::IyBERU5UUk8gZGUgdW5hIGNhamEgJ2ZyZWUnIGRlbGFudGUgZGVsIGFyY2hpdm86
:::IGZyZWUoSUQzKSAtPiBmdHlwIC0+CiMgbW9vdiAtPiBtZGF0LiBMYSBjYWphICdm
:::cmVlJyBsYSBzYWx0YSBjdWFscXVpZXIgcGFyc2VyIE1QNCwgZWwgYXJjaGl2bwoj
:::IHNpZ3VlIHNpZW5kbyAxMDAlIGxlZ2FsLCB5IGxvcyBieXRlcyAnSUQzJyBxdWVk
:::YW4gZGVzZGUgZWwgb2Zmc2V0IDgsCiMgcG9yIHNpIGVsIGZpcm13YXJlIGJ1c2Nh
:::IGVsIHRhZyBlc2NhbmVhbmRvIGxhIGNhYmVjZXJhIGNvbW8gaGFjZSBjb24KIyBs
:::b3MgTVAzLiBBbCBtb3ZlciBieXRlcyBhbCBwcmluY2lwaW8gaGF5IHF1ZSByZWFq
:::dXN0YXIgbGFzIHRhYmxhcwojIHN0Y28vY282NCAob2Zmc2V0cyBhYnNvbHV0b3Mg
:::ZGUgbG9zIGNodW5rcyBkZSBhdWRpbykgbyBlbCBhdWRpbyBkZWphCiMgZGUgZW5j
:::b250cmFyc2UuCl9DT05URU5FRE9SRVNfTVA0ID0gKGInbW9vdicsIGIndHJhaycs
:::IGInbWRpYScsIGInbWluZicsIGInc3RibCcpCgoKZGVmIF9wYXJjaGVhcl9vZmZz
:::ZXRzX21wNChkYXRvcywgYmFzZSwgZmluLCBkZWx0YSk6CiAgICAiIiJTdW1hIGBk
:::ZWx0YWAgYSBjYWRhIG9mZnNldCBkZSBsYXMgdGFibGFzIHN0Y28vY282NCBxdWUg
:::Y3VlbGdhbiBkZWwKICAgIHJhbmdvIFtiYXNlLCBmaW4pIGRlIHVuIE1QNC9NNEEg
:::ZW4gbWVtb3JpYSAoYnl0ZWFycmF5KS4gRGV2dWVsdmUgZWwKICAgIG51bWVybyBk
:::ZSB0YWJsYXMgcGFyY2hlYWRhcy4gU29sbyBlbnRyYSBlbiBsYXMgY2FqYXMgY29u
:::dGVuZWRvcgogICAgKG1vb3YvdHJhay9tZGlhL21pbmYvc3RibCk6IG51bmNhIHRv
:::Y2EgZWwgbWRhdCwgZG9uZGUgZWwgYXVkaW8gY3J1ZG8KICAgIHBvZHJpYSAncGFy
:::ZWNlcicgdW5hIGNhamEgcG9yIGNhc3VhbGlkYWQuIiIiCiAgICBuLCBwb3MgPSAw
:::LCBiYXNlCiAgICB3aGlsZSBwb3MgKyA4IDw9IGZpbjoKICAgICAgICBzaXplID0g
:::aW50LmZyb21fYnl0ZXMoZGF0b3NbcG9zOnBvcyArIDRdLCAnYmlnJykKICAgICAg
:::ICB0aXBvID0gYnl0ZXMoZGF0b3NbcG9zICsgNDpwb3MgKyA4XSkKICAgICAgICBp
:::ZiBzaXplID09IDE6ICAgICAgICAgICAgICAgICAgICAgICAjIGxhcmdlc2l6ZSBk
:::ZSA2NCBiaXRzCiAgICAgICAgICAgIGlmIHBvcyArIDE2ID4gZmluOgogICAgICAg
:::ICAgICAgICAgcmV0dXJuIG4KICAgICAgICAgICAgc2l6ZSA9IGludC5mcm9tX2J5
:::dGVzKGRhdG9zW3BvcyArIDg6cG9zICsgMTZdLCAnYmlnJykKICAgICAgICAgICAg
:::aWYgc2l6ZSA8IDE2OgogICAgICAgICAgICAgICAgcmV0dXJuIG4KICAgICAgICBl
:::bGlmIHNpemUgPCA4OiAgICAgICAgICAgICAgICAgICAgICAjIGNhamEgcm90YSBv
:::IEVPRgogICAgICAgICAgICByZXR1cm4gbgogICAgICAgIGlmIHRpcG8gaW4gX0NP
:::TlRFTkVET1JFU19NUDQ6CiAgICAgICAgICAgIG4gKz0gX3BhcmNoZWFyX29mZnNl
:::dHNfbXA0KGRhdG9zLCBwb3MgKyA4LAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBtaW4ocG9zICsgc2l6ZSwgZmluKSwgZGVsdGEpCiAgICAg
:::ICAgZWxpZiB0aXBvID09IGInc3Rjbyc6CiAgICAgICAgICAgIGNvdW50ID0gaW50
:::LmZyb21fYnl0ZXMoZGF0b3NbcG9zICsgMTI6cG9zICsgMTZdLCAnYmlnJykKICAg
:::ICAgICAgICAgcDIgPSBwb3MgKyAxNgogICAgICAgICAgICBpZiBjb3VudCBhbmQg
:::cG9zICsgMTYgKyBjb3VudCAqIDQgPD0gZmluOgogICAgICAgICAgICAgICAgZm9y
:::IF8gaW4gcmFuZ2UoY291bnQpOgogICAgICAgICAgICAgICAgICAgIG9mZiA9IGlu
:::dC5mcm9tX2J5dGVzKGRhdG9zW3AyOnAyICsgNF0sICdiaWcnKSArIGRlbHRhCiAg
:::ICAgICAgICAgICAgICAgICAgZGF0b3NbcDI6cDIgKyA0XSA9IG9mZi50b19ieXRl
:::cyg0LCAnYmlnJykKICAgICAgICAgICAgICAgICAgICBwMiArPSA0CiAgICAgICAg
:::ICAgICAgICBuICs9IDEKICAgICAgICBlbGlmIHRpcG8gPT0gYidjbzY0JzoKICAg
:::ICAgICAgICAgY291bnQgPSBpbnQuZnJvbV9ieXRlcyhkYXRvc1twb3MgKyAxMjpw
:::b3MgKyAxNl0sICdiaWcnKQogICAgICAgICAgICBwMiA9IHBvcyArIDE2CiAgICAg
:::ICAgICAgIGlmIGNvdW50IGFuZCBwb3MgKyAxNiArIGNvdW50ICogOCA8PSBmaW46
:::CiAgICAgICAgICAgICAgICBmb3IgXyBpbiByYW5nZShjb3VudCk6CiAgICAgICAg
:::ICAgICAgICAgICAgb2ZmID0gaW50LmZyb21fYnl0ZXMoZGF0b3NbcDI6cDIgKyA4
:::XSwgJ2JpZycpICsgZGVsdGEKICAgICAgICAgICAgICAgICAgICBkYXRvc1twMjpw
:::MiArIDhdID0gb2ZmLnRvX2J5dGVzKDgsICdiaWcnKQogICAgICAgICAgICAgICAg
:::ICAgIHAyICs9IDgKICAgICAgICAgICAgICAgIG4gKz0gMQogICAgICAgIHBvcyAr
:::PSBzaXplCiAgICByZXR1cm4gbgoKCmRlZiBfdmFsaWRhX200YShydXRhKToKICAg
:::ICIiIlRydWUgc2kgYHJ1dGFgIHNpZ3VlIHNpZW5kbyB1biBNNEEgbGVnaWJsZSBk
:::ZXNwdWVzIGRlIHRvY2FybG86CiAgICBtdXRhZ2VuIGRlYmUgYWJyaXJsbyAoZnR5
:::cC9tb292IGludGFjdG9zKSB5IEZGbXBlZyBkZW11eGVhciBlbCBhdWRpbwogICAg
:::ZW50ZXJvIGNvbiAtYyBjb3B5IChwcnVlYmEgcXVlIGxvcyBvZmZzZXRzIHN0Y28v
:::Y282NCBhcHVudGFuIGJpZW4pLgogICAgTnVuY2EgbGV2YW50YS4iIiIKICAgIHRy
:::eToKICAgICAgICBmcm9tIG11dGFnZW4ubXA0IGltcG9ydCBNUDQKICAgICAgICBN
:::UDQoc3RyKHJ1dGEpKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1
:::cm4gRmFsc2UKICAgIGlmIEZGTVBFRzoKICAgICAgICB0cnk6CiAgICAgICAgICAg
:::IHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgICAgIFtzdHIoRkZNUEVH
:::KSwgJy12JywgJ2Vycm9yJywgJy1pJywgc3RyKHJ1dGEpLCAnLW1hcCcsCiAgICAg
:::ICAgICAgICAgICAgJzA6YScsICctYycsICdjb3B5JywgJy1mJywgJ251bGwnLCAn
:::LSddLAogICAgICAgICAgICAgICAgc3Rkb3V0PXN1YnByb2Nlc3MuREVWTlVMTCwg
:::c3RkZXJyPXN1YnByb2Nlc3MuREVWTlVMTCwKICAgICAgICAgICAgICAgIHRpbWVv
:::dXQ9MTIwKQogICAgICAgICAgICBpZiByLnJldHVybmNvZGUgIT0gMDoKICAgICAg
:::ICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgcmV0dXJuIFRydWUKCgpkZWYg
:::X3F1aXRhcl9mcmVlX2lkMyhwKToKICAgICIiInYyLjE2OiBzaSBlbCAubTRhIGVt
:::cGllemEgY29uIE5VRVNUUkEgY2FqYSAnZnJlZScgcXVlIGVudnVlbHZlIGVsCiAg
:::ICBJRDMgKG1hcmNhOiBwYXlsb2FkIGFycmFuY2FuZG8gY29uIGxvcyBieXRlcyAn
:::SUQzJyksIGxhIHF1aXRhIHkgcmVzdGEKICAgIHN1IHRhbWFubyBhIGxhcyB0YWJs
:::YXMgc3Rjby9jbzY0LiBBc2kgcmVldGlxdWV0YXIgdW4gYXJjaGl2byBubwogICAg
:::YWN1bXVsYSBjYWphcy4gRGV2dWVsdmUgVHJ1ZSBzaSBzZSBxdWl0byBhbGdvOyBz
:::aSBjdWFscXVpZXIgcGFzbwogICAgZmFsbGEgZGVqYSBlbCBhcmNoaXZvIHRhbCBj
:::dWFsIChjb24gc3UgSUQzIHZpZWpvLCBxdWUgc2lndWUgc2llbmRvCiAgICB2YWxp
:::ZG8pLiIiIgogICAgdHJ5OgogICAgICAgIGRhdG9zID0gYnl0ZWFycmF5KHAucmVh
:::ZF9ieXRlcygpKQogICAgICAgIGlmIGxlbihkYXRvcykgPCAyNDoKICAgICAgICAg
:::ICAgcmV0dXJuIEZhbHNlCiAgICAgICAgaWYgYnl0ZXMoZGF0b3NbNDo4XSkgIT0g
:::YidmcmVlJyBvciBieXRlcyhkYXRvc1s4OjExXSkgIT0gYidJRDMnOgogICAgICAg
:::ICAgICByZXR1cm4gRmFsc2UKICAgICAgICB0YW0gPSBpbnQuZnJvbV9ieXRlcyhk
:::YXRvc1s6NF0sICdiaWcnKQogICAgICAgIGlmIHRhbSA8IDE4IG9yIHRhbSA+IGxl
:::bihkYXRvcykgLSA4OgogICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAgICBy
:::ZXN0byA9IGJ5dGVhcnJheShkYXRvc1t0YW06XSkKICAgICAgICBfcGFyY2hlYXJf
:::b2Zmc2V0c19tcDQocmVzdG8sIDAsIGxlbihyZXN0byksIC10YW0pCiAgICAgICAg
:::dG1wID0gcC53aXRoX25hbWUocC5zdGVtICsgJy5zaW5pZDMubTRhJykKICAgICAg
:::ICB0bXAud3JpdGVfYnl0ZXMoYnl0ZXMocmVzdG8pKQogICAgICAgIGlmIF92YWxp
:::ZGFfbTRhKHRtcCk6CiAgICAgICAgICAgIG9zLnJlcGxhY2UodG1wLCBwKQogICAg
:::ICAgICAgICByZXR1cm4gVHJ1ZQogICAgICAgIHRyeToKICAgICAgICAgICAgdG1w
:::LnVubGluaygpCiAgICAgICAgZXhjZXB0IE9TRXJyb3I6CiAgICAgICAgICAgIHBh
:::c3MKICAgICAgICByZXR1cm4gRmFsc2UKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAg
:::ICAgICAgcmV0dXJuIEZhbHNlCgoKZGVmIF9pZDNfYnl0ZXNfY29tb19tcDModGl0
:::dWxvLCBhcnRpc3RhLCBhbGJ1bSwgZmVjaGEsIGR1ciwgdXJsLCBwb3J0YWRhKToK
:::ICAgICIiInYyLjE2OiBzZXJpYWxpemEgdW4gdGFnIElEM3YyLjQgSURFTlRJQ08g
:::YWwgcXVlIGxsZXZhbiBsb3MgTVAzCiAgICAobWlzbW9zIGZyYW1lcyBUSVQyL1RQ
:::RTEvVFBFMi9UQUxCL1REUkMvVExFTi9DT01NL0FQSUMsIGVuY29kaW5nPTEKICAg
:::IFVURi0xNiBjb24gQk9NLCBBUElDIGNvbiBtaW1lICdpbWFnZS9qcGcnLCB0aXBv
:::IDMgPSBDT1ZFUl9GUk9OVCB5CiAgICBkZXNjICdhdHRhY2hlZCBwaWN0dXJlJywg
:::SlBFRyByZWFsKSB5IGRldnVlbHZlIFNPTE8gc3VzIGJ5dGVzCiAgICBleGFjdG9z
:::IChjYWJlY2VyYSBkZSAxMCArIHBheWxvYWQpLCBsaXN0b3MgcGFyYSBpbmNydXN0
:::YXIgZW4gZWwKICAgIC5tNGEuIFNpbiBkYXRvcyBzdWZpY2llbnRlcyBkZXZ1ZWx2
:::ZSBOb25lLiIiIgogICAgZnJvbSBtdXRhZ2VuLmlkMyBpbXBvcnQgKEFQSUMsIENP
:::TU0sIElEMywgVEFMQiwgVERSQywgVElUMiwgVExFTiwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBUUEUxLCBUUEUyKQogICAgdHJ5OgogICAgICAgIHRhZ3Mg
:::PSBJRDMoKQogICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAgICAgdGFncy5zZXRh
:::bGwoJ1RJVDInLCBbVElUMihlbmNvZGluZz0xLCB0ZXh0PVt0aXR1bG9dKV0pCiAg
:::ICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ1RQRTEn
:::LCBbVFBFMShlbmNvZGluZz0xLCB0ZXh0PVthcnRpc3RhXSldKQogICAgICAgICAg
:::ICB0YWdzLnNldGFsbCgnVFBFMicsIFtUUEUyKGVuY29kaW5nPTEsIHRleHQ9W2Fy
:::dGlzdGFdKV0pCiAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAgIHRhZ3Muc2V0
:::YWxsKCdUQUxCJywgW1RBTEIoZW5jb2Rpbmc9MSwgdGV4dD1bYWxidW1dKV0pCiAg
:::ICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdURFJDJywg
:::W1REUkMoZW5jb2Rpbmc9MSwgdGV4dD1bZmVjaGFdKV0pCiAgICAgICAgaWYgZHVy
:::OgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgn
:::VExFTicsIFtUTEVOKGVuY29kaW5nPTAsIHRleHQ9WwogICAgICAgICAgICAgICAg
:::ICAgIHN0cihpbnQoZmxvYXQoZHVyKSAqIDEwMDApKV0pXSkKICAgICAgICAgICAg
:::ZXhjZXB0IChUeXBlRXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgICAgICAgICAg
:::cGFzcwogICAgICAgIGlmIHVybDoKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0NP
:::TU0nLCBbQ09NTShlbmNvZGluZz0xLCBsYW5nPSdlbmcnLCBkZXNjPScnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRleHQ9W3VybF0pXSkK
:::ICAgICAgICBkYXRvcyA9IHBvcnRhZGEKICAgICAgICBpZiBkYXRvcyBhbmQgbm90
:::IF9lc19qcGcoZGF0b3MpOgogICAgICAgICAgICBkYXRvcyA9IF9hX2pwZyhkYXRv
:::cykKICAgICAgICBpZiBkYXRvczoKICAgICAgICAgICAgdGFncy5zZXRhbGwoJ0FQ
:::SUMnLCBbQVBJQyhlbmNvZGluZz0xLCBtaW1lPSdpbWFnZS9qcGcnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHR5cGU9MywgZGVzYz0nYXR0
:::YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgZGF0YT1kYXRvcyldKQogICAgICAgIGlmIG5vdCBsaXN0KHRhZ3Mua2V5
:::cygpKToKICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAgICB0bXAgPSBQYXRo
:::KHRlbXBmaWxlLmdldHRlbXBkaXIoKSkgLyAoCiAgICAgICAgICAgICdtdXNpa2Fs
:::YW5faWQzXyVkLm1wMycgJSBvcy5nZXRwaWQoKSkKICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgIHRhZ3Muc2F2ZShzdHIodG1wKSwgdjE9MCwgdjJfdmVyc2lvbj00KQog
:::ICAgICAgICAgICBkYXRhID0gdG1wLnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBp
:::ZiBkYXRhWzozXSAhPSBiJ0lEMyc6CiAgICAgICAgICAgICAgICByZXR1cm4gTm9u
:::ZQogICAgICAgICAgICBiID0gZGF0YVs2OjEwXSAgICAgICAgICAjIHRhbWFubyBz
:::eW5jc2FmZSAoNyBiaXRzIHBvciBieXRlKQogICAgICAgICAgICB0YW0gPSAoKChi
:::WzBdICYgMHg3RikgPDwgMjEpIHwgKChiWzFdICYgMHg3RikgPDwgMTQpCiAgICAg
:::ICAgICAgICAgICAgICB8ICgoYlsyXSAmIDB4N0YpIDw8IDcpIHwgKGJbM10gJiAw
:::eDdGKSkKICAgICAgICAgICAgaWYgdGFtIDw9IDAgb3IgMTAgKyB0YW0gPiBsZW4o
:::ZGF0YSk6CiAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICBy
:::ZXR1cm4gZGF0YVs6MTAgKyB0YW1dCiAgICAgICAgZmluYWxseToKICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgdG1wLnVubGluaygpCiAgICAgICAgICAg
:::IGV4Y2VwdCBPU0Vycm9yOgogICAgICAgICAgICAgICAgcGFzcwogICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gTm9uZQoKCmRlZiBfYW50ZXBvbmVy
:::X2lkM19tNGEocCwgYmxvcXVlKToKICAgICIiInYyLjE2OiBhbnRlcG9uZSBhbCAu
:::bTRhIGxhIGNhamEgJ2ZyZWUnIGNvbiBlbCBJRDMgZGVudHJvLAogICAgcmVhanVz
:::dGFuZG8gYW50ZXMgbGFzIHRhYmxhcyBzdGNvL2NvNjQgKCt0YW1hbm8gZGUgbGEg
:::Y2FqYSkuIEVsCiAgICByZXN1bHRhZG8gc2UgdmFsaWRhIChtdXRhZ2VuICsgZGVt
:::dXggZGUgRkZtcGVnKSBBTlRFUyBkZSByZWVtcGxhemFyCiAgICBlbCBhcmNoaXZv
:::OiBzaSBhbGdvIGZhbGxhLCBlbCAubTRhIHF1ZWRhIGNvbW8gZXN0YWJhIChjb24g
:::c3VzCiAgICBhdG9tb3MgaWxzdCkgeSBudW5jYSBzZSByb21wZSBsYSBkZXNjYXJn
:::YS4gVHJ1ZSBzaSBzZSBlc2NyaWJpby4iIiIKICAgIGlmIG5vdCBibG9xdWU6CiAg
:::ICAgICAgcmV0dXJuIEZhbHNlCiAgICB0cnk6CiAgICAgICAgY2FqYSA9IChsZW4o
:::YmxvcXVlKSArIDgpLnRvX2J5dGVzKDQsICdiaWcnKSArIGInZnJlZScgKyBibG9x
:::dWUKICAgICAgICBkYXRvcyA9IGJ5dGVhcnJheShwLnJlYWRfYnl0ZXMoKSkKICAg
:::ICAgICBpZiBsZW4oZGF0b3MpIDwgMzIgb3IgYnl0ZXMoZGF0b3NbNDo4XSkgIT0g
:::YidmdHlwJzoKICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgaWYgX3Bh
:::cmNoZWFyX29mZnNldHNfbXA0KGRhdG9zLCAwLCBsZW4oZGF0b3MpLCBsZW4oY2Fq
:::YSkpIDw9IDA6CiAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgIHRtcCA9
:::IHAud2l0aF9uYW1lKHAuc3RlbSArICcuY29uaWQzLm00YScpCiAgICAgICAgdHJ5
:::OgogICAgICAgICAgICB0bXAud3JpdGVfYnl0ZXMoYnl0ZXMoY2FqYSkgKyBieXRl
:::cyhkYXRvcykpCiAgICAgICAgICAgIGlmIF92YWxpZGFfbTRhKHRtcCk6CiAgICAg
:::ICAgICAgICAgICBvcy5yZXBsYWNlKHRtcCwgcCkKICAgICAgICAgICAgICAgIHJl
:::dHVybiBUcnVlCiAgICAgICAgZmluYWxseToKICAgICAgICAgICAgdHJ5OgogICAg
:::ICAgICAgICAgICAgdG1wLnVubGluaygpCiAgICAgICAgICAgIGV4Y2VwdCBPU0Vy
:::cm9yOgogICAgICAgICAgICAgICAgcGFzcwogICAgICAgIHJldHVybiBGYWxzZQog
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gRmFsc2UKCgojIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0gZXRpcXVldGFzCmRlZiBfYXJ0aXN0YV9saW1waW8oaW5m
:::byk6CiAgICAiIiJOb21icmUgZGVsIGFydGlzdGEgbGVnaWJsZSBwYXJhIHJlcHJv
:::ZHVjdG9yZXMuCgogICAgTG9zIGNhbmFsZXMgYXV0b21hdGljb3MgZGUgbXVzaWNh
:::IGRlIFlvdVR1YmUgc2UgbGxhbWFuICdYIC0gVG9waWMnOwogICAgZXNlIHN1Zmlq
:::byBzb2JyYSBjdWFuZG8gc2UgdmUgZW4gbGEgcGFudGFsbGEgZGUgdW4gcmVwcm9k
:::dWN0b3IuIiIiCiAgICBhID0gKGluZm8uZ2V0KCdhcnRpc3QnKSBvciBpbmZvLmdl
:::dCgnY3JlYXRvcicpCiAgICAgICAgIG9yIGluZm8uZ2V0KCd1cGxvYWRlcicpIG9y
:::IGluZm8uZ2V0KCdjaGFubmVsJykgb3IgJycpCiAgICBhID0gc3RyKGEpLnN0cmlw
:::KCkKICAgIGEgPSByZS5zdWIocidccyotXHMqVG9waWNccyokJywgJycsIGEsIGZs
:::YWdzPXJlLkkpLnN0cmlwKCkKICAgIHJldHVybiBhCgoKZGVmIF9hbGJ1bV9kZShp
:::bmZvKToKICAgICIiIkFsYnVtIHBhcmEgZWwgYXJjaGl2byBmaW5hbC4KCiAgICB5
:::dC1kbHAgc29sbyBlc2NyaWJlIGFsYnVtIHNpIGVsIHByb3BpbyB2aWRlbyBsbyB0
:::cmFlIChjYXNpIG51bmNhKToKICAgIHBvciBlc28gbG9zIHJlcHJvZHVjdG9yZXMg
:::bW9zdHJhYmFuICdhbGJ1bSBkZXNjb25vY2lkbycuIE9yZGVuIGRlCiAgICBwcmVm
:::ZXJlbmNpYTogYWxidW0gcmVhbCAtPiBub21icmUgZGUgbGEgcGxheWxpc3QgLT4g
:::YXJ0aXN0YS4iIiIKICAgIGZvciBjbGF2ZSBpbiAoJ2FsYnVtJywgJ3BsYXlsaXN0
:::X3RpdGxlJyk6CiAgICAgICAgdiA9IHN0cihpbmZvLmdldChjbGF2ZSkgb3IgJycp
:::LnN0cmlwKCkKICAgICAgICBpZiB2OgogICAgICAgICAgICByZXR1cm4gdgogICAg
:::cmV0dXJuIF9hcnRpc3RhX2xpbXBpbyhpbmZvKSBvciAnWW91VHViZScKCgpkZWYg
:::YXBsaWNhcl90YWdzKGluZm8sIGFyY2hpdm8sIGxvZz1Ob25lLCBjYXJhdHVsYT1O
:::b25lKToKICAgICIiIkVzY3JpYmUgY29uIG11dGFnZW4gbGFzIGV0aXF1ZXRhcyBk
:::ZWwgYXJjaGl2byBmaW5hbC4KCiAgICBHYXJhbnRpemEgcXVlIFRPRE9TIGxvcyBy
:::ZXByb2R1Y3RvcmVzIG11ZXN0cmVuIGFydGlzdGEgeSBhbGJ1bSwKICAgIGF1bnF1
:::ZSBGRm1wZWdNZXRhZGF0YSBkZSB5dC1kbHAgbm8gbG9zIGhheWEgZXNjcml0by4g
:::Q2FkYSBmb3JtYXRvCiAgICBjb24gU1UgZm9ybWEgZXN0YW5kYXI6CiAgICAgIMK3
:::IE1QMzogSUQzdjIuNCBjb24gdGV4dG9zIFVURi0xNiAoZW5jb2Rpbmc9MSkgeSBB
:::UElDKG1pbWUKICAgICAgICAnaW1hZ2UvanBnJywgdGlwbyAzLCBkZXNjICdhdHRh
:::Y2hlZCBwaWN0dXJlJyksIGNhbGNhZG8gZGVsCiAgICAgICAgTVAzIGRlIHJlZmVy
:::ZW5jaWEgcXVlIGVsIHJlcHJvZHVjdG9yIGRlbCB1c3VhcmlvIG11ZXN0cmEKICAg
:::ICAgICBiaWVuLiBFbCBwYXNlIGFudGlndW8gdXNhYmEgZW5jb2Rpbmc9MyAoVVRG
:::LTgpIGRlbnRybyBkZSB1bgogICAgICAgIHRhZyB2Mi4zOiBmdWVyYSBkZSBlc3Bl
:::Y2lmaWNhY2lvbiwgeSBsb3MgcmVwcm9kdWN0b3JlcwogICAgICAgIGJhcmF0b3Mg
:::ZGVzY2FydGFiYW4gbGEgZXRpcXVldGEgRU5URVJBIChuaSBhcnRpc3RhLCBuaQog
:::ICAgICAgIGFsYnVtLCBuaSBwb3J0YWRhKS4KICAgICAgwrcgTTRBOiBhdG9tb3Mg
:::TVA0IGVzdGFuZGFyICjCqW5hbS/CqUFSVC9hQVJUL8KpYWxiL8KpZGF5L8KpY210
:::KSB5CiAgICAgICAgY292ciBlbiBKUEVHLCBjb21vIGlUdW5lczsgYWRlbWFzICh2
:::Mi44KSBlbCBhdG9tbyBtb292IHF1ZWRhCiAgICAgICAgQUwgUFJJTkNJUElPIGRl
:::bCBhcmNoaXZvIChmYXN0c3RhcnQpOiBmZm1wZWcgbG8gZXNjcmliZSBhbAogICAg
:::ICAgIGZpbmFsIHkgbG9zIHJlcHJvZHVjdG9yZXMgYmFyYXRvcyBzb2xvIGVzY2Fu
:::ZWFuIGxhIGNhYmVjZXJhLAogICAgICAgIHBvciBlc28gbW9zdHJhYmFuICd1bmtu
:::b3duJyBhdW5xdWUgbGFzIGV0aXF1ZXRhcyBlc3R1dmllcmFuLgogICAgICAgIFkg
:::ZGVzZGUgbGEgdjIuMTYgVEFNQklFTiBlbCBtaXNtbyB0YWcgSUQzdjIuNCBxdWUg
:::bGxldmFuIGxvcwogICAgICAgIE1QMyAodGV4dG9zIFVURi0xNiBjb24gQk9NICsg
:::QVBJQyBKUEVHKSBkZW50cm8gZGUgdW5hIGNhamEKICAgICAgICAnZnJlZScgZGVs
:::YW50ZSBkZSB0b2RvIChmcmVlIC0+IGZ0eXAgLT4gbW9vdiAtPiBtZGF0KSwgY29u
:::IGxvcwogICAgICAgIG9mZnNldHMgc3Rjby9jbzY0IHJlYWp1c3RhZG9zOiBlbCBT
:::aGVuanUgaWdub3JhIGxvcyBhdG9tb3MgTVA0CiAgICAgICAgcGVybyBsZWUgZWwg
:::SUQzIGNvbW8gZW4gbG9zIE1QMyBxdWUgc2kgbXVlc3RyYS4gTGEgY2FqYSBzZQog
:::ICAgICAgIHZhbGlkYSAobXV0YWdlbiArIGRlbXV4IGRlIEZGbXBlZykgYW50ZXMg
:::ZGUgcmVlbXBsYXphcjsgc2kKICAgICAgICBhbGdvIGZhbGxhIGVsIGFyY2hpdm8g
:::cXVlZGEgc29sbyBjb24gbG9zIGF0b21vcyBpbHN0LgogICAgICDCtyBXQVY6IElE
:::MyBkZW50cm8gZGVsIFJJRkYgKG11dGFnZW4ud2F2ZSksIGlndWFsIHF1ZSBlbCBN
:::UDMsCiAgICAgICAgbWFzIEFQSUMgY29uIGxhIGNhcmF0dWxhIChudWV2byBlbiB2
:::Mi43KS4KICAgICAgwrcgRkxBQzogVm9yYmlzIGNvbW1lbnRzICsgUGljdHVyZSBl
:::biBKUEVHLgogICAgICDCtyBXTUE6IEFTRiBUaXRsZS9BdXRob3IvV00vQWxidW1U
:::aXRsZS9XTS9BdXRob3JVUkwgKyBXTS9QaWN0dXJlLgogICAgICDCtyBsYSBjYXJh
:::dHVsYSBTSUVNUFJFIGFjYWJhIGVuIEpQRUcgeSBzZSBlc2NyaWJlIEFRVUkgY29u
:::CiAgICAgICAgbXV0YWdlbjogZGVzZGUgdjIuNyBFbWJlZFRodW1ibmFpbCB5YSBu
:::byB0b2NhIGxhIGNhcmF0dWxhCiAgICAgICAgKHN1IG1ldG9kbyBjYW1iaWEgZW50
:::cmUgdmVyc2lvbmVzIGRlIHl0LWRscCB5IGFsZ3VuYQogICAgICAgIGNvbnZlcnNp
:::b24gc3V5YSBkZWphYmEgUE5HL1dlYlAgcXVlIGxvcyByZXByb2R1Y3RvcmVzCiAg
:::ICAgICAgYmFyYXRvcyBubyBsZWVuKTsKICAgICAgwrcgZWwgY29tZW50YXJpbyBn
:::dWFyZGEgbGEgVVJMIGRlbCB2aWRlbyAoY29tbyBlbCBzY3JpcHQgYW50aWd1byku
:::CiAgICBgY2FyYXR1bGFgIHNvbiBsb3MgYnl0ZXMgZGUgbGEgbWluaWF0dXJhIGRl
:::c2NhcmdhZGEgKG9wY2lvbmFsKS4iIiIKICAgIHRyeToKICAgICAgICBwID0gUGF0
:::aChhcmNoaXZvKQogICAgICAgIGlmIG5vdCBwLmV4aXN0cygpOgogICAgICAgICAg
:::ICByZXR1cm4KICAgICAgICBhcnRpc3RhID0gX2FydGlzdGFfbGltcGlvKGluZm8p
:::CiAgICAgICAgYWxidW0gPSBfYWxidW1fZGUoaW5mbykKICAgICAgICB0aXR1bG8g
:::PSBzdHIoaW5mby5nZXQoJ3RyYWNrJykgb3IgaW5mby5nZXQoJ3RpdGxlJykgb3Ig
:::JycpLnN0cmlwKCkKICAgICAgICBmZWNoYSA9IHN0cihpbmZvLmdldCgncmVsZWFz
:::ZV95ZWFyJykgb3IgJycpCiAgICAgICAgaWYgbm90IGZlY2hhOgogICAgICAgICAg
:::ICBmZWNoYSA9IHN0cihpbmZvLmdldCgndXBsb2FkX2RhdGUnKSBvciAnJykKICAg
:::ICAgICAgICAgaWYgbGVuKGZlY2hhKSA9PSA4IGFuZCBmZWNoYS5pc2RpZ2l0KCk6
:::CiAgICAgICAgICAgICAgICBmZWNoYSA9IGZlY2hhWzo0XQogICAgICAgIHVybCA9
:::IHN0cihpbmZvLmdldCgnd2VicGFnZV91cmwnKSBvciAnJykuc3RyaXAoKQogICAg
:::ICAgIGlmIGNhcmF0dWxhIGFuZCBub3QgX2VzX2pwZyhjYXJhdHVsYSk6CiAgICAg
:::ICAgICAgIGNhcmF0dWxhID0gX2FfanBnKGNhcmF0dWxhKQogICAgICAgIGV4dCA9
:::IHAuc3VmZml4Lmxvd2VyKCkKICAgICAgICBpZiBleHQgPT0gJy5tNGEnOgogICAg
:::ICAgICAgICAjIHYyLjE2OiBzaSBlbCBhcmNoaXZvIHlhIGxsZXZhIGxhIGNhamEg
:::ZnJlZShJRDMpIGRlIHVuYQogICAgICAgICAgICAjIGV0aXF1ZXRhZGEgYW50ZXJp
:::b3IsIHNlIHF1aXRhIHByaW1lcm8gKHJlc3RhdXJhbmRvIG9mZnNldHMpCiAgICAg
:::ICAgICAgICMgcGFyYSBubyBhY3VtdWxhciBjYWphcyBhbCByZWV0aXF1ZXRhci4K
:::ICAgICAgICAgICAgX3F1aXRhcl9mcmVlX2lkMyhwKQogICAgICAgICAgICAjIHYy
:::Ljg6IEFOVEVTIGRlIGV0aXF1ZXRhciwgbW9vdiAodGl0dWxvL2FydGlzdGEvYWxi
:::dW0vY292cikKICAgICAgICAgICAgIyBhbCBwcmluY2lwaW8gZGVsIGFyY2hpdm87
:::IG11dGFnZW4gY29uc2VydmEgZXNlIG9yZGVuLgogICAgICAgICAgICBpZiBfbW9v
:::dl9hbF9wcmluY2lwaW8ocCkgYW5kIGxvZzoKICAgICAgICAgICAgICAgIGxvZygn
:::TTRBIHJlb3JkZW5hZG86IGV0aXF1ZXRhcyBhbCBpbmljaW8gKGZhc3RzdGFydCwg
:::JwogICAgICAgICAgICAgICAgICAgICdjb21vIGlUdW5lcyknLCAnZ3JpcycpCiAg
:::ICAgICAgICAgIGZyb20gbXV0YWdlbi5tcDQgaW1wb3J0IE1QNCwgTVA0Q292ZXIK
:::ICAgICAgICAgICAgbSA9IE1QNChzdHIocCkpCiAgICAgICAgICAgIGlmIHRpdHVs
:::bzoKICAgICAgICAgICAgICAgIG1bJ1x4YTluYW0nXSA9IFt0aXR1bG9dCiAgICAg
:::ICAgICAgIGlmIGFydGlzdGE6CiAgICAgICAgICAgICAgICBtWydceGE5QVJUJ10g
:::PSBbYXJ0aXN0YV0KICAgICAgICAgICAgICAgIG1bJ2FBUlQnXSA9IFthcnRpc3Rh
:::XQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAgIG1bJ1x4YTlh
:::bGInXSA9IFthbGJ1bV0KICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAg
:::ICAgICBtWydceGE5ZGF5J10gPSBbZmVjaGFdCiAgICAgICAgICAgIGlmIHVybDoK
:::ICAgICAgICAgICAgICAgIG1bJ1x4YTljbXQnXSA9IFt1cmxdCiAgICAgICAgICAg
:::ICMgLS0gY2FyYXR1bGE6IGRlc2RlIHYyLjcgbGEgZXNjcmliZSBTSUVNUFJFIGVz
:::dGUgcGFzZSBjb24KICAgICAgICAgICAgIyAgICBtdXRhZ2VuIChFbWJlZFRodW1i
:::bmFpbCB5YSBubyBwYXJ0aWNpcGEpLiBBdG9tbwogICAgICAgICAgICAjICAgIGVz
:::dGFuZGFyICdjb3ZyJyAoc2luIGVsIHByZWZpam8gKGMpKTsgZW4gbXV0YWdlbgog
:::ICAgICAgICAgICAjICAgIG1vZGVybm8gZXNjcmliaXIgJ1x4YTljb3ZyJyBsYW56
:::YSBUeXBlRXJyb3IuCiAgICAgICAgICAgIHZpZWphcyA9IG0uZ2V0KCdjb3ZyJykg
:::b3IgbS5nZXQoJ1x4YTljb3ZyJykgb3IgW10KICAgICAgICAgICAgcG9ydGFkYV9m
:::aW5hbCA9IE5vbmUKICAgICAgICAgICAgaWYgbm90IHZpZWphczoKICAgICAgICAg
:::ICAgICAgIGlmIGNhcmF0dWxhOgogICAgICAgICAgICAgICAgICAgIG1bJ2NvdnIn
:::XSA9IFtNUDRDb3ZlcihjYXJhdHVsYSwgTVA0Q292ZXIuRk9STUFUX0pQRUcpXQog
:::ICAgICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwgPSBjYXJhdHVsYQogICAg
:::ICAgICAgICBlbGlmIGFsbChjLmltYWdlZm9ybWF0ICE9IE1QNENvdmVyLkZPUk1B
:::VF9KUEVHCiAgICAgICAgICAgICAgICAgICAgIGZvciBjIGluIHZpZWphcyk6CiAg
:::ICAgICAgICAgICAgICBudWV2YSA9IF9hX2pwZyhieXRlcyh2aWVqYXNbMF0pKSBv
:::ciBjYXJhdHVsYQogICAgICAgICAgICAgICAgaWYgbnVldmE6CiAgICAgICAgICAg
:::ICAgICAgICAgbVsnY292ciddID0gW01QNENvdmVyKG51ZXZhLCBNUDRDb3Zlci5G
:::T1JNQVRfSlBFRyldCiAgICAgICAgICAgICAgICAgICAgbS5wb3AoJ1x4YTljb3Zy
:::JywgTm9uZSkKICAgICAgICAgICAgICAgICAgICBwb3J0YWRhX2ZpbmFsID0gbnVl
:::dmEKICAgICAgICAgICAgZWxpZiBtLmdldCgnXHhhOWNvdnInKToKICAgICAgICAg
:::ICAgICAgIG1bJ2NvdnInXSA9IHZpZWphcwogICAgICAgICAgICAgICAgbS5wb3Ao
:::J1x4YTljb3ZyJywgTm9uZSkKICAgICAgICAgICAgICAgIHBvcnRhZGFfZmluYWwg
:::PSBieXRlcyh2aWVqYXNbMF0pCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICBwb3J0YWRhX2ZpbmFsID0gYnl0ZXModmllamFzWzBdKQogICAgICAgICAg
:::ICBtLnNhdmUoKQogICAgICAgICAgICAjIC0tIHYyLjE2OiBlbCBTaGVuanUgaWdu
:::b3JhIGxvcyBhdG9tb3MgaWxzdCBkZWwgTTRBIChwcm9iYWRvCiAgICAgICAgICAg
:::ICMgICAgZW4gdjIuNyBjb24gaWxzdCBjb3JyZWN0b3MgeSBlbiB2Mi44IGNvbiBm
:::YXN0c3RhcnQpIHBlcm8KICAgICAgICAgICAgIyAgICBsZWUgZWwgSUQzIGRlIGxv
:::cyBNUDMuIFNlIGd1YXJkYW4gbG9zIGRhdG9zIEVYQUNUTyBpZ3VhbAogICAgICAg
:::ICAgICAjICAgIHF1ZSBlbiBlbCBNUDM6IGVsIG1pc21vIHRhZyBJRDN2Mi40IChV
:::VEYtMTYgY29uIEJPTSArCiAgICAgICAgICAgICMgICAgQVBJQyBKUEVHKSBkZW50
:::cm8gZGUgdW5hIGNhamEgJ2ZyZWUnIGRlbGFudGUgZGVsIGFyY2hpdm8KICAgICAg
:::ICAgICAgIyAgICAoZnJlZSAtPiBmdHlwIC0+IG1vb3YgLT4gbWRhdCksIGNvbiBs
:::b3Mgb2Zmc2V0cwogICAgICAgICAgICAjICAgIHN0Y28vY282NCByZWFqdXN0YWRv
:::cy4gVW4gSUQzIGNydWRvIGFudGVzIGRlIGZ0eXAgZGFiYQogICAgICAgICAgICAj
:::ICAgICJlcnJvciIgZW4gZWwgZmlybXdhcmU7IGxhIGNhamEgJ2ZyZWUnIGVzIDEw
:::MCUgbGVnYWwgeQogICAgICAgICAgICAjICAgIGN1YWxxdWllciBwYXJzZXIgbGEg
:::c2FsdGEuIFNpIGxhIHZhbGlkYWNpb24gZmFsbGEsIGVsCiAgICAgICAgICAgICMg
:::ICAgYXJjaGl2byBxdWVkYSBzb2xvIGNvbiBsb3MgYXRvbW9zIGlsc3Q6IG51bmNh
:::IHNlIHJvbXBlLgogICAgICAgICAgICBkdXIgPSBpbmZvLmdldCgnZHVyYXRpb24n
:::KQogICAgICAgICAgICBibG9xdWUgPSBfaWQzX2J5dGVzX2NvbW9fbXAzKHRpdHVs
:::bywgYXJ0aXN0YSwgYWxidW0sIGZlY2hhLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGR1ciwgdXJsLCBwb3J0YWRhX2ZpbmFsKQogICAg
:::ICAgICAgICBpZiBibG9xdWUgYW5kIF9hbnRlcG9uZXJfaWQzX200YShwLCBibG9x
:::dWUpIGFuZCBsb2c6CiAgICAgICAgICAgICAgICBsb2coJ0V0aXF1ZXRhcyBJRDMg
:::KGxhcyBtaXNtYXMgZGVsIE1QMykgYcOxYWRpZGFzIGFsICcKICAgICAgICAgICAg
:::ICAgICAgICAnaW5pY2lvIGRlbCBNNEEnLCAnZ3JpcycpCiAgICAgICAgZWxpZiBl
:::eHQgPT0gJy5tcDMnOgogICAgICAgICAgICAjIEZvcm1hdG8gRVhBQ1RPIGRlbCBN
:::UDMgZGUgcmVmZXJlbmNpYSAoU25hcHR1YmUsIGVzY3JpdG8gcG9yCiAgICAgICAg
:::ICAgICMgRkZtcGVnL0xhdmYpIHF1ZSBlbCByZXByb2R1Y3RvciBkZWwgdXN1YXJp
:::byBTSSBtdWVzdHJhOgogICAgICAgICAgICAjICAgSUQzdjIuNC4wICsgVElUMi9U
:::UEUxL1RBTEIvQVBJQyBlbiBlbmNvZGluZz0xIChVVEYtMTYgY29uCiAgICAgICAg
:::ICAgICMgICBCT00pICsgQVBJQyhtaW1lICdpbWFnZS9qcGcnLCB0aXBvIDMgPSBD
:::T1ZFUl9GUk9OVCwgZGVzYwogICAgICAgICAgICAjICAgJ2F0dGFjaGVkIHBpY3R1
:::cmUnLCBKUEVHIHJlYWwpLiBFbCBwYXNlIGFudGVyaW9yIGVzY3JpYmlhCiAgICAg
:::ICAgICAgICMgICBlbmNvZGluZz0zIChVVEYtOCkgZGVudHJvIGRlIHVuIHRhZyB2
:::Mi4zOiBmdWVyYSBkZQogICAgICAgICAgICAjICAgZXNwZWNpZmljYWNpb24sIHkg
:::bG9zIHJlcHJvZHVjdG9yZXMgYmFyYXRvcyBkZXNjYXJ0YWJhbgogICAgICAgICAg
:::ICAjICAgbGEgZXRpcXVldGEgZW50ZXJhIChuaSBhcnRpc3RhLCBuaSBhbGJ1bSwg
:::bmkgcG9ydGFkYSkuCiAgICAgICAgICAgIGZyb20gbXV0YWdlbi5pZDMgaW1wb3J0
:::IChBUElDLCBDT01NLCBJRDMsIFRBTEIsIFREUkMsIFRJVDIsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBUTEVOLCBUUEUxLCBUUEUyKQogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB0YWdzID0gSUQzKHN0cihwKSkK
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHRh
:::Z3MgPSBJRDMoKQogICAgICAgICAgICBpZiB0aXR1bG86CiAgICAgICAgICAgICAg
:::ICB0YWdzLnNldGFsbCgnVElUMicsIFtUSVQyKGVuY29kaW5nPTEsIHRleHQ9W3Rp
:::dHVsb10pXSkKICAgICAgICAgICAgaWYgYXJ0aXN0YToKICAgICAgICAgICAgICAg
:::IHRhZ3Muc2V0YWxsKCdUUEUxJywgW1RQRTEoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0
:::aXN0YV0pXSkKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdUUEUyJywgW1RQ
:::RTIoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgaWYg
:::YWxidW06CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVEFMQicsIFtUQUxC
:::KGVuY29kaW5nPTEsIHRleHQ9W2FsYnVtXSldKQogICAgICAgICAgICBpZiBmZWNo
:::YToKICAgICAgICAgICAgICAgIHRhZ3Muc2V0YWxsKCdURFJDJywgW1REUkMoZW5j
:::b2Rpbmc9MSwgdGV4dD1bZmVjaGFdKV0pCiAgICAgICAgICAgIGR1ciA9IGluZm8u
:::Z2V0KCdkdXJhdGlvbicpCiAgICAgICAgICAgIGlmIGR1cjoKICAgICAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgnVExFTics
:::IFtUTEVOKGVuY29kaW5nPTAsIHRleHQ9WwogICAgICAgICAgICAgICAgICAgICAg
:::ICBzdHIoaW50KGZsb2F0KGR1cikgKiAxMDAwKSldKV0pCiAgICAgICAgICAgICAg
:::ICBleGNlcHQgKFR5cGVFcnJvciwgVmFsdWVFcnJvcik6CiAgICAgICAgICAgICAg
:::ICAgICAgcGFzcwogICAgICAgICAgICBpZiB1cmw6CiAgICAgICAgICAgICAgICB0
:::YWdzLnNldGFsbCgnQ09NTScsIFtDT01NKGVuY29kaW5nPTEsIGxhbmc9J2VuZycs
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRlc2M9
:::JycsIHRleHQ9W3VybF0pXSkKICAgICAgICAgICAgIyBQb3J0YWRhOiBtaXNtYXMg
:::Y29uc3RhbnRlcyBkZWwgYXJjaGl2byBkZSByZWZlcmVuY2lhLgogICAgICAgICAg
:::ICAjIEJ5dGVzOiBgY2FyYXR1bGFgIG8sIHNpIEVtYmVkVGh1bWJuYWlsIHlhIGlu
:::Y3J1c3RvIGFsZ28sCiAgICAgICAgICAgICMgbG9zIGRhdG9zIGRlbCBBUElDIGV4
:::aXN0ZW50ZTsgc2llbXByZSBhY2FiYW1vcyBlbiBKUEVHLgogICAgICAgICAgICBk
:::YXRvcyA9IGNhcmF0dWxhCiAgICAgICAgICAgIGlmIG5vdCBkYXRvczoKICAgICAg
:::ICAgICAgICAgIGFwaWNzID0gdGFncy5nZXRhbGwoJ0FQSUMnKQogICAgICAgICAg
:::ICAgICAgaWYgYXBpY3M6CiAgICAgICAgICAgICAgICAgICAgZGF0b3MgPSBhcGlj
:::c1swXS5kYXRhCiAgICAgICAgICAgIGlmIGRhdG9zIGFuZCBub3QgX2VzX2pwZyhk
:::YXRvcyk6CiAgICAgICAgICAgICAgICBkYXRvcyA9IF9hX2pwZyhkYXRvcykKICAg
:::ICAgICAgICAgaWYgZGF0b3M6CiAgICAgICAgICAgICAgICB0YWdzLnNldGFsbCgn
:::QVBJQycsIFtBUElDKGVuY29kaW5nPTEsIG1pbWU9J2ltYWdlL2pwZycsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHR5cGU9MywgZGVz
:::Yz0nYXR0YWNoZWQgcGljdHVyZScsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGRhdGE9ZGF0b3MpXSkKICAgICAgICAgICAgIyB2Mi40
:::ICsgVVRGLTE2OiBsYSBtaXNtYSBjb21iaW5hY2lvbiBkZWwgYXJjaGl2byBkZQog
:::ICAgICAgICAgICAjIHJlZmVyZW5jaWEgKElEM3YyLjQuMCBlc2NyaXRvIHBvciBM
:::YXZmNjAuMy4xMDApLgogICAgICAgICAgICB0YWdzLnNhdmUoc3RyKHApLCB2Ml92
:::ZXJzaW9uPTQpCiAgICAgICAgZWxpZiBleHQgPT0gJy53YXYnOgogICAgICAgICAg
:::ICBmcm9tIG11dGFnZW4uaWQzIGltcG9ydCAoQVBJQywgQ09NTSwgVERSQywgVElU
:::MiwgVExFTiwgVFBFMSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIFRQRTIsIFRBTEIpCiAgICAgICAgICAgIGZyb20gbXV0YWdlbi53YXZlIGlt
:::cG9ydCBXQVZFCiAgICAgICAgICAgIHcgPSBXQVZFKHN0cihwKSkKICAgICAgICAg
:::ICAgaWYgdy50YWdzIGlzIE5vbmU6CiAgICAgICAgICAgICAgICB3LmFkZF90YWdz
:::KCkKICAgICAgICAgICAgIyBlbmNvZGluZz0xIChVVEYtMTYpLCBtaXNtYSByZWds
:::YSBxdWUgZW4gTVAzOiBsb3MKICAgICAgICAgICAgIyByZXByb2R1Y3RvcmVzIGJh
:::cmF0b3Mgbm8gcGFyc2VhbiBmcmFtZXMgVVRGLTguCiAgICAgICAgICAgIGlmIHRp
:::dHVsbzoKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ1RJVDInLCBbVElU
:::MihlbmNvZGluZz0xLCB0ZXh0PVt0aXR1bG9dKV0pCiAgICAgICAgICAgIGlmIGFy
:::dGlzdGE6CiAgICAgICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdUUEUxJywgW1RQ
:::RTEoZW5jb2Rpbmc9MSwgdGV4dD1bYXJ0aXN0YV0pXSkKICAgICAgICAgICAgICAg
:::IHcudGFncy5zZXRhbGwoJ1RQRTInLCBbVFBFMihlbmNvZGluZz0xLCB0ZXh0PVth
:::cnRpc3RhXSldKQogICAgICAgICAgICBpZiBhbGJ1bToKICAgICAgICAgICAgICAg
:::IHcudGFncy5zZXRhbGwoJ1RBTEInLCBbVEFMQihlbmNvZGluZz0xLCB0ZXh0PVth
:::bGJ1bV0pXSkKICAgICAgICAgICAgaWYgZmVjaGE6CiAgICAgICAgICAgICAgICB3
:::LnRhZ3Muc2V0YWxsKCdURFJDJywgW1REUkMoZW5jb2Rpbmc9MSwgdGV4dD1bZmVj
:::aGFdKV0pCiAgICAgICAgICAgIGR1ciA9IGluZm8uZ2V0KCdkdXJhdGlvbicpCiAg
:::ICAgICAgICAgIGlmIGR1cjoKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgICAgICB3LnRhZ3Muc2V0YWxsKCdUTEVOJywgW1RMRU4oZW5jb2Rpbmc9
:::MCwgdGV4dD1bCiAgICAgICAgICAgICAgICAgICAgICAgIHN0cihpbnQoZmxvYXQo
:::ZHVyKSAqIDEwMDApKV0pXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCAoVHlwZUVy
:::cm9yLCBWYWx1ZUVycm9yKToKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAg
:::ICAgICAgIGlmIHVybDoKICAgICAgICAgICAgICAgIHcudGFncy5zZXRhbGwoJ0NP
:::TU0nLCBbQ09NTShlbmNvZGluZz0xLCBsYW5nPSdlbmcnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRlc2M9JycsIHRleHQ9W3Vy
:::bF0pXSkKICAgICAgICAgICAgIyB2Mi43OiBjYXJhdHVsYSBlbiBlbCBJRDMgZGVs
:::IFdBViAobWlzbWFzIGNvbnN0YW50ZXMgcXVlCiAgICAgICAgICAgICMgZWwgTVAz
:::IGRlIHJlZmVyZW5jaWEpLCBwYXJhIGxvcyByZXByb2R1Y3RvcmVzIHF1ZSBsZWVu
:::CiAgICAgICAgICAgICMgZWwgY2h1bmsgJ2lkMyAnIGRlbnRybyBkZWwgUklGRi4K
:::ICAgICAgICAgICAgZGF0b3MgPSBjYXJhdHVsYQogICAgICAgICAgICBpZiBub3Qg
:::ZGF0b3M6CiAgICAgICAgICAgICAgICBhcGljcyA9IHcudGFncy5nZXRhbGwoJ0FQ
:::SUMnKQogICAgICAgICAgICAgICAgaWYgYXBpY3M6CiAgICAgICAgICAgICAgICAg
:::ICAgZGF0b3MgPSBhcGljc1swXS5kYXRhCiAgICAgICAgICAgIGlmIGRhdG9zIGFu
:::ZCBub3QgX2VzX2pwZyhkYXRvcyk6CiAgICAgICAgICAgICAgICBkYXRvcyA9IF9h
:::X2pwZyhkYXRvcykKICAgICAgICAgICAgaWYgZGF0b3M6CiAgICAgICAgICAgICAg
:::ICB3LnRhZ3Muc2V0YWxsKCdBUElDJywgW0FQSUMoZW5jb2Rpbmc9MSwgbWltZT0n
:::aW1hZ2UvanBnJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICB0eXBlPTMsIGRlc2M9J2F0dGFjaGVkIHBpY3R1cmUnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRhdGE9ZGF0b3Mp
:::XSkKICAgICAgICAgICAgdy5zYXZlKCkKICAgICAgICBlbGlmIGV4dCA9PSAnLmZs
:::YWMnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4uZmxhYyBpbXBvcnQgRkxBQywg
:::UGljdHVyZQogICAgICAgICAgICBmID0gRkxBQyhzdHIocCkpCiAgICAgICAgICAg
:::IGlmIHRpdHVsbzoKICAgICAgICAgICAgICAgIGZbJ3RpdGxlJ10gPSBbdGl0dWxv
:::XQogICAgICAgICAgICBpZiBhcnRpc3RhOgogICAgICAgICAgICAgICAgZlsnYXJ0
:::aXN0J10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgICAgIGZbJ2FsYnVtYXJ0aXN0
:::J10gPSBbYXJ0aXN0YV0KICAgICAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAg
:::ICAgICBmWydhbGJ1bSddID0gW2FsYnVtXQogICAgICAgICAgICBpZiBmZWNoYToK
:::ICAgICAgICAgICAgICAgIGZbJ2RhdGUnXSA9IFtmZWNoYV0KICAgICAgICAgICAg
:::aWYgdXJsOgogICAgICAgICAgICAgICAgZlsnY29tbWVudCddID0gW3VybF0KICAg
:::ICAgICAgICAgaWYgbm90IGYucGljdHVyZXM6CiAgICAgICAgICAgICAgICBpZiBj
:::YXJhdHVsYToKICAgICAgICAgICAgICAgICAgICBwaWMgPSBQaWN0dXJlKCkKICAg
:::ICAgICAgICAgICAgICAgICBwaWMubWltZSwgcGljLnR5cGUsIHBpYy5kZXNjID0g
:::J2ltYWdlL2pwZWcnLCAzLCAnQ292ZXInCiAgICAgICAgICAgICAgICAgICAgcGlj
:::LmRhdGEgPSBjYXJhdHVsYQogICAgICAgICAgICAgICAgICAgIGYuYWRkX3BpY3R1
:::cmUocGljKQogICAgICAgICAgICBlbGlmIGFsbChwaS5taW1lICE9ICdpbWFnZS9q
:::cGVnJyBmb3IgcGkgaW4gZi5waWN0dXJlcyk6CiAgICAgICAgICAgICAgICBudWV2
:::YSA9IF9hX2pwZyhmLnBpY3R1cmVzWzBdLmRhdGEpIG9yIGNhcmF0dWxhCiAgICAg
:::ICAgICAgICAgICBpZiBudWV2YToKICAgICAgICAgICAgICAgICAgICBmb3Igdmll
:::amEgaW4gbGlzdChmLnBpY3R1cmVzKToKICAgICAgICAgICAgICAgICAgICAgICAg
:::Zi5yZW1vdmVfcGljdHVyZSh2aWVqYSkKICAgICAgICAgICAgICAgICAgICBwaWMg
:::PSBQaWN0dXJlKCkKICAgICAgICAgICAgICAgICAgICBwaWMubWltZSwgcGljLnR5
:::cGUsIHBpYy5kZXNjID0gJ2ltYWdlL2pwZWcnLCAzLCAnQ292ZXInCiAgICAgICAg
:::ICAgICAgICAgICAgcGljLmRhdGEgPSBudWV2YQogICAgICAgICAgICAgICAgICAg
:::IGYuYWRkX3BpY3R1cmUocGljKQogICAgICAgICAgICBmLnNhdmUoKQogICAgICAg
:::IGVsaWYgZXh0ID09ICcud21hJzoKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmFz
:::ZiBpbXBvcnQgQVNGLCBBU0ZCeXRlQXJyYXlBdHRyaWJ1dGUKICAgICAgICAgICAg
:::YSA9IEFTRihzdHIocCkpCiAgICAgICAgICAgIGlmIHRpdHVsbzoKICAgICAgICAg
:::ICAgICAgIGFbJ1RpdGxlJ10gPSBbdGl0dWxvXQogICAgICAgICAgICBpZiBhcnRp
:::c3RhOgogICAgICAgICAgICAgICAgYVsnQXV0aG9yJ10gPSBbYXJ0aXN0YV0KICAg
:::ICAgICAgICAgICAgIGFbJ1dNL0FsYnVtQXJ0aXN0J10gPSBbYXJ0aXN0YV0KICAg
:::ICAgICAgICAgaWYgYWxidW06CiAgICAgICAgICAgICAgICBhWydXTS9BbGJ1bVRp
:::dGxlJ10gPSBbYWxidW1dCiAgICAgICAgICAgIGlmIGZlY2hhOgogICAgICAgICAg
:::ICAgICAgYVsnV00vWWVhciddID0gW2ZlY2hhXQogICAgICAgICAgICBpZiB1cmw6
:::CiAgICAgICAgICAgICAgICBhWydEZXNjcmlwdGlvbiddID0gW3VybF0KICAgICAg
:::ICAgICAgICAgIGFbJ1dNL0F1dGhvclVSTCddID0gW3VybF0KICAgICAgICAgICAg
:::aWYgY2FyYXR1bGE6CiAgICAgICAgICAgICAgICBhWydXTS9QaWN0dXJlJ10gPSBb
:::QVNGQnl0ZUFycmF5QXR0cmlidXRlKAogICAgICAgICAgICAgICAgICAgIF93bV9w
:::aWN0dXJlKGNhcmF0dWxhLCB0aXR1bG8gb3IgJ0NvdmVyJykpXQogICAgICAgICAg
:::ICBhLnNhdmUoKQogICAgICAgIGVsc2U6CiAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgIGlmIGxvZzoKICAgICAgICAgICAgZXh0cmEgPSAnIMK3IGNhcsOhdHVsYSBK
:::UEVHJyBpZiBjYXJhdHVsYSBlbHNlICcnCiAgICAgICAgICAgIGxvZygnRXRpcXVl
:::dGFzIGVzY3JpdGFzOiBhcnRpc3RhIMKrJXPCuyDCtyDDoWxidW0gwqslc8K7JXMn
:::CiAgICAgICAgICAgICAgICAlIChhcnRpc3RhIG9yICfigJQnLCBhbGJ1bSBvciAn
:::4oCUJywgZXh0cmEpLCAnZ3JpcycpCiAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6
:::CiAgICAgICAgIyBsYXMgZXRpcXVldGFzIG5vIHNvbiBjcml0aWNhczogbnVuY2Eg
:::ZGViZW4gcm9tcGVyIGxhIGRlc2NhcmdhCiAgICAgICAgaWYgbG9nOgogICAgICAg
:::ICAgICBsb2coJ05vIHNlIHB1ZGllcm9uIGVzY3JpYmlyIHRvZGFzIGxhcyBldGlx
:::dWV0YXM6ICVzJyAlIGUsCiAgICAgICAgICAgICAgICAnYXZpc28nKQoKCiMgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIG1l
:::dGFkYXRvcyB2aWVqb3MgKHYyLjMxKQojIEV4dGVuc2lvbmVzIHF1ZSBlbCBjb21w
:::bGV0YWRvciBkZSBtZXRhZGF0b3MgcmV2aXNhIGVuIGxhIGNhcnBldGEgZGUKIyBk
:::ZXNjYXJnYXMgKGxhcyBxdWUgcHJvZHVjZSBlbCBwcm9ncmFtYSBtYXMgbGFzIGNv
:::bXVuZXMgZGUgb3Ryb3MKIyBwcm9ncmFtYXM7IEFWSSBzZSBxdWVkYSBmdWVyYSBw
:::b3JxdWUgZXMgdmlkZW8sIG5vIGNhbmNpb24pLgpFWFRTX0VUSVFVRVRBQkxFUyA9
:::ICgnLm00YScsICcubXAzJywgJy5mbGFjJywgJy53YXYnLCAnLndtYScsCiAgICAg
:::ICAgICAgICAgICAgICAgICcub3B1cycsICcub2dnJykKCgpkZWYgX3RhZ3NfZGVf
:::YXJjaGl2byhhcmNoaXZvKToKICAgICIiIkxlZSBsYXMgZXRpcXVldGFzIFlBIGVz
:::Y3JpdGFzIGVuIHVuIGFyY2hpdm8gZGUgYXVkaW8gKG11dGFnZW4sCiAgICBlbCBt
:::aXNtbyBtb3RvciBxdWUgdXNhciBsYXMgZGVzY2FyZ2FzKS4gRGV2dWVsdmUgdW4g
:::ZGljdCBjb24KICAgICcnIGVuIGNhZGEgY2FtcG8gcXVlIG5vIHRyYWlnYTogdGl0
:::dWxvLCBhcnRpc3RhLCBhbGJ1bSwgdXJsLgogICAgU2lydmUgcGFyYSBzYWJlciBR
:::VUUgbGUgZmFsdGEgYSBjYWRhIGNhbmNpb24gYW50ZXMgZGUgZXRpcXVldGFybGEs
:::CiAgICBwYXJhIG5vIHBpc2FyIGxvIHF1ZSB5YSBlc3RhIGJpZW4uIiIiCiAgICBw
:::ID0gUGF0aChhcmNoaXZvKQogICAgZXh0ID0gcC5zdWZmaXgubG93ZXIoKQogICAg
:::b3V0ID0geyd0aXR1bG8nOiAnJywgJ2FydGlzdGEnOiAnJywgJ2FsYnVtJzogJycs
:::ICd1cmwnOiAnJ30KCiAgICBkZWYgX3Vubyh2KToKICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgIHJldHVybiBzdHIoKHYgb3IgWycnXSlbMF0gb3IgJycpLnN0cmlwKCkK
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICByZXR1cm4gJycK
:::CiAgICBkZWYgX2VzX3VybChzKToKICAgICAgICByZXR1cm4gYm9vbChzKSBhbmQg
:::cy5sb3dlcigpLnN0YXJ0c3dpdGgoJ2h0dHAnKQoKICAgIHRyeToKICAgICAgICBp
:::ZiBleHQgPT0gJy5tNGEnOgogICAgICAgICAgICBmcm9tIG11dGFnZW4ubXA0IGlt
:::cG9ydCBNUDQKICAgICAgICAgICAgdCA9IE1QNChzdHIocCkpLnRhZ3Mgb3Ige30K
:::ICAgICAgICAgICAgb3V0Wyd0aXR1bG8nXSA9IF91bm8odC5nZXQoJ1x4YTluYW0n
:::KSkKICAgICAgICAgICAgb3V0WydhcnRpc3RhJ10gPSBfdW5vKHQuZ2V0KCdceGE5
:::QVJUJykpCiAgICAgICAgICAgIG91dFsnYWxidW0nXSA9IF91bm8odC5nZXQoJ1x4
:::YTlhbGInKSkKICAgICAgICAgICAgdSA9IF91bm8odC5nZXQoJ1x4YTljbXQnKSkK
:::ICAgICAgICAgICAgaWYgX2VzX3VybCh1KToKICAgICAgICAgICAgICAgIG91dFsn
:::dXJsJ10gPSB1CiAgICAgICAgZWxpZiBleHQgaW4gKCcubXAzJywgJy53YXYnKToK
:::ICAgICAgICAgICAgaWYgZXh0ID09ICcubXAzJzoKICAgICAgICAgICAgICAgIGZy
:::b20gbXV0YWdlbi5pZDMgaW1wb3J0IElEMwogICAgICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgICAgIHQgPSBJRDMoc3RyKHApKQogICAgICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICB0ID0gTm9u
:::ZQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgZnJvbSBtdXRhZ2Vu
:::LndhdmUgaW1wb3J0IFdBVkUKICAgICAgICAgICAgICAgIHQgPSBXQVZFKHN0cihw
:::KSkudGFncwogICAgICAgICAgICBpZiB0IGlzIG5vdCBOb25lOgogICAgICAgICAg
:::ICAgICAgZm9yIGNsYXZlLCBtYXJjbyBpbiAoKCd0aXR1bG8nLCAnVElUMicpLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgKCdhcnRpc3RhJywg
:::J1RQRTEnKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICgn
:::YWxidW0nLCAnVEFMQicpKToKICAgICAgICAgICAgICAgICAgICBmciA9IHQuZ2V0
:::YWxsKG1hcmNvKQogICAgICAgICAgICAgICAgICAgIGlmIGZyOgogICAgICAgICAg
:::ICAgICAgICAgICAgICBvdXRbY2xhdmVdID0gX3VubyhmclswXS50ZXh0KQogICAg
:::ICAgICAgICAgICAgY3MgPSB0LmdldGFsbCgnQ09NTScpCiAgICAgICAgICAgICAg
:::ICBpZiBjczoKICAgICAgICAgICAgICAgICAgICB1ID0gX3Vubyhjc1swXS50ZXh0
:::KQogICAgICAgICAgICAgICAgICAgIGlmIF9lc191cmwodSk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIG91dFsndXJsJ10gPSB1CiAgICAgICAgZWxpZiBleHQgPT0g
:::Jy5mbGFjJzoKICAgICAgICAgICAgZnJvbSBtdXRhZ2VuLmZsYWMgaW1wb3J0IEZM
:::QUMKICAgICAgICAgICAgdCA9IEZMQUMoc3RyKHApKS50YWdzIG9yIHt9CiAgICAg
:::ICAgICAgIG91dFsndGl0dWxvJ10gPSBfdW5vKHQuZ2V0KCd0aXRsZScpKQogICAg
:::ICAgICAgICBvdXRbJ2FydGlzdGEnXSA9IF91bm8odC5nZXQoJ2FydGlzdCcpKQog
:::ICAgICAgICAgICBvdXRbJ2FsYnVtJ10gPSBfdW5vKHQuZ2V0KCdhbGJ1bScpKQog
:::ICAgICAgICAgICB1ID0gX3Vubyh0LmdldCgnY29tbWVudCcpKQogICAgICAgICAg
:::ICBpZiBfZXNfdXJsKHUpOgogICAgICAgICAgICAgICAgb3V0Wyd1cmwnXSA9IHUK
:::ICAgICAgICBlbGlmIGV4dCA9PSAnLndtYSc6CiAgICAgICAgICAgIGZyb20gbXV0
:::YWdlbi5hc2YgaW1wb3J0IEFTRgogICAgICAgICAgICB0ID0gQVNGKHN0cihwKSkK
:::ICAgICAgICAgICAgb3V0Wyd0aXR1bG8nXSA9IF91bm8odC5nZXQoJ1RpdGxlJykp
:::CiAgICAgICAgICAgIG91dFsnYXJ0aXN0YSddID0gX3Vubyh0LmdldCgnQXV0aG9y
:::JykpCiAgICAgICAgICAgIG91dFsnYWxidW0nXSA9IF91bm8odC5nZXQoJ1dNL0Fs
:::YnVtVGl0bGUnKSkKICAgICAgICAgICAgdSA9IF91bm8odC5nZXQoJ0Rlc2NyaXB0
:::aW9uJykpCiAgICAgICAgICAgIGlmIF9lc191cmwodSk6CiAgICAgICAgICAgICAg
:::ICBvdXRbJ3VybCddID0gdQogICAgICAgIGVsaWYgZXh0IGluICgnLm9wdXMnLCAn
:::Lm9nZycpOgogICAgICAgICAgICBmcm9tIG11dGFnZW4ub2dnb3B1cyBpbXBvcnQg
:::T2dnT3B1cwogICAgICAgICAgICBmcm9tIG11dGFnZW4ub2dndm9yYmlzIGltcG9y
:::dCBPZ2dWb3JiaXMKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgdCA9
:::IE9nZ09wdXMoc3RyKHApKS50YWdzCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgICAgICAgICB0ID0gT2dnVm9yYmlzKHN0cihwKSkudGFncwog
:::ICAgICAgICAgICB0ID0gdCBvciB7fQogICAgICAgICAgICBvdXRbJ3RpdHVsbydd
:::ID0gX3Vubyh0LmdldCgndGl0bGUnKSkKICAgICAgICAgICAgb3V0WydhcnRpc3Rh
:::J10gPSBfdW5vKHQuZ2V0KCdhcnRpc3QnKSkKICAgICAgICAgICAgb3V0WydhbGJ1
:::bSddID0gX3Vubyh0LmdldCgnYWxidW0nKSkKICAgICAgICAgICAgdSA9IF91bm8o
:::dC5nZXQoJ2NvbW1lbnQnKSkKICAgICAgICAgICAgaWYgX2VzX3VybCh1KToKICAg
:::ICAgICAgICAgICAgIG91dFsndXJsJ10gPSB1CiAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgIHBhc3MKICAgIHJldHVybiBvdXQKCgpkZWYgX2J1c2Nhcl91bmFf
:::ZW5feXRtKHEpOgogICAgIiIiTGEgTUlTTUEgYnVzcXVlZGEgZGUgbGEgdjIuMzAg
:::KGxhIEVYQUNUQSBkZSBsYSB2Mi4yNzogdmlhIHdlYiBkZQogICAgWW91VHViZSBN
:::dXNpYyBjb24gZWwgZmlsdHJvIG9maWNpYWwgZGUgQ0FOQ0lPTkVTLCByZXNwYWxk
:::byB5dHNlYXJjaAogICAgc2kgTXVzaWMgbm8gcmVzcG9uZGUpIHBlcm8gcGFyYSBV
:::TkEgY29uc3VsdGEgeSBkZXZvbHZpZW5kbyBzb2xvIGVsCiAgICBQUklNRVIgcmVz
:::dWx0YWRvLCBwYXJhIGVsIGNvbXBsZXRhZG9yIGRlIG1ldGFkYXRvcy4gRGV2dWVs
:::dmUgZWwKICAgIGRpY3QgdXJsL2lkL3RpdHVsby9jYW5hbC9kdXIgZGVsIHByaW1l
:::ciByZXN1bHRhZG8gbyBOb25lLiIiIgogICAgaWYgWVRfRExQIGlzIE5vbmU6CiAg
:::ICAgICAgcmV0dXJuIE5vbmUKICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dh
:::cm5pbmdzJzogVHJ1ZSwgJ2V4dHJhY3RfZmxhdCc6IFRydWUsCiAgICAgICAgICdz
:::b2NrZXRfdGltZW91dCc6IDMwLCAnbG9nZ2VyJzogUkVHSVNUUk8sICdza2lwX2Rv
:::d25sb2FkJzogVHJ1ZX0KICAgIF9hbnRpX2JvdChvKQogICAgaXRlbXMgPSBbXQog
:::ICAgdHJ5OgogICAgICAgIHVybF9tID0gKCdodHRwczovL211c2ljLnlvdXR1YmUu
:::Y29tL3NlYXJjaD9xPScKICAgICAgICAgICAgICAgICArIHF1b3RlX3BsdXMocSkg
:::KyAnJnNwPScgKyBTUF9DQU5DSU9ORVNfWVRNKQogICAgICAgIHdpdGggWVRfRExQ
:::LllvdXR1YmVETChvKSBhcyB5ZGw6CiAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0
:::cmFjdF9pbmZvKHVybF9tLCBkb3dubG9hZD1GYWxzZSkKICAgICAgICBpdGVtcyA9
:::IF9pdGVtc19kZV9idXNxdWVkYShpbmZvKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoK
:::ICAgICAgICBpdGVtcyA9IFtdCiAgICBpZiBub3QgaXRlbXM6CiAgICAgICAgdHJ5
:::OgogICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgog
:::ICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8oJ3l0c2VhcmNo
:::MTI6JyArIHEsIGRvd25sb2FkPUZhbHNlKQogICAgICAgICAgICBpdGVtcyA9IF9p
:::dGVtc19kZV9idXNxdWVkYShpbmZvKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgIGl0ZW1zID0gW10KICAgIGlmIGl0ZW1zOgogICAgICAgICMg
:::ZWwgY2FuYWwgZGUgbGEgYnVzcXVlZGEgcGxhbmEgZGUgTXVzaWMgdmllbmUgdmFj
:::aW86IHNlCiAgICAgICAgIyBjb21wbGV0YSBjb24gZWwgb2VtYmVkIHB1YmxpY28g
:::KGVsIG1pc21vIGRlbCBidXNjYWRvcikKICAgICAgICBpZiBub3QgaXRlbXNbMF1b
:::J2NhbmFsJ106CiAgICAgICAgICAgIF9jb21wbGV0YXJfY2FuYWxlcyhpdGVtc1s6
:::MV0pCiAgICAgICAgcmV0dXJuIGl0ZW1zWzBdCiAgICByZXR1cm4gTm9uZQoKCiMg
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLSBkZXNjYXJnYXMKZGVmIGRlc2Nhcmdhcl9hdWRpbyh1
:::cmwsIG5vbWJyZV9mbXQsIGNhbGlkYWQsIGRlc3Rpbm8sIGVtYmViZXIsIGNvbGEp
:::OgogICAgIiIiQUFDICgubTRhKSAvIE1QMyAvIEZMQUMgLyBXQVYgdsOtYSBwb3N0
:::cHJvY2VzYWRvcmVzIGRlIHl0LWRscC4KICAgIAogICAgdjIuMTc6IFNlbGVjY2nD
:::s24gZXN0cmljdGEgZGUgY2FsaWRhZC4gU2UgaW50ZW50YSBkZXNjYXJnYXIgY29u
:::IGVsIGJpdHJhdGUKICAgIGV4YWN0byBwZWRpZG8gKGJlc3RhdWRpb1thYnI+PVhd
:::KSwgY29uIGZhbGxiYWNrIHByb2dyZXNpdm8gc2kgbm8gZXN0w6EKICAgIGRpc3Bv
:::bmlibGUsIHkgdmVyaWZpY2FjacOzbiBmaW5hbCBjb24gZmZwcm9iZSBwYXJhIGdh
:::cmFudGl6YXIgbGEgY2FsaWRhZC4KICAgIAogICAgeXQtZGxwIFNPTE8gYmFqYSwg
:::Y29udmllcnRlIHkgZXNjcmliZSBsb3MgbWV0YWRhdG9zIGRlIHRleHRvCiAgICAo
:::RkZtcGVnTWV0YWRhdGEpLiBMYSBjYXLDoXR1bGEgTk8gbGEgaW5jcnVzdGEgRW1i
:::ZWRUaHVtYm5haWw6IGRlc2RlCiAgICB2Mi43IGxhIGVzY3JpYmUgYXBsaWNhcl90
:::YWdzIGNvbiBtdXRhZ2VuIChjb3ZyIGVuIG00YSwgQVBJQyBlbgogICAgbXAzL3dh
:::diwgUGljdHVyZSBlbiBmbGFjKSwgc2llbXByZSBlbiBKUEVHIHkgY29uIGxhIGVz
:::dHJ1Y3R1cmEKICAgIGV4YWN0YSBxdWUgbGVlbiBsb3MgcmVwcm9kdWN0b3Jlcy4g
:::QXPDrSBlbCByZXN1bHRhZG8gbm8gZGVwZW5kZSBkZQogICAgbG9zIG3DqXRvZG9z
:::IGludGVybm9zIGRlIEVtYmVkVGh1bWJuYWlsLCBxdWUgY2FtYmlhbiBlbnRyZQog
:::ICAgdmVyc2lvbmVzIGRlIHl0LWRscCAoYW50ZXMgY29udmVydMOtYSBsYSBwb3J0
:::YWRhIGEgUE5HLCB5IHN1CiAgICBtw6l0b2RvIGZmbXBlZyBhZGp1bnRhIGxhIGlt
:::YWdlbiBjb21vIHN0cmVhbSBkZSB2w61kZW8pLiIiIgogICAgZGVmIGxvZyhtLCB0
:::PSdpbmZvJyk6CiAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICBm
:::bXQgPSBGT1JNQVRPU1tub21icmVfZm10XQogICAgY2FycGV0YSA9IGRlc3Rpbm8g
:::ICAgICAgICAgIyB2Mi4zOiBzaW4gc3ViY2FycGV0YXMgcG9yIGZvcm1hdG8KICAg
:::IGNhcnBldGEubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAg
:::Y29kZWMgPSBmbXRbJ2V4dCddCiAgICBjb25fcG9ydGFkYSA9IGVtYmViZXIgYW5k
:::IG5vbWJyZV9mbXQgaW4gKCdBQUMnLCAnTVAzJywgJ0ZMQUMnLCAnV0FWJykKICAg
:::IGNvbl90YWdzID0gZW1iZWJlcgogICAgCiAgICAjIFBhcnNlYXIgY2FsaWRhZCAo
:::ZWo6ICIxMjhrIiAtPiAxMjgpCiAgICBjYWxpZGFkX2ticHMgPSBpbnQocmUuc3Vi
:::KHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkpIGlmIGNhbGlkYWQgYW5kIGNh
:::bGlkYWQgIT0gJzAnIGVsc2UgMAogICAgCiAgICAjIFBhcmEgZm9ybWF0b3Mgc2lu
:::IHDDqXJkaWRhLCB1c2FyIHNlbGVjdG9yIHNpbXBsZQogICAgaWYgbm9tYnJlX2Zt
:::dCBpbiAoJ0ZMQUMnLCAnV0FWJykgb3IgY2FsaWRhZF9rYnBzID09IDA6CiAgICAg
:::ICAgIyBTaW4gcMOpcmRpZGE6IHNlbGVjdG9yIHNpbXBsZSwgbm8gaGF5IHJlaW50
:::ZW50b3MgZGUgY2FsaWRhZAogICAgICAgIG1heF9pbnRlbnRvcyA9IDEKICAgIGVs
:::c2U6CiAgICAgICAgbWF4X2ludGVudG9zID0gMwogICAgCiAgICBwcHMgPSBbXQog
:::ICAgaWYgY29uX3BvcnRhZGE6CiAgICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdG
:::Rm1wZWdUaHVtYm5haWxzQ29udmVydG9yJywgJ2Zvcm1hdCc6ICdqcGcnLAogICAg
:::ICAgICAgICAgICAgICAgICd3aGVuJzogJ2JlZm9yZV9kbCd9KQogICAgcHBzLmFw
:::cGVuZCh7J2tleSc6ICdGRm1wZWdFeHRyYWN0QXVkaW8nLCAncHJlZmVycmVkY29k
:::ZWMnOiBjb2RlYywKICAgICAgICAgICAgICAgICdwcmVmZXJyZWRxdWFsaXR5Jzog
:::Y2FsaWRhZCBvciAnMCd9KQogICAgaWYgY29uX3RhZ3M6CiAgICAgICAgcHBzLmFw
:::cGVuZCh7J2tleSc6ICdGRm1wZWdNZXRhZGF0YScsICdhZGRfbWV0YWRhdGEnOiBU
:::cnVlfSkKICAgICMgdjIuNzogU0lOIEVtYmVkVGh1bWJuYWlsLiBMYSBtaW5pYXR1
:::cmEgKGRlamFkYSBlbiAuanBnIGp1bnRvIGFsCiAgICAjIGFyY2hpdm8gcG9yIHdy
:::aXRldGh1bWJuYWlsICsgQ29udmVydG9yKSBsYSBpbmNydXN0YSBhcGxpY2FyX3Rh
:::Z3MKICAgICMgY29uIG11dGFnZW46IGVzdHJ1Y3R1cmEgZ2FyYW50aXphZGEgZW4g
:::dG9kb3MgbG9zIGZvcm1hdG9zIHkgc2luCiAgICAjIGRlcGVuZGVyIGRlIGxvcyBt
:::w6l0b2RvcyBpbnRlcm5vcyBkZSB5dC1kbHAuCiAgICAKICAgICMgSW50ZW50YXIg
:::ZGVzY2FyZ2EgY29uIHNlbGVjY2nDs24gZXN0cmljdGEKICAgIGZvciBpbnRlbnRv
:::IGluIHJhbmdlKG1heF9pbnRlbnRvcyk6CiAgICAgICAgIyBTZWxlY3RvciBwcm9n
:::cmVzaXZvIHNlZ8O6biBlbCBpbnRlbnRvIChzb2xvIHBhcmEgZm9ybWF0b3MgY29u
:::IGJpdHJhdGUpCiAgICAgICAgaWYgbm9tYnJlX2ZtdCBpbiAoJ0ZMQUMnLCAnV0FW
:::Jykgb3IgY2FsaWRhZF9rYnBzID09IDA6CiAgICAgICAgICAgIHNlbGVjdG9yID0g
:::J2Jlc3RhdWRpby9iZXN0JwogICAgICAgIGVsc2U6CiAgICAgICAgICAgIHNlbGVj
:::dG9yID0gX3NlbGVjdG9yX2Zvcm1hdG9fZXN0cmljdG8obm9tYnJlX2ZtdCwgY2Fs
:::aWRhZF9rYnBzLCBlc193bWE9RmFsc2UsIGludGVudG89aW50ZW50bykKICAgICAg
:::ICAKICAgICAgICBvID0gb3B0c19iYXNlKGNhcnBldGEsIGNvbGEpCiAgICAgICAg
:::b1snZm9ybWF0J10gPSBzZWxlY3RvcgogICAgICAgIG9bJ3Bvc3Rwcm9jZXNzb3Jz
:::J10gPSBwcHMKICAgICAgICBvWyd3cml0ZXRodW1ibmFpbCddID0gY29uX3BvcnRh
:::ZGEKICAgICAgICAKICAgICAgICBpZiBpbnRlbnRvID4gMDoKICAgICAgICAgICAg
:::bG9nKGYn4oa7IFJlaW50ZW50YW5kbyBkZXNjYXJnYSAoaW50ZW50byB7aW50ZW50
:::byArIDF9L3ttYXhfaW50ZW50b3N9KS4uLicsICdhdmlzbycpCiAgICAgICAgdHJ5
:::OgogICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykgYXMgeWRsOgog
:::ICAgICAgICAgICAgICAgaW5mbyA9IHlkbC5leHRyYWN0X2luZm8odXJsLCBkb3du
:::bG9hZD1UcnVlKQogICAgICAgICAgICBhcmNoaXZvID0gYXJjaGl2b19maW5hbChp
:::bmZvLCBjYXJwZXRhLCBjb2RlYykKICAgICAgICAgICAgY2FyYXR1bGEgPSBfbWlu
:::aWF0dXJhX2J5dGVzKGNhcnBldGEsIGFyY2hpdm8pCiAgICAgICAgICAgIGlmIGFy
:::Y2hpdm8gYW5kIGNvbl9wb3J0YWRhOgogICAgICAgICAgICAgICAgbGltcGlhcl9t
:::aW5pYXR1cmFzKGNhcnBldGEsIGFyY2hpdm8pCiAgICAgICAgICAgIGlmIGFyY2hp
:::dm86CiAgICAgICAgICAgICAgICBhcGxpY2FyX3RhZ3MoaW5mbywgYXJjaGl2bywg
:::bG9nLCBjYXJhdHVsYSkKICAgICAgICAgICAgCiAgICAgICAgICAgICMgVmVyaWZp
:::Y2FyIGNhbGlkYWQgcmVhbCBzaSBlcyBmb3JtYXRvIGNvbiBiaXRyYXRlCiAgICAg
:::ICAgICAgIGlmIGFyY2hpdm8gYW5kIG5vbWJyZV9mbXQgaW4gKCdBQUMnLCAnTVAz
:::JykgYW5kIGNhbGlkYWRfa2JwcyA+IDA6CiAgICAgICAgICAgICAgICBvaywgYml0
:::cmF0ZV9yZWFsID0gX3ZlcmlmaWNhcl9jYWxpZGFkX2Rlc2NhcmdhZGEoYXJjaGl2
:::bywgY2FsaWRhZF9rYnBzLCBjb2xhKQogICAgICAgICAgICAgICAgaWYgb2s6CiAg
:::ICAgICAgICAgICAgICAgICAgbG9nKGYn4pyUIENhbGlkYWQgdmVyaWZpY2FkYTog
:::e2JpdHJhdGVfcmVhbH0ga2JwcyAocGVkaWRvOiB7Y2FsaWRhZF9rYnBzfWspJywg
:::J29rJykKICAgICAgICAgICAgICAgICAgICByZXR1cm4gaW5mbywgYXJjaGl2bwog
:::ICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBsb2coZifi
:::mqAgQ2FsaWRhZCBpbmZlcmlvcjoge2JpdHJhdGVfcmVhbH0ga2JwcyB2cyB7Y2Fs
:::aWRhZF9rYnBzfWsgcGVkaWRvcycsICdhdmlzbycpCiAgICAgICAgICAgICAgICAg
:::ICAgIyBFbGltaW5hciBhcmNoaXZvIGRlIGJhamEgY2FsaWRhZCBwYXJhIHJlaW50
:::ZW50YXIKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGlmIGFyY2hpdm8uZXhpc3RzKCk6CiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBhcmNoaXZvLnVubGluaygpCiAgICAgICAgICAgICAgICAgICAgZXhj
:::ZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAgcGFzcwogICAg
:::ICAgICAgICAgICAgICAgIGNvbnRpbnVlICAjIFJlaW50ZW50YXIgY29uIHNlbGVj
:::dG9yIG3DoXMgcGVybWlzaXZvCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4gaW5mbywgYXJjaGl2bwogICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b24gYXMgZToKICAgICAgICAgICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlKSkg
:::b3IgX2VzX3Jlc3RyaWNjaW9uX2VkYWQoc3RyKGUpKToKICAgICAgICAgICAgICAg
:::IHJhaXNlICAjIEVzdG9zIGVycm9yZXMgbG9zIG1hbmVqYSBsYSBlc2NhbGVyYSBz
:::dXBlcmlvcgogICAgICAgICAgICBpZiBpbnRlbnRvID09IG1heF9pbnRlbnRvcyAt
:::IDE6CiAgICAgICAgICAgICAgICByYWlzZQogICAgICAgICAgICBsb2coZidJbnRl
:::bnRvIHtpbnRlbnRvICsgMX0gZmFsbMOzOiB7c3RyKGUpWzoxMDBdfScsICdhdmlz
:::bycpCiAgICAKICAgICMgU2kgbGxlZ2Ftb3MgYXF1w60sIGZhbGzDsyB0cmFzIHRv
:::ZG9zIGxvcyBpbnRlbnRvcwogICAgcmFpc2UgUnVudGltZUVycm9yKGYnTm8gc2Ug
:::cHVkbyBjb25zZWd1aXIgbGEgY2FsaWRhZCB7Y2FsaWRhZF9rYnBzfWsgdHJhcyB7
:::bWF4X2ludGVudG9zfSBpbnRlbnRvcycpCgoKZGVmIGRlc2Nhcmdhcl93bWEodXJs
:::LCBjYWxpZGFkLCBkZXN0aW5vLCBlbWJlYmVyLCBjb2xhKToKICAgICIiIldNQSA5
:::Ni8xMjgga2JwczogeXQtZGxwIG5vIHNvcG9ydGEgd21hLCBhc8OtIHF1ZSBzZSBi
:::YWphIGEgV0FWIChjb24KICAgIGV0aXF1ZXRhcykgeSBsdWVnbyBGRm1wZWcgcmVj
:::b2RpZmljYSBhIHdtYXYyIGRlbnRybyBkZWwgLndtYSBmaW5hbC4KICAgIExhIGNh
:::csOhdHVsYSAoV00vUGljdHVyZSwgZW4gSlBFRykgeSBsYSBVUkwgKFdNL0F1dGhv
:::clVSTCkgc2UKICAgIGluY3J1c3RhbiBjb24gbXV0YWdlbiwgY29tbyBlbiBlbCBz
:::Y3JpcHQgYW50aWd1by4KICAgIAogICAgdjIuMTc6IFNlbGVjY2nDs24gZXN0cmlj
:::dGEgZGUgY2FsaWRhZCBlbiBsYSBkZXNjYXJnYSBpbmljaWFsIChXQVYpCiAgICB5
:::IHZlcmlmaWNhY2nDs24gZGVsIFdNQSBmaW5hbC4iIiIKICAgIGRlZiBsb2cobSwg
:::dD0naW5mbycpOgogICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAg
:::Y2FycGV0YSA9IGRlc3Rpbm8gICAgICAgICAgIyB2Mi4zOiBzaW4gc3ViY2FycGV0
:::YXMgcG9yIGZvcm1hdG8KICAgIHRtcCA9IGNhcnBldGEgLyAnX3RtcCcKICAgIHNo
:::dXRpbC5ybXRyZWUodG1wLCBpZ25vcmVfZXJyb3JzPVRydWUpCiAgICB0bXAubWtk
:::aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgCiAgICAjIFBhcnNl
:::YXIgY2FsaWRhZCAoZWo6ICIxMjhrIiAtPiAxMjgpCiAgICBjYWxpZGFkX2ticHMg
:::PSBpbnQocmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkpIGlmIGNh
:::bGlkYWQgZWxzZSAwCiAgICAKICAgIHBwcyA9IFt7J2tleSc6ICdGRm1wZWdFeHRy
:::YWN0QXVkaW8nLCAncHJlZmVycmVkY29kZWMnOiAnd2F2JywKICAgICAgICAgICAg
:::J3ByZWZlcnJlZHF1YWxpdHknOiAnMCd9XQogICAgaWYgZW1iZWJlcjoKICAgICAg
:::ICBwcHMuaW5zZXJ0KDAsIHsna2V5JzogJ0ZGbXBlZ1RodW1ibmFpbHNDb252ZXJ0
:::b3InLAogICAgICAgICAgICAgICAgICAgICAgICdmb3JtYXQnOiAnanBnJywgJ3do
:::ZW4nOiAnYmVmb3JlX2RsJ30pCiAgICAgICAgcHBzLmFwcGVuZCh7J2tleSc6ICdG
:::Rm1wZWdNZXRhZGF0YScsICdhZGRfbWV0YWRhdGEnOiBUcnVlfSkKICAgIAogICAg
:::IyBJbnRlbnRhciBkZXNjYXJnYSBjb24gc2VsZWNjacOzbiBlc3RyaWN0YSAobcOh
:::eCAzIGludGVudG9zKQogICAgbWF4X2ludGVudG9zID0gMyBpZiBjYWxpZGFkX2ti
:::cHMgPiAwIGVsc2UgMQogICAgaW5mbyA9IE5vbmUKICAgIHdhdiA9IE5vbmUKICAg
:::IGZvciBpbnRlbnRvIGluIHJhbmdlKG1heF9pbnRlbnRvcyk6CiAgICAgICAgIyBT
:::ZWxlY3RvciBwcm9ncmVzaXZvIHNlZ8O6biBlbCBpbnRlbnRvIChwYXJhIFdBViBp
:::bmljaWFsKQogICAgICAgIHNlbGVjdG9yID0gX3NlbGVjdG9yX2Zvcm1hdG9fZXN0
:::cmljdG8oJ1dNQScsIGNhbGlkYWRfa2JwcywgZXNfd21hPVRydWUsIGludGVudG89
:::aW50ZW50bykKICAgICAgICAKICAgICAgICBvID0gb3B0c19iYXNlKHRtcCwgY29s
:::YSkKICAgICAgICBvWydmb3JtYXQnXSA9IHNlbGVjdG9yCiAgICAgICAgb1sncG9z
:::dHByb2Nlc3NvcnMnXSA9IHBwcwogICAgICAgIG9bJ3dyaXRldGh1bWJuYWlsJ10g
:::PSBlbWJlYmVyCiAgICAgICAgCiAgICAgICAgaWYgaW50ZW50byA+IDA6CiAgICAg
:::ICAgICAgIGxvZyhmJ+KGuyBSZWludGVudGFuZG8gZGVzY2FyZ2EgV0FWIChpbnRl
:::bnRvIHtpbnRlbnRvICsgMX0ve21heF9pbnRlbnRvc30pLi4uJywgJ2F2aXNvJykK
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgIHdpdGggWVRfRExQLllvdXR1YmVETChv
:::KSBhcyB5ZGw6CiAgICAgICAgICAgICAgICBpbmZvID0geWRsLmV4dHJhY3RfaW5m
:::byh1cmwsIGRvd25sb2FkPVRydWUpCiAgICAgICAgICAgIHdhdiA9IGFyY2hpdm9f
:::ZmluYWwoaW5mbywgdG1wLCAnd2F2JykKICAgICAgICAgICAgaWYgd2F2OgogICAg
:::ICAgICAgICAgICAgYnJlYWsKICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6
:::CiAgICAgICAgICAgIGlmIF9lc19ibG9xdWVvX2JvdChzdHIoZSkpIG9yIF9lc19y
:::ZXN0cmljY2lvbl9lZGFkKHN0cihlKSk6CiAgICAgICAgICAgICAgICByYWlzZQog
:::ICAgICAgICAgICBpZiBpbnRlbnRvID09IG1heF9pbnRlbnRvcyAtIDE6CiAgICAg
:::ICAgICAgICAgICByYWlzZQogICAgICAgICAgICBsb2coZidJbnRlbnRvIHtpbnRl
:::bnRvICsgMX0gZmFsbMOzOiB7c3RyKGUpWzoxMDBdfScsICdhdmlzbycpCiAgICAK
:::ICAgIGlmIG5vdCB3YXY6CiAgICAgICAgcmFpc2UgUnVudGltZUVycm9yKCdObyBz
:::ZSBlbmNvbnRyw7MgZWwgV0FWIGludGVybWVkaW8uJykKICAgIAogICAgbWV0YSA9
:::IFtdCiAgICBpZiBlbWJlYmVyOgogICAgICAgIGFydGlzdGEgPSAoaW5mby5nZXQo
:::J2FydGlzdCcpIG9yIGluZm8uZ2V0KCd1cGxvYWRlcicpCiAgICAgICAgICAgICAg
:::ICAgICBvciBpbmZvLmdldCgnY2hhbm5lbCcpIG9yICcnKQogICAgICAgIGlmIGlu
:::Zm8uZ2V0KCd0aXRsZScpOgogICAgICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRh
:::JywgJ3RpdGxlPScgKyBzdHIoaW5mb1sndGl0bGUnXSldCiAgICAgICAgaWYgYXJ0
:::aXN0YToKICAgICAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICdhcnRpc3Q9
:::JyArIHN0cihhcnRpc3RhKV0KICAgIHdtYSA9IGNhcnBldGEgLyAobGltcGlhcl9u
:::b21icmUoaW5mby5nZXQoJ3RpdGxlJykgb3IgJ2F1ZGlvJykgKyAnLndtYScpCiAg
:::ICBjbWQgPSBbc3RyKEZGTVBFRyksICcteScsICctaScsIHN0cih3YXYpLCAnLXZu
:::JywKICAgICAgICAgICAnLWM6YScsICd3bWF2MicsICctYjphJywgZid7Y2FsaWRh
:::ZH1rJ10gKyBtZXRhICsgW3N0cih3bWEpXQogICAgb2sgPSBjb252ZXJ0aXJfZmZt
:::cGVnKAogICAgICAgIGNtZCwgZidDb252aXJ0aWVuZG8gYSBXTUEgKHdtYXYyIMK3
:::IHtjYWxpZGFkfSBrYnBzKScsIGNvbGEpCiAgICBpZiBub3Qgb2s6CiAgICAgICAg
:::cmFpc2UgUnVudGltZUVycm9yKCdGRm1wZWcgbm8gcHVkbyBjcmVhciBlbCBhcmNo
:::aXZvIFdNQS4nKQogICAgCiAgICAjIFZlcmlmaWNhciBjYWxpZGFkIGRlbCBXTUEg
:::ZmluYWwKICAgIGlmIGNhbGlkYWRfa2JwcyA+IDA6CiAgICAgICAgb2tfY2FsaWRh
:::ZCwgYml0cmF0ZV9yZWFsID0gX3ZlcmlmaWNhcl9jYWxpZGFkX2Rlc2NhcmdhZGEo
:::d21hLCBjYWxpZGFkX2ticHMsIGNvbGEpCiAgICAgICAgaWYgb2tfY2FsaWRhZDoK
:::ICAgICAgICAgICAgbG9nKGYn4pyUIENhbGlkYWQgV01BIHZlcmlmaWNhZGE6IHti
:::aXRyYXRlX3JlYWx9IGticHMgKHBlZGlkbzoge2NhbGlkYWRfa2Jwc31rKScsICdv
:::aycpCiAgICAgICAgZWxzZToKICAgICAgICAgICAgbG9nKGYn4pqgIENhbGlkYWQg
:::V01BIGluZmVyaW9yOiB7Yml0cmF0ZV9yZWFsfSBrYnBzIHZzIHtjYWxpZGFkX2ti
:::cHN9ayBwZWRpZG9zJywgJ2F2aXNvJykKICAgIAogICAgY2FyYXR1bGEgPSBOb25l
:::CiAgICBpZiBlbWJlYmVyOgogICAgICAgIGpwZ3MgPSBzb3J0ZWQodG1wLmdsb2Io
:::JyouanBnJyksCiAgICAgICAgICAgICAgICAgICAgICBrZXk9bGFtYmRhIHE6IHEu
:::c3RhdCgpLnN0X210aW1lLCByZXZlcnNlPVRydWUpCiAgICAgICAgaWYganBnczoK
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgY2FyYXR1bGEgPSBqcGdz
:::WzBdLnJlYWRfYnl0ZXMoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAg
:::ICAgICAgICAgICAgIGNhcmF0dWxhID0gTm9uZQogICAgYXBsaWNhcl90YWdzKGlu
:::Zm8sIHdtYSwgbG9nLCBjYXJhdHVsYSkKICAgIHNodXRpbC5ybXRyZWUodG1wLCBp
:::Z25vcmVfZXJyb3JzPVRydWUpCiAgICByZXR1cm4gaW5mbywgd21hCgoKZGVmIG1l
:::dGFfcmlmZl9pbmZvKGluZm8pOgogICAgIiIidjIuNzogYXJndW1lbnRvcyAtbWV0
:::YWRhdGEgcGFyYSBsb3MgdGFncyBSSUZGIElORk8gZGVsIEFWSS4KCiAgICBGRm1w
:::ZWcgbG9zIG1hcGVhIGEgSU5BTSAodGl0dWxvKSwgSUFSVCAoYXJ0aXN0YSksIElQ
:::UkQgKGFsYnVtKSwKICAgIElDUkQgKGZlY2hhKSBlIElDTVQgKGNvbWVudGFyaW8p
:::IGRlbnRybyBkZWwgY2h1bmsgTElTVC9JTkZPIGRlbAogICAgUklGRiwgcXVlIGVz
:::IGRvbmRlIGxvcyByZXByb2R1Y3RvcmVzIGJ1c2NhbiBsb3MgZGF0b3MgZGUgdW4g
:::QVZJLiIiIgogICAgdGl0dWxvID0gc3RyKGluZm8uZ2V0KCd0cmFjaycpIG9yIGlu
:::Zm8uZ2V0KCd0aXRsZScpIG9yICcnKS5zdHJpcCgpCiAgICBhcnRpc3RhID0gX2Fy
:::dGlzdGFfbGltcGlvKGluZm8pCiAgICBhbGJ1bSA9IF9hbGJ1bV9kZShpbmZvKQog
:::ICAgZmVjaGEgPSBzdHIoaW5mby5nZXQoJ3JlbGVhc2VfeWVhcicpIG9yICcnKQog
:::ICAgaWYgbm90IGZlY2hhOgogICAgICAgIGZlY2hhID0gc3RyKGluZm8uZ2V0KCd1
:::cGxvYWRfZGF0ZScpIG9yICcnKVs6NF0KICAgIHVybCA9IHN0cihpbmZvLmdldCgn
:::d2VicGFnZV91cmwnKSBvciAnJykuc3RyaXAoKQogICAgbWV0YSA9IFtdCiAgICBp
:::ZiB0aXR1bG86CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICd0aXRsZT0n
:::ICsgdGl0dWxvXQogICAgaWYgYXJ0aXN0YToKICAgICAgICBtZXRhICs9IFsnLW1l
:::dGFkYXRhJywgJ2FydGlzdD0nICsgYXJ0aXN0YV0KICAgIGlmIGFsYnVtOgogICAg
:::ICAgIG1ldGEgKz0gWyctbWV0YWRhdGEnLCAnYWxidW09JyArIGFsYnVtXQogICAg
:::aWYgZmVjaGE6CiAgICAgICAgbWV0YSArPSBbJy1tZXRhZGF0YScsICdkYXRlPScg
:::KyBmZWNoYV0KICAgIGlmIHVybDoKICAgICAgICBtZXRhICs9IFsnLW1ldGFkYXRh
:::JywgJ2NvbW1lbnQ9JyArIHVybF0KICAgIHJldHVybiBtZXRhCgoKIyBQYXLDoW1l
:::dHJvcyBvZmljaWFsZXMgZGVsIHJlcG8gZmRkNHMvcG9ydGFibGVfbXAzX3BsYXll
:::cl92aWRlb19jb252ZXJ0ZXJfdG9vbHMKIyAodmlkZW8yc2hlbmp1MTguc2gpOiBN
:::SlBFRyAxNiBmcHMgKyBQQ00gMjIwNTAgSHosIHJvdGFkb3MgcGFyYSBsYSBwYW50
:::YWxsYQojIHZlcnRpY2FsIGRlIDEyOHgxNjAgZGVsIHJlcHJvZHVjdG9yIHNoZWlq
:::dSBkZSAxLjggcHVsZ2FkYXMuClZGX1NIRUlKVSA9ICdzY2FsZT0tMjoxMjgsIGNy
:::b3A9MTYwOjEyOCwgdHJhbnNwb3NlPTIsIHZmbGlwJwojIFZhcmlhbnRlIGEgcHJ1
:::ZWJhIGRlIGJhbGFzIHBhcmEgdmlkZW9zIGN1YWRyYWRvcy92ZXJ0aWNhbGVzIChT
:::aG9ydHMpLAojIGRvbmRlIGVsIHJlY29ydGUgMTYwOjEyOCBvcmlnaW5hbCBzZXLD
:::rWEgaW1wb3NpYmxlOgpWRl9TRUdVUk8gPSAoJ3NjYWxlPTE2MDoxMjg6Zm9yY2Vf
:::b3JpZ2luYWxfYXNwZWN0X3JhdGlvPWRlY3JlYXNlLCcKICAgICAgICAgICAgICdw
:::YWQ9MTYwOjEyODoob3ctaXcpLzI6KG9oLWloKS8yLHRyYW5zcG9zZT0yLHZmbGlw
:::JykKCgpkZWYgZGVzY2FyZ2FyX2F2aSh1cmwsIGRlc3Rpbm8sIGNvbGEpOgogICAg
:::IiIiVmlkZW8gQVZJIHBhcmEgZWwgcmVwcm9kdWN0b3Igc2hlaWp1IDEuOCIgMTI4
:::eDE2MC4iIiIKICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgIGNvbGEu
:::cHV0KCgnbG9nJywgbSwgdCkpCgogICAgY2FycGV0YSA9IGRlc3Rpbm8gICAgICAg
:::ICAgIyB2Mi4zOiBzaW4gc3ViY2FycGV0YXMgcG9yIGZvcm1hdG8KICAgIHRtcCA9
:::IGNhcnBldGEgLyAnX3RtcCcKICAgIHNodXRpbC5ybXRyZWUodG1wLCBpZ25vcmVf
:::ZXJyb3JzPVRydWUpCiAgICB0bXAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9v
:::az1UcnVlKQogICAgbyA9IG9wdHNfYmFzZSh0bXAsIGNvbGEpCiAgICAjIFBhcmEg
:::dW5hIHBhbnRhbGxhIGRlIDEyOHgxNjAgYmFzdGEgY29uIDQ4MHA6IGFob3JyYSBt
:::dWNoYSBkZXNjYXJnYS4KICAgIG9bJ2Zvcm1hdCddID0gKCdiZXN0W2hlaWdodDw9
:::NDgwXVtleHQ9bXA0XS9iZXN0W2hlaWdodDw9NDgwXS8nCiAgICAgICAgICAgICAg
:::ICAgICAnYnYqW2hlaWdodDw9NDgwXStiYS9iJykKICAgIG9bJ21lcmdlX291dHB1
:::dF9mb3JtYXQnXSA9ICdtcDQnCiAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykg
:::YXMgeWRsOgogICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93
:::bmxvYWQ9VHJ1ZSkKICAgIG9yaWdlbiA9IGFyY2hpdm9fZmluYWwoaW5mbywgdG1w
:::LCAnbXA0JykKICAgIGlmIG5vdCBvcmlnZW46CiAgICAgICAgb3JpZ2VuID0gKGFy
:::Y2hpdm9fZmluYWwoaW5mbywgdG1wLCAnbWt2JykKICAgICAgICAgICAgICAgICAg
:::b3IgYXJjaGl2b19maW5hbChpbmZvLCB0bXAsICd3ZWJtJykpCiAgICBpZiBub3Qg
:::b3JpZ2VuOgogICAgICAgIHJhaXNlIFJ1bnRpbWVFcnJvcignTm8gc2UgZW5jb250
:::csOzIGVsIHZpZGVvIGRlc2NhcmdhZG8uJykKICAgIGF2aSA9IGNhcnBldGEgLyAo
:::bGltcGlhcl9ub21icmUoaW5mby5nZXQoJ3RpdGxlJykgb3IgJ3ZpZGVvJykgKyAn
:::LmF2aScpCiAgICAjIHYyLjc6IGV0aXF1ZXRhcyBSSUZGIElORk8gZGVudHJvIGRl
:::bCBBVkkgKHZlciBtZXRhX3JpZmZfaW5mbykKICAgICMgcGFyYSBxdWUgZWwgdmlk
:::ZW8gdGFtYmllbiBtdWVzdHJlIHRpdHVsbyB5IGFydGlzdGEgZG9uZGUgZWwKICAg
:::ICMgcmVwcm9kdWN0b3Igc2VwYSBsZWVybGFzLgogICAgbWV0YSA9IG1ldGFfcmlm
:::Zl9pbmZvKGluZm8pCiAgICBiYXNlID0gW3N0cihGRk1QRUcpLCAnLXknLCAnLWkn
:::LCBzdHIob3JpZ2VuKSwgJy1yJywgJzE2JywKICAgICAgICAgICAgJy1hY29kZWMn
:::LCAncGNtX3MxNmxlJywgJy1hYycsICcyJywgJy1hcicsICcyMjA1MCcsCiAgICAg
:::ICAgICAgICctcGl4X2ZtdCcsICd5dXZqNDIwcCcsICctYzp2JywgJ21qcGVnJywg
:::Jy1xOnYnLCAnMiddICsgbWV0YQogICAgb2sgPSBjb252ZXJ0aXJfZmZtcGVnKGJh
:::c2UgKyBbJy12ZicsIFZGX1NIRUlKVSwgc3RyKGF2aSldLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICdDb252aXJ0aWVuZG8gYSBBVkkgMTI4eDE2MCAoc2hlaWp1
:::IDEuOCIpJywgY29sYSkKICAgIGlmIG5vdCBvazoKICAgICAgICBsb2coJ1ZpZGVv
:::IGNvbiBwcm9wb3JjacOzbiBubyBlc3TDoW5kYXI7ICcKICAgICAgICAgICAgJ3Jl
:::aW50ZW50YW5kbyBlbiBtb2RvIGNvbXBhdGlibGUuLi4nLCAnYXZpc28nKQogICAg
:::ICAgIG9rID0gY29udmVydGlyX2ZmbXBlZyhiYXNlICsgWyctdmYnLCBWRl9TRUdV
:::Uk8sIHN0cihhdmkpXSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1Jl
:::Y29udmlydGllbmRvIGEgQVZJIDEyOHgxNjAnLCBjb2xhKQogICAgaWYgbm90IG9r
:::OgogICAgICAgIHJhaXNlIFJ1bnRpbWVFcnJvcignRkZtcGVnIG5vIHB1ZG8gY3Jl
:::YXIgZWwgYXJjaGl2byBBVkkuJykKICAgIHNodXRpbC5ybXRyZWUodG1wLCBpZ25v
:::cmVfZXJyb3JzPVRydWUpCiAgICByZXR1cm4gaW5mbywgYXZpCgoKIyAtLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tIGVzdGltYWNpw7NuCktCUFNfRVNUSU1BRE9TID0gewogICAgJ0FB
:::Qyc6IDEyOCwgICAgICMgdGVjaG8gZGVsIGZvcm1hdG8KICAgICdXTUEnOiAxMjgs
:::CiAgICAnV0FWJzogMTQxMSwgICAgIyBQQ00gNDQuMSBrSHogwrcgMTYgYml0IMK3
:::IGVzdMOpcmVvCiAgICAnRkxBQyc6IDk1MCwgICAgIyB0w61waWNvIGRlIG3DunNp
:::Y2EgcHJvY2VkZW50ZSBkZSBZb3VUdWJlCiAgICAnQVZJJzogMTQ5MCwgICAgIyB+
:::Nzg0IGticHMgTUpQRUcgMTZmcHMgKyA3MDYga2JwcyBQQ00gMjIwNTAgZXN0w6ly
:::ZW8KfQoKCmRlZiBlc3RpbWFyX2J5dGVzKGR1cmFjaW9uX3MsIGZvcm1hdG8sIGNh
:::bGlkYWQsIGVtYmViZXIpOgogICAgIiIiRXN0aW1hIGVsIHRhbWHDsW8gZmluYWwg
:::ZW4gYnl0ZXMgKGPDoWxjdWxvIHB1cm8sIHRlc3RlYWJsZSkuIiIiCiAgICBpZiBm
:::b3JtYXRvIGluICgnTVAzJywgJ0FBQycsICdXTUEnKToKICAgICAgICBrYnBzID0g
:::aW50KHJlLnN1YihyJ1teMC05XScsICcnLCBzdHIoY2FsaWRhZCkpIG9yIDApCiAg
:::ICAgICAgaWYgbm90IGticHM6CiAgICAgICAgICAgIGticHMgPSBLQlBTX0VTVElN
:::QURPUy5nZXQoZm9ybWF0bywgMTI4KQogICAgZWxzZToKICAgICAgICBrYnBzID0g
:::S0JQU19FU1RJTUFET1MuZ2V0KGZvcm1hdG8sIDEyOCkKICAgIGV4dHJhID0gMTIw
:::XzAwMCBpZiAoZW1iZWJlciBhbmQgZm9ybWF0byBpbiAoJ0FBQycsICdNUDMnLCAn
:::RkxBQycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdXQVYnKSkgZWxzZSAwCiAgICByZXR1cm4gZHVyYWNpb25fcyAqIGti
:::cHMgKiAxMDAwIC8gOCArIGV4dHJhCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGNhbGlk
:::YWQKZGVmIGNsYXNlX2NhbGlkYWQoZXh0LCBrYnBzKToKICAgICIiIkNsYXNpZmlj
:::YSB1biBhcmNoaXZvLiBEZXZ1ZWx2ZSAodGV4dG8sIG5pdmVsKSBjb24gbml2ZWwg
:::MD1vayAxPW1lZGlhIDI9YmFqYS4iIiIKICAgIGlmIGV4dCA9PSAnLm1wMyc6CiAg
:::ICAgICAgaWYga2JwcyA+PSAzMTU6CiAgICAgICAgICAgIHJldHVybiAnMzIwIGti
:::cHMnLCAwCiAgICAgICAgaWYga2JwcyA+PSAyNTA6CiAgICAgICAgICAgIHJldHVy
:::biAnMjU2IGticHMnLCAwCiAgICAgICAgaWYga2JwcyA+PSAxODU6CiAgICAgICAg
:::ICAgIHJldHVybiAnMTkyIGticHMnLCAwCiAgICAgICAgaWYga2JwcyA+PSAxMjA6
:::CiAgICAgICAgICAgIHJldHVybiAnMTI4IGticHMnLCAxCiAgICAgICAgcmV0dXJu
:::IGYne2ticHN9IGticHMgKGJhamEpJywgMgogICAgaWYgZXh0ID09ICcubTRhJzoK
:::ICAgICAgICBpZiBrYnBzID49IDExNToKICAgICAgICAgICAgcmV0dXJuICdFeGNl
:::bGVudGUgKEFBQyDiiaQxMjhrKScsIDAKICAgICAgICBpZiBrYnBzID49IDgyOgog
:::ICAgICAgICAgICByZXR1cm4gJzk2IGticHMnLCAxCiAgICAgICAgcmV0dXJuIGYn
:::e2ticHN9IGticHMgKGJhamEpJywgMgogICAgaWYgZXh0ID09ICcud21hJzoKICAg
:::ICAgICBpZiBrYnBzID49IDExNToKICAgICAgICAgICAgcmV0dXJuICcxMjgga2Jw
:::cycsIDAKICAgICAgICBpZiBrYnBzID49IDg4OgogICAgICAgICAgICByZXR1cm4g
:::Jzk2IGticHMnLCAxCiAgICAgICAgcmV0dXJuIGYne2ticHN9IGticHMgKGJhamEp
:::JywgMgogICAgaWYgZXh0IGluICgnLmZsYWMnLCAnLndhdicpOgogICAgICAgIHJl
:::dHVybiAnU2luIHDDqXJkaWRhJywgMAogICAgaWYgZXh0ID09ICcuYXZpJzoKICAg
:::ICAgICBpZiBrYnBzID49IDEyMDA6CiAgICAgICAgICAgIHJldHVybiBmJ3trYnBz
:::fSBrYnBzIChNSlBFRytQQ00gMTI4eDE2MCknLCAwCiAgICAgICAgcmV0dXJuIGYn
:::e2ticHN9IGticHMgKGFsZ28gYmFqbyknLCAxCiAgICByZXR1cm4gZid7a2Jwc30g
:::a2JwcycsIDEKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGVtYXMKIyB2Mi4yNjogY2xh
:::dmVzIG51ZXZhcyAncGFuZWwnIChjYWJlY2VyYXMgZGUgdGFibGEpLCAnc2VsZWNj
:::aW9uJwojIChmaWxhIGVsZWdpZGEgZGVsIGFyYm9sIGRlIGJ1c3F1ZWRhKSwgJ2Np
:::bnRhJyAobGluZWEgcm9qYSBzdXBlcmlvciwKIyBzb2xvIEFsYW5zIFRvdWNoKSB5
:::ICdtb25vJyAodGlwb2dyYWZpYSBtb25vZXNwYWNpYWRhKS4KVEVNQVMgPSB7CiAg
:::ICAnT3NjdXJvJzogZGljdCgKICAgICAgICBmb25kbz0nIzFlMWYyMicsIGNhbXBv
:::PScjMmEyZDMxJywgY2FtcG9fYm9yZGU9JyMzYTNlNDQnLAogICAgICAgIHRleHRv
:::PScjZDhkYWRjJywgdGV4dG8yPScjOWE5ZmE0JywKICAgICAgICBib3Rvbj0nIzNh
:::M2Q0MicsIGJvdG9uX2FjdD0nIzRhNGU1NScsIGJvdG9uX3R4dD0nI2U4ZWFlYycs
:::CiAgICAgICAgbG9nPScjMTQxNTE4JywgbG9nX3R4dD0nI2NmZDNkNycsIGFjZW50
:::bz0nIzRmOWNmOScsCiAgICAgICAgb2s9JyM3ZWM5N2YnLCBlcnJvcj0nI2U1NzM3
:::MycsIGF2aXNvPScjZDhiNjRhJywgdHJvdWdoPScjMjYyODJjJywKICAgICAgICBw
:::bGFjZWhvbGRlcj0nIzc3N2M4MicsIHBhbmVsPScjMjYyODJjJywgc2VsZWNjaW9u
:::PScjM2E1ZjhmJywKICAgICAgICBjaW50YT1Ob25lLCBtb25vPUZhbHNlLAogICAg
:::ICAgICMgdjIuMjk6IGJhcnJhIGRlbCDCq21hbnRlbmVyIGNsaWMgMyBzwrsgKGJs
:::YW5jbyBlbiBPc2N1cm8pCiAgICAgICAgYmFycmFfaG9sZD0nI2ZmZmZmZicpLAog
:::ICAgJ0NsYXJvJzogZGljdCgKICAgICAgICBmb25kbz0nI2YyZjNmNScsIGNhbXBv
:::PScjZmZmZmZmJywgY2FtcG9fYm9yZGU9JyNjNGM4Y2QnLAogICAgICAgIHRleHRv
:::PScjMjQyNzJhJywgdGV4dG8yPScjNmE3MDc2JywKICAgICAgICBib3Rvbj0nI2Uz
:::ZTVlOCcsIGJvdG9uX2FjdD0nI2QyZDVkYScsIGJvdG9uX3R4dD0nIzI0MjcyYScs
:::CiAgICAgICAgbG9nPScjZmZmZmZmJywgbG9nX3R4dD0nIzJiMmUzMScsIGFjZW50
:::bz0nIzFhNjZkNicsCiAgICAgICAgb2s9JyMxZTdlMzQnLCBlcnJvcj0nI2M2Mjgy
:::OCcsIGF2aXNvPScjOWE2NzAwJywgdHJvdWdoPScjZGZlMWU0JywKICAgICAgICBw
:::bGFjZWhvbGRlcj0nIzlhYTBhNicsIHBhbmVsPScjZTNlNWU4Jywgc2VsZWNjaW9u
:::PScjYmNkMmYwJywKICAgICAgICBjaW50YT1Ob25lLCBtb25vPUZhbHNlLAogICAg
:::ICAgICMgdjIuMjk6IGJhcnJhIGRlbCDCq21hbnRlbmVyIGNsaWMgMyBzwrsgKG5l
:::Z3JvIGVuIENsYXJvKQogICAgICAgIGJhcnJhX2hvbGQ9JyMwMDAwMDAnKSwKICAg
:::ICMgdjIuMjY6IHBhbGV0YSBDUlQvUFMxIGRlIFRoZVN3b3JkTGF1bmNoZXIKICAg
:::ICMgKGN1cmlmZW9zcHAuZ2l0aHViLmlvL1RoZVN3b3JkTGF1bmNoZXIpOiBuZWdy
:::byBwdXJvLCBwYW5lbGVzIGNhc2kKICAgICMgbmVncm9zLCBhY2VudG8gcm9qbyB5
:::IHRpcG9ncmFmaWEgbW9ub2VzcGFjaWFkYS4gRW4gbGEgdjIuMjcgbG9zCiAgICAj
:::IGdyaXNlcyBzZSBBQ0xBUkFST04gKHRleHRvMiAjYWFhYWFhIC0+ICNjOWM5Yzks
:::IGxvZyAjYmJiYmJiIC0+CiAgICAjICNkMmQyZDIsIHBsYWNlaG9sZGVyICM2NjY2
:::NjYgLT4gIzk5OTk5OSwgYm9yZGVzICMyYTJhMmEgLT4KICAgICMgIzM4MzgzOCkg
:::cGFyYSBxdWUgc2UgbGVhbiBiaWVuIHNvYnJlIGVsIGZvbmRvIG5lZ3JvLgogICAg
:::J0FsYW5zIFRvdWNoJzogZGljdCgKICAgICAgICBmb25kbz0nIzAwMDAwMCcsIGNh
:::bXBvPScjMDgwODA4JywgY2FtcG9fYm9yZGU9JyMzODM4MzgnLAogICAgICAgIHRl
:::eHRvPScjZjBmMGYwJywgdGV4dG8yPScjYzljOWM5JywKICAgICAgICBib3Rvbj0n
:::IzFhMWExYScsIGJvdG9uX2FjdD0nIzMzMzMzMycsIGJvdG9uX3R4dD0nI2YwZjBm
:::MCcsCiAgICAgICAgbG9nPScjMGEwYTBhJywgbG9nX3R4dD0nI2QyZDJkMicsIGFj
:::ZW50bz0nI2NjMzM0NCcsCiAgICAgICAgb2s9JyM4ZmQ2OTQnLCBlcnJvcj0nI2Uw
:::NTU2NicsIGF2aXNvPScjZTBjMjVjJywgdHJvdWdoPScjMGQwZDBkJywKICAgICAg
:::ICBwbGFjZWhvbGRlcj0nIzk5OTk5OScsIHBhbmVsPScjMGQwZDBkJywgc2VsZWNj
:::aW9uPScjY2MzMzQ0JywKICAgICAgICBjaW50YT0nI2NjMzM0NCcsIG1vbm89VHJ1
:::ZSwKICAgICAgICAjIHYyLjI5OiBiYXJyYSBkZWwgwqttYW50ZW5lciBjbGljIDMg
:::c8K7IGVuIGVsIHJvam8gZGVsIHRlbWEKICAgICAgICAjICh2Mi4zMDogbG9zIENP
:::TlRPUk5PUyByb2pvcyBkZSBib3RvbmVzIHkgY2FqYXMgc2UgUkVUSVJBUk9OLAog
:::ICAgICAgICMgZWwgdXN1YXJpbyBubyBxdWVyaWEgdG9kbyBlbiByb2pvOyBsb3Mg
:::Ym9yZGVzIHZ1ZWx2ZW4gYSBzZXIKICAgICAgICAjIGxvcyBncmlzZXMgZGUgc2ll
:::bXByZTogY2FtcG9fYm9yZGUgIzM4MzgzOCkKICAgICAgICBiYXJyYV9ob2xkPScj
:::Y2MzMzQ0JyksCn0KClBMQUNFSE9MREVSX1VSTCA9ICdodHRwczovL3d3dy55b3V0
:::dWJlLmNvbS93YXRjaD92PS4uLicKUExBQ0VIT0xERVJfQlVTUSA9ICgnRXNjcmli
:::ZSBlbCBub21icmUgZGUgdW5hIGNhbmNpw7NuLCBhcnRpc3RhIG8gJwogICAgICAg
:::ICAgICAgICAgICAgICfDoWxidW0uLi4nKQoKRlVFTlRFX1VJID0gKCdTZWdvZSBV
:::SScsIDkpCkZVRU5URV9CVE4gPSAoJ1NlZ29lIFVJJywgMTApCkZVRU5URV9CVE5f
:::RyA9ICgnU2Vnb2UgVUknLCAxMSkKRlVFTlRFX0xPRyA9ICgnQ29uc29sYXMnLCAx
:::MCkKCgppZiBUS19PSzoKCiAgICBjbGFzcyBBcHAodGsuVGspOgogICAgICAgICIi
:::IlZlbnRhbmEgcHJpbmNpcGFsIChkaXNlw7FvIGVzcGVqbyBkZWwgbW9ja3VwOiBn
:::cnVwb3Mgb3NjdXJvcykuIiIiCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGNvbnN0cnVjY2nDs24KICAg
:::ICAgICBkZWYgX19pbml0X18oc2VsZik6CiAgICAgICAgICAgIGlmIGdldGF0dHIo
:::c3lzLCAnZnJvemVuJywgRmFsc2UpOgogICAgICAgICAgICAgICAgcGFzcwogICAg
:::ICAgICAgICBzdXBlcigpLl9faW5pdF9fKCkKICAgICAgICAgICAgc2VsZi50aXRs
:::ZSgnTXVzaWtBTEFOJykKICAgICAgICAgICAgc2VsZi5nZW9tZXRyeSgnODYweDky
:::MCcpCiAgICAgICAgICAgIHNlbGYubWluc2l6ZSg3MDAsIDc5MCkKICAgICAgICAg
:::ICAgc2VsZi5jb2xhID0gcXVldWUuUXVldWUoKQogICAgICAgICAgICBzZWxmLl9v
:::Y3VwYWRvID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIg
:::PSBUcnVlCiAgICAgICAgICAgIHNlbGYuX3RlbWFfYWN0dWFsID0gQUpVU1RFUy5n
:::ZXQoJ3RlbWEnLCAnQWxhbnMgVG91Y2gnKQogICAgICAgICAgICBpZiBzZWxmLl90
:::ZW1hX2FjdHVhbCBub3QgaW4gVEVNQVM6CiAgICAgICAgICAgICAgICBzZWxmLl90
:::ZW1hX2FjdHVhbCA9ICdBbGFucyBUb3VjaCcKICAgICAgICAgICAgIyB2Mi4yNjog
:::cmVzdWx0YWRvcyBkZSBsYSBidXNxdWVkYSB5IGZhbWlsaWEgbW9ub2VzcGFjaWFk
:::YQogICAgICAgICAgICAjIHBhcmEgZWwgdGVtYSDCq0FsYW5zIFRvdWNowrsKICAg
:::ICAgICAgICAgc2VsZi5fcmVzdWx0YWRvc19idXNxID0gW10KICAgICAgICAgICAg
:::IyB2Mi4yODogbWFudGVuZXIgZWwgY2xpYyBpenF1aWVyZG8gMyBzIHNvYnJlIHVu
:::IHJlc3VsdGFkbwogICAgICAgICAgICAjIGFicmUgc3UgVVJMIGVuIGVsIG5hdmVn
:::YWRvciBwcmVkZXRlcm1pbmFkbwogICAgICAgICAgICBzZWxmLl9ob2xkX2FmdGVy
:::ID0gTm9uZQogICAgICAgICAgICBzZWxmLl9ob2xkX2FjdGl2byA9IEZhbHNlCiAg
:::ICAgICAgICAgIHNlbGYuX2hvbGRfaWlkID0gTm9uZQogICAgICAgICAgICBzZWxm
:::Ll9ob2xkX3VybCA9ICcnCiAgICAgICAgICAgIHNlbGYuX2hvbGRfdGl0dWxvID0g
:::JycKICAgICAgICAgICAgIyB2Mi4yOTogYmFycmEgZGUgcHJvZ3Jlc28gc29icmUg
:::bGEgZmlsYSBwdWxzYWRhIChuZWdybyBlbgogICAgICAgICAgICAjIENsYXJvLCBi
:::bGFuY28gZW4gT3NjdXJvLCByb2pvIGVuIEFsYW5zIFRvdWNoKQogICAgICAgICAg
:::ICBzZWxmLl9ob2xkX2JhciA9IE5vbmUKICAgICAgICAgICAgc2VsZi5faG9sZF9t
:::cyA9IDAKICAgICAgICAgICAgc2VsZi5faG9sZF9iYXJfdyA9IE5vbmUKICAgICAg
:::ICAgICAgc2VsZi5faG9sZF9pbmkgPSAwLjAKICAgICAgICAgICAgc2VsZi5faG9s
:::ZF9xdWVkYW5fdWx0ID0gTm9uZQogICAgICAgICAgICBzZWxmLl9mYW1pbGlhX21v
:::bm9fZmFtID0gc2VsZi5fZmFtaWxpYV9tb25vKCkKCiAgICAgICAgICAgIHNlbGYu
:::X2VzdGlsbyA9IHR0ay5TdHlsZShzZWxmKQogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICBzZWxmLl9lc3RpbG8udGhlbWVfdXNlKCdjbGFtJykKICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHBhc3MKCiAg
:::ICAgICAgICAgIHNlbGYuX2NvbnN0cnVpcigpCiAgICAgICAgICAgIHNlbGYuX2Fw
:::bGljYXJfdGVtYSgpCiAgICAgICAgICAgIHNlbGYuX2NvbmVjdGFyX2V2ZW50b3Mo
:::KQogICAgICAgICAgICBSRUdJU1RSTy5sb2cgPSBsYW1iZGEgbSwgdD0nYXZpc28n
:::OiBzZWxmLmNvbGEucHV0KCgnbG9nJywgbSwgdCkpCiAgICAgICAgICAgIHNlbGYu
:::YWZ0ZXIoODAsIHNlbGYuX2JvbWJlYXJfY29sYSkKICAgICAgICAgICAgc2VsZi5h
:::ZnRlcigxNTAsIHNlbGYuX2FycmFucXVlKQoKICAgICAgICAjIC0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBmdWVudGVzICh2Mi4y
:::NikKICAgICAgICBkZWYgX2ZhbWlsaWFfbW9ubyhzZWxmKToKICAgICAgICAgICAg
:::IiIiRmFtaWxpYSBtb25vZXNwYWNpYWRhIGRpc3BvbmlibGUgcGFyYSBlbCB0ZW1h
:::IEFsYW5zIFRvdWNoLgogICAgICAgICAgICBFbiBXaW5kb3dzIHNlcmEgQ29uc29s
:::YXM7IGVuIExpbnV4LCBsYSBtZWpvciBpbnN0YWxhZGEuIiIiCiAgICAgICAgICAg
:::IGltcG9ydCB0a2ludGVyLmZvbnQgYXMgdGtmb250CiAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgIGZhbXMgPSBzZXQodGtmb250LmZhbWlsaWVzKHNlbGYp
:::KQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAg
:::cmV0dXJuICdDb3VyaWVyIE5ldycKICAgICAgICAgICAgZm9yIGYgaW4gKCdDb25z
:::b2xhcycsICdTaGFyZSBUZWNoIE1vbm8nLCAnSmV0QnJhaW5zIE1vbm8nLAogICAg
:::ICAgICAgICAgICAgICAgICAgJ0Nhc2NhZGlhIE1vbm8nLCAnQ2FzY2FkaWEgQ29k
:::ZScsICdNZW5sbycsCiAgICAgICAgICAgICAgICAgICAgICAnRGVqYVZ1IFNhbnMg
:::TW9ubycsICdMaWJlcmF0aW9uIE1vbm8nLAogICAgICAgICAgICAgICAgICAgICAg
:::J05vdG8gU2FucyBNb25vJywgJ0NvdXJpZXIgTmV3Jyk6CiAgICAgICAgICAgICAg
:::ICBpZiBmIGluIGZhbXM6CiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIGYKICAg
:::ICAgICAgICAgcmV0dXJuICdDb3VyaWVyIE5ldycKCiAgICAgICAgZGVmIF9mdShz
:::ZWxmLCByb2w9J3VpJyk6CiAgICAgICAgICAgICIiIkZ1ZW50ZSBkZWwgdGVtYSBh
:::Y3R1YWw6IG1vbm9lc3BhY2lhZGEgZW4gQWxhbnMgVG91Y2ggKGNvbW8KICAgICAg
:::ICAgICAgbGEgd2ViIGRlIFRoZVN3b3JkTGF1bmNoZXIpIHkgU2Vnb2UgVUkgZW4g
:::Q2xhcm8vT3NjdXJvLiIiIgogICAgICAgICAgICBpZiBURU1BU1tzZWxmLl90ZW1h
:::X2FjdHVhbF0uZ2V0KCdtb25vJyk6CiAgICAgICAgICAgICAgICBmYW0gPSBnZXRh
:::dHRyKHNlbGYsICdfZmFtaWxpYV9tb25vX2ZhbScsICdDb25zb2xhcycpCiAgICAg
:::ICAgICAgICAgICB0YW0gPSB7J3VpJzogOSwgJ2J0bic6IDEwLCAnYnRuX2cnOiAx
:::MSwKICAgICAgICAgICAgICAgICAgICAgICAnbG9nJzogMTB9LmdldChyb2wsIDkp
:::CiAgICAgICAgICAgICAgICByZXR1cm4gKGZhbSwgdGFtKQogICAgICAgICAgICBy
:::ZXR1cm4geyd1aSc6IEZVRU5URV9VSSwgJ2J0bic6IEZVRU5URV9CVE4sCiAgICAg
:::ICAgICAgICAgICAgICAgJ2J0bl9nJzogRlVFTlRFX0JUTl9HLCAnbG9nJzogRlVF
:::TlRFX0xPR30uZ2V0KHJvbCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgRlVFTlRFX1VJKQoK
:::ICAgICAgICBkZWYgX2Rlc2NlbmRpZW50ZXMoc2VsZiwgdyk6CiAgICAgICAgICAg
:::IG91dCA9IFtdCiAgICAgICAgICAgIGZvciBjIGluIHcud2luZm9fY2hpbGRyZW4o
:::KToKICAgICAgICAgICAgICAgIG91dC5hcHBlbmQoYykKICAgICAgICAgICAgICAg
:::IG91dC5leHRlbmQoc2VsZi5fZGVzY2VuZGllbnRlcyhjKSkKICAgICAgICAgICAg
:::cmV0dXJuIG91dAoKICAgICAgICBkZWYgX3JlZ2lzdHJhcl9mdWVudGVzKHNlbGYs
:::IHJhaXo9Tm9uZSk6CiAgICAgICAgICAgICIiIkludmVudGFyaW8gZGUgbG9zIHdp
:::ZGdldHMgcXVlIGxsZXZhbiBmdWVudGUsIHBhcmEgcG9kZXIKICAgICAgICAgICAg
:::Y2FtYmlhciBsYSB0aXBvZ3JhZmlhIGFsIGNhbWJpYXIgZGUgdGVtYSAoQWxhbnMg
:::VG91Y2ggdXNhCiAgICAgICAgICAgIG1vbm9lc3BhY2lhZGEpLiBFbCByb2wgc2Ug
:::ZGVkdWNlIGRlbCB0YW1hw7FvIGNvbiBlbCBxdWUgc2UKICAgICAgICAgICAgY3Jl
:::YXJvbiAoOT11aSwgMTA9YnRuLCAxMT1idG5fZykgeSBkZWwgdGlwbyAoVGV4dD1s
:::b2cpLiBMb3MKICAgICAgICAgICAgY29tYm9ib3ggdHRrIHZhbiBhcGFydGUsIHJl
:::Z2lzdHJhZG9zIGEgbWFuby4iIiIKICAgICAgICAgICAgbGlzdGEgPSBnZXRhdHRy
:::KHNlbGYsICdfcmVnX2YnLCBOb25lKQogICAgICAgICAgICBpZiBsaXN0YSBpcyBO
:::b25lOgogICAgICAgICAgICAgICAgbGlzdGEgPSBzZWxmLl9yZWdfZiA9IFtdCiAg
:::ICAgICAgICAgIGZvciB3IGluIHNlbGYuX2Rlc2NlbmRpZW50ZXMocmFpeiBvciBz
:::ZWxmKToKICAgICAgICAgICAgICAgIGNscyA9IHcud2luZm9fY2xhc3MoKQogICAg
:::ICAgICAgICAgICAgaWYgY2xzIGluICgnVENvbWJvYm94JywgJ1RyZWV2aWV3Jywg
:::J1Njcm9sbGJhcicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICdQcm9ncmVz
:::c2JhcicpOgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgZiA9IHcuY2dldCgnZm9udCcp
:::CiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAg
:::ICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICB0YW0gPSBOb25lCiAgICAg
:::ICAgICAgICAgICBpZiBpc2luc3RhbmNlKGYsICh0dXBsZSwgbGlzdCkpOgogICAg
:::ICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgdGFt
:::ID0gaW50KGZbMV0pCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gTm9uZQogICAgICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBtID0gcmUubWF0Y2gocico
:::Pzpce1tefV0qXH18XFMrKSg/OlxzK1xTKykqXHMrKC0/XGQrKSQnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBzdHIoZikuc3RyaXAoKSkKICAgICAg
:::ICAgICAgICAgICAgICBpZiBtOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0g
:::PSBpbnQobS5ncm91cCgxKSkKICAgICAgICAgICAgICAgIGlmIHRhbSBpcyBOb25l
:::OgogICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICBp
:::ZiBjbHMgPT0gJ1RleHQnOgogICAgICAgICAgICAgICAgICAgIHJvbCA9ICdsb2cn
:::CiAgICAgICAgICAgICAgICBlbGlmIHRhbSA+PSAxMToKICAgICAgICAgICAgICAg
:::ICAgICByb2wgPSAnYnRuX2cnCiAgICAgICAgICAgICAgICBlbGlmIHRhbSA8PSA5
:::OgogICAgICAgICAgICAgICAgICAgIHJvbCA9ICd1aScKICAgICAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgcm9sID0gJ2J0bicKICAgICAgICAg
:::ICAgICAgIGxpc3RhLmFwcGVuZCgodywgcm9sKSkKCiAgICAgICAgZGVmIF9jb25z
:::dHJ1aXIoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX3dnID0ge30gICAgICAgICAj
:::IHJlZmVyZW5jaWFzIHBhcmEgZWwgdGVtYQogICAgICAgICAgICBzZWxmLl9idG5z
:::ID0gW10gICAgICAgIyBib3RvbmVzIHBsYW5vcyAocGFyYSBob3Zlci90ZW1hKQog
:::ICAgICAgICAgICBzZWxmLl9yZWdfZiA9IFtdICAgICAgIyB3aWRnZXRzIGNvbiBm
:::dWVudGUgKHBhcmEgY2FtYmlhciB0ZW1hKQogICAgICAgICAgICBtYXJjbyA9IHRr
:::LkZyYW1lKHNlbGYpCiAgICAgICAgICAgIG1hcmNvLnBhY2soZmlsbD0nYm90aCcs
:::IGV4cGFuZD1UcnVlLCBwYWR4PTEwLCBwYWR5PTgpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydtYXJjbyddID0gbWFyY28KICAgICAgICAgICAgbWFyY28uY29sdW1uY29u
:::ZmlndXJlKDAsIHdlaWdodD0xKQoKICAgICAgICAgICAgIyAtLS0gZmlsYSBUZW1h
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LQogICAgICAgICAgICBmMCA9IHRrLkZyYW1lKG1hcmNvKQogICAgICAgICAgICBm
:::MC5ncmlkKHJvdz0xLCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDAsIDYp
:::KQogICAgICAgICAgICBzZWxmLl93Z1snZjAnXSA9IGYwCiAgICAgICAgICAgIHNl
:::bGYuX3dnWydsYmxfdGVtYSddID0gdGsuTGFiZWwoZjAsIHRleHQ9J1RlbWE6JywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX3RlbWEn
:::XS5wYWNrKHNpZGU9J2xlZnQnKQogICAgICAgICAgICBzZWxmLmNtYl90ZW1hID0g
:::dHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAgZjAsIHZhbHVlcz1saXN0KFRF
:::TUFTKSwgc3RhdGU9J3JlYWRvbmx5Jywgd2lkdGg9MTMsCiAgICAgICAgICAgICAg
:::ICBmb250PXNlbGYuX2Z1KCd1aScpLCBzdHlsZT0nZ3guVENvbWJvYm94JykKICAg
:::ICAgICAgICAgc2VsZi5jbWJfdGVtYS5zZXQoc2VsZi5fdGVtYV9hY3R1YWwpCiAg
:::ICAgICAgICAgIHNlbGYuY21iX3RlbWEucGFjayhzaWRlPSdsZWZ0JywgcGFkeD0o
:::OCwgMCksIGlwYWR5PTIpCiAgICAgICAgICAgICMgdjIuMjU6IGJvdMOzbiBPcGNp
:::b25lcyAoY2FycGV0YSwgYWN0dWFsaXphci9yZXBhcmFyLAogICAgICAgICAgICAj
:::IGRlc2luc3RhbGFyKS4gSWd1YWwgZW4gV2luZG93cyB5IExpbnV4IChtaXNtYSBh
:::cHApLgogICAgICAgICAgICBzZWxmLmJ0bl9vcGNpb25lcyA9IHNlbGYuX2JvdG9u
:::KGYwLCAnT3BjaW9uZXMnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuX2FicmlyX29wY2lvbmVzKQogICAgICAgICAgICBz
:::ZWxmLmJ0bl9vcGNpb25lcy5wYWNrKHNpZGU9J3JpZ2h0JywgaXBhZHk9MykKICAg
:::ICAgICAgICAgIyB2Mi4yNzogY29sYXBzYXIgLyB2b2x2ZXIgYSBtb3N0cmFyIGVs
:::IGJ1c2NhZG9yIGRlIGNhbmNpb25lcwogICAgICAgICAgICBzZWxmLmJ0bl9idXNx
:::X3RvZ2dsZSA9IHNlbGYuX2JvdG9uKGYwLCAnT2N1bHRhciBidXNjYWRvcicsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5fYWx0ZXJuYXJfYnVzY2Fkb3IpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c3Ff
:::dG9nZ2xlLnBhY2soc2lkZT0ncmlnaHQnLCBwYWR4PSgwLCA4KSwgaXBhZHk9MykK
:::ICAgICAgICAgICAgIyB2Mi4yNjogY2ludGEgcm9qYSBzdXBlcmlvciwgaW1pdGEg
:::ZWwgYm9yZGUgZGVsIG5hdmJhciBkZQogICAgICAgICAgICAjIFRoZVN3b3JkTGF1
:::bmNoZXI7IHNvbG8gc2UgdmUgZW4gZWwgdGVtYSDCq0FsYW5zIFRvdWNowrsuCiAg
:::ICAgICAgICAgICMgdjIuMjc6IGZpbGEgcHJvcGlhIGRlbCBncmlkIChmaWxhIDAp
:::LCBvY3VwYSBUT0RPIGVsIGFuY2hvCiAgICAgICAgICAgICMgZGUgbGEgdmVudGFu
:::YSwgY29tbyBlbCBib3JkZXItYm90dG9tIGRlIGxhIHdlYgogICAgICAgICAgICBz
:::ZWxmLmNpbnRhID0gdGsuRnJhbWUobWFyY28sIGhlaWdodD0yLCBiZD0wLCBoaWdo
:::bGlnaHR0aGlja25lc3M9MCkKICAgICAgICAgICAgc2VsZi5jaW50YS5ncmlkKHJv
:::dz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycpCiAgICAgICAgICAgIHNlbGYuX3dn
:::WydjaW50YSddID0gc2VsZi5jaW50YQoKICAgICAgICAgICAgIyAtLS0gZ3J1cG86
:::IFVSTCBkZSBZb3VUdWJlIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLQogICAgICAgICAgICBndSA9IHRrLkxhYmVsRnJhbWUobWFyY28sIHRleHQ9
:::J1VSTCBkZSBZb3VUdWJlJywgZm9udD1GVUVOVEVfVUksCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAg
:::ICAgZ3UuZ3JpZChyb3c9MiwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUp
:::CiAgICAgICAgICAgIHNlbGYuX3dnWydndSddID0gZ3UKICAgICAgICAgICAgZ3Uu
:::Y29sdW1uY29uZmlndXJlKDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmVu
:::dF91cmwgPSB0ay5FbnRyeShndSwgZm9udD1GVUVOVEVfVUksIHJlbGllZj0nZmxh
:::dCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdo
:::dHRoaWNrbmVzcz0xKQogICAgICAgICAgICBzZWxmLmVudF91cmwuZ3JpZChyb3c9
:::MCwgY29sdW1uPTAsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBwYWR4PTgsIHBhZHk9OCwgaXBhZHk9NSkKICAgICAgICAgICAgc2Vs
:::Zi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICAjIHYyLjEyOiBib3Rv
:::biBQZWdhciAocGVnYSBlbCBlbmxhY2UgZGVsIHBvcnRhcGFwZWxlcykgKyBYCiAg
:::ICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyID0gc2VsZi5fYm90b24oZ3UsICdQZWdh
:::cicsIHNlbGYuX3BlZ2FyX3VybCkKICAgICAgICAgICAgc2VsZi5idG5fcGVnYXIu
:::Z3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nZScsIHBhZHg9KDAsIDQpLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAg
:::ICAgIHNlbGYuYnRuX3ggPSBzZWxmLl9ib3RvbihndSwgJ1gnLCBzZWxmLl9saW1w
:::aWFyX3VybCwgd2lkdGg9MykKICAgICAgICAgICAgc2VsZi5idG5feC5ncmlkKHJv
:::dz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oMCwgOCksIGlwYWR5PTMp
:::CgogICAgICAgICAgICAjIC0tLSBncnVwbzogQnVzY2FyIGNhbmNpb25lcyBlbiBZ
:::b3VUdWJlIE11c2ljICh2Mi4yNi8yNykgLS0tLS0tCiAgICAgICAgICAgICMgQnVz
:::Y2EgcG9yIG5vbWJyZSBlbiBtdXNpYy55b3V0dWJlLmNvbSAoZmlsdHJvIG9maWNp
:::YWwgZGUKICAgICAgICAgICAgIyBDQU5DSU9ORVM7IHNpIG5vLCByZWludGVudGEg
:::ZW4gWW91VHViZSksIHNpbiBwZWdhciBVUkwgbmkKICAgICAgICAgICAgIyBhYnJp
:::ciBlbCBuYXZlZ2Fkb3IuIFJlc3VsdGFkb3MgZW4gdGFibGE7IHNlIGVsaWdlbiB1
:::bmEgbwogICAgICAgICAgICAjIHZhcmlhcyAoQ3RybCtjbGljKSB5IHNlIGRlc2Nh
:::cmdhbiBlbiBjb2xhLiBFbCBncnVwbyBzZQogICAgICAgICAgICAjIHB1ZWRlIGNv
:::bGFwc2FyIGNvbiDCq09jdWx0YXIgYnVzY2Fkb3LCuyAodjIuMjcpLgogICAgICAg
:::ICAgICBnYiA9IHRrLkxhYmVsRnJhbWUoCiAgICAgICAgICAgICAgICBtYXJjbywK
:::ICAgICAgICAgICAgICAgIHRleHQ9J0J1c2NhciBjYW5jaW9uZXMgZW4gWW91VHVi
:::ZSBNdXNpYycsCiAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLCBy
:::ZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ2IuZ3JpZChyb3c9Mywg
:::Y29sdW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydnYiddID0gZ2IKICAgICAgICAgICAgZ2IuY29sdW1uY29uZmlndXJlKDAs
:::IHdlaWdodD0xKQogICAgICAgICAgICBmYnUgPSB0ay5GcmFtZShnYikKICAgICAg
:::ICAgICAgZmJ1LmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsIHN0
:::aWNreT0nZXcnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDgs
:::IDQpKQogICAgICAgICAgICBzZWxmLl93Z1snZmJ1J10gPSBmYnUKICAgICAgICAg
:::ICAgZmJ1LmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKICAgICAgICAgICAg
:::c2VsZi5lbnRfYnVzcSA9IHRrLkVudHJ5KGZidSwgZm9udD1zZWxmLl9mdSgndWkn
:::KSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQogICAgICAgICAgICBzZWxmLmVu
:::dF9idXNxLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgaXBhZHk9
:::NSkKICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IFRydWUKICAgICAgICAg
:::ICAgc2VsZi5fcG9uZXJfcGhfYnVzcSgpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1
:::c2NhciA9IHNlbGYuX2JvdG9uKGZidSwgJ0J1c2NhcicsIHNlbGYuX2FjY2lvbl9i
:::dXNjYXIpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c2Nhci5ncmlkKHJvdz0wLCBj
:::b2x1bW49MSwgc3RpY2t5PSdlJywgcGFkeD0oNiwgMCksCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYuYnRu
:::X2J1c3FfeCA9IHNlbGYuX2JvdG9uKGZidSwgJ1gnLCBzZWxmLl9saW1waWFyX2J1
:::c3EsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHdp
:::ZHRoPTMpCiAgICAgICAgICAgIHNlbGYuYnRuX2J1c3FfeC5ncmlkKHJvdz0wLCBj
:::b2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oNCwgMCksCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGlwYWR5PTMpCiAgICAgICAgICAgIGZyZXMgPSB0
:::ay5GcmFtZShnYikKICAgICAgICAgICAgZnJlcy5ncmlkKHJvdz0xLCBjb2x1bW49
:::MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J25zZXcnLCBwYWR4PTgsCiAgICAgICAg
:::ICAgICAgICAgICAgICBwYWR5PSgwLCA0KSkKICAgICAgICAgICAgc2VsZi5fd2db
:::J2ZyZXMnXSA9IGZyZXMKICAgICAgICAgICAgZnJlcy5jb2x1bW5jb25maWd1cmUo
:::MCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZyZXMucm93Y29uZmlndXJlKDAsIHdl
:::aWdodD0xKQogICAgICAgICAgICBzZWxmLnRydl9idXNxID0gdHRrLlRyZWV2aWV3
:::KAogICAgICAgICAgICAgICAgZnJlcywgY29sdW1ucz0oJ3RpdHVsbycsICdjYW5h
:::bCcsICdkdXJhY2lvbicpLAogICAgICAgICAgICAgICAgc2hvdz0naGVhZGluZ3Mn
:::LCBoZWlnaHQ9NSwgc2VsZWN0bW9kZT0nZXh0ZW5kZWQnLAogICAgICAgICAgICAg
:::ICAgc3R5bGU9J1Jlc3VsdGFkb3MuVHJlZXZpZXcnKQogICAgICAgICAgICBzZWxm
:::LnRydl9idXNxLmhlYWRpbmcoJ3RpdHVsbycsIHRleHQ9J0NhbmNpw7NuJykKICAg
:::ICAgICAgICAgc2VsZi50cnZfYnVzcS5oZWFkaW5nKCdjYW5hbCcsIHRleHQ9J0Nh
:::bmFsJykKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5oZWFkaW5nKCdkdXJhY2lv
:::bicsIHRleHQ9J0R1ci4nKQogICAgICAgICAgICBzZWxmLnRydl9idXNxLmNvbHVt
:::bigndGl0dWxvJywgd2lkdGg9MzgwLCBhbmNob3I9J3cnKQogICAgICAgICAgICBz
:::ZWxmLnRydl9idXNxLmNvbHVtbignY2FuYWwnLCB3aWR0aD0xNTAsIGFuY2hvcj0n
:::dycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0cmV0Y2g9RmFs
:::c2UpCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3EuY29sdW1uKCdkdXJhY2lvbics
:::IHdpZHRoPTYyLCBhbmNob3I9J2NlbnRlcicsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHN0cmV0Y2g9RmFsc2UpCiAgICAgICAgICAgIHNlbGYudHJ2
:::X2J1c3EuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0nbnNldycpCiAgICAg
:::ICAgICAgIHNiID0gdHRrLlNjcm9sbGJhcihmcmVzLCBvcmllbnQ9J3ZlcnRpY2Fs
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbW1hbmQ9c2VsZi50
:::cnZfYnVzcS55dmlldywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0
:::eWxlPSdneC5WZXJ0aWNhbC5UU2Nyb2xsYmFyJykKICAgICAgICAgICAgc2IuZ3Jp
:::ZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nbnMnKQogICAgICAgICAgICBzZWxm
:::LnRydl9idXNxLmNvbmZpZ3VyZSh5c2Nyb2xsY29tbWFuZD1zYi5zZXQpCiAgICAg
:::ICAgICAgIGZhY2MgPSB0ay5GcmFtZShnYikKICAgICAgICAgICAgZmFjYy5ncmlk
:::KHJvdz0yLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J2V3JywgcGFk
:::eD04LAogICAgICAgICAgICAgICAgICAgICAgcGFkeT0oMCwgNikpCiAgICAgICAg
:::ICAgIHNlbGYuX3dnWydmYWNjJ10gPSBmYWNjCiAgICAgICAgICAgIHNlbGYuYnRu
:::X2Rlc2Nfc2VsID0gc2VsZi5fYm90b24oZmFjYywgJ0Rlc2NhcmdhciBzZWxlY2Np
:::b25hZGFzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLl9hY2Npb25fZGVzY19zZWxlY2Npb24pCiAgICAgICAgICAgIHNl
:::bGYuYnRuX2Rlc2Nfc2VsLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J3cn
:::LCBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl91c2FyX3JlcyA9IHNlbGYu
:::X2JvdG9uKGZhY2MsICdQb25lciBlbiBsYSBVUkwnLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FjY2lvbl91c2FyX3Jl
:::c3VsdGFkbykKICAgICAgICAgICAgc2VsZi5idG5fdXNhcl9yZXMuZ3JpZChyb3c9
:::MCwgY29sdW1uPTEsIHN0aWNreT0ndycsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAgICAgICAgIHNl
:::bGYubGJsX2J1c3EgPSB0ay5MYWJlbCgKICAgICAgICAgICAgICAgIGZhY2MsIHRl
:::eHQ9J0N0cmwrY2xpYzogZWxlZ2lyIHZhcmlhcyDCtyBkb2JsZSBjbGljOiAnCiAg
:::ICAgICAgICAgICAgICAndmVybGEgZW4gbGEgVVJMJywgZm9udD1zZWxmLl9mdSgn
:::dWknKSwgYW5jaG9yPSdlJykKICAgICAgICAgICAgc2VsZi5sYmxfYnVzcS5ncmlk
:::KHJvdz0wLCBjb2x1bW49Miwgc3RpY2t5PSdlJywgcGFkeD0oOCwgMCkpCgogICAg
:::ICAgICAgICAjIC0tLSBncnVwbzogRm9ybWF0byB5IGNhbGlkYWQgLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGdmID0gdGsuTGFi
:::ZWxGcmFtZShtYXJjbywgdGV4dD0nRm9ybWF0byB5IGNhbGlkYWQnLCBmb250PUZV
:::RU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0n
:::c29saWQnLCBiZD0xKQogICAgICAgICAgICBnZi5ncmlkKHJvdz00LCBjb2x1bW49
:::MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2dm
:::J10gPSBnZgogICAgICAgICAgICBnZi5jb2x1bW5jb25maWd1cmUoMSwgd2VpZ2h0
:::PTEpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfZm10J10gPSB0ay5MYWJlbChn
:::ZiwgdGV4dD0nRm9ybWF0bzonLCBmb250PUZVRU5URV9VSSkKICAgICAgICAgICAg
:::c2VsZi5fd2dbJ2xibF9mbXQnXS5ncmlkKHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5
:::PSd3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuY21iX2Zvcm1h
:::dG8gPSB0dGsuQ29tYm9ib3goCiAgICAgICAgICAgICAgICBnZiwgdmFsdWVzPVtm
:::Wyd0ZXh0byddIGZvciBmIGluIEZPUk1BVE9TLnZhbHVlcygpXSwKICAgICAgICAg
:::ICAgICAgIHN0YXRlPSdyZWFkb25seScsIGZvbnQ9RlVFTlRFX1VJLCBzdHlsZT0n
:::Z3guVENvbWJvYm94JykKICAgICAgICAgICAgc2VsZi5jbWJfZm9ybWF0by5ncmlk
:::KHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9NSwgaXBhZHk9MikKICAgICAg
:::ICAgICAgc2VsZi5fd2dbJ2xibF9jYWwnXSA9IHRrLkxhYmVsKGdmLCB0ZXh0PSdD
:::YWxpZGFkOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBzZWxmLl93Z1sn
:::bGJsX2NhbCddLmdyaWQocm93PTEsIGNvbHVtbj0wLCBzdGlja3k9J3cnLCBwYWR4
:::PTgsIHBhZHk9NSkKICAgICAgICAgICAgc2VsZi5jbWJfY2FsaWRhZCA9IHR0ay5D
:::b21ib2JveCgKICAgICAgICAgICAgICAgIGdmLCBzdGF0ZT0ncmVhZG9ubHknLCBm
:::b250PUZVRU5URV9VSSwgc3R5bGU9J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAg
:::IHNlbGYuY21iX2NhbGlkYWQuZ3JpZChyb3c9MSwgY29sdW1uPTEsIHN0aWNreT0n
:::ZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBw
:::YWR5PTUsIGlwYWR5PTIpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY2FyJ10g
:::PSB0ay5MYWJlbChnZiwgdGV4dD0nQ2FycGV0YTonLCBmb250PUZVRU5URV9VSSkK
:::ICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYXInXS5ncmlkKHJvdz0yLCBjb2x1
:::bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAgIGZj
:::ID0gdGsuRnJhbWUoZ2YpCiAgICAgICAgICAgIGZjLmdyaWQocm93PTIsIGNvbHVt
:::bj0xLCBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5PTUpCiAgICAgICAgICAgIHNl
:::bGYuX3dnWydmYyddID0gZmMKICAgICAgICAgICAgZmMuY29sdW1uY29uZmlndXJl
:::KDAsIHdlaWdodD0xKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhID0gdGsu
:::RW50cnkoZmMsIGZvbnQ9RlVFTlRFX1VJLCByZWxpZWY9J2ZsYXQnLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgaGlnaGxpZ2h0dGhpY2tu
:::ZXNzPTEpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZ3JpZChyb3c9MCwg
:::Y29sdW1uPTAsIHN0aWNreT0nZXcnLCBpcGFkeT00KQogICAgICAgICAgICBzZWxm
:::LmVudF9jYXJwZXRhLmluc2VydCgwLCBBSlVTVEVTWydkZXN0aW5vJ10pCiAgICAg
:::ICAgICAgIHNlbGYuYnRuX2NhbWJpYXIgPSBzZWxmLl9ib3RvbihmYywgJ0NhbWJp
:::YXIuLi4nLCBzZWxmLl9jYW1iaWFyX2NhcnBldGEpCiAgICAgICAgICAgIHNlbGYu
:::YnRuX2NhbWJpYXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHBhZHg9KDgsIDApLCBp
:::cGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl9hYnJpciA9IHNlbGYuX2JvdG9u
:::KGZjLCAnQWJyaXInLCBzZWxmLl9hYnJpcl9kZXN0aW5vLCB3aWR0aD01KQogICAg
:::ICAgICAgICBzZWxmLmJ0bl9hYnJpci5ncmlkKHJvdz0wLCBjb2x1bW49MiwgcGFk
:::eD0oNiwgMCksIGlwYWR5PTMpCgogICAgICAgICAgICBzZWxmLnZhcl9lbWJlYmVy
:::ID0gdGsuQm9vbGVhblZhcih2YWx1ZT1ib29sKEFKVVNURVMuZ2V0KCdlbWJlYmVy
:::JywgVHJ1ZSkpKQogICAgICAgICAgICBzZWxmLmNoa19lbWJlYmVyID0gdGsuQ2hl
:::Y2tidXR0b24oCiAgICAgICAgICAgICAgICBnZiwgdGV4dD0nRW1iZWJlciBjYXLD
:::oXR1bGEsIGFydGlzdGEgeSDDoWxidW0nLAogICAgICAgICAgICAgICAgdmFyaWFi
:::bGU9c2VsZi52YXJfZW1iZWJlciwgZm9udD1GVUVOVEVfVUksIGFuY2hvcj0ndycs
:::CiAgICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQnLCBoaWdobGlnaHR0aGlja25l
:::c3M9MCwgYmQ9MCkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlci5ncmlkKHJv
:::dz0zLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc3RpY2t5PSdldycsIHBhZHg9OCwgcGFkeT0oMiwgNikp
:::CgogICAgICAgICAgICAjIC0tLSBncnVwbzogZXN0aW1hY2nDs24gLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICBnZSA9
:::IHRrLkxhYmVsRnJhbWUobWFyY28sIHRleHQ9J0VzdGltYWNpw7NuJywgZm9udD1G
:::VUVOVEVfVUksCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9
:::J3NvbGlkJywgYmQ9MSkKICAgICAgICAgICAgZ2UuZ3JpZChyb3c9NSwgY29sdW1u
:::PTAsIHN0aWNreT0nZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydn
:::ZSddID0gZ2UKICAgICAgICAgICAgZ2UuY29sdW1uY29uZmlndXJlKDAsIHdlaWdo
:::dD0xKQogICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFjaW9uID0gdGsuTGFiZWwo
:::CiAgICAgICAgICAgICAgICBnZSwgdGV4dD0nSW50cm9kdWNlIHVuYSBVUkwgeSBw
:::dWxzYSBFc3RpbWFyLicsCiAgICAgICAgICAgICAgICBmb250PUZVRU5URV9VSSwg
:::YW5jaG9yPSd3JykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5ncmlk
:::KHJvdz0wLCBjb2x1bW49MCwgc3RpY2t5PSdldycsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIHBhZHk9NikKICAgICAgICAgICAg
:::c2VsZi5idG5fZXN0aW1hciA9IHNlbGYuX2JvdG9uKGdlLCAnRXN0aW1hciB0YW1h
:::bm8nLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5fYWNjaW9uX2VzdGltYXIpCiAgICAgICAgICAgIHNlbGYuYnRuX2VzdGlt
:::YXIuZ3JpZChyb3c9MCwgY29sdW1uPTEsIHN0aWNreT0nZScsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBwYWR4PTgsIGlwYWR5PTMpCgogICAgICAg
:::ICAgICAjIC0tLSBib3RvbmVzIGdyYW5kZXMgLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIHNlbGYuYnRuX2Rlc2Nh
:::cmdhciA9IHNlbGYuX2JvdG9uKG1hcmNvLCAnRGVzY2FyZ2FyIHkgY29udmVydGly
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c2VsZi5fYWNjaW9uX2Rlc2NhcmdhciwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZnVlbnRlPUZVRU5URV9CVE5fRywgYWx0bz0y
:::KQogICAgICAgICAgICBzZWxmLmJ0bl9kZXNjYXJnYXIuZ3JpZChyb3c9NiwgY29s
:::dW1uPTAsIHN0aWNreT0nZXcnLCBwYWR5PSg3LCA0KSkKICAgICAgICAgICAgc2Vs
:::Zi5idG5fY29tcHJvYmFyID0gc2VsZi5fYm90b24oCiAgICAgICAgICAgICAgICBt
:::YXJjbywgJ0NvbXByb2JhciBjYWxpZGFkIGRlIGxhIGNhcnBldGEnLAogICAgICAg
:::ICAgICAgICAgc2VsZi5fYWNjaW9uX2NvbXByb2JhciwgZnVlbnRlPUZVRU5URV9C
:::VE4pCiAgICAgICAgICAgIHNlbGYuYnRuX2NvbXByb2Jhci5ncmlkKHJvdz03LCBj
:::b2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9MykKCiAgICAgICAgICAgICMgLS0t
:::IGVzdGFkbyArIGJhcnJhIGRlIHByb2dyZXNvIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkbyA9IHRrLkxh
:::YmVsKG1hcmNvLCB0ZXh0PScnLCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgYW5jaG9yPSd3JykKICAgICAgICAg
:::ICAgc2VsZi5sYmxfZXN0YWRvLmdyaWQocm93PTgsIGNvbHVtbj0wLCBzdGlja3k9
:::J2V3JywgcGFkeT0oNCwgMCkpCiAgICAgICAgICAgIHNlbGYuYmFycmEgPSB0dGsu
:::UHJvZ3Jlc3NiYXIoCiAgICAgICAgICAgICAgICBtYXJjbywgbWF4aW11bT0xMDAs
:::IHN0eWxlPSdneC5Ib3Jpem9udGFsLlRQcm9ncmVzc2JhcicpCiAgICAgICAgICAg
:::IHNlbGYuYmFycmEuZ3JpZChyb3c9OSwgY29sdW1uPTAsIHN0aWNreT0nZXcnLCBw
:::YWR5PSgyLCA0KSkKCiAgICAgICAgICAgICMgLS0tIHJlZ2lzdHJvIChsb2cpIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAg
:::ICAgICAgIHNlbGYudHh0X2xvZyA9IFNjcm9sbGVkVGV4dChtYXJjbywgZm9udD1G
:::VUVOVEVfTE9HLCBoZWlnaHQ9MTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICByZWxpZWY9J2ZsYXQnLCBiZD0wLCB3cmFwPSd3b3JkJywK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHN0YXRlPSdk
:::aXNhYmxlZCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5ncmlkKHJvdz0xMCwg
:::Y29sdW1uPTAsIHN0aWNreT0nbnNldycpCiAgICAgICAgICAgIG1hcmNvLnJvd2Nv
:::bmZpZ3VyZSgxMCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZvciB0YWcsIGNvbmYg
:::aW4gKAogICAgICAgICAgICAgICAgICAgICgnaW5mbycsIHt9KSwKICAgICAgICAg
:::ICAgICAgICAgICAoJ2dyaXMnLCB7fSksCiAgICAgICAgICAgICAgICAgICAgKCd0
:::aXR1bG8nLCB7fSksCiAgICAgICAgICAgICAgICAgICAgKCdvaycsIHt9KSwKICAg
:::ICAgICAgICAgICAgICAgICAoJ2F2aXNvJywge30pLAogICAgICAgICAgICAgICAg
:::ICAgICgnZXJyb3InLCB7fSkpOgogICAgICAgICAgICAgICAgc2VsZi50eHRfbG9n
:::LnRhZ19jb25maWd1cmUodGFnLCBjb25mKQoKICAgICAgICAgICAgIyBzaW5jcm9u
:::aXphciB2YWxvcmVzIGd1YXJkYWRvcwogICAgICAgICAgICBmbXQgPSBBSlVTVEVT
:::LmdldCgnZm9ybWF0bycsICdBQUMnKQogICAgICAgICAgICBpZiBmbXQgbm90IGlu
:::IEZPUk1BVE9TOgogICAgICAgICAgICAgICAgZm10ID0gJ0FBQycKICAgICAgICAg
:::ICAgc2VsZi5jbWJfZm9ybWF0by5zZXQoRk9STUFUT1NbZm10XVsndGV4dG8nXSkK
:::ICAgICAgICAgICAgc2VsZi5fcmVjYXJnYXJfY2FsaWRhZGVzKGZtdCwgQUpVU1RF
:::Uy5nZXQoJ2NhbGlkYWQnKSkKICAgICAgICAgICAgIyB2Mi4yOTogUVVJVEFETyBl
:::bCBkZXNwbGVnYWJsZSBkZSBjb29raWVzIChzaSBlbiBhanVzdGVzLmpzb24KICAg
:::ICAgICAgICAgIyBxdWVkw7MgdW4gbmF2ZWdhZG9yIGd1YXJkYWRvIGRlIHZlcnNp
:::b25lcyBhbnRlcmlvcmVzLAogICAgICAgICAgICAjIF9hbnRpX2JvdCBsbyBzaWd1
:::ZSB1c2FuZG8gZW4gc2lsZW5jaW8pCiAgICAgICAgICAgICMgcmVnaXN0cmFyIGNv
:::bWJvYm94IHR0ayAoZWwgaW52ZW50YXJpbyBkZSBmdWVudGVzIGxvcyBzYWx0YSkK
:::ICAgICAgICAgICAgc2VsZi5fcmVnX2YgKz0gWyh3LCAndWknKSBmb3IgdyBpbgog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgKHNlbGYuY21iX3RlbWEsIHNlbGYu
:::Y21iX2Zvcm1hdG8sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5j
:::bWJfY2FsaWRhZCldCiAgICAgICAgICAgICMgdjIuMjY6IGludmVudGFyaW8gZGUg
:::ZnVlbnRlcyBkZSBsYSB2ZW50YW5hIHByaW5jaXBhbAogICAgICAgICAgICBzZWxm
:::Ll9yZWdpc3RyYXJfZnVlbnRlcygpCiAgICAgICAgICAgICMgdjIuMjc6IHJlY3Vw
:::ZXJhciBlbCBlc3RhZG8gZ3VhcmRhZG8gZGVsIGJ1c2NhZG9yCiAgICAgICAgICAg
:::IHNlbGYuX3Zlcl9idXNjYWRvcihub3QgQUpVU1RFUy5nZXQoJ2J1c2NhZG9yX29j
:::dWx0bycsIEZhbHNlKSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGVscGVycyB3aWRnZXRzCiAgICAg
:::ICAgZGVmIF9ib3RvbihzZWxmLCBwYWRyZSwgdGV4dG8sIGNtZCwgd2lkdGg9Tm9u
:::ZSwgZnVlbnRlPU5vbmUsCiAgICAgICAgICAgICAgICAgICBhbHRvPTEpOgogICAg
:::ICAgICAgICBpZiBmdWVudGUgaXMgTm9uZToKICAgICAgICAgICAgICAgIGZ1ZW50
:::ZSA9IHNlbGYuX2Z1KCdidG4nKQogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5f
:::dGVtYV9hY3R1YWxdCiAgICAgICAgICAgICMgdjIuMzE6IGxvcyBib3RvbmVzIG5h
:::Y2VuIFlBIGNvbiBzdSBwYWxldGEgY29tcGxldGEgZGVsIHRlbWEuCiAgICAgICAg
:::ICAgICMgQW50ZXMgc2UgY3JlYWJhbiBjb24gbG9zIGNvbG9yZXMgZGVsIHNpc3Rl
:::bWEgKGdyaXMgY2xhcm8pIHkKICAgICAgICAgICAgIyBkZXBlbmRpYW4gZGUgcXVl
:::IF9hcGxpY2FyX3RlbWEgcGFzYXJhIGRlc3B1ZXM6IGVuIGxhIHZlbnRhbmEKICAg
:::ICAgICAgICAgIyBkZSBPcGNpb25lcyBubyBwYXNhYmEsIHkgbG9zIGVubGFjZXMg
:::RW50ZXIvTGVhdmUgYSBtYW5vIGxvcwogICAgICAgICAgICAjIGRlamFiYW4gdGXD
:::sWlkb3MgZGVsIGNvbG9yIGRlbCB0ZW1hIHBhcmEgc2llbXByZSAoeSBjb24gbGEK
:::ICAgICAgICAgICAgIyBsZXRyYSBlbiBlbCBjb2xvciBkZWwgc2lzdGVtYTogbmVn
:::cm8gc29icmUgY2FzaSBuZWdybywgZWwKICAgICAgICAgICAgIyBib3RvbiDCq3Nl
:::IHF1ZWRhYmEgbmVncm/CuyBhbCBwYXNhciBlbCByYXTDs24pLgogICAgICAgICAg
:::ICBiID0gdGsuQnV0dG9uKHBhZHJlLCB0ZXh0PXRleHRvLCBjb21tYW5kPWNtZCwg
:::Zm9udD1mdWVudGUsCiAgICAgICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdm
:::bGF0JywgYmQ9MCwgY3Vyc29yPSdoYW5kMicsIGhlaWdodD1hbHRvLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgIGJnPXRbJ2JvdG9uJ10sIGZnPXRbJ2JvdG9uX3R4
:::dCddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWJhY2tncm91bmQ9
:::dFsnYm90b25fYWN0J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgYWN0aXZl
:::Zm9yZWdyb3VuZD10Wydib3Rvbl90eHQnXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBkaXNhYmxlZGZvcmVncm91bmQ9dFsndGV4dG8yJ10sIHRha2Vmb2N1cz0w
:::KQogICAgICAgICAgICBpZiB3aWR0aDoKICAgICAgICAgICAgICAgIGIuY29uZmln
:::dXJlKHdpZHRoPXdpZHRoKQogICAgICAgICAgICAjIHYyLjMxOiBTSU4gZW5sYWNl
:::cyA8RW50ZXI+LzxMZWF2ZT4gYSBtYW5vLiBFbCBwcm9waW8KICAgICAgICAgICAg
:::IyB0ay5CdXR0b24gbXVlc3RyYSBhY3RpdmViYWNrZ3JvdW5kIGFsIHBhc2FyIGVs
:::IHJhdMOzbiB5CiAgICAgICAgICAgICMgUkVTVEFVUkEgZWwgY29sb3Igbm9ybWFs
:::IGFsIHNhbGlyIChsbyBoYWNlIFRrLCBubyBzZSBvbHZpZGEKICAgICAgICAgICAg
:::IyBuaSBzZSBxdWVkYSBhIG1lZGlhcykuIExvcyBlbmxhY2VzIGEgbWFubyBkZSBh
:::bnRlcyBlcmFuIGxhCiAgICAgICAgICAgICMgY2F1c2EgZGUgcXVlIGxvcyBib3Rv
:::bmVzIMKrc2UgcXVlZGFyYW4gbmVncm9zwrsgdHJhcyBwYXNhcgogICAgICAgICAg
:::ICAjIGVsIHJhdMOzbiBwb3IgZW5jaW1hLgogICAgICAgICAgICBzZWxmLl9idG5z
:::LmFwcGVuZChiKQogICAgICAgICAgICByZXR1cm4gYgoKICAgICAgICBkZWYgX3Bv
:::bmVyX3BsYWNlaG9sZGVyKHNlbGYpOgogICAgICAgICAgICBpZiBub3Qgc2VsZi5l
:::bnRfdXJsLmdldCgpOgogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xk
:::ZXIgPSBUcnVlCiAgICAgICAgICAgICAgICBzZWxmLmVudF91cmwuaW5zZXJ0KDAs
:::IFBMQUNFSE9MREVSX1VSTCkKCiAgICAgICAgZGVmIF9saW1waWFyX3VybChzZWxm
:::KToKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAg
:::ICAgICAgICAgc2VsZi5lbnRfdXJsLmZvY3VzX3NldCgpCgogICAgICAgIGRlZiBf
:::cGVnYXJfdXJsKHNlbGYpOgogICAgICAgICAgICAiIiJ2Mi4xMjogcGVnYSBlbiBl
:::bCBjYW1wbyBsYSBVUkwgY29waWFkYSBhbCBwb3J0YXBhcGVsZXMuCiAgICAgICAg
:::ICAgIFNpIGVsIHBvcnRhcGFwZWxlcyB0cmFlIHRleHRvIGNvbiB1biBlbmxhY2Ug
:::ZGVudHJvIChwLiBlai4KICAgICAgICAgICAgJ21pcmEgZXN0byBodHRwczovLy4u
:::LicpLCBzZSBxdWVkYSBzb2xvIGNvbiBlbCBlbmxhY2UuIiIiCiAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgIHRleHRvID0gKHNlbGYuY2xpcGJvYXJkX2dl
:::dCgpIG9yICcnKS5zdHJpcCgpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246
:::CiAgICAgICAgICAgICAgICB0ZXh0byA9ICcnCiAgICAgICAgICAgIGlmIG5vdCB0
:::ZXh0bzoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnRWwgcG9ydGFwYXBlbGVz
:::IGVzdMOhIHZhY8OtbyBvIG5vIHRpZW5lIHRleHRvLicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICBtID0gcmUuc2VhcmNoKHInaHR0cHM/Oi8vW15ccyJcJ10rJywgdGV4
:::dG8sIHJlLkkpCiAgICAgICAgICAgIGlmIG06CiAgICAgICAgICAgICAgICB0ZXh0
:::byA9IG0uZ3JvdXAoMCkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgw
:::LCAnZW5kJykKICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmluc2VydCgwLCB0ZXh0
:::bykKICAgICAgICAgICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBGYWxzZQogICAg
:::ICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAg
:::ICBzZWxmLmVudF91cmwuZm9jdXNfc2V0KCkKCiAgICAgICAgZGVmIF9yZXNldF91
:::cmwoc2VsZik6CiAgICAgICAgICAgICIiIkRlamEgZWwgY2FtcG8gZGUgVVJMIHZh
:::Y8OtbyBjb24gc3UgcGxhY2Vob2xkZXIgKHRyYXMgdW4gw6l4aXRvKS4iIiIKICAg
:::ICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAnZW5kJykKICAgICAgICAg
:::ICAgc2VsZi5fZW5fcGxhY2Vob2xkZXIgPSBUcnVlCiAgICAgICAgICAgIHNlbGYu
:::X3BvbmVyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2Fy
:::X3BsYWNlaG9sZGVyKCkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0gYsO6c3F1ZWRhICh2Mi4yNikKICAgICAgICBkZWYgX3BvbmVy
:::X3BoX2J1c3Eoc2VsZik6CiAgICAgICAgICAgIGlmIG5vdCBzZWxmLmVudF9idXNx
:::LmdldCgpOgogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IFRydWUK
:::ICAgICAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuaW5zZXJ0KDAsIFBMQUNFSE9M
:::REVSX0JVU1EpCiAgICAgICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGhfYnVz
:::cSgpCgogICAgICAgIGRlZiBfcmVmcmVzY2FyX3BoX2J1c3Eoc2VsZik6CiAgICAg
:::ICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAgICAg
:::aWYgZ2V0YXR0cihzZWxmLCAnX2VuX3BoX2J1c3EnLCBGYWxzZSk6CiAgICAgICAg
:::ICAgICAgICBzZWxmLmVudF9idXNxLmNvbmZpZ3VyZShmZz10WydwbGFjZWhvbGRl
:::ciddKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgc2VsZi5lbnRf
:::YnVzcS5jb25maWd1cmUoZmc9dFsndGV4dG8nXSkKCiAgICAgICAgZGVmIF9saW1w
:::aWFyX2J1c3Eoc2VsZik6CiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuZGVsZXRl
:::KDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLl9lbl9waF9idXNxID0gRmFsc2UK
:::ICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2FyX3BoX2J1c3EoKQogICAgICAgICAg
:::ICBzZWxmLmVudF9idXNxLmZvY3VzX3NldCgpCgogICAgICAgICMgLS0tLS0tLS0t
:::LS0tLS0tLS0tLSBjb2xhcHNhciBlbCBidXNjYWRvciAodjIuMjcpCiAgICAgICAg
:::ZGVmIF92ZXJfYnVzY2Fkb3Ioc2VsZiwgdmlzaWJsZSk6CiAgICAgICAgICAgICIi
:::Ik11ZXN0cmEgdSBvY3VsdGEgZWwgZ3J1cG8gZGVsIGJ1c2NhZG9yIGRlIGNhbmNp
:::b25lcy4KICAgICAgICAgICAgZ3JpZF9yZW1vdmUgcmVjdWVyZGEgbGEgcG9zaWNp
:::b24sIGFzaSBxdWUgZ3JpZCgpIGxhIHJlc3RhdXJhCiAgICAgICAgICAgIHRhbCBj
:::dWFsIGFsIHZvbHZlciBhIG1vc3RyYXJsby4gRWwgZXN0YWRvIHNlIGd1YXJkYSBl
:::bgogICAgICAgICAgICBhanVzdGVzLmpzb24gKGJ1c2NhZG9yX29jdWx0bykuIiIi
:::CiAgICAgICAgICAgIGdiID0gc2VsZi5fd2cuZ2V0KCdnYicpCiAgICAgICAgICAg
:::IGlmIGdiIGlzIE5vbmU6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAg
:::ICAgaWYgdmlzaWJsZToKICAgICAgICAgICAgICAgIGdiLmdyaWQoKQogICAgICAg
:::ICAgICAgICAgc2VsZi5idG5fYnVzcV90b2dnbGUuY29uZmlndXJlKHRleHQ9J09j
:::dWx0YXIgYnVzY2Fkb3InKQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAg
:::ICAgZ2IuZ3JpZF9yZW1vdmUoKQogICAgICAgICAgICAgICAgc2VsZi5idG5fYnVz
:::cV90b2dnbGUuY29uZmlndXJlKHRleHQ9J01vc3RyYXIgYnVzY2Fkb3InKQoKICAg
:::ICAgICBkZWYgX2FsdGVybmFyX2J1c2NhZG9yKHNlbGYpOgogICAgICAgICAgICBv
:::Y3VsdGFyID0gbm90IGJvb2woQUpVU1RFUy5nZXQoJ2J1c2NhZG9yX29jdWx0bycs
:::IEZhbHNlKSkKICAgICAgICAgICAgQUpVU1RFU1snYnVzY2Fkb3Jfb2N1bHRvJ10g
:::PSBvY3VsdGFyCiAgICAgICAgICAgIGd1YXJkYXJfYWp1c3RlcygpCiAgICAgICAg
:::ICAgIHNlbGYuX3Zlcl9idXNjYWRvcihub3Qgb2N1bHRhcikKCiAgICAgICAgZGVm
:::IF9vbl9idXNxX2luKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBpZiBnZXRh
:::dHRyKHNlbGYsICdfZW5fcGhfYnVzcScsIEZhbHNlKToKICAgICAgICAgICAgICAg
:::IHNlbGYuZW50X2J1c3EuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICAgICAg
:::c2VsZi5fZW5fcGhfYnVzcSA9IEZhbHNlCiAgICAgICAgICAgICAgICBzZWxmLl9y
:::ZWZyZXNjYXJfcGhfYnVzcSgpCgogICAgICAgIGRlZiBfb25fYnVzcV9vdXQoc2Vs
:::ZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGlmIG5vdCBzZWxmLmVudF9idXNxLmdl
:::dCgpOgogICAgICAgICAgICAgICAgc2VsZi5fZW5fcGhfYnVzcSA9IFRydWUKICAg
:::ICAgICAgICAgICAgIHNlbGYuX3BvbmVyX3BoX2J1c3EoKQoKICAgICAgICBkZWYg
:::X2J1c3F1ZWRhX3ZhbGlkYShzZWxmKToKICAgICAgICAgICAgaWYgZ2V0YXR0cihz
:::ZWxmLCAnX2VuX3BoX2J1c3EnLCBGYWxzZSk6CiAgICAgICAgICAgICAgICBzZWxm
:::Ll9sb2coJ0VzY3JpYmUgYW50ZXMgZWwgbm9tYnJlIGRlIGxhIGNhbmNpw7NuIGEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICdidXNjYXIuJywgJ2F2aXNvJykK
:::ICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAgICAgICAgIHEgPSBzZWxm
:::LmVudF9idXNxLmdldCgpLnN0cmlwKCkKICAgICAgICAgICAgaWYgbm90IHE6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coJ0xhIGLDunNxdWVkYSBlc3TDoSB2YWPD
:::rWEuJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIHJldHVybiBOb25lCiAgICAg
:::ICAgICAgIHJldHVybiBxCgogICAgICAgIGRlZiBfYWNjaW9uX2J1c2NhcihzZWxm
:::KToKICAgICAgICAgICAgcSA9IHNlbGYuX2J1c3F1ZWRhX3ZhbGlkYSgpCiAgICAg
:::ICAgICAgIGlmIG5vdCBxOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgIHNlbGYuX2d1YXJkYXIoKQogICAgICAgICAgICAjIHYyLjMwOiBsYSBidXNx
:::dWVkYSB2dWVsdmUgYSBuZWNlc2l0YXIgeXQtZGxwIChlcyBsYSBidXNxdWVkYQog
:::ICAgICAgICAgICAjIEVYQUNUQSBkZSBsYSB2Mi4yNzogdmlhIHdlYiBkZSBNdXNp
:::Yywgbm8gbGEgQVBJIGludGVybmEpCiAgICAgICAgICAgIGlmIFlUX0RMUCBpcyBO
:::b25lOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCd5dC1kbHAgbm8gZXN0w6Eg
:::aW5zdGFsYWRvLiBFamVjdXRhIGVsICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnaW5zdGFsYWRvciBwYXJhIGluc3RhbGFybG8uJywgJ2Vycm9yJykKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYu
:::X2hpbG9fYnVzY2FyLCB7J3EnOiBxfSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnQnVzY2FuZG8gZW4gWW91VHViZSBNdXNpYy4uLicsICdidXNxdWVkYScpCgog
:::ICAgICAgIGRlZiBfaGlsb19idXNjYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAg
:::IiIidjIuMzA6IGxhIGJ1c3F1ZWRhIHZ1ZWx2ZSBhIHNlciBFWEFDVEFNRU5URSBs
:::YSBkZSBsYSB2Mi4yNywKICAgICAgICAgICAgbGEgcXVlIGVsIHVzdWFyaW8gZGlv
:::IHBvciBidWVuYSAobGFzIHJ1dGFzIHJhcGlkYXMgcG9yIGxhIEFQSQogICAgICAg
:::ICAgICBpbnRlcm5hIGRlIGxhIHYyLjI4LzI5IHRyYWlhbiByZXN1bHRhZG9zIHF1
:::ZSBubyBlcmFuIGxvcyBkZQogICAgICAgICAgICBNdXNpYykuIEJ1c2NhIENBTkNJ
:::T05FUyBlbiBZb3VUdWJlIE11c2ljIChtdXNpYy55b3V0dWJlLmNvbQogICAgICAg
:::ICAgICBjb24gZWwgZmlsdHJvIG9maWNpYWwgwqtDYW5jaW9uZXPCuywgdW5hIHNv
:::bGEgcGV0aWNpb24gcGxhbmEgZGUKICAgICAgICAgICAgeXQtZGxwKSB5IHB1Ymxp
:::Y2EgKCdyZXN1bHRhZG9zJywgaXRlbXMsIGNvbnN1bHRhKS4gU2kgTXVzaWMKICAg
:::ICAgICAgICAgbm8gcmVzcG9uZGUgbyBubyB0cmFlIG5hZGEsIHJlaW50ZW50YSBl
:::biBZb3VUdWJlICh5dHNlYXJjaCkKICAgICAgICAgICAgcGFyYSBubyBkZWphciBh
:::bCB1c3VhcmlvIHNpbiByZXN1bHRhZG9zLgogICAgICAgICAgICBJTVBPUlRBTlRF
:::OiBTSUVNUFJFIHRlcm1pbmEgcG9uaWVuZG8gKCdmaW4nLCdidXNxdWVkYScsLi4u
:::KQogICAgICAgICAgICBlbiBsYSBjb2xhIChnYXJhbnRpYSBkZSBsYSB2Mi4yODog
:::c2luIGVzZSAnZmluJyBsb3MgYm90b25lcwogICAgICAgICAgICBkZSBidXNxdWVk
:::YSBxdWVkYXJpYW4gYmxvcXVlYWRvcyBwYXJhIHNpZW1wcmUpLiIiIgogICAgICAg
:::ICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9
:::J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkp
:::CgogICAgICAgICAgICBxID0gc3RyKGNmZ1sncSddKQogICAgICAgICAgICBvID0g
:::eydxdWlldCc6IFRydWUsICdub193YXJuaW5ncyc6IFRydWUsCiAgICAgICAgICAg
:::ICAgICAgJ2V4dHJhY3RfZmxhdCc6IFRydWUsICdzb2NrZXRfdGltZW91dCc6IDMw
:::LAogICAgICAgICAgICAgICAgICdsb2dnZXInOiBSRUdJU1RSTywgJ3NraXBfZG93
:::bmxvYWQnOiBUcnVlfQogICAgICAgICAgICBfYW50aV9ib3QobykKICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgaXRlbXMgPSBbXQogICAgICAgICAgICAg
:::ICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGxvZygnQnVzY2FuZG8gwqsnICsg
:::cVs6NjBdICsgJ8K7IGVuIFlvdVR1YmUgTXVzaWMuLi4nLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAnZ3JpcycpCiAgICAgICAgICAgICAgICAgICAgdXJsX20gPSAo
:::J2h0dHBzOi8vbXVzaWMueW91dHViZS5jb20vc2VhcmNoP3E9JwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICsgcXVvdGVfcGx1cyhxKSArICcmc3A9JyArIFNQ
:::X0NBTkNJT05FU19ZVE0pCiAgICAgICAgICAgICAgICAgICAgd2l0aCBZVF9ETFAu
:::WW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgICAgICAgICAgaW5m
:::byA9IHlkbC5leHRyYWN0X2luZm8odXJsX20sIGRvd25sb2FkPUZhbHNlKQogICAg
:::ICAgICAgICAgICAgICAgIGl0ZW1zID0gX2l0ZW1zX2RlX2J1c3F1ZWRhKGluZm8p
:::CiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAg
:::ICAgICAgICAgICAgbG9nKCdZb3VUdWJlIE11c2ljIG5vIHJlc3BvbmRpw7MgKCcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgKyBzZWxmLl9tc2dfZXJyb3IoZSlbOjkw
:::XSArICcpLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICBpZiBub3QgaXRlbXM6
:::CiAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ1BydWVibyBsYSBiw7pzcXVlZGEgZW4gWW91VHViZS4uLicsICdncmlz
:::JykKICAgICAgICAgICAgICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHViZURM
:::KG8pIGFzIHlkbDoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGluZm8gPSB5
:::ZGwuZXh0cmFjdF9pbmZvKCd5dHNlYXJjaDEyOicgKyBxLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZG93bmxvYWQ9
:::RmFsc2UpCiAgICAgICAgICAgICAgICAgICAgICAgIGl0ZW1zID0gX2l0ZW1zX2Rl
:::X2J1c3F1ZWRhKGluZm8pCiAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2Vw
:::dGlvbiBhcyBlOgogICAgICAgICAgICAgICAgICAgICAgICBsb2coJ0xhIGLDunNx
:::dWVkYSBmYWxsw7M6ICcgKyBzZWxmLl9tc2dfZXJyb3IoZSksCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgICAg
:::ICBpZiBfZXNfYmxvcXVlb19ib3Qoc3RyKGUpKToKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGxvZygnWW91VHViZSBwaWRpw7MgdmVyaWZpY2FjacOzbiBhIGxh
:::ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYsO6c3F1ZWRhOiBl
:::c3BlcmEgdW5vcyBtaW51dG9zIHkgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICd2dWVsdmUgYSBpbnRlbnRhcmxvLicsICdncmlzJykKICAgICAgICAg
:::ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgIyB2Mi4yNzogcmVsbGVu
:::YXIgZWwgY2FuYWwgcXVlIGxhIGLDunNxdWVkYSBwbGFuYSBkZQogICAgICAgICAg
:::ICAgICAgICAgICMgTXVzaWMgbm8gdHJhZSAob2VtYmVkIHDDumJsaWNvLCBlbiBw
:::YXJhbGVsbywKICAgICAgICAgICAgICAgICAgICAjIGJlc3QtZWZmb3J0OiBzaSBm
:::YWxsYSwgbGEgZmlsYSBxdWVkYSBjb24gwqvigJTCuykKICAgICAgICAgICAgICAg
:::ICAgICBpZiBhbnkobm90IGl0WydjYW5hbCddIGZvciBpdCBpbiBpdGVtcyk6CiAg
:::ICAgICAgICAgICAgICAgICAgICAgIF9jb21wbGV0YXJfY2FuYWxlcyhpdGVtc1s6
:::MTJdKQogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdyZXN1bHRhZG9zJywgaXRl
:::bXNbOjEyXSwgcSkpCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZTog
:::ICMgbmFkYSBkZWJlIGRlamFyIGxhIFVJIGNvbGdhZGEKICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsICdFcnJv
:::ciBpbmVzcGVyYWRvIGVuIGxhIGLDunNxdWVkYTogJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICArIHNlbGYuX21zZ19lcnJvcihlKSwgJ2Vycm9yJykpCiAg
:::ICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdyZXN1bHRhZG9zJywgW10sIHEp
:::KQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAg
:::ICAgICAgICBwYXNzCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ2ZpbicsICdidXNxdWVkYScsIFRydWUsICcnKSkKCiAgICAg
:::ICAgZGVmIF9tb3N0cmFyX3Jlc3VsdGFkb3Moc2VsZiwgaXRlbXMsIGNvbnN1bHRh
:::KToKICAgICAgICAgICAgIyB2Mi4yNzogc2kgZWwgYnVzY2Fkb3IgZXN0YWJhIGNv
:::bGFwc2Fkbywgc2UgdnVlbHZlIGEgbW9zdHJhcgogICAgICAgICAgICBpZiBpdGVt
:::cyBhbmQgQUpVU1RFUy5nZXQoJ2J1c2NhZG9yX29jdWx0bycpOgogICAgICAgICAg
:::ICAgICAgQUpVU1RFU1snYnVzY2Fkb3Jfb2N1bHRvJ10gPSBGYWxzZQogICAgICAg
:::ICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAgICAgICAgIHNlbGYu
:::X3Zlcl9idXNjYWRvcihUcnVlKQogICAgICAgICAgICBzZWxmLl9yZXN1bHRhZG9z
:::X2J1c3EgPSBpdGVtcwogICAgICAgICAgICBzZWxmLnRydl9idXNxLmRlbGV0ZSgq
:::c2VsZi50cnZfYnVzcS5nZXRfY2hpbGRyZW4oKSkKICAgICAgICAgICAgZm9yIGks
:::IGl0IGluIGVudW1lcmF0ZShpdGVtcyk6CiAgICAgICAgICAgICAgICBkdXIgPSBm
:::bXRfdGllbShpdFsnZHVyJ10pIGlmIGl0LmdldCgnZHVyJykgZWxzZSAn4oCUJwog
:::ICAgICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5pbnNlcnQoJycsICdlbmQnLCBp
:::aWQ9c3RyKGkpLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::dmFsdWVzPShpdC5nZXQoJ3RpdHVsbycsICc/JyksCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGl0LmdldCgnY2FuYWwnKSBvciAn
:::4oCUJywgZHVyKSkKICAgICAgICAgICAgaWYgaXRlbXM6CiAgICAgICAgICAgICAg
:::ICBzZWxmLl9sb2coZid7bGVuKGl0ZW1zKX0gcmVzdWx0YWRvcyBwYXJhIMKre2Nv
:::bnN1bHRhfcK7OiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ3NlbGVjY2lv
:::bmEgdW5hIChvIHZhcmlhcyBjb24gQ3RybCtjbGljKSB5ICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAncHVsc2EgwqtEZXNjYXJnYXIgc2VsZWNjaW9uYWRhc8K7
:::LiBEb2JsZSBjbGljICcKICAgICAgICAgICAgICAgICAgICAgICAgICAncG9uZSBs
:::YSBVUkwgYXJyaWJhIHkgTUFOVMOJTiBlbCBjbGljIDMgcyAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ3NvYnJlIHVuYSBmaWxhIHBhcmEgYWJyaXJsYSBlbiB0
:::dSBuYXZlZ2Fkb3IuJywKICAgICAgICAgICAgICAgICAgICAgICAgICAnb2snKQog
:::ICAgICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5zZWxlY3Rpb25fc2V0KCcwJykK
:::ICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnU2lu
:::IHJlc3VsdGFkb3MuIFBydWViYSBjb24gb3RyYXMgcGFsYWJyYXMuJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQoKICAgICAgICBkZWYgX2ZpbGFz
:::X3NlbGVjY2lvbmFkYXMoc2VsZik6CiAgICAgICAgICAgICIiIlVSTHMgZGUgbGFz
:::IGZpbGFzIGVsZWdpZGFzIGRlbCBhcmJvbCBkZSBidXNxdWVkYS4iIiIKICAgICAg
:::ICAgICAgdXJscyA9IFtdCiAgICAgICAgICAgIGZvciBpaWQgaW4gc2VsZi50cnZf
:::YnVzcS5zZWxlY3Rpb24oKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgICAgICB1cmxzLmFwcGVuZChzZWxmLl9yZXN1bHRhZG9zX2J1c3FbaW50
:::KGlpZCldWyd1cmwnXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCAoS2V5RXJyb3Is
:::IEluZGV4RXJyb3IsIFZhbHVlRXJyb3IpOgogICAgICAgICAgICAgICAgICAgIHBh
:::c3MKICAgICAgICAgICAgcmV0dXJuIHVybHMKCiAgICAgICAgZGVmIF9hY2Npb25f
:::ZGVzY19zZWxlY2Npb24oc2VsZik6CiAgICAgICAgICAgIHVybHMgPSBzZWxmLl9m
:::aWxhc19zZWxlY2Npb25hZGFzKCkKICAgICAgICAgICAgaWYgbm90IHVybHM6CiAg
:::ICAgICAgICAgICAgICBzZWxmLl9sb2coJ1NlbGVjY2lvbmEgYW50ZXMgdW5hIGNh
:::bmNpw7NuIGRlIGxhIGxpc3RhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::KEN0cmwrY2xpYyBwYXJhIHZhcmlhcykuJywgJ2F2aXNvJykKICAgICAgICAgICAg
:::ICAgIHJldHVybgogICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAgICAgICAg
:::ICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2co
:::J3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEgZWwgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICdpbnN0YWxhZG9yIHBhcmEgaW5zdGFsYXJsby4n
:::LCAnZXJyb3InKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIG4g
:::PSBsZW4odXJscykKICAgICAgICAgICAgc2VsZi5faW5pY2lhcihzZWxmLl9oaWxv
:::X2Rlc2Nhcmdhciwgeydsb3RlJzogdXJsc30sCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgZidEZXNjYXJnYW5kbyB7bn0gY2FuY2nDs24oZXMpIGRlIGxhIGLDunNx
:::dWVkYS4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2Rlc2NhcmdhJykK
:::CiAgICAgICAgZGVmIF9hY2Npb25fdXNhcl9yZXN1bHRhZG8oc2VsZiwgX2U9Tm9u
:::ZSk6CiAgICAgICAgICAgIHNlbCA9IHNlbGYudHJ2X2J1c3Euc2VsZWN0aW9uKCkK
:::ICAgICAgICAgICAgaWYgbm90IHNlbDoKICAgICAgICAgICAgICAgIHNlbGYuX2xv
:::ZygnU2VsZWNjaW9uYSB1bmEgY2FuY2nDs24gZGUgbGEgbGlzdGEgcHJpbWVyby4n
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAg
:::ICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgaXQg
:::PSBzZWxmLl9yZXN1bHRhZG9zX2J1c3FbaW50KHNlbFswXSldCiAgICAgICAgICAg
:::IGV4Y2VwdCAoS2V5RXJyb3IsIEluZGV4RXJyb3IsIFZhbHVlRXJyb3IpOgogICAg
:::ICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5kZWxl
:::dGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5pbnNlcnQoMCwg
:::aXRbJ3VybCddKQogICAgICAgICAgICBzZWxmLl9lbl9wbGFjZWhvbGRlciA9IEZh
:::bHNlCiAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigpCiAg
:::ICAgICAgICAgIHNlbGYuX2xvZygnVVJMIHB1ZXN0YTogJyArIHN0cihpdC5nZXQo
:::J3RpdHVsbycpIG9yICcnKSwgJ2dyaXMnKQoKICAgICAgICBkZWYgX29uX2RvYmxl
:::X2NsaWNrX3JlcyhzZWxmLCBfZT1Ob25lKToKICAgICAgICAgICAgc2VsZi5fYWNj
:::aW9uX3VzYXJfcmVzdWx0YWRvKCkKCiAgICAgICAgIyAtLS0tLS0tLSBtYW50ZW5l
:::ciBlbCBjbGljIDMgcyAtPiBhYnJpciBlbiBlbCBuYXZlZ2Fkb3IgKHYyLjI4KQog
:::ICAgICAgIGRlZiBfb25fcHJlc3NfcmVzKHNlbGYsIGUpOgogICAgICAgICAgICAi
:::IiJDbGljayBpenF1aWVyZG8gUFVMU0FETyBzb2JyZSB1bmEgZmlsYTogYXJyYW5j
:::YSBsYSBjdWVudGEKICAgICAgICAgICAgYXRyYXMgZGUgMyBzLiBBbCBzb2x0YXIg
:::YW50ZXMgZGUgdGllbXBvIHNlIGNhbmNlbGEuIiIiCiAgICAgICAgICAgIHNlbGYu
:::X2NhbmNlbGFyX21hbnRlbmVyKCkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgIyBpZGVudGlmeSgncmVnaW9uJywgLi4uKSBkZXZ1ZWx2ZSBlbCBURVhU
:::TyAnY2VsbCcvJ2hlYWRpbmcnCiAgICAgICAgICAgICAgICByZWdpb24gPSBzZWxm
:::LnRydl9idXNxLmlkZW50aWZ5KCdyZWdpb24nLCBlLngsIGUueSkKICAgICAgICAg
:::ICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICBpaWQgPSBzZWxmLnRydl9idXNxLmlkZW50aWZ5X3JvdyhlLnkpCiAg
:::ICAgICAgICAgIGlmIHJlZ2lvbiAhPSAnY2VsbCcgb3Igbm90IGlpZDoKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAg
:::ICBpdCA9IHNlbGYuX3Jlc3VsdGFkb3NfYnVzcVtpbnQoaWlkKV0KICAgICAgICAg
:::ICAgZXhjZXB0IChLZXlFcnJvciwgSW5kZXhFcnJvciwgVmFsdWVFcnJvcik6CiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgdXJsID0gc3RyKGl0Lmdl
:::dCgndXJsJykgb3IgJycpCiAgICAgICAgICAgIGlmIG5vdCB1cmwuc3RhcnRzd2l0
:::aCgnaHR0cCcpOgogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNl
:::bGYuX2hvbGRfaWlkID0gaWlkCiAgICAgICAgICAgIHNlbGYuX2hvbGRfdXJsID0g
:::dXJsCiAgICAgICAgICAgIHNlbGYuX2hvbGRfdGl0dWxvID0gc3RyKGl0LmdldCgn
:::dGl0dWxvJykgb3IgJycpCiAgICAgICAgICAgIHNlbGYuX2hvbGRfbXMgPSAwCiAg
:::ICAgICAgICAgICMgdjIuMjk6IGVsIG9iamV0aXZvIGRlIDMgcyBzZSBtaWRlIGVu
:::IFJFTE9KIFJFQUwgKG1vbm90w7NuaWNvKToKICAgICAgICAgICAgIyBzaSBsYSBp
:::bnRlcmZheiB2YSBjYXJnYWRhIHkgbG9zIHRpY3MgbGxlZ2FuIHRhcmRlLCBsYSBi
:::YXJyYQogICAgICAgICAgICAjIHNlIGRpYnVqYSBzZWfDum4gZWwgdGllbXBvIHJl
:::YWxtZW50ZSBwYXNhZG8geSBsYSBjYW5jacOzbiBzZQogICAgICAgICAgICAjIGFi
:::cmUgYSBsb3MgMyBzIGRlIHZlcmRhZCwgbm8gYSBsb3MgNjAgdGljcwogICAgICAg
:::ICAgICBzZWxmLl9ob2xkX2luaSA9IHRpbWUubW9ub3RvbmljKCkKICAgICAgICAg
:::ICAgc2VsZi5faG9sZF9xdWVkYW5fdWx0ID0gTm9uZQogICAgICAgICAgICBzZWxm
:::Ll9ob2xkX2FjdGl2byA9IFRydWUKICAgICAgICAgICAgIyB2Mi4yOTogYmFycmEg
:::ZGUgcHJvZ3Jlc28gRU5DSU1BIGRlIGxhIGZpbGEgcHVsc2FkYSwgZGVsCiAgICAg
:::ICAgICAgICMgY29sb3IgZGVsIHRlbWEgKG5lZ3JvIGNsYXJvIC8gYmxhbmNvIG9z
:::Y3VybyAvIHJvam8gQWxhbnMpLAogICAgICAgICAgICAjIHF1ZSBjcmVjZSBoYXN0
:::YSBlbCBhbmNobyBkZSBsYSBmaWxhIGVuIGxvcyAzIHMKICAgICAgICAgICAgc2Vs
:::Zi5faG9sZF9iYXJfdyA9IE5vbmUKICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgYmJveCA9IHNlbGYudHJ2X2J1c3EuYmJveChpaWQpICAjICh4LCB5LCBh
:::bmNobywgYWx0bykKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgIGJib3ggPSBOb25lCiAgICAgICAgICAgIGlmIGJib3ggYW5kIGxl
:::bihiYm94KSA9PSA0OgogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9iYXJfdyA9
:::IGludChiYm94WzJdKQogICAgICAgICAgICAgICAgIyBqdXN0byBFTkNJTUEgZGUg
:::bGEgZmlsYSAoYm9yZGUgc3VwZXJpb3IpOiBhc8OtIGVsIGNvbG9yCiAgICAgICAg
:::ICAgICAgICAjIGRlbCB0ZW1hIGNvbnRyYXN0YSBjb24gZWwgZm9uZG8gZW4gbG9z
:::IHRyZXMgdGVtYXMgKGVuCiAgICAgICAgICAgICAgICAjIEFsYW5zIFRvdWNoIGxh
:::IGZpbGEgc2VsZWNjaW9uYWRhIHlhIGVzIHJvamEgeSB1bmEgYmFycmEKICAgICAg
:::ICAgICAgICAgICMgc3VwZXJwdWVzdGEgc2UgY2FtdWZsYXLDrWEpCiAgICAgICAg
:::ICAgICAgICBzZWxmLl9tb3N0cmFyX2JhcnJhKGludChiYm94WzFdKSAtIDQpCiAg
:::ICAgICAgICAgIHNlbGYuX2hvbGRfYWZ0ZXIgPSBzZWxmLmFmdGVyKDUwLCBzZWxm
:::Ll9tYW50ZW5lcl90aWMpCgogICAgICAgIGRlZiBfY29sb3JfYmFycmFfaG9sZChz
:::ZWxmKToKICAgICAgICAgICAgIiIiQ29sb3IgZGUgbGEgYmFycmEgZGVsIMKrbWFu
:::dGVuZXIgY2xpY8K7IHNlZ8O6biBlbCB0ZW1hLiIiIgogICAgICAgICAgICB0ID0g
:::VEVNQVNbc2VsZi5fdGVtYV9hY3R1YWxdCiAgICAgICAgICAgIHJldHVybiB0Lmdl
:::dCgnYmFycmFfaG9sZCcpIG9yIHRbJ2FjZW50byddCgogICAgICAgIGRlZiBfbW9z
:::dHJhcl9iYXJyYShzZWxmLCB5KToKICAgICAgICAgICAgIiIiQ29sb2NhIGxhIGJh
:::cnJhIChhIDAgcHggZGUgYW5jaG8pIHNvYnJlIGVsIGJvcmRlIHN1cGVyaW9yCiAg
:::ICAgICAgICAgIGRlIGxhIGZpbGEgcHVsc2FkYS4iIiIKICAgICAgICAgICAgaWYg
:::c2VsZi5faG9sZF9iYXIgaXMgTm9uZToKICAgICAgICAgICAgICAgIHNlbGYuX2hv
:::bGRfYmFyID0gdGsuQ2FudmFzKHNlbGYudHJ2X2J1c3EsIGhpZ2hsaWdodHRoaWNr
:::bmVzcz0wLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgYmQ9MCkKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgc2VsZi5f
:::aG9sZF9iYXIuY29uZmlndXJlKGJnPXNlbGYuX2NvbG9yX2JhcnJhX2hvbGQoKSkK
:::ICAgICAgICAgICAgICAgIHNlbGYuX2hvbGRfYmFyLnBsYWNlKHg9MCwgeT1tYXgo
:::MCwgeSksIHdpZHRoPTAsIGhlaWdodD00KQogICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgc2VsZi5faG9sZF9iYXIgPSBOb25lCgog
:::ICAgICAgIGRlZiBfb2N1bHRhcl9iYXJyYShzZWxmKToKICAgICAgICAgICAgaWYg
:::c2VsZi5faG9sZF9iYXIgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICAgICAgc2VsZi5faG9sZF9iYXIucGxhY2VfZm9yZ2V0
:::KCkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAg
:::ICAgICAgICAgcGFzcwoKICAgICAgICBkZWYgX21hbnRlbmVyX3RpYyhzZWxmKToK
:::ICAgICAgICAgICAgIiIiVW4gdGljIGNhZGEgNTAgbXMgbWllbnRyYXMgZWwgY2xp
:::YyBzaWd1ZSBwdWxzYWRvOiBsYSBiYXJyYQogICAgICAgICAgICBjcmVjZSBzb2Jy
:::ZSBsYSBmaWxhIHkgYWwgbGxlZ2FyIGEgbG9zIDMgcyAobWVkaWRvcyBlbiByZWxv
:::agogICAgICAgICAgICByZWFsLCBubyBlbiBuw7ptZXJvIGRlIHRpY3MpIHNlIGFi
:::cmUgbGEgVVJMLiIiIgogICAgICAgICAgICBzZWxmLl9ob2xkX2FmdGVyID0gTm9u
:::ZQogICAgICAgICAgICBpZiBub3Qgc2VsZi5faG9sZF9hY3Rpdm86CiAgICAgICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2VsZi5faG9sZF9tcyA9IGludCgo
:::dGltZS5tb25vdG9uaWMoKSAtIHNlbGYuX2hvbGRfaW5pKSAqIDEwMDApCiAgICAg
:::ICAgICAgIGlmIHNlbGYuX2hvbGRfYmFyIGlzIG5vdCBOb25lIGFuZCBzZWxmLl9o
:::b2xkX2Jhcl93OgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAg
:::ICAgIGFuY2hvID0gaW50KHNlbGYuX2hvbGRfYmFyX3cgKgogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgIG1pbigxLjAsIHNlbGYuX2hvbGRfbXMgLyAzMDAw
:::LjApKQogICAgICAgICAgICAgICAgICAgIHNlbGYuX2hvbGRfYmFyLnBsYWNlKHdp
:::ZHRoPWFuY2hvLCBoZWlnaHQ9NCkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb246CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBpZiBz
:::ZWxmLl9ob2xkX21zID49IDMwMDA6CiAgICAgICAgICAgICAgICBzZWxmLl9ob2xk
:::X2FjdGl2byA9IEZhbHNlCiAgICAgICAgICAgICAgICBzZWxmLl9vY3VsdGFyX2Jh
:::cnJhKCkKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB3
:::ZWJicm93c2VyLm9wZW5fbmV3X3RhYihzZWxmLl9ob2xkX3VybCkKICAgICAgICAg
:::ICAgICAgIGV4Y2VwdCBFeGNlcHRpb24gYXMgZXg6CiAgICAgICAgICAgICAgICAg
:::ICAgc2VsZi5fbG9nKCdObyBzZSBwdWRvIGFicmlyIGVsIG5hdmVnYWRvcjogJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICArIHNlbGYuX21zZ19lcnJvcihl
:::eCksICdhdmlzbycpCiAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRv
:::LmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQogICAgICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0
:::ZXh0PSdBYmllcnRhIGVuIGVsIG5hdmVnYWRvci4nKQogICAgICAgICAgICAgICAg
:::c2VsZi5fbG9nKCdBYmllcnRhIGVuIHR1IG5hdmVnYWRvcjogJyArIHNlbGYuX2hv
:::bGRfdGl0dWxvLAogICAgICAgICAgICAgICAgICAgICAgICAgICdvaycpCiAgICAg
:::ICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgcXVlZGFuID0gbWF4KDEsICgz
:::MDAwIC0gc2VsZi5faG9sZF9tcyArIDk5OSkgLy8gMTAwMCkKICAgICAgICAgICAg
:::aWYgcXVlZGFuICE9IHNlbGYuX2hvbGRfcXVlZGFuX3VsdDoKICAgICAgICAgICAg
:::ICAgIHNlbGYuX2hvbGRfcXVlZGFuX3VsdCA9IHF1ZWRhbgogICAgICAgICAgICAg
:::ICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgICAg
:::ICB0ZXh0PSdTaWd1ZSBwdWxzYW5kby4uLiBzZSBhYnJlIGVuIGVsIG5hdmVnYWRv
:::ciBlbiAnCiAgICAgICAgICAgICAgICAgICAgICAgICArIHN0cihxdWVkYW4pICsg
:::JyBzJykKICAgICAgICAgICAgc2VsZi5faG9sZF9hZnRlciA9IHNlbGYuYWZ0ZXIo
:::NTAsIHNlbGYuX21hbnRlbmVyX3RpYykKCiAgICAgICAgZGVmIF9jYW5jZWxhcl9t
:::YW50ZW5lcihzZWxmKToKICAgICAgICAgICAgaWYgc2VsZi5faG9sZF9hZnRlciBp
:::cyBub3QgTm9uZToKICAgICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAg
:::ICAgICBzZWxmLmFmdGVyX2NhbmNlbChzZWxmLl9ob2xkX2FmdGVyKQogICAgICAg
:::ICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBw
:::YXNzCiAgICAgICAgICAgICAgICBzZWxmLl9ob2xkX2FmdGVyID0gTm9uZQogICAg
:::ICAgICAgICAgICAgIyBzZSBzb2x0byBhbnRlcyBkZSBsb3MgMyBzOiBkZXZvbHZl
:::ciBlbCBlc3RhZG8KICAgICAgICAgICAgICAgIGlmIG5vdCBzZWxmLl9vY3VwYWRv
:::OgogICAgICAgICAgICAgICAgICAgIHNlbGYubGJsX2VzdGFkby5jb25maWd1cmUo
:::dGV4dD0nTGlzdG8uJykKICAgICAgICAgICAgc2VsZi5faG9sZF9hY3Rpdm8gPSBG
:::YWxzZQogICAgICAgICAgICBzZWxmLl9vY3VsdGFyX2JhcnJhKCkgICAjIHYyLjI5
:::OiBxdWl0YXIgbGEgYmFycmEKICAgICAgICAgICAgc2VsZi5faG9sZF9tcyA9IDAK
:::ICAgICAgICAgICAgc2VsZi5faG9sZF9xdWVkYW5fdWx0ID0gTm9uZQoKICAgICAg
:::ICBkZWYgX29uX3JlbGVhc2VfcmVzKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAg
:::ICBzZWxmLl9jYW5jZWxhcl9tYW50ZW5lcigpCgogICAgICAgIGRlZiBfb25fbW90
:::aW9uX3JlcyhzZWxmLCBlKToKICAgICAgICAgICAgIyBzaSBlbCBkZWRvIHNlIGRl
:::c2xpemEgYSBPVFJBIGZpbGEsIHNlIGNhbmNlbGE7IG1vdmVyc2UKICAgICAgICAg
:::ICAgIyBkZW50cm8gZGUgbGEgbWlzbWEgZmlsYSBubyByb21wZSBsYSBjdWVudGEK
:::ICAgICAgICAgICAgaWYgc2VsZi5faG9sZF9hY3Rpdm8gYW5kIHNlbGYuX2hvbGRf
:::aWlkOgogICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAgIGlm
:::IHNlbGYudHJ2X2J1c3EuaWRlbnRpZnlfcm93KGUueSkgIT0gc2VsZi5faG9sZF9p
:::aWQ6CiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2NhbmNlbGFyX21hbnRl
:::bmVyKCkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5fY2FuY2VsYXJfbWFudGVuZXIoKQoKICAgICAgICAj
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
:::ZWdyb3VuZD10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgIyB2Mi4yNzogZWwgY2Ft
:::cG8gZGVsIGJ1c2NhZG9yIHRhbWJpZW4gc2UgY29sb3JlYSAoYW50ZXMgc2UKICAg
:::ICAgICAgICAgIyBxdWVkYWJhIGNvbiBlbCBmb25kbyBibGFuY28gZGVsIHNpc3Rl
:::bWEgeSBlbCB0ZXh0byBjbGFybwogICAgICAgICAgICAjIGRlIGxvcyB0ZW1hcyBP
:::c2N1cm8vQWxhbnMgVG91Y2ggZXJhIGludmlzaWJsZSkKICAgICAgICAgICAgc2Vs
:::Zi5lbnRfYnVzcS5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz10WydjYW1w
:::byddLCBmZz10Wyd0ZXh0byddLCBpbnNlcnRiYWNrZ3JvdW5kPXRbJ3RleHRvJ10s
:::CiAgICAgICAgICAgICAgICBoaWdobGlnaHRiYWNrZ3JvdW5kPXRbJ2NhbXBvX2Jv
:::cmRlJ10sCiAgICAgICAgICAgICAgICBoaWdobGlnaHRjb2xvcj10WydhY2VudG8n
:::XSwKICAgICAgICAgICAgICAgIGRpc2FibGVkYmFja2dyb3VuZD10WydjYW1wbydd
:::LAogICAgICAgICAgICAgICAgZGlzYWJsZWRmb3JlZ3JvdW5kPXRbJ3RleHRvMidd
:::KQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmNvbmZpZ3VyZSgKICAgICAg
:::ICAgICAgICAgIGJnPXRbJ2NhbXBvJ10sIGZnPXRbJ3RleHRvJ10sIGluc2VydGJh
:::Y2tncm91bmQ9dFsndGV4dG8nXSwKICAgICAgICAgICAgICAgIGhpZ2hsaWdodGJh
:::Y2tncm91bmQ9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAgIGhpZ2hs
:::aWdodGNvbG9yPXRbJ2FjZW50byddKQogICAgICAgICAgICBzZWxmLmNoa19lbWJl
:::YmVyLmNvbmZpZ3VyZSgKICAgICAgICAgICAgICAgIGJnPXRbJ2ZvbmRvJ10sIGZn
:::PXRbJ3RleHRvJ10sIGFjdGl2ZWJhY2tncm91bmQ9dFsnZm9uZG8nXSwKICAgICAg
:::ICAgICAgICAgIGFjdGl2ZWZvcmVncm91bmQ9dFsndGV4dG8nXSwgc2VsZWN0Y29s
:::b3I9dFsnY2FtcG8nXSkKICAgICAgICAgICAgZm9yIGIgaW4gc2VsZi5fYnRuczoK
:::ICAgICAgICAgICAgICAgIGIuY29uZmlndXJlKGJnPXRbJ2JvdG9uJ10sIGZnPXRb
:::J2JvdG9uX3R4dCddLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgYWN0aXZl
:::YmFja2dyb3VuZD10Wydib3Rvbl9hY3QnXSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGFjdGl2ZWZvcmVncm91bmQ9dFsnYm90b25fdHh0J10sCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBkaXNhYmxlZGZvcmVncm91bmQ9dFsndGV4dG8y
:::J10pCiAgICAgICAgICAgICMgdjIuMjYvMjc6IGNpbnRhIHJvamEgc3VwZXJpb3Ig
:::c29sbyBlbiBBbGFucyBUb3VjaCAoZmlsYSAwCiAgICAgICAgICAgICMgZGVsIGdy
:::aWQsIHRvZG8gZWwgYW5jaG87IGdyaWRfcmVtb3ZlIHkgZ3JpZCgpIHJlY3VlcmRh
:::biBsYQogICAgICAgICAgICAjIHBvc2ljacOzbiBhbCBjYW1iaWFyIGRlIHRlbWEp
:::CiAgICAgICAgICAgIGlmIHQuZ2V0KCdjaW50YScpOgogICAgICAgICAgICAgICAg
:::c2VsZi5jaW50YS5jb25maWd1cmUoYmc9dFsnY2ludGEnXSwgaGVpZ2h0PTIpCiAg
:::ICAgICAgICAgICAgICBzZWxmLmNpbnRhLmdyaWQoKQogICAgICAgICAgICBlbHNl
:::OgogICAgICAgICAgICAgICAgc2VsZi5jaW50YS5ncmlkX3JlbW92ZSgpCiAgICAg
:::ICAgICAgICMgdjIuMjY6IHRpcG9ncmFmaWEgZGVsIHRlbWEgKG1vbm8gZW4gQWxh
:::bnMgVG91Y2gpCiAgICAgICAgICAgIGZfbWFwID0geyd1aSc6IHNlbGYuX2Z1KCd1
:::aScpLCAnYnRuJzogc2VsZi5fZnUoJ2J0bicpLAogICAgICAgICAgICAgICAgICAg
:::ICAnYnRuX2cnOiBzZWxmLl9mdSgnYnRuX2cnKSwgJ2xvZyc6IHNlbGYuX2Z1KCds
:::b2cnKX0KICAgICAgICAgICAgZm9yIHdkZywgcm9sIGluIGxpc3QoZ2V0YXR0cihz
:::ZWxmLCAnX3JlZ19mJywgW10pKToKICAgICAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgICAgICBpZiB3ZGcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHdkZy5jb25maWd1cmUoZm9udD1mX21hcFtyb2xdKQogICAg
:::ICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAg
:::ICBwYXNzCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoYmc9dFsn
:::bG9nJ10sIGZnPXRbJ2xvZ190eHQnXSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBpbnNlcnRiYWNrZ3JvdW5kPXRbJ2xvZ190eHQnXSkKICAgICAg
:::ICAgICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ2luZm8nLCBmb3JlZ3Jv
:::dW5kPXRbJ2xvZ190eHQnXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9nLnRhZ19j
:::b25maWd1cmUoJ2dyaXMnLCBmb3JlZ3JvdW5kPXRbJ3RleHRvMiddKQogICAgICAg
:::ICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgndGl0dWxvJywgZm9yZWdy
:::b3VuZD10Wyd0ZXh0byddLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmb250PSgnQ29uc29sYXMnLCAxMCwgJ2JvbGQnKSkKICAgICAgICAg
:::ICAgc2VsZi50eHRfbG9nLnRhZ19jb25maWd1cmUoJ29rJywgZm9yZWdyb3VuZD10
:::WydvayddKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgn
:::YXZpc28nLCBmb3JlZ3JvdW5kPXRbJ2F2aXNvJ10pCiAgICAgICAgICAgIHNlbGYu
:::dHh0X2xvZy50YWdfY29uZmlndXJlKCdlcnJvcicsIGZvcmVncm91bmQ9dFsnZXJy
:::b3InXSkKICAgICAgICAgICAgZXN0ID0gc2VsZi5fZXN0aWxvCiAgICAgICAgICAg
:::IGVzdC5jb25maWd1cmUoJ2d4LlRDb21ib2JveCcsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZmllbGRiYWNrZ3JvdW5kPXRbJ2NhbXBvJ10sIGJhY2tncm91bmQ9
:::dFsnYm90b24nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5k
:::PXRbJ3RleHRvJ10sIGFycm93Y29sb3I9dFsndGV4dG8nXSwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBib3JkZXJjb2xvcj10WydjYW1wb19ib3JkZSddLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGxpZ2h0Y29sb3I9dFsnY2FtcG9fYm9yZGUn
:::XSwKICAgICAgICAgICAgICAgICAgICAgICAgICBkYXJrY29sb3I9dFsnY2FtcG9f
:::Ym9yZGUnXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBpbnNlcnRjb2xvcj10
:::Wyd0ZXh0byddKQogICAgICAgICAgICBlc3QubWFwKCdneC5UQ29tYm9ib3gnLAog
:::ICAgICAgICAgICAgICAgICAgIGZpZWxkYmFja2dyb3VuZD1bKCdyZWFkb25seScs
:::IHRbJ2NhbXBvJ10pXSwKICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPVso
:::J3JlYWRvbmx5JywgdFsndGV4dG8nXSldKQogICAgICAgICAgICBlc3QuY29uZmln
:::dXJlKCdneC5Ib3Jpem9udGFsLlRQcm9ncmVzc2JhcicsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgdHJvdWdoY29sb3I9dFsndHJvdWdoJ10sIGJhY2tncm91bmQ9
:::dFsnYWNlbnRvJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgYm9yZGVyY29s
:::b3I9dFsnZm9uZG8nXSwgbGlnaHRjb2xvcj10WydhY2VudG8nXSwKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICBkYXJrY29sb3I9dFsnYWNlbnRvJ10pCiAgICAgICAg
:::ICAgICMgdjIuMjY6IGVzdGlsbyBkZWwgYXJib2wgZGUgcmVzdWx0YWRvcyBkZSBi
:::dXNxdWVkYQogICAgICAgICAgICBlc3QuY29uZmlndXJlKCdSZXN1bHRhZG9zLlRy
:::ZWV2aWV3JywKICAgICAgICAgICAgICAgICAgICAgICAgICBiYWNrZ3JvdW5kPXRb
:::J2NhbXBvJ10sIGZpZWxkYmFja2dyb3VuZD10WydjYW1wbyddLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9dFsndGV4dG8nXSwgcm93aGVpZ2h0
:::PTIyLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZvbnQ9c2VsZi5fZnUoJ3Vp
:::JykpCiAgICAgICAgICAgIGVzdC5jb25maWd1cmUoJ1Jlc3VsdGFkb3MuVHJlZXZp
:::ZXcuSGVhZGluZycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgYmFja2dyb3Vu
:::ZD10LmdldCgncGFuZWwnLCB0Wydib3RvbiddKSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmb3JlZ3JvdW5kPXRbJ3RleHRvJ10sIHJlbGllZj0nZmxhdCcsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSkKICAg
:::ICAgICAgICAgZXN0Lm1hcCgnUmVzdWx0YWRvcy5UcmVldmlldycsCiAgICAgICAg
:::ICAgICAgICAgICAgYmFja2dyb3VuZD1bKCdzZWxlY3RlZCcsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHQuZ2V0KCdzZWxlY2Npb24nLCB0WydhY2Vu
:::dG8nXSkpXSwKICAgICAgICAgICAgICAgICAgICBmb3JlZ3JvdW5kPVsoJ3NlbGVj
:::dGVkJywgdFsnYm90b25fdHh0J10pXSkKICAgICAgICAgICAgZXN0Lm1hcCgnUmVz
:::dWx0YWRvcy5UcmVldmlldy5IZWFkaW5nJywKICAgICAgICAgICAgICAgICAgICBi
:::YWNrZ3JvdW5kPVsoJ2FjdGl2ZScsIHRbJ2JvdG9uX2FjdCddKV0pCiAgICAgICAg
:::ICAgICMgdjIuMjY6IHNjcm9sbGJhciBhIGp1ZWdvIGNvbiBlbCB0ZW1hCiAgICAg
:::ICAgICAgIGVzdC5jb25maWd1cmUoJ2d4LlZlcnRpY2FsLlRTY3JvbGxiYXInLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHRyb3VnaGNvbG9yPXRbJ3Ryb3VnaCdd
:::LCBiYWNrZ3JvdW5kPXRbJ2JvdG9uJ10sCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgYm9yZGVyY29sb3I9dFsnY2FtcG9fYm9yZGUnXSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBhcnJvd2NvbG9yPXRbJ3RleHRvJ10sIGxpZ2h0Y29sb3I9dFsn
:::Ym90b24nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBkYXJrY29sb3I9dFsn
:::Ym90b24nXSkKICAgICAgICAgICAgZXN0Lm1hcCgnZ3guVmVydGljYWwuVFNjcm9s
:::bGJhcicsCiAgICAgICAgICAgICAgICAgICAgYmFja2dyb3VuZD1bKCdhY3RpdmUn
:::LCB0Wydib3Rvbl9hY3QnXSldKQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQo
:::JypUQ29tYm9ib3gqTGlzdGJveC5iYWNrZ3JvdW5kJywgdFsnY2FtcG8nXSkKICAg
:::ICAgICAgICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guZm9y
:::ZWdyb3VuZCcsIHRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYub3B0aW9uX2Fk
:::ZCgnKlRDb21ib2JveCpMaXN0Ym94LmZvbnQnLCBzZWxmLl9mdSgndWknKSkKICAg
:::ICAgICAgICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guc2Vs
:::ZWN0QmFja2dyb3VuZCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0Wydi
:::b3Rvbl9hY3QnXSkKICAgICAgICAgICAgc2VsZi5vcHRpb25fYWRkKCcqVENvbWJv
:::Ym94Kkxpc3Rib3guc2VsZWN0Rm9yZWdyb3VuZCcsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICB0Wydib3Rvbl90eHQnXSkKICAgICAgICAgICAgc2VsZi5fcmVm
:::cmVzY2FyX3BsYWNlaG9sZGVyKCkKICAgICAgICAgICAgc2VsZi5fcmVmcmVzY2Fy
:::X3BoX2J1c3EoKQogICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWFfb3BjaW9u
:::ZXMoKQoKICAgICAgICBkZWYgX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcihzZWxmKToK
:::ICAgICAgICAgICAgdCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAg
:::ICAgICBpZiBzZWxmLl9lbl9wbGFjZWhvbGRlcjoKICAgICAgICAgICAgICAgIHNl
:::bGYuZW50X3VybC5jb25maWd1cmUoZmc9dFsncGxhY2Vob2xkZXInXSkKICAgICAg
:::ICAgICAgZWxzZToKICAgICAgICAgICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1
:::cmUoZmc9dFsndGV4dG8nXSkKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gZXZlbnRvcwogICAgICAgIGRl
:::ZiBfY29uZWN0YXJfZXZlbnRvcyhzZWxmKToKICAgICAgICAgICAgc2VsZi5jbWJf
:::dGVtYS5iaW5kKCc8PENvbWJvYm94U2VsZWN0ZWQ+PicsIHNlbGYuX29uX3RlbWEp
:::CiAgICAgICAgICAgIHNlbGYuY21iX2Zvcm1hdG8uYmluZCgnPDxDb21ib2JveFNl
:::bGVjdGVkPj4nLCBzZWxmLl9vbl9mb3JtYXRvKQogICAgICAgICAgICBzZWxmLmNt
:::Yl9jYWxpZGFkLmJpbmQoJzw8Q29tYm9ib3hTZWxlY3RlZD4+JywgbGFtYmRhIGU6
:::IHNlbGYuX2d1YXJkYXIoKSkKICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlci5j
:::b25maWd1cmUoY29tbWFuZD1zZWxmLl9ndWFyZGFyKQogICAgICAgICAgICBzZWxm
:::LmVudF91cmwuYmluZCgnPEZvY3VzSW4+Jywgc2VsZi5fb25fZm9jdXNfdXJsX2lu
:::KQogICAgICAgICAgICBzZWxmLmVudF91cmwuYmluZCgnPEZvY3VzT3V0PicsIHNl
:::bGYuX29uX2ZvY3VzX3VybF9vdXQpCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5i
:::aW5kKCc8UmV0dXJuPicsIGxhbWJkYSBlOiBzZWxmLl9hY2Npb25fZGVzY2FyZ2Fy
:::KCkpCiAgICAgICAgICAgICMgdjIuMjY6IGJ1c3F1ZWRhCiAgICAgICAgICAgIHNl
:::bGYuZW50X2J1c3EuYmluZCgnPEZvY3VzSW4+Jywgc2VsZi5fb25fYnVzcV9pbikK
:::ICAgICAgICAgICAgc2VsZi5lbnRfYnVzcS5iaW5kKCc8Rm9jdXNPdXQ+Jywgc2Vs
:::Zi5fb25fYnVzcV9vdXQpCiAgICAgICAgICAgIHNlbGYuZW50X2J1c3EuYmluZCgn
:::PFJldHVybj4nLCBsYW1iZGEgZTogc2VsZi5fYWNjaW9uX2J1c2NhcigpKQogICAg
:::ICAgICAgICBzZWxmLnRydl9idXNxLmJpbmQoJzxEb3VibGUtMT4nLCBzZWxmLl9v
:::bl9kb2JsZV9jbGlja19yZXMpCiAgICAgICAgICAgICMgdjIuMjg6IG1hbnRlbmVy
:::IGVsIGNsaWMgaXpxdWllcmRvIDMgcyBzb2JyZSB1bmEgZmlsYQogICAgICAgICAg
:::ICAjIGFicmUgc3UgVVJMIGVuIGVsIG5hdmVnYWRvciBwcmVkZXRlcm1pbmFkbwog
:::ICAgICAgICAgICBzZWxmLnRydl9idXNxLmJpbmQoJzxCdXR0b25QcmVzcy0xPics
:::IHNlbGYuX29uX3ByZXNzX3JlcykKICAgICAgICAgICAgIyBUayBlbnRyZWdhIGNv
:::bW8gwqtkb2JsZcK7IGxhIHNlZ3VuZGEgcHVsc2FjaW9uIHF1ZSBsbGVnYQogICAg
:::ICAgICAgICAjIHJhcGlkbyAodGFtYmllbiBjb24gZXZlbnRvcyBzaW50ZXRpY29z
:::KTogbWFudGVuZXIgMyBzCiAgICAgICAgICAgICMgdHJhcyB1biBkb2JsZSBjbGlj
:::IGRlYmUgZnVuY2lvbmFyIGlndWFsCiAgICAgICAgICAgIHNlbGYudHJ2X2J1c3Eu
:::YmluZCgnPERvdWJsZS1CdXR0b25QcmVzcy0xPicsIHNlbGYuX29uX3ByZXNzX3Jl
:::cykKICAgICAgICAgICAgc2VsZi50cnZfYnVzcS5iaW5kKCc8QnV0dG9uUmVsZWFz
:::ZS0xPicsIHNlbGYuX29uX3JlbGVhc2VfcmVzKQogICAgICAgICAgICBzZWxmLnRy
:::dl9idXNxLmJpbmQoJzxCMS1Nb3Rpb24+Jywgc2VsZi5fb25fbW90aW9uX3JlcykK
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
:::X2NhcnBldGEuZ2V0KCkuc3RyaXAoKQogICAgICAgICAgICBndWFyZGFyX2FqdXN0
:::ZXMoKQoKICAgICAgICBkZWYgX29uX2NhcnBldGFfZXNjcml0YShzZWxmLCBfZT1O
:::b25lKToKICAgICAgICAgICAgcCA9IHJ1dGFfZXhwYW5kKHNlbGYuZW50X2NhcnBl
:::dGEuZ2V0KCkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHAubWtk
:::aXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAgICAgICAg
:::QUpVU1RFU1snZGVzdGlubyddID0gc3RyKHApCiAgICAgICAgICAgICAgICBndWFy
:::ZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvciBhcyBlOgog
:::ICAgICAgICAgICAgICAgc2VsZi5fbG9nKGYnTm8gc2UgcHVkbyB1c2FyIGVzYSBj
:::YXJwZXRhOiB7ZX0nLCAnZXJyb3InKQoKICAgICAgICBkZWYgX2NhbWJpYXJfY2Fy
:::cGV0YShzZWxmKToKICAgICAgICAgICAgYWN0dWFsID0gc2VsZi5lbnRfY2FycGV0
:::YS5nZXQoKS5zdHJpcCgpIG9yIEFKVVNURVNbJ2Rlc3Rpbm8nXQogICAgICAgICAg
:::ICBhY3QgPSBydXRhX2V4cGFuZChhY3R1YWwpCiAgICAgICAgICAgIG51ZXZhID0g
:::ZmlsZWRpYWxvZy5hc2tkaXJlY3RvcnkoCiAgICAgICAgICAgICAgICB0aXRsZT0n
:::RWxpZ2UgbGEgY2FycGV0YSBkb25kZSBndWFyZGFyIGxhcyBkZXNjYXJnYXMnLAog
:::ICAgICAgICAgICAgICAgaW5pdGlhbGRpcj1hY3QgaWYgYWN0LmlzX2RpcigpIGVs
:::c2Ugc3RyKFBhdGguaG9tZSgpKSkKICAgICAgICAgICAgaWYgbm90IG51ZXZhOgog
:::ICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHRyeToKICAgICAgICAg
:::ICAgICAgIFBhdGgobnVldmEpLm1rZGlyKHBhcmVudHM9VHJ1ZSwgZXhpc3Rfb2s9
:::VHJ1ZSkKICAgICAgICAgICAgZXhjZXB0IE9TRXJyb3IgYXMgZToKICAgICAgICAg
:::ICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKCdDYXJwZXRhIG5vIHbDoWxpZGEn
:::LCBzdHIoZSkpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2Vs
:::Zi5lbnRfY2FycGV0YS5kZWxldGUoMCwgJ2VuZCcpCiAgICAgICAgICAgIHNlbGYu
:::ZW50X2NhcnBldGEuaW5zZXJ0KDAsIG51ZXZhKQogICAgICAgICAgICBBSlVTVEVT
:::WydkZXN0aW5vJ10gPSBudWV2YQogICAgICAgICAgICBndWFyZGFyX2FqdXN0ZXMo
:::KQogICAgICAgICAgICBzZWxmLl9sb2coJ0NhcnBldGEgZGUgZ3VhcmRhZG86ICcg
:::KyBudWV2YSwgJ2dyaXMnKQoKICAgICAgICBkZWYgX2FicmlyX2Rlc3Rpbm8oc2Vs
:::Zik6CiAgICAgICAgICAgICMgdjIuMjg6IGV4cGFuZGlyIH4geSB2YXJpYWJsZXMg
:::ZGUgZW50b3JubyAoYW50ZXMgdW5hIHJ1dGEKICAgICAgICAgICAgIyBjb24gfiBj
:::cmVhYmEgdW5hIGNhcnBldGEgbGl0ZXJhbCDCq34vLi4uwrsgcmVsYXRpdmEgeSBu
:::YWRhCiAgICAgICAgICAgICMgc2UgYWJyaWEpIHkgYXZpc2FyIHNpIGVsIGdlc3Rv
:::ciBkZSBhcmNoaXZvcyBubyBzZSBhYnJpby4KICAgICAgICAgICAgcCA9IHJ1dGFf
:::ZXhwYW5kKHNlbGYuZW50X2NhcnBldGEuZ2V0KCkpCiAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgIHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1U
:::cnVlKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAgICAg
:::IHBhc3MKICAgICAgICAgICAgaWYgYWJyaXJfY2FycGV0YShwKToKICAgICAgICAg
:::ICAgICAgIHNlbGYuX2xvZygnQ2FycGV0YSBhYmllcnRhOiAnICsgc3RyKHApLCAn
:::Z3JpcycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBzZWxmLl9s
:::b2coJ05vIHNlIHB1ZG8gYWJyaXIgbGEgY2FycGV0YSDCqycgKyBzdHIocCkKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICArICfCuzogbm8gaGF5IHhkZy1vcGVuL2dp
:::byBuaSBnZXN0b3IgZGUgYXJjaGl2b3MuICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnQWJyZSBsYSBydXRhIGEgbWFubzsgbGFzIGRlc2NhcmdhcyBOTyBzZSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgJ3ZlbiBhZmVjdGFkYXMuJywgJ2F2
:::aXNvJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0gb3BjaW9uZXMgKHYyLjI1LCBhbWJvcyBTTykKICAgICAgICBkZWYgX2Fi
:::cmlyX29wY2lvbmVzKHNlbGYpOgogICAgICAgICAgICB3ID0gZ2V0YXR0cihzZWxm
:::LCAnX3dpbl9vcCcsIE5vbmUpCiAgICAgICAgICAgIGlmIHcgaXMgbm90IE5vbmUg
:::YW5kIHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICB3LmRlaWNvbmlm
:::eSgpCiAgICAgICAgICAgICAgICB3LmxpZnQoKQogICAgICAgICAgICAgICAgdy5m
:::b2N1c19mb3JjZSgpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAg
:::dCA9IFRFTUFTW3NlbGYuX3RlbWFfYWN0dWFsXQogICAgICAgICAgICB3ID0gdGsu
:::VG9wbGV2ZWwoc2VsZikKICAgICAgICAgICAgc2VsZi5fd2luX29wID0gdwogICAg
:::ICAgICAgICBzZWxmLl9vcF93ZyA9IHsnbGFiZWxzX3QnOiBbXSwgJ2xhYmVsc18y
:::JzogW119CiAgICAgICAgICAgIHcudGl0bGUoJ09wY2lvbmVzIGRlIE11c2lrQUxB
:::TicpCiAgICAgICAgICAgIHcuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10pCiAgICAg
:::ICAgICAgIHcucmVzaXphYmxlKEZhbHNlLCBGYWxzZSkKICAgICAgICAgICAgdy50
:::cmFuc2llbnQoc2VsZikKICAgICAgICAgICAgbWFyY28gPSB0ay5GcmFtZSh3LCBi
:::Zz10Wydmb25kbyddKQogICAgICAgICAgICBtYXJjby5wYWNrKGZpbGw9J2JvdGgn
:::LCBleHBhbmQ9VHJ1ZSwgcGFkeD0xNCwgcGFkeT0xMikKICAgICAgICAgICAgc2Vs
:::Zi5fb3Bfd2dbJ21hcmNvJ10gPSBtYXJjbwoKICAgICAgICAgICAgbCA9IHRrLkxh
:::YmVsKG1hcmNvLCB0ZXh0PSdPcGNpb25lcycsIGZvbnQ9c2VsZi5fZnUoJ2J0bl9n
:::JyksCiAgICAgICAgICAgICAgICAgICAgICAgICBhbmNob3I9J3cnKQogICAgICAg
:::ICAgICBsLnBhY2soYW5jaG9yPSd3JykKICAgICAgICAgICAgc2VsZi5fb3Bfd2db
:::J2xhYmVsc190J10uYXBwZW5kKGwpCiAgICAgICAgICAgIGwgPSB0ay5MYWJlbCht
:::YXJjbywgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsIHdyYXBsZW5ndGg9NTIw
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1zZWxmLl9mdSgndWknKSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHRleHQ9ZidNdXNpa0FMQU4gdntBUFBf
:::Vn0gICDCtyAgIHByb2dyYW1hIGVuOiAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGYne0FQUF9ESVJ9JykKICAgICAgICAgICAgbC5wYWNrKGFuY2hvcj0n
:::dycsIHBhZHk9KDIsIDEwKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVs
:::c18yJ10uYXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogRGVzY2Fy
:::Z2FzIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAg
:::ICAgICAgIGdkID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRGVzY2FyZ2Fz
:::JywgZm9udD1zZWxmLl9mdSgndWknKSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBnZC5wYWNr
:::KGZpbGw9J3gnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydnZCdd
:::ID0gZ2QKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2NhcnBldGEgPSB0ay5MYWJl
:::bChnZCwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgd3JhcGxlbmd0aD01MjAsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZm9udD1z
:::ZWxmLl9mdSgndWknKSkKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2NhcnBldGEu
:::Z3JpZChyb3c9MCwgY29sdW1uPTAsIGNvbHVtbnNwYW49MywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J2V3JywgcGFkeD04LCBw
:::YWR5PSg4LCAyKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc190J10u
:::YXBwZW5kKHNlbGYuX29wX2xibF9jYXJwZXRhKQogICAgICAgICAgICBmb3AgPSB0
:::ay5GcmFtZShnZCwgYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgZm9wLmdyaWQo
:::cm93PTEsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNreT0nZXcnLCBwYWR4
:::PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDQpKQogICAgICAgICAg
:::ICBzZWxmLl9vcF93Z1snZm9wJ10gPSBmb3AKICAgICAgICAgICAgc2VsZi5fYm90
:::b24oZm9wLCAnQWJyaXIgY2FycGV0YSBkZSBtw7pzaWNhJywKICAgICAgICAgICAg
:::ICAgICAgICAgICAgc2VsZi5fb3BfYWJyaXJfY2FycGV0YSkuZ3JpZChyb3c9MCwg
:::Y29sdW1uPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAgICAgICAg
:::c2VsZi5fYm90b24oZm9wLCAnQ2FtYmlhciBjYXJwZXRhIGRlIGRlc2Nhcmdhcy4u
:::LicsCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX29wX2NhbWJpYXJfY2Fy
:::cGV0YSkuZ3JpZChyb3c9MCwgY29sdW1uPTEsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J3cnLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgcGFkeD0oOCwgMCksIGlwYWR5PTMpCiAgICAgICAgICAgIHNlbGYuX2Jv
:::dG9uKGZvcCwgJ1Jlc3RhYmxlY2VyIGNhcnBldGEgcG9yIGRlZmVjdG8nLAogICAg
:::ICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcF9yZXNldF9jYXJwZXRhKS5ncmlk
:::KHJvdz0xLCBjb2x1bW49MCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBjb2x1bW5zcGFuPTIsCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5
:::PSd3JywgaXBhZHk9MywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBwYWR5PSg4LCAwKSkKICAgICAgICAgICAgbCA9
:::IHRrLkxhYmVsKGdkLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0Jywgd3JhcGxl
:::bmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1
:::KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD0nTGEgbcO6c2lj
:::YSBzZSBndWFyZGEgZGlyZWN0YW1lbnRlIGVuIGVzYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdjYXJwZXRhLCBzaW4gc3ViY2FycGV0YXMuJykKICAg
:::ICAgICAgICAgbC5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0zLCBz
:::dGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICBwYWR5PSgyLCA4
:::KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGwp
:::CgogICAgICAgICAgICAjIC0tLSBncnVwbzogTWV0YWRhdG9zICh2Mi4zMSkgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQogICAgICAgICAgICAjIENvbXBs
:::ZXRhIGFydGlzdGEvdGl0dWxvL2FsYnVtL1VSTCBkZSBsYXMgY2FuY2lvbmVzIGRl
:::IGxhCiAgICAgICAgICAgICMgY2FycGV0YSBkZSBkZXNjYXJnYXMgcXVlIG5vIGxs
:::ZXZhbiBldGlxdWV0YXM7IGp1bnRvIGEgZWwsCiAgICAgICAgICAgICMgbG9zIGJv
:::dG9uZXMgZGUgYWJyaXIvY2FtYmlhciBFU0EgY2FycGV0YS4KICAgICAgICAgICAg
:::Z20gPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdNZXRhZGF0b3MgZGUgbGFz
:::IGNhbmNpb25lcycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmb250
:::PXNlbGYuX2Z1KCd1aScpLCByZWxpZWY9J3NvbGlkJywgYmQ9MSkKICAgICAgICAg
:::ICAgZ20ucGFjayhmaWxsPSd4JywgcGFkeT01KQogICAgICAgICAgICBzZWxmLl9v
:::cF93Z1snZ20nXSA9IGdtCiAgICAgICAgICAgIGxtID0gdGsuTGFiZWwoZ20sIGFu
:::Y2hvcj0ndycsIGp1c3RpZnk9J2xlZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRleHQ9J1BvbmUgYXJ0aXN0YSwgdGl0dWxvLCBh
:::bGJ1bSB5IGxhIFVSTCBkZSBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnY2FuY2lvbiAoZW4gZWwgY29tZW50YXJpbykgYSBsb3MgYXJjaGl2b3Mg
:::ZGUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ2xhIGNhcnBldGEg
:::ZGUgZGVzY2FyZ2FzIHF1ZSBOTyBsbGV2YW4gJwogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2V0aXF1ZXRhcy4gTG9zIHF1ZSB5YSBsYXMgdGllbmVuIG5v
:::IHNlICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICd0b2Nhbi4gQ2Fk
:::YSBhcmNoaXZvIHNlIGJ1c2NhIGVuIFlvdVR1YmUgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgJ011c2ljIChsYSBtaXNtYSBidXNxdWVkYSBkZWwgYnVz
:::Y2Fkb3IpLCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYXNpIHF1
:::ZSB0YXJkYSB1bm9zIHNlZ3VuZG9zIHBvciBjYW5jaW9uLicpCiAgICAgICAgICAg
:::IGxtLmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsIHN0aWNreT0n
:::dycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAgICBwYWR5PSg4LCAyKSkKICAg
:::ICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10uYXBwZW5kKGxtKQogICAg
:::ICAgICAgICBzZWxmLl9vcF9sYmxfbWV0YSA9IHRrLkxhYmVsKGdtLCBhbmNob3I9
:::J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICB3cmFwbGVuZ3RoPTUyMCwgZm9udD1zZWxmLl9mdSgndWkn
:::KSkKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX21ldGEuZ3JpZChyb3c9MSwgY29s
:::dW1uPTAsIGNvbHVtbnNwYW49MywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzdGlja3k9J2V3JywgcGFkeD04LCBwYWR5PSgyLCAyKSkKICAgICAg
:::ICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc190J10uYXBwZW5kKHNlbGYuX29wX2xi
:::bF9tZXRhKQogICAgICAgICAgICBmbWUgPSB0ay5GcmFtZShnbSwgYmc9dFsnZm9u
:::ZG8nXSkKICAgICAgICAgICAgZm1lLmdyaWQocm93PTIsIGNvbHVtbj0wLCBjb2x1
:::bW5zcGFuPTMsIHN0aWNreT0ndycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAg
:::ICAgcGFkeT0oMiwgNCkpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydmbWUnXSA9
:::IGZtZQogICAgICAgICAgICBzZWxmLmJ0bl9vcF9tZXRhID0gc2VsZi5fYm90b24o
:::CiAgICAgICAgICAgICAgICBmbWUsICdDb21wbGV0YXIgbWV0YWRhdG9zIGRlIGxh
:::IGNhcnBldGEuLi4nLAogICAgICAgICAgICAgICAgc2VsZi5fb3BfY29tcGxldGFy
:::X21ldGFkYXRvcykKICAgICAgICAgICAgc2VsZi5idG5fb3BfbWV0YS5ncmlkKHJv
:::dz0wLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgaXBhZHk9MykKICAgICAgICAgICAg
:::c2VsZi5fYm90b24oZm1lLCAnQWJyaXIgY2FycGV0YScsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIHNlbGYuX29wX2FicmlyX2NhcnBldGEpLmdyaWQocm93PTAsIGNv
:::bHVtbj0xLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHN0aWNreT0ndycsIGlwYWR5PTMsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD0oOCwg
:::MCkpCiAgICAgICAgICAgIHNlbGYuX2JvdG9uKGZtZSwgJ0NhbWJpYXIgY2FycGV0
:::YS4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX29wX2NhbWJpYXJf
:::Y2FycGV0YSkuZ3JpZChyb3c9MCwgY29sdW1uPTIsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J3cn
:::LCBpcGFkeT0zLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD0oOCwgMCkpCgogICAgICAgICAgICAjIC0t
:::LSBncnVwbzogUHJvZ3JhbWEgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tCiAgICAgICAgICAgIGdwID0gdGsuTGFiZWxGcmFtZShtYXJjbywg
:::dGV4dD0nUHJvZ3JhbWEnLCBmb250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgcmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAg
:::ICAgICAgIGdwLnBhY2soZmlsbD0neCcsIHBhZHk9NSkKICAgICAgICAgICAgc2Vs
:::Zi5fb3Bfd2dbJ2dwJ10gPSBncAogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5z
:::dCA9IHRrLkxhYmVsKGdwLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSdsZWZ0JywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICB3cmFwbGVuZ3Ro
:::PTUyMCwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBm
:::b250PXNlbGYuX2Z1KCd1aScpKQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5z
:::dC5ncmlkKHJvdz0wLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBh
:::ZHk9KDgsIDIpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5h
:::cHBlbmQoc2VsZi5fb3BfbGJsX2luc3QpCiAgICAgICAgICAgIGZwciA9IHRrLkZy
:::YW1lKGdwLCBiZz10Wydmb25kbyddKQogICAgICAgICAgICBmcHIuZ3JpZChyb3c9
:::MSwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3JywgcGFkeD04LAog
:::ICAgICAgICAgICAgICAgICAgICBwYWR5PSgyLCA0KSkKICAgICAgICAgICAgc2Vs
:::Zi5fb3Bfd2dbJ2ZwciddID0gZnByCiAgICAgICAgICAgIHNlbGYuX2JvdG9uKGZw
:::ciwgJ0FjdHVhbGl6YXIgLyByZXBhcmFyIHByb2dyYW1hLi4uJywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgc2VsZi5fb3BjaW9uZXNfcmVpbnN0YWxhcikuZ3JpZChy
:::b3c9MCwgY29sdW1uPTAsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSd3JywgaXBhZHk9MykKICAg
:::ICAgICAgICAgbCA9IHRrLkxhYmVsKGdwLCBhbmNob3I9J3cnLCBqdXN0aWZ5PSds
:::ZWZ0Jywgd3JhcGxlbmd0aD01MjAsCiAgICAgICAgICAgICAgICAgICAgICAgICBm
:::b250PXNlbGYuX2Z1KCd1aScpLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4
:::dD0nQWJyZSBlbCBpbnN0YWxhZG9yIGVuIHVuYSB2ZW50YW5hIG51ZXZhOiAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdidXNjYSB2ZXJzaW9uZXMgbnVl
:::dmFzLCBpbnN0YWxhIGxvIHF1ZSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICdmYWx0ZSAoeXQtZGxwLCBGRm1wZWcuLi4pIHkgcmVwYXJhIGxvcyAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdpY29ub3MgeSBlbCBjb21hbmRv
:::LiBFc3RhIHZlbnRhbmEgc2UgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnY2llcnJhIHkgZWwgcHJvZ3JhbWEgc2UgYWJyZSBkZSBudWV2byAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdzb2xvLicpCiAgICAgICAgICAgIGwu
:::Z3JpZChyb3c9MiwgY29sdW1uPTAsIGNvbHVtbnNwYW49Miwgc3RpY2t5PSd3Jywg
:::cGFkeD04LAogICAgICAgICAgICAgICAgICAgcGFkeT0oMiwgOCkpCiAgICAgICAg
:::ICAgIHNlbGYuX29wX3dnWydsYWJlbHNfMiddLmFwcGVuZChsKQoKICAgICAgICAg
:::ICAgIyAtLS0gZ3J1cG86IERlc2luc3RhbGFyIChTSUVNUFJFIGVsIMO6bHRpbW8p
:::IC0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ3ogPSB0ay5MYWJlbEZyYW1l
:::KG1hcmNvLCB0ZXh0PSdEZXNpbnN0YWxhcicsIGZvbnQ9c2VsZi5fZnUoJ3VpJyks
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywg
:::YmQ9MSkKICAgICAgICAgICAgZ3oucGFjayhmaWxsPSd4JywgcGFkeT0oNSwgMCkp
:::CiAgICAgICAgICAgIHNlbGYuX29wX3dnWydneiddID0gZ3oKICAgICAgICAgICAg
:::YmRlcyA9IHRrLkJ1dHRvbihneiwgdGV4dD0nRGVzaW5zdGFsYXIgTXVzaWtBTEFO
:::Li4uJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb21tYW5kPXNlbGYu
:::X29wY2lvbmVzX2Rlc2luc3RhbGFyLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGZvbnQ9c2VsZi5fZnUoJ2J0bicpLCByZWxpZWY9J2ZsYXQnLCBiZD0wLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGN1cnNvcj0naGFuZDInLCBiZz0n
:::I2EwMzAzMCcsIGZnPScjZmZmZmZmJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBhY3RpdmViYWNrZ3JvdW5kPScjYzA0MzQzJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZv
:::Y3VzPTApCiAgICAgICAgICAgIGJkZXMuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0
:::aWNreT0ndycsIHBhZHg9OCwgcGFkeT0oOCwgMiksCiAgICAgICAgICAgICAgICAg
:::ICAgICBpcGFkeT0zLCBpcGFkeD04KQogICAgICAgICAgICAjIHYyLjMxOiBzaW4g
:::ZW5sYWNlcyA8RW50ZXI+LzxMZWF2ZT4gYSBtYW5vOyBlbAogICAgICAgICAgICAj
:::IGFjdGl2ZWJhY2tncm91bmQgZGUgYXJyaWJhIHlhIGlsdW1pbmEgYWwgcGFzYXIg
:::ZWwgcmF0w7NuIHkKICAgICAgICAgICAgIyBUayByZXN0YXVyYSBlbCByb2pvIG5v
:::cm1hbCBhbCBzYWxpciAoYW50ZXMgZWwgPExlYXZlPiBhCiAgICAgICAgICAgICMg
:::bWFubyBlcmEgZWwgcXVlIGRlamFiYSBlbCBib3RvbiB0ZcOxaWRvKS4KICAgICAg
:::ICAgICAgaWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgICAgICAgICAgdHh0X2Ig
:::PSAoJ0JvcnJhIGVsIHByb2dyYW1hIHkgc3VzIGRhdG9zIChpbmNsdWlkb3Mgc3Ug
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgJ1B5dGhvbiB5IHN1IEZGbXBlZyBw
:::b3J0w6F0aWxlcykgeSBlbCBpbnN0YWxhZG9yICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICcuYmF0LiBUdSBtw7pzaWNhIGRlc2NhcmdhZGEgTk8gc2UgdG9jYS4n
:::KQogICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgdHh0X2IgPSAoJ0Jv
:::cnJhIGVsIHByb2dyYW1hLCBlbCBpbnN0YWxhZG9yLCBlbCBpY29ubyBkZWwgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ2VzY3JpdG9yaW8sIGxhIGVudHJhZGEg
:::ZGVsIG1lbsO6LCBlbCBjb21hbmRvICcKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICfCq211c2lrYWxhbsK7IHkgbG9zIGFqdXN0ZXMuIFR1IG3DunNpY2EgZGVzY2Fy
:::Z2FkYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAnTk8gc2UgdG9jYS4nKQog
:::ICAgICAgICAgICBsID0gdGsuTGFiZWwoZ3osIGFuY2hvcj0ndycsIGp1c3RpZnk9
:::J2xlZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAgICAgICAgICAg
:::IGZvbnQ9c2VsZi5fZnUoJ3VpJyksCiAgICAgICAgICAgICAgICAgICAgICAgICB0
:::ZXh0PXR4dF9iKQogICAgICAgICAgICBsLmdyaWQocm93PTEsIGNvbHVtbj0wLCBj
:::b2x1bW5zcGFuPTIsIHN0aWNreT0ndycsIHBhZHg9OCwKICAgICAgICAgICAgICAg
:::ICAgIHBhZHk9KDIsIDgpKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxz
:::XzInXS5hcHBlbmQobCkKCiAgICAgICAgICAgIHNlbGYuX29wX3JlZnJlc2Nhcigp
:::CiAgICAgICAgICAgIHNlbGYuX2FwbGljYXJfdGVtYV9vcGNpb25lcygpCiAgICAg
:::ICAgICAgICMgdjIuMjY6IHJlZ2lzdHJhciBsYXMgZnVlbnRlcyBkZSBlc3RhIHZl
:::bnRhbmEgcGFyYSBlbCBjYW1iaW8KICAgICAgICAgICAgIyBkZSB0ZW1hIGVuIHZp
:::dm8KICAgICAgICAgICAgc2VsZi5fcmVnaXN0cmFyX2Z1ZW50ZXModykKCiAgICAg
:::ICAgZGVmIF9vcF9yZWZyZXNjYXIoc2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRh
:::dHRyKHNlbGYsICdfd2luX29wJywgTm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBO
:::b25lIG9yIG5vdCB3LndpbmZvX2V4aXN0cygpOgogICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgIHNlbGYuX29wX2xibF9jYXJwZXRhLmNvbmZpZ3VyZSgK
:::ICAgICAgICAgICAgICAgIHRleHQ9J0NhcnBldGEgZGUgZGVzY2FyZ2FzIGFjdHVh
:::bDpcbicKICAgICAgICAgICAgICAgICAgICAgKyBzdHIoQUpVU1RFUy5nZXQoJ2Rl
:::c3Rpbm8nLCAnJykpKQogICAgICAgICAgICBpbnN0ID0gc2VsZi5fcnV0YV9pbnN0
:::YWxhZG9yKCkKICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2luc3QuY29uZmlndXJl
:::KAogICAgICAgICAgICAgICAgdGV4dD0nSW5zdGFsYWRvcjogJyArIChpbnN0IGlm
:::IGluc3QgZWxzZSAnbm8gZW5jb250cmFkbycpKQogICAgICAgICAgICBzZWxmLl9v
:::cF9sYmxfbWV0YS5jb25maWd1cmUoCiAgICAgICAgICAgICAgICB0ZXh0PSdDYXJw
:::ZXRhIGEgcmV2aXNhcjogJwogICAgICAgICAgICAgICAgICAgICArIHN0cihBSlVT
:::VEVTLmdldCgnZGVzdGlubycsICcnKSkpCgogICAgICAgIGRlZiBfb3BfYWJyaXJf
:::Y2FycGV0YShzZWxmKToKICAgICAgICAgICAgc2VsZi5fYWJyaXJfZGVzdGlubygp
:::CiAgICAgICAgICAgIHNlbGYuX29wX3JlZnJlc2NhcigpCgogICAgICAgIGRlZiBf
:::b3BfY2FtYmlhcl9jYXJwZXRhKHNlbGYpOgogICAgICAgICAgICBzZWxmLl9jYW1i
:::aWFyX2NhcnBldGEoKQogICAgICAgICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQoK
:::ICAgICAgICBkZWYgX29wX3Jlc2V0X2NhcnBldGEoc2VsZik6CiAgICAgICAgICAg
:::IHBvcl9kZWZlY3RvID0gX2Rlc3Rpbm9fcG9yX2RlZmVjdG8oKQogICAgICAgICAg
:::ICBBSlVTVEVTWydkZXN0aW5vJ10gPSBzdHIocG9yX2RlZmVjdG8pCiAgICAgICAg
:::ICAgIGd1YXJkYXJfYWp1c3RlcygpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBl
:::dGEuZGVsZXRlKDAsICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRh
:::Lmluc2VydCgwLCBzdHIocG9yX2RlZmVjdG8pKQogICAgICAgICAgICBzZWxmLl9s
:::b2coJ0NhcnBldGEgZGUgZ3VhcmRhZG8gcmVzdGFibGVjaWRhOiAnCiAgICAgICAg
:::ICAgICAgICAgICAgICArIHN0cihwb3JfZGVmZWN0byksICdncmlzJykKICAgICAg
:::ICAgICAgc2VsZi5fb3BfcmVmcmVzY2FyKCkKCiAgICAgICAgZGVmIF9vcF9jb21w
:::bGV0YXJfbWV0YWRhdG9zKHNlbGYpOgogICAgICAgICAgICAiIiJ2Mi4zMTogZXRp
:::cXVldGEgbGFzIGNhbmNpb25lcyBkZSBsYSBjYXJwZXRhIGRlIGRlc2Nhcmdhcwog
:::ICAgICAgICAgICBxdWUgbm8gbGxldmFuIG1ldGFkYXRvcyAoYXJ0aXN0YS90aXR1
:::bG8vYWxidW0vVVJMKS4iIiIKICAgICAgICAgICAgaWYgc2VsZi5fb2N1cGFkbzoK
:::ICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnWWEgaGF5IHVuYSB0YXJlYSBlbiBj
:::dXJzbzsgZXNwZXJhIGEgcXVlICcKICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::dGVybWluZS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAg
:::ICAgICAgIGNhcnBldGEgPSBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nKSBvciAn
:::Jykuc3RyaXAoKQogICAgICAgICAgICBpZiBub3QgY2FycGV0YSBvciBub3QgUGF0
:::aChjYXJwZXRhKS5pc19kaXIoKToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygn
:::TGEgY2FycGV0YSBkZSBkZXNjYXJnYXMgbm8gZXhpc3RlOiAnCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgKyAoY2FycGV0YSBvciAnKHZhY8OtYSknKSwgJ2Vycm9y
:::JykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICBpbXBvcnQgbXV0YWdlbiAgIyBub3FhOiBGNDAxIChlbCBtb3Rv
:::ciBkZSBsYXMgZXRpcXVldGFzKQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdtdXRhZ2VuIG5vIGVzdMOhIGlu
:::c3RhbGFkbzsgZWplY3V0YSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2luc3RhbGFkb3IgKEFjdHVhbGl6YXIgLyByZXBhcmFyIHByb2dyYW1hKSAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ3kgcHJ1ZWJhIGRlIG51ZXZvLicsICdl
:::cnJvcicpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgaWYgWVRf
:::RExQIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBzZWxmLl9sb2coJ3l0LWRscCBu
:::byBlc3TDoSBpbnN0YWxhZG87IGVqZWN1dGEgZWwgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICdpbnN0YWxhZG9yIChBY3R1YWxpemFyIC8gcmVwYXJhciBwcm9n
:::cmFtYSkgJwogICAgICAgICAgICAgICAgICAgICAgICAgICd5IHBydWViYSBkZSBu
:::dWV2by4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgIGlmIG5vdCBtZXNzYWdlYm94LmFza3llc25vKAogICAgICAgICAgICAgICAg
:::ICAgICdDb21wbGV0YXIgbWV0YWRhdG9zJywKICAgICAgICAgICAgICAgICAgICAn
:::U2UgdmFuIGEgcmV2aXNhciBsb3MgYXJjaGl2b3MgZGUgbcO6c2ljYSBkZTpcbicK
:::ICAgICAgICAgICAgICAgICAgICArIGNhcnBldGEKICAgICAgICAgICAgICAgICAg
:::ICArICdcblxuU29sbyBzZSBldGlxdWV0YW4gbG9zIHF1ZSBOTyBsbGV2YW4gYXJ0
:::aXN0YSBvICcKICAgICAgICAgICAgICAgICAgICAgICd0aXR1bG87IGxvcyBxdWUg
:::eWEgbGFzIHRpZW5lbiBubyBzZSB0b2Nhbi5cbicKICAgICAgICAgICAgICAgICAg
:::ICAgICfCv0NvbnRpbnVhcj8nKToKICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fbWV0YWRhdG9zLCB7J2Nh
:::cnBldGEnOiBjYXJwZXRhfSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnQ29t
:::cGxldGFuZG8gbWV0YWRhdG9zLi4uJywgJ21ldGFkYXRvcycpCgogICAgICAgIGRl
:::ZiBfaGlsb19tZXRhZGF0b3Moc2VsZiwgY2ZnKToKICAgICAgICAgICAgIiIidjIu
:::MzE6IHJlY29ycmUgbGEgY2FycGV0YSBkZSBkZXNjYXJnYXMsIHkgYSBjYWRhIGFy
:::Y2hpdm8gZGUKICAgICAgICAgICAgYXVkaW8gcXVlIG5vIGxsZXZlIGFydGlzdGEg
:::byB0aXR1bG8gbGUgcG9uZSBzdXMgbWV0YWRhdG9zOgogICAgICAgICAgICBhcnRp
:::c3RhLCB0aXR1bG8sIGFsYnVtIHkgbGEgVVJMIGRlIGxhIGNhbmNpb24gKGVuIGVs
:::CiAgICAgICAgICAgIGNvbWVudGFyaW8sIGNvbW8gZW4gbGFzIGRlc2Nhcmdhcyku
:::IFJFVVRJTElaQSBhcGxpY2FyX3RhZ3MKICAgICAgICAgICAgKGVsIG1pc21vIGVz
:::Y3JpdG9yIGRlIGV0aXF1ZXRhcyBkZSBsYXMgZGVzY2FyZ2FzLCBjb24gZWwKICAg
:::ICAgICAgICAgZmFzdHN0YXJ0IGRlIGxvcyBNNEEgeSBlbCBJRDMgZGUgbGFzIGNh
:::amFzIGZyZWUpIHkgbGEgTUlTTUEKICAgICAgICAgICAgYnVzcXVlZGEgZGUgWW91
:::VHViZSBNdXNpYyBkZWwgYnVzY2Fkb3IgKGxhIEVYQUNUQSBkZSBsYQogICAgICAg
:::ICAgICB2Mi4yNy8zMCkuIFNJRU1QUkUgdGVybWluYSBwb25pZW5kbyAoJ2Zpbics
:::J21ldGFkYXRvcycsLi4uKQogICAgICAgICAgICBlbiBsYSBjb2xhLiIiIgogICAg
:::ICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0s
:::IHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwg
:::dCkpCgogICAgICAgICAgICBjYXJwZXRhID0gUGF0aChjZmdbJ2NhcnBldGEnXSkK
:::ICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgYXJjaGl2b3MgPSBzb3J0
:::ZWQoCiAgICAgICAgICAgICAgICAgICAgYSBmb3IgYSBpbiBjYXJwZXRhLml0ZXJk
:::aXIoKQogICAgICAgICAgICAgICAgICAgIGlmIGEuaXNfZmlsZSgpCiAgICAgICAg
:::ICAgICAgICAgICAgYW5kIGEuc3VmZml4Lmxvd2VyKCkgaW4gRVhUU19FVElRVUVU
:::QUJMRVMKICAgICAgICAgICAgICAgICAgICBhbmQgbm90IGEubmFtZS5lbmRzd2l0
:::aCgnLnBhcnQnKSkKICAgICAgICAgICAgICAgIHBlbmRpZW50ZXMgPSBbXQogICAg
:::ICAgICAgICAgICAgZm9yIGEgaW4gYXJjaGl2b3M6CiAgICAgICAgICAgICAgICAg
:::ICAgdGcgPSBfdGFnc19kZV9hcmNoaXZvKGEpCiAgICAgICAgICAgICAgICAgICAg
:::IyBmYWx0YSBDVUFMUVVJRVJBIGRlIGxvcyBjdWF0cm8gKHRpdHVsbywgYXJ0aXN0
:::YSwKICAgICAgICAgICAgICAgICAgICAjIGFsYnVtIG8gVVJMKSAtPiBlcyBkZSBs
:::YXMgwqtxdWUgbm8gdGllbmVuwrs6IHNlCiAgICAgICAgICAgICAgICAgICAgIyBj
:::b21wbGV0YSBsbyBxdWUgZmFsdGUgU0lOIHBpc2FyIGxvIHF1ZSB5YSBlc3RhCiAg
:::ICAgICAgICAgICAgICAgICAgaWYgbm90ICh0Z1sndGl0dWxvJ10gYW5kIHRnWydh
:::cnRpc3RhJ10KICAgICAgICAgICAgICAgICAgICAgICAgICAgIGFuZCB0Z1snYWxi
:::dW0nXSBhbmQgdGdbJ3VybCddKToKICAgICAgICAgICAgICAgICAgICAgICAgcGVu
:::ZGllbnRlcy5hcHBlbmQoKGEsIHRnKSkKICAgICAgICAgICAgICAgIGxvZygnQ2Fy
:::cGV0YSByZXZpc2FkYTogJWQgYXJjaGl2byhzKSBkZSBtw7pzaWNhLCAlZCAnCiAg
:::ICAgICAgICAgICAgICAgICAgJ3NpbiBldGlxdWV0YXMgY29tcGxldGFzLicKICAg
:::ICAgICAgICAgICAgICAgICAlIChsZW4oYXJjaGl2b3MpLCBsZW4ocGVuZGllbnRl
:::cykpLCAndGl0dWxvJykKICAgICAgICAgICAgICAgIGlmIG5vdCBwZW5kaWVudGVz
:::OgogICAgICAgICAgICAgICAgICAgIGxvZygnVG9kYXMgbGFzIGNhbmNpb25lcyB5
:::YSBsbGV2YW4gc3VzIG1ldGFkYXRvcyAnCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICcodGl0dWxvLCBhcnRpc3RhLCBhbGJ1bSB5IFVSTCkuIE5hZGEgcXVlIGhhY2Vy
:::LicsCiAgICAgICAgICAgICAgICAgICAgICAgICdvaycpCiAgICAgICAgICAgICAg
:::ICAgICAgIyBJTVBPUlRBTlRFOiB0ZXJtaW5hciBTSUVNUFJFIGNvbiBlbCBldmVu
:::dG8gZGUgZmluLAogICAgICAgICAgICAgICAgICAgICMgc2kgbm8sIF9vY3VwYWRv
:::IHNlIHF1ZWRhcmlhIGVuIFRydWUgeSBuaW5ndW5hIHRhcmVhCiAgICAgICAgICAg
:::ICAgICAgICAgIyB2b2x2ZXJpYSBhIGFycmFuY2FyIChsYSBnYXJhbnRpYSBkZSBs
:::YSB2Mi4yOCkKICAgICAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdt
:::ZXRhZGF0b3MnLCBUcnVlLCAnJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICBsb2coJ0J1c2NhbmRvIGNhZGEgdW5hIGVuIFlvdVR1
:::YmUgTXVzaWMgKHB1ZWRlIHRhcmRhciAnCiAgICAgICAgICAgICAgICAgICAgJ3Vu
:::b3Mgc2VndW5kb3MgcG9yIGFyY2hpdm8pLi4uJywgJ2dyaXMnKQogICAgICAgICAg
:::ICAgICAgaGVjaGFzID0gc2luX2RhdG9zID0gc2luX3JlcyA9IDAKICAgICAgICAg
:::ICAgICAgIHNpbl9zZWd1aWRhcyA9IDAKICAgICAgICAgICAgICAgIGZvciBpLCAo
:::YSwgdGcpIGluIGVudW1lcmF0ZShwZW5kaWVudGVzLCAxKToKICAgICAgICAgICAg
:::ICAgICAgICBsb2coJ1slZC8lZF0gJXMnICUgKGksIGxlbihwZW5kaWVudGVzKSwg
:::YS5uYW1lKSwgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIHN0ZW0gPSBhLnN0
:::ZW0KICAgICAgICAgICAgICAgICAgICBpZiAnIC0gJyBpbiBzdGVtOgogICAgICAg
:::ICAgICAgICAgICAgICAgICBhcnRfbm9tLCB0aXRfbm9tID0gKHguc3RyaXAoKQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGZvciB4
:::IGluIHN0ZW0uc3BsaXQoJyAtICcsIDEpKQogICAgICAgICAgICAgICAgICAgIGVs
:::c2U6CiAgICAgICAgICAgICAgICAgICAgICAgIGFydF9ub20sIHRpdF9ub20gPSAn
:::Jywgc3RlbS5zdHJpcCgpCiAgICAgICAgICAgICAgICAgICAgaXRlbSA9IE5vbmUK
:::ICAgICAgICAgICAgICAgICAgICBpZiBub3QgKHRnWydhcnRpc3RhJ10gYW5kIHRn
:::Wyd1cmwnXSk6CiAgICAgICAgICAgICAgICAgICAgICAgICMgbGEgY29uc3VsdGEg
:::dXNhIGxvIE1FSk9SIHF1ZSBoYXk6IGV0aXF1ZXRhcwogICAgICAgICAgICAgICAg
:::ICAgICAgICAjIHlhIGVzY3JpdGFzID4gbm9tYnJlIGRlbCBhcmNoaXZvCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHEgPSAoKHRnWydhcnRpc3RhJ10gb3IgYXJ0X25v
:::bSkgKyAnICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICArICh0Z1sndGl0
:::dWxvJ10gb3IgdGl0X25vbSkpLnN0cmlwKCkgb3Igc3RlbQogICAgICAgICAgICAg
:::ICAgICAgICAgICBpdGVtID0gX2J1c2Nhcl91bmFfZW5feXRtKHEpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGlmIGl0ZW0gaXMgTm9uZToKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNpbl9zZWd1aWRhcyArPSAxCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBsb2coJyAgc2luIHJlc3VsdGFkb3MgZW4gWW91VHViZSBNdXNp
:::YyBwYXJhICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnwqsnICsg
:::cVs6NjBdICsgJ8K7JywgJ2F2aXNvJykKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGlmIHNpbl9zZWd1aWRhcyA+PSAzOgogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgIHJhaXNlIFJ1bnRpbWVFcnJvcigKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ1lvdVR1YmUgTXVzaWMgbm8gcmVzcG9uZGUgKHZh
:::cmlvcyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdpbnRl
:::bnRvcyBzZWd1aWRvcyk6IHNlIGRldGllbmUgcGFyYSAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdubyBpbnNpc3Rpci4gRXNwZXJhIHVub3Mg
:::bWludXRvcyB5ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J3Z1ZWx2ZSBhIGludGVudGFybG87IGxvIGV0aXF1ZXRhZG8gJwogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnaGFzdGEgYXF1aSBxdWVkYSBiaWVu
:::LicpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzaW5fcmVzICs9IDEKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIHNpbl9zZWd1aWRhcyA9IDAKICAgICAgICAgICAgICAgICAgICAg
:::ICAgdGltZS5zbGVlcCgwLjQpICAgIyBzdWF2ZSBjb24gWW91VHViZQogICAgICAg
:::ICAgICAgICAgICAgIGFydGlzdGEgPSB0Z1snYXJ0aXN0YSddIG9yIGFydF9ub20K
:::ICAgICAgICAgICAgICAgICAgICB0aXR1bG8gPSB0Z1sndGl0dWxvJ10gb3IgdGl0
:::X25vbQogICAgICAgICAgICAgICAgICAgIHVybCA9IHRnWyd1cmwnXQogICAgICAg
:::ICAgICAgICAgICAgIGR1ciA9IE5vbmUKICAgICAgICAgICAgICAgICAgICBpZiBp
:::dGVtOgogICAgICAgICAgICAgICAgICAgICAgICBpZiBub3QgYXJ0aXN0YToKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGFydGlzdGEgPSBzdHIoaXRlbS5nZXQo
:::J2NhbmFsJykgb3IgJycpCiAgICAgICAgICAgICAgICAgICAgICAgIGlmIG5vdCB0
:::aXR1bG86CiAgICAgICAgICAgICAgICAgICAgICAgICAgICB0aXR1bG8gPSBzdHIo
:::aXRlbS5nZXQoJ3RpdHVsbycpIG9yICcnKQogICAgICAgICAgICAgICAgICAgICAg
:::ICBpZiBub3QgdXJsOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgdXJsID0g
:::c3RyKGl0ZW0uZ2V0KCd1cmwnKSBvciAnJykKICAgICAgICAgICAgICAgICAgICAg
:::ICAgZHVyID0gaXRlbS5nZXQoJ2R1cicpCiAgICAgICAgICAgICAgICAgICAgYWxi
:::dW0gPSB0Z1snYWxidW0nXSBvciBhcnRpc3RhIG9yICdZb3VUdWJlJwogICAgICAg
:::ICAgICAgICAgICAgIGlmIG5vdCBhcnRpc3RhIGFuZCBub3QgdGl0dWxvOgogICAg
:::ICAgICAgICAgICAgICAgICAgICBsb2coJyAgc2luIGRhdG9zIHN1ZmljaWVudGVz
:::IChuaSBlbiBlbCBub21icmUgbmkgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ2VuIFlvdVR1YmUgTXVzaWMpOyBzZSBkZWphIGNvbW8gZXN0w6EuJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdhdmlzbycpCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIHNpbl9kYXRvcyArPSAxCiAgICAgICAgICAgICAgICAgICAgICAg
:::IGNvbnRpbnVlCiAgICAgICAgICAgICAgICAgICAgaW5mbyA9IHsndGl0bGUnOiB0
:::aXR1bG8sICdhcnRpc3QnOiBhcnRpc3RhLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2FsYnVtJzogYWxidW0sICd3ZWJwYWdlX3VybCc6IHVybH0KICAgICAg
:::ICAgICAgICAgICAgICBpZiBkdXI6CiAgICAgICAgICAgICAgICAgICAgICAgIGlu
:::Zm9bJ2R1cmF0aW9uJ10gPSBkdXIKICAgICAgICAgICAgICAgICAgICBhcGxpY2Fy
:::X3RhZ3MoaW5mbywgYSwgbG9nLCBjYXJhdHVsYT1Ob25lKQogICAgICAgICAgICAg
:::ICAgICAgIGhlY2hhcyArPSAxCiAgICAgICAgICAgICAgICByZXN1bWVuID0gJ0xp
:::c3RvOiAlZCBhcmNoaXZvKHMpIGV0aXF1ZXRhZG9zJyAlIGhlY2hhcwogICAgICAg
:::ICAgICAgICAgaWYgc2luX3JlczoKICAgICAgICAgICAgICAgICAgICByZXN1bWVu
:::ICs9ICcsICVkIHNpbiByZXN1bHRhZG9zIGVuIFlvdVR1YmUgTXVzaWMnICUgc2lu
:::X3JlcwogICAgICAgICAgICAgICAgaWYgc2luX2RhdG9zOgogICAgICAgICAgICAg
:::ICAgICAgIHJlc3VtZW4gKz0gJywgJWQgc2luIGRhdG9zIHN1ZmljaWVudGVzJyAl
:::IHNpbl9kYXRvcwogICAgICAgICAgICAgICAgcmVzdW1lbiArPSAnLicKICAgICAg
:::ICAgICAgICAgIGxvZyhyZXN1bWVuLCAnb2snKQogICAgICAgICAgICBleGNlcHQg
:::RXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBsb2coJ01ldGFkYXRvcyBp
:::bnRlcnJ1bXBpZG9zOiAnCiAgICAgICAgICAgICAgICAgICAgKyBzZWxmLl9tc2df
:::ZXJyb3IoZSksICdlcnJvcicpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2Zp
:::bicsICdtZXRhZGF0b3MnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnTm8gc2UgcHVkaWVyb24gY29tcGxldGFyIHRvZG9zIGxvcyAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ21ldGFkYXRvcy4gUmV2aXNhIGVsIHJlZ2lzdHJv
:::LicpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIGNvbGEucHV0
:::KCgnZmluJywgJ21ldGFkYXRvcycsIFRydWUsICcnKSkKCiAgICAgICAgZGVmIF9h
:::cGxpY2FyX3RlbWFfb3BjaW9uZXMoc2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRh
:::dHRyKHNlbGYsICdfd2luX29wJywgTm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBO
:::b25lIG9yIG5vdCB3LndpbmZvX2V4aXN0cygpOgogICAgICAgICAgICAgICAgcmV0
:::dXJuCiAgICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAg
:::ICAgICAgICAgd2cgPSBnZXRhdHRyKHNlbGYsICdfb3Bfd2cnLCB7fSkKICAgICAg
:::ICAgICAgZm9yIGsgaW4gKCdtYXJjbycsICdnZCcsICdncCcsICdneicsICdmb3An
:::LCAnZnByJywgJ2dtJywKICAgICAgICAgICAgICAgICAgICAgICdmbWUnKToKICAg
:::ICAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgICAgICB3Z1trXS5jb25m
:::aWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBFeGNl
:::cHRpb246CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBmb3Ig
:::ayBpbiAoJ2dkJywgJ2dwJywgJ2d6Jyk6CiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgd2dba10uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10s
:::IGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGZvciBsYmwg
:::aW4gd2cuZ2V0KCdsYWJlbHNfdCcsICgpKToKICAgICAgICAgICAgICAgIHRyeToK
:::ICAgICAgICAgICAgICAgICAgICBsYmwuY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10s
:::IGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgZm9yIGxibCBp
:::biB3Zy5nZXQoJ2xhYmVsc18yJywgKCkpOgogICAgICAgICAgICAgICAgdHJ5Ogog
:::ICAgICAgICAgICAgICAgICAgIGxibC5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwg
:::Zmc9dFsndGV4dG8yJ10pCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9u
:::OgogICAgICAgICAgICAgICAgICAgIHBhc3MKCiAgICAgICAgZGVmIF9ydXRhX2lu
:::c3RhbGFkb3Ioc2VsZik6CiAgICAgICAgICAgIHAgPSBzdHIoQUpVU1RFUy5nZXQo
:::J2luc3RhbGFkb3InKSBvciAnJykuc3RyaXAoKQogICAgICAgICAgICBpZiBwIGFu
:::ZCBQYXRoKHApLmlzX2ZpbGUoKToKICAgICAgICAgICAgICAgIHJldHVybiBwCiAg
:::ICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAgICAgICAgIGZv
:::ciBkIGluIChQYXRoLmhvbWUoKSAvICdEb3dubG9hZHMnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgIFBhdGguaG9tZSgpIC8gJ0Rlc2NhcmdhcycsIFBhdGguaG9t
:::ZSgpKToKICAgICAgICAgICAgICAgICAgICBjID0gZCAvICdEZXNjYXJnYWRvck11
:::c2ljYS5iYXQnCiAgICAgICAgICAgICAgICAgICAgaWYgYy5pc19maWxlKCk6CiAg
:::ICAgICAgICAgICAgICAgICAgICAgIHJldHVybiBzdHIoYykKICAgICAgICAgICAg
:::ZWxzZToKICAgICAgICAgICAgICAgIGMgPSBQYXRoLmhvbWUoKSAvICdNdXNpa0FM
:::QU4uc2gnCiAgICAgICAgICAgICAgICBpZiBjLmlzX2ZpbGUoKToKICAgICAgICAg
:::ICAgICAgICAgICByZXR1cm4gc3RyKGMpCiAgICAgICAgICAgIHJldHVybiBOb25l
:::CgogICAgICAgIGRlZiBfYnVzY2FyX3Rlcm1pbmFsKHNlbGYpOgogICAgICAgICAg
:::ICBmb3IgdCBpbiAoJ3F0ZXJtaW5hbCcsICdrb25zb2xlJywgJ2dub21lLXRlcm1p
:::bmFsJywKICAgICAgICAgICAgICAgICAgICAgICd4ZmNlNC10ZXJtaW5hbCcsICdt
:::YXRlLXRlcm1pbmFsJywgJ2x4dGVybWluYWwnLAogICAgICAgICAgICAgICAgICAg
:::ICAgJ3Rlcm1pbmF0b3InLCAnYWxhY3JpdHR5JywgJ2tpdHR5JywgJ3RpbGl4Jywg
:::J3h0ZXJtJywKICAgICAgICAgICAgICAgICAgICAgICd4LXRlcm1pbmFsLWVtdWxh
:::dG9yJyk6CiAgICAgICAgICAgICAgICBwID0gc2h1dGlsLndoaWNoKHQpCiAgICAg
:::ICAgICAgICAgICBpZiBwOgogICAgICAgICAgICAgICAgICAgIHJldHVybiBwCiAg
:::ICAgICAgICAgIHJldHVybiBOb25lCgogICAgICAgIGRlZiBfb3BjaW9uZXNfcmVp
:::bnN0YWxhcihzZWxmKToKICAgICAgICAgICAgaW5zdCA9IHNlbGYuX3J1dGFfaW5z
:::dGFsYWRvcigpCiAgICAgICAgICAgIGlmIG5vdCBpbnN0OgogICAgICAgICAgICAg
:::ICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoCiAgICAgICAgICAgICAgICAgICAgJ0Fj
:::dHVhbGl6YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICAgICAnTm8gZW5j
:::dWVudHJvIGVsIGluc3RhbGFkb3IgZGUgTXVzaWtBTEFOLlxuXG4nCiAgICAgICAg
:::ICAgICAgICAgICAgKyAoJ1Z1ZWx2ZSBhIGRlc2NhcmdhciBlbCBhcmNoaXZvICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0LicK
:::ICAgICAgICAgICAgICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCcgZWxzZQog
:::ICAgICAgICAgICAgICAgICAgICAgICdWdWVsdmUgYSBpbnN0YWxhcmxvIGNvbiBl
:::bCBjb21hbmRvIGRlIHVuIHNvbG8gJwogICAgICAgICAgICAgICAgICAgICAgICdw
:::YXNvIGRlIGxhIHDDoWdpbmEgZGVsIHByb3llY3RvLicpKQogICAgICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgICAgIHIgPSBtZXNzYWdlYm94LmFza3llc25vKAog
:::ICAgICAgICAgICAgICAgJ0FjdHVhbGl6YXIgLyByZXBhcmFyJywKICAgICAgICAg
:::ICAgICAgICdTZSBhYnJpcsOhIGVsIGluc3RhbGFkb3IgZW4gdW5hIHZlbnRhbmEg
:::bnVldmE6XG4nCiAgICAgICAgICAgICAgICArIGluc3QgKyAnXG5cbicKICAgICAg
:::ICAgICAgICAgICdDb21wcnVlYmEgc2kgaGF5IHZlcnNpw7NuIG51ZXZhLCBpbnN0
:::YWxhIGxvIHF1ZSBmYWx0ZSB5ICcKICAgICAgICAgICAgICAgICdyZXBhcmEgZWwg
:::cHJvZ3JhbWEuIEFsIHRlcm1pbmFyLCBNdXNpa0FMQU4gc2UgYWJyZSBkZSAnCiAg
:::ICAgICAgICAgICAgICAnbnVldm8geSBlc3RhIHZlbnRhbmEgc2UgY2llcnJhLlxu
:::XG7Cv0NvbnRpbnVhcj8nKQogICAgICAgICAgICBpZiBub3QgcjoKICAgICAgICAg
:::ICAgICAgIHJldHVybgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBp
:::ZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICAgICAgc3VicHJvY2Vz
:::cy5Qb3BlbihbJ2NtZCcsICcvYycsICdzdGFydCcsICcnLCBpbnN0XSwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNsb3NlX2Zkcz1UcnVlKQog
:::ICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICB0ZXJtID0g
:::c2VsZi5fYnVzY2FyX3Rlcm1pbmFsKCkKICAgICAgICAgICAgICAgICAgICBpZiBu
:::b3QgdGVybToKICAgICAgICAgICAgICAgICAgICAgICAgbWVzc2FnZWJveC5zaG93
:::ZXJyb3IoCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAnQWN0dWFsaXphciAv
:::IHJlcGFyYXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ05vIHNlIGVu
:::Y29udHLDsyBuaW5ndW5hIHRlcm1pbmFsLiDDgWJyZWxvICcKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdkZXNkZSB0dSB0ZXJtaW5hbDpcbiAgYmFzaCAiJyAr
:::IGluc3QgKyAnIicpCiAgICAgICAgICAgICAgICAgICAgICAgIHJldHVybgogICAg
:::ICAgICAgICAgICAgICAgIG9yZGVuID0gKCdiYXNoICIkMCI7IHJjPSQ/OyBpZiBb
:::ICRyYyAtbmUgMCBdOyB0aGVuICcKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnZWNobzsgcmVhZCAtciAtcCAiW011c2lrQUxBTl0gUHVsc2EgRW50ZXIgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdwYXJhIGNlcnJhciBlc3RhIHZl
:::bnRhbmEuLi4iIF87IGZpOyAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2V4aXQgJHJjJykKICAgICAgICAgICAgICAgICAgICBpZiBQYXRoKHRlcm0pLm5h
:::bWUgPT0gJ2dub21lLXRlcm1pbmFsJzoKICAgICAgICAgICAgICAgICAgICAgICAg
:::c3VicHJvY2Vzcy5Qb3BlbihbdGVybSwgJy0tJywgJ2Jhc2gnLCAnLWMnLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBvcmRlbiwgaW5z
:::dF0sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3Rh
:::cnRfbmV3X3Nlc3Npb249VHJ1ZSkKICAgICAgICAgICAgICAgICAgICBlbHNlOgog
:::ICAgICAgICAgICAgICAgICAgICAgICBzdWJwcm9jZXNzLlBvcGVuKFt0ZXJtLCAn
:::LWUnLCAnYmFzaCcsICctYycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIG9yZGVuLCBpbnN0XSwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBzdGFydF9uZXdfc2Vzc2lvbj1UcnVlKQogICAg
:::ICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgICAgICBt
:::ZXNzYWdlYm94LnNob3dlcnJvcignQWN0dWFsaXphciAvIHJlcGFyYXInLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgJ05vIHNlIHB1ZG8gYWJy
:::aXIgZWwgaW5zdGFsYWRvcjogJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgKyBzdHIoZSkpCiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
:::ICAgICAgc2VsZi5kZXN0cm95KCkKICAgICAgICAgICAgb3MuX2V4aXQoMCkKCiAg
:::ICAgICAgZGVmIF9vcGNpb25lc19kZXNpbnN0YWxhcihzZWxmKToKICAgICAgICAg
:::ICAgaWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgICAgICAgICAgYmFzZSA9IG9z
:::LmVudmlyb24uZ2V0KCdBUFBEQVRBJykgb3Igc3RyKAogICAgICAgICAgICAgICAg
:::ICAgIFBhdGguaG9tZSgpIC8gJ0FwcERhdGEnIC8gJ1JvYW1pbmcnKQogICAgICAg
:::ICAgICAgICAgZGV0YWxsZSA9ICgnIMK3IEVsIHByb2dyYW1hIHkgc3VzIGRhdG9z
:::OiAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICsgc3RyKFBhdGgoYmFzZSkg
:::LyAnTXVzaWtBTEFOJykKICAgICAgICAgICAgICAgICAgICAgICAgICAgKyAnIChp
:::bmNsdXllIHN1IFB5dGhvbiB5IHN1IEZGbXBlZyBwb3J0w6F0aWxlcyknKQogICAg
:::ICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgZGV0YWxsZSA9ICgnIMK3IEVs
:::IHByb2dyYW1hOiAnICsgc3RyKEFQUF9ESVIpICsKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ1xuIMK3IEVsIGluc3RhbGFkb3I6ICcKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgKyBzdHIoc2VsZi5fcnV0YV9pbnN0YWxhZG9yKCkKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgb3IgUGF0aC5ob21lKCkgLyAnTXVz
:::aWtBTEFOLnNoJykgKwogICAgICAgICAgICAgICAgICAgICAgICAgICAnXG4gwrcg
:::RWwgaWNvbm8gZGVsIGVzY3JpdG9yaW8geSBsYSBlbnRyYWRhIGRlbCAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdtZW7DuiBkZSBhcGxpY2FjaW9uZXMnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdcbiDCtyBFbCBjb21hbmRvIMKrbXVz
:::aWthbGFuwrsgKGZpc2ggeSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICd+
:::Ly5sb2NhbC9iaW4pJwogICAgICAgICAgICAgICAgICAgICAgICAgICAnXG4gwrcg
:::TG9zIGFqdXN0ZXMgZ3VhcmRhZG9zJykKICAgICAgICAgICAgciA9IG1lc3NhZ2Vi
:::b3guYXNreWVzbm8oCiAgICAgICAgICAgICAgICAnRGVzaW5zdGFsYXIgTXVzaWtB
:::TEFOJywKICAgICAgICAgICAgICAgICfCv1NlZ3VybyBxdWUgcXVpZXJlcyBERVNJ
:::TlNUQUxBUiBNdXNpa0FMQU4/XG5cbicKICAgICAgICAgICAgICAgICdTZSBlbGlt
:::aW5hcsOhOlxuJyArIGRldGFsbGUgKyAnXG5cbicKICAgICAgICAgICAgICAgICdU
:::dSBtw7pzaWNhIGRlc2NhcmdhZGEgTk8gc2UgdG9jYS4gRXN0YSB2ZW50YW5hIHNl
:::IGNlcnJhcsOhICcKICAgICAgICAgICAgICAgICdhbCB0ZXJtaW5hcjsgcGFyYSB2
:::b2x2ZXIgYSB1c2FyIGVsIHByb2dyYW1hLCBpbnN0w6FsYWxvICcKICAgICAgICAg
:::ICAgICAgICdkZSBudWV2byBjb21vIGxhIHByaW1lcmEgdmV6LlxuXG7Cv0NvbnRp
:::bnVhcj8nKQogICAgICAgICAgICBpZiBub3QgcjoKICAgICAgICAgICAgICAgIHJl
:::dHVybgogICAgICAgICAgICBmYWxsb3MgPSBfZGVzaW5zdGFsYXJfcHJvZ3JhbWEo
:::KQogICAgICAgICAgICBpZiBmYWxsb3MgYW5kIG9zLm5hbWUgIT0gJ250JzoKICAg
:::ICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd3dhcm5pbmcoCiAgICAgICAgICAg
:::ICAgICAgICAgJ0Rlc2luc3RhbGFkbyAoY29uIGF2aXNvcyknLAogICAgICAgICAg
:::ICAgICAgICAgICdNdXNpa0FMQU4gc2UgaGEgZGVzaW5zdGFsYWRvLCBwZXJvIG5v
:::IHNlIHB1ZGllcm9uICcKICAgICAgICAgICAgICAgICAgICAnYm9ycmFyIGVzdG9z
:::IGFyY2hpdm9zIChiw7NycmFsb3MgYSBtYW5vIHNpIHF1aWVyZXMpOlxuXG4nCiAg
:::ICAgICAgICAgICAgICAgICAgKyAnXG4nLmpvaW4oJyDCtyAnICsgZiBmb3IgZiBp
:::biBmYWxsb3NbOjhdKSkKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAg
:::IG1lc3NhZ2Vib3guc2hvd2luZm8oCiAgICAgICAgICAgICAgICAgICAgJ0Rlc2lu
:::c3RhbGFkbycsCiAgICAgICAgICAgICAgICAgICAgJ011c2lrQUxBTiBzZSBoYSBk
:::ZXNpbnN0YWxhZG8uXG5cbsKhSGFzdGEgcHJvbnRvIScpCiAgICAgICAgICAgIGlm
:::IG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAgICAgICAgIF9saW1waWV6YV9kaWZl
:::cmlkYV93aW5kb3dzKCkKICAgICAgICAgICAgc2VsZi5kZXN0cm95KCkKICAgICAg
:::ICAgICAgb3MuX2V4aXQoMCkKCiAgICAgICAgZGVmIF9hbF9jZXJyYXIoc2VsZik6
:::CiAgICAgICAgICAgIGlmIHNlbGYuX29jdXBhZG8gYW5kIG5vdCBtZXNzYWdlYm94
:::LmFza29rY2FuY2VsKAogICAgICAgICAgICAgICAgICAgICdTYWxpcicsICdIYXkg
:::dW5hIHRhcmVhIGVuIGN1cnNvLiAnCiAgICAgICAgICAgICAgICAgICAgJ8K/U2Vn
:::dXJvIHF1ZSBxdWllcmVzIHNhbGlyPycpOgogICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgpCgogICAgICAgICMgLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIHJlZ2lzdHJv
:::IChsb2cpCiAgICAgICAgZGVmIF9sb2coc2VsZiwgbXNnLCB0YWc9J2luZm8nKToK
:::ICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShzdGF0ZT0nbm9ybWFs
:::JykKICAgICAgICAgICAgbl9saW5lYXMgPSBpbnQoc2VsZi50eHRfbG9nLmluZGV4
:::KCdlbmQtMWMnKS5zcGxpdCgnLicpWzBdKQogICAgICAgICAgICBpZiBuX2xpbmVh
:::cyA+IDkwMDoKICAgICAgICAgICAgICAgIHNlbGYudHh0X2xvZy5kZWxldGUoJzEu
:::MCcsICcyMDAuMCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5pbnNlcnQoJ2Vu
:::ZCcsIHN0cihtc2cpICsgJ1xuJywgdGFnKQogICAgICAgICAgICBzZWxmLnR4dF9s
:::b2cuc2VlKCdlbmQnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJl
:::KHN0YXRlPSdkaXNhYmxlZCcpCgogICAgICAgIGRlZiBfbGltcGlhcl9sb2coc2Vs
:::Zik6CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoc3RhdGU9J25v
:::cm1hbCcpCiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5kZWxldGUoJzEuMCcsICdl
:::bmQnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0YXRlPSdk
:::aXNhYmxlZCcpCgogICAgICAgIGRlZiBfYm9tYmVhcl9jb2xhKHNlbGYpOgogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aGlsZSBUcnVlOgogICAgICAg
:::ICAgICAgICAgICAgIGV2ID0gc2VsZi5jb2xhLmdldF9ub3dhaXQoKQogICAgICAg
:::ICAgICAgICAgICAgIHRpcG8gPSBldlswXQogICAgICAgICAgICAgICAgICAgIGlm
:::IHRpcG8gPT0gJ2xvZyc6CiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2xv
:::ZyhldlsxXSwgZXZbMl0pCiAgICAgICAgICAgICAgICAgICAgZWxpZiB0aXBvID09
:::ICdwcm9nJzoKICAgICAgICAgICAgICAgICAgICAgICAgcGN0LCB0ZXh0byA9IGV2
:::WzFdLCBldlsyXQogICAgICAgICAgICAgICAgICAgICAgICBpZiBwY3QgaXMgTm9u
:::ZToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFycmEuc3RvcCgp
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3Vy
:::ZShtb2RlPSdpbmRldGVybWluYXRlJykKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHNlbGYuYmFycmEuc3RhcnQoNjApCiAgICAgICAgICAgICAgICAgICAgICAg
:::IGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJhLnN0
:::b3AoKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5jb25m
:::aWd1cmUobW9kZT0nZGV0ZXJtaW5hdGUnKQogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgc2VsZi5iYXJyYS5jb25maWd1cmUodmFsdWU9bWF4KDAsIG1pbigxMDAs
:::IHBjdCkpKQogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8u
:::Y29uZmlndXJlKHRleHQ9dGV4dG8pCiAgICAgICAgICAgICAgICAgICAgZWxpZiB0
:::aXBvID09ICdlc3RpbWFjaW9uJzoKICAgICAgICAgICAgICAgICAgICAgICAgc2Vs
:::Zi5sYmxfZXN0aW1hY2lvbi5jb25maWd1cmUoCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICB0ZXh0PWV2WzFdLCBmZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1b
:::J2FjZW50byddKQogICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAncmVz
:::dWx0YWRvcyc6CiAgICAgICAgICAgICAgICAgICAgICAgICMgdjIuMjY6IGxsZWdh
:::biBsb3MgcmVzdWx0YWRvcyBkZSBsYSBidXNxdWVkYQogICAgICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLl9tb3N0cmFyX3Jlc3VsdGFkb3MoZXZbMV0sIGV2WzJdKQog
:::ICAgICAgICAgICAgICAgICAgIGVsaWYgdGlwbyA9PSAncHJlZ3VudGFyJzoKICAg
:::ICAgICAgICAgICAgICAgICAgICAgIyB2Mi4xNDogZWwgaGlsbyBkZSBkZXNjYXJn
:::YSBwaWRlIHVuYSBkZWNpc2lvbiBhbAogICAgICAgICAgICAgICAgICAgICAgICAj
:::IHVzdWFyaW8gKHJlaW50ZW50YXIgY29uIGNhbGlkYWQgbWFzIGJhamEpLiBMYQog
:::ICAgICAgICAgICAgICAgICAgICAgICAjIHJlc3B1ZXN0YSB2aWFqYSBwb3IgbGEg
:::Y29sYSBxdWUgdHJhZSBlbCBldmVudG8uCiAgICAgICAgICAgICAgICAgICAgICAg
:::IF8sIHRpdHVsbywgdGV4dG8sIHJlc3AgPSBldgogICAgICAgICAgICAgICAgICAg
:::ICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICByID0gbWVzc2Fn
:::ZWJveC5hc2t5ZXNubyh0aXR1bG8sIHRleHRvKQogICAgICAgICAgICAgICAgICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgciA9IEZhbHNlCiAgICAgICAgICAgICAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHJlc3AucHV0X25vd2FpdChib29sKHIpKQog
:::ICAgICAgICAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICAgICAgICAgIGVs
:::aWYgdGlwbyA9PSAnZmluJzoKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5f
:::ZmluX3RhcmVhKGV2WzFdLCBldlsyXSwgZXZbM10gaWYgbGVuKGV2KSA+IDMgZWxz
:::ZSAnJykKICAgICAgICAgICAgZXhjZXB0IHF1ZXVlLkVtcHR5OgogICAgICAgICAg
:::ICAgICAgcGFzcwogICAgICAgICAgICBzZWxmLmFmdGVyKDgwLCBzZWxmLl9ib21i
:::ZWFyX2NvbGEpCgogICAgICAgICMgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tIHRhcmVhcwogICAgICAgIGRlZiBfaGFiaWxp
:::dGFyX2FjY2lvbmVzKHNlbGYsIG9uLCBncnVwbz1Ob25lKToKICAgICAgICAgICAg
:::aWYgb246CiAgICAgICAgICAgICAgICAjIGZpbiBkZSB0YXJlYTogVE9ETyB2dWVs
:::dmUgYSBlc3RhciBhY3Rpdm8KICAgICAgICAgICAgICAgIG5vbWJyZXMgPSBzZXQo
:::KQogICAgICAgICAgICAgICAgZm9yIGcgaW4gR1JVUE9TX0FDQ0lPTi52YWx1ZXMo
:::KToKICAgICAgICAgICAgICAgICAgICBub21icmVzLnVwZGF0ZShnKQogICAgICAg
:::ICAgICAgICAgZXN0YWRvLCBjdXJzb3IgPSAnbm9ybWFsJywgJ2hhbmQyJwogICAg
:::ICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgbm9tYnJlcyA9IHNldChHUlVQ
:::T1NfQUNDSU9OLmdldChncnVwbywgKCkpKQogICAgICAgICAgICAgICAgZXN0YWRv
:::LCBjdXJzb3IgPSAnZGlzYWJsZWQnLCAnYXJyb3cnCiAgICAgICAgICAgIGZvciBu
:::b21icmUgaW4gbm9tYnJlczoKICAgICAgICAgICAgICAgIGIgPSBnZXRhdHRyKHNl
:::bGYsIG5vbWJyZSwgTm9uZSkKICAgICAgICAgICAgICAgIGlmIGIgaXMgbm90IE5v
:::bmUgYW5kIGIud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICAgICAgYi5j
:::b25maWd1cmUoc3RhdGU9ZXN0YWRvLCBjdXJzb3I9Y3Vyc29yKQoKICAgICAgICBk
:::ZWYgX2luaWNpYXIoc2VsZiwgb2JqZXRpdm8sIGNmZywgdGV4dG8sIGdydXBvPSdk
:::ZXNjYXJnYScpOgogICAgICAgICAgICBpZiBzZWxmLl9vY3VwYWRvOgogICAgICAg
:::ICAgICAgICAgc2VsZi5fbG9nKCdZYSBoYXkgdW5hIHRhcmVhIGVuIGN1cnNvOyBl
:::c3BlcmEgYSBxdWUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICd0ZXJtaW5l
:::LicsICdhdmlzbycpCiAgICAgICAgICAgICAgICByZXR1cm4gRmFsc2UKICAgICAg
:::ICAgICAgc2VsZi5fb2N1cGFkbyA9IFRydWUKICAgICAgICAgICAgc2VsZi5faGFi
:::aWxpdGFyX2FjY2lvbmVzKEZhbHNlLCBncnVwbykKICAgICAgICAgICAgc2VsZi5s
:::YmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PXRleHRvKQogICAgICAgICAgICB0aHJl
:::YWRpbmcuVGhyZWFkKHRhcmdldD1vYmpldGl2bywgYXJncz0oY2ZnLCksIGRhZW1v
:::bj1UcnVlKS5zdGFydCgpCiAgICAgICAgICAgIHJldHVybiBUcnVlCgogICAgICAg
:::IGRlZiBfZmluX3RhcmVhKHNlbGYsIHRpcG8sIG9rLCBtZW5zYWplPScnKToKICAg
:::ICAgICAgICAgc2VsZi5fb2N1cGFkbyA9IEZhbHNlCiAgICAgICAgICAgIHNlbGYu
:::X2hhYmlsaXRhcl9hY2Npb25lcyhUcnVlKQogICAgICAgICAgICBzZWxmLmJhcnJh
:::LnN0b3AoKQogICAgICAgICAgICBzZWxmLmJhcnJhLmNvbmZpZ3VyZShtb2RlPSdk
:::ZXRlcm1pbmF0ZScpCiAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKHZh
:::bHVlPTApCiAgICAgICAgICAgIGlmIHRpcG8gPT0gJ2Rlc2NhcmdhJyBhbmQgb2s6
:::CiAgICAgICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uY29uZmlndXJlKHRleHQ9
:::J0xpc3RvLicpCiAgICAgICAgICAgICAgICAjIExhIGRlc2NhcmdhIGZ1ZSBiaWVu
:::OiBzZSBsaW1waWEgbGEgVVJMIHBhcmEgbGEgc2lndWllbnRlLgogICAgICAgICAg
:::ICAgICAgc2VsZi5fcmVzZXRfdXJsKCkKICAgICAgICAgICAgZWxpZiB0aXBvID09
:::ICdidXNxdWVkYScgYW5kIG9rOgogICAgICAgICAgICAgICAgc2VsZi5sYmxfZXN0
:::YWRvLmNvbmZpZ3VyZSh0ZXh0PSdMaXN0by4nKQogICAgICAgICAgICBlbGlmIHRp
:::cG8gPT0gJ21ldGFkYXRvcycgYW5kIG9rOgogICAgICAgICAgICAgICAgc2VsZi5s
:::YmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdNZXRhZGF0b3MgbGlzdG9zLicpCiAg
:::ICAgICAgICAgIGVsaWYgbm90IG9rOgogICAgICAgICAgICAgICAgc2VsZi5sYmxf
:::ZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PSdUZXJtaW5hZG8gY29uIGVycm9yZXMuJykK
:::ICAgICAgICAgICAgICAgIGlmIHRpcG8gPT0gJ2Rlc2NhcmdhJzoKICAgICAgICAg
:::ICAgICAgICAgICBtZXNzYWdlYm94LnNob3dlcnJvcigKICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ0Vycm9yJywgbWVuc2FqZSBvciAnTm8gc2UgcHVkbyBjb21wbGV0
:::YXIgbGEgdGFyZWEuICcKICAgICAgICAgICAgICAgICAgICAgICAgJ1JldmlzYSBl
:::bCByZWdpc3RybyBwYXJhIG3DoXMgZGV0YWxsZXMuJykKCiAgICAgICAgZGVmIF91
:::cmxfdmFsaWRhKHNlbGYpOgogICAgICAgICAgICBpZiBzZWxmLl9lbl9wbGFjZWhv
:::bGRlcjoKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnUHJpbWVybyBwZWdhIGxh
:::IFVSTCBkZWwgdmlkZW8gZGUgWW91VHViZS4nLCAnYXZpc28nKQogICAgICAgICAg
:::ICAgICAgcmV0dXJuIE5vbmUKICAgICAgICAgICAgdSA9IHNlbGYuZW50X3VybC5n
:::ZXQoKS5zdHJpcCgpLnN0cmlwKCciJykuc3RyaXAoIiciKQogICAgICAgICAgICBp
:::ZiBub3QgdToKICAgICAgICAgICAgICAgIHNlbGYuX2xvZygnTGEgVVJMIGVzdMOh
:::IHZhY8OtYS4nLCAnYXZpc28nKQogICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUK
:::ICAgICAgICAgICAgaWYgbm90IHJlLm1hdGNoKHInXmh0dHBzPzovLycsIHUsIHJl
:::LkkpOgogICAgICAgICAgICAgICAgaWYgcmUubWF0Y2gocided3d3XC4nLCB1LCBy
:::ZS5JKToKICAgICAgICAgICAgICAgICAgICB1ID0gJ2h0dHBzOi8vJyArIHUKICAg
:::ICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgc2VsZi5fbG9n
:::KCdFc28gbm8gcGFyZWNlIHVuYSBVUkwgKGRlYmUgZW1wZXphciBwb3IgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnaHR0cDovLyBvIGh0dHBzOi8vKScs
:::ICdlcnJvcicpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuIE5vbmUKICAgICAg
:::ICAgICAgIyBPSk86IGFxdcOtIE5PIHNlIHF1aXRhIGxpc3Q9OyBzaSBsYSBVUkwg
:::dHJhZSB1bmEgcGxheWxpc3QsCiAgICAgICAgICAgICMgX2FjY2lvbl9kZXNjYXJn
:::YXIgcHJlZ3VudGFyw6EgcXXDqSBoYWNlciBjb24gZWxsYS4KICAgICAgICAgICAg
:::cmV0dXJuIHUKCiAgICAgICAgZGVmIF9hY2Npb25fZXN0aW1hcihzZWxmKToKICAg
:::ICAgICAgICAgdXJsID0gc2VsZi5fdXJsX3ZhbGlkYSgpCiAgICAgICAgICAgIGlm
:::IG5vdCB1cmw6CiAgICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgc2Vs
:::Zi5fZ3VhcmRhcigpCiAgICAgICAgICAgIGNmZyA9IHsndXJsJzogdXJsfQogICAg
:::ICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fZXN0aW1hciwgY2ZnLCAn
:::RXN0aW1hbmRvIHRhbWHDsW8uLi4nLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICdlc3RpbWFjaW9uJykKICAgICAgICAgICAgc2VsZi5sYmxfZXN0aW1hY2lvbi5j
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
:::ICdEZXNjYXJnYW5kby4uLicsCiAgICAgICAgICAgICAgICAgICAgICAgICAgJ2Rl
:::c2NhcmdhJykKCiAgICAgICAgZGVmIF9hY2Npb25fY29tcHJvYmFyKHNlbGYpOgog
:::ICAgICAgICAgICBzZWxmLl9ndWFyZGFyKCkKICAgICAgICAgICAgc2VsZi5faW5p
:::Y2lhcihzZWxmLl9oaWxvX2NvbXByb2Jhciwge30sCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ0NvbXByb2JhbmRvIGxhIGNhcnBldGEuLi4nLCAnY29tcHJvYmFj
:::aW9uJykKCiAgICAgICAgZGVmIF9hY2Npb25fYWN0dWFsaXphcihzZWxmKToKICAg
:::ICAgICAgICAgaWYgbm90IFlUX0RMUDoKICAgICAgICAgICAgICAgIHNlbGYuX2xv
:::ZygneXQtZGxwIG5vIGVzdMOhIGluc3RhbGFkbzsgZWplY3V0YSAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNhLmJhdC4nLCAnZXJy
:::b3InKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuX2lu
:::aWNpYXIoc2VsZi5faGlsb19hY3R1YWxpemFyLCB7fSwKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAnQWN0dWFsaXphbmRvIHl0LWRscC4uLicsICdhY3R1YWxpemFj
:::aW9uJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0gaGlsb3MKICAgICAgICBkZWYgX2hpbG9fZXN0aW1h
:::cihzZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5jb2xhCgogICAg
:::ICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNv
:::bGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB0cnk6CiAgICAgICAg
:::ICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAgICAgICAgICAgICBs
:::b2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5z
:::dGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnZXN0aW1hY2lvbicsICd5dC1kbHAgbm8gZGlzcG9uaWJsZScpKQogICAgICAg
:::ICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgbG9nKCdPYnRlbmll
:::bmRvIGluZm9ybWFjacOzbiBkZWwgdmlkZW8uLi4nLCAnZ3JpcycpCiAgICAgICAg
:::ICAgICAgICBvID0geydxdWlldCc6IFRydWUsICdub193YXJuaW5ncyc6IFRydWUs
:::ICdub3BsYXlsaXN0JzogVHJ1ZSwKICAgICAgICAgICAgICAgICAgICAgJ3NvY2tl
:::dF90aW1lb3V0JzogMzAsICdsb2dnZXInOiBSRUdJU1RST30KICAgICAgICAgICAg
:::ICAgIF9hbnRpX2JvdChvKQogICAgICAgICAgICAgICAgaWYgZXNfdXJsX3BsYXls
:::aXN0KGNmZ1sndXJsJ10pOgogICAgICAgICAgICAgICAgICAgIGxvZygnKGxhIFVS
:::TCBjb250aWVuZSB1bmEgcGxheWxpc3Q6IGxhIGVzdGltYWNpw7NuIGVzICcKICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ3NvbG8gZGVsIHZpZGVvIHBlZ2FkbyknLCAn
:::Z3JpcycpCiAgICAgICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0dWJlREwobykg
:::YXMgeWRsOgogICAgICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9p
:::bmZvKGNmZ1sndXJsJ10sIGRvd25sb2FkPUZhbHNlKQogICAgICAgICAgICAgICAg
:::ZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAgICAgIGlmIG5v
:::dCBkdXI6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdObyBzZSBwdWRvIG9idGVu
:::ZXIgbGEgZHVyYWNpw7NuIGRlbCB2aWRlby4nLCAnZXJyb3InKQogICAgICAgICAg
:::ICAgICAgICAgIGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICdTaW4gZGF0b3MgcGFy
:::YSBlc3RpbWFyJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgICAgICBjbGF2ZSA9IHNlbGYuX2ZtdF9hY3R1YWxfc29sbyhBSlVTVEVTLmdl
:::dCgnZm9ybWF0bycsICdBQUMnKSkKICAgICAgICAgICAgICAgIHRhbSA9IGVzdGlt
:::YXJfYnl0ZXMoZHVyLCBjbGF2ZSwgQUpVU1RFUy5nZXQoJ2NhbGlkYWQnKSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgYm9vbChBSlVTVEVTLmdl
:::dCgnZW1iZWJlcicsIFRydWUpKSkKICAgICAgICAgICAgICAgIHRpdHVsbyA9IHN0
:::cihpbmZvLmdldCgndGl0bGUnKSBvciAnJylbOjcwXQogICAgICAgICAgICAgICAg
:::aWYgdGl0dWxvOgogICAgICAgICAgICAgICAgICAgIGxvZygn4pmqICcgKyB0aXR1
:::bG8sICd0aXR1bG8nKQogICAgICAgICAgICAgICAgdGV4dG8gPSAoZid+e3RhbSAv
:::IDEwNDg1NzY6LjFmfSBNQiDCtyAnCiAgICAgICAgICAgICAgICAgICAgICAgICBm
:::J2R1cmFjacOzbiB7Zm10X3RpZW0oZHVyKX0gwrcgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgZid7Y2xhdmV9IHtBSlVTVEVTLmdldCgiY2FsaWRhZCIsICIiKX0n
:::LnJzdHJpcCgpKQogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdlc3RpbWFjaW9u
:::JywgdGV4dG8pKQogICAgICAgICAgICAgICAgbG9nKCdFc3RpbWFjacOzbjogJyAr
:::IHRleHRvLCAnb2snKQogICAgICAgICAgICAgICAgbG9nKCdFbCB0YW1hw7FvIHJl
:::YWwgcHVlZGUgdmFyaWFyIGFsZ28gc2Vnw7puIGxhIGZ1ZW50ZS4nLAogICAgICAg
:::ICAgICAgICAgICAgICdncmlzJykKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::biBhcyBlOgogICAgICAgICAgICAgICAgbG9nKGYnTm8gc2UgcHVkbyBlc3RpbWFy
:::OiB7c2VsZi5fbXNnX2Vycm9yKGUpfScsICdlcnJvcicpCiAgICAgICAgICAgICAg
:::ICBjb2xhLnB1dCgoJ2VzdGltYWNpb24nLCAnTm8gc2UgcHVkbyBlc3RpbWFyJykp
:::CiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgo
:::J2ZpbicsICdlc3RpbWFjaW9uJywgVHJ1ZSwgJycpKQoKICAgICAgICBkZWYgX2Zt
:::dF9hY3R1YWxfc29sbyhzZWxmLCBjbGF2ZSk6CiAgICAgICAgICAgIHJldHVybiBj
:::bGF2ZSBpZiBjbGF2ZSBpbiBGT1JNQVRPUyBlbHNlICdBQUMnCgogICAgICAgIGRl
:::ZiBfZGVzY2FyZ2FyX3VuYShzZWxmLCB1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywg
:::ZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAgICAgICAgICAgY29s
:::YSk6CiAgICAgICAgICAgICIiIkRlc2NhcmdhIHkgY29udmllcnRlIFVOQSBVUkwu
:::IERldnVlbHZlIGVsIFBhdGggZmluYWwgbyBOb25lLiIiIgogICAgICAgICAgICBp
:::ZiBjbGF2ZSA9PSAnV01BJzoKICAgICAgICAgICAgICAgIHJldHVybiBkZXNjYXJn
:::YXJfd21hKHVybCwgY2FsaWRhZF9hcmcsIGRlc3Rpbm8sIGVtYmViZXIsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKVsxXQogICAgICAg
:::ICAgICBpZiBjbGF2ZSA9PSAnQVZJJzoKICAgICAgICAgICAgICAgIHJldHVybiBk
:::ZXNjYXJnYXJfYXZpKHVybCwgZGVzdGlubywgY29sYSlbMV0KICAgICAgICAgICAg
:::cmV0dXJuIGRlc2Nhcmdhcl9hdWRpbyh1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywg
:::ZGVzdGlubywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBjb2xhKVsxXQoKICAgICAgICBkZWYgX2Rlc2Nhcmdhcl9sb3RlKHNlbGYs
:::IHVybHMsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGRlc3Rpbm8sIGNvbGEsIHRpdHVsb3M9Tm9uZSwgdGl0
:::dWxvX3BsPU5vbmUpOgogICAgICAgICAgICAiIiJCYWphIHVuYSBsaXN0YSBkZSBV
:::UkxzIHVuYSBhIHVuYSwgY29uIDIgcyBkZSBkZXNjYW5zbyBlbnRyZQogICAgICAg
:::ICAgICBjYW5jaW9uZXMgcGFyYSBubyBzYXR1cmFyIGEgWW91VHViZS4gU2lydmUg
:::YSBsYXMgcGxheWxpc3RzCiAgICAgICAgICAgICh2Mi4xNSkgeSBhIGxhcyBkZXNj
:::YXJnYXMgbXVsdGlwbGVzIGRlIGxhIGJ1c3F1ZWRhICh2Mi4yNikuCiAgICAgICAg
:::ICAgIERldnVlbHZlIChkZXNjYXJnYWRhcywgdG90YWwpLiIiIgogICAgICAgICAg
:::ICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB0b3RhbCA9IGxlbih1cmxzKQog
:::ICAgICAgICAgICBpZiB0aXR1bG9fcGw6CiAgICAgICAgICAgICAgICBsb2coZidQ
:::bGF5bGlzdCDCq3t0aXR1bG9fcGx9wrsg4oCUIHt0b3RhbH0gdsOtZGVvKHMpLics
:::ICd0aXR1bG8nKQogICAgICAgICAgICBva2FzID0gMAogICAgICAgICAgICBmYWxs
:::b3MgPSBbXQogICAgICAgICAgICBmb3IgaSwgdSBpbiBlbnVtZXJhdGUodXJscyk6
:::CiAgICAgICAgICAgICAgICB0aXQgPSAodGl0dWxvc1tpXSBpZiB0aXR1bG9zIGFu
:::ZCBpIDwgbGVuKHRpdHVsb3MpCiAgICAgICAgICAgICAgICAgICAgICAgYW5kIHRp
:::dHVsb3NbaV0gZWxzZSB1KVs6NzBdCiAgICAgICAgICAgICAgICBpZiBpOgogICAg
:::ICAgICAgICAgICAgICAgIHRpbWUuc2xlZXAoMikgICAjIGRlc2NhbnNvIGVudHJl
:::IGNhbmNpb25lcwogICAgICAgICAgICAgICAgbG9nKGYnW3tpICsgMX0ve3RvdGFs
:::fV0g4pmqIHt0aXR9JywgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdhcl91bmEo
:::dSwgY2xhdmUsIGNhbGlkYWRfYXJnLAogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgIGVtYmViZXIsIGRlc3Rpbm8sIGNvbGEp
:::CiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGUyOgogICAgICAg
:::ICAgICAgICAgICAgIGlmIF9lc19yZXN0cmljY2lvbl9lZGFkKHN0cihlMikpOgog
:::ICAgICAgICAgICAgICAgICAgICAgICAjIHYyLjE1OiB2aWRlbyByZXN0cmluZ2lk
:::byBwb3IgZWRhZDogbmluZ3VuYSB2w61hCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICMgc2lydmUgc2luIHNlc2nDs24gYWJpZXJ0YS4gU2Ugc2FsdGEgY29uIGF2aXNv
:::CiAgICAgICAgICAgICAgICAgICAgICAgICMgY2xhcm8geSBsYSBsaXN0YSBzaWd1
:::ZSBjb24gbGFzIGRlbcOhcyBjYW5jaW9uZXMuCiAgICAgICAgICAgICAgICAgICAg
:::ICAgIGxvZyhmJ+KcliBbe2kgKyAxfS97dG90YWx9XSB7dGl0fTogdGllbmUgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1JFU1RSSUNDScOTTiBERSBFREFE
:::OyBZb3VUdWJlIG5vIGRlamEgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J2JhamFybGEgc2luIHNlc2nDs24gYWJpZXJ0YS4gQnVzY2Egb3RyYSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAndmVyc2nDs24gc2luIGxhIHJlc3RyaWNj
:::acOzbi4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgICAgICBmYWxsb3Mu
:::YXBwZW5kKHRpdCArICcgKHJlc3RyaWNjacOzbiBkZSBlZGFkKScpCiAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICAgICAgaWYg
:::X2VzX2Jsb3F1ZW9fYm90KHN0cihlMikpOgogICAgICAgICAgICAgICAgICAgICAg
:::ICAjIGJsb3F1ZW8gYW50aS1ib3Q6IGFib3J0YXIgcGFyYSBxdWUgZWwgcmVpbnRl
:::bnRvCiAgICAgICAgICAgICAgICAgICAgICAgICMgYXV0b23DoXRpY28gZGUgX2hp
:::bG9fZGVzY2FyZ2FyIHNlIGVuY2FyZ3VlCiAgICAgICAgICAgICAgICAgICAgICAg
:::IHJhaXNlCiAgICAgICAgICAgICAgICAgICAgYXJjaGl2byA9IE5vbmUKICAgICAg
:::ICAgICAgICAgICAgICBsb2coZifinJYgW3tpICsgMX0ve3RvdGFsfV0gRmFsbMOz
:::OiB7c2VsZi5fbXNnX2Vycm9yKGUyKX0nLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAnZXJyb3InKQogICAgICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQgUGF0aChh
:::cmNoaXZvKS5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHRhbSA9IGZtdF90YW0oUGF0aChhcmNoaXZvKS5z
:::dGF0KCkuc3Rfc2l6ZSkKICAgICAgICAgICAgICAgICAgICBleGNlcHQgT1NFcnJv
:::cjoKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gJz8nCiAgICAgICAgICAg
:::ICAgICAgICAgbG9nKGYnICAg4pyUIHtQYXRoKGFyY2hpdm8pLm5hbWV9ICAoe3Rh
:::bX0pJwogICAgICAgICAgICAgICAgICAgICAgICBmJ3t0ZXh0b19jYWxpZGFkKGNs
:::YXZlLCBjYWxpZGFkX2FyZyl9JywgJ29rJykKICAgICAgICAgICAgICAgICAgICBv
:::a2FzICs9IDEKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAg
:::ICAgZmFsbG9zLmFwcGVuZCh0aXQpCiAgICAgICAgICAgIGxvZyhmJ0xpc3RhIHRl
:::cm1pbmFkYToge29rYXN9IGRlIHt0b3RhbH0gZGVzY2FyZ2FkYShzKS4nLAogICAg
:::ICAgICAgICAgICAgJ29rJyBpZiBub3QgZmFsbG9zIGVsc2UgJ2F2aXNvJykKICAg
:::ICAgICAgICAgaWYgZmFsbG9zOgogICAgICAgICAgICAgICAgbG9nKCdTaW4gZGVz
:::Y2FyZ2FyOiAnCiAgICAgICAgICAgICAgICAgICAgKyAnIMK3ICcuam9pbihmWzo0
:::MF0gZm9yIGYgaW4gZmFsbG9zWzo4XSkKICAgICAgICAgICAgICAgICAgICArICgn
:::Li4uJyBpZiBsZW4oZmFsbG9zKSA+IDggZWxzZSAnJyksICdncmlzJykKICAgICAg
:::ICAgICAgcmV0dXJuIG9rYXMsIHRvdGFsCgogICAgICAgIGRlZiBfZGVzY2FyZ2Fy
:::X3BsYXlsaXN0KHNlbGYsIHVybCwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVy
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGRlc3Rpbm8sIGNvbGEp
:::OgogICAgICAgICAgICAiIiJCYWphIHVuYSBsaXN0YSBlbnRlcmEgZGUgWW91VHVi
:::ZSwgdW5hIGNhbmNpb24gdHJhcyBvdHJhLgogICAgICAgICAgICBEZXZ1ZWx2ZSAo
:::ZGVzY2FyZ2FkYXMsIHRvdGFsKS4iIiIKICAgICAgICAgICAgZGVmIGxvZyhtLCB0
:::PSdpbmZvJyk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQp
:::KQoKICAgICAgICAgICAgbG9nKCdMZXllbmRvIGxhIGxpc3RhIGRlIHJlcHJvZHVj
:::Y2nDs24uLi4nLCAnZ3JpcycpCiAgICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1
:::ZSwgJ25vX3dhcm5pbmdzJzogVHJ1ZSwKICAgICAgICAgICAgICAgICAnZXh0cmFj
:::dF9mbGF0JzogJ2luX3BsYXlsaXN0JywgJ3NvY2tldF90aW1lb3V0JzogMzAsCiAg
:::ICAgICAgICAgICAgICAgJ2xvZ2dlcic6IFJFR0lTVFJPfQogICAgICAgICAgICBf
:::YW50aV9ib3QobykKICAgICAgICAgICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8p
:::IGFzIHlkbDoKICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZv
:::KHVybCwgZG93bmxvYWQ9RmFsc2UpCiAgICAgICAgICAgIGVudHJhZGFzID0gbGlz
:::dChpbmZvLmdldCgnZW50cmllcycpIG9yIFtdKQogICAgICAgICAgICBpZiBub3Qg
:::ZW50cmFkYXM6CiAgICAgICAgICAgICAgICBsb2coJ05vIHNlIHZpbyBuaW5ndW5h
:::IGNhbmNpw7NuIGVuIGxhIGxpc3RhOyBzZSBpbnRlbnRhICcKICAgICAgICAgICAg
:::ICAgICAgICAnY29tbyB2aWRlbyBzdWVsdG8uJywgJ2F2aXNvJykKICAgICAgICAg
:::ICAgICAgIGFyY2hpdm8gPSBzZWxmLl9kZXNjYXJnYXJfdW5hKHNpbl9wbGF5bGlz
:::dCh1cmwpWzBdLCBjbGF2ZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgIGNhbGlkYWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY29s
:::YSkKICAgICAgICAgICAgICAgIHJldHVybiAoMSBpZiBhcmNoaXZvIGVsc2UgMCks
:::IDEKICAgICAgICAgICAgdGl0dWxvX3BsID0gc3RyKGluZm8uZ2V0KCd0aXRsZScp
:::IG9yICdsaXN0YScpWzo3MF0KICAgICAgICAgICAgdXJscywgdGl0dWxvcyA9IFtd
:::LCBbXQogICAgICAgICAgICBmb3IgZSBpbiBlbnRyYWRhczoKICAgICAgICAgICAg
:::ICAgIHUgPSBzdHIoZS5nZXQoJ3dlYnBhZ2VfdXJsJykgb3IgZS5nZXQoJ3VybCcp
:::IG9yICcnKQogICAgICAgICAgICAgICAgaWYgdSBhbmQgbm90IHUuc3RhcnRzd2l0
:::aCgnaHR0cCcpOgogICAgICAgICAgICAgICAgICAgIHUgPSAnaHR0cHM6Ly93d3cu
:::eW91dHViZS5jb20vd2F0Y2g/dj0nICsgdQogICAgICAgICAgICAgICAgaWYgbm90
:::IHUgYW5kIGUuZ2V0KCdpZCcpOgogICAgICAgICAgICAgICAgICAgIHUgPSAnaHR0
:::cHM6Ly93d3cueW91dHViZS5jb20vd2F0Y2g/dj0nICsgc3RyKGVbJ2lkJ10pCiAg
:::ICAgICAgICAgICAgICBpZiBub3QgdS5zdGFydHN3aXRoKCdodHRwJyk6CiAgICAg
:::ICAgICAgICAgICAgICAgY29udGludWUKICAgICAgICAgICAgICAgIHVybHMuYXBw
:::ZW5kKHUpCiAgICAgICAgICAgICAgICB0aXR1bG9zLmFwcGVuZChzdHIoZS5nZXQo
:::J3RpdGxlJykgb3IgdSBvciAnPycpWzo3MF0pCiAgICAgICAgICAgIHJldHVybiBz
:::ZWxmLl9kZXNjYXJnYXJfbG90ZSh1cmxzLCBjbGF2ZSwgY2FsaWRhZF9hcmcsIGVt
:::YmViZXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBk
:::ZXN0aW5vLCBjb2xhLCB0aXR1bG9zPXRpdHVsb3MsCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICB0aXR1bG9fcGw9dGl0dWxvX3BsKQoKICAg
:::ICAgICBkZWYgX2hpbG9fZGVzY2FyZ2FyKHNlbGYsIGNmZyk6CiAgICAgICAgICAg
:::IGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5m
:::bycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAg
:::ICAgICAgICAgICMgdjIuMjY6IGNmZyBwdWVkZSB0cmFlciAnbG90ZScgKGRlc2Nh
:::cmdhcyBkZSBsYSBidXNxdWVkYSkKICAgICAgICAgICAgIyBzaW4gJ3VybCcgaW5k
:::aXZpZHVhbAogICAgICAgICAgICB1cmwgPSBjZmcuZ2V0KCd1cmwnLCAnJykKICAg
:::ICAgICAgICAgY2xhdmUgPSBzZWxmLl9mbXRfYWN0dWFsX3NvbG8oQUpVU1RFUy5n
:::ZXQoJ2Zvcm1hdG8nLCAnQUFDJykpCiAgICAgICAgICAgIGNhbGlkYWQgPSBBSlVT
:::VEVTLmdldCgnY2FsaWRhZCcsICcxMjhrJykKICAgICAgICAgICAgZW1iZWJlciA9
:::IGJvb2woQUpVU1RFUy5nZXQoJ2VtYmViZXInLCBUcnVlKSkKICAgICAgICAgICAg
:::ZGVzdGlubyA9IHJ1dGFfZXhwYW5kKAogICAgICAgICAgICAgICAgc3RyKEFKVVNU
:::RVMuZ2V0KCdkZXN0aW5vJywgX2Rlc3Rpbm9fcG9yX2RlZmVjdG8oKSkpKQogICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToK
:::ICAgICAgICAgICAgICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxh
:::ZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fk
:::b3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAg
:::ICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2Us
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICd5dC1kbHAgbm8gZXN0w6Eg
:::aW5zdGFsYWRvLicpKQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAg
:::ICAgICAgICAgZGVzdGluby5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRy
:::dWUpCiAgICAgICAgICAgICAgICBpZiBjbGF2ZSBpbiAoJ0ZMQUMnLCAnV0FWJyk6
:::CiAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcgPSAnMCcKICAgICAgICAg
:::ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcgPSAo
:::cmUuc3ViKHInW14wLTldJywgJycsIHN0cihjYWxpZGFkKSkKICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBvciAoJzEyOCcgaWYgY2xhdmUgPT0gJ0FB
:::QycgZWxzZSAnMzIwJykpCiAgICAgICAgICAgICAgICBpZiBjZmcuZ2V0KCdsb3Rl
:::Jyk6CiAgICAgICAgICAgICAgICAgICAgIyB2Mi4yNjogZGVzY2FyZ2EgbXVsdGlw
:::bGUgZGVzZGUgbGEgYnVzcXVlZGEgKGNvbGEgZGUKICAgICAgICAgICAgICAgICAg
:::ICAjIGNhbmNpb25lcyBlbGVnaWRhcyBlbiBlbCBhcmJvbCBkZSByZXN1bHRhZG9z
:::KQogICAgICAgICAgICAgICAgICAgIG9rYXMsIHRvdGFsID0gc2VsZi5fZGVzY2Fy
:::Z2FyX2xvdGUoCiAgICAgICAgICAgICAgICAgICAgICAgIGNmZ1snbG90ZSddLCBj
:::bGF2ZSwgY2FsaWRhZF9hcmcsIGVtYmViZXIsIGRlc3Rpbm8sCiAgICAgICAgICAg
:::ICAgICAgICAgICAgIGNvbGEpCiAgICAgICAgICAgICAgICAgICAgaWYgb2thcyBh
:::bmQgb2thcyA9PSB0b3RhbDoKICAgICAgICAgICAgICAgICAgICAgICAgbG9nKGYn
:::Q2FycGV0YToge2Rlc3Rpbm99JywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIFRydWUsICcnKSkKICAg
:::ICAgICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2ZpbicsICdkZXNjYXJnYScsIEZhbHNlLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgZidTZSBkZXNjYXJnYXJvbiB7b2thc30gZGUg
:::e3RvdGFsfSBkZSBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAnc2VsZWNjaW9uLiBSZXZpc2EgZWwgcmVnaXN0cm87IGxhcyAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAnZmFsbGFkYXMgc2UgcHVlZGVuIHJl
:::aW50ZW50YXIuJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgICAgICBpZiBjZmcuZ2V0KCdwbGF5bGlzdCcpOgogICAgICAgICAgICAgICAg
:::ICAgIG9rYXMsIHRvdGFsID0gc2VsZi5fZGVzY2FyZ2FyX3BsYXlsaXN0KAogICAg
:::ICAgICAgICAgICAgICAgICAgICB1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1i
:::ZWJlciwgZGVzdGlubywgY29sYSkKICAgICAgICAgICAgICAgICAgICBpZiBva2Fz
:::IGFuZCBva2FzID09IHRvdGFsOgogICAgICAgICAgICAgICAgICAgICAgICBsb2co
:::ZidDYXJwZXRhOiB7ZGVzdGlub30nLCAnZ3JpcycpCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgVHJ1ZSwgJycpKQog
:::ICAgICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdmaW4nLCAn
:::ZGVzY2FyZ2EnLCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgIGYn
:::U2UgZGVzY2FyZ2Fyb24ge29rYXN9IGRlIHt0b3RhbH0gZGUgbGEgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ3BsYXlsaXN0LiBMYSBVUkwgbm8gc2UgaGEg
:::Ym9ycmFkbyBwb3Igc2kgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ3F1
:::aWVyZXMgcmVpbnRlbnRhcmxvLicpKQogICAgICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICAgICAgdXJsX3VuaWNhID0gc2luX3BsYXlsaXN0KHVybClb
:::MF0KICAgICAgICAgICAgICAgICMgdjIuMTU6IGVzY2FsZXJhIGF1dG9tw6F0aWNh
:::IGRlIHJlaW50ZW50b3M6IHByaW1lcm8gbGEKICAgICAgICAgICAgICAgICMgdsOt
:::YSBjbMOhc2ljYSBkZSBsYSB2Mi44OyBzaSBZb3VUdWJlIHBpZGUgY29uZmlybWFj
:::acOzbiwKICAgICAgICAgICAgICAgICMgbGFzIHbDrWFzIG3Ds3ZpbGVzIGRlIGxh
:::IHYyLjkuIExhIHJlc3RyaWNjacOzbiBkZSBlZGFkIHNlCiAgICAgICAgICAgICAg
:::ICAjIGRldGVjdGEgYXBhcnRlIChyZWludGVudGFyIG5vIHNpcnZlKSBjb24gc3Ug
:::YXZpc28uCiAgICAgICAgICAgICAgICBhcmNoaXZvLCBjbGFzZSwgbXNnX2VyciA9
:::IGRlc2NhcmdhX2Nvbl9lc2NhbGVyYSgKICAgICAgICAgICAgICAgICAgICBzZWxm
:::LCB1cmxfdW5pY2EsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwgZGVzdGlu
:::bywKICAgICAgICAgICAgICAgICAgICBjb2xhKQogICAgICAgICAgICAgICAgaWYg
:::YXJjaGl2byBhbmQgUGF0aChhcmNoaXZvKS5leGlzdHMoKToKICAgICAgICAgICAg
:::ICAgICAgICBhcmNoaXZvID0gUGF0aChhcmNoaXZvKQogICAgICAgICAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gZm10X3RhbShh
:::cmNoaXZvLnN0YXQoKS5zdF9zaXplKQogICAgICAgICAgICAgICAgICAgIGV4Y2Vw
:::dCBPU0Vycm9yOgogICAgICAgICAgICAgICAgICAgICAgICB0YW0gPSAnPycKICAg
:::ICAgICAgICAgICAgICAgICBsb2coZifinJQgwqFMaXN0byEgIHthcmNoaXZvLm5h
:::bWV9ICAoe3RhbX0pJwogICAgICAgICAgICAgICAgICAgICAgICBmJ3t0ZXh0b19j
:::YWxpZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyl9JywgJ29rJykKICAgICAgICAgICAg
:::ICAgICAgICAjIHYyLjE0OiBzaSBxdWVkbyBjb24gY2FsaWRhZCBtYXMgYmFqYSBx
:::dWUgbGEgcGVkaWRhLAogICAgICAgICAgICAgICAgICAgICMgcHJlZ3VudGFyIHNp
:::IHNlIHJlaW50ZW50YSBwb3Igb3RyYXMgdmlhcyAocXVlZGFyYQogICAgICAgICAg
:::ICAgICAgICAgICMgY29uIGxhIG1lam9yIGRlIGxhcyBkb3MpIG8gc2UgY29uc2Vy
:::dmEgZXN0YS4KICAgICAgICAgICAgICAgICAgICBhcmNoaXZvID0gcmVpbnRlbnRv
:::X2NhbGlkYWQoCiAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYsIHVybF91bmlj
:::YSwgY2xhdmUsIGNhbGlkYWRfYXJnLCBlbWJlYmVyLAogICAgICAgICAgICAgICAg
:::ICAgICAgICBkZXN0aW5vLCBhcmNoaXZvLCBjb2xhKQogICAgICAgICAgICAgICAg
:::ICAgIGxvZyhmJ0NhcnBldGE6IHthcmNoaXZvLnBhcmVudH0nLCAnZ3JpcycpCiAg
:::ICAgICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2EnLCBU
:::cnVlLCAnJykpCiAgICAgICAgICAgICAgICBlbGlmIGNsYXNlID09ICdlZGFkJzoK
:::ICAgICAgICAgICAgICAgICAgICBsb2coJ+KcliBObyBzZSBwdWVkZSBkZXNjYXJn
:::YXI6IGVsIHZpZGVvIHRpZW5lICcKICAgICAgICAgICAgICAgICAgICAgICAgJ1JF
:::U1RSSUNDScOTTiBERSBFREFELiBObyBlcyB1biBmYWxsbyBkZSBsYSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICdhcHA6IFlvdVR1YmUgbm8gZGVqYSBiYWphciBl
:::c2UgdmlkZW8gc2luIHVuYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICdzZXNp
:::w7NuIGFiaWVydGEuJywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICBsb2co
:::J1F1w6kgaGFjZXI6IGJ1c2NhIG90cmEgdmVyc2nDs24gZGUgbGEgY2FuY2nDs24g
:::JwogICAgICAgICAgICAgICAgICAgICAgICAnc2luIHJlc3RyaWNjacOzbiBkZSBl
:::ZGFkIChseXJpYyB2aWRlbywgcmFkaW8gJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAnZWRpdCwgb3RybyBjYW5hbCkgeSBkZXNjYXJnYSBlc2EuJywgJ2dyaXMnKQog
:::ICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywg
:::RmFsc2UsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdFbCB2aWRlbyB0
:::aWVuZSByZXN0cmljY2nDs24gZGUgZWRhZDogbm8gc2UgJwogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAncHVlZGUgZGVzY2FyZ2FyLiBCdXNjYSBvdHJvIHZp
:::ZGVvIHNpbiBsYSAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdyZXN0
:::cmljY2nDs24uJykpCiAgICAgICAgICAgICAgICBlbGlmIGNsYXNlID09ICdib3Qn
:::OgogICAgICAgICAgICAgICAgICAgIGxvZygn4pyWIFlvdVR1YmUgcGlkacOzIHZl
:::cmlmaWNhY2nDs24gcG9yIHRvZGFzIGxhcyAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICd2w61hczogJyArIChtc2dfZXJyIG9yICcnKVs6MjUwXSwgJ2Vycm9yJykK
:::ICAgICAgICAgICAgICAgICAgICBsb2coJ1N1ZWxlbiBmdW5jaW9uYXI6IGVzcGVy
:::YXIgdW5vcyBtaW51dG9zLCBwdWxzYXIgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAnQ3RybCtVIChhY3R1YWxpemFyIHl0LWRscCkgbyBwcm9iYXIgY29uIG90cmEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAncmVkIChlbCB3aWZpIGRlIGNhc2Ep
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
:::dWVsZW4gZnVuY2lvbmFyOiBlc3BlcmFyIHVub3MgbWludXRvcywgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJ3B1bHNhciBDdHJsK1UgKGFjdHVhbGl6YXIg
:::eXQtZGxwKSBvIHByb2JhciAnCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAn
:::Y29uIG90cmEgcmVkIChlbCB3aWZpIGRlIGNhc2EpLicsICdncmlzJykKICAgICAg
:::ICAgICAgICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICBsb2co
:::J+KcliBObyBzZSBwdWRvIGRlc2NhcmdhcjogJyArIG1zZywgJ2Vycm9yJykKICAg
:::ICAgICAgICAgICAgICAgICAgICAgbG9nKCdDb25zZWpvczogcmV2aXNhIGxhIFVS
:::TCB5IHR1IGNvbmV4acOzbjsgc2kgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgJ1lvdVR1YmUgY2FtYmnDsyBhbGdvLCBwdWxzYSBDdHJsK1UgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgJyhhY3R1YWxpemFyIHl0LWRscCkgeSByZWlu
:::dGVudGEuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAg
:::ICAgICAgICAgICBsb2coZifinJYgRXJyb3IgaW5lc3BlcmFkbyAoe25vbWJyZV9l
:::eGN9KToge2V9JywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICB0YiA9IHRy
:::YWNlYmFjay5mb3JtYXRfZXhjKGxpbWl0PTMpCiAgICAgICAgICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgICAgICAgICB3aXRoIG9wZW4oTE9HX0VSUk9S
:::RVMsICdhJywgZW5jb2Rpbmc9J3V0Zi04JykgYXMgZmg6CiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBmaC53cml0ZSh0YiArICdcbicpCiAgICAgICAgICAgICAg
:::ICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAg
:::cGFzcwogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAnZGVzY2FyZ2En
:::LCBGYWxzZSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnTm8gc2UgcHVkbyBj
:::b21wbGV0YXIgbGEgZGVzY2FyZ2EuIFJldmlzYSBlbCAnCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ3JlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxlcy4nKSkKCiAg
:::ICAgICAgZGVmIF9oaWxvX2NvbXByb2JhcihzZWxmLCBjZmcpOgogICAgICAgICAg
:::ICBjb2xhID0gc2VsZi5jb2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2lu
:::Zm8nKToKICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgog
:::ICAgICAgICAgICBjYXJwZXRhID0gcnV0YV9leHBhbmQoCiAgICAgICAgICAgICAg
:::ICBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nLCBfZGVzdGlub19wb3JfZGVmZWN0
:::bygpKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGlmIG5vdCBj
:::YXJwZXRhLmlzX2RpcigpOgogICAgICAgICAgICAgICAgICAgIGxvZyhmJ0xhIGNh
:::cnBldGEgdG9kYXbDrWEgbm8gZXhpc3RlOiB7Y2FycGV0YX0nLCAnYXZpc28nKQog
:::ICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ2NvbXByb2JhY2lv
:::bicsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgICAgICByZXR1cm4KICAgICAg
:::ICAgICAgICAgIGlmIEZGUFJPQkUgaXMgTm9uZToKICAgICAgICAgICAgICAgICAg
:::ICBsb2coJ2ZmcHJvYmUgbm8gZXN0w6EgZGlzcG9uaWJsZSAodmllbmUgY29uIEZG
:::bXBlZykuICcKICAgICAgICAgICAgICAgICAgICAgICAgJ0VqZWN1dGEgRGVzY2Fy
:::Z2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5zdGFsYXJsby4nLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGNvbGEucHV0
:::KCgnZmluJywgJ2NvbXByb2JhY2lvbicsIFRydWUsICcnKSkKICAgICAgICAgICAg
:::ICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIGV4dHMgPSAoJy5tNGEnLCAn
:::Lm1wMycsICcuZmxhYycsICcud2F2JywgJy53bWEnLCAnLmF2aScpCiAgICAgICAg
:::ICAgICAgICBhcmNoaXZvcyA9IFtwIGZvciBwIGluIHNvcnRlZChjYXJwZXRhLnJn
:::bG9iKCcqJykpCiAgICAgICAgICAgICAgICAgICAgICAgICAgICBpZiBwLmlzX2Zp
:::bGUoKSBhbmQgcC5zdWZmaXgubG93ZXIoKSBpbiBleHRzCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBhbmQgJ190bXAnIG5vdCBpbiBwLnBhcnRzXQogICAgICAg
:::ICAgICAgICAgbG9nKGYnQ29tcHJvYmFuZG8ge2xlbihhcmNoaXZvcyl9IGFyY2hp
:::dm8ocykgZW4gJwogICAgICAgICAgICAgICAgICAgIGYne2NhcnBldGF9IC4uLics
:::ICd0aXR1bG8nKQogICAgICAgICAgICAgICAgaWYgbm90IGFyY2hpdm9zOgogICAg
:::ICAgICAgICAgICAgICAgIGxvZygnTm8gaGF5IGFyY2hpdm9zIGRlIGF1ZGlvIG8g
:::dmlkZW8gdG9kYXbDrWEuJywgJ2dyaXMnKQogICAgICAgICAgICAgICAgICAgIGNv
:::bGEucHV0KCgnZmluJywgJ2NvbXByb2JhY2lvbicsIFRydWUsICcnKSkKICAgICAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgICAgIHRvdGFsID0gMAog
:::ICAgICAgICAgICAgICAgYmFqYXMgPSAwCiAgICAgICAgICAgICAgICBmb3IgcCBp
:::biBhcmNoaXZvczoKICAgICAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHIgPSBzdWJwcm9jZXNzLnJ1bigKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIFtzdHIoRkZQUk9CRSksICctdicsICdlcnJvcicsICctc2hv
:::d19lbnRyaWVzJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnZm9ybWF0
:::PWJpdF9yYXRlLGR1cmF0aW9uLHNpemUnLCAnLW9mJywgJ2pzb24nLAogICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0cihwKV0sCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLCBzdGRlcnI9c3VicHJv
:::Y2Vzcy5QSVBFLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD1UcnVl
:::LCBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9J3JlcGxhY2UnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgdGltZW91dD0zMCkKICAgICAgICAgICAgICAgICAg
:::ICAgICAgZGF0b3MgPSBqc29uLmxvYWRzKHIuc3Rkb3V0IG9yICd7fScpLmdldCgn
:::Zm9ybWF0Jywge30pCiAgICAgICAgICAgICAgICAgICAgICAgIGticHMgPSBpbnQo
:::ZmxvYXQoZGF0b3MuZ2V0KCdiaXRfcmF0ZScpIG9yIDApIC8gMTAwMCkKICAgICAg
:::ICAgICAgICAgICAgICAgICAgZHVyID0gZmxvYXQoZGF0b3MuZ2V0KCdkdXJhdGlv
:::bicpIG9yIDApCiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9IGludChmbG9h
:::dChkYXRvcy5nZXQoJ3NpemUnKSBvciAwKSkKICAgICAgICAgICAgICAgICAgICBl
:::eGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgICAgICBsb2coZifC
:::tyB7cC5uYW1lWzo2MF19IOKAlCBubyBzZSBwdWRvIGxlZXInLCAnYXZpc28nKQog
:::ICAgICAgICAgICAgICAgICAgICAgICBjb250aW51ZQogICAgICAgICAgICAgICAg
:::ICAgIHRvdGFsICs9IHRhbQogICAgICAgICAgICAgICAgICAgIHRleHRvLCBuaXZl
:::bCA9IGNsYXNlX2NhbGlkYWQocC5zdWZmaXgubG93ZXIoKSwga2JwcykKICAgICAg
:::ICAgICAgICAgICAgICBpZiBuaXZlbCA9PSAyOgogICAgICAgICAgICAgICAgICAg
:::ICAgICBiYWphcyArPSAxCiAgICAgICAgICAgICAgICAgICAgdGFnID0gKCdvaycg
:::aWYgbml2ZWwgPT0gMAogICAgICAgICAgICAgICAgICAgICAgICAgICBlbHNlICgn
:::YXZpc28nIGlmIG5pdmVsID09IDEgZWxzZSAnZXJyb3InKSkKICAgICAgICAgICAg
:::ICAgICAgICBsb2coZifCtyB7cC5uYW1lWzo1OF19IOKAlCB7dGV4dG99IMK3IHtm
:::bXRfdGllbShkdXIpfSDCtyAnCiAgICAgICAgICAgICAgICAgICAgICAgIGYne2Zt
:::dF90YW0odGFtKX0nLCB0YWcpCiAgICAgICAgICAgICAgICBsb2coZidSZXN1bHRh
:::ZG86IHtsZW4oYXJjaGl2b3MpfSBhcmNoaXZvKHMpIMK3ICcKICAgICAgICAgICAg
:::ICAgICAgICBmJ3tmbXRfdGFtKHRvdGFsKX0gZW4gdG90YWwgwrcge2JhamFzfSBj
:::b24gY2FsaWRhZCBiYWphJywKICAgICAgICAgICAgICAgICAgICAndGl0dWxvJykK
:::ICAgICAgICAgICAgICAgIGlmIGJhamFzOgogICAgICAgICAgICAgICAgICAgIGxv
:::ZygnQ29uc2VqbzogbG9zIGFyY2hpdm9zIG1hcmNhZG9zIGVuIHJvam8gc2UgcHVl
:::ZGVuICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3ZvbHZlciBhIGRlc2Nhcmdh
:::ciBjb24gbcOhcyBiaXRyYXRlLicsICdncmlzJykKICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgbG9nKGYnRXJyb3IgYWwg
:::Y29tcHJvYmFyIGxhIGNhcnBldGE6IHtlfScsICdlcnJvcicpCiAgICAgICAgICAg
:::IGZpbmFsbHk6CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICdjb21w
:::cm9iYWNpb24nLCBUcnVlLCAnJykpCgogICAgICAgIGRlZiBfaGlsb19hY3R1YWxp
:::emFyKHNlbGYsIGNmZyk6CiAgICAgICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAg
:::ICAgICAgICAgIGRlZiBsb2cobSwgdD0naW5mbycpOgogICAgICAgICAgICAgICAg
:::Y29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKCiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIGxvZygnQWN0dWFsaXphbmRvIHl0LWRscCB5IG11dGFnZW4uLi4n
:::LCAnZ3JpcycpCiAgICAgICAgICAgICAgICBwID0gc3VicHJvY2Vzcy5ydW4oCiAg
:::ICAgICAgICAgICAgICAgICAgW3N5cy5leGVjdXRhYmxlLCAnLW0nLCAncGlwJywg
:::J2luc3RhbGwnLCAnLS11cGdyYWRlJywKICAgICAgICAgICAgICAgICAgICAgJy0t
:::bm8td2Fybi1zY3JpcHQtbG9jYXRpb24nLCAneXQtZGxwJywgJ211dGFnZW4nXSwK
:::ICAgICAgICAgICAgICAgICAgICBzdGRvdXQ9c3VicHJvY2Vzcy5QSVBFLCBzdGRl
:::cnI9c3VicHJvY2Vzcy5TVERPVVQsCiAgICAgICAgICAgICAgICAgICAgdGV4dD1U
:::cnVlLCBlbmNvZGluZz0ndXRmLTgnLCBlcnJvcnM9J3JlcGxhY2UnLCB0aW1lb3V0
:::PTYwMCkKICAgICAgICAgICAgICAgIGZvciBsbiBpbiAocC5zdGRvdXQgb3IgJycp
:::LnN0cmlwKCkuc3BsaXRsaW5lcygpWy02Ol06CiAgICAgICAgICAgICAgICAgICAg
:::bG9nKCcgICAnICsgbG5bOjE2MF0sICdncmlzJykKICAgICAgICAgICAgICAgIGlm
:::IHAucmV0dXJuY29kZSA9PSAwOgogICAgICAgICAgICAgICAgICAgIGxvZygneXQt
:::ZGxwIGFjdHVhbGl6YWRvLiBSZWluaWNpYSBsYSBhcGxpY2FjacOzbiBwYXJhICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgJ3VzYXIgbGEgdmVyc2nDs24gbnVldmEu
:::JywgJ29rJykKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAg
:::ICAgbG9nKCdMYSBhY3R1YWxpemFjacOzbiBmYWxsw7MgKMK/c2luIGludGVybmV0
:::PykuJywgJ2Vycm9yJykKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBl
:::OgogICAgICAgICAgICAgICAgbG9nKGYnTm8gc2UgcHVkbyBlamVjdXRhciBwaXA6
:::IHtlfScsICdlcnJvcicpCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2ZpbicsICdhY3R1YWxpemFjaW9uJywgVHJ1ZSwgJycp
:::KQoKICAgICAgICBkZWYgX21zZ19lcnJvcihzZWxmLCBlKToKICAgICAgICAgICAg
:::bGluZWFzID0gW2wgZm9yIGwgaW4gc3RyKGUpLnN0cmlwKCkuc3BsaXRsaW5lcygp
:::IGlmIGwuc3RyaXAoKV0KICAgICAgICAgICAgcmV0dXJuIChsaW5lYXNbMF1bOjI1
:::MF0gaWYgbGluZWFzCiAgICAgICAgICAgICAgICAgICAgZWxzZSBmJ3t0eXBlKGUp
:::Ll9fbmFtZV9ffTogc2luIGRldGFsbGVzJykKCiAgICAgICAgIyAtLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gYXJyYW5xdWUK
:::ICAgICAgICBkZWYgX2FycmFucXVlKHNlbGYpOgogICAgICAgICAgICBzZWxmLl9s
:::b2coZidNdXNpa0FMQU4gdntBUFBfVn0nLCAndGl0dWxvJykKICAgICAgICAgICAg
:::c2VsZi5fbG9nKCdOb3ZlZGFkZXMgdjIuMjY6IGJ1c2NhIGNhbmNpb25lcyBwb3Ig
:::bm9tYnJlIGVuIGVsICcKICAgICAgICAgICAgICAgICAgICAgICdncnVwbyDCq0J1
:::c2NhciBlbiBZb3VUdWJlwrsgKHNpbiBwZWdhciBVUkwpLCBlbGlnZSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAndmFyaWFzIGNvbiBDdHJsK2NsaWMgeSBkZXNjw6Fy
:::Z2FsYXMgZW4gY29sYTsgeSBlbCAnCiAgICAgICAgICAgICAgICAgICAgICAndGVt
:::YSBudWV2byDCq0FsYW5zIFRvdWNowrsuIEN0cmwrVTogYWN0dWFsaXphciAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAneXQtZGxwIMK3IEN0cmwrTDogbGltcGlhciBy
:::ZWdpc3RybycsICdncmlzJykKICAgICAgICAgICAgdGhyZWFkaW5nLlRocmVhZCh0
:::YXJnZXQ9c2VsZi5faGlsb192ZXJzaW9uLCBkYWVtb249VHJ1ZSkuc3RhcnQoKQoK
:::ICAgICAgICBkZWYgX2hpbG9fdmVyc2lvbihzZWxmKToKICAgICAgICAgICAgY29s
:::YSA9IHNlbGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6
:::CiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAg
:::ICAgICAgaWYgWVRfRExQIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsb2coJ3l0
:::LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEgJwogICAgICAgICAgICAg
:::ICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhcmxvLics
:::ICdlcnJvcicpCiAgICAgICAgICAgICAgICBjb2xhLnB1dCgoJ2ZpbicsICd2ZXJz
:::aW9uJywgVHJ1ZSwgJycpKQogICAgICAgICAgICAgICAgcmV0dXJuCiAgICAgICAg
:::ICAgIHRyeToKICAgICAgICAgICAgICAgIGluc3RhbGFkYSA9IFlUX0RMUC52ZXJz
:::aW9uLl9fdmVyc2lvbl9fCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAg
:::ICAgICAgICAgICAgICBpbnN0YWxhZGEgPSAnPycKICAgICAgICAgICAgdWx0aW1h
:::ID0gTm9uZQogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICB3aXRoIHVy
:::bG9wZW4oJ2h0dHBzOi8vcHlwaS5vcmcvcHlwaS95dC1kbHAvanNvbicsIHRpbWVv
:::dXQ9MTIpIGFzIHI6CiAgICAgICAgICAgICAgICAgICAgdWx0aW1hID0ganNvbi5s
:::b2FkcyhyLnJlYWQoKS5kZWNvZGUoJ3V0Zi04JykpWydpbmZvJ11bJ3ZlcnNpb24n
:::XQogICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAg
:::dWx0aW1hID0gTm9uZQogICAgICAgICAgICBpZiB1bHRpbWEgaXMgTm9uZToKICAg
:::ICAgICAgICAgICAgIGxvZyhmJ3l0LWRscDogdmVyc2nDs24ge2luc3RhbGFkYX0g
:::JwogICAgICAgICAgICAgICAgICAgICcobm8gc2UgcHVkbyBjb21wcm9iYXIgc2kg
:::aGF5IG5vdmVkYWRlcykuJywgJ2dyaXMnKQogICAgICAgICAgICBlbGlmIHN0cih1
:::bHRpbWEpID09IHN0cihpbnN0YWxhZGEpOgogICAgICAgICAgICAgICAgbG9nKGYn
:::eXQtZGxwOiBlbiBsYSB1bHRpbWEgdmVyc2lvbiAoe2luc3RhbGFkYX0pLicsICdp
:::bmZvJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZyhmJ3l0
:::LWRscDogaGF5IHZlcnNpb24gbnVldmEgKHt1bHRpbWF9KTsgaW5zdGFsYWRhOiAn
:::CiAgICAgICAgICAgICAgICAgICAgZid7aW5zdGFsYWRhfS4gUHVsc2EgQ3RybCtV
:::IHBhcmEgYWN0dWFsaXphci4nLCAnYXZpc28nKQogICAgICAgICAgICBpZiBGRk1Q
:::RUcgaXMgTm9uZToKICAgICAgICAgICAgICAgIGxvZygnRkZtcGVnOiBOTyBFTkNP
:::TlRSQURPIOKAlCBlamVjdXRhIERlc2NhcmdhZG9yTXVzaWNhLmJhdCAnCiAgICAg
:::ICAgICAgICAgICAgICAgJ3BhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAg
:::ICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgbG9nKGYnRkZtcGVnOiBPSyAo
:::e0ZGTVBFR30pJywgJ2dyaXMnKQogICAgICAgICAgICBsb2coJ0NhcnBldGEgZGUg
:::Z3VhcmRhZG86ICcgKyBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8nKSksICdncmlz
:::JykKICAgICAgICAgICAgY29sYS5wdXQoKCdmaW4nLCAndmVyc2lvbicsIFRydWUs
:::ICcnKSkKCgojIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gbWFpbgpkZWYgbWFpbigpOgogICAg
:::X3JlY29uZmlndXJhcl9zYWxpZGEoKQogICAgIyBbdjIuMjRdIFBhcsOhbWV0cm8g
:::b3BjaW9uYWwgLS1hdmlzby1saXN0byBBUkNISVZPIChzb2xvIGxvIHBhc2EgZWwK
:::ICAgICMgaW5zdGFsYWRvciAuc2ggZGUgTGludXgpOiBlbiBjdWFudG8gbGEgdmVu
:::dGFuYSBlc3TDoSBjcmVhZGEgeQogICAgIyBkaWJ1amFkYSwgc2UgZXNjcmliZSBB
:::UkNISVZPLiBFbCAuc2ggZXNwZXJhIGVzZSBhcmNoaXZvIHksIGFsCiAgICAjIGFw
:::YXJlY2VyLCBjaWVycmEgc3UgdGVybWluYWwgZGVqYW5kbyBsYSBHVUkgc29sYSAo
:::aWd1YWwgcXVlIGVsCiAgICAjIC5iYXQgZW4gV2luZG93cyBjb24gc3RhcnQgIiIg
:::cHl0aG9udy5leGUpLiBFbiBXaW5kb3dzIG5vIHNlIHBhc2EKICAgICMgeSBlc3Rv
:::IG5vIHNlIHVzYS4KICAgIGFyY2hpdm9fbGlzdG8gPSBOb25lCiAgICBhcmdzID0g
:::c3lzLmFyZ3ZbMTpdCiAgICBpZiAnLS1hdmlzby1saXN0bycgaW4gYXJnczoKICAg
:::ICAgICBpID0gYXJncy5pbmRleCgnLS1hdmlzby1saXN0bycpCiAgICAgICAgaWYg
:::aSArIDEgPCBsZW4oYXJncyk6CiAgICAgICAgICAgIGFyY2hpdm9fbGlzdG8gPSBh
:::cmdzW2kgKyAxXQogICAgIyBbdjIuMjVdIEd1YXJkYXIgbGEgcnV0YSBkZWwgaW5z
:::dGFsYWRvciBxdWUgbm9zIGhhIGxhbnphZG8gKHZlcgogICAgIyBfZ3VhcmRhcl9p
:::bnN0YWxhZG9yX2Rlc2RlX2VudG9ybm8pLgogICAgX2d1YXJkYXJfaW5zdGFsYWRv
:::cl9kZXNkZV9lbnRvcm5vKCkKICAgIGlmIG5vdCBUS19PSzoKICAgICAgICBwcmlu
:::dCgnRXN0YSBhcGxpY2FjacOzbiBuZWNlc2l0YSBUa2ludGVyIChpbnRlcmZheiBn
:::csOhZmljYSkuJykKICAgICAgICBwcmludCgnRWwgUHl0aG9uIGFjdHVhbCBubyBs
:::byBpbmNsdXllLicpCiAgICAgICAgcHJpbnQoJ1Z1ZWx2ZSBhIGVqZWN1dGFyIERl
:::c2NhcmdhZG9yTXVzaWNhLmJhdCBwYXJhIGluc3RhbGFyIGVsICcKICAgICAgICAg
:::ICAgICAnUHl0aG9uIGFkZWN1YWRvLicpCiAgICAgICAgcmV0dXJuIDEKICAgIGNv
:::bXByb2Jhcl9lbnRvcm5vKCkKICAgIGFwcCA9IEFwcCgpCiAgICBpZiBhcmNoaXZv
:::X2xpc3RvOgogICAgICAgIHRyeToKICAgICAgICAgICAgIyBEaWJ1amFyIGxhIHZl
:::bnRhbmEgWUEgKGFudGVzIGRlIG1haW5sb29wKSBwYXJhIHF1ZSBlbCAuc2gKICAg
:::ICAgICAgICAgIyBjaWVycmUgc3UgdGVybWluYWwgZW4gZWwgbW9tZW50byBleGFj
:::dG86IG5pIGFudGVzIChxdWVkYXLDrWEKICAgICAgICAgICAgIyB1biB2YWPDrW8g
:::c2luIHZlbnRhbmEpIG5pIGRlc3B1w6lzIChzb2JyYXLDrWEgdW4gdGVybWluYWwp
:::LgogICAgICAgICAgICBhcHAudXBkYXRlX2lkbGV0YXNrcygpCiAgICAgICAgICAg
:::IGFwcC51cGRhdGUoKQogICAgICAgICAgICB3aXRoIG9wZW4oYXJjaGl2b19saXN0
:::bywgJ3cnLCBlbmNvZGluZz0ndXRmLTgnKSBhcyBfZjoKICAgICAgICAgICAgICAg
:::IF9mLndyaXRlKCdvaycpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgcGFzcwogICAgYXBwLm1haW5sb29wKCkKICAgIHJldHVybiAwCgoKaWYg
:::X19uYW1lX18gPT0gJ19fbWFpbl9fJzoKICAgIHRyeToKICAgICAgICBzeXMuZXhp
:::dChtYWluKCkpCiAgICBleGNlcHQgU3lzdGVtRXhpdDoKICAgICAgICByYWlzZQog
:::ICAgZXhjZXB0IEJhc2VFeGNlcHRpb246CiAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICB3aXRoIG9wZW4oTE9HX0VSUk9SRVMsICdhJywgZW5jb2Rpbmc9J3V0Zi04Jykg
:::YXMgZmg6CiAgICAgICAgICAgICAgICBmaC53cml0ZSh0cmFjZWJhY2suZm9ybWF0
:::X2V4YygpICsgJ1xuJykKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAg
:::ICAgICBwYXNzCiAgICAgICAgcmFpc2UK
