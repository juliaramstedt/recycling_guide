require "test_helper"
require "test_helpers/fake_claude"

class PhotoAnalysisTest < ActiveSupport::TestCase
  JAR = FakeClaude::JAR

  setup do
    @photo = Tempfile.new([ "photo", ".png" ])
    Vips::Image.black(3000, 2000).write_to_file(@photo.path)
  end

  teardown { @photo.close! }

  test "turns the answer into packaging that can be sorted" do
    steps = SortingGuide.new(analyze(JAR).packaging).steps

    assert_equal [ "Burk: Ofärgade glasförpackningar", "Lock: Metallförpackningar" ], steps.map(&:to_s)
  end

  test "keeps track of whether the item is empty" do
    can = { **JAR, parts: [ { name: "Burk", material: "metal" } ], contents: "aerosol" }

    assert analyze({ **can, emptied: "yes" }).packaging.emptied?
    assert analyze({ **can, emptied: "no" }).packaging.not_emptied?
    assert_match "pys-tom", SortingGuide.new(analyze({ **can, emptied: "cannot_tell" }).packaging).warning
  end

  test "sends a smaller JPEG and asks for Swedish names" do
    client = FakeClaude.new(JAR.to_json)
    PhotoAnalysis.new(@photo.path, client: client).packaging
    image, text = client.sent[:messages].first[:content]

    sent_image = Vips::Image.new_from_buffer(Base64.decode64(image[:source][:data]), "")
    assert_equal [ 1500, 1000 ], sent_image.size
    assert_equal "image/jpeg", image[:source][:media_type]
    assert_match "name in Swedish", text[:text]
  end

  test "an answer with a missing field is an error" do
    JAR.each_key do |field|
      assert_raises(PhotoAnalysis::Error, "without #{field}") { analyze(JAR.except(field)).packaging }
    end
  end

  test "packaging without parts is an error" do
    assert_raises(PhotoAnalysis::Error) { analyze({ **JAR, parts: [] }).packaging }
  end

  test "an answer that was cut off or refused is an error" do
    %i[ refusal max_tokens schema_enforcement_failed ].each do |stop_reason|
      client = FakeClaude.new(JAR.to_json, stop_reason: stop_reason)
      assert_raises(PhotoAnalysis::Error) { PhotoAnalysis.new(@photo.path, client: client).packaging }
    end

    assert_raises(PhotoAnalysis::Error) { PhotoAnalysis.new(@photo.path, client: FakeClaude.new("{")).packaging }
  end

  test "a file that isn't a photo is an error" do
    Tempfile.create([ "text", ".jpg" ]) do |file|
      file.write("hello")
      file.flush
      assert_raises(PhotoAnalysis::Error) { PhotoAnalysis.new(file.path, client: FakeClaude.new(JAR.to_json)).packaging }
    end
  end

  private
    def analyze(answer)
      PhotoAnalysis.new(@photo.path, client: FakeClaude.new(answer.to_json))
    end
end
