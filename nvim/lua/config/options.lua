-- 选项：全部围绕「阅读」而不是「编辑」
local opt = vim.opt

-- 不写盘：没有 swap / backup，读代码时不会突然冒出提示
opt.swapfile = false
opt.backup = false
opt.writebackup = false
opt.undofile = false
opt.hidden = true -- 切 buffer 不用先存盘
opt.autoread = true -- 文件在外部被改（git checkout）时自动重新载入

-- 视觉：少一点噪音，多一点上下文
opt.number = true
opt.relativenumber = true -- 相对行号，d<N>j 这类跳转不用心算
opt.numberwidth = 3
opt.cursorline = true
opt.cursorlineopt = "number,line"
opt.signcolumn = "no" -- 没有 git sign / lint 标记，不需要这一列
opt.foldcolumn = "0"
opt.fillchars = { eob = " ", fold = " ", foldopen = "", foldsep = " ", foldclose = "" }
opt.termguicolors = true -- 只用 nvim 内置默认高亮，不装配色插件；画布跟终端（见 plugins.lua）
opt.scrolloff = 8 -- 光标上下永远留 8 行视野
opt.sidescrolloff = 8
opt.smoothscroll = true -- 支持时滚动更顺；不支持会被静默忽略
opt.wrap = false -- 代码不折行，长行看结构更重要
opt.linebreak = true -- 打开 wrap 后按词折行（配合 <leader>w）
opt.laststatus = 3 -- 全局单条状态栏
opt.splitkeep = "screen"
opt.splitright = true
opt.splitbelow = true
opt.pumheight = 15

-- 搜索
opt.ignorecase = true
opt.smartcase = true
opt.incsearch = true
opt.hlsearch = true
opt.grepprg = "rg --vimgrep --smart-case --no-heading --color=never"
opt.grepformat = "%f:%l:%c:%m"

-- 观感固定，避免不同项目因 modeline 抖动
opt.expandtab = true
opt.tabstop = 4
opt.softtabstop = 4
opt.shiftwidth = 4
opt.list = false
opt.listchars = { tab = "▸ ", trail = "·", nbsp = "␣", leadmultispace = "⋅⋅⋅ " }

-- 输入
opt.timeoutlen = 300
opt.updatetime = 300
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.jumpoptions = "view" -- 跳转后恢复折叠视图，读大文件很有用
opt.shortmess:append({ I = true, c = true, C = true })

-- 折叠默认全展开，需要时 zc / zM
opt.foldenable = true
opt.foldlevel = 99

-- 打开文件时把光标放回上次位置
vim.api.nvim_create_autocmd("BufReadPost", {
  callback = function(ev)
    local last = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if last[1] > 0 and last[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, last)
    end
  end,
})

-- 回到终端时刷新被外部改过的文件
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter" }, {
  command = "if mode() == 'n' | checktime | endif",
})

-- markdown / 文本按 wrap 读更舒服
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "text", "gitcommit", "help", "mail" },
  callback = function()
    vim.wo.wrap = true
    vim.wo.linebreak = true
    vim.wo.number = false
    vim.wo.relativenumber = false
  end,
})
