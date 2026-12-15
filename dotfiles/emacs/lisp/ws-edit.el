;;; ws-edit.el --- Modal editing and opt-in language services -*- lexical-binding: t; -*-

(require 'ws-core)
(setq evil-want-C-u-scroll t
      evil-want-C-i-jump t
      evil-want-keybinding nil
      evil-undo-system 'undo-redo
      evil-normal-state-cursor 'box
      evil-visual-state-cursor 'box
      evil-insert-state-cursor '(bar . 2)
      evil-replace-state-cursor '(hbar . 2)
      evil-echo-state nil
      select-enable-clipboard nil
      select-enable-primary nil
      echo-keystrokes 0.05)
(require 'evil)
;; Evil 1.15's post-command hook consults this list even in local-only use.
;; The global mode normally initializes it, but would also take over Dired.
(defvar evil-mode-buffers nil)
(require 'ws-input)
(ws-input-mode 1)
(autoload 'flymake-goto-next-error "flymake" nil t)
(autoload 'flymake-goto-prev-error "flymake" nil t)
(autoload 'eglot-rename "eglot" nil t)
(autoload 'eglot-code-actions "eglot" nil t)
(autoload 'eglot-ensure "eglot" nil nil)

(setq eglot-sync-connect nil
      eglot-send-changes-idle-time 0.2
      eglot-events-buffer-config '(:size 0)
      eglot-autoshutdown t
      eglot-confirm-server-edits t
      corfu-auto nil
      corfu-cycle t
      corfu-preselect 'prompt
      zig-format-on-save nil)
(add-to-list 'auto-mode-alist '("[.]zig\\'" . zig-mode))
(when (treesit-available-p)
  (add-to-list 'treesit-extra-load-path (expand-file-name "tree-sitter" ws-data))
  (dolist (pair '((c-mode c-ts-mode c) (c++-mode c++-ts-mode cpp)
                  (python-mode python-ts-mode python) (lua-mode lua-ts-mode lua)
                  (js-mode js-ts-mode javascript) (java-mode java-ts-mode java)
                  (css-mode css-ts-mode css) (js-json-mode json-ts-mode json)))
    (when (and (fboundp (cadr pair))
               (file-exists-p (expand-file-name
                               (format "tree-sitter/libtree-sitter-%s.dll" (nth 2 pair))
                               ws-data)))
      (add-to-list 'major-mode-remap-alist (cons (car pair) (cadr pair))))))
(defvar w32-pipe-buffer-size)
(with-eval-after-load 'eglot
  (defclass ws-zls-server (eglot-lsp-server) ())
  ;; jsonrpc creates the pipe inside initialize-instance, including on
  ;; automatic reconnects. A full small pipe blocks redisplay during didOpen.
  (cl-defmethod initialize-instance :around ((_server ws-zls-server) &optional _slots)
    (if (eq system-type 'windows-nt)
        (let ((w32-pipe-buffer-size (max w32-pipe-buffer-size (* 1024 1024))))
          (cl-call-next-method))
      (cl-call-next-method)))
  ;; ZLS 0.17 rejects the empty params object Eglot sends on exit.
  (cl-defmethod jsonrpc-convert-to-endpoint
      ((_server ws-zls-server) _message (_subtype (eql notification)))
    (let* ((wire (cl-call-next-method))
           (params (plist-get wire :params)))
      (when (and (equal (plist-get wire :method) "exit")
                 (hash-table-p params) (zerop (hash-table-count params)))
        (setq wire (copy-sequence wire))
        (cl-remf wire :params))
      wire))
  (add-to-list 'eglot-server-programs
               '((zig-mode zig-ts-mode) . (ws-zls-server "zls" :initializationOptions
                                                         (:enable_build_on_save :json-false)))))
(defvar ws-enabled-projects nil)

(defun ws-language-start ()
  "Start a language server for this trusted project and major mode."
  (interactive)
  (unless (and buffer-file-name (not (file-remote-p buffer-file-name))
               (< (ws-buffer-bytes) ws-light-size))
    (user-error "Select a local source file below 2 MiB"))
  (require 'eglot)
  (if (eglot-managed-p) (eglot-reconnect (eglot-current-server))
    (call-interactively #'eglot))
  (when-let* ((root (ws-project-root)))
    (cl-pushnew (cons root major-mode) ws-enabled-projects :test #'equal)))

(defun ws-managed ()
  (when (bound-and-true-p eglot--managed-mode)
    (when (fboundp 'eglot-inlay-hints-mode) (eglot-inlay-hints-mode -1))
    (evil-local-set-key 'normal (kbd "g d") #'xref-find-definitions)
    (evil-local-set-key 'normal (kbd "g r") #'xref-find-references)))
(add-hook 'eglot-managed-mode-hook #'ws-managed)

(defun ws-diff-gutter ()
  "Enable change marks explicitly, avoiding Git probes on every file visit."
  (interactive)
  (require 'diff-hl)
  (if (bound-and-true-p diff-hl-mode) (diff-hl-mode -1)
    (vc-refresh-state)
    (diff-hl-mode 1)))

(defun ws-copy ()
  (interactive)
  (unless (use-region-p) (user-error "Select text first"))
  (gui-set-selection 'CLIPBOARD (buffer-substring-no-properties (region-beginning) (region-end))))
(defun ws-paste ()
  (interactive)
  (barf-if-buffer-read-only)
  (let ((text (gui-get-selection 'CLIPBOARD 'STRING)))
    (unless (stringp text) (user-error "No text on clipboard"))
    (when (use-region-p) (delete-region (region-beginning) (region-end)))
    (insert-for-yank text)))

(defun ws-toggle-evil ()
  (interactive)
  (if (evil-emacs-state-p) (evil-normal-state) (evil-emacs-state)))

(defun ws-new ()
  (interactive)
  (switch-to-buffer (generate-new-buffer "Untitled"))
  (text-mode))

(require 'pixel-scroll)

(declare-function ws-frame-precision "emacs-frame" (enable))
(declare-function ws-frame-delay "emacs-frame" ())
(when (and (eq system-type 'windows-nt) (not noninteractive)
           (fboundp 'module-load) (not (fboundp 'ws-frame-delay)))
  (let ((dll (expand-file-name "modules/emacs-frame.dll" ws-data)))
    (when (file-regular-p dll)
      (condition-case err (module-load dll)
        (error (display-warning 'ws-edit (error-message-string err)))))))

(defvar ws-scroll-owner nil)
(defvar-local ws-scroll-timer nil)
(defvar-local ws-scroll-pixels 0)
(defvar-local ws-scroll-window nil)
(defvar-local ws-scroll-time nil)
(defvar-local ws-scroll-fine nil)
(defvar ws-scroll-gc-timer nil)
(defvar ws-scroll-gc-before nil)
(defconst ws-scroll-gc-limit (* 64 1024 1024))

(defun ws-scroll-restore-gc ()
  "Restore our temporary allocation margin without overwriting other changes."
  (when (timerp ws-scroll-gc-timer) (cancel-timer ws-scroll-gc-timer))
  (setq ws-scroll-gc-timer nil)
  (when (and ws-scroll-gc-before (= gc-cons-threshold ws-scroll-gc-limit))
    (setq gc-cons-threshold ws-scroll-gc-before))
  (setq ws-scroll-gc-before nil))

(defun ws-scroll-reserve-gc ()
  "Allow a burst of redraws until the next pause. Keep collection bounded."
  (when (and (not ws-scroll-gc-timer) (< gc-cons-threshold ws-scroll-gc-limit))
    (setq ws-scroll-gc-timer (run-with-idle-timer 0.5 nil #'ws-scroll-restore-gc)
          ws-scroll-gc-before gc-cons-threshold
          gc-cons-threshold ws-scroll-gc-limit)))

(defun ws-scroll-stop ()
  "Stop the animation and balance the Windows timer request."
  (when (timerp ws-scroll-timer) (cancel-timer ws-scroll-timer))
  (setq ws-scroll-timer nil ws-scroll-window nil ws-scroll-pixels 0
        ws-scroll-time nil ws-scroll-fine nil)
  (when (eq ws-scroll-owner (current-buffer))
    (setq ws-scroll-owner nil)
    (remove-hook 'pre-command-hook #'ws-scroll-check)
    (remove-hook 'change-major-mode-hook #'ws-scroll-stop t)
    (when (fboundp 'ws-frame-precision) (ws-frame-precision nil))))

(defun ws-scroll-check ()
  (when (and (buffer-live-p ws-scroll-owner)
             (not (and (eq this-command 'ws-wheel) (eq ws-scroll-owner (current-buffer)))))
    (with-current-buffer ws-scroll-owner (ws-scroll-stop))))

(defun ws-scroll-lines (distance)
  "Advance by signed pixel DISTANCE on uniform, unwrapped source lines."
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

(defun ws-scroll-step (win buf)
  "Ease the remaining distance using elapsed time and the desktop refresh period."
  (when (and (buffer-live-p buf) (eq ws-scroll-owner buf))
    (with-current-buffer buf
      (setq ws-scroll-timer nil)
      (unwind-protect
          (when (and (window-live-p win) (eq (window-buffer win) buf)
                     (eq (frame-visible-p (window-frame win)) t)
                     (> (window-text-height win t) (default-line-height))
                     (not (zerop ws-scroll-pixels)))
            (with-selected-window win
              (let* ((now (float-time))
                     (dt (and ws-scroll-time (- now ws-scroll-time)))
                     (elapsed (if (and dt (< 0 dt 0.055)) dt 0.005))
                     (left (abs ws-scroll-pixels))
                     (tau (if ws-scroll-fine 0.007 0.024))
                     (fraction (- 1 (exp (/ (- elapsed) tau))))
                     (step (min left (max (if ws-scroll-fine 4 2) (round (* left fraction)))))
                     (distance (if (> ws-scroll-pixels 0) step (- step))))
                (setq ws-scroll-time now)
                (condition-case nil
                    (progn (ws-scroll-lines distance) (cl-decf ws-scroll-pixels distance))
                  ((beginning-of-buffer end-of-buffer) (setq ws-scroll-pixels 0)))
                (unless (zerop ws-scroll-pixels)
                  (let ((us (or (and (fboundp 'ws-frame-delay) (ws-frame-delay)) 1000)))
                    (setq ws-scroll-timer
                          (run-at-time (* us 0.000001) nil #'ws-scroll-step win buf)))))))
        (unless ws-scroll-timer (ws-scroll-stop))))))

(defun ws-wheel (event)
  "Spread wheel distances over refreshes on plain, unwrapped source lines."
  (interactive "e")
  (let ((win (mwheel-event-window event)))
    (when (and ws-scroll-window (not (eq ws-scroll-window win))) (ws-scroll-stop))
    (if (or (not (window-live-p win))
            (not (eq (window-buffer win) (current-buffer)))
            (and (nth 4 event)
                 (or (not (fboundp 'ws-frame-delay))
                     (> (abs (cdr (nth 4 event))) (default-line-height))))
            (not (derived-mode-p 'prog-mode)) (not truncate-lines) selective-display
            (bound-and-true-p visual-line-mode) (bound-and-true-p hs-minor-mode)
            (bound-and-true-p vlf-mode) (bound-and-true-p outline-minor-mode)
            (not (display-graphic-p)))
        (progn (ws-scroll-stop) (pixel-scroll-precision event))
      (let* ((fine (nth 4 event))
             (direction (if (eq (event-basic-type event) 'wheel-down) 1 -1))
             (pixels (if fine (- (round (cdr fine)))
                       (* 3 direction (default-line-height) (event-line-count event)))))
        (setq ws-scroll-fine (and fine t))
        (when (< (* pixels ws-scroll-pixels) 0) (setq ws-scroll-pixels 0))
        (cl-incf ws-scroll-pixels pixels)
        (unless ws-scroll-timer
          (ws-scroll-reserve-gc)
          (setq ws-scroll-window win ws-scroll-owner (current-buffer))
          (add-hook 'pre-command-hook #'ws-scroll-check)
          (add-hook 'change-major-mode-hook #'ws-scroll-stop nil t)
          (when (fboundp 'ws-frame-precision) (ws-frame-precision t))
          (ws-scroll-step win (current-buffer)))))))

(defun ws-page (direction count)
  "Move by COUNT screens in DIRECTION on unwrapped, uniform source lines."
  (if (or (not truncate-lines) (bound-and-true-p visual-line-mode)
          (bound-and-true-p outline-minor-mode) (bound-and-true-p hs-minor-mode)
          (bound-and-true-p outline-mode) selective-display
          (bound-and-true-p vlf-mode) (not (evil-normal-state-p))
          (invisible-p (point)))
      (funcall (if (> direction 0) #'evil-scroll-page-down #'evil-scroll-page-up) count)
    ;; A frame's character height excludes the extra space between source lines.
    (let* ((rows (* direction count (max 1 (- (floor (window-screen-lines))
                                              next-screen-context-lines))))
           (start (window-start))
           (column (current-column))
           (next (save-excursion (goto-char start) (forward-line rows) (point))))
      (forward-line rows)
      (when (and (eobp) (bolp) (not (bobp))) (forward-line -1))
      (move-to-column column)
      (evil-adjust-cursor)
      (when (and (<= next (point)) (< next (point-max)))
        (set-window-start nil next t)))))

(defun ws-page-forward (count)
  (interactive "p")
  (ws-page 1 count))
(defun ws-page-backward (count)
  (interactive "p")
  (ws-page -1 count))

(defun ws-preview ()
  (interactive)
  (save-selected-window
    (let ((xref-show-definitions-function #'xref-show-definitions-completing-read)
          (ws-enabled-projects nil))
      (call-interactively #'xref-find-definitions-other-window))))

(defvar-keymap ws-edit-mode-map
  "M-p" #'ws-find-file "M-o" #'ws-open "M-r" #'consult-recent-file
  "M-f" #'consult-line "M-t" #'consult-imenu "M-g" #'consult-goto-line
  "M-[" #'previous-buffer "M-]" #'next-buffer "M-z" #'toggle-truncate-lines
  "M-;" #'ws-toggle-evil "M-i" #'completion-at-point
  "M-h" #'query-replace "M-a" #'mark-whole-buffer
  "M-n" #'ws-new
  "C-s" #'save-buffer "C-z" #'undo-only
  "C-<insert>" #'ws-copy "S-<insert>" #'ws-paste
  "C-S-c" #'ws-terminal "C-`" #'ws-terminal
  "C-S-g" #'ws-review "C-S-f" #'ws-search "C-S-e" #'ws-files-panel
  "C-c l" #'ws-review-copy-location "C-c y" #'ws-review-copy-context
  "C-c f" #'ws-results
  "C-c s" #'ws-language-start "C-c g" #'ws-diff-gutter
  "C-c r" #'eglot-rename "C-c a" #'eglot-code-actions
  "C-c m" #'magit-status "M-b" #'ws-toggle-panel
  "M-<left>" #'xref-go-back "M-<right>" #'xref-go-forward
  "<f12>" #'xref-find-definitions "S-<f12>" #'xref-find-references
  "M-<f12>" #'ws-preview "<f8>" #'flymake-goto-next-error
  "S-<f8>" #'flymake-goto-prev-error)
(define-minor-mode ws-edit-mode "Keep local editor keys out of prompts." :lighter nil)
(defvar ws-edit-keys (list (cons 'ws-edit-mode ws-edit-mode-map)))
(when (eq system-type 'windows-nt)
  (keymap-set ws-edit-mode-map "<wheel-down>" #'ws-wheel)
  (keymap-set ws-edit-mode-map "<wheel-up>" #'ws-wheel))
(add-to-list 'emulation-mode-map-alists 'ws-edit-keys)

(defun ws-show-motion ()
  "Present a completed normal-state motion before unrelated idle work."
  (when (and (memq this-command '(evil-next-line evil-previous-line
                                  evil-forward-char evil-backward-char))
             (evil-normal-state-p)
             (not executing-kbd-macro)
             (not (input-pending-p))
             (eq (current-buffer) (window-buffer)))
    (redisplay t)))

(defun ws-edit-setup ()
  (unless (or (minibufferp) (derived-mode-p 'special-mode 'diff-mode 'so-long-mode)
              (string-prefix-p " " (buffer-name)))
    (evil-local-mode 1)
    (ws-edit-mode 1)
    (when (and (eq system-type 'windows-nt) (display-graphic-p))
      (setq-local make-cursor-line-fully-visible nil
                  scroll-margin 0
                  mwheel-coalesce-scroll-events nil
                  pixel-scroll-precision-use-momentum nil
                  pixel-scroll-precision-interpolate-mice nil)
      (add-hook 'post-command-hook #'ws-show-motion 95 t)
      (add-hook 'kill-buffer-hook #'ws-scroll-stop nil t))
    (evil-local-set-key 'normal (kbd "C-f") #'ws-page-forward)
    (evil-local-set-key 'normal (kbd "C-b") #'ws-page-backward)
    (dolist (state '(normal visual insert replace motion))
      (evil-local-set-key state (kbd "C-z") #'undo-only)
      (evil-local-set-key state (kbd "C-s") #'save-buffer))
    (when (and (derived-mode-p 'prog-mode) (< (ws-buffer-bytes) ws-light-size))
      (corfu-mode 1)
      (when (and buffer-file-name ws-enabled-projects
                 (not (active-minibuffer-window))
                 (member (cons (ws-project-root) major-mode) ws-enabled-projects))
        (eglot-ensure)))))
(dolist (hook '(prog-mode-hook text-mode-hook conf-mode-hook))
  (add-hook hook #'ws-edit-setup))
(add-hook 'find-file-hook
          (lambda () (when (and (eq major-mode 'fundamental-mode) buffer-file-name)
                       (ws-edit-setup))))

(provide 'ws-edit)
;;; ws-edit.el ends here
