-- Buffer logger: `G.log(value)` appends `vim.inspect(value)` to a scratch
-- "Logger" buffer, `:LogOpen` shows it in a vertical split.

local log_bufnr

local function get_log_buffer()
  if log_bufnr and vim.api.nvim_buf_is_valid(log_bufnr) then
    return log_bufnr
  end
  log_bufnr = vim.api.nvim_create_buf(true, true)
  vim.api.nvim_buf_set_name(log_bufnr, "Logger")
  return log_bufnr
end

local function log(msg)
  local fn = function()
    local lines = vim.split(vim.inspect(msg), "\n", { plain = true })
    local buf = get_log_buffer()
    local line_count = vim.api.nvim_buf_line_count(buf)
    vim.api.nvim_buf_set_lines(buf, line_count, line_count, false, lines)
  end
  pcall(fn)
end

local function open_log()
  local buf = get_log_buffer()
  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, buf)
end

vim.api.nvim_create_user_command("LogOpen", open_log, { desc = "Open log buffer" })
G.log = log
G.open_log = open_log
