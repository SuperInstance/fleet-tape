# frozen_string_literal: true

module FleetTape
  # CLI contract (exit codes mirror the fleet's trust-surface house style):
  #   fleet-tape verify FILE   0 verified | 1 broken (first break named) | 2 io/usage
  #   fleet-tape head FILE     0 head sha + record count | 2 io/usage
  #   fleet-tape stats FILE    0 per-cell-kind counts | 2 io/usage
  # Verify output deliberately mirrors `fleet-cell verify` RESULT lines so
  # cross-walker goldens diff trivially.
  module CLI
    USAGE = <<~TXT
      Usage:
        fleet-tape verify FILE [--json]   re-walk the quilt-cell/v1 hash chain, pinpoint first break
        fleet-tape head FILE              print head sha256 + record count
        fleet-tape stats FILE             per-cell-kind record counts (typed reading, no invention)
      Exit codes: 0 verified/ok, 1 chain broken, 2 io/usage.
    TXT

    def self.run(argv, stdout: $stdout, stderr: $stderr)
      cmd = argv[0]
      rest = argv[1..].to_a
      json = rest.delete("--json")
      file = rest.shift
      return usage_exit(stderr, "unknown command #{cmd.inspect}") unless %w[verify head stats].include?(cmd)
      return usage_exit(stderr, "#{cmd} needs FILE") if file.nil? || !rest.empty?

      begin
        res = Tape.verify(file)
      rescue Parser::ParseError, IoError => e
        stderr.puts "RESULT error=io detail=#{e.message}"
        return 2
      rescue SystemCallError => e
        stderr.puts "RESULT error=io detail=#{file}: #{e.message}"
        return 2
      end

      case cmd
      when "verify" then print_verify(res, stdout, json)
      when "head" then head_out(res, stdout, json)
      when "stats" then stats_out(res, stdout, json)
      end
      # head/stats report on structurally-readable tapes regardless of chain
      # verdict; only `verify` maps verified->exit like fleet-cell.
      return 1 if cmd == "verify" && !res.verified

      0
    end

    def self.print_verify(res, stdout, json)
      if json
        require "json"
        stdout.puts JSON.pretty_generate(res.to_h.transform_keys(&:to_s))
        return
      end
      stdout.puts "RESULT tape=#{res.tape}"
      stdout.puts "RESULT records=#{res.records} verified=#{res.verified ? 'YES' : 'NO'} head_hash=#{res.head_hash}"
      if (f = res.first_broken)
        stdout.puts "RESULT first_broken=line:#{f.line} #{f.error} #{f.detail}"
      end
      res.errors.each { |e| stdout.puts "ERROR line=#{e.line} #{e.error} #{e.detail}" }
    end

    def self.head_out(res, stdout, json)
      if json
        require "json"
        stdout.puts JSON.generate("head_hash" => res.head_hash, "records" => res.records)
      else
        stdout.puts "head=#{res.head_hash}"
        stdout.puts "records=#{res.records}"
      end
    end

    # Typed-cell reading (fleet-cell 0.3 sniff analogue, minimal): use the
    # record's declared type fields, in the order fleet-cell's own records
    # carry them. No invention: untyped payloads report "(untyped)".
    def self.stats_out(res, stdout, json)
      counts = Hash.new(0)
      res.lines.to_a.each { |l| counts[cell_kind(l.rec)] += 1 }
      if json
        require "json"
        stdout.puts JSON.generate("records" => res.records, "head_hash" => res.head_hash, "cell_kinds" => counts)
      else
        stdout.puts "RESULT records=#{res.records} head_hash=#{res.head_hash}"
        counts.sort.each { |k, n| stdout.puts "kind=#{k} count=#{n}" }
      end
    end

    def self.cell_kind(rec)
      m = rec["measurement"]
      return "(no measurement)" unless m.is_a?(Pairs)

      v = m["cell_kind"] || m["schema"] || m["kind"]
      v.is_a?(String) && !v.empty? ? v : "(untyped)"
    end

    def self.usage_exit(stderr, msg)
      stderr.puts "RESULT error=usage detail=#{msg}"
      stderr.puts USAGE
      2
    end
  end
end
