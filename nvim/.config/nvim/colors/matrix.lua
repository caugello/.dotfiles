-- ═══════════════════════════════════════════════════════════════════════════
--  matrix — Neovim colorscheme, same palette as matrix-bar/Theme.qml.
--  Interface: phosphor greens on near-black (frames, menus, statusline...).
--  Code: one distinct hue per role — keywords, functions, strings, numbers,
--  types, built-ins each read differently at a glance (Catppuccin-level
--  separation, own colours; all >= 5:1 contrast on the background).
--    vim.g.matrix_syntax = "mono"   before :colorscheme → all-green code
--  No plugin: :colorscheme matrix. Covers UI, syntax, treesitter, LSP,
--  diagnostics and this config's plugins (telescope, nvim-tree, cmp, gitsigns,
--  trouble, ibl, lazy, mason; lualine via its own theme).
-- ═══════════════════════════════════════════════════════════════════════════

vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then vim.cmd("syntax reset") end
vim.o.background = "dark"
vim.g.colors_name = "matrix"

local c = {
	bg      = "#020A04", -- editor
	panel   = "#041208", -- floats, sidebars, statusline
	dark    = "#06260D", -- cursorline, hover
	press   = "#124F24", -- visual / selection (clearly brighter than cursorline)
	border  = "#003B00", -- frames, separators, inactive text
	gutter  = "#2E7A38", -- line numbers (3.8:1)
	dim     = "#008F11", -- comments, punctuation
	mid     = "#00B82E", -- body text
	green   = "#00FF41", -- keywords, accents
	light   = "#66FF8C", -- strings, constants
	pale    = "#B6FFC8", -- types, emphasis
	red     = "#FF003C",
	amber   = "#FFB000",
	none    = "NONE",
}

-- syntax roles
local accent = {
	variable = "#A6DBB0", -- plain identifiers: neutral pale green (most of the text)
	keyword  = "#00FF41", -- if / local / return: the phosphor signature, bold
	func     = "#6CB8FF", -- functions & methods: blue
	string   = "#D2F56B", -- strings: lime
	number   = "#FFA552", -- numbers, booleans, constants: peach
	type     = "#3EE6D2", -- types, classes, modules: cyan
	builtin  = "#C79BFF", -- self / vim / escapes / special: violet
	property = "#7FE3A0", -- fields, properties, attributes: mint
	param    = "#E8C9A0", -- parameters: sand, italic
	comment  = "#5E8C66", -- grey-green, italic
	punct    = "#4E9A5C", -- brackets, operators, delimiters
}
local mono = {
	variable = c.mid, keyword = c.green, func = "#3DF5C0", string = c.light, number = "#D0FF57",
	type = c.pale, builtin = c.light, property = c.mid, param = c.mid, comment = "#3A9A45", punct = c.dim,
}
local s = vim.g.matrix_syntax == "mono" and mono or accent

local hl = function(group, spec) vim.api.nvim_set_hl(0, group, spec) end
local link = function(group, target) vim.api.nvim_set_hl(0, group, { link = target }) end

