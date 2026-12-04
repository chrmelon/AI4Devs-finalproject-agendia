---
name: registrar-prompt
description: "Ayuda al cliente a registrar manualmente un prompt en prompts.md (archivo obligatorio del máster). Usar al terminar cada paso significativo, cuando el hook avise que prompts.md no se actualizó, o cuando el cliente diga \"registrar prompt\", \"prompts.md\", \"anotar el prompt\". Prepara el borrador y verifica que quedó registrado; no reemplaza el registro manual."
---

# Registrar prompt en `prompts.md`

El cliente registra **a mano**; vos preparás el borrador y controlás que no se olvide.

## Pasos
1. Identificar el/los prompt(s) clave del paso recién terminado (el pedido del cliente, no tus respuestas
   intermedias) y la **sección** de `prompts.md` que corresponde (1 producto, 2.x arquitectura, 3 modelo de datos,
   4 API, 5 historias, 6 tickets, 7 PRs; para código/tests/despliegue, agregar secciones al final si no existen:
   "8. Desarrollo", "9. Testing", "10. Despliegue").
2. Mostrar el borrador listo para pegar:
```markdown
**Prompt N:** <título breve> — <fecha AAAA-MM-DD>
- **Herramienta / modelo:** Claude Code · <modelo>
- **Contexto usado:** skill(s) <…>, subagente(s) <…>, CLAUDE.md, change OpenSpec <slug>
> <prompt textual del cliente>

**Resultado:** <1–2 líneas: qué se generó, archivos>
**Criterio humano / ajustes manuales:** <qué corrigió o decidió el cliente sobre el output de la IA>
```
3. Preguntar al cliente por los **ajustes manuales** (el máster los evalúa explícitamente).
4. Cuando el cliente diga que lo registró, verificar con `git diff prompts.md` o leyendo la sección.
5. Recordar que la sección de cabecera de `prompts.md` debe resumir: herramientas por fase, modelos y para qué,
   contexto avanzado (skills, subagentes, CLAUDE.md, OpenSpec) y 3–5 prompts/workflows núcleo.
