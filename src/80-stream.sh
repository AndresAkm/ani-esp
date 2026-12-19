# ── Resolución de la fuente de video ────────────────────────
# URL del video dentro del HTML de un reproductor (jkplayer / jk.php).
extract_video_url() {
    local html="$1" url b64
    url=$(grep -m1 -oE "url:[[:space:]]*'[^']+'" "$html" \
        | sed -E "s/^url:[[:space:]]*'//; s/'$//" | head -n1) || true
    if [[ -z "$url" ]]; then
        b64=$(grep -m1 -oE "url:[[:space:]]*atob\('[^']+'" "$html" \
            | sed -E "s/^url:[[:space:]]*atob\('//; s/'$//" | head -n1) || true
        [[ -n "$b64" ]] && url=$(decode_b64 "$b64")
    fi
    [[ -n "$url" ]] || return 1
    printf '%s' "$url"
}

# URLs de reproductor incrustadas en la página del episodio, por preferencia.
player_candidates() {
    local html="$1" src pref
    local iframes="$WORK_DIR/iframes.txt"
    local ordered=()

    grep -oE '<iframe[^>]*src="[^"]+"' "$html" \
        | sed -E 's/^.*src="([^"]+)"$/\1/' \
        | grep -v "'" \
        | grep -E 'jkplayer/|jk\.php' > "$iframes" || true

    for pref in 'jkplayer/um?' 'jkplayer/tengu' 'jkplayer/jk?'; do
        src=$(grep -m1 -F -- "$pref" "$iframes") || continue
        ordered+=("$src")
    done

    while IFS= read -r src; do
        [[ -z "$src" ]] && continue
        [[ " ${ordered[*]-} " == *" $src "* ]] && continue
        ordered+=("$src")
    done < "$iframes"

    (( ${#ordered[@]} > 0 )) && printf '%s\n' "${ordered[@]}"
}

# URL del episodio -> fija STREAM_URL y SOURCE_NAME (proveedor usado).
resolve_stream_jkanime() {
    local ep_url="$1" html="$WORK_DIR/episode.html" player="$WORK_DIR/player.html"
    local src

    get "$ep_url" "$html" || return 1

    while IFS= read -r src; do
        [[ -z "$src" ]] && continue
        [[ "$src" == *jkplayer/umv* ]] && continue   # reproductor de anuncios
        [[ "$src" == /* ]] && src="$BASE_URL$src"
        get "$src" "$player" -e "$ep_url" || continue
        STREAM_URL=$(extract_video_url "$player") || continue
        case "${STREAM_URL:-}" in *vast.php*) STREAM_URL=""; continue ;; esac
        case "$src" in
            *jkplayer*) SOURCE_NAME="jkplayer" ;;
            *jk.php*) SOURCE_NAME="jk.php" ;;
            *) SOURCE_NAME="reproductor" ;;
        esac
        return 0
    done < <(player_candidates "$html")

    return 1
}

resolve_stream() {
    local ep_url="$1"
    SOURCE_NAME=""
    STREAM_URL=""
    STREAM_REFERER=""
    case "$PROVIDER" in
        jkanime) resolve_stream_jkanime "$ep_url" ;;
        veranime) resolve_stream_veranime "$ep_url" ;;
        *) return 1 ;;
    esac
}
