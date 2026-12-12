# Herramientas de visualización · Metabase (Docker Compose)

Recurso del bootcamp para levantar **Metabase** (BI y dashboards open source) con Docker
Compose. Metabase es la capa de **consumo/visualización** sobre datos que ya están en una
base de datos: preguntar, visualizar y compartir. No es un ETL ni un motor de transformación
pesada (eso va en los notebooks).

## Requisitos

- Docker y Docker Compose.
- Una base de datos con datos (p. ej. el MySQL del bootcamp) a la que conectar Metabase.

## Levantar

```bash
mkdir -p data          # persistencia de la BD de aplicación (H2)
docker compose up -d
```

- Acceso: `http://<IP-del-host>:3030`
- Primer arranque (~1-2 min): aparece el **asistente de configuración** → crea el usuario
  **administrador**, idioma, etc. Esto lo hace una persona en el navegador.
- Comprobar salud: `curl -s http://localhost:3030/api/health` → `{"status":"ok"}`.

## Parar / reiniciar

```bash
docker compose down        # los datos persisten en ./data
docker compose up -d
```

## Conectar a una base de datos (MySQL del bootcamp)

En Metabase: **Admin settings → Databases → Add database → MySQL**.

- Host / Puerto / Usuario / Contraseña de la base de datos.
- **Importante (MySQL 8):** en *opciones avanzadas → cadena JDBC* añade
  `allowPublicKeyRetrieval=true`. MySQL 8 usa `caching_sha2_password` y, sin TLS, el driver
  necesita esa opción o la conexión falla con *"RSA public key is not available"*.

Tras conectar, en **Browse data** aparecen las tablas. Si añades tablas después, usa
**Sync database schema** para que Metabase las vea.

## Decisiones del compose (y por qué)

| Ajuste | Motivo |
|---|---|
| `image: metabase/metabase:v0.65.9.4` | Versión **fijada** (no `:latest`). Ajústala al bumpear. |
| `ports: "3030:3000"` | El **3000** suele estar ocupado (Open WebUI/Perplexica). Metabase escucha en 3000 dentro del contenedor. |
| `network_mode: bridge` | En servidores con muchas redes Docker, crear una red nueva falla con *"address pools fully subnetted"*. La red bridge por defecto siempre existe. |
| `MB_DB_TYPE: h2` + volumen `./data` | Persistencia simple de la BD de aplicación. **H2 es frágil**: ver nota de producción. |
| `MB_LLM_ALLOWED_NETWORKS: allow-private` | Permite que la IA de Metabase alcance un LLM en **red privada** (anti-SSRF lo bloquea por defecto). Usa `allow-all` solo si el endpoint está fuera de la red privada. |
| `healthcheck` + `restart: unless-stopped` | Reinicio automático y estado de salud observable. |

## Publicar en un panel de servicios (opcional)

Si usas un landing con `services.json` (patrón `type: port`), añade una tarjeta:

```json
{ "name": "Metabase", "desc": "BI y dashboards", "type": "port", "target": 3030, "container": "metabase" }
```

## Orquestar Metabase con un agente (MCP, opcional)

Metabase tiene API REST, así que el agente puede crear conexiones, *cards* y dashboards por
MCP. MCP comunitario usado en el bootcamp: `@easecloudio/mcp-metabase-server` (stdio, 95 tools),
autenticado con una **API key de Metabase** (Admin → Settings → API keys). La key va solo en la
configuración local del cliente, **nunca en este repo**.

## Nota de producción

H2 (BD de aplicación en fichero) es cómodo pero **frágil** ante recreaciones del contenedor.
Para un uso duradero, migra el *app database* a **Postgres**: añade un servicio `postgres` al
compose y cambia a `MB_DB_TYPE=postgres` con `MB_DB_HOST/PORT/DBNAME/USER/PASS`. Así los
dashboards no se pierden.
