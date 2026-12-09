;;; early-init.el --- 首帧先隐藏，等主题与字体就绪再显示 -*- lexical-binding: t; -*-

;; 只做一件事：GUI 的首帧在 `init.el` 之前就被创建，Windows 会先用白色底把窗口画出来，
;; 于是能看到「先白后黑」。这里让首帧生下来就是不可见的，等 `init.el` 把主题、字体都准备好
;; 再由 `window-setup-hook` 显示（见 init.el 末尾）。
;; 不 require 任何第三方包，也不加载 lisp/ 模块。

(setq default-frame-alist
      '((visibility . nil)
        (background-color . "#000000")
        (foreground-color . "#ffffff")
        (font . "Consolas-11")))

;;; early-init.el ends here
