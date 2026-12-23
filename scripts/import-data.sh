#!/usr/bin/env bash
# One-time import of the old SQLite data and product images into the Kubernetes MySQL.
# Run from the repo root AFTER the pods are Running. Safe to re-run (loaddata upserts by pk).
set -euo pipefail
ctx="${1:-kind-kind}"; ns="${2:-infraflow}"
k="kubectl --context $ctx -n $ns"

$k rollout status deployment/infraflow-django --timeout=300s
pod="$($k get pod -l app.kubernetes.io/name=django -o jsonpath='{.items[0].metadata.name}')"
echo "Using pod $pod"

$k cp data/nextron_data.json "$pod":/tmp/nextron_data.json -c django
$k exec "$pod" -c django -- python manage.py loaddata /tmp/nextron_data.json

# Product images live on the shared media volume (also served by Nginx).
$k exec "$pod" -c django -- mkdir -p /app/media
$k cp app/media/. "$pod":/app/media -c django

echo "Row counts:"
$k exec "$pod" -c django -- python manage.py shell -c "
from products.models import Product; from accounts.models import Register, Order
print('products', Product.objects.count(), 'users', Register.objects.count(), 'orders', Order.objects.count())"
