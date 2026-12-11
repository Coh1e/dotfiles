-- 输入法自动切换：进 Normal / Visual 就切英文布局，进 Insert / 命令行就切回
-- **你进 Normal 之前用的那个输入法**（不是写死中文）。
--
-- 前置条件（一次性，Windows 设置里点）：
--   设置 → 时间和语言 → 语言和区域 →「中文(简体，中国)」→ 语言选项
--   → 添加键盘 → 英语(美国)
-- 布局 id 取 HKL 的低 16 位：0x0409 = 英语(美国)，0x0804 = 微软拼音/中文。
--
-- 为什么不走 IMM32：ImmSetConversionStatus 这类调用到不了 TSF 输入法（微软拼音），
-- 而且 Windows Terminal 下 IME 上下文属于 WindowsTerminal.exe，不在 nvim 进程里。
-- 唯一可「读回状态」的正路是给前台窗口发 WM_INPUTLANGCHANGEREQUEST —— 语言栏和
-- Win+Space 干的就是这件事。读回用 GetKeyboardLayout，所以状态一致时什么都不发，
-- 不会和手动切换打架。
--
-- 关掉：vim.g.ime_switch = 0（放在 init.lua 里 require 之前）。

if jit == nil or jit.os ~= "Windows" or vim.g.ime_switch == 0 then
  return
end

local ok, ffi = pcall(require, "ffi")
local user32
if ok then
  pcall(ffi.cdef, [[
    void   *GetForegroundWindow(void);
    unsigned long GetWindowThreadProcessId(void *hWnd, unsigned long *lpdwProcessId);
    void   *GetKeyboardLayout(unsigned long idThread);
    int     GetKeyboardLayoutList(int nBuff, void **lpList);
    int     GetClassNameW(void *hWnd, uint16_t *lpClassName, int nMaxCount);
    uintptr_t SendMessageTimeoutW(void *hWnd, unsigned int msg, uintptr_t wParam, void *lParam,
                                  unsigned int flags, unsigned int timeout, uintptr_t *result);
  ]])
  local loaded, lib = pcall(ffi.load, "user32")
  if not loaded then
    return
  end
  user32 = lib
end

if not user32 then
  return
end

local LAYOUT_EN      = 0x0409 -- 英语(美国)
local LAYOUT_ZH      = 0x0804 -- 中文(简体)
local WM_INPUTLANGCHANGEREQUEST = 0x0050

-- 只对「真的在敲字的终端窗口」动手：conhost 与 Windows Terminal 的顶层窗口。
-- 否则切到浏览器时触发 autocmd 会把别人的输入法一起改了。
local FOCUS_CLASS = {
  ConsoleWindowClass = true,
  CASCADIA_HOSTING_WINDOW_CLASS = true,
}

-- 这些模式回到「原来的输入法」：Insert / Replace 与命令行、:terminal。
-- 其余（Normal / Visual / Select / Terminal-Normal …）一律英文。
-- 想让 : 和 / 也用英文，把 c / cr / cv 从这里删掉即可。
local RESTORE_MODE = {
  i = true, ic = true, ix = true,
  R = true, Rc = true, Rx = true, Rv = true,
  c = true, cr = true, cv = true,
  t = true,
}

local function uptr(p)
  return tonumber(ffi.cast("uintptr_t", p))
end

local function fg_window()
  local hwnd = user32.GetForegroundWindow()
  if uptr(hwnd) == 0 then
    return nil
  end
  return hwnd
end

