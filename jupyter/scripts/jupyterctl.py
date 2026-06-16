#!/usr/bin/env python3
from __future__ import annotations

import argparse
import configparser
import os
import subprocess
import sys
from pathlib import Path


ROOT_DIR = Path(__file__).resolve().parent.parent
CONFIG_FILE = ROOT_DIR / "config" / "config.ini"
ENV_FILE = ROOT_DIR / ".env.jupyter"
REQUIREMENTS_FILE = ROOT_DIR / "config" / "requirements.txt"


def load_config() -> configparser.ConfigParser:
    parser = configparser.ConfigParser()
    if not parser.read(CONFIG_FILE):
        raise FileNotFoundError(f"Configuration file not found: {CONFIG_FILE}")
    return parser


def build_env(config: configparser.ConfigParser) -> dict[str, str]:
    project = config["project"]
    server = config["server"]
    resources = config["resources"]
    paths = config["paths"]
    python_cfg = config["python"]

    host_uid = str(os.getuid())
    host_gid = str(os.getgid())

    return {
        "JUPYTER_IMAGE": project["image"],
        "JUPYTER_CONTAINER_NAME": project["container_name"],
        "JUPYTER_TZ": project["timezone"],
        "HOST_UID": host_uid,
        "HOST_GID": host_gid,
        "JUPYTER_HOST_PORT": server["host_port"],
        "JUPYTER_TOKEN": server["token"],
        "JUPYTER_SERVER_ROOT_DIR": server["root_dir"],
        "JUPYTER_SERVER_SHUTDOWN_TIMEOUT": server["shutdown_no_activity_timeout"],
        "JUPYTER_KERNEL_CULL_ENABLED": normalize_bool(server["cull_idle"]),
        "JUPYTER_KERNEL_CULL_INTERVAL": server["cull_interval"],
        "JUPYTER_KERNEL_CULL_TIMEOUT": server["cull_idle_timeout"],
        "JUPYTER_ALLOW_HIDDEN": normalize_bool(server["allow_hidden"]),
        "JUPYTER_TERMINALS_ENABLED": normalize_bool(server["terminals_enabled"]),
        "JUPYTER_MEM_LIMIT": resources["mem_limit"],
        "JUPYTER_MEMSWAP_LIMIT": resources["memswap_limit"],
        "JUPYTER_PIDS_LIMIT": resources["pids_limit"],
        "JUPYTER_NOFILE_SOFT": resources["nofile_soft"],
        "JUPYTER_NOFILE_HARD": resources["nofile_hard"],
        "JUPYTER_DATA_DIR": resolve_host_path(paths["data_dir"]),
        "JUPYTER_WORK_DIR": resolve_host_path(paths["work_dir"]),
        "JUPYTER_CONFIG_DIR": resolve_host_path(paths["config_dir"]),
        "JUPYTER_SCRIPTS_DIR": resolve_host_path(paths["scripts_dir"]),
        "JUPYTER_VENV_VOLUME": resolve_host_path(paths["venv_volume"]),
        "JUPYTER_PIP_CACHE_VOLUME": resolve_host_path(paths["pip_cache_volume"]),
        "JUPYTER_NODE_PREFIX_DIR": resolve_host_path(paths["node_prefix_dir"]),
        "JUPYTER_R_LIBS_DIR": resolve_host_path(paths["r_libs_dir"]),
        "JUPYTER_JULIA_DEPOT_DIR": resolve_host_path(paths["julia_depot_dir"]),
        "JUPYTER_BIN_DIR": resolve_host_path(paths["bin_dir"]),
        "JUPYTER_APP_DATA_DIR": resolve_host_path(paths["app_data_dir"]),
        "JUPYTER_RUNTIME_DIR_HOST": resolve_host_path(paths["runtime_dir"]),
        "JUPYTER_SERVER_PREFIX_DIR": resolve_host_path(paths["server_prefix_dir"]),
        "JUPYTERLAB_SETTINGS_DIR_HOST": resolve_host_path(paths["jupyterlab_settings_dir"]),
        "JUPYTER_REQUIREMENTS_AUTO_SYNC": normalize_bool(python_cfg["requirements_auto_sync"]),
        "JUPYTER_KERNEL_NAME": python_cfg["kernel_name"],
        "JUPYTER_KERNEL_DISPLAY_NAME": python_cfg["kernel_display_name"],
        "JUPYTER_LSP_ENABLE_AUTO_INSTALL": normalize_bool(config["lsp"]["enable_auto_install"]),
        "JUPYTER_LSP_NODE_PREFIX": "/home/jovyan/.local/node-prefix",
        "JUPYTER_LSP_R_LIBS_USER": "/home/jovyan/.local/share/R/library",
        "JUPYTER_LSP_JULIA_DEPOT_PATH": "/home/jovyan/.julia",
        "JUPYTER_LSP_BIN_DIR": "/home/jovyan/.local/bin-extra",
        "JUPYTER_LSP_NPM_FILE": "/home/jovyan/project_config/lsp-npm.txt",
        "JUPYTER_LSP_PYTHON_FILE": "/home/jovyan/project_config/lsp-python.txt",
        "JUPYTER_LSP_R_FILE": "/home/jovyan/project_config/lsp-r.txt",
        "JUPYTER_LSP_JULIA_FILE": "/home/jovyan/project_config/lsp-julia.txt",
        "JUPYTER_LSP_BINARIES_FILE": "/home/jovyan/project_config/lsp-binaries.ini",
        "JUPYTER_SERVER_REQUIREMENTS_FILE": "/home/jovyan/project_config/jupyter-server-requirements.txt",
        "JUPYTER_SERVER_PREFIX": "/home/jovyan/.jupyter-server-prefix",
        "JUPYTERLAB_DISPLAY_LANGUAGE": config["ui"]["display_language"],
    }


