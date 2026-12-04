;;; early-init.el --- 启动早期设置（速度 / 首帧 / 字体） -*- lexical-binding: t; -*-

;;; Commentary:
;; 和 init.el 放在同一个目录（通常是 ~/.emacs.d/early-init.el）。
;; 这个文件在第一帧创建之前执行，所以只放三件事：
;;   1. 启动加速（GC、文件名处理器）
;;   2. 首帧外观（菜单栏、工具栏、滚动条、标签栏）
;;   3. 默认字体和中文字体回退
;; 其余所有配置都在 init.el。
;;; Code:

;;; ------------------------------------------------------------
;;; 1. 启动加速
;;; ------------------------------------------------------------

;; 启动期间把 GC 阈值拉满，启动结束后恢复。
(setq gc-cons-threshold most-positive-fixnum
      gc-cons-percentage 0.6)

;; 启动期间禁用文件名处理器（处理远程文件/压缩包时才需要）。
(defvar my--file-name-handler-alist file-name-handler-alist)
(setq file-name-handler-alist nil)

;; 包初始化交给 init.el 显式调用，避免 package.el 在 early-init 阶段扫描磁盘。
(setq package-enable-at-startup nil)

(add-hook 'emacs-startup-hook
          (lambda ()
            (setq file-name-handler-alist my--file-name-handler-alist)
            (setq gc-cons-threshold (* 64 1024 1024)
                  gc-cons-percentage 0.1)))

;;; ------------------------------------------------------------
;;; 2. 首帧外观
;;; ------------------------------------------------------------

;; 保留菜单栏（鼠标用户需要），关闭工具栏。
(push '(menu-bar-lines . 1) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(tab-bar-lines . 1) default-frame-alist)
(push '(vertical-scroll-bars . right) default-frame-alist)
(push '(horizontal-scroll-bars . nil) default-frame-alist)

;; 首帧直接给深色。默认 face 的背景是白色，主题在 init.el 才加载，
;; 中间那一瞬就是"白窗"。这里先按 VSCode Dark+ 的底色建窗，主题加载后正好一致。
(push '(background-color . "#1e1e1e") default-frame-alist)
(push '(foreground-color . "#d4d4d4") default-frame-alist)
(push '(cursor-color . "#aeafad") default-frame-alist)

;; 建窗后再改字体 / 滚动条 / 模式行高度时，不要重新计算窗口大小。
;; 否则会看到"先小窗、再跳到最终大小"的跳变。
(setq frame-inhibit-implied-resize t)

;; 不再给 width/height：最大化时它们只会造成"先按 120x40 建窗、再最大化"的闪烁。
;; 想要一启动就最大化（默认已开，不想要就注释掉）：
(push '(fullscreen . maximized) default-frame-alist)

;; 如果去掉最大化，用这两行给个默认尺寸：
;; (push '(width . 120) default-frame-alist)
;; (push '(height . 40) default-frame-alist)

;;; ------------------------------------------------------------
;;; 2.1 首帧先隐藏，配置完再显示
;;; ------------------------------------------------------------
;;
;; Windows 会先把这个窗口（未上色、未最大化）显示出来，再等 Emacs 画。所以光设颜色
;; 不够，唯一干净的办法是：建窗时就不显示，等主题/字体/最大化都就绪后再显示。
;;
;; 只对 GUI 生效：`emacs -nw`（终端）和 daemon 都不走这条路，避免终端帧出问题。

(defun my--cli-has-arg-p (names)
  "命令行参数里是否出现 NAMES 中的任意一个。"
  (catch 'found
    (dolist (arg command-line-args)
      (when (member arg names) (throw 'found t)))
    nil))

(defvar my--hide-first-frame
  (and (not noninteractive)
       (not (my--cli-has-arg-p '("-nw" "--no-window-system" "-t" "--terminal"
                                 "--daemon" "--fg-daemon"))))
  "是否隐藏首帧直到配置完成。终端和 daemon 下为 nil。")

(when my--hide-first-frame
  (push '(visibility . nil) initial-frame-alist))

(defun my--reveal-first-frame (&rest _)
  "显示被隐藏的首帧。可重复调用。"
  (when my--hide-first-frame
    (dolist (frame (frame-list))
      (when (and (frame-live-p frame)
                 (display-graphic-p frame)
                 (null (frame-parameter frame 'visibility)))
        (set-frame-parameter frame 'visibility t)))
    (redisplay t)))

(add-hook 'window-setup-hook #'my--reveal-first-frame)
(add-hook 'emacs-startup-hook #'my--reveal-first-frame)
;; 兜底：万一前面两个 hook 里出错，2 秒后也一定把窗口显示出来。
(run-at-time 2 nil #'my--reveal-first-frame)

;;; ------------------------------------------------------------
;;; 3. 字体
;;; ------------------------------------------------------------

(require 'seq)

(defun my--first-font (families)
  "按顺序返回 FAMILIES 中第一个已安装的字体名，都没有则返回 nil。
没有图形帧时（或字体后端不可用）安全地返回 nil。"
  (condition-case nil
      (seq-find (lambda (family)
                  (find-font (font-spec :family family)))
                families)
    (error nil)))

(defvar my--font-done nil
  "字体是否已经设置过，避免重复设置。")

(defun my--setup-fonts ()
  "设置等宽字体、变宽字体和字号。可反复调用。"
  (when (and (display-graphic-p) (not my--font-done))
    (let* ((mono (my--first-font '("Cascadia Code" "JetBrains Mono" "Consolas"
                                   "SF Mono" "Menlo" "DejaVu Sans Mono")))
           (cjk  (my--first-font '("Sarasa Mono SC" "Microsoft YaHei UI"
                                   "Microsoft YaHei" "Noto Sans CJK SC"
                                   "Source Han Sans SC" "PingFang SC")))
           (size (if (eq system-type 'windows-nt) 12 14)))
      (when mono
        (set-face-attribute 'default nil :family mono :height (* size 10)
                            :weight 'regular)
        (set-face-attribute 'fixed-pitch nil :family mono :height (* size 10))
        (setq my--font-done t))
      (when cjk
        (set-face-attribute 'variable-pitch nil :family cjk
                            :height (* size 10))))))

;; early-init 阶段可能还没有图形帧：先试一次，启动后和新帧创建时再兜底。
(my--setup-fonts)
(add-hook 'emacs-startup-hook #'my--setup-fonts)
(add-hook 'after-make-frame-functions
          (lambda (&rest _) (my--setup-fonts)))

;; 中文字体回退：避免中文落到难看的宋体/方块上。
(defun my--setup-cjk-font (&rest _)
  (when (display-graphic-p)
    (let ((cjk (my--first-font '("Sarasa Mono SC" "Microsoft YaHei"
                                 "Noto Sans CJK SC" "Source Han Sans SC"
                                 "PingFang SC"))))
      (when cjk
        (condition-case nil
            (set-fontset-font t 'han (font-spec :family cjk))
          (error nil))))))

(add-hook 'emacs-startup-hook #'my--setup-cjk-font)

(provide 'early-init)
;;; early-init.el ends here
