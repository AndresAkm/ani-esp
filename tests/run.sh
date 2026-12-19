#!/usr/bin/env bash
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TESTS="$ROOT/tests"
FIXTURES="$TESTS/fixtures"
STUBS="$TESTS/bin"
SCRIPT="$ROOT/ani-esp"

PASS=0
FAIL=0

TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/ani-esp-tests.XXXXXX")
trap 'rm -rf "$TMP_ROOT"' EXIT

TMPBIN="$TMP_ROOT/bin"
mkdir -p "$TMPBIN"
cp "$STUBS/curl" "$STUBS/fzf" "$STUBS/mpv" "$TMPBIN/"
chmod +x "$TMPBIN/curl" "$TMPBIN/fzf" "$TMPBIN/mpv"

LAST_OUT=""
LAST_CODE=0

pass() { PASS=$((PASS + 1)); printf 'ok - %s\n' "$1"; }
fail() {
    FAIL=$((FAIL + 1))
    printf 'not ok - %s\n' "$1"
    [[ -n "${2:-}" ]] && printf '  %s\n' "$2"
}

check_eq() {
    local desc="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        pass "$desc"
    else
        fail "$desc" "esperado [$expected], obtenido [$actual]"
    fi
}

check_contains() {
    local desc="$1" text="$2" needle="$3"
    if [[ "$text" == *"$needle"* ]]; then
        pass "$desc"
    else
        fail "$desc" "falta [$needle]"
    fi
}

check_not_contains() {
    local desc="$1" text="$2" needle="$3"
    if [[ "$text" != *"$needle"* ]]; then
        pass "$desc"
    else
        fail "$desc" "no esperaba [$needle]"
    fi
}

check_true() {
    local desc="$1"
    shift
    if "$@"; then
        pass "$desc"
    else
        fail "$desc"
    fi
}

check_file_contains() {
    local desc="$1" file="$2" needle="$3"
    if [[ -f "$file" ]] && grep -qF -- "$needle" "$file"; then
        pass "$desc"
    else
        fail "$desc" "falta [$needle] en $file"
    fi
}

check_file_not_contains() {
    local desc="$1" file="$2" needle="$3"
    if [[ -f "$file" ]] && grep -qF -- "$needle" "$file"; then
        fail "$desc" "no esperaba [$needle] en $file"
    else
        pass "$desc"
    fi
}

make_case() {
    local name="$1"
    local dir="$TMP_ROOT/$name"
    mkdir -p "$dir/home"
    : > "$dir/queue"
    : > "$dir/curl.log"
    : > "$dir/mpv.log"
    : > "$dir/fzf.log"
    printf '%s' "$dir"
}

set_queue() {
    local dir="$1"
    shift
    printf '%s\n' "$@" > "$dir/queue"
}

write_history() {
    local dir="$1" json="$2"
    mkdir -p "$dir/home/ani-esp"
    printf '%s\n' "$json" > "$dir/home/ani-esp/history.json"
}

run_cli() {
    local case_dir="$1"
    shift
    (
        export HOME="$case_dir/home"
        export PATH="$TMPBIN:$PATH"
        export FIXTURE_DIR="$FIXTURES"
        export FZF_QUEUE="$case_dir/queue"
        export FZF_LOG="$case_dir/fzf.log"
        export CURL_LOG="$case_dir/curl.log"
        export MPV_LOG="$case_dir/mpv.log"
        export MPV_END_POSITION="${MPV_END_POSITION:-65.4}"
        export MPV_NO_SAVE="${MPV_NO_SAVE:-0}"
        export MPV_FAIL_FIRST="${MPV_FAIL_FIRST:-0}"
        export MPV_FAIL_ALWAYS="${MPV_FAIL_ALWAYS:-0}"
        export MPV_ERROR_MESSAGE="${MPV_ERROR_MESSAGE:-}"
        export ANI_ESP_COMPAT="${ANI_ESP_COMPAT:-}"
        if [[ -n "${CLI_STDIN:-}" ]]; then
            exec < "$CLI_STDIN"
        else
            exec < /dev/null
        fi
        cd "$ROOT" || exit 1
        bash "$SCRIPT" "$@"
    )
}

cli() {
    local case_dir="$1"
    shift
    LAST_OUT=$(run_cli "$case_dir" "$@" 2>&1)
    LAST_CODE=$?
}

unit_value() {
    FIXTURE_DIR="$FIXTURES" bash -c '
        set +e
        source "$1" > /dev/null 2>&1
        set +u +o pipefail
        WORK_DIR="$2"
        mkdir -p "$WORK_DIR"
        eval "$3"
    ' _ "$SCRIPT" "$TMP_ROOT/unit" "$1"
}

history_field() {
    local dir="$1" expr="$2"
    jq -r "$expr" "$dir/home/ani-esp/history.json" 2>/dev/null
}

# ── Sintaxis y unidades ──────────────────────────────────────
if bash -n "$SCRIPT"; then
    pass "sintaxis del script"
else
    fail "sintaxis del script"
fi

if bash "$ROOT/scripts/build.sh" --check > /dev/null 2>&1; then
    pass "ani-esp sincronizado con src/"
else
    fail "ani-esp sincronizado con src/" "ejecuta: bash scripts/build.sh"
fi

check_eq "seconds_to_hms trunca decimales" "00:02:03" "$(unit_value 'seconds_to_hms "123.456"')"
check_eq "seconds_to_hms entrada inválida" "00:00:00" "$(unit_value 'seconds_to_hms "abc"')"
check_eq "url_encode codifica espacios" "sousou%20no%20frieren" "$(unit_value 'url_encode "sousou no frieren"')"
check_eq "extract_video_url directo" "https://cdn.example/um.mp4" \
    "$(unit_value 'extract_video_url "$FIXTURE_DIR/player_um.html"')"
