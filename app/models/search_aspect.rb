# frozen_string_literal: true

# An aspect class that adds a search query term
class SearchAspect < Aspect
  DEFAULT_LIMIT = 3_000_000

  LUCENE_KEYWORDS = %w[and or not to].freeze

  # The characters the Data Services API (sapi-nt) keeps in a search term: it
  # splits search text on `[^\w'*]+` (`SearchRequestProcessor.separators`), and
  # Java's `\w` matches ASCII letters, digits and underscore only, as Ruby's does.
  # Text that starts or ends with any other character leaves an empty term, and
  # the API rejects the query (#401). Remove this check once sapi-nt#483 is fixed.
  API_TERM_CHARACTER = /[\w'*]/

  def add_clause(query, preferences)
    present?(preferences) ? add_search_clause(query, preferences) : query
  end

  def add_search_clause(query, preferences)
    query.search_aspect_property(aspect_property, key_property, text_index_term(preferences),
                                 '@limit' => DEFAULT_LIMIT)
  end

  def add_search_regex_clause(query, preferences)
    query.matches(aspect_key_property, preference_value_as_regex(preferences), flags: 'i')
  end

  def has_search?(query) # rubocop:disable Naming/PredicatePrefix
    query.terms.key?(aspect_property) &&
      query.terms[aspect_property].key?('@search')
  end

  def preference_value_as_regex(preferences)
    ".*#{preference_value(preferences)}.*"
  end

  def search_term(_value, preferences)
    val = sanitised(preference_value(preferences))
    label = "#{key_as_label} matches '#{val}'"

    SearchTerm.new(key, label, val)
  end

  # Sanitise input and convert to Lucene expression
  def text_index_term(preferences)
    terms = search_terms(preferences)

    if terms.empty?
      raise MalformedSearchError,
            "Sorry, '#{preference_value(preferences)}' is not a permissible search term"
    end

    terms.join(' AND ').gsub(/\A(.*)\Z/, '( \1 )')
  end

  # True if the API can't search for this aspect's value yet: the text ppd sends
  # starts or ends with a character the API splits on (#401)
  def unsearchable_by_api?(preferences)
    return false unless present?(preferences)

    text = search_terms(preferences).join(' ')
    text.present? && !(text[0].match?(API_TERM_CHARACTER) && text[-1].match?(API_TERM_CHARACTER))
  end

  def unsearchable_by_api_message(preferences)
    "Sorry, '#{preference_value(preferences)}' can't be searched for, because it starts or " \
      'ends with an accented letter or a symbol. Try leaving out the word that contains it.'
  end

  # Sanitises a string for HTML output (using Rails' built-in sanitizer)
  def sanitised(val)
    full_sanitizer = Rails::Html::FullSanitizer.new
    full_sanitizer.sanitize(val)
  end

  private

  # The words of the value that are sent to the API
  def search_terms(preferences)
    sanitise_punctuation(sanitised(preference_value(preferences)))
      .split
      .reject { |token| LUCENE_KEYWORDS.include?(token.downcase) }
      .reject(&:empty?)
  end

  # Remove punctuation characters, but allow single apostrophes to remain
  def sanitise_punctuation(str)
    unless single_apostrophe?(str)
      str = str.gsub(/([[:alnum:]])[[:punct:]]([[:alnum:]])/, '\\1\\2')
               .gsub(/[[:punct:]]/, ' ')
    end

    str
  end

  def single_apostrophe?(str)
    punctuation_filter = /[[:punct:]]/
    punctuation_chars = str.scan(punctuation_filter).length
    has_apostrophe = str.match(/([[:alnum:]]')|('[[:alnum:]])/)
    (punctuation_chars == 1) && has_apostrophe
  end
end
