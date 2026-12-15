local mason_cfg = { max_concurrent_installers = 10 }
require("mason").setup(mason_cfg)
require("mason-lspconfig").setup()

do
  --- @type vim.diagnostic.Opts
  local diagnostic_config = {
    virtual_text = true,
  }

  vim.diagnostic.config(diagnostic_config)

  vim.keymap.set("n", "<Leader>le", function()
    if diagnostic_config.virtual_lines then
      diagnostic_config = {
        virtual_text = true,
        virtual_lines = false,
      }
    else
      diagnostic_config = {
        virtual_text = false,
        virtual_lines = true,
      }
    end
    vim.diagnostic.config(diagnostic_config)
  end, { desc = "Toggle error virtual lines [LSP]" })
end

do
  -- LSP floats set concealcursor = "", which reveals raw markdown (code
  -- fences, escapes) on the cursor line. Keep it concealed in normal mode.
  local open_floating_preview = vim.lsp.util.open_floating_preview
  ---@diagnostic disable-next-line: duplicate-set-field
  vim.lsp.util.open_floating_preview = function(...)
    local bufnr, winnr = open_floating_preview(...)
    vim.wo[winnr][0].concealcursor = "nc"
    return bufnr, winnr
  end
end

do
  -- vim.lsp.enable only skips buffers with a 'buftype', but Diffview's INDEX
  -- side (`diffview:///…/.git/:0:/path`) is a normal buffer so `:w` can stage
  -- it. Servers attached there report bogus errors for the old contents, so
  -- never start or attach a client on a buffer named by a non-file URI.
  -- `attach = false` starts a client without touching the buffer, and callers
  -- rely on getting its id back: vim.pack asserts on it while its
  -- `nvim-pack://confirm` buffer is current.
  local start = vim.lsp.start
  ---@diagnostic disable-next-line: duplicate-set-field
  vim.lsp.start = function(config, opts)
    if opts and opts.attach == false then return start(config, opts) end
    local bufnr = opts and opts.bufnr or 0
    local name = vim.api.nvim_buf_get_name(bufnr)
    if name:match("^%a[%w+.-]*://") and not name:match("^file://") then return end
    return start(config, opts)
  end
end

local function toggle_codelens_fn()
  local open = false
  return function ()
    vim.lsp.codelens.enable(not open)
    open = not open
  end
end

local function format()
  -- "fallback" only kicks in for filetypes with no conform formatter, so stylua
  -- and biome/prettier still win where they're configured; rust, zig etc. get
  -- formatted by their language server instead of silently doing nothing.
  local conform = require("conform")
  local buf = vim.api.nvim_get_current_buf()
  local names = vim.tbl_map(function(f) return f.name end, conform.list_formatters_to_run(buf))
  local uses_lsp = #names == 0
  local by = uses_lsp and "LSP" or table.concat(names, ", ")
  local toast_opts = { annote = "Format", key = "format" }
  conform.format({ bufnr = buf, async = true, lsp_format = "fallback" }, function(err, did_edit)
    -- Servers answer `null` when there is nothing to change (rust-analyzer
    -- does; the spec allows `TextEdit[] | null`), which conform reports as
    -- this error.
    if err == "No result returned from LSP formatter" then
      err, did_edit = nil, false
    end
    if err then
      -- conform notifies CLI formatter errors itself, but passes LSP ones
      -- (and "no formatter at all") straight to this callback.
      if uses_lsp then G.utils.toast(err, vim.log.levels.WARN, toast_opts) end
      return
    end
    local msg = did_edit and ("Formatted with " .. by) or ("Already formatted (" .. by .. ")")
    G.utils.toast(msg, nil, toast_opts)
  end)
end
vim.keymap.set({ "n", "v" }, "<Leader>lf", format, { desc = "Format [LSP], [Conform]" })