-- ── editor UI ─────────────────────────────────────────────────────────────
hl("Normal",        { fg = s.variable, bg = c.bg })
hl("NormalNC",      { fg = s.variable, bg = c.bg })
hl("NormalFloat",   { fg = c.mid, bg = c.panel })
hl("FloatBorder",   { fg = c.green, bg = c.panel })
hl("FloatTitle",    { fg = c.bg, bg = c.green, bold = true })
hl("FloatFooter",   { fg = c.dim, bg = c.panel })
hl("WinSeparator",  { fg = c.border, bg = c.none })
link("VertSplit", "WinSeparator")
hl("Cursor",        { fg = c.bg, bg = c.green })
link("lCursor", "Cursor"); link("TermCursor", "Cursor")
hl("CursorLine",    { bg = c.dark })
hl("CursorColumn",  { bg = c.dark })
hl("ColorColumn",   { bg = c.panel })
hl("LineNr",        { fg = c.gutter })
hl("LineNrAbove",   { fg = c.gutter })
hl("LineNrBelow",   { fg = c.gutter })
hl("CursorLineNr",  { fg = c.green, bold = true })
hl("SignColumn",    { fg = c.dim, bg = c.none })
hl("FoldColumn",    { fg = c.border })
hl("Folded",        { fg = c.dim, bg = c.panel, italic = true })
hl("Visual",        { bg = c.press })
hl("VisualNOS",     { bg = c.press })
hl("Search",        { fg = c.bg, bg = c.light })
hl("IncSearch",     { fg = c.bg, bg = c.green, bold = true })
hl("CurSearch",     { fg = c.bg, bg = c.green, bold = true })
hl("Substitute",    { fg = c.bg, bg = c.amber })
hl("MatchParen",    { fg = c.green, bg = c.press, bold = true })
hl("NonText",       { fg = c.border })
hl("Whitespace",    { fg = c.border })
hl("SpecialKey",    { fg = c.border })
hl("EndOfBuffer",   { fg = c.bg })
hl("Conceal",       { fg = c.dim })
hl("Directory",     { fg = c.green, bold = true })
hl("Title",         { fg = c.green, bold = true })
hl("Question",      { fg = c.green })
hl("MoreMsg",       { fg = c.green })
hl("ModeMsg",       { fg = c.green, bold = true })
hl("MsgArea",       { fg = c.mid })
hl("ErrorMsg",      { fg = c.red, bold = true })
hl("WarningMsg",    { fg = c.amber })
hl("QuickFixLine",  { bg = c.press, bold = true })
hl("WildMenu",      { fg = c.bg, bg = c.green })
hl("StatusLine",    { fg = c.mid, bg = c.panel })
hl("StatusLineNC",  { fg = c.border, bg = c.panel })
hl("WinBar",        { fg = c.green, bg = c.none, bold = true })
hl("WinBarNC",      { fg = c.dim, bg = c.none })
hl("TabLine",       { fg = c.dim, bg = c.panel })
hl("TabLineFill",   { bg = c.bg })
hl("TabLineSel",    { fg = c.bg, bg = c.green, bold = true })

hl("Pmenu",         { fg = c.mid, bg = c.panel })
hl("PmenuSel",      { fg = c.bg, bg = c.green, bold = true })
hl("PmenuKind",     { fg = c.green, bg = c.panel })
hl("PmenuKindSel",  { fg = c.bg, bg = c.green })
hl("PmenuExtra",    { fg = c.dim, bg = c.panel })
hl("PmenuExtraSel", { fg = c.bg, bg = c.green })
hl("PmenuSbar",     { bg = c.panel })
hl("PmenuThumb",    { bg = c.dim })
hl("PmenuMatch",    { fg = c.green, bold = true })
hl("PmenuMatchSel", { fg = c.bg, bold = true })

hl("SpellBad",      { sp = c.red, undercurl = true })
hl("SpellCap",      { sp = c.amber, undercurl = true })
hl("SpellLocal",    { sp = c.light, undercurl = true })
hl("SpellRare",     { sp = c.light, undercurl = true })

hl("DiffAdd",       { bg = "#03300C" })
hl("DiffChange",    { bg = "#0A2A10" })
hl("DiffDelete",    { fg = c.red, bg = "#2A0610" })
hl("DiffText",      { bg = "#0F4A1C", bold = true })
hl("Added",         { fg = c.green })
hl("Changed",       { fg = c.light })
hl("Removed",       { fg = c.red })

-- ── syntax (roles: see `accent` above) ─────────────────────────────────────
hl("Comment",       { fg = s.comment, italic = true })
hl("Constant",      { fg = s.number })
hl("String",        { fg = s.string })
hl("Character",     { fg = s.string })
hl("Number",        { fg = s.number })
hl("Boolean",       { fg = s.number, bold = true })
hl("Float",         { fg = s.number })
hl("Identifier",    { fg = s.variable })
hl("Function",      { fg = s.func })
hl("Statement",     { fg = s.keyword, bold = true })
hl("Keyword",       { fg = s.keyword, bold = true })
link("Conditional", "Keyword"); link("Repeat", "Keyword"); link("Label", "Keyword"); link("Exception", "Keyword")
hl("Operator",      { fg = s.punct })
hl("PreProc",       { fg = s.builtin })
link("Include", "Keyword"); link("Define", "PreProc"); link("Macro", "PreProc"); link("PreCondit", "PreProc")
hl("Type",          { fg = s.type })
link("StorageClass", "Keyword"); link("Structure", "Type"); link("Typedef", "Type")
hl("Special",       { fg = s.builtin })
hl("SpecialChar",   { fg = s.builtin })
hl("Tag",           { fg = s.func })
hl("Delimiter",     { fg = s.punct })
hl("SpecialComment",{ fg = s.comment, italic = true, bold = true })
hl("Debug",         { fg = c.amber })
hl("Underlined",    { fg = s.func, underline = true })
hl("Error",         { fg = c.red })
hl("Todo",          { fg = c.bg, bg = c.green, bold = true })

