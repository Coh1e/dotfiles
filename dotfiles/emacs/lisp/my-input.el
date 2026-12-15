;;; my-input.el --- Windows IME transitions for Evil -*- lexical-binding: t; -*-

;;; Commentary:

;; Coordinate the Windows input method with Evil without changing layouts.
;; Only the focused Windows frame may issue a request.  Prefer the native
;; module, which can inspect conversion state.  Use the built-in open flag
;; only if the native backend was unavailable when the mode was enabled.
;;
;; The editing context is one of three values:
;;   a buffer    Insert or Replace, with a remembered typing choice
;;   normal      a command state, requesting English input
;;   nil         no managed editing context
;;
;; Changing context samples the old choice while requesting the next one.
;; A switch between Insert and Replace in the same buffer is a no-op.
;; Minibuffer and search prompts save their own temporary choices.
;; Use `my-input-current' to inspect the selected backend and live state.

;;; Code:

(require 'nadvice)

(defvar evil-state)
(declare-function my-ime-control "emacs-ime" (hwnd &optional mode))
(declare-function w32-get-keyboard-layout "w32proc.c" ())
(declare-function w32-get-ime-open-status "w32fns.c" ())
(declare-function w32-set-ime-open-status "w32fns.c" (status))

;;; Backend selection and state

(defvar my-input-backend nil
  "Active input backend, either `native', `builtin' or nil if disabled.")
(defvar-local my-input--choice nil
  "Last typing choice for this buffer, or nil until a state is observed.")
(defvar-local my-input--before-prompt nil
  "Input state to restore after a temporary prompt in this buffer.")
(defvar my-input--frame nil
  "Frame for which the current input context was last synchronized.")
(defvar my-input--context nil "Editing buffer, the symbol normal, or nil.")

