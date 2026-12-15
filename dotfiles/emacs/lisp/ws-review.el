;;; ws-review.el --- Review local Git changes -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'diff-mode)
(require 'subr-x)
(require 'xref)

(declare-function ws-project-root "ws-core" ())
(defvar vc-git-program)

;; Each list owns its marks and its preview.  Never identify buffers by name.
(defvar-local ws-review--marks nil)
(defvar-local ws-review--preview nil)
(defvar-local ws-review--panel nil)
(defvar-local ws-review--active nil)
(defvar-local ws-review--process nil)
(defvar-local ws-review--stamp nil)
(defvar-local ws-review--index-stamp nil)

(defun ws-review--owned-p (buffer mode)
  (and (buffer-live-p buffer)
       (eq (buffer-local-value 'major-mode buffer) mode)
       (not (buffer-local-value 'buffer-file-name buffer))
       (not (buffer-modified-p buffer))))

(cl-defstruct (ws-review--row (:constructor ws-review--row (kind path code &optional old base)))
  kind path code old base)

(defun ws-review--safe-path-p (path)
  "Accept only literal relative Git names portable to Windows."
  (and (stringp path)
       (not (string-match-p "[\\\\:[:cntrl:]]\\|\\`~" path))
       (cl-every (lambda (part)
                   (not (or (string-empty-p part)
                            (string-match-p "[ .]\\'" part)
                            (equal (downcase part) ".git")
                            (string-match-p
                             (rx bos (or "aux" "con" "nul" "prn"
                                         (seq (or "com" "lpt") (in "1-9"))) (or "." eos))
                             (downcase part)))))
                 (split-string path "/"))))

(defun ws-review--file (path)
  "Resolve PATH under the review root, rejecting redirected files."
  (unless (ws-review--safe-path-p path) (user-error "Unsafe Git path"))
  (let ((file (expand-file-name path default-directory)))
    (unless (and (file-in-directory-p file default-directory)
                 (not (file-symlink-p file)))
      (user-error "Path outside project or symbolic link"))
    file))

(defun ws-review--parse-status (output)
  "Parse Git porcelain v2 -z OUTPUT.  Split a mixed edit into two rows."
  (let ((records (split-string output "\0" t)) rows)
    (while records
      (let* ((fields (split-string (pop records) " "))
             (type (car fields))
             (xy (cadr fields))
             (n (pcase type ("?" 1) ("1" 8) ("2" 9) ("u" 10)
                       (_ (error "Unexpected Git status record"))))
             (path (string-join (nthcdr n fields) " "))
             (old (and (equal type "2") (pop records))))
        (pcase type
          ("?" (push (ws-review--row 'new path "?") rows))
          ("u" (push (ws-review--row 'conflict path xy nil (seq-take fields n)) rows))
          (_
           ;; Mode and object IDs keep a staged review independent of further edits.
           (unless (eq (aref xy 0) ?.)
             (push (ws-review--row 'index path (substring xy 0 1) old
                                   (mapcar (lambda (i) (nth i fields)) '(3 4 6 7)))
                   rows))
           (unless (eq (aref xy 1) ?.)
             (push (ws-review--row 'work path (substring xy 1)
                                   (and (eq (aref xy 0) ?.) old)
                                   (mapcar (lambda (i) (nth i fields)) '(4 5 7)))
                   rows))))))
    (nreverse rows)))

(defun ws-review--fingerprint (row)
  "Only inspect files being reviewed or already marked."
  (if (eq (ws-review--row-kind row) 'index) 'index
    (let* ((file (ws-review--file (ws-review--row-path row)))
           (attrs (file-attributes file)))
      (cond ((null attrs) 'deleted)
            ((file-attribute-type attrs) (user-error "Not a regular file"))
            ((> (file-attribute-size attrs) (* 4 1024 1024))
             (list (file-attribute-size attrs) (file-attribute-modification-time attrs)))
            (t (with-temp-buffer
                 (set-buffer-multibyte nil)
                 (insert-file-contents-literally file)
                 (secure-hash 'sha256 (current-buffer))))))))

(defun ws-review--stop ()
  (when-let* ((proc ws-review--process))
    (setq ws-review--process nil)
    (delete-process proc)))

(defun ws-review--show (text)
  (let ((inhibit-read-only t))
    (erase-buffer)
    (insert text)
    (goto-char (point-min))
    (set-buffer-modified-p nil)))

(defun ws-review--finish (proc done chunks overflow no-index)
  (when (eq proc ws-review--process)
    (setq ws-review--process nil)
    (cond
     ((or buffer-file-name (buffer-modified-p))
      (message "Review buffer modified, preserving local edits"))
     (overflow (ws-review--show "Review too large (>4M characters)"))
     ((and (eq (process-status proc) 'exit)
           (memq (process-exit-status proc) (if no-index '(0 1) '(0))))
      (funcall done (string-join (nreverse chunks))))
     (t (ws-review--show
         (format "Git exit %s. 按 g 刷新" (process-exit-status proc)))))))

(defun ws-review--git (args done &optional no-index)
  "Run local Git with ARGS and deliver successful output to DONE.
NO-INDEX permits exit status 1 for new files.  Ignore superseded requests."
  (ws-review--stop)
  (add-hook 'kill-buffer-hook #'ws-review--stop nil t)
  (let ((owner (current-buffer))
        (coding (or (bound-and-true-p w32-system-coding-system) 'utf-8-unix))
        (size 0) chunks overflow err)
    ;; A lossy conversion could select a different file.
    (dolist (arg args)
      (unless (equal arg (decode-coding-string (encode-coding-string arg coding) coding))
        (user-error "Path is not representable in %s" coding)))
    (setq err (generate-new-buffer " *review stderr*"))
    (condition-case failure
        (setq ws-review--process
              (make-process
               :name "review-git" :noquery t :connection-type 'pipe
               :command (append (list (or (bound-and-true-p vc-git-program) "git")
                                      "--no-optional-locks" "--literal-pathspecs"
                                      "-c" "core.quotepath=false") args)
               ;; Git for Windows emits UTF-8 but Emacs passes arguments
               ;; through the Windows code page.  Keep these independent.
               :coding (cons 'utf-8-unix coding)
               :stderr err
               :filter (lambda (proc chunk)
                         (if (> (cl-incf size (length chunk)) (* 4 1024 1024))
                             (progn (setq overflow t) (delete-process proc))
                           (push chunk chunks)))
               :sentinel
               (lambda (proc _event)
                 (when (memq (process-status proc) '(exit signal failed closed))
                   (kill-buffer err)
                   (when (buffer-live-p owner)
                     (with-current-buffer owner
                       (ws-review--finish proc done chunks overflow no-index)))))))
      (error (kill-buffer err) (signal (car failure) (cdr failure))))))

(defun ws-review--current ()
  (or ws-review--active (get-text-property (line-beginning-position) 'ws-row)))

(defun ws-review--render (output)
  (let ((selected (ws-review--current)) (inhibit-read-only t)
        (marks (make-hash-table :test #'equal))
        (rows (ws-review--parse-status output)) position)
    (erase-buffer)
    (dolist (row rows)
      (let* ((begin (point))
             (stamp (gethash row ws-review--marks))
             (marked (and stamp (equal stamp (ignore-errors (ws-review--fingerprint row)))))
             (old (ws-review--row-old row)))
        (when marked (puthash row stamp marks))
        (when (equal row selected) (setq position begin))
        (insert (if marked "[x] " "[ ] ")
                (pcase (ws-review--row-kind row)
                  ('index "暂存") ('work "工作") ('new "新增") ('conflict "冲突"))
                " " (ws-review--row-code row) " "
                (if old (concat old " → ") "") (ws-review--row-path row) "\n")
        (put-text-property begin (point) 'ws-row row)))
    (unless rows (insert "没有改动\n"))
    (setq ws-review--marks marks)
    (goto-char (or position (point-min)))
    (set-buffer-modified-p nil)))

(defun ws-review-refresh ()
  "Request a fresh status.  Check reviewed rows for external changes."
  (interactive)
  (unless (ws-review--owned-p (current-buffer) 'ws-review-mode)
    (user-error "Refresh only from an unmodified review list"))
  (ws-review--git '("status" "--porcelain=v2" "-z" "--untracked-files=all" "--renames")
                  #'ws-review--render))

(defun ws-review-mark ()
  "Toggle the review mark for the current snapshot, without touching Git."
  (interactive)
  (let* ((row (or (ws-review--current) (user-error "No change selected")))
         (stamp (ws-review--fingerprint row))
         (panel (or ws-review--panel (current-buffer))))
    (when (and ws-review--active (not (equal stamp ws-review--stamp)))
      (user-error "File changed. Refresh before marking"))
    (unless (ws-review--owned-p panel 'ws-review-mode) (user-error "Reopen the review"))
    (with-current-buffer panel
      (let ((pos (text-property-any (point-min) (point-max) 'ws-row row))
            (inhibit-read-only t) (marked (gethash row ws-review--marks)))
        (unless pos (user-error "Status changed. Reopen the diff"))
        (if marked (remhash row ws-review--marks) (puthash row stamp ws-review--marks))
        (save-excursion
          (goto-char (1+ pos))
          (delete-char 1)
          (insert-and-inherit (if marked " " "x")))
        (set-buffer-modified-p nil)
        (message (if marked "Marked for review" "Reviewed"))))))

(defun ws-review--diff-args (row)
  (let ((path (ws-review--row-path row)) (old (ws-review--row-old row)))
    (ws-review--file path)
    (when old (ws-review--file old))
    (append '("diff" "--no-color" "--no-ext-diff" "--no-textconv" "--unified=3")
            (pcase (ws-review--row-kind row)
              ('new (list "--no-index" "--" "/dev/null" path))
              ('index (append '("--cached" "--find-renames" "--") (delq nil (list old path))))
              (_ (cons "--" (delq nil (list old path))))))))

(defun ws-review-open ()
  "Show a single change in the main window, leaving the list at right."
  (interactive)
  (unless (ws-review--owned-p (current-buffer) 'ws-review-mode)
    (user-error "Open changes from the review list"))
  (let* ((row (or (ws-review--current) (user-error "No change selected")))
         (args (ws-review--diff-args row))
         (panel (current-buffer))
         (stamp (ws-review--fingerprint row))
         ;; Only reuse a working-tree diff from this exact status listing.
         ;; A refresh creates fresh row objects even for unchanged names.
         (index (and (eq (ws-review--row-kind row) 'work)
                     (not (getenv "GIT_INDEX_FILE"))
                     (file-regular-p ".git/index")
                     (let ((a (file-attributes ".git/index")))
                       (list (file-attribute-size a) (file-attribute-modification-time a)
                             (file-attribute-inode-number a))))))
    (unless (ws-review--owned-p ws-review--preview 'ws-review-diff-mode)
      (setq ws-review--preview (generate-new-buffer "*Review diff*"))
      (with-current-buffer ws-review--preview
        (ws-review-diff-mode)
        (setq ws-review--panel panel)))
    (pop-to-buffer ws-review--preview
                   '(display-buffer-reuse-window display-buffer-use-some-window))
    (unless (and index (eq row ws-review--active) (equal stamp ws-review--stamp)
                 (equal index ws-review--index-stamp))
      (setq ws-review--active nil ws-review--stamp nil)
      (ws-review--show "读取差异…")
      (ws-review--git
       args
       (lambda (output)
         (if (string-empty-p output)
             (ws-review--show "没有差异，请刷新列表")
           (ws-review--show output)
           (setq ws-review--active row ws-review--stamp stamp
                 ws-review--index-stamp index)))
       (eq (ws-review--row-kind row) 'new)))))

(defun ws-review--line ()
  "Find the worktree line without trusting file names embedded in patches."
  (save-excursion
    (let ((end (line-beginning-position)))
      (end-of-line)
      (if (not (re-search-backward "^@@ -[0-9,]+ \\+\\([0-9]+\\)" nil t)) 1
        (let ((start (string-to-number (match-string 1))))
          (forward-line 1)
          (max 1 (+ start (if (< (point) end) (count-matches "^[ +]" (point) end) 0))))))))

(defun ws-review--locate (line text)
  "Use LINE as an estimate when unstaged edits move the selected TEXT."
  (goto-char (point-min))
  (forward-line (1- line))
  (when (and text (not (string-blank-p text)))
    (let ((pattern (concat "^" (regexp-quote text) "$")))
      (unless (looking-at-p pattern)
        (let* ((pos (point))
               (prev (save-excursion (re-search-backward pattern (max (point-min) (- pos 65536)) t)))
               (next (save-excursion (and (re-search-forward pattern (min (point-max) (+ pos 65536)) t)
                                          (line-beginning-position)))))
          (cond ((and prev (or (null next) (< (- pos prev) (- next pos)))) (goto-char prev))
                (next (goto-char next))
                (t (message "Line changed. Showing approximate location"))))))))

(defun ws-review-source ()
  "Visit the corresponding worktree line and keep the diff in Xref history."
  (interactive)
  (unless ws-review--active (user-error "No diff selected"))
  (let ((file (ws-review--file (ws-review--row-path ws-review--active)))
        (line (ws-review--line))
        (text (save-excursion
                (beginning-of-line)
                (and (looking-at "[+ ]\\(.*\\)$")
                     (not (looking-at-p "[+][+][+] "))
                     (match-string-no-properties 1)))))
    (unless (and (not (equal (ws-review--row-code ws-review--active) "D"))
                 (file-regular-p file))
      (user-error "No worktree file at this path"))
    (let ((source (find-file-noselect file)))
      (xref-push-marker-stack)
      (switch-to-buffer source)
      (ws-review--locate line text))))

(defun ws-review-back ()
  (interactive)
  (let ((panel ws-review--panel))
    (quit-window)
    (when-let* (((buffer-live-p panel)) (window (get-buffer-window panel)))
      (select-window window))))

(defvar-keymap ws-review-mode-map
  :parent special-mode-map
  "RET" #'ws-review-open "g" #'ws-review-refresh "m" #'ws-review-mark
  "j" #'next-line "k" #'previous-line)

(define-derived-mode ws-review-mode special-mode "Review"
  "Read-only Git change list."
  (setq-local header-line-format " RET 差异    m 已审    g 刷新    q 关闭"
              ws-review--marks (make-hash-table :test #'equal)
              truncate-lines t)
  (hl-line-mode 1))

;; Keep mutation bindings from Diff mode out of this view.
(defvar-keymap ws-review-diff-mode-map
  :parent special-mode-map
  "<f7>" #'diff-hunk-next "S-<f7>" #'diff-hunk-prev
  "j" #'next-line "k" #'previous-line "m" #'ws-review-mark
  "RET" #'ws-review-source "q" #'ws-review-back "g" #'ws-review)

(define-derived-mode ws-review-diff-mode diff-mode "Review diff"
  "Diff highlighting and navigation without patch editing bindings."
  (setq-local header-line-format " F7 / Shift+F7 差异    RET 工作文件    m 已审    q 返回"
              diff-mode-read-only nil diff-font-lock-syntax nil
              diff-refine 'navigation buffer-read-only t))

;;;###autoload
(defun ws-review ()
  "Open or refresh the right-hand change list for this project."
  (interactive)
  (let ((root (or (ws-project-root) (user-error "No project"))))
    (when (file-remote-p root) (user-error "Local projects only"))
    (unless (file-exists-p (expand-file-name ".git" root)) (user-error "Not a Git root"))
    (let ((panel (or (cl-find-if
                      (lambda (buf)
                        (and (ws-review--owned-p buf 'ws-review-mode)
                             (equal (buffer-local-value 'default-directory buf) root)))
                      (buffer-list))
                     (with-current-buffer (generate-new-buffer "*Review*")
                       (ws-review-mode)
                       (setq default-directory root)
                       (current-buffer)))))
      (select-window (display-buffer-in-side-window panel '((side . right) (window-width . 46))))
      (ws-review-refresh))))

(defun ws-review--copy (context)
  (let* ((root (and buffer-file-name (ws-project-root)))
         (region (use-region-p))
         (beg (if region (region-beginning) (line-beginning-position)))
         (end (if region (region-end) (line-end-position)))
         (first (line-number-at-pos beg t))
         (last (line-number-at-pos (max beg (1- end)) t)))
    (unless (and root (not (file-remote-p root)) (file-in-directory-p buffer-file-name root))
      (user-error "Select a local project file"))
    (let* ((path (file-relative-name buffer-file-name root))
           (location (format "%s:%d%s" path first (if (= first last) "" (format "-%d" last)))))
      (unless (ws-review--safe-path-p path) (user-error "Expected a relative project path"))
      (gui-set-selection 'CLIPBOARD
                         (if context (concat location "\n" (buffer-substring-no-properties beg end))
                           location))
      (message "Copied %s" location))))

;;;###autoload
(defun ws-review-copy-location ()
  "Copy the relative file name and absolute line range to the OS clipboard."
  (interactive)
  (ws-review--copy nil))

;;;###autoload
(defun ws-review-copy-context ()
  "Copy a location followed by the selection or current line."
  (interactive)
  (ws-review--copy t))

(provide 'ws-review)
;;; ws-review.el ends here
