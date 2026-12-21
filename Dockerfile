# Stage 1: Flutter web build
FROM ghcr.io/cirruslabs/flutter:stable AS web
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
