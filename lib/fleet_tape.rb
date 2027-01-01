# frozen_string_literal: true

require_relative "fleet_tape/version"
require_relative "fleet_tape/json"
require_relative "fleet_tape/tape"
require_relative "fleet_tape/cli"

# FleetTape verifies SuperInstance quilt-cell/v1 hash-chained witness tapes
# with zero runtime dependencies: a genuine independent Ruby port of
# fleet-cell's token-preserving canonical JSON writer, Digest::SHA256 from
# stdlib, and the fleet-cell chain-walk semantics. It is the fourth
# independent implementation of the fleet's trust surface after
# fleet-cell (Rust), verify_tape.py (Python) and tape-walk.js (browser).
module FleetTape
end
