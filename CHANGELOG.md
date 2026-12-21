# Changelog

## 0.10.1 - 2026-12-21

- Replace the logo with the new design and link a full demo video, attached to the release.
- Rewrite every sample file as the same small chess engine, with plain comments instead of `AI HINTS` and with TODO, FIXME and MARK markers.

- Recognize `MARK:` comments as markers in Java, Kotlin and Groovy, matching Swift and TypeScript.

## 0.10.0 - 2026-12-21

- Add Java support (`class`, `interface`, `enum`, `record`, `@interface`, methods and constructors).
- Add Kotlin support (`class`, `interface`, `enum class`, `object`, `typealias`, functions and methods).
- Add Groovy support (classes, traits, methods and script functions).
- Show Gradle tasks and top-level blocks in `build.gradle` (Groovy) and `build.gradle.kts` (Kotlin DSL).
- Group `object`/`record` under Classes and `task`/`block` under Functions/Namespaces in `:XmapSymbols`.

## 0.9.3 - 2026-12-16

- Run all headless tests in CI and make failing test scripts fail the build. The plugin's behavior is unchanged.

## 0.9.2 - 2026-12-16

- Speed up minimap updates on large files by refreshing visible rows during cursor movement and waiting for a pause in typing before rebuilding the outline.

## 0.9.1 - 2026-12-05

- Add release, license, Neovim, Lua, Tree-sitter and repository badges to the README.

## 0.9.0 - 2026-12-05

- Place the minimap beside the active split and re-dock it when focus moves to another split.
- Add the session-scoped symbol filter: `:XmapSymbols` window, `require("xmap").symbols` API, `symbol_filter` startup defaults, and the `keymaps.symbols` hotkey (default `<leader>ms`).
- Cover every provider keyword plus comments and TODO-style markers with toggle groups.
- Add Rust support (`fn`, methods in `impl`/`trait`, `struct`, `enum`, `union`, `trait`, `impl`, `mod`, `type`, `const`, `static`, `macro_rules!`).
- Fix Lua Tree-sitter query on current grammars (no `local_function` node) so structural nodes load again.
- Use Neovim's built-in Tree-sitter; `nvim-treesitter` is no longer required and the startup warning is gone.
- Replace APIs deprecated in Neovim 0.10/0.11 (`nvim_buf_get/set_option`, `nvim_win_set_option`, `nvim_buf_add_highlight`, `vim.loop`).
- Make `setup()` idempotent: autocmds now live in cleared augroups.
- Rewrite code comments as plain prose (no PURPOSE/CONSTRAINTS labels), document the language provider contract, and add `docs/ARCHITECTURE.md`.

## 0.8.3 - 2026-07-30

- Optimize the Xmap logo asset, reducing repository and installation size while preserving its displayed dimensions.

## 0.8.2 - 2026-04-21

- Migrate comments across the repository codebase to AI-oriented contract style.
- Normalize module, function, inline, and test comments to deterministic `AI HINTS`/contract sections.
- Keep runtime behavior unchanged; comment-only refactor for agent-readability.

## 0.8.1 - 2026-04-21

- Refactor C/C++ provider comments to Familiar AI contract format (`PURPOSE`, `INPUT`, `OUTPUT`, `CONSTRAINTS`, `AI HINTS`) without behavior changes.
- Convert C/C++ alias file comments (`cc`, `cxx`, `h`, `hpp`) to AI contract style for deterministic mapping intent.
- Update core module contract headers in `lua/xmap/config.lua` and `lua/xmap/init.lua`.
- Bump plugin version string to `0.8.1`.

## 0.8.0 - 2026-04-21

- Add bundled C and C++ providers (`c`, `cpp`) with symbol extraction for functions, types (`struct`/`class`/`enum`/`union`), aliases (`typedef`/`using`), macros (`#define`), and return statements.
- Add C/C++ comment support for single-line and block comment entries, including marker rendering for `TODO`, `FIXME`, `NOTE`, `WARNING`, `BUG`, and `HACK`.
- Add header aliases with default provider mapping: `h` -> C provider, `hpp` -> C++ provider (plus C++ aliases `cc` and `cxx`).
- Extend default config and docs to include C-family filetypes in `filetypes`, `treesitter.languages`, and language symbol configuration.

