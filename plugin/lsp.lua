vim.pack.add({
  "https://github.com/neovim/nvim-lspconfig",
  "https://github.com/mason-org/mason.nvim",
  "https://github.com/mason-org/mason-lspconfig.nvim",
})

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    vim.keymap.set("n", "gd", function()
      local pytest_clients = vim.lsp.get_clients({ bufnr = 0, name = "pytest_lsp" })
      if #pytest_clients > 0 then
        local client = pytest_clients[1]
        local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
        client:request("textDocument/definition", params, function(err, result)
          local has_result = not err
            and result
            and type(result) == "table"
            and (result.uri ~= nil or #result > 0)
          if has_result then
            local loc = vim.islist(result) and result[1] or result
            vim.lsp.util.show_document(loc, client.offset_encoding, { focus = true })
          else
            vim.lsp.buf.definition({ filter = function(c) return c.name ~= "pytest_lsp" end })
          end
        end, 0)
        return
      end

      local ts_clients = vim.lsp.get_clients({ bufnr = 0, name = "ts_ls" })
      if #ts_clients > 0 then
        local client = ts_clients[1]
        local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
        client:exec_cmd({
          command = "_typescript.goToSourceDefinition",
          arguments = { params.textDocument.uri, params.position },
        }, { bufnr = ev.buf }, function(_, result)
          if result and #result > 0 then
            vim.lsp.util.show_document(result[1], client.offset_encoding, { focus = true })
          else
            vim.lsp.buf.definition()
          end
        end)
        return
      end

      vim.lsp.buf.definition()
    end, { buffer = ev.buf, desc = "Go to definition" })
  end,
})

vim.lsp.enable("pytest_lsp")
vim.lsp.enable("cotton")

require("mason").setup({ npm = { ["min-release-age"] = 3 } })
require("mason-lspconfig").setup({
  ensure_installed = {
    -- https://github.com/neovim/nvim-lspconfig/blob/master/doc/configs.md
    "stylua",
    "ruff",
    "pyrefly",
    "lua_ls",
    "tombi",
    "tailwindcss",
    "cssls",
    "djlsp",
    "ts_ls",
    "oxfmt",
    "oxlint",
    -- xxx disabled until a new release is made. 0.2.0 is broken and breaks other lsps hover and completion
    -- "htmx",
    "bashls",
    "rust_analyzer",
  },
})
