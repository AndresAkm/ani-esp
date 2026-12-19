# ── Configuración y estado de la sesión ─────────────────────
set -uo pipefail

VERSION="1.7.0"

PROVIDER="jkanime"
PROVIDER_NAME="jkanime.net"
BASE_URL="https://jkanime.net"
readonly USER_AGENT="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36"
readonly HISTORY_DIR="$HOME/ani-esp"
readonly HISTORY_FILE="$HISTORY_DIR/history.json"
readonly LEGACY_DB="$HISTORY_DIR/history.db"
readonly CONFIG_FILE="$HISTORY_DIR/config"
readonly FZF_COLORS="fg:#d0d0d0,bg:#1a1a2e,hl:#e94560,fg+:#ffffff,bg+:#16213e,hl+:#e94560,pointer:#e94560"

# Colores ANSI
readonly RED=$'\033[0;31m'
readonly GREEN=$'\033[0;32m'
readonly YELLOW=$'\033[0;33m'
readonly BLUE=$'\033[0;34m'
readonly PURPLE=$'\033[0;35m'
readonly CYAN=$'\033[0;36m'
readonly NC=$'\033[0m'

# Estado compartido entre módulos
CONTINUE=0           # -c: retomar desde el último episodio guardado
CLI_QUERY=""         # búsqueda recibida por argumento
ENVIRONMENT=""       # wsl | termux | linux
WORK_DIR=""          # directorio temporal de la sesión
SELECTION_TITLE=""   # resultado elegido en la búsqueda
SELECTION_URL=""
SOURCE_NAME=""       # proveedor del stream resuelto
STREAM_URL=""        # URL del video del episodio actual
STREAM_REFERER=""    # Referer necesario para reproducir el stream
POSITION="00:00:00"  # última posición reproducida (HH:MM:SS)
PROVIDER_CLI=""      # -p/--provider recibido por argumento
SET_PROVIDER=""      # --set-provider recibido por argumento
LIST_STARTED=0       # -l/--list: abrir menú de animes empezados
STARTUP_QUERY=""     # anime elegido en el menú de inicio
