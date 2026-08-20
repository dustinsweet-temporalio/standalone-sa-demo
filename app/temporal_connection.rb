# frozen_string_literal: true

require 'temporalio/client'

module Demo
  # The temporal dev server takes a couple seconds to come up, and compose
  # doesn't wait for it, so retry the initial connect for a bit.
  def self.connect_with_retry(interceptors: [])
    address   = ENV.fetch('TEMPORAL_ADDRESS', 'localhost:7233')
    namespace = ENV.fetch('TEMPORAL_NAMESPACE', 'default')

    attempts = 0
    begin
      Temporalio::Client.connect(address, namespace, interceptors:)
    rescue StandardError => e
      attempts += 1
      raise if attempts >= 30

      warn "Waiting for Temporal server at #{address} (#{e.class}: #{e.message})..."
      sleep 2
      retry
    end
  end
end
