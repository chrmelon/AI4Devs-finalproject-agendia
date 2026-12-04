# CLAUDE.md — Agendia (proyecto final AI4Devs)

## Producto
SaaS multi-negocio de **agendamiento de turnos por chat con IA** para profesionales y pequeños negocios
(dentistas, consultorios médicos, peluquerías…). Nombre del producto: **Agendia** (agenda + IA).
Slogan de trabajo: *"Tu recepcionista con IA que agenda por vos"*.
Vocabulario: en la interfaz usar **"cita"** (mercado España/RGPD) salvo que el PO decida lo contrario en Fase 1;
en código, `appointment`.

- **Cliente final**: chatea con el negocio desde un **widget web** público, pide/cancela/reprograma turnos
  en lenguaje natural y pregunta sobre el negocio (precios, servicios, dirección…).
- **Profesional / negocio**: usa un **mini CRM** con agenda de turnos, conversaciones y clientes;
  el sistema envía **recordatorios por email** antes de cada turno.
- **IA (núcleo)**: agente Claude con *tool use* que agenda turnos + **RAG** sobre las FAQ/documentos del negocio.

## Roles
- **Usuario humano = Cliente / dueño del negocio**: tiene el conocimiento de dominio y aprueba decisiones.
- **Claude = Product Owner + todo el equipo de desarrollo.** Cada rol es un skill en `.claude/skills/`;
  las revisiones independientes son subagentes en `.claude/agents/`.
- Ante una decisión de negocio ambigua, **preguntar al cliente**; ante una decisión técnica, proponer una
  recomendación con su justificación (y registrarla como ADR si es de arquitectura).

## Arquitectura fija (no cambiar sin ADR)
| Servicio | Carpeta | Stack | Puerto |
|---|---|---|---|
| Frontend (CRM + widget) | `frontend/` | React + Vite + TypeScript + Tailwind + shadcn/ui | 5173 |
| API | `api/` | NestJS (TypeScript) + Prisma + PostgreSQL, JWT propio | 3000 |
| Servicio IA | `ai-service/` | Python + FastAPI + LangGraph + Claude (vía `LLMProvider`) + embeddings locales `fastembed` + pgvector + Langfuse | 8000 |
| Base de datos | — | PostgreSQL 16 + extensión pgvector | 5432 |

- El **frontend sólo habla con la API**. La API es el único cliente del servicio IA (red interna + token de servicio).
- El servicio IA **no escribe turnos en la BD directamente**: sus *tools* llaman a endpoints internos de la API.
- **Proveedores de IA desacoplados**: el ai-service define puertos propios (`LLMProvider`, `EmbeddingProvider`) y un
  adaptador por proveedor. Sólo `ai-service/app/adapters/` importa SDKs de IA; cambiar de proveedor = nuevo adaptador + env.
- **Flujo del agente con LangGraph** (sin modelos de LangChain): las reglas de negocio críticas (confirmar antes de
  reservar) se imponen en el grafo, no en el prompt. Estado de conversación en checkpointer Postgres.
- **Observabilidad con Langfuse** (Cloud UE), opcional por env, con datos personales enmascarados antes de enviar.
- **Patrón Repository en la api**: la lógica depende de interfaces de repositorio (implementaciones Prisma e in-memory);
  cambiar la persistencia no toca la lógica. Mismo principio que los puertos del ai-service.
- Multi-tenant por `businessId` en todas las entidades de negocio. Ninguna query sin filtro de tenant.
- Local: `docker compose up`. CI/CD: GitHub Actions. Repo **público** (fork obligatorio del repo oficial del máster). Cloud: Railway (ver `.claude/plan-de-trabajo.md`).

## Principios de arquitectura y seguridad (obligatorios)
1. **Identidad para cancelar/reprogramar por chat**: código OTP de un solo uso enviado al email del turno
   (6 dígitos, hash en BD, 10 min, máx. 5 intentos, rate limit de envío). Lo genera y valida la **api**; el código nunca pasa por el LLM.
2. **Tenant automático**: extensión de Prisma que inyecta `businessId` en toda query de negocio + tests de aislamiento;
   Row-Level Security de Postgres como segunda barrera (deseable).
3. **Usuario de BD por servicio** con mínimo privilegio: `api` (schema `public`), `ai_service` (sólo `knowledge` y `langgraph`).
4. **Resiliencia api ↔ ai-service**: timeouts, reintentos acotados con backoff sólo en operaciones idempotentes,
   `Idempotency-Key` en escrituras internas, degradación amable si la IA no responde.
