;;; init-ui.el --- 主题、字体、mode-line、tab-line、行号、dired 侧栏 -*- lexical-binding: t; -*-

;;; Commentary:
;; 视觉层全部用内建能力：modus-vivendi 主题、极简 mode-line、窗口级 tab-line、
;; 代码区行号，以及一个零插件、28 列宽、可一键开关的 dired 侧边文件树。

;;; Code:

(eval-when-compile (require 'use-package))
(require 'seq)
(require 'subr-x)
(require 'dired)
(require 'tab-line)
(require 'display-line-numbers)

;;; ---- 主题 ----

(with-no-warnings
  (setq modus-themes-italic-constructs t
        modus-themes-bold-constructs t
        modus-themes-mixed-fonts t))
(condition-case nil
    (load-theme 'modus-vivendi t)
  (error (ignore-errors (load-theme 'tango-dark t))))

;; modus 的 fringe 比背景亮一档，在纯黑窗口边缘会形成一条灰带；
;; 统一成背景色，分隔线收到 1px，尽量贴近 VS Code 的低噪点。
(set-face-attribute 'fringe nil
                    :background (face-attribute 'default :background))
(setq window-divider-default-right-width 1
      window-divider-default-bottom-width 1)

;;; ---- 字体（只有 GUI 才处理；终端保持默认） ----

(defun my/first-font (families)
  "按顺序返回 FAMILIES 里第一个已安装的字族名，都没有时返回 nil。"
  (when (display-graphic-p)
    (condition-case nil
        (seq-find (lambda (family) (find-font (font-spec :family family))) families)
      (error nil))))

(defvar my/mono-font
  (my/first-font '("Cascadia Code" "JetBrains Mono" "Consolas" "DejaVu Sans Mono"))
  "等宽字族；init-ui 加载时探测一次。")

(defun my/apply-fonts (&rest _)
  "设置等宽/比例字体与中文回退；建帧时可重复调用。"
  (when (display-graphic-p)
    (when my/mono-font
      (set-face-attribute 'default nil
                          :family my/mono-font
                          :height (if (eq system-type 'windows-nt) 120 140))
      (set-face-attribute 'fixed-pitch nil :family my/mono-font))
    (when (my/first-font '("Segoe UI"))
      (set-face-attribute 'variable-pitch nil :family "Segoe UI"))
    (let ((cjk (my/first-font '("Microsoft YaHei" "Sarasa Mono SC" "Noto Sans CJK SC"))))
      (when cjk
        (dolist (script '(han (#x3000 . #x303f) (#xff01 . #xff60)))
          (ignore-errors (set-fontset-font t script (font-spec :family cjk))))))))

(my/apply-fonts)
(add-hook 'after-make-frame-functions #'my/apply-fonts)

;;; ---- 极简 mode-line：状态 / 修改标记 / 文件名 / 行列 / Git 分支 / 主模式 ----

(defun my/mode-line-evil ()
  "Evil 状态；没启用 evil 或处于 minibuffer 时返回空串。"
  (if (and (boundp 'evil-state) evil-state (not (minibufferp)))
      (propertize (format " %s " (upcase (symbol-name evil-state)))
                  'face 'mode-line-emphasis)
    ""))

(defun my/mode-line-modified ()
  (propertize (if (buffer-modified-p) "+" "-") 'face 'mode-line-emphasis))

(defun my/mode-line-file ()
  (propertize (format " %s " (buffer-name)) 'face 'bold))

(defun my/mode-line-branch ()
  "把 `vc-mode' 的 \" Git:main\" 整形为 \"[main] \"，非 Git 缓冲返回空串。"
  (when (and (boundp 'vc-mode) (stringp vc-mode))
    (let ((name (string-trim
                 (replace-regexp-in-string
                  "\\`[[:space:]]*Git[[:space:]:]+" ""
                  (substring-no-properties vc-mode)))))
      (unless (string-empty-p name)
        (concat "[" name "] ")))))

(defun my/mode-line-major-mode ()
  (let ((name (format-mode-line mode-name)))
    (if (string-empty-p name) "" (concat " " name))))

(setq-default mode-line-format
              '((:eval (my/mode-line-evil))
                " "
                (:eval (my/mode-line-modified))
                " "
                (:eval (my/mode-line-file))
                " %l:%c "
                (:eval (my/mode-line-branch))
                (:eval (my/mode-line-major-mode))))

;;; ---- 顶部标签页 ----

(setq tab-line-tabs-function #'tab-line-tabs-window-buffers
      tab-line-tab-name-function #'tab-line-tab-name-truncated-buffer
      tab-line-new-button-show nil
      tab-line-close-button-show nil
      tab-line-exclude-modes '(dired-mode my/sidebar-mode comint-mode shell-mode eshell-mode))
(global-tab-line-mode 1)
(keymap-global-set "C-<tab>" #'tab-line-switch-to-next-tab)
(keymap-global-set "C-S-<tab>" #'tab-line-switch-to-prev-tab)

;;; ---- 行号：代码开，Markdown/终端关 ----

(setq display-line-numbers-type t)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(dolist (hook '(markdown-mode-hook comint-mode-hook shell-mode-hook
                eshell-mode-hook term-mode-hook))
  (add-hook hook (lambda () (display-line-numbers-mode -1))))

;;; ---- 左侧 dired 文件树（28 列，零插件） ----

(defvar my/sidebar-width 28
  "左侧文件树宽度（列）。")

(define-derived-mode my/sidebar-mode dired-mode "Sidebar"
  "在左侧固定宽度侧窗里浏览目录的 dired。")

(defun my/sidebar-show (directory &optional file)
  "在左侧侧窗显示 DIRECTORY；FILE 非空时把光标定位到它。"
  (let* ((dir (file-name-as-directory (expand-file-name directory)))
         (buffer (dired-noselect dir)))
    (require 'dired-x)                  ; dired-omit-mode 首次用到才加载
    (with-current-buffer buffer
      (unless (derived-mode-p 'my/sidebar-mode)
        (my/sidebar-mode))
      (setq-local dired-omit-files "^\\.?#\\|^\\.[^.]\\|^.*\\.bak-")
      (dired-omit-mode 1)
      (dired-hide-details-mode 1)
      (setq-local window-size-fixed 'width))
    (select-window
     (display-buffer-in-side-window
      buffer
      `((side . left) (slot . 0)
        (window-width . ,my/sidebar-width)
        (preserve-size . (t . nil))
        (window-parameters . ((my/sidebar . t) (no-other-window . t))))))
    (when (and file (file-exists-p file))
      (ignore-errors (dired-goto-file file)))))

(defun my/sidebar-toggle ()
  "打开或关闭左侧文件树。"
  (interactive)
  (let ((window (window-with-parameter 'my/sidebar)))
    (if window
        (delete-window window)
      (let* ((file buffer-file-name)
             (root (or (and file (file-name-directory file))
                       (ignore-errors (locate-dominating-file default-directory ".git"))
                       default-directory)))
        (my/sidebar-show root file)
        (message "文件树：%s（RET 打开文件，h 返回上级，q/SPC e 关闭）"
                 (abbreviate-file-name root))))))

(defun my/sidebar-open ()
  "在正文窗口打开当前行的文件；目录条目则留在侧栏里展开。"
  (interactive)
  (let ((file (dired-get-file-for-visit)))
    (if (file-directory-p file)
        (my/sidebar-show file)
      (let ((target (or (get-mru-window nil nil t) (selected-window))))
        (with-selected-window target
          (find-file file))))))

(defun my/sidebar-up ()
  "回到上级目录，光标停在刚离开的子目录上。"
  (interactive)
  (let* ((directory (dired-current-directory))
         (parent (file-name-parent-directory directory)))
    (when (and parent (not (string-equal-ignore-case parent directory)))
      (my/sidebar-show parent (directory-file-name directory)))))

(define-key my/sidebar-mode-map [remap dired-find-file] #'my/sidebar-open)
(define-key my/sidebar-mode-map [remap dired-up-directory] #'my/sidebar-up)
(define-key my/sidebar-mode-map [remap quit-window] #'my/sidebar-toggle)

;; keymap-global-set 会做 key-valid-p 校验，而 super 修饰键只在 GUI 上有意义；
;; 这里直接用 define-key，终端下也安全（Windows 上优先用 SPC e）。
(define-key (current-global-map) (kbd "s-B") #'my/sidebar-toggle)

;; dired 本身的行为：跟随当前目录、复制/删除递归确认、Windows 用 -al。
(setq dired-dwim-target t
      dired-recursive-copies 'always
      dired-recursive-deletes 'always
      dired-listing-switches (if (eq system-type 'windows-nt) "-al" "-alh"))
(when (boundp 'dired-kill-when-opening-new-dired-buffer)
  (setq dired-kill-when-opening-new-dired-buffer nil))

;;; init-ui.el ends here