local function on_attach(client, buffer)
  -- Stop nvim from requesting document colors from this server — it paints
  -- hex strings with LspDocumentColor_* highlights; mini.hipatterns handles
  -- them instead.
  client.server_capabilities.colorProvider = nil

  local function set(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = buffer, desc = desc })
  end
  local function definition()
    vim.api.nvim_create_autocmd("CursorMoved", {
      once = true,
      callback = function() require("utils").center_move()() end,
      desc = "Center move after async lsp definition jump",
    })
    -- ts_ls returns both the class declaration and its constructor for a
    -- class; dedupe by filename (earliest line wins) so we jump straight
    -- to the class instead of getting a quickfix list.
    vim.lsp.buf.definition({
      on_list = function(list)
        local seen = {}
        local items = {}
        for _, item in ipairs(list.items) do
          local prev = seen[item.filename]
          if not prev then
            seen[item.filename] = #items + 1
            table.insert(items, item)
          elseif item.lnum < items[prev].lnum then
            items[prev] = item
          end
        end
        if #items == 1 then
          vim.cmd.normal({ "m'", bang = true })
          local item = items[1]
          vim.cmd.edit(vim.fn.fnameescape(item.filename))
          vim.api.nvim_win_set_cursor(0, { item.lnum, item.col - 1 })
        else
          vim.fn.setqflist({}, " ", { title = list.title, items = items })
          vim.cmd("botright copen")
        end
      end,
    })
  end

  set("n", "gd", definition, "Go to definition [LSP]")
  set(
    "n",
    "<S-k>",
    function() vim.lsp.buf.hover() end,
    "Hover documentation [LSP]"
  )
  set(
    "i",
    "<C-k>",
    function() vim.lsp.buf.signature_help() end,
    "Hover signature help [LSP]"
  )
  set("n", "<Leader>lr", vim.lsp.buf.rename, "Rename variable [LSP]")
  set("n", "<Leader>la", vim.lsp.buf.code_action, "Show actions [LSP]")
  set("n", "<Leader>lcr", toggle_codelens_fn(), "Refresh codelens [LSP]")
  set(
    "n",
    "<Leader>lh",
    function() vim.diagnostic.open_float() end,
    "Open vim diagnostic window [LSP]"
  )
end

-- TypeScript 7 (the native compiler) ships no tsserver.js, so ts_ls can't use
-- it and falls back to its bundled TypeScript with a warning. Such projects get
-- TS 7's own `tsc --lsp` server instead, and ts_ls keeps every other project.
--
-- `tsc.js` is pure JS; the compiler itself is a native binary pulled in as a
-- per-platform optional dep. A project whose node_modules was installed inside
-- a Linux container therefore has a `node_modules/.bin/tsc` that dies on
-- `--version` here. lspconfig's tsc config falls back to a `tsc` on $PATH when
-- the project-local one can't answer `--version`, so mason installs one (see
-- mason_skip below) as the backstop for those projects.
--
-- The nearest `node_modules` isn't necessarily the one holding typescript: in a
-- monorepo each package can have its own (with just `.bin` or a tool cache)
-- while typescript sits in the workspace root's. So walk up the way Node
-- resolution does and judge the first `node_modules/typescript/lib` found.
local function native_ts(bufnr)
  local lib = vim.fs.find("node_modules/typescript/lib", {
    path = vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)),
    upward = true,
    type = "directory",
    follow = true, -- 0.13 stopped following symlinks by default
    limit = 1,
  })[1]
  if not lib then return false end
  return vim.uv.fs_stat(lib .. "/tsc.js") ~= nil
    and vim.uv.fs_stat(lib .. "/tsserver.js") == nil
end

--- Attach lspconfig's `name` server only to buffers where `want(bufnr)`. `cmd`
--- comes from the same resolved config as `root_dir`: tsc caches the binary it
--- picks in a module-local table that each config resolve loads afresh.
local function attach_if(name, want)
  local base = assert(vim.lsp.config[name], name .. ": no lspconfig config")
  local root_dir = base.root_dir
  assert(type(root_dir) == "function", name .. ": root_dir is not a function")
  return {
    cmd = base.cmd,
    root_dir = function(bufnr, on_dir)
      if want(bufnr) then root_dir(bufnr, on_dir) end
    end,
  }
end

