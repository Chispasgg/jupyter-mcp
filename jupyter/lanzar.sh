#!/usr/bin/env bash
set -euo pipefail

# ── Colores ────────────────────────────────────────────────────────────────────
RESET='\033[0m'
BOLD='\033[1m'
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
DIM='\033[2m'

log_info()    { echo -e "${CYAN}${BOLD}[INFO]${RESET}  $*"; }
log_ok()      { echo -e "${GREEN}${BOLD}[ OK ]${RESET}  $*"; }
log_warn()    { echo -e "${YELLOW}${BOLD}[WARN]${RESET}  $*"; }
log_error()   { echo -e "${RED}${BOLD}[ERR ]${RESET}  $*" >&2; }
log_step()    { echo -e "\n${BOLD}${CYAN}▶ $*${RESET}"; }
log_dim()     { echo -e "${DIM}$*${RESET}"; }

# ── Directorio raíz ───────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log_step "Iniciando jupyterctl"
log_dim "  Directorio: ${SCRIPT_DIR}"
log_dim "  Script:     scripts/jupyterctl.py"
log_dim "  Argumentos: $*"
echo ""

# ── Verificaciones previas ────────────────────────────────────────────────────
log_info "Verificando entorno..."

if ! command -v python3 &>/dev/null; then
    log_error "python3 no encontrado en PATH"
    exit 1
fi

PYTHON_VERSION="$(python3 --version 2>&1)"
log_ok "Python detectado: ${PYTHON_VERSION}"

CTRL_SCRIPT="${SCRIPT_DIR}/scripts/jupyterctl.py"
if [[ ! -f "${CTRL_SCRIPT}" ]]; then
    log_error "No se encontró el script: ${CTRL_SCRIPT}"
    exit 1
fi
log_ok "Script encontrado: scripts/jupyterctl.py"

CONFIG_FILE="${SCRIPT_DIR}/config/config.ini"
if [[ ! -f "${CONFIG_FILE}" ]]; then
    log_warn "Archivo de configuración no encontrado: config/config.ini"
else
    log_ok "Configuración encontrada: config/config.ini"
fi

# ── Ejecución ─────────────────────────────────────────────────────────────────
log_step "Ejecutando jupyterctl.py $*"
echo ""

python3 "${CTRL_SCRIPT}" "$@"
EXIT_CODE=$?

echo ""
if [[ ${EXIT_CODE} -eq 0 ]]; then
    log_ok "jupyterctl finalizado correctamente (exit ${EXIT_CODE})"
else
    log_error "jupyterctl terminó con error (exit ${EXIT_CODE})"
fi

exit ${EXIT_CODE}
