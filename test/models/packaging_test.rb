require "test_helper"

class PackagingTest < ActiveSupport::TestCase
  test "accepts strings, as they arrive from JSON" do
    packaging = Packaging.new(parts: [ { name: "Burk", material: "metal" } ], contents: "aerosol", hazard_symbols: [ "other" ])

    assert_equal :metal, packaging.parts.first.material
    assert_equal :aerosol, packaging.contents
    assert_equal [ :other ], packaging.hazard_symbols
  end

  test "rejects unknown values" do
    assert_raises(ArgumentError) { Packaging.new(parts: [ { name: "Burk", material: "wood" } ]) }
    assert_raises(ArgumentError) { Packaging.new(parts: [ { name: "Burk", material: "metal" } ], contents: "lava") }
    assert_raises(ArgumentError) { Packaging.new(parts: [ { name: "Burk", material: "metal" } ], hazard_symbols: [ "smiley" ]) }
  end

  test "requires parts unless the item isn't packaging" do
    assert_raises(ArgumentError) { Packaging.new(parts: []) }
    assert_not Packaging.new(packaging: false).packaging?
  end
end