check_eq "extract_video_url atob" "https://cdn.example/tengu.mp4" \
    "$(unit_value 'extract_video_url "$FIXTURE_DIR/player_atob.html"')"
check_eq "player_candidates prefiere um" "https://jkanime.net/jkplayer/um?e=u" \
    "$(unit_value 'player_candidates "$FIXTURE_DIR/episode_frieren.html" | sed -n 1p')"
check_eq "player_candidates segundo es tengu" "https://jkanime.net/jkplayer/tengu?e=t" \
    "$(unit_value 'player_candidates "$FIXTURE_DIR/episode_frieren.html" | sed -n 2p')"

expected=$(printf 'https://verani.me/magia/\tMagia & Aventura\nhttps://verani.me/pelicula/test/\tPelícula "Test"')
check_eq "parse_veranime_search extrae tarjetas y entidades" "$expected" \
    "$(unit_value 'parse_veranime_search "$FIXTURE_DIR/verani_search_mixta.html"')"

expected=$(printf '%s\n' \
    $'10001\tT1 E1\tEl final de la aventura\thttps://verani.me/sousou-no-frieren/capitulo-1-el-final-de-la-aventura/' \
    $'10010\tT1 E10\tUna maga poderosa\thttps://verani.me/sousou-no-frieren/capitulo-10-una-maga-poderosa/' \
    $'10011\tT1 E11\tMagia & algo\thttps://verani.me/sousou-no-frieren/capitulo-11-magia/' \
    $'20002\tT2 E2\tCapitulo 2\thttps://verani.me/sousou-no-frieren/episodio-2/' \
    $'20010\tT2 E10\tCapitulo 10\thttps://verani.me/sousou-no-frieren/episodio-2x10/')
check_eq "parse_veranime_episodes ordena y agrupa temporadas" "$expected" \
    "$(unit_value 'parse_veranime_episodes "$FIXTURE_DIR/verani_anime_frieren.html"')"

expected=$(printf '%s\n' \
    'https://player.zilla-networks.com/m3u8/abc123' \
    'https://www.mp4upload.com/embed-77ecr9my5wbn.html' \
    'https://bysekoze.com/e/aaa' \
    'https://doodstream.com/e/legacy')
check_eq "player_candidates_veranime prioriza y limpia iframes" "$expected" \
    "$(unit_value 'player_candidates_veranime "$FIXTURE_DIR/verani_episode.html"')"

check_eq "extract_video_url_veranime video directo" "https://a3.mp4upload.com:183/d/abc/video.mp4" \
    "$(unit_value 'extract_video_url_veranime "$FIXTURE_DIR/verani_player_mp4upload.html"')"
check_eq "extract_video_url_veranime atob" "https://cdn.example/verani_atob.m3u8" \
    "$(unit_value 'extract_video_url_veranime "$FIXTURE_DIR/verani_player_atob.html"')"
check_eq "extract_video_url_veranime desescapa JS y entidades" "https://cdn.example/verani_escape.mp4?token=1&x=2" \
    "$(unit_value 'extract_video_url_veranime "$FIXTURE_DIR/verani_player_escape.html"')"
check_eq "extract_video_url_veranime descarta anuncios" "https://cdn.example/real.mp4" \
    "$(unit_value 'extract_video_url_veranime "$FIXTURE_DIR/verani_player_ad.html"')"
check_eq "extract_video_url_veranime fallback URL directa" "https://cdn.example/generico.m3u8?token=abc" \
    "$(unit_value 'extract_video_url_veranime "$FIXTURE_DIR/verani_player_generic.html"')"
check_eq "history_episode_display jkanime" "Ep. 2" \
    "$(unit_value 'history_episode_display "2"')"
check_eq "history_episode_display veranime" "T1 E10" \
    "$(unit_value 'history_episode_display "10010"')"

# ── Flujo completo ───────────────────────────────────────────
CASE=$(make_case flujo)
set_queue "$CASE" \
    "1  ·  Sousou no Frieren - 1" \
    "▶  Siguiente" \
    "☰  Episodios" \
    "3  ·  Sousou no Frieren - 3" \
    "↺  Repetir" \
    "◀  Anterior" \
    "⏎  Menú"

cli "$CASE" "frieren"
check_eq "flujo: exit 0" "0" "$LAST_CODE"
check_contains "flujo: muestra reproducción" "$LAST_OUT" "Reproduciendo"
check_eq "flujo: mpv invocado 5 veces" "5" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "flujo: usa el reproductor preferido" "$CASE/mpv.log" "https://cdn.example/um.mp4"
check_file_contains "flujo: separa la URL con --" "$CASE/mpv.log" "-- https://cdn.example/um.mp4"
check_file_contains "flujo: etiqueta del episodio" "$CASE/mpv.log" "Sousou no Frieren - Episodio 1"
check_file_contains "flujo: resuelve paginado (episodio 3)" "$CASE/curl.log" "https://jkanime.net/sousou-no-frieren/3/"
check_eq "flujo: historial v2" "2" "$(history_field "$CASE" '.version')"
check_eq "flujo: último anime" "Sousou no Frieren" "$(history_field "$CASE" '.last')"
check_eq "flujo: último capítulo" "2" "$(history_field "$CASE" '.animes["Sousou no Frieren"].last_cap')"
check_eq "flujo: progreso guardado" "00:01:05" "$(history_field "$CASE" '.animes["Sousou no Frieren"].progress')"
check_eq "flujo: proveedor guardado" "jkanime" "$(history_field "$CASE" '.animes["Sousou no Frieren"].provider')"
check_true "flujo: campo updated presente" test -n "$(history_field "$CASE" '.animes["Sousou no Frieren"].updated // empty')"

