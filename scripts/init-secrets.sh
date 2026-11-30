#!/usr/bin/env bash
# Creates .env from .env.example on first run, fills every CHANGE_ME with a random value,
# then renders the encrypted Ansible vault from .env. Safe to re-run: existing values are kept.
set -euo pipefail
cd "$(dirname "$0")/.."

ENV_FILE=.env
VAULT_FILE=ansible/group_vars/all/vault.yml
VAULT_PASS_FILE=.vault-pass

command -v openssl >/dev/null || { echo "openssl is required" >&2; exit 1; }
command -v ansible-vault >/dev/null || { echo "ansible-vault is required (pip install -r requirements.txt)" >&2; exit 1; }

gen_password() {
  # 20 random alphanumerics plus a fixed mix so Windows complexity rules always pass.
  # Only [A-Za-z0-9._] so values are safe in Make, shell, XML and YAML.
  local r
  r="$(openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c 20)"
  printf '%s.Lb7_' "$r"
}

if [[ ! -f "$ENV_FILE" ]]; then
  cp .env.example "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  echo "Created $ENV_FILE from .env.example"
fi

# Fill generated secrets (only lines whose value is exactly CHANGE_ME).
tmp="$(mktemp)"
while IFS= read -r line || [[ -n "$line" ]]; do
  if [[ "$line" =~ ^([A-Z0-9_]+)=CHANGE_ME$ ]]; then
    echo "${BASH_REMATCH[1]}=$(gen_password)" >>"$tmp"
  else
    echo "$line" >>"$tmp"
  fi
done <"$ENV_FILE"
mv "$tmp" "$ENV_FILE"
chmod 600 "$ENV_FILE"

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

printf '%s\n' "$ANSIBLE_VAULT_PASSWORD" >"$VAULT_PASS_FILE"
chmod 600 "$VAULT_PASS_FILE"

plain="$(mktemp)"
trap 'rm -f "$plain"' EXIT
cat >"$plain" <<VAULT
---
# Rendered from .env by scripts/init-secrets.sh. Do not edit by hand; edit .env and re-run.
vault_lab_admin_user: "${LAB_ADMIN_USER}"
vault_lab_admin_password: "${LAB_ADMIN_PASSWORD}"
vault_windows_admin_password: "${WINDOWS_ADMIN_PASSWORD}"
vault_ad_safe_mode_password: "${AD_SAFE_MODE_PASSWORD}"
vault_ad_user_password: "${AD_USER_PASSWORD}"
VAULT
ansible-vault encrypt --vault-password-file "$VAULT_PASS_FILE" --output "$VAULT_FILE" "$plain" >/dev/null
echo "Rendered encrypted $VAULT_FILE"

if [[ "${PROXMOX_API_TOKEN_SECRET:-}" == CHANGE_ME* ]]; then
  echo "NOTE: Path A needs PROXMOX_* values in .env (API token, host, node, storage). Path B does not."
fi
