# Jupyter + MCP — Entorno de análisis para Claude

Paquete autocontenido para montar un **Jupyter en Docker** y conectarlo a **Claude Code
mediante MCP**, de forma que el agente pueda cargar, analizar y limpiar datos
(p. ej. un CSV) ejecutando código en notebooks reales.

> **La idea del día:** el agente no es Jupyter. Jupyter es el _backend_ de ejecución;
> el MCP es el cable que se lo da a Claude como herramienta.

---

## 1. Estructura del paquete

```
dia2-jupyter-mcp/
├── README.md                  ← este documento
│
├── jupyter/                   ← todo lo necesario para levantar el Docker de Jupyter
│   ├── docker-compose.yaml    · definición del servicio (hardening, healthcheck, volúmenes)
│   ├── lanzar.sh              · envoltorio cómodo sobre jupyterctl.py
│   ├── config/
│   │   ├── config.ini         · ÚNICA fuente de configuración (token, puerto, recursos…)
│   │   ├── requirements.txt   · paquetes Python del kernel (pandas, numpy, sklearn…)
│   │   ├── jupyter-server-requirements.txt  · extensiones del servidor (jupyter-collaboration → MCP)
│   │   ├── jupyter_server_config.py / .d/   · LSP y ajustes del servidor
│   │   └── lsp-*.txt, lsp-binaries.ini      · language servers opcionales
│   ├── scripts/
│   │   ├── jupyterctl.py      · genera .env.jupyter desde config.ini y orquesta docker compose
│   │   └── bootstrap_jupyter_env.sh  · arranque del contenedor (venv persistente + kernel + LSP)
│   ├── archivos_datos/        · datos montados en /home/jovyan/archivos_datos (incluye ventas_demo.csv)
│   └── work/                  · notebooks; es el root del servidor (/home/jovyan/work)
│
└── mcp/                       ← todo lo necesario para el MCP de comunicación
    ├── instalar-mcp.sh        · registra el MCP en Claude Code (claude mcp add)
    └── claude-mcp.json        · bloque mcpServers de ejemplo (config manual alternativa)
```

---

## 2. Requisitos previos

| Herramienta                    | Para qué                 | Comprobación             |
| ------------------------------ | ------------------------ | ------------------------ |
| **Docker + Docker Compose v2** | levantar Jupyter         | `docker compose version` |
| **Python 3** (host)            | ejecutar `jupyterctl.py` | `python3 --version`      |
| **Claude Code**                | el agente                | `claude --version`       |
| **uv / uvx**                   | lanzar el MCP on-demand  | `uvx --version`          |

Si falta `uv`:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

---

## 3. Levantar el Docker de Jupyter

### 3.1 Configurar

Toda la configuración vive en **`jupyter/config/config.ini`** (no edites `.env.jupyter`:
se **genera solo**). Revisa al menos:

```ini
[server]
host_port = 8888          # puerto en tu máquina
token     = bootcamp-token # CÁMBIALO; debe coincidir con el del MCP

[resources]
mem_limit = 4g            # ajusta a la RAM de tu equipo
```

Los paquetes Python disponibles en el kernel se declaran en
`jupyter/config/requirements.txt` (ya trae pandas, numpy, scikit-learn, matplotlib…).

### 3.2 Arrancar

```bash
cd jupyter
./lanzar.sh up -d          # equivale a: python3 scripts/jupyterctl.py up -d
```

La **primera vez** tarda varios minutos: descarga la imagen, crea el venv persistente,
sincroniza `requirements.txt` e instala los language servers. El estado queda en
`jupyter/.jupyter_state/` y se reutiliza en arranques siguientes.

### 3.3 Comprobar

```bash
./lanzar.sh ps                       # estado del contenedor (debe verse healthy)
curl -s -o /dev/null -w "%{http_code}\n" \
  "http://localhost:8888/api/status?token=bootcamp-token"   # debe responder 200
```

Abre también `http://localhost:8888/lab?token=bootcamp-token` en el navegador.

### 3.4 Comandos útiles

```bash
./lanzar.sh logs -f                  # ver logs
./lanzar.sh install seaborn plotly   # añadir paquetes (los persiste en requirements.txt)
./lanzar.sh restart
./lanzar.sh down                     # parar y eliminar el contenedor (los datos persisten)
```

