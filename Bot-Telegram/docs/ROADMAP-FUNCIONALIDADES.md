# Roadmap de funcionalidades del bot

Qué se le puede agregar al bot, con dónde tocarlo. Marca la casilla al
terminar cada una.

Esfuerzo: **S** = una tarde · **M** = un par de días · **L** = una semana.

---

## Si solo vas a hacer cinco

Estas cinco son las que más cambian la experiencia por lo poco que cuestan:

- [ ] Botones inline para elegir días y horas (§3)
- [ ] Pausar y reanudar un recordatorio (§2)
- [ ] Botón "hecho" con racha de cumplimiento (§2)
- [ ] Compartir ubicación de Telegram en vez de escribir la ciudad (§1)
- [ ] Endpoint genérico de notificación para cualquier workflow de n8n (§5)

---

## 1. Clima

- [ ] **Pronóstico por horas** — `/horas` con las próximas 12 h. **S**
      Open-Meteo ya lo expone con `hourly=temperature_2m,weather_code`.
      Toca `WeatherService#forecast` y `WeatherReport`.

- [ ] **Alerta de lluvia** — avisar solo cuando la probabilidad supere un
      umbral: `/alertalluvia 70`. **M**
      Es un `Reminder` de tipo nuevo (`kind: "rain_alert"`) que en
      `DispatchService#render` consulta el pronóstico y **no genera entrega**
      si no se cumple la condición.

- [ ] **Compartir ubicación de Telegram** — que el usuario mande su ubicación
      en vez de escribir la ciudad. **S**
      `TelegramUpdateProcessor` ya recibe el mensaje completo: leer
      `message["location"]["latitude"/"longitude"]` y saltarse el geocoding.

- [ ] **Varias ciudades guardadas** — `/ciudades` con favoritos, y
      `/clima casa` / `/clima oficina`. **M**
      Modelo nuevo `SavedPlace` (bot_user, alias, lat, lon, timezone).

- [ ] **Índice UV y calidad del aire** — Open-Meteo tiene una API de calidad
      del aire, también sin API key. **S**

- [ ] **Aviso de temperatura extrema** — mensaje automático si la máxima del
      día supera o baja de un umbral configurable. **S**
      Mismo patrón que la alerta de lluvia.

---

## 2. Recordatorios y rutinas

- [ ] **Pausar y reanudar** — `/pausar 3` y `/reanudar 3`. **S**
      El campo `active` ya existe en `Reminder` y `refresh_next_run_at` ya
      limpia `next_run_at` al desactivar. Es solo cablear los comandos.

- [ ] **Botón "hecho" con racha** — cada entrega llega con un botón; al
      tocarlo se registra el cumplimiento y el bot lleva la cuenta
      ("llevas 6 días seguidos"). **M**
      Requiere manejar `callback_query` en `TelegramUpdateProcessor` y un
      campo de estado en `Delivery` (`acknowledged_at`).

- [ ] **Posponer** — botón "posponer 10 min" en el mensaje entregado. **M**
      Depende de `callback_query`, igual que el anterior.

- [ ] **Recordatorio de una sola vez** — `/recordarme en 2 horas sacar la
      ropa` o `/recordarme mañana 9am llamar al banco`. **M**
      `Reminder` con `days_of_week` vacío y una fecha concreta; hay que
      permitir que `NextRunCalculator` devuelva una fecha única y que el
      recordatorio se desactive tras dispararse.

- [ ] **Editar sin borrar** — `/editar 3 hora 08:00`, `/editar 3 dias L-V`. **S**
      Reusa `ScheduleArgumentParser`.

- [ ] **Fechas anuales** — cumpleaños y aniversarios: `/anual 15/03 Cumple de
      mamá`. **M**
      Necesita un `kind` nuevo y una variante del cálculo de próxima fecha.

- [ ] **Listas de rutina** — un recordatorio con varios ítems que llegan como
      checklist ("rutina de mañana: estirar, agua, vitaminas"). **M**

- [ ] **Límite por usuario** — tope de recordatorios activos para que nadie
      llene la cola. **S**
      Validación en `Reminder`.

---

## 3. Experiencia en Telegram