# ── -c con argumento ─────────────────────────────────────────
CASE=$(make_case continue_arg)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "✕  Salir"

cli "$CASE" -c "frieren"
check_eq "-c: exit 0" "0" "$LAST_CODE"
check_eq "-c: una sola reproducción" "1" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "-c: retoma progreso" "$CASE/mpv.log" "--start=00:00:40"
check_file_contains "-c: retoma episodio 2" "$CASE/mpv.log" "Sousou no Frieren - Episodio 2"
check_eq "-c: progreso actualizado" "00:01:05" "$(history_field "$CASE" '.animes["Sousou no Frieren"].progress')"

# ── -c sin argumento (usa .last) ─────────────────────────────
CASE=$(make_case continue_last)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "✕  Salir"

cli "$CASE" -c
check_eq "-c sin argumento: exit 0" "0" "$LAST_CODE"
check_not_contains "-c sin argumento: no pregunta por el último anime" "$LAST_OUT" "Último anime"
check_file_contains "-c sin argumento: retoma progreso" "$CASE/mpv.log" "--start=00:00:40"
check_file_contains "-c sin argumento: retoma episodio 2" "$CASE/mpv.log" "Sousou no Frieren - Episodio 2"

# ── -c con episodio guardado inexistente ─────────────────────
CASE=$(make_case continue_missing)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":9,"progress":"00:00:30","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "1  ·  Sousou no Frieren - 1" "✕  Salir"

cli "$CASE" -c "frieren"
check_eq "-c episodio inexistente: exit 0" "0" "$LAST_CODE"
check_contains "-c episodio inexistente: avisa" "$LAST_OUT" "ya no está disponible"
check_file_contains "-c episodio inexistente: arranca de cero" "$CASE/mpv.log" "--start=00:00:00"
check_file_not_contains "-c episodio inexistente: no usa progreso viejo" "$CASE/mpv.log" "--start=00:00:30"
check_eq "-c episodio inexistente: guarda el nuevo" "1" "$(history_field "$CASE" '.animes["Sousou no Frieren"].last_cap')"

CASE=$(make_case startup_continue)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z","provider":"jkanime"}}}'
printf 'PROVIDER=veranime\n' > "$CASE/home/ani-esp/config"
set_queue "$CASE" "▶  Continuar el último anime" "✕  Salir"
cli "$CASE"
check_eq "inicio continuar: exit 0" "0" "$LAST_CODE"
check_contains "inicio continuar: muestra último anime" "$LAST_OUT" "Último anime:"
check_contains "inicio continuar: muestra título guardado" "$LAST_OUT" "Sousou no Frieren"
check_contains "inicio continuar: muestra proveedor" "$LAST_OUT" "Proveedor:"
check_contains "inicio continuar: muestra minuto guardado" "$LAST_OUT" "Minuto en que lo dejaste:"
check_contains "inicio continuar: muestra progreso guardado" "$LAST_OUT" "00:00:40"
check_file_contains "inicio continuar: ofrece continuar último" "$CASE/fzf.log" "▶  Continuar el último anime"
check_file_contains "inicio continuar: ofrece ver empezados" "$CASE/fzf.log" "☰  Ver animes empezados"
check_file_contains "inicio continuar: ofrece buscar otro" "$CASE/fzf.log" "🔍  Buscar otro anime"
check_file_contains "inicio continuar: usa el proveedor guardado" "$CASE/curl.log" "GET https://jkanime.net/buscar/Sousou%20no%20Frieren/"
check_file_not_contains "inicio continuar: no usa el proveedor activo" "$CASE/curl.log" "https://verani.me/"
check_eq "inicio continuar: una reproducción" "1" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "inicio continuar: retoma progreso" "$CASE/mpv.log" "--start=00:00:40"
check_file_contains "inicio continuar: retoma episodio 2" "$CASE/mpv.log" "Sousou no Frieren - Episodio 2"

CASE=$(make_case startup_decline)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "🔍  Buscar otro anime" "1  ·  Sousou no Frieren - 1" "✕  Salir"
printf 'frieren\n' > "$CASE/stdin"
CLI_STDIN="$CASE/stdin"
cli "$CASE"
unset CLI_STDIN
check_eq "inicio rechazar: exit 0" "0" "$LAST_CODE"
check_contains "inicio rechazar: muestra último anime" "$LAST_OUT" "Último anime:"
check_contains "inicio rechazar: muestra progreso guardado" "$LAST_OUT" "00:00:40"
check_eq "inicio rechazar: una reproducción" "1" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "inicio rechazar: busca por nombre" "$CASE/curl.log" "GET https://jkanime.net/buscar/frieren/"
check_file_contains "inicio rechazar: reproduce episodio elegido" "$CASE/mpv.log" "Sousou no Frieren - Episodio 1"
check_file_contains "inicio rechazar: arranca desde cero" "$CASE/mpv.log" "--start=00:00:00"
check_file_not_contains "inicio rechazar: no retoma progreso viejo" "$CASE/mpv.log" "--start=00:00:40"

