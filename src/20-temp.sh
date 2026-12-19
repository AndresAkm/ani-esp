# ── Archivos temporales ─────────────────────────────────────
cleanup() {
    [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]] && rm -rf "$WORK_DIR"
}
trap cleanup EXIT

make_work_dir() {
    WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ani-esp.XXXXXX" 2>/dev/null || mktemp -d 2>/dev/null) ||
        fail "No se pudo crear el directorio temporal."
}
