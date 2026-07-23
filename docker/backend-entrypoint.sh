#!/usr/bin/env sh
# Default container start command: apply migrations, then launch the ASGI server.
# Kept as an image CMD (not ENTRYPOINT) so docker-compose's own `command:` still
# overrides it for local development.
set -e

python manage.py migrate --noinput

exec daphne -b 0.0.0.0 -p "${PORT:-8000}" aegis.asgi:application
