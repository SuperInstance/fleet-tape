# frozen_string_literal: true

require_relative "test_helper"
require "json"

# KAT gate 1: the 43 pinned canonical-writer vectors from fleet-cell
# tests/canonical_vectors.rs (extracted by tools/extract_canonical_vectors.rb)
# must reproduce BYTE-EXACTLY under the Ruby writer.
class CanonicalVectorsTest < Minitest::Test
  include FTFixtures

  DATA = JSON.parse(File.read(File.join(FTFixtures::FIX, "canonical_vectors.json")))

  def test_fixture_pinned_at_43_vectors_33_quilt_conforming
    assert_equal 43, DATA["count"]
    assert_equal 43, DATA["cases"].size
    assert_equal 33, DATA["cases"].count { |c| c["conforms"] }
  end

  def test_all_43_vectors_byte_exact
    wrong = []
    DATA["cases"].each do |c|
      got = FleetTape::Canon.canonical(FleetTape.parse(c["input"]))
      wrong << [c["i"], c["input"], got, c["got"]] if got != c["got"]
    end
    assert_empty wrong.map { |i, inp, _| "case #{i} #{inp}" }, "vectors diverged: #{wrong.first(3).inspect}"
  end

  def test_int_float_distinction_preserved
    assert_equal "[40,40.0]", FleetTape.canonical_json(FleetTape.parse("[40,40.0]"))
    # Ruby natives take the same dialect:
    assert_equal "[40,40.0]", FleetTape.canonical_json([40, 40.0])
  end

  def test_token_preservation_is_what_stdlib_cannot_do
    # stdlib collapses the token; the writer must NOT:
    tok = FleetTape.parse("[1.00000000000000000, 1e2]")
    assert_equal "[1.0,100.0]", FleetTape::Canon.canonical(tok)
    # raw token kept verbatim for pure ints of any width:
    assert_equal "9007199254740993", FleetTape::Canon.canonical(FleetTape.parse("9007199254740993"))
  end
end
