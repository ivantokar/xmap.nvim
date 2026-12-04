# Repository workflow

- Create and work on a temporary branch for every change.
- Never commit, push, or tag directly from `main`.
- Merge changes into `main` through a pull request after its required checks have passed.
- Create release tags only from the approved commit on `main`.

# Codebase orientation

- Read `docs/ARCHITECTURE.md` first; every module also starts with a prose header that says what it owns and what must stay true.
- Render pipeline: provider (`lua/xmap/lang/<filetype>.lua`) -> keyword allowlist (`xmap.symbols`) -> session filter (`xmap.symbol_filter`) -> `xmap.minimap` (`line_mapping`: minimap row -> source row).
- To add a language, follow the checklist in `lua/xmap/lang/init.lua`.
- Persistent config is never mutated by session features; keep session state in its own module.
- Target Neovim 0.9+ and avoid APIs deprecated in 0.10/0.11 (`vim.bo`/`vim.wo`, extmarks, `vim.uv or vim.loop`).
- Verify with the headless scripts: `make test-follow test-placement test-symbols`, and `scripts/qa_smoke_languages.lua`.
- Write comments as plain prose that explains why, not labeled templates.
