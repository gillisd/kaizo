require_relative "lib/kaizo/version"

Gem::Specification.new do
  it.name = "kaizo"
  it.version = Kaizo::VERSION
  it.authors = ["David Gillis"]
  it.email = ["david@flipmine.com"]

  it.summary = "A strict, punishing set of RuboCop design cops for AI-agent-authored Ruby."
  it.description = "RuboCop cops that hold AI-agent-authored Ruby to a demanding design bar: " \
                   "they bound positional, keyword, and total argument counts, flag agent-noun " \
                   "class names, flag calls nested too deeply in arguments, and keep spec " \
                   "comments and descriptions as structure -- applying steady pressure toward " \
                   "good domain modeling and away from primitive obsession."
  it.homepage = "https://github.com/flipmine/kaizo"
  it.license = "MIT"
  it.required_ruby_version = ">= 4.0"

  it.metadata["source_code_uri"] = it.homepage
  it.metadata["changelog_uri"] = "#{it.homepage}/blob/master/CHANGELOG.md"
  it.metadata["default_lint_roller_plugin"] = "Kaizo::Plugin"
  it.metadata["rubygems_mfa_required"] = "true"

  it.files = Dir["lib/**/*.rb", "config/**/*.yml", "CHANGELOG.md", "LICENSE.txt", "README.md"]
  it.require_paths = ["lib"]

  it.add_dependency "lint_roller", "~> 1.1"
  it.add_dependency "rubocop", ">= 1.90.0"
end
