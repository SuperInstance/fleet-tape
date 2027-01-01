# fleet-tape

Zero-dependency Ruby verifier for **SuperInstance quilt-cell/v1 hash-chained
witness tapes** — the fourth independent implementation of the fleet's tape
trust surface, after:

| impl | language | role |
|------|----------|------|
| [`fleet-cell`](https://github.com/SuperInstance/fleet-cell) `src/tape.rs` | Rust | producer + reference verifier (spec source of truth) |
| `fleet-handoff/data/unoq-witness/verify_tape.py` | Python | board-side witness verifier |
| `js/tape-walk.js` | JavaScript (browser) | in-browser walker |
| **fleet-tape** | **Ruby** | no-build-toolchain auditor path, gem-installable |

A tape is a JSONL file; each line is a record
`{seq, ts, measurement, prev_hash, sha256}` where `sha256` is the SHA-256 of
the **canonical JSON** of `{seq, ts, measurement, prev_hash}` and `prev_hash`
links to the previous record (genesis = 64 `0` chars). Any edit to a past
record changes its hash and every subsequent link — the chain is
tamper-evident, and fleet-tape pinpoints the **first** break with
line number, kind, and expected-vs-actual hashes.

## Why Ruby, honestly

An auditor reaches for this gem when they **won't install a build
toolchain**: one `gem install fleet-tape` works on any box with Ruby ≥ 3.0 —
including the Linux MPU side of the Arduino UNO Q that qroom targets, where
Rust/Node artifacts are a bigger ask than `ruby3.x` being already packaged.

Ruby also forces independence in the useful direction: **stdlib `JSON.parse`
does NOT preserve original numeric tokens** (`"1.00000000000000000"` collapses
to `1.0`, `"1e2"` to `100.0`), and fleet's tapes hash the *token text as
written* — so re-hashing a parsed record through stdlib JSON would silently
verify some records and corruptly re-hash others. fleet-tape therefore carries
a **genuine hand-rolled port** of fleet-cell's token-preserving parser and
canonical writer (`Value::Num(String)` semantics), not a wrapper. Digest::SHA256
comes from stdlib — that part is free.

## Install / use

```sh
gem install fleet-tape

fleet-tape verify TAPE.jsonl   # 0 verified | 1 broken (first break named) | 2 io/usage
fleet-tape head TAPE.jsonl     # head= sha256 + records count
fleet-tape stats TAPE.jsonl    # per-cell-kind record counts
```

```ruby
require "fleet_tape"

res = FleetTape.verify("state.tape.jsonl")   # or any IO/StringIO
res.verified    # => true/false
res.head_hash   # last record's sha256 (GENESIS for empty)
res.first_broken # => #<struct line=3 error="hash mismatch" detail="expected ... got ...">

FleetTape.canonical_json({ "b" => 1, "a" => [1, 1.0] }) # => {"a":[1,1.0],"b":1}
```

`verify` output deliberately mirrors `fleet-cell verify`'s `RESULT …` lines so
cross-walker receipts diff trivially (byte-identical on every fixture and edge
probe — see `test/fixtures/golden/`).

## Canonical writer dialect

Matches fleet-cell 0.2.1 / `json.dumps(obj, sort_keys=True,
separators=(",", ":"))` byte-for-byte (the 43 pinned vectors in
`test/fixtures/canonical_vectors.json` prove it; they were extracted from
fleet-cell's `tests/canonical_vectors.rs` by the committed
`tools/extract_canonical_vectors.rb`):

- **Key order**: recursive sort by UTF-8 byte order (== code-point order for
  valid UTF-8); objects are ordered pair-lists, so **duplicate keys are
  preserved** and each sorts adjacent (lookup takes the first occurrence —
  Rust semantics, see divergences).
- **Numbers**: pure-integer tokens pass through **verbatim at any width**
  (arbitrary precision, `9007199254740993` stays exact); `-0` collapses to
  `0`; any token with `.`/`e`/`E` is re-spelled from its f64 value in
  CPython-`repr` style: shortest round-trip digits, `.0` suffix on integral
  floats, exponent form outside `decpt ∈ [-3, 16]` with 2+ digit signed
  exponents (`1e+16`, `1e-06`), and the **round-half-even tie digit** for
  exact decimal midpoints (`574536394552473.25 → 574536394552473.2`). This
  Python-repr *spelling band* is the fleet's frozen dialect and differs from
  raw ECMAScript `Number#toString` (`"0.000001"` vs `"1e-06"`); quilt's
  published vectors remain 33/43 byte-conformant with these bands — the 10
  documented KNOWN-LIMIT rows (exponent spelling bands, ensure_ascii
  escaping) are inherited deliberately, not bugs.
- **Strings**: Python `ensure_ascii=True` escaping — `\" \\ \b \f \n \r \t`,
  `\u00xx` for C0 controls (lowercase hex), non-ASCII as `\uXXXX` /
  surrogate pairs.
- **Floats from Ruby natives**: `Float` values are rendered through the same
  py_float band; non-finite (`Infinity`/`NaN`) emit `0.0` rather than
  invalid JSON (fleet-cell `f64_token` rule).

## Scope — stated plainly

fleet-tape **reads SuperInstance quilt-cell/v1 tapes**. It is not a generic
tape library and does not claim to verify "any tape": the walker hard-codes
the five-field record shape and the canonical writer hard-codes the
fleet dialect. The bar for adding a second tape format (a spec'd envelope
with its own vectors) is **not yet met** — nothing else is supported, and
formats that disagree with the pinned dialect will (correctly) report
`hash mismatch` on every record.

## Reference divergences (where Rust and Python themselves disagree)

fleet-tape **follows fleet-cell (Rust)** on every edge; probes are committed
under `test/fixtures/edge/` with three-walker goldens. Where Python's
`verify_tape.py` differs — these are findings about the *references*, not
port defects:

| probe | fleet-cell / fleet-tape | verify_tape.py |
|-------|-------------------------|----------------|
| `"seq": 0.0` (float token, chain otherwise valid) | `non-numeric seq`, verified=NO, exit 1 | **verified=YES, exit 0** (`0.0 == 0` passes the compare) |
| `"seq": "0"` | `non-numeric seq`, exit 1 | **TypeError crash** (`"0" + 1`) |
| `"prev_hash": 123` (non-string link) | link check skipped (`as_str`), verified=YES | `broken chain`, verified=NO |
| duplicate keys in a record | both pairs kept & hashed (first value wins) | last key silently wins |
| mid-line truncation | `RESULT error=io detail=line N: bad JSON: unterminated string`, **exit 2** | JSONDecodeError traceback, **exit 1** |
| non-JSON numeric forms (`+0`), `1000.5.` | structured parse-error rejection, exit 2 (byte-identical message) | crash, exit 1 |

The float-seq row is the operationally loud one: a tape written by a
producer that emits `"seq": 0.0` **passes the Python verifier but fails
fleet-cell and fleet-tape**. All four implementations agree on every real
artifact (unoq/xhw/live150/tampered) and on the truncation classes.

## Verification chain (0.1.1; 0.1.0 yanked for packaging defect, code identical)

- KAT gate: 43/43 canonical vectors byte-exact; `verify` outputs
  **byte-identical to fleet-cell** on 12/12 fixture+probe goldens (diff
  checked in `test/cli_test.rb`); verdict/head/first-break agree across
  fleet-cell, verify_tape.py, and fleet-tape on intact/tampered/live fixtures.
- Published gem provenance: sha256 of the pushed `.gem` == sha256 of the
  rubygems.org download == local build; test suite + CLI re-run **from the
  installed copy** in a scratch `GEM_HOME` (receipt in
  `~/fleet-handoff/reports/fleet-tape-build.md`).

## Tests

```sh
ruby -Ilib -Itest -e 'Dir["test/**/*_test.rb"].each { |f| require File.expand_path(f) }'
```

(minitest is the only dev dependency; zero runtime dependencies.)

## License

MIT (see `LICENSE.txt`). Spec source: `fleet-cell` (Rust) — read-only here;
no dependency on it or on quilt.
