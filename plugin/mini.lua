vim.pack.add({ "https://github.com/nvim-mini/mini.nvim" })

local function setup(mini_module, opts)
  local module = require(mini_module)
  module.setup(opts or {})
  return module
end

------------------------------------------------------------------------------------------
--- editing
------------------------------------------------------------------------------------------
setup("mini.align")
setup("mini.operators", { replace = { prefix = "rr" } })
setup("mini.pairs")
setup("mini.surround")
setup("mini.jump")
setup("mini.splitjoin")
MiniAi = setup("mini.ai")

-- specific for html / htmldjango
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "html", "htmldjango" },
  callback = function(args)
    vim.b[args.buf].miniai_config = {
      custom_textobjects = {
        a = MiniAi.gen_spec.treesitter({ a = "@attribute.outer", i = "@attribute.inner" }),
      },
    }
    vim.b[args.buf].minisurround_config = {
      custom_surroundings = {
        t = { input = require("utils.html_tags").surround_tag_input },
      },
    }
  end,
})

------------------------------------------------------------------------------------------
--- visual
------------------------------------------------------------------------------------------
setup("mini.cursorword")
setup("mini.statusline")
-- Reader buffers (markdown-table-wrap) are unlisted, so no tab would be "current".
-- mini.tabline reads the current buffer via nvim_get_current_buf; point it at the source.
setup("mini.tabline")
local make_tabline_string = MiniTabline.make_tabline_string
MiniTabline.make_tabline_string = function()
  local source = vim.b.markdown_table_wrap_source
  if not source then return make_tabline_string() end
  local get_current_buf = vim.api.nvim_get_current_buf
  vim.api.nvim_get_current_buf = function() return source end
  local ok, result = pcall(make_tabline_string)
  vim.api.nvim_get_current_buf = get_current_buf
  return ok and result or ""
end

------------------------------------------------------------------------------------------
--- mini.diff (reference from jj: parent change, or grandparent when @ is empty)
------------------------------------------------------------------------------------------
local MiniDiff = require("mini.diff")

local function jj_set_ref(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or vim.fn.filereadable(name) == 0 then return end
  local dir = vim.fs.dirname(name)
  vim.system(
    { "jj", "log", "-r", "@", "--no-graph", "-T", "empty" },
    { text = true, cwd = dir },
    function(r)
      local rev = r.stdout:match("true") and "@--" or "@-"
      vim.system({ "jj", "file", "show", "-r", rev, name }, { text = true, cwd = dir }, function(o)
        if o.code ~= 0 then return end
        vim.schedule(function() MiniDiff.set_ref_text(buf, o.stdout) end)
      end)
    end
  )
end

MiniDiff.setup({
  mappings = { goto_prev = "[c", goto_next = "]c" },
  source = {
    name = "jj",
    attach = function(buf)
      -- checkmate swaps markdown markers for unicode in-buffer, so every line
      -- shows as changed against the on-disk reference; skip diff for these files
      local cm = require("checkmate.config").options
      if require("checkmate.file_matcher").should_activate_for_buffer(buf, cm.files) then
        return false
      end
      jj_set_ref(buf)
      vim.api.nvim_create_autocmd({ "BufWritePost", "ShellCmdPost", "FocusGained" }, {
        buffer = buf,
        callback = function() jj_set_ref(buf) end,
      })
      -- on first computed diff, put the cursor on the first change
      vim.api.nvim_create_autocmd("User", {
        pattern = "MiniDiffUpdated",
        callback = function(args)
          local updated = args.data and args.data.buf or vim.api.nvim_get_current_buf()
          if updated ~= buf or vim.b[buf].first_change_jumped then return end
          vim.b[buf].first_change_jumped = true
          -- only jump if the cursor hasn't already been placed elsewhere (e.g. by a
          -- navigation command that opened this buffer)
          if
            vim.api.nvim_get_current_buf() == buf
            and vim.deep_equal(vim.api.nvim_win_get_cursor(0), { 1, 0 })
          then
            MiniDiff.goto_hunk("first", { wrap = false })
          end
        end,
      })
    end,
  },
})

-- diff line-number highlights: dark fg + subtle bg tint for the light theme
for _, s in ipairs({
  { "MiniDiffSignAdd", "#3a6a00", "#e6eed0" },
  { "MiniDiffSignChange", "#a35f00", "#f2e2a8" },
  { "MiniDiffSignDelete", "#a01f24", "#f1d9d6" },
}) do
  vim.api.nvim_set_hl(0, s[1], { fg = s[2], bg = s[3], bold = true })
end

vim.keymap.set(
  "n",
  "<leader>D",
  function() MiniDiff.toggle_overlay(0) end,
  { desc = "Toggle jj diff overlay" }
)

------------------------------------------------------------------------------------------
--- mini.files
------------------------------------------------------------------------------------------
local file_explorer_ignored = { ".*\\.pyc", "__pycache__", "ipython_log\\.py.*" }

