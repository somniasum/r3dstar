return {
  -- inline git signs + blame (LazyVim ships gitsigns, we just tune it)
  {
    "lewis6991/gitsigns.nvim",
    opts = {
      signs = {
        add = { text = "▎" }, change = { text = "▎" }, delete = { text = "▁" },
        topdelete = { text = "▔" }, changedelete = { text = "▎" }, untracked = { text = "┆" },
      },
      current_line_blame = false,
      current_line_blame_opts = { delay = 400 },
    },
    keys = {
      { "<leader>gb", "<cmd>Gitsigns toggle_current_line_blame<cr>", desc = "Toggle line blame" },
      { "<leader>gp", "<cmd>Gitsigns preview_hunk<cr>", desc = "Preview hunk" },
    },
  },

  -- side-by-side diffs and file history
  {
    "sindrets/diffview.nvim",
    cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory" },
    keys = {
      { "<leader>gd", "<cmd>DiffviewOpen<cr>", desc = "Diff view" },
      { "<leader>gh", "<cmd>DiffviewFileHistory %<cr>", desc = "File history" },
      { "<leader>gq", "<cmd>DiffviewClose<cr>", desc = "Close diff view" },
    },
    opts = {},
  },

  -- lazygit is already on <leader>gg through LazyVim (needs `lazygit` installed)
}
