# frozen_string_literal: true

require 'temporalio/activity'

module Demo
  class SleepActivity < Temporalio::Activity::Definition
    def execute(seconds)
      Temporalio::Activity::Context.current.logger.info("Sleeping for #{seconds}s")
      sleep(seconds)
      "slept #{seconds}s"
    end
  end
end
