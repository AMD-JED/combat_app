# One image for testers: the Flutter web app + the FastAPI backend, one URL.
# Set FLUTTER_REF to your local `flutter --version` if "stable" breaks a build.
FROM debian:bookworm-slim AS web
ARG FLUTTER_REF=3.44.8
ENV TAR_OPTIONS="--no-same-owner"
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils zip && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch "$FLUTTER_REF" https://github.com/flutter/flutter.git /flutter
ENV PATH="/flutter/bin:$PATH"
RUN flutter config --enable-web && flutter precache --web
WORKDIR /src
COPY frontend/combat_app_frontend/ .
RUN flutter pub get && flutter gen-l10n \
    && flutter build web --release --dart-define=API_BASE_URL=/api/v1

FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN apt-get update && apt-get install -y --no-install-recommends libmagic1 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY backend/combat_app/requirements.txt .
RUN grep -v -E "magic-bin|backports|pytest" requirements.txt > req.prod.txt \
    && pip install --no-cache-dir -r req.prod.txt
COPY backend/combat_app/ .
COPY --from=web /src/build/web ./web
# Strip Windows line endings so the shell script runs on Linux.
RUN sed -i 's/\r$//' start.sh && chmod +x start.sh
CMD ["./start.sh"]