---

## 4. Instalar y configurar el MCP

El MCP usa **`jupyter-mcp-server`**, que `uvx` descarga y ejecuta on-demand
(no hace falta instalar ningún paquete a mano). Se comunica con el Jupyter del paso 3
vía su **URL + token**.

> Requisito ya cubierto: el servidor incluye `jupyter-collaboration`
> (en `jupyter-server-requirements.txt`), necesario para que el MCP edite/ejecute celdas.

### Opción A — script (recomendada)

```bash
cd mcp
./instalar-mcp.sh                                   # localhost:8888 + bootcamp-token, scope user
# o explícito:
./instalar-mcp.sh http://localhost:8888 bootcamp-token user
```

### Opción B — comando manual

```bash
claude mcp add jupyter --scope user -- \
  uvx jupyter-mcp-server@latest \
  --jupyter-url http://localhost:8888 \
  --jupyter-token bootcamp-token
```

### Opción C — configuración por fichero

Copia el bloque `mcpServers` de `mcp/claude-mcp.json` dentro de tu `~/.claude.json`
(scope usuario) o de un `.mcp.json` en la raíz del proyecto (scope proyecto), ajustando
URL y token.

> **El token del MCP debe ser idéntico al de `jupyter/config/config.ini`.**
> Si cambias uno, cambia el otro y vuelve a registrar el MCP.

### Verificar

```bash
claude mcp list        # debe aparecer 'jupyter' como conectado
```

Dentro de Claude Code: `/mcp` para ver el estado y las herramientas expuestas
(`list_kernels`, `use_notebook`, `execute_code`, `read_cell`, …).

---

## 5. Empezar a usarlo

Abre Claude Code en cualquier carpeta y pídele tareas en lenguaje natural. El agente
usará las herramientas del MCP para trabajar sobre notebooks en `jupyter/work/`.

Ejemplos alineados con el laboratorio del Día 2 (CSV de muestra ya incluido en
`archivos_datos/ventas_demo.csv`, con nulos y duplicados a propósito):

```
Conéctate al kernel de Jupyter y crea un notebook en work/01_exploracion.ipynb.

Carga /home/jovyan/archivos_datos/ventas_demo.csv con pandas y hazme un profiling:
filas, columnas, tipos, nulos por columna y duplicados.

Propón un plan de limpieza (nulos, duplicados, tipos) y aplícalo en celdas nuevas,
guardando el resultado en archivos_datos/ventas_demo_limpio.csv.
```

> **Rutas dentro del contenedor:** el root del servidor es `/home/jovyan/work`, por lo
> que en `use_notebook` los paths son relativos a `work/` (ej. `01_exploracion.ipynb`).
> Los datos están en `/home/jovyan/archivos_datos/` (o `../archivos_datos/` desde un
> notebook de `work/`).

---

## 6. Resolución de problemas

| Síntoma                                  | Causa probable                          | Solución                                              |
| ---------------------------------------- | --------------------------------------- | ----------------------------------------------------- |
| `claude mcp list` muestra _failed_       | Jupyter no está arriba o token distinto | `./lanzar.sh ps`; alinear tokens; reinstalar MCP      |
| `api/status` no da 200                   | contenedor aún arrancando (primera vez) | esperar; `./lanzar.sh logs -f`                        |
| `uvx: command not found`                 | falta `uv`                              | instalar uv (sección 2)                               |
| El MCP no ve un notebook nuevo           | path mal referido al root               | usar ruta relativa a `work/`                          |
| Conexión remota (no localhost)           | URL apunta a `localhost`                | usar IP del host (`http://IP:8888`) y abrir el puerto |
| Cambios en `requirements.txt` no aplican | venv ya sincronizado                    | `./lanzar.sh restart`                                 |

---

## 7. Seguridad (para el aula)

- El token va **en claro** en `config.ini` y en la config del MCP: válido para clase, no
  para exponer en red. Usa un token distinto por alumno si compartís host.
- El contenedor corre con hardening: `cap_drop: ALL`, `no-new-privileges`, límites de
  memoria/PIDs y healthcheck (ver `docker-compose.yaml`).
- `archivos_datos/` y `work/` se montan en lectura/escritura: el agente puede modificar
  ahí. No montes datos sensibles.
