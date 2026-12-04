# syntax=docker/dockerfile:1
FROM node:22-alpine AS base
WORKDIR /app

# Desenvolvimento: Vite com HMR, código montado por volume.
FROM base AS development
COPY package.json package-lock.json ./
RUN npm ci
EXPOSE 5173
CMD ["npx", "vite", "--host", "0.0.0.0"]

FROM base AS build
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

# Produção/staging: arquivos estáticos no nginx, /api encaminhado ao backend.
FROM nginx:1.27-alpine AS production
COPY nginx.conf /etc/nginx/templates/default.conf.template
COPY --from=build /app/dist /usr/share/nginx/html
ENV API_UPSTREAM=http://backend:3000 \
    NGINX_RESOLVER=127.0.0.11 \
    NGINX_ENVSUBST_FILTER="^(API_UPSTREAM|NGINX_RESOLVER)$"
EXPOSE 8080
