ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Daily mission coins depend on the day the tests run: off by default so the
# coin tests stay exact. test/services/daily_missions_test.rb turns them on.
DailyMissions.rewards_enabled = false

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

# Gives integration tests access to sign_in / sign_out
class ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
end
