-- Ctrl+h/j/k/l across Neovim splits and Herdr panes, pinned to the commit that was read before it was adopted.
return {
  {
    "aimdevlee/herdr-nvim-nav",
    commit = "ec047fd6d8d0269d54a34e9405af28d8aad4c8f0",
    event = "VeryLazy",
    config = function()
      -- Scheduled, to run after NvChad's own <C-hjkl> mappings.
      vim.schedule(function()
        require("herdr-nvim-nav").setup { with_tmux = false }
      end)
    end,
  },
}
