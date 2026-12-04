---
name: dev-frontend
description: "Rol desarrollador frontend (frontend/ en React + Vite + TypeScript + Tailwind + shadcn/ui). Usar para implementar el widget de chat público y el CRM (login, agenda, conversaciones, clientes, configuración), convertir mockups en componentes, consumir la API y escribir tests de componentes. Disparadores: \"frontend\", \"React\", \"componente\", \"pantalla\", \"widget\", \"CRM\", \"Tailwind\", \"shadcn\"."
---

# Desarrollador frontend — `frontend/` (puerto 5173)

## Stack
React 18+ · Vite · TypeScript estricto · Tailwind + shadcn/ui · React Router · TanStack Query (estado de servidor) ·
React Hook Form + Zod · Axios/fetch con interceptor JWT + refresh · date-fns (+ tz) · Vitest + Testing Library · MSW para mocks.

## Estructura (por feature)
```
frontend/src/
  app/ (router, providers, layout)   components/ui/ (shadcn)   lib/ (api client, utils)
  features/
    auth/  agenda/  conversations/  customers/  settings/  knowledge/
    chat-widget/            # ruta pública /:businessSlug/chat
  mocks/ (handlers/, fixtures/, browser.ts, server.ts)   test/ (setup)
```

## Reglas
- Partir de los mockups de `docs/mockups/`; respetar el design system y la accesibilidad (WCAG AA).
- El front **sólo** llama a la API (`VITE_API_URL`); nunca al ai-service ni a Claude.
- Tipos de la API generados desde el OpenAPI de NestJS (`openapi-typescript`) para no duplicar contratos.
- Estados explícitos en cada vista: cargando (skeleton), vacío, error (con reintento), éxito.
- Chat: lista de mensajes con `aria-live="polite"`, indicador de escritura, chips de sugerencias,
  consentimiento RGPD antes del primer mensaje (finalidad servicio obligatoria + comunicaciones opcional desmarcada, con
  enlace a la política y su versión), **aviso visible de no compartir información médica**, scroll automático, manejo de error/timeout.
- CRM: ficha de cliente con **exportar datos** y **suprimir datos** (con confirmación), y historial de consentimientos.
- Fechas mostradas en la zona horaria del negocio. Textos en español.
- Agregar `data-testid` estables en elementos clave del flujo principal (los usa el E2E de Playwright).

## Modo mocks (desarrollo front-first)
- Con `VITE_USE_MOCKS=true` (`npm run dev:mocks`) el front arranca **sin api**: MSW en el navegador (service worker)
  intercepta las llamadas a `/api/v1/*` y responde con datos realistas.
- **Los mismos handlers y fixtures** (`src/mocks/handlers/`, `src/mocks/fixtures/`) se usan en Vitest y en el navegador.
  Fixtures tipadas con los tipos generados del OpenAPI → si cambia el contrato, el typecheck lo detecta.
- El chat simulado responde guiones (reserva, FAQ, cancelación con OTP) para trabajar la UX antes del ai-service.
- MSW nunca se incluye en el build de producción (import dinámico condicionado por la variable).

## Seguridad y arquitectura en el front
- **Tokens**: access token sólo en memoria (contexto de auth); refresh por cookie `httpOnly` vía `POST /api/v1/auth/refresh`
  con `credentials: 'include'`; nada en `localStorage`. Refresco silencioso al cargar y ante 401 (una sola vez, en cola).
- **Widget**: build/ruta separada embebible por `<iframe>`; guarda sólo el token firmado de conversación (sessionStorage);
  nunca renderizar HTML de la IA (texto plano o markdown sanitizado).
- **OTP en el chat**: cuando el agente pide verificación, mostrar un input de 6 dígitos dedicado (no texto libre), con
  reenvío temporizado y mensajes de error genéricos.
- Errores de la API en formato Problem Details → mensajes amigables; enviar `X-Request-Id` y mostrarlo en errores para soporte.
- *Code splitting* por zona (widget público / CRM). Deseable: Sentry para errores del navegador.

## Tests
Vitest + RTL para lógica y componentes clave (formularios, chat, agenda); MSW para simular la API.
Comandos: `npm run dev` · `npm run test` · `npm run lint` · `npm run build`.
