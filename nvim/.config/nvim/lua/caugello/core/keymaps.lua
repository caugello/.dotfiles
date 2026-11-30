local map = require("caugello.core.utils").map

vim.g.mapleader = " "

-- disable dead keys
map("n", "<Up>", "<Nop>", { noremap = true, silent = true })
map("n", "<Down>", "<Nop>", { noremap = true, silent = true })
map("n", "<Left>", "<Nop>", { noremap = true, silent = true })
map("n", "<Right>", "<Nop>", { noremap = true, silent = true })
map("i", "<Up>", "<Nop>", { noremap = true, silent = true })
map("i", "<Down>", "<Nop>", { noremap = true, silent = true })
map("i", "<Left>", "<Nop>", { noremap = true, silent = true })
map("i", "<Right>", "<Nop>", { noremap = true, silent = true })
map("n", "Q", "<Nop>", { noremap = true, silent = true })
map("n", "<C-z>", "<Nop>", { noremap = true, silent = true })
map("i", "<F1>", "<Esc>", { noremap = true, silent = true })
map("n", "<F1>", "<Esc>", { noremap = true, silent = true })
map("v", "<F1>", "<Esc>", { noremap = true, silent = true })

-- keep visual selection when indenting
map("v", "<", "<gv", { noremap = true, silent = true })
map("v", ">", ">gv", { noremap = true, silent = true })

-- Move lines
map("v", "K", ":m'>+<CR>gv=gv", { noremap = true })
map("n", "J", ":m-2<CR>==", { noremap = true })
map("n", "K", ":m+<CR>==", { noremap = true })
map("v", "J", ":m-2<CR>gv=gv", { noremap = true })

-- deal with clipboard
map("n", "<Leader>y", '"+y')
map("v", "<Leader>y", '"+y')
map("n", "<Leader>p", '"+p')
map("v", "<Leader>p", '"+p')
map("n", "<Leader>P", '"+P')

-- Delete without yanking
map("n", "dd", [["_dd]], { noremap = true, silent = true })
map("n", "D", [["_D]], { noremap = true, silent = true })

-- Visual mode: delete selection without yanking
map("x", "d", [["_d]], { noremap = true, silent = true })
map("x", "D", [["_D]], { noremap = true, silent = true })

-- remaps
map("v", "<Leader>cc", "<Leader>gc", { noremap = false, silent = true })

vim.keymap.set("n", "<leader>bsh", function()
	local lines = [[
/*
 * Copyright 2025 The Backstage Authors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
  ]]
	local text = vim.split(lines, "\n")
	vim.api.nvim_put(text, "l", true, true)
end, { noremap = true, silent = true })

vim.keymap.set("n", "<leader>lc", function()
	local lines = [[
/*
 *
 */
  ]]
	local text = vim.split(lines, "\n")
	vim.api.nvim_put(text, "l", true, true)
	-- vim.api.nvim_win_set_cursor(0, { vim.fn.line("."), 0 })
	vim.cmd("normal! j")
	vim.cmd("startinsert")
end, { noremap = true, silent = true })
