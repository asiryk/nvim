local toast_opts = { annote = "Clipboard", key = "copy_path" }

local function copy_path(mods)
  local name = vim.api.nvim_buf_get_name(0)
  if name == "" then
    G.utils.toast("Buffer has no file name", vim.log.levels.WARN, toast_opts)
    return
  end
  local path = vim.fn.fnamemodify(name, mods)
  vim.fn.setreg("+", path)
  G.utils.toast(path, nil, toast_opts)
end

vim.api.nvim_create_user_command("CopyAbsPath", function() copy_path(":p") end, {
  desc = "Copy absolute path for current buffer [User]",
})

vim.api.nvim_create_user_command("CopyRelPath", function() copy_path(":.") end, {
  desc = "Copy relative path for current buffer from Neovim's CWD [User]",
})
