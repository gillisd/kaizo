require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "rubocop/rake_task"
require "gempilot/version_task"
require "gempilot/rbs_task"

RSpec::Core::RakeTask.new(:spec) do |spec|
  spec.pattern = FileList["spec/**/*_spec.rb"]
end

Gempilot::VersionTask.new
Gempilot::RBSTask.new
RuboCop::RakeTask.new

desc "Generate a new cop with a template"
task :new_cop, [:cop] do |_task, args|
  require "rubocop"

  cop_name = args.fetch(:cop) do
    warn "usage: bundle exec rake new_cop[Department/Name]"
    exit!
  end

  generator = RuboCop::Cop::Generator.new(cop_name)
  generator.write_source
  generator.write_spec
  generator.inject_require(root_file_path: "lib/rubocop/cop/kaizo_cops.rb")
  generator.inject_config(config_file_path: "config/default.yml")

  puts generator.todo
end

task default: [:spec, :rubocop]
