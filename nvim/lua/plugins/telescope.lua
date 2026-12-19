return {
  {
    "nvim-telescope/telescope.nvim",
    dependencies = {
      -- native fzf sorter: real fuzzy matching, fast
      { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
    },
    opts = {
      defaults = {
        prompt_prefix = "  ",
        selection_caret = "▸ ",
        entry_prefix = "  ",
        sorting_strategy = "ascending",
        layout_strategy = "horizontal",
        layout_config = {
          prompt_position = "top",
          width = 0.85,
          height = 0.8,
          preview_width = 0.55,
        },
        border = true,
        borderchars = { "─", "│", "─", "│", "┌", "┐", "┘", "└" },
        file_ignore_patterns = { "%.git/", "node_modules/", "target/", "%.o$", "%.so$" },
      },
      extensions = {
        fzf = {
          fuzzy = true,
          override_generic_sorter = true,
          override_file_sorter = true,
          case_mode = "smart_case",
        },
      },
    },
    config = function(_, opts)
      local t = require("telescope")
      t.setup(opts)
      pcall(t.load_extension, "fzf")
    end,
  },
}
