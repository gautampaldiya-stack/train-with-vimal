#!/usr/bin/env bash
# Runs on GitHub's machine (not the server): stores the deploy key and the server's host key for the next steps.
# Env: VPS_SSH_KEY, VPS_HOST, VPS_PORT. Used by both deploy jobs in ci.yml.
set -euo pipefail
if [ -z "${VPS_HOST:-}" ] || [ -z "${VPS_SSH_KEY:-}" ]; then
  echo "::error::Add VPS_HOST, VPS_USER and VPS_SSH_KEY in GitHub → Settings → Secrets (deploy/README.md)."; exit 1
fi
mkdir -p ~/.ssh && chmod 700 ~/.ssh
printf '%s\n' "$VPS_SSH_KEY" | tr -d '\r' > ~/.ssh/id_deploy && chmod 600 ~/.ssh/id_deploy
ssh-keygen -y -f ~/.ssh/id_deploy > /dev/null \
  || { echo "::error::VPS_SSH_KEY is not a valid private key: paste the whole twv_deploy file (not .pub), BEGIN to END lines"; exit 1; }
HOST=$(printf '%s' "$VPS_HOST" | tr -d ' \r\n')
# the SSH port sometimes does not answer at once (it dropped a deploy on 14 Dec 2026): 3 tries
for i in 1 2 3; do
  ssh-keyscan -T 20 -p "$VPS_PORT" "$HOST" >> ~/.ssh/known_hosts 2>/dev/null && [ -s ~/.ssh/known_hosts ] && exit 0
  sleep 15
done
echo "::error::Cannot reach the server on SSH port $VPS_PORT: VPS_HOST must be only the IP (no root@, no http), and the port must be open"
exit 1
