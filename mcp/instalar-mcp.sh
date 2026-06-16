#!/usr/bin/env bash
#
# Registra el MCP de Jupyter en Claude Code (transport stdio vía uvx).
#
# El servidor jupyter-mcp-server se descarga y ejecuta on-demand con `uvx`,
# por lo que NO requiere instalación previa de un paquete: solo necesitas `uv`.
#
# Uso:
#   ./instalar-mcp.sh [JUPYTER_URL] [JUPYTER_TOKEN] [SCOPE]
#
# Por defecto:
#   JUPYTER_URL   = http://localhost:8888
#   JUPYTER_TOKEN = bootcamp-token   (debe coincidir con config/config.ini del Jupyter)
#   SCOPE         = user             (user | project | local)
#
set -euo pipefail

JUPYTER_URL="${1:-http://localhost:8888}"
JUPYTER_TOKEN="${2:-bootcamp-token}"
SCOPE="${3:-user}"
SERVER_NAME="jupyter"

# 1) Requisitos: uv/uvx y claude
if ! command -v uvx >/dev/null 2>&1; then
  echo "[ERR] 'uvx' no encontrado. Instala uv:  curl -LsSf https://astral.sh/uv/install.sh | sh" >&2
  exit 1
fi
if ! command -v claude >/dev/null 2>&1; then
  echo "[ERR] 'claude' (Claude Code) no encontrado en el PATH." >&2
  exit 1
fi

echo "[INFO] Registrando MCP '${SERVER_NAME}' (scope=${SCOPE})"
echo "[INFO]   URL:   ${JUPYTER_URL}"
echo "[INFO]   Token: ${JUPYTER_TOKEN}"

# 2) Evitar duplicados: elimina un registro previo con el mismo nombre (si existe)
claude mcp remove "${SERVER_NAME}" --scope "${SCOPE}" >/dev/null 2>&1 || true

# 3) Alta del servidor. Todo lo posterior a '--' es el comando de arranque del MCP.
claude mcp add "${SERVER_NAME}" --scope "${SCOPE}" -- \
  uvx jupyter-mcp-server@latest \
  --jupyter-url "${JUPYTER_URL}" \
  --jupyter-token "${JUPYTER_TOKEN}"

echo "[ OK ] MCP registrado. Verifícalo con:  claude mcp list"
echo "[ OK ] Dentro de Claude Code:           /mcp"
