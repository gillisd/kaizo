module RuboCop
  module Cop
    module Kaizo
      # Checks for method calls nested too deeply in argument positions.
      #
      # A call whose arguments are themselves the results of other calls --
      # `foo(SomeClass.new(another("bar").chain))` -- packs several steps into one
      # expression. Giving the intermediate results descriptive names (or extracting
      # a method) almost always reads better and is easier to debug than peeling
      # parentheses apart. The point is not the assignment but the name: it should
      # say what the value is, so the step documents itself.
      #
      # By default only nested *parentheses* count: `assert_equal 1, parse(input)`
      # has one pair to read, `assert_equal(1, parse(input))` has two. Set
      # `OnlyConsiderParentheses: false` to count calls written without them too.
      # Under the default, a call without parentheses adds no level, but calls in
      # its arguments still nest within whatever encloses it: `foo(bar baz(1))` is
      # one level deep.
      #
      # Only nesting through *argument* positions is counted; a receiver chain such
      # as `user.account.owner.name` is a separate concern. Operator methods
      # (`a + b`, `arr[i]`) and assignments (`user.name = value`) never count, and
      # calls to `AllowedMethods` are exempt; whatever they are given is measured
      # on its own.
      # Depth is measured from each outermost call and reported once. There is no
      # autocorrection: choosing the intermediate name is a design decision.
      #
      # == Configuration
      #
      # [+Max+] Deepest allowed nesting of calls in argument positions; +1+
      #         permits one nested call. Default: +1+.
      # [+OnlyConsiderParentheses+] Whether a call must parenthesize its
      #                             arguments to count toward depth. Default:
      #                             +true+.
      # [+AllowedMethods+] Calls to these methods neither count toward depth
      #                    nor get flagged. Default: none.
      #
      #   Kaizo/NestedMethodCalls:
      #     Max: 2
      #     AllowedMethods:
      #       - expect      # don't count RSpec's expect(...) wrapper
      #
      # @example Max: 1 (default)
      #   # bad
      #   foo(SomeClass.new(another("bar").chain))
      #
      #   # bad
      #   wrap(parse(read(io)))
      #
      #   # good - a name that documents what the value is
      #   parsed_config = parse(read(io))
      #   wrap(parsed_config)
      #
      #   # good - chain the steps in reading order
      #   read(io)
      #     .then { |text| parse(text) }
      #     .then { |config| wrap(config) }
      #
      #   # good - a single nested call is allowed
      #   wrap(parse(input))
      #
      # @example Max: 0, OnlyConsiderParentheses: true (default)
      #   # bad
      #   assert_equal("1", run_ruby(script))
      #
      #   # good
      #   assert_equal "1", run_ruby(script)
      #
      # @example Max: 0, OnlyConsiderParentheses: false
      #   # bad
      #   assert_equal("1", run_ruby(script))
      #
      #   # bad
      #   assert_equal "1", run_ruby(script)
      #
      class NestedMethodCalls < Base
        include AllowedMethods

        exclude_limit "Max"

        MSG = "Avoid nesting method calls in arguments. Use Object#then with multiline " \
              "chaining or name an intermediate result instead. [%<depth>d/%<max>d]".freeze

        # Node types whose children sit in argument position -- looked through to
        # reach nested calls (but never into a block body).
        TRANSPARENT_ARGUMENT_TYPES = %i[array hash begin pair splat kwsplat].freeze

        def on_send(node)
          return unless enclosing_call?(node)
          return if nested_in_enclosing_call?(node)

          max = cop_config["Max"]
          depth = nesting_depth(node)
          return unless max && depth > max

          add_offense(node, message: format(MSG, depth:, max:)) do
            self.max = depth
          end
        end
        alias on_csend on_send

        private

        # Longest chain of significant calls reachable through this call's
        # argument positions. Receivers and block bodies are not traversed. A
        # call that counts only because its receiver has parentheses, such as
        # `order` in `where(x).order column(y)`, adds no level of its own.
        def nesting_depth(call)
          nested = argument_calls(call)
          return 0 if nested.empty?

          deepest = nested.map { nesting_depth(it) }.max
          counted_form?(call) ? deepest + 1 : deepest
        end

        def argument_calls(call)
          call.arguments.flat_map { calls_in(it) }
        end

        # Significant calls at the top of an argument expression, seen through
        # array/hash literals and command calls but never into a block body.
        def calls_in(node)
          return calls_in(node.send_node) if node.any_block_type?
          return [node] if significant_call?(node)
          return argument_calls(node) if command_call?(node)
          return [] unless TRANSPARENT_ARGUMENT_TYPES.include?(node.type)

          node.children.flat_map { calls_in(it) }
        end

        # A call reads as a real nested step -- rather than a plain receiver
        # chain like `user.account.owner.name` -- only when it, or some call in
        # its receiver chain, takes arguments in a form that counts (see
        # `counted_form?`). An operator's arguments do not, such as the index in
        # `users[0].name`. Bare reader chains are the planned chaining cop's
        # concern, while `another("bar").chain` still counts.
        def significant_call?(node)
          countable_call?(node) && chain_takes_arguments?(node)
        end

        def chain_takes_arguments?(node)
          return false unless node&.call_type?

          takes_counted_arguments?(node) || chain_takes_arguments?(node.receiver)
        end

        def takes_counted_arguments?(node)
          node.arguments.any? && !node.operator_method? && counted_form?(node)
        end

        # Whether `node` adds a level around its arguments.
        def enclosing_call?(node)
          countable_call?(node) && counted_form?(node)
        end

        # A call whose missing parentheses keep it from counting. It adds no
        # level of its own, but the calls in its arguments still nest within
        # whatever encloses it, as `baz(1)` does in `foo(bar baz(1))`.
        def command_call?(node)
          countable_call?(node) && !counted_form?(node)
        end

        def countable_call?(node)
          node.call_type? &&
            !node.operator_method? &&
            !node.assignment_method? &&
            !allowed_method?(node.method_name)
        end

        def counted_form?(node)
          node.parenthesized? || !only_parentheses?
        end

        def only_parentheses?
          cop_config.fetch("OnlyConsiderParentheses", true)
        end

        # Whether an enclosing call already accounts for `node`: it sits in that
        # call's argument list, directly or through something `calls_in` sees
        # through.
        def nested_in_enclosing_call?(node)
          parent = node.parent
          return false unless parent
          return true if argument_of?(parent, node) && enclosing_call?(parent)

          reached_through?(parent, node) && nested_in_enclosing_call?(parent)
        end

        def argument_of?(parent, node)
          parent.call_type? && parent.arguments.any? { it.equal?(node) }
        end

        # A parent an outer call sees through to reach `node`: any literal
        # container, a command call's arguments, or a block -- but only via the
        # call it is attached to, never its body.
        def reached_through?(parent, node)
          return true if TRANSPARENT_ARGUMENT_TYPES.include?(parent.type)
          return command_call?(parent) if argument_of?(parent, node)

          parent.any_block_type? && parent.send_node.equal?(node)
        end
      end
    end
  end
end
