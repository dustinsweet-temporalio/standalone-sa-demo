# frozen_string_literal: true

require 'securerandom'
require 'temporalio/client'
require_relative 'temporal_connection'
require_relative 'activities'

# Search Attribute keys are typed and reusable - define once, use everywhere.
TENANT_ID_KEY = Temporalio::SearchAttributes::Key.new(
  'tenant_id',
  Temporalio::SearchAttributes::IndexedValueType::KEYWORD
)

tenant_id  = ENV.fetch('TENANT_ID', "tenant-#{SecureRandom.hex(4)}")
task_queue = ENV.fetch('TEMPORAL_TASK_QUEUE', 'standalone-sleep-demo')

puts "Using tenant_id search attribute: #{tenant_id}"

client = Demo.connect_with_retry

# Belt-and-suspenders: even with forceSearchAttributesCacheRefreshOnRead
# enabled, Temporal's own tracker (temporalio/temporal#6195) notes this can
# still be occasionally flaky right after a search attribute is created.
# Retry a couple times on that specific error rather than failing the demo.
handle = nil
attempts = 0
begin
  handle = client.start_activity(
    Demo::SleepActivity,
    30,
    id: "sleep-#{SecureRandom.hex(4)}",
    task_queue:,
    start_to_close_timeout: 60,
    search_attributes: Temporalio::SearchAttributes.new({ TENANT_ID_KEY => tenant_id })
  )
rescue Temporalio::Error::RPCError => e
  attempts += 1
  raise if attempts >= 10 || !e.message.include?('no mapping defined')

  warn "tenant_id search attribute not visible to this frontend node yet, retrying (#{attempts})..."
  sleep 1
  retry
end

puts "Started standalone activity id=#{handle.id} run_id=#{handle.run_id}"

# Prove the attribute is actually in the visibility store - query for it
# while the activity is still running. (Real code should not string-
# interpolate untrusted values into a list filter; tenant_id here is our
# own SecureRandom-generated value, so it's safe for this demo.)
sleep 2 # small buffer for the visibility store to index the new execution
found = client.list_activities("tenant_id = '#{tenant_id}'").to_a
puts "ListActivities(tenant_id = '#{tenant_id}') -> #{found.map(&:activity_id)}"

puts 'Waiting for the activity to finish (it just sleeps 30s)...'
result = handle.result
puts "Done: #{result}"
