# frozen_string_literal: true

require_relative "test_helper"
require "stringio"
require "json"

class CLITest < Minitest::Test
  include FTFixtures

  def run_cli(*argv)
    out = StringIO.new
    err = StringIO.new
    code = FleetTape::CLI.run(argv, stdout: out, stderr: err)
    [code, out.string, err.string]
  end

  # Cross-walker byte identity: fleet-tape text output == fleet-cell text
  # output on all 12 committed cases (6 fixture/truncation + 6 edge probes).
  %w[unoq-tape unoq-tape-tampered xhw-tape live150-tape live149-linecut live150-midcut].each do |f|
    define_method("test_verify_output_matches_fleet_cell_on_#{f.tr('-', '_')}") do
      assert_equal golden("fleet-cell--#{f}.txt"), golden("fleet-tape--#{f}.txt")
    end
  end

  def test_exit_zero_on_intact
    code, out, _err = run_cli("verify", fixture("unoq-tape.jsonl"))
    assert_equal 0, code
    assert_includes out, "verified=YES"
  end

  def test_exit_one_and_first_break_named
    code, out, _err = run_cli("verify", fixture("unoq-tape-tampered.jsonl"))
    assert_equal 1, code
    assert_includes out, "RESULT first_broken=line:3 hash mismatch expected a068a411"
  end

  def test_exit_two_on_missing_file
    code, _out, err = run_cli("verify", "/definitely/not/here.jsonl")
    assert_equal 2, code
    assert_includes err, "RESULT error=io"
  end

  def test_exit_two_on_midline_truncation
    code, _out, err = run_cli("verify", fixture("live150-midcut.jsonl"))
    assert_equal 2, code
    assert_includes err, "RESULT error=io detail=line 150: bad JSON: unterminated string"
  end

  def test_usage_errors_exit_two
    assert_equal 2, run_cli("verify")[0]
    assert_equal 2, run_cli("bogus", "x")[0]
    assert_equal 2, run_cli[0]
    assert_equal 2, run_cli("verify", "a", "b")[0]
  end

  def test_head_reports_sha_and_count
    code, out, _err = run_cli("head", fixture("unoq-tape.jsonl"))
    assert_equal 0, code
    assert_equal "head=7080c0202d8ffaa2ed7c8690b3a3963ce39c13407021c35e3bae518b99ed60a6\nrecords=5\n", out
  end

  def test_stats_counts_typed_cells_without_invention
    code, out, _err = run_cli("stats", fixture("unoq-tape.jsonl"))
    assert_equal 0, code
    # one of each measurement kind in the 5-record witness tape
    %w[crosscheck fingerprint generation llama_bench post_load_state].each do |k|
      assert_includes out, "kind=#{k} count=1\n"
    end
    total = out.scan(/count=(\d+)/).flatten.map(&:to_i).sum
    assert_equal 5, total

    _c, out150, _e = run_cli("stats", fixture("live150-tape.jsonl"))
    assert_includes out150, "kind=artifact count=150"
  end

  def test_json_flag_machine_output
    code, out, _err = run_cli("verify", fixture("unoq-tape-tampered.jsonl"), "--json")
    assert_equal 1, code
    h = JSON.parse(out)
    assert_equal "hash mismatch", h["errors"].first["error"]
    assert_equal 3, h["errors"].first["line"]
    refute h["verified"]
  end
end
