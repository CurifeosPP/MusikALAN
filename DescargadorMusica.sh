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
V_LOCAL="2.25"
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
:::dXJsbGliLnJlcXVlc3QgaW1wb3J0IHVybG9wZW4KCkFQUF9WID0gJzIuMjUnCkFQ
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
:::LS0tLS0tLS0tIHRlbWFzClRFTUFTID0gewogICAgJ09zY3Vybyc6IGRpY3QoCiAg
:::ICAgICAgZm9uZG89JyMxZTFmMjInLCBjYW1wbz0nIzJhMmQzMScsIGNhbXBvX2Jv
:::cmRlPScjM2EzZTQ0JywKICAgICAgICB0ZXh0bz0nI2Q4ZGFkYycsIHRleHRvMj0n
:::IzlhOWZhNCcsCiAgICAgICAgYm90b249JyMzYTNkNDInLCBib3Rvbl9hY3Q9JyM0
:::YTRlNTUnLCBib3Rvbl90eHQ9JyNlOGVhZWMnLAogICAgICAgIGxvZz0nIzE0MTUx
:::OCcsIGxvZ190eHQ9JyNjZmQzZDcnLCBhY2VudG89JyM0ZjljZjknLAogICAgICAg
:::IG9rPScjN2VjOTdmJywgZXJyb3I9JyNlNTczNzMnLCBhdmlzbz0nI2Q4YjY0YScs
:::IHRyb3VnaD0nIzI2MjgyYycsCiAgICAgICAgcGxhY2Vob2xkZXI9JyM3NzdjODIn
:::KSwKICAgICdDbGFybyc6IGRpY3QoCiAgICAgICAgZm9uZG89JyNmMmYzZjUnLCBj
:::YW1wbz0nI2ZmZmZmZicsIGNhbXBvX2JvcmRlPScjYzRjOGNkJywKICAgICAgICB0
:::ZXh0bz0nIzI0MjcyYScsIHRleHRvMj0nIzZhNzA3NicsCiAgICAgICAgYm90b249
:::JyNlM2U1ZTgnLCBib3Rvbl9hY3Q9JyNkMmQ1ZGEnLCBib3Rvbl90eHQ9JyMyNDI3
:::MmEnLAogICAgICAgIGxvZz0nI2ZmZmZmZicsIGxvZ190eHQ9JyMyYjJlMzEnLCBh
:::Y2VudG89JyMxYTY2ZDYnLAogICAgICAgIG9rPScjMWU3ZTM0JywgZXJyb3I9JyNj
:::NjI4MjgnLCBhdmlzbz0nIzlhNjcwMCcsIHRyb3VnaD0nI2RmZTFlNCcsCiAgICAg
:::ICAgcGxhY2Vob2xkZXI9JyM5YWEwYTYnKSwKfQoKUExBQ0VIT0xERVJfVVJMID0g
:::J2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9Li4uJwoKRlVFTlRFX1VJ
:::ID0gKCdTZWdvZSBVSScsIDkpCkZVRU5URV9CVE4gPSAoJ1NlZ29lIFVJJywgMTAp
:::CkZVRU5URV9CVE5fRyA9ICgnU2Vnb2UgVUknLCAxMSkKRlVFTlRFX0xPRyA9ICgn
:::Q29uc29sYXMnLCAxMCkKCgppZiBUS19PSzoKCiAgICBjbGFzcyBBcHAodGsuVGsp
:::OgogICAgICAgICIiIlZlbnRhbmEgcHJpbmNpcGFsIChkaXNlw7FvIGVzcGVqbyBk
:::ZWwgbW9ja3VwOiBncnVwb3Mgb3NjdXJvcykuIiIiCgogICAgICAgICMgLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIGNvbnN0
:::cnVjY2nDs24KICAgICAgICBkZWYgX19pbml0X18oc2VsZik6CiAgICAgICAgICAg
:::IGlmIGdldGF0dHIoc3lzLCAnZnJvemVuJywgRmFsc2UpOgogICAgICAgICAgICAg
:::ICAgcGFzcwogICAgICAgICAgICBzdXBlcigpLl9faW5pdF9fKCkKICAgICAgICAg
:::ICAgc2VsZi50aXRsZSgnTXVzaWtBTEFOJykKICAgICAgICAgICAgc2VsZi5nZW9t
:::ZXRyeSgnODYweDg0MCcpCiAgICAgICAgICAgIHNlbGYubWluc2l6ZSg3MDAsIDY2
:::MCkKICAgICAgICAgICAgc2VsZi5jb2xhID0gcXVldWUuUXVldWUoKQogICAgICAg
:::ICAgICBzZWxmLl9vY3VwYWRvID0gRmFsc2UKICAgICAgICAgICAgc2VsZi5fZW5f
:::cGxhY2Vob2xkZXIgPSBUcnVlCiAgICAgICAgICAgIHNlbGYuX3RlbWFfYWN0dWFs
:::ID0gQUpVU1RFUy5nZXQoJ3RlbWEnLCAnT3NjdXJvJykKICAgICAgICAgICAgaWYg
:::c2VsZi5fdGVtYV9hY3R1YWwgbm90IGluIFRFTUFTOgogICAgICAgICAgICAgICAg
:::c2VsZi5fdGVtYV9hY3R1YWwgPSAnT3NjdXJvJwoKICAgICAgICAgICAgc2VsZi5f
:::ZXN0aWxvID0gdHRrLlN0eWxlKHNlbGYpCiAgICAgICAgICAgIHRyeToKICAgICAg
:::ICAgICAgICAgIHNlbGYuX2VzdGlsby50aGVtZV91c2UoJ2NsYW0nKQogICAgICAg
:::ICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgcGFzcwoKICAg
:::ICAgICAgICAgc2VsZi5fY29uc3RydWlyKCkKICAgICAgICAgICAgc2VsZi5fYXBs
:::aWNhcl90ZW1hKCkKICAgICAgICAgICAgc2VsZi5fY29uZWN0YXJfZXZlbnRvcygp
:::CiAgICAgICAgICAgIFJFR0lTVFJPLmxvZyA9IGxhbWJkYSBtLCB0PSdhdmlzbyc6
:::IHNlbGYuY29sYS5wdXQoKCdsb2cnLCBtLCB0KSkKICAgICAgICAgICAgc2VsZi5h
:::ZnRlcig4MCwgc2VsZi5fYm9tYmVhcl9jb2xhKQogICAgICAgICAgICBzZWxmLmFm
:::dGVyKDE1MCwgc2VsZi5fYXJyYW5xdWUpCgogICAgICAgIGRlZiBfY29uc3RydWly
:::KHNlbGYpOgogICAgICAgICAgICBzZWxmLl93ZyA9IHt9ICAgICAgICAgIyByZWZl
:::cmVuY2lhcyBwYXJhIGVsIHRlbWEKICAgICAgICAgICAgc2VsZi5fYnRucyA9IFtd
:::ICAgICAgICMgYm90b25lcyBwbGFub3MgKHBhcmEgaG92ZXIvdGVtYSkKICAgICAg
:::ICAgICAgbWFyY28gPSB0ay5GcmFtZShzZWxmKQogICAgICAgICAgICBtYXJjby5w
:::YWNrKGZpbGw9J2JvdGgnLCBleHBhbmQ9VHJ1ZSwgcGFkeD0xMCwgcGFkeT04KQog
:::ICAgICAgICAgICBzZWxmLl93Z1snbWFyY28nXSA9IG1hcmNvCiAgICAgICAgICAg
:::IG1hcmNvLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9MSkKCiAgICAgICAgICAg
:::ICMgLS0tIGZpbGEgVGVtYSAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZjAgPSB0ay5GcmFtZShtYXJj
:::bykKICAgICAgICAgICAgZjAuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0n
:::ZXcnLCBwYWR5PSgwLCA2KSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2YwJ10gPSBm
:::MAogICAgICAgICAgICBzZWxmLl93Z1snbGJsX3RlbWEnXSA9IHRrLkxhYmVsKGYw
:::LCB0ZXh0PSdUZW1hOicsIGZvbnQ9RlVFTlRFX1VJKQogICAgICAgICAgICBzZWxm
:::Ll93Z1snbGJsX3RlbWEnXS5wYWNrKHNpZGU9J2xlZnQnKQogICAgICAgICAgICBz
:::ZWxmLmNtYl90ZW1hID0gdHRrLkNvbWJvYm94KAogICAgICAgICAgICAgICAgZjAs
:::IHZhbHVlcz1saXN0KFRFTUFTKSwgc3RhdGU9J3JlYWRvbmx5Jywgd2lkdGg9OSwK
:::ICAgICAgICAgICAgICAgIGZvbnQ9RlVFTlRFX1VJLCBzdHlsZT0nZ3guVENvbWJv
:::Ym94JykKICAgICAgICAgICAgc2VsZi5jbWJfdGVtYS5zZXQoc2VsZi5fdGVtYV9h
:::Y3R1YWwpCiAgICAgICAgICAgIHNlbGYuY21iX3RlbWEucGFjayhzaWRlPSdsZWZ0
:::JywgcGFkeD0oOCwgMCksIGlwYWR5PTIpCiAgICAgICAgICAgICMgdjIuMjU6IGJv
:::dMOzbiBPcGNpb25lcyAoY2FycGV0YSwgYWN0dWFsaXphci9yZXBhcmFyLAogICAg
:::ICAgICAgICAjIGRlc2luc3RhbGFyKS4gSWd1YWwgZW4gV2luZG93cyB5IExpbnV4
:::IChtaXNtYSBhcHApLgogICAgICAgICAgICBzZWxmLmJ0bl9vcGNpb25lcyA9IHNl
:::bGYuX2JvdG9uKGYwLCAnT3BjaW9uZXMnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHNlbGYuX2FicmlyX29wY2lvbmVzKQogICAg
:::ICAgICAgICBzZWxmLmJ0bl9vcGNpb25lcy5wYWNrKHNpZGU9J3JpZ2h0JywgaXBh
:::ZHk9MykKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBVUkwgZGUgWW91VHViZSAt
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAg
:::Z3UgPSB0ay5MYWJlbEZyYW1lKG1hcmNvLCB0ZXh0PSdVUkwgZGUgWW91VHViZScs
:::IGZvbnQ9RlVFTlRFX1VJLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::cmVsaWVmPSdzb2xpZCcsIGJkPTEpCiAgICAgICAgICAgIGd1LmdyaWQocm93PTEs
:::IGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT01KQogICAgICAgICAgICBzZWxm
:::Ll93Z1snZ3UnXSA9IGd1CiAgICAgICAgICAgIGd1LmNvbHVtbmNvbmZpZ3VyZSgw
:::LCB3ZWlnaHQ9MSkKICAgICAgICAgICAgc2VsZi5lbnRfdXJsID0gdGsuRW50cnko
:::Z3UsIGZvbnQ9RlVFTlRFX1VJLCByZWxpZWY9J2ZsYXQnLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICBoaWdobGlnaHR0aGlja25lc3M9MSkKICAg
:::ICAgICAgICAgc2VsZi5lbnRfdXJsLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlj
:::a3k9J2V3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeD04LCBw
:::YWR5PTgsIGlwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3BvbmVyX3BsYWNlaG9s
:::ZGVyKCkKICAgICAgICAgICAgIyB2Mi4xMjogYm90b24gUGVnYXIgKHBlZ2EgZWwg
:::ZW5sYWNlIGRlbCBwb3J0YXBhcGVsZXMpICsgWAogICAgICAgICAgICBzZWxmLmJ0
:::bl9wZWdhciA9IHNlbGYuX2JvdG9uKGd1LCAnUGVnYXInLCBzZWxmLl9wZWdhcl91
:::cmwpCiAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyLmdyaWQocm93PTAsIGNvbHVt
:::bj0xLCBzdGlja3k9J2UnLCBwYWR4PSgwLCA0KSwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBpcGFkeT0zKQogICAgICAgICAgICBzZWxmLmJ0bl94ID0g
:::c2VsZi5fYm90b24oZ3UsICdYJywgc2VsZi5fbGltcGlhcl91cmwsIHdpZHRoPTMp
:::CiAgICAgICAgICAgIHNlbGYuYnRuX3guZ3JpZChyb3c9MCwgY29sdW1uPTIsIHN0
:::aWNreT0nZScsIHBhZHg9KDAsIDgpLCBpcGFkeT0zKQoKICAgICAgICAgICAgIyAt
:::LS0gZ3J1cG86IEZvcm1hdG8geSBjYWxpZGFkIC0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLQogICAgICAgICAgICBnZiA9IHRrLkxhYmVsRnJhbWUobWFy
:::Y28sIHRleHQ9J0Zvcm1hdG8geSBjYWxpZGFkJywgZm9udD1GVUVOVEVfVUksCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICByZWxpZWY9J3NvbGlkJywgYmQ9
:::MSkKICAgICAgICAgICAgZ2YuZ3JpZChyb3c9MiwgY29sdW1uPTAsIHN0aWNreT0n
:::ZXcnLCBwYWR5PTUpCiAgICAgICAgICAgIHNlbGYuX3dnWydnZiddID0gZ2YKICAg
:::ICAgICAgICAgZ2YuY29sdW1uY29uZmlndXJlKDEsIHdlaWdodD0xKQogICAgICAg
:::ICAgICBzZWxmLl93Z1snbGJsX2ZtdCddID0gdGsuTGFiZWwoZ2YsIHRleHQ9J0Zv
:::cm1hdG86JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dnWyds
:::YmxfZm10J10uZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0aWNreT0ndycsIHBhZHg9
:::OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLmNtYl9mb3JtYXRvID0gdHRrLkNv
:::bWJvYm94KAogICAgICAgICAgICAgICAgZ2YsIHZhbHVlcz1bZlsndGV4dG8nXSBm
:::b3IgZiBpbiBGT1JNQVRPUy52YWx1ZXMoKV0sCiAgICAgICAgICAgICAgICBzdGF0
:::ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwgc3R5bGU9J2d4LlRDb21ib2Jv
:::eCcpCiAgICAgICAgICAgIHNlbGYuY21iX2Zvcm1hdG8uZ3JpZChyb3c9MCwgY29s
:::dW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIpCiAgICAgICAgICAgIHNlbGYu
:::X3dnWydsYmxfY2FsJ10gPSB0ay5MYWJlbChnZiwgdGV4dD0nQ2FsaWRhZDonLCBm
:::b250PUZVRU5URV9VSSkKICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jYWwnXS5n
:::cmlkKHJvdz0xLCBjb2x1bW49MCwgc3RpY2t5PSd3JywgcGFkeD04LCBwYWR5PTUp
:::CiAgICAgICAgICAgIHNlbGYuY21iX2NhbGlkYWQgPSB0dGsuQ29tYm9ib3goCiAg
:::ICAgICAgICAgICAgICBnZiwgc3RhdGU9J3JlYWRvbmx5JywgZm9udD1GVUVOVEVf
:::VUksIHN0eWxlPSdneC5UQ29tYm9ib3gnKQogICAgICAgICAgICBzZWxmLmNtYl9j
:::YWxpZGFkLmdyaWQocm93PTEsIGNvbHVtbj0xLCBzdGlja3k9J2V3JywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT01LCBpcGFk
:::eT0yKQogICAgICAgICAgICBzZWxmLl93Z1snbGJsX2NhciddID0gdGsuTGFiZWwo
:::Z2YsIHRleHQ9J0NhcnBldGE6JywgZm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAg
:::IHNlbGYuX3dnWydsYmxfY2FyJ10uZ3JpZChyb3c9MiwgY29sdW1uPTAsIHN0aWNr
:::eT0ndycsIHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBmYyA9IHRrLkZyYW1l
:::KGdmKQogICAgICAgICAgICBmYy5ncmlkKHJvdz0yLCBjb2x1bW49MSwgc3RpY2t5
:::PSdldycsIHBhZHg9OCwgcGFkeT01KQogICAgICAgICAgICBzZWxmLl93Z1snZmMn
:::XSA9IGZjCiAgICAgICAgICAgIGZjLmNvbHVtbmNvbmZpZ3VyZSgwLCB3ZWlnaHQ9
:::MSkKICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0YSA9IHRrLkVudHJ5KGZjLCBm
:::b250PUZVRU5URV9VSSwgcmVsaWVmPSdmbGF0JywKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGhpZ2hsaWdodHRoaWNrbmVzcz0xKQogICAg
:::ICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmdyaWQocm93PTAsIGNvbHVtbj0wLCBz
:::dGlja3k9J2V3JywgaXBhZHk9NCkKICAgICAgICAgICAgc2VsZi5lbnRfY2FycGV0
:::YS5pbnNlcnQoMCwgQUpVU1RFU1snZGVzdGlubyddKQogICAgICAgICAgICBzZWxm
:::LmJ0bl9jYW1iaWFyID0gc2VsZi5fYm90b24oZmMsICdDYW1iaWFyLi4uJywgc2Vs
:::Zi5fY2FtYmlhcl9jYXJwZXRhKQogICAgICAgICAgICBzZWxmLmJ0bl9jYW1iaWFy
:::LmdyaWQocm93PTAsIGNvbHVtbj0xLCBwYWR4PSg4LCAwKSwgaXBhZHk9MykKICAg
:::ICAgICAgICAgc2VsZi5idG5fYWJyaXIgPSBzZWxmLl9ib3RvbihmYywgJ0Ficmly
:::Jywgc2VsZi5fYWJyaXJfZGVzdGlubywgd2lkdGg9NSkKICAgICAgICAgICAgc2Vs
:::Zi5idG5fYWJyaXIuZ3JpZChyb3c9MCwgY29sdW1uPTIsIHBhZHg9KDYsIDApLCBp
:::cGFkeT0zKQoKICAgICAgICAgICAgc2VsZi52YXJfZW1iZWJlciA9IHRrLkJvb2xl
:::YW5WYXIodmFsdWU9Ym9vbChBSlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUpKSkK
:::ICAgICAgICAgICAgc2VsZi5jaGtfZW1iZWJlciA9IHRrLkNoZWNrYnV0dG9uKAog
:::ICAgICAgICAgICAgICAgZ2YsIHRleHQ9J0VtYmViZXIgY2Fyw6F0dWxhLCBhcnRp
:::c3RhIHkgw6FsYnVtJywKICAgICAgICAgICAgICAgIHZhcmlhYmxlPXNlbGYudmFy
:::X2VtYmViZXIsIGZvbnQ9RlVFTlRFX1VJLCBhbmNob3I9J3cnLAogICAgICAgICAg
:::ICAgICAgcmVsaWVmPSdmbGF0JywgaGlnaGxpZ2h0dGhpY2tuZXNzPTAsIGJkPTAp
:::CiAgICAgICAgICAgIHNlbGYuY2hrX2VtYmViZXIuZ3JpZChyb3c9MywgY29sdW1u
:::PTAsIGNvbHVtbnNwYW49MiwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHN0aWNreT0nZXcnLCBwYWR4PTgsIHBhZHk9KDIsIDYpKQogICAgICAgICAg
:::ICAjIHYyLjk6IHbDrWEgYW50aS1ibG9xdWVvIChjb29raWVzIGRlbCBuYXZlZ2Fk
:::b3Igc2kgWW91VHViZQogICAgICAgICAgICAjIHBpZGUgdmVyaWZpY2FjacOzbikK
:::ICAgICAgICAgICAgc2VsZi5fd2dbJ2xibF9jb29raWVzJ10gPSB0ay5MYWJlbCgK
:::ICAgICAgICAgICAgICAgIGdmLCB0ZXh0PSdTaSBZb3VUdWJlIGJsb3F1ZWE6Jywg
:::Zm9udD1GVUVOVEVfVUkpCiAgICAgICAgICAgIHNlbGYuX3dnWydsYmxfY29va2ll
:::cyddLmdyaWQocm93PTQsIGNvbHVtbj0wLCBzdGlja3k9J3cnLAogICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT01KQog
:::ICAgICAgICAgICBzZWxmLmNtYl9jb29raWVzID0gdHRrLkNvbWJvYm94KAogICAg
:::ICAgICAgICAgICAgZ2YsIHZhbHVlcz0oWydBdXRvbcOhdGljbyAocmVjb21lbmRh
:::ZG8pJ10KICAgICAgICAgICAgICAgICAgICAgICAgICAgICsgWydVc2FyIGNvb2tp
:::ZXMgZGUgJyArIG4uY2FwaXRhbGl6ZSgpCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmb3IgbiBpbiBOQVZFR0FET1JFU19DT09LSUVTXSksCiAgICAgICAg
:::ICAgICAgICBzdGF0ZT0ncmVhZG9ubHknLCBmb250PUZVRU5URV9VSSwgc3R5bGU9
:::J2d4LlRDb21ib2JveCcpCiAgICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuZ3Jp
:::ZChyb3c9NCwgY29sdW1uPTEsIHN0aWNreT0nZXcnLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgcGFkeD04LCBwYWR5PTUsIGlwYWR5PTIpCiAgICAg
:::ICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuc2V0KCdBdXRvbcOhdGljbyAocmVjb21l
:::bmRhZG8pJykKCiAgICAgICAgICAgICMgLS0tIGdydXBvOiBlc3RpbWFjacOzbiAt
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAg
:::ICAgIGdlID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRXN0aW1hY2nDs24n
:::LCBmb250PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHJlbGllZj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBnZS5ncmlkKHJvdz0z
:::LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9NSkKICAgICAgICAgICAgc2Vs
:::Zi5fd2dbJ2dlJ10gPSBnZQogICAgICAgICAgICBnZS5jb2x1bW5jb25maWd1cmUo
:::MCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24gPSB0
:::ay5MYWJlbCgKICAgICAgICAgICAgICAgIGdlLCB0ZXh0PSdJbnRyb2R1Y2UgdW5h
:::IFVSTCB5IHB1bHNhIEVzdGltYXIuJywKICAgICAgICAgICAgICAgIGZvbnQ9RlVF
:::TlRFX1VJLCBhbmNob3I9J3cnKQogICAgICAgICAgICBzZWxmLmxibF9lc3RpbWFj
:::aW9uLmdyaWQocm93PTAsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywKICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgcGFkeT02KQogICAg
:::ICAgICAgICBzZWxmLmJ0bl9lc3RpbWFyID0gc2VsZi5fYm90b24oZ2UsICdFc3Rp
:::bWFyIHRhbWFubycsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLl9hY2Npb25fZXN0aW1hcikKICAgICAgICAgICAgc2VsZi5i
:::dG5fZXN0aW1hci5ncmlkKHJvdz0wLCBjb2x1bW49MSwgc3RpY2t5PSdlJywKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhZHg9OCwgaXBhZHk9MykK
:::CiAgICAgICAgICAgICMgLS0tIGJvdG9uZXMgZ3JhbmRlcyAtLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2VsZi5i
:::dG5fZGVzY2FyZ2FyID0gc2VsZi5fYm90b24obWFyY28sICdEZXNjYXJnYXIgeSBj
:::b252ZXJ0aXInLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBzZWxmLl9hY2Npb25fZGVzY2FyZ2FyLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICBmdWVudGU9RlVFTlRFX0JUTl9H
:::LCBhbHRvPTIpCiAgICAgICAgICAgIHNlbGYuYnRuX2Rlc2Nhcmdhci5ncmlkKHJv
:::dz00LCBjb2x1bW49MCwgc3RpY2t5PSdldycsIHBhZHk9KDcsIDQpKQogICAgICAg
:::ICAgICBzZWxmLmJ0bl9jb21wcm9iYXIgPSBzZWxmLl9ib3RvbigKICAgICAgICAg
:::ICAgICAgIG1hcmNvLCAnQ29tcHJvYmFyIGNhbGlkYWQgZGUgbGEgY2FycGV0YScs
:::CiAgICAgICAgICAgICAgICBzZWxmLl9hY2Npb25fY29tcHJvYmFyLCBmdWVudGU9
:::RlVFTlRFX0JUTikKICAgICAgICAgICAgc2VsZi5idG5fY29tcHJvYmFyLmdyaWQo
:::cm93PTUsIGNvbHVtbj0wLCBzdGlja3k9J2V3JywgcGFkeT0zKQoKICAgICAgICAg
:::ICAgIyAtLS0gZXN0YWRvICsgYmFycmEgZGUgcHJvZ3Jlc28gLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRv
:::ID0gdGsuTGFiZWwobWFyY28sIHRleHQ9JycsIGZvbnQ9RlVFTlRFX1VJLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBhbmNob3I9J3cnKQog
:::ICAgICAgICAgICBzZWxmLmxibF9lc3RhZG8uZ3JpZChyb3c9NiwgY29sdW1uPTAs
:::IHN0aWNreT0nZXcnLCBwYWR5PSg0LCAwKSkKICAgICAgICAgICAgc2VsZi5iYXJy
:::YSA9IHR0ay5Qcm9ncmVzc2JhcigKICAgICAgICAgICAgICAgIG1hcmNvLCBtYXhp
:::bXVtPTEwMCwgc3R5bGU9J2d4Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJykKICAg
:::ICAgICAgICAgc2VsZi5iYXJyYS5ncmlkKHJvdz03LCBjb2x1bW49MCwgc3RpY2t5
:::PSdldycsIHBhZHk9KDIsIDQpKQoKICAgICAgICAgICAgIyAtLS0gcmVnaXN0cm8g
:::KGxvZykgLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0KICAgICAgICAgICAgc2VsZi50eHRfbG9nID0gU2Nyb2xsZWRUZXh0KG1hcmNv
:::LCBmb250PUZVRU5URV9MT0csIGhlaWdodD0xMiwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nZmxhdCcsIGJkPTAsIHdyYXA9
:::J3dvcmQnLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::c3RhdGU9J2Rpc2FibGVkJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmdyaWQo
:::cm93PTgsIGNvbHVtbj0wLCBzdGlja3k9J25zZXcnKQogICAgICAgICAgICBtYXJj
:::by5yb3djb25maWd1cmUoOCwgd2VpZ2h0PTEpCiAgICAgICAgICAgIGZvciB0YWcs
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
:::QUpVU1RFUy5nZXQoJ2NhbGlkYWQnKSkKICAgICAgICAgICAgY29va2llcyA9IHN0
:::cihBSlVTVEVTLmdldCgnY29va2llcycsICcnKSBvciAnJykuc3RyaXAoKS5sb3dl
:::cigpCiAgICAgICAgICAgIGlmIGNvb2tpZXMgaW4gTkFWRUdBRE9SRVNfQ09PS0lF
:::UzoKICAgICAgICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuc2V0KCdVc2FyIGNv
:::b2tpZXMgZGUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::KyBjb29raWVzLmNhcGl0YWxpemUoKSkKICAgICAgICAgICAgZWxzZToKICAgICAg
:::ICAgICAgICAgIHNlbGYuY21iX2Nvb2tpZXMuc2V0KCdBdXRvbcOhdGljbyAocmVj
:::b21lbmRhZG8pJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGVscGVycyB3aWRnZXRzCiAgICAgICAg
:::ZGVmIF9ib3RvbihzZWxmLCBwYWRyZSwgdGV4dG8sIGNtZCwgd2lkdGg9Tm9uZSwg
:::ZnVlbnRlPUZVRU5URV9CVE4sCiAgICAgICAgICAgICAgICAgICBhbHRvPTEpOgog
:::ICAgICAgICAgICBiID0gdGsuQnV0dG9uKHBhZHJlLCB0ZXh0PXRleHRvLCBjb21t
:::YW5kPWNtZCwgZm9udD1mdWVudGUsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::cmVsaWVmPSdmbGF0JywgYmQ9MCwgY3Vyc29yPSdoYW5kMicsIGhlaWdodD1hbHRv
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgIGFjdGl2ZWZvcmVncm91bmQ9JyNm
:::ZmZmZmYnLCB0YWtlZm9jdXM9MCkKICAgICAgICAgICAgaWYgd2lkdGg6CiAgICAg
:::ICAgICAgICAgICBiLmNvbmZpZ3VyZSh3aWR0aD13aWR0aCkKICAgICAgICAgICAg
:::Yi5iaW5kKCc8RW50ZXI+JywgbGFtYmRhIGUsIHc9Yjogdy5jb25maWd1cmUoCiAg
:::ICAgICAgICAgICAgICBiZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ2JvdG9u
:::X2FjdCddKSkKICAgICAgICAgICAgYi5iaW5kKCc8TGVhdmU+JywgbGFtYmRhIGUs
:::IHc9Yjogdy5jb25maWd1cmUoCiAgICAgICAgICAgICAgICBiZz1URU1BU1tzZWxm
:::Ll90ZW1hX2FjdHVhbF1bJ2JvdG9uJ10pKQogICAgICAgICAgICBzZWxmLl9idG5z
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
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gdGVtYQogICAgICAgIGRlZiBfYXBs
:::aWNhcl90ZW1hKHNlbGYpOgogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5fdGVt
:::YV9hY3R1YWxdCiAgICAgICAgICAgIHcgPSBzZWxmLl93ZwogICAgICAgICAgICBz
:::ZWxmLmNvbmZpZ3VyZShiZz10Wydmb25kbyddKQogICAgICAgICAgICBmb3Igbm9t
:::YnJlIGluICgnbWFyY28nLCAnZjAnLCAnZ3UnLCAnZ2YnLCAnZmMnLCAnZ2UnKToK
:::ICAgICAgICAgICAgICAgIHdbbm9tYnJlXS5jb25maWd1cmUoYmc9dFsnZm9uZG8n
:::XSkKICAgICAgICAgICAgZm9yIGxmIGluICh3WydndSddLCB3WydnZiddLCB3Wydn
:::ZSddKToKICAgICAgICAgICAgICAgIGxmLmNvbmZpZ3VyZShiZz10Wydmb25kbydd
:::LCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgZm9yIG5vbWJyZSBpbiAoJ2xi
:::bF90ZW1hJywgJ2xibF9mbXQnLCAnbGJsX2NhbCcsICdsYmxfY2FyJyk6CiAgICAg
:::ICAgICAgICAgICB3W25vbWJyZV0uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZn
:::PXRbJ3RleHRvJ10pCiAgICAgICAgICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29u
:::ZmlndXJlKGJnPXRbJ2ZvbmRvJ10sIGZnPXRbJ3RleHRvJ10pCiAgICAgICAgICAg
:::IHNlbGYubGJsX2VzdGFkby5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSwgZmc9dFsn
:::dGV4dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50X3VybC5jb25maWd1cmUoCiAg
:::ICAgICAgICAgICAgICBiZz10WydjYW1wbyddLCBmZz10Wyd0ZXh0byddLCBpbnNl
:::cnRiYWNrZ3JvdW5kPXRbJ3RleHRvJ10sCiAgICAgICAgICAgICAgICBoaWdobGln
:::aHRiYWNrZ3JvdW5kPXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAgICAgICBo
:::aWdobGlnaHRjb2xvcj10WydhY2VudG8nXSwKICAgICAgICAgICAgICAgIGRpc2Fi
:::bGVkYmFja2dyb3VuZD10WydjYW1wbyddLCBkaXNhYmxlZGZvcmVncm91bmQ9dFsn
:::dGV4dG8yJ10pCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuY29uZmlndXJl
:::KAogICAgICAgICAgICAgICAgYmc9dFsnY2FtcG8nXSwgZmc9dFsndGV4dG8nXSwg
:::aW5zZXJ0YmFja2dyb3VuZD10Wyd0ZXh0byddLAogICAgICAgICAgICAgICAgaGln
:::aGxpZ2h0YmFja2dyb3VuZD10WydjYW1wb19ib3JkZSddLAogICAgICAgICAgICAg
:::ICAgaGlnaGxpZ2h0Y29sb3I9dFsnYWNlbnRvJ10pCiAgICAgICAgICAgIHNlbGYu
:::Y2hrX2VtYmViZXIuY29uZmlndXJlKAogICAgICAgICAgICAgICAgYmc9dFsnZm9u
:::ZG8nXSwgZmc9dFsndGV4dG8nXSwgYWN0aXZlYmFja2dyb3VuZD10Wydmb25kbydd
:::LAogICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10Wyd0ZXh0byddLCBz
:::ZWxlY3Rjb2xvcj10WydjYW1wbyddKQogICAgICAgICAgICBmb3IgYiBpbiBzZWxm
:::Ll9idG5zOgogICAgICAgICAgICAgICAgYi5jb25maWd1cmUoYmc9dFsnYm90b24n
:::XSwgZmc9dFsnYm90b25fdHh0J10sCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBhY3RpdmViYWNrZ3JvdW5kPXRbJ2JvdG9uX2FjdCddLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgYWN0aXZlZm9yZWdyb3VuZD10Wydib3Rvbl90eHQnXSkK
:::ICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShiZz10Wydsb2cnXSwg
:::Zmc9dFsnbG9nX3R4dCddLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIGluc2VydGJhY2tncm91bmQ9dFsnbG9nX3R4dCddKQogICAgICAgICAgICBz
:::ZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnaW5mbycsIGZvcmVncm91bmQ9dFsn
:::bG9nX3R4dCddKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cudGFnX2NvbmZpZ3Vy
:::ZSgnZ3JpcycsIGZvcmVncm91bmQ9dFsndGV4dG8yJ10pCiAgICAgICAgICAgIHNl
:::bGYudHh0X2xvZy50YWdfY29uZmlndXJlKCd0aXR1bG8nLCBmb3JlZ3JvdW5kPXRb
:::J3RleHRvJ10sCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IGZvbnQ9KCdDb25zb2xhcycsIDEwLCAnYm9sZCcpKQogICAgICAgICAgICBzZWxm
:::LnR4dF9sb2cudGFnX2NvbmZpZ3VyZSgnb2snLCBmb3JlZ3JvdW5kPXRbJ29rJ10p
:::CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy50YWdfY29uZmlndXJlKCdhdmlzbycs
:::IGZvcmVncm91bmQ9dFsnYXZpc28nXSkKICAgICAgICAgICAgc2VsZi50eHRfbG9n
:::LnRhZ19jb25maWd1cmUoJ2Vycm9yJywgZm9yZWdyb3VuZD10WydlcnJvciddKQog
:::ICAgICAgICAgICBlc3QgPSBzZWxmLl9lc3RpbG8KICAgICAgICAgICAgZXN0LmNv
:::bmZpZ3VyZSgnZ3guVENvbWJvYm94JywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICBmaWVsZGJhY2tncm91bmQ9dFsnY2FtcG8nXSwgYmFja2dyb3VuZD10Wydib3Rv
:::biddLAogICAgICAgICAgICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9dFsndGV4
:::dG8nXSwgYXJyb3djb2xvcj10Wyd0ZXh0byddLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgIGJvcmRlcmNvbG9yPXRbJ2NhbXBvX2JvcmRlJ10sCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgbGlnaHRjb2xvcj10WydjYW1wb19ib3JkZSddLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgIGRhcmtjb2xvcj10WydjYW1wb19ib3JkZSdd
:::LAogICAgICAgICAgICAgICAgICAgICAgICAgIGluc2VydGNvbG9yPXRbJ3RleHRv
:::J10pCiAgICAgICAgICAgIGVzdC5tYXAoJ2d4LlRDb21ib2JveCcsCiAgICAgICAg
:::ICAgICAgICAgICAgZmllbGRiYWNrZ3JvdW5kPVsoJ3JlYWRvbmx5JywgdFsnY2Ft
:::cG8nXSldLAogICAgICAgICAgICAgICAgICAgIGZvcmVncm91bmQ9WygncmVhZG9u
:::bHknLCB0Wyd0ZXh0byddKV0pCiAgICAgICAgICAgIGVzdC5jb25maWd1cmUoJ2d4
:::Lkhvcml6b250YWwuVFByb2dyZXNzYmFyJywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICB0cm91Z2hjb2xvcj10Wyd0cm91Z2gnXSwgYmFja2dyb3VuZD10WydhY2Vu
:::dG8nXSwKICAgICAgICAgICAgICAgICAgICAgICAgICBib3JkZXJjb2xvcj10Wydm
:::b25kbyddLCBsaWdodGNvbG9yPXRbJ2FjZW50byddLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAgIGRhcmtjb2xvcj10WydhY2VudG8nXSkKICAgICAgICAgICAgc2Vs
:::Zi5vcHRpb25fYWRkKCcqVENvbWJvYm94Kkxpc3Rib3guYmFja2dyb3VuZCcsIHRb
:::J2NhbXBvJ10pCiAgICAgICAgICAgIHNlbGYub3B0aW9uX2FkZCgnKlRDb21ib2Jv
:::eCpMaXN0Ym94LmZvcmVncm91bmQnLCB0Wyd0ZXh0byddKQogICAgICAgICAgICBz
:::ZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlzdGJveC5zZWxlY3RCYWNrZ3Jv
:::dW5kJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHRbJ2JvdG9uX2FjdCdd
:::KQogICAgICAgICAgICBzZWxmLm9wdGlvbl9hZGQoJypUQ29tYm9ib3gqTGlzdGJv
:::eC5zZWxlY3RGb3JlZ3JvdW5kJywKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHRbJ2JvdG9uX3R4dCddKQogICAgICAgICAgICBzZWxmLl9yZWZyZXNjYXJfcGxh
:::Y2Vob2xkZXIoKQogICAgICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWFfb3BjaW9u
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
:::KCkpCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuYmluZCgnPEZvY3VzT3V0
:::PicsIHNlbGYuX29uX2NhcnBldGFfZXNjcml0YSkKICAgICAgICAgICAgc2VsZi5w
:::cm90b2NvbCgnV01fREVMRVRFX1dJTkRPVycsIHNlbGYuX2FsX2NlcnJhcikKICAg
:::ICAgICAgICAgc2VsZi5iaW5kKCc8Q29udHJvbC11PicsIGxhbWJkYSBlOiBzZWxm
:::Ll9hY2Npb25fYWN0dWFsaXphcigpKQogICAgICAgICAgICBzZWxmLmJpbmQoJzxD
:::b250cm9sLWw+JywgbGFtYmRhIGU6IHNlbGYuX2xpbXBpYXJfbG9nKCkpCiAgICAg
:::ICAgICAgIHNlbGYuYmluZCgnPENvbnRyb2wtVT4nLCBsYW1iZGEgZTogc2VsZi5f
:::YWNjaW9uX2FjdHVhbGl6YXIoKSkKCiAgICAgICAgZGVmIF9vbl9mb2N1c191cmxf
:::aW4oc2VsZiwgX2U9Tm9uZSk6CiAgICAgICAgICAgIGlmIHNlbGYuX2VuX3BsYWNl
:::aG9sZGVyOgogICAgICAgICAgICAgICAgc2VsZi5lbnRfdXJsLmRlbGV0ZSgwLCAn
:::ZW5kJykKICAgICAgICAgICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gRmFs
:::c2UKICAgICAgICAgICAgICAgIHNlbGYuX3JlZnJlc2Nhcl9wbGFjZWhvbGRlcigp
:::CgogICAgICAgIGRlZiBfb25fZm9jdXNfdXJsX291dChzZWxmLCBfZT1Ob25lKToK
:::ICAgICAgICAgICAgaWYgbm90IHNlbGYuZW50X3VybC5nZXQoKToKICAgICAgICAg
:::ICAgICAgIHNlbGYuX2VuX3BsYWNlaG9sZGVyID0gVHJ1ZQogICAgICAgICAgICAg
:::ICAgc2VsZi5fcG9uZXJfcGxhY2Vob2xkZXIoKQogICAgICAgICAgICAgICAgc2Vs
:::Zi5fcmVmcmVzY2FyX3BsYWNlaG9sZGVyKCkKCiAgICAgICAgZGVmIF9vbl90ZW1h
:::KHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBzZWxmLl90ZW1hX2FjdHVhbCA9
:::IHNlbGYuY21iX3RlbWEuZ2V0KCkKICAgICAgICAgICAgQUpVU1RFU1sndGVtYSdd
:::ID0gc2VsZi5fdGVtYV9hY3R1YWwKICAgICAgICAgICAgZ3VhcmRhcl9hanVzdGVz
:::KCkKICAgICAgICAgICAgc2VsZi5fYXBsaWNhcl90ZW1hKCkKCiAgICAgICAgZGVm
:::IF9vbl9mb3JtYXRvKHNlbGYsIF9lPU5vbmUpOgogICAgICAgICAgICBmbXQgPSBz
:::ZWxmLl9mbXRfYWN0dWFsKCkKICAgICAgICAgICAgc2VsZi5fcmVjYXJnYXJfY2Fs
:::aWRhZGVzKGZtdCkKICAgICAgICAgICAgc2VsZi5fZ3VhcmRhcigpCiAgICAgICAg
:::ICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKAogICAgICAgICAgICAg
:::ICAgdGV4dD0nSW50cm9kdWNlIHVuYSBVUkwgeSBwdWxzYSBFc3RpbWFyLicsCiAg
:::ICAgICAgICAgICAgICBmZz1URU1BU1tzZWxmLl90ZW1hX2FjdHVhbF1bJ3RleHRv
:::J10pCgogICAgICAgIGRlZiBfZm10X2FjdHVhbChzZWxmKToKICAgICAgICAgICAg
:::dGV4dG8gPSBzZWxmLmNtYl9mb3JtYXRvLmdldCgpCiAgICAgICAgICAgIGZvciBj
:::bGF2ZSwgZiBpbiBGT1JNQVRPUy5pdGVtcygpOgogICAgICAgICAgICAgICAgaWYg
:::ZlsndGV4dG8nXSA9PSB0ZXh0bzoKICAgICAgICAgICAgICAgICAgICByZXR1cm4g
:::Y2xhdmUKICAgICAgICAgICAgcmV0dXJuICdBQUMnCgogICAgICAgIGRlZiBfcmVj
:::YXJnYXJfY2FsaWRhZGVzKHNlbGYsIGNsYXZlX2ZtdCwgY2FsaWRhZF9wcmV2aWE9
:::Tm9uZSk6CiAgICAgICAgICAgIGYgPSBGT1JNQVRPU1tjbGF2ZV9mbXRdCiAgICAg
:::ICAgICAgIHNlbGYuY21iX2NhbGlkYWRbJ3ZhbHVlcyddID0gZlsnY2FsaWRhZGVz
:::J10KICAgICAgICAgICAgaWYgY2FsaWRhZF9wcmV2aWEgYW5kIGNhbGlkYWRfcHJl
:::dmlhIGluIGZbJ2NhbGlkYWRlcyddOgogICAgICAgICAgICAgICAgc2VsZi5jbWJf
:::Y2FsaWRhZC5zZXQoY2FsaWRhZF9wcmV2aWEpCiAgICAgICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgICAgICBzZWxmLmNtYl9jYWxpZGFkLnNldChmWydkZWZlY3RvJ10p
:::CiAgICAgICAgICAgIEFKVVNURVNbJ2Zvcm1hdG8nXSA9IGNsYXZlX2ZtdAogICAg
:::ICAgICAgICBBSlVTVEVTWydjYWxpZGFkJ10gPSBzZWxmLmNtYl9jYWxpZGFkLmdl
:::dCgpCgogICAgICAgIGRlZiBfZ3VhcmRhcihzZWxmKToKICAgICAgICAgICAgQUpV
:::U1RFU1snZm9ybWF0byddID0gc2VsZi5fZm10X2FjdHVhbCgpCiAgICAgICAgICAg
:::IEFKVVNURVNbJ2NhbGlkYWQnXSA9IHNlbGYuY21iX2NhbGlkYWQuZ2V0KCkKICAg
:::ICAgICAgICAgQUpVU1RFU1snZW1iZWJlciddID0gYm9vbChzZWxmLnZhcl9lbWJl
:::YmVyLmdldCgpKQogICAgICAgICAgICBBSlVTVEVTWydkZXN0aW5vJ10gPSBzZWxm
:::LmVudF9jYXJwZXRhLmdldCgpLnN0cmlwKCkKICAgICAgICAgICAgdmFsID0gc2Vs
:::Zi5jbWJfY29va2llcy5nZXQoKQogICAgICAgICAgICBBSlVTVEVTWydjb29raWVz
:::J10gPSAoJycgaWYgdmFsLnN0YXJ0c3dpdGgoJ0F1dG9tw6F0aWNvJykgZWxzZQog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgdmFsLnJlcGxhY2UoJ1Vz
:::YXIgY29va2llcyBkZSAnLCAnJykKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgIC5zdHJpcCgpLmxvd2VyKCkpCiAgICAgICAgICAgIGd1YXJkYXJfYWp1
:::c3RlcygpCgogICAgICAgIGRlZiBfb25fY2FycGV0YV9lc2NyaXRhKHNlbGYsIF9l
:::PU5vbmUpOgogICAgICAgICAgICBwID0gUGF0aChvcy5wYXRoLmV4cGFuZHZhcnMo
:::CiAgICAgICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmdldCgpLnN0cmlwKCku
:::c3RyaXAoJyInKSkpCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIHAu
:::bWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9vaz1UcnVlKQogICAgICAgICAgICAg
:::ICAgQUpVU1RFU1snZGVzdGlubyddID0gc3RyKHApCiAgICAgICAgICAgICAgICBn
:::dWFyZGFyX2FqdXN0ZXMoKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvciBhcyBl
:::OgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKGYnTm8gc2UgcHVkbyB1c2FyIGVz
:::YSBjYXJwZXRhOiB7ZX0nLCAnZXJyb3InKQoKICAgICAgICBkZWYgX2NhbWJpYXJf
:::Y2FycGV0YShzZWxmKToKICAgICAgICAgICAgYWN0dWFsID0gc2VsZi5lbnRfY2Fy
:::cGV0YS5nZXQoKS5zdHJpcCgpIG9yIEFKVVNURVNbJ2Rlc3Rpbm8nXQogICAgICAg
:::ICAgICBudWV2YSA9IGZpbGVkaWFsb2cuYXNrZGlyZWN0b3J5KAogICAgICAgICAg
:::ICAgICAgdGl0bGU9J0VsaWdlIGxhIGNhcnBldGEgZG9uZGUgZ3VhcmRhciBsYXMg
:::ZGVzY2FyZ2FzJywKICAgICAgICAgICAgICAgIGluaXRpYWxkaXI9YWN0dWFsIGlm
:::IG9zLnBhdGguaXNkaXIoYWN0dWFsKSBlbHNlIHN0cihQYXRoLmhvbWUoKSkpCiAg
:::ICAgICAgICAgIGlmIG5vdCBudWV2YToKICAgICAgICAgICAgICAgIHJldHVybgog
:::ICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBQYXRoKG51ZXZhKS5ta2Rp
:::cihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAgICAgICAgIGV4Y2Vw
:::dCBPU0Vycm9yIGFzIGU6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3dl
:::cnJvcignQ2FycGV0YSBubyB2w6FsaWRhJywgc3RyKGUpKQogICAgICAgICAgICAg
:::ICAgcmV0dXJuCiAgICAgICAgICAgIHNlbGYuZW50X2NhcnBldGEuZGVsZXRlKDAs
:::ICdlbmQnKQogICAgICAgICAgICBzZWxmLmVudF9jYXJwZXRhLmluc2VydCgwLCBu
:::dWV2YSkKICAgICAgICAgICAgQUpVU1RFU1snZGVzdGlubyddID0gbnVldmEKICAg
:::ICAgICAgICAgZ3VhcmRhcl9hanVzdGVzKCkKICAgICAgICAgICAgc2VsZi5fbG9n
:::KCdDYXJwZXRhIGRlIGd1YXJkYWRvOiAnICsgbnVldmEsICdncmlzJykKCiAgICAg
:::ICAgZGVmIF9hYnJpcl9kZXN0aW5vKHNlbGYpOgogICAgICAgICAgICBwID0gUGF0
:::aChvcy5wYXRoLmV4cGFuZHZhcnMoCiAgICAgICAgICAgICAgICBzZWxmLmVudF9j
:::YXJwZXRhLmdldCgpLnN0cmlwKCkuc3RyaXAoJyInKSkpCiAgICAgICAgICAgIHRy
:::eToKICAgICAgICAgICAgICAgIHAubWtkaXIocGFyZW50cz1UcnVlLCBleGlzdF9v
:::az1UcnVlKQogICAgICAgICAgICBleGNlcHQgT1NFcnJvcjoKICAgICAgICAgICAg
:::ICAgIHBhc3MKICAgICAgICAgICAgYWJyaXJfY2FycGV0YShwKQoKICAgICAgICAj
:::IC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBvcGNpb25lcyAo
:::djIuMjUsIGFtYm9zIFNPKQogICAgICAgIGRlZiBfYWJyaXJfb3BjaW9uZXMoc2Vs
:::Zik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNlbGYsICdfd2luX29wJywgTm9u
:::ZSkKICAgICAgICAgICAgaWYgdyBpcyBub3QgTm9uZSBhbmQgdy53aW5mb19leGlz
:::dHMoKToKICAgICAgICAgICAgICAgIHcuZGVpY29uaWZ5KCkKICAgICAgICAgICAg
:::ICAgIHcubGlmdCgpCiAgICAgICAgICAgICAgICB3LmZvY3VzX2ZvcmNlKCkKICAg
:::ICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICB0ID0gVEVNQVNbc2VsZi5f
:::dGVtYV9hY3R1YWxdCiAgICAgICAgICAgIHcgPSB0ay5Ub3BsZXZlbChzZWxmKQog
:::ICAgICAgICAgICBzZWxmLl93aW5fb3AgPSB3CiAgICAgICAgICAgIHNlbGYuX29w
:::X3dnID0geydsYWJlbHNfdCc6IFtdLCAnbGFiZWxzXzInOiBbXX0KICAgICAgICAg
:::ICAgdy50aXRsZSgnT3BjaW9uZXMgZGUgTXVzaWtBTEFOJykKICAgICAgICAgICAg
:::dy5jb25maWd1cmUoYmc9dFsnZm9uZG8nXSkKICAgICAgICAgICAgdy5yZXNpemFi
:::bGUoRmFsc2UsIEZhbHNlKQogICAgICAgICAgICB3LnRyYW5zaWVudChzZWxmKQog
:::ICAgICAgICAgICBtYXJjbyA9IHRrLkZyYW1lKHcsIGJnPXRbJ2ZvbmRvJ10pCiAg
:::ICAgICAgICAgIG1hcmNvLnBhY2soZmlsbD0nYm90aCcsIGV4cGFuZD1UcnVlLCBw
:::YWR4PTE0LCBwYWR5PTEyKQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbWFyY28n
:::XSA9IG1hcmNvCgogICAgICAgICAgICBsID0gdGsuTGFiZWwobWFyY28sIHRleHQ9
:::J09wY2lvbmVzJywgZm9udD1GVUVOVEVfQlROX0csCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICBhbmNob3I9J3cnKQogICAgICAgICAgICBsLnBhY2soYW5jaG9yPSd3
:::JykKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc190J10uYXBwZW5kKGwp
:::CiAgICAgICAgICAgIGwgPSB0ay5MYWJlbChtYXJjbywgYW5jaG9yPSd3JywganVz
:::dGlmeT0nbGVmdCcsIHdyYXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgdGV4dD1mJ011c2lrQUxBTiB2e0FQUF9WfSAgIMK3ICAgcHJvZ3JhbWEg
:::ZW46ICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgZid7QVBQX0RJUn0n
:::KQogICAgICAgICAgICBsLnBhY2soYW5jaG9yPSd3JywgcGFkeT0oMiwgMTApKQog
:::ICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQobCkKCiAg
:::ICAgICAgICAgICMgLS0tIGdydXBvOiBEZXNjYXJnYXMgLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICAgICAgICAgICAgZ2QgPSB0ay5MYWJl
:::bEZyYW1lKG1hcmNvLCB0ZXh0PSdEZXNjYXJnYXMnLCBmb250PUZVRU5URV9VSSwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29saWQnLCBi
:::ZD0xKQogICAgICAgICAgICBnZC5wYWNrKGZpbGw9J3gnLCBwYWR5PTUpCiAgICAg
:::ICAgICAgIHNlbGYuX29wX3dnWydnZCddID0gZ2QKICAgICAgICAgICAgc2VsZi5f
:::b3BfbGJsX2NhcnBldGEgPSB0ay5MYWJlbChnZCwgYW5jaG9yPSd3JywganVzdGlm
:::eT0nbGVmdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgd3JhcGxlbmd0aD01MjApCiAgICAgICAgICAgIHNlbGYuX29wX2xibF9j
:::YXJwZXRhLmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTMsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSdldycsIHBh
:::ZHg9OCwgcGFkeT0oOCwgMikpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydsYWJl
:::bHNfdCddLmFwcGVuZChzZWxmLl9vcF9sYmxfY2FycGV0YSkKICAgICAgICAgICAg
:::Zm9wID0gdGsuRnJhbWUoZ2QsIGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIGZv
:::cC5ncmlkKHJvdz0xLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0zLCBzdGlja3k9J2V3
:::JywgcGFkeD04LAogICAgICAgICAgICAgICAgICAgICBwYWR5PSgyLCA0KSkKICAg
:::ICAgICAgICAgc2VsZi5fb3Bfd2dbJ2ZvcCddID0gZm9wCiAgICAgICAgICAgIHNl
:::bGYuX2JvdG9uKGZvcCwgJ0FicmlyIGNhcnBldGEgZGUgbcO6c2ljYScsCiAgICAg
:::ICAgICAgICAgICAgICAgICAgIHNlbGYuX29wX2FicmlyX2NhcnBldGEpLmdyaWQo
:::cm93PTAsIGNvbHVtbj0wLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHN0aWNreT0ndycsIGlwYWR5PTMpCiAgICAg
:::ICAgICAgIHNlbGYuX2JvdG9uKGZvcCwgJ0NhbWJpYXIgY2FycGV0YSBkZSBkZXNj
:::YXJnYXMuLi4nLAogICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcF9jYW1i
:::aWFyX2NhcnBldGEpLmdyaWQocm93PTAsIGNvbHVtbj0xLAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5
:::PSd3JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHBhZHg9KDgsIDApLCBpcGFkeT0zKQogICAgICAgICAgICBz
:::ZWxmLl9ib3Rvbihmb3AsICdSZXN0YWJsZWNlciBjYXJwZXRhIHBvciBkZWZlY3Rv
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5fb3BfcmVzZXRfY2FycGV0
:::YSkuZ3JpZChyb3c9MSwgY29sdW1uPTAsCiAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgY29sdW1uc3Bhbj0yLAogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::IHN0aWNreT0ndycsIGlwYWR5PTMsCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgcGFkeT0oOCwgMCkpCiAgICAgICAg
:::ICAgIGwgPSB0ay5MYWJlbChnZCwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcs
:::IHdyYXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD0n
:::TGEgbcO6c2ljYSBzZSBndWFyZGEgZGlyZWN0YW1lbnRlIGVuIGVzYSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdjYXJwZXRhLCBzaW4gc3ViY2FycGV0
:::YXMuJykKICAgICAgICAgICAgbC5ncmlkKHJvdz0yLCBjb2x1bW49MCwgY29sdW1u
:::c3Bhbj0zLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICBw
:::YWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10u
:::YXBwZW5kKGwpCgogICAgICAgICAgICAjIC0tLSBncnVwbzogUHJvZ3JhbWEgLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAg
:::IGdwID0gdGsuTGFiZWxGcmFtZShtYXJjbywgdGV4dD0nUHJvZ3JhbWEnLCBmb250
:::PUZVRU5URV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGll
:::Zj0nc29saWQnLCBiZD0xKQogICAgICAgICAgICBncC5wYWNrKGZpbGw9J3gnLCBw
:::YWR5PTUpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydncCddID0gZ3AKICAgICAg
:::ICAgICAgc2VsZi5fb3BfbGJsX2luc3QgPSB0ay5MYWJlbChncCwgYW5jaG9yPSd3
:::JywganVzdGlmeT0nbGVmdCcsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgd3JhcGxlbmd0aD01MjApCiAgICAgICAgICAgIHNlbGYuX29w
:::X2xibF9pbnN0LmdyaWQocm93PTAsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RpY2t5PSdldycsIHBh
:::ZHg9OCwgcGFkeT0oOCwgMikpCiAgICAgICAgICAgIHNlbGYuX29wX3dnWydsYWJl
:::bHNfMiddLmFwcGVuZChzZWxmLl9vcF9sYmxfaW5zdCkKICAgICAgICAgICAgZnBy
:::ID0gdGsuRnJhbWUoZ3AsIGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgIGZwci5n
:::cmlkKHJvdz0xLCBjb2x1bW49MCwgY29sdW1uc3Bhbj0yLCBzdGlja3k9J3cnLCBw
:::YWR4PTgsCiAgICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDQpKQogICAgICAg
:::ICAgICBzZWxmLl9vcF93Z1snZnByJ10gPSBmcHIKICAgICAgICAgICAgc2VsZi5f
:::Ym90b24oZnByLCAnQWN0dWFsaXphciAvIHJlcGFyYXIgcHJvZ3JhbWEuLi4nLAog
:::ICAgICAgICAgICAgICAgICAgICAgICBzZWxmLl9vcGNpb25lc19yZWluc3RhbGFy
:::KS5ncmlkKHJvdz0wLCBjb2x1bW49MCwKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBzdGlja3k9J3cnLCBpcGFk
:::eT0zKQogICAgICAgICAgICBsID0gdGsuTGFiZWwoZ3AsIGFuY2hvcj0ndycsIGp1
:::c3RpZnk9J2xlZnQnLCB3cmFwbGVuZ3RoPTUyMCwKICAgICAgICAgICAgICAgICAg
:::ICAgICAgIHRleHQ9J0FicmUgZWwgaW5zdGFsYWRvciBlbiB1bmEgdmVudGFuYSBu
:::dWV2YTogJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnYnVzY2EgdmVy
:::c2lvbmVzIG51ZXZhcywgaW5zdGFsYSBsbyBxdWUgJwogICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAnZmFsdGUgKHl0LWRscCwgRkZtcGVnLi4uKSB5IHJlcGFy
:::YSBsb3MgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnaWNvbm9zIHkg
:::ZWwgY29tYW5kby4gRXN0YSB2ZW50YW5hIHNlICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgJ2NpZXJyYSB5IGVsIHByb2dyYW1hIHNlIGFicmUgZGUgbnVl
:::dm8gJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAnc29sby4nKQogICAg
:::ICAgICAgICBsLmdyaWQocm93PTIsIGNvbHVtbj0wLCBjb2x1bW5zcGFuPTIsIHN0
:::aWNreT0ndycsIHBhZHg9OCwKICAgICAgICAgICAgICAgICAgIHBhZHk9KDIsIDgp
:::KQogICAgICAgICAgICBzZWxmLl9vcF93Z1snbGFiZWxzXzInXS5hcHBlbmQobCkK
:::CiAgICAgICAgICAgICMgLS0tIGdydXBvOiBEZXNpbnN0YWxhciAoU0lFTVBSRSBl
:::bCDDumx0aW1vKSAtLS0tLS0tLS0tLS0tLS0tCiAgICAgICAgICAgIGd6ID0gdGsu
:::TGFiZWxGcmFtZShtYXJjbywgdGV4dD0nRGVzaW5zdGFsYXInLCBmb250PUZVRU5U
:::RV9VSSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIHJlbGllZj0nc29s
:::aWQnLCBiZD0xKQogICAgICAgICAgICBnei5wYWNrKGZpbGw9J3gnLCBwYWR5PSg1
:::LCAwKSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2d6J10gPSBnegogICAgICAg
:::ICAgICBiZGVzID0gdGsuQnV0dG9uKGd6LCB0ZXh0PSdEZXNpbnN0YWxhciBNdXNp
:::a0FMQU4uLi4nLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNvbW1hbmQ9
:::c2VsZi5fb3BjaW9uZXNfZGVzaW5zdGFsYXIsCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgZm9udD1GVUVOVEVfQlROLCByZWxpZWY9J2ZsYXQnLCBiZD0wLAog
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgIGN1cnNvcj0naGFuZDInLCBiZz0n
:::I2EwMzAzMCcsIGZnPScjZmZmZmZmJywKICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICBhY3RpdmViYWNrZ3JvdW5kPScjYzA0MzQzJywKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBhY3RpdmVmb3JlZ3JvdW5kPScjZmZmZmZmJywgdGFrZWZv
:::Y3VzPTApCiAgICAgICAgICAgIGJkZXMuZ3JpZChyb3c9MCwgY29sdW1uPTAsIHN0
:::aWNreT0ndycsIHBhZHg9OCwgcGFkeT0oOCwgMiksCiAgICAgICAgICAgICAgICAg
:::ICAgICBpcGFkeT0zLCBpcGFkeD04KQogICAgICAgICAgICBiZGVzLmJpbmQoJzxF
:::bnRlcj4nLCBsYW1iZGEgZSwgYj1iZGVzOiBiLmNvbmZpZ3VyZShiZz0nI2MwNDM0
:::MycpKQogICAgICAgICAgICBiZGVzLmJpbmQoJzxMZWF2ZT4nLCBsYW1iZGEgZSwg
:::Yj1iZGVzOiBiLmNvbmZpZ3VyZShiZz0nI2EwMzAzMCcpKQogICAgICAgICAgICBp
:::ZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICB0eHRfYiA9ICgnQm9y
:::cmEgZWwgcHJvZ3JhbWEgeSBzdXMgZGF0b3MgKGluY2x1aWRvcyBzdSAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAnUHl0aG9uIHkgc3UgRkZtcGVnIHBvcnTDoXRp
:::bGVzKSB5IGVsIGluc3RhbGFkb3IgJwogICAgICAgICAgICAgICAgICAgICAgICAg
:::Jy5iYXQuIFR1IG3DunNpY2EgZGVzY2FyZ2FkYSBOTyBzZSB0b2NhLicpCiAgICAg
:::ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICB0eHRfYiA9ICgnQm9ycmEgZWwg
:::cHJvZ3JhbWEsIGVsIGluc3RhbGFkb3IsIGVsIGljb25vIGRlbCAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAnZXNjcml0b3JpbywgbGEgZW50cmFkYSBkZWwgbWVu
:::w7osIGVsIGNvbWFuZG8gJwogICAgICAgICAgICAgICAgICAgICAgICAgJ8KrbXVz
:::aWthbGFuwrsgeSBsb3MgYWp1c3Rlcy4gVHUgbcO6c2ljYSBkZXNjYXJnYWRhICcK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICdOTyBzZSB0b2NhLicpCiAgICAgICAg
:::ICAgIGwgPSB0ay5MYWJlbChneiwgYW5jaG9yPSd3JywganVzdGlmeT0nbGVmdCcs
:::IHdyYXBsZW5ndGg9NTIwLAogICAgICAgICAgICAgICAgICAgICAgICAgdGV4dD10
:::eHRfYikKICAgICAgICAgICAgbC5ncmlkKHJvdz0xLCBjb2x1bW49MCwgY29sdW1u
:::c3Bhbj0yLCBzdGlja3k9J3cnLCBwYWR4PTgsCiAgICAgICAgICAgICAgICAgICBw
:::YWR5PSgyLCA4KSkKICAgICAgICAgICAgc2VsZi5fb3Bfd2dbJ2xhYmVsc18yJ10u
:::YXBwZW5kKGwpCgogICAgICAgICAgICBzZWxmLl9vcF9yZWZyZXNjYXIoKQogICAg
:::ICAgICAgICBzZWxmLl9hcGxpY2FyX3RlbWFfb3BjaW9uZXMoKQoKICAgICAgICBk
:::ZWYgX29wX3JlZnJlc2NhcihzZWxmKToKICAgICAgICAgICAgdyA9IGdldGF0dHIo
:::c2VsZiwgJ193aW5fb3AnLCBOb25lKQogICAgICAgICAgICBpZiB3IGlzIE5vbmUg
:::b3Igbm90IHcud2luZm9fZXhpc3RzKCk6CiAgICAgICAgICAgICAgICByZXR1cm4K
:::ICAgICAgICAgICAgc2VsZi5fb3BfbGJsX2NhcnBldGEuY29uZmlndXJlKAogICAg
:::ICAgICAgICAgICAgdGV4dD0nQ2FycGV0YSBkZSBkZXNjYXJnYXMgYWN0dWFsOlxu
:::JwogICAgICAgICAgICAgICAgICAgICArIHN0cihBSlVTVEVTLmdldCgnZGVzdGlu
:::bycsICcnKSkpCiAgICAgICAgICAgIGluc3QgPSBzZWxmLl9ydXRhX2luc3RhbGFk
:::b3IoKQogICAgICAgICAgICBzZWxmLl9vcF9sYmxfaW5zdC5jb25maWd1cmUoCiAg
:::ICAgICAgICAgICAgICB0ZXh0PSdJbnN0YWxhZG9yOiAnICsgKGluc3QgaWYgaW5z
:::dCBlbHNlICdubyBlbmNvbnRyYWRvJykpCgogICAgICAgIGRlZiBfb3BfYWJyaXJf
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
:::ICAgICAgc2VsZi5fb3BfcmVmcmVzY2FyKCkKCiAgICAgICAgZGVmIF9hcGxpY2Fy
:::X3RlbWFfb3BjaW9uZXMoc2VsZik6CiAgICAgICAgICAgIHcgPSBnZXRhdHRyKHNl
:::bGYsICdfd2luX29wJywgTm9uZSkKICAgICAgICAgICAgaWYgdyBpcyBOb25lIG9y
:::IG5vdCB3LndpbmZvX2V4aXN0cygpOgogICAgICAgICAgICAgICAgcmV0dXJuCiAg
:::ICAgICAgICAgIHQgPSBURU1BU1tzZWxmLl90ZW1hX2FjdHVhbF0KICAgICAgICAg
:::ICAgd2cgPSBnZXRhdHRyKHNlbGYsICdfb3Bfd2cnLCB7fSkKICAgICAgICAgICAg
:::Zm9yIGsgaW4gKCdtYXJjbycsICdnZCcsICdncCcsICdneicsICdmb3AnLCAnZnBy
:::Jyk6CiAgICAgICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgd2db
:::a10uY29uZmlndXJlKGJnPXRbJ2ZvbmRvJ10pCiAgICAgICAgICAgICAgICBleGNl
:::cHQgRXhjZXB0aW9uOgogICAgICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAg
:::ICAgZm9yIGsgaW4gKCdnZCcsICdncCcsICdneicpOgogICAgICAgICAgICAgICAg
:::dHJ5OgogICAgICAgICAgICAgICAgICAgIHdnW2tdLmNvbmZpZ3VyZShiZz10Wydm
:::b25kbyddLCBmZz10Wyd0ZXh0bzInXSkKICAgICAgICAgICAgICAgIGV4Y2VwdCBF
:::eGNlcHRpb246CiAgICAgICAgICAgICAgICAgICAgcGFzcwogICAgICAgICAgICBm
:::b3IgbGJsIGluIHdnLmdldCgnbGFiZWxzX3QnLCAoKSk6CiAgICAgICAgICAgICAg
:::ICB0cnk6CiAgICAgICAgICAgICAgICAgICAgbGJsLmNvbmZpZ3VyZShiZz10Wydm
:::b25kbyddLCBmZz10Wyd0ZXh0byddKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGZv
:::ciBsYmwgaW4gd2cuZ2V0KCdsYWJlbHNfMicsICgpKToKICAgICAgICAgICAgICAg
:::IHRyeToKICAgICAgICAgICAgICAgICAgICBsYmwuY29uZmlndXJlKGJnPXRbJ2Zv
:::bmRvJ10sIGZnPXRbJ3RleHRvMiddKQogICAgICAgICAgICAgICAgZXhjZXB0IEV4
:::Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICBwYXNzCgogICAgICAgIGRlZiBf
:::cnV0YV9pbnN0YWxhZG9yKHNlbGYpOgogICAgICAgICAgICBwID0gc3RyKEFKVVNU
:::RVMuZ2V0KCdpbnN0YWxhZG9yJykgb3IgJycpLnN0cmlwKCkKICAgICAgICAgICAg
:::aWYgcCBhbmQgUGF0aChwKS5pc19maWxlKCk6CiAgICAgICAgICAgICAgICByZXR1
:::cm4gcAogICAgICAgICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAg
:::ICAgICBmb3IgZCBpbiAoUGF0aC5ob21lKCkgLyAnRG93bmxvYWRzJywKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBQYXRoLmhvbWUoKSAvICdEZXNjYXJnYXMnLCBQ
:::YXRoLmhvbWUoKSk6CiAgICAgICAgICAgICAgICAgICAgYyA9IGQgLyAnRGVzY2Fy
:::Z2Fkb3JNdXNpY2EuYmF0JwogICAgICAgICAgICAgICAgICAgIGlmIGMuaXNfZmls
:::ZSgpOgogICAgICAgICAgICAgICAgICAgICAgICByZXR1cm4gc3RyKGMpCiAgICAg
:::ICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICBjID0gUGF0aC5ob21lKCkgLyAn
:::TXVzaWtBTEFOLnNoJwogICAgICAgICAgICAgICAgaWYgYy5pc19maWxlKCk6CiAg
:::ICAgICAgICAgICAgICAgICAgcmV0dXJuIHN0cihjKQogICAgICAgICAgICByZXR1
:::cm4gTm9uZQoKICAgICAgICBkZWYgX2J1c2Nhcl90ZXJtaW5hbChzZWxmKToKICAg
:::ICAgICAgICAgZm9yIHQgaW4gKCdxdGVybWluYWwnLCAna29uc29sZScsICdnbm9t
:::ZS10ZXJtaW5hbCcsCiAgICAgICAgICAgICAgICAgICAgICAneGZjZTQtdGVybWlu
:::YWwnLCAnbWF0ZS10ZXJtaW5hbCcsICdseHRlcm1pbmFsJywKICAgICAgICAgICAg
:::ICAgICAgICAgICd0ZXJtaW5hdG9yJywgJ2FsYWNyaXR0eScsICdraXR0eScsICd0
:::aWxpeCcsICd4dGVybScsCiAgICAgICAgICAgICAgICAgICAgICAneC10ZXJtaW5h
:::bC1lbXVsYXRvcicpOgogICAgICAgICAgICAgICAgcCA9IHNodXRpbC53aGljaCh0
:::KQogICAgICAgICAgICAgICAgaWYgcDoKICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4gcAogICAgICAgICAgICByZXR1cm4gTm9uZQoKICAgICAgICBkZWYgX29wY2lv
:::bmVzX3JlaW5zdGFsYXIoc2VsZik6CiAgICAgICAgICAgIGluc3QgPSBzZWxmLl9y
:::dXRhX2luc3RhbGFkb3IoKQogICAgICAgICAgICBpZiBub3QgaW5zdDoKICAgICAg
:::ICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKAogICAgICAgICAgICAgICAg
:::ICAgICdBY3R1YWxpemFyIC8gcmVwYXJhcicsCiAgICAgICAgICAgICAgICAgICAg
:::J05vIGVuY3VlbnRybyBlbCBpbnN0YWxhZG9yIGRlIE11c2lrQUxBTi5cblxuJwog
:::ICAgICAgICAgICAgICAgICAgICsgKCdWdWVsdmUgYSBkZXNjYXJnYXIgZWwgYXJj
:::aGl2byAnCiAgICAgICAgICAgICAgICAgICAgICAgJ0Rlc2NhcmdhZG9yTXVzaWNh
:::LmJhdC4nCiAgICAgICAgICAgICAgICAgICAgICAgaWYgb3MubmFtZSA9PSAnbnQn
:::IGVsc2UKICAgICAgICAgICAgICAgICAgICAgICAnVnVlbHZlIGEgaW5zdGFsYXJs
:::byBjb24gZWwgY29tYW5kbyBkZSB1biBzb2xvICcKICAgICAgICAgICAgICAgICAg
:::ICAgICAncGFzbyBkZSBsYSBww6FnaW5hIGRlbCBwcm95ZWN0by4nKSkKICAgICAg
:::ICAgICAgICAgIHJldHVybgogICAgICAgICAgICByID0gbWVzc2FnZWJveC5hc2t5
:::ZXNubygKICAgICAgICAgICAgICAgICdBY3R1YWxpemFyIC8gcmVwYXJhcicsCiAg
:::ICAgICAgICAgICAgICAnU2UgYWJyaXLDoSBlbCBpbnN0YWxhZG9yIGVuIHVuYSB2
:::ZW50YW5hIG51ZXZhOlxuJwogICAgICAgICAgICAgICAgKyBpbnN0ICsgJ1xuXG4n
:::CiAgICAgICAgICAgICAgICAnQ29tcHJ1ZWJhIHNpIGhheSB2ZXJzacOzbiBudWV2
:::YSwgaW5zdGFsYSBsbyBxdWUgZmFsdGUgeSAnCiAgICAgICAgICAgICAgICAncmVw
:::YXJhIGVsIHByb2dyYW1hLiBBbCB0ZXJtaW5hciwgTXVzaWtBTEFOIHNlIGFicmUg
:::ZGUgJwogICAgICAgICAgICAgICAgJ251ZXZvIHkgZXN0YSB2ZW50YW5hIHNlIGNp
:::ZXJyYS5cblxuwr9Db250aW51YXI/JykKICAgICAgICAgICAgaWYgbm90IHI6CiAg
:::ICAgICAgICAgICAgICByZXR1cm4KICAgICAgICAgICAgdHJ5OgogICAgICAgICAg
:::ICAgICAgaWYgb3MubmFtZSA9PSAnbnQnOgogICAgICAgICAgICAgICAgICAgIHN1
:::YnByb2Nlc3MuUG9wZW4oWydjbWQnLCAnL2MnLCAnc3RhcnQnLCAnJywgaW5zdF0s
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjbG9zZV9mZHM9
:::VHJ1ZSkKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAgICAgICAg
:::dGVybSA9IHNlbGYuX2J1c2Nhcl90ZXJtaW5hbCgpCiAgICAgICAgICAgICAgICAg
:::ICAgaWYgbm90IHRlcm06CiAgICAgICAgICAgICAgICAgICAgICAgIG1lc3NhZ2Vi
:::b3guc2hvd2Vycm9yKAogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ0FjdHVh
:::bGl6YXIgLyByZXBhcmFyJywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICdO
:::byBzZSBlbmNvbnRyw7MgbmluZ3VuYSB0ZXJtaW5hbC4gw4FicmVsbyAnCiAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAnZGVzZGUgdHUgdGVybWluYWw6XG4gIGJh
:::c2ggIicgKyBpbnN0ICsgJyInKQogICAgICAgICAgICAgICAgICAgICAgICByZXR1
:::cm4KICAgICAgICAgICAgICAgICAgICBvcmRlbiA9ICgnYmFzaCAiJDAiOyByYz0k
:::PzsgaWYgWyAkcmMgLW5lIDAgXTsgdGhlbiAnCiAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgJ2VjaG87IHJlYWQgLXIgLXAgIltNdXNpa0FMQU5dIFB1bHNhIEVu
:::dGVyICcKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAncGFyYSBjZXJyYXIg
:::ZXN0YSB2ZW50YW5hLi4uIiBfOyBmaTsgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICdleGl0ICRyYycpCiAgICAgICAgICAgICAgICAgICAgaWYgUGF0aCh0
:::ZXJtKS5uYW1lID09ICdnbm9tZS10ZXJtaW5hbCc6CiAgICAgICAgICAgICAgICAg
:::ICAgICAgIHN1YnByb2Nlc3MuUG9wZW4oW3Rlcm0sICctLScsICdiYXNoJywgJy1j
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgb3Jk
:::ZW4sIGluc3RdLAogICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgIHN0YXJ0X25ld19zZXNzaW9uPVRydWUpCiAgICAgICAgICAgICAgICAgICAg
:::ZWxzZToKICAgICAgICAgICAgICAgICAgICAgICAgc3VicHJvY2Vzcy5Qb3Blbihb
:::dGVybSwgJy1lJywgJ2Jhc2gnLCAnLWMnLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICBvcmRlbiwgaW5zdF0sCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgc3RhcnRfbmV3X3Nlc3Npb249VHJ1
:::ZSkKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAg
:::ICAgICAgbWVzc2FnZWJveC5zaG93ZXJyb3IoJ0FjdHVhbGl6YXIgLyByZXBhcmFy
:::JywKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICdObyBzZSBw
:::dWRvIGFicmlyIGVsIGluc3RhbGFkb3I6ICcKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICsgc3RyKGUpKQogICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgpCiAgICAgICAgICAgIG9zLl9leGl0
:::KDApCgogICAgICAgIGRlZiBfb3BjaW9uZXNfZGVzaW5zdGFsYXIoc2VsZik6CiAg
:::ICAgICAgICAgIGlmIG9zLm5hbWUgPT0gJ250JzoKICAgICAgICAgICAgICAgIGJh
:::c2UgPSBvcy5lbnZpcm9uLmdldCgnQVBQREFUQScpIG9yIHN0cigKICAgICAgICAg
:::ICAgICAgICAgICBQYXRoLmhvbWUoKSAvICdBcHBEYXRhJyAvICdSb2FtaW5nJykK
:::ICAgICAgICAgICAgICAgIGRldGFsbGUgPSAoJyDCtyBFbCBwcm9ncmFtYSB5IHN1
:::cyBkYXRvczogJwogICAgICAgICAgICAgICAgICAgICAgICAgICArIHN0cihQYXRo
:::KGJhc2UpIC8gJ011c2lrQUxBTicpCiAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICsgJyAoaW5jbHV5ZSBzdSBQeXRob24geSBzdSBGRm1wZWcgcG9ydMOhdGlsZXMp
:::JykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGRldGFsbGUgPSAo
:::JyDCtyBFbCBwcm9ncmFtYTogJyArIHN0cihBUFBfRElSKSArCiAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICdcbiDCtyBFbCBpbnN0YWxhZG9yOiAnCiAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICsgc3RyKHNlbGYuX3J1dGFfaW5zdGFsYWRvcigp
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIG9yIFBhdGguaG9tZSgp
:::IC8gJ011c2lrQUxBTi5zaCcpICsKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J1xuIMK3IEVsIGljb25vIGRlbCBlc2NyaXRvcmlvIHkgbGEgZW50cmFkYSBkZWwg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAgICAnbWVuw7ogZGUgYXBsaWNhY2lv
:::bmVzJwogICAgICAgICAgICAgICAgICAgICAgICAgICAnXG4gwrcgRWwgY29tYW5k
:::byDCq211c2lrYWxhbsK7IChmaXNoIHkgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAnfi8ubG9jYWwvYmluKScKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::J1xuIMK3IExvcyBhanVzdGVzIGd1YXJkYWRvcycpCiAgICAgICAgICAgIHIgPSBt
:::ZXNzYWdlYm94LmFza3llc25vKAogICAgICAgICAgICAgICAgJ0Rlc2luc3RhbGFy
:::IE11c2lrQUxBTicsCiAgICAgICAgICAgICAgICAnwr9TZWd1cm8gcXVlIHF1aWVy
:::ZXMgREVTSU5TVEFMQVIgTXVzaWtBTEFOP1xuXG4nCiAgICAgICAgICAgICAgICAn
:::U2UgZWxpbWluYXLDoTpcbicgKyBkZXRhbGxlICsgJ1xuXG4nCiAgICAgICAgICAg
:::ICAgICAnVHUgbcO6c2ljYSBkZXNjYXJnYWRhIE5PIHNlIHRvY2EuIEVzdGEgdmVu
:::dGFuYSBzZSBjZXJyYXLDoSAnCiAgICAgICAgICAgICAgICAnYWwgdGVybWluYXI7
:::IHBhcmEgdm9sdmVyIGEgdXNhciBlbCBwcm9ncmFtYSwgaW5zdMOhbGFsbyAnCiAg
:::ICAgICAgICAgICAgICAnZGUgbnVldm8gY29tbyBsYSBwcmltZXJhIHZlei5cblxu
:::wr9Db250aW51YXI/JykKICAgICAgICAgICAgaWYgbm90IHI6CiAgICAgICAgICAg
:::ICAgICByZXR1cm4KICAgICAgICAgICAgZmFsbG9zID0gX2Rlc2luc3RhbGFyX3By
:::b2dyYW1hKCkKICAgICAgICAgICAgaWYgZmFsbG9zIGFuZCBvcy5uYW1lICE9ICdu
:::dCc6CiAgICAgICAgICAgICAgICBtZXNzYWdlYm94LnNob3d3YXJuaW5nKAogICAg
:::ICAgICAgICAgICAgICAgICdEZXNpbnN0YWxhZG8gKGNvbiBhdmlzb3MpJywKICAg
:::ICAgICAgICAgICAgICAgICAnTXVzaWtBTEFOIHNlIGhhIGRlc2luc3RhbGFkbywg
:::cGVybyBubyBzZSBwdWRpZXJvbiAnCiAgICAgICAgICAgICAgICAgICAgJ2JvcnJh
:::ciBlc3RvcyBhcmNoaXZvcyAoYsOzcnJhbG9zIGEgbWFubyBzaSBxdWllcmVzKTpc
:::blxuJwogICAgICAgICAgICAgICAgICAgICsgJ1xuJy5qb2luKCcgwrcgJyArIGYg
:::Zm9yIGYgaW4gZmFsbG9zWzo4XSkpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAg
:::ICAgICAgICBtZXNzYWdlYm94LnNob3dpbmZvKAogICAgICAgICAgICAgICAgICAg
:::ICdEZXNpbnN0YWxhZG8nLAogICAgICAgICAgICAgICAgICAgICdNdXNpa0FMQU4g
:::c2UgaGEgZGVzaW5zdGFsYWRvLlxuXG7CoUhhc3RhIHByb250byEnKQogICAgICAg
:::ICAgICBpZiBvcy5uYW1lID09ICdudCc6CiAgICAgICAgICAgICAgICBfbGltcGll
:::emFfZGlmZXJpZGFfd2luZG93cygpCiAgICAgICAgICAgIHNlbGYuZGVzdHJveSgp
:::CiAgICAgICAgICAgIG9zLl9leGl0KDApCgogICAgICAgIGRlZiBfYWxfY2VycmFy
:::KHNlbGYpOgogICAgICAgICAgICBpZiBzZWxmLl9vY3VwYWRvIGFuZCBub3QgbWVz
:::c2FnZWJveC5hc2tva2NhbmNlbCgKICAgICAgICAgICAgICAgICAgICAnU2FsaXIn
:::LCAnSGF5IHVuYSB0YXJlYSBlbiBjdXJzby4gJwogICAgICAgICAgICAgICAgICAg
:::ICfCv1NlZ3VybyBxdWUgcXVpZXJlcyBzYWxpcj8nKToKICAgICAgICAgICAgICAg
:::IHJldHVybgogICAgICAgICAgICBzZWxmLmRlc3Ryb3koKQoKICAgICAgICAjIC0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSBy
:::ZWdpc3RybyAobG9nKQogICAgICAgIGRlZiBfbG9nKHNlbGYsIG1zZywgdGFnPSdp
:::bmZvJyk6CiAgICAgICAgICAgIHNlbGYudHh0X2xvZy5jb25maWd1cmUoc3RhdGU9
:::J25vcm1hbCcpCiAgICAgICAgICAgIG5fbGluZWFzID0gaW50KHNlbGYudHh0X2xv
:::Zy5pbmRleCgnZW5kLTFjJykuc3BsaXQoJy4nKVswXSkKICAgICAgICAgICAgaWYg
:::bl9saW5lYXMgPiA5MDA6CiAgICAgICAgICAgICAgICBzZWxmLnR4dF9sb2cuZGVs
:::ZXRlKCcxLjAnLCAnMjAwLjAnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuaW5z
:::ZXJ0KCdlbmQnLCBzdHIobXNnKSArICdcbicsIHRhZykKICAgICAgICAgICAgc2Vs
:::Zi50eHRfbG9nLnNlZSgnZW5kJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNv
:::bmZpZ3VyZShzdGF0ZT0nZGlzYWJsZWQnKQoKICAgICAgICBkZWYgX2xpbXBpYXJf
:::bG9nKHNlbGYpOgogICAgICAgICAgICBzZWxmLnR4dF9sb2cuY29uZmlndXJlKHN0
:::YXRlPSdub3JtYWwnKQogICAgICAgICAgICBzZWxmLnR4dF9sb2cuZGVsZXRlKCcx
:::LjAnLCAnZW5kJykKICAgICAgICAgICAgc2VsZi50eHRfbG9nLmNvbmZpZ3VyZShz
:::dGF0ZT0nZGlzYWJsZWQnKQoKICAgICAgICBkZWYgX2JvbWJlYXJfY29sYShzZWxm
:::KToKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgd2hpbGUgVHJ1ZToK
:::ICAgICAgICAgICAgICAgICAgICBldiA9IHNlbGYuY29sYS5nZXRfbm93YWl0KCkK
:::ICAgICAgICAgICAgICAgICAgICB0aXBvID0gZXZbMF0KICAgICAgICAgICAgICAg
:::ICAgICBpZiB0aXBvID09ICdsb2cnOgogICAgICAgICAgICAgICAgICAgICAgICBz
:::ZWxmLl9sb2coZXZbMV0sIGV2WzJdKQogICAgICAgICAgICAgICAgICAgIGVsaWYg
:::dGlwbyA9PSAncHJvZyc6CiAgICAgICAgICAgICAgICAgICAgICAgIHBjdCwgdGV4
:::dG8gPSBldlsxXSwgZXZbMl0KICAgICAgICAgICAgICAgICAgICAgICAgaWYgcGN0
:::IGlzIE5vbmU6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJhcnJh
:::LnN0b3AoKQogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5iYXJyYS5j
:::b25maWd1cmUobW9kZT0naW5kZXRlcm1pbmF0ZScpCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICBzZWxmLmJhcnJhLnN0YXJ0KDYwKQogICAgICAgICAgICAgICAg
:::ICAgICAgICBlbHNlOgogICAgICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5i
:::YXJyYS5zdG9wKCkKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHNlbGYuYmFy
:::cmEuY29uZmlndXJlKG1vZGU9J2RldGVybWluYXRlJykKICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuYmFycmEuY29uZmlndXJlKHZhbHVlPW1heCgwLCBt
:::aW4oMTAwLCBwY3QpKSkKICAgICAgICAgICAgICAgICAgICAgICAgc2VsZi5sYmxf
:::ZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0PXRleHRvKQogICAgICAgICAgICAgICAgICAg
:::IGVsaWYgdGlwbyA9PSAnZXN0aW1hY2lvbic6CiAgICAgICAgICAgICAgICAgICAg
:::ICAgIHNlbGYubGJsX2VzdGltYWNpb24uY29uZmlndXJlKAogICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgdGV4dD1ldlsxXSwgZmc9VEVNQVNbc2VsZi5fdGVtYV9h
:::Y3R1YWxdWydhY2VudG8nXSkKICAgICAgICAgICAgICAgICAgICBlbGlmIHRpcG8g
:::PT0gJ3ByZWd1bnRhcic6CiAgICAgICAgICAgICAgICAgICAgICAgICMgdjIuMTQ6
:::IGVsIGhpbG8gZGUgZGVzY2FyZ2EgcGlkZSB1bmEgZGVjaXNpb24gYWwKICAgICAg
:::ICAgICAgICAgICAgICAgICAgIyB1c3VhcmlvIChyZWludGVudGFyIGNvbiBjYWxp
:::ZGFkIG1hcyBiYWphKS4gTGEKICAgICAgICAgICAgICAgICAgICAgICAgIyByZXNw
:::dWVzdGEgdmlhamEgcG9yIGxhIGNvbGEgcXVlIHRyYWUgZWwgZXZlbnRvLgogICAg
:::ICAgICAgICAgICAgICAgICAgICBfLCB0aXR1bG8sIHRleHRvLCByZXNwID0gZXYK
:::ICAgICAgICAgICAgICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgciA9IG1lc3NhZ2Vib3guYXNreWVzbm8odGl0dWxvLCB0ZXh0bykK
:::ICAgICAgICAgICAgICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgIHIgPSBGYWxzZQogICAgICAgICAgICAgICAg
:::ICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICAgICAgICAgICAgICByZXNwLnB1
:::dF9ub3dhaXQoYm9vbChyKSkKICAgICAgICAgICAgICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHBhc3MKICAg
:::ICAgICAgICAgICAgICAgICBlbGlmIHRpcG8gPT0gJ2Zpbic6CiAgICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuX2Zpbl90YXJlYShldlsxXSwgZXZbMl0sIGV2WzNd
:::IGlmIGxlbihldikgPiAzIGVsc2UgJycpCiAgICAgICAgICAgIGV4Y2VwdCBxdWV1
:::ZS5FbXB0eToKICAgICAgICAgICAgICAgIHBhc3MKICAgICAgICAgICAgc2VsZi5h
:::ZnRlcig4MCwgc2VsZi5fYm9tYmVhcl9jb2xhKQoKICAgICAgICAjIC0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSB0YXJlYXMK
:::ICAgICAgICBkZWYgX2hhYmlsaXRhcl9hY2Npb25lcyhzZWxmLCBvbik6CiAgICAg
:::ICAgICAgIGVzdGFkbyA9ICdub3JtYWwnIGlmIG9uIGVsc2UgJ2Rpc2FibGVkJwog
:::ICAgICAgICAgICBmb3IgYiBpbiAoc2VsZi5idG5fZGVzY2FyZ2FyLCBzZWxmLmJ0
:::bl9jb21wcm9iYXIsCiAgICAgICAgICAgICAgICAgICAgICBzZWxmLmJ0bl9lc3Rp
:::bWFyLCBzZWxmLmJ0bl9jYW1iaWFyLCBzZWxmLmJ0bl9hYnJpciwKICAgICAgICAg
:::ICAgICAgICAgICAgIHNlbGYuYnRuX3BlZ2FyLCBzZWxmLmJ0bl94LCBzZWxmLmJ0
:::bl9vcGNpb25lcyk6CiAgICAgICAgICAgICAgICBiLmNvbmZpZ3VyZShzdGF0ZT1l
:::c3RhZG8sIGN1cnNvcj0naGFuZDInIGlmIG9uIGVsc2UgJ2Fycm93JykKCiAgICAg
:::ICAgZGVmIF9pbmljaWFyKHNlbGYsIG9iamV0aXZvLCBjZmcsIHRleHRvKToKICAg
:::ICAgICAgICAgaWYgc2VsZi5fb2N1cGFkbzoKICAgICAgICAgICAgICAgIHNlbGYu
:::X2xvZygnWWEgaGF5IHVuYSB0YXJlYSBlbiBjdXJzbzsgZXNwZXJhIGEgcXVlIHRl
:::cm1pbmUuJywKICAgICAgICAgICAgICAgICAgICAgICAgICAnYXZpc28nKQogICAg
:::ICAgICAgICAgICAgcmV0dXJuIEZhbHNlCiAgICAgICAgICAgIHNlbGYuX29jdXBh
:::ZG8gPSBUcnVlCiAgICAgICAgICAgIHNlbGYuX2hhYmlsaXRhcl9hY2Npb25lcyhG
:::YWxzZSkKICAgICAgICAgICAgc2VsZi5sYmxfZXN0YWRvLmNvbmZpZ3VyZSh0ZXh0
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
:::ICAgICAgICAgICAgZWxpZiBub3Qgb2s6CiAgICAgICAgICAgICAgICBzZWxmLmxi
:::bF9lc3RhZG8uY29uZmlndXJlKHRleHQ9J1Rlcm1pbmFkbyBjb24gZXJyb3Jlcy4n
:::KQogICAgICAgICAgICAgICAgaWYgdGlwbyA9PSAnZGVzY2FyZ2EnOgogICAgICAg
:::ICAgICAgICAgICAgIG1lc3NhZ2Vib3guc2hvd2Vycm9yKAogICAgICAgICAgICAg
:::ICAgICAgICAgICAnRXJyb3InLCBtZW5zYWplIG9yICdObyBzZSBwdWRvIGNvbXBs
:::ZXRhciBsYSB0YXJlYS4gJwogICAgICAgICAgICAgICAgICAgICAgICAnUmV2aXNh
:::IGVsIHJlZ2lzdHJvIHBhcmEgbcOhcyBkZXRhbGxlcy4nKQoKICAgICAgICBkZWYg
:::X3VybF92YWxpZGEoc2VsZik6CiAgICAgICAgICAgIGlmIHNlbGYuX2VuX3BsYWNl
:::aG9sZGVyOgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdQcmltZXJvIHBlZ2Eg
:::bGEgVVJMIGRlbCB2aWRlbyBkZSBZb3VUdWJlLicsICdhdmlzbycpCiAgICAgICAg
:::ICAgICAgICByZXR1cm4gTm9uZQogICAgICAgICAgICB1ID0gc2VsZi5lbnRfdXJs
:::LmdldCgpLnN0cmlwKCkuc3RyaXAoJyInKS5zdHJpcCgiJyIpCiAgICAgICAgICAg
:::IGlmIG5vdCB1OgogICAgICAgICAgICAgICAgc2VsZi5fbG9nKCdMYSBVUkwgZXN0
:::w6EgdmFjw61hLicsICdhdmlzbycpCiAgICAgICAgICAgICAgICByZXR1cm4gTm9u
:::ZQogICAgICAgICAgICBpZiBub3QgcmUubWF0Y2gocideaHR0cHM/Oi8vJywgdSwg
:::cmUuSSk6CiAgICAgICAgICAgICAgICBpZiByZS5tYXRjaChyJ153d3dcLicsIHUs
:::IHJlLkkpOgogICAgICAgICAgICAgICAgICAgIHUgPSAnaHR0cHM6Ly8nICsgdQog
:::ICAgICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgICAgICBzZWxmLl9s
:::b2coJ0VzbyBubyBwYXJlY2UgdW5hIFVSTCAoZGViZSBlbXBlemFyIHBvciAnCiAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICdodHRwOi8vIG8gaHR0cHM6Ly8p
:::JywgJ2Vycm9yJykKICAgICAgICAgICAgICAgICAgICByZXR1cm4gTm9uZQogICAg
:::ICAgICAgICAjIE9KTzogYXF1w60gTk8gc2UgcXVpdGEgbGlzdD07IHNpIGxhIFVS
:::TCB0cmFlIHVuYSBwbGF5bGlzdCwKICAgICAgICAgICAgIyBfYWNjaW9uX2Rlc2Nh
:::cmdhciBwcmVndW50YXLDoSBxdcOpIGhhY2VyIGNvbiBlbGxhLgogICAgICAgICAg
:::ICByZXR1cm4gdQoKICAgICAgICBkZWYgX2FjY2lvbl9lc3RpbWFyKHNlbGYpOgog
:::ICAgICAgICAgICB1cmwgPSBzZWxmLl91cmxfdmFsaWRhKCkKICAgICAgICAgICAg
:::aWYgbm90IHVybDoKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBz
:::ZWxmLl9ndWFyZGFyKCkKICAgICAgICAgICAgY2ZnID0geyd1cmwnOiB1cmx9CiAg
:::ICAgICAgICAgIHNlbGYuX2luaWNpYXIoc2VsZi5faGlsb19lc3RpbWFyLCBjZmcs
:::ICdFc3RpbWFuZG8gdGFtYcOxby4uLicpCiAgICAgICAgICAgIHNlbGYubGJsX2Vz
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
:::cmdhciwgY2ZnLCAnRGVzY2FyZ2FuZG8uLi4nKQoKICAgICAgICBkZWYgX2FjY2lv
:::bl9jb21wcm9iYXIoc2VsZik6CiAgICAgICAgICAgIHNlbGYuX2d1YXJkYXIoKQog
:::ICAgICAgICAgICBzZWxmLl9pbmljaWFyKHNlbGYuX2hpbG9fY29tcHJvYmFyLCB7
:::fSwKICAgICAgICAgICAgICAgICAgICAgICAgICAnQ29tcHJvYmFuZG8gbGEgY2Fy
:::cGV0YS4uLicpCgogICAgICAgIGRlZiBfYWNjaW9uX2FjdHVhbGl6YXIoc2VsZik6
:::CiAgICAgICAgICAgIGlmIG5vdCBZVF9ETFA6CiAgICAgICAgICAgICAgICBzZWxm
:::Ll9sb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG87IGVqZWN1dGEgJwogICAg
:::ICAgICAgICAgICAgICAgICAgICAgICdEZXNjYXJnYWRvck11c2ljYS5iYXQuJywg
:::J2Vycm9yJykKICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICBzZWxm
:::Ll9pbmljaWFyKHNlbGYuX2hpbG9fYWN0dWFsaXphciwge30sICdBY3R1YWxpemFu
:::ZG8geXQtZGxwLi4uJykKCiAgICAgICAgIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0gaGlsb3MKICAgICAgICBkZWYgX2hp
:::bG9fZXN0aW1hcihzZWxmLCBjZmcpOgogICAgICAgICAgICBjb2xhID0gc2VsZi5j
:::b2xhCgogICAgICAgICAgICBkZWYgbG9nKG0sIHQ9J2luZm8nKToKICAgICAgICAg
:::ICAgICAgIGNvbGEucHV0KCgnbG9nJywgbSwgdCkpCgogICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAgICAg
:::ICAgICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEg
:::JwogICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0
:::IHBhcmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAg
:::IGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICd5dC1kbHAgbm8gZGlzcG9uaWJsZScp
:::KQogICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgbG9n
:::KCdPYnRlbmllbmRvIGluZm9ybWFjacOzbiBkZWwgdmlkZW8uLi4nLCAnZ3Jpcycp
:::CiAgICAgICAgICAgICAgICBvID0geydxdWlldCc6IFRydWUsICdub193YXJuaW5n
:::cyc6IFRydWUsICdub3BsYXlsaXN0JzogVHJ1ZSwKICAgICAgICAgICAgICAgICAg
:::ICAgJ3NvY2tldF90aW1lb3V0JzogMzAsICdsb2dnZXInOiBSRUdJU1RST30KICAg
:::ICAgICAgICAgICAgIF9hbnRpX2JvdChvKQogICAgICAgICAgICAgICAgaWYgZXNf
:::dXJsX3BsYXlsaXN0KGNmZ1sndXJsJ10pOgogICAgICAgICAgICAgICAgICAgIGxv
:::ZygnKGxhIFVSTCBjb250aWVuZSB1bmEgcGxheWxpc3Q6IGxhIGVzdGltYWNpw7Nu
:::IGVzICcKICAgICAgICAgICAgICAgICAgICAgICAgJ3NvbG8gZGVsIHZpZGVvIHBl
:::Z2FkbyknLCAnZ3JpcycpCiAgICAgICAgICAgICAgICB3aXRoIFlUX0RMUC5Zb3V0
:::dWJlREwobykgYXMgeWRsOgogICAgICAgICAgICAgICAgICAgIGluZm8gPSB5ZGwu
:::ZXh0cmFjdF9pbmZvKGNmZ1sndXJsJ10sIGRvd25sb2FkPUZhbHNlKQogICAgICAg
:::ICAgICAgICAgZHVyID0gaW5mby5nZXQoJ2R1cmF0aW9uJykKICAgICAgICAgICAg
:::ICAgIGlmIG5vdCBkdXI6CiAgICAgICAgICAgICAgICAgICAgbG9nKCdObyBzZSBw
:::dWRvIG9idGVuZXIgbGEgZHVyYWNpw7NuIGRlbCB2aWRlby4nLCAnZXJyb3InKQog
:::ICAgICAgICAgICAgICAgICAgIGNvbGEucHV0KCgnZXN0aW1hY2lvbicsICdTaW4g
:::ZGF0b3MgcGFyYSBlc3RpbWFyJykpCiAgICAgICAgICAgICAgICAgICAgcmV0dXJu
:::CiAgICAgICAgICAgICAgICBjbGF2ZSA9IHNlbGYuX2ZtdF9hY3R1YWxfc29sbyhB
:::SlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKSkKICAgICAgICAgICAgICAgIHRh
:::bSA9IGVzdGltYXJfYnl0ZXMoZHVyLCBjbGF2ZSwgQUpVU1RFUy5nZXQoJ2NhbGlk
:::YWQnKSwKICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgYm9vbChB
:::SlVTVEVTLmdldCgnZW1iZWJlcicsIFRydWUpKSkKICAgICAgICAgICAgICAgIHRp
:::dHVsbyA9IHN0cihpbmZvLmdldCgndGl0bGUnKSBvciAnJylbOjcwXQogICAgICAg
:::ICAgICAgICAgaWYgdGl0dWxvOgogICAgICAgICAgICAgICAgICAgIGxvZygn4pmq
:::ICcgKyB0aXR1bG8sICd0aXR1bG8nKQogICAgICAgICAgICAgICAgdGV4dG8gPSAo
:::Zid+e3RhbSAvIDEwNDg1NzY6LjFmfSBNQiDCtyAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICBmJ2R1cmFjacOzbiB7Zm10X3RpZW0oZHVyKX0gwrcgJwogICAgICAg
:::ICAgICAgICAgICAgICAgICAgZid7Y2xhdmV9IHtBSlVTVEVTLmdldCgiY2FsaWRh
:::ZCIsICIiKX0nLnJzdHJpcCgpKQogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdl
:::c3RpbWFjaW9uJywgdGV4dG8pKQogICAgICAgICAgICAgICAgbG9nKCdFc3RpbWFj
:::acOzbjogJyArIHRleHRvLCAnb2snKQogICAgICAgICAgICAgICAgbG9nKCdFbCB0
:::YW1hw7FvIHJlYWwgcHVlZGUgdmFyaWFyIGFsZ28gc2Vnw7puIGxhIGZ1ZW50ZS4n
:::LAogICAgICAgICAgICAgICAgICAgICdncmlzJykKICAgICAgICAgICAgZXhjZXB0
:::IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgICAgICAgICAgbG9nKGYnTm8gc2UgcHVk
:::byBlc3RpbWFyOiB7c2VsZi5fbXNnX2Vycm9yKGUpfScsICdlcnJvcicpCiAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2VzdGltYWNpb24nLCAnTm8gc2UgcHVkbyBl
:::c3RpbWFyJykpCiAgICAgICAgICAgIGZpbmFsbHk6CiAgICAgICAgICAgICAgICBj
:::b2xhLnB1dCgoJ2ZpbicsICdlc3RpbWFjaW9uJywgVHJ1ZSwgJycpKQoKICAgICAg
:::ICBkZWYgX2ZtdF9hY3R1YWxfc29sbyhzZWxmLCBjbGF2ZSk6CiAgICAgICAgICAg
:::IHJldHVybiBjbGF2ZSBpZiBjbGF2ZSBpbiBGT1JNQVRPUyBlbHNlICdBQUMnCgog
:::ICAgICAgIGRlZiBfZGVzY2FyZ2FyX3VuYShzZWxmLCB1cmwsIGNsYXZlLCBjYWxp
:::ZGFkX2FyZywgZW1iZWJlciwgZGVzdGlubywKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgY29sYSk6CiAgICAgICAgICAgICIiIkRlc2NhcmdhIHkgY29udmllcnRl
:::IFVOQSBVUkwuIERldnVlbHZlIGVsIFBhdGggZmluYWwgbyBOb25lLiIiIgogICAg
:::ICAgICAgICBpZiBjbGF2ZSA9PSAnV01BJzoKICAgICAgICAgICAgICAgIHJldHVy
:::biBkZXNjYXJnYXJfd21hKHVybCwgY2FsaWRhZF9hcmcsIGRlc3Rpbm8sIGVtYmVi
:::ZXIsCiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBjb2xhKVsx
:::XQogICAgICAgICAgICBpZiBjbGF2ZSA9PSAnQVZJJzoKICAgICAgICAgICAgICAg
:::IHJldHVybiBkZXNjYXJnYXJfYXZpKHVybCwgZGVzdGlubywgY29sYSlbMV0KICAg
:::ICAgICAgICAgcmV0dXJuIGRlc2Nhcmdhcl9hdWRpbyh1cmwsIGNsYXZlLCBjYWxp
:::ZGFkX2FyZywgZGVzdGlubywgZW1iZWJlciwKICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICBjb2xhKVsxXQoKICAgICAgICBkZWYgX2Rlc2Nhcmdhcl9w
:::bGF5bGlzdChzZWxmLCB1cmwsIGNsYXZlLCBjYWxpZGFkX2FyZywgZW1iZWJlciwK
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICBkZXN0aW5vLCBjb2xhKToK
:::ICAgICAgICAgICAgIiIiQmFqYSB1bmEgbGlzdGEgZW50ZXJhLCBjb24gMiBzIGRl
:::IGRlc2NhbnNvIGVudHJlIGNhbmNpb25lcwogICAgICAgICAgICBwYXJhIG5vIHNh
:::dHVyYXIgYSBZb3VUdWJlLiBEZXZ1ZWx2ZSAoZGVzY2FyZ2FkYXMsIHRvdGFsKS4i
:::IiIKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAgICAgICAg
:::ICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAgbG9nKCdM
:::ZXllbmRvIGxhIGxpc3RhIGRlIHJlcHJvZHVjY2nDs24uLi4nLCAnZ3JpcycpCiAg
:::ICAgICAgICAgIG8gPSB7J3F1aWV0JzogVHJ1ZSwgJ25vX3dhcm5pbmdzJzogVHJ1
:::ZSwKICAgICAgICAgICAgICAgICAnZXh0cmFjdF9mbGF0JzogJ2luX3BsYXlsaXN0
:::JywgJ3NvY2tldF90aW1lb3V0JzogMzAsCiAgICAgICAgICAgICAgICAgJ2xvZ2dl
:::cic6IFJFR0lTVFJPfQogICAgICAgICAgICBfYW50aV9ib3QobykKICAgICAgICAg
:::ICAgd2l0aCBZVF9ETFAuWW91dHViZURMKG8pIGFzIHlkbDoKICAgICAgICAgICAg
:::ICAgIGluZm8gPSB5ZGwuZXh0cmFjdF9pbmZvKHVybCwgZG93bmxvYWQ9RmFsc2Up
:::CiAgICAgICAgICAgIGVudHJhZGFzID0gbGlzdChpbmZvLmdldCgnZW50cmllcycp
:::IG9yIFtdKQogICAgICAgICAgICBpZiBub3QgZW50cmFkYXM6CiAgICAgICAgICAg
:::ICAgICBsb2coJ05vIHNlIHZpbyBuaW5ndW5hIGNhbmNpw7NuIGVuIGxhIGxpc3Rh
:::OyBzZSBpbnRlbnRhICcKICAgICAgICAgICAgICAgICAgICAnY29tbyB2aWRlbyBz
:::dWVsdG8uJywgJ2F2aXNvJykKICAgICAgICAgICAgICAgIGFyY2hpdm8gPSBzZWxm
:::Ll9kZXNjYXJnYXJfdW5hKHNpbl9wbGF5bGlzdCh1cmwpWzBdLCBjbGF2ZSwKICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGNhbGlk
:::YWRfYXJnLCBlbWJlYmVyLCBkZXN0aW5vLAogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgY29sYSkKICAgICAgICAgICAgICAgIHJl
:::dHVybiAoMSBpZiBhcmNoaXZvIGVsc2UgMCksIDEKICAgICAgICAgICAgdGl0dWxv
:::X3BsID0gc3RyKGluZm8uZ2V0KCd0aXRsZScpIG9yICdsaXN0YScpWzo3MF0KICAg
:::ICAgICAgICAgdG90YWwgPSBsZW4oZW50cmFkYXMpCiAgICAgICAgICAgIGxvZyhm
:::J1BsYXlsaXN0IMKre3RpdHVsb19wbH3CuyDigJQge3RvdGFsfSB2w61kZW8ocyku
:::JywgJ3RpdHVsbycpCiAgICAgICAgICAgIG9rYXMgPSAwCiAgICAgICAgICAgIGZh
:::bGxvcyA9IFtdCiAgICAgICAgICAgIGZvciBpLCBlIGluIGVudW1lcmF0ZShlbnRy
:::YWRhcyk6CiAgICAgICAgICAgICAgICB1ID0gc3RyKGUuZ2V0KCd3ZWJwYWdlX3Vy
:::bCcpIG9yIGUuZ2V0KCd1cmwnKSBvciAnJykKICAgICAgICAgICAgICAgIGlmIHUg
:::YW5kIG5vdCB1LnN0YXJ0c3dpdGgoJ2h0dHAnKToKICAgICAgICAgICAgICAgICAg
:::ICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9JyArIHUKICAg
:::ICAgICAgICAgICAgIGlmIG5vdCB1IGFuZCBlLmdldCgnaWQnKToKICAgICAgICAg
:::ICAgICAgICAgICB1ID0gJ2h0dHBzOi8vd3d3LnlvdXR1YmUuY29tL3dhdGNoP3Y9
:::JyArIHN0cihlWydpZCddKQogICAgICAgICAgICAgICAgdGl0ID0gc3RyKGUuZ2V0
:::KCd0aXRsZScpIG9yIHUgb3IgJz8nKVs6NzBdCiAgICAgICAgICAgICAgICBpZiBp
:::OgogICAgICAgICAgICAgICAgICAgIHRpbWUuc2xlZXAoMikgICAjIGRlc2NhbnNv
:::IGVudHJlIGNhbmNpb25lcwogICAgICAgICAgICAgICAgbG9nKGYnW3tpICsgMX0v
:::e3RvdGFsfV0g4pmqIHt0aXR9JywgJ3RpdHVsbycpCiAgICAgICAgICAgICAgICB0
:::cnk6CiAgICAgICAgICAgICAgICAgICAgYXJjaGl2byA9IHNlbGYuX2Rlc2Nhcmdh
:::cl91bmEodSwgY2xhdmUsIGNhbGlkYWRfYXJnLAogICAgICAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIGVtYmViZXIsIGRlc3Rpbm8s
:::IGNvbGEpCiAgICAgICAgICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGUyOgog
:::ICAgICAgICAgICAgICAgICAgIGlmIF9lc19yZXN0cmljY2lvbl9lZGFkKHN0cihl
:::MikpOgogICAgICAgICAgICAgICAgICAgICAgICAjIHYyLjE1OiB2aWRlbyByZXN0
:::cmluZ2lkbyBwb3IgZWRhZDogbmluZ3VuYSB2w61hCiAgICAgICAgICAgICAgICAg
:::ICAgICAgICMgc2lydmUgc2luIHNlc2nDs24gYWJpZXJ0YS4gU2Ugc2FsdGEgY29u
:::IGF2aXNvCiAgICAgICAgICAgICAgICAgICAgICAgICMgY2xhcm8geSBsYSBsaXN0
:::YSBzaWd1ZSBjb24gbGFzIGRlbcOhcyBjYW5jaW9uZXMuCiAgICAgICAgICAgICAg
:::ICAgICAgICAgIGxvZyhmJ+KcliBbe2kgKyAxfS97dG90YWx9XSB7dGl0fTogdGll
:::bmUgJwogICAgICAgICAgICAgICAgICAgICAgICAgICAgJ1JFU1RSSUNDScOTTiBE
:::RSBFREFEOyBZb3VUdWJlIG5vIGRlamEgJwogICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgJ2JhamFybGEgc2luIHNlc2nDs24gYWJpZXJ0YS4gQnVzY2Egb3RyYSAn
:::CiAgICAgICAgICAgICAgICAgICAgICAgICAgICAndmVyc2nDs24gc2luIGxhIHJl
:::c3RyaWNjacOzbi4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgICAgICBm
:::YWxsb3MuYXBwZW5kKHRpdCArICcgKHJlc3RyaWNjacOzbiBkZSBlZGFkKScpCiAg
:::ICAgICAgICAgICAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgICAgICAgICAg
:::ICAgaWYgX2VzX2Jsb3F1ZW9fYm90KHN0cihlMikpOgogICAgICAgICAgICAgICAg
:::ICAgICAgICAjIGJsb3F1ZW8gYW50aS1ib3Q6IGFib3J0YXIgcGFyYSBxdWUgZWwg
:::cmVpbnRlbnRvCiAgICAgICAgICAgICAgICAgICAgICAgICMgYXV0b23DoXRpY28g
:::ZGUgX2hpbG9fZGVzY2FyZ2FyIHNlIGVuY2FyZ3VlCiAgICAgICAgICAgICAgICAg
:::ICAgICAgIHJhaXNlCiAgICAgICAgICAgICAgICAgICAgYXJjaGl2byA9IE5vbmUK
:::ICAgICAgICAgICAgICAgICAgICBsb2coZifinJYgW3tpICsgMX0ve3RvdGFsfV0g
:::RmFsbMOzOiB7c2VsZi5fbXNnX2Vycm9yKGUyKX0nLAogICAgICAgICAgICAgICAg
:::ICAgICAgICAnZXJyb3InKQogICAgICAgICAgICAgICAgaWYgYXJjaGl2byBhbmQg
:::UGF0aChhcmNoaXZvKS5leGlzdHMoKToKICAgICAgICAgICAgICAgICAgICB0cnk6
:::CiAgICAgICAgICAgICAgICAgICAgICAgIHRhbSA9IGZtdF90YW0oUGF0aChhcmNo
:::aXZvKS5zdGF0KCkuc3Rfc2l6ZSkKICAgICAgICAgICAgICAgICAgICBleGNlcHQg
:::T1NFcnJvcjoKICAgICAgICAgICAgICAgICAgICAgICAgdGFtID0gJz8nCiAgICAg
:::ICAgICAgICAgICAgICAgbG9nKGYnICAg4pyUIHtQYXRoKGFyY2hpdm8pLm5hbWV9
:::ICAoe3RhbX0pJwogICAgICAgICAgICAgICAgICAgICAgICBmJ3t0ZXh0b19jYWxp
:::ZGFkKGNsYXZlLCBjYWxpZGFkX2FyZyl9JywgJ29rJykKICAgICAgICAgICAgICAg
:::ICAgICBva2FzICs9IDEKICAgICAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAg
:::ICAgICAgICAgZmFsbG9zLmFwcGVuZCh0aXQpCiAgICAgICAgICAgIGxvZyhmJ1Bs
:::YXlsaXN0IHRlcm1pbmFkYToge29rYXN9IGRlIHt0b3RhbH0gZGVzY2FyZ2FkYShz
:::KS4nLAogICAgICAgICAgICAgICAgJ29rJyBpZiBub3QgZmFsbG9zIGVsc2UgJ2F2
:::aXNvJykKICAgICAgICAgICAgaWYgZmFsbG9zOgogICAgICAgICAgICAgICAgbG9n
:::KCdTaW4gZGVzY2FyZ2FyOiAnCiAgICAgICAgICAgICAgICAgICAgKyAnIMK3ICcu
:::am9pbihmWzo0MF0gZm9yIGYgaW4gZmFsbG9zWzo4XSkKICAgICAgICAgICAgICAg
:::ICAgICArICgnLi4uJyBpZiBsZW4oZmFsbG9zKSA+IDggZWxzZSAnJyksICdncmlz
:::JykKICAgICAgICAgICAgcmV0dXJuIG9rYXMsIHRvdGFsCgogICAgICAgIGRlZiBf
:::aGlsb19kZXNjYXJnYXIoc2VsZiwgY2ZnKToKICAgICAgICAgICAgY29sYSA9IHNl
:::bGYuY29sYQoKICAgICAgICAgICAgZGVmIGxvZyhtLCB0PSdpbmZvJyk6CiAgICAg
:::ICAgICAgICAgICBjb2xhLnB1dCgoJ2xvZycsIG0sIHQpKQoKICAgICAgICAgICAg
:::dXJsID0gY2ZnWyd1cmwnXQogICAgICAgICAgICBjbGF2ZSA9IHNlbGYuX2ZtdF9h
:::Y3R1YWxfc29sbyhBSlVTVEVTLmdldCgnZm9ybWF0bycsICdBQUMnKSkKICAgICAg
:::ICAgICAgY2FsaWRhZCA9IEFKVVNURVMuZ2V0KCdjYWxpZGFkJywgJzEyOGsnKQog
:::ICAgICAgICAgICBlbWJlYmVyID0gYm9vbChBSlVTVEVTLmdldCgnZW1iZWJlcics
:::IFRydWUpKQogICAgICAgICAgICBkZXN0aW5vID0gUGF0aChvcy5wYXRoLmV4cGFu
:::ZHZhcnMoCiAgICAgICAgICAgICAgICBzdHIoQUpVU1RFUy5nZXQoJ2Rlc3Rpbm8n
:::LCBfZGVzdGlub19wb3JfZGVmZWN0bygpKSkpKQogICAgICAgICAgICB0cnk6CiAg
:::ICAgICAgICAgICAgICBpZiBZVF9ETFAgaXMgTm9uZToKICAgICAgICAgICAgICAg
:::ICAgICBsb2coJ3l0LWRscCBubyBlc3TDoSBpbnN0YWxhZG8uIEVqZWN1dGEgJwog
:::ICAgICAgICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0IHBh
:::cmEgaW5zdGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgICAgIGNv
:::bGEucHV0KCgnZmluJywgJ2Rlc2NhcmdhJywgRmFsc2UsCiAgICAgICAgICAgICAg
:::ICAgICAgICAgICAgICAgICd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvLicpKQog
:::ICAgICAgICAgICAgICAgICAgIHJldHVybgogICAgICAgICAgICAgICAgZGVzdGlu
:::by5ta2RpcihwYXJlbnRzPVRydWUsIGV4aXN0X29rPVRydWUpCiAgICAgICAgICAg
:::ICAgICBpZiBjbGF2ZSBpbiAoJ0ZMQUMnLCAnV0FWJyk6CiAgICAgICAgICAgICAg
:::ICAgICAgY2FsaWRhZF9hcmcgPSAnMCcKICAgICAgICAgICAgICAgIGVsc2U6CiAg
:::ICAgICAgICAgICAgICAgICAgY2FsaWRhZF9hcmcgPSAocmUuc3ViKHInW14wLTld
:::JywgJycsIHN0cihjYWxpZGFkKSkKICAgICAgICAgICAgICAgICAgICAgICAgICAg
:::ICAgICAgICBvciAoJzEyOCcgaWYgY2xhdmUgPT0gJ0FBQycgZWxzZSAnMzIwJykp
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
:::Ll9sb2coJ0N0cmwrVTogYWN0dWFsaXphciB5dC1kbHAgwrcgQ3RybCtMOiBsaW1w
:::aWFyICcKICAgICAgICAgICAgICAgICAgICAgICdyZWdpc3RybyDCtyBib3TDs24g
:::T3BjaW9uZXM6IGNhcnBldGEsIHJlcGFyYXIgeSAnCiAgICAgICAgICAgICAgICAg
:::ICAgICAnZGVzaW5zdGFsYXInLCAnZ3JpcycpCiAgICAgICAgICAgIHRocmVhZGlu
:::Zy5UaHJlYWQodGFyZ2V0PXNlbGYuX2hpbG9fdmVyc2lvbiwgZGFlbW9uPVRydWUp
:::LnN0YXJ0KCkKCiAgICAgICAgZGVmIF9oaWxvX3ZlcnNpb24oc2VsZik6CiAgICAg
:::ICAgICAgIGNvbGEgPSBzZWxmLmNvbGEKCiAgICAgICAgICAgIGRlZiBsb2cobSwg
:::dD0naW5mbycpOgogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdsb2cnLCBtLCB0
:::KSkKCiAgICAgICAgICAgIGlmIFlUX0RMUCBpcyBOb25lOgogICAgICAgICAgICAg
:::ICAgbG9nKCd5dC1kbHAgbm8gZXN0w6EgaW5zdGFsYWRvLiBFamVjdXRhICcKICAg
:::ICAgICAgICAgICAgICAgICAnRGVzY2FyZ2Fkb3JNdXNpY2EuYmF0IHBhcmEgaW5z
:::dGFsYXJsby4nLCAnZXJyb3InKQogICAgICAgICAgICAgICAgY29sYS5wdXQoKCdm
:::aW4nLCAndmVyc2lvbicsIFRydWUsICcnKSkKICAgICAgICAgICAgICAgIHJldHVy
:::bgogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBpbnN0YWxhZGEgPSBZ
:::VF9ETFAudmVyc2lvbi5fX3ZlcnNpb25fXwogICAgICAgICAgICBleGNlcHQgRXhj
:::ZXB0aW9uOgogICAgICAgICAgICAgICAgaW5zdGFsYWRhID0gJz8nCiAgICAgICAg
:::ICAgIHVsdGltYSA9IE5vbmUKICAgICAgICAgICAgdHJ5OgogICAgICAgICAgICAg
:::ICAgd2l0aCB1cmxvcGVuKCdodHRwczovL3B5cGkub3JnL3B5cGkveXQtZGxwL2pz
:::b24nLCB0aW1lb3V0PTEyKSBhcyByOgogICAgICAgICAgICAgICAgICAgIHVsdGlt
:::YSA9IGpzb24ubG9hZHMoci5yZWFkKCkuZGVjb2RlKCd1dGYtOCcpKVsnaW5mbydd
:::Wyd2ZXJzaW9uJ10KICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAg
:::ICAgICAgICAgIHVsdGltYSA9IE5vbmUKICAgICAgICAgICAgaWYgdWx0aW1hIGlz
:::IE5vbmU6CiAgICAgICAgICAgICAgICBsb2coZid5dC1kbHA6IHZlcnNpw7NuIHtp
:::bnN0YWxhZGF9ICcKICAgICAgICAgICAgICAgICAgICAnKG5vIHNlIHB1ZG8gY29t
:::cHJvYmFyIHNpIGhheSBub3ZlZGFkZXMpLicsICdncmlzJykKICAgICAgICAgICAg
:::ZWxpZiBzdHIodWx0aW1hKSA9PSBzdHIoaW5zdGFsYWRhKToKICAgICAgICAgICAg
:::ICAgIGxvZyhmJ3l0LWRscDogZW4gbGEgdWx0aW1hIHZlcnNpb24gKHtpbnN0YWxh
:::ZGF9KS4nLCAnaW5mbycpCiAgICAgICAgICAgIGVsc2U6CiAgICAgICAgICAgICAg
:::ICBsb2coZid5dC1kbHA6IGhheSB2ZXJzaW9uIG51ZXZhICh7dWx0aW1hfSk7IGlu
:::c3RhbGFkYTogJwogICAgICAgICAgICAgICAgICAgIGYne2luc3RhbGFkYX0uIFB1
:::bHNhIEN0cmwrVSBwYXJhIGFjdHVhbGl6YXIuJywgJ2F2aXNvJykKICAgICAgICAg
:::ICAgaWYgRkZNUEVHIGlzIE5vbmU6CiAgICAgICAgICAgICAgICBsb2coJ0ZGbXBl
:::ZzogTk8gRU5DT05UUkFETyDigJQgZWplY3V0YSBEZXNjYXJnYWRvck11c2ljYS5i
:::YXQgJwogICAgICAgICAgICAgICAgICAgICdwYXJhIGluc3RhbGFybG8uJywgJ2Vy
:::cm9yJykKICAgICAgICAgICAgZWxzZToKICAgICAgICAgICAgICAgIGxvZyhmJ0ZG
:::bXBlZzogT0sgKHtGRk1QRUd9KScsICdncmlzJykKICAgICAgICAgICAgbG9nKCdD
:::YXJwZXRhIGRlIGd1YXJkYWRvOiAnICsgc3RyKEFKVVNURVMuZ2V0KCdkZXN0aW5v
:::JykpLCAnZ3JpcycpCiAgICAgICAgICAgIGNvbGEucHV0KCgnZmluJywgJ3ZlcnNp
:::b24nLCBUcnVlLCAnJykpCgoKIyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0t
:::LS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tIG1haW4KZGVmIG1h
:::aW4oKToKICAgIF9yZWNvbmZpZ3VyYXJfc2FsaWRhKCkKICAgICMgW3YyLjI0XSBQ
:::YXLDoW1ldHJvIG9wY2lvbmFsIC0tYXZpc28tbGlzdG8gQVJDSElWTyAoc29sbyBs
:::byBwYXNhIGVsCiAgICAjIGluc3RhbGFkb3IgLnNoIGRlIExpbnV4KTogZW4gY3Vh
:::bnRvIGxhIHZlbnRhbmEgZXN0w6EgY3JlYWRhIHkKICAgICMgZGlidWphZGEsIHNl
:::IGVzY3JpYmUgQVJDSElWTy4gRWwgLnNoIGVzcGVyYSBlc2UgYXJjaGl2byB5LCBh
:::bAogICAgIyBhcGFyZWNlciwgY2llcnJhIHN1IHRlcm1pbmFsIGRlamFuZG8gbGEg
:::R1VJIHNvbGEgKGlndWFsIHF1ZSBlbAogICAgIyAuYmF0IGVuIFdpbmRvd3MgY29u
:::IHN0YXJ0ICIiIHB5dGhvbncuZXhlKS4gRW4gV2luZG93cyBubyBzZSBwYXNhCiAg
:::ICAjIHkgZXN0byBubyBzZSB1c2EuCiAgICBhcmNoaXZvX2xpc3RvID0gTm9uZQog
:::ICAgYXJncyA9IHN5cy5hcmd2WzE6XQogICAgaWYgJy0tYXZpc28tbGlzdG8nIGlu
:::IGFyZ3M6CiAgICAgICAgaSA9IGFyZ3MuaW5kZXgoJy0tYXZpc28tbGlzdG8nKQog
:::ICAgICAgIGlmIGkgKyAxIDwgbGVuKGFyZ3MpOgogICAgICAgICAgICBhcmNoaXZv
:::X2xpc3RvID0gYXJnc1tpICsgMV0KICAgICMgW3YyLjI1XSBHdWFyZGFyIGxhIHJ1
:::dGEgZGVsIGluc3RhbGFkb3IgcXVlIG5vcyBoYSBsYW56YWRvICh2ZXIKICAgICMg
:::X2d1YXJkYXJfaW5zdGFsYWRvcl9kZXNkZV9lbnRvcm5vKS4KICAgIF9ndWFyZGFy
:::X2luc3RhbGFkb3JfZGVzZGVfZW50b3JubygpCiAgICBpZiBub3QgVEtfT0s6CiAg
:::ICAgICAgcHJpbnQoJ0VzdGEgYXBsaWNhY2nDs24gbmVjZXNpdGEgVGtpbnRlciAo
:::aW50ZXJmYXogZ3LDoWZpY2EpLicpCiAgICAgICAgcHJpbnQoJ0VsIFB5dGhvbiBh
:::Y3R1YWwgbm8gbG8gaW5jbHV5ZS4nKQogICAgICAgIHByaW50KCdWdWVsdmUgYSBl
:::amVjdXRhciBEZXNjYXJnYWRvck11c2ljYS5iYXQgcGFyYSBpbnN0YWxhciBlbCAn
:::CiAgICAgICAgICAgICAgJ1B5dGhvbiBhZGVjdWFkby4nKQogICAgICAgIHJldHVy
:::biAxCiAgICBjb21wcm9iYXJfZW50b3JubygpCiAgICBhcHAgPSBBcHAoKQogICAg
:::aWYgYXJjaGl2b19saXN0bzoKICAgICAgICB0cnk6CiAgICAgICAgICAgICMgRGli
:::dWphciBsYSB2ZW50YW5hIFlBIChhbnRlcyBkZSBtYWlubG9vcCkgcGFyYSBxdWUg
:::ZWwgLnNoCiAgICAgICAgICAgICMgY2llcnJlIHN1IHRlcm1pbmFsIGVuIGVsIG1v
:::bWVudG8gZXhhY3RvOiBuaSBhbnRlcyAocXVlZGFyw61hCiAgICAgICAgICAgICMg
:::dW4gdmFjw61vIHNpbiB2ZW50YW5hKSBuaSBkZXNwdcOpcyAoc29icmFyw61hIHVu
:::IHRlcm1pbmFsKS4KICAgICAgICAgICAgYXBwLnVwZGF0ZV9pZGxldGFza3MoKQog
:::ICAgICAgICAgICBhcHAudXBkYXRlKCkKICAgICAgICAgICAgd2l0aCBvcGVuKGFy
:::Y2hpdm9fbGlzdG8sICd3JywgZW5jb2Rpbmc9J3V0Zi04JykgYXMgX2Y6CiAgICAg
:::ICAgICAgICAgICBfZi53cml0ZSgnb2snKQogICAgICAgIGV4Y2VwdCBFeGNlcHRp
:::b246CiAgICAgICAgICAgIHBhc3MKICAgIGFwcC5tYWlubG9vcCgpCiAgICByZXR1
:::cm4gMAoKCmlmIF9fbmFtZV9fID09ICdfX21haW5fXyc6CiAgICB0cnk6CiAgICAg
:::ICAgc3lzLmV4aXQobWFpbigpKQogICAgZXhjZXB0IFN5c3RlbUV4aXQ6CiAgICAg
:::ICAgcmFpc2UKICAgIGV4Y2VwdCBCYXNlRXhjZXB0aW9uOgogICAgICAgIHRyeToK
:::ICAgICAgICAgICAgd2l0aCBvcGVuKExPR19FUlJPUkVTLCAnYScsIGVuY29kaW5n
:::PSd1dGYtOCcpIGFzIGZoOgogICAgICAgICAgICAgICAgZmgud3JpdGUodHJhY2Vi
:::YWNrLmZvcm1hdF9leGMoKSArICdcbicpCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlv
:::bjoKICAgICAgICAgICAgcGFzcwogICAgICAgIHJhaXNlCg==
