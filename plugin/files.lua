pack_changed_hook("fff.nvim", function(ev)
  if not ev.data.active then vim.cmd.packadd("fff.nvim") end
  require("fff.download").download_or_build_binary()
end)

vim.pack.add({
  "https://github.com/wsdjeg/vim-fetch",
  "https://github.com/dmtrKovalenko/fff.nvim",
  "https://github.com/MagicDuck/grug-far.nvim",
})

require("fff").setup({
  debug = {
    enabled = true,
    show_scores = true,
  },
  layout = {
    height = 1,
    width = 1,
    preview_size = function(cols) return math.min(90 / cols, 0.6) end,
    min_list_height = 0,
    preview_position = "right",
    flex = false,
  },
})
vim.keymap.set(
  "n",
  "<leader>e",
  function() require("fff").find_files() end,
  { desc = "FFFind files" }
)
vim.keymap.set(
  "n",
  "<leader>f",
  function()
    require("fff").live_grep({
      query = vim.fn.expand("<cword>"),
    })
  end,
  { desc = "Live grep (current word)" }
)
vim.keymap.set(
  "n",
  "<leader>sr",
  function() require("grug-far").open({ prefills = { search = vim.fn.expand("<cword>") } }) end,
  { desc = "Search & replace (grug-far)" }
)
