;;; init.el --- Windows workstation -*- lexical-binding: t; -*-

(unless (boundp 'ws-config)
  (load (expand-file-name "early-init.el" (file-name-directory load-file-name)) nil t))
(add-to-list 'load-path (expand-file-name "lisp" ws-config))
(require 'package)
(unless (bound-and-true-p package--initialized) (package-initialize))
(require 'ws-core)
(require 'ws-navigation)
(require 'ws-edit)
(autoload 'ws-review "ws-review" nil t)
(autoload 'ws-review-copy-location "ws-review" nil t)
(autoload 'ws-review-copy-context "ws-review" nil t)
(global-set-key (kbd "C-S-g") #'ws-review)
(global-set-key (kbd "C-S-f") #'ws-search)
(global-set-key (kbd "C-S-e") #'ws-files-panel)
(global-set-key (kbd "M-b") #'ws-toggle-panel)
(global-set-key (kbd "M-<left>") #'xref-go-back)
(global-set-key (kbd "M-<right>") #'xref-go-forward)
(unless (or (daemonp) noninteractive)
  (require 'server)
  (unless (server-running-p) (server-start)))

;;; init.el ends here
