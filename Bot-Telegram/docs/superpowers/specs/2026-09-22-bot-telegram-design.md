# Bot de Telegram configurable — Diseño

Fecha: 2026-09-22
Estado: aprobado

## Problema

Se necesita un bot de Telegram que entregue información del clima bajo demanda y
envíe recordatorios recurrentes (rutinas) a cada usuario en su propio horario y
zona horaria. El sistema debe desplegarse en contenedores sobre Dokploy y usar
n8n como capa de integración.

## Decisiones de arquitectura

**Rails es la fuente de verdad; n8n es transporte.** Toda regla de negocio
(parseo de comandos, cálculo de próxima ejecución, consulta de clima, estado de
entregas) vive en Rails, donde puede versionarse en git y cubrirse con tests.
n8n recibe el webhook de Telegram, reenvía el update crudo a Rails, y envía a
Telegram el texto que Rails devuelve. n8n no guarda estado.

**El scheduler es un cron de n8n cada minuto.** n8n consulta
`GET /api/v1/dispatch/due`, envía cada mensaje y confirma con
`POST /api/v1/dispatch/:id/sent`. Se evitan Redis, Sidekiq y un contenedor
worker. El costo es una latencia máxima de 60 segundos, aceptable para
recordatorios de rutina.

**Ingreso vía Telegram Trigger de n8n**, que registra un webhook HTTPS en
Telegram al activar el workflow. Dokploy ya provee TLS mediante Traefik.

**Un solo Postgres con dos bases:** `bot_telegram` para Rails y `n8n` para la
persistencia de n8n. Menos contenedores que mantener.

**Open-Meteo como proveedor de clima:** sin API key, con geocoding incluido.
Los códigos WMO se traducen a descripciones en español dentro de Rails.

## Modelo de datos

| Modelo | Campos clave |
|---|---|
| `BotUser` | `telegram_id`, `chat_id`, `username`, `first_name`, `city`, `latitude`, `longitude`, `timezone`, `locale`, `active` |
| `Reminder` | `bot_user`, `kind` (`text`/`weather`), `title`, `message`, `time_of_day`, `days_of_week[]`, `timezone`, `active`, `next_run_at`, `last_run_at` |
| `Delivery` | `reminder`, `bot_user`, `status` (`pending`/`sent`/`failed`), `body`, `sent_at`, `error`, `attempts` |
| `ConversationState` | `bot_user`, `step`, `data` (jsonb) |
| `AdminUser` | `email`, `password_digest` |

`AdminUser` es intencionalmente distinto de `BotUser`: uno es una identidad de
Telegram, el otro un login del panel web.

`days_of_week` guarda enteros 0–6 con la convención de `Date#wday`
(0 = domingo), de modo que el cálculo de próxima ejecución no necesita
conversiones.

## API interna

Autenticada con el header `X-Api-Key`, comparado en tiempo constante contra
`INTERNAL_API_KEY`.

- `POST /api/v1/telegram/updates` — recibe el update crudo de Telegram y
  devuelve `{chat_id, text, parse_mode}`.
- `GET /api/v1/dispatch/due` — devuelve las entregas vencidas pendientes.
- `POST /api/v1/dispatch/:id/sent` — marca entregada.
- `POST /api/v1/dispatch/:id/failed` — marca fallida con el error.
- `GET /up` — healthcheck, sin autenticación.

## Comandos

```
/start                     alta y wizard de ciudad
/ayuda                     lista de comandos
/ciudad <nombre>           guarda ciudad por defecto
/clima [ciudad]            clima actual
/pronostico [ciudad]       pronóstico de 3 días
/recordar HH:MM <días> <texto>
/recordatorios             lista con IDs
/borrar <id>               elimina un recordatorio
/climadiario HH:MM [días]  reporte diario de clima
/zona <IANA>               zona horaria
/cancelar                  aborta el wizard
```

Los días aceptan letras (`L M X J V S D`), rangos (`L-V`), y las palabras
`diario`, `finde`, `lun-vie`.

## Cálculo de horarios

`NextRunCalculator` recibe `time_of_day`, `days_of_week` y `timezone`, y
devuelve el siguiente instante en UTC estrictamente posterior a `from`. Recorre
hasta ocho días para cubrir el caso de un único día por semana. Si el horario
local no existe por un salto de DST, avanza una hora.

## Idempotencia del despacho

`DispatchService#collect` hace dos cosas: materializa las entregas de los
recordatorios vencidos (creando un `Delivery` en estado `pending` y avanzando
`next_run_at`), y devuelve todas las entregas pendientes, incluidas las de
ciclos anteriores que n8n no llegó a confirmar. Como `next_run_at` avanza en la
misma transacción en que se crea la entrega, un ciclo repetido no duplica
mensajes; y si n8n muere después de recibir la lista, la entrega sigue pendiente
y se reintenta en el siguiente minuto.

## Panel admin

Montado en `/admin`, con login por email y contraseña (`has_secure_password`).
Cubre usuarios, recordatorios y el historial de entregas. Vistas ERB con CSS
embebido, sin dependencias de assets.

## Tests

- `NextRunCalculator`: DST, cambio de semana, día único, zona no-UTC.
- `DayTokenParser`: letras, rangos, palabras clave, entradas inválidas.
- `CommandParser` y `TelegramUpdateProcessor`: cada comando y entradas basura.
- `WeatherService`: Open-Meteo stubeado con WebMock.
- `Api::V1::DispatchController`: autenticación, listado y confirmación.

## Fuera de alcance

Multiidioma, pagos, grupos de Telegram, mensajes de voz, Redis/Sidekiq,
reintentos con backoff exponencial.
