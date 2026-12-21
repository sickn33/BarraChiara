# Changelog

## 0.4.0-beta.2 · 2026-12-21

- Identify the blue pill and white fallback icon with a visual guide and a comparison of three tools.
- Use English throughout the public documentation, test output and new state files.
- Migrate previous file names under a session lock. If recovery records conflict, preserve both and stop.

## 0.4.0-beta.1 · 2026-12-21

First public source beta for macOS 27.3.x on Apple silicon.

- Choose eligible active apps by bundle and team ID. All selections and login startup are opt-in.
- Restore the previous white indicator setting when an unselected app appears or the activity list becomes unreliable.
- Recover from interrupted writes with a local journal and a verified restore action.
- Build and install locally without a package manager. Run the native panel and preference tests against example data.

This is an independent adaptation of the preference format in [NoLive v26.12.21](https://github.com/syscl/NoLive/releases/tag/v26.12.21), by syscl and NoLive contributors. The selection policy, user interface, login controls and tests were developed for BarraChiara. Original attribution is preserved in [NOTICE](NOTICE).
