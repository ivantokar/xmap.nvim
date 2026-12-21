-- Default options, the merged user options (`M.options`), and the checks that depend on them.
--
-- A filetype is supported only when it is listed in `filetypes`, is not in `exclude_filetypes`,
-- and has a language provider in `xmap.lang`. `M.get()` is safe to call before `setup()` and
-- falls back to a copy of the defaults. `symbol_filter` here is only the startup default; per-
-- session changes live in `xmap.symbol_filter`.

local M = {}

-- Keep bundled provider filetypes in one place.
local DEFAULT_FILETYPES = { "swift", "typescript", "typescriptreact", "lua", "markdown", "c", "cpp", "h", "hpp", "rust", "java", "kotlin", "groovy" }

local function get_default_filetypes()
	return vim.deepcopy(DEFAULT_FILETYPES)
end
M.defaults = {
	width = 40,
	side = "right",
	auto_open = false,
	filetypes = get_default_filetypes(),
	exclude_filetypes = { "help", "terminal", "prompt", "qf", "neo-tree", "NvimTree", "lazy" },
	keymaps = {
		toggle = "<leader>mm",
		focus = "<leader>mf",
		symbols = "<leader>ms",
		jump = "<CR>",
		close = "q",
	},
	treesitter = {
		enable = true,
		highlight_scopes = true,
		languages = get_default_filetypes(),
	},
	symbols = {
		swift = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		typescript = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		typescriptreact = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		lua = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		markdown = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		c = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		cpp = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		rust = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		java = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		kotlin = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
		groovy = {
			keywords = {},
			exclude = {},
			highlight_keywords = {},
		},
	},
	-- Default visibility per semantic symbol group; sessions can override via :XmapSymbols.
	symbol_filter = {
		functions = true,
		methods = true,
		classes = true,
		structs = true,
		enums = true,
		variables = true,
		properties = true,
		interfaces = true,
		aliases = true,
		namespaces = true,
		macros = true,
		returns = true,
		headings = true,
		blocks = true,
		comments = true,
		markers = true,
	},
	highlights = {},
	render = {
		relative_prefix = {
			number_width = 4,
			number_separator = " ",
			separator = " ",
			direction = {
				up = "↑",
				down = "↓",
				current = "·",
			},
		},
		max_line_length = 40,
		throttle_ms = 100,
	},
	navigation = {
		show_relative_line = true,
		auto_center = true,
		follow_cursor = true,
	},
}
M.options = {}
function M.setup(user_config)
	M.options = vim.tbl_deep_extend("force", M.defaults, user_config or {})
	return M.options
end
function M.get()
	if vim.tbl_isempty(M.options) then
		M.options = vim.deepcopy(M.defaults)
	end
	return M.options
end

-- True when `filetype` is opted in, not excluded, and has a provider.
function M.is_filetype_supported(filetype)
	local opts = M.get()
	if vim.tbl_contains(opts.exclude_filetypes or {}, filetype) then
		return false
	end
	if not vim.tbl_contains(opts.filetypes or get_default_filetypes(), filetype) then
		return false
	end

	local lang = require("xmap.lang")
	return lang.supports(filetype)
end

function M.is_treesitter_enabled(filetype)
	local opts = M.get()
	if not opts.treesitter.enable then
		return false
	end
	return vim.tbl_contains(opts.treesitter.languages or get_default_filetypes(), filetype)
end

return M
