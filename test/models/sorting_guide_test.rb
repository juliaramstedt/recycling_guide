require "test_helper"

class SortingGuideTest < ActiveSupport::TestCase
  test "answers in Swedish for every material" do
    {
      paper: "Pappersförpackningar",
      plastic: "Plastförpackningar",
      metal: "Metallförpackningar",
      clear_glass: "Ofärgade glasförpackningar",
      colored_glass: "Färgade glasförpackningar",
      other: "Restavfall",
      unknown: "Osäkert material"
    }.each do |material, title|
      assert_equal [ title ], guide(material).steps.map(&:title)
    end
  end

  test "every material has a rule" do
    assert_equal Packaging::MATERIALS.sort, SortingGuide::FRACTIONS.keys.sort
  end

  test "every fraction and warning has a text" do
    fractions = SortingGuide::FRACTIONS.values + %i[ deposit hazardous not_packaging ]
    fractions.each { |fraction| assert SortingGuide::Step.new(part: nil, fraction: fraction).tip.present? }

    (Packaging::CONTENTS - [ :ordinary ]).each { |contents| assert guide(:metal, contents: contents).warning.present? }
  end

  test "sorts a jam jar and its lid separately" do
    jar = Packaging.new(parts: [ { name: "Burk", material: :clear_glass }, { name: "Lock", material: :metal } ])

    assert_equal [ "Burk: Ofärgade glasförpackningar", "Lock: Metallförpackningar" ], SortingGuide.new(jar).steps.map(&:to_s)
  end

  test "deposit bottles are returned whole" do
    bottle = Packaging.new(parts: [ { name: "Flaska", material: :plastic }, { name: "Kork", material: :plastic } ], deposit: true)

    assert_equal [ "Hela förpackningen: Pant" ], SortingGuide.new(bottle).steps.map(&:to_s)
  end

  test "empty spray cans are metal" do
    can = guide(:metal, contents: :aerosol, emptied: true)

    assert_equal [ :metal ], can.steps.map(&:fraction)
    assert_nil can.warning
  end

  test "spray cans that aren't empty are hazardous waste" do
    can = guide(:metal, contents: :aerosol, emptied: false)

    assert_equal [ :hazardous ], can.steps.map(&:fraction)
    assert_nil can.warning
  end

  test "warns when it can't tell if a spray can is empty" do
    can = guide(:metal, contents: :aerosol)

    assert_equal [ :metal ], can.steps.map(&:fraction)
    assert_match "pys-tom", can.warning
  end

  test "packaging with paint or chemical residue is hazardous waste" do
    assert_equal [ :hazardous ], guide(:plastic, contents: :chemical, emptied: false).steps.map(&:fraction)
    assert_match "färg", guide(:plastic, contents: :chemical).warning
  end

  test "some hazard symbols mean hazardous waste even when empty" do
    %i[ gas_cylinder environmental_hazard skull_and_crossbones ].each do |symbol|
      assert_equal [ :hazardous ], guide(:plastic, emptied: true, hazard_symbols: [ symbol ]).steps.map(&:fraction)
    end

    assert_equal [ :plastic ], guide(:plastic, emptied: true, hazard_symbols: [ :other ]).steps.map(&:fraction)
  end

  test "hazardous waste wins over deposit" do
    assert_equal [ :hazardous ], guide(:plastic, deposit: true, contents: :chemical, emptied: false).steps.map(&:fraction)
  end

  test "ordinary packaging has no warning" do
    assert_nil guide(:paper).warning
  end

  test "things that aren't packaging get their own answer" do
    assert_equal [ :not_packaging ], SortingGuide.new(Packaging.new(packaging: false)).steps.map(&:fraction)
  end

  private
    def guide(material, **options)
      SortingGuide.new(Packaging.new(parts: [ { name: "Förpackning", material: material } ], **options))
    end
end
