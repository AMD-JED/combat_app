#!/bin/sh
# Create/migrate the schema, then serve. $PORT is set by the hosting platform.
set -e
python -m scripts.init_db
alembic upgrade head
exec uvicorn app.main:app --host 0.0.0.0 --port "${PORT:-8000}" --proxy-headers --forwarded-allow-ips="*"
