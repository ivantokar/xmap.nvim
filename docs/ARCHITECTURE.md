# Architecture

xmap.nvim renders a compact, navigable outline ("minimap") of the current buffer in a
vertical split next to the active editor window.

## Modules

| Module | Responsibility |
| --- | --- |
| `plugin/xmap.lua` | Registers `:Xmap*` commands once. |
| `xmap` (`init.lua`) | Public API, `setup()`, lazy init, diagnostics. |
| `xmap.config` | Defaults, user option merge, filetype support check. |
| `xmap.minimap` | Window/buffer lifecycle, rendering, follow-active-window, state. |
| `xmap.navigation` | Jump minimap -> source, cursor sync, minimap keymaps. |
| `xmap.highlight` | Highlight groups (theme-aware) and extmark helper. |
| `xmap.treesitter` | Optional structural nodes via Neovim's built-in Tree-sitter. |
| `xmap.symbols` | Per-language keyword allowlist resolution. |
| `xmap.symbol_filter` | Session-only symbol visibility filter + `:XmapSymbols` UI. |
| `xmap.lang.*` | One provider per language (see contract in `lang/init.lua`). |

## Render pipeline

```
source lines -> provider.parse_symbol -> keyword allowlist -> session filter
             -> minimap lines + line_mapping -> highlights (+ Tree-sitter scopes)
```

`line_mapping[minimap_row] = source_row` is the only link between the two buffers; navigation
and relative-number prefixes are derived from it.

## Design rules

- Rendering works without Tree-sitter (line heuristics in providers). Tree-sitter only adds
  scope highlighting, and uses Neovim's built-in runtime (`nvim-treesitter` is not required).
- Persistent config (`config.options`) is never mutated by session features; session state
  lives in its own module and falls back to config.
- One minimap, docked beside the active supported window, re-docked on focus change.
- Autocmds are always created inside cleared augroups so `setup()` is idempotent.
- Compatibility target: Neovim 0.9+ (verified on 0.12). Use `vim.bo`/`vim.wo`, extmarks and
  `vim.uv or vim.loop`; avoid APIs deprecated in 0.10/0.11.

## Testing

Headless scripts in `scripts/` (`make test-follow`, `test-placement`, `test-symbols`, `test-jvm`, and
`qa_smoke_languages.lua`) exercise the real plugin inside Neovim.
