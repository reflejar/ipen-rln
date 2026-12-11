# Changelog

Registro de mantenimiento del sitio. Cada entrada la genera
`scripts/heartbeat.sh` desde el workflow de deploy: GitHub desactiva los
workflows con `schedule` tras 60 días sin actividad en el repositorio, y este
commit reinicia ese contador.
