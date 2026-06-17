# Stage 1: Build Flutter web
FROM ghcr.io/cirruslabs/flutter:3.35.4 AS builder

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN mkdir -p assets
RUN flutter create . --platforms web
RUN flutter build web --release

# Stage 2: Serve with nginx
FROM nginx:alpine
COPY --from=builder /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
