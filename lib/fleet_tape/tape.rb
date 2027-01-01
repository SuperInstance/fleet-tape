# frozen_string_literal: true

require "digest/sha2"

module FleetTape
  # Direct port of fleet-cell src/tape.rs (0.2.1) chain walk. Where the Rust
  # and the Python reference (unoq-witness/verify_tape.py) differ on edge
  # inputs (non-integer seq types, non-string prev_hash/sha256, duplicate
  # keys, mid-line truncation exit class), fleet-tape follows RUST; the
  # divergences are enumerated in README.md "Reference divergences".

  GENESIS = "0" * 64

  # The exact fields the chain hash covers, in the tape.py set.
  HASH_FIELDS = %w[seq ts measurement prev_hash].freeze
  REQUIRED_FIELDS = %w[seq ts measurement prev_hash sha256].freeze

  # One tape line as parsed.
  Line = Struct.new(:lineno, :rec, :raw)

  # A verifier finding, mirroring fleet-cell TapeError (detail is the exact
  # byte-for-byte string fleet-cell prints after the error kind).
  TapeError = Struct.new(:line, :error, :detail)

  # Mirrors fleet-cell VerifyResult. head_hash is the last record's stored
  # sha256 (or GENESIS for an empty tape, or "" when the last record's sha256
  # was missing/non-string after its own error).
  Result = Struct.new(:tape, :records, :verified, :errors, :head_hash, :lines) do
    def first_broken
      errors.first
    end

    def to_h
      {
        "tape" => tape,
        "records" => records,
        "verified" => verified,
        "head_hash" => head_hash,
        "errors" => errors.map { |e|
          h = { "line" => e.line, "error" => e.error }
          h["detail"] = e.detail
          h
        },
      }
    end
  end

  class IoError < Error; end

  module Tape
    module_function

    # Re-walk the chain exactly like fleet-cell verify_tape. path_or_io may be
    # a filesystem path or any IO/StringIO whose text is the tape body.
    # Raises FleetTape::IoError for unreadable files / invalid UTF-8, and
    # FleetTape::Parser::ParseError (with "line N: bad JSON: ...") for a
    # structurally unparseable line (a mid-line truncation).
    def verify(path_or_io, name: nil)
      label = name || (path_or_io.is_a?(String) ? path_or_io : "(io)")
      data = path_or_io.is_a?(String) ? File.binread(path_or_io) : path_or_io.read
      lines = iter_records(data, label)
      prev_hash = GENESIS
      expected_seq = 0
      errors = []
      lines.each do |l|
        missing = REQUIRED_FIELDS.reject { |k| l.rec.key?(k) }
        unless missing.empty?
          errors << TapeError.new(l.lineno, "missing fields", missing.join(","))
          # verify_tape.py `continue`s; prev_hash stays as-is for the next link.
          next
        end
        got_seq = as_u64(l.rec["seq"])
        if got_seq
          if got_seq != expected_seq
            errors << TapeError.new(l.lineno, "seq out of order",
                                    format("expected %d got %d", expected_seq, got_seq))
          end
          expected_seq = got_seq + 1
        else
          errors << TapeError.new(l.lineno, "non-numeric seq", nil)
        end
        got_prev = as_str(l.rec["prev_hash"])
        if got_prev && got_prev != prev_hash
          errors << TapeError.new(l.lineno, "broken chain",
                                  format("expected_prev %s got_prev %s", prev_hash, got_prev))
        end
        want = record_hash(l.rec)
        got = as_str(l.rec["sha256"])
        if want != got
          errors << TapeError.new(l.lineno, "hash mismatch",
                                  format("expected %s got %s", want.to_s, got.to_s))
        end
        prev_hash = as_str(l.rec["sha256"]).to_s
      end
      Result.new(label, lines.length, errors.empty?, errors, prev_hash, lines)
    end

    # sha256 of the canonical JSON of {seq, ts, measurement, prev_hash}.
    def record_hash(rec)
      pairs = HASH_FIELDS.map { |k|
        v = rec[k]
        return nil if v.nil? && !rec.key?(k)

        [k, v]
      }
      Digest::SHA256.hexdigest(Canon.canonical(Pairs.new(pairs)).b)
    end

    # Split physical lines like Rust's buf.lines() (\n split, \r stripped);
    # blank lines keep their line numbers but produce no record.
    def iter_records(data, label)
      text = data.dup.force_encoding(Encoding::UTF_8)
      raise IoError, "#{label}: stream did not contain valid UTF-8" unless text.valid_encoding?

      out = []
      text.split("\n", -1).each_with_index do |line, idx|
        line = line.chomp("\r")
        t = line.strip
        next if t.empty?

        begin
          rec = Parser.parse(t)
        rescue Parser::ParseError => e
          raise Parser::ParseError, "line #{idx + 1}: bad JSON: #{e.message}"
        end
        out << Line.new(idx + 1, rec, t)
      end
      # Rust's str::lines() yields no empty final segment after a trailing \n;
      # split("\n", -1) mirrors that because the trailing element is blank and skipped.
      out
    end

    # fleet-cell Value::as_u64: token must parse as u64 (optional leading '+',
    # digits only, <= u64::MAX).
    def as_u64(v)
      return nil unless v.is_a?(Num)

      m = /\A\+?(\d+)\z/.match(v.token)
      return nil unless m

      n = m[1].to_i
      n < (1 << 64) ? n : nil
    end

    # fleet-cell Value::as_str
    def as_str(v)
      v.is_a?(String) ? v : nil
    end
  end

  # Library entry: FleetTape.verify(path_or_io) -> Result struct.
  def self.verify(path_or_io)
    Tape.verify(path_or_io)
  end
end
