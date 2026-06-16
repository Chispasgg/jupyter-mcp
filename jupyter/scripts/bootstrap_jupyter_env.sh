#!/usr/bin/env bash
set -euo pipefail

VENV_DIR="${JUPYTER_PERSISTENT_VENV:?missing venv path}"
REQUIREMENTS_FILE="${JUPYTER_REQUIREMENTS_FILE:?missing requirements path}"
AUTO_SYNC="${JUPYTER_REQUIREMENTS_AUTO_SYNC:-true}"
SERVER_REQUIREMENTS_FILE="${JUPYTER_SERVER_REQUIREMENTS_FILE:?missing server requirements path}"
SERVER_PREFIX="${JUPYTER_SERVER_PREFIX:?missing server prefix}"
JUPYTERLAB_SETTINGS_DIR="${JUPYTERLAB_SETTINGS_DIR:?missing JupyterLab settings dir}"
JUPYTERLAB_DISPLAY_LANGUAGE="${JUPYTERLAB_DISPLAY_LANGUAGE:-es-ES}"
KERNEL_NAME="${JUPYTER_KERNEL_NAME:?missing kernel name}"
KERNEL_DISPLAY_NAME="${JUPYTER_KERNEL_DISPLAY_NAME:?missing kernel display name}"
REQ_STAMP_FILE="${VENV_DIR}/.requirements.sha256"
SERVER_REQ_STAMP_FILE="${SERVER_PREFIX}/.requirements.sha256"
LSP_AUTO_INSTALL="${JUPYTER_LSP_ENABLE_AUTO_INSTALL:-true}"
LSP_NODE_PREFIX="${JUPYTER_LSP_NODE_PREFIX:?missing node prefix}"
LSP_R_LIBS_USER="${JUPYTER_LSP_R_LIBS_USER:?missing R libs path}"
LSP_JULIA_DEPOT_PATH="${JUPYTER_LSP_JULIA_DEPOT_PATH:?missing julia depot path}"
LSP_BIN_DIR="${JUPYTER_LSP_BIN_DIR:?missing binary dir}"
LSP_NPM_FILE="${JUPYTER_LSP_NPM_FILE:?missing npm list path}"
LSP_PYTHON_FILE="${JUPYTER_LSP_PYTHON_FILE:?missing python list path}"
LSP_R_FILE="${JUPYTER_LSP_R_FILE:?missing R list path}"
LSP_JULIA_FILE="${JUPYTER_LSP_JULIA_FILE:?missing Julia list path}"
LSP_BINARIES_FILE="${JUPYTER_LSP_BINARIES_FILE:?missing binary config path}"

mkdir -p "${VENV_DIR}" "${SERVER_PREFIX}" "${JUPYTERLAB_SETTINGS_DIR}" "${LSP_NODE_PREFIX}" "${LSP_R_LIBS_USER}" "${LSP_JULIA_DEPOT_PATH}" "${LSP_BIN_DIR}"
export PATH="${LSP_BIN_DIR}:${LSP_NODE_PREFIX}/bin:${PATH}"
export npm_config_prefix="${LSP_NODE_PREFIX}"
export R_LIBS_USER="${LSP_R_LIBS_USER}"
export JULIA_DEPOT_PATH="${LSP_JULIA_DEPOT_PATH}"
export PYTHONPATH="${SERVER_PREFIX}/lib/python3.11/site-packages:${PYTHONPATH:-}"
export JUPYTER_PATH="${SERVER_PREFIX}/share/jupyter:${VENV_DIR}/share/jupyter:${JUPYTER_PATH:-}"

mkdir -p "${JUPYTERLAB_SETTINGS_DIR}/@jupyterlab/translation-extension"
cat > "${JUPYTERLAB_SETTINGS_DIR}/@jupyterlab/translation-extension/plugin.jupyterlab-settings" <<EOF
{
  "locale": "${JUPYTERLAB_DISPLAY_LANGUAGE}"
}
EOF

if [[ ! -x "${VENV_DIR}/bin/python" ]]; then
  python -m venv "${VENV_DIR}"
fi

source "${VENV_DIR}/bin/activate"

python -m pip install --quiet --upgrade pip setuptools wheel ipykernel

if [[ "${AUTO_SYNC}" == "true" && -f "${REQUIREMENTS_FILE}" ]]; then
  current_hash="$(sha256sum "${REQUIREMENTS_FILE}" | awk '{print $1}')"
  previous_hash=""
  if [[ -f "${REQ_STAMP_FILE}" ]]; then
    previous_hash="$(cat "${REQ_STAMP_FILE}")"
  fi

  if [[ "${current_hash}" != "${previous_hash}" ]]; then
    python -m pip install -r "${REQUIREMENTS_FILE}"
    printf '%s\n' "${current_hash}" > "${REQ_STAMP_FILE}"
  fi
fi

if [[ "${AUTO_SYNC}" == "true" && -f "${SERVER_REQUIREMENTS_FILE}" ]]; then
  current_hash="$(sha256sum "${SERVER_REQUIREMENTS_FILE}" | awk '{print $1}')"
  previous_hash=""
  if [[ -f "${SERVER_REQ_STAMP_FILE}" ]]; then
    previous_hash="$(cat "${SERVER_REQ_STAMP_FILE}")"
  fi

  if [[ "${current_hash}" != "${previous_hash}" ]]; then
    python -m pip install --prefix "${SERVER_PREFIX}" -r "${SERVER_REQUIREMENTS_FILE}"
    printf '%s\n' "${current_hash}" > "${SERVER_REQ_STAMP_FILE}"
  fi
