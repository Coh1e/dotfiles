;;; early-init.el --- Paths and first frame -*- lexical-binding: t; -*-

(require 'xdg)
(defun ws-path (base)
  "Return the private Emacs subdirectory of BASE."
  (let ((dir (file-name-as-directory (expand-file-name "emacs" base))))
    (make-directory dir t)
    dir))

(defconst ws-data (ws-path (xdg-data-home)))
(defconst ws-cache (ws-path (xdg-cache-home)))
(defconst ws-state (ws-path (xdg-state-home)))
(defconst ws-config (file-name-directory (or load-file-name user-init-file)))
(defvar ws-startup-gc gc-cons-threshold)
(setq gc-cons-threshold (* 128 1024 1024)
      package-user-dir (expand-file-name "elpa" ws-data)
      package-quickstart t
      package-quickstart-file (expand-file-name "packages.el" ws-cache)
      custom-file (expand-file-name "custom.el" ws-state)
      url-configuration-directory (expand-file-name "url" ws-state)
      inhibit-startup-screen t
      inhibit-startup-echo-area-message (user-login-name)
      frame-inhibit-implied-resize t
      frame-resize-pixelwise t)
(when (fboundp 'startup-redirect-eln-cache)
  (startup-redirect-eln-cache (expand-file-name "eln" ws-cache)))
(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (max ws-startup-gc (* 16 1024 1024)))))
(dolist (setting '((menu-bar-lines . 0) (tool-bar-lines . 0)
                   (vertical-scroll-bars . nil) (horizontal-scroll-bars . nil)
                   (left-fringe . 9) (right-fringe . 6)
                   (width . 115) (height . 36)))
  (push setting default-frame-alist))
(defvar ws-font-family "Cascadia Mono" "Preferred code font on Windows.")
(defvar ws-font-size 12 "Default code size in points.")
(when (eq system-type 'windows-nt)
  (push (cons 'font (format "%s-%s" ws-font-family ws-font-size)) default-frame-alist))

(provide 'early-init)
;;; early-init.el ends here