local function class_name(hwnd)
  local buf = ffi.new("uint16_t[128]")
  local n = tonumber(user32.GetClassNameW(hwnd, buf, 128))
  if n <= 0 then
    return nil
  end
  -- UTF-16LE buffer，窗口类名全 ASCII：取低字节即可
  local raw = ffi.string(ffi.cast("char *", buf), n * 2)
  local out = {}
  for i = 1, #raw, 2 do
    out[#out + 1] = raw:sub(i, i)
  end
  return table.concat(out)
end

-- 前台窗口当前用的布局 id（HKL 低 16 位），读不到返回 nil
local function current_layout()
  local hwnd = fg_window()
  if not hwnd then
    return nil
  end
  local tid = tonumber(user32.GetWindowThreadProcessId(hwnd, nil))
  if tid == 0 then
    return nil
  end
  local hkl = uptr(user32.GetKeyboardLayout(tid))
  if hkl == 0 then
    return nil
  end
  return hkl % 0x10000
end

-- 已安装布局里找 layout_id 对应的 HKL；只用「已安装」的，不做 LoadKeyboardLayout
-- （Load 会顺手把布局塞进输入法列表，属于看不见的副作用）。
local function installed_hkl(layout_id)
  local list = ffi.new("void *[32]")
  local n = tonumber(user32.GetKeyboardLayoutList(32, list))
  for i = 0, n - 1 do
    local p = uptr(list[i])
    if p % 0x10000 == layout_id then
      return p
    end
  end
  return nil
end

-- 装了的布局里挑一个非英文的（中文优先）；都没有就返回中文 id（到时切不动，无害）
local function fallback_native()
  local list = ffi.new("void *[32]")
  local n = tonumber(user32.GetKeyboardLayoutList(32, list))
  for i = 0, n - 1 do
    local p = uptr(list[i]) % 0x10000
    if p == LAYOUT_ZH then
      return p
    end
  end
  for i = 0, n - 1 do
    local p = uptr(list[i]) % 0x10000
    if p ~= LAYOUT_EN then
      return p
    end
  end
  return LAYOUT_ZH
end

-- 要英文但没装英文键盘 → nil（不动，保持原样）；要别的但没装 → 退到任意非英文布局
local function resolve(layout_id)
  if installed_hkl(layout_id) then
    return layout_id
  end
  if layout_id == LAYOUT_EN then
    return nil
  end
  return fallback_native()
end

-- 用 SendMessageTimeout 而不是 PostMessage：退出时（VimLeavePre）发完就 return，
-- 异步投递可能赶不上收尾，同步发（带超时）才可靠。
local SMTO_BLOCK = 0x0001
local SMTO_ABORTIFHUNG = 0x0002

local function switch_to(hwnd, layout_id)
  local hkl = installed_hkl(layout_id)
  if not hkl then
    return false
  end
  local res = user32.SendMessageTimeoutW(
    hwnd, WM_INPUTLANGCHANGEREQUEST, 0, ffi.cast("void *", hkl),
    SMTO_BLOCK + SMTO_ABORTIFHUNG, 200, nil)
  return uptr(res) ~= 0
end

local want_restore = false -- false = 英文；true = 切回原来那个输入法
local native_layout      -- 最近一次见到的「非英文」布局，也就是你要切回去的那个输入法
local original           -- 进 nvim 前的布局，退出时还原
local quitting = false

-- 只把非英文布局记为「原来那个」：在 insert 里临时 Win+Space 到英文，
-- 再按 Esc / i 不会被记住，下次进 insert 仍然回到中文。
local function remember(layout_id)
  if layout_id and layout_id ~= LAYOUT_EN then
    native_layout = layout_id
  end
end

-- 纯决策，不发消息：cur 是当前布局 id，返回目标布局 id（nil = 不动）
local function decide(cur)
  remember(cur)
  if want_restore then
    return resolve(native_layout or fallback_native())
  end
  return resolve(LAYOUT_EN)
end

local function apply()
  if quitting then
    return
  end
  local hwnd = fg_window()
  if not hwnd then
    return
  end
  local cls = class_name(hwnd)
  if not cls or not FOCUS_CLASS[cls] then
    return
  end
  local cur = current_layout()
  local target = decide(cur)
  if not target or cur == target then
    return
  end
  switch_to(hwnd, target)
end

local function wants_restore(mode)
  return RESTORE_MODE[mode] == true
end

local function queue()
  vim.schedule(apply)
end

-- 模式变化时只记「想要什么」，真正的窗口操作交给 apply() 在事件循环里做
local function on_mode(mode)
  want_restore = wants_restore(mode)
  queue()
end

vim.api.nvim_create_autocmd("ModeChanged", {
  pattern = "*",
  callback = function()
    on_mode((vim.v.event and vim.v.event.new_mode) or vim.fn.mode(1))
  end,
})

vim.api.nvim_create_autocmd({ "VimEnter", "VimResume", "FocusGained" }, {
  callback = function()
    local cur = current_layout()
    if not original then
      original = cur
    end
    remember(cur) -- 进 nvim 时用的是哪个中文布局，进 Insert 就回到那个
    want_restore = false
    queue()
  end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    quitting = true
    -- 退出后把输入法还给原来的状态，免得回到 cmd 里发现是英文
    local target = (original and original ~= LAYOUT_EN) and original or nil
    local hwnd = fg_window()
    if target and hwnd and FOCUS_CLASS[class_name(hwnd) or ""] then
      switch_to(hwnd, target)
    end
  end,
})

vim.api.nvim_create_user_command("ImeStatus", function()
  local hwnd = fg_window()
  print(string.format(
    "class=%s layout=0x%04x want=%s native=0x%04x enabled=%s",
    tostring(hwnd and class_name(hwnd)),
    current_layout() or 0,
    want_restore and "restore" or "en",
    native_layout or 0,
    tostring(vim.g.ime_switch ~= 0)
  ))
end, { desc = "Show focused-window input layout and the wanted one" })

-- 给 :lua 里手动排查用；不导出也不影响正常流程
return {
  enabled = true,
  apply = apply,
  current_layout = current_layout,
  decide = decide,
  on_mode = on_mode,
  wants_restore = wants_restore,
  state = function()
    return { want_restore = want_restore, native = native_layout, original = original }
  end,
  layouts = { en = LAYOUT_EN, zh = LAYOUT_ZH },
}
