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
      # to `attr_reader` and its siblings, `define_method`, `let`, `subject`,
      # `Struct.new`, and `Data.define`. Using a name defined elsewhere is never
      # flagged, since it may belong to a library. Comments and string text are
      # checked throughout.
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
        ESCAPE_SEQUENCE = /\\./m

        STRING_TOKENS = [:tSTRING, :tSTRING_CONTENT].freeze
        ATTRIBUTE_METHODS = [:attr, :attr_reader, :attr_writer, :attr_accessor].freeze
        NAMING_METHODS = [
          :define_method, :define_singleton_method, :alias_method, :let, :let!, :subject, :subject!
        ].freeze
        MEMBER_METHODS = { new: :Struct, define: :Data }.freeze
        RESTRICT_ON_SEND = [*ATTRIBUTE_METHODS, *NAMING_METHODS, *MEMBER_METHODS.keys].freeze

        def on_new_investigation
          processed_source.tokens.each do |token|
            check(token.pos) if token.comment? || string_to_check?(token)
          end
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

        def on_send(node)
          introduced_names(node)
            .select(&:sym_type?)
            .each { |name| check(name.source_range) }
        end

        private

        def string_to_check?(token)
          cop_config.fetch("CheckStrings", true) && STRING_TOKENS.include?(token.type)
        end

        def introduced_names(node)
          return node.arguments.first(1) if NAMING_METHODS.include?(node.method_name)
          return node.arguments if ATTRIBUTE_METHODS.include?(node.method_name) || member_list?(node)

          []
        end

        def member_list?(node)
          node.receiver&.const_type? && node.receiver.short_name == MEMBER_METHODS[node.method_name]
        end

        def check(range)
          readable_text(range).scan(WORD) do |word|
            next unless banned_words.include?(word.downcase)

            start = range.begin_pos + Regexp.last_match.begin(0)
            add_offense(range.with(begin_pos: start, end_pos: start + word.length), message: format(MSG, word:))
          end
        end

        # Blanks out escape sequences, so the `n` of `\n` does not run into the
        # word after it. The length is kept so offsets still line up.
        def readable_text(range)
          range.source.gsub(ESCAPE_SEQUENCE, "  ")
        end

        def banned_words
          @banned_words ||= Array(cop_config["BannedWords"]).to_set(&:downcase)
        end
      end
    end
  end
end