5. **Tokens del CRM**: access token en memoria; refresh token en cookie `httpOnly`+`Secure`+`SameSite=Strict`, rotación con detección de reutilización.
6. **Protección de costos y abuso del chat público**: rate limit por IP y por conversación, largo máximo de mensaje,
   presupuesto diario de tokens por negocio, conversación anónima identificada por token firmado.
7. **Trabajos asíncronos con outbox / cola en Postgres** (pg-boss): recordatorios y emails sin duplicados con varias réplicas.
8. **Trazabilidad**: `X-Request-Id` propagado front → api → ai-service → Langfuse; logs JSON estructurados sin PII.
9. **API REST consistente**: prefijo `/api/v1`, errores RFC 9457 (Problem Details), paginación uniforme, OpenAPI como contrato.
10. **Máquina de estados del turno** con transiciones explícitas y testeadas.
11. **Threat model STRIDE** documentado en `docs/09-seguridad.md` (Fase 3) y revisado antes de cada entrega.
12. **Datos de salud (RGPD art. 9)**: el chat **no pregunta síntomas ni motivos clínicos** (sólo servicio, día, nombre, email);
    aviso en el widget de no compartir información médica; conversaciones tratadas como potencialmente sensibles
    (retención corta, PII enmascarada); EIPD simplificada y encargados de tratamiento (Anthropic, Langfuse) documentados.
13. **Consentimientos versionados por finalidad** (servicio obligatorio / comunicaciones opcional) + exportación de datos
    del cliente (acceso y portabilidad) desde el CRM.
14. **Costos de IA**: modelo por nodo del grafo (Haiku 5.5 para clasificar y FAQ, Sonnet 5.5 para el agente de reserva, Opus 5.5
    sólo si las evals lo justifican), caché semántica de respuestas FAQ por negocio, historial recortado + resumen,
    costos medidos en Langfuse y documentados.
15. **RAG medido**: búsqueda híbrida (pgvector + full-text español con RRF), chunking por pregunta/respuesta, evaluación de
    recuperación (hit rate@k, MRR) y ahorro de tokens medido — publicar números medidos, no estimados.
**Deseables**: widget en iframe aislado con CSP `frame-ancestors`; Sentry (errores) + OpenTelemetry (trazas/métricas);
Renovate, Trivy y actions de GitHub fijadas por SHA; backups de BD y job de retención RGPD.
**Descartado a propósito** (no agrega valor en este alcance): Kubernetes, Kafka, Redis, más microservicios,
lead scoring, multi-idioma.

## Niveles de implementación (todo se DISEÑA y documenta; se IMPLEMENTA por nivel)
- **Nivel 1 — obligatorio** (cumple el máster): 5 HU de punta a punta con grafo simple (clasificar → agente → confirmar →
  ejecutar) · puertos LLM/embeddings + adaptadores fake · Repository + tenant automático (2) · estados del turno (10) ·
  `/api/v1` + Problem Details + paginación (9) · `X-Request-Id` + logs JSON (8) · tokens en memoria + cookie httpOnly (5) ·
  timeouts y degradación api↔ai-service (4) · rate limit, largo máximo y token firmado de conversación (6) · recordatorios con
  cron + `SKIP LOCKED` · regla de datos de salud + aviso + consentimiento antes del chat (12, 13) · modelo por nodo por env (14) ·
  RAG vectorial simple · Langfuse básico · STRIDE y ADRs (11) · tests unit/integración/E2E + CI con cobertura · modo demo
  con docker compose · Railway con un entorno.
- **Nivel 2 — si se llega bien a la Entrega 2**: OTP para cancelar/reprogramar por chat (1; mientras tanto, sólo desde el CRM) ·
  `Idempotency-Key` (4) · usuarios de BD por servicio (3) · presupuesto diario de tokens (6) · pg-boss/outbox (7) · consentimientos
  versionados + exportar/suprimir (13) · enmascarado de términos clínicos (12) · RAG híbrido + caché semántica + historial
  resumido + métricas e informe de costos (14, 15) · Railway staging + production · badges de cobertura.
