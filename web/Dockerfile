FROM debian:trixie-slim AS build
RUN apt-get update && apt-get install -y curl git unzip xz-utils ca-certificates libglu1-mesa
RUN curl -fsSL https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.47.4-stable.tar.xz | tar xJ -C /opt && git config --global --add safe.directory /opt/flutter
ENV PATH="/opt/flutter/bin:$PATH"
WORKDIR /app
COPY . .
RUN flutter build web --dart-define=API=/api/v1 --no-wasm-dry-run
FROM nginx:1.29-alpine
COPY default.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web/ /usr/share/nginx/html/
