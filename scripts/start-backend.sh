#!/usr/bin/env bash
# Starts the Spring Boot backend on http://localhost:${PORT:-8080} (macOS / Linux).
# Needs Java 21+. Reads settings from .env if present, and from backend/src/main/resources/application.properties.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -f "$ROOT/.env" ]; then set -a; . "$ROOT/.env"; set +a; fi
JAVA_BIN="${JAVA_HOME:+$JAVA_HOME/bin/}java"
for c in "/Applications/Android Studio.app/Contents/jbr/Contents/Home" "$HOME/android-studio/jbr" "/opt/android-studio/jbr"; do
  if ! "$JAVA_BIN" -version >/dev/null 2>&1 && [ -x "$c/bin/java" ]; then JAVA_BIN="$c/bin/java"; fi
done
JAR="$ROOT/backend/target/hms-backend-1.0.0.jar"
[ -f "$JAR" ] || JAR="$ROOT/dist/hms-backend-1.0.0.jar"
if [ ! -f "$JAR" ]; then (cd "$ROOT/backend" && ./mvnw -q -DskipTests package); JAR="$ROOT/backend/target/hms-backend-1.0.0.jar"; fi
mkdir -p "$ROOT/backend/data"
cd "$ROOT/backend"
exec "$JAVA_BIN" -jar "$JAR" --spring.config.additional-location="optional:file:$ROOT/backend/src/main/resources/application.properties"
