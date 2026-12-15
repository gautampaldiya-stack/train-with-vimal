#!/usr/bin/env bash
# First inside the server (docker answers?), then the public address (CloudPanel + SSL answer?).
# Env: SSH, VPS, APP_DIR, API_URL. Used by both deploy jobs in ci.yml.
set -uo pipefail
for i in $(seq 1 30); do
  $SSH "$VPS" "curl -fsS -H 'Host: twv.prowavetech.in' -H 'X-Forwarded-Proto: https' http://127.0.0.1:8080/health/" && break
  if [ "$i" = 30 ]; then
    echo "::error::The app did not start on the server (127.0.0.1:8080). Logs below."
    $SSH "$VPS" "cd ~/$APP_DIR && docker compose -f docker-compose.prod.yml ps; docker compose -f docker-compose.prod.yml logs --tail 60 api web"
    exit 1
  fi
  sleep 10
done
for i in $(seq 1 6); do
  curl -fsS "$API_URL/health/" && curl -fsS -o /dev/null "$API_URL/" && exit 0
  sleep 10
done
echo "::error::The app runs on the server, but $API_URL does not answer: check DNS, the CloudPanel Reverse Proxy site (http://127.0.0.1:8080) and its SSL certificate."
curl -sS -o /dev/null -w "HTTP %{http_code}\n" "$API_URL/health/" || true
exit 1
