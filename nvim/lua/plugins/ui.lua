return {
  -- minimal statusline: mode | branch | file ... diagnostics | diff | position
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
        theme = {
          normal   = { a = { fg = "#000000", bg = "#e5192d", gui = "bold" }, b = { fg = "#d0d0d0", bg = "#000000" }, c = { fg = "#8a8a8a", bg = "#000000" } },
          insert   = { a = { fg = "#000000", bg = "#d0d0d0", gui = "bold" } },
          visual   = { a = { fg = "#000000", bg = "#7a0f19", gui = "bold" } },
          replace  = { a = { fg = "#000000", bg = "#ff5566", gui = "bold" } },
          command  = { a = { fg = "#000000", bg = "#9aa5a0", gui = "bold" } },
          inactive = { a = { fg = "#5c5c5c", bg = "#000000" }, b = { fg = "#5c5c5c", bg = "#000000" }, c = { fg = "#5c5c5c", bg = "#000000" } },
        },
        component_separators = { left = "", right = "" },
        section_separators = { left = "", right = "" },
        globalstatus = true,
      })
      opts.sections.lualine_z = { { "location" } }          -- drop the clock
      opts.sections.lualine_y = { { "progress" } }
    end,
  },

  -- no bufferline tabs; use <leader>, / <leader>fb to switch
  { "akinsho/bufferline.nvim", enabled = false },

  -- calmer notifications / cmdline
  {
    "folke/noice.nvim",
    opts = {
      presets = { bottom_search = true, command_palette = true, long_message_to_split = true },
      views = { cmdline_popup = { border = { style = "single" } } },
    },
  },
  {
    "folke/snacks.nvim",
    opts = {
      indent = { enabled = false },   -- no indent guides, keeps it clean
      scroll = { enabled = false },   -- no smooth scroll animations
      dashboard = {
        preset = {
          header = [[
  ┌─────────────────────┐
  │  n e o v i m   //   │
  │  stay quiet. ship.  │
  └─────────────────────┘]],
        },
      },
    },
  },

  -- file tree: thin and out of the way
  {
    "nvim-neo-tree/neo-tree.nvim",
    opts = {
      window = { width = 30 },
      filesystem = { filtered_items = { visible = true, hide_dotfiles = false } },
    },
  },

  -- which-key: compact
  { "folke/which-key.nvim", opts = { preset = "helix", win = { border = "single" } } },
}
