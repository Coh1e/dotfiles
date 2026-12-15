;;; my-edit.el --- Modal editing and opt-in language services -*- lexical-binding: t; -*-

;;; Commentary:

;; Enable Evil locally in editing buffers and keep Dired's native bindings.
;; The entry point loads this library after the shared file policy.  The
;; input method follows Evil state changes through my-input.el.
;;
;; Four policies have independent lifetimes:
;;   Close decisions   one ordinary, non-waiting client request
;;   Source display    one major mode activation in an eligible buffer
;;   Eglot opt-in      one project root and major mode in this session
;;   Wheel animation   one buffer and window until interrupted or drained
;;
;; Use `my-language-start' only in a trusted project.  Neither syntax
;; highlighting nor browsing the local index requires a running server.
;; The Windows timing module is optional.  Standard pixel scrolling
;; handles display layouts that cannot be advanced by whole text lines.

;;; Code:

;;; Local Evil setup

(require 'my-core)
(setq evil-undo-system 'undo-redo
      evil-normal-state-cursor 'box
      evil-visual-state-cursor 'box
      evil-insert-state-cursor '(bar . 2)
      evil-replace-state-cursor '(hbar . 2)
      evil-echo-state nil
      echo-keystrokes 0.05)
(require 'evil)
;; Evil 1.15's post-command hook reads this list even in local-only use.
;; The global mode normally initializes it, but would also take over Dired.
(defvar evil-mode-buffers nil)
(require 'my-input)
(my-input-mode 1)
(autoload 'eglot-ensure "eglot" nil nil)

;;; Closing a client without losing edits

;; A no-wait client can disappear while its modified buffers live on.
(defun my-close-files (buffers)
  "Resolve pending edits in BUFFERS before a client closes.
Ask once per modified file buffer.  Collect all decisions before
applying any of them, so cancelling a prompt leaves all edits intact.

Save writes the visited file.  Discard reverts an existing file or
kills a buffer with no disk copy.  Refuse a stale decision if the
file name or character modification tick changed after prompting.
An error stops processing without undoing completed operations."
  (let (choices)
    (dolist (buf (delete-dups (copy-sequence buffers)))
      (when (buffer-live-p buf)
        (with-current-buffer buf
          (when (and buffer-file-name (buffer-modified-p))
            (let* ((tick (buffer-chars-modified-tick))
                   (file buffer-file-name)
                   (key (read-char-choice
                         (format "%s 有改动  [s]保存  [d]放弃  [c]取消关闭 "
                                 (buffer-name))
                         '(?s ?d ?c))))
              (when (eq key ?c) (signal 'quit nil))
              (push (list buf key tick file) choices))))))
    (pcase-dolist (`(,buf ,key ,tick ,file) (nreverse choices))
      (with-current-buffer buf
        (unless (and (= tick (buffer-chars-modified-tick))
                     (equal file buffer-file-name))
          (user-error "文件已变化，取消关闭"))
        (cond ((eq key ?s) (save-buffer))
              ((file-exists-p file) (revert-buffer t t t))
              ;; No disk version to restore for a newly created file.
              (t (set-buffer-modified-p nil)
                 (unwind-protect
                     (kill-buffer buf)
                   (when (buffer-live-p buf)
                     (with-current-buffer buf (set-buffer-modified-p t)))))))
      (when (and (buffer-live-p buf) (buffer-modified-p buf))
        (user-error "文件仍有改动，取消关闭")))))

