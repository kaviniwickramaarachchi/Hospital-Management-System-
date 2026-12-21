#!/usr/bin/env bash
# Builds the Flutter web app, bundles it into the Spring Boot jar, and builds the jar.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STATIC="${ROOT:?}/backend/src/main/resources/static"
cd "$ROOT/frontend"
flutter pub get
flutter build web --release --no-web-resources-cdn
rm -rf "${STATIC:?}"
mkdir -p "$STATIC"
cp -r build/web/. "$STATIC/"
cd "$ROOT/backend"
./mvnw -q -DskipTests package
echo "Built backend/target/hms-backend-1.0.0.jar (API + web UI). Start it with scripts/start-backend.sh"
