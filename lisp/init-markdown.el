;;; init-markdown.el --- Markdown 阅读模式 / 源码模式 -*- lexical-binding: t; -*-

;;; Commentary:
;; 为「读大量 Markdown」优化：软换行、隐藏标记、窗口边距居中（目标正文 100 列）、
;; 标题字号缩放、consult 大纲跳转，以及一键在阅读 / 源码之间切换。
;; 不引入 olivetti 之类的额外包：居中用内建 window-margins 实现。

;;; Code:

(eval-when-compile (require 'use-package))
(require 'subr-x)
(require 'face-remap)

;; 这些来自 markdown-mode / evil，加载前先声明，避免编译期噪音。
(defvar markdown-mode-map)
(defvar markdown-hide-markup)
(declare-function markdown-toggle-markup-hiding "markdown-mode" (&optional arg))
(declare-function markdown-cycle "markdown-mode" (&optional arg))
(declare-function evil-define-key "evil-core" (state keymap key def &rest bindings))

(defvar-local my/markdown-focus nil
  "当前 buffer 是否处于阅读模式。")
(defvar-local my/markdown-scale 1.0
  "标题缩放系数。")
(defvar-local my/markdown-cookies nil
  "标题 face-remap 的 cookie 列表。")
(defvar my/markdown-focus-width 100
  "阅读模式的目标正文宽度（列）。")

(defconst my/markdown-base-heights '(1.6 1.4 1.25 1.15 1.08 1.0)
  "标题 1~6 的基准字高。")

(defvar my/markdown--updating-margins nil
  "防止边距刷新自我递归的动态标志。")

(defun my/markdown-apply-scale ()
  "按 `my/markdown-scale' 重新设置 markdown 标题字高（buffer-local、可逆）。"
  (dolist (cookie my/markdown-cookies)
    (ignore-errors (face-remap-remove-relative cookie)))
  (setq my/markdown-cookies nil)
  (dotimes (i 6)
    (let ((face (intern (format "markdown-header-face-%d" (1+ i))))
          (height (* my/markdown-scale (nth i my/markdown-base-heights))))
      (push (face-remap-add-relative face :height height) my/markdown-cookies))))

(defun my/markdown-adjust-scale (delta)
  "按 DELTA 调整标题缩放。"
  (setq my/markdown-scale (max 0.6 (min 2.0 (+ my/markdown-scale delta))))
  (my/markdown-apply-scale)
  (message "Markdown 标题缩放 ×%.2f" my/markdown-scale))

(defun my/markdown-scale-up ()
  "放大 Markdown 标题。"
  (interactive)
  (my/markdown-adjust-scale 0.05))

(defun my/markdown-scale-down ()
  "缩小 Markdown 标题。"
  (interactive)
  (my/markdown-adjust-scale -0.05))

(defun my/markdown-scale-reset ()
  "复位 Markdown 标题缩放。"
  (interactive)
  (setq my/markdown-scale 1.0)
  (my/markdown-apply-scale)
  (message "Markdown 标题缩放已复位"))

(defun my/markdown-margins ()
  "按目标正文宽度计算单侧边距（列）。"
  (max 0 (/ (- (window-width) my/markdown-focus-width) 2)))

(defun my/markdown-refresh-margins (window)
  "按阅读状态刷新 WINDOW 的边距。"
  (when (and (window-live-p window) (not my/markdown--updating-margins))
    (with-selected-window window
      (when (derived-mode-p 'markdown-mode)
        (let ((my/markdown--updating-margins t))
          (if my/markdown-focus
              (set-window-margins window (my/markdown-margins) (my/markdown-margins))
            (set-window-margins window 0 0)))))))

(add-hook 'window-buffer-change-functions #'my/markdown-refresh-margins)
(add-hook 'window-size-change-functions
          (lambda (frame)
            (dolist (window (window-list frame))
              (my/markdown-refresh-margins window))))

(defun my/markdown-focus-toggle ()
  "在阅读模式（居中 + 隐藏标记）与源码模式之间切换。"
  (interactive)
  (setq my/markdown-focus (not my/markdown-focus))
  (if my/markdown-focus
      (progn
        (unless (bound-and-true-p visual-line-mode)
          (visual-line-mode 1))
        (when (and (boundp 'markdown-hide-markup) (not markdown-hide-markup))
          (markdown-toggle-markup-hiding))
        (my/markdown-refresh-margins (selected-window))
        (message "Markdown 阅读模式：开（C-c m t 切回源码）"))
    (when (and (boundp 'markdown-hide-markup) markdown-hide-markup)
      (markdown-toggle-markup-hiding))
    (set-window-margins (selected-window) 0 0)
    (message "Markdown 阅读模式：关")))

(defun my/markdown-setup ()
  "Markdown 默认设置：软换行、按词换行、关闭行号、应用标题缩放。"
  (visual-line-mode 1)
  (setq-local truncate-lines nil
              word-wrap t
              fill-column 80
              evil-shift-width 2)
  (display-line-numbers-mode -1)
  (my/markdown-apply-scale))

(defvar my/markdown-map
  (define-keymap
    "t" '("切换阅读/源码" . my/markdown-focus-toggle)
    "o" '("大纲跳转" . consult-outline)
    "+" '("放大标题" . my/markdown-scale-up)
    "-" '("缩小标题" . my/markdown-scale-down)
    "0" '("复位标题" . my/markdown-scale-reset)))

(use-package markdown-mode
  :ensure t
  :mode ("\\.md\\'" "\\.markdown\\'" "\\.mdx\\'")
  :hook (markdown-mode . my/markdown-setup)
  :config
  (define-key markdown-mode-map (kbd "C-c m") my/markdown-map)
  (evil-define-key 'normal markdown-mode-map (kbd "TAB") #'markdown-cycle))

;;; init-markdown.el ends here
