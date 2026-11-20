#!/usr/bin/env bash
# ==============================================================================
# F.A.M.A. - Script de Arranque Rápido para Linux y macOS
# ==============================================================================
set -euo pipefail

for argument in "$@"; do
    if [[ $argument == --help || $argument == -h ]]; then
        printf '%s\n' 'Uso: ./iniciar_fama.sh [--dev] [--build|--no-build] [--wait-timeout SEGUNDOS] [servicios...]
  --dev          Importación sin sesión solo para desarrollo local de confianza.
                  Solo publica http://127.0.0.1:3000; requiere Compose >= 2.24.4.
                  Comprueba el esquema; no aplica migraciones ni inicia el worker.
  --build        Reconstruir imágenes explícitamente.
  --help, -h     Mostrar esta ayuda sin acceder a Docker.
Ejemplo local: ./iniciar_fama.sh --dev --build
Sin --dev: despliegue normal con autenticación obligatoria.'
        exit 0
    fi
done

# Colores para la terminal
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # Sin color

echo -e "${GREEN}F.A.M.A. - Framework de Monitoreo y Diagnóstico Acústico${NC}"

# La identidad pertenece al usuario invocante, nunca a overrides heredados.
fail() { echo -e "${RED}[ERROR] $*${NC}" >&2; exit 1; }
HOST_UID=$(id -u) || fail 'No se pudo obtener HOST_UID.'
HOST_GID=$(id -g) || fail 'No se pudo obtener HOST_GID.'
[[ $HOST_UID =~ ^[1-9][0-9]*$ ]] || fail 'HOST_UID debe ser numerico y distinto de root (0).'
[[ $HOST_GID =~ ^(0|[1-9][0-9]*)$ ]] || fail 'HOST_GID debe ser numerico no negativo.'
export HOST_UID HOST_GID

# 1. Verificar si Docker está instalado
if ! command -v docker >/dev/null 2>&1; then
    echo -e "${RED}[ERROR] Docker no está instalado en este sistema.${NC}"
    echo "Instale Docker Desktop o Docker Engine desde: https://docs.docker.com/get-docker/"
    exit 1
fi

# 2. Verificar acceso al motor de Docker
if ! docker info >/dev/null 2>&1; then
    echo -e "${RED}[ERROR] No se pudo acceder al motor de Docker.${NC}"
    echo "Revise que el servicio esté disponible, los permisos, el contexto y la conexión de Docker."
    exit 1
fi

# 3. Detectar comando de Docker Compose (docker compose v2 o docker-compose v1)
COMPOSE_CMD=()
if docker compose version >/dev/null 2>&1; then
    COMPOSE_CMD=(docker compose)
elif command -v docker-compose >/dev/null 2>&1 && docker-compose version >/dev/null 2>&1; then
    COMPOSE_CMD=(docker-compose)
else
    echo -e "${RED}[ERROR] No se encontró docker compose ni docker-compose.${NC}"
    exit 1
fi

# 4. Asegurar existencia de directorios mapeados
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

WAIT_TIMEOUT=180
DEV_MODE=false
UP_ARGS=()
SERVICES=()
while (($#)); do
    case "$1" in
        --dev) DEV_MODE=true ;;
        --wait-timeout|--wait-timeout=*)
            if [[ $1 == *=* ]]; then WAIT_TIMEOUT=${1#*=}; else
                (($# >= 2)) || fail 'Falta el valor de --wait-timeout.'
                shift; WAIT_TIMEOUT=$1
            fi
            ;;
        --build|--no-build|-d|--detach|--no-deps|--force-recreate|--no-recreate|--remove-orphans|--renew-anon-volumes|-V|--quiet-pull|--quiet-build)
            UP_ARGS+=("$1") ;;
        --scale|--pull|--timeout|-t)
            (($# >= 2)) || fail "Falta el valor de $1."
            UP_ARGS+=("$1" "$2"); shift ;;
        --scale=*|--pull=*|--timeout=*) UP_ARGS+=("$1") ;;
        --) shift; SERVICES+=("$@"); UP_ARGS+=(-- "$@"); break ;;
        -*) fail "Opción incompatible o no soportada por la espera: $1. Use docker compose directamente para otros modos." ;;
        *) SERVICES+=("$1"); UP_ARGS+=("$1") ;;
    esac
    shift