def normalize_bool(value: str) -> str:
    return "true" if value.strip().lower() in {"1", "true", "yes", "on"} else "false"


def resolve_host_path(value: str) -> str:
    return str((ROOT_DIR / value).resolve()) if value.startswith("./") else value


def write_env_file(env: dict[str, str]) -> None:
    for key in (
        "JUPYTER_VENV_VOLUME",
        "JUPYTER_PIP_CACHE_VOLUME",
        "JUPYTER_NODE_PREFIX_DIR",
        "JUPYTER_R_LIBS_DIR",
        "JUPYTER_JULIA_DEPOT_DIR",
        "JUPYTER_BIN_DIR",
        "JUPYTER_APP_DATA_DIR",
        "JUPYTER_RUNTIME_DIR_HOST",
        "JUPYTER_SERVER_PREFIX_DIR",
        "JUPYTERLAB_SETTINGS_DIR_HOST",
    ):
        Path(env[key]).mkdir(parents=True, exist_ok=True)
    lines = [f"{key}={value}" for key, value in env.items()]
    ENV_FILE.write_text("\n".join(lines) + "\n", encoding="utf-8")


def compose_command(env_file: Path, compose_args: list[str]) -> list[str]:
    return ["docker", "compose", "--env-file", str(env_file), *compose_args]


def run_compose(compose_args: list[str]) -> int:
    config = load_config()
    env = build_env(config)
    write_env_file(env)
    command = compose_command(ENV_FILE, compose_args)
    return subprocess.run(command, cwd=ROOT_DIR).returncode


def compose_output(compose_args: list[str]) -> subprocess.CompletedProcess[str]:
    config = load_config()
    env = build_env(config)
    write_env_file(env)
    command = compose_command(ENV_FILE, compose_args)
    return subprocess.run(command, cwd=ROOT_DIR, text=True, capture_output=True)


def add_requirements(packages: list[str]) -> None:
    REQUIREMENTS_FILE.parent.mkdir(parents=True, exist_ok=True)
    existing = set()
    if REQUIREMENTS_FILE.exists():
        for line in REQUIREMENTS_FILE.read_text(encoding="utf-8").splitlines():
            stripped = line.strip()
            if stripped and not stripped.startswith("#"):
                existing.add(stripped)

    updated = list(existing)
    changed = False
    for package in packages:
        if package not in existing:
            updated.append(package)
            changed = True

    if changed:
        updated.sort()
        content = "# Add one package specification per line.\n"
        content += "# Examples:\n"
        content += "# pandas==2.2.3\n"
        content += "# seaborn>=0.13,<0.14\n"
        if updated:
            content += "\n" + "\n".join(updated) + "\n"
        REQUIREMENTS_FILE.write_text(content, encoding="utf-8")


def install_packages(packages: list[str]) -> int:
    add_requirements(packages)
    status = compose_output(["ps", "--status", "running", "--services"])
    if status.returncode != 0:
        sys.stderr.write(status.stderr)
        return status.returncode

    running_services = {line.strip() for line in status.stdout.splitlines() if line.strip()}
    if "jupyter" not in running_services:
        print("Requirements updated in config/requirements.txt. Start or restart Jupyter to apply them.")
        return 0

    return run_compose(
        [
            "exec",
            "jupyter",
            "/home/jovyan/.venvs/project-default/bin/python",
            "-m",
            "pip",
            "install",
            *packages,
        ]
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Control the local Jupyter environment.")
    subparsers = parser.add_subparsers(dest="command", required=True)

    for command_name in ("up", "down", "restart", "ps", "logs", "config"):
        command_parser = subparsers.add_parser(command_name)
        if command_name == "up":
            command_parser.add_argument("-d", "--detach", action="store_true")
        if command_name == "logs":
            command_parser.add_argument("-f", "--follow", action="store_true")

    install_parser = subparsers.add_parser("install")
    install_parser.add_argument("packages", nargs="+")

    exec_parser = subparsers.add_parser("exec")
    exec_parser.add_argument("args", nargs=argparse.REMAINDER)

    args = parser.parse_args()

    if args.command == "up":
        compose_args = ["up"]
        if args.detach:
            compose_args.append("-d")
        return run_compose(compose_args)
    if args.command == "down":
        return run_compose(["down"])
    if args.command == "restart":
        return run_compose(["restart"])
    if args.command == "ps":
        return run_compose(["ps"])
    if args.command == "logs":
        compose_args = ["logs"]
        if args.follow:
            compose_args.append("-f")
        return run_compose(compose_args)
    if args.command == "config":
        return run_compose(["config"])
    if args.command == "exec":
        if not args.args:
            parser.error("exec requires the command to run inside the container")
        return run_compose(["exec", "jupyter", *args.args])
    if args.command == "install":
        return install_packages(args.packages)
    return 1


if __name__ == "__main__":
    sys.exit(main())
