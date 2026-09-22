# Bot de Telegram configurable

Bot de Telegram que responde el clima bajo demanda y envía recordatorios
recurrentes en la zona horaria de cada usuario. La lógica vive en una API Rails;
n8n se encarga de hablar con Telegram.

```
Telegram ──webhook──► n8n ──HTTP──► Rails API ──► PostgreSQL
                       ▲              │
                       │              └──► Open-Meteo
                       └── cron 1 min ── GET /api/v1/dispatch/due
```

> **¿Recién llegas?** La lista de pasos pendientes hasta tenerlo en producción
> está en [docs/PROXIMOS-PASOS.md](docs/PROXIMOS-PASOS.md), y las funcionalidades
> pendientes del bot en [docs/ROADMAP-FUNCIONALIDADES.md](docs/ROADMAP-FUNCIONALIDADES.md).

## Qué hace

| Comando | Qué hace |
|---|---|
| `/start` | Da de alta al usuario y pregunta su ciudad |
| `/ayuda` | Lista todos los comandos |
| `/ciudad Quito` | Guarda la ciudad por defecto y ajusta la zona horaria |
| `/clima` · `/clima Lima` | Clima actual |
| `/pronostico` | Pronóstico de 3 días |
| `/recordar 07:00 L-V Tomar agua` | Crea un recordatorio recurrente |
| `/climadiario 06:30` | Reporte de clima automático cada día |
| `/recordatorios` | Lista con IDs |
| `/borrar 3` | Elimina un recordatorio |
| `/zona America/Guayaquil` | Cambia la zona horaria |
| `/cancelar` | Cancela el asistente en curso |

Los días aceptan letras (`L M X J V S D`), rangos (`L-V`, incluso `V-L`), listas
(`L,X,V`) y palabras: `diario`, `finde`, `semana`.

Además hay un panel web en `/admin` con usuarios, recordatorios e historial de
entregas.

## Estructura

```
api/                    Rails 8 (API + panel admin)
  app/services/         Toda la lógica del bot
  test/                 Minitest
n8n/workflows/          Los 2 workflows listos para importar
docker/postgres/        Crea la base de n8n al primer arranque
docker-compose.yml
docs/superpowers/specs/ Documento de diseño
```

## Levantar en local

```bash
cp .env.example .env
# Rellena SECRET_KEY_BASE, INTERNAL_API_KEY, N8N_ENCRYPTION_KEY y las claves:
#   openssl rand -hex 64   # SECRET_KEY_BASE
#   openssl rand -hex 32   # INTERNAL_API_KEY y N8N_ENCRYPTION_KEY

docker compose up -d --build
```

- API: <http://localhost:3000> · panel en `/admin`
- n8n: <http://localhost:5678>

La primera vez, `bin/docker-entrypoint` corre `db:prepare` y `db:seed`, que crea
el admin con `ADMIN_EMAIL` / `ADMIN_PASSWORD`.

### Tests

La imagen de producción no incluye `test/` ni las gems de desarrollo, así que la
suite corre sobre la etapa `build` del Dockerfile:

```bash
docker compose up -d postgres
docker build --target build -t bot-telegram-api-test ./api

docker run --rm --network bot-telegram_default \
  -v "$PWD/api:/rails" \
  -e RAILS_ENV=test -e BUNDLE_WITHOUT= -e BUNDLE_DEPLOYMENT=0 \
  -e INTERNAL_API_KEY=test-key \
  -e DATABASE_HOST=postgres -e DATABASE_USER=bot -e DATABASE_PASSWORD=tu-clave \
  bot-telegram-api-test bash -c "bundle install && ./bin/rails db:prepare && ./bin/rails test"
```

En Windows con Git Bash, antepón `MSYS_NO_PATHCONV=1` y usa la ruta absoluta
estilo `C:/...` en el `-v`.

## Configurar n8n

1. Crea el bot con [@BotFather](https://t.me/BotFather) y copia el token.
2. En n8n → **Credentials** → **Telegram API** → pega el token. Nómbrala
   `Telegram Bot`.
3. **Workflows → Import from File** e importa los dos archivos de
   `n8n/workflows/`.
4. En cada nodo de Telegram, selecciona la credencial que creaste (los archivos
   traen `REEMPLAZAR` como marcador).
5. Activa ambos workflows. Al activar el primero, n8n registra solo el webhook
   en Telegram.

Los nodos HTTP leen `RAILS_API_URL` e `INTERNAL_API_KEY` de las variables de
entorno del contenedor de n8n, que ya vienen definidas en `docker-compose.yml`.
No hay que tocar URLs a mano.

> El webhook de Telegram exige HTTPS público. En local usa un túnel
> (`n8n start --tunnel`, ngrok o Cloudflare Tunnel) y pon esa URL en
> `N8N_WEBHOOK_URL`.

## Desplegar en Dokploy

1. **Create Application → Docker Compose**, conecta este repositorio y apunta a
   `docker-compose.yml`.
2. En **Environment**, pega el contenido de `.env.example` con los valores
   reales de producción.
3. En **Domains**, publica dos dominios:
   - `n8n.tudominio.com` → servicio `n8n`, puerto `5678`
   - `bot.tudominio.com` → servicio `api`, puerto `3000`
   Activa Let's Encrypt en ambos.
4. Ajusta `N8N_HOST` y `N8N_WEBHOOK_URL` al dominio real antes del primer
   despliegue: n8n registra el webhook con esa URL.
5. Despliega e importa los workflows como arriba.

Una vez con dominio, conviene quitar el bloque `ports` del servicio `api` para
que Rails solo sea accesible por la red interna y por Traefik.

## API interna

Todas las rutas exigen el header `X-Api-Key: $INTERNAL_API_KEY`.

| Método | Ruta | Uso |
|---|---|---|
| `POST` | `/api/v1/telegram/updates` | Recibe el update y devuelve el texto a enviar |
| `GET` | `/api/v1/dispatch/due` | Entregas pendientes |
| `POST` | `/api/v1/dispatch/:id/sent` | Confirma el envío |
| `POST` | `/api/v1/dispatch/:id/failed` | Registra el fallo |
| `GET` | `/up` | Healthcheck (sin auth) |

## Decisiones de diseño

- **Rails es la fuente de verdad.** n8n no guarda estado ni reglas, así la
  lógica se versiona en git y se cubre con tests.
- **El cron vive en n8n.** Se evitan Redis, Sidekiq y un contenedor worker; el
  costo es una latencia máxima de 60 segundos.
- **Las entregas son idempotentes.** Un índice único sobre
  `(reminder_id, scheduled_for)` más el avance de `next_run_at` en la misma
  transacción impiden mensajes duplicados; si n8n muere a mitad, la entrega
  queda pendiente y se reintenta al minuto siguiente.
- **Open-Meteo** no pide API key, así que no hay un secreto más que rotar.

El documento completo está en
[`docs/superpowers/specs/`](docs/superpowers/specs/2026-09-22-bot-telegram-design.md).