done
[[ $WAIT_TIMEOUT =~ ^[1-9][0-9]{0,4}$ ]] && ((WAIT_TIMEOUT <= 86400)) || fail '--wait-timeout debe ser un entero entre 1 y 86400 segundos.'
[[ " ${UP_ARGS[*]} " != *' --build '* || " ${UP_ARGS[*]} " != *' --no-build '* ]] || fail '--build y --no-build son incompatibles.'
# Pin normal selection too: ambient COMPOSE_FILE must not enable the dev overlay.
export COMPOSE_FILE="$SCRIPT_DIR/docker-compose.yml"
if $DEV_MODE; then
    export FAMA_DEV_IMPORT_ROOT="$SCRIPT_DIR/backend/data-dev/dataset-imports"
    COMPOSE_CMD+=(-f docker-compose.yml -f docker-compose.dev.yml)
    # Parse before any up: old Compose must fail rather than leave public ports.
    "${COMPOSE_CMD[@]}" config --quiet || fail 'El modo --dev requiere Compose >= 2.24.4 y una configuración válida.'
    mkdir -p backend/checkpoints backend/data-dev
    (umask 077; mkdir -p "$FAMA_DEV_IMPORT_ROOT" backend/data-dev/dataset-import-attempts)
    echo -e "${YELLOW}Importación sin sesión habilitada: solo desarrollo local de confianza (propietario -1).${NC}"
else
    mkdir -p backend/checkpoints backend/data
fi
before_all=$("${COMPOSE_CMD[@]}" ps -a -q) || fail 'No se pudo consultar Compose antes del arranque.'
before_running=$("${COMPOSE_CMD[@]}" ps -q --filter status=running) || fail 'No se pudo consultar Compose antes del arranque.'

echo -e "\n${YELLOW}[1/3] Iniciando contenedores en segundo plano (reutilizando imágenes)...${NC}"
if ! "${COMPOSE_CMD[@]}" up -d "${UP_ARGS[@]}"; then
    fail 'Falló Docker Compose up; revise el diagnóstico anterior. No se confirmó disponibilidad.'
fi

echo -e "\n${YELLOW}[2/3] Esperando el arranque de los contenedores...${NC}"
contains_id() {
    local candidate
    for candidate in $1; do [[ $candidate != "$2" ]] || return 0; done
    return 1
}
all_ids=$("${COMPOSE_CMD[@]}" ps -a -q) || fail 'No se pudo consultar los contenedores.'
running_ids=$("${COMPOSE_CMD[@]}" ps -q --filter status=running) || fail 'No se pudo consultar los contenedores activos.'
ids=$("${COMPOSE_CMD[@]}" ps -a -q "${SERVICES[@]}") || fail 'No se pudo consultar los servicios solicitados.'
[[ -n $ids ]] || fail 'No se encontraron contenedores para los servicios solicitados.'
for service in "${SERVICES[@]}"; do
    service_ids=$("${COMPOSE_CMD[@]}" ps -a -q "$service") || fail "No se pudo consultar $service."
    [[ -n $service_ids ]] || fail "No se encontraron contenedores para $service."
done
# New containers and stopped containers now running include started dependencies.
# Existing unrelated containers (running or stopped) are not part of this scope.
for id in $all_ids; do
    if ! contains_id "$before_all" "$id" || { contains_id "$running_ids" "$id" && ! contains_id "$before_running" "$id"; }; then
        contains_id "$ids" "$id" || ids+=$'\n'"$id"
    fi
done
deadline=$((SECONDS + WAIT_TIMEOUT))
while :; do
    ready=true
    pending=''
    for id in $ids; do
        state=$(docker inspect --format '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$id") || fail "No se pudo inspeccionar $id."
        case "$state" in
            'running healthy'|'running none') ;;
            *' unhealthy'|exited*|dead*|removing*) fail "Contenedor $id no disponible: $state. Revise los logs de Compose." ;;
            *) ready=false; pending+=" $id ($state)" ;;
        esac
    done
    $ready && break
    ((SECONDS < deadline)) || fail "Tiempo de espera agotado (${WAIT_TIMEOUT}s):$pending. Revise los logs de Compose."
    sleep 1
done
"${COMPOSE_CMD[@]}" ps "${SERVICES[@]}" || fail 'No se pudo mostrar el estado final.'

