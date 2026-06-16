import os


VENV_PYTHON = "/home/jovyan/.venvs/project-default/bin/python"
NODE = "/opt/conda/bin/node"
NODE_PREFIX = "/home/jovyan/.local/node-prefix/lib/node_modules"

c.LanguageServerManager.extra_node_roots = ["/home/jovyan/.local/node-prefix/lib"]
c.LanguageServerManager.language_servers = {
    "python-language-server": {
        "argv": [VENV_PYTHON, "-m", "pyls"],
        "languages": ["python"],
        "mime_types": ["text/python", "text/x-ipython"],
        "version": 2,
        "display_name": "pyls",
    },
    "python-lsp-server": {
        "argv": [VENV_PYTHON, "-m", "pylsp"],
        "languages": ["python"],
        "mime_types": ["text/python", "text/x-ipython"],
        "version": 2,
        "display_name": "python-lsp-server (pylsp)",
    },
    "typescript-language-server": {
        "argv": [
            NODE,
            f"{NODE_PREFIX}/typescript-language-server/lib/cli.mjs",
            "--stdio",
        ],
        "languages": [
            "javascript",
            "jsx",
            "typescript",
            "typescript-jsx",
            "typescriptreact",
            "javascriptreact",
        ],
        "mime_types": [
            "application/typescript",
            "text/typescript-jsx",
            "text/javascript",
            "text/ecmascript",
            "application/javascript",
            "application/x-javascript",
            "application/ecmascript",
            "text/jsx",
        ],
        "version": 2,
        "display_name": "typescript-language-server",
    },
    "r-languageserver": {
        "argv": ["Rscript", "--slave", "-e", "languageserver::run()"],
        "languages": ["r"],
        "mime_types": ["text/x-rsrc"],
        "version": 2,
        "display_name": "r-languageserver",
    },
}
