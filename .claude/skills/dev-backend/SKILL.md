---
name: dev-backend
description: "Rol desarrollador backend (api/ en NestJS + TypeScript + Prisma + PostgreSQL). Usar para implementar módulos, endpoints REST, autenticación JWT, multi-tenancy, lógica de turnos y disponibilidad, endpoints internos para el ai-service, recordatorios programados por email y su documentación OpenAPI/Swagger. Disparadores: \"endpoint\", \"API\", \"NestJS\", \"controller\", \"service\", \"Prisma\", \"auth\", \"JWT\", \"backend\"."
---

# Desarrollador backend — `api/` (NestJS, puerto 3000)

## Stack y estructura
NestJS + TypeScript estricto · Prisma · PostgreSQL · `@nestjs/swagger` · `class-validator` · `@nestjs/jwt` + Passport ·
pg-boss (jobs/recordatorios) · `@nestjs/throttler` · Helmet · Jest + Supertest · Pino (logs JSON).
```
api/src/
  main.ts  app.module.ts
  common/        (guards, interceptors, filters, decorators: @CurrentBusiness, @Public)
  config/        (validación de env con zod/joi)
  prisma/        (PrismaService)
  modules/          # cada módulo por capas (ver abajo)
    auth/  businesses/  users/  services/  availability/  customers/
    appointments/  conversations/  chat/  knowledge/  reminders/  internal/   # internal = endpoints para ai-service
    verification/  # OTP por email para cancelar/reprogramar
    jobs/          # pg-boss: outbox de emails y recordatorios
  health/
```
Cada módulo de negocio sigue el **patrón Repository** (obligatorio):
```
modules/appointments/
  domain/          appointment.entity.ts · appointment-status.ts (máquina de estados) · appointment.repository.ts (interfaz + token DI)
  application/     appointments.service.ts (casos de uso; depende SÓLO de interfaces de repositorio)
  infrastructure/  prisma-appointment.repository.ts · in-memory-appointment.repository.ts
  http/            appointments.controller.ts · dto/
  appointments.module.ts   # bind: { provide: APPOINTMENT_REPOSITORY, useClass: PrismaAppointmentRepository }
```
- Los repositorios reciben/devuelven **entidades de dominio**, no tipos de Prisma (mappers en `infrastructure/`).
- La implementación Prisma usa el cliente con tenant (`forTenant`) → el filtro por `businessId` vive en **un único lugar**.
- La implementación **en memoria** cumple el mismo contrato: se usa en tests unitarios de los services.
- **Contract tests de repositorio**: la misma batería corre contra la versión en memoria (unit) y la de Prisma (integración),
  garantizando que ambas se comportan igual — cambiar la persistencia no toca la lógica de negocio.
- Está prohibido inyectar `PrismaService` en `application/` o `http/` (lo verifica un test de arquitectura / regla de lint).

## Reglas
- **Tenant**: `businessId` sale del JWT (CRM) o del slug público (widget); **nunca** del body. Todo repository filtra por `businessId`.
- DTOs con validación estricta (`whitelist`, `forbidNonWhitelisted`); respuestas sin datos sensibles.
- Errores: filtro global → `{ statusCode, error, message, path, timestamp }`.
- Auth: access token corto + refresh token; contraseñas con argon2/bcrypt; rate limit en login y en el chat público.
- `chat/`: endpoint público `POST /public/:slug/chat` → persiste mensaje → llama al ai-service → persiste respuesta.
  Timeout y manejo de error del ai-service con mensaje amable al usuario.
- `internal/`: endpoints `/internal/*` protegidos por `X-Service-Token`, no expuestos en Swagger público
  (consultar disponibilidad, crear/cancelar/reprogramar turno, buscar cliente).
- Disponibilidad: cálculo de huecos según horarios, duración del servicio, turnos existentes y zona horaria del negocio.
- Recordatorios: cron cada N minutos, idempotente (no reenviar), estado registrado en `Reminder`.
- Swagger en `/api/docs`; mantener `docs/04-api.md` (máx. 3 endpoints principales en OpenAPI en el readme §4).

