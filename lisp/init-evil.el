;;; init-evil.el --- Evil 模态、evil-collection、jk、SPC Leader -*- lexical-binding: t; -*-

;;; Commentary:
;; Vim 模态是这套配置的主交互层：evil + evil-collection 统一 dired/magit/xref/flymake
;; 的键位；jk 自实现退出插入（不引入 evil-escape）；SPC Leader 对齐 VS Code 常用操作；
;; Windows 下进入普通模式自动关输入法，避免中文挡住 vim 命令。

;;; Code:

(eval-when-compile (require 'use-package))
;; 只在字节编译时加载 evil，避免源码加载时抢在下面的 setq 之前加载（会丢掉
;; evil-want-keybinding=nil 的设定）；运行时仍由 use-package 负责加载。
(eval-when-compile
  (when (bound-and-true-p byte-compile-current-file)
    (require 'evil nil t)))

;; evil 1.15 在 Emacs 31 上需要这个变量先存在（emacs-evil/evil#1983）。
(defvar evil-mode-buffers nil)
(defvar evil-state)

;; 由 init-ui.el 定义；首页通过 SPC h 打开。
(declare-function my/dashboard-show "init-ui" ())

;; 这些 defcustom 属于 evil，加载前先预置，编译器无需认识它们。
(with-no-warnings
  (setq evil-want-integration t
        evil-want-keybinding nil
        evil-undo-system 'undo-redo
        evil-respect-visual-line-mode t
        evil-shift-width 4))

(use-package evil
  :ensure t
  :config
  (evil-mode 1))

(use-package evil-collection
  :ensure t
  :after evil
  :config
  (evil-collection-init))

;;; ---- jk 退出插入模式（无延迟，不依赖 key-chord） ----

(defun my/evil-jk ()
  "插入状态下连按 jk 删掉这两个字符并回到普通模式。"
  (when (and (eq (bound-and-true-p evil-state) 'insert)
             (eq last-command-event ?k)
             (not (minibufferp))
             (not (derived-mode-p 'comint-mode 'term-mode 'eshell-mode 'shell-mode))
             (eq (char-before (1- (point))) ?j))
    (delete-char -2)
    (evil-normal-state)))

(add-hook 'post-self-insert-hook #'my/evil-jk)

;;; ---- Windows 输入法：普通模式自动切英文 ----

(defun my/ime-close-on-normal ()
  "进入普通模式时关闭 Windows 输入法（仅对当前窗口缓冲生效）。"
  (when (and (eq window-system 'w32)
             (fboundp 'w32-set-ime-open-status)
             (eq (current-buffer) (window-buffer (selected-window))))
    (ignore-errors (w32-set-ime-open-status nil))))

(add-hook 'evil-normal-state-entry-hook #'my/ime-close-on-normal)

;;; ---- SPC Leader ----

(defun my/find-file ()
  "在项目里找文件；当前不在项目里时退回普通 find-file。"
  (interactive)
  (if (project-current)
      (call-interactively #'project-find-file)
    (call-interactively #'find-file)))

(defvar my/diff-map
  (define-keymap
    "n" '("下一个差异块" . diff-hl-next-hunk)
    "p" '("上一个差异块" . diff-hl-previous-hunk)
    "h" '("预览当前差异块" . diff-hl-show-hunk)
    "r" '("回滚当前差异块" . diff-hl-revert-hunk)
    "s" '("暂存当前差异块" . diff-hl-stage-dwim)))

(defvar my/code-map
  (define-keymap
    "e" '("启动或关闭 LSP" . eglot)
    "a" '("代码动作" . eglot-code-actions)
    "r" '("重命名符号" . eglot-rename)
    "f" '("格式化当前文件" . eglot-format-buffer)
    "d" '("本文件诊断列表" . flymake-show-buffer-diagnostics)
    "n" '("下一处诊断" . flymake-goto-next-error)
    "p" '("上一处诊断" . flymake-goto-prev-error)
    "c" '("注释当前行/选区" . comment-line)))

(defvar my/leader-map
  (define-keymap
    "SPC" '("执行命令 M-x" . execute-extended-command)
    "f" '("项目内找文件" . my/find-file)
    "s" '("项目内全局搜索" . my/search-project)
    "b" '("切换缓冲区" . consult-buffer)
    "e" '("开关左侧文件树" . my/sidebar-toggle)
    "g" '("Git 状态 (magit)" . magit-status)
    "j" '("跳到定义" . xref-find-definitions)
    "r" '("查找引用" . xref-find-references)
    "l" '("跳到指定行" . consult-goto-line)
    "o" '("大纲 / 符号" . consult-outline)
    "d" (cons "差异块" my/diff-map)
    "c" (cons "代码 / LSP" my/code-map)
    "p" '("切换项目" . project-switch-project)
    "." '("最近打开的文件" . consult-recent-file)
    "h" '("回到启动首页" . my/dashboard-show)
    "k" '("关闭当前缓冲区" . kill-current-buffer)
    "t" '("开关底部终端" . my/toggle-terminal)
    "w" '("保存文件" . save-buffer)))

(evil-define-key '(normal visual) 'global (kbd "SPC") my/leader-map)

;; 差异块跳转：]c / [c（普通态），只在代码缓冲区里生效。
(with-eval-after-load 'diff-hl
  (evil-define-key 'normal prog-mode-map
    (kbd "]c") #'diff-hl-next-hunk
    (kbd "[c") #'diff-hl-previous-hunk))

;;; init-evil.el ends here
