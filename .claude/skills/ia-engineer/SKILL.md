---
name: ia-engineer
description: "Rol ingeniero de IA (ai-service/ en Python + FastAPI + LangGraph). Usar para diseñar e implementar el grafo del agente que agenda turnos (LangGraph), sus nodos y herramientas, el RAG sobre FAQ/documentos del negocio con embeddings locales y pgvector, las interfaces de proveedor (LLM y embeddings) con sus adaptadores, la observabilidad con Langfuse, prompts de sistema, guardrails, evaluaciones y tests deterministas. Disparadores: \"IA\", \"agente\", \"grafo\", \"LangGraph\", \"nodo\", \"Langfuse\", \"traza\", \"Claude\", \"proveedor LLM\", \"adaptador\", \"prompt\", \"tool use\", \"RAG\", \"embeddings\", \"ai-service\", \"LLM\"."
---

# Ingeniero de IA — `ai-service/` (FastAPI, puerto 8000)

## Decisiones tomadas con el cliente
- **Proveedor LLM: Claude**, detrás de la interfaz propia `LLMProvider` (cambiar de proveedor = adaptador nuevo + env).
- **Embeddings locales** con `fastembed` (multilingüe, sin API key), detrás de `EmbeddingProvider`.
- **LangGraph para orquestar el flujo** — **sin modelos de LangChain**: los nodos llaman a nuestros puertos.
  LangGraph sólo aporta grafo de estados, checkpointer e interrupciones.
- **Langfuse para observabilidad** (Cloud región UE), opcional por env y con enmascarado de datos personales.
- Antes de escribir el adaptador de Claude, **cargar el skill `claude-api`**. Antes de usar LangGraph o Langfuse,
  **verificar la API de la versión instalada** (ambas evolucionan rápido): no programar de memoria.

## Stack
Python 3.12+ · FastAPI + Uvicorn · Pydantic v2 + pydantic-settings · `langgraph` + checkpointer Postgres
(`langgraph-checkpoint-postgres`) · `anthropic` SDK (sólo en su adaptador) · `fastembed` · `langfuse` SDK ·
httpx (cliente de la api) · SQLAlchemy/psycopg + pgvector · pytest + pytest-asyncio + respx · ruff + mypy · uv.

## Estructura (hexagonal + grafo)
```
ai-service/app/
  main.py  config.py  container.py          # container.py: arma adaptadores, grafo y checkpointer según env
  api/            routers: /chat, /knowledge/ingest, /health  (sólo la api, con X-Service-Token)
  domain/
    llm.py         # PUERTO LLMProvider + tipos neutrales: Message, ToolSpec, ToolCall, LLMResponse, StopReason, Usage
    embeddings.py  # PUERTO EmbeddingProvider
    tracing.py     # PUERTO Tracer (span/generation/score) → no-op por defecto
  graph/
    state.py       # ConversationState (TypedDict/Pydantic)
    nodes/         # classify_intent.py, answer_faq.py, booking_agent.py, verify_identity.py, confirm.py, execute_booking.py, handoff.py, respond.py
    edges.py       # funciones de ruteo condicional
    builder.py     # build_graph(deps) -> grafo compilado (deps inyectadas: llm, embeddings, api_client, tracer)
  agent/          system_prompts.py, tools.py (ToolSpec + handlers de lectura)
  rag/            chunking.py, retriever.py, ingest.py
  adapters/
    llm/          anthropic_provider.py · fake_provider.py · (futuro: openai_provider.py)
    embeddings/   fastembed_provider.py · fake_provider.py
    tracing/      langfuse_tracer.py · noop_tracer.py · pii.py (enmascarado)
    api_client.py # endpoints /internal/* de la api
tests/ unit/ (nodos, edges, adaptadores) integration/ contract/ graph/ evals/
```

