# frozen_string_literal: true

require_relative "lib/fleet_tape/version"

Gem::Specification.new do |spec|
  spec.name = "fleet-tape"
  spec.version = FleetTape::VERSION
  spec.authors = ["SuperInstance Fleet"]
  spec.email = ["fleet@superinstance.local"]

  spec.summary = "Zero-dependency Ruby verifier for SuperInstance quilt-cell/v1 hash-chained witness tapes"
  spec.description = <<~DESC
    Reads and verifies SuperInstance quilt-cell/v1 tapes (seq/ts/measurement/
    prev_hash/sha256 chains): fleet-cell's token-preserving canonical JSON
    writer, independently ported to Ruby (Ruby stdlib JSON does NOT preserve
    original numeric tokens, so a hand-rolled parser is required), the
    fleet-cell chain walk with first-break pinpointing, and head/stats CLI.
    The fourth independent implementation of the fleet trust surface after
    fleet-cell (Rust), verify_tape.py (Python) and tape-walk.js (browser).
    Verified against fleet-cell 0.2.1's 43 pinned canonical vectors, the
    unoq/xhw fixtures and the live fleet-state tape 150-record excerpt.
  DESC
  spec.homepage = "https://github.com/SuperInstance/fleet-tape"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/SuperInstance/fleet-tape"
  spec.metadata["changelog_uri"] = "https://github.com/SuperInstance/fleet-tape/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/SuperInstance/fleet-tape/issues"

  spec.files = Dir[
    "lib/**/*.rb" "exe/fleet-tape" "LICENSE.txt" "README.md" "CHANGELOG.md"
  ]
  spec.bindir = "exe"
  spec.executables = ["fleet-tape"]
  spec.require_paths = ["lib"]

  spec.add_development_dependency "minitest", "~> 5.0"
  spec.metadata["rubygems_mfa_required"] = "false"
end
