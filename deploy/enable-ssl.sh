#!/usr/bin/env bash
set -euo pipefail

# Run on the server after honeydewdoorcounty.com DNS A records point to this host.
# Issues a 90-day Let's Encrypt certificate for honeydewdoorcounty.com + www.
# HTTP redirects to HTTPS after certificates are installed.
#
# Usage: ./enable-ssl.sh [honeydewdoorcounty.com]

DOMAIN="${1:-${DOMAIN:-honeydewdoorcounty.com}}"
WWW="www.${DOMAIN}"
WEBROOT="${WEBROOT:-/var/www/honeydewdoorcounty/public}"
SSL_DIR="${SSL_DIR:-/etc/nginx/ssl/honeydewdoorcounty}"
NGINX_CONF="${NGINX_CONF:-/etc/nginx/conf.d/honeydewdoorcounty.conf}"
EMAIL="${EMAIL:-manager@thelogden.com}"
ACME="${ACME:-$HOME/.acme.sh/acme.sh}"
EXPECTED_IP="${EXPECTED_IP:-74.208.181.9}"
REPO_CONF="${REPO_CONF:-/var/www/honeydewdoorcounty/deploy/nginx-honeydewdoorcounty.conf}"

check_dns() {
  local resolved www_resolved
  if command -v dig >/dev/null 2>&1; then
    resolved="$(dig +short "${DOMAIN}" A @ns41.domaincontrol.com | grep -E '^[0-9.]+$' | head -1)"
    www_resolved="$(dig +short "${WWW}" A @ns41.domaincontrol.com | grep -E '^[0-9.]+$' | head -1)"
    if [[ -z "${www_resolved}" ]]; then
      www_resolved="$(dig +short "${WWW}" CNAME @ns41.domaincontrol.com | head -1)"
      if [[ "${www_resolved}" == "${DOMAIN}." || "${www_resolved}" == "${DOMAIN}" ]]; then
        www_resolved="${resolved}"
      fi
    fi
  else
    resolved="$(getent ahostsv4 "${DOMAIN}" 2>/dev/null | awk 'NR==1{print $1}')"
    www_resolved="$(getent ahostsv4 "${WWW}" 2>/dev/null | awk 'NR==1{print $1}')"
  fi
  if [[ "${resolved}" != "${EXPECTED_IP}" ]]; then
    echo "DNS not ready: ${DOMAIN} -> ${resolved:-<none>} (expected ${EXPECTED_IP})" >&2
    echo "Update the A record at your registrar (GoDaddy) to ${EXPECTED_IP}, then re-run." >&2
    exit 1
  fi
  if [[ -n "${www_resolved}" && "${www_resolved}" != "${EXPECTED_IP}" ]]; then
    echo "DNS not ready: ${WWW} -> ${www_resolved} (expected ${EXPECTED_IP})" >&2
    exit 1
  fi
}

if [[ ! -x "$ACME" ]]; then
  curl -s https://get.acme.sh | sh -s "email=${EMAIL}"
fi

check_dns

"$ACME" --issue \
  --server letsencrypt \
  -d "${DOMAIN}" \
  -d "${WWW}" \
  --webroot "${WEBROOT}" \
  --force

mkdir -p "${SSL_DIR}"
chmod 755 /etc/nginx/ssl

"$ACME" --install-cert -d "${DOMAIN}" --ecc \
  --key-file "${SSL_DIR}/domain-privkey.pem" \
  --fullchain-file "${SSL_DIR}/domain-fullchain.pem" \
  --reloadcmd "systemctl reload nginx"

chmod 640 "${SSL_DIR}/domain-privkey.pem"
chown root:nginx "${SSL_DIR}/domain-privkey.pem"
chmod 644 "${SSL_DIR}/domain-fullchain.pem"

if [[ -f "${REPO_CONF}" ]]; then
  cp "${REPO_CONF}" "${NGINX_CONF}"
else
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  cp "${SCRIPT_DIR}/../deploy/nginx-honeydewdoorcounty.conf" "${NGINX_CONF}"
fi

nginx -t
systemctl reload nginx

echo "HTTPS enabled for https://${DOMAIN}/ and https://${WWW}/"
echo "HTTP redirects to HTTPS."