-- ── treesitter ────────────────────────────────────────────────────────────
local ts = {
	["@comment"] = "Comment", ["@comment.documentation"] = "SpecialComment",
	["@comment.todo"] = "Todo", ["@comment.error"] = "ErrorMsg", ["@comment.warning"] = "WarningMsg",
	["@string"] = "String", ["@string.escape"] = "SpecialChar", ["@string.regexp"] = "SpecialChar",
	["@string.special"] = "SpecialChar", ["@string.special.url"] = "Underlined",
	["@character"] = "Character", ["@number"] = "Number", ["@number.float"] = "Float", ["@boolean"] = "Boolean",
	["@constant"] = "Constant", ["@constant.builtin"] = "Boolean", ["@constant.macro"] = "Macro",
	["@function"] = "Function", ["@function.call"] = "Function", ["@function.method"] = "Function",
	["@function.method.call"] = "Function", ["@constructor"] = "Type",
	["@keyword"] = "Keyword", ["@keyword.function"] = "Keyword", ["@keyword.return"] = "Keyword",
	["@keyword.operator"] = "Keyword", ["@keyword.import"] = "Keyword", ["@keyword.conditional"] = "Keyword",
	["@keyword.repeat"] = "Keyword", ["@keyword.exception"] = "Keyword",
	["@operator"] = "Operator", ["@punctuation.delimiter"] = "Delimiter", ["@punctuation.bracket"] = "Delimiter",
	["@punctuation.special"] = "SpecialChar",
	["@type"] = "Type", ["@type.builtin"] = "Type", ["@type.definition"] = "Type", ["@attribute"] = "PreProc",
	["@module"] = "Type", ["@label"] = "Label",
	["@variable"] = "Identifier",
	["@tag"] = "Tag", ["@tag.delimiter"] = "Delimiter",
	["@markup.raw"] = "String", ["@markup.link.url"] = "Underlined", ["@markup.list"] = "Delimiter",
	["@diff.plus"] = "Added", ["@diff.minus"] = "Removed", ["@diff.delta"] = "Changed",
}
for group, target in pairs(ts) do link(group, target) end
hl("@function.builtin",   { fg = s.func, italic = true })
hl("@variable.builtin",   { fg = s.builtin, italic = true })
hl("@variable.parameter", { fg = s.param, italic = true })
hl("@variable.member",    { fg = s.property })
hl("@property",           { fg = s.property })
hl("@tag.attribute",      { fg = s.property, italic = true })
hl("@markup.heading",     { fg = c.green, bold = true })
hl("@markup.strong",      { fg = c.pale, bold = true })
hl("@markup.italic",      { fg = c.pale, italic = true })
hl("@markup.link",        { fg = s.func })
hl("@markup.quote",       { fg = s.comment, italic = true })

-- LSP semantic tokens: follow treesitter
link("@lsp.type.namespace", "@module"); link("@lsp.type.type", "@type"); link("@lsp.type.class", "@type")
link("@lsp.type.enum", "@type"); link("@lsp.type.interface", "@type"); link("@lsp.type.struct", "@type")
link("@lsp.type.parameter", "@variable.parameter"); link("@lsp.type.variable", "@variable")
link("@lsp.type.property", "@property"); link("@lsp.type.function", "@function"); link("@lsp.type.method", "@function.method")
link("@lsp.type.macro", "@constant.macro"); link("@lsp.type.decorator", "@attribute")
-- basedpyright extras: UPPER_CASE / Final are "readonly" variables → constant colour; self/cls
link("@lsp.typemod.variable.readonly", "@constant"); link("@lsp.type.selfParameter", "@variable.builtin")
link("@lsp.type.clsParameter", "@variable.builtin")

