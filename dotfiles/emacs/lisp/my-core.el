;;; my-core.el --- Rendering and local file policy -*- lexical-binding: t; -*-

;;; Commentary:

;; Provide common policy for source buffers, projects and persistent state.
;; Load early-init.el first to establish the XDG directories.  Keep working
;; files separate from backups and exclude private roots from recent files.
;;
;; Project discovery has two consumers.  The project library can fall back
;; to a transient project when no VCS recognizes a local build tree.
;; Language activation uses a directory string as its key, with an explicit
;; preference for a Git worktree over nested build manifests.
;;
;; File handling happens in stages.  A magic mode test can avoid expensive
;; major mode setup.  Later hooks decide whether to enable line numbers
;; and source navigation.  The large-file prompt is an independent check
;; on disk size and never starts VLF automatically.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'recentf)
(defvar my-cache)
(defvar my-state)
(defvar my-data)
(defvar my-config)

;;; Display defaults and persistent state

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
      backup-directory-alist `(("." . ,(expand-file-name "backups/" my-state)))
      auto-save-file-name-transforms `((".*" ,(expand-file-name "autosave/" my-state) t))
      auto-save-list-file-prefix (expand-file-name "autosave/list-" my-state)
      savehist-file (expand-file-name "history" my-state)
      recentf-save-file (expand-file-name "recent" my-state)
      save-place-file (expand-file-name "places" my-state)
      project-list-file (expand-file-name "projects" my-state)
      transient-history-file (expand-file-name "transient/history.el" my-state)
      transient-values-file (expand-file-name "transient/values.el" my-state)
      transient-levels-file (expand-file-name "transient/levels.el" my-state)
      tramp-persistency-file-name (expand-file-name "tramp" my-state)
      bookmark-default-file (expand-file-name "bookmarks" my-state)
      recentf-auto-cleanup 'never
      recentf-max-saved-items 160
      auto-revert-verbose nil
      auto-revert-check-vc-info nil
      vc-handled-backends '(Git))
(dolist (dir '("autosave" "backups" "transient"))
  (make-directory (expand-file-name dir my-state) t))
(dolist (dir (list my-cache my-data my-state))
  (add-to-list 'recentf-exclude (regexp-quote dir)))
;;; Version control and file enumeration

(when (eq system-type 'windows-nt)
  (let ((git (expand-file-name "~/.local/opt/git/ucrt64/bin/git.exe")))
    (when (file-executable-p git) (setq vc-git-program git)))
  ;; Eglot asks project.el for files when registering watches outside a VCS.
  ;; Its default command uses POSIX find syntax, including escaped parentheses.
  (with-eval-after-load 'project
    (defvar find-program)
    (cl-defmethod project-files :around ((project (head transient)) &optional dirs)
      (let* ((bin (expand-file-name "~/.local/opt/git/usr/bin/"))
             (sh (expand-file-name "sh.exe" bin))
             (find (expand-file-name "find.exe" bin)))
        (if (or (seq-some #'file-remote-p (or dirs (list (project-root project))))
                (not (and (file-executable-p sh) (file-executable-p find))))
            (cl-call-next-method)
          (let* ((shell-file-name sh)
                 (shell-command-switch "-c")
                 (find-program (shell-quote-argument find))
                 (coding-system-for-read 'utf-8-unix))
            (cl-call-next-method))))))
  (setq w32-pipe-read-delay 0))
;; Defer VC status until change marks are requested.
(remove-hook 'find-file-hook #'vc-refresh-state)
(savehist-mode 1)
(save-place-mode 1)
(recentf-mode 1)
(global-auto-revert-mode 1)
(global-so-long-mode 1)
(blink-cursor-mode -1)
(require 'my-appearance)

;;; Local project identity

(defun my-standalone-project (dir)
  "Return a transient project for the nearest build root above DIR.
Search DIR and its ancestors for Cargo.toml, go.mod, go.work or
build.zig.  Return nil for a remote directory or if no marker exists.
This finder runs late so earlier project backends get first choice."
  (unless (file-remote-p dir)
    (when-let* ((root (locate-dominating-file
                       dir (lambda (parent)
                             (seq-some (lambda (file)
                                         (file-regular-p (expand-file-name file parent)))
                                       '("Cargo.toml" "go.mod" "go.work" "build.zig"))))))
      (cons 'transient (file-name-as-directory (expand-file-name root))))))
(with-eval-after-load 'project
  (add-hook 'project-find-functions #'my-standalone-project 90))

(defun my-project-root ()
  "Return the local project directory used for language activation.
Search upwards from `default-directory' for a Git worktree first.
Otherwise use `my-standalone-project'.  Return an absolute directory
name with a trailing separator, or nil if no local root is known."
  (unless (file-remote-p default-directory)
    (when-let* ((root (or (locate-dominating-file default-directory ".git")
                          (cdr (my-standalone-project default-directory)))))
      (file-name-as-directory (expand-file-name root)))))

;;; File size and initial display

(defconst my-light-size (* 2 1024 1024)
  "Exclusive upper bound in bytes for lightweight source features.")
(defconst my-plain-size (* 10 1024 1024)
  "Use Fundamental mode above this many buffer bytes.")
(defconst my-chunk-size (* 50 1024 1024)
  "Disk size threshold in bytes for the standard large-file warning.")

(defun my-buffer-bytes ()
  "Return the number of internal bytes before `point-max'.
For an unnarrowed buffer this measures the decoded buffer contents,
which may differ from the size of the file on disk."
  (1- (position-bytes (point-max))))

(defun my-large-file-p ()
  "Return non-nil if a file buffer should start in Fundamental mode.
Use a strict byte limit and a separate character test.  The latter
catches long single-line data without scanning the entire buffer:
only inspect the first 65536 characters of a longer buffer."
  (and buffer-file-name
       (or (> (my-buffer-bytes) my-plain-size)
           (and (> (buffer-size) 65536)
                (save-excursion
                  (goto-char (point-min))
                  (not (search-forward "\n" (+ (point-min) 65536) t)))))))
(add-to-list 'magic-mode-alist '(my-large-file-p . fundamental-mode))

(defun my-file-display ()
  "Enable absolute line numbers for eligible file visits.
Skip large buffers, long initial lines and So Long buffers.  Leave
the existing display policy alone when the file does not qualify."
  (when (and buffer-file-name (< (my-buffer-bytes) my-light-size)
             (not (derived-mode-p 'so-long-mode)) (not (my-large-file-p)))
    (display-line-numbers-mode 1)))
(add-hook 'find-file-hook #'my-file-display)
(setq large-file-warning-threshold my-chunk-size)
(autoload 'vlf "vlf" nil t)
(with-eval-after-load 'vlf
  (setq minor-mode-map-alist (assq-delete-all 'vlf-mode minor-mode-map-alist)))

(provide 'my-core)
;;; my-core.el ends here
