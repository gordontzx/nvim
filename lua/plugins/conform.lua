-- Global Prettier defaults, used only when a project has no config of its own.
local prettier_config = vim.fn.expand("~/.config/prettier/prettierrc.json")
local prettier = { "prettierd", "prettier", stop_after_first = true }

return {
  "stevearc/conform.nvim",
  opts = {
    formatters_by_ft = {
      lua = { "stylua" },
      -- Conform will run multiple formatters sequentially
      python = {
        "ruff_fix", -- fix auto-fixable lint errors
        "ruff_organize_imports", -- sort imports
        "ruff_format", -- format (replaces Black)
      },
      rust = { "rustfmt" },
      go = {
        "goimports", -- add missing / remove unused imports
        "gofmt", -- standard Go formatting
      },
      -- prettierd (daemon, fast) with plain prettier as a fallback
      javascript = prettier,
      javascriptreact = prettier,
      typescript = prettier,
      typescriptreact = prettier,
      html = prettier,
      css = prettier,
      json = prettier,
      jsonc = prettier,
    },
    formatters = {
      -- Don't delete unused imports on save (still reported as a diagnostic)
      ruff_fix = {
        append_args = { "--unfixable", "F401" },
      },
      prettierd = {
        env = function(_, ctx)
          return { PRETTIERD_DEFAULT_CONFIG = prettier_config }
        end,
      },
      prettier = {
        -- `--config` overrides project lookup, so only pass it when the project has none
        prepend_args = function(_, ctx)
          local has_project_config = vim.fs.root(ctx.dirname, {
            ".prettierrc",
            ".prettierrc.json",
            ".prettierrc.yaml",
            ".prettierrc.yml",
            ".prettierrc.js",
            ".prettierrc.cjs",
            ".prettierrc.mjs",
            ".prettierrc.toml",
            "prettier.config.js",
            "prettier.config.cjs",
            "prettier.config.mjs",
          })
          return has_project_config and {} or { "--config", prettier_config }
        end,
      },
    },
    format_on_save = {
      timeout_ms = 500,
    },
  },
}
