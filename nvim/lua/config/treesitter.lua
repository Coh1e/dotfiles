-- treesitter：只负责「更好的高亮 + 折叠 + 顶部 sticky 上下文 + 大纲」。
-- 没有装 parser 时安静退回原生 syntax，不报错。
local M = {}

local MAX_TS_BYTES = 1024 * 1024 -- 超过 1MB 的生成文件/压缩文件不值得用 treesitter
local MAX_OUTLINE_LINES = 20000

-- highlights 查询里语义比较稳定的 capture，用来做「无插件大纲」
local OUTLINE_CAPTURES = {
  ["function"] = true,
  ["function.method"] = true,
  ["function.definition"] = true,
  ["type"] = true,
  ["type.class"] = true,
  ["type.struct"] = true,
  ["type.enum"] = true,
  ["type.interface"] = true,
  ["module"] = true,
  ["namespace"] = true,
}

local function try_highlight(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name ~= "" and vim.fn.getfsize(name) > MAX_TS_BYTES then
    return false
  end
  local ok = pcall(vim.treesitter.start, buf)
  if not ok then
    -- 没有 parser：退回原生 syntax，并把窗口残留的 treesitter 折叠表达式清掉
    if vim.wo.foldexpr == "v:lua.vim.treesitter.foldexpr()" then
      vim.wo.foldmethod = "manual"
      vim.wo.foldexpr = "0"
    end
    return false
  end
  vim.wo.foldmethod = "expr"
  vim.wo.foldlevel = 99 -- 默认展开：先看结构全貌，需要时 zc
  vim.wo.foldcolumn = "0"
  pcall(function()
    vim.wo.foldexpr = "v:lua.vim.treesitter.foldexpr()"
  end)
  return true
end

function M.setup()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("dotfiles_treesitter", { clear = true }),
    callback = function(ev)
      try_highlight(ev.buf)
    end,
  })

  -- 滚到函数体深处时把所在函数签名钉在顶部，读长函数不用回翻
  if pcall(require, "treesitter-context") then
    require("treesitter-context").setup({
      max_lines = 3,
      min_window_height = 20,
      multiline_threshold = 8,
      mode = "cursor",
      separator = nil,
    })
  end
end

-- 把当前 buffer 的函数/类型/模块位置收集进 quickfix，当只读大纲用
function M.outline()
  local buf = vim.api.nvim_get_current_buf()
  if vim.api.nvim_buf_line_count(buf) > MAX_OUTLINE_LINES then
    vim.notify("文件太大，跳过大纲", vim.log.levels.WARN)
    return
  end

  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    vim.notify("当前文件没有 treesitter parser（先 :DotSync）", vim.log.levels.WARN)
    return
  end

  local query = vim.treesitter.query.get(parser:lang(), "highlights")
  if not query then
    vim.notify("缺少 highlights 查询", vim.log.levels.WARN)
    return
  end

  local root = parser:parse()[1]:root()
  -- C 系里 @type 会命中 unsigned/int 这类关键字，大纲里是噪音
  local noisy = {
    unsigned = true, signed = true, int = true, char = true, long = true, short = true,
    float = true, double = true, void = true, bool = true, _Bool = true,
    struct = true, enum = true, union = true, static = true, const = true,
  }
  local items, taken = {}, {}
  for id, node in query:iter_captures(root, buf, 0, -1) do
    local capture = query.captures[id]
    local row, col = node:start()
    if OUTLINE_CAPTURES[capture] and not taken[row] then
      local text = vim.treesitter.get_node_text(node, buf):gsub("%s+", " ")
      if not noisy[text] then
        taken[row] = true
        items[#items + 1] = {
          bufnr = buf,
          lnum = row + 1,
          col = col + 1,
          text = text:sub(1, 120),
          kind = capture,
        }
      end
    end
  end

  if #items == 0 then
    vim.notify("没有找到可展示的结构", vim.log.levels.INFO)
    return
  end

  vim.fn.setqflist(items, "r")
  vim.fn.setqflist({}, "a", { title = "outline: " .. vim.fs.basename(vim.api.nvim_buf_get_name(buf)) })
  vim.cmd.copen()
end

return M
