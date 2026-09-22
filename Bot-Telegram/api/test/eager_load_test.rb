require "test_helper"

class EagerLoadTest < ActiveSupport::TestCase
  # Production boots with eager loading on, which is where constant clashes
  # between a model and a controller namespace surface. The rest of the suite
  # runs lazily and would miss them.
  test "every constant in the app loads without clashing" do
    assert_nothing_raised { Rails.application.eager_load! }
  end
end
