;;; ws-input.el --- Windows IME transitions for Evil -*- lexical-binding: t; -*-

(require 'nadvice)

(defvar evil-state)
(declare-function ws-ime-control "emacs-ime" (hwnd &optional mode))
(declare-function w32-get-keyboard-layout "w32proc.c" ())
(declare-function w32-get-ime-open-status "w32fns.c" ())
(declare-function w32-set-ime-open-status "w32fns.c" (status))

(defvar ws-input-backend nil "Active IME backend: native, builtin or nil.")
(defvar-local ws-input--choice nil "Last known Insert/Replace choice in this buffer.")
(defvar-local ws-input--before-prompt nil)
(defvar ws-input--frame nil)
(defvar ws-input--context nil "Editing buffer, the symbol normal, or nil.")

(defun ws-input--backend ()
  (when (eq system-type 'windows-nt)
    (let* ((root (or (getenv "XDG_DATA_HOME") "~/.local/share"))
           (dll (and (file-name-absolute-p root)
                     (expand-file-name "emacs/modules/emacs-ime.dll" root))))
      (when (and dll (fboundp 'module-load) (not (fboundp 'ws-ime-control))
                 (file-regular-p dll))
        (condition-case err (module-load dll)
          (error (display-warning 'ws-input (error-message-string err)))))
      (cond ((fboundp 'ws-ime-control) 'native)
            ((and (fboundp 'w32-get-keyboard-layout)
                  (fboundp 'w32-get-ime-open-status)
                  (fboundp 'w32-set-ime-open-status))
             'builtin)))))

(defun ws-input--control (&optional mode)
  "Read the previous IME state and optionally request MODE (en or zh)."
  (when (and (eq window-system 'w32) (eq (frame-focus-state) t))
    (pcase ws-input-backend
      ('native
       ;; A rejected HWND or layout must never fall through to the fallback.
       (when-let* ((id (frame-parameter nil 'window-id)))
         (ws-ime-control (string-to-number id) mode)))
      ('builtin
       ;; Open status alone is approximate.  Never change a non-Chinese IME.
       (when (= (logand (car (w32-get-keyboard-layout)) #x3ff) #x04)
         (let ((old (if (w32-get-ime-open-status) 'zh 'en)))
           (when (and mode (not (eq old mode)))
             (w32-set-ime-open-status (eq mode 'zh)))
           old))))))

(defun ws-input-current ()
  "Return zh, en or nil for an unavailable or non-Chinese input context."
  (interactive)
  (let ((state (ws-input--control)))
    (when (called-interactively-p 'interactive)
      (message "IME %s / %s" ws-input-backend (or state 'unavailable)))
    state))

(defun ws-input--transition (state)
  "Apply STATE once, treating Insert and Replace as one editing session."
  (let ((next (pcase state
                ((or 'insert 'replace) (current-buffer))
                ((or 'normal 'motion 'visual 'operator) 'normal))))
    (unless (eq next ws-input--context)
      (let* ((mode (cond ((eq next 'normal) 'en)
                         (next ws-input--choice)))
             (old (ws-input--control mode)))
        (when (and old (bufferp ws-input--context) (buffer-live-p ws-input--context))
          (with-current-buffer ws-input--context (setq ws-input--choice old)))
        (setq ws-input--context next)))))

(defun ws-input--sync (&optional frame)
  "Ignore background buffers, transient search and previews in the minibuffer."
  (when (and (or (null frame) (eq frame (selected-frame)))
             (eq (current-buffer) (window-buffer))
             (not (or (minibufferp) (active-minibuffer-window) (bound-and-true-p isearch-mode)))
             (eq window-system 'w32) (eq (frame-focus-state) t))
    (unless (eq ws-input--frame (selected-frame))
      (setq ws-input--frame (selected-frame) ws-input--context nil))
    (ws-input--transition (bound-and-true-p evil-state))))

(defun ws-input--focus ()
  ;; Correct Normal on refocus.  Do not overwrite a manual Shift in Insert.
  (when (eq ws-input--context 'normal) (setq ws-input--context nil))
  (ws-input--sync))

(defun ws-input--prompt-start ()
  (setq ws-input--before-prompt
        (if (eq ws-input--context 'normal) 'en (ws-input--control))))

(defun ws-input--prompt-end ()
  (when ws-input--before-prompt
    (ws-input--control ws-input--before-prompt)
    (setq ws-input--before-prompt nil)))

(defconst ws-input--hooks
  '((evil-insert-state-entry-hook . ws-input--sync)
    (evil-replace-state-entry-hook . ws-input--sync)
    (evil-normal-state-entry-hook . ws-input--sync)
    (evil-motion-state-entry-hook . ws-input--sync)
    (evil-visual-state-entry-hook . ws-input--sync)
    (evil-emacs-state-entry-hook . ws-input--sync)
    (window-selection-change-functions . ws-input--sync)
    (window-buffer-change-functions . ws-input--sync)
    (minibuffer-setup-hook . ws-input--prompt-start)
    (minibuffer-exit-hook . ws-input--prompt-end)
    (isearch-mode-hook . ws-input--prompt-start)
    (isearch-mode-end-hook . ws-input--prompt-end)))

(define-minor-mode ws-input-mode
  "Keep Evil command states in English, restoring per-buffer typing choices."
  :global t
  :group 'editing
  (setq ws-input--context nil ws-input--frame nil
        ws-input-backend (and ws-input-mode (ws-input--backend)))
  (dolist (hook ws-input--hooks)
    (funcall (if ws-input-backend #'add-hook #'remove-hook) (car hook) (cdr hook)))
  (if ws-input-backend
      (progn
        (add-function :after after-focus-change-function #'ws-input--focus)
        (ws-input--sync))
    (remove-function after-focus-change-function #'ws-input--focus)))

(provide 'ws-input)
;;; ws-input.el ends here
