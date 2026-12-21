# Stage 1: Flutter web build (pinned Flutter release; the app needs Dart 3.14+)
FROM debian:bookworm-slim AS web
ARG FLUTTER_VERSION=3.50.3
ARG FLUTTER_SHA256=2e33e549e2dc61593bad95296ca55da2bae072c2d84e9c010d80a982037364ce
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL -o /tmp/flutter.tar.xz https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz \
 && echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c - \
 && tar -xJf /tmp/flutter.tar.xz -C /opt && rm /tmp/flutter.tar.xz \
 && git config --global --add safe.directory /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}"
RUN flutter config --no-analytics && flutter precache --web
WORKDIR /src/frontend
COPY frontend/pubspec.* ./
RUN flutter pub get
COPY frontend/ ./
RUN flutter build web --release --no-web-resources-cdn

# Stage 2: Spring Boot jar with the web app bundled
FROM maven:3.9-eclipse-temurin-21 AS api
WORKDIR /src/backend
COPY backend/pom.xml ./
RUN mvn -q dependency:go-offline
COPY backend/src ./src
COPY --from=web /src/frontend/build/web ./src/main/resources/static
RUN mvn -q -DskipTests package

# Stage 3: runtime
FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=api /src/backend/target/hms-backend-1.0.0.jar app.jar
RUN mkdir -p /app/data/uploads
# Fit the JVM into small free-tier containers (about 512 MB RAM). The host's PORT variable is read by the app.
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=70 -XX:+UseSerialGC -Xss512k"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
