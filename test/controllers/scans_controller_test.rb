require "test_helper"
require "test_helpers/fake_claude"

class ScansControllerTest < ActionDispatch::IntegrationTest
  test "shows the camera button" do
    get root_path

    assert_response :success
    assert_select "input[type=file][accept='image/*'][capture=environment]"
    assert_select "label", /Ta en bild/
  end

  test "shows how to sort each part" do
    with_claude(FakeClaude.new) { post scan_path, params: { photo: photo } }

    assert_response :success
    assert_select "turbo-frame#scan li", 2
    assert_select "li", /Burk\s+Ofärgade glasförpackningar/
    assert_select "li", /Lock\s+Metallförpackningar/
  end

  test "shows the warning when it matters if the item is empty" do
    can = { **FakeClaude::JAR, parts: [ { name: "Burk", material: "metal" } ], contents: "aerosol" }
    with_claude(FakeClaude.new(can.to_json)) { post scan_path, params: { photo: photo } }

    assert_select "p", /Obs!.*pys-tom/
  end

  test "escapes names that come from the photo" do
    jar = { **FakeClaude::JAR, parts: [ { name: "<script>alert(1)</script>", material: "metal" } ] }
    with_claude(FakeClaude.new(jar.to_json)) { post scan_path, params: { photo: photo } }

    assert_select "li script", 0
  end

  test "explains when the photo can't be understood" do
    with_claude(FakeClaude.new(stop_reason: :refusal)) { post scan_path, params: { photo: photo } }

    assert_error :unprocessable_entity, /Det gick inte att tolka bilden/
  end

  test "explains when Claude can't be reached" do
    error = Anthropic::Errors::APIConnectionError.new(url: URI("https://example.com"))
    with_claude(FakeClaude.new(error: error)) { post scan_path, params: { photo: photo } }

    assert_error :service_unavailable, /Tjänsten svarar inte/
  end

  test "asks for a photo when there isn't one" do
    post scan_path
    assert_error :unprocessable_entity, /Ingen bild/

    post scan_path, params: { photo: "text" }
    assert_error :unprocessable_entity, /Ingen bild/
  end

  test "stops after 20 scans an hour" do
    store = ActiveSupport::Cache::MemoryStore.new
    null_store = ScansController.cache_store
    null_store.define_singleton_method(:increment) { |*args, **options| store.increment(*args, **options) }

    20.times { post scan_path }
    assert_response :unprocessable_entity

    post scan_path
    assert_error :too_many_requests, /många bilder/
  ensure
    null_store.singleton_class.remove_method(:increment)
  end

  private
    def photo
      fixture_file_upload("public/icon.png", "image/png")
    end

    def assert_error(status, text)
      assert_response status
      assert_select "turbo-frame#scan p[role=alert]", text
      assert_select "turbo-frame#scan input[type=file]"
    end

    def with_claude(fake)
      original = PhotoAnalysis.method(:client)
      PhotoAnalysis.define_singleton_method(:client) { fake }
      yield
    ensure
      PhotoAnalysis.define_singleton_method(:client, original)
    end
end