### Utility updates

- Add language smoke coverage for `c`, `cpp`, `h`, and `hpp` in `scripts/qa_smoke_languages.lua`.
- Add manual test targets `make test-c` and `make test-cpp`.
- Add C/C++ fixture files (`test.c`, `test.cpp`) and update testing/docs guidance for local validation.
- Add detailed in-file maintenance comments to the new C/C++ providers to document query fallbacks, parsing heuristics, and alias behavior.

## 0.7.0 - 2026-02-11

- Add bundled Lua provider (`lua`) with minimap entries for function declarations (global, local, module methods), variable declarations, and return statements.
- Support Lua comment detection and rendering (including TODO/FIXME/NOTE/WARNING/BUG/HACK markers).

## 0.6.0 - 2026-01-27

- Add bundled Markdown provider (`markdown`) with minimap entries for headings (ATX + Setext), fenced code blocks, images, links, and HTML tags.
- Add Markdown heading highlight groups (`XmapMarkdownH1`-`XmapMarkdownH6`, `XmapMarkdownHeadingText`) and apply heading highlighting in the minimap.
- Extend language providers: `parse_symbol(line_text, line_nr?, all_lines?)` and optional `icon` on returned symbol entries.

## 0.5.1 - 2025-12-19

- Hide variable/property keywords from default symbol lists (unless they are functions).
- Render commented-out declarations as symbol entries (comment icon + symbol icon).
- Use warning highlights for MARK/TODO/FIXME/NOTE/WARNING/BUG marker lines.

## 0.5.0 - 2025-12-18

- Add TSX (typescriptreact) React hook entries (`hook useX`) to the minimap (incl. destructuring/assignments).
- Improve TSX Tree-sitter structural highlighting (captures const arrow-function declarations).
- Pin minimap split to the tabpage edge for `side="left"` / `side="right"`.
- Make focus keymap (`<leader>mf`) open the minimap if needed.
- Add `return` entries for Swift/TypeScript/TSX.
- Fix `reload.lua` to not override supported `filetypes` during hot-reload.

## 0.4.0 - 2025-12-17

- Add bundled TypeScript (`typescript`) and TSX (`typescriptreact`) language providers.
- Detect JSX comment lines in TSX (`{/* ... */}`) for minimap comment entries.
- Collapse multi-line `/* ... */` comments to a single minimap entry (first meaningful line only).
- Resolve Tree-sitter language names for filetypes like `typescriptreact` (→ `tsx`) to improve query parsing.

## 0.3.0 - 2025-12-16

- Swift-only bundled support with provider-based language architecture (easy to add new languages via `lua/xmap/lang/<filetype>.lua`).
- Per-language keyword filtering for the minimap list (`symbols.<filetype>.*keywords*`, `exclude`, `highlight_keywords`).
- Relative prefix improvements: number-first format, configurable direction indicators, configurable spacing (`number_separator`, `separator`).
- Comment entries now render without `//` / `///` prefixes (shows only the comment text).
- Brighter relative distance numbers by default (`XmapRelativeNumber` → `CursorLineNr`) and configurable highlight overrides that persist across `:colorscheme`.
- More robust Tree-sitter query handling with Swift fallbacks and query caching to reduce first-run warnings.
- Fix prefix padding for multi-byte direction icons (removes extra space for the current-line dot).

## 0.2.1 - 2025-12-15

- Fix minimap following active buffer when switching windows/buffers.
- Close minimap when the last supported buffer is closed.
- Make minimap jump action follow the current target buffer.

## 0.2.0 - 2025-12-13

- Fix minimap cursorline rendering and theme compatibility.
- Add comment and marker entries to the minimap list.
- Improve structural icons and keyword highlighting.
- Add `navigation.follow_cursor` to center the main editor while navigating the minimap.
- Remove virtual-text indicators and reduce background artifacts.
