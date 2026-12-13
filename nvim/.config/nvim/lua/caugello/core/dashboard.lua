-- Matrix start screen: shown when nvim starts without files. No plugin.
-- Mirrored ク in block art over faint katakana rain (animated only while the
-- screen is visible), quick actions on single keys, startup stats.
local M = {}

local LOGO = { -- mirrored ク (same glyph as the bar's launcher)
	"       ██     ",
	"██████████    ",
	" ██      ██   ",
	"  ██      ██  ",
	"   ██         ",
	"     ██       ",
	"       ███    ",
}

local ITEMS = {
	{ "f", "find file",    function() require("telescope.builtin").find_files() end },
	{ "r", "recent files", function() require("telescope.builtin").oldfiles() end },
	{ "g", "grep text",    function() require("telescope.builtin").live_grep() end },
	{ "e", "file tree",    function() vim.cmd("NvimTreeOpen") end },
	{ "n", "new buffer",   function() vim.cmd("enew") end },
	{ "c", "config",       function() require("telescope.builtin").find_files({ cwd = vim.fn.stdpath("config") }) end },
	{ "l", "plugins",      function() vim.cmd("Lazy") end },
	{ "q", "quit",         function() vim.cmd("qa") end },
}

-- half-width katakana: one terminal cell each (kitty maps them to Noto CJK)
local GLYPHS = {}
for cp = 0xFF66, 0xFF9D do GLYPHS[#GLYPHS + 1] = vim.fn.nr2char(cp) end
for _, d in ipairs({ "0", "1", "2", "3", "4", "5", "7", "8", "9", ":", "=", "+" }) do GLYPHS[#GLYPHS + 1] = d end

local ns = vim.api.nvim_create_namespace("matrix-dashboard")
local state = {}

local function footer()
	local ok, lazy = pcall(require, "lazy")
	local v = vim.version()
	local parts = { string.format("nvim %d.%d.%d", v.major, v.minor, v.patch) }
	if ok then
		local s = lazy.stats()
		parts[#parts + 1] = string.format("%d/%d plugins", s.loaded, s.count)
		parts[#parts + 1] = string.format("%.0f ms", s.startuptime)
	end
	parts[#parts + 1] = tostring(os.date("%a %d %b %H:%M"))
	return table.concat(parts, "  ·  ")
end

-- the foreground: list of { row, col, text, hl } placed on the cell grid
local function layout(w, h)
	local items = {}
	local block_h = #LOGO + 2 + #ITEMS + 2 + 1
	local top = math.max(1, math.floor((h - block_h) / 2))
	local lw = vim.fn.strdisplaywidth(LOGO[1])
	for i, line in ipairs(LOGO) do
		items[#items + 1] = { top + i - 1, math.floor((w - lw) / 2), line, "MatrixLogo" }
	end
	local caption = "N E O V I M"
	items[#items + 1] = { top + #LOGO + 1, math.floor((w - #caption) / 2), caption, "MatrixFooter" }
	local menu_w = 22
	local mx = math.floor((w - menu_w) / 2)
	for i, it in ipairs(ITEMS) do
		local r = top + #LOGO + 2 + i
		items[#items + 1] = { r, mx, " " .. it[1] .. " ", "MatrixKey" }
		items[#items + 1] = { r, mx + 4, it[2], "MatrixItem" }
	end
	local f = footer()
	items[#items + 1] = { top + #LOGO + 3 + #ITEMS + 1, math.floor((w - vim.fn.strdisplaywidth(f)) / 2), f, "MatrixFooter" }
	return items, top + #LOGO + 3, mx + 2 -- cursor: the first key badge (row, cell)
end

local function new_drop(h)
	return { y = -math.random(0, h), len = math.random(4, 14), speed = math.random(1, 3), tick = 0 }
end

local function render()
	local buf, win = state.buf, state.win
	if not (buf and vim.api.nvim_buf_is_valid(buf) and win and vim.api.nvim_win_is_valid(win)) then return M.stop() end
	local w, h = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
	if state.w ~= w or state.h ~= h then
		state.w, state.h, state.drops = w, h, {}
		for x = 1, w do state.drops[x] = (x % 2 == 0 and math.random() < 0.55) and new_drop(h) or false end
	end

	-- cells: rain first, then foreground on top
	local cells, hls = {}, {}
	for r = 1, h do
		cells[r], hls[r] = {}, {}
		for x = 1, w do cells[r][x] = " " end
	end
	for x, d in ipairs(state.drops) do
		if d then
			for k = 0, d.len - 1 do
				local r = d.y - k
				if r >= 1 and r <= h then
					cells[r][x] = GLYPHS[math.random(#GLYPHS)]
					hls[r][x] = k == 0 and "MatrixRainHead" or "MatrixRain"
				end
			end
			d.tick = d.tick + 1
			if d.tick >= d.speed then d.tick, d.y = 0, d.y + 1 end
			if d.y - d.len > h then state.drops[x] = new_drop(h) end
		end
	end
	local fg, cursor_row, cursor_cell = layout(w, h)
	for _, it in ipairs(fg) do
		local r, col, text, group = it[1], it[2], it[3], it[4]
		if r >= 1 and r <= h then
			local i = 0
			for _, ch in ipairs(vim.fn.split(text, "\\zs")) do
				local x = col + 1 + i
				if x >= 1 and x <= w then
					-- keep the rain visible through the logo's holes
					if not (ch == " " and group == "MatrixLogo") then cells[r][x], hls[r][x] = ch, group end
				end
				i = i + vim.fn.strdisplaywidth(ch)
			end
		end
	end

	local lines, marks, cursor_byte = {}, {}, 0
	for r = 1, h do
		local bytes, parts = 0, {}
		for x = 1, w do
			local ch = cells[r][x]
			if r == cursor_row and x == cursor_cell then cursor_byte = bytes end
			if hls[r][x] then marks[#marks + 1] = { r - 1, bytes, bytes + #ch, hls[r][x] } end
			parts[x] = ch
			bytes = bytes + #ch
		end
		lines[r] = table.concat(parts)
	end
	vim.bo[buf].modifiable = true
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	for _, m in ipairs(marks) do
		vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
	end
	-- keep the cursor parked on the first key badge (rain shifts byte offsets)
	if vim.api.nvim_get_current_win() == win then
		pcall(vim.api.nvim_win_set_cursor, win, { cursor_row, cursor_byte })
	end
end

function M.stop()
	if state.timer then
		state.timer:stop()
		state.timer:close()
		state.timer = nil
	end
end

function M.open()
	local buf = vim.api.nvim_get_current_buf()
	state = { buf = buf, win = vim.api.nvim_get_current_win() }
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].swapfile = false
	vim.bo[buf].filetype = "matrix-dashboard"
	local wo = vim.wo[state.win]
	wo.number, wo.relativenumber, wo.cursorline, wo.list = false, false, false, false
	wo.signcolumn, wo.colorcolumn, wo.statuscolumn, wo.foldcolumn = "no", "", "", "0"
	wo.wrap = false

	for _, it in ipairs(ITEMS) do
		vim.keymap.set("n", it[1], function() M.stop(); it[3]() end, { buffer = buf, nowait = true, silent = true })
	end
	vim.api.nvim_create_autocmd({ "BufLeave", "BufWipeout" }, { buffer = buf, once = true, callback = M.stop })
	vim.api.nvim_create_autocmd("VimResized", { buffer = buf, callback = function() render() end })

	render()
	state.timer = vim.uv.new_timer()
	state.timer:start(80, 80, vim.schedule_wrap(render))
end

function M.setup()
	vim.api.nvim_create_autocmd("VimEnter", {
		once = true,
		callback = function()
			-- only for a bare `nvim` (no files, no stdin, empty buffer)
			if vim.fn.argc() > 0 or vim.g.started_with_stdin then return end
			local buf = vim.api.nvim_get_current_buf()
			if vim.api.nvim_buf_get_name(buf) ~= "" or vim.api.nvim_buf_line_count(buf) > 1
				or vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] ~= "" then return end
			M.open()
		end,
	})
	vim.api.nvim_create_autocmd("StdinReadPre", { callback = function() vim.g.started_with_stdin = true end })
end

return M
