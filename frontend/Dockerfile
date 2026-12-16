FROM node:22-alpine AS build
WORKDIR /src
COPY package.json pnpm-lock.yaml ./
RUN corepack enable && pnpm install --frozen-lockfile
COPY . .
RUN VITE_API_URL=http://127.0.0.1:18080 VITE_AUTH_URL=http://127.0.0.1:18080/auth/v1 pnpm build

FROM nginx:stable-alpine
COPY --from=build /src/dist /usr/share/nginx/html
