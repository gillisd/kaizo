require "kaizo"
require "rubocop/rspec/support"
require_relative "support/readme_examples"

RSpec.configure do
  it.disable_monkey_patching!
  it.raise_errors_for_deprecations!
  it.raise_on_warning = true
  it.fail_if_no_examples = true

  it.example_status_persistence_file_path = ".rspec_status"
  it.order = :random
  Kernel.srand it.seed
end
