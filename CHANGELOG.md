# Changelog

All notable changes to fleet-tape are documented here. The format follows
Keep a Changelog; the project adheres to Semantic Versioning.

## [0.1.1] - 2027-01-01

Packaging fix — **0.1.0 was yanked from RubyGems** minutes after release:
its gemspec used C-style adjacent string literals inside `Dir[...]`, which
Ruby does not concatenate, so the shipped package contained only
`exe/fleet-tape` (no `lib/`). Library code is byte-identical to 0.1.0.

- `spec.files` now uses an explicit glob array; release is verified by
  unpacking the DOWNLOADED gem (file inventory + full test suite + CLI run
  against the scratch-installed copy).

## [0.1.0] - 2027-01-01 (yanked — packaging defect only)

Initial release: the fourth independent implementation of the fleet tape
trust surface (after fleet-cell/Rust, verify_tape.py/Python, tape-walk.js).

### Added

- `FleetTape.verify(path_or_io)` — fleet-cell 0.2.1 chain-walk semantics:
  missing-field reporting, u64-seq ordering, prev_hash link check, record
  hash recompute, first-break pinpointing, torn-tail reject class.
- `FleetTape.canonical_json(value)` — independent Ruby port of fleet-cell's
  token-preserving canonical writer: recursive UTF-8-byte key sort,
  Python-repr-style shortest-round-trip float spelling with the 0.2.1
  round-half-even tie digit, `-0` int collapse, ensure_ascii escaping,
  raw numeric token preservation (the reason stdlib JSON.parse can't be used).
- CLI: `fleet-tape verify FILE` (exit 0 verified / 1 broken, first break
  named / 2 io-usage), `fleet-tape head FILE`, `fleet-tape stats FILE`
  (per-cell-kind counts from `cell_kind` / `schema` / `kind` fields; no
  invention).
- KAT suite: 43/43 pinned canonical vectors from fleet-cell
  `tests/canonical_vectors.rs` byte-exact; three-walker agreement (verdict,
  head hash, first-break detail) on unoq/xhw/live150 fixtures, tampered
  fixture, and line-boundary/mid-line truncations; edge-class divergence
  probes pin fleet-cell behavior verbatim (see README).
- Zero runtime dependencies; `required_ruby_version >= 3.0`; tested on
  system Ruby 3.2.3 (aarch64, Jetson Thor).
