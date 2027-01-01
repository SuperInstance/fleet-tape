# frozen_string_literal: true

require_relative "test_helper"
require "stringio"

# KAT gates 2/3/5 + truncation class: walk results must match the captured
# fleet-cell AND verify_tape.py references on every committed fixture.
class TapeWalkTest < Minitest::Test
  include FTFixtures

  GENESIS = "0" * 64

  def test_unoq_intact
    r = FleetTape.verify(fixture("unoq-tape.jsonl"))
    assert r.verified
    assert_equal 5, r.records
    assert_equal "7080c0202d8ffaa2ed7c8690b3a3963ce39c13407021c35e3bae518b99ed60a6", r.head_hash
  end

  def test_xhw_intact
    r = FleetTape.verify(fixture("xhw-tape.jsonl"))
    assert r.verified
    assert_equal 3, r.records
    assert_equal "bff72288e0617080fc0f1e0bec32a9270dbf333680475bf1914f16e4f6a946ae", r.head_hash
  end

  def test_live150_excerpt_agrees_with_fleet_cell
    r = FleetTape.verify(fixture("live150-tape.jsonl"))
    assert r.verified
    assert_equal 150, r.records
    assert_equal "76c4994256ef0f74e95dceb167beeea87d4b0732a88aaad84812ad3b61c61745", r.head_hash
  end

  def test_tampered_first_break_pinpoint
    r = FleetTape.verify(fixture("unoq-tape-tampered.jsonl"))
    refute r.verified
    f = r.first_broken
    assert_equal 3, f.line
    assert_equal "hash mismatch", f.error
    assert_equal "expected a068a41154aabf59a283cb18e38b83d4728616639bb2b99cc7233b3b89cb5729 " \
                 "got 9f8a548c98ccc7dbfe35ef5ca4819ca95c1c24fea94ebbea0dfa89053b883384", f.detail
    # the fixture altered a measurement VALUE only, not any stored sha256
    # field, so — like fleet-cell — exactly one error is reported; a flipped
    # stored hash would also break the NEXT line's prev_hash link
    # (chain-effect case covered by fleet-cell's own unit tests).
    assert_equal [[3, "hash mismatch"]], r.errors.map { |e| [e.line, e.error] }
  end

  def test_linecut_prefix_chain_valid_head_diverges
    r = FleetTape.verify(fixture("live149-linecut.jsonl"))
    assert r.verified
    assert_equal 149, r.records
    assert_equal "3bc119a83d8477761ba21e55a5b75cccbb1812c72c39a67326eb3f37d3f22d7f", r.head_hash
    refute_equal "76c4994256ef0f74e95dceb167beeea87d4b0732a88aaad84812ad3b61c61745", r.head_hash
  end

  def test_midcut_rejected_like_fleet_cell
    err = assert_raises(FleetTape::Parser::ParseError) { FleetTape.verify(fixture("live150-midcut.jsonl")) }
    assert_equal "line 150: bad JSON: unterminated string", err.message
  end

  def test_empty_tape_verifies_at_genesis
    io = StringIO.new("")
    r = FleetTape.verify(io)
    assert r.verified
    assert_equal 0, r.records
    assert_equal GENESIS, r.head_hash
  end

  def test_verify_accepts_io_and_path_alike
    a = FleetTape.verify(fixture("unoq-tape.jsonl")).to_h
    b = FleetTape.verify(StringIO.new(File.binread(fixture("unoq-tape.jsonl")))).to_h
    b["tape"] = a["tape"]
    assert_equal a, b
  end

  def test_record_hash_matches_fixture_line1
    r = FleetTape.verify(fixture("unoq-tape.jsonl"))
    first = r.lines.first
    assert_equal "6280385307cc85bb4176adbc55dafe2dde9e084e50b9d0dfae808960f64d6bee", FleetTape::Tape.record_hash(first.rec)
  end
end
