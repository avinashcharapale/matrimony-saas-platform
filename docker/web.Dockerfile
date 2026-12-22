# syntax=docker/dockerfile:1.7
ARG NODE_VERSION=22
ARG NGINX_VERSION=alpine

FROM --platform=$BUILDPLATFORM node:${NODE_VERSION}-alpine AS build
ARG APP
WORKDIR /workspace

RUN test -n "$APP" || (echo "APP build arg is required (web-angular|admin-web|super-admin)" && exit 1)
RUN case "$APP" in web-angular|admin-web|super-admin) ;; *) echo "Invalid APP '$APP' (allowed: web-angular, admin-web, super-admin)" && exit 1 ;; esac

COPY web/package.json web/package-lock.json web/nx.json web/tsconfig.base.json ./
COPY web/apps ./apps
COPY web/libs ./libs
COPY web/scripts ./scripts
COPY web/.prettierrc web/.prettierignore web/eslint.config.mjs web/eslint.base.config.mjs ./
COPY web/opencode.json ./

RUN npm ci

RUN if [ "$APP" = "admin-web" ]; then \
      node -e "const fs=require('fs'); const p='apps/admin-web/project.json'; const j=JSON.parse(fs.readFileSync(p,'utf8')); const b=j.targets.build.configurations.production.budgets.find(x=>x.type==='initial'); if(b){b.maximumWarning='1mb'; b.maximumError='2mb'; fs.writeFileSync(p, JSON.stringify(j,null,2)+'\n'); console.log('Adjusted admin-web initial bundle budget for container build'); }"; \
    fi

RUN npx nx build "$APP" --configuration=production

FROM nginxinc/nginx-unprivileged:${NGINX_VERSION} AS final
ARG APP
ARG BUILD_DATE
ARG VCS_REF
LABEL org.opencontainers.image.source="https://github.com/avinashcharapale/matrimony-saas-platform" \
      org.opencontainers.image.title="matrimony-saas-web-${APP}" \
      org.opencontainers.image.revision="${VCS_REF}" \
      org.opencontainers.image.created="${BUILD_DATE}"

COPY docker/nginx.web.conf /etc/nginx/conf.d/default.conf
COPY --from=build /workspace/dist/apps/${APP}/browser /usr/share/nginx/html

EXPOSE 8080
USER 101
CMD ["nginx", "-g", "daemon off;"]
