# Rex configuration

This directory manages custom Rex settings, supporting scripts, and tests.

| File | Responsibility |
| --- | --- |
| `init.lua` | Loads the configuration files in order. |
| `actions.lua` | Custom actions, including session closure and attention jumps. |
| `plugins.lua` | All managed plugin declarations, options, and build commands. |
| `keybindings.lua` | All keyboard shortcuts and key modes, including plugin shortcuts. |
| `rexpack_config.lua` | Shared rexpack options for Rex and the CLI. |
| `rexpack-lock.json` | Exact installed plugin commits. |

`init.lua` reads the other files from `~/dev/dotfiles/rex`, so the existing
`~/.config/rex/init.lua` symlink needs no change. Files use `dofile` so each
reload reads their latest contents.

After changing any Lua configuration file, run `rex config check` and
`rex config reload`.

## Plugin management

[rexpack](https://github.com/tenfyzhong/rexpack) manages Copy Mode and the
custom Rexflash fork. Smart Splits continues to use the checkout managed by
Neovim's lazy.nvim. The manager itself is installed at `~/.config/rex/rexpack`
(initially commit `ea41b6f71e59d6e045e8e8b21e3a400991e4f24e`).

For a new installation, clone the manager and link its shared configuration:

```sh
git clone git@github-ysjn:tenfyzhong/rexpack.git "$HOME/.config/rex/rexpack"
git clone --branch perf/startup-latency git@github-ysjn:ysjn/rexflash.git "$HOME/dev/rexflash"
ln -s "$HOME/dev/dotfiles/rex/rexpack_config.lua" "$HOME/.config/rex/rexpack_config.lua"
"$HOME/.config/rex/rexpack/bin/rexpack" install
"$HOME/.config/rex/rexpack/bin/rexpack" build rexflash
rex config check
rex config reload
```

The SSH URLs use this Mac's `github-ysjn` host alias. `.zshrc` adds the manager's
`bin` directory to PATH in new shells. `install.sh` also links the shared config.

`plugins.lua` returns the complete plugin list, with each plugin's configuration
beside its repository. `rexpack_config.lua` reads this list for both Rex and the
CLI, using absolute paths through the config symlink. Add new plugins to this
table, then run `rexpack install`, check the config, and reload Rex. Managed
checkouts live at `~/.local/share/rex/rexpack` by default. Copy Mode sets
`dev = false` to use its managed checkout. Rexflash explicitly sets
`dir = ~/dev/rexflash`, sharing one checkout for development and execution.
Rexpack loads and explicitly builds that directory; it does not clone, update,
or lock the local source. No Homebrew Rexflash installation is required.

```sh
rexpack list
rexpack install                  # install missing declarations at locked commits
rexpack update rex-copy-mode      # update one plugin and its lock entry
rexpack build rexflash            # rebuild the local ~/dev/rexflash checkout
rex config check
rex config reload
```

Commit `rexpack-lock.json` with intentional managed-plugin updates; its `.state`
file is ignored. To recover an earlier Copy Mode version, restore the earlier
lockfile, run `rexpack restore`, and reload Rex. Local Rexflash is excluded from
this lockfile and must be changed through Git in `~/dev/rexflash`.

The unified Rexflash checkout currently uses `perf/startup-latency`. Edit or
update it with Git, run `rexpack build rexflash`, then reload Rex. Changes do
not need a push before local use. Opening Rex and checking or reloading its
config never builds or downloads plugins.

## Codex and Antigravity CLI line scrolling

`Ctrl+B` and `Ctrl+F` run the `agent_line_scroll` action in `actions.lua`
(with key repeat enabled):

- When Codex is the local foreground process, `Ctrl+B` sends three `PageUp` keys
  and `Ctrl+F` sends three `PageDown` keys directly to the pane. With the Codex
  configuration below, each shortcut scrolls three lines in the fullscreen
  conversation without entering selection mode and replaces those keys'
  input-cursor movement in Codex.
- When OpenCode (`opencode` or `.opencode`) is the local foreground process,
  `Ctrl+B` sends three `Ctrl+Alt+Y` CSI u sequences (`\27[121;7u`) and `Ctrl+F`
  sends three `Ctrl+Alt+E` CSI u sequences (`\27[101;7u`) directly to the pane,
  matching OpenCode V2's default `session.line.up` / `session.line.down`
  bindings without customizing OpenCode scroll keybinds.
- When Antigravity CLI (`antigravity`, `agy`, or `node` running
  `.../gemini-double-check/scripts/gateway.ts`) is the local foreground process
  on the primary screen (inline mode), the action queues `client.scroll.lines`
  (`-3` / `3`) to scroll Rex's terminal scrollback by three lines.
- On the alternate screen (e.g., `/diff` or `/artifact`), and for other
  programs including SSH sessions, the action queues `pane.send_key` to forward
  the original key to the terminal.

Add this section to `~/.codex/config.toml`, then restart Codex:

```toml
[tui.keymap.pager]
scroll_up = ["up", "k", "page-up"]
scroll_down = ["down", "j", "page-down"]
page_up = ["shift-space", "ctrl-b"]
page_down = ["space", "ctrl-f"]
```

This also makes physical `PageUp` / `PageDown` (`Fn+Up` / `Fn+Down` on macOS)
scroll one line. The page bindings above retain the other pager shortcuts
without conflicting with the line bindings.

Codex 0.170.0 only accepts `PageUp` / `PageDown` as configurable scroll keys in
the main conversation view; custom `Ctrl+B` / `Ctrl+F` bindings do not reach it.
The TODO in `keybindings.lua` tracks moving these bindings into Codex once it
supports that configuration.

Run `luajit rex/tests/codex-page-scroll.lua` to check routing and error handling.

## Codex activity focus

`Ctrl+K` then lowercase `a` sends `F4` to focus activity in a local Codex pane.
Use `focus_activity = ["f4"]` under `[tui.keymap.global]` in
`~/.codex/config.toml` and restart Codex to release `Ctrl+L`.

## Copy mode

rexpack loads [CJNE/rex-copy-mode](https://github.com/CJNE/rex-copy-mode) from
`~/.local/share/rex/rexpack/rex-copy-mode`. Its initial lock entry matches the
previous manual installation, `c749d983c6861813fe4ec08f0d6986832b203232`.

`Ctrl+K` then lowercase `y` opens the viewer. When Codex is the foreground
process, Rex sends `Ctrl+Shift+L` to trigger Codex's `select_transcript`.

The plugin's `nvim` option points to `copy-mode-nvim` in this repository. This
wrapper removes the plugin's `-u NONE`, so Neovim loads the usual user config,
then adds a viewer-local `q` mapping after the plugin's startup commands.
`q` closes the viewer without copying, including while selecting text.
`Esc` retains its normal selection and terminal-mode cancellation behavior.
`y` and visual-mode `Enter` retain the plugin's copy behavior.

The viewer still overrides display options needed for scrollback, such as
hiding the status line. The plugin's `-i NONE` and `-n` remain in place to
disable ShaDa and swap files in this disposable viewer.

The plugin's runtime files remain unmodified. Updating those files preserves
the custom keys; keep the `nvim` option pointing to this executable wrapper.
The wrapper uses `/opt/homebrew/bin/nvim`, matching this Mac's installation.

Copy-mode viewers skip Lazy's automatic plugin update checks at startup.
They still load the usual Neovim config and plugins. Regular Neovim sessions
continue to check for updates.

Wrapper changes apply to newly opened viewers. An already open viewer keeps
its existing mappings until it closes.

## Jump to an agent needing attention

`Ctrl+K`, then `k` uses Rex's built-in program status API to jump directly to
another pane across sessions and tabs. Approval or question waits (`blocked`)
come first, followed by completed or failed work (`done` / `error`). Within
each priority, the most recently reported status wins. The current pane,
detached panes, and `idle` / `working` statuses are skipped. With no candidate,
focus stays where it is.

This needs no additional plugin. It depends on programs reporting OSC 7501
status; programs without status reports are not included.

Run `luajit rex/tests/attention-jump.lua` to check selection and error handling.

## Closing panes and sessions

`Ctrl+K`, then `x` delegates to the client's `pane.close` action when other
panes remain in the session, so closed panes can be restored with Undo Close
(`Ctrl+K`, then `Shift+X`, or `Shift+Cmd+T`) within Rex's undo window.
For the last pane in the session, including other tabs and detached panes,
it asks before closing the session and its running process. The macOS dialog
defaults to Close (Enter), supports Cancel (Esc), and cancels after 20 seconds.
If the pane layout changes while the dialog is open, nothing is closed.

Run `luajit rex/tests/close-pane-or-session.lua` to check this behavior.

## Rexflash

`Ctrl+K`, then `f` labels targets; `Ctrl+K`, then `/` searches text.
In both modes, an unmodified hint opens, Ctrl pastes into the source pane,
and Shift copies. Rexflash copies every selection before running its action,
including Open and Paste.

The Lua extension and Rust binary are loaded from `~/dev/rexflash`, the same
checkout used for development. Rexpack uses an explicit local `dir` rather
than a separate managed clone. `plugins.lua` points `bin` directly at its
`target/release/rexflash` and sets `main_action = ":open:"` and
`nvim = "/opt/homebrew/bin/nvim"`. Neither startup nor Open needs a Bash wrapper,
Node, nvm, or a temporary focus file.

The Rust binary captures the source pane while compiling patterns and fetching
its size. It returns the intended focus target after Open, so the editor keeps
focus when the overlay closes. The Lua extension bypasses login-shell startup
and closes even an immediately cancelled overlay.

Rebuild the active checkout with:

```sh
rexpack build rexflash
```

The build hook runs `/opt/homebrew/bin/cargo build --release --locked` locally.
Make source changes in `~/dev/rexflash`, rebuild Rust changes, and reload Rex
after Lua changes. There is no separate runtime checkout to synchronize.

Open resolves paths against the source pane's working directory. Recognized
source/config extensions, `.md` Markdown files, known names such as Makefile,
and code MIME types open in Neovim in a new pane immediately to the left of the
source pane. Local images, including SVG, are selected in Finder with `open -R`.
MIME checks exclude binary files from Neovim, even with a source extension.
HTML (`.html` and `.htm`) uses macOS Open for the default browser.
Ordinary text, directories, PDFs, and URLs use macOS Open. Extensionless
`text/plain` files also use macOS Open unless their name is recognized.

`path:line[:column]`, `path#Lline[Ccolumn]`, and local `file://` links with those
locations preserve the position in Neovim. The editor gets focus after Rexflash
exits. Ctrl/Shift selections and cancellation retain the source pane's focus.
Shell text is passed as arguments, never evaluated as a command.

The path/URI, MIME, and editor configuration tests live in the Rust checkout.
Run its Cargo tests and `luajit "$HOME/dev/rexflash/tests/lua-launch.lua"`,
plus `luajit rex/tests/copy-mode-routing.lua` for these bindings.

Startup measurements on this Mac (2026-11-20), from the hint action request to
the hint appearing in a VT capture:

| Change | Samples | Median | p90 |
| --- | ---: | ---: | ---: |
| Original launcher | 10 | 588 ms | 592 ms |
| Start Rust without Node/nvm | 10 | 174 ms | 184 ms |
| Also overlap capture with size/pattern setup | 30 | 146 ms | 156 ms |

The final version measured 152 ms median / 174 ms p90 with 5,000 lines containing
Japanese text, paths, URLs, and OSC 8 links. Generating initial hints only for the
visible rows and adding a second worker for size lookup each saved less than
4 ms in comparisons; neither produced a stable gain, so both were discarded.
The measurements include CLI startup and polling, but exclude physical key
handling and display rendering. Before/after VT frames matched for hint, flash,
and scrolling. A mutual-barrier check verified concurrent size/capture calls;
an error check verified failed size lookup still reports an error without hanging.

Before the native migration on 2026-11-23, bypassing nvm initialization reduced Open's
Node startup from 377 ms to 68 ms median (12 runs each, alternating before/after,
short PATH). These runs used empty selection input and stopped at validation,
excluding the time to open an editor or application.

The native migration was compared against that optimized wrapper using the same
fixture, alternating 12 runs per version after warmup. Median hint observation
fell from 181 ms to 156 ms, and selection-to-editor-launch-request time from
150 ms to 57 ms. The editor request and clipboard were stubbed; these numbers
exclude application rendering. Real Neovim checks separately verified line/column
restoration and focus after the overlay closes, including the usual LazyVim config.
