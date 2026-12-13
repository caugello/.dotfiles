-- lualine as a HUD strip: square sections, filled mode badge (NOR/INS/VIS...),
-- same palette as colors/matrix.lua and yazi's status bar.
return {
	"nvim-lualine/lualine.nvim",
	dependencies = { "nvim-tree/nvim-web-devicons" },
	config = function()
		local lualine = require("lualine")
		local lazy_status = require("lazy.status")

		local c = {
			bg = "#041208", dark = "#06260D", border = "#003B00", gutter = "#00500F",
			dim = "#008F11", mid = "#00B82E", green = "#00FF41", light = "#66FF8C",
			pale = "#B6FFC8", red = "#FF003C", amber = "#FFB000", black = "#020A04",
		}
		local function mode(fill)
			return {
				a = { fg = c.black, bg = fill, gui = "bold" },
				b = { fg = fill, bg = c.dark },
				c = { fg = c.mid, bg = c.bg },
			}
		end
		local theme = {
			normal = mode(c.green),
			insert = mode(c.light),
			visual = mode(c.pale),
			replace = mode(c.red),
			command = mode(c.mid),
			terminal = mode(c.light),
			inactive = {
				a = { fg = c.dim, bg = c.bg },
				b = { fg = c.dim, bg = c.bg },
				c = { fg = c.border, bg = c.bg },
			},
		}

		local short = {
			NORMAL = "NOR", INSERT = "INS", VISUAL = "VIS", ["V-LINE"] = "V-L", ["V-BLOCK"] = "V-B",
			REPLACE = "REP", COMMAND = "CMD", TERMINAL = "TRM", SELECT = "SEL", ["O-PENDING"] = "OPN",
		}

		lualine.setup({
			options = {
				theme = theme,
				section_separators = { left = "", right = "" },
				component_separators = { left = "│", right = "│" },
				globalstatus = true,
				disabled_filetypes = { statusline = { "matrix-dashboard" } },
			},
			sections = {
				lualine_a = { { "mode", fmt = function(m) return short[m] or m:sub(1, 3) end } },
				lualine_b = {
					{ "branch", icon = "" },
					{ "diff", symbols = { added = "+", modified = "~", removed = "-" },
					  diff_color = { added = { fg = c.green }, modified = { fg = c.light }, removed = { fg = c.red } } },
				},
				lualine_c = {
					{ "filename", path = 1, file_status = true,
					  symbols = { modified = " ●", readonly = " ", unnamed = "[no name]", newfile = " [new]" } },
				},
				lualine_x = {
					{ lazy_status.updates, cond = lazy_status.has_updates, color = { fg = c.amber } },
					{ "diagnostics", symbols = { error = "E", warn = "W", info = "I", hint = "H" },
					  diagnostics_color = { error = { fg = c.red }, warn = { fg = c.amber }, info = { fg = c.green }, hint = { fg = c.dim } } },
					{ "filetype", colored = false, color = { fg = c.mid } },
				},
				lualine_y = {
					{ "encoding", color = { fg = c.dim } },
					{ "fileformat", symbols = { unix = "lf", dos = "crlf", mac = "cr" }, color = { fg = c.dim } },
				},
				lualine_z = { { "progress" }, { "location" } },
			},
			inactive_sections = {
				lualine_c = { { "filename", path = 1 } },
				lualine_x = { "location" },
			},
		})
	end,
}
