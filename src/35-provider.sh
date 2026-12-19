provider_valid() {
    case "${1:-}" in
        jkanime|veranime) return 0 ;;
        *) return 1 ;;
    esac
}

provider_display_name() {
    case "${1:-}" in
        jkanime) printf 'jkanime.net' ;;
        veranime) printf 'verani.me' ;;
        *) printf '%s' "$1" ;;
    esac
}

provider_base_url() {
    case "${1:-}" in
        jkanime) printf 'https://jkanime.net' ;;
        veranime) printf 'https://verani.me' ;;
        *) printf '' ;;
    esac
}

read_saved_provider() {
    [[ -r "$CONFIG_FILE" ]] || return 0
    grep '^PROVIDER=' "$CONFIG_FILE" 2>/dev/null \
        | tail -n 1 \
        | sed -e 's/^PROVIDER=//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
            -e 's/^"//' -e 's/"$//' \
        | tr -d '\r' || true
}

apply_provider() {
    local provider="${1:-}"
    provider_valid "$provider" || return 1
    PROVIDER="$provider"
    PROVIDER_NAME=$(provider_display_name "$PROVIDER")
    BASE_URL=$(provider_base_url "$PROVIDER")
}

resolve_provider() {
    local saved=""
    if [[ -n "${PROVIDER_CLI:-}" ]]; then
        PROVIDER="$PROVIDER_CLI"
    else
        saved=$(read_saved_provider)
        if [[ -n "$saved" ]]; then
            if provider_valid "$saved"; then
                PROVIDER="$saved"
            else
                warn "El proveedor guardado (${saved}) no es válido; se usará jkanime."
                PROVIDER="jkanime"
            fi
        else
            PROVIDER="jkanime"
        fi
    fi
    apply_provider "$PROVIDER"
}

set_provider_config() {
    local provider="${1:-}" tmp
    provider_valid "$provider" || return 1
    mkdir -p "$HISTORY_DIR" || return 1
    tmp="$CONFIG_FILE.tmp.$$"
    printf 'PROVIDER=%s\n' "$provider" > "$tmp" || {
        rm -f "$tmp"
        return 1
    }
    mv "$tmp" "$CONFIG_FILE"
}
