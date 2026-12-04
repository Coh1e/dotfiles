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

;; 第一帧就用主题背景色，避免「白窗一闪」；主题在 init-ui.el 里正式加载。
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars . nil) default-frame-alist)
(push '(horizontal-scroll-bars . nil) default-frame-alist)
(push '(fullscreen . maximized) default-frame-alist)
(push '(background-color . "#000000") default-frame-alist)
(push '(foreground-color . "#ffffff") default-frame-alist)
(setq frame-inhibit-implied-resize t)

;;; early-init.el ends here