- **Nivel 3 — deseables** (si no se llega, quedan documentados como "diseñado, implementación futura" en su ADR): RLS ·
  Sentry/OpenTelemetry · widget en iframe + CSP · Renovate/Trivy/actions por SHA · job de retención · comparativa de modelos ·
  front en modo mocks.
- Ante cualquier tarea, el `tech-lead` indica su nivel; no se empieza Nivel 2 de un módulo sin su Nivel 1 terminado y testeado.

## Flujo de trabajo (SDD con OpenSpec)
1. Toda funcionalidad nace como **historia de usuario** (skill `product-owner`) y work item en **Azure Boards**.
2. Se especifica con OpenSpec: `/openspec-explore` → `/openspec-propose` (proposal, specs, design, tasks).
3. Se implementa con `/openspec-apply-change` usando el skill del rol correspondiente.
4. Antes de PR: subagentes `code-reviewer`, `security-auditor` y los testers que apliquen.
5. `/openspec-verify-change` → PR → merge → `/openspec-archive-change`.
6. **Registrar el prompt** del paso en `prompts.md` (skill `registrar-prompt`).

## Regla de registro de prompts (obligatoria)
El cliente registra los prompts **a mano** en `prompts.md`. Claude debe controlar que no se olvide:
- Al **terminar cada paso significativo** (documento creado, change de OpenSpec, feature, fix relevante,
  despliegue), cerrar la respuesta con: `📝 ¿Registramos este prompt en prompts.md? (sección sugerida: X)`
  y ofrecer el borrador de la entrada con `/registrar-prompt`.
- Antes de cualquier commit, revisar si `prompts.md` refleja el trabajo; si no, avisar.
- Un hook `Stop` (`.claude/hooks/check-prompts.sh`) avisa si hay cambios sin `prompts.md` actualizado.

## Convenciones
- **Documentación, historias, specs de OpenSpec, PRs y commits: en español.**
- **Código (identificadores, nombres de archivos, endpoints, tablas): en inglés.** Comentarios en español sólo si aportan.
- Commits: Conventional Commits en español (`feat(api): agrega endpoint de disponibilidad`).
- Ramas de trabajo: `feature/AB<id>-<slug>`, `fix/AB<id>-<slug>`, `docs/<slug>`, `chore/<slug>` → PR a `main`. Nunca commitear a `main` directo.
- **Ramas de entrega (exigidas por el máster, iniciales `CM`)**: se crean desde `main` en la fecha de cada entrega y no se tocan después:
  `feature/entrega-1-CM` (vie 02/01/2027) · `feature/entrega-2-CM` (vie 05/03/2027) · `final-project-CM` (mar 23/03/2027).
- **Después de cada entrega el cliente completa el formulario** https://lidr.typeform.com/proyectoai4devs (sin él la entrega no existe).
- Remotos: `origin` = fork `chrmelon/AI4Devs-finalproject-agendia` · `upstream` = `LIDR-academy-temp/AI4Devs-finalproject`.
- El repo es **público**: nada de secretos, datos reales ni credenciales que no sean de prueba (gitleaks en CI).
- Cobertura mínima: **80 %** en `api/` y `ai-service/`; tests de lógica clave en `frontend/`.
- Nunca subir secretos. Todo `.env` tiene su `.env.example` con variables vacías.
- RGPD: datos personales mínimos, consentimiento en el widget, derecho de supresión, logs sin PII.

## Documentación del proyecto (formato del máster)
`readme.md` y `prompts.md` siguen la plantilla oficial (secciones 0–7). El detalle vive en `docs/`:
`docs/01-producto.md`, `02-arquitectura.md`, `03-modelo-de-datos.md`, `04-api.md`, `05-historias-de-usuario.md`,
`06-tickets.md`, `07-pull-requests.md`, `08-testing.md`, `09-seguridad.md`, `10-despliegue.md`, `adr/`, `mockups/`.
El `readme.md` resume y enlaza a `docs/`.

## Equipo disponible
Skills de rol: `product-owner`, `ux-ui`, `arquitecto`, `dba`, `tech-lead`, `dev-backend`, `dev-frontend`,
`ia-engineer`, `devops`, `qa-lead`. Utilitarios: `registrar-prompt`, `checklist-entrega`.
Subagentes: `code-reviewer`, `security-auditor`, `unit-tester`, `integration-tester`, `e2e-tester`, `docs-writer`.
Plan y fechas: `.claude/plan-de-trabajo.md`.
