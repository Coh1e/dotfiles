;;; early-init.el --- Paths and first frame -*- lexical-binding: t; -*-

;;; Commentary:

;; Establish the paths and frame defaults needed before package activation.
;; The configuration root follows this file so a checkout can be tested
;; without placing its Lisp files in the installed configuration directory.
;;
;; XDG data holds installed packages and native modules.  Cache files can
;; be rebuilt.  State includes personal history and recovery files.  For
;; a test run, redirect state and cache before loading this file and keep
;; the data root if the test needs the installed packages.
;;
;; Set initial geometry here.  The frame hook in my-appearance.el handles
;; font fallback and CJK coverage once a real Windows frame exists.

;;; Code:

;;; Storage roots and package activation

(require 'xdg)
(defun my-path (base)
  "Create and return the Emacs subdirectory of BASE.
The result is an absolute directory name with a trailing separator.
Signal a file error if the directory cannot be created."
  (let ((dir (file-name-as-directory (expand-file-name "emacs" base))))
    (make-directory dir t)
    dir))

(defconst my-data (my-path (xdg-data-home))
  "Directory for installed packages, grammar libraries and modules.")
(defconst my-cache (my-path (xdg-cache-home))
  "Directory for generated package and native compilation caches.")
(defconst my-state (my-path (xdg-state-home))
  "Directory for persistent history, backups and recovery data.")
(defconst my-config (file-name-directory (or load-file-name user-init-file))
  "Directory containing the active entry points and local Lisp modules.")
(defvar my-startup-gc gc-cons-threshold
  "GC threshold before startup, in bytes.
After startup, restore this value with a lower bound of 16 MiB.")
(setq gc-cons-threshold (* 128 1024 1024)
      package-user-dir (expand-file-name "elpa" my-data)
      package-quickstart t
      package-quickstart-file (expand-file-name "packages.el" my-cache)
      custom-file (expand-file-name "custom.el" my-state)
      url-configuration-directory (expand-file-name "url" my-state)
      inhibit-startup-screen t
      inhibit-startup-echo-area-message (user-login-name)
      frame-inhibit-implied-resize t
      frame-resize-pixelwise t)
(when (fboundp 'startup-redirect-eln-cache)
  (startup-redirect-eln-cache (expand-file-name "eln" my-cache)))
(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (max my-startup-gc (* 16 1024 1024)))))

;;; Initial frame geometry

(dolist (setting '((menu-bar-lines . 0) (tool-bar-lines . 0)
                   (vertical-scroll-bars . nil) (horizontal-scroll-bars . nil)
                   (left-fringe . 9) (right-fringe . 6)
                   (width . 115) (height . 36)))
  (push setting default-frame-alist))
(defvar my-font-family "Cascadia Mono" "Preferred code font on Windows.")
(defvar my-font-size 12 "Default code size in points.")
(when (eq system-type 'windows-nt)
  (push (cons 'font (format "%s-%s" my-font-family my-font-size)) default-frame-alist))

(provide 'early-init)
;;; early-init.el ends here
