-- Following remaps don't add new features/keybindings, but improve existing ones

vim.o.mousemodel = "popup_setpos" -- Disable mouse context menu
vim.o.number = true -- Show line numbers
vim.o.relativenumber = true -- Show line number starting at cursor position
vim.o.signcolumn = "yes" -- Show sign column always, even without lsp or gitsigns
vim.o.swapfile = false -- Disable swapfiles
vim.o.expandtab = true -- Use spaces instead of tabs
vim.o.tabstop = 4 -- Amount of spaces the tab is displayed
vim.o.shiftwidth = 2 -- Amount of spaces to use for each step of (auto)indent
vim.o.smartindent = true -- Copy indent from the previous line
vim.o.exrc = true -- Use .nvim.lua file for per-project configuration
vim.o.laststatus = 3 -- Set global status line
vim.o.ignorecase = true -- Ignore case when searching
vim.o.smartcase = true -- If capitals are present, do case-sensitive search
vim.o.pumblend = 15 -- Blend colors with compositor
vim.o.winborder = "rounded"
vim.o.scrolloff = 10 -- Leave some space while scrolling
vim.o.list = true -- Allow listchars to display
vim.o.showmode = false
vim.o.linebreak = true
vim.o.breakindent = true
vim.o.undofile = true
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.statusline = "%F %h%m%r%=%-14.(%l,%c%V%) %P" -- no-plugin status line. see lua/statusline.lua for more complex one
-- vim.o.spell = true
vim.o.spelllang = "uk,en"
-- vim.o.conceallevel = 2

-- Set character for vim diff (removed lines)
vim.opt.fillchars:append({ diff = "╱" })
vim.opt.listchars = { trail = "·", tab = "  ", nbsp = "␣" } -- tab = "» ",

vim.filetype.add({ extension = { log = "log" } })

-- Set undo breakpoints: Every time following key ({"<CR>", "."})
-- gets pressed, it stops current change, so the next "undo"
-- will apply up to this key
local undo_breakpoints = { "<CR>", ".", " " }
for _, key in pairs(undo_breakpoints) do
  vim.keymap.set("i", key, key .. "<c-g>u")
end

-- Center cursor
vim.keymap.set("n", "<C-i>", "<C-i>zz")
vim.keymap.set("n", "<C-o>", "<C-o>zz")

vim.keymap.set("n", "<C-u>", "<C-u>zz")
vim.keymap.set("n", "<C-d>", "<C-d>zz")

vim.keymap.set("n", "<C-f>", "<C-f>zz")
vim.keymap.set("n", "<C-b>", "<C-b>zz")

vim.keymap.set("n", "<S-g>", "<S-g>zz")

vim.keymap.set("n", "n", "nzzzv")
vim.keymap.set("n", "N", "Nzzzv")

local function is_mark_set(c)
  local res = vim.fn.getpos("'" .. c)
  return res[2] ~= 0
end


vim.keymap.set("n", "'", function() -- center after mark
  local c = vim.fn.getcharstr()
  if not is_mark_set(c) then
    vim.notify("E20: Mark not set", vim.log.levels.ERROR)
    return
  end
  vim.cmd("normal! '" .. c)
  vim.cmd("normal! zz")
end, { noremap = true, silent = true })

vim.keymap.set("n", "`", function() -- center after mark
  local c = vim.fn.getcharstr()
  if not is_mark_set(c) then
    vim.notify("E20: Mark not set", vim.log.levels.ERROR)
    return
  end
  vim.cmd("normal! `" .. c)
  vim.cmd("normal! zz")
end, { noremap = true, silent = true })

-- Add position to jumplist if moving more than 5 lines up or down
vim.keymap.set("n", "j", [[v:count ? (v:count > 5 ? "m'" . v:count : '') . 'j' : 'j']], { expr = true })
vim.keymap.set("n", "k", [[v:count ? (v:count > 5 ? "m'" . v:count : '') . 'k' : 'k']], { expr = true })

local defaults_augroup = vim.api.nvim_create_augroup("defaults", {})

vim.api.nvim_create_autocmd("BufEnter", {
  desc = "Don't auto comment new lines",
  group = defaults_augroup,
  pattern = "*",
  command = "set fo-=c fo-=r fo-=o",
})

vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave" }, {
  desc = "Autosave on leaving insert mode or text change",
  group = defaults_augroup,
  pattern = "*",
  callback = function()
    local modifiable = vim.bo.modifiable
    local no_buftype = vim.bo.buftype == ""

    local buf = vim.api.nvim_get_current_buf()
    local file = vim.api.nvim_buf_get_name(buf)
    local exists = vim.uv.fs_stat(file) ~= nil
    local attached = file ~= ""

    if exists and modifiable and no_buftype and attached then
      vim.cmd("silent update")
    end
  end,
})

vim.api.nvim_create_autocmd({ "BufEnter", "CursorHold", "CursorHoldI", "FocusGained" }, {
  desc = "Reload buffers changed on disk (e.g. by Claude Code)",
  group = defaults_augroup,
  pattern = "*",
  callback = function()
    if vim.fn.mode() == "c" then return end
    -- Inside an autocmd nvim postpones :checktime until the autocmd is done,
    -- which is outside `silent!`: a deleted file then shows E211 and stalls
    -- for a second. Scheduling runs the check here, under `silent!`.
    vim.schedule(function() vim.cmd("silent! checktime") end)
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  desc = "Remove trailing whitespace on pressing :w",
  group = defaults_augroup,
  pattern = "*",
  callback = function()
    local filetype = vim.bo.filetype
    local filetype_allowed = filetype ~= "markdown"

    if vim.bo.modifiable and filetype_allowed then
      local cursor_pos = vim.api.nvim_win_get_cursor(0)
      vim.cmd("%s/\\s\\+$//e")
      vim.api.nvim_win_set_cursor(0, cursor_pos)
    end
  end,
})

vim.api.nvim_create_autocmd("VimEnter", {
  desc = "Clear previous jumplist locations on fresh vim open",
  group = defaults_augroup,
  callback = function()
    vim.cmd("clearjumps")
    vim.cmd("packadd nvim.undotree")
  end,
})

-- Disable some default plugins
local default_plugins = {
  "gzip",
  "netrw",
  "netrwPlugin",
  "netrwSettings",
  "netrwFileHandlers",
  "matchit",
  "tar",
  "tarPlugin",
  "spellfile_plugin",
  "zip",
  "zipPlugin",
  "nvim_zip_plugin", -- 0.13+ Lua zip browser (g:loaded_nvim_zip_plugin)
  "tutor",
  "rplugin",
}

for _, plugin in pairs(default_plugins) do
  vim.g["loaded_" .. plugin] = 1
end

-- Not sure what is this, but :checkhealth told to turn it off
-- looks like some remote plugins stuff (:h provider-nodejs)
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0