fi

read_package_file() {
  local file_path="$1"
  if [[ ! -f "${file_path}" ]]; then
    return
  fi
  grep -Ev '^\s*($|#)' "${file_path}" || true
}

sync_from_hash() {
  local source_file="$1"
  local stamp_file="$2"
  local callback="$3"

  if [[ ! -f "${source_file}" ]]; then
    return
  fi

  local current_hash
  current_hash="$(sha256sum "${source_file}" | awk '{print $1}')"
  local previous_hash=""
  if [[ -f "${stamp_file}" ]]; then
    previous_hash="$(cat "${stamp_file}")"
  fi

  if [[ "${current_hash}" != "${previous_hash}" ]]; then
    if "${callback}" "${source_file}"; then
      printf '%s\n' "${current_hash}" > "${stamp_file}"
    else
      echo "Warning: failed to sync ${source_file} via ${callback}" >&2
    fi
  fi
}

install_npm_servers() {
  local packages=()
  while IFS= read -r line; do
    packages+=("${line}")
  done < <(read_package_file "$1")

  if [[ "${#packages[@]}" -gt 0 ]]; then
    npm install --location=global "${packages[@]}"
  fi
}

install_python_servers() {
  local package_name
  local failed=0
  while IFS= read -r package_name; do
    if ! python -m pip install "${package_name}"; then
      echo "Warning: failed to install Python language server ${package_name}" >&2
      failed=1
    fi
  done < <(read_package_file "$1")
  return "${failed}"
}

install_r_servers() {
  local packages=()
  while IFS= read -r line; do
    packages+=("${line}")
  done < <(read_package_file "$1")

  if [[ "${#packages[@]}" -gt 0 ]]; then
    rm -rf "${LSP_R_LIBS_USER}"/00LOCK*
    local joined=""
    local package_name
    for package_name in "${packages[@]}"; do
      if [[ -n "${joined}" ]]; then
        joined+=", "
      fi
      joined+="\"${package_name}\""
    done
    Rscript -e "options(repos = c(CRAN='https://cloud.r-project.org')); pkgs <- c(${joined}); missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly=TRUE)]; if (length(missing)) install.packages(missing, lib=Sys.getenv('R_LIBS_USER'))"
  fi
}

install_julia_servers() {
  local package_name
  local failed=0
  while IFS= read -r package_name; do
    if ! julia -e "using Pkg; Pkg.add(\"${package_name}\")"; then
      echo "Warning: failed to install Julia language server package ${package_name}" >&2
      failed=1
    fi
  done < <(read_package_file "$1")
  return "${failed}"
}

install_extra_binaries() {
  local source_file="$1"
  local texlab_url texlab_archive_type texlab_binary_name
  texlab_url="$(sed -n 's/^texlab_url[[:space:]]*=[[:space:]]*//p' "${source_file}" | head -n 1)"
  texlab_archive_type="$(sed -n 's/^texlab_archive_type[[:space:]]*=[[:space:]]*//p' "${source_file}" | head -n 1)"
  texlab_binary_name="$(sed -n 's/^texlab_binary_name[[:space:]]*=[[:space:]]*//p' "${source_file}" | head -n 1)"

  if [[ -n "${texlab_url}" && -n "${texlab_archive_type}" && -n "${texlab_binary_name}" ]]; then
    local target_binary="${LSP_BIN_DIR}/${texlab_binary_name}"
    rm -f "${target_binary}"
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    curl -fsSL "${texlab_url}" -o "${tmp_dir}/archive.${texlab_archive_type}"
    tar -xzf "${tmp_dir}/archive.${texlab_archive_type}" -C "${tmp_dir}"
    install -m 0755 "${tmp_dir}/${texlab_binary_name}" "${target_binary}"
    rm -rf "${tmp_dir}"
  fi
}

if [[ "${LSP_AUTO_INSTALL}" == "true" ]]; then
  sync_from_hash "${LSP_NPM_FILE}" "${LSP_NODE_PREFIX}/.lsp-npm.sha256" install_npm_servers
  sync_from_hash "${LSP_PYTHON_FILE}" "${VENV_DIR}/.lsp-python.sha256" install_python_servers
  sync_from_hash "${LSP_R_FILE}" "${LSP_R_LIBS_USER}/.lsp-r.sha256" install_r_servers
  sync_from_hash "${LSP_JULIA_FILE}" "${LSP_JULIA_DEPOT_PATH}/.lsp-julia.sha256" install_julia_servers
  sync_from_hash "${LSP_BINARIES_FILE}" "${LSP_BIN_DIR}/.lsp-binaries.sha256" install_extra_binaries
fi

python -m ipykernel install \
  --prefix "${VENV_DIR}" \
  --name "${KERNEL_NAME}" \
  --display-name "${KERNEL_DISPLAY_NAME}"

exec start-notebook.py \
  --IdentityProvider.token="${JUPYTER_TOKEN}" \
  --ServerApp.root_dir="${JUPYTER_SERVER_ROOT_DIR}" \
  --ServerApp.shutdown_no_activity_timeout="${JUPYTER_SERVER_SHUTDOWN_TIMEOUT}" \
  --ServerApp.terminals_enabled="${JUPYTER_TERMINALS_ENABLED}" \
  --ContentsManager.allow_hidden="${JUPYTER_ALLOW_HIDDEN}" \
  --MappingKernelManager.cull_interval="${JUPYTER_KERNEL_CULL_INTERVAL}" \
  --MappingKernelManager.cull_idle_timeout="${JUPYTER_KERNEL_CULL_TIMEOUT}"
