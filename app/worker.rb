# frozen_string_literal: true

require 'temporalio/worker'
require_relative 'temporal_connection'
require_relative 'activities'

client     = Demo.connect_with_retry
task_queue = ENV.fetch('TEMPORAL_TASK_QUEUE', 'standalone-sleep-demo')

worker = Temporalio::Worker.new(
  client:,
  task_queue:,
  activities: [Demo::SleepActivity]
)

puts "Worker polling task queue '#{task_queue}'..."
worker.run(shutdown_signals: %w[SIGINT SIGTERM])
