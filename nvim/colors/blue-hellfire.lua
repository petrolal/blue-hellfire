-- Blue-Hellfire "Fedora Blue Hellfire" colorscheme for Neovim.
-- A plain colors/*.lua file, no plugin required: copy or symlink it into
-- your own nvim config's colors/ directory, then `:colorscheme blue-hellfire`.

vim.cmd("hi clear")
if vim.fn.exists("syntax_on") == 1 then
  vim.cmd("syntax reset")
end
vim.o.termguicolors = true
vim.o.background = "dark"
vim.g.colors_name = "blue-hellfire"

local c = {
  bg_void = "#0D1117",
  bg_base = "#121820",
  bg_surface = "#1A2330",
  bg_elevated = "#222F42",
  border = "#2B3B52",
  fg = "#E6EDF3",
  fg_dim = "#9BAEC8",
  fg_muted = "#5C708A",
  blue = "#3C6EB4",
  blue_light = "#51A2DA",
  ice = "#AAD0EE",
  cyan = "#58C4FF",
  green = "#38BC3B",
  yellow = "#F5A326",
  orange = "#EB7434",
  red = "#DB3279",
  purple = "#B193C8",
}

local hl = vim.api.nvim_set_hl
hl(0, "Normal", { fg = c.fg, bg = c.bg_void })
hl(0, "NormalFloat", { fg = c.fg, bg = c.bg_surface })
hl(0, "Cursor", { fg = c.bg_void, bg = c.blue_light })
hl(0, "CursorLine", { bg = c.bg_surface })
hl(0, "CursorLineNr", { fg = c.fg_dim, bold = true })
hl(0, "LineNr", { fg = c.fg_muted })
hl(0, "Visual", { bg = c.bg_elevated })
hl(0, "Search", { fg = c.bg_void, bg = c.yellow })
hl(0, "IncSearch", { fg = c.bg_void, bg = c.cyan })
hl(0, "Pmenu", { fg = c.fg, bg = c.bg_surface })
hl(0, "PmenuSel", { fg = c.bg_void, bg = c.blue })
hl(0, "StatusLine", { fg = c.fg_dim, bg = c.bg_base })
hl(0, "StatusLineNC", { fg = c.fg_muted, bg = c.bg_base })
hl(0, "VertSplit", { fg = c.border })
hl(0, "WinSeparator", { fg = c.border })
hl(0, "TabLine", { fg = c.fg_muted, bg = c.bg_base })
hl(0, "TabLineSel", { fg = c.fg, bg = c.bg_surface })
hl(0, "SignColumn", { bg = c.bg_void })
hl(0, "FoldColumn", { fg = c.fg_muted, bg = c.bg_void })
hl(0, "MatchParen", { fg = c.cyan, bold = true })
hl(0, "NonText", { fg = c.border })
hl(0, "Whitespace", { fg = c.border })

hl(0, "Comment", { fg = c.fg_muted, italic = true })
hl(0, "Constant", { fg = c.yellow })
hl(0, "String", { fg = c.cyan })
hl(0, "Character", { fg = c.cyan })
hl(0, "Number", { fg = c.yellow })
hl(0, "Boolean", { fg = c.yellow })
hl(0, "Identifier", { fg = c.fg })
hl(0, "Function", { fg = c.blue_light, bold = true })
hl(0, "Statement", { fg = c.purple, bold = true })
hl(0, "Keyword", { fg = c.purple, bold = true })
hl(0, "Conditional", { fg = c.purple })
hl(0, "Repeat", { fg = c.purple })
hl(0, "Operator", { fg = c.blue })
hl(0, "PreProc", { fg = c.ice })
hl(0, "Type", { fg = c.ice })
hl(0, "Special", { fg = c.orange })
hl(0, "Underlined", { fg = c.blue_light, underline = true })
hl(0, "Error", { fg = c.fg, bg = c.red })
hl(0, "Todo", { fg = c.bg_void, bg = c.yellow, bold = true })

hl(0, "DiagnosticError", { fg = c.red })
hl(0, "DiagnosticWarn", { fg = c.yellow })
hl(0, "DiagnosticInfo", { fg = c.cyan })
hl(0, "DiagnosticHint", { fg = c.ice })

hl(0, "DiffAdd", { fg = c.green, bg = c.bg_surface })
hl(0, "DiffChange", { fg = c.yellow, bg = c.bg_surface })
hl(0, "DiffDelete", { fg = c.red, bg = c.bg_surface })
hl(0, "DiffText", { fg = c.cyan, bg = c.bg_elevated })

hl(0, "GitSignsAdd", { fg = c.green })
hl(0, "GitSignsChange", { fg = c.yellow })
hl(0, "GitSignsDelete", { fg = c.red })
