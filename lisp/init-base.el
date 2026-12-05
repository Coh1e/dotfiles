;;; init-base.el --- 编码、自动重载、备份集中、基础编辑习惯 -*- lexical-binding: t; -*-

;;; Commentary:
;; 与 UI/插件无关的基础设置：UTF-8、集中备份与自动保存、自动重载外部变更、
;; 平滑滚动、以及少量「和 VS Code 手感接近」的编辑默认值。

;;; Code:

(eval-when-compile (require 'use-package))

;; 由 init.el 定义，编译期告知是动态变量。
(defvar my/var)
(defvar my/backup-dir)
(defvar my/autosave-dir)
(defvar recentf-exclude)

;;; ---- 编码与编辑默认值 ----

(prefer-coding-system 'utf-8)

(setq-default indent-tabs-mode nil
              tab-width 4
              fill-column 80
              require-final-newline t)
(setq sentence-end-double-space nil
      use-short-answers t
      kill-do-not-save-duplicates t
      create-lockfiles nil
      use-dialog-box nil
      uniquify-buffer-name-style 'forward
      split-width-threshold 120
      split-height-threshold 80)

;;; ---- 默认工作目录：无参数启动时落在 %USERPROFILE% ----

(defvar my/default-directory
  (file-name-as-directory
   (expand-file-name (if (eq system-type 'windows-nt)
                         (or (getenv "USERPROFILE") "~")
                       "~")))
  "默认工作目录；Windows 上就是 %USERPROFILE%。

无参数启动时它成为初始缓冲区的 `default-directory'，因此 `find-file'、
`dired'、启动首页和「没有项目也没有当前文件」时的侧边文件树都从主目录开始。
带文件启动时文件缓冲区仍使用文件自己的目录，不受影响。")

(setq default-directory my/default-directory)

;;; ---- 备份 / 自动保存 / 历史集中到 var/ ----

(defvar my/backup-dir (expand-file-name "backups/" my/var))
(defvar my/autosave-dir (expand-file-name "auto-save/" my/var))
(dolist (dir (list my/backup-dir my/autosave-dir
                   (expand-file-name "auto-save-list/" my/var)))
  (unless (file-exists-p dir)
    (make-directory dir t)))

(setq backup-directory-alist `(("." . ,my/backup-dir))
      auto-save-file-name-transforms
      `((".*" ,(concat (file-name-as-directory my/autosave-dir) "\\1") t))
      auto-save-list-file-prefix
      (expand-file-name "auto-save-list/.saves-" my/var))

(with-no-warnings
  (setq savehist-file (expand-file-name "history" my/var)
        savehist-additional-variables '(search-ring regexp-search-ring)
        save-place-file (expand-file-name "places" my/var)))
(savehist-mode 1)
(save-place-mode 1)

;; recentf 放到空闲时再启用，不占启动时间（recentf-exclude 也必须等库加载后再 add）。
(with-no-warnings
  (setq recentf-save-file (expand-file-name "recentf" my/var)
        recentf-max-saved-items 300
        recentf-max-menu-items 0))
(run-with-idle-timer 1 nil
                     (lambda ()
                       (require 'recentf)
                       (dolist (pattern '("/elpa/" "/eln-cache/" "/var/"))
                         (add-to-list 'recentf-exclude pattern))
                       (recentf-mode 1)))

;;; ---- 自动重载外部修改（git checkout / 别的编辑器改了文件） ----

(global-auto-revert-mode 1)
(with-no-warnings
  (setq global-auto-revert-non-file-buffers t
        auto-revert-verbose nil
        auto-revert-interval 2))

;;; ---- 滚动与鼠标 ----

(setq scroll-margin 3
      scroll-conservatively 101
      scroll-step 1
      scroll-preserve-screen-position t)
(when (display-graphic-p)
  (pixel-scroll-precision-mode 1))

;;; ---- 平台细节 ----

(when (eq system-type 'windows-nt)
  (with-no-warnings
    ;; browse-url 只在真正打开链接时才加载，这里只预置选择器符号。
    (setq browse-url-browser-function 'browse-url-default-windows-browser
          explicit-shell-file-name (or (executable-find "pwsh")
                                       (executable-find "powershell.exe")
                                       (executable-find "powershell")
                                       "cmd.exe"))))

;;; init-base.el ends here
