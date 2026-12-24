FROM node:20-alpine AS builder
WORKDIR /app
COPY package.json yarn.lock ./
RUN yarn install --frozen-lockfile
COPY . .
RUN yarn build

FROM nginx:stable-alpine
RUN apk upgrade --no-cache
COPY nginx/default.conf /etc/nginx/templates/default.conf.template
COPY nginx/check-token.sh /docker-entrypoint.d/15-check-token.sh
RUN chmod +x /docker-entrypoint.d/15-check-token.sh
ENV NGINX_ENVSUBST_FILTER=^TMDB_READ_TOKEN$
WORKDIR /usr/share/nginx/html
RUN rm -rf ./*
COPY --from=builder /app/dist .
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1/ >/dev/null || exit 1
CMD ["nginx", "-g", "daemon off;"]
