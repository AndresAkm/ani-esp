# ── Punto de entrada y argumentos ───────────────────────────
main() {
    ENVIRONMENT=$(detect_env)

    local deps=(curl fzf jq grep sed awk base64)
    [[ "$ENVIRONMENT" == termux ]] || deps+=(mpv)
    check_dependencies "${deps[@]}"

    make_work_dir
    init_history

    local query="$CLI_QUERY"
    if (( CONTINUE )) && [[ -z "$query" ]]; then
        query=$(get_last_anime)
    fi
    while :; do
        if [[ -z "$query" ]]; then
            clear_screen
            banner "${GREEN}✦ Catálogo — jkanime.net${NC}"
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
