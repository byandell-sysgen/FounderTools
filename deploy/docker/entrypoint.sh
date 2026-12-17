#!/usr/bin/env bash
set -euo pipefail

# Ensure cache directory exists and is writable by the shiny user
CACHE_DIR="${FOUNDER_CACHE_DIR:-/cache}"
mkdir -p "${CACHE_DIR}"
chown -R shiny:shiny "${CACHE_DIR}"

# Propagate FOUNDER_* and AWS_* variables to Shiny Server's .Renviron
RENVIRON="/srv/shiny-server/.Renviron"
: > "${RENVIRON}"
while IFS='=' read -r key val; do
  case "${key}" in
    FOUNDER_*|AWS_*)
      printf '%s=%s\n' "${key}" "${val}" >> "${RENVIRON}"
      ;;
  esac
done < <(env)

chown shiny:shiny "${RENVIRON}"
chmod 600 "${RENVIRON}"

exec /usr/bin/shiny-server
