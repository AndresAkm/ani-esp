# ── Datos del anime y episodios ─────────────────────────────
# load_episodes <html>: descarga todas las páginas del AJAX, escribe
# $WORK_DIR/episodes.tsv (número<TAB>título) e imprime el total.
load_episodes() {
    local html="$1" token api page response last total
    local tsv="$WORK_DIR/episodes.tsv"

    token=$(grep -m1 -oE 'meta name="csrf-token" content="[^"]+"' "$html" \
        | sed -E 's/^.*content="([^"]+)"$/\1/') || true
    api=$(grep -m1 -oE "url:[[:space:]]*'https://jkanime\.net/ajax/episodes/[0-9]+/?'" "$html" \
        | sed -E "s/^url:[[:space:]]*'([^']+)'$/\1/") || true
    [[ -n "$token" && -n "$api" ]] || return 1

    : > "$tsv" || return 1
    page=1
    while :; do
        local url="$api"
        (( page > 1 )) && url="${api%/}/$page"

        response=$(curl -fsSL -A "$USER_AGENT" -X POST "$url" \
            -b "$WORK_DIR/cookies.txt" \
            -H "X-Requested-With: XMLHttpRequest" \
            -H "X-CSRF-TOKEN: $token" \
            --data-urlencode "_token=$token") || return 1

        jq -e 'type == "object"' > /dev/null <<< "$response" || return 1
        total=$(jq -r '.total // empty' <<< "$response") || return 1
        [[ "$total" =~ ^[0-9]+$ ]] || return 1
        jq -r '.data[]? | "\(.number)\t\(.title)"' <<< "$response" >> "$tsv" || return 1

        last=$(jq -r '.last_page // 1' <<< "$response") || return 1
        [[ "$last" =~ ^[0-9]+$ ]] || last=1
        (( page >= last )) && break
        page=$((page + 1))
        (( page > 1000 )) && return 1
    done

    [[ -s "$tsv" ]] || return 1
    printf '%s' "$total"
}

episode_exists() {
    local n="$1"
    [[ -n "$n" && "$n" =~ ^[0-9]+$ ]] || return 1
    grep -q "^${n}"$'\t' "$WORK_DIR/episodes.tsv" 2>/dev/null
}

# pick_episode <título> <tipo> <total> <último visto>: imprime el número elegido.
pick_episode() {
    local titulo="$1" tipo="$2" total="$3" ultimo="${4:--}" header elegido
    local num title
    header=$(printf '\n  ═══ %s ═══\n  Tipo: %s  |  Episodios: %s  |  Último visto: %s\n  ─────────────────────────────────────────────' \
        "$titulo" "$tipo" "$total" "$ultimo")
    elegido=$(
        while IFS=$'\t' read -r num title; do
            printf '%s  ·  %s\n' "$num" "$title"
        done < "$WORK_DIR/episodes.tsv" \
            | picker "Elige un episodio: " "$header" "~30"
    ) || true
    [[ -n "$elegido" ]] || return 1
    printf '%s' "${elegido%%[[:space:]]*}"
}
