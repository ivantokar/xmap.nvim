-- Session-scoped symbol visibility filter and the `:XmapSymbols` checklist window.
--
-- Provider keywords (`fn`, `class`, `protocol`, ...) are grouped into a few user-facing groups
-- such as Functions or Classes. Toggling a group only changes what is rendered; nothing is
-- reparsed and the persistent config is never modified. Keywords that belong to no group (for
-- example `return` or markdown headings) are always shown.

local config = require("xmap.config")

local M = {}

-- Ordered semantic groups shown in the UI, with the provider keywords each one covers.
M.groups = {
	{ id = "functions", label = "Functions", keywords = { "function", "func", "fn", "init", "deinit", "subscript", "task" } },
	{ id = "methods", label = "Methods", keywords = { "method" } },
	{ id = "classes", label = "Classes", keywords = { "class", "actor", "extension", "impl", "object", "record" } },
	{ id = "structs", label = "Structs / Unions", keywords = { "struct", "union" } },
	{ id = "enums", label = "Enums", keywords = { "enum" } },
	{ id = "interfaces", label = "Interfaces / Protocols / Traits", keywords = { "interface", "protocol", "trait" } },
	{ id = "aliases", label = "Type aliases", keywords = { "type", "typealias", "typedef", "using" } },
	{ id = "namespaces", label = "Namespaces / Modules", keywords = { "namespace", "module", "mod", "block" } },
	{ id = "variables", label = "Variables / Constants", keywords = { "var", "let", "const", "static", "local" } },
	{ id = "properties", label = "Properties / Fields", keywords = { "property", "field" } },
	{ id = "macros", label = "Macros / Defines", keywords = { "define", "macro" } },
	{ id = "returns", label = "Returns", keywords = { "return" } },
	{ id = "headings", label = "Markdown headings", keywords = { "H1", "H2", "H3", "H4", "H5", "H6" } },
	{ id = "comments", label = "Comments", kinds = { "comment", "commented_symbol" } },
	{ id = "markers", label = "Markers (TODO / FIXME / NOTE ...)", kinds = { "marker" } },
	{ id = "blocks", label = "Markdown code / images / links / HTML", keywords = { "code", "image", "link", "html" } },
}

-- Groups match either provider symbol keywords (`keywords`) or minimap entry kinds (`kinds`),
-- the latter being how comments and TODO-style markers are told apart from symbols.
local keyword_to_group = {}
local kind_to_group = {}
local group_ids = {}
for _, group in ipairs(M.groups) do
	group_ids[group.id] = true
	for _, keyword in ipairs(group.keywords or {}) do
		keyword_to_group[keyword] = group.id
	end
	for _, kind in ipairs(group.kinds or {}) do
		kind_to_group[kind] = group.id
	end
end

-- Session overrides: group id -> boolean. Absent means "use configured default".
M.state = {}

local function configured(id)
	local opts = config.get()
	local value = type(opts.symbol_filter) == "table" and opts.symbol_filter[id]
	if value == nil then
		return true
	end
	return value and true or false
end

local function notify_change()
	local ok, xmap = pcall(require, "xmap")
	if ok then
		xmap.refresh()
	end
end

local function check(id)
	if not group_ids[id] then
		error(string.format("xmap: unknown symbol group '%s'", tostring(id)), 3)
	end
end

function M.is_enabled(id)
	check(id)
	local override = M.state[id]
	if override ~= nil then
		return override
	end
	return configured(id)
end

function M.is_keyword_visible(keyword)
	local id = keyword_to_group[keyword]
	if not id then
		return true
	end
	return M.is_enabled(id)
end

-- True when entries of this kind ("comment", "marker", "commented_symbol", "symbol") may be shown.
function M.is_kind_visible(kind)
	local id = kind_to_group[kind]
	if not id then
		return true
	end
	return M.is_enabled(id)
end

function M.is_filtered()
	for _, group in ipairs(M.groups) do
		if M.is_enabled(group.id) ~= configured(group.id) then
			return true
		end
	end
	return false
end

function M.set(id, value)
	check(id)
	M.state[id] = value and true or false
	notify_change()
