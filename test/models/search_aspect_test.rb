# frozen_string_literal: true

require 'test_helper'
describe 'SearchAspect' do
  before do
    @query = DataServicesApi::QueryGenerator.new
    @aspect = SearchAspect.new(:street, 'foo:street', key_property: 'foo_key:street')
  end

  it 'should not add a clause if no preference matches' do
    prefs = UserPreferences.new(params_object('town' => 'jklm'))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression({})
  end

  it 'should add a clause if a preference matches' do
    prefs = UserPreferences.new(params_object('street' => 'jklm'))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression(
      '@and' => [
        { 'foo:street' => {
          '@search' => {
            '@value' => '( jklm )',
            '@property' => 'foo_key:street',
            '@limit' => 3_000_000
          }
        } }
      ]
    )
  end

  it 'should not generate a search expression that uses a Lucene keyword' do
    prefs = UserPreferences.new(params_object('street' => 'there aNd backagain'))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression(
      '@and' => [
        { 'foo:street' => {
          '@search' => {
            '@value' => '( there AND backagain )',
            '@property' => 'foo_key:street',
            '@limit' => 3_000_000
          }
        } }
      ]
    )
  end

  it 'should not generate a search expression that uses a double quote (issue-71)' do
    prefs = UserPreferences.new(params_object('street' => '"'))
    assert_raises(MalformedSearchError) do
      @aspect.add_clause(@query, prefs)
    end
  end

  it 'should not tokenise terms when sanitising away punctuation' do
    prefs = UserPreferences.new(params_object('street' => 'augustine-s'))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression(
      '@and' => [
        { 'foo:street' => {
          '@search' => {
            '@value' => '( augustines )',
            '@property' => 'foo_key:street',
            '@limit' => 3_000_000
          }
        } }
      ]
    )
  end

  it 'should not sanitise away a single quote character' do
    prefs = UserPreferences.new(params_object('street' => "augustine's"))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression(
      '@and' => [
        { 'foo:street' => {
          '@search' => {
            '@value' => "( augustine's )",
            '@property' => 'foo_key:street',
            '@limit' => 3_000_000
          }
        } }
      ]
    )
  end

  it 'should sanitise away multiple quote characters' do
    prefs = UserPreferences.new(params_object('street' => "'augustine's"))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression(
      '@and' => [
        { 'foo:street' => {
          '@search' => {
            '@value' => '( augustines )',
            '@property' => 'foo_key:street',
            '@limit' => 3_000_000
          }
        } }
      ]
    )
  end

  it 'should sanitise away a standalone single quote character' do
    prefs = UserPreferences.new(params_object('street' => "augustine '"))
    q = @aspect.add_clause(@query, prefs)

    _(q.to_json).must_match_json_expression(
      '@and' => [
        { 'foo:street' => {
          '@search' => {
            '@value' => '( augustine )',
            '@property' => 'foo_key:street',
            '@limit' => 3_000_000
          }
        } }
      ]
    )
  end

  # The Data Services API (sapi-nt) splits search text on any character other than
  # an ASCII letter, digit, underscore, apostrophe or asterisk, and rejects the
  # query when that leaves an empty term at either end (#401)
  describe 'unsearchable_by_api?' do
    def unsearchable?(street)
      @aspect.unsearchable_by_api?(UserPreferences.new(params_object('street' => street)))
    end

    ['bé', 'éb', 'é', '9¼', '¼9', 'ŷ', 'X BRONTË', 'BRONTË', 'ab é'].each do |value|
      it "should be true for '#{value}', which starts or ends with a non-ASCII character" do
        assert unsearchable?(value)
      end
    end

    ['aéb', '9¼9', 'BRONTË X', 'ab é cd', 'harbour road', "augustine's", '38'].each do |value|
      it "should be false for '#{value}'" do
        assert_not unsearchable?(value)
      end
    end

    it 'should be false for punctuation that ppd removes before searching' do
      assert_not unsearchable?('(harbour road)')
    end

    it 'should be false when the aspect has no value' do
      assert_not @aspect.unsearchable_by_api?(UserPreferences.new(params_object('town' => 'bé')))
    end
  end
end
