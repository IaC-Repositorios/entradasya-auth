FROM node:22-bookworm-slim AS builder
COPY --from=oven/bun:1-slim /usr/local/bin/bun /usr/local/bin/bun
WORKDIR /app
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile
COPY nest-cli.json tsconfig.json tsconfig.build.json ./
COPY src ./src
RUN bun run build \
    && rm -rf node_modules \
    && bun install --production --frozen-lockfile

FROM cgr.dev/chainguard/wolfi-base@sha256:d755c5d7723c17bc9a1baed5b1461ebf50e94a39c7b306dfee2862eeb8ff4dcc AS node-runtime
RUN mkdir -p /rootfs \
    && apk add --root /rootfs --initdb --no-cache --no-scripts \
       --keys-dir /etc/apk/keys --repositories-file /etc/apk/repositories \
       nodejs-26

FROM cgr.dev/chainguard/static@sha256:9616212efb30553fb3426d2ce6dc82ff0c0199b209052683a76401331b654b80 AS prod
COPY --from=node-runtime /rootfs /
WORKDIR /app
ENV NODE_ENV=production PORT=4001
COPY --from=builder --chown=65532:65532 /app/package.json ./package.json
COPY --from=builder --chown=65532:65532 /app/node_modules ./node_modules
COPY --from=builder --chown=65532:65532 /app/dist ./dist
USER 65532
EXPOSE 4001
HEALTHCHECK --interval=10s --timeout=3s --retries=5 CMD ["/usr/bin/node", "-e", "fetch('http://127.0.0.1:'+(process.env.PORT||4001)+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]
CMD ["/usr/bin/node", "dist/main.js"]