CASE=$(make_case startup_list_menu)
write_history "$CASE" '{"version":2,"last":"Shingeki no Kyojin","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z"},"Shingeki no Kyojin":{"last_cap":1,"progress":"00:00:12","updated":"2026-01-02T00:00:00Z"}}}'
set_queue "$CASE" "☰  Ver animes empezados" "[jkanime] Sousou no Frieren  ·  Ep. 2  ·  00:00:40  ·  2026-01-01" "✕  Salir"
cli "$CASE"
check_eq "inicio menú empezados: exit 0" "0" "$LAST_CODE"
check_contains "inicio menú empezados: muestra último anime" "$LAST_OUT" "Shingeki no Kyojin"
check_contains "inicio menú empezados: muestra minuto del último" "$LAST_OUT" "00:00:12"
check_eq "inicio menú empezados: ordena por actualización" "[jkanime] Shingeki no Kyojin" \
    "$(awk -F'  ·  ' '/Shingeki no Kyojin|Sousou no Frieren/ {print $1; exit}' "$CASE/fzf.log")"
check_file_contains "inicio menú empezados: lista Sousou" "$CASE/fzf.log" "[jkanime] Sousou no Frieren  ·  Ep. 2  ·  00:00:40  ·  2026-01-01"
check_file_contains "inicio menú empezados: lista Shingeki" "$CASE/fzf.log" "[jkanime] Shingeki no Kyojin  ·  Ep. 1  ·  00:00:12  ·  2026-01-02"
check_file_contains "inicio menú empezados: busca el elegido" "$CASE/curl.log" "GET https://jkanime.net/buscar/Sousou%20no%20Frieren/"
check_file_contains "inicio menú empezados: retoma progreso" "$CASE/mpv.log" "--start=00:00:40"
check_file_contains "inicio menú empezados: retoma episodio 2" "$CASE/mpv.log" "Sousou no Frieren - Episodio 2"

CASE=$(make_case startup_no_history)
set_queue "$CASE" "1  ·  Sousou no Frieren - 1" "✕  Salir"
printf 'frieren\n' > "$CASE/stdin"
CLI_STDIN="$CASE/stdin"
cli "$CASE"
unset CLI_STDIN
check_eq "inicio sin historial: exit 0" "0" "$LAST_CODE"
check_not_contains "inicio sin historial: no pregunta por último anime" "$LAST_OUT" "Último anime"
check_file_contains "inicio sin historial: busca el nombre ingresado" "$CASE/curl.log" "GET https://jkanime.net/buscar/frieren/"

CASE=$(make_case startup_query)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "1  ·  Sousou no Frieren - 1" "✕  Salir"
cli "$CASE" "frieren"
check_eq "inicio búsqueda directa: exit 0" "0" "$LAST_CODE"
check_not_contains "inicio búsqueda directa: no pregunta por último anime" "$LAST_OUT" "Último anime"
check_file_contains "inicio búsqueda directa: usa la consulta indicada" "$CASE/curl.log" "GET https://jkanime.net/buscar/frieren/"

CASE=$(make_case list_flag)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "[jkanime] Sousou no Frieren  ·  Ep. 2  ·  00:00:40  ·  2026-01-01" "✕  Salir"
cli "$CASE" -l
check_eq "opción -l: exit 0" "0" "$LAST_CODE"
check_file_contains "opción -l: muestra el historial" "$CASE/fzf.log" "[jkanime] Sousou no Frieren  ·  Ep. 2  ·  00:00:40  ·  2026-01-01"
check_file_contains "opción -l: busca el anime elegido" "$CASE/curl.log" "GET https://jkanime.net/buscar/Sousou%20no%20Frieren/"
check_file_contains "opción -l: retoma progreso" "$CASE/mpv.log" "--start=00:00:40"
check_file_contains "opción -l: retoma episodio 2" "$CASE/mpv.log" "Sousou no Frieren - Episodio 2"

CASE=$(make_case list_flag_empty)
cli "$CASE" --list
check_eq "opción --list vacía: exit 0" "0" "$LAST_CODE"
check_contains "opción --list vacía: avisa" "$LAST_OUT" "No hay animes empezados"
check_eq "opción --list vacía: no reproduce" "0" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_eq "opción --list vacía: no abre selector" "0" "$(wc -l < "$CASE/fzf.log" | tr -d ' ')"

CASE=$(make_case menu_cross_jkanime)
write_history "$CASE" '{"version":2,"last":"Frieren: Tras finalizar el viaje","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z","provider":"jkanime"},"Frieren: Tras finalizar el viaje":{"last_cap":10010,"progress":"00:00:38","updated":"2026-01-02T00:00:00Z","provider":"veranime"}}}'
printf 'PROVIDER=veranime\n' > "$CASE/home/ani-esp/config"
set_queue "$CASE" "[jkanime] Sousou no Frieren  ·  Ep. 2  ·  00:00:40  ·  2026-01-01" "✕  Salir"
cli "$CASE" -l
check_eq "menú cruza proveedor a jkanime: exit 0" "0" "$LAST_CODE"
check_file_contains "menú cruza proveedor a jkanime: lista veranime" "$CASE/fzf.log" "[veranime] Frieren: Tras finalizar el viaje  ·  T1 E10  ·  00:00:38  ·  2026-01-02"
check_file_contains "menú cruza proveedor a jkanime: lista jkanime" "$CASE/fzf.log" "[jkanime] Sousou no Frieren  ·  Ep. 2  ·  00:00:40  ·  2026-01-01"
check_file_contains "menú cruza proveedor a jkanime: cambia a jkanime" "$CASE/curl.log" "GET https://jkanime.net/buscar/Sousou%20no%20Frieren/"
check_file_not_contains "menú cruza proveedor a jkanime: no usa veranime" "$CASE/curl.log" "https://verani.me/"
check_file_contains "menú cruza proveedor a jkanime: retoma progreso" "$CASE/mpv.log" "--start=00:00:40"
check_file_contains "menú cruza proveedor a jkanime: retoma episodio 2" "$CASE/mpv.log" "Sousou no Frieren - Episodio 2"

