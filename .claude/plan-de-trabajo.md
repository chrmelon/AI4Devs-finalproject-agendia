# Plan de trabajo — Agendia (proyecto final AI4Devs)

> Documento interno de planificación (equipo Claude + cliente). Fechas reales del máster.
> Hoy: 2026-12-03.

## Decisiones ya tomadas con el cliente
| Tema | Decisión |
|---|---|
| Nombre | **Agendia** (agenda + IA) |
| Producto | Chatbot de turnos con IA + mini CRM, SaaS multi-negocio (dentistas, consultorios, peluquerías…) |
| Usuarios | Cliente final (widget de chat) · Profesional/negocio (CRM) |
| IA (núcleo) | Agente Claude con tool use que agenda/cancela/reprograma + RAG de FAQ del negocio |
| Proveedor LLM | Claude, detrás de interfaz propia `LLMProvider` (adaptador por proveedor; se cambia por env sin tocar lógica) |
| Embeddings | Locales con `fastembed` (multilingüe, sin API key), detrás de `EmbeddingProvider` |
| Orquestación IA | LangGraph (sin modelos de LangChain), checkpointer Postgres; confirmación de reserva impuesta por el grafo |
| Observabilidad | Langfuse Cloud región UE, opcional por env, PII enmascarada |
| Cancelar/reprogramar por chat | Verificación con OTP por email (opción a) |
| Persistencia en la api | Patrón Repository obligatorio (Prisma + in-memory, contract tests) |
| Modo demo | `docker compose up` sin API keys (IA simulada) + seed rico (~3 meses); front con `VITE_USE_MOCKS` |
| Cobertura | Reportes en cada PR (comentario + artefactos) y badges en el readme |
| Modelos por nodo | Haiku 5.5 (clasificar, FAQ, resumen) · Sonnet 5.5 (agente de reserva) · Opus 5.5 sólo si las evals lo justifican |
| Costos | Caché semántica FAQ, historial recortado + resumen, costos medidos en Langfuse e informe en docs |
| RAG | Híbrido (pgvector + full-text español, RRF), chunk por pregunta/respuesta, hit rate@k/MRR y ahorro de tokens medidos |
| Datos de salud | El chat no pregunta síntomas ni motivos; aviso en widget; retención corta; EIPD simplificada |
| RGPD | Consentimientos versionados por finalidad, exportar/suprimir datos desde el CRM |
| Infra | `railway.toml` por servicio; entornos staging (push a main) y production (tag) |
| Fuera de alcance | Lead scoring, multi-idioma |
| Arquitectura y seguridad | 11 principios + deseables de `CLAUDE.md` (tenant automático, usuarios de BD por servicio, idempotencia, tokens httpOnly, protección de costos, outbox pg-boss, X-Request-Id, /api/v1 + RFC 9457, máquina de estados, STRIDE) |
| Canal de chat | Widget web propio (React) |
| Recordatorios | Email (Mailpit local, Resend en cloud) |
| Idioma / normativa | Español · RGPD |
| Stack | React+Vite+TS+Tailwind+shadcn (5173) · NestJS+Prisma (3000) · FastAPI+Claude (8000) · PostgreSQL+pgvector |
| Comunicación | Front → API → ai-service (el front nunca llama a la IA) |
| Auth | JWT propio (access + refresh) |
| Repo / CI | Fork **público** `chrmelon/AI4Devs-finalproject-agendia` de `LIDR-academy-temp/AI4Devs-finalproject` + GitHub Actions |
| Ramas de entrega | `feature/entrega-1-CM` · `feature/entrega-2-CM` · `final-project-CM` (desde `main` en cada fecha) |
| Cloud | Railway (recomendado; alternativa Render) |
| SDD | OpenSpec 1.17 (`/openspec-*` skills) |
| Gestión | Azure Boards (proceso Agile) |
| Mockups | HTML navegable (sin Figma) |
| Idioma de artefactos | Docs, specs, commits y PRs en español; código en inglés |
| Cobertura | ≥ 80 % api y ai-service |