(defun my-close-frame-files (frame)
  "Check modified file buffers before closing FRAME.
If another visible top-level user frame remains, consider only the
buffers displayed in FRAME.  Otherwise include hidden file buffers.
Child frames and the daemon terminal do not count as user frames."
  (with-selected-frame frame
    (my-close-files
     (if (seq-some (lambda (other)
                     (and (not (eq frame other)) (frame-visible-p other)
                          (not (frame-parent other))
                          (not (eq other terminal-frame))))
                   (frame-list))
         (mapcar #'window-buffer (window-list frame 'no-minibuffer))
       (buffer-list)))))

(defun my-close-title (event)
  "Check the no-wait client frame targeted by close EVENT.
Use the event target even if another frame currently has focus."
  (let ((frame (posn-window (event-start event))))
    (when (eq (frame-parameter frame 'client) 'nowait)
      (my-close-frame-files frame))))

(defun my-close-terminal (original arg)
  "Guard an ordinary client exit, delegating to ORIGINAL with ARG otherwise.
Preserve the standard behavior for explicit prefix arguments and
waiting clients.  After confirmation, delete only the selected frame."
  (if (or arg (not (eq (frame-parameter nil 'client) 'nowait)))
      (funcall original arg)
    (my-close-frame-files (selected-frame))
    (delete-frame)))

(defun my-close-evil (&optional force)
  "Check the scope of an Evil quit unless FORCE is non-nil.
For a no-wait client, check just the selected split if others remain.
The last split follows the same policy as closing the whole frame."
  (when (and (not force) (eq (frame-parameter nil 'client) 'nowait))
    (if (one-window-p t)
        (my-close-frame-files (selected-frame))
      (my-close-files (list (window-buffer))))))

(advice-add 'handle-delete-frame :before #'my-close-title)
(advice-add 'server-save-buffers-kill-terminal :around #'my-close-terminal)
(advice-add 'evil-quit :before #'my-close-evil)

;;; Source display and local symbol navigation

(setq eglot-sync-connect nil
      eglot-send-changes-idle-time 0.2
      eglot-events-buffer-config '(:size 0)
      eglot-autoshutdown t
      eglot-confirm-server-edits t
      zig-format-on-save nil)
(add-to-list 'auto-mode-alist '("[.]zig\\'" . zig-mode))
(require 'which-func)
(setq which-func-modes '(rust-ts-mode go-ts-mode zig-mode c-ts-mode c++-ts-mode)
      which-func-display 'mode
      which-func-unknown ""
      which-func-maxout my-light-size)
(which-function-mode 1)

(defun my-source-wrap ()
  "Toggle visual wrapping for the current source buffer.
Prefer word boundaries and contextual indentation on continuation
lines.  Keep logical line motion and the underlying text unchanged.
Wrapped buffers use standard pixel scrolling."
  (interactive)
  (toggle-truncate-lines)
  (setq-local word-wrap (not truncate-lines))
  (visual-wrap-prefix-mode (if truncate-lines -1 1)))

(defvar cc-imenu-c++-generic-expression)
(defvar-local my-c++-saved-defun nil
  "Original function-name callback while the C++ index fallback is active.")
(defun my-c++-index (original)
  "Call ORIGINAL and recover C++ functions hidden by namespace macros.
Try the CC Mode index only if the parse has errors and the original
index is empty or contains only variables.  A usable fallback lets
Which Function consult Imenu.  Restore the saved callback when the
parser recovers, unless another package has supplied one."
  (let* ((index (funcall original))
         (fallback
          (and (seq-every-p (lambda (group) (equal (car group) "Variable")) index)
               (treesit-node-check (treesit-buffer-root-node) 'has-error)
               (require 'cc-menus)
               (imenu--generic-function cc-imenu-c++-generic-expression))))
    ;; A non-nil add-log callback prevents Which Function consulting Imenu.
    (cond ((and fallback add-log-current-defun-function)
           (setq my-c++-saved-defun add-log-current-defun-function)
           (setq-local add-log-current-defun-function nil))
          ((and (not fallback) my-c++-saved-defun)
           (unless add-log-current-defun-function
             (setq-local add-log-current-defun-function my-c++-saved-defun))
           (setq my-c++-saved-defun nil)))
    (or fallback index)))

(define-minor-mode my-source-index-mode
  "Toggle file-local symbol navigation and visual wrapping commands.
Use \\<my-source-index-mode-map>\\[imenu] to select a symbol or
\\[my-source-wrap] to change how long lines are displayed."
  :keymap (define-keymap "C-c i" #'imenu "C-c w" #'my-source-wrap))

(defun my-source-reading ()
  "Set up local reading aids after the major mode has initialized.
Below `my-light-size', highlight the current line and function names,
enable index commands and request detailed Tree-sitter faces when
a parser exists.  Larger buffers skip the function-name indicator."
  (if (>= (my-buffer-bytes) my-light-size)
      (setq-local which-func-mode nil)
    (my-source-index-mode 1)
    (face-remap-add-relative 'font-lock-function-name-face :weight 'bold)
    (hl-line-mode 1)
    (when (eq major-mode 'go-ts-mode) (setq-local tab-width 4))
    (when (eq major-mode 'c++-ts-mode)
      (add-function :around (local 'imenu-create-index-function) #'my-c++-index))
    (when (and (treesit-available-p) (treesit-parser-list))
      (setq-local treesit-font-lock-level 4)
      (treesit-font-lock-recompute-features))))
(dolist (hook '(rust-ts-mode-hook go-ts-mode-hook zig-mode-hook
                c-ts-mode-hook c++-ts-mode-hook))
  (add-hook hook #'my-source-reading 90))
(when (treesit-available-p)
  (add-to-list 'treesit-extra-load-path (expand-file-name "tree-sitter" my-data))
  (dolist (pair '((c-mode c-ts-mode c) (c++-mode c++-ts-mode cpp)
                  (python-mode python-ts-mode python) (lua-mode lua-ts-mode lua)
                  (js-mode js-ts-mode javascript) (java-mode java-ts-mode java)
                  (css-mode css-ts-mode css) (js-json-mode json-ts-mode json)))
    (when (and (fboundp (cadr pair))
               (file-exists-p (expand-file-name
                               (format "tree-sitter/libtree-sitter-%s.dll" (nth 2 pair))
                               my-data)))
      (add-to-list 'major-mode-remap-alist (cons (car pair) (cadr pair))))))

;;; Language servers and session opt-in

(defvar w32-pipe-buffer-size)
(with-eval-after-load 'eglot
  (when (eq system-type 'windows-nt)
    (add-to-list 'eglot-server-programs
                 `(((c-ts-mode :language-id "c") (c++-ts-mode :language-id "cpp"))
                   . ("clangd" :initializationOptions
                      (:fallbackFlags
                       ["--target=x86_64-w64-windows-gnu"
                        ,(concat "--sysroot=" (expand-file-name "~/.local/opt/mingw-winlibs"))])))))
  (add-to-list 'eglot-ignored-server-capabilities :completionProvider)
  (defclass my-zls-server (eglot-lsp-server) ())
  ;; jsonrpc creates the pipe inside initialize-instance, including on
  ;; automatic reconnects. A full small pipe blocks redisplay during didOpen.
  (cl-defmethod initialize-instance :around ((_server my-zls-server) &optional _slots)
    (if (eq system-type 'windows-nt)
        (let ((w32-pipe-buffer-size (max w32-pipe-buffer-size (* 1024 1024))))
          (cl-call-next-method))
      (cl-call-next-method)))
  ;; ZLS 0.17 rejects the empty params object Eglot sends on exit.
  (cl-defmethod jsonrpc-convert-to-endpoint
      ((_server my-zls-server) _message (_subtype (eql notification)))
    (let* ((wire (cl-call-next-method))
           (params (plist-get wire :params)))
      (when (and (equal (plist-get wire :method) "exit")
                 (hash-table-p params) (zerop (hash-table-count params)))
        (setq wire (copy-sequence wire))
        (cl-remf wire :params))
      wire))
  (add-to-list 'eglot-server-programs
               '((zig-mode zig-ts-mode) . (my-zls-server "zls" :initializationOptions
                                                         (:enable_build_on_save :json-false)))))
(defvar my-enabled-projects nil
  "Session-local list of (ROOT . MODE) pairs opted into Eglot.
ROOT is an absolute directory and MODE is a major mode symbol.
Membership records a request, not the health of a server process.")

(defun my-language-start ()
  "Start or reconnect Eglot for the current trusted source file.
The file must be local and the buffer smaller than `my-light-size'.
When a root is known, remember its pairing with this major mode for
later visits.  Connection is asynchronous and can still fail.
The caller decides whether the project is trustworthy."
  (interactive)
  (unless (and buffer-file-name (not (file-remote-p buffer-file-name))
               (< (my-buffer-bytes) my-light-size))
    (user-error "Select a local source file below 2 MiB"))
  (require 'eglot)
  (if (eglot-managed-p) (eglot-reconnect (eglot-current-server))
    (call-interactively #'eglot))
  (when-let* ((root (my-project-root)))
    (cl-pushnew (cons root major-mode) my-enabled-projects :test #'equal)))

(defun my-managed ()
  "Keep Eglot navigation and documentation without inline suggestions.
Remove its completion function locally and disable inlay hints when
available.  Leave other completion providers alone."
  (when (bound-and-true-p eglot--managed-mode)
    (remove-hook 'completion-at-point-functions #'eglot-completion-at-point t)
    (when (fboundp 'eglot-inlay-hints-mode) (eglot-inlay-hints-mode -1))))
(add-hook 'eglot-managed-mode-hook #'my-managed)

;;; On-demand version control marks

;; Keep the native VC bindings even when the fringe is enabled.
(with-eval-after-load 'diff-hl
  (setq minor-mode-map-alist (assq-delete-all 'diff-hl-mode minor-mode-map-alist)))

(defun my-diff-gutter ()
  "Toggle version control change marks in the current buffer.
Load Diff-Hl on demand and refresh VC state before enabling marks.
Keep the standard VC bindings while the marks are visible."
  (interactive)
  (require 'diff-hl)
  (if (bound-and-true-p diff-hl-mode) (diff-hl-mode -1)
    (vc-refresh-state)
    (diff-hl-mode 1)))

;;; Wheel animation and timer ownership

(require 'pixel-scroll)

(declare-function my-frame-precision "emacs-frame" (enable))
(declare-function my-frame-delay "emacs-frame" ())
(when (and (eq system-type 'windows-nt) (not noninteractive)
           (fboundp 'module-load) (not (fboundp 'my-frame-delay)))
  (let ((dll (expand-file-name "modules/emacs-frame.dll" my-data)))
    (when (file-regular-p dll)
      (condition-case err (module-load dll)
        (error (display-warning 'my-edit (error-message-string err)))))))

(defvar my-scroll-owner nil
  "Buffer owning the current animation, or nil when scrolling is idle.")
(defvar-local my-scroll-timer nil
  "Pending one-shot animation timer for this buffer, or nil.")
(defvar-local my-scroll-pixels 0
  "Signed pixel distance still to travel in this buffer.")
(defvar-local my-scroll-window nil
  "Window receiving this buffer's pending scroll distance.")
(defvar-local my-scroll-time nil
  "Time of the previous step in seconds, or nil before the first step.")
(defvar-local my-scroll-fine nil
  "Non-nil for a high-resolution wheel event with a pixel delta.")
(defvar my-scroll-gc-timer nil
  "Idle timer shared across buffers for restoring the GC threshold.")
(defvar my-scroll-gc-before nil
  "Previous GC threshold in bytes, or nil when no change is pending.")
(defconst my-scroll-gc-limit (* 64 1024 1024)
  "Temporary GC threshold in bytes for a burst of wheel events.")

(defun my-scroll-restore-gc ()
  "Restore the previous GC threshold after an idle interval.
Cancel the pending timer and relinquish ownership.  Preserve a value
changed by another component during the animation."
  (when (timerp my-scroll-gc-timer) (cancel-timer my-scroll-gc-timer))
  (setq my-scroll-gc-timer nil)
  (when (and my-scroll-gc-before (= gc-cons-threshold my-scroll-gc-limit))
    (setq gc-cons-threshold my-scroll-gc-before))
  (setq my-scroll-gc-before nil))

(defun my-scroll-reserve-gc ()
  "Reserve allocation headroom for a burst of wheel events.
Raise only a smaller threshold and schedule one restoration after
half a second of idle time.  Share that timer across buffers."
  (when (and (not my-scroll-gc-timer) (< gc-cons-threshold my-scroll-gc-limit))
    (setq my-scroll-gc-timer (run-with-idle-timer 0.5 nil #'my-scroll-restore-gc)
          my-scroll-gc-before gc-cons-threshold
          gc-cons-threshold my-scroll-gc-limit)))

(defun my-scroll-stop ()
  "Cancel this buffer's timer and discard its remaining pixels.
Only the owner removes the shared command hook and releases Windows
timer precision.  The GC restoration timer has a separate lifetime."
  (when (timerp my-scroll-timer) (cancel-timer my-scroll-timer))
  (setq my-scroll-timer nil my-scroll-window nil my-scroll-pixels 0
        my-scroll-time nil my-scroll-fine nil)
  (when (eq my-scroll-owner (current-buffer))
    (setq my-scroll-owner nil)
    (remove-hook 'pre-command-hook #'my-scroll-check)
    (remove-hook 'change-major-mode-hook #'my-scroll-stop t)
    (when (fboundp 'my-frame-precision) (my-frame-precision nil))))

(defun my-scroll-check ()
  "Stop the current owner's animation before an unrelated command.
A wheel command in the same buffer may extend the pending distance."
  (when (and (buffer-live-p my-scroll-owner)
             (not (and (memq this-command '(mwheel-scroll my-wheel)) (eq my-scroll-owner (current-buffer)))))
    (with-current-buffer my-scroll-owner (my-scroll-stop))))

(defun my-scroll-lines (distance)
  "Advance the selected window by signed pixel DISTANCE.
Convert whole rows into a new window start and retain the remainder
as a pixel offset.  Keep point visible to avoid automatic recentering.
Delegate to native pixel scrolling when the target cannot be treated
as a uniform, visible text row."
  (let* ((height (default-line-height))
         (px (+ distance (window-vscroll nil t)))
         (amount (floor px height))
         (partial (mod px height))
         (start (window-start))
         (pos (save-excursion
                (goto-char start)
                (when (and (bolp) (zerop (forward-line amount))
                           (< (point) (point-max))) (point)))))
    (if (or (null pos) (invisible-p pos) (not (zerop (window-hscroll)))
            (get-char-property pos 'display) (get-char-property pos 'line-height))
        (if (> distance 0) (pixel-scroll-precision-scroll-down distance)
          (pixel-scroll-precision-scroll-up (- distance)))
      (unless (= pos start) (set-window-start nil pos t))
      (set-window-vscroll nil partial t t)
      ;; Keep point on a fully visible line so redisplay won't recenter.
      (cond ((or (< (point) pos)
                 (and (> partial 0)
                      (<= (point) (save-excursion (goto-char pos) (line-end-position)))))
             (goto-char pos)
             (when (and (> partial 0) (< (line-end-position) (point-max)))
               (forward-line 1)))
            ((< distance 0)
             (let ((end (save-excursion
                          (goto-char pos)
                          (forward-line (max 1 (floor (- (window-text-height nil t) partial)
                                                      height)))
                          (point))))
               (when (>= (point) end) (goto-char end) (forward-line -1))))))))

(defun my-scroll-step (win buf)
  "Advance one animation step in WIN for owner buffer BUF.
Estimate the fraction to consume from elapsed time and input type.
Schedule one successor while pixels remain.  On completion, lost
visibility or an error, release the timer request.  Ignore callbacks
whose owner has already changed."
  (when (and (buffer-live-p buf) (eq my-scroll-owner buf))
    (with-current-buffer buf
      (setq my-scroll-timer nil)
      (unwind-protect
          (when (and (window-live-p win) (eq (window-buffer win) buf)
                     (eq (frame-visible-p (window-frame win)) t)
                     (> (window-text-height win t) (default-line-height))
                     (not (zerop my-scroll-pixels)))
            (with-selected-window win
              ;; After a stall, use a short initial interval rather than
              ;; treating the whole pause as one animation step.  Clamp
              ;; each step to the remainder so rounding cannot overshoot.
              (let* ((now (float-time))
                     (dt (and my-scroll-time (- now my-scroll-time)))
                     (elapsed (if (and dt (< 0 dt 0.055)) dt 0.005))
                     (left (abs my-scroll-pixels))
                     (tau (if my-scroll-fine 0.007 0.024))
                     (fraction (- 1 (exp (/ (- elapsed) tau))))
                     (step (min left (max (if my-scroll-fine 4 2) (round (* left fraction)))))
                     (distance (if (> my-scroll-pixels 0) step (- step))))
                (setq my-scroll-time now)
                (condition-case nil
                    (progn (my-scroll-lines distance) (cl-decf my-scroll-pixels distance))
                  ((beginning-of-buffer end-of-buffer) (setq my-scroll-pixels 0)))
                (unless (zerop my-scroll-pixels)
                  (let ((us (or (and (fboundp 'my-frame-delay) (my-frame-delay)) 1000)))
                    (setq my-scroll-timer
                          (run-at-time (* us 0.000001) nil #'my-scroll-step win buf)))))))
        (unless my-scroll-timer (my-scroll-stop))))))

(defun my-wheel (event)
  "Handle a vertical wheel EVENT in the target source window.
Accumulate pixel deltas or three text lines per discrete step.
A direction reversal discards the old remainder.  Use standard pixel
scrolling for wrapped, folded or otherwise unsuitable views and for
fine input without a usable timing backend."
  (interactive "e")
  (let ((win (mwheel-event-window event)))
    (when (and my-scroll-window (not (eq my-scroll-window win))) (my-scroll-stop))
    (if (or (not (window-live-p win))
            (not (eq (window-buffer win) (current-buffer)))
            (and (nth 4 event)
                 (or (not (fboundp 'my-frame-delay))
                     (> (abs (cdr (nth 4 event))) (default-line-height))))
            (not (derived-mode-p 'prog-mode)) (not truncate-lines) selective-display
            (bound-and-true-p visual-line-mode) (bound-and-true-p hs-minor-mode)
            (bound-and-true-p vlf-mode) (bound-and-true-p outline-minor-mode)
            (not (display-graphic-p)))
        (progn (my-scroll-stop) (pixel-scroll-precision event))
      (let* ((fine (nth 4 event))
             (direction (if (eq (event-basic-type event) 'wheel-down) 1 -1))
             (pixels (if fine (- (round (cdr fine)))
                       (* 3 direction (default-line-height) (event-line-count event)))))
        (setq my-scroll-fine (and fine t))
        (when (< (* pixels my-scroll-pixels) 0) (setq my-scroll-pixels 0))
        (cl-incf my-scroll-pixels pixels)
        (unless my-scroll-timer
          (my-scroll-reserve-gc)
          (setq my-scroll-window win my-scroll-owner (current-buffer))
          (add-hook 'pre-command-hook #'my-scroll-check)
          (add-hook 'change-major-mode-hook #'my-scroll-stop nil t)
          (when (fboundp 'my-frame-precision) (my-frame-precision t))
          (my-scroll-step win (current-buffer)))))))

(defvar my-wheel-running nil
  "Non-nil while dispatching a wheel event through pixel scrolling.")
(defun my-scroll-event (original event &optional arg)
  "Route eligible vertical wheel events to `my-wheel'.
Call ORIGINAL with EVENT and ARG for modified input, nested calls
and buffers outside graphical Evil programming sessions."
  (if (and (not my-wheel-running) (not arg)
           (memq (car-safe event) '(wheel-up wheel-down))
           (derived-mode-p 'prog-mode) (bound-and-true-p evil-local-mode)
           (display-graphic-p))
      ;; Pixel scrolling can fall back to mwheel-scroll for discrete steps.
      (let ((my-wheel-running t)) (my-wheel event))
    (funcall original event arg)))

(when (eq system-type 'windows-nt)
  (advice-add 'mwheel-scroll :around #'my-scroll-event))

;;; Per-buffer activation and redisplay

(defun my-show-motion ()
  "Redisplay a completed Normal motion before unrelated idle work.
Skip keyboard macros, queued input and nonselected buffers."
  (when (and (memq this-command '(evil-next-line evil-previous-line
                                  evil-forward-char evil-backward-char))
             (evil-normal-state-p)
             (not executing-kbd-macro)
             (not (input-pending-p))
             (eq (current-buffer) (window-buffer)))
    (redisplay t)))

(defun my-edit-setup ()
  "Initialize local editing behavior for the current buffer.
Keep external language syntax and indentation while using programming
bindings.  Exclude internal and special buffers from Evil setup.
Install graphical Windows motion hooks locally and request Eglot only
for a small programming buffer with a matching session opt-in."
  ;; Keep the syntax and indentation of external language modes.
  (when (memq major-mode '(zig-mode lua-mode powershell-mode))
    (use-local-map (copy-keymap prog-mode-map)))
  (unless (or (minibufferp) (derived-mode-p 'special-mode 'diff-mode 'so-long-mode)
              (string-prefix-p " " (buffer-name)))
    (evil-local-mode 1)
    (when (and (eq system-type 'windows-nt) (display-graphic-p))
      (setq-local make-cursor-line-fully-visible nil
                  scroll-margin 0
                  mwheel-coalesce-scroll-events nil
                  pixel-scroll-precision-use-momentum nil
                  pixel-scroll-precision-interpolate-mice nil)
      (add-hook 'post-command-hook #'my-show-motion 95 t)
      (add-hook 'kill-buffer-hook #'my-scroll-stop nil t))
    (when (and buffer-file-name my-enabled-projects
               (derived-mode-p 'prog-mode) (< (my-buffer-bytes) my-light-size)
               (not (active-minibuffer-window))
               (member (cons (my-project-root) major-mode) my-enabled-projects))
      (eglot-ensure))))
(dolist (hook '(prog-mode-hook text-mode-hook conf-mode-hook))
  (add-hook hook #'my-edit-setup))
(add-hook 'find-file-hook
          (lambda () (when (and (eq major-mode 'fundamental-mode) buffer-file-name)
                       (my-edit-setup))))

(provide 'my-edit)
;;; my-edit.el ends here
