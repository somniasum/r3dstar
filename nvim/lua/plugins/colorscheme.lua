-- Pure black + red accent, to match the DedSec rice.
local red = "#e5192d"
local dim_red = "#7a0f19"
local fg = "#d0d0d0"
local grey = "#5c5c5c"

return {
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      style = "night",
      transparent = false,
      styles = { sidebars = "dark", floats = "dark", comments = { italic = false } },
      on_colors = function(c)
        c.bg = "#000000"
        c.bg_dark = "#000000"
        c.bg_float = "#000000"
        c.bg_sidebar = "#000000"
        c.bg_statusline = "#000000"
        c.bg_highlight = "#0f0f0f"
        c.fg = fg
        c.comment = grey
        c.border = dim_red
        c.blue = red       -- no blue anywhere: functions/keywords go red
        c.blue1 = red
        c.blue2 = red
        c.cyan = "#c9c9c9"
        c.magenta = "#b0b0b0"
        c.purple = "#a0a0a0"
        c.green = "#9aa5a0"
        c.orange = "#e5192d"
        c.yellow = "#cfcfcf"
      end,
      on_highlights = function(hl, c)
        hl.CursorLineNr = { fg = red, bold = true }
        hl.LineNr = { fg = "#3a3a3a" }
        hl.Visual = { bg = "#2a0a0e" }
        hl.Search = { bg = dim_red, fg = "#ffffff" }
        hl.IncSearch = { bg = red, fg = "#000000" }
        hl.WinSeparator = { fg = dim_red }
        hl.FloatBorder = { fg = dim_red, bg = "#000000" }
        hl.NormalFloat = { bg = "#000000" }
        hl.Pmenu = { bg = "#0a0a0a" }
        hl.PmenuSel = { bg = dim_red, fg = "#ffffff" }
        hl.TelescopeBorder = { fg = dim_red, bg = "#000000" }
        hl.TelescopePromptBorder = { fg = red, bg = "#000000" }
        hl.TelescopeTitle = { fg = "#000000", bg = red, bold = true }
        hl.TelescopeSelection = { bg = "#1a0709", fg = "#ffffff" }
        hl.TelescopeMatching = { fg = red, bold = true }
        hl.GitSignsAdd = { fg = "#9aa5a0" }
        hl.GitSignsChange = { fg = "#cfcfcf" }
        hl.GitSignsDelete = { fg = red }
        hl.MatchParen = { fg = red, bold = true, underline = true }
      end,
    },
  },
  { "LazyVim/LazyVim", opts = { colorscheme = "tokyonight-night" } },
}
