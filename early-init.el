;;; early-init.el --- 首帧出生就是深色，不闪白 -*- lexical-binding: t; -*-

;; 只做一件事：GUI 的首帧在 `init.el` 之前就被创建并显示，那时还没加载主题，
;; 默认是浅色底。把首帧的参数先钉成 modus-vivendi 的配色与字体，视觉上就没有
;; 「先白后黑」。这里不 require 任何第三方包，也不加载 lisp/ 模块。

(setq default-frame-alist
      '((background-color . "#000000")
        (foreground-color . "#ffffff")
        (font . "Consolas-11")))

;;; early-init.el ends here
