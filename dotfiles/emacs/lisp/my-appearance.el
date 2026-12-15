;;; my-appearance.el --- Typography and colours for Windows -*- lexical-binding: t; -*-

;;; Commentary:

;; Apply a shared palette to graphical frames and terminal sessions.
;; Set the palette before loading Modus Vivendi.  Keep window-specific
;; state in the mode line and frame-specific font choices in `my-frame'.
;;
;; A Dired text region and a set of marked files are different objects.
;; Preview the rows affected by marking without changing the characters
;; that a copy command will read.  This distinction matters when an
;; endpoint falls in the indentation before the next file name.

;;; Code:

(defvar my-font-family)
(defvar my-font-size)
(defvar evil-state)
(defvar modus-vivendi-palette-overrides)

;;; Theme and syntax faces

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

;;; Dired selection preview

(defface my-dired-region
  '((((type graphic)) :background "#284357" :extend nil)
    (t :inherit region))
  "Highlight selected Dired text without hiding directory and link colors."
  :group 'dired)

(defun my-dired-highlight-region (start end window overlay)
  "Highlight the region from START to END in WINDOW using OVERLAY.
In compact Dired with file marking, extend the preview to whole rows.
Include the last row only when the region reaches its file name.
Keep point, mark and the copied text unchanged.  Delegate rectangular
and other selections to the default region highlighter."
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

(defun my-dired-selection ()
  "Install buffer-local Dired faces and a file marking preview.
Keep an existing nondefault region highlighter in control."
  (face-remap-set-base 'region 'my-dired-region)
  (when (eq redisplay-highlight-region-function
            (default-value 'redisplay-highlight-region-function))
    (setq-local redisplay-highlight-region-function #'my-dired-highlight-region)))
(add-hook 'dired-mode-hook #'my-dired-selection)

;;; Mode line and editing state

;; Match the box to its fill to add vertical space without bevels.
(dolist (face '(mode-line mode-line-active mode-line-inactive))
  (when (facep face)
    (let ((bg (if (eq face 'mode-line-inactive) "#162230" "#203146")))
      (set-face-attribute face nil :background bg :height 1.0
                          :foreground (if (eq face 'mode-line-inactive) "#92a6ba" "#dce7f3")
                          :box (list :line-width '(1 . 4) :color bg)))))

(defconst my-state-labels
  (mapcar (lambda (pair)
            (let ((color (cdr pair)))
              (cons (car pair)
                    (propertize (format "  %s  " (upcase (symbol-name (car pair))))
                                'face (list :foreground "#101822" :background color
                                            :weight 'bold :box (list :line-width '(1 . 4)
                                                                     :color color))))))
          '((normal . "#76dfcb") (insert . "#8cc9ff") (visual . "#c6adff")
            (replace . "#ffad9c") (emacs . "#a2bbd3")))
  "Alist mapping Evil states to precomputed mode line labels.")

(defun my-mode-line-state ()
  "Return the editing state label for the selected mode line.
Use Emacs state outside Evil and a blank for inactive windows.
Fall back to the uppercased state name for unlisted Evil states."
  (let ((state (if (bound-and-true-p evil-local-mode) evil-state 'emacs)))
    (if (mode-line-window-selected-p)
        (or (alist-get state my-state-labels)
            (format "  %s  " (upcase (symbol-name state))))
      " ")))

(setq-default mode-line-format
              '((:eval (my-mode-line-state)) "  " mode-line-buffer-identification
                (:eval (when (and buffer-file-name (buffer-modified-p))
                         (propertize "  *" 'face 'warning)))
                (buffer-read-only "  RO")
                "    " (:eval (pcase major-mode
                                ('c-ts-mode "C") ('c++-ts-mode "C++")
                                (_ mode-name)))
                (which-func-mode
                 (which-function-mode
                  ("    " (-32 (:propertize which-func-current face which-func)))))
                mode-line-format-right-align "  %l:%c    %p  "))

;;; Frame fonts and character coverage

;; Scale with text-scale-mode.  At 12 pt and 96 DPI this yields 18 px
;; for DengXian against Cascadia Mono's 9 px, including CJK punctuation.
(when (eq system-type 'windows-nt)
  (add-to-list 'face-font-rescale-alist '("DengXian\\|等线" . 1.16)))

(defun my-frame (frame)
  "Configure fonts, spacing and line number faces for FRAME.
Apply the same settings to existing frames and new daemon clients.
Skip child frames and non-Windows displays.  Prefer the configured
monospace family, with Consolas as a fallback, and assign CJK glyphs
separately to keep mixed-language text aligned."
  (with-selected-frame frame
    (when (and (eq window-system 'w32) (not (frame-parent frame)))
      (set-frame-parameter frame 'font-backend '(gdi harfbuzz))
      (let* ((family (if (find-font (font-spec :family my-font-family))
                         my-font-family "Consolas"))
             (font (format "%s-%s" family my-font-size)))
        (setf (alist-get 'font default-frame-alist) font)
        (unless (and (equal (face-attribute 'default :family frame) family)
                     (= (face-attribute 'default :height frame) (* 10 my-font-size)))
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

(add-hook 'after-make-frame-functions #'my-frame)
(mapc #'my-frame (frame-list))

(provide 'my-appearance)
;;; my-appearance.el ends here
