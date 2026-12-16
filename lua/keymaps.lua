-- zg - add to spell list
-- zug -- undo add to spell list

local keymaps_augroup = vim.api.nvim_create_augroup("keymaps", {})

vim.keymap.set("n", "<bs>", "<nop>", { desc = "Unmap backspace [User]" })
vim.keymap.set("n", "<space>", "<nop>", { desc = "Unmap space [User]" })
vim.g.mapleader = " " -- vim.keymap.set Leader key

vim.keymap.set("i", "<M-BS>", "<Esc>ciw", { desc = "Delete whole word [User]" })

vim.keymap.set("i", "<M-->", "–", { desc = "Insert en dash [User]" })
vim.keymap.set("i", "<M-_>", "—", { desc = "Insert em dash [User]" })

vim.keymap.set("n", "<leader>tc", "<cmd>tabnew<CR>", { desc = "Create new tab [User]" })
vim.keymap.set("n", "<leader>tq", "<cmd>tabclose<CR>", { desc = "Close current tab [User]" })
vim.keymap.set("n", "<leader>taq", "<cmd>tabo<CR>", { desc = "Close all other tabs [User]" })

-- Quickfix list
do
  vim.keymap.set("n", "<M-o>", "<cmd>copen<CR>", { desc = "Quickfix list open [User]" })
  vim.keymap.set("n", "<M-q>", "<cmd>cclose<CR>", { desc = "Quickfix list close [User]" })
  -- Wrap around at the ends (E553: No more items)
  vim.keymap.set("n", "<M-j>", "<cmd>try | cnext | catch /E553/ | cfirst | endtry<CR>zz", { desc = "Quickfix list next item [User]" })
  vim.keymap.set("n", "<M-k>", "<cmd>try | cprev | catch /E553/ | clast | endtry<CR>zz", { desc = "Quickfix list prev item [User]" })
  vim.api.nvim_create_autocmd("FileType", {
    pattern = "qf",
    group = keymaps_augroup,
    callback = function(match)
      local buf = match.buf
      vim.keymap.set("n", "q", ":cclose<CR>", { buffer = buf, silent = true, desc = "Close quickfix list [User]" })
    end
  })
end

-- ">" repeats the last motion (:h motion-repeat), mirroring "." for edits.
-- Replaces the builtin shift-right operator in normal mode; visual ">" still
-- indents. Tab switches emit a "normal" CmdAtom with moved=false (the cursor
-- doesn't move within a buffer), so gt/gT are whitelisted explicitly.
do
  local repeatable = { gt = true, gT = true }
  local last
  vim.api.nvim_create_autocmd("CmdAtom", {
    group = keymaps_augroup,
    callback = function(ev)
      local d = ev.data
      local motion = d.moved or ev.match == "motion" or repeatable[d.cmd]
      if motion and not (d.changed or d.lhs == ">") then last = d end
    end,
  })
  vim.keymap.set("n", ">", function()
    -- CmdAtom is deferred; schedule the replay, in case ">" follows a motion.
    vim.schedule(function()
      if last then vim.api.nvim_feedkeys(last.keys or last.lhs, last.keys and "n" or "m", false) end
    end)
  end, { desc = "Repeat last motion [User]" })
end

vim.keymap.set("t", "<Esc><Esc>", [[<C-\><C-n>]], { desc = "Exit terminal mode [User]" })
-- Also clears multicursors: Nvim 0.13 does that in the default <C-L>, which harpoon overrides.
vim.keymap.set("n", "<Esc>", function()
  vim.cmd.nohlsearch()
  vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace("nvim.multicursor"), 0, -1)
end, { desc = "Turn off hlsearch and clear multicursors [User]" })

vim.api.nvim_create_user_command(
  "WrapSelection",
  "g/./normal gq$",
  { desc = "Wrap selection by textwidth [User]" }
)

vim.keymap.set("v", "<leader>y", '"+y', { desc = "Yank into system clipboard [User]" })
vim.keymap.set("v", "<leader>н", '"+y', { desc = "Yank into system clipboard uk [User]" })
vim.keymap.set("n", "<leader>p", '"+p', { desc = "Paste from system clipboard [User]" })
vim.keymap.set("n", "<leader>з", '"+p', { desc = "Paste from system clipboard uk [User]" })

vim.keymap.set("n", "<leader>yp", function()
  local path = vim.fn.expand("%:p")
  vim.fn.setreg("+", path)
  vim.notify(path)
end, { desc = "Copy absolute file path [User]" })

vim.keymap.set("n", "<leader>yr", function()
  local path = vim.fn.fnamemodify(vim.fn.expand("%:p"), ":.")
  vim.fn.setreg("+", path)
  vim.notify(path)
end, { desc = "Copy relative file path [User]" })

vim.keymap.set("n", "<leader>xf", "<cmd>source %<CR>", { desc = "Execute lua file [User]" })
vim.keymap.set("n", "<leader>xx", ":.lua<CR>", { desc = "Execute current lua line [User]" })
vim.keymap.set("v", "<leader>x", ":lua<CR>", { desc = "Execute visual lua selection [User]" })

local uk_to_en = {
    ["й"] = "q",
    ["ц"] = "w",
    ["у"] = "e",
    ["к"] = "r",
    ["е"] = "t",
    ["н"] = "y",
    ["г"] = "u",
    ["ш"] = "i",
    ["щ"] = "o",
    ["з"] = "p",
    ["х"] = "[",
    ["ї"] = "]",
    ["ф"] = "a",
    ["і"] = "s",
    ["в"] = "d",
    ["а"] = "f",
    ["п"] = "g",
    ["р"] = "h",
    ["о"] = "j",
    ["л"] = "k",
    ["д"] = "l",
    ["ж"] = ";",
    ["є"] = "'",
    ["ґ"] = "`",
    ["я"] = "z",
    ["ч"] = "x",
    ["с"] = "c",
    ["м"] = "v",
    ["и"] = "b",
    ["т"] = "n",
    ["ь"] = "m",
    ["б"] = ",",
    ["ю"] = ".",
}

for uk, en in pairs(uk_to_en) do
    vim.keymap.set({ "n", "v", "o" }, uk, en)
    vim.keymap.set({ "n", "v", "o" }, "<C-"..uk..">", "<C-"..en..">")
    vim.keymap.set({ "n", "v", "o" }, vim.fn.toupper(uk), vim.fn.toupper(en))
end
vim.keymap.set("n", "яя", "zz")
