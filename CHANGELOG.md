# Changelog

Registro de mantenimiento del sitio. Cada entrada la genera
`scripts/heartbeat.sh` desde el workflow de deploy: GitHub desactiva los
workflows con `schedule` tras 60 días sin actividad en el repositorio, y este
commit reinicia ese contador.

## 2026-12-11 — mantenimiento automático

Reconstrucción programada del sitio para publicar los artículos publicados en
Storyblok. No hay cambios de contenido: esta entrada existe para que el
repositorio registre actividad y GitHub no desactive el cron de deploy.
