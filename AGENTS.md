# dotfiles — agent notes

- **Never stow `~/.codex/config.toml`.** Codex writes it itself (project trust, `hooks.state`
  hashes, `[tui]`), so a tracked copy turns machine state into diffs in this public repo. Shared
  Codex policy goes in `system/codex/config.toml`, which `install.sh` copies to the system layer
  `/etc/codex/config.toml`.
- **A green `scripts/test` inside an agent sandbox does not mean green on a desktop.** The sandbox
  has no Wayland display and always sets `TMPDIR`; a real session has a display and often no
  `TMPDIR`. Both differences once broke the suite only outside the sandbox (2026-11-03: kanshi
  attached to the live display and hung; `${TMPDIR:?}` sections wrote stubs into `/`). Have the
  suite run in a real terminal before calling a test change done.
- **A file added to an already-stowed package does not appear on any machine until it is
  re-stowed there** (`stow -d ~/src/dotfiles/config-stow -t ~ -R <pkg>`): stow links the files
  that exist when it runs, and a directory it did not fold gets no new links. Pulling the repo is
  not enough. Any change that adds a file to a package needs this step in its hand-over, once per
  machine. (2026-12-13: `herdr-whereami` went missing for a week this way, and its
  SessionStart hook said nothing.)
