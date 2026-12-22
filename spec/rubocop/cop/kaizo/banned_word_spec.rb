RSpec.describe RuboCop::Cop::Kaizo::BannedWord, :config do
  let(:cop_config) { { "BannedWords" => ["corpus", "corpora"], "CheckStrings" => true } }

  it "flags a comment" do
    expect_offense(<<~RUBY)
      # Loads the corpus from disk.
                  ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      load_documents
    RUBY
  end

  it "flags every occurrence in a comment" do
    expect_offense(<<~RUBY)
      # A corpus of corpora.
          ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
                    ^^^^^^^ Avoid the banned word `corpora`; name what it actually is.
    RUBY
  end

  it "flags a string" do
    expect_offense(<<~RUBY)
      puts "Corpus loaded"
            ^^^^^^ Avoid the banned word `Corpus`; name what it actually is.
    RUBY
  end

  it "flags the text around an interpolation" do
    expect_offense(<<~'RUBY')
      puts "#{count} corpus files"
                     ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags a word that follows an escape sequence" do
    expect_offense(<<~'RUBY')
      puts "done\ncorpus"
                  ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags heredoc text" do
    expect_offense(<<~RUBY)
      puts <<~TEXT
        first line
        the corpus
            ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      TEXT
    RUBY
  end

  it "flags class, module and constant names" do
    expect_offense(<<~RUBY)
      class TrainingCorpus
                    ^^^^^^ Avoid the banned word `Corpus`; name what it actually is.
      end
      module Corpus::Tools
      end
      CORPUS_DIR = nil
      ^^^^^^ Avoid the banned word `CORPUS`; name what it actually is.
    RUBY
  end

  it "flags method and parameter names" do
    expect_offense(<<~RUBY)
      def load_corpus(path, corpus: nil)
               ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
                            ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      end
      def self.corpus_size
               ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      end
    RUBY
  end

  it "flags variable names where they are assigned" do
    expect_offense(<<~RUBY)
      corpus = read
      ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      @corpus ||= corpus
       ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags symbols that name a method" do
    expect_offense(<<~RUBY)
      attr_reader :path, :corpus
                          ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      let(:corpus) { [] }
           ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      Report = Data.define(:corpus)
                            ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags a word after a backslash in a comment" do
    expect_offense(<<~'RUBY')
      # see data\corpus\train.txt
                 ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags a word after a backslash in a single-quoted string" do
    expect_offense(<<~'RUBY')
      path = 'data\corpus\train.txt'
                   ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags a word after a terminal color code" do
    expect_offense(<<~'RUBY')
      puts "\e[31mcorpus\e[0m"
                  ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags a word after a unicode escape" do
    expect_offense(<<~'RUBY')
      puts "\u2014corpus"
                  ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags the new name of an alias" do
    expect_offense(<<~RUBY)
      alias corpus documents
            ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "flags a block-local variable" do
    expect_offense(<<~RUBY)
      each { |file; corpus| file }
                    ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
    RUBY
  end

  it "leaves the old name of an alias alone" do
    expect_no_offenses("alias documents corpus")
  end

  it "leaves symbols alone however they are written" do
    expect_no_offenses(<<~RUBY)
      record.slice(*%i[corpus size])
      record.merge("corpus": 1)
      record.fetch(:"corpus")
    RUBY
  end

  it "leaves uses of names defined elsewhere alone" do
    expect_no_offenses(<<~RUBY)
      NLTK::Corpus.new(corpus: 1).corpus
      options.fetch(:corpus)
    RUBY
  end

  it "matches whole words only" do
    expect_no_offenses(<<~RUBY)
      # The corpuscle count.
      corpuscle = 1
    RUBY
  end

  it "ignores anonymous parameters", :ruby31 do
    expect_no_offenses(<<~RUBY)
      def forward(*, **, &)
      end
    RUBY
  end

  context "with CheckStrings off" do
    before { cop_config["CheckStrings"] = false }

    it "leaves strings alone" do
      expect_no_offenses('json["corpus"]')
    end

    it "still flags comments" do
      expect_offense(<<~RUBY)
        # the corpus
              ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      RUBY
    end
  end

  context "with a custom word" do
    let(:cop_config) { { "BannedWords" => ["Leverage"], "CheckStrings" => true } }

    it "matches it case-insensitively" do
      expect_offense(<<~RUBY)
        # leverage the corpus
          ^^^^^^^^ Avoid the banned word `leverage`; name what it actually is.
      RUBY
    end
  end

  context "with a word YAML reads as something other than a string" do
    let(:cop_config) { { "BannedWords" => [nil, 1, "corpus"], "CheckStrings" => true } }

    it "still checks the other words" do
      expect_offense(<<~RUBY)
        # the corpus
              ^^^^^^ Avoid the banned word `corpus`; name what it actually is.
      RUBY
    end
  end

  context "with an empty list" do
    let(:cop_config) { { "BannedWords" => [], "CheckStrings" => true } }

    it "flags nothing" do
      expect_no_offenses("# the corpus")
    end
  end

  it "ships with corpus banned" do
    shipped = RuboCop::ConfigLoader.load_file("config/default.yml")
    expect(shipped["Kaizo/BannedWord"]["BannedWords"]).to contain_exactly("corpus", "corpora")
  end
end
