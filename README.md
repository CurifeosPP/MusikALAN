# MusikALAN v2.32 — Descargador de Música para YouTube

Aplicación de escritorio para Windows y Linux que descarga música y videos de YouTube
en formatos aptos para reproductores portátiles antiguos (tipo *sheiju* MP3 de
1.8" con pantalla 128x160). Todo-in-uno: un único `DescargadorMusica.bat`
instala lo que falte **sin permisos de administrador** y abre la ventana de
descargas.

![Interfaz con el buscador de YouTube Music (tema Alans Touch)](gui_v2_busqueda.png)

## Características

- **Novedades v2.32 (refactor de análisis de bugs, sin cambiar el funcionamiento)**:
  el **cambio de tema se aplica COMPLETO otra vez** — si abrías Opciones y la
  cerrabas, quedaban 7 botones muertos que reventaban la aplicación del tema
  con un error Tcl: la **cinta roja** de Alans Touch seguía en Claro/Oscuro, la
  tabla, los desplegables y el registro seguían negros y la tipografía
  monoespaciada pegada. **MP3 192k/256k/320k vuelven a descargar** (la
  selección estricta de la v2.17 tenía su respaldo «lo mejor disponible» fuera
  de alcance y la descarga moría sin dejar archivo). Recuperada
  `_es_restriccion_edad` (perdida en la v2.17): cualquier error normal de
  descarga revientaba la escalera de reintentos con un NameError; vuelve a
  escalar de verdad (clásica → móvil → android_vr) y a avisar bien la
  **restricción de edad**. El estado ya no se queda pegado en «Estimando...» /
  «Comprobando...» / «Actualizando...», y los avisos en Linux citan
  `MusikALAN.sh` en vez del .bat

![El tema Claro aplicado COMPLETO tras abrir y cerrar Opciones: sin cinta
roja, tabla y desplegables blancos, log blanco y tipografía normal](gui_v232_claro.png)

- **Novedades v2.31**: los **botones ya no se quedan negros** al pasar el
  ratón por encima (en la ventana de Opciones quedaban teñidos para
  siempre, con la letra en negro sobre casi negro); y Opciones estrena el
  grupo **«Metadatos de las canciones»**: pone **artista, titulo, album y
  la URL** (en el comentario) a los archivos de la carpeta de descargas
  **que NO llevan etiquetas** (los que ya las tienen no se tocan),
  buscándolos en **YouTube Music con la misma búsqueda del buscador** y
  escribiéndolos con el **mismo motor de las descargas** (faststart del
  moov en los M4A e ID3 para el sheiju incluidos). El grupo trae sus
  propios botones **«Abrir carpeta»** y **«Cambiar carpeta...»** de la
  carpeta en la que se descarga la música

![Ventana de Opciones con el grupo nuevo «Metadatos de las
canciones» y sus botones de Abrir/Cambiar carpeta](gui_v231_opciones.png)

- **Novedades v2.30**: la **búsqueda vuelve a ser EXACTAMENTE la de la
  v2.27** — se busca en `music.youtube.com` con el **filtro oficial de
  CANCIONES** vía yt-dlp y, si Music no responde, **respaldo en YouTube
  (ytsearch)** para no dejarte sin resultados (se RETIRÓ la ruta rápida
  por la API interna de la v2.28/29: sus resultados no eran los mismos
  que los de la v2.27); y en «Alans Touch» se **retiran los contornos
  rojos** de la v2.29 (los bordes vuelven a ser los grises de siempre:
  el usuario no quería todo en rojo)

- Interfaz gráfica (Tkinter) con **tres temas: Claro / Oscuro / Alans Touch**
  («Alans Touch» es el **tema por defecto desde la v2.27** e imita el estilo
  CRT/PS1 de [TheSwordLauncher](https://curifeospp.github.io/TheSwordLauncher/):
  negro puro, acento rojo y tipografía monoespaciada; desde la v2.27 sus
  grises están aclarados (#c9c9c9/#d2d2d2) para leerse bien sobre el negro;
  los **contornos rojos** que la v2.29 puso en botones, campos y marcos se
  **retiraron en la v2.30** y los bordes vuelven a ser los de siempre;
  el cambio de tema se aplica al instante y se guarda en `ajustes.json`)
- **Buscador de canciones en YouTube Music (nuevo en la v2.26, la vía
  definitiva es la de la v2.27 y así vuelve a ser desde la v2.30)**: grupo
  «Buscar canciones en YouTube
  Music» en la propia
  ventana — escribe el nombre de la canción y pulsa Buscar (sin pegar URL
  ni abrir el navegador); la búsqueda va por **music.youtube.com con el
  filtro oficial de canciones** (vía yt-dlp, la vía web que la v2.27 estrenó
  y la que el usuario dio por buena); si Music no responde o no trae nada,
  **respaldo en YouTube (ytsearch)** para no dejar al usuario sin resultados;
  el **canal** se completa con el endpoint público oembed (si falla, la fila
  queda con «—»). La tabla
  muestra hasta 12 resultados con título, canal y duración; elige una o
  varias (Ctrl+clic) y pulsa «Descargar seleccionadas» para bajarlas en
  cola. Doble clic en un resultado lo pone en el campo de URL por si
  quieres estimar antes. **Mantén el clic izquierdo 3 s sobre un resultado
  y su URL se abre en tu navegador predeterminado** (v2.29: mientras
  mantienes, una **barra del color del tema crece sobre la fila** —negro
  en Claro, blanco en Oscuro, rojo en Alans Touch—; al soltar antes de
  tiempo se cancela)
- **Cada tarea solo desactiva SUS botones (arreglado en la v2.28)**: buscar
  ya no deja muertos descargar/comprobar la carpeta/abrir/cambiar/opciones;
  antes cualquier tarea desactivaba TODO el panel y, peor, la búsqueda
  nunca avisaba de su fin así que tras la primera búsqueda los botones
  quedaban bloqueados hasta reiniciar. Ahora la búsqueda siempre avisa de
  que terminó y los botones se recuperan siempre
- **Abrir la carpeta funciona en Linux (arreglado en la v2.28)**: antes
  solo probaba `xdg-open` y si fallaba (sin GVfs, sin gestor asociado…)
  no hacía nada y ni avisaba; ahora prueba varios visores por orden
  (xdg-open, gio, kde-open, PCManFM-Qt, Thunar, Nautilus, Dolphin),
  expande `~` en la ruta (antes una carpeta con `~` creaba una carpeta
  literal «~/…» y nada se abría) y avisa en el registro si nada funciona
- **El buscador se colapsa (nuevo en la v2.27)**: botón «Ocultar buscador»
  arriba a la derecha (junto a Opciones) esconde el grupo entero para una
  ventana más compacta; pasa a «Mostrar buscador» y lo vuelve a abrir. El
  estado se recuerda entre sesiones y si llega una búsqueda con resultados
  estando oculto, el grupo se vuelve a mostrar solo
- **Arreglado en la v2.27**: en Oscuro y Alans Touch el texto del campo de
  búsqueda se veía blanco sobre barra blanca; ahora el campo se colorea
  como los demás en los tres temas
- Formatos: **AAC (.m4a) 96/128k** · **MP3 96/128/192/256/320k** · **FLAC** ·
  **WAV** · **WMA 96/128k** · **AVI (sheiju 1.8" 128x160, MJPEG 16 fps +
  PCM 22050 Hz)**
- Calidad seleccionable por formato en un desplegable
- **Apartado de Opciones (nuevo en la v2.25, igual en Windows y Linux)**:
  botón «Opciones» arriba a la derecha, con tres grupos en este orden:
  abrir/cambiar/restablecer la **carpeta de descargas**;
  **Actualizar / reparar programa** (abre el instalador en una ventana
  nueva: busca versiones nuevas, instala lo que falte y repara iconos y
  comandos; la ventana actual se cierra y el programa se reabre solo) y,
  lo último del todo, **Desinstalar MusikALAN** (botón rojo con
  confirmación: borra el programa, sus datos, el instalador, los iconos
  del escritorio y del menú, el comando «musikalan» y los ajustes —
  **la música descargada no se toca nunca**)
- **Playlists**: al pegar una URL con `list=` pregunta si bajar solo la
  canción o la playlist completa, con un descanso de 2 s entre canciones
- Guarda por defecto en tu carpeta **Música** de Windows, directamente y
  sin subcarpetas por formato (carpeta cambiable, se recuerda en
  `ajustes.json`)
- Casilla para embeber **carátula** (escrita por MusikALAN con mutagen)
- **Etiquetas completas en todos los formatos, cada una en SU forma estándar
  verificada (desde la v2.18)**: ID3v2.4 + UTF-16 en MP3 (el mismo binario que
  los MP3 comerciales que los reproductores antiguos sí leen), átomos MP4
  (©nam/©ART/©alb/covr, como iTunes) **y desde la v2.18 el MISMO ID3v2.4 del
  MP3 dentro de una caja «free» al inicio** en AAC/M4A, ID3 dentro del RIFF
  en WAV,
  Vorbis + Picture en FLAC, ASF (Title/Author/WM/\*) en WMA y RIFF INFO
  (INAM/IART/IPRD/ICMT) en AVI: título, artista (limpio, sin el sufijo
  " - Topic" de los canales de música de YouTube), álbum (el de la playlist
  si descargas una lista), año, duración y URL escritos con mutagen; la
  **carátula va siempre en JPEG** en todos los formatos de audio (covr/APIC/
  Picture/WM/Picture, escrita por MusikALAN y no por el postprocesador de
  yt-dlp, cuyo método interno cambiaba entre versiones) y el **WMA también
  lleva URL** (WM/AuthorURL). Desde la v2.8, además, en el **AAC/M4A las
  etiquetas quedan al PRINCIPIO del archivo** (átomo moov en posición
  *faststart*, como lo escribe iTunes): FFmpeg las deja al final, detrás
  del audio, y los reproductores básicos solo escanean la cabecera, por
  eso mostraban "unknown" en AAC aunque el MP3 se viera bien. Y desde la
  **v2.18 el AAC/M4A lleva DENTRO el mismo tag ID3v2.4 del MP3** (textos
  UTF-16 + carátula JPEG) envuelto en una caja MP4 «free» delante del
  archivo, con los offsets stco/co64 reajustados: el reproductor lee el
  ID3 como en los MP3 que sí muestra y el archivo sigue siendo 100%
  reproducible (la caja se valida antes de reemplazar: si algo fallara,
  el M4A queda etiquetado como siempre)
- **Anti-bloqueo de YouTube (v2.9)**: ante "Sign in to confirm you're not
  a bot" o HTTP 429 (wifi compartido, VPN o muchas descargas seguidas), la
  app descarga por los clientes de las apps móviles (android/ios/mweb) y
  reintenta sola una vez por otra vía interna (el desplegable «Si YouTube
  bloquea:» se retiró en la v2.29; si en `ajustes.json` quedó un navegador
  configurado de antes, sus cookies se siguen usando en silencio)
- **Estimación de tamaño** antes de descargar (por duración del video)
- **Comprobador de calidad de carpeta** con ffprobe: lista bitrate, duración y
  tamaño de cada archivo y marca los de bitrate bajo
- Barra de progreso con %, velocidad y tiempo restante + registro de actividad
- La URL se limpia sola cuando la descarga sale bien; si falla, se conserva
  para reintentar
- Instalación 100% portable y sin admin: Python build standalone + yt-dlp +
  mutagen + FFmpeg (espejos rápidos de GitHub: GyanD y BtbN, con gyan.dev de
  reserva) dentro de `%APPDATA%\Roaming\MusikALAN` (desde la v2.4; aunque el
  .bat esté en Descargas, y con **migración automática** de una instalación
  anterior situada junto al .bat)
- **Reintentos automáticos + aviso de restricción de edad (v2.15)**: si una
  descarga falla, se reintenta sola por 3 vías (clásica v2.8 → móviles
  android/ios → alternativa android_vr), siempre pidiendo la calidad
  seleccionada. Si el video tiene restricción de edad, avisa con claridad
  (no es un fallo de la app) y sugiere buscar otra versión sin
  restricción; en playlists esa canción se salta y
  la lista sigue
- **Reintento de calidad (v2.14)**: si la canción quedó con una fuente
  claramente más baja que la seleccionada (~64k de 128k), la app pregunta
  «¿Lo intento de nuevo?»: reintenta por otras vías a una carpeta temporal
  y se queda con la mejor de las dos descargas (si falla, no se pierde la
  primera); «No» conserva la descarga tal cual
- **Sin avisos que asusten (v2.13)**: los tres avisos técnicos informativos
  de YouTube (SABR, formatos saltados, PO Token) que salían en amarillo en
  casi todas las descargas —pareciendo un error cuando todo fue bien— ya no
  se muestran; los avisos y errores de verdad siguen visibles
- **Registro limpio + calidad real + botón Pegar (v2.12)**: los pasos
  internos se ven solo en la barra de progreso; el mensaje final indica si
  se consiguió la calidad seleccionada (p. ej. «AAC 128k») o si YouTube solo
  ofrecía una fuente algo más baja (~64k de 128k), y un botón «Pegar» junto
  a la URL pega el enlace copiado con un clic
- **La app se renueva con el instalador (v2.11)**: el programa embebido se
  restaura del .bat en cada arranque, así que la versión de la ventana
  coincide siempre con la del instalador (en la v2.10, quien ya tenía una
  instalación vieja seguía viendo la app antigua aunque bajara el .bat nuevo)
- **Auto-actualización (v2.10)**: al arrancar, el .bat consulta la última
  release en GitHub; si hay una versión mayor, se descarga, se valida
  (tamaño, payload y versión), **borra solo el programa viejo conservando
  Python/FFmpeg/yt-dlp/mutagen y tus ajustes**, se reemplaza a sí mismo y
  se reinicia solo. Tolerante a fallos: sin internet sigue funcionando
  normal. Parámetro `--sin-buscar` para saltar la comprobación
- Comprobación de versión de yt-dlp contra PyPI al arrancar y actualización
  integrada (Ctrl+U)

## Uso

1. Descarga `DescargadorMusica.bat` (el archivo ya lleva el código embebido en
   base64).
2. Doble clic. La primera vez descarga Python portátil (~42 MB), yt-dlp y
   FFmpeg (~90 MB) si no los tienes. Solo necesita internet esa primera vez.
3. Pega la URL, elige formato/calidad y pulsa **Descargar y convertir**. Si la
   URL es una playlist, el programa te pregunta: **solo la canción**, la
   **playlist completa** (pausa de 2 s entre canciones) o **cancelar**.

Las descargas quedan en tu carpeta **Música** (`C:\Users\TU_USUARIO\Music`),
directamente y sin subcarpetas por formato (carpeta cambiable en la ventana).
El programa y sus componentes viven en `%APPDATA%\Roaming\MusikALAN`; si
venías de una versión anterior, el propio .bat mueve solo esa instalación
antigua a la nueva carpeta (sin volver a descargar nada).

## Uso en Linux

**Un solo comando** — copia y pega en una terminal; descarga el instalador,
le da permiso de ejecución y abre el programa:

```bash
curl -fsSL https://github.com/CurifeosPP/MusikALAN/releases/latest/download/DescargadorMusica.sh -o "$HOME/MusikALAN.sh" && chmod +x "$HOME/MusikALAN.sh" && "$HOME/MusikALAN.sh"
```

El comando deja el instalador en tu carpeta personal como `~/MusikALAN.sh`:
la primera vez instala lo que falte (Python, yt-dlp, mutagen, FFmpeg, con
apt/dnf/**pacman**/zypper) y crea el icono «MusikALAN» en el escritorio y en
el menú de aplicaciones. A partir de ahí, cualquiera de estas vale:

- **Doble clic en el icono del escritorio** (como el .bat de Windows), o
- doble clic en `~/MusikALAN.sh` — ya tiene `+x`, así que el explorador lo
  ejecuta en vez de mostrarlo como texto, o
- escribe **`musikalan`** en cualquier terminal y carpeta (el instalador
  crea el comando). En **fish** (la terminal de
  CachyOS) funciona al instante vía `~/.config/fish/functions/musikalan.fish`
  (las funciones fish se cargan al usarse, sin tocar el PATH), y desde la
  **v2.25, cuando la ventana del programa se abre, la ventana del
  terminal SE CIERRA sola** (igual que el doble clic; si hubo error, el
  prompt se queda con el mensaje). En bash/zsh
  usa `~/.local/bin/musikalan` — si tu terminal no lo reconoce, abre otra,
  o
- `./MusikALAN.sh` en tu carpeta personal. El `./` es obligatorio: ningún
  shell busca comandos en la carpeta actual (por eso fish decía
  «Unknown command: MusikALAN.sh»); `bash ~/MusikALAN.sh` también vale.

**Como en Windows:** la ventana del programa se abre desacoplada de la
terminal y esta se cierra sola en cuanto la ventana está dibujada (doble
clic, o `musikalan` en fish desde la v2.25) o te devuelve el prompt
(`musikalan` en bash/zsh, `./MusikALAN.sh`). Si quieres conservar tu
terminal abierta en fish, ejecuta `bash ~/MusikALAN.sh`. Solo se queda
abierta si la ventana no llega a abrirse (ahí verás el error), y la
salida de la GUI queda en `~/.local/share/MusikALAN/gui.log`.

El instalador se auto-actualiza solo al arrancar (si hay versión nueva se
descarga, se valida y se reemplaza él mismo conservando todo). Los datos
viven en `~/.local/share/MusikALAN` y la música en tu carpeta Música. Si
lo ejecutas sin terminal (doble clic), se relanza solo en una terminal de
las que detecta: qterminal (LXQt/CachyOS), konsole, gnome-terminal,
xfce4-terminal, lxterminal, kitty, xterm y más.

**¿Sin terminal?** Descarga `DescargadorMusica.tar.gz`, extrae, entra en la
carpeta `MusikALAN` y haz doble clic: el tar.gz conserva los permisos de
ejecución (un `.sh` bajado suelto del navegador los pierde, y por eso el
explorador lo mostraría como texto). El asset `MusikALAN-Linux.desktop` es
un lanzador alternativo que ejecuta el .sh con `bash` aunque no tenga el
+x; déjalo en la misma carpeta que el .sh (o en Descargas).

## Formato AVI para reproductor sheiju 1.8"

El AVI usa los parámetros oficiales del repositorio
[fdd4s/portable_mp3_player_video_converter_tools](https://github.com/fdd4s/portable_mp3_player_video_converter_tools)
(script `video2shenju18.sh`):

```bash
ffmpeg -i entrada -vf "scale=-2:128, crop=160:128, transpose=2, vflip" \
       -r 16 -acodec pcm_s16le -ac 2 -ar 22050 -pix_fmt yuvj420p \
       -c:v mjpeg -q:v 2 salida.avi
```

Para videos cuadrados/verticales (Shorts) existe un modo compatible con
letterbox que se aplica automáticamente.

## Estructura del repositorio

```
├── DescargadorMusica.bat    ← entregable final (instalador + app)
├── LEEME.txt                ← manual de usuario
├── codigo_fuente/
│   ├── descargador.py       ← aplicación (Tkinter + yt-dlp + FFmpeg)
│   ├── plantilla_bat.txt    ← plantilla del instalador
│   ├── empaquetar.py        ← build: inserta descargador.py en el BAT
│   └── probar_payload.py    ← test: round-trip del payload base64
└── README.md
```

## Desarrollo

Editar la interfaz y regenerar el BAT único:

```bash
cd codigo_fuente
python empaquetar.py                 # genera ../DescargadorMusica.bat
python probar_payload.py ../DescargadorMusica.bat descargador.py
```

`empaquetar.py` codifica `descargador.py` en base64 (líneas de 64 columnas con
prefijo `:::`); el BAT lo extrae con `findstr` + `certutil -f -decode`, de modo
que el ejecutable final es un solo archivo compartible por WhatsApp/Drive/USB.

## Requisitos

- Windows 10 1803+ (32-bit, 64-bit o ARM64). No funciona en Windows 7.
- Internet solo la primera ejecución.

## Aviso

Descarga solo contenido cuyo uso te corresponda (tus propios videos, material
con licencia libre, etc.). Respeta los términos de servicio y los derechos de
autor de tu país.
