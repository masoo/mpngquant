# Mpngquant

Wrapper library for pngquant.

## Installation

Ruby 3.4 or later is required.

First, install pngquant 2.17 or later. Both 2.x and 3.x are supported. Debian 12 (bookworm) and later provide 2.x as the `pngquant` package, and Homebrew provides 3.x.

Add this line to your application's Gemfile:

```ruby
gem 'mpngquant'
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install mpngquant

## Usage

`optimize` returns the optimized image and the exit status (`Process::Status`) of pngquant.

```ruby
o, s = Mpngquant::Pngquant.optimize(infile: "./spec/test.png", quality: "50-80")
File.binwrite("out.png", o) if s.success?
```

With `output` or `ext`, the image is written to a file instead. An error while writing the file raises `SystemCallError`.

```ruby
# Writes to out.png
_, s = Mpngquant::Pngquant.optimize(infile: "./spec/test.png", output: "out.png", force: true)

# Writes to ./spec/test-new.png
_, s = Mpngquant::Pngquant.optimize(infile: "./spec/test.png", ext: "-new.png")
```

### Options

| Option | pngquant | Description |
| --- | --- | --- |
| `infile` | `pngfile` | Input file (required) |
| `colors` | `ncolors` | Maximum number of colors (2-256) |
| `quality` | `--quality` | `"min-max"` (0-100). The exit status is 99 if the result is below min |
| `speed` | `--speed` | 1 (slow) to 11 (fast) |
| `floyd` | `--floyd` | Dithering level (0-1). Can't be used with `nofs` |
| `nofs` | `--nofs` | Disable dithering |
| `posterize` | `--posterize` | Number of least significant bits to truncate (0-4) |
| `skip_if_larger` | `--skip-if-larger` | The exit status is 98 if the result isn't small enough |
| `strip` | `--strip` | Remove optional metadata |
| `transbug` | `--transbug` | Put the fully transparent color last in the palette |
| `output` | `--output` | Output file. Can't be used with `ext` |
| `ext` | `--ext` | Suffix of the output file. Can't contain `/` or `\` |
| `force` | `--force` | Overwrite existing files. Requires `output` or `ext` |
| `verbose` | `--verbose` | Print status messages. Requires `output` or `ext` |

Combinations that can't be used and values out of range raise `ArgumentError`.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/masoo/mpngquant.


## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
