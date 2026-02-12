# Stage 1 - Create the build skeleton
FROM node:24-bookworm-slim AS skeleton

WORKDIR /app
COPY package.json yarn.lock .yarnrc.yml ./
COPY .yarn ./.yarn
COPY packages packages

# Remove non-essential files to speed up the build
RUN find packages -type f -not -name 'package.json' -delete

# Stage 2 - Install dependencies and build
FROM node:24-bookworm-slim AS build

# Install build dependencies
RUN apt-get update && \
    apt-get install -y --no-install-recommends python3 g++ build-essential libsqlite3-dev && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy skeleton and install dependencies
COPY --from=skeleton /app ./
RUN yarn install --immutable

# Copy the rest of the source and build
COPY . .
RUN yarn tsc
RUN yarn build:backend --config ../../app-config.yaml

# Stage 3 - Final production image
FROM node:24-bookworm-slim

# Install runtime dependencies
RUN apt-get update && \
    apt-get install -y --no-install-recommends libsqlite3-dev python3 && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy the built backend bundle from the build stage
COPY --from=build /app/packages/backend/dist/bundle.tar.gz .
RUN tar xzf bundle.tar.gz && rm bundle.tar.gz

# Copy configuration files
COPY app-config*.yaml ./

# Set environment variables
ENV NODE_ENV=production
ENV PYTHON=/usr/bin/python3

# Start the backend
CMD ["node", "packages/backend", "--config", "app-config.yaml", "--config", "app-config.production.yaml"]
