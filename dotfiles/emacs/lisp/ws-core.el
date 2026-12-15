;;; ws-core.el --- Rendering and local file policy -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'subr-x)
(require 'recentf)
(defvar ws-cache)
(defvar ws-state)
(defvar ws-data)
(defvar ws-config)

(setq-default indent-tabs-mode nil
              truncate-lines t
              line-spacing 0.19
              display-line-numbers-width 4
              bidi-display-reordering t)
(setq redisplay-skip-fontification-on-input t
      inhibit-compacting-font-caches t
      auto-window-vscroll nil
      scroll-conservatively 101
      scroll-margin 3
      mouse-wheel-progressive-speed nil
      ring-bell-function #'ignore
      use-short-answers t
      frame-title-format '("%b — " (:eval (abbreviate-file-name default-directory)))
      backup-directory-alist `(("." . ,(expand-file-name "backups/" ws-state)))
      auto-save-file-name-transforms `((".*" ,(expand-file-name "autosave/" ws-state) t))
      auto-save-list-file-prefix (expand-file-name "autosave/list-" ws-state)
      savehist-file (expand-file-name "history" ws-state)
      recentf-save-file (expand-file-name "recent" ws-state)
      save-place-file (expand-file-name "places" ws-state)
      project-list-file (expand-file-name "projects" ws-state)
      transient-history-file (expand-file-name "transient/history.el" ws-state)
      transient-values-file (expand-file-name "transient/values.el" ws-state)
      transient-levels-file (expand-file-name "transient/levels.el" ws-state)
      tramp-persistency-file-name (expand-file-name "tramp" ws-state)
      bookmark-default-file (expand-file-name "bookmarks" ws-state)
      recentf-auto-cleanup 'never
      recentf-max-saved-items 160
      auto-revert-verbose nil
      auto-revert-check-vc-info nil
      vc-handled-backends '(Git)
      diff-refine 'navigation)
(dolist (dir '("autosave" "backups" "transient"))
  (make-directory (expand-file-name dir ws-state) t))
(dolist (dir (list ws-cache ws-data ws-state))
  (add-to-list 'recentf-exclude (regexp-quote dir)))
(when (eq system-type 'windows-nt)
  (let ((git (expand-file-name "~/.local/opt/git/ucrt64/bin/git.exe")))
    (when (file-executable-p git) (setq vc-git-program git)))
  ;; The local fallback in project.el expects Unix find and UTF-8 file names.
  (with-eval-after-load 'project
    (defvar find-program)
    (cl-defmethod project-files :around ((project (head transient)) &optional dirs)
      (let ((find (expand-file-name "~/.local/opt/git/usr/bin/find.exe")))
        (if (or (seq-some #'file-remote-p (or dirs (list (project-root project))))
                (not (file-executable-p find)))
            (cl-call-next-method)
          (let ((find-program find)
                (coding-system-for-read 'utf-8-unix))
            (cl-call-next-method))))))
  (setq w32-pipe-read-delay 0))
;; Keep project.el's Git backend. Query status only when a user requests it.
(remove-hook 'find-file-hook #'vc-refresh-state)
(savehist-mode 1)
(save-place-mode 1)
(recentf-mode 1)
(global-auto-revert-mode 1)
(global-so-long-mode 1)
(blink-cursor-mode -1)
(load-theme 'modus-vivendi t)
(dolist (face '(mode-line mode-line-active mode-line-inactive))
  (when (facep face)
    (set-face-attribute face nil :foreground "#FFFFFF"
                        :background (if (eq face 'mode-line-inactive) "#334155" "#164E63")
                        :height 1.07 :box '(:line-width 4 :style flat-button))))
(setq-default mode-line-format
              '(" " (:eval (if (bound-and-true-p evil-local-mode)
                                (upcase (symbol-name evil-state)) "EMACS"))
                "   " mode-line-modified "  " mode-line-buffer-identification
                "    " mode-name " " mode-line-format-right-align " %l:%c    %p  "))

(defun ws-frame (frame)
  "Configure each GUI FRAME, including a daemon's first client."
  (with-selected-frame frame
    ;; The native point-motion shortcut compares the actual face attributes.
    ;; A buffer-local face remap alone still forces a full redisplay.
    (when (eq window-system 'w32)
      (set-frame-parameter frame 'font-backend '(gdi harfbuzz))
      (copy-face 'line-number 'line-number-current-line frame))
    (when (and (eq window-system 'w32) (find-font (font-spec :family "Microsoft YaHei")))
      ;; A default-fontset fallback can lose to GDI's existing CJK choice.
      (set-fontset-font nil 'han (font-spec :family "Microsoft YaHei") frame))))
(add-hook 'after-make-frame-functions #'ws-frame)
(ws-frame (selected-frame))

(defun ws-project-root ()
  "Return the closest Git worktree or standalone Zig project."
  (unless (file-remote-p default-directory)
    (when-let* ((root (or (locate-dominating-file default-directory ".git")
                          (locate-dominating-file default-directory "build.zig"))))
      (file-name-as-directory (expand-file-name root)))))

(defconst ws-light-size (* 2 1024 1024))
(defconst ws-plain-size (* 10 1024 1024))
(defconst ws-chunk-size (* 50 1024 1024))
(defun ws-buffer-bytes ()
  (1- (position-bytes (point-max))))

(defun ws-rearm-file-watch (buffer file)
  "Recheck a local FILE once after Windows replaced its directory entry."
  (when (buffer-live-p buffer)
    (with-current-buffer buffer
      (when (and (equal buffer-file-name file)
                 (not (buffer-modified-p))
                 (not (buffer-base-buffer))
                 (not (bound-and-true-p auto-revert-tail-mode))
                 (not (file-remote-p file))
                 (not (file-symlink-p file))
                 (file-regular-p file)
                 (file-readable-p file)
                 (when-let* ((attrs (file-attributes file)))
                   (< (file-attribute-size attrs) ws-light-size))
                 (auto-revert-active-p))
        (setq-local auto-revert-notify-modified-p t)
        (auto-revert-buffer buffer)))))

(defun ws-file-replaced (event)
  "Recover promptly when atomic replacement stops a Windows file watch."
  (when (and (eq (cadr event) 'stopped)
             (boundp 'auto-revert--buffer-by-watch-descriptor))
    (let ((buffer (alist-get (car event) auto-revert--buffer-by-watch-descriptor
                             nil nil #'equal)))
      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (when (and buffer-file-name (not (file-remote-p buffer-file-name))
                     (not (buffer-modified-p))
                     (get-buffer-window buffer 'visible)
                     (< (ws-buffer-bytes) ws-light-size))
            (run-at-time 0.035 nil #'ws-rearm-file-watch buffer buffer-file-name)))))))

(when (eq system-type 'windows-nt)
  (advice-add 'auto-revert-notify-handler :before #'ws-file-replaced))

(defun ws-start-file-watch ()
  "Arm Auto Revert before the first periodic scan of a local source file."
  (when (and (eq system-type 'windows-nt) buffer-file-name
             (not (file-remote-p buffer-file-name))
             (not (buffer-modified-p)) (auto-revert-active-p)
             auto-revert-use-notify (not auto-revert-notify-watch-descriptor)
             (< (ws-buffer-bytes) ws-light-size) (file-regular-p buffer-file-name))
    (auto-revert-buffer (current-buffer))))
(add-hook 'find-file-hook #'ws-start-file-watch 90)

(defun ws-large-file-p ()
  "Use a basic view before major mode startup for very large files."
  (and buffer-file-name
       (or (> (ws-buffer-bytes) ws-plain-size)
           (and (> (buffer-size) 65536)
                (save-excursion
                  (goto-char (point-min))
                  (not (search-forward "\n" (+ (point-min) 65536) t)))))))
(add-to-list 'magic-mode-alist '(ws-large-file-p . fundamental-mode))

(defun ws-file-display ()
  (when (and buffer-file-name (< (ws-buffer-bytes) ws-light-size)
             (not (derived-mode-p 'so-long-mode)) (not (ws-large-file-p)))
    (display-line-numbers-mode 1)))
(add-hook 'find-file-hook #'ws-file-display)
(setq large-file-warning-threshold ws-chunk-size)
(autoload 'vlf "vlf" nil t)
(require 'vlf-setup)

(defun ws-open (path)
  "Offer a paged reader before loading large local files."
  (interactive "fFile: ")
  (find-file path))

(defun ws-terminal ()
  "Open the default Windows Terminal profile beside the visited file."
  (interactive)
  (unless (and buffer-file-name (not (file-remote-p buffer-file-name))
               (file-exists-p buffer-file-name))
    (user-error "Save a local file first"))
  (let ((default-directory (file-name-directory buffer-file-name)))
    (make-process :name "Windows Terminal" :command '("wt.exe" "-d" ".")
                  :noquery t :buffer nil :sentinel #'ignore)))

(provide 'ws-core)
;;; ws-core.el ends here
