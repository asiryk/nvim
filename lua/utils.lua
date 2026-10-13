local utils = {}

function utils.get_buf_size_in_bytes(buf)
  local line_count = vim.api.nvim_buf_line_count(buf)
  return vim.api.nvim_buf_get_offset(buf, line_count)
end

-- Wrap given function (assumes that it's move)
-- and center the screen after calling it.
-- NOTE: the function shoud be synchrounous
function utils.center_move(fn)
  return function()
    if type(fn) == "function" then fn() end
    vim.cmd("norm! zz")
  end
end

-- Toast via fidget when it's loaded; plain vim.notify otherwise (e.g. when
-- Neovim runs as a manpager and plugins are skipped).
-- opts are fidget's notify options: `annote` labels the toast, and a shared
-- `key` replaces the previous toast in place instead of stacking a new one.
function utils.toast(msg, level, opts)
  local ok, fidget = pcall(require, "fidget")
  if ok then
    fidget.notify(msg, level, opts)
  else
    vim.notify(msg, level)
  end
end

function utils.read_file(filepath)
  local file = io.open(filepath, "r")
  if not file then error("Could not open query file: " .. filepath) end
  local str = file:read("*a") -- Read entire file
  file:close()
  return str
end

return utils