CASE=$(make_case menu_cross_veranime)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:40","updated":"2026-01-01T00:00:00Z","provider":"jkanime"},"Frieren: Tras finalizar el viaje":{"last_cap":10010,"progress":"00:00:38","updated":"2026-01-02T00:00:00Z","provider":"veranime"}}}'
set_queue "$CASE" "[veranime] Frieren: Tras finalizar el viaje  ·  T1 E10  ·  00:00:38  ·  2026-01-02" "✕  Salir"
cli "$CASE" -l
check_eq "menú cruza proveedor a veranime: exit 0" "0" "$LAST_CODE"
check_file_contains "menú cruza proveedor a veranime: cambia a veranime" "$CASE/curl.log" "GET https://verani.me/?s=Frieren%3A%20Tras%20finalizar%20el%20viaje"
check_file_not_contains "menú cruza proveedor a veranime: no usa jkanime" "$CASE/curl.log" "https://jkanime.net/"
check_file_contains "menú cruza proveedor a veranime: retoma progreso" "$CASE/mpv.log" "--start=00:00:38"
check_file_contains "menú cruza proveedor a veranime: retoma T1 E10" "$CASE/mpv.log" "Frieren: Tras finalizar el viaje - T1 E10"

CASE=$(make_case bad_start_progress)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"invalido","updated":"2026-01-01T00:00:00Z","provider":"jkanime"}}}'
set_queue "$CASE" "✕  Salir"
cli "$CASE" -c "frieren"
check_eq "inicio inválido: exit 0" "0" "$LAST_CODE"
check_file_contains "inicio inválido: usa 00:00:00" "$CASE/mpv.log" "--start=00:00:00"
check_file_not_contains "inicio inválido: no pasa el valor roto" "$CASE/mpv.log" "--start=invalido"

# ── Fallback si mpv no guarda watch-later ────────────────────
CASE=$(make_case no_watch_later)
write_history "$CASE" '{"version":2,"last":"Sousou no Frieren","animes":{"Sousou no Frieren":{"last_cap":2,"progress":"00:00:30","updated":"2026-01-01T00:00:00Z"}}}'
set_queue "$CASE" "✕  Salir"
MPV_NO_SAVE=1
cli "$CASE" -c "frieren"
unset MPV_NO_SAVE
check_eq "sin watch-later: exit 0" "0" "$LAST_CODE"
check_file_contains "sin watch-later: usa la posición inicial" "$CASE/mpv.log" "--start=00:00:30"
check_eq "sin watch-later: conserva progreso previo" "00:00:30" "$(history_field "$CASE" '.animes["Sousou no Frieren"].progress')"

# ── Película ─────────────────────────────────────────────────
CASE=$(make_case movie)
set_queue "$CASE" "⏎  Menú"

cli "$CASE" "movie"
check_eq "película: exit 0" "0" "$LAST_CODE"
check_file_contains "película: usa URL /pelicula/" "$CASE/curl.log" "https://jkanime.net/movie-test/pelicula/"
check_file_contains "película: etiqueta Película" "$CASE/mpv.log" "Movie Test - Película"
check_eq "película: guarda capítulo 1" "1" "$(history_field "$CASE" '.animes["Movie Test"].last_cap')"

# ── Búsqueda con varios resultados ───────────────────────────
CASE=$(make_case search_picker)
set_queue "$CASE" "Movie Test" "✕  Salir"

cli "$CASE" "ambos"
check_eq "búsqueda múltiple: exit 0" "0" "$LAST_CODE"
check_file_contains "búsqueda múltiple: elige Movie Test" "$CASE/mpv.log" "Movie Test - Película"
check_eq "búsqueda múltiple: último anime" "Movie Test" "$(history_field "$CASE" '.last')"

# ── Sin fuente (Mediafire eliminado) ─────────────────────────
CASE=$(make_case nosource)
set_queue "$CASE" "1  ·  No Source - 1" "✕  Salir"

cli "$CASE" "nosource"
check_eq "sin fuente: exit 0" "0" "$LAST_CODE"
check_contains "sin fuente: mensaje de error" "$LAST_OUT" "No se pudo obtener un enlace de video"
check_file_not_contains "sin fuente: no intenta Mediafire" "$CASE/curl.log" "mediafire.example"
check_eq "sin fuente: no guarda historial" "null" "$(history_field "$CASE" '.animes["No Source"] // "null"')"

# ── Historial dañado ─────────────────────────────────────────
CASE=$(make_case corrupt)
mkdir -p "$CASE/home/ani-esp"
printf '%s\n' '{not-json' > "$CASE/home/ani-esp/history.json"

cli "$CASE" "inexistente"
check_eq "historial dañado: exit 0" "0" "$LAST_CODE"
check_contains "historial dañado: avisa" "$LAST_OUT" "dañado"
check_eq "historial dañado: respaldo .bak" "{not-json" "$(cat "$CASE/home/ani-esp/history.json.bak")"
check_eq "historial dañado: nuevo historial v2" "2" "$(history_field "$CASE" '.version')"
check_eq "historial dañado: animes vacío" "0" "$(history_field "$CASE" '.animes | length')"

# ── Historial plano antiguo -> v2 ────────────────────────────
CASE=$(make_case flat_migration)
write_history "$CASE" '{"Old Anime":{"last_cap":5,"progress":"00:00:10"}}'

