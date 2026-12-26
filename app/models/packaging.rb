class Packaging
  # A part is something you can remove by hand, without tools: a jar and its lid
  # are two parts. A part made of several materials that can't be separated
  # counts as the material there is most of.
  Part = Data.define(:name, :material)

  MATERIALS = %i[ paper plastic metal clear_glass colored_glass other unknown ].freeze
  CONTENTS = %i[ ordinary chemical aerosol ].freeze
  HAZARD_SYMBOLS = %i[ gas_cylinder environmental_hazard skull_and_crossbones other ].freeze

  attr_reader :parts, :contents, :hazard_symbols

  # parts:          [{ name: "Burk", material: :clear_glass }, ...]
  # contents:       :chemical covers paint, glue, solvents and similar
  # emptied:        true, false, or nil when it can't be seen
  # deposit:        true if it has a Swedish deposit (pant) mark
  # hazard_symbols: symbols printed on the item
  # packaging:      false for things that aren't packaging
  def initialize(parts: [], contents: :ordinary, emptied: nil, deposit: false, hazard_symbols: [], packaging: true)
    @parts = parts.map { |part| Part.new(name: part.fetch(:name), material: known(part.fetch(:material), MATERIALS)) }
    @contents = known(contents, CONTENTS)
    @emptied = emptied
    @deposit = deposit
    @hazard_symbols = hazard_symbols.map { |symbol| known(symbol, HAZARD_SYMBOLS) }
    @packaging = packaging

    raise ArgumentError, "packaging needs at least one part" if packaging && @parts.empty?
  end

  def packaging? = @packaging
  def deposit? = @deposit
  def emptied? = @emptied == true
  def not_emptied? = @emptied == false

  private
    def known(value, allowed)
      value.to_sym.tap do |symbol|
        raise ArgumentError, "unknown value #{value.inspect}, expected one of #{allowed.join(", ")}" unless allowed.include?(symbol)
      end
    end
end
