# ── Reproducción y posición ─────────────────────────────────
show_info() {
    local titulo="$1" etiqueta="$2" origen="$3"
    echo -e "  ${GREEN}${titulo}${NC}"
    echo -e "  ${CYAN}${etiqueta}  ·  ${PURPLE}${PROVIDER_NAME}${CYAN}  ·  ${BLUE}${origen}${NC}"
    thin_rule
    echo ""
}

# seconds_to_hms "123.456" → "00:02:03"
seconds_to_hms() {
    local value="${1%$'\r'}" secs
    secs="${value%%.*}"
    [[ "$secs" =~ ^[0-9]+$ ]] || { echo "00:00:00"; return; }
    secs=$((10#$secs))
    printf '%02d:%02d:%02d' $((secs / 3600)) $(((secs % 3600) / 60)) $((secs % 60))
}

# watch_later_position <dir>: lee start= del archivo que mpv guarda al salir.
watch_later_position() {
    local dir="$1" file line
    for file in "$dir"/*; do
        [[ -f "$file" ]] || continue
        line=$(grep -m1 '^start=' "$file" 2>/dev/null) || continue
        [[ -n "${line#start=}" ]] || continue
        seconds_to_hms "${line#start=}"
        return 0
    done
    return 1
}

compat_mode_requested() {
    case "${ANI_ESP_COMPAT:-}" in
        1|true|TRUE|yes|YES|on|ON) return 0 ;;
        *) return 1 ;;
    esac
}

# play_media <stream> <etiqueta> <inicio>: fija POSITION.
play_media() {
    local stream="$1" label="$2" start="${3:-00:00:00}"
    local wl_dir="$WORK_DIR/watch_later"

    if [[ "$ENVIRONMENT" == termux ]]; then
        if pm list packages 2>/dev/null | grep -q 'org.videolan.vlc'; then
            am start -a android.intent.action.VIEW -d "$stream" \
                -n org.videolan.vlc/org.videolan.vlc.gui.video.VideoPlayerActivity > /dev/null 2>&1
        else
            termux-open-url "$stream"
        fi
        POSITION="00:00:00"
        return 0
    fi

    if ! command -v mpv > /dev/null 2>&1; then
        warn "mpv no está instalado."
        POSITION="00:00:00"
        return 0
    fi

    rm -rf "$wl_dir"
    mkdir -p "$wl_dir"

    local args=(
        --save-position-on-quit
        "--watch-later-directory=$wl_dir"
        "--start=$start"
        --msg-level=ffmpeg=no
        "--force-media-title=$label"
    )
    if [[ "$PROVIDER" == veranime ]]; then
        args+=(--user-agent="$USER_AGENT")
        args+=(--http-header-fields="Sec-Fetch-Site: same-origin,Referer: ${STREAM_REFERER},Accept-Language: es-ES,es;q=0.9")
    fi

    if compat_mode_requested; then
        warn "Se activó el modo de compatibilidad de mpv (--vo=x11 --hwdec=no, LIBGL_ALWAYS_SOFTWARE=1)."
        if ! LIBGL_ALWAYS_SOFTWARE=1 mpv "${args[@]}" --vo=x11 --hwdec=no "$stream" > /dev/null; then
            warn "mpv también falló en modo de compatibilidad."
        fi
    elif ! mpv "${args[@]}" "$stream" > /dev/null; then
        warn "mpv falló; reintentando en modo de compatibilidad (--vo=x11 --hwdec=no, LIBGL_ALWAYS_SOFTWARE=1)."
        rm -rf "$wl_dir"
        mkdir -p "$wl_dir"
        if ! LIBGL_ALWAYS_SOFTWARE=1 mpv "${args[@]}" --vo=x11 --hwdec=no "$stream" > /dev/null; then
            warn "mpv también falló en modo de compatibilidad."
        fi
    fi

    POSITION=$(watch_later_position "$wl_dir") || POSITION="$start"
}