cli "$CASE" "inexistente"
check_eq "migración plana: versión 2" "2" "$(history_field "$CASE" '.version')"
check_eq "migración plana: conserva capítulo" "5" "$(history_field "$CASE" '.animes["Old Anime"].last_cap')"
check_eq "migración plana: conserva progreso" "00:00:10" "$(history_field "$CASE" '.animes["Old Anime"].progress')"
check_eq "migración plana: last vacío" "" "$(history_field "$CASE" '.last')"

# ── Historial SQLite antiguo ─────────────────────────────────
if command -v python3 > /dev/null 2>&1; then
    CASE=$(make_case sqlite_migration)
    mkdir -p "$CASE/home/ani-esp"
    python3 - "$CASE/home/ani-esp/history.db" <<'PY'
import sqlite3, sys
conn = sqlite3.connect(sys.argv[1])
conn.execute("CREATE TABLE animes (anime TEXT, last_cap INTEGER, progress TEXT)")
conn.execute("INSERT INTO animes VALUES ('Old Anime', 7, '00:00:20')")
conn.commit()
conn.close()
PY
    printf 'y\n' > "$CASE/stdin"
    CLI_STDIN="$CASE/stdin"
    cli "$CASE" "inexistente"
    unset CLI_STDIN
    check_contains "migración SQLite: avisa importación" "$LAST_OUT" "importado correctamente"
    check_true "migración SQLite: borra history.db" test ! -e "$CASE/home/ani-esp/history.db"
    check_eq "migración SQLite: versión 2" "2" "$(history_field "$CASE" '.version')"
    check_eq "migración SQLite: conserva capítulo" "7" "$(history_field "$CASE" '.animes["Old Anime"].last_cap')"
    check_eq "migración SQLite: conserva progreso" "00:00:20" "$(history_field "$CASE" '.animes["Old Anime"].progress')"
    check_eq "migración SQLite: fija last" "Old Anime" "$(history_field "$CASE" '.last')"
else
    printf 'skip - migración SQLite (sin python3)\n'
fi

# ── -h / -v / opción inválida ────────────────────────────────
CASE=$(make_case cli_meta)
cli "$CASE" -h
check_eq "-h: exit 0" "0" "$LAST_CODE"
check_contains "-h: muestra uso" "$LAST_OUT" "Uso: ani-esp"
check_contains "-h: muestra opción de proveedor" "$LAST_OUT" "--provider"
check_contains "-h: muestra opción de animes empezados" "$LAST_OUT" "--list"
check_contains "-h: muestra variable de compatibilidad" "$LAST_OUT" "ANI_ESP_COMPAT"
check_true "-h: no crea historial" test ! -e "$CASE/home/ani-esp"

cli "$CASE" -v
VERSION=$(sed -n 's/^VERSION="\(.*\)"$/\1/p' "$SCRIPT")
check_eq "-v: exit 0" "0" "$LAST_CODE"
check_contains "-v: muestra nombre" "$LAST_OUT" "ani-esp"
check_contains "-v: muestra versión" "$LAST_OUT" "$VERSION"
check_true "-v: no crea historial" test ! -e "$CASE/home/ani-esp"

cli "$CASE" --desconocida
check_eq "opción inválida: exit 1" "1" "$LAST_CODE"
check_contains "opción inválida: error" "$LAST_OUT" "Opción no reconocida"
check_true "opción inválida: no crea historial" test ! -e "$CASE/home/ani-esp"

CASE=$(make_case set_provider)
cli "$CASE" --set-provider veranime
check_eq "set-provider: exit 0" "0" "$LAST_CODE"
check_contains "set-provider: confirma proveedor" "$LAST_OUT" "veranime"
check_eq "set-provider: escribe config" "PROVIDER=veranime" "$(cat "$CASE/home/ani-esp/config")"
check_true "set-provider: no crea historial" test ! -e "$CASE/home/ani-esp/history.json"

CASE=$(make_case invalid_provider)
cli "$CASE" -p inventado
check_eq "-p inválido: exit 1" "1" "$LAST_CODE"
check_contains "-p inválido: avisa" "$LAST_OUT" "Proveedor no válido"
check_true "-p inválido: no crea historial" test ! -e "$CASE/home/ani-esp"
cli "$CASE" --provider=inventado
check_eq "--provider inválido: exit 1" "1" "$LAST_CODE"
check_contains "--provider inválido: avisa" "$LAST_OUT" "Proveedor no válido"
cli "$CASE" -p
check_eq "-p sin valor: exit 1" "1" "$LAST_CODE"
check_contains "-p sin valor: avisa" "$LAST_OUT" "Falta el nombre del proveedor"
cli "$CASE" --set-provider inventado
check_eq "set-provider inválido: exit 1" "1" "$LAST_CODE"
check_contains "set-provider inválido: avisa" "$LAST_OUT" "Proveedor no válido"
check_true "set-provider inválido: no crea config" test ! -e "$CASE/home/ani-esp/config"
cli "$CASE" --set-provider
check_eq "set-provider sin valor: exit 1" "1" "$LAST_CODE"
check_contains "set-provider sin valor: avisa" "$LAST_OUT" "Falta el nombre del proveedor"

CASE=$(make_case veranime_flow)
cli "$CASE" --set-provider veranime
set_queue "$CASE" \
    "T1 E10  ·  Una maga poderosa" \
    "▶  Siguiente" \
    "◀  Anterior" \
    "✕  Salir"
