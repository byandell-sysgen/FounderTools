#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="${FOUNDR_IMAGE_NAME:-foundr-shiny-app}"
CONTAINER_NAME="${FOUNDR_CONTAINER_NAME:-foundr-shiny-app}"
HOST_PORT="${FOUNDR_HOST_PORT:-3838}"
HOST_CACHE_DIR="${FOUNDR_HOST_CACHE_DIR:-$(pwd)/cache}"
ENV_FILE="${FOUNDR_ENV_FILE:-.env}"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "Error: ${ENV_FILE} not found. Copy .env.example to ${ENV_FILE} and configure values." >&2
  exit 1
fi

mkdir -p "${HOST_CACHE_DIR}"

docker build -t "${IMAGE_NAME}" .

docker rm -f "${CONTAINER_NAME}" 2>/dev/null || true

docker run -d \
  --name "${CONTAINER_NAME}" \
  --restart unless-stopped \
  --env-file "${ENV_FILE}" \
  -p "${HOST_PORT}:3838" \
  -v "${HOST_CACHE_DIR}:/cache" \
  "${IMAGE_NAME}"

echo "Started ${CONTAINER_NAME} on http://localhost:${HOST_PORT}"
