# Fixture provenance

## canonical_vectors.json

43 pinned canonical-writer vectors, extracted from
`fleet-cell/tests/canonical_vectors.rs` (fleet-cell 0.2.1) with the committed
script `tools/extract_canonical_vectors.rb` (reproducible; the Rust test file
is treated as READ-ONLY spec data). Targets are the `got` fields — fleet-cell's
byte-pinned writer output, which its own `tape_py_byte_parity_holds_on_all_vectors`
test proves equals `json.dumps(sort_keys=True, separators=(",",":"))` on all 43.
`want`/`conforms` preserve quilt's published expectations (33/43; the 10
non-conforming rows are fleet-cell's documented KNOWN-LIMIT classes).

## unoq-tape.jsonl, unoq-tape-tampered.jsonl, xhw-tape.jsonl

Byte-identical copies of `fleet-cell/tests/fixtures/` (same content, verified
against `fleet-cell verify` and `verify_tape.py` in `test/fixtures/golden/`).

- unoq-tape.jsonl sha256 `415669d62545adc3cab2aa732707a016fdd0e6c0acdbed5342d02b6ea3a393a0` (5 records, head `7080c0202d8ffaa2ed7c8690b3a3963ce39c13407021c35e3bae518b99ed60a6`)
- unoq-tape-tampered.jsonl sha256 `f240aa2db0bba640492fa26d11dc50b263a2facc86c892f9c70faf43a5738686` (line 3 `perf.eval.tps` altered 13.47 → 99.99; first break line 3, hash mismatch)
- xhw-tape.jsonl sha256 `12ccc0fc1a310fd760d9585374b53e1ae8a93c66ccc28e8dc18160b88234c289` (3 records, head `bff72288e0617080fc0f1e0bec32a9270dbf333680475bf1914f16e4f6a946ae`)

## live150-tape.jsonl — LIVE FLEET TAPE EXCERPT (read-only capture)

- Source: `/home/caseydigennaro/fleet-handoff/fleet-state/state.tape.jsonl`
  (the fleet-state tape; concurrent lanes append to it)
- Copy method: `head -150 <source> > live150-tape.jsonl` — first 150 complete
  lines, no transformation
- Copied: 2027-01-01T04:37Z (source capture batch; fleet-cell runs recorded
  below taken seconds apart from the copy)
- Record count of the **source** at copy: **186** (`fleet-cell verify` full-tape
  output: `RESULT records=186 verified=YES head_hash=5e8148af55cb9f48a7c6bdddd9741d76f2b220bbe927e5821ff600b374e32d92`, exit 0)
  — the design brief counted 185 earlier in the session; lanes appended between
  brief and copy.
- live150-tape.jsonl sha256: `ed9e51a8959b4d9aded78b7e09cf9e5586ff86ae60973097782e374ec5bc6532`
- fleet-cell 0.3.0 on this 150-line copy: `records=150 verified=YES head_hash=76c4994256ef0f74e95dceb167beeea87d4b0732a88aaad84812ad3b61c61745`, exit 0
- Provenance binary: `/home/caseydigennaro/fleet-cell/target/release/fleet-cell`
  sha256 `6253e0cc78f559a4b960a14023ef62460c1f4488c821543cee61795eb7fb0a65`

## live149-linecut.jsonl / live150-midcut.jsonl — truncation fixtures

- linecut: first 149 complete records of live150-tape.jsonl
  (`head -149`; verified=chain intact on the prefix, head `3bc119a83d8477761ba21e55a5b75cccbb1812c72c39a67326eb3f37d3f22d7f` —
  a pure prefix truncation is chain-valid by construction; the divergence
  shows in the head hash vs the signed/full head)
- midcut: live150-tape.jsonl truncated 33 bytes before its end
  (`head -c $((size-33))`) — record 150 is cut mid-line. fleet-cell and
  fleet-tape both reject with `RESULT error=io detail=line 150: bad JSON:
  unterminated string`, exit 2; verify_tape.py crashes with
  JSONDecodeError, exit 1 (see README "Reference divergences").

## edge/*.jsonl — crafted edge-class probes

Built by hand (python3/tape.py, session 2027-01-01) to probe parser/walk edge
handling where Rust and Python diverge. Not real fleet data. Each has
three-walker goldens in `golden/` (fleet-cell text, fleet-tape text,
verify_tape.py text/stderr summary).

- seq_float2: `"seq":0.0` token, chain otherwise valid
- seq_str2: `"seq":"0"`
- seq_plus: `"seq":+0` (non-JSON numeric form)
- dupkey2: duplicate `"kind"` key inside measurement (python-side hash)
- prevnum: `"prev_hash":123` (non-string link)
- dotnum: `"ts":1000.5.` (malformed numeric token)