cli "$CASE" "frieren"
check_eq "veranime: exit 0" "0" "$LAST_CODE"
check_contains "veranime: muestra proveedor" "$LAST_OUT" "verani.me"
check_contains "veranime: muestra fuente zilla" "$LAST_OUT" "zilla HLS"
check_file_contains "veranime: busca en verani.me" "$CASE/curl.log" "GET https://verani.me/?s=frieren"
check_true "veranime: carga ficha" grep -qFx -- "GET https://verani.me/sousou-no-frieren/" "$CASE/curl.log"
check_file_contains "veranime: resuelve episodio T1 E10" "$CASE/curl.log" "https://verani.me/sousou-no-frieren/capitulo-10-una-maga-poderosa/"
check_file_contains "veranime: resuelve siguiente T1 E11" "$CASE/curl.log" "https://verani.me/sousou-no-frieren/capitulo-11-magia/"
check_eq "veranime: tres reproducciones" "3" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "veranime: usa zilla directo" "$CASE/mpv.log" "https://player.zilla-networks.com/m3u8/abc123"
check_file_contains "veranime: etiqueta T1 E10" "$CASE/mpv.log" "Frieren: Tras finalizar el viaje - T1 E10"
check_file_contains "veranime: etiqueta T1 E11" "$CASE/mpv.log" "Frieren: Tras finalizar el viaje - T1 E11"
check_file_contains "veranime: headers para zilla" "$CASE/mpv.log" "--http-header-fields=Sec-Fetch-Site: same-origin --http-header-fields-append=Referer: https://player.zilla-networks.com/m3u8/abc123 --http-header-fields-append=Accept-Language: es-ES"
check_file_not_contains "veranime: sin comas que rompan headers" "$CASE/mpv.log" "Accept-Language: es-ES,es;q=0.9"
check_file_contains "veranime: user-agent en mpv" "$CASE/mpv.log" "--user-agent=Mozilla/5.0"
check_file_not_contains "veranime: no consulta servidores descartados" "$CASE/curl.log" "bysekoze.com"
check_eq "veranime: último capítulo compuesto" "10010" "$(history_field "$CASE" '.animes["Frieren: Tras finalizar el viaje"].last_cap')"
check_eq "veranime: progreso guardado" "00:01:05" "$(history_field "$CASE" '.animes["Frieren: Tras finalizar el viaje"].progress')"
check_eq "veranime: proveedor guardado" "veranime" "$(history_field "$CASE" '.animes["Frieren: Tras finalizar el viaje"].provider')"

CASE=$(make_case veranime_movie)
set_queue "$CASE" "⏎  Menú"
cli "$CASE" -p veranime "coraline"
check_eq "veranime película: exit 0" "0" "$LAST_CODE"
check_true "veranime -p: no escribe config" test ! -e "$CASE/home/ani-esp/config"
check_file_contains "veranime película: busca en verani.me" "$CASE/curl.log" "GET https://verani.me/?s=coraline"
check_file_contains "veranime película: carga ficha" "$CASE/curl.log" "https://verani.me/pelicula/los-mundos-de-coraline/"
check_file_contains "veranime película: resuelve mp4upload" "$CASE/curl.log" "GET https://www.mp4upload.com/embed-movie.html"
check_file_not_contains "veranime película: prioriza mp4upload" "$CASE/curl.log" "bysekoze.com"
check_eq "veranime película: una reproducción" "1" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "veranime película: extrae mp4 directo" "$CASE/mpv.log" "https://a3.mp4upload.com:183/d/abc/video.mp4"
check_file_contains "veranime película: etiqueta" "$CASE/mpv.log" "Los mundos de Coraline - Película"
check_file_contains "veranime película: referer mp4upload" "$CASE/mpv.log" "Referer: https://www.mp4upload.com/embed-movie.html"
check_file_contains "veranime película: usuario en mpv" "$CASE/mpv.log" "--user-agent=Mozilla/5.0"
check_eq "veranime película: guarda capítulo 1" "1" "$(history_field "$CASE" '.animes["Los mundos de Coraline"].last_cap')"

CASE=$(make_case provider_override)
mkdir -p "$CASE/home/ani-esp"
printf 'PROVIDER=veranime\n' > "$CASE/home/ani-esp/config"
set_queue "$CASE" "1  ·  No Source - 1" "✕  Salir"
cli "$CASE" -p jkanime "nosource"
check_eq "-p sobre config: exit 0" "0" "$LAST_CODE"
check_file_contains "-p sobre config: usa jkanime" "$CASE/curl.log" "GET https://jkanime.net/buscar/nosource/"
check_file_not_contains "-p sobre config: no usa verani.me" "$CASE/curl.log" "https://verani.me/"
check_eq "-p sobre config: conserva config" "PROVIDER=veranime" "$(cat "$CASE/home/ani-esp/config")"

CASE=$(make_case invalid_saved_provider)
mkdir -p "$CASE/home/ani-esp"
printf 'PROVIDER=inventado\n' > "$CASE/home/ani-esp/config"
set_queue "$CASE" "1  ·  No Source - 1" "✕  Salir"
cli "$CASE" "nosource"
check_eq "config inválida: exit 0" "0" "$LAST_CODE"
check_contains "config inválida: avisa" "$LAST_OUT" "no es válido"
check_file_contains "config inválida: usa jkanime" "$CASE/curl.log" "GET https://jkanime.net/buscar/nosource/"
check_file_not_contains "config inválida: no usa verani.me" "$CASE/curl.log" "https://verani.me/"

