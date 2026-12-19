# ── Entorno y dependencias ──────────────────────────────────
detect_env() {
    if grep -qi microsoft /proc/version 2>/dev/null || [[ -n "${WSL_DISTRO_NAME:-}" ]]; then
        echo wsl
    elif [[ -n "${PREFIX:-}" && "${PREFIX:-}" == *com.termux* ]]; then
        echo termux
    else
        echo linux
    fi
}

check_dependencies() {
    local missing=() cmd
    for cmd in "$@"; do
        command -v "$cmd" > /dev/null 2>&1 || missing+=("$cmd")
    done
    if (( ${#missing[@]} > 0 )); then
        echo -e "${CYAN}[$(basename "$0")]${RED} Dependencias faltantes:${NC}" >&2
        for cmd in "${missing[@]}"; do
            echo -e "${CYAN}  - $cmd${NC}" >&2
        done
        echo -e "${GREEN}Instálalas antes de usar este script.${NC}" >&2
        exit 1
    fi
}
