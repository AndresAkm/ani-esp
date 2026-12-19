# ── Historial ───────────────────────────────────────────────
init_history() {
    mkdir -p "$HISTORY_DIR"

    if [[ ! -f "$HISTORY_FILE" ]]; then
        printf '%s\n' '{"version":2,"last":"","animes":{}}' > "$HISTORY_FILE"
    elif ! jq -e 'type == "object"' "$HISTORY_FILE" > /dev/null 2>&1; then
        warn "El historial está dañado; se guarda como history.json.bak y se empieza uno nuevo."
        mv "$HISTORY_FILE" "$HISTORY_FILE.bak"
        printf '%s\n' '{"version":2,"last":"","animes":{}}' > "$HISTORY_FILE"
    else
        upgrade_history_schema
    fi

    migrate_legacy_db
}

# Convierte el formato plano { "Anime": {...} } al formato v2 con .animes y .last.
upgrade_history_schema() {
    local tmp="$HISTORY_FILE.tmp.$$"
    if jq 'if (.animes | type) == "object" then
               .version = 2 | .last = (.last // "")
           else
               {version: 2, last: "", animes: .}
           end' "$HISTORY_FILE" > "$tmp" 2>/dev/null; then
        mv "$tmp" "$HISTORY_FILE"
    else
        rm -f "$tmp"
    fi
}

migrate_legacy_db() {
    [[ -f "$LEGACY_DB" ]] || return 0

    echo "El sistema de guardado de historial ha cambiado."
    local respuesta
    read -rp "¿Desea importar su antiguo historial? (y/n): " respuesta

    if [[ "$respuesta" =~ ^[YySs]$ ]]; then
        if ! command -v python3 > /dev/null 2>&1; then
            warn "python3 no está instalado: no se puede importar el historial antiguo."
            return 0
        fi

        echo "Importando historial..."
        if python3 - "$LEGACY_DB" "$HISTORY_FILE" <<'PY'
import json, sqlite3, sys

db_path, json_path = sys.argv[1], sys.argv[2]

try:
    with open(json_path, "r", encoding="utf-8") as f:
        history = json.load(f)
except Exception:
    history = {}

if isinstance(history, dict) and isinstance(history.get("animes"), dict):
    animes = history["animes"]
elif isinstance(history, dict):
    animes = history
    history = {"version": 2, "last": "", "animes": animes}
else:
    history = {"version": 2, "last": "", "animes": {}}
    animes = history["animes"]

history["version"] = 2
last_anime = history.get("last") or ""

conn = sqlite3.connect(db_path)
try:
    cur = conn.cursor()
    cur.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='animes'")
    if cur.fetchone():
        cur.execute("SELECT anime, last_cap, progress FROM animes")
        for anime, last_cap, progress in cur.fetchall():
            try:
                last_cap = int(last_cap)
            except (TypeError, ValueError):
                last_cap = 0
            animes[anime] = {
                "last_cap": last_cap,
                "progress": progress or "00:00:00",
            }
            last_anime = anime
finally:
    conn.close()

if not history.get("last") and last_anime:
    history["last"] = last_anime

with open(json_path, "w", encoding="utf-8") as f:
    json.dump(history, f, indent=4, ensure_ascii=False)
    f.write("\n")
PY
        then
            rm -f "$LEGACY_DB"
            echo "Historial importado correctamente."
        else
            echo "Ha ocurrido un error durante la importación."
            echo "La base de datos antigua no se ha eliminado."
        fi
    else
        rm -f "$LEGACY_DB"
        echo "El historial antiguo ha sido eliminado."
    fi
}

get_last_cap() {
    jq -r --arg anime "$1" '.animes[$anime].last_cap // ""' "$HISTORY_FILE" 2>/dev/null
}

get_progress() {
    local p
    p=$(jq -r --arg anime "$1" '.animes[$anime].progress // "00:00:00"' "$HISTORY_FILE" 2>/dev/null)
    printf '%s' "${p:-00:00:00}"
}

get_last_anime() {
    jq -r '.last // ""' "$HISTORY_FILE" 2>/dev/null
}

save_history() {
    local anime="$1" cap="$2" progress="$3" tmp updated
    tmp="$WORK_DIR/history.json"
    updated=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date +%s)
    if jq --arg anime "$anime" --argjson cap "$cap" --arg progress "$progress" --arg updated "$updated" \
        '.version = 2 | .last = $anime | .animes[$anime] = {last_cap: $cap, progress: $progress, updated: $updated}' \
        "$HISTORY_FILE" > "$tmp" 2>/dev/null; then
        mv "$tmp" "$HISTORY_FILE"
    fi
}
