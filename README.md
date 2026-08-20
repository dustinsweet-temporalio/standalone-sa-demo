# Standalone Activity + custom Search Attribute demo (Ruby SDK)

Minimal Docker Compose setup that:

1. Runs an ephemeral Temporal dev server (`temporalio/temporal:latest`).
2. Registers a custom Search Attribute, `tenant_id` (type `Keyword`), on the
   `default` namespace.
3. Runs a Worker that registers exactly one Activity (`Demo::SleepActivity`)
   - there's no Workflow anywhere in this project.
4. Runs a one-shot "starter" that starts that Activity **as a Standalone
   Activity** (`client.start_activity`, not from inside a Workflow) with a
   random `tenant_id` value attached as a Search Attribute, then queries the
   visibility store for it while the activity is still running.

## Run it

```bash
docker compose up --build
```

- `temporal` - Web UI at http://localhost:8233, gRPC at localhost:7233
- `setup` - one-shot, registers the `tenant_id` Search Attribute, then exits
- `worker` - polls `standalone-sleep-demo`
- `starter` - runs once: generates a tenant_id, starts the activity with it,
  queries `ListActivities` for that tenant_id, waits ~30s, prints the result,
  exits

`docker compose logs starter` shows the tenant_id, the activity handle, and
the `ListActivities` result proving the attribute is searchable. You can also
open http://localhost:8233, go to the activity list view, and filter with
a query like `tenant_id = "tenant-xxxxxxxx"` using the value printed in the
starter logs.

## How the Search Attribute gets set

Unlike headers, this is direct - no interceptor needed:

```ruby
TENANT_ID_KEY = Temporalio::SearchAttributes::Key.new(
  'tenant_id',
  Temporalio::SearchAttributes::IndexedValueType::KEYWORD
)

client.start_activity(
  Demo::SleepActivity,
  30,
  id: "sleep-#{SecureRandom.hex(4)}",
  task_queue: task_queue,
  start_to_close_timeout: 60,
  search_attributes: Temporalio::SearchAttributes.new({ TENANT_ID_KEY => tenant_id })
)
```

The only prerequisite is that the Search Attribute key has to exist on the
namespace before you can set a value for it - that's what the `setup`
service's `temporal operator search-attribute create` call is for
(`setup/create_search_attribute.sh`). In a real environment you'd run that
once against your namespace (or via Terraform/`tcld` for Temporal Cloud), not
on every deploy.

Querying it later is just a List Filter, same as workflow visibility:

```ruby
client.list_activities("tenant_id = '#{tenant_id}'")
```

## Heads up

- **Standalone Activities** are a Public Preview feature as of this writing
  (Ruby SDK `>= 1.5.0`, `temporal` CLI `>= 1.7.0`, Server `>= 1.31.0`). APIs
  may still shift before GA.
- The dev server is started with
  `--dynamic-config-value system.forceSearchAttributesCacheRefreshOnRead=true`.
  Per the server source (`common/dynamicconfig/constants.go`), this setting
  "forces refreshing search attributes cache on a read operation, so we
  always get the latest data from DB" - i.e. it bypasses the cache entirely.
  Without it, there's a window right after `search-attribute create` where a
  frontend node can still reject `tenant_id` with `no mapping defined for
  search attribute tenant_id`, because it hasn't refreshed its cached copy of
  the namespace's search attribute mappings yet. This is a dev-only flag
  (see [temporalio/temporal#6195](https://github.com/temporalio/temporal/issues/6195)
  for the underlying propagation-delay behavior) - don't carry it into a
  production config without checking what it does to your visibility store's
  read load.
- `starter.rb` also retries `start_activity` a few times if it hits that
  specific "no mapping defined" error, since the linked issue notes the
  propagation delay can still be occasionally flaky even with the flag set
  correctly.
- `docker compose down` to tear everything down; the dev server uses an
  in-memory SQLite DB, so there's nothing to clean up on disk. If you run
  `docker compose up` again without `down`, the `setup` container will hit
  "already exists" on the search-attribute create call - that's handled and
  won't fail the run.
