# Recycling Guide

Snap a photo of any packaging and find out how to recycle it in Sweden.

It's a mobile-friendly web app in Swedish. A photo of a jam jar gives an answer like this:

> **Burk:** Ofärgade glasförpackningar
> **Lock:** Metallförpackningar

The app covers packaging only, not batteries, electronics or other household waste.

## How it works

1. The phone's camera opens from an ordinary web page.
2. [Claude](https://platform.claude.com/docs) identifies the item: its parts, what they're made of, any deposit mark (*pant*) and any hazard symbols.
3. Sorting rules in plain Ruby decide where each part goes.

Claude never gives the sorting advice itself. The rules follow [Sopor.nu](https://www.sopor.nu/), the Swedish guide to waste sorting, and are easy to read, test and correct. If the material can't be made out, the app says so and asks for a photo of the recycling symbol.

| File | What it does |
| --- | --- |
| [`photo_analysis.rb`](app/models/photo_analysis.rb) | Sends the photo to Claude and checks the answer |
| [`packaging.rb`](app/models/packaging.rb) | Describes the item in the photo |
| [`sorting_guide.rb`](app/models/sorting_guide.rb) | The sorting rules, with links to their sources |
| [`config/locales`](config/locales) | All the Swedish text |

The answers can be wrong, and local rules vary. This project isn't affiliated with Sopor.nu or any municipality.

## Privacy

The app doesn't save photos. They are shrunk and stripped of metadata, such as location, and then sent to Anthropic, which may keep them for up to 30 days.

## Getting started

You need:

- Ruby 4.0.10
- PostgreSQL, running locally
- [libvips](https://www.libvips.org/install.html) (`brew install vips` on macOS)
- Your own access to Claude, see below

### Access to Claude

The app doesn't come with an API key. The one in `config/credentials.yml.enc` is encrypted and only works for the owner of this repo, so you need your own [Claude Console](https://platform.claude.com) account with credit. Every scan is a paid API call.

Either sign in through your browser with the [`ant` command-line tool](https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart):

```sh
ant auth login
```

Or [create an API key](https://platform.claude.com/settings/keys) and set it in the terminal where you start the app:

```sh
export ANTHROPIC_API_KEY=your-key
```

Without either, the page opens but scans fail.

### Install and run

```sh
git clone https://github.com/juliaramstedt/recycling_guide.git
cd recycling_guide
bin/setup
```

`bin/setup` installs the gems, prepares the database and starts the app at http://localhost:3000. After that, start it with `bin/dev`.

To try it on your phone, run `bin/rails server -b 0.0.0.0` and open `http://<your computer's IP address>:3000` on the same Wi-Fi.

## Tests

```sh
bin/rails test   # uses a stand-in for Claude, so it's free
```

### Measuring accuracy

A separate script runs real photos through Claude and scores the results. Each photo is a paid API call.

1. Put your photos in `photo_test/photos`. Git ignores them.
2. Replace the answers in [`photo_test/answers.yml`](photo_test/answers.yml) with the right ones for your photos.
3. Run the script:

```sh
bin/rails runner script/photo_test.rb
MODEL=claude-sonnet-5-6 bin/rails runner script/photo_test.rb   # compare another model
```

## Built with

Ruby on Rails 8.1, Hotwire, Tailwind CSS, PostgreSQL and the [Anthropic Ruby SDK](https://github.com/anthropics/anthropic-sdk-ruby).
