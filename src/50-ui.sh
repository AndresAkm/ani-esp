# ── Interfaz: selector y ayuda ──────────────────────────────
# picker <prompt> [cabecera] [alto]
picker() {
    local prompt="$1" header="${2:-}" height="${3:-20}"
    local args=(--prompt="$prompt" --height="$height" --border --info=inline \
        --margin=1,1,0,0 --reverse --color="$FZF_COLORS")
    [[ -n "$header" ]] && args+=(--header="$header")
    fzf "${args[@]}"
}

show_help() {
    cat <<EOF

    Uso: ani-esp [opciones] [búsqueda]

    Opciones:
      -h, --help                Mostrar ayuda
      -v, --version             Mostrar versión
      -c, --continue            Retomar el anime desde su último episodio guardado
      -l, --list                Ver y retomar los animes empezados del historial
      -p, --provider <nombre>   Usar jkanime o veranime en esta ejecución
          --set-provider <nombre>
                                Guardar el proveedor predeterminado

    Variables:
      ANI_ESP_COMPAT=1          Forzar mpv en modo compatibilidad (--vo=x11 --hwdec=no)

    Ejemplos:
      ani-esp
      ani-esp "sousou no frieren"
      ani-esp -c "sousou no frieren"
      ani-esp -c
      ani-esp -l
      ani-esp -p veranime "frieren"
      ani-esp --set-provider veranime

EOF
}

show_version() {
    echo -e "ani-esp ${PURPLE}v${VERSION}${NC}"
}
