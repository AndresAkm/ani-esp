# ── Búsqueda de animes ──────────────────────────────────────
# URL del título elegido: primera coincidencia exacta de título en el TSV.
lookup_url() {
    local file="$1" title="$2" url name
    while IFS=$'\t' read -r url name; do
        if [[ "$name" == "$title" ]]; then
            printf '%s' "$url"
            return 0
        fi
    done < "$file"
    return 1
}

# search_anime <término>: fija SELECTION_TITLE y SELECTION_URL.
search_anime() {
    local query="$1" html="$WORK_DIR/search.html" tsv="$WORK_DIR/results.tsv"

    echo -e "${CYAN}  Buscando \"${YELLOW}${query}${CYAN}\"...${NC}"
    if ! get "$BASE_URL/buscar/$(url_encode "$query")/" "$html"; then
        warn "No se pudo consultar jkanime.net."
        pause
        return 1
    fi

    grep -oE '<h5><a[[:space:]]+href="[^"]+"[^>]*>[^<]*' "$html" \
        | sed -E 's/^<h5><a[[:space:]]+href="([^"]+)"[^>]*>(.*)$/\1\t\2/' \
        | sed 's/&quot;//g' \
        | awk -F'\t' '$1 ~ /^https?:\/\//' > "$tsv" || true

    if [[ ! -s "$tsv" ]]; then
        echo -e "  ${YELLOW}Sin resultados para \"${query}\".${NC}"
        pause
        return 1
    fi

    local url title
    if [[ "$(wc -l < "$tsv")" -eq 1 ]]; then
        IFS=$'\t' read -r url title < "$tsv"
        echo -e "  ${GREEN}Cargando \"${title}\"...${NC}"
    else
        title=$(cut -f2- "$tsv" | picker "Elige un anime: " "" "20") || true
        [[ -z "$title" ]] && return 1
        url=$(lookup_url "$tsv" "$title") || return 1
    fi

    SELECTION_TITLE="$title"
    SELECTION_URL="$url"
}
