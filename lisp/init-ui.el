;;; init-ui.el --- 主题、字体、mode-line、tab-line、which-key 提示、行号、dired 侧栏 -*- lexical-binding: t; -*-

;;; Commentary:
;; 视觉层全部用内建能力：modus-vivendi 主题、极简 mode-line、窗口级 tab-line、
;; 代码区行号，以及一个零插件、28 列宽、可一键开关的 dired 侧边文件树。

;;; Code:

(eval-when-compile (require 'use-package))
(require 'seq)
(require 'subr-x)
(require 'dired)
(require 'tab-line)
(require 'display-line-numbers)

;;; ---- 主题 ----

(with-no-warnings
  (setq modus-themes-italic-constructs t
        modus-themes-bold-constructs t
        modus-themes-mixed-fonts t))
(condition-case nil
    (load-theme 'modus-vivendi t)
  (error (ignore-errors (load-theme 'tango-dark t))))

;; modus 的 fringe 比背景亮一档，在纯黑窗口边缘会形成一条灰带；
;; 统一成背景色，分隔线收到 1px，尽量贴近 VS Code 的低噪点。
(set-face-attribute 'fringe nil
                    :background (face-attribute 'default :background))
(setq window-divider-default-right-width 1
      window-divider-default-bottom-width 1)

;;; ---- 字体（只有 GUI 才处理；终端保持默认） ----

(defun my/first-font (families)
  "按顺序返回 FAMILIES 里第一个已安装的字族名，都没有时返回 nil。"
  (when (display-graphic-p)
    (condition-case nil
        (seq-find (lambda (family) (find-font (font-spec :family family))) families)
      (error nil))))

(defvar my/mono-font
  (my/first-font '("Cascadia Code" "JetBrains Mono" "Consolas" "DejaVu Sans Mono"))
  "等宽字族；init-ui 加载时探测一次。")

(defun my/apply-fonts (&rest _)
  "设置等宽/比例字体与中文回退；建帧时可重复调用。"
  (when (display-graphic-p)
    (when my/mono-font
      (set-face-attribute 'default nil
                          :family my/mono-font
                          :height (if (eq system-type 'windows-nt) 120 140))
      (set-face-attribute 'fixed-pitch nil :family my/mono-font))
    (when (my/first-font '("Segoe UI"))
      (set-face-attribute 'variable-pitch nil :family "Segoe UI"))
    (let ((cjk (my/first-font '("Microsoft YaHei" "Sarasa Mono SC" "Noto Sans CJK SC"))))
      (when cjk
        (dolist (script '(han (#x3000 . #x303f) (#xff01 . #xff60)))
          (ignore-errors (set-fontset-font t script (font-spec :family cjk))))))))

(my/apply-fonts)
(add-hook 'after-make-frame-functions #'my/apply-fonts)

;;; ---- 极简 mode-line：状态 / 修改标记 / 文件名 / 行列 / Git 分支 / 主模式 ----

(defun my/mode-line-evil ()
  "Evil 状态；没启用 evil 或处于 minibuffer 时返回空串。"
  (if (and (boundp 'evil-state) evil-state (not (minibufferp)))
      (propertize (format " %s " (upcase (symbol-name evil-state)))
                  'face 'mode-line-emphasis)
    ""))

(defun my/mode-line-modified ()
  (propertize (if (buffer-modified-p) "+" "-") 'face 'mode-line-emphasis))

(defun my/mode-line-file ()
  (propertize (format " %s " (buffer-name)) 'face 'bold))

(defun my/mode-line-branch ()
  "把 `vc-mode' 的 \" Git:main\" 整形为 \"[main] \"，非 Git 缓冲返回空串。"
  (when (and (boundp 'vc-mode) (stringp vc-mode))
    (let ((name (string-trim
                 (replace-regexp-in-string
                  "\\`[[:space:]]*Git[[:space:]:]+" ""
                  (substring-no-properties vc-mode)))))
      (unless (string-empty-p name)
        (concat "[" name "] ")))))

(defun my/mode-line-major-mode ()
  (let ((name (format-mode-line mode-name)))
    (if (string-empty-p name) "" (concat " " name))))

(setq-default mode-line-format
              '((:eval (my/mode-line-evil))
                " "
                (:eval (my/mode-line-modified))
                " "
                (:eval (my/mode-line-file))
                " %l:%c "
                (:eval (my/mode-line-branch))
                (:eval (my/mode-line-major-mode))))

;;; ---- 顶部标签页 ----

(setq tab-line-tabs-function #'tab-line-tabs-window-buffers
      tab-line-tab-name-function #'tab-line-tab-name-truncated-buffer
      tab-line-new-button-show nil
      tab-line-close-button-show nil
      tab-line-exclude-modes '(dired-mode my/sidebar-mode comint-mode shell-mode eshell-mode))
(global-tab-line-mode 1)
(keymap-global-set "C-<tab>" #'tab-line-switch-to-next-tab)
(keymap-global-set "C-S-<tab>" #'tab-line-switch-to-prev-tab)

;;; ---- 命令面板 / 按键提示（which-key：30+ 内建，29.4 由 ELPA 安装） ----

(declare-function which-key-mode "which-key" (&optional arg))
(defvar which-key-popup-type)
(defvar which-key-side-window-location)
(defvar which-key-side-window-slot)
(defvar which-key-idle-delay)

;; 30 起 which-key 在核心里；29.4 的 :ensure 只是把 SPEC §4.1 已准入的同一个包装上。
;; side-window 在终端同样可用（'frame 只对 GUI 有效）。slot 1 让面板与底部
;; eshell（slot 0）各占一层，不会互相顶掉。
(use-package which-key
  :ensure t
  :init
  (setq which-key-popup-type 'side-window
        which-key-side-window-location 'bottom
        which-key-side-window-slot 1
        which-key-idle-delay 0.6)
  :config
  (which-key-mode 1))

;;; ---- 行号：代码开，Markdown/终端关 ----

(setq display-line-numbers-type t)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(dolist (hook '(markdown-mode-hook comint-mode-hook shell-mode-hook
                eshell-mode-hook term-mode-hook))
  (add-hook hook (lambda () (display-line-numbers-mode -1))))

;;; ---- 左侧 dired 文件树（28 列，零插件） ----

(defvar my/sidebar-width 28
  "左侧文件树宽度（列）。")

(define-derived-mode my/sidebar-mode dired-mode "Sidebar"
  "在左侧固定宽度侧窗里浏览目录的 dired。")

(defun my/sidebar-show (directory &optional file)
  "在左侧侧窗显示 DIRECTORY；FILE 非空时把光标定位到它。"
  (let* ((dir (file-name-as-directory (expand-file-name directory)))
         (buffer (dired-noselect dir)))
    (require 'dired-x)                  ; dired-omit-mode 首次用到才加载
    (with-current-buffer buffer
      (unless (derived-mode-p 'my/sidebar-mode)
        (my/sidebar-mode))
      (setq-local dired-omit-files "^\\.?#\\|^\\.[^.]\\|^.*\\.bak-")
      (dired-omit-mode 1)
      (dired-hide-details-mode 1)
      (setq-local window-size-fixed 'width))
    (select-window
     (display-buffer-in-side-window
      buffer
      `((side . left) (slot . 0)
        (window-width . ,my/sidebar-width)
        (preserve-size . (t . nil))
        (window-parameters . ((my/sidebar . t) (no-other-window . t))))))
    (when (and file (file-exists-p file))
      (ignore-errors (dired-goto-file file)))))

(defun my/sidebar-toggle ()
  "打开或关闭左侧文件树。"
  (interactive)
  (let ((window (window-with-parameter 'my/sidebar)))
    (if window
        (delete-window window)
      (let* ((file buffer-file-name)
             (root (or (and file (file-name-directory file))
                       (ignore-errors (locate-dominating-file default-directory ".git"))
                       default-directory)))
        (my/sidebar-show root file)
        (message "文件树：%s（RET 打开文件，h 返回上级，q/SPC e 关闭）"
                 (abbreviate-file-name root))))))

(defun my/sidebar-open ()
  "在正文窗口打开当前行的文件；目录条目则留在侧栏里展开。"
  (interactive)
  (let ((file (dired-get-file-for-visit)))
    (if (file-directory-p file)
        (my/sidebar-show file)
      (let ((target (or (get-mru-window nil nil t) (selected-window))))
        (with-selected-window target
          (find-file file))))))

(defun my/sidebar-up ()
  "回到上级目录，光标停在刚离开的子目录上。"
  (interactive)
  (let* ((directory (dired-current-directory))
         (parent (file-name-parent-directory directory)))
    (when (and parent (not (string-equal-ignore-case parent directory)))
      (my/sidebar-show parent (directory-file-name directory)))))

(define-key my/sidebar-mode-map [remap dired-find-file] #'my/sidebar-open)
(define-key my/sidebar-mode-map [remap dired-up-directory] #'my/sidebar-up)
(define-key my/sidebar-mode-map [remap quit-window] #'my/sidebar-toggle)

;; keymap-global-set 会做 key-valid-p 校验，而 super 修饰键只在 GUI 上有意义；
;; 这里直接用 define-key，终端下也安全（Windows 上优先用 SPC e）。
(define-key (current-global-map) (kbd "s-B") #'my/sidebar-toggle)

;; dired 本身的行为：跟随当前目录、复制/删除递归确认、Windows 用 -al。
(setq dired-dwim-target t
      dired-recursive-copies 'always
      dired-recursive-deletes 'always
      dired-listing-switches (if (eq system-type 'windows-nt) "-al" "-alh"))
(when (boundp 'dired-kill-when-opening-new-dired-buffer)
  (setq dired-kill-when-opening-new-dired-buffer nil))

;;; ---- 启动首页：启动信息 + 最近文件/目录（零插件） ----

;; 由 init.el / init-base.el / init-perf.el 定义，编译期告知是动态变量。
(defvar my/root)
(defvar my/start-time)
(defvar my/module-load-times)
(defvar my/default-directory)
(defvar recentf-mode)
(defvar recentf-list)

(require 'button)

(defvar my/dashboard-buffer-name "*dashboard*"
  "启动首页的缓冲区名。")

(defvar my/dashboard-recent-files-limit 8
  "首页展示的最近文件条数。")

(defvar my/dashboard-recent-dirs-limit 6
  "首页展示的最近目录条数（含主目录）。")

(defvar my/dashboard--return-buffer nil
  "进入首页前所在的缓冲区；`q' 时回到它。")
(make-variable-buffer-local 'my/dashboard--return-buffer)

;; 用自定义 button type（而不是默认的 `default-button'）把前景恢复成普通文字，
;; 只保留鼠标高亮与 RET/TAB/mouse 键位，避免整页蓝色链接的视觉噪音。
(define-button-type 'my/dashboard-button
  'face 'default
  'mouse-face 'highlight
  'keymap button-map
  'follow-link t
  'help-echo "RET 打开")

(define-derived-mode my/dashboard-mode special-mode "Dashboard"
  "启动首页：启动信息、最近文件与目录。

RET 打开条目，TAB/n/p 在条目间移动，g 刷新，q 退出。首页只读取
`recentf'，由内建 `button' 渲染，不依赖任何第三方包。"
  (setq truncate-lines t)
  (setq-local default-directory my/default-directory))

(keymap-set my/dashboard-mode-map "RET" #'push-button)
(keymap-set my/dashboard-mode-map "TAB" #'forward-button)
(keymap-set my/dashboard-mode-map "<backtab>" #'backward-button)
(keymap-set my/dashboard-mode-map "n" #'forward-button)
(keymap-set my/dashboard-mode-map "p" #'backward-button)
(keymap-set my/dashboard-mode-map "g" #'my/dashboard-refresh)
(keymap-set my/dashboard-mode-map "q" #'my/dashboard-quit)
(keymap-set my/dashboard-mode-map "f" #'my/find-file)
(keymap-set my/dashboard-mode-map "d" #'my/dashboard-open-home)

(declare-function my/find-file "init-evil" ())
(declare-function evil-set-initial-state "evil" (mode state))
(declare-function recentf-load-list "recentf" ())

;; 只读首页不需要 evil 的普通态：普通态会把 q/g 抢过去当宏录制和前缀键。
(with-eval-after-load 'evil
  (evil-set-initial-state 'my/dashboard-mode 'emacs))

(defun my/dashboard--pad (string width)
  "把 STRING 右补空格到 WIDTH 列宽（CJK 按两列计算）。"
  (let ((padding (- width (string-width string))))
    (concat string (if (> padding 0) (make-string padding ?\s) " "))))

(defun my/dashboard--shorten (string width)
  "把 STRING 截断到 WIDTH 列；超长时补省略号。"
  (if (> (string-width string) width)
      (truncate-string-to-width string width nil nil "…")
    string))

(defun my/dashboard--ignored-p (path)
  "PATH 是否属于运行期目录，不应出现在首页。"
  (string-match-p "/\\(?:elpa\\|eln-cache\\|var\\|eshell\\|auto-save\\)/" path))

(defun my/dashboard--recent-files ()
  "按 recentf 顺序返回仍然存在的最近文件。"
  (let (files)
    (dolist (entry recentf-list)
      (when (and (< (length files) my/dashboard-recent-files-limit)
                 (stringp entry)
                 (not (file-remote-p entry))
                 (not (my/dashboard--ignored-p entry))
                 (file-regular-p entry))
        (push entry files)))
    (nreverse files)))

(defun my/dashboard--recent-dirs ()
  "按 recentf 顺序返回最近目录，去重、只保留仍存在的，且不含主目录。"
  (let ((seen (make-hash-table :test 'equal))
        (home (file-name-as-directory my/default-directory))
        dirs)
    (dolist (entry recentf-list)
      (when (and (stringp entry)
                 (not (file-remote-p entry)))
        (let* ((raw (if (string-suffix-p "/" entry)
                        entry
                      (file-name-directory entry)))
               ;; recentf 里存的是缩写路径（~/...），先展开再比较/去重。
               (dir (and raw (file-name-as-directory (expand-file-name raw))))
               (key (and dir (downcase dir))))
          (when (and dir
                     (not (gethash key seen))
                     (not (my/dashboard--ignored-p dir))
                     (not (string-equal-ignore-case dir home))
                     (file-directory-p dir))
            (puthash key t seen)
            (push dir dirs)))))
    (seq-take (nreverse dirs) (1- my/dashboard-recent-dirs-limit))))

(defun my/dashboard--startup-summary ()
  "返回一行「启动耗时 · GC 次数 · 模块排行」。"
  (let* ((ms (if (bound-and-true-p my/start-time)
                 (* 1000 (- (float-time) my/start-time))
               0))
         (rows (sort (copy-sequence (bound-and-true-p my/module-load-times))
                     (lambda (a b) (> (cdr a) (cdr b)))))
         (top (seq-take rows 2)))
    (concat (format "%.2f s" (/ ms 1000.0))
            (format " · GC %d 次" gcs-done)
            (format " · %d 个模块" (length rows))
            (when top
              (concat "（"
                      (mapconcat (lambda (row)
                                   (format "%s %.0f ms" (car row) (* 1000 (cdr row))))
                                 top "、")
                      "）")))))

(defun my/dashboard--insert-header ()
  "插入版本、配置目录与启动信息。"
  (insert "  "
          (propertize (format "Emacs %s" emacs-version) 'face 'bold)
          (propertize "  ·  " 'face 'shadow)
          (propertize (format-time-string "%Y-%m-%d %H:%M") 'face 'shadow)
          "\n")
  (insert "  " (propertize "配置  " 'face 'shadow)
          (abbreviate-file-name my/root) "\n")
  (insert "  " (propertize "启动  " 'face 'shadow)
          (my/dashboard--startup-summary) "\n"))

(defun my/dashboard--section (title)
  "插入小节标题 TITLE。"
  (insert "\n  " (propertize title 'face 'bold) "\n"))

(defun my/dashboard--insert-button (label target kind)
  "插入打开 TARGET（KIND 为 `file' 或 `dir'）的按钮 LABEL。"
  (insert-text-button label
                      :type 'my/dashboard-button
                      'action (lambda (button)
                                (my/dashboard-open
                                 (button-get button 'my/dashboard-target)
                                 (button-get button 'my/dashboard-kind)))
                      'my/dashboard-target target
                      'my/dashboard-kind kind
                      'help-echo (format "打开 %s" target)))

(defun my/dashboard--insert-recent-files ()
  "插入最近文件小节：文件名 + 所在目录。"
  (my/dashboard--section "最近文件")
  (let ((files (my/dashboard--recent-files)))
    (if (null files)
        (insert "  " (propertize "（还没有最近文件）" 'face 'shadow) "\n")
      (dolist (file files)
        (let ((name (file-name-nondirectory (directory-file-name file)))
              (dir (file-name-directory file)))
          (insert "  ")
          (my/dashboard--insert-button
           (concat (my/dashboard--pad (my/dashboard--shorten name 32) 34)
                   "  "
                   (propertize (my/dashboard--shorten (abbreviate-file-name dir) 40)
                               'face 'shadow))
           file 'file)
          (insert "\n"))))))

(defun my/dashboard--insert-recent-dirs ()
  "插入最近目录小节；主目录固定在第一行。"
  (my/dashboard--section "最近目录")
  (insert "  ")
  (my/dashboard--insert-button
   (concat (my/dashboard--pad
            (abbreviate-file-name (directory-file-name my/default-directory)) 34)
           "  "
           (propertize "主目录" 'face 'shadow))
   my/default-directory 'dir)
  (insert "\n")
  (dolist (dir (my/dashboard--recent-dirs))
    (insert "  ")
    (my/dashboard--insert-button
     (my/dashboard--shorten (abbreviate-file-name (directory-file-name dir)) 60)
     dir 'dir)
    (insert "\n")))

(defun my/dashboard--insert-footer ()
  "插入按键提示。"
  (insert "\n  "
          (propertize "q 退出 · RET 打开 · TAB 移动 · g 刷新 · f 找文件 · d 主目录"
                      'face 'shadow)
          "\n"))

(defun my/dashboard-render ()
  "按当前状态重新生成首页内容。"
  (interactive)
  (unless (derived-mode-p 'my/dashboard-mode)
    (user-error "当前缓冲区不是启动首页"))
  (let ((inhibit-read-only t)
        (inhibit-modification-hooks t))
    (erase-buffer)
    (setq-local default-directory my/default-directory)
    (my/dashboard--insert-header)
    (my/dashboard--insert-recent-files)
    (my/dashboard--insert-recent-dirs)
    (my/dashboard--insert-footer)
    (goto-char (point-min))
    (set-buffer-modified-p nil)))

(defun my/dashboard--load-recentf ()
  "确保 recentf 列表已读入；recentf 本身仍由 init-base.el 的空闲定时器启用。"
  (require 'recentf)
  (unless recentf-mode
    (ignore-errors (recentf-load-list))))

(defun my/dashboard-show ()
  "显示启动首页；`q' 回到进入前的缓冲区。"
  (interactive)
  (let ((previous (current-buffer))
        (buffer (get-buffer-create my/dashboard-buffer-name)))
    (with-current-buffer buffer
      (unless (derived-mode-p 'my/dashboard-mode)
        (my/dashboard-mode))
      (setq my/dashboard--return-buffer
            (cond ((eq previous buffer) my/dashboard--return-buffer)
                  ((minibufferp previous) nil)
                  (t previous)))
      (my/dashboard--load-recentf)
      (my/dashboard-render))
    (switch-to-buffer buffer)
    (goto-char (point-min))
    (ignore-errors (forward-button 1 t))
    (message "首页：RET 打开 · TAB 移动 · g 刷新 · q 退出")))

(defun my/dashboard-open (target kind)
  "从首页打开 TARGET；KIND 为 `file' 或 `dir'，打开后关掉首页缓冲区。"
  (let ((dashboard (get-buffer my/dashboard-buffer-name)))
    (pcase kind
      ('file (find-file target))
      ('dir (dired target))
      (_ (user-error "未知的首页条目类型：%s" kind)))
    (when (and dashboard (buffer-live-p dashboard)
               (not (eq (current-buffer) dashboard)))
      (kill-buffer dashboard))))

(defun my/dashboard-open-home ()
  "从首页打开主目录（%USERPROFILE%）。"
  (interactive)
  (my/dashboard-open my/default-directory 'dir))

(defun my/dashboard-quit ()
  "关闭首页：回到进入前的缓冲区，没有则回 `*scratch*'。"
  (interactive)
  (unless (derived-mode-p 'my/dashboard-mode)
    (user-error "当前缓冲区不是启动首页"))
  (let* ((dashboard (current-buffer))
         (return my/dashboard--return-buffer)
         (target (if (and (buffer-live-p return) (not (eq return dashboard)))
                     return
                   (get-buffer-create "*scratch*"))))
    (switch-to-buffer target)
    (when (buffer-live-p dashboard)
      (kill-buffer dashboard))))

(defun my/dashboard-refresh ()
  "刷新首页：重新读取 recentf 并重画。"
  (interactive)
  (my/dashboard--load-recentf)
  (my/dashboard-render)
  (goto-char (point-min))
  (ignore-errors (forward-button 1 t))
  (message "首页已刷新"))

(defun my/dashboard-skip-p ()
  "首页不应自动显示的情形：批处理、daemon、带文件或目录参数启动。"
  (or noninteractive
      (daemonp)
      (seq-some (lambda (buffer)
                  (with-current-buffer buffer
                    (or buffer-file-name
                        (derived-mode-p 'dired-mode))))
                (buffer-list))))

(defun my/dashboard-maybe-show ()
  "启动时若没有打开文件/目录，就显示首页。

深度 -100 让它在 `my/reveal-first-frame' 之前跑完，首帧一显示就是首页。"
  (unless (my/dashboard-skip-p)
    (my/dashboard-show)))

(add-hook 'emacs-startup-hook #'my/dashboard-maybe-show -100)

;;; init-ui.el ends here
