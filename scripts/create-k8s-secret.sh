#!/usr/bin/env bash
# Creates the infraflow-secret Kubernetes Secret from the local .env (never committed).
set -euo pipefail

context="${1:-kind-kind}"
namespace="${2:-infraflow}"
env_file="${3:-.env}"

[[ -f "$env_file" ]] || { echo "Missing $env_file. Copy .env.example to .env first." >&2; exit 1; }

read_env_value() {
  local line value
  line="$(grep -E "^${1}=" "$env_file" | tail -n 1 || true)"
  value="${line#*=}"; value="${value%$'\r'}"
  if [[ "$value" == \"*\" && "$value" == *\" ]]; then value="${value:1:${#value}-2}"
  elif [[ "$value" == \'*\' && "$value" == *\' ]]; then value="${value:1:${#value}-2}"; fi
  printf '%s' "$value"
}

SECRET_KEY="$(read_env_value SECRET_KEY)"
DB_USER="$(read_env_value DB_USER)"
DB_PASSWORD="$(read_env_value DB_PASSWORD)"
MYSQL_ROOT_PASSWORD="$(read_env_value MYSQL_ROOT_PASSWORD)"
: "${SECRET_KEY:?SECRET_KEY is required}"; : "${DB_USER:?DB_USER is required}"; : "${DB_PASSWORD:?DB_PASSWORD is required}"

args=(--from-literal=SECRET_KEY="$SECRET_KEY" --from-literal=DB_USER="$DB_USER"
      --from-literal=DB_PASSWORD="$DB_PASSWORD"
      --from-literal=MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-$DB_PASSWORD}")

for key in STRIPE_PUBLIC_KEY STRIPE_SECRET_KEY SOCIAL_AUTH_GOOGLE_OAUTH2_KEY \
           SOCIAL_AUTH_GOOGLE_OAUTH2_SECRET EMAIL_HOST_USER EMAIL_HOST_PASSWORD; do
  v="$(read_env_value "$key")"
  [[ -n "$v" ]] && args+=(--from-literal="$key=$v") && echo "Including optional key: $key"
done

kubectl --context "$context" create namespace "$namespace" --dry-run=client -o yaml | kubectl --context "$context" apply -f -
kubectl --context "$context" -n "$namespace" create secret generic infraflow-secret "${args[@]}" \
  --dry-run=client -o yaml | kubectl --context "$context" apply -f -
echo "Updated $namespace/infraflow-secret from $env_file."
