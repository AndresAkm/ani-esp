# ── Datos del anime y episodios ─────────────────────────────
load_episodes_jkanime() {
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
        jq -r '.data[]? | "\(.number)\t\(.number)\t\(.title)\t"' <<< "$response" >> "$tsv" || return 1

        last=$(jq -r '.last_page // 1' <<< "$response") || return 1
        [[ "$last" =~ ^[0-9]+$ ]] || last=1
        (( page >= last )) && break
        page=$((page + 1))
        (( page > 1000 )) && return 1
    done

    [[ -s "$tsv" ]] || return 1
    printf '%s' "$total"
}

load_episodes() {
    local html="$1" anime_url="${2:-}"
    case "$PROVIDER" in
        jkanime) load_episodes_jkanime "$html" ;;
        veranime) load_episodes_veranime "$html" "$anime_url" ;;
        *) return 1 ;;
    esac
}

get_anime_type() {
    local html="$1" anime_url="${2:-}" tipo=""
    case "$PROVIDER" in
        jkanime)
            tipo=$(grep -oE '<span>Tipo:</span>[[:space:]]+[^<]+' "$html" \
                | tail -n 1 | sed -E 's/^<span>Tipo:<\/span>[[:space:]]+//') || true
            printf '%s' "$tipo"
            ;;
        veranime)
            if is_movie_veranime "$html" "$anime_url"; then
                printf 'Película'
            else
                printf 'Serie'
            fi
            ;;
    esac
}

episode_exists() {
    local n="$1"
    [[ -n "$n" && "$n" =~ ^[0-9]+$ ]] || return 1
    awk -F'\t' -v k="$n" '$1 == k { found = 1 } END { exit !found }' \
        "$WORK_DIR/episodes.tsv" 2>/dev/null
}

pick_episode() {
    local titulo="$1" tipo="$2" total="$3" ultimo="${4:--}" header elegido
    local key disp title url
    header=$(printf '\n  ═══ %s ═══\n  Tipo: %s  |  Episodios: %s  |  Último visto: %s\n  ─────────────────────────────────────────────' \
        "$titulo" "$tipo" "$total" "$ultimo")
    elegido=$(
        while IFS=$'\t' read -r key disp title url; do
            printf '%s  ·  %s\n' "$disp" "$title"
        done < "$WORK_DIR/episodes.tsv" \
            | picker "Elige un episodio: " "$header" "~30"
    ) || true
    [[ -n "$elegido" ]] || return 1
    while IFS=$'\t' read -r key disp title url; do
        if [[ "$disp  ·  $title" == "$elegido" ]]; then
            printf '%s' "$key"
            return 0
        fi
    done < "$WORK_DIR/episodes.tsv"
    return 1
}

episode_display() {
    local key="$1" k disp title url
    if [[ -f "$WORK_DIR/episodes.tsv" ]]; then
        while IFS=$'\t' read -r k disp title url; do
            if [[ "$k" == "$key" ]]; then
                printf '%s' "$disp"
                return 0
            fi
        done < "$WORK_DIR/episodes.tsv"
    fi
    printf '%s' "$key"
}

episode_label() {
    local key="$1"
    case "$PROVIDER" in
        jkanime) printf 'Episodio %s' "$key" ;;
        veranime) episode_display "$key" ;;
        *) printf '%s' "$key" ;;
    esac
}

episode_url() {
    local anime_url="${1%/}" key="$2" es_pelicula="${3:-0}" k disp title url
    if [[ -f "$WORK_DIR/episodes.tsv" ]]; then
        while IFS=$'\t' read -r k disp title url; do
            if [[ "$k" == "$key" ]]; then
                if [[ -n "$url" ]]; then
                    printf '%s' "$url"
                    return 0
                fi
                break
            fi
        done < "$WORK_DIR/episodes.tsv"
    fi
    if (( es_pelicula )); then
        printf '%s/pelicula/' "$anime_url"
    else
        printf '%s/%s/' "$anime_url" "$key"
    fi
}

episode_next() {
    local key="$1" k disp title url found=0
    [[ -f "$WORK_DIR/episodes.tsv" ]] || return 1
    while IFS=$'\t' read -r k disp title url; do
        if (( found )); then
            printf '%s' "$k"
            return 0
        fi
        [[ "$k" == "$key" ]] && found=1
    done < "$WORK_DIR/episodes.tsv"
    return 1
}

episode_prev() {
    local key="$1" k disp title url prev=""
    [[ -f "$WORK_DIR/episodes.tsv" ]] || return 1
    while IFS=$'\t' read -r k disp title url; do
        if [[ "$k" == "$key" ]]; then
            [[ -n "$prev" ]] || return 1
            printf '%s' "$prev"
            return 0
        fi
        prev="$k"
    done < "$WORK_DIR/episodes.tsv"
    return 1
}
