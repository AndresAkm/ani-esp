# ── Red y utilidades de datos ───────────────────────────────
# get <url> <destino> [opciones extra de curl]
get() {
    local url="$1" dest="$2"
    shift 2
    curl -fsSL -A "$USER_AGENT" "$@" "$url" -o "$dest"
}

url_encode() {
    jq -rn --arg s "$1" '$s | @uri'
}

# decode_b64 <texto>: base64 -d (GNU) con respaldo -D (BSD/macOS).
decode_b64() {
    local data="$1"
    printf '%s' "$data" | base64 -d 2>/dev/null && return 0
    printf '%s' "$data" | base64 -D 2>/dev/null
}
