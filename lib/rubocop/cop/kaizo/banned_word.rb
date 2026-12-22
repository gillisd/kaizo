module RuboCop
  module Cop
    module Kaizo
      # Checks for overused words in names, comments, and strings.
      #
      # Generated code leans on a handful of impressive-sounding words that say
      # little about the thing they label. A `corpus` is usually just the
      # documents, the examples, or the files; saying which one is clearer.
      #
      # Names are checked where the file introduces them: classes, modules,
      # constants, methods, parameters, assigned variables, and the symbols given
      # to `attr_reader` and its siblings, `define_method`, `alias`, `let`,
      # `subject`, `Struct.new`, and `Data.define`. Using a name defined elsewhere
      # is never flagged, since it may belong to a library; other symbols are left
      # alone for the same reason. Comments and string text are checked throughout.
      #
      # A word is matched whole and case-insensitively, including as one part of
      # a longer name: `corpus` matches `TrainingCorpus` and `corpus_path`, but
      # not `corpuscle`. There is no autocorrection: the better word depends on
      # what the thing is.
      #
      # == Configuration
      #
      # [+BannedWords+] Words to flag. Each entry is a single word made of
      #                 letters only; list other forms, such as plurals,
      #                 separately. Default: +corpus+, +corpora+.
      # [+CheckStrings+] Whether to check string text as well as names and
      #                  comments. Turn it off when strings mostly hold keys or
      #                  paths chosen by someone else. Default: +true+.
      #
      #   Kaizo/BannedWord:
      #     inherit_mode:
      #       merge:
      #         - BannedWords
      #     BannedWords:
      #       - leverage
      #     CheckStrings: false
      #
      # @example
      #   # bad
      #   # Loads the corpus.
      #   def load_corpus(dir)
      #   end
      #
      #   # good
      #   # Loads the support tickets.
      #   def load_tickets(dir)
      #   end
      #
      class BannedWord < Base
        MSG = "Avoid the banned word `%<word>s`; name what it actually is.".freeze

        # The words inside prose or an identifier: `HTTPCorpus_path` holds
        # `HTTP`, `Corpus`, and `path`.
        WORD = /\p{Lu}+(?!\p{Ll})|\p{Lu}?\p{Ll}+/
        TERMINAL_CODE = /\\(?:e|033|x1b)\[[\d;]*[a-z]/i
        ESCAPE_SEQUENCE = /#{TERMINAL_CODE}|\\(?:u\h{4}|u\{[\h ]+\}|x\h{1,2}|[0-7]{1,3}|.)/m

        ATTRIBUTE_METHODS = [:attr, :attr_reader, :attr_writer, :attr_accessor].freeze
        NAMING_METHODS = [
          :define_method, :define_singleton_method, :alias_method, :let, :let!, :subject, :subject!
        ].freeze
        MEMBER_METHODS = { new: :Struct, define: :Data }.freeze
        RESTRICT_ON_SEND = [*ATTRIBUTE_METHODS, *NAMING_METHODS, *MEMBER_METHODS.keys].freeze

        def on_new_investigation
          processed_source.comments.each { |comment| check(comment.source_range) }
        end

        def on_str(node)
          return unless cop_config.fetch("CheckStrings", true)
          return if node.parent&.dsym_type?

          check(node.heredoc? ? node.loc.heredoc_body : node.source_range)
        end

        def on_class(node)
          check(node.identifier.loc.name)
        end
        alias on_module on_class

        # Every other node that introduces a name keeps it in `loc.name`, which
        # is nil for an anonymous parameter such as `*` or `&`.
        def on_name(node)
          check(node.loc.name) if node.loc.name
        end
        alias on_def on_name
        alias on_defs on_name
        alias on_casgn on_name
        alias on_lvasgn on_name
        alias on_ivasgn on_name
        alias on_cvasgn on_name
        alias on_gvasgn on_name
        alias on_match_var on_name
        alias on_arg on_name
        alias on_optarg on_name
        alias on_restarg on_name
        alias on_kwarg on_name
        alias on_kwoptarg on_name
        alias on_kwrestarg on_name
        alias on_blockarg on_name
        alias on_shadowarg on_name

        def on_alias(node)
          check(node.new_identifier.source_range)
        end

        def on_send(node)
          introduced_names(node)
            .select(&:sym_type?)
            .each { |name| check(name.source_range) }
        end

        private

        def introduced_names(node)
          return node.arguments.first(1) if NAMING_METHODS.include?(node.method_name)
          return node.arguments if ATTRIBUTE_METHODS.include?(node.method_name) || member_list?(node)

          []
        end

        def member_list?(node)
          node.receiver&.const_type? && node.receiver.short_name == MEMBER_METHODS[node.method_name]
        end

        def check(range)
          readings(range.source)
            .flat_map { |text| banned_offsets(text) }
            .uniq
            .each { |first, last| flag(range.adjust(begin_pos: first, end_pos: last - range.size)) }
        end

        # A backslash is an escape in some literals and plain text in others and
        # in comments, so the source is read both ways: as written, and with
        # escape sequences blanked out, which keeps the `n` of `\n` from running
        # into the word after it. Blanking keeps the length, so offsets line up.
        def readings(source)
          [source, source.gsub(ESCAPE_SEQUENCE) { |escape| " " * escape.length }]
        end

        def banned_offsets(text)
          text
            .to_enum(:scan, WORD)
            .map { Regexp.last_match }
            .select { |match| banned_words.include?(match[0].downcase) }
            .map { |match| match.offset(0) }
        end

        def flag(range)
          add_offense(range, message: format(MSG, word: range.source))
        end

        def banned_words
          @banned_words ||= Array(cop_config["BannedWords"]).to_set { |word| word.to_s.downcase }
        end
      end
    end
  end
end
