;;; init-perf.el --- GC 调优、大文件保护、启动基准、Profiler -*- lexical-binding: t; -*-

;;; Commentary:
;; 运行时性能相关的一切：启动结束后的 GC 策略、>2MB 大文件降级、
;; M-x my/benchmark-startup（输出冷启动/GC/模块耗时，可 --batch 运行）、
;; M-x my/profiler-toggle（CPU+内存采样，报告落到 var/）。

;;; Code:

(eval-when-compile (require 'use-package))
(require 'so-long)
(require 'profiler)

;; 由 early-init.el / init.el 定义，编译期告知它们是动态变量。
(defvar my/file-name-handler-alist)
(defvar my/start-time)
(defvar my/module-load-times)
(defvar my/var)

(declare-function diff-hl-mode "diff-hl" (&optional arg))

;;; ---- 启动结束：恢复状态 + GC 策略 ----

(defun my/restore-startup-state ()
  "启动结束：恢复文件名处理器与 GC 阈值，并安排空闲 GC。"
  (setq file-name-handler-alist my/file-name-handler-alist)
  (setq gc-cons-threshold (* 32 1024 1024)
        gc-cons-percentage 0.1)
  (run-with-idle-timer 30 t #'my/idle-gc))

(defun my/idle-gc ()
  "在真的空闲时回收一次，避免编辑高峰触发 GC 抖动。"
  (unless (active-minibuffer-window)
    (garbage-collect)))

(add-hook 'emacs-startup-hook #'my/restore-startup-state)

;;; ---- 大文件保护 ----

(setq so-long-threshold 2000
      so-long-max-lines 500)

(defun my/large-file-guard ()
  "超过 2MB 的文件自动降级为 so-long，关掉重型高亮/行号/差异标记。"
  (when (and (buffer-file-name)
             (> (buffer-size) (* 2 1024 1024)))
    (unless (derived-mode-p 'so-long-mode)
      (so-long-mode))
    (font-lock-mode -1)
    (when (fboundp 'display-line-numbers-mode)
      (display-line-numbers-mode -1))
    (when (bound-and-true-p diff-hl-mode)
      (ignore-errors (diff-hl-mode -1)))
    (setq-local bidi-inhibit-bpa t)
    (message "大文件保护：%s 已降级为 so-long 浏览模式" (buffer-name))))

(add-hook 'find-file-hook #'my/large-file-guard)
(global-so-long-mode 1)

;;; ---- 启动基准 ----

(defun my/benchmark-startup ()
  "输出冷启动耗时、GC 次数与模块加载耗时排行。

交互调用时写入 *startup-benchmark* 缓冲；在批处理下把结果打到 stdout 并退出，
方便命令行基线：

  emacs --batch -l early-init.el -l init.el -f my/benchmark-startup"
  (interactive)
  (let* ((total-ms (* 1000 (- (float-time) my/start-time)))
         (rows (sort (copy-sequence my/module-load-times)
                     (lambda (a b) (> (cdr a) (cdr b)))))
         (lines (list (format "cold start: %.0f ms (emacs-init-time: %s)" total-ms (emacs-init-time))
                      (format "GC: %d runs / %.3f s" gcs-done gc-elapsed)
                      (format "module load times (%d modules):" (length rows)))))
    (dolist (row rows)
      (setq lines (append lines (list (format "  %-12s %7.1f ms" (car row) (* 1000 (cdr row)))))))
    (if noninteractive
        (progn
          (dolist (line lines) (princ (concat line "\n")))
          (kill-emacs 0))
      (with-current-buffer (get-buffer-create "*startup-benchmark*")
        (let ((inhibit-read-only t))
          (erase-buffer)
          (insert (mapconcat #'identity lines "\n") "\n")
          (goto-char (point-min)))
        (display-buffer (current-buffer))))))

;;; ---- Profiler ----

(defun my/profiler-toggle ()
  "开关 CPU+内存采样；关闭时把报告写到 var/profiler-<时间>-(cpu|mem).txt。"
  (interactive)
  (if (profiler-running-p)
      (let* ((base (expand-file-name (format-time-string "profiler-%Y%m%d-%H%M%S") my/var))
             (cpu-file (concat base "-cpu.txt"))
             (mem-file (concat base "-mem.txt")))
        (profiler-stop)
        (when (and (fboundp 'profiler-cpu-profile) profiler-cpu-log)
          (ignore-errors (profiler-write-profile (profiler-cpu-profile) cpu-file nil)))
        (when profiler-memory-log
          (ignore-errors (profiler-write-profile (profiler-memory-profile) mem-file nil)))
        (profiler-report)
        (message "profile 已保存：%s*；在报告里用 TAB 展开热点" base))
    (profiler-start 'cpu+mem)
    (message "已开始采样，复现卡顿后再执行 M-x my/profiler-toggle 生成报告")))

;;; init-perf.el ends here
