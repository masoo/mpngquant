# Changelog

## 1.0.0 (2026-12-20)

### Breaking changes

- Ruby 3.4 or later is required.
- `force`, `skip_if_larger`, `ext`, `nofs`, `posterize`, `strip` and `verbose` now take effect. They were accepted but ignored in 0.2.0.
- With `ext`, the image is written to a file next to `infile` and is no longer returned.
- `force` and `verbose` require `output` or `ext`, and raise `ArgumentError` without them.
- Values out of range for `quality`, `speed`, `posterize`, `colors` and `floyd` raise `ArgumentError` instead of returning a failed status.
- `supported?` returns `true` or `false` instead of a `Process::Status`, and returns `false` when pngquant fails to run.

### Added

- `colors`, `floyd`, `output` and `transbug` options.
- Support for pngquant 3.x in addition to 2.x (2.17 or later).

### Fixed

- `optimize` raised `ArgumentError` when called without options.
- The repository URLs in the gemspec pointed to another repository.

### Security

- `ext` can't contain a path separator, so the output file can't be placed outside the directory of `infile`.
- pngquant no longer writes into the output directory. It followed a symbolic link placed at `<output>.tmp`, so another user who could write to that directory could make it overwrite any file. An error while writing the output file raises `SystemCallError`.

## 0.2.0 (2021-04-07)

- Add `Mpngquant::Pngquant.supported?`.

## 0.1.0 (2021-03-29)

- Initial release.
