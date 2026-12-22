RSpec.describe RuboCop::Cop::Kaizo::PositionalArguments, :config do
  context "with `Max: 2`" do
    let(:cop_config) { { "Max" => 2 } }

    it "registers an offense for too many positional arguments" do
      expect_offense(<<~RUBY)
        def move(x, y, z)
            ^^^^ Method has too many positional arguments. [3/2]
        end
      RUBY
    end

    it "counts optional positional arguments" do
      expect_offense(<<~RUBY)
        def scale(x, y = 1, z = 2)
            ^^^^^ Method has too many positional arguments. [3/2]
        end
      RUBY
    end

    it "does not count keyword arguments" do
      expect_no_offenses(<<~RUBY)
        def configure(host, port:, timeout:, retries:)
        end
      RUBY
    end
  end

  context "with an operator method" do
    let(:cop_config) { { "Max" => 1 } }

    it "exempts element assignment (`[]=`)" do
      expect_no_offenses(<<~RUBY)
        def []=(key, value)
        end
      RUBY
    end

    it "exempts element reference with two indices (`[]`)" do
      expect_no_offenses(<<~RUBY)
        def [](row, column)
        end
      RUBY
    end

    it "exempts a singleton operator definition (`def self.[]=`)" do
      expect_no_offenses(<<~RUBY)
        def self.[]=(key, value)
        end
      RUBY
    end

    it "exempts a binary operator at `Max: 0`" do
      cop_config["Max"] = 0
      expect_no_offenses(<<~RUBY)
        def <=>(other)
        end
      RUBY
    end

    it "still registers an offense for a non-operator method" do
      expect_offense(<<~RUBY)
        def store(key, value)
            ^^^^^ Method has too many positional arguments. [2/1]
        end
      RUBY
    end

    it "exempts an operator defined with `define_method`" do
      expect_no_offenses(<<~RUBY)
        define_method(:[]=) { |key, value| nil }
      RUBY
    end

    it "exempts an operator defined with `define_singleton_method`" do
      expect_no_offenses(<<~RUBY)
        obj.define_singleton_method(:[]=) { |key, value| nil }
      RUBY
    end

    it "still registers an offense for a non-operator `define_method`" do
      expect_offense(<<~RUBY)
        define_method(:store) { |key, value| nil }
        ^^^^^^^^^^^^^ Method has too many positional arguments. [2/1]
      RUBY
    end

    it "still registers an offense for a dynamically named `define_method`" do
      expect_offense(<<~RUBY)
        define_method(name) { |key, value| nil }
        ^^^^^^^^^^^^^ Method has too many positional arguments. [2/1]
      RUBY
    end
  end

  context "with a method whose signature Ruby fixes" do
    let(:cop_config) { { "Max" => 1 } }

    it "exempts `respond_to_missing?`" do
      expect_no_offenses(<<~RUBY)
        def respond_to_missing?(name, include_private = false)
        end
      RUBY
    end

    it "exempts a singleton definition" do
      expect_no_offenses(<<~RUBY)
        def self.respond_to_missing?(name, include_private = false)
        end
      RUBY
    end

    it "exempts a definition through `define_method`" do
      expect_no_offenses(<<~RUBY)
        define_method(:respond_to?) { |name, include_all = false| true }
      RUBY
    end

    it "exempts a single-argument hook at `Max: 0`" do
      cop_config["Max"] = 0
      expect_no_offenses(<<~RUBY)
        def self.inherited(subclass)
        end
      RUBY
    end

    it "still registers an offense for `initialize`, whose signature is the author's" do
      expect_offense(<<~RUBY)
        def initialize(host, port)
            ^^^^^^^^^^ Method has too many positional arguments. [2/1]
        end
      RUBY
    end

    it "counts the `initialize` of a `Class.new` block" do
      expect_offense(<<~RUBY)
        Class.new do
          def initialize(host, port)
              ^^^^^^^^^^ Method has too many positional arguments. [2/1]
          end
        end
      RUBY
    end

    it "exempts `const_defined?`" do
      expect_no_offenses(<<~RUBY)
        def const_defined?(name, inherit = true)
        end
      RUBY
    end

    it "keeps the exemption when `AllowedMethods` is overridden" do
      cop_config["AllowedMethods"] = ["initialize"]
      expect_no_offenses(<<~RUBY)
        def respond_to_missing?(name, include_private = false)
        end
      RUBY
    end

    it "lists only methods Ruby really defines" do
      owners = [Object, Class, Exception, Comparable]
      defined_names = owners.flat_map { |owner| owner.instance_methods + owner.private_instance_methods }
      conversions = [:coerce, :deconstruct_keys, :marshal_load, :_dump, :_load]
      listed = RuboCop::Cop::Kaizo::ArgumentCounting::RUBY_PROTOCOL_METHODS
      expect(listed - defined_names).to match_array(conversions)
    end
  end

  context "with `AllowedMethods`" do
    let(:cop_config) { { "Max" => 1, "AllowedMethods" => ["initialize"] } }

    it "exempts a listed method" do
      expect_no_offenses(<<~RUBY)
        def initialize(host, port)
        end
      RUBY
    end

    it "still registers an offense for an unlisted method" do
      expect_offense(<<~RUBY)
        def connect(host, port)
            ^^^^^^^ Method has too many positional arguments. [2/1]
        end
      RUBY
    end
  end

  context "with the shipped default configuration" do
    subject(:shipped_cop) { described_class.new(shipped_config) }

    let(:shipped_config) { RuboCop::ConfigLoader.load_file("config/default.yml") }

    it "inspects spec trees, because positional pressure is universal" do
      builder = project_path("spec/support/builders.rb")
      expect(shipped_cop.relevant_file?(builder)).to be(true)
    end

    it "inspects test trees" do
      builder = project_path("test/support/builders.rb")
      expect(shipped_cop.relevant_file?(builder)).to be(true)
    end

    it "inspects application code" do
      model = project_path("app/models/order.rb")
      expect(shipped_cop.relevant_file?(model)).to be(true)
    end

    def project_path(relative)
      "#{Dir.pwd}/#{relative}"
    end
  end
end
