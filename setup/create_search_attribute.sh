#!/bin/sh
set -e

# Wait for the dev server to be reachable (namespace describe is a cheap,
# always-available readiness probe - the "default" namespace is created
# automatically by `server start-dev`).
until temporal operator namespace describe --address temporal:7233 --namespace default > /dev/null 2>&1; do
  echo "waiting for temporal server..."
  sleep 2
done

# Register the custom Search Attribute. If it already exists (e.g. you
# restarted the stack without tearing down the temporal container), that's
# fine - don't fail the whole compose run over it.
temporal operator search-attribute create \
  --address temporal:7233 \
  --namespace default \
  --name tenant_id \
  --type Keyword \
  || echo "tenant_id search attribute already exists, continuing"

echo "tenant_id search attribute ready."
