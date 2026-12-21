.PHONY: test test-swift test-lua test-ts test-tsx test-c test-cpp test-rust test-java test-kotlin test-gradle test-follow test-placement test-symbols test-jvm test-updates test-smoke dev clean install-local

# Manual smoke tests and local dev helpers. Targets named test-* open sample files with the
# local checkout; test-follow/placement/symbols/updates/smoke run headless checks from scripts/.
test:
	nvim -u test_config.lua test.swift

test-swift:
	nvim -u test_config.lua test.swift

test-lua:
	nvim -u test_config.lua test.lua

test-ts:
	nvim -u test_config.lua test.ts

test-tsx:
	nvim -u test_config.lua test.tsx

test-c:
	nvim -u test_config.lua test.c

test-cpp:
	nvim -u test_config.lua test.cpp

test-rust:
	nvim -u test_config.lua test.rs

test-java:
	nvim -u test_config.lua test.java

test-kotlin:
	nvim -u test_config.lua test.kt

test-gradle:
	nvim -u test_config.lua build.gradle.kts

test-follow:
	nvim --headless -n -i NONE -u test_config.lua -l scripts/qa_follow_active_buffer.lua

test-placement:
	nvim --headless -n -i NONE -u test_config.lua -l scripts/qa_placement.lua

test-symbols:
	nvim --headless -n -i NONE -u test_config.lua -l scripts/qa_symbol_filter.lua

test-jvm:
	nvim --headless -n -i NONE -u test_config.lua -l scripts/qa_jvm_symbols.lua

test-updates:
	nvim --headless -n -i NONE -u test_config.lua -l scripts/qa_minimap_updates.lua

test-smoke:
	nvim --headless -n -i NONE -u test_config.lua -l scripts/qa_smoke_languages.lua

dev:
	nvim -c "set rtp+=." test.swift

clean:
	rm -f profile.log

install-local:
	@echo "Add this to your lazy.nvim config:"
	@echo ""
	@echo "{"
	@echo "  dir = \"$(PWD)\","
	@echo "  dependencies = { \"nvim-treesitter/nvim-treesitter\" },"
	@echo "  config = function()"
	@echo "    require(\"xmap\").setup()"
	@echo "  end,"
	@echo "}"

help:
	@echo "xmap.nvim development commands:"
	@echo ""
	@echo "  make test        - Test with minimal config (test.swift)"
	@echo "  make test-swift  - Test with Swift file"
	@echo "  make test-lua    - Test with Lua file"
	@echo "  make test-ts     - Test with TypeScript file"
	@echo "  make test-tsx    - Test with TSX file"
	@echo "  make test-c      - Test with C file"
	@echo "  make test-cpp    - Test with C++ file"
	@echo "  make test-java   - Test with Java file"
	@echo "  make test-kotlin - Test with Kotlin file"
	@echo "  make test-gradle - Test with a Gradle Kotlin DSL script"
	@echo "  make dev         - Open for development with your config"
	@echo "  make clean       - Clean generated files"
	@echo "  make install-local - Show lazy.nvim local config"
	@echo ""
	@echo "Quick reload in Neovim: :luafile reload.lua"
