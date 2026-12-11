-- 插件管理用 nvim 0.12 自带的 vim.pack，不额外引入 lazy.nvim 这类管理器。
-- 首次安装：:DotSync   （需要 tree-sitter CLI 才能编译 parser，见 README）
local M = {}

-- tree-sitter CLI 在 Windows 默认找 cl.exe(MSVC)；有 mingw 的 gcc 就用 gcc
if vim.fn.has("win32") == 1 and vim.env.CC == nil then
  vim.env.CC = "gcc"
end

local opt_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt")

M.specs = {
  { src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "main" },
  { src = "https://github.com/nvim-treesitter/nvim-treesitter-context" },
  { src = "https://github.com/ibhagwan/fzf-lua" },
}

-- 看代码常用到的语言，按需删减
M.parsers = {
  "bash",
  "c",
  "cpp",
  "css",
  "diff",
  "html",
  "javascript",
  "json",
  "lua",
  "markdown",
  "markdown_inline",
  "python",
  "query",
  "rust",
  "toml",
  "tsx",
  "typescript",
  "vim",
  "vimdoc",
  "yaml",
}

local function name_of(spec)
  return (vim.fs.basename(spec.src):gsub("%.git$", ""))
end

function M.path_of(spec)
  return vim.fs.joinpath(opt_dir, name_of(spec))
end

function M.has(spec_name)
  return vim.uv.fs_stat(vim.fs.joinpath(opt_dir, spec_name)) ~= nil
end

local function available(spec)
  return M.has(name_of(spec))
end

-- 只在插件已存在于磁盘时才加载，保证「还没 sync」的机器上启动零报错
function M.setup()
  local ready = vim.tbl_filter(available, M.specs)
  if #ready > 0 then
    vim.pack.add(ready, { confirm = false })
  end

  -- 配色跟着终端走：不设 colorscheme，语法高亮就是 nvim 内置默认（中性灰 + 少量
  -- 绿/青强调色，不跟任何配色方案打架）；这里只把画布交还给终端的 fg/bg，
  -- 免得 nvim 自己的底色和终端底色差一点点。想换再看 :colorscheme。
  vim.api.nvim_set_hl(0, "Normal", { fg = "NONE", bg = "NONE" })
  vim.api.nvim_set_hl(0, "NormalNC", { link = "Normal" })

  -- fzf-lua 推迟到第一次调用时才 require（省 ~18ms 启动），见 M.fzf()
end

M.fzf_opts = {
  winopts = { preview = { layout = "flex", vertical = "down:60%" } },
  files = { cwd_prompt = false },
}

-- 懒加载：第一次按 <leader>f / <leader>g 时才载入
function M.fzf()
  if not M.has("fzf-lua") then
    return nil
  end
  local fzf = require("fzf-lua")
  if not M._fzf_ready then
    fzf.setup(M.fzf_opts)
    M._fzf_ready = true
  end
  return fzf
end

-- 一次性安装/更新入口
function M.sync()
  vim.pack.add(M.specs, { confirm = false })
  local ok, ts = pcall(require, "nvim-treesitter")
  if ok then
    ts.install(M.parsers)
  else
    vim.notify("nvim-treesitter 未就绪，parser 稍后手动装：:lua require('config.plugins').sync()", vim.log.levels.WARN)
  end
end

vim.api.nvim_create_user_command("DotSync", function()
  M.sync()
end, { desc = "安装/更新 nvim 插件与 treesitter parser" })

vim.api.nvim_create_user_command("DotUpdate", function()
  vim.pack.update()
end, { desc = "更新已安装插件" })

return M