## Propuesta de alcance (a validar en Fase 1 con el skill `product-owner`)
**Must-have (5)**
1. **HU-01 Agendar turno por chat con IA** — el cliente final pide, el agente consulta disponibilidad, confirma y
   reserva; también cancela/reprograma. *(flujo E2E principal)*
2. **HU-02 Responder consultas del negocio (RAG)** — precios, servicios, dirección, políticas desde FAQ/documentos cargados.
3. **HU-03 Agenda de turnos en el CRM** — el profesional ve (día/semana), crea, cancela y cambia estado de turnos;
   configura servicios y horarios. *(incluye registro/login del negocio como habilitador)*
4. **HU-04 Conversaciones y clientes en el CRM** — bandeja de chats con historial y ficha de cliente.
5. **HU-05 Recordatorio de turno por email** — envío automático N horas antes, sin duplicados.

**Should-have (1–2)**: resumen automático de cada conversación con IA en el CRM · derivación a humano.
**Fuera de alcance**: WhatsApp/SMS, pagos, multi-idioma, app móvil, multi-profesional por agenda (si no entra).

## Dedicación y niveles
| Período | Dedicación | Horas | Objetivo |
|---|---|---|---|
| 03 dic → 02 ene | 6 h/sem | ~22 h | Entrega 1 completa |
| 05 ene → 05 mar | 9 h/sem | ~80 h | Nivel 1 completo + parte de Nivel 2 |
| 06 mar → 23 mar | 10 h/sem | ~25 h | Resto de Nivel 2, E2E, hardening, deploy, video |
| **Total** | **~8 h/sem** | **~127 h** | Niveles 1 y 2 con ~15 % de margen |
Mínimo viable: 6 h/sem (≈ 95 h) → sólo Nivel 1. Para Nivel 3: ~10 h/sem. Sesiones de ≥ 2 h, un change de OpenSpec por sesión.
Niveles detallados en `CLAUDE.md` → "Niveles de implementación".

**Puntos de control**
- **08 feb (fin Sprint 2)**: si HU-01 (reserva por chat) no funciona de punta a punta → congelar Nivel 2, foco en Nivel 1.
- **05 mar (Entrega 2)**: `/checklist-entrega` + decidir qué partes del Nivel 2 entran en la Entrega 3.

## Fases y calendario
| # | Fase | Fechas | Skills / agentes | Entregables |
|---|---|---|---|---|
| 0 | **Setup** | 03–06 dic | tech-lead, devops | Repo privado GitHub, plantillas, OpenSpec, skills/agentes, Azure Boards, API key Claude |
| 1 | **Discovery y producto** | 07–13 dic | product-owner | Ficha, `docs/01-producto.md`, personas, glosario, HU-01..05 con Gherkin, backlog en Azure Boards |
| 2 | **UX / mockups** | 14–19 dic | ux-ui | Flujos, design system, mockups navegables widget + CRM, capturas |
| 3 | **Arquitectura y datos** | 20–27 dic | arquitecto, dba, security-auditor | `02-arquitectura` (C4, secuencia, infra, seguridad), **threat model STRIDE**, ADRs, `03-modelo-de-datos`, `04-api` (OpenAPI) |
| 4 | **Tickets y plan de pruebas** | 28–31 dic | tech-lead, qa-lead, docs-writer | `06-tickets` (≥1 BE, FE, DB), plan de testing, readme completo, prompts.md · checklist-entrega |
| **E1** | **Entrega 1 — Documentación** | **vie 02/01/2027** | | rama `feature/entrega-1-CM` + formulario Typeform |
| 5 | **Scaffolding + CI** | 05–11 ene | devops, tech-lead | Monorepo, 3 servicios con /health, docker compose + modo demo, front en modo mocks, CI con cobertura visible, Prisma + seed, usuarios de BD por servicio, X-Request-Id, Problem Details, CI verde con Trivy/gitleaks/Renovate |
| 6 | **Sprint 1** | 12–25 ene | dev-backend, dba, dev-frontend | Auth (tokens en memoria + cookie httpOnly con rotación), tenant automático, negocio, servicios, horarios, disponibilidad, turnos con máquina de estados (HU-03 parcial) |
| 7 | **Sprint 2** | 26 ene–08 feb | ia-engineer, dev-frontend, dev-backend | Grafo LangGraph (clasificar → agente → confirmar → ejecutar) + Langfuse + widget de chat → **HU-01 E2E** |
| 8 | **Sprint 3** | 09–22 feb | dev-frontend, dev-backend | Agenda CRM completa (HU-03) + conversaciones/clientes con exportar/suprimir y consentimientos (HU-04) + OTP y cancelar/reprogramar por chat |
| 9 | **Estabilización + deploy staging** | 23 feb–04 mar | devops, qa-lead, code-reviewer | Railway (railway.toml, staging + production), tests integración, docs actualizados · checklist-entrega |
| **E2** | **Entrega 2 — Código funcional** | **vie 05/03/2027** | | rama `feature/entrega-2-CM` + formulario Typeform |
| 10 | **Sprint 4** | 06–14 mar | ia-engineer, dev-backend | Nodo FAQ con RAG híbrido + caché semántica (HU-02) + recordatorios con pg-boss (HU-05) + presupuesto de tokens + evals RAG/LLM + informe de costos |
| 11 | **QA, seguridad y cierre** | 15–21 mar | e2e-tester, security-auditor, docs-writer | E2E Playwright, evals LLM, cobertura, hardening (RLS, CSP del widget, Sentry/OTel si da el tiempo), retención RGPD, revisión STRIDE, video 2–3 min, credenciales de prueba |
| **E3** | **Entrega 3 — Final** | **mar 23/03/2027** | | rama `final-project-CM` + formulario Typeform |

