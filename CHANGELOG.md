# Changelog

All notable changes to the `ngen` module are documented in this file.

## [Unreleased]

### Fixed

- `ngen.doctor` no longer reports a block without inputs or outputs in `library.json`
  as an error: nflow accepts such blocks.

## [1.1.0] - 2026-12-31

### Added

- GitHub Actions workflow (`.github/workflows/tests.yml`): builds, tests and packages
  `ngen` on Ubuntu 26.04 with the Nelson 2.0.0 `.deb` package, and publishes the `.nmz` package
  as an artifact.

### Fixed

- nflow block plugins build against an installed Nelson (`.deb` layout): the
  library and include paths now come from `dlgetnflowlibraries` and
  `dlgetnflowincludes`, and child processes are started from
  `modulepath('nelson', 'bin')`.
- Scaffolded `module.json` files now declare the author in an `authors` array, the
  field read by `nmm` (`ngen.module`, `ngen.newmodule`). `ngen.doctor` reads
  `authors` too, and `ngen`'s own `module.json` uses it.

## [1.0.0] - 2026-12-30

- initial import