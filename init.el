;;; init.el --- 读 C/C++ 的最小配置 -*- lexical-binding: t; -*-

;; 判据见 SPEC.md §1：每一项保留都要能回答「原生为什么不够」。
;; 进度：Day 1 视觉与 C/C++，Day 2 evil，Day 3 rg 搜索，Day 4 字体与中文。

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

;;; 字体：中文回退 Microsoft YaHei（等宽字体在 early-init.el 里随首帧一起定）
(when (display-graphic-p)
  (dolist (charset '(han cjk-misc))
    (set-fontset-font t charset "Microsoft YaHei")))

;;; 不在被 review 的仓库里留垃圾文件
(setq make-backup-files nil
      create-lockfiles nil
      auto-save-default nil)

;;; 启动目录；Customize 的写入隔离到 custom.el
(setq default-directory (expand-file-name "~/"))
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(load custom-file t t)

;;; C/C++：内建 CC Mode，bsd 缩进 + 4 空格（bsd 自带 8；缩进一律用空格，不混 tab）
(setq-default c-default-style "bsd"
              c-basic-offset 4
              indent-tabs-mode nil)

;;; 搜索：rg 是唯一入口
(defun my/rg (pattern)
  "在当前项目（没有项目就是当前目录）里用 ripgrep 搜 PATTERN。
结果是可跳转的 `*compilation*' 缓冲，用 `M-g n' / `M-g p' 逐条走。"
  (interactive "sSearch: ")
  (let* ((proj (project-current))
         (default-directory (if proj (project-root proj) default-directory)))
    (compile (format "rg --vimgrep --no-heading --color=never -e %s ."
                     (shell-quote-argument pattern)))))

;;; 编译输出：ANSI 颜色可读，输出跟到底部
(setq compilation-scroll-output t)
(add-hook 'compilation-filter-hook #'ansi-color-compilation-filter)

;;; 首屏
(setq initial-scratch-message
      ";; C-x C-f 打开文件    M-x my/rg 搜代码    C-h 查用法\n;; 没有菜单、没有侧栏、没有 dashboard。\n")

;;; 启动耗时：一行汇报，够做「不回退」的对比
(add-hook 'emacs-startup-hook
          (lambda () (message "init: %s" (emacs-init-time))))

;;; evil：唯一的第三方包
;; evil 1.15 在 Emacs 31 上要求这个变量先存在（emacs-evil/evil#1983）。
(defvar evil-mode-buffers nil)

;; 启动时不加载 package.el：它自己约 0.2 s，激活 elpa 里的 autoloads 再来约 0.2 s。
;; 直接把 elpa 里的 evil 挂到 load-path，只有「缺包」那一次才走 package.el。
(defun my/elpa-dir (name)
  "返回 elpa 下 NAME-<版本> 目录；没有就返回 nil。"
  (let ((dir (expand-file-name "elpa" user-emacs-directory)))
    (when (file-directory-p dir)
      (car (directory-files dir t (concat "\\`" (regexp-quote name) "-[0-9]"))))))

(unless (my/elpa-dir "evil")
  (require 'package)
  (setq package-archives
        '(("melpa" . "https://mirrors.tuna.tsinghua.edu.cn/elpa/melpa/")))
  (package-initialize)
  (package-refresh-contents)
  (package-install 'evil))

(dolist (dir (list (my/elpa-dir "evil") (my/elpa-dir "goto-chg")))
  (when dir (add-to-list 'load-path dir)))

;; imenu 排第一时会跳到同名的局部符号上；review 要的是定义，所以让 xref 先试。
(setq evil-goto-definition-functions
      '(evil-goto-definition-xref
        evil-goto-definition-imenu
        evil-goto-definition-search))
(setq evil-undo-system 'undo-redo
      evil-shift-width 4)
(require 'evil)
(evil-mode 1)

;;; 首帧：主题与字体都就绪后才显示窗口（首帧在 early-init.el 里是隐藏的）
(defun my/reveal-frame ()
  "显示首帧。早于 `window-setup-hook' 显示会看到 Windows 的白底。"
  (make-frame-visible))

(add-hook 'window-setup-hook #'my/reveal-frame)

(provide 'init)
;;; init.el ends here
