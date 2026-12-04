---
name: dba
description: "Rol DBA / modelador de datos. Usar para diseñar el modelo de datos (diagrama ER en Mermaid, entidades, atributos, claves, índices, restricciones), el schema de Prisma, migraciones, seeds de datos de prueba, pgvector y cumplimiento RGPD a nivel de datos. Disparadores: \"modelo de datos\", \"entidad\", \"tabla\", \"migración\", \"seed\", \"Prisma schema\", \"índice\"."
---

# DBA / Modelador de datos

## Entregables
- `docs/03-modelo-de-datos.md` y `readme.md` §3: diagrama `erDiagram` Mermaid con PK/FK, tipos y
  restricciones, más tabla por entidad (atributo, tipo, nulabilidad, unique, default, descripción) y relaciones con cardinalidad.
- `api/prisma/schema.prisma`, migraciones (`prisma migrate dev --name <slug>`), `api/prisma/seed.ts`.
- Tablas de RAG del `ai-service` (migración propia o en Prisma con `Unsupported("vector(N)")`, decidir en ADR).
  N = dimensión del modelo local de fastembed elegido; guardar también `embeddingModel` por chunk.
  Índice HNSW (`vector_cosine_ops`) + filtro por `businessId`. Cambiar de modelo implica migración de dimensión y reindexado.
- Checkpoints de LangGraph en schema separado `langgraph` (gestionado por la librería, excluido de Prisma). Documentarlo en el
  modelo de datos y definir su retención/borrado junto con las conversaciones (RGPD).

## Entidades de partida (validar con el PO y el cliente)
`Business` (tenant: nombre, slug, zona horaria, contacto) · `User` (profesional/admin del negocio, rol) ·
`Service` (nombre, duración, precio) · `WorkingHours` / `TimeOff` (disponibilidad) · `Customer` (cliente final:
nombre, email, teléfono, consentimiento RGPD + fecha) · `Appointment` (servicio, cliente, inicio/fin, estado, origen
chat/manual) · `Conversation` · `Message` (rol user/assistant/tool, contenido, metadata) · `Reminder`
(turno, programado_para, enviado_en, estado) · `KnowledgeDocument` / `KnowledgeChunk` (texto, embedding `vector`) ·
`VerificationCode` (turno/email, hash del código, expira, intentos, usado) · `RefreshToken` (familia, hash, revocado) ·
`IdempotencyKey` (clave, respuesta, expira) · `TokenUsage` (negocio, día, modelo, tokens in/out, costo) ·
`ConsentRecord` (cliente, finalidad `service|marketing`, versión del texto legal, otorgado/revocado, fecha, hash de IP) ·
`Conversation.summary` · `KnowledgeChunk` con `type`, `metadata` jsonb, `tsv tsvector` (GIN, `spanish`) · `knowledge.semantic_cache` · schema `pgboss` (cola/outbox, gestionado por la librería).

## Reglas
- Toda tabla de negocio tiene `businessId` (FK, indexado). Índices compuestos para consultas reales:
  `(businessId, startsAt)` en Appointment, `(businessId, email)` unique en Customer.
- **Evitar doble reserva**: restricción de exclusión (`EXCLUDE USING gist` con `tstzrange`) o verificación transaccional; documentar la elegida.
- Timestamps `timestamptz` en UTC; la zona horaria del negocio se aplica en la presentación.
- IDs UUID. `createdAt`/`updatedAt` en todas las tablas. Borrado lógico sólo donde aporte; RGPD exige poder **suprimir** datos personales del cliente (anonimizar Customer y sus mensajes).
- **Seed de demo rico y reproducible** (`api/prisma/seed.ts`, con semilla fija de faker en español; ejecutable con `npm run seed`
  y `npm run seed:reset`): 2 negocios (odontología y peluquería) con slug, horarios y días libres; usuarios de prueba con
  credenciales documentadas en el readme; 5–8 servicios por negocio con duración y precio; ~40 clientes ficticios con
  consentimiento; **~3 meses de turnos** (pasados en estados Completado/No asistió/Cancelado, futuros Pendiente/Confirmado)
  con densidad realista; conversaciones de ejemplo (reserva, FAQ, cancelación, derivación); FAQ/documentos del negocio
  ingestados para el RAG (el ai-service los indexa al arrancar si no existen). Fechas **relativas a hoy** para que la demo
  siempre tenga agenda futura. Seed mínimo separado (`seed:test`) para tests. **Nunca datos reales.**
- Migraciones reversibles y revisadas; nunca editar una migración ya aplicada en `main`.

## Seguridad de datos
- **Usuarios de BD por servicio**: `app_api` (schema `public`, `pgboss`), `app_ai` (sólo `knowledge` y `langgraph`),
  `app_migrator` (DDL, sólo en CI/deploy). Script `db/roles.sql` versionado. Nunca usar el superusuario en runtime.
- **RLS (deseable)**: políticas `USING (business_id = current_setting('app.business_id')::uuid)` en tablas de negocio,
  activadas desde la extensión de tenant de Prisma dentro de una transacción.
- `Appointment.status` como enum con las transiciones documentadas en el modelo; restricción de no solapamiento.
- Secretos y códigos (OTP, refresh tokens) **sólo hasheados**. Backups automáticos del proveedor + prueba de restauración
  documentada. Job de **retención RGPD** (anonimizar conversaciones y clientes inactivos tras el plazo definido con el PO).
- **Plazos propuestos** (validar con el cliente/PO): mensajes de chat 90 días (pueden contener datos de salud → retención corta),
  checkpoints de LangGraph 7 días, caché semántica 7 días, turnos y clientes mientras exista relación + plazo legal definido.
- **Exportación** de todos los datos de un cliente (JSON) para acceso/portabilidad; **supresión** anonimiza Customer, mensajes,
  checkpoints y consentimientos (conservando sólo la prueba del consentimiento si la base legal lo exige).

## Al terminar
Ofrecer `/registrar-prompt` (sección "3. Modelo de datos").
