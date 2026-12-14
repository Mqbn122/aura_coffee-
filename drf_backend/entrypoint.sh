#!/bin/sh
set -e

echo "Waiting for PostgreSQL at ${POSTGRES_HOST:-postgres}:${POSTGRES_PORT:-5432}..."
while ! nc -z "${POSTGRES_HOST:-postgres}" "${POSTGRES_PORT:-5432}"; do
  sleep 1
done

echo "PostgreSQL ready. Running migrations & seed..."
python manage.py makemigrations catalog --noinput || true
python manage.py migrate --noinput
python manage.py seed_aura

echo "Starting AURA COFFEE Django REST Framework (ASGI/WebSocket) on port 8000..."
exec daphne -b 0.0.0.0 -p 8000 config.asgi:application