Por cada historia, ciclo SDD: `/openspec-propose` → aprobación del cliente → `/openspec-apply-change` (skill de rol)
→ unit/integration/e2e-tester → code-reviewer + security-auditor → `/openspec-verify-change` → PR → archive →
**registrar prompt**.

## Arquitectura objetivo
```mermaid
flowchart LR
  C[Cliente final] --> W[Widget chat]
  P[Profesional] --> CRM[CRM]
  subgraph frontend [:5173 React]
    W
    CRM
  end
  frontend -->|REST/JWT| API[api :3000 NestJS]
  API -->|REST interno| AI[ai-service :8000 FastAPI + LangGraph]
  AI -->|tools /internal/*| API
  AI --> CLAUDE[(Claude API)]
  AI -.-> LF[(Langfuse)]
  API --> DB[(PostgreSQL + pgvector)]
  AI --> DB
  API --> MAIL[Email]
```

## Estructura del monorepo
```
AI4Devs-finalproject/
├── readme.md · prompts.md · CLAUDE.md · docker-compose.yml · .env.example
├── frontend/   api/   ai-service/   e2e/   scripts/
├── docs/  (01-producto … 10-despliegue, adr/, mockups/)
├── openspec/  (specs/, changes/)
├── .github/workflows/
└── .claude/  (skills/, agents/, hooks/, settings.json, plan-de-trabajo.md)
```

## Pendientes del Setup (Fase 0) — los hace o confirma el cliente
- [x] Fork público `chrmelon/AI4Devs-finalproject-agendia` creado y base subida (rama `chore/setup-equipo`).
- [ ] Organización y proyecto en Azure DevOps (proceso Agile) + instalar `az` CLI y extensión `azure-devops`.
      Conectar Azure Boards con GitHub para enlazar `AB#<id>`.
- [ ] API key de Anthropic para el ai-service (cuenta de Claude Console, con límite de gasto). Los embeddings no necesitan clave.
- [ ] Cuenta en Langfuse Cloud región UE (Sprint 2) — proyectos `dev` y `prod`.
- [ ] Cuenta en Railway (más adelante, Fase 9) y en Resend (Sprint 4).
- [x] Nombre del producto: **Agendia**.
- [ ] Verificar disponibilidad de dominio/marca (opcional, fuera del máster).
