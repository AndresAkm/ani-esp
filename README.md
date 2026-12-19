# ani-esp

Fork de [ani-es](https://github.com/Zhuchii/ani-es) — cliente CLI para ver anime en español desde **jkanime.net** y **verani.me** usando **mpv**.

## Diferencias con ani-es

| Característica | ani-es | ani-esp |
|---|---|---|
| Navegación sin Ctrl+C | ❌ | ✅ Esc / Salir en cada pantalla |
| Mensajes de progreso | ❌ | ✅ Mensajes en cada operación de red |
| Panel de info pre-reproducción | ❌ | ✅ Episodio y proveedor de la fuente |
| Menú post-reproducción | Básico | ✅ 6 opciones con bucle interactivo |
| Historial | SQLite | ✅ JSON con migración automática |
| Archivos de descarga | En el directorio actual | ✅ Directorio temporal que se borra al salir |
| Mensaje de actualización roto | ✅ (molesto) | ❌ Eliminado |
| Errores de jq | ✅ | ❌ Suprimidos |
| Proveedores | Solo jkanime.net | ✅ jkanime.net y verani.me |

## Descarga

### Opción 1 — Clonar el repositorio
```bash
git clone https://github.com/AndresAkm/ani-esp.git
cd ani-esp
```

### Opción 2 — Descarga directa (sin git)
```bash
curl -sSL https://raw.githubusercontent.com/AndresAkm/ani-esp/main/ani-esp -o ani-esp
```

### Opción 3 — Un solo comando (descarga + instala)
```bash
curl -sSL https://raw.githubusercontent.com/AndresAkm/ani-esp/main/ani-esp | sudo tee /usr/local/bin/ani-esp > /dev/null && sudo chmod +x /usr/local/bin/ani-esp
```

## Instalación

```bash
# Dependencias
sudo apt install fzf jq curl mpv coreutils -y

# Instalar el script (si usaste opción 1 o 2)
sudo cp ani-esp /usr/local/bin/ani-esp
sudo chmod +x /usr/local/bin/ani-esp
```

## Uso

```bash
ani-esp                          # pregunta si continuar el último anime o buscar otro
ani-esp "nombre anime"           # búsqueda directa
ani-esp -c "nombre anime"        # retomar desde el último episodio guardado
ani-esp -c                       # retomar el último anime del historial
ani-esp -l                       # abrir menú de animes empezados
ani-esp -p veranime "frieren"    # usar verani.me solo en esta ejecución
ani-esp --set-provider veranime  # guardar veranime como proveedor predeterminado
ani-esp -h                       # ayuda
ani-esp -v                       # versión
```

## Proveedores

`jkanime` es el proveedor predeterminado. `veranime` consulta **verani.me**,
incluyendo series con temporadas y películas.

- `-p <nombre>` / `--provider <nombre>` elige el proveedor solo para esa ejecución
  (`jkanime` o `veranime`). Tiene prioridad sobre la configuración guardada.
- `--set-provider <nombre>` guarda el proveedor predeterminado en
  `~/ani-esp/config` con el formato `PROVIDER=veranime`.
- Si el archivo no existe o contiene un proveedor inválido, se usa `jkanime`
  (con un aviso en el segundo caso).
- En VerAnime se priorizan los reproductores Zilla HLS y mp4upload; si ninguno
  responde, se prueban los demás iframes disponibles. Los episodios se muestran
  como `T1 E1`, `T2 E10`, etc., y el historial guarda una clave numérica
  equivalente.

## Compatibilidad de mpv

Si `mpv` falla al iniciar (por ejemplo por Vulkan/Zink o por un `--vo` no
disponible en una máquina virtual), `ani-esp` reintenta automáticamente con
`--vo=x11 --hwdec=no` y `LIBGL_ALWAYS_SOFTWARE=1`, conservando el audio, los
headers/Referer del proveedor y `--watch-later-directory`. Se muestra un aviso
al activarse el modo de compatibilidad.

Para forzarlo desde el principio:

```bash
ANI_ESP_COMPAT=1 ani-esp "frieren"
```

También se aceptan los valores `true`, `yes` y `on`.

En WSL se añaden además `--pulse-latency-hacks=yes` y `--audio-buffer=2` para
mitigar un bug conocido de WSLg por el que `mpv` se congela al pausar el video
unos segundos y luego reanudar el audio (microsoft/wslg#1315). Si aun así se
congela, prueba con `ANI_ESP_COMPAT=1`.

## Flujo de uso

1. Ejecutas `ani-esp`: si hay historial, muestra el último anime y el minuto guardado con un menú para continuarlo, abrir los animes empezados o buscar otro anime
2. Al abrir los animes empezados (también con `ani-esp -l`) eliges uno de la lista; se muestra su proveedor, episodio, minuto y última actualización, y al seleccionarlo se usa automáticamente el proveedor con el que se guardó
3. Si eliges buscar otro, escribes el nombre del anime → busca en el proveedor activo y muestra las coincidencias
4. Seleccionas el anime → eliges episodio (con `-c` se salta este paso; sin nombre usa el último anime del historial)
5. Panel de info (episodio, proveedor) → mpv reproduce desde el minuto guardado
6. Al terminar, menú interactivo: siguiente, repetir, anterior, episodios, salir, menú

El selector de episodios usa el listado real del sitio (con títulos y paginado). Si al
retomar con `-c` el episodio guardado ya no existe, se avisa y se abre el selector.

## Historial

Se guarda en `~/ani-esp/history.json` después de cada reproducción:

```json
{
  "version": 2,
  "last": "Sousou no Frieren",
  "animes": {
    "Sousou no Frieren": {
      "last_cap": 28,
      "progress": "00:00:03",
      "updated": "2026-01-01T00:00:00Z",
      "provider": "jkanime"
    }
  }
}
```

El historial guarda todos los animes reproducidos, no solo el último: `.animes`
conserva `last_cap`, `progress`, `updated` y `provider` de cada uno. `.last` apunta
al más reciente para el aviso de inicio y `ani-esp -c` sin argumento.

Si `mpv` no logra reproducir (falla en ambos intentos), no se guarda el progreso
para no sobreescribir el minuto que ya tenías guardado.

El menú de animes empezados es único y muestra todos los proveedores con su
etiqueta (`[jkanime]`, `[veranime]`); al elegir uno se cambia al proveedor guardado
solo para esa reproducción. Las entradas antiguas sin `provider` se deducen por la
clave del episodio y se actualizan al volver a reproducirlas.

- Los historiales planos del formato anterior (`{"Anime": {...}}`) se convierten solos.
- Si el JSON está dañado, se respalda como `history.json.bak` y se empieza uno nuevo.

Si existe un `~/ani-esp/history.db` del formato antiguo (SQLite), se ofrece importarlo
una sola vez al arrancar (requiere `python3`).

En Termux no se puede leer la posición de reproducción, así que el progreso queda en
`00:00:00` y `-c` retoma desde el inicio del episodio.

## Estructura

El código fuente está dividido en módulos bajo `src/`. `ani-esp` sigue siendo un
único archivo autocontenido (el que se descarga e instala) y se genera concatenando
los módulos:

```
src/
├── 00-config.sh       # versión, colores, rutas y estado de sesión
├── 10-output.sh       # mensajes, banner y helpers de pantalla
├── 15-system.sh       # detectar entorno (Linux/WSL/Termux) y dependencias
├── 20-temp.sh         # directorio temporal y limpieza (trap EXIT)
├── 30-network.sh      # curl, url_encode, base64
├── 35-provider.sh     # proveedores, configuración y validación
├── 40-history.sh      # historial JSON v2, migraciones y persistencia
├── 50-ui.sh           # selector fzf, ayuda y versión
├── 60-search.sh       # búsqueda y selección de anime
├── 70-anime.sh        # episodios, claves y navegación
├── 80-stream.sh       # extracción de iframes y URL del stream
├── 85-veranime.sh     # parsers y resolución de VerAnime
├── 90-playback.sh     # mpv/VLC, posición watch-later
├── 95-watch.sh        # bucle de reproducción y menú de acciones
└── 99-main.sh         # main, parseo de argumentos y entrada
scripts/build.sh       # genera ani-esp desde src/ (--check valida)
tests/                 # suite con fixtures y stubs
ani-esp                # script generado y autocontenido
```

Para modificar el código:

```bash
# editar src/*.sh
bash scripts/build.sh      # reconstruye ani-esp
bash scripts/build.sh --check
bash tests/run.sh
```

No editar `ani-esp` a mano: la suite falla si no está sincronizado con `src/`.

Datos en tiempo de ejecución:

```
~/ani-esp/
├── history.json      # historial de reproducción
└── config            # proveedor predeterminado (opcional)
```

Los archivos que se descargan de los proveedores van a un directorio temporal
propio de cada ejecución y se borran al salir; el script no escribe nada en el
directorio actual.

## Dependencias

- `mpv` (reproductor; en Termux se usa VLC o el navegador del sistema)
- `fzf` (menús interactivos)
- `jq` (historial y codificación de la búsqueda)
- `curl`, `grep`, `sed`, `awk`, `base64` (utilidades del sistema)
- `python3` (solo para importar el `history.db` antiguo)

## Tests

```bash
bash tests/run.sh
```

La suite no usa red: trae fixtures HTML/JSON y stubs de `curl`, `fzf` y `mpv`.
Requiere `jq` igual que el script (y `cmp` para verificar el build). Cubre parseo,
flujo completo, menú, `-c` con y sin argumento, películas, historial
v2/migraciones/corrupción, opciones de CLI, proveedores y su configuración,
flujos y extracción de VerAnime, el fallo sin fuente y que `ani-esp` esté
sincronizado con `src/`.

## Compatibilidad

Probado en GNU/Linux y WSL. No depende de `grep -P`, así que debería funcionar en
macOS/BSD (no verificado). Termux está soportado sin retomar el minuto de reproducción
(no verificado en dispositivo real).

## Licencia

Misma que el proyecto original. Los animes se obtienen de **jkanime.net** y **verani.me** — este proyecto solo automatiza la búsqueda y reproducción.
