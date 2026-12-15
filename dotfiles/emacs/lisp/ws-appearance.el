;;; ws-appearance.el --- Typography and colours for Windows -*- lexical-binding: t; -*-

(defvar ws-font-family)
(defvar ws-font-size)
(defvar evil-state)
(defvar modus-vivendi-palette-overrides)
(setq modus-vivendi-palette-overrides
      '((bg-main "#101822") (fg-main "#d7e2ee")
        (bg-dim "#16212e") (fg-dim "#92a6ba") (fg-alt "#aec6de")
        (bg-active "#2e435a") (bg-inactive "#1b2939") (border "#33475c")
        (fringe bg-main) (bg-line-number-inactive bg-main)
        (fg-line-number-inactive "#738aa1")
        (cursor "#76e3cf") (prompt cursor) (keybind cursor)
        (bg-region "#304c68") (fg-region "#f3f8ff")
        (bg-hl-line "#192737") (bg-paren-match "#27515b")
        (bg-completion "#233e53") (bg-hover "#284456")
        (bg-mode-line-active "#203146") (fg-mode-line-active "#dce7f3")
        (bg-mode-line-inactive "#162230") (fg-mode-line-inactive fg-dim)
        (keyword "#c6adff") (builtin "#b6baff") (preprocessor builtin)
        (fnname "#88c6ff") (fnname-call fnname)
        (type "#73daca") (string "#acd99f") (constant "#ffc18a")
        (number constant) (variable "#c5d9ef") (variable-use fg-main)
        (property "#9fd4ed") (comment "#8ea5b9") (docstring "#9bb6c8")
        (operator "#a6bbd0") (bracket "#b3c6d9") (delimiter bracket)
        (bg-added "#15372f") (bg-removed "#432532") (bg-changed "#393326")
        (fg-added "#a2e2b5") (fg-removed "#ffa3ae") (fg-changed "#f4cd8b")))
(load-theme 'modus-vivendi t)

(defface ws-dired-region
  '((((type graphic)) :background "#284357" :extend nil)
    (t :inherit region))
  "Highlight selected Dired text without hiding directory and link colors."
  :group 'dired)

(defun ws-dired-highlight-region (start end window overlay)
  "Preview the rows that Dired's file-based marking will act on.
Adjust only the overlay, never point, mark or the text copied from the region."
  (when (and (eq major-mode 'dired-mode) (bound-and-true-p dired-hide-details-mode)
             (eq dired-mark-region 'file) (< start end)
             (not (bound-and-true-p rectangle-mark-mode)))
    (save-excursion
      (goto-char end)
      (when (< start (line-beginning-position))
        ;; As in dired-mark, the first row counts even at EOL.  The last
        ;; counts only if the region reaches into its file name.
        (setq end (if (get-text-property (1- end) 'dired-filename)
                      (line-end-position)
                    (line-beginning-position)))
        (goto-char start)
        (setq start (line-beginning-position)))))
  (funcall (default-value 'redisplay-highlight-region-function)
           start end window overlay))

(defun ws-dired-selection ()
  "Keep directory colors and align compact multi-line selections with marking."
  (face-remap-set-base 'region 'ws-dired-region)
  (when (eq redisplay-highlight-region-function
            (default-value 'redisplay-highlight-region-function))
    (setq-local redisplay-highlight-region-function #'ws-dired-highlight-region)))
(add-hook 'dired-mode-hook #'ws-dired-selection)

;; Match the box to its fill to add vertical space without bevels.
(dolist (face '(mode-line mode-line-active mode-line-inactive))
  (when (facep face)
    (let ((bg (if (eq face 'mode-line-inactive) "#162230" "#203146")))
      (set-face-attribute face nil :background bg :height 1.0
                          :foreground (if (eq face 'mode-line-inactive) "#92a6ba" "#dce7f3")
                          :box (list :line-width '(1 . 4) :color bg)))))

(defconst ws-state-labels
  (mapcar (lambda (pair)
            (let ((color (cdr pair)))
              (cons (car pair)
                    (propertize (format "  %s  " (upcase (symbol-name (car pair))))
                                'face (list :foreground "#101822" :background color
                                            :weight 'bold :box (list :line-width '(1 . 4)
                                                                     :color color))))))
          '((normal . "#76dfcb") (insert . "#8cc9ff") (visual . "#c6adff")
            (replace . "#ffad9c") (emacs . "#a2bbd3"))))

(defun ws-mode-line-state ()
  "Show the active editing state without highlighting inactive windows."
  (let ((state (if (bound-and-true-p evil-local-mode) evil-state 'emacs)))
    (if (mode-line-window-selected-p)
        (or (alist-get state ws-state-labels)
            (format "  %s  " (upcase (symbol-name state))))
      " ")))

(setq-default mode-line-format
              '((:eval (ws-mode-line-state)) "  " mode-line-buffer-identification
                (:eval (when (and buffer-file-name (buffer-modified-p))
                         (propertize "  *" 'face 'warning)))
                (buffer-read-only "  RO")
                "    " mode-name mode-line-format-right-align "  %l:%c    %p  "))

;; Scale with text-scale-mode.  At 12 pt and 96 DPI this yields 18 px
;; for DengXian against Cascadia Mono's 9 px, including CJK punctuation.
(when (eq system-type 'windows-nt)
  (add-to-list 'face-font-rescale-alist '("DengXian\\|等线" . 1.16)))

(defun ws-frame (frame)
  "Set up a Windows editing FRAME, including a daemon's first client."
  (with-selected-frame frame
    (when (and (eq window-system 'w32) (not (frame-parent frame)))
      (set-frame-parameter frame 'font-backend '(gdi harfbuzz))
      (let* ((family (if (find-font (font-spec :family ws-font-family))
                         ws-font-family "Consolas"))
             (font (format "%s-%s" family ws-font-size)))
        (setf (alist-get 'font default-frame-alist) font)
        (unless (and (equal (face-attribute 'default :family frame) family)
                     (= (face-attribute 'default :height frame) (* 10 ws-font-size)))
          (set-frame-font font t (list frame))))
      (let ((family (cond ((find-font (font-spec :family "DengXian")) "DengXian")
                          ((find-font (font-spec :family "Microsoft YaHei")) "Microsoft YaHei"))))
        (when family
          (let ((spec (font-spec :family family)))
            (dolist (chars '(han (#x3000 . #x303f) (#xff01 . #xff5e)))
              (set-fontset-font nil chars spec frame)))))
      (set-frame-parameter frame 'internal-border-width 8)
      ;; Keep the native point-motion shortcut.  Face remapping isn't enough.
      (copy-face 'line-number 'line-number-current-line frame))))

(add-hook 'after-make-frame-functions #'ws-frame)
(mapc #'ws-frame (frame-list))

(provide 'ws-appearance)
;;; ws-appearance.el ends here
