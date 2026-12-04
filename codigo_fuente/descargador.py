#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
MusikALAN — interfaz grafica (Tkinter) para yt-dlp + FFmpeg
=======================================================================
App de escritorio para descargar musica y videos de YouTube en formatos
aptos para reproductores portatiles antiguos (tipo "sheiju" MP3 de 1.8"
pulgadas y pantalla 128x160):

  · AAC  (.m4a)  96 / 128 kbps (selección estricta de calidad)
  · MP3  (.mp3)  96 / 128 / 192 / 256 / 320 kbps (desplegable "Calidad")
  · FLAC (.flac) sin perdida
  · WAV  (.wav)  sin perdida (archivos grandes)
  · WMA  (.wma)  96 / 128 kbps (codificador wmav2 de FFmpeg, con caratula
                 y URL incrustadas via mutagen: WM/Picture + WM/AuthorURL)
  · AVI  (.avi)  video recodificado para el reproductor sheiju 1.8"
                 128x160, con los parametros oficiales del repositorio
                 github.com/fdd4s/portable_mp3_player_video_converter_tools
                 (script video2shenju18.sh)

La instalacion de Python, yt-dlp y FFmpeg la hace automaticamente el
archivo DescargadorMusica.bat; este script es la ventana que se usa a
diario (temas Claro / Oscuro / Alans Touch, BUSQUEDA de canciones por
nombre sin pegar URL, descargas multiples en cola, estimacion de
tamano y comprobador de calidad de la carpeta). Desde la v2.17, la selección de calidad es estricta: si YouTube no ofrece la calidad pedida, se reintenta automáticamente. La carpeta de guardado por defecto es la
carpeta Musica de Windows, y los archivos van directos a ella, sin
subcarpetas por formato. Tras cada descarga se escriben las etiquetas
del archivo (artista sin el sufijo " - Topic", album, titulo, ano, URL)
en el MISMO formato binario que usa FFmpeg en los MP3 que los
reproductores baratos SI leen (ID3v2.4 + textos UTF-16 con BOM,
verificado contra un MP3 real descargado con Snaptube), y la caratula
SIEMPRE se incrusta en JPEG: la miniatura de YouTube viene en WebP y
muchos reproductores solo leen JPEG (igual que --convert-thumbnails
jpg del comando antiguo, que es lo que si funcionaba).

