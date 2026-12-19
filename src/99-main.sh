# ── Punto de entrada y argumentos ───────────────────────────
main() {
    if [[ -n "$SET_PROVIDER" ]]; then
        if ! set_provider_config "$SET_PROVIDER"; then
            fail "No se pudo guardar el proveedor predeterminado."
        fi
        echo -e "  ${GREEN}Proveedor predeterminado guardado:${NC} ${SET_PROVIDER} ($(provider_display_name "$SET_PROVIDER"))"
        return 0
    fi

    resolve_provider
    ENVIRONMENT=$(detect_env)

    local deps=(curl fzf jq grep sed awk base64)
    [[ "$ENVIRONMENT" == termux ]] || deps+=(mpv)
    check_dependencies "${deps[@]}"

    make_work_dir
    init_history

    local query="$CLI_QUERY" picked provider resume_provider
    if (( LIST_STARTED )); then
        if ! has_started_animes; then
            echo -e "  ${YELLOW}No hay animes empezados en el historial.${NC}"
            return 0
        fi
        picked=$(pick_started_anime) || true
        if [[ -z "$picked" ]]; then
            return 0
        fi
        IFS=$'\t' read -r provider query <<< "$picked"
        apply_provider "$provider"
        CONTINUE=1
    elif (( CONTINUE == 0 )) && [[ -z "$query" ]]; then
        if startup_menu; then
            query="$STARTUP_QUERY"
            clear_screen
        fi
    fi
    if (( CONTINUE )) && [[ -z "$query" ]]; then
        query=$(get_last_anime)
        resume_provider=$(get_saved_anime_provider "$query")
        [[ -n "$resume_provider" ]] && apply_provider "$resume_provider"
    elif (( CONTINUE )) && [[ -n "$query" && -z "$PROVIDER_CLI" ]]; then
        resume_provider=$(get_saved_anime_provider "$query")
        [[ -n "$resume_provider" ]] && apply_provider "$resume_provider"
    fi
    while :; do
        if [[ -z "$query" ]]; then
            clear_screen
            banner "${GREEN}✦ Catálogo — ${PROVIDER_NAME}${NC}"
            if ! read -rp "$(echo -e "  ${CYAN}✦ Escribe el nombre del anime: ${NC}")" query; then
                echo
                exit 0
            fi
            clear_screen
        fi

        if [[ -z "${query// /}" ]]; then
            echo -e "  ${YELLOW}No escribiste ningún nombre.${NC}"
            query=""
            [[ -n "$CLI_QUERY" ]] && exit 0
            continue
        fi

        if search_anime "$query"; then
            watch_anime "$SELECTION_TITLE" "$SELECTION_URL"
        fi

        query=""
        [[ -n "$CLI_QUERY" ]] && exit 0
    done
}

parse_args() {
    while (( $# > 0 )); do
        case "$1" in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--version)
                show_version
                exit 0
                ;;
            -c|--continue)
                CONTINUE=1
                ;;
            -l|--list)
                LIST_STARTED=1
                ;;
            -p|--provider)
                if (( $# < 2 )) || [[ -z "$2" ]]; then
                    echo -e "${RED}Falta el nombre del proveedor para $1.${NC}" >&2
                    echo -e "${CYAN}Proveedores disponibles: jkanime, veranime.${NC}" >&2
                    exit 1
                fi
                if ! provider_valid "$2"; then
                    echo -e "${RED}Proveedor no válido: $2${NC}" >&2
                    echo -e "${CYAN}Proveedores disponibles: jkanime, veranime.${NC}" >&2
                    exit 1
                fi
                PROVIDER_CLI="$2"
                shift
                ;;
            --provider=*)
                PROVIDER_CLI="${1#*=}"
                if ! provider_valid "$PROVIDER_CLI"; then
                    echo -e "${RED}Proveedor no válido: $PROVIDER_CLI${NC}" >&2
                    echo -e "${CYAN}Proveedores disponibles: jkanime, veranime.${NC}" >&2
                    exit 1
                fi
                ;;
            --set-provider)
                if (( $# < 2 )) || [[ -z "$2" ]]; then
                    echo -e "${RED}Falta el nombre del proveedor para $1.${NC}" >&2
                    echo -e "${CYAN}Proveedores disponibles: jkanime, veranime.${NC}" >&2
                    exit 1
                fi
                if ! provider_valid "$2"; then
                    echo -e "${RED}Proveedor no válido: $2${NC}" >&2
                    echo -e "${CYAN}Proveedores disponibles: jkanime, veranime.${NC}" >&2
                    exit 1
                fi
                SET_PROVIDER="$2"
                shift
                ;;
            --set-provider=*)
                SET_PROVIDER="${1#*=}"
                if ! provider_valid "$SET_PROVIDER"; then
                    echo -e "${RED}Proveedor no válido: $SET_PROVIDER${NC}" >&2
                    echo -e "${CYAN}Proveedores disponibles: jkanime, veranime.${NC}" >&2
                    exit 1
                fi
                ;;
            --)
                shift
                break
                ;;
            -?*)
                echo -e "${RED}Opción no reconocida: $1${NC}" >&2
                show_help >&2
                exit 1
                ;;
            *)
                break
                ;;
        esac
        shift
    done
    CLI_QUERY="$*"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    parse_args "$@"
    main
fi
