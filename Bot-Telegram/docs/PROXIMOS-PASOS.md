# Próximos pasos

Checklist desde el estado actual hasta el bot funcionando en producción.
Marca cada casilla al completarla.

Estado al 2026-09-22: el código está completo y verificado (76 tests en verde,
API y panel arrancando, clima real respondiendo, ciclo de despacho probado).
Lo que falta es todo lo que depende de credenciales y dominio.

---

## 1. Subir el repositorio

- [ ] Inicializar git y subir a GitHub

  ```bash
  cd /c/Users/Usuario/Documents/GitHub/Bot-Telegram
  git init
  git add .
  git commit -m "Bot de Telegram con clima y recordatorios sobre Rails + n8n"
  git remote add origin https://github.com/Jorgeplr/Bot-Telegram.git
  git branch -M main
  git push -u origin main
  ```

- [ ] Confirmar que `.env` **no** aparece en el commit (`git status` debe
      ignorarlo; solo se sube `.env.example`)

---

## 2. Crear el bot en Telegram

- [ ] Abrir [@BotFather](https://t.me/BotFather) y enviar `/newbot`
- [ ] Elegir nombre visible y username (debe terminar en `bot`)
- [ ] Guardar el token que devuelve (formato `123456789:AAH...`)
- [ ] Opcional: `/setdescription` y `/setuserpic` para que se vea terminado
- [ ] Opcional: `/setcommands` y pegar esta lista para que Telegram
      autocomplete los comandos

  ```
  start - Alta y configuración inicial
  ayuda - Lista de comandos
  ciudad - Guarda tu ciudad por defecto
  clima - Clima actual
  pronostico - Pronóstico de 3 días
  recordar - Crea un recordatorio recurrente
  climadiario - Reporte de clima automático
  recordatorios - Lista tus recordatorios
  borrar - Elimina un recordatorio
  zona - Cambia tu zona horaria
  cancelar - Cancela el asistente en curso
  ```

> El token **no** va en `.env` ni en el repo. Se guarda como credencial dentro
> de n8n, cifrado con `N8N_ENCRYPTION_KEY`.

---

## 3. Probar en local con un túnel

El webhook de Telegram exige HTTPS público, así que en local hace falta un túnel.

- [ ] Levantar un túnel hacia el puerto 5678

  ```bash
  # opción A
  ngrok http 5678
  # opción B
  cloudflared tunnel --url http://localhost:5678
  ```

- [ ] Copiar la URL HTTPS que devuelve y ponerla en `.env`

  ```
  N8N_HOST=abc123.ngrok-free.app
  N8N_PROTOCOL=https
  N8N_WEBHOOK_URL=https://abc123.ngrok-free.app/
  ```

- [ ] Reiniciar n8n para que tome la URL nueva

  ```bash
  docker compose up -d --force-recreate n8n
  ```

---

## 4. Configurar n8n

- [ ] Entrar a n8n (local: <http://localhost:5678>) y crear la cuenta de dueño
- [ ] **Credentials → New → Telegram API** → pegar el token → nombrarla
      exactamente `Telegram Bot`
- [ ] **Workflows → Import from File** → importar
      `n8n/workflows/01-telegram-inbound.json`
- [ ] Importar `n8n/workflows/02-reminder-dispatcher.json`
- [ ] En cada nodo de Telegram de ambos workflows, seleccionar la credencial
      creada (los archivos traen `REEMPLAZAR` como marcador y hay que
      reemplazarlo a mano)
- [ ] Activar **Bot Telegram · Entrada** (al activarlo, n8n registra solo el
      webhook en Telegram)
- [ ] Activar **Bot Telegram · Despachador**

---

## 5. Probar el bot de punta a punta

- [ ] Escribirle `/start` al bot y recibir el saludo
- [ ] Responder con una ciudad (ej. `Guayaquil`) y ver que la guarda
- [ ] `/clima` devuelve temperatura real
- [ ] `/pronostico` devuelve 3 días
- [ ] Crear un recordatorio a 2 minutos en el futuro para ver el cron en acción

  ```
  /recordar 14:32 diario Prueba de despacho
  ```

- [ ] Confirmar que llegó el mensaje a la hora exacta
- [ ] Verificar en el panel `/admin` → **Entregas** que quedó en estado `sent`
- [ ] `/recordatorios` lista lo creado, `/borrar <id>` lo elimina

---

## 6. Desplegar en Dokploy

- [ ] Apuntar los DNS de dos subdominios al servidor
      (`n8n.tudominio.com` y `bot.tudominio.com`)
- [ ] En Dokploy: **Create Application → Docker Compose**, conectar el repo y
      apuntar a `docker-compose.yml`
- [ ] En **Environment**, pegar `.env.example` con los valores reales. Generar
      los secretos en el servidor:

  ```bash
  openssl rand -hex 64   # SECRET_KEY_BASE
  openssl rand -hex 32   # INTERNAL_API_KEY
  openssl rand -hex 32   # N8N_ENCRYPTION_KEY
  ```

- [ ] Poner `N8N_HOST` y `N8N_WEBHOOK_URL` con el dominio real **antes** del
      primer despliegue (n8n registra el webhook con esa URL)
- [ ] Dejar `ASSUME_SSL=true` (Traefik termina el TLS)
- [ ] En **Domains**, publicar:
  - [ ] `n8n.tudominio.com` → servicio `n8n`, puerto `5678`, Let's Encrypt on
  - [ ] `bot.tudominio.com` → servicio `api`, puerto `3000`, Let's Encrypt on
- [ ] Desplegar y confirmar que `https://bot.tudominio.com/up` responde `ok`
- [ ] Repetir el paso 4 (credencial + importar workflows) en el n8n de producción
- [ ] Repetir el paso 5 contra producción

---

## 7. Asegurar después del despliegue

- [ ] Quitar el bloque `ports` del servicio `api` en `docker-compose.yml` para
      que Rails solo sea accesible por la red interna y por Traefik
- [ ] Cambiar `ADMIN_PASSWORD` por una contraseña larga y única, distinta de la
      del ejemplo
- [ ] Confirmar que `https://bot.tudominio.com/api/v1/dispatch/due` sin el
      header `X-Api-Key` devuelve `401`
- [ ] Configurar copias de seguridad del volumen `postgres_data` (ahí viven
      usuarios, recordatorios y los workflows de n8n)
- [ ] Guardar `N8N_ENCRYPTION_KEY` en un gestor de contraseñas: si se pierde,
      las credenciales guardadas en n8n quedan ilegibles

---

## 8. Mejoras opcionales

Nada de esto hace falta para que funcione. Están ordenadas por relación
esfuerzo/beneficio.

- [ ] Botones inline en lugar de comandos de texto para elegir días
      (`reply_markup` ya viaja en la respuesta de la API)
- [ ] Reintento con espera creciente para entregas en estado `failed`
      (hoy quedan registradas pero no se reintentan solas)
- [ ] Pausar y reanudar un recordatorio desde el bot (`/pausar <id>`); el campo
      `active` ya existe en el modelo
- [ ] Recordatorios de una sola vez (`/recordarme en 2 horas ...`)
- [ ] Alerta si llueve: avisar solo cuando la probabilidad supere un umbral
- [ ] GitHub Actions que corra la suite en cada push
- [ ] Exportar los workflows de n8n al repo cada vez que se editen, para que el
      repo siga siendo la fuente de verdad
