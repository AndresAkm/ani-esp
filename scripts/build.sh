#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
OUTPUT="$ROOT/ani-esp"
MODULES=(
    src/00-config.sh
    src/10-output.sh
    src/15-system.sh
    src/20-temp.sh
    src/30-network.sh
    src/35-provider.sh
    src/40-history.sh
    src/50-ui.sh
    src/60-search.sh
    src/70-anime.sh
    src/80-stream.sh
    src/85-veranime.sh
    src/90-playback.sh
    src/95-watch.sh
    src/99-main.sh
)

render() {
    cat <<'HEADER'
#!/usr/bin/env bash
#
# ani-esp — busca y reproduce anime en español desde jkanime.net o verani.me con mpv.
#
# ARCHIVO GENERADO por scripts/build.sh a partir de src/*.sh.
# No editar a mano: modifica el módulo correspondiente y reconstruye.
#
HEADER

    local module
    for module in "${MODULES[@]}"; do
        printf '\n# ══════════════════════════════════════════════════════════════\n'
        printf '# Módulo: %s\n' "$module"
        printf '# ══════════════════════════════════════════════════════════════\n\n'
        cat "$ROOT/$module"
    done
}

for module in "${MODULES[@]}"; do
    if [[ ! -f "$ROOT/$module" ]]; then
        echo "Falta el módulo: $module" >&2
        exit 1
    fi
done

case "${1:-}" in
    --check)
        tmp=$(mktemp "${TMPDIR:-/tmp}/ani-esp-check.XXXXXX")
        trap 'rm -f "$tmp"' EXIT
        render > "$tmp"
        if cmp -s "$tmp" "$OUTPUT"; then
            echo "ani-esp está sincronizado con src/."
        else
            echo "ani-esp está desactualizado: ejecuta 'bash scripts/build.sh'." >&2
            exit 1
        fi
        ;;
    "")
        tmp=$(mktemp "${TMPDIR:-/tmp}/ani-esp-build.XXXXXX")
        trap 'rm -f "$tmp"' EXIT
        render > "$tmp"
        chmod +x "$tmp"
        mv "$tmp" "$OUTPUT"
        trap - EXIT
        echo "Generado $OUTPUT"
        ;;
    *)
        echo "Uso: bash scripts/build.sh [--check]" >&2
        exit 2
        ;;
esac
