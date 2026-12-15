;;; ws-navigation.el --- Fast local navigation -*- lexical-binding: t; -*-

(require 'ws-core)
(require 'vertico)
(require 'orderless)
(require 'xref)
(defvar consult-ripgrep-args)
(defvar ws-rg-support nil)

(defun ws-transient-files (original project &optional dirs)
  "Use fd for local Windows folders with no VCS backend."
  (let ((roots (or dirs (and (eq (car-safe project) 'transient)
                             (list (project-root project))))))
    (if (or (not (eq system-type 'windows-nt))
            (not (eq (car-safe project) 'transient))
            (seq-some #'file-remote-p roots)
            (not (executable-find "fd")))
        (funcall original project dirs)
      (mapcan
       (lambda (dir)
         (let ((default-directory (file-name-as-directory (expand-file-name dir)))
               (coding-system-for-read 'utf-8-unix))
           (with-temp-buffer
             (unless (zerop (process-file "fd" nil t nil "--hidden" "--type" "f"
                                          "--exclude" ".git" "--path-separator" "/" "--print0"))
               (error "fd could not enumerate project files"))
             (let ((files (split-string (buffer-string) "\0" t)))
               (if (and (bound-and-true-p project-files-relative-names)
                        (null (cdr roots)) (file-equal-p dir (project-root project)))
                   (mapcar (lambda (path) (string-remove-prefix "./" path)) files)
                 (mapcar #'expand-file-name files))))))
       roots))))

(with-eval-after-load 'project
  (advice-add 'project-files :around #'ws-transient-files))

(defun ws-rg-probe (original &rest args)
  "Reuse the local ripgrep capability check until its executable changes."
  (if-let* (((equal args '("rg" "-P")))
            ((not (file-remote-p default-directory)))
            (binary (executable-find "rg"))
            (stamp (file-attribute-modification-time (file-attributes binary))))
      (progn
        (unless (equal (car ws-rg-support) (cons binary stamp))
          (setq ws-rg-support
                (cons (cons binary stamp)
                      (eq 0 (call-process binary nil nil nil "--pcre2-version")))))
        (cdr ws-rg-support))
    (apply original args)))

(defun ws-consult-root (&optional prompt)
  (or (ws-project-root)
      (when-let* ((prompt) (proj (project-current t))) (project-root proj))))

(defvar ws-xref-directory-cache nil)

(defun ws-xref-resolve-directory (operation path)
  "Resolve a local directory once during an immediate definition jump."
  (let ((inhibit-file-name-handlers
         (cons #'ws-xref-resolve-directory
               (and (eq operation inhibit-file-name-operation)
                    inhibit-file-name-handlers)))
        (inhibit-file-name-operation operation))
    (if (or (not (eq operation 'file-truename)) (not ws-xref-directory-cache))
        (funcall operation path)
      (or (gethash path ws-xref-directory-cache)
          (puthash path (funcall operation path) ws-xref-directory-cache)))))
(put 'ws-xref-resolve-directory 'operations '(file-truename))

(defun ws-show-definitions (fetcher alist)
  "Jump straight to a unique definition and offer Consult for multiple hits."
  (let (hits)
    ;; Eglot reads the summary, then Xref visits the source. Reuse just the
    ;; containing directory's resolution. Always check the file itself.
    (let* ((dir (and (eq system-type 'windows-nt) (derived-mode-p 'zig-mode 'zig-ts-mode)
                     (string-match-p "\\`[[:alpha:]]:/" default-directory)
                     (directory-file-name default-directory)))
           (ws-xref-directory-cache (and dir (make-hash-table :test #'equal)))
           (file-name-handler-alist
            (if dir
                (cons (cons (concat "\\`" (regexp-quote dir) "\\'")
                            #'ws-xref-resolve-directory)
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
    (when (cdr hits) (consult-xref (lambda () hits) alist))))

(vertico-mode 1)
(setq vertico-count 13 vertico-cycle t
      completion-styles '(orderless basic)
      completion-category-defaults nil
      completion-category-overrides '((file (styles partial-completion basic)))
      consult-project-function #'ws-consult-root
      consult-async-input-debounce 0.03
      consult-async-input-throttle 0.12
      consult-async-refresh-delay 0.012
      consult-async-min-input 2
      consult-preview-max-count 4
      consult-preview-partial-size (* 2 1024 1024)
      consult-preview-partial-chunk (* 256 1024)
      consult-fd-args "fd --type f --hidden --exclude .git --full-path --color=never"
      consult-ripgrep-args
      "rg --no-config --hidden --glob=!.git --null --line-buffered --color=never --max-columns=1000 --path-separator / --smart-case --no-heading --with-filename --line-number"
      xref-show-xrefs-function #'consult-xref
      xref-show-definitions-function #'ws-show-definitions)
(with-eval-after-load 'consult
  ;; Consult 3.10 otherwise shells out to a pipeline on every invocation.
  (when (fboundp 'consult--grep-lookahead-p)
    (advice-add 'consult--grep-lookahead-p :around #'ws-rg-probe))
  (consult-customize ws-search ws-find-file consult-ripgrep consult-fd consult-xref consult-recent-file
                     :preview-key '(:debounce 0.15 any)))
(global-set-key (kbd "C-.") #'embark-act)
(add-hook 'minibuffer-setup-hook #'ws-marginalia-once)
(defun ws-marginalia-once ()
  (remove-hook 'minibuffer-setup-hook #'ws-marginalia-once)
  (marginalia-mode 1))

(defun ws-search (&optional all)
  "Search the project, or include full long lines with prefix ALL."
  (interactive "P")
  (let ((consult-ripgrep-args
         (if all (string-replace "--max-columns=1000" "" consult-ripgrep-args)
           consult-ripgrep-args)))
    (consult-ripgrep (or (ws-project-root) default-directory))))

(defvar-local ws-results-process nil)
(defun ws-results (text)
  "Show persistent, clickable literal TEXT matches without a shell."
  (interactive (list (read-string "Project text: " (thing-at-point 'symbol t))))
  (when (string-empty-p text) (user-error "Enter a search term"))
  (require 'grep)
  (let ((root (or (ws-project-root) default-directory))
        (buf (generate-new-buffer "*Project search*")))
    (when (file-remote-p root) (kill-buffer buf) (user-error "Local files only"))
    (with-current-buffer buf
      (setq default-directory root)
      (grep-mode)
      (setq-local compilation-skip-threshold 0
                  compilation-error-regexp-alist
                  '(("^\\(.*?\\):\\([0-9]+\\):\\([0-9]+\\):" 1 2 3))
                  header-line-format (list " Searching  " (replace-regexp-in-string "%" "%%" text)))
      (add-hook 'kill-buffer-hook
                (lambda () (when (processp ws-results-process)
                             (delete-process ws-results-process))) nil t)
      (setq ws-results-process
            (make-process
             :name "workstation rg" :buffer buf :connection-type 'pipe :noquery t
             :coding (cons 'utf-8-unix (or (bound-and-true-p w32-system-coding-system)
                                          'utf-8-unix))
             :command (list "rg" "--no-config" "--no-heading" "--color=never" "--hidden"
                            "--glob=!.git" "--path-separator" "/" "--line-number"
                            "--column" "--max-columns=1000" "--fixed-strings" "--" text ".")
             :filter (lambda (_p chunk)
                       (when (buffer-live-p buf)
                         (with-current-buffer buf
                           (let ((inhibit-read-only t))
                             (save-excursion (goto-char (point-max)) (insert chunk))))))
             :sentinel (lambda (p _event)
                         (when (and (buffer-live-p buf) (memq (process-status p) '(exit signal)))
                           (with-current-buffer buf
                             (setq ws-results-process nil
                                   header-line-format
                                   (pcase (process-exit-status p)
                                     (0 " Matches    RET open    n / p navigate    q close")
                                     (1 " No matches") (_ " Search failed")))))))))
    (pop-to-buffer buf)
    buf))

(defvar ws-file-cache (make-hash-table :test #'equal))
(defvar ws-file-processes (make-hash-table :test #'equal))
(defvar ws-file-roots nil)

(defun ws-cache-files (root)
  "Refresh ROOT in the background. Keep only the latest six projects."
  (unless (gethash root ws-file-processes)
    (let* ((default-directory root)
           (buf (generate-new-buffer " *project files*"))
           (proc (make-process
                  :name "workstation files" :buffer buf :noquery t
                  :command '("fd" "--type" "f" "--hidden" "--exclude" ".git"
                             "--path-separator" "/" "--print0")
                  :connection-type 'pipe :coding 'utf-8-unix
                  :sentinel
                  (lambda (p _event)
                    (when (memq (process-status p) '(exit signal failed))
                      (remhash root ws-file-processes)
                      (unwind-protect
                          (when (and (eq (process-status p) 'exit)
                                     (zerop (process-exit-status p)))
                            (let ((names (with-current-buffer buf
                                           (split-string (buffer-string) "\0" t))))
                              (puthash root (cons (float-time) names) ws-file-cache)
                              (setq ws-file-roots (cons root (delete root ws-file-roots)))
                              (when (> (length ws-file-roots) 6)
                                (remhash (car (last ws-file-roots)) ws-file-cache)
                                (setq ws-file-roots (butlast ws-file-roots)))))
                        (kill-buffer buf)))))))
      (puthash root proc ws-file-processes))))

(defun ws-find-file (&optional refresh)
  "Search cached paths. With prefix REFRESH query the filesystem live."
  (interactive "P")
  (let* ((root (ws-project-root))
         (entry (and root (gethash root ws-file-cache))))
    (cond
     ((not root) (call-interactively #'ws-open))
     ((or refresh (not entry))
      (ws-cache-files root)
      (consult-fd root))
     (t
      (when (> (- (float-time) (car entry)) 10) (ws-cache-files root))
      (let ((choice (completing-read "Project: " (cdr entry) nil t)))
        (unless (string-empty-p choice)
          (let ((path (expand-file-name choice root)))
            (unless (file-exists-p path)
              (ws-cache-files root)
              (user-error "File removed, refreshing results"))
            (ws-open path))))))))

(defun ws-warm-files ()
  (when-let* ((root (ws-project-root))
              ((not (gethash root ws-file-cache))))
    (ws-cache-files root)))
(add-hook 'after-save-hook
          (lambda ()
            (when-let* ((root (ws-project-root)) (entry (gethash root ws-file-cache))
                        (path buffer-file-name))
              (unless (member (file-relative-name path root) (cdr entry))
                (ws-cache-files root)))))
(add-hook 'find-file-hook
          (lambda ()
            (when (and (not noninteractive) (not (active-minibuffer-window))
                       (not (file-remote-p default-directory)))
              (let ((buf (current-buffer)))
                (run-with-idle-timer
                 0.4 nil (lambda () (when (buffer-live-p buf)
                                       (with-current-buffer buf (ws-warm-files)))))))))

(defun ws-tree-window-p (win)
  "Return non-nil only while WIN displays our own directory listing."
  (and (window-live-p win)
       (eq (window-parameter win 'window-side) 'right)
       (eq (window-parameter win 'ws-project-tree) (window-buffer win))))

(defun ws-tree-enter ()
  "Expand a child directory in place or visit a file in the editing window."
  (interactive)
  (if (not (ws-tree-window-p (selected-window)))
      (dired-find-file)
    (let ((path (dired-get-file-for-visit))
          (main (window-parameter nil 'ws-project-main)))
      (cond ((and (file-directory-p path) (file-in-directory-p path dired-directory))
             (dired-maybe-insert-subdir path))
            ((and (window-live-p main) (eq (window-frame main) (selected-frame))
                  (not (window-dedicated-p main)) (not (window-parameter main 'window-side)))
             (let ((buf (find-file-noselect path)))
               (select-window main)
               (switch-to-buffer buf)))
            (t (dired-find-file-other-window))))))

(define-minor-mode ws-tree-mode
  "Use project navigation only in a project side window."
  :lighter nil :keymap (let ((map (make-sparse-keymap)))
                         (define-key map [remap dired-find-file] #'ws-tree-enter)
                         map))

(defun ws-display-tree (buffer)
  "Display Dired BUFFER on the right and remember the editing window."
  (let ((main (if (window-dedicated-p) (get-mru-window) (selected-window))))
    (when-let* ((panel (display-buffer-in-side-window
                        buffer '((side . right) (window-width . 46)))))
      (set-window-parameter panel 'ws-project-tree buffer)
      (set-window-parameter panel 'ws-project-main main)
      (with-current-buffer buffer
        (ws-tree-mode 1)
        (dired-hide-details-mode 1))
      panel)))

(defvar-local ws-directory-page nil)
(defun ws-directory-main (win dir)
  "Reuse an editor already in DIR, or show a local start page in WIN."
  (let ((prev (caar (window-prev-buffers win))))
    (if (and (buffer-live-p prev)
             (with-current-buffer prev
               (and buffer-file-name (not (file-remote-p default-directory))
                    (file-equal-p dir default-directory))))
        (set-window-buffer win prev)
      (unless (buffer-live-p ws-directory-page)
        (setq ws-directory-page (generate-new-buffer
                                 (format "*Project %s*" (file-name-nondirectory
                                                         (directory-file-name dir)))))
        (with-current-buffer ws-directory-page
          (setq default-directory dir)
          (insert "\n  " (abbreviate-file-name dir)
                  "\n\n  RET     Open a file or expand a folder in the tree"
                  "\n  C-M-u   Return to the parent listing"
                  "\n  M-p     Find project file"
                  "\n  C-S-f   Search project\n")
          (goto-char (point-min))
          (special-mode)
          (set-buffer-modified-p nil)
          (use-local-map (make-composed-keymap
                          (define-keymap "M-p" #'ws-find-file) (current-local-map)))))
      (set-window-buffer win ws-directory-page))))

(defvar-local ws-dired-reopening nil)

(defun ws-dired-before-visit ()
  "Remember whether a client is reopening an undisplayed Dired buffer."
  (when (eq major-mode 'dired-mode)
    (setq ws-dired-reopening
          (and (region-active-p)
               (not (get-buffer-window (current-buffer) t))
               (not (file-remote-p default-directory))))))

(add-hook 'server-visit-hook #'ws-dired-before-visit)

(defun ws-server-directory ()
  "Move a Git directory requested by emacsclient to a project side window.
Let the server select the frame and retain its original Dired client buffer."
  ;; Wait until the client has selected this buffer before deactivating
  ;; its region.  Leave actual Dired marks and other windows alone.
  (when ws-dired-reopening
    (setq ws-dired-reopening nil)
    (when (and (eq major-mode 'dired-mode) (eq (current-buffer) (window-buffer))
               (region-active-p) (not (active-minibuffer-window))
               (not (bound-and-true-p isearch-mode)))
      (let ((deactivate-mark 'dont-save)) (deactivate-mark))))
  (when (and (display-graphic-p) (derived-mode-p 'dired-mode)
             (not buffer-file-name) (stringp dired-directory)
             (not (file-remote-p dired-directory))
             (not (string-prefix-p "//" dired-directory))
             (file-directory-p dired-directory)
             (not (window-parameter nil 'window-side)))
    (let* ((main (selected-window))
           (dir (file-name-as-directory (expand-file-name dired-directory)))
           (sides (cl-remove-if-not (lambda (w) (eq (window-parameter w 'window-side) 'right))
                                    (window-list)))
           (right (car sides)))
      ;; Don't replace a user side window or hide a waiting client's directory.
      (when (or (not right)
                (and (null (cdr sides)) (ws-tree-window-p right)
                     (not (with-current-buffer (window-buffer right)
                            (bound-and-true-p server-buffer-clients)))))
        (if (locate-dominating-file dir ".git")
            (when-let* ((panel (ws-display-tree (current-buffer))))
              (ws-directory-main main dir)
              (select-window panel))
          (when right (delete-window right)))))))

(add-hook 'server-switch-hook #'ws-server-directory)

(defun ws-files-panel ()
  "Show a local project's Dired listing in the right panel."
  (interactive)
  (let ((root (or (ws-project-root) default-directory)))
    (when-let* ((panel (ws-display-tree (dired-noselect root))))
      (select-window panel))))

(defvar ws-last-panel nil)
(defun ws-toggle-panel ()
  (interactive)
  (if-let* ((panel (cl-find-if (lambda (win) (eq (window-parameter win 'window-side) 'right))
                                (window-list))))
      (progn (setq ws-last-panel (window-buffer panel)) (delete-window panel))
    (if (and (buffer-live-p ws-last-panel)
             (equal (ws-project-root) (with-current-buffer ws-last-panel (ws-project-root))))
        (if (buffer-local-value 'ws-tree-mode ws-last-panel)
            (ws-display-tree ws-last-panel)
          (display-buffer-in-side-window ws-last-panel '((side . right) (window-width . 46))))
      (ws-files-panel))))

(provide 'ws-navigation)
;;; ws-navigation.el ends here