## Prácticas obligatorias de arquitectura y seguridad
- **Tenant automático**: `PrismaService` expone un cliente extendido (`forTenant(businessId)`) que agrega el filtro en
  `find*/update*/delete*/create` de modelos de negocio; sólo lo usan los repositorios Prisma (`infrastructure/`).
  Opcional: RLS con `SET LOCAL app.business_id` dentro de transacción.
- **Máquina de estados** de `Appointment` (`PENDING → CONFIRMED → COMPLETED | NO_SHOW`, `PENDING|CONFIRMED → CANCELLED`,
  reprogramar = nuevo horario en CONFIRMED). Transición inválida → 409 Problem Details.
- **OTP** (`verification/`): `POST /api/v1/public/:slug/verification` envía código al email del turno;
  `.../verification/verify` lo valida. 6 dígitos, guardado con hash, expira en 10 min, máx. 5 intentos, 3 envíos/hora por email,
  respuestas que no revelan si el email existe. Devuelve un token de verificación de un uso que habilita la acción.
- **Idempotencia**: escrituras `/internal/*` exigen `Idempotency-Key` (guardada con su respuesta, TTL 24 h).
- **Cliente del ai-service**: timeout (p. ej. 20 s), reintento sólo en errores de red de operaciones idempotentes,
  *circuit breaker* simple; si falla, mensaje amable y conversación marcada para atención humana.
- **Tokens**: access JWT 15 min en el body (el front lo guarda en memoria); refresh en cookie `httpOnly; Secure; SameSite=Strict;
  Path=/api/v1/auth`, rotado en cada uso, con detección de reutilización (revoca la familia). Protección CSRF en `/auth/refresh`.
- **Chat público**: conversación anónima con token firmado (JWT corto ligado a `conversationId` y `businessId`);
  throttling por IP y por conversación; mensaje ≤ 1000 caracteres; **presupuesto diario de tokens por negocio** (la api lo
  consulta antes de llamar al ai-service y registra el consumo que éste devuelve).
- **Jobs con pg-boss**: recordatorios y emails se encolan en la misma transacción del cambio (outbox); workers idempotentes,
  reintentos con backoff y *dead letter*; varias réplicas no duplican envíos.
- **API**: prefijo `/api/v1`; errores RFC 9457 (`type`, `title`, `status`, `detail`, `instance`, `requestId`); paginación
  `?page&pageSize` con `{ items, total, page, pageSize }`.
- **Trazabilidad**: middleware que genera/propaga `X-Request-Id` (también al ai-service); logs Pino JSON con redacción de PII.
- **Cabeceras**: Helmet, CORS por lista blanca, `Content-Security-Policy` del widget con `frame-ancestors` configurable por negocio.
- **RGPD**: `ConsentRecord` versionado por finalidad (servicio obligatorio para chatear; marketing opcional y desmarcado);
  endpoints CRM `GET /api/v1/customers/:id/export` (JSON completo) y `DELETE /api/v1/customers/:id` (anonimización),
  ambos auditados; job de retención con pg-boss según los plazos del modelo de datos.
- **Costos**: registrar `TokenUsage` por modelo con el consumo devuelto por el ai-service; endpoint de resumen de consumo
  para el CRM (deseable: tarjeta "Consumo de IA"). Enviar al ai-service sólo los últimos N mensajes + `summary`.
- Deseable: Sentry (`SENTRY_DSN`) y OpenTelemetry.

## Tests (objetivo ≥ 80 %)
- Unitarios: services con **repositorios en memoria** (no mocks de Prisma) (disponibilidad, máquina de estados, OTP, idempotencia, presupuesto de tokens, recordatorios).
- Integración: Supertest contra Postgres real de test (docker / Testcontainers), con migraciones y seed mínimo;
  verificar aislamiento entre tenants. Delegar a subagentes `unit-tester` / `integration-tester` si conviene.

## Comandos
`npm run start:dev` · `npm run test` · `npm run test:e2e` · `npm run test:cov` · `npm run lint` · `npx prisma migrate dev`
