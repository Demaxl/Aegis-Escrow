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

RUN DJANGO_DEBUG=False python manage.py collectstatic --noinput

EXPOSE 8000

# Bind to $PORT when the platform injects one (e.g. Render), defaulting to 8000
# for local docker-compose.
CMD ["sh", "-c", "daphne -b 0.0.0.0 -p ${PORT:-8000} aegis.asgi:application"]
