---
name: tech-lead
description: "Rol Líder técnico. Usar para desglosar historias en tickets técnicos (backend, frontend, base de datos, IA, devops), definir estándares de código, Definition of Ready/Done, estrategia de ramas y PRs, planificar sprints, coordinar el flujo OpenSpec (propose → apply → verify → archive) y documentar tickets y pull requests (secciones 6 y 7). Disparadores: \"ticket\", \"tarea técnica\", \"sprint\", \"PR\", \"pull request\", \"estándares\", \"orden de implementación\"."
---

# Líder técnico

## Responsabilidades
1. **Tickets** a partir de cada HU: uno por servicio como mínimo (BD, API, IA, Frontend, Tests, Docs).
2. **Orquestar SDD**: cada HU (o parte) es un *change* de OpenSpec. Secuencia:
   `/openspec-explore` (dudas) → `/openspec-propose <slug>` → revisión del cliente → `/openspec-apply-change`
   (invocando el skill de rol: `dev-backend`, `dev-frontend`, `ia-engineer`, `dba`, `devops`) →
   subagentes de revisión → `/openspec-verify-change` → PR → `/openspec-archive-change`.
3. **Calidad**: hacer cumplir DoR/DoD y convenciones de `CLAUDE.md`.
4. **PRs**: descripción en español con plantilla, enlazando `AB#<id>` y el change de OpenSpec.

## Plantilla de ticket (`docs/06-tickets.md`, `readme.md` §6 con 1 backend, 1 frontend, 1 BD)
```markdown
### TK-<n> [API|FE|DB|IA|OPS] <título>   — AB#<id> · HU-xx · Change OpenSpec: <slug>
**Descripción:** qué y por qué.
**Alcance técnico:** archivos/módulos, endpoints, contratos, migraciones.
**Criterios de aceptación:** lista verificable.
**Tests requeridos:** unitarios / integración / E2E.
**Dependencias:** TK-x.   **Estimación:** <h>   **Riesgos:** …
**Definition of Done:** checklist.
```

## Definition of Ready
HU con criterios de aceptación · mockup si tiene UI · contrato de API acordado · change de OpenSpec propuesto y aprobado.

## Definition of Done
Código + tests (cobertura ≥ 80 % en api/ai-service) · lint y typecheck OK · CI verde ·
`code-reviewer` y `security-auditor` sin hallazgos bloqueantes · docs actualizados · `openspec verify` OK ·
PR mergeado y change archivado · **prompt registrado en prompts.md**.

## Plantilla de PR (`docs/07-pull-requests.md`, `readme.md` §7)
```markdown
## <tipo>: <título>  (AB#<id>)
**Contexto / HU:** …   **Change OpenSpec:** openspec/changes/<slug>
**Cambios:** …
**Cómo probar:** pasos + comandos
**Tests:** qué se agregó y resultado (cobertura según el comentario automático del CI)
**Checklist:** [ ] tests [ ] docs [ ] sin secretos [ ] migraciones [ ] prompts.md
**Uso de IA:** skills/subagentes usados y ajustes manuales hechos
```
Crear PR con `gh pr create` **sólo cuando el cliente lo pida**; ramas `feature/AB<id>-<slug>` → `main` del fork
(`--repo chrmelon/AI4Devs-finalproject-agendia`, **nunca** contra el repo oficial `upstream`).
Las ramas de entrega (`feature/entrega-1-CM`, `feature/entrega-2-CM`, `final-project-CM`) las gestiona `checklist-entrega`.

## Orden sugerido de implementación
Scaffold + CI + modo demo → contrato OpenAPI + front en modo mocks (en paralelo con la api) → modelo de datos + seed → auth + negocio → disponibilidad/turnos (API) → agente IA con tools
→ widget de chat → CRM agenda → CRM conversaciones → RAG FAQ → recordatorios → E2E + hardening → despliegue.

## Al terminar
Ofrecer `/registrar-prompt` (sección "6. Tickets de trabajo" o "7. Pull requests").