- [ ] **Botones inline para días y horas** — elegir con toques en vez de
      escribir `L-V`. **M**
      La respuesta de `/api/v1/telegram/updates` ya lleva `parse_mode`; hay
      que agregarle `reply_markup` y que el workflow de n8n lo reenvíe.
      Es el cambio que más reduce la fricción del bot.

- [ ] **Manejar `callback_query`** — base técnica de los botones, el "hecho" y
      el "posponer". **M**
      Hoy `TelegramUpdateProcessor#call` solo mira `message` y
      `edited_message`.

- [ ] **Menú persistente** — teclado fijo con las acciones más usadas. **S**

- [ ] **Escape correcto de MarkdownV2** — hoy se usa `Markdown` clásico; si un
      usuario escribe un `_` o `*` en el texto de su recordatorio, Telegram
      puede rechazar el mensaje. **S**
      Es un bug latente: vale la pena antes que las funciones nuevas.

- [ ] **Soporte de grupos** — recordatorios compartidos en un chat grupal. **M**
      `CommandParser` ya limpia el `@NombreBot` de los comandos, así que la
      mitad del camino está hecha. Falta separar identidad de usuario de
      identidad de chat en `BotUser`.

- [ ] **Multiidioma** — `/idioma en`. **M**
      El campo `locale` ya existe en `BotUser` y todos los textos están
      centralizados en `BotMessages`, así que es mover las cadenas a
      `config/locales`.

---

## 4. Panel de administración

- [ ] **Difusión** — mandar un aviso a todos los usuarios desde el panel. **S**
      Crear `Delivery` sueltas; hoy `Delivery` exige `reminder`, así que hay
      que permitir entregas sin recordatorio.

- [ ] **Métricas** — usuarios activos por semana, entregas por día, tasa de
      fallo. **M**

- [ ] **Buscar usuario** — por username o ciudad. **S**

- [ ] **Exportar entregas a CSV**. **S**

---

## 5. Aprovechar n8n de verdad

Aquí es donde el stack elegido paga. Todo esto son workflows nuevos, sin tocar
Rails salvo el primer punto.

- [ ] **Endpoint genérico de notificación** — `POST /api/v1/notify` con
      `{telegram_id, text}` para que cualquier workflow de n8n le escriba al
      usuario. **S**
      Con esto, cada integración siguiente es solo un workflow.

- [ ] **Agenda del día desde Google Calendar** — los eventos de hoy en el
      mensaje de la mañana. **M**

- [ ] **Resumen matutino único** — clima + agenda + pendientes en un solo
      mensaje, en vez de tres. **M**

- [ ] **Avisos de correo importante** — filtro en Gmail que dispara un mensaje. **S**

- [ ] **RSS o novedades** — un feed que llega al chat cuando publica. **S**

- [ ] **Recibir de vuelta** — que el bot cree tareas en Notion, Todoist o una
      hoja de cálculo desde Telegram. **M**

---

## 6. Robustez

- [ ] **Reintentos con espera creciente** — hoy una entrega `failed` queda
      registrada pero no se reintenta sola. **M**
      `Delivery` ya guarda `attempts`; falta un `retry_after` y que
      `DispatchService#collect` lo respete.

- [ ] **Respetar el límite de Telegram** — 30 mensajes por segundo. Con pocos
      usuarios no molesta; con cientos, sí. **M**

- [ ] **Vigilante del despachador** — avisar al admin si el cron de n8n deja de
      correr. **S**
      Un workflow que revisa `/up` y la antigüedad de la última entrega.

- [ ] **Purga de entregas viejas** — borrar las de más de N meses. **S**

- [ ] **CI en GitHub Actions** — correr la suite en cada push. **S**
      El comando ya está documentado en el README.

---

## Notas de diseño

Dos cosas que conviene mantener al agregar funciones:

**La lógica va en Rails, no en n8n.** Es lo que permite que haya 76 tests
cubriendo el comportamiento del bot. Un workflow de n8n nuevo debería limitarse
a llamar a un endpoint y reenviar lo que devuelve.

**Los comandos nuevos se agregan en tres lugares:** el `case` de
`TelegramUpdateProcessor#route`, su texto en `BotMessages`, y la lista de
`/setcommands` en BotFather (está en
[PROXIMOS-PASOS.md](PROXIMOS-PASOS.md#2-crear-el-bot-en-telegram)).