Desde la v2.7 TODOS los formatos llevan las etiquetas en su forma
estandar y verificada: ID3v2.4 + UTF-16 en .mp3, atomos MP4 (©nam,
©ART, ©alb, covr...) en .m4a como iTunes, ID3 dentro del RIFF en
.wav, Vorbis + Picture en .flac, ASF (Title/Author/WM/*) en .wma y
RIFF INFO (INAM/IART/IPRD) en .avi. La caratula se escribe SIEMPRE
con mutagen, nunca via EmbedThumbnail de yt-dlp: sus metodos
internos cambian entre versiones y fueron la fuente de portadas
PNG/mal convertidas que hacian que los reproductores baratos
descartaran tambien artista y album.

Desde la v2.16 los .m4a llevan ADEMAS el MISMO tag ID3v2.4 del MP3
(artista, album, titulo, ano, URL y caratula JPEG) dentro de una caja
'free' al inicio del archivo, con las tablas stco/co64 reajustadas:
el Shenju ignora los atomos MP4 (probado en v2.7/v2.8) pero lee el
ID3 de los MP3, y una caja 'free' valida delante del ftyp mantiene el
archivo 100% reproducible (un ID3 crudo antes de ftyp daba "error" en
el firmware y no se reproducia nada).

Uso:  python descargador.py   (o doble clic en DescargadorMusica.bat)
Si la URL pertenece a una lista de reproduccion, el programa pregunta
si bajar solo la cancion pegada o la playlist completa (con una pausa
de 2 s entre canciones para no saturar a YouTube).

Desde la v2.26 el apartado de descarga estrena BUSQUEDA integrada:
el grupo «Buscar canciones en YouTube Music» busca canciones por
nombre (sin abrir el navegador), las muestra en una tabla con canal,
permite elegir una o varias (Ctrl+clic) y descargarlas en cola con la
misma calidad/formato/carpetas de siempre. La busqueda se hace en
YOUTUBE MUSIC con el filtro oficial de CANCIONES (music.youtube.com
via yt-dlp; si Music no responde o no trae nada, respaldo en
YouTube), el canal se completa con el endpoint publico oembed y cada
tarea SOLO desactiva SUS botones (la busqueda SIEMPRE avisa de su
fin). Desde la v2.28 abrir la carpeta en Linux prueba varios visores
(xdg-open, gio, kde-open, PCManFM...) expandiendo ~, y MANTENER el
clic izquierdo 3 s sobre un resultado abre su URL en el navegador
predeterminado (con barra de progreso del color del tema y cuenta
atras en el estado; soltar antes de tiempo cancela). Desde la v2.27
el grupo del buscador se puede COLAPSAR y volver a mostrar con el
boton de la fila superior (se recuerda en ajustes.json). Desde la
v2.31 la ventana de Opciones trae el COMPLETADOR DE METADATOS: pone
artista, titulo, album y la URL a los archivos de la carpeta de
descargas que no llevan etiquetas (los que ya las tienen no se
tocan).

Hay TRES temas visuales: Claro, Oscuro y «Alans Touch» (estilo CRT/PS1
de TheSwordLauncher: fondo negro puro, paneles #0d0d0d, cinta roja
#cc3344 y tipografia monoespaciada). El tema se elige en la fila
superior y se guarda en ajustes.json. La misma app sirve en Windows y
en Linux.
"""

import json
import os
import queue
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import traceback
import webbrowser
from pathlib import Path
from urllib.parse import parse_qs, quote_plus, urlencode, urlparse, urlunparse
from urllib.request import Request, urlopen

APP_V = '2.32'
APP_DIR = Path(__file__).resolve().parent
RUTA_AJUSTES = APP_DIR / 'ajustes.json'
LOG_ERRORES = APP_DIR / 'descargador_errores.log'

# ---------------------------------------------------------------- salida
# Al ejecutarse con pythonw.exe (sin consola) stdout/stderr son None:
# cualquier print fallaria. Los redirigimos a un sitio seguro.
try:
    if sys.stdout is None:
        sys.stdout = open(os.devnull, 'w', encoding='utf-8')
except Exception:
    pass
try:
    if sys.stderr is None:
        sys.stderr = open(LOG_ERRORES, 'a', encoding='utf-8')
except Exception:
    pass


def _reconfigurar_salida():
    """Evita crashes por caracteres raros si la salida se redirige."""
    for s in (sys.stdout, sys.stderr):
        try:
            if s and hasattr(s, 'reconfigure'):
                s.reconfigure(errors='replace')
        except Exception:
            pass


# ---------------------------------------------------------------- tkinter
try:
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk
    from tkinter.scrolledtext import ScrolledText
    TK_OK = True
except Exception:
    TK_OK = False


# ---------------------------------------------------------------- ajustes
def _carpeta_musica():
    """Carpeta 'Musica' real del usuario (FOLDERID_Music de Windows)."""
    if os.name == 'nt':
        try:
            import ctypes

            class _GUID(ctypes.Structure):
                _fields_ = [('D1', ctypes.c_ulong), ('D2', ctypes.c_ushort),
                            ('D3', ctypes.c_ushort),
                            ('D4', ctypes.c_ubyte * 8)]

            musica = _GUID(0x4BD8D571, 0x6D19, 0x48D3,
                           (ctypes.c_ubyte * 8)(0xBE, 0x97, 0x03, 0x38,
                                                0x5F, 0x7F, 0xC5, 0xCE))
            ptr = ctypes.c_wchar_p()
            if ctypes.windll.shell32.SHGetKnownFolderPath(
                    ctypes.byref(musica), 0, None,
                    ctypes.byref(ptr)) == 0 and ptr.value:
                ruta = ptr.value
                ctypes.windll.ole32.CoTaskMemFree(ptr)
                return ruta
        except Exception:
            pass
    return str(Path.home() / 'Music')


def _destino_appdata_viejo():
    """Carpeta del programa (era el destino por defecto en la v2.2)."""
    base = os.environ.get('APPDATA') or str(Path.home() / 'AppData' / 'Roaming')
    return str(Path(base) / 'MusikALAN')


def _destino_por_defecto():
    """Los archivos se guardan en la carpeta Musica del usuario."""
    return _carpeta_musica()


def _nombre_instalador():
    """Nombre del instalador segun el sistema (v2.32): los avisos de la
    GUI decian «DescargadorMusica.bat» tambien en Linux, donde el
    instalador es MusikALAN.sh."""
    return 'DescargadorMusica.bat' if os.name == 'nt' else 'MusikALAN.sh'


AJUSTES_DEFECTO = {
    'destino': _destino_por_defecto(),
    'tema': 'Alans Touch',   # v2.27: el tema de la casa por defecto
    'formato': 'AAC',
    'calidad': '128k',
    'embeber': True,
    'cookies': '',    # v2.9: navegador para cookies; desplegable retirado
                      # en v2.29, pero si quedó guardado se sigue usando
    'buscador_oculto': False,  # v2.27: grupo «Buscar canciones» colapsado
}


def cargar_ajustes():
    a = dict(AJUSTES_DEFECTO)
    try:
        a.update(json.loads(RUTA_AJUSTES.read_text(encoding='utf-8')))
    except Exception:
        pass
    a.pop('navegador', None)  # v2.2 o anterior: la seccion de cookies ya no existe
    # migraciones del destino de guardado:
    #  · v2.0/2.1 usaba Music/YTDownloader
    #  · v2.2 usaba la carpeta del programa (AppData\Roaming\MusikALAN)
    # Desde la v2.3 el destino por defecto es la carpeta Musica del usuario,
    # asi que si el ajuste apunta a cualquiera de los dos, se actualiza.
    destino = str(a.get('destino') or '').replace('\\', '/').rstrip('/').lower()
    if 'ytdownloader' in destino:
        a['destino'] = AJUSTES_DEFECTO['destino']
    else:
        viejo = _destino_appdata_viejo().replace('\\', '/').rstrip('/').lower()
        if destino and (destino == viejo
                        or destino.startswith(viejo + '/')):
            a['destino'] = AJUSTES_DEFECTO['destino']
    return a


def guardar_ajustes():
    try:
        RUTA_AJUSTES.write_text(
            json.dumps(AJUSTES, ensure_ascii=False, indent=2),
            encoding='utf-8')
    except Exception:
        pass


AJUSTES = cargar_ajustes()

# v2.27: el tema por defecto pasa a ser «Alans Touch». Si el ajuste
# guardado sigue siendo el antiguo defecto (Oscuro) y el usuario aún
# no ha elegido tema con esta version, se pasa UNA unica vez a Alans
# Touch; la marca tema_elegido_v27 hace que despues se respete el
# tema que el usuario elija (Oscuro incluido).
if (AJUSTES.get('tema') == 'Oscuro'
        and not AJUSTES.get('tema_elegido_v27')):
    AJUSTES['tema'] = 'Alans Touch'
    AJUSTES['tema_elegido_v27'] = True
    guardar_ajustes()


# ---------------------------------------- desinstalación (v2.25)
def _dir_escritorio_linux():
    """Carpeta del Escritorio real del usuario (respeta XDG)."""
    if os.name != 'nt':
        try:
            r = subprocess.run(['xdg-user-dir', 'DESKTOP'],
                               stdout=subprocess.PIPE,
                               stderr=subprocess.DEVNULL, text=True,
                               timeout=5)
            d = (r.stdout or '').strip()
            if d and Path(d).is_dir():
                return Path(d)
        except Exception:
            pass
    return Path.home() / 'Desktop'


def _desinstalar_programa():
    """Borra TODOS los archivos del PROGRAMA (nunca la música descargada).
    Devuelve la lista de cosas que no se pudieron borrar ya mismo.

    En Windows el python en ejecución vive DENTRO de la carpeta de datos
    (%APPDATA%\\MusikALAN\\runtime), así que esa carpeta no se puede
    borrar entera mientras la app corre: se borra lo que se pueda y el
    resto lo elimina un cmd aparte y oculto (_limpieza_diferida_windows)
    en cuanto la ventana se cierra."""
    fallos = []

    def _falla(p, e):
        fallos.append(f'{p} ({type(e).__name__})')

    if os.name == 'nt':
        base = os.environ.get('APPDATA')
        appdir = Path(base) / 'MusikALAN' if base else APP_DIR
        instalador = str(AJUSTES.get('instalador') or '').strip()
        if instalador:
            try:
                Path(instalador).unlink()
            except Exception as e:
                _falla(instalador, e)
        try:
            shutil.rmtree(appdir)
        except Exception:
            for p in sorted(appdir.rglob('*'), reverse=True):
                try:
                    if p.is_file() or p.is_symlink():
                        p.unlink()
                    elif p.is_dir():
                        p.rmdir()
                except Exception:
                    pass
        return fallos

    # ---- Linux: el instalador crea todo con nombres fijos ----
    home = Path.home()
    cfg = Path(os.environ.get('XDG_CONFIG_HOME') or home / '.config')
    inst = str(AJUSTES.get('instalador') or '').strip()
    candidatos = [
        home / 'MusikALAN.sh',
        home / '.local' / 'share' / 'applications' / 'MusikALAN.desktop',
        cfg / 'fish' / 'functions' / 'musikalan.fish',
        home / '.local' / 'bin' / 'musikalan',
    ]
    for d in {str(_dir_escritorio_linux()), str(home / 'Desktop'),
              str(home / 'Escritorio')}:
        candidatos.append(Path(d) / 'MusikALAN.desktop')
    if inst:
        candidatos.append(Path(inst))
    vistos = set()
    for p in candidatos:
        sp = str(p)
        if sp in vistos:
            continue
        vistos.add(sp)
        try:
            if not p.exists() and not p.is_symlink():
                continue
            if p.suffix == '.sh' or (inst and sp == inst):
                # Por seguridad: solo borrar si el archivo es realmente
                # el instalador de MusikALAN y no otra cosa con ese nombre.
                cab = p.read_text(encoding='utf-8', errors='replace')[:400]
                if 'musikalan' not in cab.lower():
                    continue
            p.unlink()
        except Exception as e:
            _falla(p, e)
    shutil.rmtree(APP_DIR, ignore_errors=True)
    if APP_DIR.exists():
        fallos.append(str(APP_DIR) + ' (no se pudo borrar del todo)')
    return fallos


def _limpieza_diferida_windows():
    """Comando aparte y OCULTO que borra la carpeta de datos y el .bat
    cuando la app ya se ha cerrado (su pythonw bloquea los archivos
    mientras corre). Espera 2 s, borra y reintenta una vez más."""
    base = os.environ.get('APPDATA')
    appdir = Path(base) / 'MusikALAN' if base else APP_DIR
    instalador = str(AJUSTES.get('instalador') or '').strip()
    orden = ('timeout /t 2 /nobreak >nul & rmdir /s /q "'
             + str(appdir) + '"'
             ' & ping -n 2 127.0.0.1 >nul'
             ' & rmdir /s /q "' + str(appdir) + '"')
    if instalador:
        orden += ' & del /f /q "' + instalador + '"'
    try:
        # CREATE_NO_WINDOW (0x08000000): sin consola parpadeante
        subprocess.Popen(orden, shell=True, creationflags=0x08000000)
    except Exception:
        pass


def _guardar_instalador_desde_entorno():
    """[v2.25] El instalador (.sh de Linux / .bat de Windows) avisa de su
    ruta con la variable de entorno MUSIKALAN_INSTALADOR: se guarda en
    los ajustes para que Opciones pueda reinstalar/reparar y para que la
    desinstalación sepa dónde está el instalador."""
    ins_env = os.environ.get('MUSIKALAN_INSTALADOR') or ''
    if ins_env and Path(ins_env).is_file():
        try:
            ins_res = str(Path(ins_env).resolve())
            if AJUSTES.get('instalador') != ins_res:
                AJUSTES['instalador'] = ins_res
                guardar_ajustes()
        except Exception:
            pass


# ---------------------------------------------------------------- utils
def fmt_tam(n):
    if not n:
        return '—'
    n = float(n)
    for u in ('B', 'KiB', 'MiB', 'GiB'):
        if n < 1024 or u == 'GiB':
            return f'{int(n)} {u}' if u == 'B' else f'{n:.1f} {u}'
        n /= 1024


def fmt_tiem(s):
    if s is None:
        return '—'
    s = int(s)
    h, r = divmod(s, 3600)
    m, x = divmod(r, 60)
    return f'{h}:{m:02d}:{x:02d}' if h else f'{m:02d}:{x:02d}'


def limpiar_nombre(t):
    t = re.sub(r'[<>:"/\\|?*\x00-\x1f]', '_', str(t)).strip(' .')
    return t[:150] or 'sin_titulo'


def sin_playlist(url):
    """Quita el parámetro list= de la URL (modo solo video)."""
    try:
        p = urlparse(url)
        q = parse_qs(p.query)
        if 'list' in q:
            del q['list']
            return urlunparse(p._replace(query=urlencode(q, doseq=True))), True
    except Exception:
        pass
    return url, False


# v2.27: parametro «sp» del filtro oficial de CANCIONES de la busqueda
# de music.youtube.com (via YoutubeMusicSearchURLIE de yt-dlp)
SP_CANCIONES_YTM = 'EgWKAQIIAWoKEAoQAxAEEAkQBQ%3D%3D'

# v2.28: cada tarea SOLO desactiva SUS botones. Antes cualquier tarea
# (incluida la busqueda) desactivaba TODO el panel: descargar,
# comprobar, abrir/cambiar carpeta y opciones se quedaban muertos, y
# con el fallo del «fin» de la busqueda (v2.27) se quedaban muertos
# PARA SIEMPRE. Los nombres son atributos de la App; lo que no este
# en la lista (carpeta, opciones, pegar...) NUNCA se desactiva.
GRUPOS_ACCION = {
    'busqueda': ('btn_buscar', 'btn_busq_x'),
    'descarga': ('btn_descargar', 'btn_desc_sel'),
    'estimacion': ('btn_estimar',),
    'comprobacion': ('btn_comprobar',),
    'actualizacion': (),
    # v2.31: el completador de metadatos solo desactiva SU boton
    'metadatos': ('btn_op_meta',),
}


def _completar_canales(items, hilos=6):
    """v2.27: la búsqueda plana de YouTube Music trae solo id y título
    (sin canal). Esto completa el CANAL de cada resultado con el
    endpoint público oembed de YouTube: una petición HTTP ligera que
    NO pasa por la verificación anti-bot del reproductor (a diferencia
    de extraer cada video con yt-dlp, que sí la dispara). Va en
    paralelo y es best-effort: lo que no se complete se muestra con
    «—» y jamás rompe la lista ya conseguida."""
    try:
        from concurrent.futures import ThreadPoolExecutor
    except Exception:
        return

    def trabajo(it):
        try:
            u = ('https://www.youtube.com/oembed?url='
                 + 'https://www.youtube.com/watch?v=' + it['id']
                 + '&format=json')
            r = urlopen(Request(u, headers={'User-Agent': 'Mozilla/5.0'}),
                        timeout=10)
            d = json.loads(r.read().decode('utf-8'))
            canal = str(d.get('author_name') or '').strip()
            # los canales de música de YouTube llevan el sufijo « - Topic»
            canal = re.sub(r'\s+-\s+Topic$', '', canal).strip()
            if canal:
                it['canal'] = canal[:38]
        except Exception:
            pass

    try:
        with ThreadPoolExecutor(max_workers=max(1, hilos)) as pool:
            list(pool.map(trabajo, items))
    except Exception:
        pass


def _items_de_busqueda(info):
    """Convierte las entradas planas de una busqueda (de YouTube Music
    o de YouTube) en la lista de dicts que pinta la tabla del buscador.
    Se queda solo con VIDEOS individuales (descarta albumes, listas y
    artistas que cuelan en la busqueda de Music), quita duplicados y
    normaliza las URLs a www.youtube.com/watch?v=..."""
    items = []
    vistos = set()
    for e in (info.get('entries') or []):
        u = str(e.get('url') or e.get('webpage_url') or '')
        eid = str(e.get('id') or '')
        if u and not u.startswith('http'):
            u = 'https://www.youtube.com/watch?v=' + (eid or u)
        elif not u and eid:
            u = 'https://www.youtube.com/watch?v=' + eid
        if not u.startswith('http'):
            continue
        if '/watch' not in u and 'youtu.be/' not in u:
            continue  # album, lista de reproduccion o artista
        m = (re.search(r'[?&]v=([A-Za-z0-9_-]{6,})', u)
             or re.search(r'youtu\.be/([A-Za-z0-9_-]{6,})', u))
        vid = m.group(1) if m else (eid or None)
        if not vid or vid in vistos:
            continue
        vistos.add(vid)
        u = re.sub(r'^https?://music\.youtube\.com/',
                   'https://www.youtube.com/', u)
        dur = e.get('duration')
        items.append(dict(
            url=u,
            id=vid,
            titulo=str(e.get('title') or '?')[:90],
            canal=str(e.get('channel') or e.get('uploader') or '')[:38],
            dur=(int(dur) if isinstance(dur, (int, float))
                 and dur else None)))
    return items


def es_url_playlist(url):
    """True si la URL pertenece a una lista de reproducción (lleva list=)."""
    try:
        return 'list' in parse_qs(urlparse(url).query)
    except Exception:
        return False


def es_solo_lista(url):
    """True si la URL es una playlist pura, sin video individual (sin v=)."""
    try:
        p = urlparse(url)
        if 'v' in parse_qs(p.query) or 'youtu.be' in (p.netloc or ''):
            return False
        return (p.path or '').rstrip('/').endswith('/playlist')
    except Exception:
        return False


def ruta_expand(p):
    """Convierte lo escrito en el campo de carpeta en una ruta de
    verdad: expande ~ y ~usuario (os.path.expandvars NO los expande)
    y las variables de entorno, y quita comillas sobrantes."""
    return Path(os.path.expanduser(
        os.path.expandvars(str(p).strip().strip('"'))))


def abrir_carpeta(ruta):
    """Abre la carpeta en el gestor de archivos del sistema.
    Devuelve True si se lanzo algun visor (v2.28). En Linux xdg-open
    a veces no existe, o existe pero no sabe que hacer con la ruta
    (sin GVfs, sin navegador por defecto...) y salia sin abrir NADA y
    sin avisar: ahora se prueban varios visores por orden y el que
    falle rapido deja paso al siguiente. Windows no cambia."""
    p = str(ruta)
    if os.name == 'nt':
        try:
            os.startfile(p)  # noqa: solo Windows
            return True
        except Exception:
            return False
    visores = (
        (['xdg-open', p], True),      # generico: mirar si falla rapido
        (['gio', 'open', p], True),
        (['kde-open5', p], False),
        (['kde-open', p], False),
        (['pcmanfm-qt', p], False),
        (['thunar', p], False),
        (['nautilus', p], False),
        (['dolphin', p], False),
    )
    for cmd, esperar in visores:
        exe = shutil.which(cmd[0])
        if not exe:
            continue
        try:
            proc = subprocess.Popen(
                cmd, stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL, start_new_session=True)
        except Exception:
            continue
        if not esperar:
            return True
        # Los genericos (xdg-open/gio) a veces salen al instante con un
        # error (sin GVfs, sin nada asociado...). Si sigue vivo o salio
        # bien, funciono; si no, probamos el siguiente visor.
        try:
            time.sleep(0.4)
            if proc.poll() is None or proc.poll() == 0:
                return True
        except Exception:
            return True
    return False


# ---------------------------------------------------------------- ffmpeg
def buscar_ffmpeg():
    exe = shutil.which('ffmpeg')
    if exe:
        return Path(exe)
    candidatos = [
        APP_DIR / 'ffmpeg' / 'bin' / 'ffmpeg.exe',
        APP_DIR / 'ffmpeg' / 'bin' / 'ffmpeg',
        APP_DIR / 'runtime' / 'ffmpeg.exe',
    ]
    for p in candidatos:
        if p.exists():
            return p
    return None


def buscar_ffprobe(ffmpeg):
    if ffmpeg is None:
        return shutil.which('ffprobe')
    p = ffmpeg.with_name('ffprobe.exe' if os.name == 'nt' else 'ffprobe')
    if p.exists():
        return p
    return shutil.which('ffprobe')


YT_DLP = None   # módulo yt_dlp; se rellena en comprobar_entorno()
FFMPEG = None   # ruta de ffmpeg
FFPROBE = None  # ruta de ffprobe


def comprobar_entorno():
    global YT_DLP, FFMPEG, FFPROBE
    try:
        import yt_dlp as mod
        YT_DLP = mod
    except Exception:
        pass
    FFMPEG = buscar_ffmpeg()
    FFPROBE = buscar_ffprobe(FFMPEG)


class Registro:
    """Logger para yt-dlp: reenvía avisos/errores al registro de la GUI."""

    def __init__(self):
        self.log = None  # la GUI lo conecta: log(mensaje, etiqueta)

    def debug(self, m):
        pass

    # Avisos internos de yt-dlp que solo meten ruido en el registro.
    # v2.13: YouTube emite tres avisos INFORMATIVOS en casi todas las
    # descargas (experimentos SABR y del PO Token). No impiden bajar la
    # cancion -- los formatos de android/ios siguen funcionando -- pero
    # escritos en amarillo asustan: parece que algo salio mal cuando en
    # realidad todo fue bien. Se quedan fuera del registro:
    AVISOS_RUIDOSOS = (
        'No supported JavaScript runtime', 'EJS',
        # "... YouTube may have enabled the SABR-only streaming experiment..."
        'SABR',
        # "Some android/ios/tv client https formats have been skipped..."
        'formats have been skipped',
        # "mweb client https formats require a GVS PO Token..."
        'PO Token',
    )

    def warning(self, m):
        m = str(m).strip()
        if not m or any(x in m for x in self.AVISOS_RUIDOSOS):
            return
        if self.log:
            self.log(m, 'aviso')

    def error(self, m):
        m = str(m).strip()
        if m and self.log:
            self.log(m, 'error')


REGISTRO = Registro()

# v2.12: bitrate (kbps) del audio que YouTube entrego en la ultima
# descarga (lo rellena el hook de progreso al terminar de bajar). Sirve
# para decir en el mensaje final si se consiguio la calidad pedida o si
# YouTube solo tenia una fuente algo mas baja.
_FUENTE = {'abr': None}

NOMBRES_PP = {
    'FFmpegExtractAudio': 'Convirtiendo el audio con FFmpeg',
    'ExtractAudio': 'Convirtiendo el audio',
    'FFmpegThumbnailsConvertor': 'Convirtiendo la carátula a JPG',
    'ThumbnailsConvertor': 'Convirtiendo la carátula',
    'FFmpegMetadata': 'Escribiendo etiquetas (título/artista)',
    'Metadata': 'Escribiendo etiquetas',
    'EmbedThumbnail': 'Incrustando la carátula',
    'MoveFiles': 'Organizando archivos',
    'FFmpegMerger': 'Uniendo pistas de video y audio',
    'Merger': 'Uniendo pistas',
    'FFmpegVideoConvertor': 'Convirtiendo el video',
    'VideoConvertor': 'Convirtiendo el video',
}

# ---------------------------------------------------------------- formatos
FORMATOS = {
    'AAC': dict(texto='AAC (.m4a)', ext='m4a',
                calidades=['96k', '128k'], defecto='128k'),
    'MP3': dict(texto='MP3 (.mp3)', ext='mp3',
                calidades=['96k', '128k', '192k', '256k', '320k'],
                defecto='320k'),
    'FLAC': dict(texto='FLAC (.flac)', ext='flac',
                 calidades=['sin perdida'], defecto='sin perdida'),
    'WAV': dict(texto='WAV (.wav)', ext='wav',
                calidades=['sin perdida'], defecto='sin perdida'),
    'WMA': dict(texto='WMA (.wma)', ext='wma',
                calidades=['96k', '128k'], defecto='128k'),
    'AVI': dict(texto='AVI - sheiju 1.8" (128x160)', ext='avi',
                calidades=['128x160 · 16 fps'], defecto='128x160 · 16 fps'),
}


# ---------------------------------------------------------------- progreso
def hooks_gui(cola):
    """Crea los hooks de yt-dlp que publican eventos en la cola de la GUI."""
    estado = {'titulo': False, 'pp_ult': None}

    def log(m, t='info'):
        cola.put(('log', m, t))

    def progreso(d):
        if d['status'] == 'downloading':
            if not estado['titulo']:
                info = d.get('info_dict') or {}
                t = info.get('title') or Path(d.get('filename') or '').stem
                if t:
                    log('♪ ' + str(t)[:90], 'titulo')
                    estado['titulo'] = True
            total = d.get('total_bytes') or d.get('total_bytes_estimate') or 0
            done = d.get('downloaded_bytes', 0)
            vel = d.get('speed')
            eta = d.get('eta')
            if total:
                pct = done / total * 100
                texto = f'{pct:5.1f}% · {fmt_tam(done)} / {fmt_tam(total)}'
                if vel:
                    texto += f' · {fmt_tam(vel)}/s'
                if eta is not None:
                    texto += f' · quedan {fmt_tiem(eta)}'
                cola.put(('prog', pct, texto))
            else:
                v = f'{fmt_tam(vel)}/s' if vel else ''
                cola.put(('prog', None, f'{fmt_tam(done)} · {v}'))
        elif d['status'] == 'finished':
            estado['pp_ult'] = None
            # v2.12: recordar la calidad REAL que YouTube entrego (el
            # formato elegido puede ser mas bajo que el pedido). Solo se
            # acepta si trae bitrate: la miniatura no lo trae y no debe
            # machacar el valor.
            inf = d.get('info_dict') or {}
            abr = inf.get('abr') or inf.get('tbr')
            if isinstance(abr, (int, float)) and abr > 0:
                _FUENTE['abr'] = float(abr)
            cola.put(('log', 'Descarga recibida. Procesando...', 'gris'))
            cola.put(('prog', 0, 'Procesando...'))

    def postproceso(d):
        if d['status'] == 'started':
            nom = (d.get('postprocessor_name')
                   or d.get('postprocessor') or 'Postproceso')
            if nom == estado['pp_ult']:
                return  # yt-dlp a veces anuncia el mismo paso dos veces
            estado['pp_ult'] = nom
            texto = NOMBRES_PP.get(nom, nom) + '...'
            # v2.12: los pasos internos solo se ven en la barra de
            # progreso; el registro se queda con lo importante
            cola.put(('prog', None, texto))

    return progreso, postproceso


def texto_calidad(clave, calidad_arg):
    """Sufijo del mensaje final: ¿se consiguio la calidad pedida?
    Compara el bitrate del formato que YouTube entrego (_FUENTE, que
    rellena el hook de progreso) con la calidad seleccionada. Solo
    aplica a los formatos con bitrate: FLAC/WAV no tienen 'calidad'
    que comparar y el AVI es video. Si no se pudo saber la fuente,
    no se anade nada (mejor callar que inventar)."""
    estado, fuente, pedida = _veredicto_calidad(clave, calidad_arg)
    if estado == 'baja':
        return ('  ·  calidad algo más baja: YouTube solo ofrecía ~'
                f'{int(round(fuente))}k de {pedida}k')
    if estado == 'ok':
        return f'  ·  {clave} {pedida}k (calidad seleccionada)'
    return ''


def _veredicto_calidad(clave, calidad_arg):
    """v2.14: separa el juicio del texto. Devuelve (estado, fuente,
    pedida) con estado en:
      'ok'   -> la fuente entregada alcanza (o casi) la calidad pedida
      'baja' -> YouTube solo ofrecio una fuente claramente mas baja
      ''     -> no se puede juzgar (formato sin bitrate o falta el dato)"""
    if clave not in ('AAC', 'MP3', 'WMA'):
        return '', None, 0
    try:
        pedida = int(re.sub(r'[^0-9]', '', str(calidad_arg)))
    except ValueError:
        return '', None, 0
    if pedida <= 0:
        return '', None, 0
    fuente = _FUENTE.get('abr')
    if not fuente:
        return '', None, pedida
    if fuente < pedida * 0.9:
        return 'baja', float(fuente), pedida
    return 'ok', float(fuente), pedida


def _reemplazar_archivo(viejo, nuevo, final):
    """v2.14: sustituye la descarga vieja por la del reintento. Nunca
    levanta: si algo falla se conserva la vieja (no se pierde nada).
    Devuelve True si el reemplazo salio (usar 'final')."""
    try:
        if viejo.exists():
            viejo.unlink()
        shutil.move(str(nuevo), str(final))
        return True
    except OSError:
        try:
            if nuevo.exists():
                nuevo.unlink()
        except OSError:
            pass
        return False


def reintento_calidad(self, url, clave, calidad_arg, embeber, destino,
                      archivo, cola):
    """v2.14: si la cancion quedo con una calidad mas baja que la
    seleccionada, pregunta al usuario que hacer:
      - Reintentar: baja otra vez por otras vias (combo android_vr/
        android/ios, que a veces tiene mejores fuentes) a una carpeta
        temporal y se queda con la MEJOR de las dos descargas. Si el
        reintento falla, la primera no se toca.
      - Conservar: deja la descarga tal cual.
    Devuelve la ruta final (la misma o la mejorada)."""
    def log(m, t='info'):
        cola.put(('log', m, t))

    estado, fuente1, pedida = _veredicto_calidad(clave, calidad_arg)
    if estado != 'baja' or not archivo:
        return archivo
    resp = queue.Queue()
    cola.put(('preguntar', 'MusikALAN — calidad más baja',
              f'«{archivo.stem[:60]}» se descargó con una fuente de '
              f'~{int(round(fuente1))}k en vez de los {pedida}k '
              'seleccionados.\n\n'
              '¿Lo intento de nuevo por si ahora YouTube ofrece la '
              'calidad seleccionada?\n\n'
              '  SÍ  →  reintentar y quedarse con la mejor\n'
              '  NO  →  conservar esta descarga', resp))
    try:
        quiere = bool(resp.get(timeout=600))
    except queue.Empty:
        quiere = False
    if not quiere:
        log('Se conserva la descarga con la calidad conseguida.', 'gris')
        return archivo
    log('↻ Reintentando por otras vías para buscar la calidad '
        f'seleccionada ({pedida}k)...', 'info')
    tmp = destino / '.musikalan_reintento'
    try:
        tmp.mkdir(parents=True, exist_ok=True)
    except OSError as e:
        log('No se pudo crear la carpeta temporal del reintento: '
            + str(e), 'aviso')
        return archivo
    _ANTI_BOT['combo'] = 1    # android_vr/android/ios: inventario distinto
    try:
        try:
            archivo2 = self._descargar_una(url, clave, calidad_arg,
                                           embeber, tmp, cola)
        except Exception as e:
            if _es_bloqueo_bot(str(e)):
                log('El reintento chocó con la verificación anti-bot de '
                    'YouTube. Se conserva la descarga anterior.', 'aviso')
                log('Consejo: espera unos minutos y vuelve a '
                    'descargar, o prueba con otra red (el wifi de '
                    'casa): con la red limpia suele salir la calidad '
                    'buena.', 'gris')
            else:
                log('El reintento falló: '
                    + str(self._msg_error(e))[:120], 'aviso')
                log('Se conserva la descarga anterior.', 'gris')
            return archivo
        if not (archivo2 and Path(archivo2).exists()):
            log('El reintento no produjo archivo; se conserva la '
                'descarga anterior.', 'aviso')
            return archivo
        archivo2 = Path(archivo2)
        fuente2 = _FUENTE.get('abr') or 0.0
        final = destino / archivo2.name
        if fuente2 >= pedida * 0.9:
            if _reemplazar_archivo(archivo, archivo2, final):
                log(f'✔ ¡Ahora sí!  {final.name}'
                    f'{texto_calidad(clave, calidad_arg)}', 'ok')
            else:
                log('No se pudo reemplazar el archivo; se conserva la '
                    'descarga anterior.', 'aviso')
            return final if final.exists() else archivo
        if fuente2 > fuente1 * 1.05:
            if _reemplazar_archivo(archivo, archivo2, final):
                log(f'✔ Mejoró a ~{int(round(fuente2))}k, pero YouTube '
                    f'no tiene {pedida}k ahora; se quedó con la mejor.',
                    'aviso')
            else:
                log('No se pudo reemplazar el archivo; se conserva la '
                    'descarga anterior.', 'aviso')
            return final if final.exists() else archivo
        try:
            archivo2.unlink()
        except OSError:
            pass
        log(f'YouTube sigue sin ofrecer {pedida}k; se conserva la '
            f'descarga (~{int(round(fuente1))}k).', 'gris')
        return archivo
    finally:
        _ANTI_BOT['combo'] = 0
        shutil.rmtree(tmp, ignore_errors=True)


# ------------------------------------------- anti-bloqueo de YouTube (v2.9)
# Cuando YouTube desconfía de una red (wifi compartido, datos móviles, VPN
# o muchas descargas seguidas) responde a los clientes web con "Sign in to
# confirm you're not a bot" o HTTP 429. Defensa en capas:
#   1) Por defecto los formatos se piden con los clientes de las APPS
#      móviles (android/ios/mweb), que en la mayoría de las redes no pasan
#      por ese chequeo.
#   2) Si aun así YouTube insiste, la descarga se reintenta UNA vez sola
#      con el combo 2 (android_vr/android/ios, sin clientes web) tras una
#      pequeña pausa para dejar enfriar el 429.
#   3) Última línea (v2.29): el desplegable de cookies se RETIRÓ de la
#      ventana; si en ajustes.json quedó un navegador de una configuración
#      anterior, sus COOKIES se usan igualmente aquí en silencio (con
#      sesión abierta YouTube no pide verificación).
COMBOS_ANTI_BOT = (
    ('android', 'ios', 'mweb'),
    ('android_vr', 'android', 'ios'),
)
NAVEGADORES_COOKIES = ('firefox', 'chrome', 'edge', 'brave', 'opera',
                       'vivaldi')
_ANTI_BOT = {'combo': 0}      # combo en curso (dict mutable = global)


def _anti_bot(o):
    """Inyecta en las opciones de yt-dlp la vía anti-bloqueo en curso."""
    combo = _ANTI_BOT['combo']
    if combo >= 0:
        o['extractor_args'] = {'youtube': {'player_client':
                              list(COMBOS_ANTI_BOT[combo])}}
        o['forceipv4'] = True
    # v2.15: combo -1 = vía clásica de la v2.8: clientes por defecto de
    # yt-dlp, sin forzar clientes móviles ni IPv4 (las cookies, si el
    # usuario las eligió, se siguen usando: son decisión explícita suya).
    navegador = str(AJUSTES.get('cookies', '') or '').strip().lower()
    if navegador in NAVEGADORES_COOKIES:
        o['cookiesfrombrowser'] = (navegador,)
    return o


def _es_bloqueo_bot(texto):
    """True si el error de yt-dlp es el chequeo anti-bot o un 429."""
    t = (texto or '').lower()
    return ('not a bot' in t or 'sign in to confirm' in t
            or 'too many requests' in t or 'http error 429' in t
            or ' error 429' in t)


# v2.32: la refactorizacion de la v2.17 PERDIO esta funcion (introducida
# en la v2.15) pero dejo sus 4 llamadas vivas: cualquier error normal de
# descarga (red, formato no disponible...) reventaba con NameError justo
# en el except, la escalera de reintentos nunca llegaba a probar la via
# siguiente y el usuario veia «Error inesperado (NameError)» en vez del
# fallo de verdad (y los videos con restriccion de edad, mal avisados).
# Restaurada tal cual la escribio la v2.15.
def _es_restriccion_edad(texto):
    """v2.15: True si el error indica que el video tiene restricción de
    edad. El mensaje de YouTube es parecido al del chequeo anti-bot
    ('Sign in to confirm your age'), pero la solución es distinta:
    reintentar por otras vías NO sirve (ninguna vía anónima pasa el
    control de edad); hay que usar cookies con sesión abierta o, como
    pide la app, buscar otra versión del video sin la restricción."""
    t = (texto or '').lower()
    return ('confirm your age' in t or 'age-restricted' in t
            or 'age restricted' in t
            or 'inappropriate for some users' in t)


# ------------------------------------------------- selección estricta de calidad (v2.17)
def _selector_formato_estricto(nombre_fmt, calidad_kbps, es_wma=False, intento=0):
    """
    Construye el selector de formato de yt-dlp para exigir calidad mínima.
    
    Ahora usa selectores progresivos según el intento:
    - intento 0: bestaudio[abr>=X]     (exige calidad exacta o superior)
    - intento 1: bestaudio[abr>=X*0.95] (permite 5% menos)
    - intento 2: bestaudio[abr>=X*0.85] (permite 15% menos)
    - intento 3+: bestaudio/best          (lo mejor disponible)
    """
    if nombre_fmt in ('FLAC', 'WAV', 'AVI'):
        return 'bestaudio/best'  # sin pérdida o video, no aplica bitrate
    
    # Para WMA, la calidad se aplica en la conversión FFmpeg, no en la descarga
    if es_wma:
        return 'bestaudio/best'
    
    kbps = int(calidad_kbps)
    # Selectores progresivos: cada intento es más permisivo
    if intento == 0:
        # Intento 1: exigir calidad exacta o superior (sin tolerancia)
        return f'bestaudio[abr>={kbps}]'
    elif intento == 1:
        # Intento 2: permitir 5% menos
        return f'bestaudio[abr>={int(kbps * 0.95)}]'
    elif intento == 2:
        # Intento 3: permitir 15% menos
        return f'bestaudio[abr>={int(kbps * 0.85)}]'
    else:
        # Intento 4+: lo mejor disponible (fallback final)
        return 'bestaudio/best'


def _verificar_calidad_descargada(archivo, calidad_pedida_kbps, cola):
    """
    Verifica la calidad real del archivo descargado usando ffprobe.
    Retorna (ok, bitrate_real_kbps) donde ok=True si cumple o supera lo pedido.
    """
    if not archivo or not archivo.exists() or FFPROBE is None:
        return False, 0
    
    try:
        r = subprocess.run(
            [str(FFPROBE), '-v', 'error', '-show_entries',
             'format=bit_rate', '-of', 'json', str(archivo)],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, encoding='utf-8', errors='replace', timeout=15)
        datos = json.loads(r.stdout or '{}').get('format', {})
        bitrate = int(float(datos.get('bit_rate') or 0) / 1000)
        # Verificación estricta: 95% de tolerancia (antes 10%)
        return bitrate >= int(calidad_pedida_kbps * 0.95), bitrate
    except Exception:
        return False, 0


# ------------------------------------------------- escalera de reintentos
# v2.15: si una descarga suelta falla, se prueba automáticamente por
# varias vías (siempre pidiendo la calidad seleccionada) antes de dar el
# fallo por definitivo:
#   1) la vía clásica de la v2.8: clientes por defecto de yt-dlp
#   2) los clientes móviles de la v2.9: android/ios/mweb
#   3) la vía sin clientes web de la v2.9: android_vr/android/ios
# Si YouTube pide confirmación (bot/429) se pasa a la vía siguiente. Si
# el video tiene restricción de edad, la escalera se corta: ninguna vía
# anónima la pasa.
ESCALERA_VIAS = (
    (-1, 'la vía clásica (como la v2.8)'),
    (0, 'los clientes móviles (android/ios)'),
    (1, 'la vía interna alternativa (android_vr)'),
)


def descarga_con_escalera(self, url, clave, calidad_arg, embeber, destino,
                          cola):
    """v2.15: intenta la descarga por las vías de ESCALERA_VIAS en orden
    hasta que una salga, siempre pidiendo la calidad seleccionada.
    Devuelve (archivo|None, clase|None, mensaje) donde clase None =
    éxito, 'edad' = restricción de edad, 'bot' = YouTube pidió
    verificación por todas las vías, 'otro' = fallo normal."""
    def log(m, t='info'):
        cola.put(('log', m, t))

    ultimo = ''
    try:
        for i, (modo, nombre) in enumerate(ESCALERA_VIAS):
            if i:
                time.sleep(3)   # respiro entre vías (dejar enfriar el 429)
            _ANTI_BOT['combo'] = modo
            siguiente = (ESCALERA_VIAS[i + 1][1]
                         if i + 1 < len(ESCALERA_VIAS) else None)
            try:
                archivo = self._descargar_una(url, clave, calidad_arg,
                                              embeber, destino, cola)
                if archivo and Path(archivo).exists():
                    return archivo, None, ''
                ultimo = 'el archivo final no apareció donde se esperaba'
            except Exception as e:
                ultimo = str(e).strip() or type(e).__name__
                if _es_restriccion_edad(ultimo):
                    return None, 'edad', ultimo
                if siguiente:
                    motivo = ('YouTube pidió confirmación'
                              if _es_bloqueo_bot(ultimo)
                              else 'Falló por ' + nombre)
                    log(motivo + '; probando por ' + siguiente + '...',
                        'aviso')
            else:
                if siguiente:
                    log('No salió por ' + nombre + '; probando por '
                        + siguiente + '...', 'aviso')
        return None, ('bot' if _es_bloqueo_bot(ultimo) else 'otro'), ultimo
    finally:
        _ANTI_BOT['combo'] = 0


# ---------------------------------------------------------------- opciones
def opts_base(carpeta, cola):
    progreso, postproceso = hooks_gui(cola)
    o = {
        'outtmpl': str(carpeta / '%(title)s.%(ext)s'),
        'quiet': True,
        'no_warnings': True,
        'noprogress': True,
        'noplaylist': True,
        'ignoreerrors': False,
        'retries': 10,
        'fragment_retries': 10,
        'socket_timeout': 30,
        'concurrent_fragment_downloads': 4,
        'windowsfilenames': True,
        'overwrites': False,
        'logger': REGISTRO,
        'progress_hooks': [progreso],
        'postprocessor_hooks': [postproceso],
    }
    if FFMPEG:
        o['ffmpeg_location'] = str(FFMPEG.parent)
    _anti_bot(o)
    return o


def convertir_ffmpeg(cmd, etiqueta, cola):
    """Ejecuta FFmpeg (lista de argumentos, sin shell) con marquee."""
    cola.put(('prog', None, etiqueta))

    def log(m, t='info'):
        cola.put(('log', m, t))

    try:
        p = subprocess.run(cmd, stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, text=True,
                           encoding='utf-8', errors='replace')
    except FileNotFoundError:
        p = None
    if p is None or p.returncode != 0:
        log('✖ FFmpeg devolvió un error:', 'error')
        if p is not None:
            for ln in (p.stderr or '').strip().splitlines()[-4:]:
                log('   ' + ln[:180], 'gris')
        cola.put(('prog', 0, ''))
        return False
    return True


def archivo_final(info, carpeta, ext):
    """Localiza el archivo resultante (yt-dlp lo reporta; fallback: más nuevo)."""
    try:
        for d in (info.get('requested_downloads') or []):
            f = d.get('filepath')
            if f:
                return Path(f)
    except Exception:
        pass
    cand = sorted(carpeta.glob('*.' + ext),
                  key=lambda p: p.stat().st_mtime, reverse=True)
    return cand[0] if cand else None


def limpiar_miniaturas(carpeta, archivo):
    """Borra miniaturas sueltas que EmbedThumbnail dejara sin incrustar."""
    for ext in ('.webp', '.jpg', '.jpeg', '.png'):
        t = archivo.with_suffix(ext)
        if t.exists():
            try:
                t.unlink()
            except OSError:
                pass


def _miniatura_bytes(carpeta, archivo):
    """Lee los bytes de la miniatura que yt-dlp dejo junto al archivo final."""
    if not archivo:
        return None
    for ext in ('.jpg', '.jpeg', '.webp', '.png'):
        t = archivo.with_suffix(ext)
        if t.exists():
            try:
                return t.read_bytes()
            except OSError:
                pass
    return None


def _es_jpg(datos):
    return bool(datos) and datos[:3] == b'\xff\xd8\xff'


def _a_jpg(datos):
    """Convierte los bytes de una imagen (webp/png/...) a JPEG con FFmpeg.

    Los reproductores baratos (tipo sheiju) suelen leer solo JPEG: la
    miniatura de YouTube viene en WebP y EmbedThumbnail de yt-dlp la
    convierte a PNG ("PNG is preferred since JPEG is lossy"), asi que
    aqui nos aseguramos nosotros de que acabe en JPEG."""
    if not datos or not FFMPEG:
        return None
    base = Path(tempfile.gettempdir()) / ('musikalan_caratula_%d' % os.getpid())
    origen, destino = base.with_suffix('.orig'), base.with_suffix('.jpg')
    try:
        origen.write_bytes(datos)
        r = subprocess.run(
            [str(FFMPEG), '-y', '-loglevel', 'error', '-i', str(origen),
             '-q:v', '2', str(destino)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if r.returncode == 0 and destino.exists():
            jpg = destino.read_bytes()
            if _es_jpg(jpg):
                return jpg
    except Exception:
        pass
    finally:
        for f in (origen, destino):
            try:
                f.unlink()
            except OSError:
                pass
    return None


def _wm_picture(jpg, descripcion=''):
    """Empaqueta unos bytes JPEG en el atributo WM/Picture del contenedor
    ASF (tipo 3 = portada frontal), como hacia el script antiguo."""
    def u16(s):
        return str(s).encode('utf-16-le') + b'\x00\x00'

    mime = u16('image/jpeg')
    desc = u16(descripcion)
    return (b'\x03' + len(mime).to_bytes(4, 'little') + mime
            + len(desc).to_bytes(4, 'little') + desc + jpg)


def _moov_primero(ruta):
    """True si el atomo 'moov' esta ANTES que 'mdat' entre las cajas
    top-level del MP4/M4A (el orden 'faststart' de iTunes). Solo lee
    la cabecera (4 MB) con un pase de tamanos: no carga el archivo."""
    try:
        with open(ruta, 'rb') as fh:
            cab = fh.read(4 << 20)
    except OSError:
        return False
    pos, fin = 0, len(cab)
    while pos + 8 <= fin:
        tipo = cab[pos + 4:pos + 8]
        if tipo in (b'moov', b'mdat'):
            return tipo == b'moov'
        size = int.from_bytes(cab[pos:pos + 4], 'big')
        if size == 1:                       # largesize de 64 bits
            if pos + 16 > fin:
                return False
            size = int.from_bytes(cab[pos + 8:pos + 16], 'big')
            if size < 16:
                return False
        elif size < 8:                      # caja rota o EOF
            return False
        pos += size
    return False


def _moov_al_principio(p):
    """v2.8: deja el atomo moov (que lleva las etiquetas) al PRINCIPIO
    del .m4a, como hace iTunes ('faststart').

    FFmpeg escribe el M4A con moov AL FINAL, detras de todo el audio
    (mdat). El MP3 de referencia que el reproductor del usuario si lee
    lleva su ID3v2 al inicio del archivo, y los reproductores baratos
    suelen buscar las etiquetas escaneando solo la cabecera del
    archivo: por eso mostraban 'unknown' aunque el M4A estuviera
    perfectamente etiquetado (atoms ilst estandar, verificado en
    v2.7). Con -movflags +faststart el moov entero (y dentro
    moov.udta.meta.ilst con titulo/artista/album/covr) pasa delante
    del mdat SIN recodificar nada (-c copy). Si algo falla se devuelve
    False y el archivo queda como estaba: esto nunca debe romper la
    descarga ni las etiquetas ya escritas."""
    if not FFMPEG or _moov_primero(p):
        return False
    tmp = p.with_name(p.stem + '.faststart.m4a')
    try:
        r = subprocess.run(
            [str(FFMPEG), '-y', '-loglevel', 'error', '-i', str(p),
             '-map', '0', '-c', 'copy', '-movflags', '+faststart',
             str(tmp)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if (r.returncode == 0 and tmp.exists()
                and _moov_primero(tmp)
                and tmp.stat().st_size * 100
                >= p.stat().st_size * 90):
            os.replace(tmp, p)
            return True
    except Exception:
        pass
    finally:
        try:
            tmp.unlink()
        except OSError:
            pass
    return False


# --------------------------------------------------- ID3 dentro del M4A
# v2.16: el Shenju YP3 muestra bien las etiquetas de los MP3 (ID3v2.4 +
# UTF-16 con BOM, verificado con el MP3 de referencia de Snaptube), pero
# ignora los atomos MP4 estandar del .m4a (probado en v2.7 con ilst
# correctos y en v2.8 con moov al principio: seguia mostrando 'unknown').
# La solucion que pide el usuario es guardar los datos del M4A EXACTO
# igual que en el MP3: el mismo tag ID3. Un ID3 crudo antes de 'ftyp' no
# vale (probado: el firmware exige que el archivo EMPIECE con una caja
# MP4 valida y daba "error" sin reproducir nada), asi que el tag va
# DENTRO de una caja 'free' delante del archivo: free(ID3) -> ftyp ->
# moov -> mdat. La caja 'free' la salta cualquier parser MP4, el archivo
# sigue siendo 100% legal, y los bytes 'ID3' quedan desde el offset 8,
# por si el firmware busca el tag escaneando la cabecera como hace con
# los MP3. Al mover bytes al principio hay que reajustar las tablas
# stco/co64 (offsets absolutos de los chunks de audio) o el audio deja
# de encontrarse.
_CONTENEDORES_MP4 = (b'moov', b'trak', b'mdia', b'minf', b'stbl')


def _parchear_offsets_mp4(datos, base, fin, delta):
    """Suma `delta` a cada offset de las tablas stco/co64 que cuelgan del
    rango [base, fin) de un MP4/M4A en memoria (bytearray). Devuelve el
    numero de tablas parcheadas. Solo entra en las cajas contenedor
    (moov/trak/mdia/minf/stbl): nunca toca el mdat, donde el audio crudo
    podria 'parecer' una caja por casualidad."""
    n, pos = 0, base
    while pos + 8 <= fin:
        size = int.from_bytes(datos[pos:pos + 4], 'big')
        tipo = bytes(datos[pos + 4:pos + 8])
        if size == 1:                       # largesize de 64 bits
            if pos + 16 > fin:
                return n
            size = int.from_bytes(datos[pos + 8:pos + 16], 'big')
            if size < 16:
                return n
        elif size < 8:                      # caja rota o EOF
            return n
        if tipo in _CONTENEDORES_MP4:
            n += _parchear_offsets_mp4(datos, pos + 8,
                                       min(pos + size, fin), delta)
        elif tipo == b'stco':
            count = int.from_bytes(datos[pos + 12:pos + 16], 'big')
            p2 = pos + 16
            if count and pos + 16 + count * 4 <= fin:
                for _ in range(count):
                    off = int.from_bytes(datos[p2:p2 + 4], 'big') + delta
                    datos[p2:p2 + 4] = off.to_bytes(4, 'big')
                    p2 += 4
                n += 1
        elif tipo == b'co64':
            count = int.from_bytes(datos[pos + 12:pos + 16], 'big')
            p2 = pos + 16
            if count and pos + 16 + count * 8 <= fin:
                for _ in range(count):
                    off = int.from_bytes(datos[p2:p2 + 8], 'big') + delta
                    datos[p2:p2 + 8] = off.to_bytes(8, 'big')
                    p2 += 8
                n += 1
        pos += size
    return n


def _valida_m4a(ruta):
    """True si `ruta` sigue siendo un M4A legible despues de tocarlo:
    mutagen debe abrirlo (ftyp/moov intactos) y FFmpeg demuxear el audio
    entero con -c copy (prueba que los offsets stco/co64 apuntan bien).
    Nunca levanta."""
    try:
        from mutagen.mp4 import MP4
        MP4(str(ruta))
    except Exception:
        return False
    if FFMPEG:
        try:
            r = subprocess.run(
                [str(FFMPEG), '-v', 'error', '-i', str(ruta), '-map',
                 '0:a', '-c', 'copy', '-f', 'null', '-'],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                timeout=120)
            if r.returncode != 0:
                return False
        except Exception:
            return False
    return True


def _quitar_free_id3(p):
    """v2.16: si el .m4a empieza con NUESTRA caja 'free' que envuelve el
    ID3 (marca: payload arrancando con los bytes 'ID3'), la quita y resta
    su tamano a las tablas stco/co64. Asi reetiquetar un archivo no
    acumula cajas. Devuelve True si se quito algo; si cualquier paso
    falla deja el archivo tal cual (con su ID3 viejo, que sigue siendo
    valido)."""
    try:
        datos = bytearray(p.read_bytes())
        if len(datos) < 24:
            return False
        if bytes(datos[4:8]) != b'free' or bytes(datos[8:11]) != b'ID3':
            return False
        tam = int.from_bytes(datos[:4], 'big')
        if tam < 18 or tam > len(datos) - 8:
            return False
        resto = bytearray(datos[tam:])
        _parchear_offsets_mp4(resto, 0, len(resto), -tam)
        tmp = p.with_name(p.stem + '.sinid3.m4a')
        tmp.write_bytes(bytes(resto))
        if _valida_m4a(tmp):
            os.replace(tmp, p)
            return True
        try:
            tmp.unlink()
        except OSError:
            pass
        return False
    except Exception:
        return False


def _id3_bytes_como_mp3(titulo, artista, album, fecha, dur, url, portada):
    """v2.16: serializa un tag ID3v2.4 IDENTICO al que llevan los MP3
    (mismos frames TIT2/TPE1/TPE2/TALB/TDRC/TLEN/COMM/APIC, encoding=1
    UTF-16 con BOM, APIC con mime 'image/jpg', tipo 3 = COVER_FRONT y
    desc 'attached picture', JPEG real) y devuelve SOLO sus bytes
    exactos (cabecera de 10 + payload), listos para incrustar en el
    .m4a. Sin datos suficientes devuelve None."""
    from mutagen.id3 import (APIC, COMM, ID3, TALB, TDRC, TIT2, TLEN,
                             TPE1, TPE2)
    try:
        tags = ID3()
        if titulo:
            tags.setall('TIT2', [TIT2(encoding=1, text=[titulo])])
        if artista:
            tags.setall('TPE1', [TPE1(encoding=1, text=[artista])])
            tags.setall('TPE2', [TPE2(encoding=1, text=[artista])])
        if album:
            tags.setall('TALB', [TALB(encoding=1, text=[album])])
        if fecha:
            tags.setall('TDRC', [TDRC(encoding=1, text=[fecha])])
        if dur:
            try:
                tags.setall('TLEN', [TLEN(encoding=0, text=[
                    str(int(float(dur) * 1000))])])
            except (TypeError, ValueError):
                pass
        if url:
            tags.setall('COMM', [COMM(encoding=1, lang='eng', desc='',
                                      text=[url])])
        datos = portada
        if datos and not _es_jpg(datos):
            datos = _a_jpg(datos)
        if datos:
            tags.setall('APIC', [APIC(encoding=1, mime='image/jpg',
                                      type=3, desc='attached picture',
                                      data=datos)])
        if not list(tags.keys()):
            return None
        tmp = Path(tempfile.gettempdir()) / (
            'musikalan_id3_%d.mp3' % os.getpid())
        try:
            tags.save(str(tmp), v1=0, v2_version=4)
            data = tmp.read_bytes()
            if data[:3] != b'ID3':
                return None
            b = data[6:10]          # tamano syncsafe (7 bits por byte)
            tam = (((b[0] & 0x7F) << 21) | ((b[1] & 0x7F) << 14)
                   | ((b[2] & 0x7F) << 7) | (b[3] & 0x7F))
            if tam <= 0 or 10 + tam > len(data):
                return None
            return data[:10 + tam]
        finally:
            try:
                tmp.unlink()
            except OSError:
                pass
    except Exception:
        return None


def _anteponer_id3_m4a(p, bloque):
    """v2.16: antepone al .m4a la caja 'free' con el ID3 dentro,
    reajustando antes las tablas stco/co64 (+tamano de la caja). El
    resultado se valida (mutagen + demux de FFmpeg) ANTES de reemplazar
    el archivo: si algo falla, el .m4a queda como estaba (con sus
    atomos ilst) y nunca se rompe la descarga. True si se escribio."""
    if not bloque:
        return False
    try:
        caja = (len(bloque) + 8).to_bytes(4, 'big') + b'free' + bloque
        datos = bytearray(p.read_bytes())
        if len(datos) < 32 or bytes(datos[4:8]) != b'ftyp':
            return False
        if _parchear_offsets_mp4(datos, 0, len(datos), len(caja)) <= 0:
            return False
        tmp = p.with_name(p.stem + '.conid3.m4a')
        try:
            tmp.write_bytes(bytes(caja) + bytes(datos))
            if _valida_m4a(tmp):
                os.replace(tmp, p)
                return True
        finally:
            try:
                tmp.unlink()
            except OSError:
                pass
        return False
    except Exception:
        return False


# ---------------------------------------------------------------- etiquetas
def _artista_limpio(info):
    """Nombre del artista legible para reproductores.

    Los canales automaticos de musica de YouTube se llaman 'X - Topic';
    ese sufijo sobra cuando se ve en la pantalla de un reproductor."""
    a = (info.get('artist') or info.get('creator')
         or info.get('uploader') or info.get('channel') or '')
    a = str(a).strip()
    a = re.sub(r'\s*-\s*Topic\s*$', '', a, flags=re.I).strip()
    return a


def _album_de(info):
    """Album para el archivo final.

    yt-dlp solo escribe album si el propio video lo trae (casi nunca):
    por eso los reproductores mostraban 'album desconocido'. Orden de
    preferencia: album real -> nombre de la playlist -> artista."""
    for clave in ('album', 'playlist_title'):
        v = str(info.get(clave) or '').strip()
        if v:
            return v
    return _artista_limpio(info) or 'YouTube'


def aplicar_tags(info, archivo, log=None, caratula=None):
    """Escribe con mutagen las etiquetas del archivo final.

    Garantiza que TODOS los reproductores muestren artista y album,
    aunque FFmpegMetadata de yt-dlp no los haya escrito. Cada formato
    con SU forma estandar:
      · MP3: ID3v2.4 con textos UTF-16 (encoding=1) y APIC(mime
        'image/jpg', tipo 3, desc 'attached picture'), calcado del
        MP3 de referencia que el reproductor del usuario muestra
        bien. El pase antiguo usaba encoding=3 (UTF-8) dentro de un
        tag v2.3: fuera de especificacion, y los reproductores
        baratos descartaban la etiqueta ENTERA (ni artista, ni
        album, ni portada).
      · M4A: atomos MP4 estandar (©nam/©ART/aART/©alb/©day/©cmt) y
        covr en JPEG, como iTunes; ademas (v2.8) el atomo moov queda
        AL PRINCIPIO del archivo (faststart): ffmpeg lo escribe al
        final y los reproductores baratos solo escanean la cabecera,
        por eso mostraban 'unknown' aunque las etiquetas estuvieran.
        Y desde la v2.16 TAMBIEN el mismo tag ID3v2.4 que llevan los
        MP3 (textos UTF-16 con BOM + APIC JPEG) dentro de una caja
        'free' delante de todo (free -> ftyp -> moov -> mdat), con los
        offsets stco/co64 reajustados: el Shenju ignora los atomos MP4
        pero lee el ID3 como en los MP3 que si muestra. La caja se
        valida (mutagen + demux de FFmpeg) antes de reemplazar; si
        algo falla el archivo queda solo con los atomos ilst.
      · WAV: ID3 dentro del RIFF (mutagen.wave), igual que el MP3,
        mas APIC con la caratula (nuevo en v2.7).
      · FLAC: Vorbis comments + Picture en JPEG.
      · WMA: ASF Title/Author/WM/AlbumTitle/WM/AuthorURL + WM/Picture.
      · la caratula SIEMPRE acaba en JPEG y se escribe AQUI con
        mutagen: desde v2.7 EmbedThumbnail ya no toca la caratula
        (su metodo cambia entre versiones de yt-dlp y alguna
        conversion suya dejaba PNG/WebP que los reproductores
        baratos no leen);
      · el comentario guarda la URL del video (como el script antiguo).
    `caratula` son los bytes de la miniatura descargada (opcional)."""
    try:
        p = Path(archivo)
        if not p.exists():
            return
        artista = _artista_limpio(info)
        album = _album_de(info)
        titulo = str(info.get('track') or info.get('title') or '').strip()
        fecha = str(info.get('release_year') or '')
        if not fecha:
            fecha = str(info.get('upload_date') or '')
            if len(fecha) == 8 and fecha.isdigit():
                fecha = fecha[:4]
        url = str(info.get('webpage_url') or '').strip()
        if caratula and not _es_jpg(caratula):
            caratula = _a_jpg(caratula)
        ext = p.suffix.lower()
        if ext == '.m4a':
            # v2.16: si el archivo ya lleva la caja free(ID3) de una
            # etiquetada anterior, se quita primero (restaurando offsets)
            # para no acumular cajas al reetiquetar.
            _quitar_free_id3(p)
            # v2.8: ANTES de etiquetar, moov (titulo/artista/album/covr)
            # al principio del archivo; mutagen conserva ese orden.
            if _moov_al_principio(p) and log:
                log('M4A reordenado: etiquetas al inicio (faststart, '
                    'como iTunes)', 'gris')
            from mutagen.mp4 import MP4, MP4Cover
            m = MP4(str(p))
            if titulo:
                m['\xa9nam'] = [titulo]
            if artista:
                m['\xa9ART'] = [artista]
                m['aART'] = [artista]
            if album:
                m['\xa9alb'] = [album]
            if fecha:
                m['\xa9day'] = [fecha]
            if url:
                m['\xa9cmt'] = [url]
            # -- caratula: desde v2.7 la escribe SIEMPRE este pase con
            #    mutagen (EmbedThumbnail ya no participa). Atomo
            #    estandar 'covr' (sin el prefijo (c)); en mutagen
            #    moderno escribir '\xa9covr' lanza TypeError.
            viejas = m.get('covr') or m.get('\xa9covr') or []
            portada_final = None
            if not viejas:
                if caratula:
                    m['covr'] = [MP4Cover(caratula, MP4Cover.FORMAT_JPEG)]
                    portada_final = caratula
            elif all(c.imageformat != MP4Cover.FORMAT_JPEG
                     for c in viejas):
                nueva = _a_jpg(bytes(viejas[0])) or caratula
                if nueva:
                    m['covr'] = [MP4Cover(nueva, MP4Cover.FORMAT_JPEG)]
                    m.pop('\xa9covr', None)
                    portada_final = nueva
            elif m.get('\xa9covr'):
                m['covr'] = viejas
                m.pop('\xa9covr', None)
                portada_final = bytes(viejas[0])
            else:
                portada_final = bytes(viejas[0])
            m.save()
            # -- v2.16: el Shenju ignora los atomos ilst del M4A (probado
            #    en v2.7 con ilst correctos y en v2.8 con faststart) pero
            #    lee el ID3 de los MP3. Se guardan los datos EXACTO igual
            #    que en el MP3: el mismo tag ID3v2.4 (UTF-16 con BOM +
            #    APIC JPEG) dentro de una caja 'free' delante del archivo
            #    (free -> ftyp -> moov -> mdat), con los offsets
            #    stco/co64 reajustados. Un ID3 crudo antes de ftyp daba
            #    "error" en el firmware; la caja 'free' es 100% legal y
            #    cualquier parser la salta. Si la validacion falla, el
            #    archivo queda solo con los atomos ilst: nunca se rompe.
            dur = info.get('duration')
            bloque = _id3_bytes_como_mp3(titulo, artista, album, fecha,
                                         dur, url, portada_final)
            if bloque and _anteponer_id3_m4a(p, bloque) and log:
                log('Etiquetas ID3 (las mismas del MP3) añadidas al '
                    'inicio del M4A', 'gris')
        elif ext == '.mp3':
            # Formato EXACTO del MP3 de referencia (Snaptube, escrito por
            # FFmpeg/Lavf) que el reproductor del usuario SI muestra:
            #   ID3v2.4.0 + TIT2/TPE1/TALB/APIC en encoding=1 (UTF-16 con
            #   BOM) + APIC(mime 'image/jpg', tipo 3 = COVER_FRONT, desc
            #   'attached picture', JPEG real). El pase anterior escribia
            #   encoding=3 (UTF-8) dentro de un tag v2.3: fuera de
            #   especificacion, y los reproductores baratos descartaban
            #   la etiqueta entera (ni artista, ni album, ni portada).
            from mutagen.id3 import (APIC, COMM, ID3, TALB, TDRC, TIT2,
                                     TLEN, TPE1, TPE2)
            try:
                tags = ID3(str(p))
            except Exception:
                tags = ID3()
            if titulo:
                tags.setall('TIT2', [TIT2(encoding=1, text=[titulo])])
            if artista:
                tags.setall('TPE1', [TPE1(encoding=1, text=[artista])])
                tags.setall('TPE2', [TPE2(encoding=1, text=[artista])])
            if album:
                tags.setall('TALB', [TALB(encoding=1, text=[album])])
            if fecha:
                tags.setall('TDRC', [TDRC(encoding=1, text=[fecha])])
            dur = info.get('duration')
            if dur:
                try:
                    tags.setall('TLEN', [TLEN(encoding=0, text=[
                        str(int(float(dur) * 1000))])])
                except (TypeError, ValueError):
                    pass
            if url:
                tags.setall('COMM', [COMM(encoding=1, lang='eng',
                                          desc='', text=[url])])
            # Portada: mismas constantes del archivo de referencia.
            # Bytes: `caratula` o, si EmbedThumbnail ya incrusto algo,
            # los datos del APIC existente; siempre acabamos en JPEG.
            datos = caratula
            if not datos:
                apics = tags.getall('APIC')
                if apics:
                    datos = apics[0].data
            if datos and not _es_jpg(datos):
                datos = _a_jpg(datos)
            if datos:
                tags.setall('APIC', [APIC(encoding=1, mime='image/jpg',
                                          type=3, desc='attached picture',
                                          data=datos)])
            # v2.4 + UTF-16: la misma combinacion del archivo de
            # referencia (ID3v2.4.0 escrito por Lavf60.3.100).
            tags.save(str(p), v2_version=4)
        elif ext == '.wav':
            from mutagen.id3 import (APIC, COMM, TDRC, TIT2, TLEN, TPE1,
                                     TPE2, TALB)
            from mutagen.wave import WAVE
            w = WAVE(str(p))
            if w.tags is None:
                w.add_tags()
            # encoding=1 (UTF-16), misma regla que en MP3: los
            # reproductores baratos no parsean frames UTF-8.
            if titulo:
                w.tags.setall('TIT2', [TIT2(encoding=1, text=[titulo])])
            if artista:
                w.tags.setall('TPE1', [TPE1(encoding=1, text=[artista])])
                w.tags.setall('TPE2', [TPE2(encoding=1, text=[artista])])
            if album:
                w.tags.setall('TALB', [TALB(encoding=1, text=[album])])
            if fecha:
                w.tags.setall('TDRC', [TDRC(encoding=1, text=[fecha])])
            dur = info.get('duration')
            if dur:
                try:
                    w.tags.setall('TLEN', [TLEN(encoding=0, text=[
                        str(int(float(dur) * 1000))])])
                except (TypeError, ValueError):
                    pass
            if url:
                w.tags.setall('COMM', [COMM(encoding=1, lang='eng',
                                            desc='', text=[url])])
            # v2.7: caratula en el ID3 del WAV (mismas constantes que
            # el MP3 de referencia), para los reproductores que leen
            # el chunk 'id3 ' dentro del RIFF.
            datos = caratula
            if not datos:
                apics = w.tags.getall('APIC')
                if apics:
                    datos = apics[0].data
            if datos and not _es_jpg(datos):
                datos = _a_jpg(datos)
            if datos:
                w.tags.setall('APIC', [APIC(encoding=1, mime='image/jpg',
                                            type=3, desc='attached picture',
                                            data=datos)])
            w.save()
        elif ext == '.flac':
            from mutagen.flac import FLAC, Picture
            f = FLAC(str(p))
            if titulo:
                f['title'] = [titulo]
            if artista:
                f['artist'] = [artista]
                f['albumartist'] = [artista]
            if album:
                f['album'] = [album]
            if fecha:
                f['date'] = [fecha]
            if url:
                f['comment'] = [url]
            if not f.pictures:
                if caratula:
                    pic = Picture()
                    pic.mime, pic.type, pic.desc = 'image/jpeg', 3, 'Cover'
                    pic.data = caratula
                    f.add_picture(pic)
            elif all(pi.mime != 'image/jpeg' for pi in f.pictures):
                nueva = _a_jpg(f.pictures[0].data) or caratula
                if nueva:
                    for vieja in list(f.pictures):
                        f.remove_picture(vieja)
                    pic = Picture()
                    pic.mime, pic.type, pic.desc = 'image/jpeg', 3, 'Cover'
                    pic.data = nueva
                    f.add_picture(pic)
            f.save()
        elif ext == '.wma':
            from mutagen.asf import ASF, ASFByteArrayAttribute
            a = ASF(str(p))
            if titulo:
                a['Title'] = [titulo]
            if artista:
                a['Author'] = [artista]
                a['WM/AlbumArtist'] = [artista]
            if album:
                a['WM/AlbumTitle'] = [album]
            if fecha:
                a['WM/Year'] = [fecha]
            if url:
                a['Description'] = [url]
                a['WM/AuthorURL'] = [url]
            if caratula:
                a['WM/Picture'] = [ASFByteArrayAttribute(
                    _wm_picture(caratula, titulo or 'Cover'))]
            a.save()
        else:
            return
        if log:
            extra = ' · carátula JPEG' if caratula else ''
            log('Etiquetas escritas: artista «%s» · álbum «%s»%s'
                % (artista or '—', album or '—', extra), 'gris')
    except Exception as e:
        # las etiquetas no son criticas: nunca deben romper la descarga
        if log:
            log('No se pudieron escribir todas las etiquetas: %s' % e,
                'aviso')


# ------------------------------------------------ metadatos viejos (v2.31)
# Extensiones que el completador de metadatos revisa en la carpeta de
# descargas (las que produce el programa mas las comunes de otros
# programas; AVI se queda fuera porque es video, no cancion).
EXTS_ETIQUETABLES = ('.m4a', '.mp3', '.flac', '.wav', '.wma',
                     '.opus', '.ogg')


def _tags_de_archivo(archivo):
    """Lee las etiquetas YA escritas en un archivo de audio (mutagen,
    el mismo motor que usar las descargas). Devuelve un dict con
    '' en cada campo que no traiga: titulo, artista, album, url.
    Sirve para saber QUE le falta a cada cancion antes de etiquetarla,
    para no pisar lo que ya esta bien."""
    p = Path(archivo)
    ext = p.suffix.lower()
    out = {'titulo': '', 'artista': '', 'album': '', 'url': ''}

    def _uno(v):
        try:
            return str((v or [''])[0] or '').strip()
        except Exception:
            return ''

    def _es_url(s):
        return bool(s) and s.lower().startswith('http')

    try:
        if ext == '.m4a':
            from mutagen.mp4 import MP4
            t = MP4(str(p)).tags or {}
            out['titulo'] = _uno(t.get('\xa9nam'))
            out['artista'] = _uno(t.get('\xa9ART'))
            out['album'] = _uno(t.get('\xa9alb'))
            u = _uno(t.get('\xa9cmt'))
            if _es_url(u):
                out['url'] = u
        elif ext in ('.mp3', '.wav'):
            if ext == '.mp3':
                from mutagen.id3 import ID3
                try:
                    t = ID3(str(p))
                except Exception:
                    t = None
            else:
                from mutagen.wave import WAVE
                t = WAVE(str(p)).tags
            if t is not None:
                for clave, marco in (('titulo', 'TIT2'),
                                     ('artista', 'TPE1'),
                                     ('album', 'TALB')):
                    fr = t.getall(marco)
                    if fr:
                        out[clave] = _uno(fr[0].text)
                cs = t.getall('COMM')
                if cs:
                    u = _uno(cs[0].text)
                    if _es_url(u):
                        out['url'] = u
        elif ext == '.flac':
            from mutagen.flac import FLAC
            t = FLAC(str(p)).tags or {}
            out['titulo'] = _uno(t.get('title'))
            out['artista'] = _uno(t.get('artist'))
            out['album'] = _uno(t.get('album'))
            u = _uno(t.get('comment'))
            if _es_url(u):
                out['url'] = u
        elif ext == '.wma':
            from mutagen.asf import ASF
            t = ASF(str(p))
            out['titulo'] = _uno(t.get('Title'))
            out['artista'] = _uno(t.get('Author'))
            out['album'] = _uno(t.get('WM/AlbumTitle'))
            u = _uno(t.get('Description'))
            if _es_url(u):
                out['url'] = u
        elif ext in ('.opus', '.ogg'):
            from mutagen.oggopus import OggOpus
            from mutagen.oggvorbis import OggVorbis
            try:
                t = OggOpus(str(p)).tags
            except Exception:
                t = OggVorbis(str(p)).tags
            t = t or {}
            out['titulo'] = _uno(t.get('title'))
            out['artista'] = _uno(t.get('artist'))
            out['album'] = _uno(t.get('album'))
            u = _uno(t.get('comment'))
            if _es_url(u):
                out['url'] = u
    except Exception:
        pass
    return out


def _buscar_una_en_ytm(q):
    """La MISMA busqueda de la v2.30 (la EXACTA de la v2.27: via web de
    YouTube Music con el filtro oficial de CANCIONES, respaldo ytsearch
    si Music no responde) pero para UNA consulta y devolviendo solo el
    PRIMER resultado, para el completador de metadatos. Devuelve el
    dict url/id/titulo/canal/dur del primer resultado o None."""
    if YT_DLP is None:
        return None
    o = {'quiet': True, 'no_warnings': True, 'extract_flat': True,
         'socket_timeout': 30, 'logger': REGISTRO, 'skip_download': True}
    _anti_bot(o)
    items = []
    try:
        url_m = ('https://music.youtube.com/search?q='
                 + quote_plus(q) + '&sp=' + SP_CANCIONES_YTM)
        with YT_DLP.YoutubeDL(o) as ydl:
            info = ydl.extract_info(url_m, download=False)
        items = _items_de_busqueda(info)
    except Exception:
        items = []
    if not items:
        try:
            with YT_DLP.YoutubeDL(o) as ydl:
                info = ydl.extract_info('ytsearch12:' + q, download=False)
            items = _items_de_busqueda(info)
        except Exception:
            items = []
    if items:
        # el canal de la busqueda plana de Music viene vacio: se
        # completa con el oembed publico (el mismo del buscador)
        if not items[0]['canal']:
            _completar_canales(items[:1])
        return items[0]
    return None


# ---------------------------------------------------------------- descargas
def descargar_audio(url, nombre_fmt, calidad, destino, embeber, cola):
    """AAC (.m4a) / MP3 / FLAC / WAV vía postprocesadores de yt-dlp.
    
    v2.17: Selección estricta de calidad. Se intenta descargar con el bitrate
    exacto pedido (bestaudio[abr>=X]), con fallback progresivo si no está
    disponible, y verificación final con ffprobe para garantizar la calidad.
    v2.32: el fallback FINAL (bestaudio/best, intento 4) vuelve a ser
    alcanzable — con 3 intentos, MP3 192k/256k/320k moría siempre porque
    YouTube casi nunca tiene fuentes de ese bitrate; en el último intento,
    además, el archivo NUNCA se borra (mejor conservar que perder la
    canción; el veredicto de calidad de siempre informa en el registro).
    
    yt-dlp SOLO baja, convierte y escribe los metadatos de texto
    (FFmpegMetadata). La carátula NO la incrusta EmbedThumbnail: desde
    v2.7 la escribe aplicar_tags con mutagen (covr en m4a, APIC en
    mp3/wav, Picture en flac), siempre en JPEG y con la estructura
    exacta que leen los reproductores. Así el resultado no depende de
    los métodos internos de EmbedThumbnail, que cambian entre
    versiones de yt-dlp (antes convertía la portada a PNG, y su
    método ffmpeg adjunta la imagen como stream de vídeo)."""
    def log(m, t='info'):
        cola.put(('log', m, t))

    fmt = FORMATOS[nombre_fmt]
    carpeta = destino          # v2.3: sin subcarpetas por formato
    carpeta.mkdir(parents=True, exist_ok=True)
    codec = fmt['ext']
    con_portada = embeber and nombre_fmt in ('AAC', 'MP3', 'FLAC', 'WAV')
    con_tags = embeber
    
    # Parsear calidad (ej: "128k" -> 128)
    calidad_kbps = int(re.sub(r'[^0-9]', '', str(calidad))) if calidad and calidad != '0' else 0
    
    # Para formatos sin pérdida, usar selector simple
    if nombre_fmt in ('FLAC', 'WAV') or calidad_kbps == 0:
        # Sin pérdida: selector simple, no hay reintentos de calidad
        max_intentos = 1
    else:
        # v2.32: 4 intentos para que el respaldo final 'bestaudio/best'
        # (intento 3+ de _selector_formato_estricto) sea ALCANZABLE.
        # Con 3, en MP3 192k/256k/320k TODOS los selectores exigian
        # fuentes que YouTube casi nunca tiene (su mejor audio anda por
        # ~160 kbps): ninguno casaba, la descarga moria con RuntimeError
        # y la cancion NUNCA se bajaba. Ahora, tras los 3 intentos
        # estrictos, el 4º baja lo mejor disponible y FFmpeg lo deja
        # convertida a la calidad pedida igual que siempre.
        max_intentos = 4
    
    pps = []
    if con_portada:
        pps.append({'key': 'FFmpegThumbnailsConvertor', 'format': 'jpg',
                    'when': 'before_dl'})
    pps.append({'key': 'FFmpegExtractAudio', 'preferredcodec': codec,
                'preferredquality': calidad or '0'})
    if con_tags:
        pps.append({'key': 'FFmpegMetadata', 'add_metadata': True})
    # v2.7: SIN EmbedThumbnail. La miniatura (dejada en .jpg junto al
    # archivo por writethumbnail + Convertor) la incrusta aplicar_tags
    # con mutagen: estructura garantizada en todos los formatos y sin
    # depender de los métodos internos de yt-dlp.
    
    # Intentar descarga con selección estricta
    for intento in range(max_intentos):
        # Selector progresivo según el intento (solo para formatos con bitrate)
        if nombre_fmt in ('FLAC', 'WAV') or calidad_kbps == 0:
            selector = 'bestaudio/best'
        else:
            selector = _selector_formato_estricto(nombre_fmt, calidad_kbps, es_wma=False, intento=intento)
        
        o = opts_base(carpeta, cola)
        o['format'] = selector
        o['postprocessors'] = pps
        o['writethumbnail'] = con_portada
        
        if intento > 0:
            log(f'↻ Reintentando descarga (intento {intento + 1}/{max_intentos})...', 'aviso')
        try:
            with YT_DLP.YoutubeDL(o) as ydl:
                info = ydl.extract_info(url, download=True)
            archivo = archivo_final(info, carpeta, codec)
            caratula = _miniatura_bytes(carpeta, archivo)
            if archivo and con_portada:
                limpiar_miniaturas(carpeta, archivo)
            if archivo:
                aplicar_tags(info, archivo, log, caratula)
            
            # Verificar calidad real si es formato con bitrate
            if archivo and nombre_fmt in ('AAC', 'MP3') and calidad_kbps > 0:
                ok, bitrate_real = _verificar_calidad_descargada(archivo, calidad_kbps, cola)
                if ok:
                    log(f'✔ Calidad verificada: {bitrate_real} kbps (pedido: {calidad_kbps}k)', 'ok')
                    return info, archivo
                else:
                    log(f'⚠ Calidad inferior: {bitrate_real} kbps vs {calidad_kbps}k pedidos', 'aviso')
                    if intento < max_intentos - 1:
                        # Quedan intentos: soltar el archivo y reintentar
                        # con un selector más permisivo
                        try:
                            if archivo.exists():
                                archivo.unlink()
                        except Exception:
                            pass
                        continue  # Reintentar con selector más permisivo
                    # v2.32: ÚLTIMO intento — la canción ya está bajada y
                    # FFmpeg la dejó a la calidad pedida; borrarla solo
                    # para lanzar un RuntimeError era tirar el trabajo
                    # hecho y quedarse SIN la canción. Se conserva.
                    log('Se conserva la descarga conseguida.', 'gris')
                    return info, archivo
            else:
                return info, archivo
        except Exception as e:
            if _es_bloqueo_bot(str(e)) or _es_restriccion_edad(str(e)):
                raise  # Estos errores los maneja la escalera superior
            if intento == max_intentos - 1:
                raise
            log(f'Intento {intento + 1} falló: {str(e)[:100]}', 'aviso')
    
    # Si llegamos aquí, falló tras todos los intentos
    raise RuntimeError(f'No se pudo conseguir la calidad {calidad_kbps}k tras {max_intentos} intentos')


def descargar_wma(url, calidad, destino, embeber, cola):
    """WMA 96/128 kbps: yt-dlp no soporta wma, así que se baja a WAV (con
    etiquetas) y luego FFmpeg recodifica a wmav2 dentro del .wma final.
    La carátula (WM/Picture, en JPEG) y la URL (WM/AuthorURL) se
    incrustan con mutagen, como en el script antiguo.
    
    v2.17: Selección estricta de calidad en la descarga inicial (WAV)
    y verificación del WMA final."""
    def log(m, t='info'):
        cola.put(('log', m, t))

    carpeta = destino          # v2.3: sin subcarpetas por formato
    tmp = carpeta / '_tmp'
    shutil.rmtree(tmp, ignore_errors=True)
    tmp.mkdir(parents=True, exist_ok=True)
    
    # Parsear calidad (ej: "128k" -> 128)
    calidad_kbps = int(re.sub(r'[^0-9]', '', str(calidad))) if calidad else 0
    
    pps = [{'key': 'FFmpegExtractAudio', 'preferredcodec': 'wav',
            'preferredquality': '0'}]
    if embeber:
        pps.insert(0, {'key': 'FFmpegThumbnailsConvertor',
                       'format': 'jpg', 'when': 'before_dl'})
        pps.append({'key': 'FFmpegMetadata', 'add_metadata': True})
    
    # Intentar descarga con selección estricta (máx 3 intentos)
    max_intentos = 3 if calidad_kbps > 0 else 1
    info = None
    wav = None
    for intento in range(max_intentos):
        # Selector progresivo según el intento (para WAV inicial)
        selector = _selector_formato_estricto('WMA', calidad_kbps, es_wma=True, intento=intento)
        
        o = opts_base(tmp, cola)
        o['format'] = selector
        o['postprocessors'] = pps
        o['writethumbnail'] = embeber
        
        if intento > 0:
            log(f'↻ Reintentando descarga WAV (intento {intento + 1}/{max_intentos})...', 'aviso')
        try:
            with YT_DLP.YoutubeDL(o) as ydl:
                info = ydl.extract_info(url, download=True)
            wav = archivo_final(info, tmp, 'wav')
            if wav:
                break
        except Exception as e:
            if _es_bloqueo_bot(str(e)) or _es_restriccion_edad(str(e)):
                raise
            if intento == max_intentos - 1:
                raise
            log(f'Intento {intento + 1} falló: {str(e)[:100]}', 'aviso')
    
    if not wav:
        raise RuntimeError('No se encontró el WAV intermedio.')
    
    meta = []
    if embeber:
        artista = (info.get('artist') or info.get('uploader')
                   or info.get('channel') or '')
        if info.get('title'):
            meta += ['-metadata', 'title=' + str(info['title'])]
        if artista:
            meta += ['-metadata', 'artist=' + str(artista)]
    wma = carpeta / (limpiar_nombre(info.get('title') or 'audio') + '.wma')
    cmd = [str(FFMPEG), '-y', '-i', str(wav), '-vn',
           '-c:a', 'wmav2', '-b:a', f'{calidad}k'] + meta + [str(wma)]
    ok = convertir_ffmpeg(
        cmd, f'Convirtiendo a WMA (wmav2 · {calidad} kbps)', cola)
    if not ok:
        raise RuntimeError('FFmpeg no pudo crear el archivo WMA.')
    
    # Verificar calidad del WMA final
    if calidad_kbps > 0:
        ok_calidad, bitrate_real = _verificar_calidad_descargada(wma, calidad_kbps, cola)
        if ok_calidad:
            log(f'✔ Calidad WMA verificada: {bitrate_real} kbps (pedido: {calidad_kbps}k)', 'ok')
        else:
            log(f'⚠ Calidad WMA inferior: {bitrate_real} kbps vs {calidad_kbps}k pedidos', 'aviso')
    
    caratula = None
    if embeber:
        jpgs = sorted(tmp.glob('*.jpg'),
                      key=lambda q: q.stat().st_mtime, reverse=True)
        if jpgs:
            try:
                caratula = jpgs[0].read_bytes()
            except OSError:
                caratula = None
    aplicar_tags(info, wma, log, caratula)
    shutil.rmtree(tmp, ignore_errors=True)
    return info, wma


def meta_riff_info(info):
    """v2.7: argumentos -metadata para los tags RIFF INFO del AVI.

    FFmpeg los mapea a INAM (titulo), IART (artista), IPRD (album),
    ICRD (fecha) e ICMT (comentario) dentro del chunk LIST/INFO del
    RIFF, que es donde los reproductores buscan los datos de un AVI."""
    titulo = str(info.get('track') or info.get('title') or '').strip()
    artista = _artista_limpio(info)
    album = _album_de(info)
    fecha = str(info.get('release_year') or '')
    if not fecha:
        fecha = str(info.get('upload_date') or '')[:4]
    url = str(info.get('webpage_url') or '').strip()
    meta = []
    if titulo:
        meta += ['-metadata', 'title=' + titulo]
    if artista:
        meta += ['-metadata', 'artist=' + artista]
    if album:
        meta += ['-metadata', 'album=' + album]
    if fecha:
        meta += ['-metadata', 'date=' + fecha]
    if url:
        meta += ['-metadata', 'comment=' + url]
    return meta


# Parámetros oficiales del repo fdd4s/portable_mp3_player_video_converter_tools
# (video2shenju18.sh): MJPEG 16 fps + PCM 22050 Hz, rotados para la pantalla
# vertical de 128x160 del reproductor sheiju de 1.8 pulgadas.
VF_SHEIJU = 'scale=-2:128, crop=160:128, transpose=2, vflip'
# Variante a prueba de balas para videos cuadrados/verticales (Shorts),
# donde el recorte 160:128 original sería imposible:
VF_SEGURO = ('scale=160:128:force_original_aspect_ratio=decrease,'
             'pad=160:128:(ow-iw)/2:(oh-ih)/2,transpose=2,vflip')


def descargar_avi(url, destino, cola):
    """Video AVI para el reproductor sheiju 1.8" 128x160."""
    def log(m, t='info'):
        cola.put(('log', m, t))

    carpeta = destino          # v2.3: sin subcarpetas por formato
    tmp = carpeta / '_tmp'
    shutil.rmtree(tmp, ignore_errors=True)
    tmp.mkdir(parents=True, exist_ok=True)
    o = opts_base(tmp, cola)
    # Para una pantalla de 128x160 basta con 480p: ahorra mucha descarga.
    o['format'] = ('best[height<=480][ext=mp4]/best[height<=480]/'
                   'bv*[height<=480]+ba/b')
    o['merge_output_format'] = 'mp4'
    with YT_DLP.YoutubeDL(o) as ydl:
        info = ydl.extract_info(url, download=True)
    origen = archivo_final(info, tmp, 'mp4')
    if not origen:
        origen = (archivo_final(info, tmp, 'mkv')
                  or archivo_final(info, tmp, 'webm'))
    if not origen:
        raise RuntimeError('No se encontró el video descargado.')
    avi = carpeta / (limpiar_nombre(info.get('title') or 'video') + '.avi')
    # v2.7: etiquetas RIFF INFO dentro del AVI (ver meta_riff_info)
    # para que el video tambien muestre titulo y artista donde el
    # reproductor sepa leerlas.
    meta = meta_riff_info(info)
    base = [str(FFMPEG), '-y', '-i', str(origen), '-r', '16',
            '-acodec', 'pcm_s16le', '-ac', '2', '-ar', '22050',
            '-pix_fmt', 'yuvj420p', '-c:v', 'mjpeg', '-q:v', '2'] + meta
    ok = convertir_ffmpeg(base + ['-vf', VF_SHEIJU, str(avi)],
                          'Convirtiendo a AVI 128x160 (sheiju 1.8")', cola)
    if not ok:
        log('Video con proporción no estándar; '
            'reintentando en modo compatible...', 'aviso')
        ok = convertir_ffmpeg(base + ['-vf', VF_SEGURO, str(avi)],
                              'Reconvirtiendo a AVI 128x160', cola)
    if not ok:
        raise RuntimeError('FFmpeg no pudo crear el archivo AVI.')
    shutil.rmtree(tmp, ignore_errors=True)
    return info, avi


# ---------------------------------------------------------------- estimación
KBPS_ESTIMADOS = {
    'AAC': 128,     # techo del formato
    'WMA': 128,
    'WAV': 1411,    # PCM 44.1 kHz · 16 bit · estéreo
    'FLAC': 950,    # típico de música procedente de YouTube
    'AVI': 1490,    # ~784 kbps MJPEG 16fps + 706 kbps PCM 22050 estéreo
}


def estimar_bytes(duracion_s, formato, calidad, embeber):
    """Estima el tamaño final en bytes (cálculo puro, testeable)."""
    if formato in ('MP3', 'AAC', 'WMA'):
        kbps = int(re.sub(r'[^0-9]', '', str(calidad)) or 0)
        if not kbps:
            kbps = KBPS_ESTIMADOS.get(formato, 128)
    else:
        kbps = KBPS_ESTIMADOS.get(formato, 128)
    extra = 120_000 if (embeber and formato in ('AAC', 'MP3', 'FLAC',
                                                'WAV')) else 0
    return duracion_s * kbps * 1000 / 8 + extra


# ---------------------------------------------------------------- calidad
def clase_calidad(ext, kbps):
    """Clasifica un archivo. Devuelve (texto, nivel) con nivel 0=ok 1=media 2=baja."""
    if ext == '.mp3':
        if kbps >= 315:
            return '320 kbps', 0
        if kbps >= 250:
            return '256 kbps', 0
        if kbps >= 185:
            return '192 kbps', 0
        if kbps >= 120:
            return '128 kbps', 1
        return f'{kbps} kbps (baja)', 2
    if ext == '.m4a':
        if kbps >= 115:
            return 'Excelente (AAC ≤128k)', 0
        if kbps >= 82:
            return '96 kbps', 1
        return f'{kbps} kbps (baja)', 2
    if ext == '.wma':
        if kbps >= 115:
            return '128 kbps', 0
        if kbps >= 88:
            return '96 kbps', 1
        return f'{kbps} kbps (baja)', 2
    if ext in ('.flac', '.wav'):
        return 'Sin pérdida', 0
    if ext == '.avi':
        if kbps >= 1200:
            return f'{kbps} kbps (MJPEG+PCM 128x160)', 0
        return f'{kbps} kbps (algo bajo)', 1
    return f'{kbps} kbps', 1


# ---------------------------------------------------------------- temas
# v2.26: claves nuevas 'panel' (cabeceras de tabla), 'seleccion'
# (fila elegida del arbol de busqueda), 'cinta' (linea roja superior,
# solo Alans Touch) y 'mono' (tipografia monoespaciada).
TEMAS = {
    'Oscuro': dict(
        fondo='#1e1f22', campo='#2a2d31', campo_borde='#3a3e44',
        texto='#d8dadc', texto2='#9a9fa4',
        boton='#3a3d42', boton_act='#4a4e55', boton_txt='#e8eaec',
        log='#141518', log_txt='#cfd3d7', acento='#4f9cf9',
        ok='#7ec97f', error='#e57373', aviso='#d8b64a', trough='#26282c',
        placeholder='#777c82', panel='#26282c', seleccion='#3a5f8f',
        cinta=None, mono=False,
        # v2.29: barra del «mantener clic 3 s» (blanco en Oscuro)
        barra_hold='#ffffff'),
    'Claro': dict(
        fondo='#f2f3f5', campo='#ffffff', campo_borde='#c4c8cd',
        texto='#24272a', texto2='#6a7076',
        boton='#e3e5e8', boton_act='#d2d5da', boton_txt='#24272a',
        log='#ffffff', log_txt='#2b2e31', acento='#1a66d6',
        ok='#1e7e34', error='#c62828', aviso='#9a6700', trough='#dfe1e4',
        placeholder='#9aa0a6', panel='#e3e5e8', seleccion='#bcd2f0',
        cinta=None, mono=False,
        # v2.29: barra del «mantener clic 3 s» (negro en Claro)
        barra_hold='#000000'),
    # v2.26: paleta CRT/PS1 de TheSwordLauncher
    # (curifeospp.github.io/TheSwordLauncher): negro puro, paneles casi
    # negros, acento rojo y tipografia monoespaciada. En la v2.27 los
    # grises se ACLARARON (texto2 #aaaaaa -> #c9c9c9, log #bbbbbb ->
    # #d2d2d2, placeholder #666666 -> #999999, bordes #2a2a2a ->
    # #383838) para que se lean bien sobre el fondo negro.
    'Alans Touch': dict(
        fondo='#000000', campo='#080808', campo_borde='#383838',
        texto='#f0f0f0', texto2='#c9c9c9',
        boton='#1a1a1a', boton_act='#333333', boton_txt='#f0f0f0',
        log='#0a0a0a', log_txt='#d2d2d2', acento='#cc3344',
        ok='#8fd694', error='#e05566', aviso='#e0c25c', trough='#0d0d0d',
        placeholder='#999999', panel='#0d0d0d', seleccion='#cc3344',
        cinta='#cc3344', mono=True,
        # v2.29: barra del «mantener clic 3 s» en el rojo del tema
        # (v2.30: los CONTORNOS rojos de botones y cajas se RETIRARON,
        # el usuario no queria todo en rojo; los bordes vuelven a ser
        # los grises de siempre: campo_borde #383838)
        barra_hold='#cc3344'),
}

PLACEHOLDER_URL = 'https://www.youtube.com/watch?v=...'
PLACEHOLDER_BUSQ = ('Escribe el nombre de una canción, artista o '
                    'álbum...')

FUENTE_UI = ('Segoe UI', 9)
FUENTE_BTN = ('Segoe UI', 10)
FUENTE_BTN_G = ('Segoe UI', 11)
FUENTE_LOG = ('Consolas', 10)


if TK_OK:

    class App(tk.Tk):
        """Ventana principal (diseño espejo del mockup: grupos oscuros)."""

        # ------------------------------------------------ construcción
        def __init__(self):
            if getattr(sys, 'frozen', False):
                pass
            super().__init__()
            self.title('MusikALAN')
            self.geometry('860x920')
            self.minsize(700, 790)
            self.cola = queue.Queue()
            self._ocupado = False
            self._en_placeholder = True
            self._tema_actual = AJUSTES.get('tema', 'Alans Touch')
            if self._tema_actual not in TEMAS:
                self._tema_actual = 'Alans Touch'
            # v2.26: resultados de la busqueda y familia monoespaciada
            # para el tema «Alans Touch»
            self._resultados_busq = []
            # v2.28: mantener el clic izquierdo 3 s sobre un resultado
            # abre su URL en el navegador predeterminado
            self._hold_after = None
            self._hold_activo = False
            self._hold_iid = None
            self._hold_url = ''
            self._hold_titulo = ''
            # v2.29: barra de progreso sobre la fila pulsada (negro en
            # Claro, blanco en Oscuro, rojo en Alans Touch)
            self._hold_bar = None
            self._hold_ms = 0
            self._hold_bar_w = None
            self._hold_ini = 0.0
            self._hold_quedan_ult = None
            self._familia_mono_fam = self._familia_mono()

            self._estilo = ttk.Style(self)
            try:
                self._estilo.theme_use('clam')
            except Exception:
                pass

            self._construir()
            self._aplicar_tema()
            self._conectar_eventos()
            REGISTRO.log = lambda m, t='aviso': self.cola.put(('log', m, t))
            self.after(80, self._bombear_cola)
            self.after(150, self._arranque)

        # --------------------------------------------- fuentes (v2.26)
        def _familia_mono(self):
            """Familia monoespaciada disponible para el tema Alans Touch.
            En Windows sera Consolas; en Linux, la mejor instalada."""
            import tkinter.font as tkfont
            try:
                fams = set(tkfont.families(self))
            except Exception:
                return 'Courier New'
            for f in ('Consolas', 'Share Tech Mono', 'JetBrains Mono',
                      'Cascadia Mono', 'Cascadia Code', 'Menlo',
                      'DejaVu Sans Mono', 'Liberation Mono',
                      'Noto Sans Mono', 'Courier New'):
                if f in fams:
                    return f
            return 'Courier New'

        def _fu(self, rol='ui'):
            """Fuente del tema actual: monoespaciada en Alans Touch (como
            la web de TheSwordLauncher) y Segoe UI en Claro/Oscuro."""
            if TEMAS[self._tema_actual].get('mono'):
                fam = getattr(self, '_familia_mono_fam', 'Consolas')
                tam = {'ui': 9, 'btn': 10, 'btn_g': 11,
                       'log': 10}.get(rol, 9)
                return (fam, tam)
            return {'ui': FUENTE_UI, 'btn': FUENTE_BTN,
                    'btn_g': FUENTE_BTN_G, 'log': FUENTE_LOG}.get(rol,
                                                                  FUENTE_UI)

        def _descendientes(self, w):
            out = []
            for c in w.winfo_children():
                out.append(c)
                out.extend(self._descendientes(c))
            return out

        def _registrar_fuentes(self, raiz=None):
            """Inventario de los widgets que llevan fuente, para poder
            cambiar la tipografia al cambiar de tema (Alans Touch usa
            monoespaciada). El rol se deduce del tamaño con el que se
            crearon (9=ui, 10=btn, 11=btn_g) y del tipo (Text=log). Los
            combobox ttk van aparte, registrados a mano."""
            lista = getattr(self, '_reg_f', None)
            if lista is None:
                lista = self._reg_f = []
            for w in self._descendientes(raiz or self):
                cls = w.winfo_class()
                if cls in ('TCombobox', 'Treeview', 'Scrollbar',
                           'Progressbar'):
                    continue
                try:
                    f = w.cget('font')
                except Exception:
                    continue
                tam = None
                if isinstance(f, (tuple, list)):
                    try:
                        tam = int(f[1])
                    except Exception:
                        tam = None
                else:
                    m = re.match(r'(?:\{[^}]*\}|\S+)(?:\s+\S+)*\s+(-?\d+)$',
                                 str(f).strip())
                    if m:
                        tam = int(m.group(1))
                if tam is None:
                    continue
                if cls == 'Text':
                    rol = 'log'
                elif tam >= 11:
                    rol = 'btn_g'
                elif tam <= 9:
                    rol = 'ui'
                else:
                    rol = 'btn'
                lista.append((w, rol))

        def _construir(self):
            self._wg = {}         # referencias para el tema
            self._btns = []       # botones planos (para hover/tema)
            self._reg_f = []      # widgets con fuente (para cambiar tema)
            marco = tk.Frame(self)
            marco.pack(fill='both', expand=True, padx=10, pady=8)
            self._wg['marco'] = marco
            marco.columnconfigure(0, weight=1)

            # --- fila Tema ------------------------------------------------
            f0 = tk.Frame(marco)
            f0.grid(row=1, column=0, sticky='ew', pady=(0, 6))
            self._wg['f0'] = f0
            self._wg['lbl_tema'] = tk.Label(f0, text='Tema:',
                                            font=self._fu('ui'))
            self._wg['lbl_tema'].pack(side='left')
            self.cmb_tema = ttk.Combobox(
                f0, values=list(TEMAS), state='readonly', width=13,
                font=self._fu('ui'), style='gx.TCombobox')
            self.cmb_tema.set(self._tema_actual)
            self.cmb_tema.pack(side='left', padx=(8, 0), ipady=2)
            # v2.25: botón Opciones (carpeta, actualizar/reparar,
            # desinstalar). Igual en Windows y Linux (misma app).
            self.btn_opciones = self._boton(f0, 'Opciones',
                                            self._abrir_opciones)
            self.btn_opciones.pack(side='right', ipady=3)
            # v2.27: colapsar / volver a mostrar el buscador de canciones
            self.btn_busq_toggle = self._boton(f0, 'Ocultar buscador',
                                               self._alternar_buscador)
            self.btn_busq_toggle.pack(side='right', padx=(0, 8), ipady=3)
            # v2.26: cinta roja superior, imita el borde del navbar de
            # TheSwordLauncher; solo se ve en el tema «Alans Touch».
            # v2.27: fila propia del grid (fila 0), ocupa TODO el ancho
            # de la ventana, como el border-bottom de la web
            self.cinta = tk.Frame(marco, height=2, bd=0, highlightthickness=0)
            self.cinta.grid(row=0, column=0, sticky='ew')
            self._wg['cinta'] = self.cinta

            # --- grupo: URL de YouTube ------------------------------------
            gu = tk.LabelFrame(marco, text='URL de YouTube', font=FUENTE_UI,
                               relief='solid', bd=1)
            gu.grid(row=2, column=0, sticky='ew', pady=5)
            self._wg['gu'] = gu
            gu.columnconfigure(0, weight=1)
            self.ent_url = tk.Entry(gu, font=FUENTE_UI, relief='flat',
                                    highlightthickness=1)
            self.ent_url.grid(row=0, column=0, sticky='ew',
                              padx=8, pady=8, ipady=5)
            self._poner_placeholder()
            # v2.12: boton Pegar (pega el enlace del portapapeles) + X
            self.btn_pegar = self._boton(gu, 'Pegar', self._pegar_url)
            self.btn_pegar.grid(row=0, column=1, sticky='e', padx=(0, 4),
                                ipady=3)
            self.btn_x = self._boton(gu, 'X', self._limpiar_url, width=3)
            self.btn_x.grid(row=0, column=2, sticky='e', padx=(0, 8), ipady=3)

            # --- grupo: Buscar canciones en YouTube Music (v2.26/27) ------
            # Busca por nombre en music.youtube.com (filtro oficial de
            # CANCIONES; si no, reintenta en YouTube), sin pegar URL ni
            # abrir el navegador. Resultados en tabla; se eligen una o
            # varias (Ctrl+clic) y se descargan en cola. El grupo se
            # puede colapsar con «Ocultar buscador» (v2.27).
            gb = tk.LabelFrame(
                marco,
                text='Buscar canciones en YouTube Music',
                font=self._fu('ui'), relief='solid', bd=1)
            gb.grid(row=3, column=0, sticky='ew', pady=5)
            self._wg['gb'] = gb
            gb.columnconfigure(0, weight=1)
            fbu = tk.Frame(gb)
            fbu.grid(row=0, column=0, columnspan=2, sticky='ew', padx=8,
                     pady=(8, 4))
            self._wg['fbu'] = fbu
            fbu.columnconfigure(0, weight=1)
            self.ent_busq = tk.Entry(fbu, font=self._fu('ui'), relief='flat',
                                     highlightthickness=1)
            self.ent_busq.grid(row=0, column=0, sticky='ew', ipady=5)
            self._en_ph_busq = True
            self._poner_ph_busq()
            self.btn_buscar = self._boton(fbu, 'Buscar', self._accion_buscar)
            self.btn_buscar.grid(row=0, column=1, sticky='e', padx=(6, 0),
                                 ipady=3)
            self.btn_busq_x = self._boton(fbu, 'X', self._limpiar_busq,
                                          width=3)
            self.btn_busq_x.grid(row=0, column=2, sticky='e', padx=(4, 0),
                                 ipady=3)
            fres = tk.Frame(gb)
            fres.grid(row=1, column=0, columnspan=2, sticky='nsew', padx=8,
                      pady=(0, 4))
            self._wg['fres'] = fres
            fres.columnconfigure(0, weight=1)
            fres.rowconfigure(0, weight=1)
            self.trv_busq = ttk.Treeview(
                fres, columns=('titulo', 'canal', 'duracion'),
                show='headings', height=5, selectmode='extended',
                style='Resultados.Treeview')
            self.trv_busq.heading('titulo', text='Canción')
            self.trv_busq.heading('canal', text='Canal')
            self.trv_busq.heading('duracion', text='Dur.')
            self.trv_busq.column('titulo', width=380, anchor='w')
            self.trv_busq.column('canal', width=150, anchor='w',
                                 stretch=False)
            self.trv_busq.column('duracion', width=62, anchor='center',
                                 stretch=False)
            self.trv_busq.grid(row=0, column=0, sticky='nsew')
            sb = ttk.Scrollbar(fres, orient='vertical',
                               command=self.trv_busq.yview,
                               style='gx.Vertical.TScrollbar')
            sb.grid(row=0, column=1, sticky='ns')
            self.trv_busq.configure(yscrollcommand=sb.set)
            facc = tk.Frame(gb)
            facc.grid(row=2, column=0, columnspan=2, sticky='ew', padx=8,
                      pady=(0, 6))
            self._wg['facc'] = facc
            self.btn_desc_sel = self._boton(facc, 'Descargar seleccionadas',
                                            self._accion_desc_seleccion)
            self.btn_desc_sel.grid(row=0, column=0, sticky='w', ipady=3)
            self.btn_usar_res = self._boton(facc, 'Poner en la URL',
                                            self._accion_usar_resultado)
            self.btn_usar_res.grid(row=0, column=1, sticky='w',
                                   padx=(8, 0), ipady=3)
            self.lbl_busq = tk.Label(
                facc, text='Ctrl+clic: elegir varias · doble clic: '
                'verla en la URL', font=self._fu('ui'), anchor='e')
            self.lbl_busq.grid(row=0, column=2, sticky='e', padx=(8, 0))

            # --- grupo: Formato y calidad ---------------------------------
            gf = tk.LabelFrame(marco, text='Formato y calidad', font=FUENTE_UI,
                               relief='solid', bd=1)
            gf.grid(row=4, column=0, sticky='ew', pady=5)
            self._wg['gf'] = gf
            gf.columnconfigure(1, weight=1)
            self._wg['lbl_fmt'] = tk.Label(gf, text='Formato:', font=FUENTE_UI)
            self._wg['lbl_fmt'].grid(row=0, column=0, sticky='w', padx=8, pady=5)
            self.cmb_formato = ttk.Combobox(
                gf, values=[f['texto'] for f in FORMATOS.values()],
                state='readonly', font=FUENTE_UI, style='gx.TCombobox')
            self.cmb_formato.grid(row=0, column=1, sticky='ew',
                                  padx=8, pady=5, ipady=2)
            self._wg['lbl_cal'] = tk.Label(gf, text='Calidad:', font=FUENTE_UI)
            self._wg['lbl_cal'].grid(row=1, column=0, sticky='w', padx=8, pady=5)
            self.cmb_calidad = ttk.Combobox(
                gf, state='readonly', font=FUENTE_UI, style='gx.TCombobox')
            self.cmb_calidad.grid(row=1, column=1, sticky='ew',
                                  padx=8, pady=5, ipady=2)
            self._wg['lbl_car'] = tk.Label(gf, text='Carpeta:', font=FUENTE_UI)
            self._wg['lbl_car'].grid(row=2, column=0, sticky='w', padx=8, pady=5)
            fc = tk.Frame(gf)
            fc.grid(row=2, column=1, sticky='ew', padx=8, pady=5)
            self._wg['fc'] = fc
            fc.columnconfigure(0, weight=1)
            self.ent_carpeta = tk.Entry(fc, font=FUENTE_UI, relief='flat',
                                        highlightthickness=1)
            self.ent_carpeta.grid(row=0, column=0, sticky='ew', ipady=4)
            self.ent_carpeta.insert(0, AJUSTES['destino'])
            self.btn_cambiar = self._boton(fc, 'Cambiar...', self._cambiar_carpeta)
            self.btn_cambiar.grid(row=0, column=1, padx=(8, 0), ipady=3)
            self.btn_abrir = self._boton(fc, 'Abrir', self._abrir_destino, width=5)
            self.btn_abrir.grid(row=0, column=2, padx=(6, 0), ipady=3)

            self.var_embeber = tk.BooleanVar(value=bool(AJUSTES.get('embeber', True)))
            self.chk_embeber = tk.Checkbutton(
                gf, text='Embeber carátula, artista y álbum',
                variable=self.var_embeber, font=FUENTE_UI, anchor='w',
                relief='flat', highlightthickness=0, bd=0)
            self.chk_embeber.grid(row=3, column=0, columnspan=2,
                                  sticky='ew', padx=8, pady=(2, 6))

            # --- grupo: estimación ----------------------------------------
            ge = tk.LabelFrame(marco, text='Estimación', font=FUENTE_UI,
                               relief='solid', bd=1)
            ge.grid(row=5, column=0, sticky='ew', pady=5)
            self._wg['ge'] = ge
            ge.columnconfigure(0, weight=1)
            self.lbl_estimacion = tk.Label(
                ge, text='Introduce una URL y pulsa Estimar.',
                font=FUENTE_UI, anchor='w')
            self.lbl_estimacion.grid(row=0, column=0, sticky='ew',
                                     padx=8, pady=6)
            self.btn_estimar = self._boton(ge, 'Estimar tamano',
                                           self._accion_estimar)
            self.btn_estimar.grid(row=0, column=1, sticky='e',
                                  padx=8, ipady=3)

            # --- botones grandes ------------------------------------------
            self.btn_descargar = self._boton(marco, 'Descargar y convertir',
                                             self._accion_descargar,
                                             fuente=FUENTE_BTN_G, alto=2)
            self.btn_descargar.grid(row=6, column=0, sticky='ew', pady=(7, 4))
            self.btn_comprobar = self._boton(
                marco, 'Comprobar calidad de la carpeta',
                self._accion_comprobar, fuente=FUENTE_BTN)
            self.btn_comprobar.grid(row=7, column=0, sticky='ew', pady=3)

            # --- estado + barra de progreso --------------------------------
            self.lbl_estado = tk.Label(marco, text='', font=FUENTE_UI,
                                       anchor='w')
            self.lbl_estado.grid(row=8, column=0, sticky='ew', pady=(4, 0))
            self.barra = ttk.Progressbar(
                marco, maximum=100, style='gx.Horizontal.TProgressbar')
            self.barra.grid(row=9, column=0, sticky='ew', pady=(2, 4))

            # --- registro (log) --------------------------------------------
            self.txt_log = ScrolledText(marco, font=FUENTE_LOG, height=10,
                                        relief='flat', bd=0, wrap='word',
                                        state='disabled')
            self.txt_log.grid(row=10, column=0, sticky='nsew')
            marco.rowconfigure(10, weight=1)
            for tag, conf in (
                    ('info', {}),
                    ('gris', {}),
                    ('titulo', {}),
                    ('ok', {}),
                    ('aviso', {}),
                    ('error', {})):
                self.txt_log.tag_configure(tag, conf)

            # sincronizar valores guardados
            fmt = AJUSTES.get('formato', 'AAC')
            if fmt not in FORMATOS:
                fmt = 'AAC'
            self.cmb_formato.set(FORMATOS[fmt]['texto'])
            self._recargar_calidades(fmt, AJUSTES.get('calidad'))
            # v2.29: QUITADO el desplegable de cookies (si en ajustes.json
            # quedó un navegador guardado de versiones anteriores,
            # _anti_bot lo sigue usando en silencio)
            # registrar combobox ttk (el inventario de fuentes los salta)
            self._reg_f += [(w, 'ui') for w in
                            (self.cmb_tema, self.cmb_formato,
                             self.cmb_calidad)]
            # v2.26: inventario de fuentes de la ventana principal
            self._registrar_fuentes()
            # v2.27: recuperar el estado guardado del buscador
            self._ver_buscador(not AJUSTES.get('buscador_oculto', False))

        # ------------------------------------------------ helpers widgets
        def _boton(self, padre, texto, cmd, width=None, fuente=None,
                   alto=1):
            if fuente is None:
                fuente = self._fu('btn')
            t = TEMAS[self._tema_actual]
            # v2.31: los botones nacen YA con su paleta completa del tema.
            # Antes se creaban con los colores del sistema (gris claro) y
            # dependian de que _aplicar_tema pasara despues: en la ventana
            # de Opciones no pasaba, y los enlaces Enter/Leave a mano los
            # dejaban teñidos del color del tema para siempre (y con la
            # letra en el color del sistema: negro sobre casi negro, el
            # boton «se quedaba negro» al pasar el ratón).
            b = tk.Button(padre, text=texto, command=cmd, font=fuente,
                          relief='flat', bd=0, cursor='hand2', height=alto,
                          bg=t['boton'], fg=t['boton_txt'],
                          activebackground=t['boton_act'],
                          activeforeground=t['boton_txt'],
                          disabledforeground=t['texto2'], takefocus=0)
            if width:
                b.configure(width=width)
            # v2.31: SIN enlaces <Enter>/<Leave> a mano. El propio
            # tk.Button muestra activebackground al pasar el ratón y
            # RESTAURA el color normal al salir (lo hace Tk, no se olvida
            # ni se queda a medias). Los enlaces a mano de antes eran la
            # causa de que los botones «se quedaran negros» tras pasar
            # el ratón por encima.
            self._btns.append(b)
            return b

        def _poner_placeholder(self):
            if not self.ent_url.get():
                self._en_placeholder = True
                self.ent_url.insert(0, PLACEHOLDER_URL)

        def _limpiar_url(self):
            self.ent_url.delete(0, 'end')
            self.ent_url.focus_set()

        def _pegar_url(self):
            """v2.12: pega en el campo la URL copiada al portapapeles.
            Si el portapapeles trae texto con un enlace dentro (p. ej.
            'mira esto https://...'), se queda solo con el enlace."""
            try:
                texto = (self.clipboard_get() or '').strip()
            except Exception:
                texto = ''
            if not texto:
                self._log('El portapapeles está vacío o no tiene texto.',
                          'aviso')
                return
            m = re.search(r'https?://[^\s"\']+', texto, re.I)
            if m:
                texto = m.group(0)
            self.ent_url.delete(0, 'end')
            self.ent_url.insert(0, texto)
            self._en_placeholder = False
            self._refrescar_placeholder()
            self.ent_url.focus_set()

        def _reset_url(self):
            """Deja el campo de URL vacío con su placeholder (tras un éxito)."""
            self.ent_url.delete(0, 'end')
            self._en_placeholder = True
            self._poner_placeholder()
            self._refrescar_placeholder()

        # --------------------------------- búsqueda (v2.26)
        def _poner_ph_busq(self):
            if not self.ent_busq.get():
                self._en_ph_busq = True
                self.ent_busq.insert(0, PLACEHOLDER_BUSQ)
                self._refrescar_ph_busq()

        def _refrescar_ph_busq(self):
            t = TEMAS[self._tema_actual]
            if getattr(self, '_en_ph_busq', False):
                self.ent_busq.configure(fg=t['placeholder'])
            else:
                self.ent_busq.configure(fg=t['texto'])

        def _limpiar_busq(self):
            self.ent_busq.delete(0, 'end')
            self._en_ph_busq = False
            self._refrescar_ph_busq()
            self.ent_busq.focus_set()

        # ------------------- colapsar el buscador (v2.27)
        def _ver_buscador(self, visible):
            """Muestra u oculta el grupo del buscador de canciones.
            grid_remove recuerda la posicion, asi que grid() la restaura
            tal cual al volver a mostrarlo. El estado se guarda en
            ajustes.json (buscador_oculto)."""
            gb = self._wg.get('gb')
            if gb is None:
                return
            if visible:
                gb.grid()
                self.btn_busq_toggle.configure(text='Ocultar buscador')
            else:
                gb.grid_remove()
                self.btn_busq_toggle.configure(text='Mostrar buscador')

        def _alternar_buscador(self):
            ocultar = not bool(AJUSTES.get('buscador_oculto', False))
            AJUSTES['buscador_oculto'] = ocultar
            guardar_ajustes()
            self._ver_buscador(not ocultar)

        def _on_busq_in(self, _e=None):
            if getattr(self, '_en_ph_busq', False):
                self.ent_busq.delete(0, 'end')
                self._en_ph_busq = False
                self._refrescar_ph_busq()

        def _on_busq_out(self, _e=None):
            if not self.ent_busq.get():
                self._en_ph_busq = True
                self._poner_ph_busq()

        def _busqueda_valida(self):
            if getattr(self, '_en_ph_busq', False):
                self._log('Escribe antes el nombre de la canción a '
                          'buscar.', 'aviso')
                return None
            q = self.ent_busq.get().strip()
            if not q:
                self._log('La búsqueda está vacía.', 'aviso')
                return None
            return q

        def _accion_buscar(self):
            q = self._busqueda_valida()
            if not q:
                return
            self._guardar()
            # v2.30: la busqueda vuelve a necesitar yt-dlp (es la busqueda
            # EXACTA de la v2.27: via web de Music, no la API interna)
            if YT_DLP is None:
                self._log('yt-dlp no está instalado. Ejecuta el '
                          'instalador para instalarlo.', 'error')
                return
            self._iniciar(self._hilo_buscar, {'q': q},
                          'Buscando en YouTube Music...', 'busqueda')

        def _hilo_buscar(self, cfg):
            """v2.30: la busqueda vuelve a ser EXACTAMENTE la de la v2.27,
            la que el usuario dio por buena (las rutas rapidas por la API
            interna de la v2.28/29 traian resultados que no eran los de
            Music). Busca CANCIONES en YouTube Music (music.youtube.com
            con el filtro oficial «Canciones», una sola peticion plana de
            yt-dlp) y publica ('resultados', items, consulta). Si Music
            no responde o no trae nada, reintenta en YouTube (ytsearch)
            para no dejar al usuario sin resultados.
            IMPORTANTE: SIEMPRE termina poniendo ('fin','busqueda',...)
            en la cola (garantia de la v2.28: sin ese 'fin' los botones
            de busqueda quedarian bloqueados para siempre)."""
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            q = str(cfg['q'])
            o = {'quiet': True, 'no_warnings': True,
                 'extract_flat': True, 'socket_timeout': 30,
                 'logger': REGISTRO, 'skip_download': True}
            _anti_bot(o)
            try:
                items = []
                try:
                    log('Buscando «' + q[:60] + '» en YouTube Music...',
                        'gris')
                    url_m = ('https://music.youtube.com/search?q='
                             + quote_plus(q) + '&sp=' + SP_CANCIONES_YTM)
                    with YT_DLP.YoutubeDL(o) as ydl:
                        info = ydl.extract_info(url_m, download=False)
                    items = _items_de_busqueda(info)
                except Exception as e:
                    log('YouTube Music no respondió ('
                        + self._msg_error(e)[:90] + ').', 'aviso')
                if not items:
                    try:
                        log('Pruebo la búsqueda en YouTube...', 'gris')
                        with YT_DLP.YoutubeDL(o) as ydl:
                            info = ydl.extract_info('ytsearch12:' + q,
                                                    download=False)
                        items = _items_de_busqueda(info)
                    except Exception as e:
                        log('La búsqueda falló: ' + self._msg_error(e),
                            'error')
                        if _es_bloqueo_bot(str(e)):
                            log('YouTube pidió verificación a la '
                                'búsqueda: espera unos minutos y '
                                'vuelve a intentarlo.', 'gris')
                else:
                    # v2.27: rellenar el canal que la búsqueda plana de
                    # Music no trae (oembed público, en paralelo,
                    # best-effort: si falla, la fila queda con «—»)
                    if any(not it['canal'] for it in items):
                        _completar_canales(items[:12])
                cola.put(('resultados', items[:12], q))
            except Exception as e:  # nada debe dejar la UI colgada
                try:
                    cola.put(('log', 'Error inesperado en la búsqueda: '
                              + self._msg_error(e), 'error'))
                    cola.put(('resultados', [], q))
                except Exception:
                    pass
            finally:
                cola.put(('fin', 'busqueda', True, ''))

        def _mostrar_resultados(self, items, consulta):
            # v2.27: si el buscador estaba colapsado, se vuelve a mostrar
            if items and AJUSTES.get('buscador_oculto'):
                AJUSTES['buscador_oculto'] = False
                guardar_ajustes()
                self._ver_buscador(True)
            self._resultados_busq = items
            self.trv_busq.delete(*self.trv_busq.get_children())
            for i, it in enumerate(items):
                dur = fmt_tiem(it['dur']) if it.get('dur') else '—'
                self.trv_busq.insert('', 'end', iid=str(i),
                                     values=(it.get('titulo', '?'),
                                             it.get('canal') or '—', dur))
            if items:
                self._log(f'{len(items)} resultados para «{consulta}»: '
                          'selecciona una (o varias con Ctrl+clic) y '
                          'pulsa «Descargar seleccionadas». Doble clic '
                          'pone la URL arriba y MANTÉN el clic 3 s '
                          'sobre una fila para abrirla en tu navegador.',
                          'ok')
                self.trv_busq.selection_set('0')
            else:
                self._log('Sin resultados. Prueba con otras palabras.',
                          'aviso')

        def _filas_seleccionadas(self):
            """URLs de las filas elegidas del arbol de busqueda."""
            urls = []
            for iid in self.trv_busq.selection():
                try:
                    urls.append(self._resultados_busq[int(iid)]['url'])
                except (KeyError, IndexError, ValueError):
                    pass
            return urls

        def _accion_desc_seleccion(self):
            urls = self._filas_seleccionadas()
            if not urls:
                self._log('Selecciona antes una canción de la lista '
                          '(Ctrl+clic para varias).', 'aviso')
                return
            self._guardar()
            if YT_DLP is None:
                self._log('yt-dlp no está instalado. Ejecuta el '
                          'instalador para instalarlo.', 'error')
                return
            n = len(urls)
            self._iniciar(self._hilo_descargar, {'lote': urls},
                          f'Descargando {n} canción(es) de la búsqueda...',
                          'descarga')

        def _accion_usar_resultado(self, _e=None):
            sel = self.trv_busq.selection()
            if not sel:
                self._log('Selecciona una canción de la lista primero.',
                          'aviso')
                return
            try:
                it = self._resultados_busq[int(sel[0])]
            except (KeyError, IndexError, ValueError):
                return
            self.ent_url.delete(0, 'end')
            self.ent_url.insert(0, it['url'])
            self._en_placeholder = False
            self._refrescar_placeholder()
            self._log('URL puesta: ' + str(it.get('titulo') or ''), 'gris')

        def _on_doble_click_res(self, _e=None):
            self._accion_usar_resultado()

        # -------- mantener el clic 3 s -> abrir en el navegador (v2.28)
        def _on_press_res(self, e):
            """Click izquierdo PULSADO sobre una fila: arranca la cuenta
            atras de 3 s. Al soltar antes de tiempo se cancela."""
            self._cancelar_mantener()
            try:
                # identify('region', ...) devuelve el TEXTO 'cell'/'heading'
                region = self.trv_busq.identify('region', e.x, e.y)
            except Exception:
                return
            iid = self.trv_busq.identify_row(e.y)
            if region != 'cell' or not iid:
                return
            try:
                it = self._resultados_busq[int(iid)]
            except (KeyError, IndexError, ValueError):
                return
            url = str(it.get('url') or '')
            if not url.startswith('http'):
                return
            self._hold_iid = iid
            self._hold_url = url
            self._hold_titulo = str(it.get('titulo') or '')
            self._hold_ms = 0
            # v2.29: el objetivo de 3 s se mide en RELOJ REAL (monotónico):
            # si la interfaz va cargada y los tics llegan tarde, la barra
            # se dibuja según el tiempo realmente pasado y la canción se
            # abre a los 3 s de verdad, no a los 60 tics
            self._hold_ini = time.monotonic()
            self._hold_quedan_ult = None
            self._hold_activo = True
            # v2.29: barra de progreso ENCIMA de la fila pulsada, del
            # color del tema (negro claro / blanco oscuro / rojo Alans),
            # que crece hasta el ancho de la fila en los 3 s
            self._hold_bar_w = None
            try:
                bbox = self.trv_busq.bbox(iid)  # (x, y, ancho, alto)
            except Exception:
                bbox = None
            if bbox and len(bbox) == 4:
                self._hold_bar_w = int(bbox[2])
                # justo ENCIMA de la fila (borde superior): así el color
                # del tema contrasta con el fondo en los tres temas (en
                # Alans Touch la fila seleccionada ya es roja y una barra
                # superpuesta se camuflaría)
                self._mostrar_barra(int(bbox[1]) - 4)
            self._hold_after = self.after(50, self._mantener_tic)

        def _color_barra_hold(self):
            """Color de la barra del «mantener clic» según el tema."""
            t = TEMAS[self._tema_actual]
            return t.get('barra_hold') or t['acento']

        def _mostrar_barra(self, y):
            """Coloca la barra (a 0 px de ancho) sobre el borde superior
            de la fila pulsada."""
            if self._hold_bar is None:
                self._hold_bar = tk.Canvas(self.trv_busq, highlightthickness=0,
                                           bd=0)
            try:
                self._hold_bar.configure(bg=self._color_barra_hold())
                self._hold_bar.place(x=0, y=max(0, y), width=0, height=4)
            except Exception:
                self._hold_bar = None

        def _ocultar_barra(self):
            if self._hold_bar is not None:
                try:
                    self._hold_bar.place_forget()
                except Exception:
                    pass

        def _mantener_tic(self):
            """Un tic cada 50 ms mientras el clic sigue pulsado: la barra
            crece sobre la fila y al llegar a los 3 s (medidos en reloj
            real, no en número de tics) se abre la URL."""
            self._hold_after = None
            if not self._hold_activo:
                return
            self._hold_ms = int((time.monotonic() - self._hold_ini) * 1000)
            if self._hold_bar is not None and self._hold_bar_w:
                try:
                    ancho = int(self._hold_bar_w *
                                min(1.0, self._hold_ms / 3000.0))
                    self._hold_bar.place(width=ancho, height=4)
                except Exception:
                    pass
            if self._hold_ms >= 3000:
                self._hold_activo = False
                self._ocultar_barra()
                try:
                    webbrowser.open_new_tab(self._hold_url)
                except Exception as ex:
                    self._log('No se pudo abrir el navegador: '
                              + self._msg_error(ex), 'aviso')
                    self.lbl_estado.configure(text='Listo.')
                    return
                self.lbl_estado.configure(text='Abierta en el navegador.')
                self._log('Abierta en tu navegador: ' + self._hold_titulo,
                          'ok')
                return
            quedan = max(1, (3000 - self._hold_ms + 999) // 1000)
            if quedan != self._hold_quedan_ult:
                self._hold_quedan_ult = quedan
                self.lbl_estado.configure(
                    text='Sigue pulsando... se abre en el navegador en '
                         + str(quedan) + ' s')
            self._hold_after = self.after(50, self._mantener_tic)

        def _cancelar_mantener(self):
            if self._hold_after is not None:
                try:
                    self.after_cancel(self._hold_after)
                except Exception:
                    pass
                self._hold_after = None
                # se solto antes de los 3 s: devolver el estado
                if not self._ocupado:
                    self.lbl_estado.configure(text='Listo.')
            self._hold_activo = False
            self._ocultar_barra()   # v2.29: quitar la barra
            self._hold_ms = 0
            self._hold_quedan_ult = None

        def _on_release_res(self, _e=None):
            self._cancelar_mantener()

        def _on_motion_res(self, e):
            # si el dedo se desliza a OTRA fila, se cancela; moverse
            # dentro de la misma fila no rompe la cuenta
            if self._hold_activo and self._hold_iid:
                try:
                    if self.trv_busq.identify_row(e.y) != self._hold_iid:
                        self._cancelar_mantener()
                except Exception:
                    self._cancelar_mantener()

        # ------------------------------------------------ tema
        def _aplicar_tema(self):
            t = TEMAS[self._tema_actual]
            w = self._wg
            self.configure(bg=t['fondo'])
            for nombre in ('marco', 'f0', 'gu', 'gf', 'fc', 'ge',
                           'gb', 'fbu', 'fres', 'facc'):
                w[nombre].configure(bg=t['fondo'])
            for lf in (w['gu'], w['gf'], w['ge'], w['gb']):
                lf.configure(bg=t['fondo'], fg=t['texto2'])
            for nombre in ('lbl_tema', 'lbl_fmt', 'lbl_cal', 'lbl_car'):
                w[nombre].configure(bg=t['fondo'], fg=t['texto'])
            self.lbl_busq.configure(bg=t['fondo'], fg=t['texto2'])
            self.lbl_estimacion.configure(bg=t['fondo'], fg=t['texto'])
            self.lbl_estado.configure(bg=t['fondo'], fg=t['texto2'])
            self.ent_url.configure(
                bg=t['campo'], fg=t['texto'], insertbackground=t['texto'],
                highlightbackground=t['campo_borde'],
                highlightcolor=t['acento'],
                disabledbackground=t['campo'], disabledforeground=t['texto2'])
            # v2.27: el campo del buscador tambien se colorea (antes se
            # quedaba con el fondo blanco del sistema y el texto claro
            # de los temas Oscuro/Alans Touch era invisible)
            self.ent_busq.configure(
                bg=t['campo'], fg=t['texto'], insertbackground=t['texto'],
                highlightbackground=t['campo_borde'],
                highlightcolor=t['acento'],
                disabledbackground=t['campo'],
                disabledforeground=t['texto2'])
            self.ent_carpeta.configure(
                bg=t['campo'], fg=t['texto'], insertbackground=t['texto'],
                highlightbackground=t['campo_borde'],
                highlightcolor=t['acento'])
            self.chk_embeber.configure(
                bg=t['fondo'], fg=t['texto'], activebackground=t['fondo'],
                activeforeground=t['texto'], selectcolor=t['campo'])
            # v2.32: los botones de la ventana de Opciones viven TAMBIEN
            # en esta lista (los crea _boton). Si esa ventana se abrió y
            # se cerró, sus botones quedan destruidos: el primer botón
            # muerto revientaba el bucle con TclError («invalid command
            # name») y _aplicar_tema se quedaba A MEDIAS — la cinta roja,
            # la tabla, los desplegables, el registro y la tipografía
            # mono seguían con el tema anterior («hardcodeados») aunque
            # eligieras Claro u Oscuro. Ahora los botones muertos se
            # sacan de la lista y el bucle NUNCA se aborta.
            vivos = []
            for b in self._btns:
                try:
                    if not b.winfo_exists():
                        continue
                    b.configure(bg=t['boton'], fg=t['boton_txt'],
                                activebackground=t['boton_act'],
                                activeforeground=t['boton_txt'],
                                disabledforeground=t['texto2'])
                    vivos.append(b)
                except Exception:
                    pass
            self._btns = vivos
            # v2.26/27: cinta roja superior solo en Alans Touch (fila 0
            # del grid, todo el ancho; grid_remove y grid() recuerdan la
            # posición al cambiar de tema)
            if t.get('cinta'):
                self.cinta.configure(bg=t['cinta'], height=2)
                self.cinta.grid()
            else:
                self.cinta.grid_remove()
            # v2.26: tipografia del tema (mono en Alans Touch)
            f_map = {'ui': self._fu('ui'), 'btn': self._fu('btn'),
                     'btn_g': self._fu('btn_g'), 'log': self._fu('log')}
            # v2.32: como con los botones, los registros de fuentes de
            # ventanas cerradas (Opciones) se sacan de la lista en vez
            # de acumularse para siempre
            reg_f_vivos = []
            for wdg, rol in list(getattr(self, '_reg_f', [])):
                try:
                    if not wdg.winfo_exists():
                        continue
                    wdg.configure(font=f_map[rol])
                    reg_f_vivos.append((wdg, rol))
                except Exception:
                    pass
            self._reg_f = reg_f_vivos
            self.txt_log.configure(bg=t['log'], fg=t['log_txt'],
                                   insertbackground=t['log_txt'])
            self.txt_log.tag_configure('info', foreground=t['log_txt'])
            self.txt_log.tag_configure('gris', foreground=t['texto2'])
            # v2.32: la fuente del titulo del registro usa la familia
            # del tema (antes «Consolas» fija, que en Linux no existe y
            # Tk la sustituia a ciegas)
            self.txt_log.tag_configure('titulo', foreground=t['texto'],
                                       font=(self._fu('log')[0], 10,
                                             'bold'))
            self.txt_log.tag_configure('ok', foreground=t['ok'])
            self.txt_log.tag_configure('aviso', foreground=t['aviso'])
            self.txt_log.tag_configure('error', foreground=t['error'])
            est = self._estilo
            est.configure('gx.TCombobox',
                          fieldbackground=t['campo'], background=t['boton'],
                          foreground=t['texto'], arrowcolor=t['texto'],
                          bordercolor=t['campo_borde'],
                          lightcolor=t['campo_borde'],
                          darkcolor=t['campo_borde'],
                          insertcolor=t['texto'])
            est.map('gx.TCombobox',
                    fieldbackground=[('readonly', t['campo'])],
                    foreground=[('readonly', t['texto'])])
            est.configure('gx.Horizontal.TProgressbar',
                          troughcolor=t['trough'], background=t['acento'],
                          bordercolor=t['fondo'], lightcolor=t['acento'],
                          darkcolor=t['acento'])
            # v2.26: estilo del arbol de resultados de busqueda
            est.configure('Resultados.Treeview',
                          background=t['campo'], fieldbackground=t['campo'],
                          foreground=t['texto'], rowheight=22,
                          font=self._fu('ui'))
            est.configure('Resultados.Treeview.Heading',
                          background=t.get('panel', t['boton']),
                          foreground=t['texto'], relief='flat',
                          font=self._fu('ui'))
            est.map('Resultados.Treeview',
                    background=[('selected',
                                 t.get('seleccion', t['acento']))],
                    foreground=[('selected', t['boton_txt'])])
            est.map('Resultados.Treeview.Heading',
                    background=[('active', t['boton_act'])])
            # v2.26: scrollbar a juego con el tema
            est.configure('gx.Vertical.TScrollbar',
                          troughcolor=t['trough'], background=t['boton'],
                          bordercolor=t['campo_borde'],
                          arrowcolor=t['texto'], lightcolor=t['boton'],
                          darkcolor=t['boton'])
            est.map('gx.Vertical.TScrollbar',
                    background=[('active', t['boton_act'])])
            self.option_add('*TCombobox*Listbox.background', t['campo'])
            self.option_add('*TCombobox*Listbox.foreground', t['texto'])
            self.option_add('*TCombobox*Listbox.font', self._fu('ui'))
            self.option_add('*TCombobox*Listbox.selectBackground',
                            t['boton_act'])
            self.option_add('*TCombobox*Listbox.selectForeground',
                            t['boton_txt'])
            self._refrescar_placeholder()
            self._refrescar_ph_busq()
            self._aplicar_tema_opciones()

        def _refrescar_placeholder(self):
            t = TEMAS[self._tema_actual]
            if self._en_placeholder:
                self.ent_url.configure(fg=t['placeholder'])
            else:
                self.ent_url.configure(fg=t['texto'])

        # ------------------------------------------------ eventos
        def _conectar_eventos(self):
            self.cmb_tema.bind('<<ComboboxSelected>>', self._on_tema)
            self.cmb_formato.bind('<<ComboboxSelected>>', self._on_formato)
            self.cmb_calidad.bind('<<ComboboxSelected>>', lambda e: self._guardar())
            self.chk_embeber.configure(command=self._guardar)
            self.ent_url.bind('<FocusIn>', self._on_focus_url_in)
            self.ent_url.bind('<FocusOut>', self._on_focus_url_out)
            self.ent_url.bind('<Return>', lambda e: self._accion_descargar())
            # v2.26: busqueda
            self.ent_busq.bind('<FocusIn>', self._on_busq_in)
            self.ent_busq.bind('<FocusOut>', self._on_busq_out)
            self.ent_busq.bind('<Return>', lambda e: self._accion_buscar())
            self.trv_busq.bind('<Double-1>', self._on_doble_click_res)
            # v2.28: mantener el clic izquierdo 3 s sobre una fila
            # abre su URL en el navegador predeterminado
            self.trv_busq.bind('<ButtonPress-1>', self._on_press_res)
            # Tk entrega como «doble» la segunda pulsacion que llega
            # rapido (tambien con eventos sinteticos): mantener 3 s
            # tras un doble clic debe funcionar igual
            self.trv_busq.bind('<Double-ButtonPress-1>', self._on_press_res)
            self.trv_busq.bind('<ButtonRelease-1>', self._on_release_res)
            self.trv_busq.bind('<B1-Motion>', self._on_motion_res)
            self.ent_carpeta.bind('<FocusOut>', self._on_carpeta_escrita)
            self.protocol('WM_DELETE_WINDOW', self._al_cerrar)
            self.bind('<Control-u>', lambda e: self._accion_actualizar())
            self.bind('<Control-l>', lambda e: self._limpiar_log())
            self.bind('<Control-U>', lambda e: self._accion_actualizar())

        def _on_focus_url_in(self, _e=None):
            if self._en_placeholder:
                self.ent_url.delete(0, 'end')
                self._en_placeholder = False
                self._refrescar_placeholder()

        def _on_focus_url_out(self, _e=None):
            if not self.ent_url.get():
                self._en_placeholder = True
                self._poner_placeholder()
                self._refrescar_placeholder()

        def _on_tema(self, _e=None):
            self._tema_actual = self.cmb_tema.get()
            AJUSTES['tema'] = self._tema_actual
            guardar_ajustes()
            self._aplicar_tema()

        def _on_formato(self, _e=None):
            fmt = self._fmt_actual()
            self._recargar_calidades(fmt)
            self._guardar()
            self.lbl_estimacion.configure(
                text='Introduce una URL y pulsa Estimar.',
                fg=TEMAS[self._tema_actual]['texto'])

        def _fmt_actual(self):
            texto = self.cmb_formato.get()
            for clave, f in FORMATOS.items():
                if f['texto'] == texto:
                    return clave
            return 'AAC'

        def _recargar_calidades(self, clave_fmt, calidad_previa=None):
            f = FORMATOS[clave_fmt]
            self.cmb_calidad['values'] = f['calidades']
            if calidad_previa and calidad_previa in f['calidades']:
                self.cmb_calidad.set(calidad_previa)
            else:
                self.cmb_calidad.set(f['defecto'])
            AJUSTES['formato'] = clave_fmt
            AJUSTES['calidad'] = self.cmb_calidad.get()

        def _guardar(self):
            AJUSTES['formato'] = self._fmt_actual()
            AJUSTES['calidad'] = self.cmb_calidad.get()
            AJUSTES['embeber'] = bool(self.var_embeber.get())
            AJUSTES['destino'] = self.ent_carpeta.get().strip()
            guardar_ajustes()

        def _on_carpeta_escrita(self, _e=None):
            p = ruta_expand(self.ent_carpeta.get())
            try:
                p.mkdir(parents=True, exist_ok=True)
                AJUSTES['destino'] = str(p)
                guardar_ajustes()
            except OSError as e:
                self._log(f'No se pudo usar esa carpeta: {e}', 'error')

        def _cambiar_carpeta(self):
            actual = self.ent_carpeta.get().strip() or AJUSTES['destino']
            act = ruta_expand(actual)
            nueva = filedialog.askdirectory(
                title='Elige la carpeta donde guardar las descargas',
                initialdir=act if act.is_dir() else str(Path.home()))
            if not nueva:
                return
            try:
                Path(nueva).mkdir(parents=True, exist_ok=True)
            except OSError as e:
                messagebox.showerror('Carpeta no válida', str(e))
                return
            self.ent_carpeta.delete(0, 'end')
            self.ent_carpeta.insert(0, nueva)
            AJUSTES['destino'] = nueva
            guardar_ajustes()
            self._log('Carpeta de guardado: ' + nueva, 'gris')

        def _abrir_destino(self):
            # v2.28: expandir ~ y variables de entorno (antes una ruta
            # con ~ creaba una carpeta literal «~/...» relativa y nada
            # se abria) y avisar si el gestor de archivos no se abrio.
            p = ruta_expand(self.ent_carpeta.get())
            try:
                p.mkdir(parents=True, exist_ok=True)
            except OSError:
                pass
            if abrir_carpeta(p):
                self._log('Carpeta abierta: ' + str(p), 'gris')
            else:
                self._log('No se pudo abrir la carpeta «' + str(p)
                          + '»: no hay xdg-open/gio ni gestor de archivos. '
                          'Abre la ruta a mano; las descargas NO se '
                          'ven afectadas.', 'aviso')

        # ------------------------------------ opciones (v2.25, ambos SO)
        def _abrir_opciones(self):
            w = getattr(self, '_win_op', None)
            if w is not None and w.winfo_exists():
                w.deiconify()
                w.lift()
                w.focus_force()
                return
            t = TEMAS[self._tema_actual]
            w = tk.Toplevel(self)
            self._win_op = w
            self._op_wg = {'labels_t': [], 'labels_2': []}
            w.title('Opciones de MusikALAN')
            w.configure(bg=t['fondo'])
            w.resizable(False, False)
            w.transient(self)
            marco = tk.Frame(w, bg=t['fondo'])
            marco.pack(fill='both', expand=True, padx=14, pady=12)
            self._op_wg['marco'] = marco

            l = tk.Label(marco, text='Opciones', font=self._fu('btn_g'),
                         anchor='w')
            l.pack(anchor='w')
            self._op_wg['labels_t'].append(l)
            l = tk.Label(marco, anchor='w', justify='left', wraplength=520,
                         font=self._fu('ui'),
                         text=f'MusikALAN v{APP_V}   ·   programa en: '
                              f'{APP_DIR}')
            l.pack(anchor='w', pady=(2, 10))
            self._op_wg['labels_2'].append(l)

            # --- grupo: Descargas --------------------------------------
            gd = tk.LabelFrame(marco, text='Descargas', font=self._fu('ui'),
                               relief='solid', bd=1)
            gd.pack(fill='x', pady=5)
            self._op_wg['gd'] = gd
            self._op_lbl_carpeta = tk.Label(gd, anchor='w', justify='left',
                                            wraplength=520,
                                            font=self._fu('ui'))
            self._op_lbl_carpeta.grid(row=0, column=0, columnspan=3,
                                      sticky='ew', padx=8, pady=(8, 2))
            self._op_wg['labels_t'].append(self._op_lbl_carpeta)
            fop = tk.Frame(gd, bg=t['fondo'])
            fop.grid(row=1, column=0, columnspan=3, sticky='ew', padx=8,
                     pady=(2, 4))
            self._op_wg['fop'] = fop
            self._boton(fop, 'Abrir carpeta de música',
                        self._op_abrir_carpeta).grid(row=0, column=0,
                                                     sticky='w', ipady=3)
            self._boton(fop, 'Cambiar carpeta de descargas...',
                        self._op_cambiar_carpeta).grid(row=0, column=1,
                                                       sticky='w',
                                                       padx=(8, 0), ipady=3)
            self._boton(fop, 'Restablecer carpeta por defecto',
                        self._op_reset_carpeta).grid(row=1, column=0,
                                                     columnspan=2,
                                                     sticky='w', ipady=3,
                                                     pady=(8, 0))
            l = tk.Label(gd, anchor='w', justify='left', wraplength=520,
                         font=self._fu('ui'),
                         text='La música se guarda directamente en esa '
                              'carpeta, sin subcarpetas.')
            l.grid(row=2, column=0, columnspan=3, sticky='w', padx=8,
                   pady=(2, 8))
            self._op_wg['labels_2'].append(l)

            # --- grupo: Metadatos (v2.31) -------------------------------
            # Completa artista/titulo/album/URL de las canciones de la
            # carpeta de descargas que no llevan etiquetas; junto a el,
            # los botones de abrir/cambiar ESA carpeta.
            gm = tk.LabelFrame(marco, text='Metadatos de las canciones',
                               font=self._fu('ui'), relief='solid', bd=1)
            gm.pack(fill='x', pady=5)
            self._op_wg['gm'] = gm
            lm = tk.Label(gm, anchor='w', justify='left', wraplength=520,
                          font=self._fu('ui'),
                          text='Pone artista, titulo, album y la URL de la '
                               'cancion (en el comentario) a los archivos de '
                               'la carpeta de descargas que NO llevan '
                               'etiquetas. Los que ya las tienen no se '
                               'tocan. Cada archivo se busca en YouTube '
                               'Music (la misma busqueda del buscador), '
                               'asi que tarda unos segundos por cancion.')
            lm.grid(row=0, column=0, columnspan=3, sticky='w', padx=8,
                    pady=(8, 2))
            self._op_wg['labels_2'].append(lm)
            self._op_lbl_meta = tk.Label(gm, anchor='w', justify='left',
                                         wraplength=520, font=self._fu('ui'))
            self._op_lbl_meta.grid(row=1, column=0, columnspan=3,
                                   sticky='ew', padx=8, pady=(2, 2))
            self._op_wg['labels_t'].append(self._op_lbl_meta)
            fme = tk.Frame(gm, bg=t['fondo'])
            fme.grid(row=2, column=0, columnspan=3, sticky='w', padx=8,
                     pady=(2, 4))
            self._op_wg['fme'] = fme
            self.btn_op_meta = self._boton(
                fme, 'Completar metadatos de la carpeta...',
                self._op_completar_metadatos)
            self.btn_op_meta.grid(row=0, column=0, sticky='w', ipady=3)
            self._boton(fme, 'Abrir carpeta',
                        self._op_abrir_carpeta).grid(row=0, column=1,
                                                     sticky='w', ipady=3,
                                                     padx=(8, 0))
            self._boton(fme, 'Cambiar carpeta...',
                        self._op_cambiar_carpeta).grid(row=0, column=2,
                                                       sticky='w', ipady=3,
                                                       padx=(8, 0))

            # --- grupo: Programa ---------------------------------------
            gp = tk.LabelFrame(marco, text='Programa', font=self._fu('ui'),
                               relief='solid', bd=1)
            gp.pack(fill='x', pady=5)
            self._op_wg['gp'] = gp
            self._op_lbl_inst = tk.Label(gp, anchor='w', justify='left',
                                         wraplength=520,
                                         font=self._fu('ui'))
            self._op_lbl_inst.grid(row=0, column=0, columnspan=2,
                                   sticky='ew', padx=8, pady=(8, 2))
            self._op_wg['labels_2'].append(self._op_lbl_inst)
            fpr = tk.Frame(gp, bg=t['fondo'])
            fpr.grid(row=1, column=0, columnspan=2, sticky='w', padx=8,
                     pady=(2, 4))
            self._op_wg['fpr'] = fpr
            self._boton(fpr, 'Actualizar / reparar programa...',
                        self._opciones_reinstalar).grid(row=0, column=0,
                                                        sticky='w', ipady=3)
            l = tk.Label(gp, anchor='w', justify='left', wraplength=520,
                         font=self._fu('ui'),
                         text='Abre el instalador en una ventana nueva: '
                              'busca versiones nuevas, instala lo que '
                              'falte (yt-dlp, FFmpeg...) y repara los '
                              'iconos y el comando. Esta ventana se '
                              'cierra y el programa se abre de nuevo '
                              'solo.')
            l.grid(row=2, column=0, columnspan=2, sticky='w', padx=8,
                   pady=(2, 8))
            self._op_wg['labels_2'].append(l)

            # --- grupo: Desinstalar (SIEMPRE el último) ----------------
            gz = tk.LabelFrame(marco, text='Desinstalar', font=self._fu('ui'),
                               relief='solid', bd=1)
            gz.pack(fill='x', pady=(5, 0))
            self._op_wg['gz'] = gz
            bdes = tk.Button(gz, text='Desinstalar MusikALAN...',
                             command=self._opciones_desinstalar,
                             font=self._fu('btn'), relief='flat', bd=0,
                             cursor='hand2', bg='#a03030', fg='#ffffff',
                             activebackground='#c04343',
                             activeforeground='#ffffff', takefocus=0)
            bdes.grid(row=0, column=0, sticky='w', padx=8, pady=(8, 2),
                      ipady=3, ipadx=8)
            # v2.31: sin enlaces <Enter>/<Leave> a mano; el
            # activebackground de arriba ya ilumina al pasar el ratón y
            # Tk restaura el rojo normal al salir (antes el <Leave> a
            # mano era el que dejaba el boton teñido).
            if os.name == 'nt':
                txt_b = ('Borra el programa y sus datos (incluidos su '
                         'Python y su FFmpeg portátiles) y el instalador '
                         '.bat. Tu música descargada NO se toca.')
            else:
                txt_b = ('Borra el programa, el instalador, el icono del '
                         'escritorio, la entrada del menú, el comando '
                         '«musikalan» y los ajustes. Tu música descargada '
                         'NO se toca.')
            l = tk.Label(gz, anchor='w', justify='left', wraplength=520,
                         font=self._fu('ui'),
                         text=txt_b)
            l.grid(row=1, column=0, columnspan=2, sticky='w', padx=8,
                   pady=(2, 8))
            self._op_wg['labels_2'].append(l)

            self._op_refrescar()
            self._aplicar_tema_opciones()
            # v2.26: registrar las fuentes de esta ventana para el cambio
            # de tema en vivo
            self._registrar_fuentes(w)

        def _op_refrescar(self):
            w = getattr(self, '_win_op', None)
            if w is None or not w.winfo_exists():
                return
            self._op_lbl_carpeta.configure(
                text='Carpeta de descargas actual:\n'
                     + str(AJUSTES.get('destino', '')))
            inst = self._ruta_instalador()
            self._op_lbl_inst.configure(
                text='Instalador: ' + (inst if inst else 'no encontrado'))
            self._op_lbl_meta.configure(
                text='Carpeta a revisar: '
                     + str(AJUSTES.get('destino', '')))

        def _op_abrir_carpeta(self):
            self._abrir_destino()
            self._op_refrescar()

        def _op_cambiar_carpeta(self):
            self._cambiar_carpeta()
            self._op_refrescar()

        def _op_reset_carpeta(self):
            por_defecto = _destino_por_defecto()
            AJUSTES['destino'] = str(por_defecto)
            guardar_ajustes()
            self.ent_carpeta.delete(0, 'end')
            self.ent_carpeta.insert(0, str(por_defecto))
            self._log('Carpeta de guardado restablecida: '
                      + str(por_defecto), 'gris')
            self._op_refrescar()

        def _op_completar_metadatos(self):
            """v2.31: etiqueta las canciones de la carpeta de descargas
            que no llevan metadatos (artista/titulo/album/URL)."""
            if self._ocupado:
                self._log('Ya hay una tarea en curso; espera a que '
                          'termine.', 'aviso')
                return
            carpeta = str(AJUSTES.get('destino') or '').strip()
            if not carpeta or not Path(carpeta).is_dir():
                self._log('La carpeta de descargas no existe: '
                          + (carpeta or '(vacía)'), 'error')
                return
            try:
                import mutagen  # noqa: F401 (el motor de las etiquetas)
            except Exception:
                self._log('mutagen no está instalado; ejecuta el '
                          'instalador (Actualizar / reparar programa) '
                          'y prueba de nuevo.', 'error')
                return
            if YT_DLP is None:
                self._log('yt-dlp no está instalado; ejecuta el '
                          'instalador (Actualizar / reparar programa) '
                          'y prueba de nuevo.', 'error')
                return
            if not messagebox.askyesno(
                    'Completar metadatos',
                    'Se van a revisar los archivos de música de:\n'
                    + carpeta
                    + '\n\nSolo se etiquetan los que NO llevan artista o '
                      'titulo; los que ya las tienen no se tocan.\n'
                      '¿Continuar?'):
                return
            self._iniciar(self._hilo_metadatos, {'carpeta': carpeta},
                          'Completando metadatos...', 'metadatos')

        def _hilo_metadatos(self, cfg):
            """v2.31: recorre la carpeta de descargas, y a cada archivo de
            audio que no lleve artista o titulo le pone sus metadatos:
            artista, titulo, album y la URL de la cancion (en el
            comentario, como en las descargas). REUTILIZA aplicar_tags
            (el mismo escritor de etiquetas de las descargas, con el
            faststart de los M4A y el ID3 de las cajas free) y la MISMA
            busqueda de YouTube Music del buscador (la EXACTA de la
            v2.27/30). SIEMPRE termina poniendo ('fin','metadatos',...)
            en la cola."""
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            carpeta = Path(cfg['carpeta'])
            try:
                archivos = sorted(
                    a for a in carpeta.iterdir()
                    if a.is_file()
                    and a.suffix.lower() in EXTS_ETIQUETABLES
                    and not a.name.endswith('.part'))
                pendientes = []
                for a in archivos:
                    tg = _tags_de_archivo(a)
                    # falta CUALQUIERA de los cuatro (titulo, artista,
                    # album o URL) -> es de las «que no tienen»: se
                    # completa lo que falte SIN pisar lo que ya esta
                    if not (tg['titulo'] and tg['artista']
                            and tg['album'] and tg['url']):
                        pendientes.append((a, tg))
                log('Carpeta revisada: %d archivo(s) de música, %d '
                    'sin etiquetas completas.'
                    % (len(archivos), len(pendientes)), 'titulo')
                if not pendientes:
                    log('Todas las canciones ya llevan sus metadatos '
                        '(titulo, artista, album y URL). Nada que hacer.',
                        'ok')
                    # IMPORTANTE: terminar SIEMPRE con el evento de fin,
                    # si no, _ocupado se quedaria en True y ninguna tarea
                    # volveria a arrancar (la garantia de la v2.28)
                    cola.put(('fin', 'metadatos', True, ''))
                    return
                log('Buscando cada una en YouTube Music (puede tardar '
                    'unos segundos por archivo)...', 'gris')
                hechas = sin_datos = sin_res = 0
                sin_seguidas = 0
                for i, (a, tg) in enumerate(pendientes, 1):
                    log('[%d/%d] %s' % (i, len(pendientes), a.name), 'gris')
                    stem = a.stem
                    if ' - ' in stem:
                        art_nom, tit_nom = (x.strip()
                                            for x in stem.split(' - ', 1))
                    else:
                        art_nom, tit_nom = '', stem.strip()
                    item = None
                    if not (tg['artista'] and tg['url']):
                        # la consulta usa lo MEJOR que hay: etiquetas
                        # ya escritas > nombre del archivo
                        q = ((tg['artista'] or art_nom) + ' '
                             + (tg['titulo'] or tit_nom)).strip() or stem
                        item = _buscar_una_en_ytm(q)
                        if item is None:
                            sin_seguidas += 1
                            log('  sin resultados en YouTube Music para '
                                '«' + q[:60] + '»', 'aviso')
                            if sin_seguidas >= 3:
                                raise RuntimeError(
                                    'YouTube Music no responde (varios '
                                    'intentos seguidos): se detiene para '
                                    'no insistir. Espera unos minutos y '
                                    'vuelve a intentarlo; lo etiquetado '
                                    'hasta aqui queda bien.')
                            sin_res += 1
                            continue
                        sin_seguidas = 0
                        time.sleep(0.4)   # suave con YouTube
                    artista = tg['artista'] or art_nom
                    titulo = tg['titulo'] or tit_nom
                    url = tg['url']
                    dur = None
                    if item:
                        if not artista:
                            artista = str(item.get('canal') or '')
                        if not titulo:
                            titulo = str(item.get('titulo') or '')
                        if not url:
                            url = str(item.get('url') or '')
                        dur = item.get('dur')
                    album = tg['album'] or artista or 'YouTube'
                    if not artista and not titulo:
                        log('  sin datos suficientes (ni en el nombre ni '
                            'en YouTube Music); se deja como está.',
                            'aviso')
                        sin_datos += 1
                        continue
                    info = {'title': titulo, 'artist': artista,
                            'album': album, 'webpage_url': url}
                    if dur:
                        info['duration'] = dur
                    aplicar_tags(info, a, log, caratula=None)
                    hechas += 1
                resumen = 'Listo: %d archivo(s) etiquetados' % hechas
                if sin_res:
                    resumen += ', %d sin resultados en YouTube Music' % sin_res
                if sin_datos:
                    resumen += ', %d sin datos suficientes' % sin_datos
                resumen += '.'
                log(resumen, 'ok')
            except Exception as e:
                log('Metadatos interrumpidos: '
                    + self._msg_error(e), 'error')
                cola.put(('fin', 'metadatos', False,
                          'No se pudieron completar todos los '
                          'metadatos. Revisa el registro.'))
                return
            cola.put(('fin', 'metadatos', True, ''))

        def _aplicar_tema_opciones(self):
            w = getattr(self, '_win_op', None)
            if w is None or not w.winfo_exists():
                return
            t = TEMAS[self._tema_actual]
            wg = getattr(self, '_op_wg', {})
            for k in ('marco', 'gd', 'gp', 'gz', 'fop', 'fpr', 'gm',
                      'fme'):
                try:
                    wg[k].configure(bg=t['fondo'])
                except Exception:
                    pass
            for k in ('gd', 'gp', 'gz'):
                try:
                    wg[k].configure(bg=t['fondo'], fg=t['texto2'])
                except Exception:
                    pass
            for lbl in wg.get('labels_t', ()):
                try:
                    lbl.configure(bg=t['fondo'], fg=t['texto'])
                except Exception:
                    pass
            for lbl in wg.get('labels_2', ()):
                try:
                    lbl.configure(bg=t['fondo'], fg=t['texto2'])
                except Exception:
                    pass

        def _ruta_instalador(self):
            p = str(AJUSTES.get('instalador') or '').strip()
            if p and Path(p).is_file():
                return p
            if os.name == 'nt':
                for d in (Path.home() / 'Downloads',
                          Path.home() / 'Descargas', Path.home()):
                    c = d / 'DescargadorMusica.bat'
                    if c.is_file():
                        return str(c)
            else:
                c = Path.home() / 'MusikALAN.sh'
                if c.is_file():
                    return str(c)
            return None

        def _buscar_terminal(self):
            for t in ('qterminal', 'konsole', 'gnome-terminal',
                      'xfce4-terminal', 'mate-terminal', 'lxterminal',
                      'terminator', 'alacritty', 'kitty', 'tilix', 'xterm',
                      'x-terminal-emulator'):
                p = shutil.which(t)
                if p:
                    return p
            return None

        def _opciones_reinstalar(self):
            inst = self._ruta_instalador()
            if not inst:
                messagebox.showerror(
                    'Actualizar / reparar',
                    'No encuentro el instalador de MusikALAN.\n\n'
                    + ('Vuelve a descargar el archivo '
                       'DescargadorMusica.bat.'
                       if os.name == 'nt' else
                       'Vuelve a instalarlo con el comando de un solo '
                       'paso de la página del proyecto.'))
                return
            r = messagebox.askyesno(
                'Actualizar / reparar',
                'Se abrirá el instalador en una ventana nueva:\n'
                + inst + '\n\n'
                'Comprueba si hay versión nueva, instala lo que falte y '
                'repara el programa. Al terminar, MusikALAN se abre de '
                'nuevo y esta ventana se cierra.\n\n¿Continuar?')
            if not r:
                return
            try:
                if os.name == 'nt':
                    subprocess.Popen(['cmd', '/c', 'start', '', inst],
                                     close_fds=True)
                else:
                    term = self._buscar_terminal()
                    if not term:
                        messagebox.showerror(
                            'Actualizar / reparar',
                            'No se encontró ninguna terminal. Ábrelo '
                            'desde tu terminal:\n  bash "' + inst + '"')
                        return
                    orden = ('bash "$0"; rc=$?; if [ $rc -ne 0 ]; then '
                             'echo; read -r -p "[MusikALAN] Pulsa Enter '
                             'para cerrar esta ventana..." _; fi; '
                             'exit $rc')
                    if Path(term).name == 'gnome-terminal':
                        subprocess.Popen([term, '--', 'bash', '-c',
                                          orden, inst],
                                         start_new_session=True)
                    else:
                        subprocess.Popen([term, '-e', 'bash', '-c',
                                          orden, inst],
                                         start_new_session=True)
            except Exception as e:
                messagebox.showerror('Actualizar / reparar',
                                     'No se pudo abrir el instalador: '
                                     + str(e))
                return
            self.destroy()
            os._exit(0)

        def _opciones_desinstalar(self):
            if os.name == 'nt':
                base = os.environ.get('APPDATA') or str(
                    Path.home() / 'AppData' / 'Roaming')
                detalle = (' · El programa y sus datos: '
                           + str(Path(base) / 'MusikALAN')
                           + ' (incluye su Python y su FFmpeg portátiles)')
            else:
                detalle = (' · El programa: ' + str(APP_DIR) +
                           '\n · El instalador: '
                           + str(self._ruta_instalador()
                                 or Path.home() / 'MusikALAN.sh') +
                           '\n · El icono del escritorio y la entrada del '
                           'menú de aplicaciones'
                           '\n · El comando «musikalan» (fish y '
                           '~/.local/bin)'
                           '\n · Los ajustes guardados')
            r = messagebox.askyesno(
                'Desinstalar MusikALAN',
                '¿Seguro que quieres DESINSTALAR MusikALAN?\n\n'
                'Se eliminará:\n' + detalle + '\n\n'
                'Tu música descargada NO se toca. Esta ventana se cerrará '
                'al terminar; para volver a usar el programa, instálalo '
                'de nuevo como la primera vez.\n\n¿Continuar?')
            if not r:
                return
            fallos = _desinstalar_programa()
            if fallos and os.name != 'nt':
                messagebox.showwarning(
                    'Desinstalado (con avisos)',
                    'MusikALAN se ha desinstalado, pero no se pudieron '
                    'borrar estos archivos (bórralos a mano si quieres):\n\n'
                    + '\n'.join(' · ' + f for f in fallos[:8]))
            else:
                messagebox.showinfo(
                    'Desinstalado',
                    'MusikALAN se ha desinstalado.\n\n¡Hasta pronto!')
            if os.name == 'nt':
                _limpieza_diferida_windows()
            self.destroy()
            os._exit(0)

        def _al_cerrar(self):
            if self._ocupado and not messagebox.askokcancel(
                    'Salir', 'Hay una tarea en curso. '
                    '¿Seguro que quieres salir?'):
                return
            self.destroy()

        # ------------------------------------------------ registro (log)
        def _log(self, msg, tag='info'):
            self.txt_log.configure(state='normal')
            n_lineas = int(self.txt_log.index('end-1c').split('.')[0])
            if n_lineas > 900:
                self.txt_log.delete('1.0', '200.0')
            self.txt_log.insert('end', str(msg) + '\n', tag)
            self.txt_log.see('end')
            self.txt_log.configure(state='disabled')

        def _limpiar_log(self):
            self.txt_log.configure(state='normal')
            self.txt_log.delete('1.0', 'end')
            self.txt_log.configure(state='disabled')

        def _bombear_cola(self):
            try:
                while True:
                    ev = self.cola.get_nowait()
                    tipo = ev[0]
                    if tipo == 'log':
                        self._log(ev[1], ev[2])
                    elif tipo == 'prog':
                        pct, texto = ev[1], ev[2]
                        if pct is None:
                            self.barra.stop()
                            self.barra.configure(mode='indeterminate')
                            self.barra.start(60)
                        else:
                            self.barra.stop()
                            self.barra.configure(mode='determinate')
                            self.barra.configure(value=max(0, min(100, pct)))
                        self.lbl_estado.configure(text=texto)
                    elif tipo == 'estimacion':
                        self.lbl_estimacion.configure(
                            text=ev[1], fg=TEMAS[self._tema_actual]['acento'])
                    elif tipo == 'resultados':
                        # v2.26: llegan los resultados de la busqueda
                        self._mostrar_resultados(ev[1], ev[2])
                    elif tipo == 'preguntar':
                        # v2.14: el hilo de descarga pide una decision al
                        # usuario (reintentar con calidad mas baja). La
                        # respuesta viaja por la cola que trae el evento.
                        _, titulo, texto, resp = ev
                        try:
                            r = messagebox.askyesno(titulo, texto)
                        except Exception:
                            r = False
                        try:
                            resp.put_nowait(bool(r))
                        except Exception:
                            pass
                    elif tipo == 'fin':
                        self._fin_tarea(ev[1], ev[2], ev[3] if len(ev) > 3 else '')
            except queue.Empty:
                pass
            self.after(80, self._bombear_cola)

        # ------------------------------------------------ tareas
        def _habilitar_acciones(self, on, grupo=None):
            if on:
                # fin de tarea: TODO vuelve a estar activo
                nombres = set()
                for g in GRUPOS_ACCION.values():
                    nombres.update(g)
                estado, cursor = 'normal', 'hand2'
            else:
                nombres = set(GRUPOS_ACCION.get(grupo, ()))
                estado, cursor = 'disabled', 'arrow'
            for nombre in nombres:
                b = getattr(self, nombre, None)
                if b is not None and b.winfo_exists():
                    b.configure(state=estado, cursor=cursor)

        def _iniciar(self, objetivo, cfg, texto, grupo='descarga'):
            if self._ocupado:
                self._log('Ya hay una tarea en curso; espera a que '
                          'termine.', 'aviso')
                return False
            self._ocupado = True
            self._habilitar_acciones(False, grupo)
            self.lbl_estado.configure(text=texto)
            threading.Thread(target=objetivo, args=(cfg,), daemon=True).start()
            return True

        def _fin_tarea(self, tipo, ok, mensaje=''):
            self._ocupado = False
            self._habilitar_acciones(True)
            self.barra.stop()
            self.barra.configure(mode='determinate')
            self.barra.configure(value=0)
            if tipo == 'descarga' and ok:
                self.lbl_estado.configure(text='Listo.')
                # La descarga fue bien: se limpia la URL para la siguiente.
                self._reset_url()
            elif tipo == 'busqueda' and ok:
                self.lbl_estado.configure(text='Listo.')
            elif tipo == 'metadatos' and ok:
                self.lbl_estado.configure(text='Metadatos listos.')
            elif not ok:
                self.lbl_estado.configure(text='Terminado con errores.')
                if tipo == 'descarga':
                    messagebox.showerror(
                        'Error', mensaje or 'No se pudo completar la tarea. '
                        'Revisa el registro para más detalles.')
            else:
                # v2.32: el resto de tareas terminadas en limpio
                # (estimacion, comprobacion, version, actualizacion) no
                # tenian rama propia y el estado se quedaba PEGADO en
                # «Estimando tamaño...»/«Comprobando la carpeta...»/
                # «Actualizando yt-dlp...» para siempre.
                self.lbl_estado.configure(text='Listo.')

        def _url_valida(self):
            if self._en_placeholder:
                self._log('Primero pega la URL del video de YouTube.', 'aviso')
                return None
            u = self.ent_url.get().strip().strip('"').strip("'")
            if not u:
                self._log('La URL está vacía.', 'aviso')
                return None
            if not re.match(r'^https?://', u, re.I):
                if re.match(r'^www\.', u, re.I):
                    u = 'https://' + u
                else:
                    self._log('Eso no parece una URL (debe empezar por '
                              'http:// o https://)', 'error')
                    return None
            # OJO: aquí NO se quita list=; si la URL trae una playlist,
            # _accion_descargar preguntará qué hacer con ella.
            return u

        def _accion_estimar(self):
            url = self._url_valida()
            if not url:
                return
            self._guardar()
            cfg = {'url': url}
            self._iniciar(self._hilo_estimar, cfg, 'Estimando tamaño...',
                          'estimacion')
            self.lbl_estimacion.configure(
                text='Calculando...', fg=TEMAS[self._tema_actual]['texto2'])

        def _accion_descargar(self):
            url = self._url_valida()
            if not url:
                return
            self._guardar()
            playlist = False
            if es_url_playlist(url):
                r = messagebox.askyesnocancel(
                    'MusikALAN — lista de reproducción',
                    'Esta URL pertenece a una lista de reproducción.\n\n'
                    '  SÍ  →  descargar la playlist completa\n'
                    '         (pausa de 2 s entre canciones)\n'
                    '  NO  →  descargar solo esta canción\n'
                    '  Cancelar  →  no descargar nada')
                if r is None:
                    self._log('Descarga cancelada.', 'gris')
                    return
                if r:
                    playlist = True
                elif es_solo_lista(url):
                    # Es una playlist pura: no hay "una canción" ahí
                    self._log('Esa URL es una lista completa; se descargará '
                              'entera.', 'aviso')
                    playlist = True
            cfg = {'url': url, 'playlist': playlist}
            self._iniciar(self._hilo_descargar, cfg, 'Descargando...',
                          'descarga')

        def _accion_comprobar(self):
            self._guardar()
            self._iniciar(self._hilo_comprobar, {},
                          'Comprobando la carpeta...', 'comprobacion')

        def _accion_actualizar(self):
            if not YT_DLP:
                self._log('yt-dlp no está instalado; ejecuta '
                          f'{_nombre_instalador()}.', 'error')
                return
            self._iniciar(self._hilo_actualizar, {},
                          'Actualizando yt-dlp...', 'actualizacion')

        # ------------------------------------------------ hilos
        def _hilo_estimar(self, cfg):
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            try:
                if YT_DLP is None:
                    log('yt-dlp no está instalado. Ejecuta '
                        f'{_nombre_instalador()} para instalarlo.', 'error')
                    cola.put(('estimacion', 'yt-dlp no disponible'))
                    return
                log('Obteniendo información del video...', 'gris')
                o = {'quiet': True, 'no_warnings': True, 'noplaylist': True,
                     'socket_timeout': 30, 'logger': REGISTRO}
                _anti_bot(o)
                if es_url_playlist(cfg['url']):
                    log('(la URL contiene una playlist: la estimación es '
                        'solo del video pegado)', 'gris')
                with YT_DLP.YoutubeDL(o) as ydl:
                    info = ydl.extract_info(cfg['url'], download=False)
                dur = info.get('duration')
                if not dur:
                    log('No se pudo obtener la duración del video.', 'error')
                    cola.put(('estimacion', 'Sin datos para estimar'))
                    return
                clave = self._fmt_actual_solo(AJUSTES.get('formato', 'AAC'))
                tam = estimar_bytes(dur, clave, AJUSTES.get('calidad'),
                                    bool(AJUSTES.get('embeber', True)))
                titulo = str(info.get('title') or '')[:70]
                if titulo:
                    log('♪ ' + titulo, 'titulo')
                texto = (f'~{tam / 1048576:.1f} MB · '
                         f'duración {fmt_tiem(dur)} · '
                         f'{clave} {AJUSTES.get("calidad", "")}'.rstrip())
                cola.put(('estimacion', texto))
                log('Estimación: ' + texto, 'ok')
                log('El tamaño real puede variar algo según la fuente.',
                    'gris')
            except Exception as e:
                log(f'No se pudo estimar: {self._msg_error(e)}', 'error')
                cola.put(('estimacion', 'No se pudo estimar'))
            finally:
                cola.put(('fin', 'estimacion', True, ''))

        def _fmt_actual_solo(self, clave):
            return clave if clave in FORMATOS else 'AAC'

        def _descargar_una(self, url, clave, calidad_arg, embeber, destino,
                           cola):
            """Descarga y convierte UNA URL. Devuelve el Path final o None."""
            if clave == 'WMA':
                return descargar_wma(url, calidad_arg, destino, embeber,
                                     cola)[1]
            if clave == 'AVI':
                return descargar_avi(url, destino, cola)[1]
            return descargar_audio(url, clave, calidad_arg, destino, embeber,
                                   cola)[1]

        def _descargar_lote(self, urls, clave, calidad_arg, embeber,
                            destino, cola, titulos=None, titulo_pl=None):
            """Baja una lista de URLs una a una, con 2 s de descanso entre
            canciones para no saturar a YouTube. Sirve a las playlists
            (v2.15) y a las descargas multiples de la busqueda (v2.26).
            Devuelve (descargadas, total)."""
            def log(m, t='info'):
                cola.put(('log', m, t))

            total = len(urls)
            if titulo_pl:
                log(f'Playlist «{titulo_pl}» — {total} vídeo(s).', 'titulo')
            okas = 0
            fallos = []
            for i, u in enumerate(urls):
                tit = (titulos[i] if titulos and i < len(titulos)
                       and titulos[i] else u)[:70]
                if i:
                    time.sleep(2)   # descanso entre canciones
                log(f'[{i + 1}/{total}] ♪ {tit}', 'titulo')
                try:
                    archivo = self._descargar_una(u, clave, calidad_arg,
                                                  embeber, destino, cola)
                except Exception as e2:
                    if _es_restriccion_edad(str(e2)):
                        # v2.15: video restringido por edad: ninguna vía
                        # sirve sin sesión abierta. Se salta con aviso
                        # claro y la lista sigue con las demás canciones.
                        log(f'✖ [{i + 1}/{total}] {tit}: tiene '
                            'RESTRICCIÓN DE EDAD; YouTube no deja '
                            'bajarla sin sesión abierta. Busca otra '
                            'versión sin la restricción.', 'error')
                        fallos.append(tit + ' (restricción de edad)')
                        continue
                    if _es_bloqueo_bot(str(e2)):
                        # bloqueo anti-bot: abortar para que el reintento
                        # automático de _hilo_descargar se encargue
                        raise
                    archivo = None
                    log(f'✖ [{i + 1}/{total}] Falló: {self._msg_error(e2)}',
                        'error')
                if archivo and Path(archivo).exists():
                    try:
                        tam = fmt_tam(Path(archivo).stat().st_size)
                    except OSError:
                        tam = '?'
                    log(f'   ✔ {Path(archivo).name}  ({tam})'
                        f'{texto_calidad(clave, calidad_arg)}', 'ok')
                    okas += 1
                else:
                    fallos.append(tit)
            log(f'Lista terminada: {okas} de {total} descargada(s).',
                'ok' if not fallos else 'aviso')
            if fallos:
                log('Sin descargar: '
                    + ' · '.join(f[:40] for f in fallos[:8])
                    + ('...' if len(fallos) > 8 else ''), 'gris')
            return okas, total

        def _descargar_playlist(self, url, clave, calidad_arg, embeber,
                                destino, cola):
            """Baja una lista entera de YouTube, una cancion tras otra.
            Devuelve (descargadas, total)."""
            def log(m, t='info'):
                cola.put(('log', m, t))

            log('Leyendo la lista de reproducción...', 'gris')
            o = {'quiet': True, 'no_warnings': True,
                 'extract_flat': 'in_playlist', 'socket_timeout': 30,
                 'logger': REGISTRO}
            _anti_bot(o)
            with YT_DLP.YoutubeDL(o) as ydl:
                info = ydl.extract_info(url, download=False)
            entradas = list(info.get('entries') or [])
            if not entradas:
                log('No se vio ninguna canción en la lista; se intenta '
                    'como video suelto.', 'aviso')
                archivo = self._descargar_una(sin_playlist(url)[0], clave,
                                              calidad_arg, embeber, destino,
                                              cola)
                return (1 if archivo else 0), 1
            titulo_pl = str(info.get('title') or 'lista')[:70]
            urls, titulos = [], []
            for e in entradas:
                u = str(e.get('webpage_url') or e.get('url') or '')
                if u and not u.startswith('http'):
                    u = 'https://www.youtube.com/watch?v=' + u
                if not u and e.get('id'):
                    u = 'https://www.youtube.com/watch?v=' + str(e['id'])
                if not u.startswith('http'):
                    continue
                urls.append(u)
                titulos.append(str(e.get('title') or u or '?')[:70])
            return self._descargar_lote(urls, clave, calidad_arg, embeber,
                                        destino, cola, titulos=titulos,
                                        titulo_pl=titulo_pl)

        def _hilo_descargar(self, cfg):
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            # v2.26: cfg puede traer 'lote' (descargas de la busqueda)
            # sin 'url' individual
            url = cfg.get('url', '')
            clave = self._fmt_actual_solo(AJUSTES.get('formato', 'AAC'))
            calidad = AJUSTES.get('calidad', '128k')
            embeber = bool(AJUSTES.get('embeber', True))
            destino = ruta_expand(
                str(AJUSTES.get('destino', _destino_por_defecto())))
            try:
                if YT_DLP is None:
                    log('yt-dlp no está instalado. Ejecuta '
                        f'{_nombre_instalador()} para instalarlo.', 'error')
                    cola.put(('fin', 'descarga', False,
                              'yt-dlp no está instalado.'))
                    return
                destino.mkdir(parents=True, exist_ok=True)
                if clave in ('FLAC', 'WAV'):
                    calidad_arg = '0'
                else:
                    calidad_arg = (re.sub(r'[^0-9]', '', str(calidad))
                                   or ('128' if clave == 'AAC' else '320'))
                if cfg.get('lote'):
                    # v2.26: descarga multiple desde la busqueda (cola de
                    # canciones elegidas en el arbol de resultados)
                    okas, total = self._descargar_lote(
                        cfg['lote'], clave, calidad_arg, embeber, destino,
                        cola)
                    if okas and okas == total:
                        log(f'Carpeta: {destino}', 'gris')
                        cola.put(('fin', 'descarga', True, ''))
                    else:
                        cola.put(('fin', 'descarga', False,
                                  f'Se descargaron {okas} de {total} de la '
                                  'seleccion. Revisa el registro; las '
                                  'falladas se pueden reintentar.'))
                    return
                if cfg.get('playlist'):
                    okas, total = self._descargar_playlist(
                        url, clave, calidad_arg, embeber, destino, cola)
                    if okas and okas == total:
                        log(f'Carpeta: {destino}', 'gris')
                        cola.put(('fin', 'descarga', True, ''))
                    else:
                        cola.put((
                            'fin', 'descarga', False,
                            f'Se descargaron {okas} de {total} de la '
                            'playlist. La URL no se ha borrado por si '
                            'quieres reintentarlo.'))
                    return
                url_unica = sin_playlist(url)[0]
                # v2.15: escalera automática de reintentos: primero la
                # vía clásica de la v2.8; si YouTube pide confirmación,
                # las vías móviles de la v2.9. La restricción de edad se
                # detecta aparte (reintentar no sirve) con su aviso.
                archivo, clase, msg_err = descarga_con_escalera(
                    self, url_unica, clave, calidad_arg, embeber, destino,
                    cola)
                if archivo and Path(archivo).exists():
                    archivo = Path(archivo)
                    try:
                        tam = fmt_tam(archivo.stat().st_size)
                    except OSError:
                        tam = '?'
                    log(f'✔ ¡Listo!  {archivo.name}  ({tam})'
                        f'{texto_calidad(clave, calidad_arg)}', 'ok')
                    # v2.14: si quedo con calidad mas baja que la pedida,
                    # preguntar si se reintenta por otras vias (quedara
                    # con la mejor de las dos) o se conserva esta.
                    archivo = reintento_calidad(
                        self, url_unica, clave, calidad_arg, embeber,
                        destino, archivo, cola)
                    log(f'Carpeta: {archivo.parent}', 'gris')
                    cola.put(('fin', 'descarga', True, ''))
                elif clase == 'edad':
                    log('✖ No se puede descargar: el video tiene '
                        'RESTRICCIÓN DE EDAD. No es un fallo de la '
                        'app: YouTube no deja bajar ese video sin una '
                        'sesión abierta.', 'error')
                    log('Qué hacer: busca otra versión de la canción '
                        'sin restricción de edad (lyric video, radio '
                        'edit, otro canal) y descarga esa.', 'gris')
                    cola.put(('fin', 'descarga', False,
                              'El video tiene restricción de edad: no se '
                              'puede descargar. Busca otro video sin la '
                              'restricción.'))
                elif clase == 'bot':
                    log('✖ YouTube pidió verificación por todas las '
                        'vías: ' + (msg_err or '')[:250], 'error')
                    log('Suelen funcionar: esperar unos minutos, pulsar '
                        'Ctrl+U (actualizar yt-dlp) o probar con otra '
                        'red (el wifi de casa).', 'gris')
                    cola.put(('fin', 'descarga', False,
                              'No se pudo completar la descarga '
                              '(verificación de YouTube). Revisa el '
                              'registro.'))
                else:
                    log('✖ No se pudo descargar: ' + (msg_err or '')
                        [:250], 'error')
                    log('Se probó automáticamente por todas las vías '
                        'internas. Consejos: revisa la URL y tu '
                        'conexión; si YouTube cambió algo, pulsa Ctrl+U '
                        '(actualizar yt-dlp) y reintenta.', 'gris')
                    cola.put(('fin', 'descarga', False,
                              'No se pudo completar la descarga. Revisa '
                              'el registro para más detalles.'))
            except Exception as e:
                nombre_exc = type(e).__name__
                if nombre_exc == 'DownloadError':
                    lineas = [l for l in str(e).strip().splitlines() if l.strip()]
                    msg = lineas[0][:300] if lineas else 'error desconocido'
                    if _es_bloqueo_bot(str(e)):
                        if _ANTI_BOT['combo'] == 0:
                            log('YouTube está pidiendo verificación '
                                'anti-bot para esta red. Reintentando con '
                                'una vía interna alternativa...', 'aviso')
                            _ANTI_BOT['combo'] = 1
                            try:
                                time.sleep(3)   # respiro para el 429
                                self._hilo_descargar(cfg)
                                return
                            finally:
                                _ANTI_BOT['combo'] = 0
                        log('✖ YouTube sigue pidiendo verificación: '
                            + msg, 'error')
                        log('Suelen funcionar: esperar unos minutos, '
                            'pulsar Ctrl+U (actualizar yt-dlp) o probar '
                            'con otra red (el wifi de casa).', 'gris')
                    else:
                        log('✖ No se pudo descargar: ' + msg, 'error')
                        log('Consejos: revisa la URL y tu conexión; si '
                            'YouTube cambió algo, pulsa Ctrl+U '
                            '(actualizar yt-dlp) y reintenta.', 'gris')
                else:
                    log(f'✖ Error inesperado ({nombre_exc}): {e}', 'error')
                    tb = traceback.format_exc(limit=3)
                    try:
                        with open(LOG_ERRORES, 'a', encoding='utf-8') as fh:
                            fh.write(tb + '\n')
                    except Exception:
                        pass
                cola.put(('fin', 'descarga', False,
                          'No se pudo completar la descarga. Revisa el '
                          'registro para más detalles.'))

        def _hilo_comprobar(self, cfg):
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            carpeta = ruta_expand(
                str(AJUSTES.get('destino', _destino_por_defecto())))
            try:
                if not carpeta.is_dir():
                    log(f'La carpeta todavía no existe: {carpeta}', 'aviso')
                    cola.put(('fin', 'comprobacion', True, ''))
                    return
                if FFPROBE is None:
                    log('ffprobe no está disponible (viene con FFmpeg). '
                        f'Ejecuta {_nombre_instalador()} para instalarlo.',
                        'error')
                    cola.put(('fin', 'comprobacion', True, ''))
                    return
                exts = ('.m4a', '.mp3', '.flac', '.wav', '.wma', '.avi')
                archivos = [p for p in sorted(carpeta.rglob('*'))
                            if p.is_file() and p.suffix.lower() in exts
                            and '_tmp' not in p.parts]
                log(f'Comprobando {len(archivos)} archivo(s) en '
                    f'{carpeta} ...', 'titulo')
                if not archivos:
                    log('No hay archivos de audio o video todavía.', 'gris')
                    cola.put(('fin', 'comprobacion', True, ''))
                    return
                total = 0
                bajas = 0
                for p in archivos:
                    try:
                        r = subprocess.run(
                            [str(FFPROBE), '-v', 'error', '-show_entries',
                             'format=bit_rate,duration,size', '-of', 'json',
                             str(p)],
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            text=True, encoding='utf-8', errors='replace',
                            timeout=30)
                        datos = json.loads(r.stdout or '{}').get('format', {})
                        kbps = int(float(datos.get('bit_rate') or 0) / 1000)
                        dur = float(datos.get('duration') or 0)
                        tam = int(float(datos.get('size') or 0))
                    except Exception:
                        log(f'· {p.name[:60]} — no se pudo leer', 'aviso')
                        continue
                    total += tam
                    texto, nivel = clase_calidad(p.suffix.lower(), kbps)
                    if nivel == 2:
                        bajas += 1
                    tag = ('ok' if nivel == 0
                           else ('aviso' if nivel == 1 else 'error'))
                    log(f'· {p.name[:58]} — {texto} · {fmt_tiem(dur)} · '
                        f'{fmt_tam(tam)}', tag)
                log(f'Resultado: {len(archivos)} archivo(s) · '
                    f'{fmt_tam(total)} en total · {bajas} con calidad baja',
                    'titulo')
                if bajas:
                    log('Consejo: los archivos marcados en rojo se pueden '
                        'volver a descargar con más bitrate.', 'gris')
            except Exception as e:
                log(f'Error al comprobar la carpeta: {e}', 'error')
            finally:
                cola.put(('fin', 'comprobacion', True, ''))

        def _hilo_actualizar(self, cfg):
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            try:
                log('Actualizando yt-dlp y mutagen...', 'gris')
                p = subprocess.run(
                    [sys.executable, '-m', 'pip', 'install', '--upgrade',
                     '--no-warn-script-location', 'yt-dlp', 'mutagen'],
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    text=True, encoding='utf-8', errors='replace', timeout=600)
                for ln in (p.stdout or '').strip().splitlines()[-6:]:
                    log('   ' + ln[:160], 'gris')
                if p.returncode == 0:
                    log('yt-dlp actualizado. Reinicia la aplicación para '
                        'usar la versión nueva.', 'ok')
                else:
                    log('La actualización falló (¿sin internet?).', 'error')
            except Exception as e:
                log(f'No se pudo ejecutar pip: {e}', 'error')
            finally:
                cola.put(('fin', 'actualizacion', True, ''))

        def _msg_error(self, e):
            lineas = [l for l in str(e).strip().splitlines() if l.strip()]
            return (lineas[0][:250] if lineas
                    else f'{type(e).__name__}: sin detalles')

        # ------------------------------------------------ arranque
        def _arranque(self):
            self._log(f'MusikALAN v{APP_V}', 'titulo')
            self._log('Novedades v2.32: el tema se aplica COMPLETO al '
                      'cambiarlo aunque hayas abierto Opciones antes '
                      '(la cinta roja, la tabla, los desplegables, el '
                      'registro y la tipografia ya no se quedan del '
                      'tema anterior), las descargas MP3 192k/256k/'
                      '320k vuelven a funcionar y el estado ya no se '
                      'queda pegado en «Estimando...»/«Comprobando...». '
                      'Ctrl+U: actualizar yt-dlp · Ctrl+L: limpiar '
                      'registro', 'gris')
            threading.Thread(target=self._hilo_version, daemon=True).start()

        def _hilo_version(self):
            cola = self.cola

            def log(m, t='info'):
                cola.put(('log', m, t))

            if YT_DLP is None:
                log('yt-dlp no está instalado. Ejecuta '
                    f'{_nombre_instalador()} para instalarlo.', 'error')
                cola.put(('fin', 'version', True, ''))
                return
            try:
                instalada = YT_DLP.version.__version__
            except Exception:
                instalada = '?'
            ultima = None
            try:
                with urlopen('https://pypi.org/pypi/yt-dlp/json', timeout=12) as r:
                    ultima = json.loads(r.read().decode('utf-8'))['info']['version']
            except Exception:
                ultima = None
            if ultima is None:
                log(f'yt-dlp: versión {instalada} '
                    '(no se pudo comprobar si hay novedades).', 'gris')
            elif str(ultima) == str(instalada):
                log(f'yt-dlp: en la ultima version ({instalada}).', 'info')
            else:
                log(f'yt-dlp: hay version nueva ({ultima}); instalada: '
                    f'{instalada}. Pulsa Ctrl+U para actualizar.', 'aviso')
            if FFMPEG is None:
                log(f'FFmpeg: NO ENCONTRADO — ejecuta {_nombre_instalador()} '
                    'para instalarlo.', 'error')
            else:
                log(f'FFmpeg: OK ({FFMPEG})', 'gris')
            log('Carpeta de guardado: ' + str(AJUSTES.get('destino')), 'gris')
            cola.put(('fin', 'version', True, ''))


# ---------------------------------------------------------------- main
def main():
    _reconfigurar_salida()
    # [v2.24] Parámetro opcional --aviso-listo ARCHIVO (solo lo pasa el
    # instalador .sh de Linux): en cuanto la ventana está creada y
    # dibujada, se escribe ARCHIVO. El .sh espera ese archivo y, al
    # aparecer, cierra su terminal dejando la GUI sola (igual que el
    # .bat en Windows con start "" pythonw.exe). En Windows no se pasa
    # y esto no se usa.
    archivo_listo = None
    args = sys.argv[1:]
    if '--aviso-listo' in args:
        i = args.index('--aviso-listo')
        if i + 1 < len(args):
            archivo_listo = args[i + 1]
    # [v2.25] Guardar la ruta del instalador que nos ha lanzado (ver
    # _guardar_instalador_desde_entorno).
    _guardar_instalador_desde_entorno()
    if not TK_OK:
        print('Esta aplicación necesita Tkinter (interfaz gráfica).')
        print('El Python actual no lo incluye.')
        print('Vuelve a ejecutar ' + _nombre_instalador()
              + ' para instalar el Python adecuado.')
        return 1
    comprobar_entorno()
    app = App()
    if archivo_listo:
        try:
            # Dibujar la ventana YA (antes de mainloop) para que el .sh
            # cierre su terminal en el momento exacto: ni antes (quedaría
            # un vacío sin ventana) ni después (sobraría un terminal).
            app.update_idletasks()
            app.update()
            with open(archivo_listo, 'w', encoding='utf-8') as _f:
                _f.write('ok')
        except Exception:
            pass
    app.mainloop()
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except BaseException:
        try:
            with open(LOG_ERRORES, 'a', encoding='utf-8') as fh:
                fh.write(traceback.format_exc() + '\n')
        except Exception:
            pass
        raise