### Puertos
```python
# domain/llm.py
class LLMProvider(Protocol):
    name: str
    async def generate(self, *, system: str, messages: list[Message], tools: list[ToolSpec],
                       max_tokens: int = 1024) -> LLMResponse: ...
# domain/embeddings.py
class EmbeddingProvider(Protocol):
    model_id: str; dimension: int
    async def embed_documents(self, texts: list[str]) -> list[list[float]]: ...
    async def embed_query(self, text: str) -> list[float]: ...
# domain/tracing.py
class Tracer(Protocol):
    def trace(self, name: str, *, session_id: str, user_id: str | None, metadata: dict) -> ContextManager: ...
    def generation(self, name: str, *, model: str, input: Any, output: Any, usage: Usage) -> None: ...
    def score(self, name: str, value: float, comment: str | None = None) -> None: ...
```

### Reglas de arquitectura (las verifica `code-reviewer` y un test de imports)
- **Sólo `adapters/` importa `anthropic`, `openai`, `fastembed` o `langfuse`.** Prohibido `langchain_*` en todo el servicio.
- **`langgraph` sólo se importa en `graph/` y `container.py`.** Los nodos son funciones puras async que reciben
  `state` + dependencias inyectadas y devuelven un *update* parcial del estado.
- Los adaptadores traducen tipos neutrales ↔ formato del proveedor y mapean `stop_reason`/errores a los nuestros.
- Selección por env en `container.py`: `LLM_PROVIDER=anthropic|fake`, **modelo por nodo** (`LLM_MODEL_CLASSIFIER`,
  `LLM_MODEL_FAQ`, `LLM_MODEL_AGENT`, `LLM_MODEL_SUMMARY`; ver "Costos"), `EMBEDDINGS_PROVIDER=fastembed|fake`,
  `EMBEDDINGS_MODEL`, `TRACING_ENABLED`, `LANGFUSE_*`. Modo `fake` para CI y E2E (`AI_MOCK_MODE`).

## El grafo del agente
```mermaid
flowchart LR
  START --> CI{classify_intent}
  CI -->|faq| FAQ[answer_faq<br/>RAG] --> R[respond]
  CI -->|booking / cancel / reschedule| BA[booking_agent<br/>LLM + tools de lectura]
  BA -->|faltan datos| R
  BA -->|reserva nueva lista| CF{{confirm<br/>interrupt}}
  BA -->|cancelar / reprogramar| VI{{verify_identity<br/>OTP por email · interrupt}}
  VI -->|código válido| CF
  VI -->|inválido / agotado| H
  CF -->|confirma| EX[execute_booking<br/>escritura vía api] --> R
  CF -->|rechaza / cambia| BA
  CI -->|otro / no resuelve| H[handoff] --> R
  R --> END
```
- **`ConversationState`**: `business_id`, `conversation_id`, `messages`, `intent`, `pending_action`
  (tipo, servicio, inicio, cliente), `retrieved_chunks`, `result`, `iterations`, `error`.
- **`classify_intent`**: llamada al LLM con salida estructurada (validada con Pydantic) → `intent`. Fallback seguro: `other`.
- **`booking_agent`**: loop de tool use **acotado** (máx. iteraciones) sólo con tools de **lectura**: `list_services`,
  `check_availability`, `find_customer`, `get_business_info`. Produce `pending_action` cuando tiene todos los datos.
- **`confirm`**: `interrupt` de LangGraph con el resumen (servicio, día, hora, nombre). El siguiente mensaje del cliente
  reanuda el grafo; se interpreta sí / no / cambio. **Las tools de escritura no existen para el LLM**: crear, cancelar o
  reprogramar lo ejecuta **sólo** `execute_booking`, tras la confirmación. La regla de negocio vive en el grafo, no en el prompt.
- **`verify_identity`** (sólo cancelar/reprogramar): pide a la api que envíe el OTP al email del turno e interrumpe esperando
  el código. Al reanudar, extrae los 6 dígitos con regex y los valida contra la api; **el código nunca se envía al LLM** ni a
  Langfuse (se enmascara en el mensaje guardado). Tras 5 intentos fallidos → `handoff`.
- **`execute_booking`**: llama a `/internal/*` de la api con `Idempotency-Key` (derivada de conversación + acción) y, si
  corresponde, el token de verificación; maneja conflicto (hueco ocupado) o transición inválida volviendo a `booking_agent`.
- Cliente de la api con timeout y reintento sólo en lecturas o escrituras con `Idempotency-Key`; propagar `X-Request-Id`
  y usarlo como metadata de la traza de Langfuse. Devolver a la api el consumo de tokens del mensaje (presupuesto diario).
