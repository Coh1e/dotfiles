;;; init-code.el --- treesit、eglot、xref、flymake、diff-hl、外部终端跳板 -*- lexical-binding: t; -*-

;;; Commentary:
;; 读代码的主战场：原生 treesit（有语法才接管）、按需启动的 eglot、xref 引用查找
;; （优先 ripgrep）、flymake 行尾诊断、diff-hl 边缘变更标记，以及外部终端的跳板。
;; Emacs 里不管 git（review 在 GitHub 上做），也不给 eshell 加配置或键位。

;;; Code:

(eval-when-compile (require 'use-package))

;; 由 init.el 定义，编译期声明为动态变量。
(defvar my/var)

;;; ---- project.el ----

(with-no-warnings
  (setq project-list-file (expand-file-name "projects" my/var)
        project-vc-extra-root-markers '("package.json" "pyproject.toml"
                                        "Cargo.toml" "go.mod" "CMakeLists.txt")))

;;; ---- treesit：语法可用才接管，否则保持传统 major mode ----

(with-no-warnings
  (setq treesit-font-lock-level 4)
  (setq treesit-language-source-alist
        '((bash "https://github.com/tree-sitter/tree-sitter-bash")
          (c "https://github.com/tree-sitter/tree-sitter-c")
          (cpp "https://github.com/tree-sitter/tree-sitter-cpp")
          (css "https://github.com/tree-sitter/tree-sitter-css")
          (go "https://github.com/tree-sitter/tree-sitter-go")
          (html "https://github.com/tree-sitter/tree-sitter-html")
          (javascript "https://github.com/tree-sitter/tree-sitter-javascript")
          (json "https://github.com/tree-sitter/tree-sitter-json")
          (python "https://github.com/tree-sitter/tree-sitter-python")
          (rust "https://github.com/tree-sitter/tree-sitter-rust")
          (toml "https://github.com/tree-sitter-grammars/tree-sitter-toml")
          (tsx "https://github.com/tree-sitter/tree-sitter-typescript" "master" "tsx/src")
          (typescript "https://github.com/tree-sitter/tree-sitter-typescript" "master" "typescript/src")
          (yaml "https://github.com/tree-sitter-grammars/tree-sitter-yaml"))))

(defconst my/treesit-remaps
  '((c-mode c-ts-mode c)
    (c++-mode c++-ts-mode cpp)
    (java-mode java-ts-mode java)
    (js-mode js-ts-mode javascript)
    (python-mode python-ts-mode python)
    (ruby-mode ruby-ts-mode ruby)
    (sh-mode bash-ts-mode bash)
    (css-mode css-ts-mode css)
    (html-mode html-ts-mode html)
    (conf-toml-mode toml-ts-mode toml))
  "传统 major mode → treesit major mode → 语法名。")

(defun my/treesit-refresh-remap ()
  "把语法已就绪的 treesit 模式挂进 `major-mode-remap-alist'。

本机没装 C 编译器/语法时结果为空，UI 完全保持传统 major mode；装好语法后
执行一次 M-x my/treesit-refresh-remap 即可热生效。"
  (interactive)
  (when (and (fboundp 'treesit-available-p) (treesit-available-p))
    (require 'treesit)
    (let (pairs)
      (dolist (row my/treesit-remaps)
        (let ((legacy (nth 0 row))
              (ts (nth 1 row))
              (language (nth 2 row)))
          (when (and (fboundp legacy) (fboundp ts)
                     (treesit-language-available-p language))
            (push (cons legacy ts) pairs))))
      (setq major-mode-remap-alist pairs)
      (when (called-interactively-p 'interactive)
        (message "treesit 接管：%s" (if pairs pairs "（本机还没有可用的语法）"))))))

(my/treesit-refresh-remap)

;;; ---- eglot：按需启动，不自动接管每个 prog buffer ----

(use-package eglot
  :ensure nil
  :defer t
  :commands (eglot eglot-shutdown eglot-reconnect
                    eglot-code-actions eglot-rename eglot-format-buffer)
  :init (setq eglot-autoshutdown t)
  :config
  (when (boundp 'eglot-sync-connect)
    (setq eglot-sync-connect 0)))

;;; ---- xref：优先用 ripgrep 做引用查找 ----

(setq xref-auto-jump-to-first-xref t)
;; xref 是懒加载的，必须等它真正加载后再设置搜索后端（否则 boundp 为 nil）。
(with-eval-after-load 'xref
  (when (executable-find "rg")
    (setq xref-search-program 'ripgrep)))

;;; ---- flymake：代码区诊断，行尾显示 ----

(add-hook 'prog-mode-hook #'flymake-mode)
(setq flymake-no-changes-timeout 0.5
      flymake-show-diagnostics-at-end-of-line t)

;;; ---- diff-hl：边缘变更标记（]c / [c 跳转，预览/回滚走 M-x diff-hl-*） ----

(use-package diff-hl
  :ensure t
  :defer t
  :hook (prog-mode . diff-hl-mode)
  :config (setq diff-hl-draw-borders nil
                diff-hl-show-staged-changes nil))

;;; ---- 一次性命令的输出：进底部侧窗，q 关闭 ----

;; M-& / M-! 默认会在主窗里劈一刀并占着不走。收进底部 side window（12 行、固定高度），
;; 用 q 关掉即可——这是「不用 Emacs 内建 shell，但也不让输出打乱布局」的最小规则。
(add-to-list 'display-buffer-alist
             '("\\*\\(?:Async Shell Command\\|Shell Command Output\\)\\*"
               (display-buffer-in-side-window)
               (side . bottom)
               (slot . 0)
               (window-height . 12)
               (preserve-size . (nil . t))
               (window-parameters . ((no-other-window . t)))))

;; shell-command-mode 定义在 shell.el 里（Emacs 29 没有这个模式），等 shell.el 加载再挂 q；
;; boundp 检查保证老版本上只是不挂 q，不会在加载期报错。
(with-eval-after-load 'shell
  (when (boundp 'shell-command-mode-map)
    (keymap-set shell-command-mode-map "q" #'quit-window)))

;;; ---- 外部终端跳板（不绑键位，M-x 调） ----

(defun my/project-or-file-directory ()
  "当前项目根目录；不在项目里时退回当前文件所在目录，再退回 `default-directory'。"
  (or (ignore-errors (project-root (project-current)))
      (and buffer-file-name (file-name-directory buffer-file-name))
      default-directory))

(defun my/open-terminal-here ()
  "在外部终端里打开当前项目根目录（没有项目就用当前文件目录）。

eshell 保持原生态（`M-x eshell' 仍可用），这里只解决「外部终端还得手动 cd」这一个摩擦。
Windows 优先调 Windows Terminal；找不到时退回 PowerShell。"
  (interactive)
  (let* ((dir (my/project-or-file-directory))
         (wt (executable-find "wt"))
         (pwsh (executable-find "pwsh")))
    (cond
     (wt (start-process "my-terminal" nil wt "-d" dir))
     (pwsh (start-process "my-terminal" nil pwsh
                          "-NoExit" "-Command"
                          (format "Set-Location -LiteralPath '%s'" dir)))
     (t (user-error "没有找到 Windows Terminal 或 PowerShell")))
    (message "已在外部终端打开：%s" (abbreviate-file-name dir))))

;;; init-code.el ends here
