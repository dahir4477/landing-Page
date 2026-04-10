# syntax=docker/dockerfile:1
#
# IMPORTANT — build context must be the project root (the folder that contains package.json).
# From that folder run:
#   docker build -t dispatch-landing .
#
# Wrong:  docker build -f path/to/Dockerfile path/to/subfolder   (if subfolder has no package.json)
# Right:  cd c:\latest-dispatch   then   docker build -t dispatch-landing .
#
# Or:     docker compose build   (uses docker-compose.yml context: .)

FROM node:20-bookworm-slim AS deps
WORKDIR /app

# One glob: copies package.json and package-lock.json when present (no separate optional pattern)
COPY package*.json ./

RUN set -eux; if [ -f package-lock.json ]; then npm ci || npm ci --legacy-peer-deps; else echo "WARNING: no package-lock.json; using npm install"; npm install; fi

# --- Build ---
FROM node:20-bookworm-slim AS builder
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1

COPY --from=deps /app/node_modules ./node_modules
COPY . .

ARG NEXT_PUBLIC_SUPABASE_URL
ARG NEXT_PUBLIC_SUPABASE_ANON_KEY
ARG NEXT_PUBLIC_SITE_URL
ENV NEXT_PUBLIC_SUPABASE_URL=$NEXT_PUBLIC_SUPABASE_URL
ENV NEXT_PUBLIC_SUPABASE_ANON_KEY=$NEXT_PUBLIC_SUPABASE_ANON_KEY
ENV NEXT_PUBLIC_SITE_URL=$NEXT_PUBLIC_SITE_URL

RUN npm run build

# --- Production runner ---
FROM node:20-bookworm-slim AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

RUN groupadd --system --gid 1001 nodejs && useradd --system --uid 1001 --gid nodejs nextjs

COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs

EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

CMD ["node", "server.js"]