(defun my-input--backend ()
  "Select an available Windows input backend, or return nil.
Try loading the optional module from the data directory once per
selection if its entry point is missing.  Warn on a load error and
check whether the built-in Windows functions are available."
  (when (eq system-type 'windows-nt)
    (let* ((root (or (getenv "XDG_DATA_HOME") "~/.local/share"))
           (dll (and (file-name-absolute-p root)
                     (expand-file-name "emacs/modules/emacs-ime.dll" root))))
      (when (and dll (fboundp 'module-load) (not (fboundp 'my-ime-control))
                 (file-regular-p dll))
        (condition-case err (module-load dll)
          (error (display-warning 'my-input (error-message-string err)))))
      (cond ((fboundp 'my-ime-control) 'native)
            ((and (fboundp 'w32-get-keyboard-layout)
                  (fboundp 'w32-get-ime-open-status)
                  (fboundp 'w32-set-ime-open-status))
             'builtin)))))

(defun my-input--control (&optional mode)
  "Return the previous input state and optionally request MODE.
MODE is `en', `zh' or nil for a query.  Return nil when the context
cannot be inspected safely.  Never retry a rejected native request
through the less precise built-in backend."
  (when (and (eq window-system 'w32) (eq (frame-focus-state) t))
    (pcase my-input-backend
      ('native
       ;; A rejected HWND or layout must never fall through to the fallback.
       (when-let* ((id (frame-parameter nil 'window-id)))
         (my-ime-control (string-to-number id) mode)))
      ('builtin
       ;; Open status alone is approximate.  Never change a non-Chinese IME.
       (when (= (logand (car (w32-get-keyboard-layout)) #x3ff) #x04)
         (let ((old (if (w32-get-ime-open-status) 'zh 'en)))
           (when (and mode (not (eq old mode)))
             (w32-set-ime-open-status (eq mode 'zh)))
           old))))))

(defun my-input-current ()
  "Report the active backend and input state in the selected frame.
Return `zh', `en' or nil.  An unfocused frame or an unsupported
keyboard layout can yield nil even when a backend is installed."
  (interactive)
  (let ((state (my-input--control)))
    (when (called-interactively-p 'interactive)
      (message "IME %s / %s" my-input-backend (or state 'unavailable)))
    state))

;;; Editing and focus transitions

(defun my-input--transition (state)
  "Apply the input policy for Evil STATE if the context changed.
Record the previous state in the outgoing editing buffer only when
the backend returned a known value and the buffer is still live."
  (let ((next (pcase state
                ((or 'insert 'replace) (current-buffer))
                ((or 'normal 'motion 'visual 'operator) 'normal))))
    (unless (eq next my-input--context)
      (let* ((mode (cond ((eq next 'normal) 'en)
                         (next my-input--choice)))
             (old (my-input--control mode)))
        (when (and old (bufferp my-input--context) (buffer-live-p my-input--context))
          (with-current-buffer my-input--context (setq my-input--choice old)))
        (setq my-input--context next)))))

(defun my-input--sync (&optional frame)
  "Synchronize the selected editing buffer after a change in FRAME.
If FRAME is nil, use the selected frame.  Ignore other frames,
background buffers, active prompts and incremental search.  Reset the
cached context when switching frames to avoid reusing a stale state."
  (when (and (or (null frame) (eq frame (selected-frame)))
             (eq (current-buffer) (window-buffer))
             (not (or (minibufferp) (active-minibuffer-window) (bound-and-true-p isearch-mode)))
             (eq window-system 'w32) (eq (frame-focus-state) t))
    (unless (eq my-input--frame (selected-frame))
      (setq my-input--frame (selected-frame) my-input--context nil))
    (my-input--transition (bound-and-true-p evil-state))))

(defun my-input--focus ()
  "Recheck command state when focus returns.
Preserve manual input changes in an ongoing typing session."
  ;; Correct Normal on refocus.  Do not overwrite a manual Shift in Insert.
  (when (eq my-input--context 'normal) (setq my-input--context nil))
  (my-input--sync))

;;; Temporary prompts and hook lifetime

(defun my-input--prompt-start ()
  "Remember the input state to restore when this prompt ends.
A command context always resumes in English."
  (setq my-input--before-prompt
        (if (eq my-input--context 'normal) 'en (my-input--control))))

(defun my-input--prompt-end ()
  "Restore the saved prompt state if known, then forget it."
  (when my-input--before-prompt
    (my-input--control my-input--before-prompt)
    (setq my-input--before-prompt nil)))

(defconst my-input--hooks
  '((evil-insert-state-entry-hook . my-input--sync)
    (evil-replace-state-entry-hook . my-input--sync)
    (evil-normal-state-entry-hook . my-input--sync)
    (evil-motion-state-entry-hook . my-input--sync)
    (evil-visual-state-entry-hook . my-input--sync)
    (evil-emacs-state-entry-hook . my-input--sync)
    (window-selection-change-functions . my-input--sync)
    (window-buffer-change-functions . my-input--sync)
    (minibuffer-setup-hook . my-input--prompt-start)
    (minibuffer-exit-hook . my-input--prompt-end)
    (isearch-mode-hook . my-input--prompt-start)
    (isearch-mode-end-hook . my-input--prompt-end))
  "Hook and handler pairs installed while an input backend is active.")

(define-minor-mode my-input-mode
  "Toggle Windows input management for Evil.
Request English in command states and restore per-buffer typing choices
on entry to Insert or Replace.  Disabling this global mode detaches
the hooks without forcing an input language."
  :global t
  :group 'editing
  (setq my-input--context nil my-input--frame nil
        my-input-backend (and my-input-mode (my-input--backend)))
  (dolist (hook my-input--hooks)
    (funcall (if my-input-backend #'add-hook #'remove-hook) (car hook) (cdr hook)))
  (if my-input-backend
      (progn
        (add-function :after after-focus-change-function #'my-input--focus)
        (my-input--sync))
    (remove-function after-focus-change-function #'my-input--focus)))

(provide 'my-input)
;;; my-input.el ends here
