is_movie_veranime() {
    local html="${1:-}" url="${2:-}"
    case "$url" in
        */pelicula/*|*/pelicula) return 0 ;;
    esac
    [[ -n "$html" && -f "$html" ]] || return 1
    grep -qE 'class="[^"]*(pelicula-landing-page|single-pelicula)[^"]*"' "$html" 2>/dev/null
}

parse_veranime_search() {
    local html="$1"
    tr '\r\n' '  ' < "$html" | awk '
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
    function decode(s, t) {
        t = s
        gsub(/&amp;/, "\\&", t)
        gsub(/&#0*38;/, "\\&", t)
        gsub(/&quot;/, "\"", t)
        gsub(/&#0*39;|&#x27;|&#X27;|&apos;|&#8217;/, sprintf("%c", 39), t)
        gsub(/&#8211;|&#8212;/, "-", t)
        gsub(/&hellip;/, "...", t)
        gsub(/&nbsp;/, " ", t)
        gsub(/&aacute;/, "á", t)
        gsub(/&eacute;/, "é", t)
        gsub(/&iacute;/, "í", t)
        gsub(/&oacute;/, "ó", t)
        gsub(/&uacute;/, "ú", t)
        gsub(/&ntilde;/, "ñ", t)
        gsub(/&Aacute;/, "Á", t)
        gsub(/&Eacute;/, "É", t)
        gsub(/&Iacute;/, "Í", t)
        gsub(/&Oacute;/, "Ó", t)
        gsub(/&Uacute;/, "Ú", t)
        gsub(/&Ntilde;/, "Ñ", t)
        return t
    }
    {
        line = $0
        gsub(/<\/article>/, "\n", line)
        n = split(line, parts, "\n")
        for (i = 1; i <= n; i++) {
            rec = parts[i]
            if (rec !~ /<article[^>]*class="[^"]*(anime|pelicula)-card/) continue
            url = ""
            if (match(rec, /<a[^>]*class="card-link"[^>]*>/)) {
                tag = substr(rec, RSTART, RLENGTH)
                if (match(tag, /href="[^"]+"/)) {
                    s = substr(tag, RSTART, RLENGTH)
                    sub(/^href="/, "", s)
                    sub(/"$/, "", s)
                    url = s
                }
            }
            if (url == "" && match(rec, /onclick="window\.location\.href=/)) {
                rest = substr(rec, RSTART + RLENGTH)
                q = substr(rest, 1, 1)
                if (q == "\"" || q == sprintf("%c", 39)) {
                    rest = substr(rest, 2)
                    p = index(rest, q)
                    if (p > 1) url = substr(rest, 1, p - 1)
                }
            }
            if (url == "") continue
            title = ""
            if (match(rec, /class="card-title"[^>]*>[^<]*/)) {
                s = substr(rec, RSTART, RLENGTH)
                sub(/^class="card-title"[^>]*>/, "", s)
                title = trim(decode(s))
            }
            if (title == "") continue
            printf "%s\t%s\n", url, title
        }
    }'
}

parse_veranime_episodes() {
    local html="$1"
    tr '\r\n' '  ' < "$html" | awk '
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
    function decode(s, t) {
        t = s
        gsub(/&amp;/, "\\&", t)
        gsub(/&#0*38;/, "\\&", t)
        gsub(/&quot;/, "\"", t)
        gsub(/&#0*39;|&#x27;|&#X27;|&apos;|&#8217;/, sprintf("%c", 39), t)
        gsub(/&#8211;|&#8212;/, "-", t)
        gsub(/&hellip;/, "...", t)
        gsub(/&nbsp;/, " ", t)
        gsub(/&aacute;/, "á", t)
        gsub(/&eacute;/, "é", t)
        gsub(/&iacute;/, "í", t)
        gsub(/&oacute;/, "ó", t)
        gsub(/&uacute;/, "ú", t)
        gsub(/&ntilde;/, "ñ", t)
        gsub(/&Aacute;/, "Á", t)
        gsub(/&Eacute;/, "É", t)
        gsub(/&Iacute;/, "Í", t)
        gsub(/&Oacute;/, "Ó", t)
        gsub(/&Uacute;/, "Ú", t)
        gsub(/&Ntilde;/, "Ñ", t)
        return t
    }
    {
        line = $0
        gsub(/<\/a>/, "\n", line)
        n = split(line, parts, "\n")
        for (i = 1; i <= n; i++) {
            rec = parts[i]
            rest = rec
            while (match(rest, /temporada-name"[^>]*data-season-num="[0-9]+"/)) {
                s = substr(rest, RSTART, RLENGTH)
                sub(/^.*data-season-num="/, "", s)
                sub(/".*$/, "", s)
                season = s + 0
                rest = substr(rest, RSTART + RLENGTH)
            }
            if (!match(rec, /<a[^>]*class="capitulo-card-link"[^>]*>/)) continue
            anchor_end = RSTART + RLENGTH
            tag = substr(rec, RSTART, RLENGTH)
            if (!match(tag, /href="[^"]+"/)) continue
            url = substr(tag, RSTART, RLENGTH)
            sub(/^href="/, "", url)
            sub(/"$/, "", url)
            body = substr(rec, anchor_end)
            title = ""
            if (match(body, /class="capitulo-card-title"[^>]*>[^<]*/)) {
                s = substr(body, RSTART, RLENGTH)
                sub(/^class="capitulo-card-title"[^>]*>/, "", s)
                title = trim(decode(s))
            }
            subtitle = ""
            if (match(body, /class="capitulo-card-subtitle"[^>]*>[^<]*/)) {
                s = substr(body, RSTART, RLENGTH)
                sub(/^class="capitulo-card-subtitle"[^>]*>/, "", s)
                subtitle = trim(decode(s))
            }
            if (url == "" || title == "") continue
            epnum = ""
            if (match(subtitle, /^[Ee]pisodio[[:space:]]+[0-9]+x[0-9]+/)) {
                s = substr(subtitle, RSTART, RLENGTH)
                sub(/^[Ee]pisodio[[:space:]]+[0-9]+x/, "", s)
                epnum = s + 0
            }
            if (epnum == "" && match(title, /[0-9]+x[0-9]+/)) {
                s = substr(title, RSTART, RLENGTH)
                sub(/^[0-9]+x/, "", s)
                epnum = s + 0
            }
            if (epnum == "" && match(title, /[0-9]+/)) epnum = substr(title, RSTART, RLENGTH) + 0
            if (epnum == "" || epnum <= 0) continue
            if (season <= 0) season = 1
            lower = tolower(subtitle)
            eptitle = subtitle
            if (eptitle == "" || lower ~ /^episodio$/ \
                || lower ~ /^episodio[[:space:]]+[0-9]+(x[0-9]+)?$/ \
                || lower ~ /^capitulo$/ || lower ~ /^capitulo[[:space:]]+[0-9]+(x[0-9]+)?$/ \
                || lower ~ /^capítulo$/ || lower ~ /^capítulo[[:space:]]+[0-9]+(x[0-9]+)?$/) {
                eptitle = title
            }
            key = season * 10000 + epnum
            printf "%d\tT%d E%d\t%s\t%s\n", key, season, epnum, eptitle, url
        }
    }' | sort -t $'\t' -k1,1n
}

load_episodes_veranime() {
    local html="$1" anime_url="${2:-}" tsv="$WORK_DIR/episodes.tsv" total
    if is_movie_veranime "$html" "$anime_url"; then
        printf '1\tPelícula\tPelícula\t%s/\n' "${anime_url%/}" > "$tsv" || return 1
        printf '1'
        return 0
    fi
    parse_veranime_episodes "$html" > "$tsv" || return 1
    [[ -s "$tsv" ]] || return 1
    total=$(wc -l < "$tsv" | tr -d '[:space:]')
    printf '%s' "$total"
}

search_anime_veranime() {
    local query="$1" html="$WORK_DIR/search.html" tsv="$WORK_DIR/results.tsv"

    echo -e "${CYAN}  Buscando \"${YELLOW}${query}${CYAN}\"...${NC}"
    if ! get "$BASE_URL/?s=$(url_encode "$query")" "$html"; then
        warn "No se pudo consultar ${PROVIDER_NAME}."
        pause
        return 1
    fi

    parse_veranime_search "$html" > "$tsv" || true
    select_search_result "$tsv" "$query"
}

valid_player_url_veranime() {
    local src="$1"
    [[ "$src" =~ ^https?:// ]] || return 1
    case "$src" in
        *javascript:*|*about:blank*|*vast.php*|*doubleclick*|*googlesyndication*|*googleads*|*adservice*|*adsystem*|*analytics*|*banner*) return 1 ;;
    esac
    return 0
}

iframe_urls_veranime() {
    local html="$1"
    tr '\r\n' '  ' < "$html" \
        | grep -oE '<iframe[^>]*>' \
        | awk '
        {
            tag = $0
            src = ""
            if (match(tag, /data-src="[^"]+"/)) {
                s = substr(tag, RSTART, RLENGTH)
                sub(/^data-src="/, "", s)
                sub(/"$/, "", s)
                src = s
            } else if (match(tag, /[[:space:]]src="[^"]+"/)) {
                s = substr(tag, RSTART, RLENGTH)
                sub(/^[[:space:]]*src="/, "", s)
                sub(/"$/, "", s)
                src = s
            }
            if (src != "") print src
        }' \
        | awk '!seen[$0]++' \
        | sed 's/&amp;/\&/g'
}

player_candidates_veranime() {
    local html="$1" file="$WORK_DIR/iframes_veranime.txt" src
    iframe_urls_veranime "$html" > "$file" || true
    [[ -s "$file" ]] || return 0

    while IFS= read -r src; do
        case "$src" in
            *zilla-networks.com/m3u8/*)
                valid_player_url_veranime "$src" && printf '%s\n' "$src"
                ;;
        esac
    done < "$file"

    while IFS= read -r src; do
        case "$src" in
            *mp4upload.com*)
                valid_player_url_veranime "$src" && printf '%s\n' "$src"
                ;;
        esac
    done < "$file"

    while IFS= read -r src; do
        case "$src" in
            *zilla-networks.com/m3u8/*|*mp4upload.com*) continue ;;
        esac
        valid_player_url_veranime "$src" && printf '%s\n' "$src"
    done < "$file"
}

clean_video_url() {
    printf '%s' "$1" | sed -e 's#\\/#/#g' -e 's/&amp;/\&/g' \
        -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}

video_url_valid_veranime() {
    local url="$1"
    [[ "$url" =~ ^https?:// ]] || return 1
    case "$url" in
        *vast.php*|*doubleclick*|*googlesyndication*|*googleads*|*adservice*|*adsystem*|*analytics*|*banner*|*.jpg*|*.jpeg*|*.png*|*.gif*|*.webp*|*.css*|*.js*) return 1 ;;
    esac
    return 0
}

video_url_candidates_veranime() {
    local html="$1" flat b64 encoded

    flat=$(tr '\r\n' '  ' < "$html")

    printf '%s' "$flat" | grep -oE '<(video|source)[^>]*[[:space:]]src="[^"]+"' \
        | sed -E 's/^.*[[:space:]]src="([^"]+)"$/\1/' || true
    printf '%s' "$flat" | grep -oE "<(video|source)[^>]*[[:space:]]src='[^']+'" \
        | sed -E "s/^.*[[:space:]]src='([^']+)'$/\1/" || true
    printf '%s' "$flat" | grep -oE '(url|file|source|src)[[:space:]]*:[[:space:]]*"[^"]+"' \
        | sed -E 's/^.*:[[:space:]]*"([^"]+)"$/\1/' || true
    printf '%s' "$flat" | grep -oE "(url|file|source|src)[[:space:]]*:[[:space:]]*'[^']+'" \
        | sed -E "s/^.*:[[:space:]]*'([^']+)'$/\1/" || true

    b64=$(printf '%s' "$flat" \
        | grep -oE "(url|file|source|src)[[:space:]]*:[[:space:]]*atob\(['\"][A-Za-z0-9+/=_-]+['\"]\)" \
        | sed -E "s/^.*atob\(['\"]([A-Za-z0-9+/=_-]+)['\"]\)$/\1/") || true
    if [[ -z "$b64" ]]; then
        b64=$(printf '%s' "$flat" \
            | grep -oE "atob\(['\"][A-Za-z0-9+/=_-]+['\"]\)" \
            | sed -E "s/^atob\(['\"]([A-Za-z0-9+/=_-]+)['\"]\)$/\1/") || true
    fi
    if [[ -n "$b64" ]]; then
        while IFS= read -r encoded; do
            [[ -n "$encoded" ]] || continue
            encoded="${encoded//-/+}"
            encoded="${encoded//_//}"
            printf '%s\n' "$(decode_b64 "$encoded" 2>/dev/null || true)"
        done <<< "$b64"
    fi

    printf '%s' "$flat" \
        | grep -oE "https?://[^\"'<>[:space:]\\\\]+\.(m3u8|mp4)([^\"'<>[:space:]\\\\]*)?" || true
}

extract_video_url_veranime() {
    local html="$1" candidate
    while IFS= read -r candidate; do
        [[ -n "$candidate" ]] || continue
        candidate=$(clean_video_url "$candidate")
        video_url_valid_veranime "$candidate" || continue
        printf '%s' "$candidate"
        return 0
    done < <(video_url_candidates_veranime "$html")
    return 1
}

resolve_stream_veranime() {
    local ep_url="$1" html="$WORK_DIR/episode.html" player="$WORK_DIR/player.html" src

    get "$ep_url" "$html" || return 1

    while IFS= read -r src; do
        [[ -n "$src" ]] || continue
        case "$src" in
            *zilla-networks.com/m3u8/*)
                STREAM_URL="$src"
                STREAM_REFERER="$src"
                SOURCE_NAME="zilla HLS"
                return 0
                ;;
        esac
        get "$src" "$player" -e "$ep_url" || continue
        STREAM_URL=$(extract_video_url_veranime "$player") || continue
        STREAM_REFERER="$src"
        case "$src" in
            *mp4upload.com*) SOURCE_NAME="mp4upload" ;;
            *bysekoze.com*) SOURCE_NAME="bysekoze" ;;
            *doodstream.com*) SOURCE_NAME="doodstream" ;;
            *voe.sx*) SOURCE_NAME="voe" ;;
            *vidara.*) SOURCE_NAME="vidara" ;;
            *mega.nz*) SOURCE_NAME="mega" ;;
            *) SOURCE_NAME="reproductor" ;;
        esac
        return 0
    done < <(player_candidates_veranime "$html")

    return 1
}
