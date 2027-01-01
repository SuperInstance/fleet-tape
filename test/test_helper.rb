# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "fleet_tape"
require "minitest/autorun"

module FTFixtures
  FIX = File.expand_path("fixtures", __dir__)

  def golden(name)
    File.read(File.join(FIX, "golden", name))
  end

  def fixture(name)
    File.join(FIX, name)
  end
end
