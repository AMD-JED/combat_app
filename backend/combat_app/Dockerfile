FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN apt-get update && apt-get install -y --no-install-recommends libmagic1 && rm -rf /var/lib/apt/lists/*
WORKDIR /app

# Windows-only / test-only pins are not needed on the server.
COPY requirements.txt .
RUN grep -v -E "magic-bin|backports|pytest" requirements.txt > req.prod.txt \
    && pip install --no-cache-dir -r req.prod.txt

COPY . .
RUN chmod +x start.sh
CMD ["./start.sh"]