-- ── LSP + diagnostics ─────────────────────────────────────────────────────
hl("LspReferenceText",  { bg = c.press })
hl("LspReferenceRead",  { bg = c.press })
hl("LspReferenceWrite", { bg = c.press, underline = true })
hl("LspInlayHint",      { fg = c.gutter, italic = true })
hl("LspSignatureActiveParameter", { fg = c.green, bold = true, underline = true })
local diag = { Error = c.red, Warn = c.amber, Info = c.green, Hint = c.dim, Ok = c.green }
for name, col in pairs(diag) do
	hl("Diagnostic" .. name, { fg = col })
	hl("DiagnosticVirtualText" .. name, { fg = col, italic = true })
	hl("DiagnosticUnderline" .. name, { sp = col, undercurl = true })
	hl("DiagnosticSign" .. name, { fg = col })
	hl("DiagnosticFloating" .. name, { fg = col })
end
-- hints / info stay quiet (linters' style nits); errors and warnings stay loud
hl("DiagnosticUnderlineHint",   { sp = c.gutter, underdotted = true })
hl("DiagnosticUnderlineInfo",   { sp = c.dim, underdashed = true })
hl("DiagnosticSignHint",        { fg = c.gutter })
hl("DiagnosticVirtualTextHint", { fg = c.gutter, italic = true })
hl("DiagnosticErrorLine",       { bg = "#1C0509" })
hl("DiagnosticUnnecessary", { fg = c.gutter })
hl("DiagnosticDeprecated",  { strikethrough = true })

-- ── plugins ───────────────────────────────────────────────────────────────
-- gitsigns
hl("GitSignsAdd",    { fg = c.green })
hl("GitSignsChange", { fg = c.light })
hl("GitSignsDelete", { fg = c.red })
hl("GitSignsCurrentLineBlame", { fg = c.gutter, italic = true })

-- telescope
hl("TelescopeNormal",        { fg = c.mid, bg = c.panel })
hl("TelescopeBorder",        { fg = c.border, bg = c.panel })
hl("TelescopePromptNormal",  { fg = c.green, bg = c.panel })
hl("TelescopePromptBorder",  { fg = c.green, bg = c.panel })
hl("TelescopePromptPrefix",  { fg = c.green, bg = c.panel, bold = true })
hl("TelescopePromptCounter", { fg = c.dim, bg = c.panel })
hl("TelescopeTitle",         { fg = c.bg, bg = c.green, bold = true })
hl("TelescopePromptTitle",   { fg = c.bg, bg = c.green, bold = true })
hl("TelescopeResultsTitle",  { fg = c.bg, bg = c.mid, bold = true })
hl("TelescopePreviewTitle",  { fg = c.bg, bg = c.light, bold = true })
hl("TelescopeSelection",     { fg = c.green, bg = c.press, bold = true })
hl("TelescopeSelectionCaret",{ fg = c.green, bg = c.press })
hl("TelescopeMultiSelection",{ fg = c.light, bg = c.dark })
hl("TelescopeMatching",      { fg = c.green, bold = true, underline = true })

-- nvim-tree
hl("NvimTreeNormal",          { fg = c.mid, bg = c.panel })
hl("NvimTreeNormalNC",        { fg = c.mid, bg = c.panel })
hl("NvimTreeWinSeparator",    { fg = c.border, bg = c.bg })
hl("NvimTreeEndOfBuffer",     { fg = c.panel, bg = c.panel })
hl("NvimTreeCursorLine",      { bg = c.dark })
hl("NvimTreeRootFolder",      { fg = c.green, bold = true })
hl("NvimTreeFolderName",      { fg = c.green })
hl("NvimTreeOpenedFolderName",{ fg = c.green, bold = true })
hl("NvimTreeEmptyFolderName", { fg = c.dim })
hl("NvimTreeFolderIcon",      { fg = c.green })
hl("NvimTreeIndentMarker",    { fg = c.border })
hl("NvimTreeSymlink",         { fg = c.light, italic = true })
hl("NvimTreeExecFile",        { fg = c.green, bold = true })
hl("NvimTreeSpecialFile",     { fg = c.pale, underline = true })
hl("NvimTreeImageFile",       { fg = c.light })
hl("NvimTreeOpenedHL",        { fg = c.pale })
hl("NvimTreeGitDirty",        { fg = c.amber })
hl("NvimTreeGitNew",          { fg = c.green })
hl("NvimTreeGitStaged",       { fg = c.light })
hl("NvimTreeGitDeleted",      { fg = c.red })
hl("NvimTreeGitIgnored",      { fg = c.gutter })

-- nvim-cmp
hl("CmpItemAbbr",           { fg = c.mid })
hl("CmpItemAbbrMatch",      { fg = c.green, bold = true })
hl("CmpItemAbbrMatchFuzzy", { fg = c.green })
hl("CmpItemAbbrDeprecated", { fg = c.gutter, strikethrough = true })
hl("CmpItemMenu",           { fg = c.dim, italic = true })
hl("CmpItemKind",           { fg = s.variable })
for _, k in ipairs({ "Function", "Method", "Constructor" }) do hl("CmpItemKind" .. k, { fg = s.func }) end
for _, k in ipairs({ "Class", "Interface", "Struct", "Enum", "TypeParameter", "Module" }) do hl("CmpItemKind" .. k, { fg = s.type }) end
for _, k in ipairs({ "Field", "Property" }) do hl("CmpItemKind" .. k, { fg = s.property }) end
for _, k in ipairs({ "Variable", "Value", "Reference" }) do hl("CmpItemKind" .. k, { fg = s.variable }) end
for _, k in ipairs({ "Keyword", "Operator" }) do hl("CmpItemKind" .. k, { fg = s.keyword, bold = true }) end
for _, k in ipairs({ "Constant", "EnumMember", "Unit" }) do hl("CmpItemKind" .. k, { fg = s.number }) end
for _, k in ipairs({ "Snippet", "Event" }) do hl("CmpItemKind" .. k, { fg = s.builtin }) end
for _, k in ipairs({ "Text", "File", "Folder", "Color" }) do hl("CmpItemKind" .. k, { fg = s.string }) end

-- indent-blankline (ibl)
hl("IblIndent",     { fg = "#062A0E", nocombine = true })
hl("IblWhitespace", { fg = "#062A0E", nocombine = true })
hl("IblScope",      { fg = c.dim, nocombine = true })

-- trouble
hl("TroubleNormal",   { fg = c.mid, bg = c.panel })
hl("TroubleNormalNC", { fg = c.mid, bg = c.panel })
hl("TroubleText",     { fg = c.mid })
hl("TroubleCount",    { fg = c.bg, bg = c.green, bold = true })
hl("TroublePos",      { fg = c.gutter })

-- lazy / mason
hl("LazyNormal",      { fg = c.mid, bg = c.panel })
hl("LazyH1",          { fg = c.bg, bg = c.green, bold = true })
hl("LazyButton",      { fg = c.mid, bg = c.dark })
hl("LazyButtonActive",{ fg = c.bg, bg = c.green, bold = true })
hl("LazySpecial",     { fg = c.green })
hl("LazyProgressDone",{ fg = c.green })
hl("LazyProgressTodo",{ fg = c.border })
hl("LazyReasonPlugin",{ fg = c.light })
hl("MasonNormal",     { fg = c.mid, bg = c.panel })
hl("MasonHeader",     { fg = c.bg, bg = c.green, bold = true })
hl("MasonHighlight",  { fg = c.green })
hl("MasonHighlightBlock",     { fg = c.bg, bg = c.green })
hl("MasonHighlightBlockBold", { fg = c.bg, bg = c.green, bold = true })
hl("MasonMuted",      { fg = c.dim })
hl("MasonMutedBlock", { fg = c.mid, bg = c.dark })

-- dashboard (lua/caugello/core/dashboard.lua)
hl("MatrixLogo",    { fg = c.green, bold = true })
hl("MatrixLogoDim", { fg = c.border })
hl("MatrixKey",     { fg = c.bg, bg = c.green, bold = true })
hl("MatrixItem",    { fg = c.mid })
hl("MatrixFooter",  { fg = c.dim, italic = true })
hl("MatrixRain",    { fg = "#043D12" })
hl("MatrixRainHead", { fg = "#0F7A2C" })

-- terminal palette (:terminal) — phosphor 16 colours
local term = { c.bg, c.red, c.green, c.amber, c.mid, c.pale, c.light, c.mid,
               c.border, c.red, c.green, c.amber, c.light, c.pale, c.light, c.pale }
for i, col in ipairs(term) do vim.g["terminal_color_" .. (i - 1)] = col end

-- shared with the statusline theme
package.loaded["matrix.palette"] = c
