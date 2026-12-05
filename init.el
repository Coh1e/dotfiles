;;; init.el --- 读 C/C++ 的最小配置 -*- lexical-binding: t; -*-

;; 判据见 SPEC.md §1：每一项保留都要能回答「原生为什么不够」。
;; 进度：Day 1（能读文件）。Day 2 是 evil，Day 3 是 rg 搜索，Day 4 是字体与中文。

;;; 扁平：关掉控件与打扰
(menu-bar-mode -1)
(tool-bar-mode -1)
(scroll-bar-mode -1)
(setq use-dialog-box nil
      use-file-dialog nil
      ring-bell-function #'ignore
      inhibit-startup-screen t)

(blink-cursor-mode -1)
(setq-default cursor-type 'box)

(when (fboundp 'context-menu-mode)
  (context-menu-mode -1))
(when (display-graphic-p)
  (tooltip-mode -1))

;;; 主题：内建 modus，去盒线
(load-theme 'modus-vivendi t)
(set-face-attribute 'mode-line nil :box nil :underline nil)
(set-face-attribute 'mode-line-inactive nil :box nil)

;;; 不在被 review 的仓库里留垃圾文件
(setq make-backup-files nil
      create-lockfiles nil
      auto-save-default nil)

;;; 启动目录；Customize 的写入隔离到 custom.el
(setq default-directory (expand-file-name "~/"))
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(load custom-file t t)

;;; C/C++：内建 CC Mode，bsd 缩进
(setq-default c-default-style "bsd")

;;; 首屏
(setq initial-scratch-message
      ";; C-x C-f 打开文件    M-x rgrep 搜代码    C-h 查用法\n;; 没有菜单、没有侧栏、没有 dashboard。\n")

;;; 启动耗时：一行汇报，够做「不回退」的对比
(add-hook 'emacs-startup-hook
          (lambda () (message "init: %s" (emacs-init-time))))

(provide 'init)
;;; init.el ends here
