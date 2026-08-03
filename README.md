# ani-esp

Fork de [ani-es](https://github.com/Zhuchii/ani-es) — cliente CLI para ver anime en español desde **jkanime.net** usando **mpv**.

## Diferencias con ani-es

| Característica | ani-es | ani-esp |
|---|---|---|
| Navegación sin Ctrl+C | ❌ | ✅ Esc / Salir en cada pantalla |
| Indicadores de carga | ❌ | ✅ Mensajes en cada operación de red |
| Panel de info pre-reproducción | ❌ | ✅ Proveedor, fuente, episodio |
| Menú post-reproducción | Básico | ✅ 6 opciones con bucle interactivo |
| Mensaje de actualización roto | ✅ (molesto) | ❌ Eliminado |
| Errores de jq | ✅ | ❌ Suprimidos |

## Descarga

### Opción 1 — Clonar el repositorio
```bash
git clone https://github.com/AndresAkm/ani-esp.git
cd ani-esp
```

### Opción 2 — Descarga directa (sin git)
```bash
curl -sSL https://raw.githubusercontent.com/AndresAkm/ani-esp/main/ani-esp -o ani-esp
```

### Opción 3 — Un solo comando (descarga + instala)
```bash
curl -sSL https://raw.githubusercontent.com/AndresAkm/ani-esp/main/ani-esp | sudo tee /usr/local/bin/ani-esp > /dev/null && sudo chmod +x /usr/local/bin/ani-esp
```

## Instalación

```bash
# Dependencias
sudo apt install wget fzf grep sed python3 mpv jq curl -y

# Instalar el script (si usaste opción 1 o 2)
sudo cp ani-esp /usr/local/bin/ani-esp
sudo chmod +x /usr/local/bin/ani-esp
```

## Uso

```bash
ani-esp                  # buscar anime (interactivo)
ani-esp "nombre anime"   # búsqueda directa
ani-esp -c               # continúa el último anime visto
ani-esp -h               # ayuda
ani-esp -v               # versión
```

## Flujo de uso

1. Ejecutas `ani-esp`
2. Escribes el nombre del anime → busca en jkanime.net
3. Seleccionas el anime de los resultados → eliges episodio
4. Panel de info (proveedor, fuente) → mpv reproduce
5. Al terminar, menú interactivo: siguiente, repetir, anterior, episodios, salir, menú

## Estructura

```
~/ani-esp/
├── history.json      # historial de reproducción
└── README.md
```

## Dependencias

- `mpv` (reproductor)
- `fzf` (menús interactivos)
- `jq` (historial JSON)
- `wget`, `curl`, `python3`, `grep`, `sed`

## Licencia

Misma que el proyecto original. Los animes se obtienen de **jkanime.net** — este proyecto solo automatiza la búsqueda y reproducción.
