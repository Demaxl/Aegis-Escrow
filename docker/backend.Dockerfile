FROM python:3.12-slim

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq-dev \
    gcc \
    && rm -rf /var/lib/apt/lists/*

COPY backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY backend/ .

COPY docker/backend-entrypoint.sh /usr/local/bin/backend-entrypoint.sh
RUN chmod +x /usr/local/bin/backend-entrypoint.sh

# collectstatic must run with DEBUG=False so WhiteNoise's compressed manifest
# storage generates staticfiles.json. The build has no access to runtime env
# vars, so pass throwaway values purely to satisfy the production guardrails in
# settings.py. Real values are injected at runtime by the platform and override
# these; they never reach a running container.
RUN DJANGO_DEBUG=False \
    DJANGO_SECRET_KEY=build-time-collectstatic-not-a-secret \
    DJANGO_ALLOWED_HOSTS=localhost \
    python manage.py collectstatic --noinput

EXPOSE 8000

# Runs migrations then Daphne (bound to $PORT, default 8000). docker-compose
# overrides this with its own command for local development.
CMD ["backend-entrypoint.sh"]