local config = {
  -- gopls = {},
  rust_analyzer = {
    settings = {
      ["rust-analyzer"] = {
        -- Lint with clippy instead of the default `cargo check`. Slower and
        -- uses a separate build cache, but catches far more.
        check = { command = "clippy" },
        -- Check into target/rust-analyzer so the server and a terminal
        -- `cargo build` don't block each other on the cargo lock.
        cargo = { targetDir = true },
      },
    },
  },
  ts_ls = attach_if("ts_ls", function(bufnr) return not native_ts(bufnr) end),
  tsc = attach_if("tsc", native_ts),
  lua_ls = {
    on_init = function(client)
      -- Skip configuration if there is a luarc file in the project
      local path
      if client.workspace_folders then
        path = client.workspace_folders[1].name
        if
          path ~= vim.fn.stdpath("config")
          and (
            vim.uv.fs_stat(path .. "/.luarc.json")
            or vim.uv.fs_stat(path .. "/.luarc.jsonc")
          )
        then
          return
        end
      end

      local library = {
        vim.env.VIMRUNTIME,
        "${3rd}/luv/library",
        "${3rd}/busted/library",
      }
      -- Add plugins as library only if it's opened in neovim config dir.
      if path == vim.fn.stdpath("config") then
        vim.list_extend(library, vim.api.nvim_get_runtime_file("", true))
      end

      local nvim_config = {
        runtime = {
          version = "LuaJIT",
          -- Resolve `require("x")` only via `lua/x.lua` or `lua/x/init.lua`, like
          -- Neovim does. Without this, any file named `x.lua` matches, so
          -- `require("dap")` resolves to `lua/plugins/dap.lua` and loses its types.
          path = { "lua/?.lua", "lua/?/init.lua" },
          pathStrict = true,
        },
        workspace = {
          checkThirdParty = false,
          library = library,
        },
        completion = {
          keywordSnippet = "Disable",
          callSnippet = "Replace",
        },
        telemetry = { enable = false },
      }

      client.config.settings.Lua =
        vim.tbl_deep_extend("force", client.config.settings.Lua, nvim_config)
    end,
    on_attach = on_attach,
    settings = { Lua = {} },
  },
  -- cssls = {},
  -- tailwindcss = {},
  -- clangd = {},
  bashls = {},
  -- dockerls = {},
  -- docker_compose_language_service = {},
  -- zls = {},
  jsonls = {
    filetypes = { "json", "jsonc" },
    single_file_support = true,
  },
}

local default_config = {
  flags = { debounce_text_changes = 75 },
  on_attach = function(client, buffer) on_attach(client, buffer) end,
}

-- Servers that ship with their own toolchain and should not come from mason.
-- rust-analyzer is a rustup component, and ~/.cargo/bin/rust-analyzer is a shim
-- that resolves the toolchain per project (rust-toolchain.toml), so its
-- proc-macro server always matches the rustc in use.
local mason_skip = { rust_analyzer = true }

require("mason-tool-installer").setup({
  ensure_installed = vim.list_extend({
    -- "codelldb", -- debug adapter for Rust, see lua/plugins/dap.lua
    -- "prettierd",
    -- "stylua",
    -- "luacheck",
  }, vim.tbl_filter(function(name) return not mason_skip[name] end, vim.tbl_keys(config))),
})

vim.lsp.log.set_level("off")
vim.lsp.enable(vim.tbl_keys(config))
for server_name, server_config in pairs(config) do
  vim.lsp.config(server_name, vim.tbl_extend("force", default_config, server_config))
end

local function biome_or_prettier(bufnr)
  local found = vim.fs.find({ "biome.json", "biome.jsonc" }, {
    upward = true,
    path = vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)),
    stop = vim.uv.os_homedir(),
  })
  return #found > 0 and { "biome" } or { "prettierd" }
end

require("conform").setup({
  formatters_by_ft = {
    lua = { "stylua" },
    javascript = biome_or_prettier,
    typescript = biome_or_prettier,
    typescriptreact = biome_or_prettier,
    javascriptreact = biome_or_prettier,
    json = biome_or_prettier,
    xml = { "xmllint" },
  },
})