CASE=$(make_case mpv_fallback_jkanime)
set_queue "$CASE" "⏎  Menú"
MPV_FAIL_FIRST=1
cli "$CASE" "movie"
unset MPV_FAIL_FIRST
FIRST=$(sed -n '1p' "$CASE/mpv.log")
SECOND=$(sed -n '2p' "$CASE/mpv.log")
check_eq "mpv fallback jkanime: exit 0" "0" "$LAST_CODE"
check_eq "mpv fallback jkanime: dos intentos" "2" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_not_contains "mpv fallback jkanime: primer intento normal" "$FIRST" "--vo=x11"
check_contains "mpv fallback jkanime: audio estable en WSL" "$FIRST" "--audio-buffer=2"
check_contains "mpv fallback jkanime: pulse latency hacks" "$FIRST" "--pulse-latency-hacks=yes"
check_contains "mpv fallback jkanime: segundo con x11 sin hwdec" "$SECOND" "--vo=x11 --hwdec=no"
check_contains "mpv fallback jkanime: segundo con software" "$SECOND" "[LIBGL_ALWAYS_SOFTWARE=1]"
check_contains "mpv fallback jkanime: conserva watch-later" "$SECOND" "--watch-later-directory="
check_contains "mpv fallback jkanime: conserva URL" "$SECOND" "https://cdn.example/um.mp4"
check_contains "mpv fallback jkanime: avisa compatibilidad" "$LAST_OUT" "modo de compatibilidad"
check_eq "mpv fallback jkanime: guarda progreso" "00:01:05" "$(history_field "$CASE" '.animes["Movie Test"].progress')"

CASE=$(make_case mpv_fallback_veranime)
set_queue "$CASE" "⏎  Menú"
MPV_FAIL_FIRST=1
cli "$CASE" -p veranime "coraline"
unset MPV_FAIL_FIRST
FIRST=$(sed -n '1p' "$CASE/mpv.log")
SECOND=$(sed -n '2p' "$CASE/mpv.log")
check_eq "mpv fallback veranime: exit 0" "0" "$LAST_CODE"
check_eq "mpv fallback veranime: dos intentos" "2" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_contains "mpv fallback veranime: headers primer intento" "$FIRST" "Referer: https://www.mp4upload.com/embed-movie.html"
check_contains "mpv fallback veranime: user-agent primer intento" "$FIRST" "--user-agent=Mozilla/5.0"
check_contains "mpv fallback veranime: headers reintento" "$SECOND" "Referer: https://www.mp4upload.com/embed-movie.html"
check_contains "mpv fallback veranime: user-agent reintento" "$SECOND" "--user-agent=Mozilla/5.0"
check_contains "mpv fallback veranime: segundo con x11 sin hwdec" "$SECOND" "--vo=x11 --hwdec=no"
check_contains "mpv fallback veranime: segundo con software" "$SECOND" "[LIBGL_ALWAYS_SOFTWARE=1]"
check_contains "mpv fallback veranime: avisa compatibilidad" "$LAST_OUT" "modo de compatibilidad"

CASE=$(make_case mpv_compat_forced)
set_queue "$CASE" "⏎  Menú"
ANI_ESP_COMPAT=1
cli "$CASE" -p veranime "coraline"
unset ANI_ESP_COMPAT
check_eq "mpv compat forzado: exit 0" "0" "$LAST_CODE"
check_eq "mpv compat forzado: un intento" "1" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_file_contains "mpv compat forzado: x11 sin hwdec" "$CASE/mpv.log" "--vo=x11 --hwdec=no"
check_file_contains "mpv compat forzado: software" "$CASE/mpv.log" "[LIBGL_ALWAYS_SOFTWARE=1]"
check_file_contains "mpv compat forzado: headers" "$CASE/mpv.log" "Referer: https://www.mp4upload.com/embed-movie.html"
check_file_contains "mpv compat forzado: user-agent" "$CASE/mpv.log" "--user-agent=Mozilla/5.0"
check_contains "mpv compat forzado: aviso" "$LAST_OUT" "modo de compatibilidad"
check_eq "mpv compat forzado: guarda progreso" "00:01:05" "$(history_field "$CASE" '.animes["Los mundos de Coraline"].progress')"

CASE=$(make_case mpv_fallback_fails)
set_queue "$CASE" "⏎  Menú"
MPV_FAIL_ALWAYS=1
MPV_ERROR_MESSAGE="Error de prueba de mpv"
cli "$CASE" -p veranime "coraline"
unset MPV_FAIL_ALWAYS MPV_ERROR_MESSAGE
FIRST=$(sed -n '1p' "$CASE/mpv.log")
SECOND=$(sed -n '2p' "$CASE/mpv.log")
check_eq "mpv fallback agotado: exit 0" "0" "$LAST_CODE"
check_eq "mpv fallback agotado: dos intentos" "2" "$(wc -l < "$CASE/mpv.log" | tr -d ' ')"
check_not_contains "mpv fallback agotado: primer intento normal" "$FIRST" "--vo=x11"
check_contains "mpv fallback agotado: reintento con x11" "$SECOND" "--vo=x11 --hwdec=no"
check_contains "mpv fallback agotado: reintento con software" "$SECOND" "[LIBGL_ALWAYS_SOFTWARE=1]"
check_contains "mpv fallback agotado: avisa reintento" "$LAST_OUT" "reintentando en modo de compatibilidad"
check_contains "mpv fallback agotado: avisa segundo fallo" "$LAST_OUT" "también falló en modo de compatibilidad"
check_contains "mpv fallback agotado: muestra salida de mpv" "$LAST_OUT" "Salida de mpv:"
check_contains "mpv fallback agotado: muestra error de mpv" "$LAST_OUT" "Error de prueba de mpv"
check_eq "mpv fallback agotado: no guarda progreso" "null" "$(history_field "$CASE" '.animes["Los mundos de Coraline"] // "null"')"

# ── Resumen ──────────────────────────────────────────────────
printf '\n%d ok, %d fallos\n' "$PASS" "$FAIL"
(( FAIL == 0 ))
