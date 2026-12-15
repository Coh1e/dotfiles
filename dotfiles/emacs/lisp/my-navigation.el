;;; my-navigation.el --- Definition jumps, Dired and terminal access -*- lexical-binding: t; -*-

;;; Commentary:

;; Keep navigation in the editing session and open a terminal on demand.
;; Xref owns result selection and history.  A single hit goes directly to
;; its location.  Multiple hits use the standard results buffer.
;;
;; A client can reopen a directory whose Dired buffer still has an active
;; region.  Observe visibility before the switch and clear only a stale
;; text selection afterwards.  Never remove file marks as a side effect.
;;
;; Use `my-terminal' to pass a local working directory to Windows Terminal
;; without rebuilding a shell command from the path.

;;; Code:

(require 'my-core)
(require 'xref)

;;; Definition lookup

(defvar my-xref-directory-cache nil
  "Temporary directory lookup table for one synchronous Zig jump.")

(defun my-xref-resolve-directory (operation path)
  "Handle file OPERATION on PATH during a local definition jump.
Cache only `file-truename' results in the dynamically bound table.
Inhibit this handler while delegating to avoid recursive lookup."
  (let ((inhibit-file-name-handlers
         (cons #'my-xref-resolve-directory
               (and (eq operation inhibit-file-name-operation)
                    inhibit-file-name-handlers)))
        (inhibit-file-name-operation operation))
    (if (or (not (eq operation 'file-truename)) (not my-xref-directory-cache))
        (funcall operation path)
      (or (gethash path my-xref-directory-cache)
          (puthash path (funcall operation path) my-xref-directory-cache)))))
(put 'my-xref-resolve-directory 'operations '(file-truename))

(defun my-show-definitions (fetcher alist)
  "Display definitions returned by FETCHER using Xref options ALIST.
Signal a user error for no hits and jump directly for one hit.
For several hits, reuse the first result once and let refresh call
FETCHER again.  Cache only the local Zig directory for the duration
of the immediate lookup, never a target file or a later refresh."
  (let (hits)
    ;; Eglot reads the summary, then Xref visits the source. Reuse just the
    ;; containing directory's resolution. Always check the file itself.
    (let* ((dir (and (eq system-type 'windows-nt) (derived-mode-p 'zig-mode 'zig-ts-mode)
                     (string-match-p "\\`[[:alpha:]]:/" default-directory)
                     (directory-file-name default-directory)))
           (my-xref-directory-cache (and dir (make-hash-table :test #'equal)))
           (file-name-handler-alist
            (if dir
                (cons (cons (concat "\\`" (regexp-quote dir) "\\'")
                            #'my-xref-resolve-directory)
                      file-name-handler-alist)
              file-name-handler-alist)))
      (setq hits (funcall fetcher))
      (unless hits (user-error "No definition found"))
      (unless (cdr hits)
        (let ((xref-after-jump-hook (remq #'xref-pulse-momentarily xref-after-jump-hook)))
          (xref-pop-to-location (car hits) (alist-get 'display-action alist)))
        (when (and (eq window-system 'w32) (not executing-kbd-macro)
                   (not (input-pending-p)))
          (redisplay t))))
    ;; Never keep the directory cache across a user prompt.
    (when (cdr hits)
      ;; Reuse the first lookup.  Refreshing the Xref list should query again.
      (xref-show-definitions-buffer
       (lambda () (if hits (prog1 hits (setq hits nil)) (funcall fetcher)))
       alist))))

(setq xref-show-definitions-function #'my-show-definitions)

;;; Client visits to Dired

(add-hook 'dired-mode-hook #'dired-hide-details-mode)

(defvar-local my-dired-reopening nil
  "Non-nil between a hidden directory visit and its client switch.")

(defun my-dired-before-visit ()
  "Record whether a client is visiting a hidden local Dired selection.
Run before the server displays the buffer, while visibility still
distinguishes a stale region from one in active use."
  (when (eq major-mode 'dired-mode)
    (setq my-dired-reopening
          (and (region-active-p)
               (not (get-buffer-window (current-buffer) t))
               (not (file-remote-p default-directory))))))

(add-hook 'server-visit-hook #'my-dired-before-visit)

(defun my-dired-after-switch ()
  "Clear a stale Dired text selection after a client switch.
Consume the pending flag once.  Leave file marks, active prompts,
incremental search and selections in other windows alone."
  ;; Wait until the client has selected this buffer before deactivating
  ;; its region.  Leave actual Dired marks and other windows alone.
  (when my-dired-reopening
    (setq my-dired-reopening nil)
    (when (and (eq major-mode 'dired-mode) (eq (current-buffer) (window-buffer))
               (region-active-p) (not (active-minibuffer-window))
               (not (bound-and-true-p isearch-mode)))
      (let ((deactivate-mark 'dont-save)) (deactivate-mark)))))

(add-hook 'server-switch-hook #'my-dired-after-switch)

;;; Terminal handoff

(declare-function dired-current-directory "dired" (&optional localp))

(defun my-terminal ()
  "Open Windows Terminal in the current local directory.
Use the directory at point in Dired, the containing directory for
a visited file and `default-directory' otherwise.  Reject remote,
UNC and missing directories.  Signal a user error if wt.exe cannot
be found and report a later process failure in the echo area."
  (interactive)
  (let ((dir (cond ((derived-mode-p 'dired-mode) (dired-current-directory))
                   (buffer-file-name (file-name-directory buffer-file-name))
                   (t default-directory))))
    (when (or (not dir) (string-prefix-p "//" dir) (string-prefix-p "\\\\" dir)
              (file-remote-p dir))
      (user-error "Select a local directory"))
    (unless (file-directory-p dir)
      (user-error "Directory no longer exists: %s" dir))
    (let ((default-directory (file-name-as-directory (expand-file-name dir)))
          (wt (executable-find "wt.exe")))
      (unless wt (user-error "Windows Terminal (wt.exe) is unavailable"))
      ;; Inherit the directory so wt never parses semicolons in the path.
      (make-process :name "Windows Terminal" :command (list wt "-d" ".")
                    :buffer nil :connection-type 'pipe :noquery t
                    :sentinel (lambda (proc event)
                                (when (and (memq (process-status proc) '(exit signal))
                                           (/= 0 (process-exit-status proc)))
                                  (message "Windows Terminal: %s" (string-trim event))))))))

(provide 'my-navigation)
;;; my-navigation.el ends here
