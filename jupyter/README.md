# Jupyter local

Este entorno queda controlado desde `config/config.ini` y `config/requirements.txt`.

Comandos habituales:

```bash
python3 scripts/jupyterctl.py up -d
python3 scripts/jupyterctl.py ps
python3 scripts/jupyterctl.py logs -f
python3 scripts/jupyterctl.py install pandas seaborn
python3 scripts/jupyterctl.py restart
python3 scripts/jupyterctl.py down
```

Puntos clave:

- La configuración operativa está centralizada en `config/config.ini`.
- Los paquetes Python persistentes se declaran en `config/requirements.txt`.
- Los language servers se declaran en `config/lsp-*.txt` y `config/lsp-binaries.ini`.
- El kernel `Python (project-default)` vive en un entorno virtual persistente y no se pierde al recrear el contenedor.
- El estado persistente del entorno Python se guarda en `.jupyter_state/`.
- Los notebooks siguen en `work/` y los datos en `archivos_datos/`.
