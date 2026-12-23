# Changelog

All notable changes to this chart are documented in this file.

## [0.2.0]

### Fixed
- `init-config` waits for Valkey when `SEARXNG_VALKEY_URL` is set
  (`initContainer.waitForValkey`). SearXNG connects to it only when it starts, so
  a Valkey that started later left the limiter off until a restart.
- `search.formats` is at the top level of `settings.yml`. It was under `server`,
  where SearXNG does not read it, and `format=json` answered 403.
- `serverfault` is written whole: it is not among the defaults of SearXNG, which
  ignored it.
- `limiter.toml` in its current form: the section `real_ip` is deprecated, and
  `pass_ip` no longer lets every private address skip the limiter. The addresses
  of the SearXNG project no longer pass (`pass_searxng_org = false`).

### Added
- `general.contact_url`, empty: Wikipedia, Wikidata and OpenStreetMap do not load
  without it.

### Changed
- SearXNG `2026.12.22-3d7dbb6a3`, and busybox of `init-config` pinned by digest.

## [0.1.0]

First release of this fork of
[techpipe-io/searxng-helm-chart](https://github.com/techpipe-io/searxng-helm-chart).
