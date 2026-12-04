;;; init.el --- 入口：版本检查、包管理、模块计时加载 -*- lexical-binding: t; -*-

;;; Commentary:
;; 这个文件只负责「顺序」和「基础设施」：版本检查、custom 隔离、package/use-package、
;; 以及带计时的模块加载器。所有实际配置都在 lisp/init-*.el 里，按 perf → base → ui
;; → evil → completion → code → markdown 的顺序加载。

;;; Code:

(when (version< emacs-version "29.4")
  (error "这套配置需要 Emacs 29.4 或更高版本（当前 %s）" emacs-version))

(defvar my/root
  (file-name-directory (or load-file-name buffer-file-name))
  "本仓库根目录。")

(add-to-list 'load-path (expand-file-name "lisp" my/root))

(defvar my/var (expand-file-name "var/" my/root)
  "运行时状态目录：custom、备份、历史、profiler 报告都落在这里。")
(unless (file-exists-p my/var)
  (make-directory my/var t))

;; Customize 的写入隔离到 var/custom.el，不再污染仓库根目录。
(setq custom-file (expand-file-name "custom.el" my/var))
(when (file-exists-p custom-file)
  (load custom-file nil 'nomessage))

(defvar native-comp-async-report-warnings-errors)

;; 只「激活已装包」，不解析 2.6MB 的归档索引：正常启动省掉 package.el 的加载与
;; 索引解析（~100ms）。真缺包时，下面的 my/ensure-package 才加载 package.el 并联网。
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://mirrors.tuna.tsinghua.edu.cn/elpa/melpa/")))
(setq package-native-compile t
      native-comp-async-report-warnings-errors 'silent)
(package-activate-all)

(defun my/ensure-package (name args _state &optional _no-refresh)
  "同 `use-package-ensure-elpa'，但只有缺包时才加载 package.el 和归档索引。"
  (dolist (ensure args)
    (let ((package (or (and (eq ensure t) (use-package-as-symbol name)) ensure)))
      (when (and package (not (package-installed-p package)))
        (require 'package)
        (unless package--initialized
          (package-initialize))
        (unless package-archive-contents
          (package-refresh-contents))
        (package-install package)))))

(require 'use-package)
(setq use-package-always-ensure nil
      use-package-ensure-function #'my/ensure-package
      use-package-expand-minimally nil
      use-package-verbose nil
      use-package-minimum-reported-time 0.2)

(defvar my/module-load-times nil
  "各模块加载耗时，元素为 (模块名 . 秒)，供 `my/benchmark-startup' 排序输出。")

(defun my/load-module (name)
  "加载 lisp/init-NAME.el，并把耗时记进 `my/module-load-times'。"
  (let ((time (float-time))
        (file (expand-file-name (format "lisp/init-%s.el" name) my/root)))
    (load file nil t)
    (push (cons name (- (float-time) time)) my/module-load-times)))

(mapc #'my/load-module '(perf base ui evil completion code markdown))

(provide 'init)
;;; init.el ends here
