# Swedish sorting rules for packaging, based on Sopor.nu (checked 2026-12-26):
#
#   https://www.sopor.nu/sortera-och-aatervinn/foerpackningar/
#   https://www.sopor.nu/sortera-och-aatervinn/foerpackningar/plastfoerpackningar/
#   https://www.sopor.nu/sortera-och-aatervinn/foerpackningar/metallfoerpackningar/
#   https://www.sopor.nu/sortera-och-aatervinn/pant/
#
# The Swedish texts are in config/locales/sorting.sv.yml.
class SortingGuide
  # Where one part goes. A nil part means the whole item goes to the same place.
  Step = Data.define(:part, :fraction) do
    def title = I18n.t!("sorting.fractions.#{fraction}.title")
    def tip = I18n.t!("sorting.fractions.#{fraction}.tip")
    def to_s = "#{part || I18n.t!("sorting.whole_item")}: #{title}"
  end

  FRACTIONS = {
    paper: :paper,
    plastic: :plastic,
    metal: :metal,
    clear_glass: :clear_glass,
    colored_glass: :colored_glass,
    other: :residual,
    unknown: :unknown
  }.freeze

  # Hazardous waste even when the packaging is completely empty and dry.
  ALWAYS_HAZARDOUS_SYMBOLS = %i[ gas_cylinder environmental_hazard skull_and_crossbones ].freeze

  def initialize(packaging)
    @packaging = packaging
  end

  # Safety comes first, so hazardous waste is checked before everything else.
  def steps
    if hazardous?
      whole_item :hazardous
    elsif !packaging.packaging?
      whole_item :not_packaging
    elsif packaging.deposit?
      whole_item :deposit
    else
      packaging.parts.map { |part| Step.new(part: part.name, fraction: FRACTIONS.fetch(part.material)) }
    end
  end

  # Set when the answer depends on whether the item is empty and we can't tell.
  def warning
    I18n.t!("sorting.warnings.#{packaging.contents}") if may_hold_residue? && !hazardous? && !packaging.emptied?
  end

  private
    attr_reader :packaging

    def hazardous?
      (packaging.hazard_symbols & ALWAYS_HAZARDOUS_SYMBOLS).any? || (may_hold_residue? && packaging.not_emptied?)
    end

    def may_hold_residue?
      packaging.contents != :ordinary
    end

    def whole_item(fraction)
      [ Step.new(part: nil, fraction: fraction) ]
    end
end
