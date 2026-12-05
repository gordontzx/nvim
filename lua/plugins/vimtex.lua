return {
  "lervag/vimtex",
  lazy = false, -- we don't want to lazy load VimTeX
  -- tag = "v2.15", -- uncomment to pin to a specific release
  init = function()
    -- VimTeX configuration goes here, e.g.
    vim.g.vimtex_view_method = vim.fn.has("mac") == 1 and "skim" or "zathura_simple"

    -- Ignored warnings
    vim.g.vimtex_quickfix_ignore_filters = {
      "\\hbox",
      -- "Overfull \\hbox",
      -- "Underfull \\hbox",
    }
  end,
}