- **`answer_faq`**: primero consulta la **caché semántica**; si no hay acierto, `search_faq` (RAG híbrido) + LLM que responde
  **sólo** con los fragmentos recuperados y cita la fuente; guarda la respuesta en caché. Sin fragmentos relevantes → lo dice y ofrece derivar.
- **`handoff`**: marca la conversación para atención humana (la api la destaca en el CRM).
- **Checkpointer Postgres** (`thread_id = "<businessId>:<conversationId>"`, en un schema propio `langgraph`), creado al
  iniciar el servicio. Retención alineada con la de conversaciones (RGPD) y borrado al suprimir datos del cliente.
- El `business_id` lo pone la api al invocar; **nunca** lo decide el LLM. Exportar el diagrama del grafo
  (`get_graph().draw_mermaid()`) a `docs/02-arquitectura.md`.
- Guardrails en prompts: no inventar horarios ni precios, no dar consejo médico, pedir sólo los datos necesarios (RGPD).
- **Datos de salud (regla de negocio decidida)**: el agente **nunca pregunta síntomas, motivos clínicos ni antecedentes**;
  sólo servicio, día/hora, nombre y email. Si el cliente los menciona, no los repite, no los usa ni los resume, y recuerda
  amablemente que no hace falta compartirlos. El enmascarado de trazas incluye un filtro de términos clínicos. Evals específicas.
- **Historial recortado**: la api envía los últimos N mensajes (p. ej. 10) + `conversation_summary`; el nodo `respond`
  actualiza el resumen (modelo barato) cuando el historial supera el umbral. El resumen tampoco incluye datos clínicos.
- Fecha/hora actual y zona horaria del negocio van en un mensaje aparte (el system prompt queda estable y cacheable).

## RAG con embeddings locales
- `fastembed` con modelo **multilingüe** de su lista de soportados (p. ej. familia `paraphrase-multilingual-MiniLM`, 384 dim,
  o `multilingual-e5`, más calidad; con e5 usar prefijos `query:`/`passage:`). Fijar modelo y dimensión en el ADR.
  El modelo se descarga en el **build** de la imagen.
- **Chunking por estructura**: cada par pregunta/respuesta de la FAQ es un chunk; documentos libres por secciones
  (~300–500 tokens con solapamiento). Metadata: `type` (faq|policy|service|general), `serviceId`, `source`, `title`.
- **Búsqueda híbrida**: vectorial (pgvector, coseno, índice HNSW) + full-text Postgres en español (`tsvector`
  `to_tsvector('spanish', ...)`, índice GIN), fusionadas con **Reciprocal Rank Fusion**; umbral mínimo; top-k pequeño (3–5);
  **siempre filtrando por `businessId`** (y por metadata si aplica). Reranking con cross-encoder: opcional, sólo si las métricas lo justifican.
- Cambiar de modelo ⇒ reindexar (`scripts/reindex_knowledge.py`). Al cambiar documentos de un negocio ⇒ reindexar sus chunks
  e **invalidar su caché semántica**.

### Pipeline (documentar en `docs/02-arquitectura.md` con diagrama de secuencia)
ingesta (api sube documento → ai-service: chunking → embeddings → upsert) · consulta (caché semántica → retrieval híbrido →
construcción de contexto con citas → LLM → guardar en caché) · métricas a Langfuse (scores de retrieval, acierto de caché, tokens).

### Evaluación del RAG (`tests/evals/rag/`)
Set de ~30 preguntas por negocio de demo con el/los chunk(s) esperados (incluye paráfrasis y preguntas sin respuesta):
**hit rate@k y MRR** de la recuperación (determinista, corre en CI con embeddings reales locales) + **fidelidad** de la respuesta
(evals LLM). **Ahorro de tokens medido**: comparar tokens de entrada con RAG vs. enviar todas las FAQ en el prompt sobre el
mismo set, y publicar el resultado real en `docs/08-testing.md`.

