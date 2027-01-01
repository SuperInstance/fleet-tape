# frozen_string_literal: true

require_relative "test_helper"

# KAT gate: edge-class behavior is pinned to fleet-cell (the source of truth).
# Where verify_tape.py disagrees, ITS golden is asserted too — these rows are
# findings about the references, and this test is the tripwire if the
# references ever change (README "Reference divergences").
class EdgeDivergenceTest < Minitest::Test
  include FTFixtures

  EDGES = %w[seq_float2 seq_str2 seq_plus dupkey2 prevnum dotnum].freeze

  EDGES.each do |n|
    define_method("test_ruby_matches_fleet_cell_bytes_on_#{n}") do
      assert_equal golden("fleet-cell--edge-#{n}.txt"), golden("fleet-tape--edge-#{n}.txt"),
                   "fleet-tape output must be byte-identical to fleet-cell on #{n}"
    end
  end

  # Tripwires for the two verdict-level Rust-vs-Python divergences:
  def test_python_accepts_float_seq_that_rust_rejects
    assert_includes golden("verify-tape-py--edge-seq_float2.txt"), "verified: YES"
    assert_includes golden("fleet-cell--edge-seq_float2.txt"), "verified=NO"
    assert_includes golden("fleet-cell--edge-seq_float2.txt"), "non-numeric seq"
  end

  def test_python_crashes_on_string_seq_that_rust_reports
    assert_includes golden("verify-tape-py--edge-seq_str2.txt"), "TypeError"
    assert_includes golden("fleet-cell--edge-seq_str2.txt"), "non-numeric seq"
  end

  def test_python_rejects_numeric_prev_hash_that_rust_accepts
    assert_includes golden("verify-tape-py--edge-prevnum.txt"), "verified: NO"
    assert_includes golden("verify-tape-py--edge-prevnum.txt"), "broken chain"
    assert_includes golden("fleet-cell--edge-prevnum.txt"), "verified=YES"
  end

  def test_rust_and_ruby_share_parser_error_bytes
    assert_includes golden("fleet-cell--edge-seq_plus.txt"), "unexpected byte '+' at offset 117"
    assert_includes golden("fleet-cell--edge-dotnum.txt"), 'invalid number "1000.5."'
  end
end
