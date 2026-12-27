# Build from the repository root: docker build -f user-service/Dockerfile .

# Stage 1: install production dependencies
FROM node:24-alpine AS deps
WORKDIR /app/user-service
COPY user-service/package*.json ./
RUN npm ci --omit=dev

# Stage 2: small runtime image, without npm
FROM node:24-alpine
RUN apk upgrade --no-cache \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
ENV NODE_ENV=production
ENV DATA_DIR=/data
RUN mkdir /data && chown 1000:1000 /data
WORKDIR /app/user-service
COPY proto /app/proto
COPY --from=deps /app/user-service/node_modules ./node_modules
COPY user-service/package.json ./
COPY user-service/src ./src
# Run as the non-root "node" user
USER 1000
EXPOSE 50051 9101
CMD ["node", "src/index.js"]
