#!/usr/bin/env bash
# Hook Stop: avisa al cliente si hay trabajo sin commitear y prompts.md no fue actualizado.
# No bloquea nada: sólo muestra un recordatorio.
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

otros=$(git status --porcelain --untracked-files=all | sed 's/^...//' | grep -v -E '^(prompts\.md|\.claude/)' | wc -l)
prompts=$(git status --porcelain prompts.md | wc -l)

if [ "$otros" -gt 0 ] && [ "$prompts" -eq 0 ]; then
  printf '{"systemMessage":"📝 Hay %s archivo(s) modificados y prompts.md no se actualizó. ¿Registraste el prompt de este paso? Usá /registrar-prompt para preparar el borrador."}\n' "$otros"
fi
exit 0
