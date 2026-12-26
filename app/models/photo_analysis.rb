require "image_processing/vips"

# Photos come from strangers, so only allow image formats that are safe to open.
Vips.block_untrusted(true)

# Asks Claude what's in a photo and returns it as a Packaging. It only identifies
# the item. How to sort it is decided by SortingGuide.
class PhotoAnalysis
  class Error < StandardError; end

  MODEL = "claude-opus-5-6"
  MAX_IMAGE_SIZE = 1500 # pixels, longest side
  LANGUAGES = { sv: "Swedish", en: "English" }.freeze
  EMPTIED = { "yes" => true, "no" => false, "cannot_tell" => nil }.freeze

  # Every field is required, so a missing answer is an error and never
  # mistaken for "nothing found".
  SCHEMA = {
    type: "object",
    additionalProperties: false,
    required: %w[ is_packaging parts contents emptied deposit hazard_symbols ],
    properties: {
      is_packaging: { type: "boolean" },
      parts: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: %w[ name material ],
          properties: {
            name: { type: "string" },
            material: { type: "string", enum: Packaging::MATERIALS.map(&:to_s) }
          }
        }
      },
      contents: { type: "string", enum: Packaging::CONTENTS.map(&:to_s) },
      emptied: { type: "string", enum: EMPTIED.keys },
      deposit: { type: "boolean" },
      hazard_symbols: { type: "array", items: { type: "string", enum: Packaging::HAZARD_SYMBOLS.map(&:to_s) } }
    }
  }.freeze

  PROMPT = <<~TEXT
    Identify the packaging in this photo. Your answer is used to tell someone in Sweden how to sort it for recycling, so accuracy matters more than completeness. Describe only the main item, not the background.

    is_packaging: true for anything made to contain, protect or carry a product, such as jars, bottles, cartons, bags and wrapping. False for products in their own right, such as drinking glasses, toys, cutlery, newspapers and envelopes.

    parts: the parts that can be separated by hand without tools, such as a jar and its lid. Include only parts you can see. If materials can't be separated by hand, treat them as one part and give the material there is most of. Use an empty list if it isn't packaging.
    - name: a short everyday name in %{language}, starting with a capital letter.
    - material:
      - paper: paper and cardboard, including milk and juice cartons with a thin plastic or foil lining.
      - plastic: hard and soft plastic, including polystyrene foam and crisp bags with a shiny inside.
      - metal: cans, tubes, foil, metal lids and bottle caps.
      - clear_glass: colourless glass.
      - colored_glass: glass with any tint, such as green or brown.
      - other: a material you recognise that isn't listed, such as wood, natural cork or ceramic.
      - unknown: you can't tell from the photo. Prefer this to guessing.

    contents: what the packaging held. aerosol for pressurised spray cans of any kind, chemical for paint, glue, solvents and similar products, ordinary for everything else, including food, cosmetics and cleaning products without such chemicals.

    emptied: yes or no only if the photo shows it, otherwise cannot_tell. A closed or opaque container is cannot_tell.

    deposit: true if a Swedish deposit mark (pant) is visible, or if it is clearly a drink can or plastic drink bottle sold in Sweden with a deposit. Otherwise false.

    hazard_symbols: the red-bordered diamond hazard symbols printed on the item. gas_cylinder, environmental_hazard (dead tree and fish), skull_and_crossbones, or other for any other hazard diamond. Use an empty list if you see none.
  TEXT

  attr_reader :usage

  def initialize(path, model: MODEL, client: self.class.client)
    @path = path
    @model = model
    @client = client
  end

  def self.client
    options = { timeout: 45, max_retries: 1 } # someone is waiting for the answer
    key = Rails.application.credentials.dig(:anthropic, :api_key)
    options[:api_key] = key if key
    Anthropic::Client.new(**options)
  end

  def packaging
    @packaging ||= build_packaging(request)
  end

  private
    attr_reader :path, :model, :client

    def request
      message = client.messages.create(
        model: model,
        max_tokens: 16_000,
        output_config: { effort: "medium", format: { type: "json_schema", schema: SCHEMA } },
        messages: [ { role: "user", content: [ image, { type: "text", text: prompt } ] } ]
      )
      @usage = message.usage

      # Anything else, such as a refusal, means the answer can't be trusted.
      raise Error, "no usable answer (#{message.stop_reason})" unless message.stop_reason == :end_turn

      JSON.parse(message.content.reverse.find { |block| block.type == :text }&.text.to_s)
    rescue JSON::ParserError
      raise Error, "the answer wasn't valid JSON"
    end

    def build_packaging(answer)
      Packaging.new(
        packaging: answer.fetch("is_packaging"),
        parts: answer.fetch("parts").map(&:symbolize_keys),
        contents: answer.fetch("contents"),
        emptied: EMPTIED.fetch(answer.fetch("emptied")),
        deposit: answer.fetch("deposit"),
        hazard_symbols: answer.fetch("hazard_symbols")
      )
    rescue KeyError, ArgumentError => error
      raise Error, "incomplete answer: #{error.message}"
    end

    def prompt
      format(PROMPT, language: LANGUAGES.fetch(I18n.locale))
    end

    def image
      { type: "image", source: { type: "base64", media_type: "image/jpeg", data: Base64.strict_encode64(jpeg) } }
    end

    # Shrinks the photo, turns it the right way up and removes metadata such as
    # the GPS position. Also converts iPhone HEIC photos, which Claude can't read.
    def jpeg
      file = ImageProcessing::Vips.source(path.to_s).resize_to_limit(MAX_IMAGE_SIZE, MAX_IMAGE_SIZE)
        .convert("jpg").saver(strip: true, quality: 85).call
      file.binmode.read
    rescue Vips::Error, ImageProcessing::Error => error
      raise Error, "couldn't read the photo: #{error.message.lines.first&.strip}"
    ensure
      file&.close!
    end
end
