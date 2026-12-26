# Stands in for the Claude API and remembers what was sent to it.
class FakeClaude
  Block = Data.define(:type, :text)
  Message = Data.define(:stop_reason, :content, :usage)

  JAR = {
    is_packaging: true,
    parts: [ { name: "Burk", material: "clear_glass" }, { name: "Lock", material: "metal" } ],
    contents: "ordinary", emptied: "cannot_tell", deposit: false, hazard_symbols: []
  }.freeze

  attr_reader :sent

  def initialize(text = JAR.to_json, stop_reason: :end_turn, error: nil)
    @message = Message.new(stop_reason: stop_reason, content: [ Block.new(type: :text, text: text) ], usage: nil)
    @error = error
  end

  def messages = self

  def create(**params)
    raise @error if @error
    @sent = params
    @message
  end
end
