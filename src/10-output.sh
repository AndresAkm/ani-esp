# ── Salida y mensajes ───────────────────────────────────────
warn() { echo -e "${YELLOW}$*${NC}" >&2; }
fail() { echo -e "${RED}$*${NC}" >&2; exit 1; }
clear_screen() { clear 2>/dev/null || printf '\033[H\033[2J'; }
thin_rule() { echo -e "${CYAN}─────────────────────────────────────────${NC}"; }

# Evita que un mensaje de error desaparezca con el siguiente clear_screen.
pause() { [[ -t 0 ]] && read -rp "  ${CYAN}Presiona Enter para continuar...${NC}" _; }

# banner "línea" ... : recuadro con las líneas indicadas
banner() {
    local line
    echo -e "${CYAN}══════════════════════════════════════${NC}"
    for line in "$@"; do
        echo -e "  ${line}"
    done
    echo -e "${CYAN}══════════════════════════════════════${NC}"
}
