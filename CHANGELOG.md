# Changelog

All notable changes to this project are recorded here. Format follows Keep a Changelog; versioning follows Semantic Versioning.

## [0.21.0]

### Fixed
- a release build can no longer be signed with the committed debug key: without
  the release keystore secrets, any Release task fails with a clear message
- the IRCTC allowlist keeps only the verified `/online-charts/api` paths; the old
  `/bin/...` guesses are refused
- both WebViews refuse to navigate anywhere except `irctc.co.in`
- `remoteStation` now comes from `chartStatusResponseDto.remoteStationCode`,
  never from the boarding station
- `remoteStationCode` joined the capture value allowlist (a station code, not
  personal data)

### Added
- `chartCacheKey` and cache helpers on `ChartRunner` (ten-minute cache)
- a Node test that runs the capture script and proves no personal value and no
  header value is ever recorded
- the Worker refuses requests without the `X-RailPath-Install` header

## [Unreleased]

### Added
- PDF button on the full-screen timeline: builds a scrollable dark-theme PDF of
  every station with all its free berths and opens the share sheet (save to
  Files or Drive, or send on WhatsApp)
- Vacant Berths core logic (Phase 1): gap calculation from a berth's bookings,
  seat-hopping plans with the fewest changes, an IRCTC path allowlist and a rate
  limiter. 24 tests. The module has **no UI yet** and stays hidden until the
  Phase 0 feasibility check passes on a real phone.
- Documentation of the narrow IRCTC exception: `CONTRIBUTING.md`,
  `docs/RISK_REGISTER.md` (R-17), `docs/API_SOURCES.md` (S12),
  `docs/ARCHITECTURE.md` (section 11).

### Added — Phase 1: project setup
- Repository structure, MIT licence, contributing, security and conduct documents.
- Phase 0 documentation set: research, API sources, architecture, requirements, roadmap, risk register, data attribution.
- Flutter application skeleton: theme with light/dark, router, home screen, module screens with honest unavailable states, en/hi/mr localisation layer.
- Data provenance model: `DataMeta` with source, timestamp, kind and confidence; `ProvenanceBadge` widget.
- Provider abstraction: `RailDataProvider` with capability flags, an `UnavailableProvider` default and a clearly labelled sample provider for development.
- Cloudflare Worker backend skeleton (health, sources, live, board, pnr endpoints) with caching and a quota guard.
- FastAPI fallback backend skeleton.
- Data pipeline script for building the offline timetable pack.
- CI: Flutter analyse/test/build, backend typecheck and tests, secret scan, release workflow, weekly data refresh.
- Issue templates, pull request template, Dependabot.