end

function M.enable(id)
	M.set(id, true)
end

function M.disable(id)
	M.set(id, false)
end

function M.toggle(id)
	M.set(id, not M.is_enabled(id))
end

function M.enable_all()
	for _, group in ipairs(M.groups) do
		M.state[group.id] = true
	end
	notify_change()
end

function M.disable_all()
	for _, group in ipairs(M.groups) do
		M.state[group.id] = false
	end
	notify_change()
end

function M.reset()
	M.state = {}
	notify_change()
end

-- UI --------------------------------------------------------------------

local ui = { bufnr = nil, winid = nil }
local FIRST_ITEM_LINE = 3

local function render_ui()
	if not (ui.bufnr and vim.api.nvim_buf_is_valid(ui.bufnr)) then
		return
	end
	local lines = { "Symbols", "" }
	for _, group in ipairs(M.groups) do
		table.insert(lines, string.format("[%s] %s", M.is_enabled(group.id) and "x" or " ", group.label))
	end
	table.insert(lines, "")
	table.insert(lines, "<Space>/<CR> toggle   a all   n none")
	table.insert(lines, "r reset   q / <Esc> close")
	vim.bo[ui.bufnr].modifiable = true
	vim.api.nvim_buf_set_lines(ui.bufnr, 0, -1, false, lines)
	vim.bo[ui.bufnr].modifiable = false
end

local function close_ui()
	if ui.winid and vim.api.nvim_win_is_valid(ui.winid) then
		pcall(vim.api.nvim_win_close, ui.winid, true)
	end
	ui.winid = nil
	ui.bufnr = nil
end

function M.open_ui()
	if ui.winid and vim.api.nvim_win_is_valid(ui.winid) then
		vim.api.nvim_set_current_win(ui.winid)
		return
	end

	local bufnr = vim.api.nvim_create_buf(false, true)
	vim.bo[bufnr].buftype = "nofile"
	vim.bo[bufnr].bufhidden = "wipe"
	vim.bo[bufnr].swapfile = false
	vim.bo[bufnr].filetype = "xmap-symbols"
	ui.bufnr = bufnr
	render_ui()

	local width = 58
	local height = math.min(#M.groups + 5, math.max(5, vim.o.lines - 4))
	ui.winid = vim.api.nvim_open_win(bufnr, true, {
		relative = "editor",
		width = width,
		height = height,
		row = math.max(0, math.floor((vim.o.lines - height) / 2)),
		col = math.max(0, math.floor((vim.o.columns - width) / 2)),
		style = "minimal",
		border = "rounded",
		title = " xmap ",
		title_pos = "center",
	})
	vim.wo[ui.winid].cursorline = true
	vim.api.nvim_win_set_cursor(ui.winid, { FIRST_ITEM_LINE, 0 })

	local function map(keys, fn)
		for _, key in ipairs(type(keys) == "table" and keys or { keys }) do
			vim.keymap.set("n", key, fn, { buffer = bufnr, silent = true, nowait = true })
		end
	end
	local function redraw_keep_cursor(action)
		local cursor = vim.api.nvim_win_get_cursor(ui.winid)
		action()
		render_ui()
		pcall(vim.api.nvim_win_set_cursor, ui.winid, cursor)
	end

	map({ "<Space>", "<CR>" }, function()
		local index = vim.api.nvim_win_get_cursor(ui.winid)[1] - FIRST_ITEM_LINE + 1
		local group = M.groups[index]
		if group then
			redraw_keep_cursor(function()
				M.toggle(group.id)
			end)
		end
	end)
	map("a", function()
		redraw_keep_cursor(M.enable_all)
	end)
	map("n", function()
		redraw_keep_cursor(M.disable_all)
	end)
	map("r", function()
		redraw_keep_cursor(M.reset)
	end)
	map({ "q", "<Esc>" }, close_ui)

	vim.api.nvim_create_autocmd("BufWipeout", {
		buffer = bufnr,
		once = true,
		callback = function()
			ui.winid = nil
			ui.bufnr = nil
		end,
	})
end

return M