# Compose knows the actual host bindings, including ports assigned at startup.
published_url() {
    local binding host port
    binding=$("${COMPOSE_CMD[@]}" port "$1" "$2" 2>/dev/null) || return 0
    binding=${binding%%$'\n'*}
    binding=${binding%$'\r'}
    port=${binding##*:}
    host=${binding%:*}
    [[ $port =~ ^[1-9][0-9]*$ && -n $host ]] || return 0
    case "$host" in
        '0.0.0.0'|'[::]'|'::') host=localhost ;;
        \[*\]) ;;
        *:*) host="[$host]" ;;
    esac
    printf 'http://%s:%s' "$host" "$port"
}
web_url=$(published_url frontend 3000)

echo -e "\n${YELLOW}[3/3] Comprobando el estado de la aplicación...${NC}"
if $DEV_MODE; then
    # Existing service startup remains unchanged; readiness is not a migration.
    dev_backend=$("${COMPOSE_CMD[@]}" ps -q --filter status=running backend) || fail 'No se pudo consultar backend.'
    if [[ -n $dev_backend ]]; then
        "${COMPOSE_CMD[@]}" exec -T backend python -B -m scripts.check_dev_import_database \
            || fail 'El esquema de importación no está preparado. Conserve los datos y autorice las migraciones pendientes por separado; no se inició el worker.'
    fi
else
    backend_ids=$("${COMPOSE_CMD[@]}" ps -a -q backend) || fail 'No se pudo consultar backend.'
    checked_backend=false
    pending_backend=false
    for backend_id in $backend_ids; do
        contains_id "$ids" "$backend_id" || continue
        checked_backend=true
        status=$(docker exec "$backend_id" curl --silent --show-error --max-time 45 \
            --output /dev/null --write-out '%{http_code}' http://127.0.0.1:8000/ready) \
            || fail "No se pudo comprobar /ready en $backend_id. Revise los logs de backend."
        case "$status" in
            200) ;;
            503) pending_backend=true ;;
            *) fail "/ready devolvió HTTP $status en $backend_id. Revise los logs de backend." ;;
        esac
    done
    if $pending_backend; then
        echo -e "${YELLOW}F.A.M.A. aún no está listo (HTTP 503).${NC}"
        if [[ -n $web_url ]]; then
            echo "Si estás configurando un perfil con asistente, abre $web_url/installation."
        else
            echo 'Para abrir el asistente, comprueba el acceso al frontend. El frontend no tiene un puerto publicado.'
        fi
        echo 'Consulta /ready y los logs de backend para identificar la comprobación pendiente.'
    elif $checked_backend; then
        echo -e "${GREEN}F.A.M.A. listo para operar.${NC}"
    fi
fi

echo -e "\n${GREEN}Contenedores iniciados.${NC}"
if [[ -n $web_url ]]; then
    echo -e "  • Aplicación Web (Frontend):      ${BLUE}${web_url}${NC}"
fi
if $DEV_MODE; then
    echo "  • Backend y PostgreSQL: solo red interna de desarrollo."
else
    api_url=$(published_url backend 8000)
    if [[ -n $api_url ]]; then
        echo -e "  • Documentación API (FastAPI):    ${BLUE}${api_url}/docs${NC}"
    fi
    echo "  • Base de Datos (PostgreSQL):     red interna de Compose (db:5432)"
fi
echo -e "\n${YELLOW}Comandos:${NC}"
if $DEV_MODE; then
    echo '  • Antes de usar Compose directo desde esta raíz: export FAMA_DEV_IMPORT_ROOT="$(pwd -P)/backend/data-dev/dataset-imports"'
fi
echo "  • Ver logs en tiempo real:        ${COMPOSE_CMD[*]} logs -f"
echo "  • Detener el sistema:             ${COMPOSE_CMD[*]} down"
if $DEV_MODE; then
    echo "  • Reiniciar en desarrollo:        ./iniciar_fama.sh --dev"
    echo "  • Worker en otra terminal:        .venv/bin/python -B backend/scripts/dev_imports.py worker"
    echo "  • Comprobar importaciones:        .venv/bin/python -B backend/scripts/dev_imports.py check"
    echo "  • Volver al modo normal:          ./iniciar_fama.sh --force-recreate"
else
    echo "  • Reiniciar el sistema:           ./iniciar_fama.sh"
fi
echo ""
