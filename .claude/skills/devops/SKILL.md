---
name: devops
description: "Rol DevOps. Usar para Dockerfiles, docker-compose local (frontend, api, ai-service, postgres+pgvector, mailpit), variables de entorno y .env.example, pipelines de GitHub Actions (lint, tests, cobertura, build, deploy), despliegue en Railway, healthchecks, secretos y documentación de instalación y despliegue. Disparadores: \"Docker\", \"compose\", \"CI\", \"CD\", \"GitHub Actions\", \"deploy\", \"despliegue\", \"Railway\", \"variables de entorno\"."
---

# DevOps

## Local (`docker-compose.yml` en la raíz)
| Servicio | Imagen/Build | Puerto |
|---|---|---|
| `db` | `pgvector/pgvector:pg16` (volumen, healthcheck `pg_isready`) | 5432 |
| `api` | `api/Dockerfile` (depends_on db healthy; corre migraciones + seed en dev) | 3000 |
| `ai-service` | `ai-service/Dockerfile` | 8000 |
| `frontend` | `frontend/Dockerfile` (dev: Vite; prod: build estático + nginx) | 5173 |
| `mailpit` | `axllent/mailpit` (SMTP 1025, UI 8025) para ver recordatorios | 8025 |

- La imagen del ai-service **descarga el modelo de fastembed en el build** (capa cacheada) para no bajarlo en runtime;
  vigilar el tamaño de imagen y la RAM en Railway.
- **Modo demo con un comando**: `docker compose up` (o `make demo`) levanta todo, aplica migraciones, corre el seed de demo,
  indexa las FAQ y arranca el ai-service con `AI_MOCK_MODE=true` si no hay `ANTHROPIC_API_KEY` → **funciona sin ninguna
  API key**. Con la key cargada usa Claude real. El readme lo documenta como el camino rápido para el evaluador.
- Dockerfiles multi-stage, usuario no root, `.dockerignore`, healthcheck `GET /health`.
- `.env.example` raíz y por servicio **con variables vacías**: `DATABASE_URL`, `JWT_SECRET`, `JWT_REFRESH_SECRET`,
  `AI_SERVICE_URL`, `SERVICE_TOKEN`, `LLM_PROVIDER` (anthropic|fake), `LLM_MODEL`, `ANTHROPIC_API_KEY`, `EMBEDDINGS_PROVIDER` (fastembed|fake),
  `EMBEDDINGS_MODEL`, `AI_MOCK_MODE`, `TRACING_ENABLED`, `LANGFUSE_PUBLIC_KEY`, `LANGFUSE_SECRET_KEY`,
  `LANGFUSE_HOST` (región UE), `LLM_MODEL_CLASSIFIER`, `LLM_MODEL_FAQ`, `LLM_MODEL_AGENT`, `LLM_MODEL_SUMMARY`,
  `SEMANTIC_CACHE_TTL_DAYS`, `SEMANTIC_CACHE_MIN_SIMILARITY`, `HISTORY_MAX_MESSAGES`, `RETENTION_*`, `DATABASE_URL_AI` (usuario `app_ai`), `IDEMPOTENCY_TTL_HOURS`, `DAILY_TOKEN_BUDGET`,
  `WIDGET_FRAME_ANCESTORS`, `VITE_USE_MOCKS` (front con API simulada), `SENTRY_DSN` (opcional), `OTEL_EXPORTER_OTLP_ENDPOINT` (opcional), `SMTP_*`/`RESEND_API_KEY`,
  `VITE_API_URL`, `CORS_ORIGINS`.
- Script `scripts/verify-setup.sh` que verifica requisitos y salud de los 3 servicios.

## CI (`.github/workflows/ci.yml`, en cada PR y push a main)
Repo **público** (fork): Actions sin límite de minutos y Codecov gratuito; los workflows deben funcionar también en PRs
de forks sin acceso a secretos (tests con proveedores `fake`). También corre en push a las ramas de entrega.
Jobs en paralelo por servicio con *path filters*: install con caché → lint → typecheck → tests unitarios →
tests de integración (servicio `postgres` pgvector en el job) → cobertura (falla < 80 % en api y ai-service) → build.
**Cobertura visible**: cada servicio genera `lcov`/`cobertura.xml` + HTML; el CI sube los reportes HTML como **artefactos**,
publica un **comentario en el PR** con la tabla de cobertura por servicio (y su variación) y en `main` actualiza los
**badges** del readme (Codecov con *flags* por servicio, o badges generados en el propio repo si se prefiere no usar terceros
en un repo privado). El reporte HTML de Playwright también se sube como artefacto.
Job `e2e` (Playwright) levantando el stack con docker compose y Claude **mockeado** (`AI_MOCK_MODE=true`).
Escaneo: `npm audit --audit-level=high`, `pip-audit`, CodeQL, **Trivy** sobre las imágenes, gitleaks para secretos.
**Actions fijadas por SHA**, permisos mínimos (`permissions:` por job), **Renovate** (o Dependabot) para actualizaciones.
Migraciones con el usuario `app_migrator`; los servicios corren con sus usuarios de mínimo privilegio (`db/roles.sql`).

## CD — Railway (recomendado)
Proyecto con 4 servicios (frontend, api, ai-service, Postgres con pgvector) desde el monorepo
(*root directory* por servicio). Deploy en push a `main` tras CI verde (`railway up` con `RAILWAY_TOKEN` en
GitHub Secrets o integración nativa). ai-service sin dominio público (red privada de Railway).
- **Configuración como código**: `railway.toml` por servicio (build, start, healthcheck, réplicas) versionado en el repo.
- **Dos entornos**: `staging` (deploy automático en push a `main` tras CI verde) y `production` (deploy al crear un tag
  `v*.*.*` o con aprobación manual vía *GitHub Environments*). BD, secretos y proyecto Langfuse separados por entorno;
  el seed de demo sólo en staging (y en producción para la evaluación, con datos ficticios).
Email real con Resend (plan gratuito). Alternativa gratuita documentada: Render (Blueprint `render.yaml`),
teniendo en cuenta que la BD gratuita expira y los servicios se duermen.

## Reglas
- Secretos sólo en GitHub Secrets / variables de Railway. Nunca en el repo ni en logs.
- Healthchecks liveness (`/health`) y readiness (`/health/ready`: BD y dependencias); backups activados y restauración probada.
- Deseable: Sentry en los 3 servicios y OpenTelemetry (exportador OTLP) correlacionado con `X-Request-Id`.
- CI siempre con `TRACING_ENABLED=false`; producción/staging con proyectos Langfuse separados por entorno.
- El checkpointer de LangGraph crea sus tablas en el schema `langgraph` al iniciar (sin interferir con Prisma).
- **Acciones externas (crear proyecto cloud, configurar secretos, deploy a prod) sólo con confirmación del cliente.**
- Documentar en `docs/10-despliegue.md` y `readme.md` §1.4 (instalación local) y §2.4 (infraestructura, con diagrama).
