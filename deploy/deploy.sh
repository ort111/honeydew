#!/usr/bin/env bash
set -euo pipefail

# Deploy Honey Dew static site to the IONOS server.
#
# Usage:
#   ./deploy/deploy.sh
#   SSH_HOST=74.208.181.9 SSH_USER=root ./deploy/deploy.sh
#
# With password auth (requires sshpass):
#   SSHPASS='your-password' ./deploy/deploy.sh
#
# From repo root:
#   honeydew/deploy/deploy.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SITE_SRC="${REPO_ROOT}/honeydewlodge.com/"

SSH_HOST="${SSH_HOST:-74.208.181.9}"
SSH_USER="${SSH_USER:-root}"
REMOTE="${SSH_USER}@${SSH_HOST}"
REMOTE_DIR="/var/www/honeydewdoorcounty/public"

if [[ ! -d "${SITE_SRC}" ]]; then
  echo "Site source not found: ${SITE_SRC}" >&2
  exit 1
fi

ssh_cmd=(ssh -o StrictHostKeyChecking=no)
rsync_cmd=(rsync -avz --delete -e "ssh -o StrictHostKeyChecking=no")

if [[ -n "${SSHPASS:-}" ]]; then
  if ! command -v sshpass >/dev/null 2>&1; then
    echo "SSHPASS is set but sshpass is not installed." >&2
    exit 1
  fi
  ssh_cmd=(sshpass -e ssh -o StrictHostKeyChecking=no)
  rsync_cmd=(sshpass -e rsync -avz --delete -e "ssh -o StrictHostKeyChecking=no")
fi

echo "Deploying ${SITE_SRC} -> ${REMOTE}:${REMOTE_DIR}"

"${rsync_cmd[@]}" "${SITE_SRC}" "${REMOTE}:${REMOTE_DIR}/"

"${ssh_cmd[@]}" "${REMOTE}" bash -s <<'REMOTE'
set -euo pipefail
chown -R nginx:nginx /var/www/honeydewdoorcounty/public
restorecon -RFv /var/www/honeydewdoorcounty/public >/dev/null
systemctl reload nginx
REMOTE

echo "Deploy complete: https://honeydewdoorcounty.com/"
