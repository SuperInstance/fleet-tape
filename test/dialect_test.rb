# frozen_string_literal: true

require_relative "test_helper"

# The documented writer dialect on NATIVE Ruby inputs + model types.
class DialectTest < Minitest::Test
  N = FleetTape::Num
  P = FleetTape::Pairs

  def test_hash_and_array_sorting_compact
    assert_equal '{"a":[1,1.0],"b":1}', FleetTape.canonical_json({ "b" => 1, "a" => [1, 1.0] })
  end

  def test_key_sort_is_utf8_byte_order
    assert_equal '{"A":"z","a":"y","\u00e9":"x"}',
                 FleetTape.canonical_json({ "é" => "x", "a" => "y", "A" => "z" })
  end

  def test_integer_arbitrary_width_verbatim
    assert_equal "9007199254740993", FleetTape.canonical_json(9007199254740993)
    assert_equal "123456789012345678901234567890", FleetTape.canonical_json(123456789012345678901234567890)
  end

  def test_float_spelling_bands
    assert_equal "1.0", FleetTape.canonical_json(1.0)
    assert_equal "1e+16", FleetTape.canonical_json(1e16)
    assert_equal "1000000000000000.0", FleetTape.canonical_json(1e15)
    assert_equal "1e-06", FleetTape.canonical_json(1e-6)
    assert_equal "0.0001", FleetTape.canonical_json(1e-4)
    assert_equal "-0.0", FleetTape.canonical_json(-0.0)
    assert_equal "5e-324", FleetTape.canonical_json(5e-324)
    assert_equal "574536394552473.2", FleetTape.canonical_json(574536394552473.2) # tie: even digit
  end

  def test_negative_zero_int_token_collapses_but_float_keeps_sign
    assert_equal "0", FleetTape.canonical_json(FleetTape.parse("-0"))
    assert_equal "-0.0", FleetTape.canonical_json(FleetTape.parse("-0.0"))
  end

  def test_non_finite_emits_zero_dot_zero
    assert_equal "0.0", FleetTape.canonical_json(Float::INFINITY)
    assert_equal "0.0", FleetTape.canonical_json(Float::NAN)
  end

  def test_string_escaping_ensure_ascii
    assert_equal '"caf\\u00e9"', FleetTape.canonical_json("café")
    assert_equal '"\\ud83d\\ude00"', FleetTape.canonical_json("\u{1f600}")
    assert_equal '"a\\u0001b\\u007fc"', FleetTape.canonical_json("a\u{01}b\u{7f}c")
  end

  def test_duplicate_keys_preserved_rust_style
    dup = P.new([["kind", "a"], ["kind", "b"]])
    # fleet-cell write_canon: every sorted key is emitted, but each renders the
    # FIRST occurrence's value (Rust find() semantics) — byte-pinned by the
    # dupkey2 edge golden (fleet-tape output == fleet-cell output exactly).
    assert_equal '{"kind":"a","kind":"a"}', FleetTape.canonical_json(dup)
    assert_equal "a", dup["kind"] # first occurrence wins
  end

  def test_num_token_passthrough_for_ints_rewritten_for_floats
    assert_equal "1.0", FleetTape.canonical_json(N.new("1.00000000000000000"))
    assert_equal "100.0", FleetTape.canonical_json(N.new("1e2"))
    assert_equal "42", FleetTape.canonical_json(N.new("42"))
  end

  def test_parser_rejects_like_rust
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("{\"a\":}") }
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("[1,2") }
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("") }
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("{} extra") }
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("1e400") } # overflow rejected
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("+1") }
    assert_raises(FleetTape::Parser::ParseError) { FleetTape.parse("1000.5.") }
  end
end
