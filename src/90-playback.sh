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

play_media_termux() {
    local stream="$1" packages=""

    if command -v pm > /dev/null 2>&1 && command -v am > /dev/null 2>&1; then
        packages=$(pm list packages 2>/dev/null) || packages=""
        if [[ $'\n'"${packages}"$'\n' == *$'\npackage:org.videolan.vlc\n'* ]]; then
            if am start -a android.intent.action.VIEW -d "$stream" -p org.videolan.vlc > /dev/null 2>&1; then
                return 0
            fi
        fi
    fi

    if command -v termux-open-url > /dev/null 2>&1 && termux-open-url "$stream" > /dev/null 2>&1; then
        return 0
    fi

    if command -v am > /dev/null 2>&1 && am start -a android.intent.action.VIEW -d "$stream" > /dev/null 2>&1; then
        return 0
    fi

    warn "No se pudo abrir el video en el reproductor del sistema."
    return 1
}

prepare_watch_later_dir() {
    local dir="$1"
    rm -rf "$dir" && mkdir -p "$dir"
}

run_mpv_attempt() {
    local compat="$1" log="$2"
    shift 2
    if [[ "$compat" == 1 ]]; then
        LIBGL_ALWAYS_SOFTWARE=1 mpv "$@" > "$log" 2>&1
    else
        mpv "$@" > "$log" 2>&1
    fi
}

show_mpv_log() {
    local log="$1" line
    [[ -s "$log" ]] || return 0
    warn "Salida de mpv:"
    while IFS= read -r line; do
        warn "  $line"
    done < <(tail -n 8 "$log" 2>/dev/null)
}

# play_media <stream> <etiqueta> <inicio>: fija POSITION.
play_media() {
    local stream="$1" label="${2:-Video}" start="${3:-00:00:00}"
    local wl_dir="$WORK_DIR/watch_later"

    [[ "$start" =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] || start="00:00:00"
    POSITION="$start"

    if [[ -z "$stream" ]]; then
        warn "No se recibió una URL de video válida."
        return 1
    fi

    if [[ "$ENVIRONMENT" == termux ]]; then
        play_media_termux "$stream" || true
        POSITION="00:00:00"
        return 0
    fi

    if ! command -v mpv > /dev/null 2>&1; then
        warn "mpv no está instalado."
        return 1
    fi

    if ! prepare_watch_later_dir "$wl_dir"; then
        warn "No se pudo preparar el directorio de posición de mpv."
        return 1
    fi

    local -a args=(
        --save-position-on-quit
        "--watch-later-directory=$wl_dir"
        "--start=$start"
        --msg-level=ffmpeg=warn
        "--force-media-title=$label"
    )
    if [[ "$ENVIRONMENT" == wsl ]]; then
        args+=(--pulse-latency-hacks=yes)
        args+=(--audio-buffer=2)
    fi
    if [[ "$PROVIDER" == veranime ]]; then
        args+=(--user-agent="$USER_AGENT")
        args+=(--http-header-fields="Sec-Fetch-Site: same-origin")
        if [[ -n "$STREAM_REFERER" ]]; then
            args+=(--http-header-fields-append="Referer: ${STREAM_REFERER//,/%2C}")
        fi
        args+=(--http-header-fields-append="Accept-Language: es-ES")
    fi

    local normal_log="$WORK_DIR/mpv-normal.log"
    local compat_log="$WORK_DIR/mpv-compat.log"

    local ok=1
    if compat_mode_requested; then
        warn "Se activó el modo de compatibilidad de mpv (--vo=x11 --hwdec=no, LIBGL_ALWAYS_SOFTWARE=1)."
        if ! run_mpv_attempt 1 "$compat_log" "${args[@]}" --vo=x11 --hwdec=no -- "$stream"; then
            warn "mpv también falló en modo de compatibilidad."
            show_mpv_log "$compat_log"
            ok=0
        fi
    elif ! run_mpv_attempt 0 "$normal_log" "${args[@]}" -- "$stream"; then
        warn "mpv falló; reintentando en modo de compatibilidad (--vo=x11 --hwdec=no, LIBGL_ALWAYS_SOFTWARE=1)."
        prepare_watch_later_dir "$wl_dir" || true
        if ! run_mpv_attempt 1 "$compat_log" "${args[@]}" --vo=x11 --hwdec=no -- "$stream"; then
            warn "mpv también falló en modo de compatibilidad."
            show_mpv_log "$compat_log"
            ok=0
        fi
    fi

    POSITION=$(watch_later_position "$wl_dir") || POSITION="$start"
    (( ok )) || return 1
}
