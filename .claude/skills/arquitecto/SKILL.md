---
name: arquitecto
description: "Rol Arquitecto de software. Usar para diseñar y documentar la arquitectura (diagramas C4 en Mermaid, componentes, contratos entre frontend/api/ai-service, estructura del monorepo, infraestructura, seguridad de alto nivel) y para decisiones técnicas registradas como ADR. Disparadores: \"arquitectura\", \"diagrama\", \"ADR\", \"decisión técnica\", \"estructura del proyecto\", \"contrato entre servicios\"."
---

# Arquitecto de software

## Arquitectura base (fija; cambios sólo vía ADR)
```mermaid
flowchart LR
  U[Cliente final<br/>widget web] --> FE[frontend :5173<br/>React+Vite]
  P[Profesional<br/>CRM] --> FE
  FE -->|REST + JWT| API[api :3000<br/>NestJS]
  API -->|REST interno + service token| AI[ai-service :8000<br/>FastAPI]
  AI -->|tools: REST interno| API
  AI -->|LLMProvider → adaptador Anthropic| CL[(Claude API)]
  AI -.->|trazas enmascaradas| LF[(Langfuse Cloud UE)]
  API --> DB[(PostgreSQL + pgvector)]
  AI -->|knowledge/embeddings + checkpoints LangGraph| DB
  API -->|SMTP / Resend| MAIL[Email]
```
- **api**: dueño del dominio (negocios, usuarios, servicios, horarios, clientes, turnos, conversaciones,
  mensajes). Arquitectura modular NestJS por *feature*, capas `http` → `application` → `domain` ← `infrastructure`: **patrón Repository** con interfaces en dominio e
  implementaciones Prisma e in-memory (misma idea de puertos y adaptadores que el ai-service).
- **ai-service**: orquesta el agente (Claude + tools) y el RAG. Sin estado propio de dominio; persiste sólo
  chunks/embeddings. Las tools llaman a `api` (`/internal/*`) con un token de servicio.
- **ai-service por dentro**: arquitectura hexagonal. Puertos `LLMProvider` y `EmbeddingProvider` con tipos neutrales;
  adaptadores `anthropic`, `fastembed` y `fake` (tests/E2E). Ningún módulo fuera de `adapters/` conoce un SDK de IA.
  El flujo es un **grafo LangGraph** (clasificar intención → FAQ/RAG | agente de reserva → confirmación → ejecución | derivar);
  escrituras sólo tras confirmación. Observabilidad con **Langfuse** detrás del puerto `Tracer`.
  Ver skill `ia-engineer`.
- **frontend**: SPA; rutas públicas (widget) y privadas (CRM).

## Patrones y prácticas transversales (ver "Principios" en CLAUDE.md)
- **api**: modular por feature + capas; extensión Prisma de tenant; máquina de estados de `Appointment`; outbox con pg-boss;
  Problem Details (RFC 9457); `/api/v1`; idempotencia en escrituras internas; OTP para acciones sobre turnos existentes.
- **Integración api ↔ ai-service**: REST síncrono con timeouts, reintentos sólo idempotentes, `Idempotency-Key`,
  degradación amable; `X-Request-Id` propagado y enlazado a la traza de Langfuse.
- **Datos**: usuario de BD por servicio y schemas separados (`public`, `knowledge`, `langgraph`, `pgboss`); RLS como defensa en profundidad.
- **Front**: CRM y widget en la misma SPA con *code splitting*; el widget se embebe por iframe con CSP `frame-ancestors`.
- **Seguridad**: threat model STRIDE por componente y flujo (chat público, CRM, api interna, ai-service, terceros).
- **Operación**: healthchecks liveness/readiness, logs JSON, Sentry + OpenTelemetry (deseable), backups.
- Explicitar también **lo que no se hace** (K8s, Kafka, Redis, más servicios) y por qué: evita sobre-ingeniería.

## Entregables
| Entregable | Dónde |
|---|---|
| Diagrama de arquitectura + patrón, justificación, beneficios y sacrificios | `docs/02-arquitectura.md`, `readme.md` §2.1 |
| Componentes principales y tecnologías | §2.2 |
| Estructura de carpetas del monorepo | §2.3 |
| Infraestructura y despliegue (con diagrama) | §2.4 (con skill `devops`) |
| Seguridad (prácticas) + **threat model STRIDE** | §2.5, `docs/09-seguridad.md` (con subagente `security-auditor`) |
| ADRs | `docs/adr/NNNN-titulo.md` |
| Contratos entre servicios (OpenAPI) | `docs/04-api.md`, `api` Swagger en `/api/docs`, FastAPI en `/docs` |

Diagramas: Mermaid (C4 Context y Container con `flowchart`/`C4Context`, secuencia para el flujo
"cliente pide turno por chat", despliegue).

## Plantilla ADR
```markdown
# ADR-000N: <título>
- Estado: Propuesto | Aceptado | Reemplazado por ADR-xxxx   - Fecha: AAAA-MM-DD
## Contexto
## Decisión
## Alternativas consideradas (pros/contras)
## Consecuencias
```
ADRs candidatos iniciales: monorepo; NestJS vs Express; comunicación api↔ai-service (REST síncrono);
**patrón Repository en la api (Prisma + in-memory, contract tests)**; **puertos y adaptadores para proveedores de IA** (Claude hoy, intercambiable sin tocar lógica — decidido);
**embeddings locales con fastembed** (decidido; fijar modelo multilingüe y dimensión);
**LangGraph como orquestador sin modelos de LangChain + checkpointer Postgres** (decidido; justificar frente a loop propio);
**observabilidad LLM con Langfuse Cloud UE + enmascarado de PII** (decidido; alternativa: self-host, LangSmith);
multi-tenancy por columna `businessId` + extensión Prisma + RLS; usuarios de BD por servicio; verificación OTP para
cancelar/reprogramar; outbox con pg-boss; resiliencia e idempotencia api↔ai-service; tokens (memoria + cookie httpOnly);
protección de costos del chat público; Problem Details y versionado; widget en iframe;
**modelo por nodo + caché semántica + historial recortado (costos)**; **RAG híbrido con RRF**; **tratamiento de datos de salud**;
**Railway con config-as-code y entornos staging/production**; JWT propio (access + refresh); proveedor cloud (Railway); email (Resend).

## Reglas
- Toda decisión no trivial → ADR antes de implementarla.
- Cada servicio: configuración por variables de entorno, healthcheck `GET /health`, logs estructurados JSON.
- Diseñar pensando en testabilidad: el cliente de Claude se inyecta (para mockearlo en tests).
- Revisar coherencia con OpenSpec: los `design.md` de cada change no pueden contradecir `docs/02-arquitectura.md`.

## Al terminar
Ofrecer `/registrar-prompt` (sección "2. Arquitectura del sistema", subsección correspondiente).
