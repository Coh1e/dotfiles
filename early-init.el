;;; early-init.el --- 启动早期：GC 拉满、清空 handler、无闪烁 UI -*- lexical-binding: t; -*-

;;; Commentary:
;; 这个文件在第一帧创建之前执行，只做两件事：启动速度和别闪白。
;; 这里不 require 任何第三方包，也不加载 lisp/ 下的模块；具体配置见 init.el。

;;; Code:

(defvar my/start-time (float-time)
  "本进程开始启动的时刻，供 `my/benchmark-startup' 计算冷启动耗时。")

;; 启动期把 GC 阈值拉满；emacs-startup 时在 init-perf.el 里恢复并安排空闲 GC。
(setq gc-cons-threshold most-positive-fixnum
      gc-cons-percentage 0.6)

;; 启动期不需要处理远程/压缩文件名，临时清空能让路径操作快一截。
(defvar my/file-name-handler-alist file-name-handler-alist
  "启动前的 `file-name-handler-alist'，在 emacs-startup 时恢复。")
(setq file-name-handler-alist nil)

;; 包初始化交给 init.el 显式调用，避免 package.el 在早期阶段扫磁盘。
(setq package-enable-at-startup nil
      load-prefer-newer t
      inhibit-startup-screen t
      initial-scratch-message nil
      inhibit-startup-echo-area-message (user-login-name)
      ring-bell-function #'ignore
      inhibit-compacting-font-caches t
      large-file-warning-threshold (* 10 1024 1024)
      read-process-output-max (* 1024 1024))

;; 第一帧就用主题底色，避免主题加载后颜色跳变；主题在 init-ui.el 里正式加载。
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars . nil) default-frame-alist)
(push '(horizontal-scroll-bars . nil) default-frame-alist)
(push '(fullscreen . maximized) default-frame-alist)
(push '(background-color . "#000000") default-frame-alist)
(push '(foreground-color . "#ffffff") default-frame-alist)
(setq frame-inhibit-implied-resize t)

;; 建窗到首次绘制之间有一段空档（init.el 加载期），Windows 会用窗口类的背景刷把
;; 还没上色的窗口刷成白色——`background-color' 管不到这层刷子，所以只设颜色仍会
;; 「白窗一闪」。干净的做法是：首帧建好先不显示，等主题/字体就绪再显示。
(defvar my/hide-first-frame
  (and initial-window-system (not noninteractive))
  "GUI 启动时先隐藏首帧，等 `emacs-startup-hook' 再显示；终端下为 nil。")

(when my/hide-first-frame
  (push '(visibility . nil) initial-frame-alist))

(defun my/reveal-first-frame (&rest _)
  "显示启动时隐藏的首帧；重复调用无副作用。"
  (let (revealed)
    (dolist (frame (frame-list))
      (when (and (frame-live-p frame)
                 (display-graphic-p frame)
                 (null (frame-parameter frame 'visibility)))
        (push (cons frame (frame-parameter frame 'fullscreen)) revealed)
        ;; 先按普通尺寸显示并画一次，再恢复原本的 fullscreen：这样 Windows 的最大化
        ;; 动画缩放的是已经画好的深色内容，而不会把还没上色的白窗放大到全屏。
        (set-frame-parameter frame 'fullscreen nil)
        (make-frame-visible frame)))
    (when revealed
      (redisplay t)
      (sit-for 0)
      (dolist (entry revealed)
        (when (frame-live-p (car entry))
          (set-frame-parameter (car entry) 'fullscreen (cdr entry))))
      (redisplay t))))

;; `emacs-startup-hook' 在 init.el 加载完、主题和字体生效之后运行，是能安全显示首帧
;; 的最早时机；`window-setup-hook' 更晚一次兜底（两者重复调用无副作用）。
(add-hook 'emacs-startup-hook #'my/reveal-first-frame)
(add-hook 'window-setup-hook #'my/reveal-first-frame)

;; 兜底：启动中途出错导致上面两个 hook 都没跑到时，5 秒后也一定把窗口显示出来
;; （等这么久是为了避免首次启动装包时定时器提前触发，露出没上色的白窗）。
(run-at-time 5 nil #'my/reveal-first-frame)

;;; early-init.el ends here
