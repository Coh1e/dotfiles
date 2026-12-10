-- 快捷键：只留读代码用得到的，全部带 desc 方便 <leader> 探索
local map = vim.keymap.set
local plugins = require("config.plugins")

-- 搜索高亮：看完随手清掉
map("n", "<Esc>", "<Cmd>nohlsearch<CR>", { desc = "清除搜索高亮" })

-- 翻页时保持光标居中，读长文件不丢视线
map("n", "<C-d>", "<C-d>zz", { desc = "下半页" })
map("n", "<C-u>", "<C-u>zz", { desc = "上半页" })
map("n", "n", "nzzzv", { desc = "下一个匹配(居中)" })
map("n", "N", "Nzzzv", { desc = "上一个匹配(居中)" })

-- buffer
map("n", "]b", "<Cmd>bnext<CR>", { desc = "下一个 buffer" })
map("n", "[b", "<Cmd>bprevious<CR>", { desc = "上一个 buffer" })
map("n", "<leader>q", "<Cmd>bwipeout<CR>", { desc = "关闭当前 buffer" })
map("n", "<leader>Q", function()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) and b ~= vim.api.nvim_get_current_buf() then
      vim.api.nvim_buf_delete(b, { force = false })
    end
  end
end, { desc = "关闭其它 buffer" })

-- 观感开关
map("n", "<leader>w", function()
  vim.wo.wrap = not vim.wo.wrap
  if vim.wo.wrap then
    vim.wo.linebreak = true
  end
end, { desc = "切换折行" })
map("n", "<leader>t", function()
  vim.opt.list = not vim.opt.list:get()
end, { desc = "切换空白字符显示" })
map("n", "<leader>n", function()
  vim.wo.relativenumber = not vim.wo.relativenumber
end, { desc = "切换相对行号" })

-- 没有 LSP 的「找定义 / 找引用」：rg -> quickfix，够用于读代码
local function rg_into_qf(pattern, extra_args)
  if pattern == "" then
    return
  end
  local cmd = { "rg", "--vimgrep", "--smart-case", "--no-heading", "--color=never", "--max-columns=300" }
  vim.list_extend(cmd, extra_args or {})
  vim.list_extend(cmd, { "--", pattern, "." })
  local res = vim.system(cmd, { text = true }):wait()
  local items = {}
  for line in (res.stdout or ""):gmatch("[^\r\n]+") do
    local file, lnum, col, text = line:match("^(.-):(%d+):(%d+):(.*)$")
    if file then
      items[#items + 1] = { filename = file, lnum = tonumber(lnum), col = tonumber(col), text = text }
    end
  end
  vim.fn.setqflist(items, "r")
  vim.fn.setqflist({}, "a", { title = ("rg: %s"):format(pattern) })
  if #items == 0 then
    vim.notify(("没有找到：%s"):format(pattern), vim.log.levels.INFO)
    return
  end
  vim.cmd.copen()
end

map("n", "<leader>s", function()
  rg_into_qf(vim.fn.expand("<cword>"))
end, { desc = "全项目搜当前词 (rg)" })

map("n", "<leader>S", function()
  rg_into_qf(vim.fn.input("rg: "))
end, { desc = "全项目搜任意模式 (rg)" })

-- 文件 / buffer 选择：装了 fzf-lua 就用它，否则退化到内置
local function picker(name, fallback)
  return function()
    local fzf = plugins.fzf()
    if fzf then
      if name == "files" then
        fzf.files()
      else
        fzf.buffers()
      end
    else
      fallback()
    end
  end
end

map("n", "<leader>f", picker("files", function()
  local f = vim.fn.input("文件: ", "", "file")
  if f ~= "" then
    vim.cmd.edit(vim.fn.fnameescape(f))
  end
end), { desc = "打开文件" })

map("n", "<leader>b", picker("buffers", function()
  vim.cmd.buffers()
end), { desc = "切换 buffer" })

map("n", "<leader>g", function()
  local fzf = plugins.fzf()
  if fzf then
    fzf.live_grep()
  else
    rg_into_qf(vim.fn.input("rg: "))
  end
end, { desc = "实时 grep" })

map("n", "<leader>o", function()
  require("config.treesitter").outline()
end, { desc = "大纲 (treesitter)" })

-- 用系统程序打开光标下的链接/文件
map("n", "gx", function()
  local target = vim.fn.expand("<cfile>")
  if target ~= "" then
    vim.ui.open(target)
  end
end, { desc = "用外部程序打开" })
