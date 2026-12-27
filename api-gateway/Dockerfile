# Build from the repository root: docker build -f api-gateway/Dockerfile .

# Stage 1: install production dependencies
FROM node:24-alpine AS deps
WORKDIR /app/api-gateway
COPY api-gateway/package*.json ./
RUN npm ci --omit=dev

# Stage 2: small runtime image, without npm
FROM node:24-alpine
RUN apk upgrade --no-cache \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
ENV NODE_ENV=production
WORKDIR /app/api-gateway
COPY proto /app/proto
COPY --from=deps /app/api-gateway/node_modules ./node_modules
COPY api-gateway/package.json ./
COPY api-gateway/src ./src
# Run as the non-root "node" user
USER 1000
EXPOSE 3000
CMD ["node", "src/index.js"]