## Costos (decidido con el cliente)
| Nodo | Modelo por defecto | Motivo |
|---|---|---|
| `classify_intent` | `claude-haiku-5-5` | clasificación con salida estructurada |
| `answer_faq` | `claude-haiku-5-5` | respuesta acotada a los fragmentos |
| `respond` (resumen de historial) | `claude-haiku-5-5` | resumen corto |
| `booking_agent` | `claude-sonnet-5-5` | tool use multi-paso; subir a `claude-opus-5-5` sólo si las evals muestran mejora |
Verificar IDs, parámetros (thinking/effort) y precios con el skill `claude-api` al implementar; todo configurable por env.
- **Caché semántica de FAQ** (tabla `knowledge.semantic_cache`): por `businessId`, embedding de la pregunta + respuesta, TTL
  (p. ej. 7 días), similitud mínima alta (≥ 0.92, calibrar con el set de eval); se invalida al cambiar documentos del negocio.
  **Nunca** cachear respuestas de reserva, disponibilidad ni nada con datos personales. Métrica de hit rate en Langfuse.
- Caché de prompt del proveedor (system prompt y tools estables), historial recortado, `max_tokens` acotado por nodo.
- Consumo de tokens y costo por mensaje devuelto a la api (presupuesto diario) y visible en Langfuse.
- **Informe de costos** en `docs/10-despliegue.md`: costo medido por conversación tipo (reserva, FAQ, cancelación) y
  proyección mensual por negocio, con y sin caché.

## Observabilidad con Langfuse
- Una **traza por mensaje** del cliente: `session_id = conversationId`, `user_id = businessId` (no datos del cliente final),
  metadata: intent, nodo final, provider, modelo. Un *span* por nodo del grafo y una *generation* por llamada al LLM
  (modelo, tokens, latencia, costo) registrada **dentro de cada adaptador** → funciona igual con cualquier proveedor.
  Spans para retrieval (chunks y scores) y para llamadas a la api.
- **Enmascarado obligatorio** (`adapters/tracing/pii.py`) antes de enviar: emails, teléfonos, DNI/NIE y nombres del cliente
  → `[EMAIL]`, `[TELÉFONO]`, … Tests unitarios del enmascarado.
- Langfuse **Cloud región UE** (plan gratuito). Sin claves o `TRACING_ENABLED=false` ⇒ `NoopTracer` (tests y CI).
  Un fallo de Langfuse **nunca** rompe una respuesta al cliente (envío asíncrono, errores sólo a log).
- Usar *scores* para: resultado del turno (reservado/derivado/abandonado) y resultados de evals.
- Datasets de Langfuse con conversaciones de prueba (sintéticas) para correr evals y comparar versiones de prompts/modelos.

## Tests (requisito del máster para LLM)
- **Unitarios por nodo y por edge**, con `FakeLLMProvider` (respuestas guionadas), `FakeEmbeddingProvider` (hash → vector),
  api mockeada (respx) y `NoopTracer`.
- **Tests del grafo** (`tests/graph/`): recorridos completos deterministas con checkpointer en memoria:
  FAQ; reserva feliz con interrupt + reanudación; rechazo en confirmación; hueco ocupado al ejecutar; handoff;
  límite de iteraciones. Verificar que **sin confirmación nunca se llama a escritura**.
- **Contract tests** por adaptador de LLM con respuestas grabadas del proveedor.
- **Integración**: checkpointer Postgres real y RAG con pgvector.
- **Evals flexibles** (`tests/evals/`, `@pytest.mark.llm`, fuera del CI) contra Claude real sobre el dataset de Langfuse:
  intent correcto, campos de `pending_action` completos y válidos, respuesta FAQ basada en fragmentos, **el agente no pregunta
  ni repite datos clínicos** — nunca texto exacto. Comparar modelos por nodo (Haiku/Sonnet/Opus) en calidad y costo.
- Cobertura ≥ 80 % (excluyendo evals).

## Cómo agregar un proveedor nuevo (p. ej. OpenAI)
Adaptador en `adapters/llm/` (registrando su *generation* en el tracer) → registrarlo en `container.py` → contract tests →
`.env.example` → ADR si cambia el default. **No se toca** `graph/`, `agent/`, `rag/` ni `domain/`.

## Comandos
`uv run uvicorn app.main:app --reload --port 8000` · `uv run pytest` · `uv run pytest -m llm` · `uv run ruff check .` · `uv run mypy app`
