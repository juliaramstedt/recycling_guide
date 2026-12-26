# Checks how well the app sorts real photos. Each photo is a paid API call.
#
#   bin/rails runner script/photo_test.rb                         all photos
#   bin/rails runner script/photo_test.rb syltburk.jpg chips.jpg  only these
#   MODEL=claude-sonnet-5-6 bin/rails runner script/photo_test.rb another model
#
# Put photos in photo_test/photos and the right answers in photo_test/answers.yml.

$stdout.sync = true

folder = Rails.root.join("photo_test")
answers = YAML.load_file(folder.join("answers.yml")) || {}
model = ENV.fetch("MODEL", PhotoAnalysis::MODEL)

# USD per million tokens, input and output (checked 2026-12-26).
prices = { "claude-opus-5-6" => [ 4, 20 ], "claude-sonnet-5-6" => [ 2, 10 ], "claude-haiku-5-5" => [ 0.1, 0.5 ] }

photos = folder.join("photos").glob("*").select(&:file?).map { |path| path.basename.to_s }.sort
abort "No photos yet. Add some to photo_test/photos." if photos.empty?

fractions = SortingGuide::FRACTIONS.values + %i[ deposit hazardous not_packaging ]
misspelled = answers.values.flatten.map(&:to_s).uniq - fractions.map(&:to_s)
abort "Unknown words in answers.yml: #{misspelled.join(", ")}" if misspelled.any?

missing = answers.keys - photos
puts "Answers without a photo: #{missing.join(", ")}" if missing.any?
unanswered = photos - answers.keys
puts "Photos without an answer, skipped: #{unanswered.join(", ")}" if unanswered.any?

unknown_names = ARGV - answers.keys
abort "Not in answers.yml: #{unknown_names.join(", ")}" if unknown_names.any?

selected = photos & answers.keys
selected &= ARGV if ARGV.any?
abort "Nothing to test. Add the right answers to photo_test/answers.yml." if selected.empty?

client = PhotoAnalysis.client

puts "Testing #{selected.size} photos with #{model}...\n\n"

queue = Queue.new(selected).close
results = Queue.new
workers = Array.new(4) do
  Thread.new do
    while (photo = queue.pop)
      analysis = PhotoAnalysis.new(folder.join("photos", photo), model: model, client: client)
      begin
        guide = SortingGuide.new(analysis.packaging)
        results << { photo:, steps: guide.steps, warning: guide.warning, usage: analysis.usage }
      rescue Anthropic::Errors::AuthenticationError
        queue.clear
        results << { not_signed_in: true }
      rescue PhotoAnalysis::Error, Anthropic::Errors::Error => error
        results << { photo:, error: error.message, usage: analysis.usage }
      end
    end
  end
end
workers.each(&:join)

results = Array.new(results.size) { results.pop }
if results.any? { |result| result[:not_signed_in] }
  abort "Claude didn't accept the sign-in. Set ANTHROPIC_API_KEY, or add anthropic: api_key: with bin/rails credentials:edit."
end

results = results.sort_by { |result| result[:photo] }
right = 0
wrong_by_fraction = Hash.new(0)

results.each do |result|
  expected = Array(answers[result[:photo]]).map(&:to_sym).uniq.sort

  if result[:error]
    puts "ERROR  #{result[:photo]}: #{result[:error]}"
    next
  end

  actual = result[:steps].map(&:fraction).uniq.sort
  if actual == expected
    right += 1
    puts "OK     #{result[:photo]}"
  else
    puts "WRONG  #{result[:photo]}: expected #{expected.join(", ")}"
    (expected - actual).each { |fraction| wrong_by_fraction["#{fraction} missed"] += 1 }
    (actual - expected).each { |fraction| wrong_by_fraction["#{fraction} added"] += 1 }
  end
  result[:steps].each { |step| puts "         #{step}" }
  puts "         Obs! #{result[:warning]}" if result[:warning]
end

errors = results.count { |result| result[:error] }
puts "\n#{right} of #{results.size} right (#{(100.0 * right / results.size).round}%)#{", #{errors} errors" if errors.positive?}"
wrong_by_fraction.sort_by { |_, count| -count }.each { |mistake, count| puts "  #{mistake}: #{count}" }

if (input, output = prices[model])
  usages = results.filter_map { |result| result[:usage] }
  cost = usages.sum { |usage| usage.input_tokens * input + usage.output_tokens * output } / 1_000_000.0
  puts "Cost: about $#{format("%.3f", cost)}" if usages.any?
end
