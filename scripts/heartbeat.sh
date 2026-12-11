#!/usr/bin/env bash
# Mantiene viva la publicación de ipen-rln.
# GitHub desactiva los workflows con `schedule` tras 60 días sin actividad en el
# repositorio. Este script agrega una entrada fechada a CHANGELOG.md (como mucho
# una cada MAX_AGE_DAYS días) y la pushea: eso cuenta como actividad, así el cron
# de deploy sigue corriendo y el sitio se reconstruye con lo publicado en Storyblok.
set -euo pipefail

CHANGELOG="${CHANGELOG:-CHANGELOG.md}"
MAX_AGE_DAYS="${MAX_AGE_DAYS:-25}"
DRY_RUN="${DRY_RUN:-0}"

TODAY="$(date -u +%Y-%m-%d)"
NOW_TS="$(date -u -d "$TODAY" +%s)"

last_entry_date() {
  [[ -f "$CHANGELOG" ]] || return 0
  grep -oE '^## [0-9]{4}-[0-9]{2}-[0-9]{2}' "$CHANGELOG" | tail -n 1 | awk '{print $2}' || true
}

LAST="$(last_entry_date)"

if [[ -n "$LAST" ]]; then
  AGE_DAYS=$(( (NOW_TS - $(date -u -d "$LAST" +%s)) / 86400 ))
else
  AGE_DAYS=$(( MAX_AGE_DAYS + 1 ))
fi

echo "última entrada: ${LAST:-ninguna} (${AGE_DAYS}d) | umbral: ${MAX_AGE_DAYS}d"

if (( AGE_DAYS < MAX_AGE_DAYS )); then
  echo "OK: no hace falta heartbeat"
  exit 0
fi

write_entry() {
  cat <<EOF

## ${TODAY} — mantenimiento automático

Reconstrucción programada del sitio para publicar los artículos publicados en
Storyblok. No hay cambios de contenido: esta entrada existe para que el
repositorio registre actividad y GitHub no desactive el cron de deploy.
EOF
}

if (( DRY_RUN == 1 )); then
  echo "DRY_RUN: se agregaría la entrada ${TODAY}"
  exit 0
fi

if [[ -f "$CHANGELOG" ]]; then
  write_entry >> "$CHANGELOG"
else
  {
    printf '# Changelog\n\n'
    printf 'Registro de mantenimiento del sitio. Cada entrada la genera\n'
    printf '\`scripts/heartbeat.sh\` desde el workflow de deploy: GitHub desactiva los\n'
    printf 'workflows con \`schedule\` tras 60 días sin actividad en el repositorio, y este\n'
    printf 'commit reinicia ese contador.\n'
    write_entry
  } > "$CHANGELOG"
fi

git add "$CHANGELOG"
if git diff --cached --quiet; then
  echo "OK: sin cambios para comitear"
  exit 0
fi

git -c user.name="ipen-rln heartbeat" \
    -c user.email="heartbeat@users.noreply.github.com" \
    commit -m "chore: heartbeat de mantenimiento ${TODAY}"
git push origin HEAD
echo "OK: heartbeat ${TODAY} pusheado"