local MiniFiles = setup("mini.files", {
  mappings = { go_in_plus = "<Enter>", go_out_plus = "<Esc>" },
  windows = {
    preview = true,
    width_focus = 30,
    width_preview = 70,
  },
  content = {
    filter = function(fs_entry)
      if vim.startswith(fs_entry.name, ".") then return false end
      for _, pattern in ipairs(file_explorer_ignored) do
        if vim.fn.match(fs_entry.name, pattern) >= 0 then return false end
      end
      return true
    end,
  },
})

local function minifiles_toggle()
  if MiniFiles.close() then return end
  local path = require("utils").real_bufname()
  if vim.fn.filereadable(path) == 0 then path = vim.fn.getcwd() end
  MiniFiles.open(path)
end

vim.keymap.set("n", "<F3>", minifiles_toggle, { desc = "Toggle file explorer" })

------------------------------------------------------------------------------------------
--- mini.comment
------------------------------------------------------------------------------------------
local custom_comment_patterns = {
  sql = "-- %s",
  htmldjango = "{# %s #}",
  kitty = "# %s",
}
setup("mini.comment", {
  options = {
    custom_commentstring = function() return custom_comment_patterns[vim.bo.filetype] end,
  },
})

------------------------------------------------------------------------------------------
--- mini.hipatterns
------------------------------------------------------------------------------------------
-- switch TODO and HACK highlighters
local function get_hl(name)
  local data = vim.api.nvim_get_hl(0, { name = name, link = false })
  return { bg = data.bg, fg = data.fg, bold = data.bold }
end
local todo_data, hack_data = get_hl("MiniHipatternsTodo"), get_hl("MiniHipatternsHack")
vim.api.nvim_set_hl(0, "MiniHipatternsTodo", hack_data)
vim.api.nvim_set_hl(0, "MiniHipatternsHack", todo_data)

local words_highlighter = setup("mini.extra").gen_highlighter.words
setup("mini.hipatterns", {
  highlighters = {
    todo = words_highlighter({ "TODO", "Todo", "todo" }, "MiniHipatternsTodo"),
    fixme = words_highlighter({ "FIXME", "Fixme", "fixme" }, "MiniHipatternsFixme"),
    xxx = words_highlighter({ "XXX", "xxx" }, "MiniHipatternsHack"),
    temp = words_highlighter({ "TEMP", "temp" }, "MiniHipatternsHack"),
  },
})

------------------------------------------------------------------------------------------
--- mini.clue
------------------------------------------------------------------------------------------
local MiniClue = setup("mini.clue")
local triggers = {
  { mode = "n", keys = "[" },
  { mode = "n", keys = "]" },
}
for _, key in ipairs({ "<Leader>", "g", "<C-w>", "z" }) do
  table.insert(triggers, { mode = "n", keys = key })
  table.insert(triggers, { mode = "x", keys = key })
end
MiniClue.setup({
  triggers = triggers,
  clues = {
    MiniClue.gen_clues.square_brackets(),
    MiniClue.gen_clues.g(),
    MiniClue.gen_clues.windows(),
    MiniClue.gen_clues.z(),
    -- descriptions for groups
    {
      { mode = "n", keys = "<Leader>r", desc = "+Refactor" },
      { mode = "x", keys = "<Leader>r", desc = "+Refactor" },
    },
  },
  window = { delay = 300, config = { width = "auto" } },
})

------------------------------------------------------------------------------------------
--- misc & icons
------------------------------------------------------------------------------------------
local MiniMisc = setup("mini.misc")
local later = function(f) MiniMisc.safely("later", f) end

local MiniIcons = setup("mini.icons")
later(MiniIcons.tweak_lsp_kind)

------------------------------------------------------------------------------------------
--- completion & snippets
------------------------------------------------------------------------------------------
setup("mini.completion")
-- disable completion in fff's input buffer to avoid conflict with the picker
vim.api.nvim_create_autocmd("FileType", {
  pattern = "fff_input",
  callback = function() vim.b.minicompletion_disable = true end,
})
local MiniSnippets = require("mini.snippets")
local gen_loader = MiniSnippets.gen_loader
setup("mini.snippets", {
  snippets = { gen_loader.from_lang() },
  expand = {
    -- require non-whitespace before cursor, otherwise every snippet matches and Tab
    -- opens a picker instead of inserting indentation on blank/indented lines
    match = function(snips) return MiniSnippets.default_match(snips, { pattern_fuzzy = "%S+" }) end,
  },
})

local MiniKeymap = setup("mini.keymap")
local function only_blank_before_cursor()
  return vim.api.nvim_get_current_line():sub(1, vim.fn.col(".") - 1):match("%S") == nil
end
local tab_steps = {
  { condition = only_blank_before_cursor, action = function() return "\t" end },
  "minisnippets_next",
  "minisnippets_expand",
  "pmenu_next",
  "jump_after_tsnode",
  "jump_after_close",
}
MiniKeymap.map_multistep("i", "<Tab>", tab_steps)
local shifttab_steps =
  { "minisnippets_prev", "pmenu_prev", "jump_before_tsnode", "jump_before_open" }
MiniKeymap.map_multistep("i", "<S-Tab>", shifttab_steps)
