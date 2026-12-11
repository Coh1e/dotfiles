-- 只读代码用的最小配置：目标是「开得快、看得清、跳得准」。
-- 不做 LSP / 补全 / 格式化 / lint，这些对读代码只增加启动开销和噪音。
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("config.options")
require("config.plugins").setup() -- 插件没装时静默降级到原生能力
require("config.keys")
require("config.treesitter").setup()
require("config.ime") -- 按模式切输入法布局（Windows）
