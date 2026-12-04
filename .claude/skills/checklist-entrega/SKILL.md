---
name: checklist-entrega
description: "Verifica el estado del proyecto contra los requisitos de una entrega del máster AI4Devs (Entrega 1 documentación 02/01/2027, Entrega 2 código funcional 05/03/2027, Entrega 3 final 23/03/2027) y reporta qué falta. Disparadores: \"checklist\", \"¿qué falta para la entrega?\", \"revisar entrega\", \"estoy listo para entregar\"."
---

# Checklist de entrega

Revisar el repositorio (no suponer) y reportar ✅ / ⚠️ / ❌ por ítem con el archivo que lo evidencia.

## Forma de entrega (consigna del máster)
- Repo = **fork** de `LIDR-academy-temp/AI4Devs-finalproject` → `chrmelon/AI4Devs-finalproject-agendia` (público).
- Para cada entrega, con `main` estable y CI verde, **pedir confirmación al cliente** y crear/pushear la rama desde `main`:
  `git switch main && git pull && git switch -c <rama> && git push -u origin <rama>`
  | Entrega | Rama | Fecha |
  |---|---|---|
  | 1 | `feature/entrega-1-CM` | vie 02/01/2027 |
  | 2 | `feature/entrega-2-CM` | vie 05/03/2027 |
  | Final | `final-project-CM` | mar 23/03/2027 |
- Verificar que la rama existe en el remoto (`git ls-remote --heads origin <rama>`) y que las iniciales están en el nombre.
- Recomendado: crear la rama 1–2 días antes de la fecha límite, no el mismo día.
- **Formulario obligatorio después de CADA entrega**: https://lidr.typeform.com/proyectoai4devs
  "El formulario genera una alerta que activa el flujo de revisión. **Sin formulario, la entrega no existe formalmente.**"
  Lo completa **el cliente** (Claude no rellena formularios en su nombre). Claude prepara los datos a pegar
  (URL del fork, nombre exacto de la rama, URL de despliegue/video si aplica, credenciales de prueba) y al final del
  checklist pregunta explícitamente: **"¿Completaste el formulario de Typeform?"** — la entrega no se da por cerrada sin un sí.
- `prompts.md` es obligatorio en todas las entregas.

## Entrega 1 — Documentación técnica (0 % código) · viernes 02/01/2027
- [ ] `readme.md` §0 ficha completa (nombre, proyecto, descripción, URLs)
- [ ] §1 descripción general: objetivo, 3–5 must-have (+1–2 should-have), UX (mockups/capturas)
- [ ] §2 arquitectura: diagrama, componentes, estructura de ficheros, infraestructura, seguridad, tests (plan)
- [ ] Threat model STRIDE (`docs/09-seguridad.md`) y ADRs de las decisiones principales
- [ ] §3 modelo de datos Mermaid con PK/FK y entidades detalladas
- [ ] §4 especificación API (≤ 3 endpoints en OpenAPI con ejemplos)
- [ ] §5 historias de usuario (≥ 3, con criterios de aceptación)
- [ ] §6 tickets (1 backend, 1 frontend, 1 base de datos, con detalle completo)
- [ ] Stack tecnológico explícito
- [ ] `prompts.md` con registro inicial de prompts por sección
- [ ] Rama `feature/entrega-1-CM` creada desde `main` y pusheada al fork
- [ ] **Formulario de Typeform completado** (sin él la entrega no existe)

## Entrega 2 — Código funcional · viernes 05/03/2027
- [ ] Todo lo de Entrega 1 actualizado
- [ ] Scaffolds de frontend, api y ai-service conectados (docker compose levanta todo)
- [ ] ≥ 1 funcionalidad operativa de extremo a extremo (front → api → ai-service → BD)
- [ ] CI de GitHub Actions en verde
- [ ] `prompts.md` actualizado (desarrollo)
- [ ] Rama `feature/entrega-2-CM` creada desde `main` y pusheada
- [ ] **Formulario de Typeform completado** (sin él la entrega no existe)

## Entrega 3 — Final · martes 23/03/2027
- [ ] 3–5 funcionalidades must-have 100 % operativas
- [ ] Tests unitarios sobre lógica clave · integración (API+BD) · ≥ 1 E2E del flujo principal
- [ ] Cobertura ≥ 80 % visible: badges en el readme, tabla en §2.6, reportes como artefactos del CI
- [ ] Modo demo: `docker compose up` funciona en limpio sin API keys, con el seed de demo
- [ ] Componentes LLM testeados de forma determinista + validación flexible de salidas reales
- [ ] Evidencia: URL pública y/o video 2–3 min y/o acceso al repo con credenciales de prueba
- [ ] README: instalación, seed, `.env.example` (variables vacías), docker-compose, credenciales de prueba, pasos de verificación
- [ ] Sin secretos en el repo (revisar historial con gitleaks)
- [ ] §7 pull requests (3 documentadas)
- [ ] `prompts.md`: herramientas, modelos, contexto avanzado, 3–5 prompts clave, criterio humano
- [ ] Changes de OpenSpec archivados; specs en `openspec/specs/` reflejan el sistema
- [ ] Rama `final-project-CM` creada desde `main` y pusheada
- [ ] **Formulario de Typeform completado** (sin él la entrega no existe)
