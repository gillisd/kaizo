RSpec.describe RuboCop::Cop::Kaizo::NestedMethodCalls, :config do
  let(:cop_config) { { "Max" => 1, "AllowedMethods" => [] } }

  it "registers one offense for the canonical nested example" do
    expect_offense(<<~RUBY)
      foo(SomeClass.new(another("bar").chain))
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/1]
    RUBY
  end

  it "registers an offense for two-deep argument nesting" do
    expect_offense(<<~RUBY)
      wrap(parse(read(io)))
      ^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/1]
    RUBY
  end

  it "descends through hash-literal arguments" do
    expect_offense(<<~RUBY)
      build(user: make(parse(input)))
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/1]
    RUBY
  end

  it "allows a single nested call" do
    expect_no_offenses("wrap(parse(input))")
  end

  it "does not count a bare value argument" do
    expect_no_offenses("foo(bar)")
  end

  it "does not count a receiver chain argument (chaining is separate)" do
    expect_no_offenses("present(user.account.owner.name)")
  end

  it "does not count a receiver chain argument even at Max: 0" do
    cop_config["Max"] = 0
    expect_no_offenses("present(user.account.owner.name)")
  end

  it "does not count a plain receiver chain" do
    expect_no_offenses("user.account.owner.name")
  end

  it "reports a block-bearing argument call only once" do
    expect_offense(<<~RUBY)
      foo(arr.reduce(seed(deep(x))) { })
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [3/1]
    RUBY
  end

  it "respects Max" do
    cop_config["Max"] = 2
    expect_no_offenses("wrap(parse(read(io)))")
  end

  context "with AllowedMethods" do
    let(:cop_config) { { "Max" => 1, "AllowedMethods" => ["wrap"] } }

    it "does not flag an allowed outer method" do
      expect_no_offenses("wrap(parse(read(io)))")
    end
  end

  context "with OnlyConsiderParentheses on, at Max: 0" do
    let(:cop_config) { { "Max" => 0, "OnlyConsiderParentheses" => true } }

    it "flags the parenthesized nesting inside a command call" do
      expect_offense(<<~RUBY)
        assert_equal 3, retry_test(Flaky.new(passes_on: 9)).runs
                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "accepts the same code once the intermediate result is named" do
      expect_no_offenses(<<~RUBY)
        runs = Flaky.new(passes_on: 9).runs
        assert_equal 3, retry_test(runs)
      RUBY
    end

    it "accepts a call passed to a command call" do
      expect_no_offenses('assert_equal "1", run_ruby(script)')
    end

    it "flags a call passed to a parenthesized call" do
      expect_offense(<<~RUBY)
        assert_equal("1", run_ruby(script))
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "does not read code inside a string argument" do
      expect_no_offenses(<<~'RUBY')
        assert_equal "x\n1\n", run_ruby("print Data.define(:x).new(x: 1).to_csv")
      RUBY
    end

    it "sees through a command call to the parentheses inside it" do
      expect_offense(<<~RUBY)
        foo(bar baz(1))
        ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "adds no level for a command call on a parenthesized receiver" do
      expect_offense(<<~RUBY)
        wrap(User.where(active: true).order column(name))
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "is the default when the option is unset" do
      cop_config.delete("OnlyConsiderParentheses")
      expect_no_offenses('assert_equal "1", run_ruby(script)')
    end

    it "reports the parenthesized call rather than the command around it" do
      expect_offense(<<~RUBY)
        puts [wrap(parse(input))]
              ^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "passes inner depth through a command call on a parenthesized receiver" do
      expect_offense(<<~RUBY)
        wrap(User.where(a: 1).order column(name(1)))
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
      RUBY
    end

    it "reports once through a command call" do
      expect_offense(<<~RUBY)
        foo(bar baz(qux(1)))
        ^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
      RUBY
    end

    it "does not count an inner call without parentheses" do
      expect_no_offenses("foo bar(baz 1)")
    end

    it "counts only the parenthesized levels" do
      expect_offense(<<~RUBY)
        foo(bar(baz 1))
        ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end
  end

  context "with OnlyConsiderParentheses off, at Max: 0" do
    let(:cop_config) { { "Max" => 0, "OnlyConsiderParentheses" => false } }

    it "flags a call passed to a parenthesized call" do
      expect_offense(<<~RUBY)
        assert_equal("1", run_ruby(script))
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "flags a call passed to a command call" do
      expect_offense(<<~RUBY)
        assert_equal "1", run_ruby(script)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
      RUBY
    end

    it "counts every level and reports once" do
      expect_offense(<<~RUBY)
        foo bar baz(1)
        ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
        puts [wrap(parse(input))]
        ^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
      RUBY
    end
  end

  [true, false].each do |only_parentheses|
    context "with calls that never count, OnlyConsiderParentheses: #{only_parentheses}" do
      let(:cop_config) do
        { "Max" => 0, "OnlyConsiderParentheses" => only_parentheses, "AllowedMethods" => ["expect"] }
      end

      it "does not treat attribute assignment as an enclosing call" do
        expect_no_offenses(<<~RUBY)
          test.failures = [::Minitest::Assertion.new("Expected 1 to be success?.")]
        RUBY
      end

      it "does not treat an operator or index assignment as an enclosing call" do
        expect_no_offenses(<<~RUBY)
          list << parse(line)
          cache[key] = fetch(key)
        RUBY
      end

      it "still flags nesting on the right of an assignment" do
        expect_offense(<<~RUBY)
          test.failures = wrap(parse(line))
                          ^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "still flags nesting inside an allowed method's arguments" do
        expect_offense(<<~RUBY)
          expect(wrap(parse(line)))
                 ^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "measures nesting on its own inside something that never counts" do
        expect_offense(<<~RUBY)
          foo(total + parse(read(io)))
                      ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo(expect(parse(read(io))))
                     ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo(expect parse(read(io)))
                     ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo(user.name = parse(read(io)))
                          ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "does not count them as the inner call" do
        expect_no_offenses(<<~RUBY)
          foo(expect(1))
          foo(expect parse(io))
          foo(parse(io) + tail)
          foo(total + parse(io))
          foo(list[index].name)
        RUBY
      end

      it "measures a block body on its own" do
        expect_offense(<<~RUBY)
          render(items.map { |x| wrap(parse(x)) })
                                 ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "does not count a call in a block body toward the outer call" do
        expect_no_offenses("render(items.map { |x| wrap(x) })")
      end

      it "measures nesting on its own inside other expressions" do
        expect_offense(<<~'RUBY')
          foo(x ? wrap(parse(x)) : z)
                  ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          super(wrap(parse(x)))
                ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          user.name ||= wrap(parse(x))
                        ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo("#{wrap(parse(x))}")
                 ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "follows safe navigation" do
        expect_offense(<<~RUBY)
          a&.foo(bar(baz(1)))
          ^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
          foo(a&.bar(1))
          ^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "takes the deepest of several arguments" do
        expect_offense(<<~RUBY)
          foo(bar(1), baz(qux(1)), bar(1))
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
        RUBY
      end

      it "sees through containers and splats" do
        expect_offense(<<~RUBY)
          foo([bar(1)])
          ^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo((bar(1)))
          ^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo(*bar(1))
          ^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
          foo(**bar(1))
          ^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "sees through a numbered-parameter block to its call" do
        expect_offense(<<~RUBY)
          foo(bar(baz(1)) { _1 })
          ^^^^^^^^^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [2/0]
        RUBY
      end

      it "measures a call used as a receiver" do
        expect_offense(<<~RUBY)
          foo.bar(baz(1)).qux
          ^^^^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end

      it "counts an implicit call" do
        expect_offense(<<~RUBY)
          foo.(bar(1))
          ^^^^^^^^^^^^ Avoid nesting method calls in arguments. Use Object#then with multiline chaining or name an intermediate result instead. [1/0]
        RUBY
      end
    end
  end
end
