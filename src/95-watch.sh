# ── Flujo de visualización ──────────────────────────────────
# watch_anime <título> <url del anime>: reproduce y gestiona el menú.
# Devuelve al menú de búsqueda con "Menú"; sale del script con "Salir".
watch_anime() {
    local titulo="$1" anime_url="${2%/}"
    local html="$WORK_DIR/anime.html"
    local es_pelicula=0 tipo total ultimo ultimo_label
    local ep progress="00:00:00"

    echo -e "${CYAN}  Obteniendo página de \"${GREEN}${titulo}${CYAN}\"...${NC}"
    if ! get "$anime_url/" "$html" -c "$WORK_DIR/cookies.txt"; then
        warn "No se pudo cargar la página del anime."
        pause
        return 0
    fi

    tipo=$(get_anime_type "$html" "$anime_url") || true
    [[ "$tipo" == Pelicula* || "$tipo" == Película* ]] && es_pelicula=1

    total=$(load_episodes "$html" "$anime_url") || true
    if [[ -z "$total" || ! "$total" =~ ^[0-9]+$ || "$total" -eq 0 || ! -s "$WORK_DIR/episodes.tsv" ]]; then
        echo -e "${RED}  No se encontraron episodios para \"${titulo}\".${NC}"
        echo -e "  Enlace: ${CYAN}${anime_url}${NC}"
        pause
        return 0
    fi

    ultimo=$(get_last_cap "$titulo")
    ultimo_label="$ultimo"
    [[ -n "$ultimo" ]] && ultimo_label=$(episode_display "$ultimo")

    banner "Anime: ${GREEN}${titulo}${NC}" \
        "Tipo:  ${YELLOW}${tipo}${NC}" \
        "Último visto: ${GREEN}${ultimo_label:--}${NC}"

    if (( CONTINUE )) && [[ -n "$ultimo" ]]; then
        if episode_exists "$ultimo"; then
            ep="$ultimo"
            progress=$(get_progress "$titulo")
        else
            warn "El episodio guardado (${ultimo}) ya no está disponible."
            ep=$(pick_episode "$titulo" "$tipo" "$total" "$ultimo_label") || true
            [[ -z "$ep" ]] && return 0
        fi
    elif (( es_pelicula )); then
        if episode_exists 1; then
            ep=1
        else
            echo -e "${RED}  No se encontró la película en el listado de episodios.${NC}"
            pause
            return 0
        fi
    else
        ep=$(pick_episode "$titulo" "$tipo" "$total" "$ultimo_label") || true
        [[ -z "$ep" ]] && return 0
    fi

    while :; do
        clear_screen

        local etiqueta ep_url
        if (( es_pelicula )); then
            etiqueta="Película"
        else
            etiqueta=$(episode_label "$ep")
        fi
        ep_url=$(episode_url "$anime_url" "$ep" "$es_pelicula") || true

        echo -e "${CYAN}  Obteniendo fuente del episodio...${NC}"
        if resolve_stream "$ep_url"; then
            show_info "$titulo" "$etiqueta" "$SOURCE_NAME"
            echo -e "${CYAN}  Reproduciendo con mpv...${NC}"
            if play_media "$STREAM_URL" "$titulo - $etiqueta" "$progress"; then
                progress="$POSITION"
                save_history "$titulo" "$ep" "$progress"
            else
                warn "No se guardó el progreso: no se pudo reproducir."
            fi
        else
            echo -e "${RED}  No se pudo obtener un enlace de video para este episodio.${NC}"
        fi

        local accion
        while :; do
            thin_rule
            echo -e "  ${GREEN}${titulo}${NC} · ${YELLOW}${etiqueta}${NC}"
            thin_rule

            if (( es_pelicula )); then
                accion=$(printf '%s\n' "↺  Repetir" "✕  Salir" "⏎  Menú" | picker "Acción: " "" "10") || true
            else
                accion=$(printf '%s\n' "▶  Siguiente" "↺  Repetir" "◀  Anterior" "☰  Episodios" "✕  Salir" "⏎  Menú" \
                    | picker "Acción: " "" "10") || true
            fi

            case "${accion:-}" in
                *Siguiente)
                    local siguiente
                    siguiente=$(episode_next "$ep") || true
                    if [[ -z "$siguiente" ]]; then
                        echo -e "  ${YELLOW}Ya estás en el último episodio.${NC}"
                        continue
                    fi
                    ep="$siguiente"
                    ;;
                *Anterior)
                    local anterior
                    anterior=$(episode_prev "$ep") || true
                    if [[ -z "$anterior" ]]; then
                        echo -e "  ${YELLOW}Ya estás en el primer episodio.${NC}"
                        continue
                    fi
                    ep="$anterior"
                    ;;
                *Repetir)
                    ;;
                *Episodios)
                    local elegido
                    elegido=$(pick_episode "$titulo" "$tipo" "$total" "$(episode_display "$ep")") || true
                    [[ -z "$elegido" ]] && continue
                    ep="$elegido"
                    ;;
                *Menú)
                    return 0
                    ;;
                *)
                    exit 0
                    ;;
            esac

            progress="00:00:00"
            save_history "$titulo" "$ep" "$progress"
            break
        done
    done
}
