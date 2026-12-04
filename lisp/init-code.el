;;; init-code.el --- treesit、eglot、xref、flymake、diff-hl、magit、终端 -*- lexical-binding: t; -*-

;;; Commentary:
;; 读代码的主战场：原生 treesit（有语法才接管）、按需启动的 eglot、xref 引用查找
;; （优先 ripgrep）、flymake 行尾诊断、diff-hl 边缘变更标记、按需加载的 magit，
;; 以及底部可开关的 eshell。

;;; Code:

(eval-when-compile (require 'use-package))

;; 由 init.el 定义 / 由 eshell 提供，编译期声明为动态变量。
(defvar my/var)
(defvar eshell-buffer-name)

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

;;; ---- diff-hl：边缘变更标记（]c / [c 跳转，SPC d 前缀操作） ----

(use-package diff-hl
  :ensure t
  :defer t
  :hook (prog-mode . diff-hl-mode)
  :config (setq diff-hl-draw-borders nil
                diff-hl-show-staged-changes nil))

;;; ---- magit：严格按需加载 ----

(use-package magit
  :ensure t
  :defer t
  :commands (magit-status magit-log-current magit-file-dispatch magit-dispatch)
  :init (setq magit-auto-revert-mode nil))

;;; ---- 底部终端（eshell，内建） ----

(defun my/toggle-terminal ()
  "在底部 side window 打开或关闭 eshell。"
  (interactive)
  (let ((window (window-with-parameter 'my/terminal)))
    (if window
        (delete-window window)
      (require 'eshell)
      (let* ((default-directory (or (ignore-errors (project-root (project-current t)))
                                    default-directory))
             (buffer (get-buffer-create eshell-buffer-name)))
        (with-current-buffer buffer
          (unless (derived-mode-p 'eshell-mode)
            (eshell-mode)))
        (select-window
         (display-buffer-in-side-window
          buffer
          '((side . bottom) (slot . 0)
            (window-height . 16)
            (preserve-size . (nil . t))
            (window-parameters . ((my/terminal . t))))))))))

(add-hook 'shell-mode-hook #'ansi-color-for-comint-mode-on)

;;; init-code.el ends here
