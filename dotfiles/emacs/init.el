;;; init.el --- Windows workstation -*- lexical-binding: t; -*-

;;; Commentary:

;; Load the same configuration in a GUI, a daemon or a batch test.
;; When loaded explicitly with -Q, recover the early settings from the
;; directory of this file.  Package activation must precede loading Evil.
;;
;; Load order:
;;   my-core       -> my-appearance
;;   my-navigation -> my-core, Xref
;;   my-edit       -> my-core, Evil, my-input
;;
;; The daemon provides its own server.  An ordinary interactive session
;; starts a server only when none is running.  Batch tests must never
;; claim the user's server name.

;;; Code:

(unless (boundp 'my-config)
  (load (expand-file-name "early-init.el" (file-name-directory load-file-name)) nil t))
(add-to-list 'load-path (expand-file-name "lisp" my-config))
(require 'package)
(unless (bound-and-true-p package--initialized) (package-initialize))
(require 'my-core)
(require 'my-navigation)
;; my-edit loads Evil, so select the integration before requiring it.
(setq evil-want-integration t
      evil-want-keybinding nil
      evil-collection-setup-minibuffer nil)
(require 'my-edit)
(require 'evil-collection)
(evil-mode 1)
(evil-collection-init)

;;; Client connections

(unless (or (daemonp) noninteractive)
  (require 'server)
  (unless (server-running-p) (server-start)))

;;; init.el ends here
