# Etap 1: deps
FROM node:18-alpine AS deps
WORKDIR /app
COPY package*.json ./
RUN npm install

# Etap 2: build
FROM node:18-alpine AS build
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# Etap 3: production
FROM nginxinc/nginx-unprivileged:alpine AS production
# Obraz domyślnie używa użytkownika 101 (nginx) zamiast roota

# Kopiowanie zbudowanych plików Reacta z etapu build
COPY --from=build /app/build /usr/share/nginx/html

# Kopiowanie pliku konfiguracyjnego
COPY default.conf /etc/nginx/conf.d/default.conf

# Healthcheck dla Nginxa
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:8080/ || exit 1

EXPOSE 8080
CMD ["nginx", "-g", "daemon off;"]