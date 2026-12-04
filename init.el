;;; init.el --- evil 键位 + 类 VSCode 外观（合并版） -*- lexical-binding: t; coding: utf-8 -*-

;;; Commentary:
;; 这份配置 = 你原来的 init.el（evil + SPC leader + Windows IME + dired 侧栏
;;            + markdown + eglot）
;;          + 一层类 VSCode 的外观 / 鼠标 / 补全 / 代码阅读。
;;
;; 设计原则
;;   1. 键位不动：evil、SPC leader、dired 快捷键、IME 联动原样保留。
;;   2. 新功能都走 my/use 守卫：包没装成只是少个功能，不会让启动报错。
;;   3. 鼠标和键盘各管一半：鼠标管切换/打开/拖拽/缩放，键盘管编辑与跳转。
;;
;; 需要 Emacs 29.1+（本机 31.1）。
;; 想关掉某项：见下面「开关」一节。
;;; Code:

;;; ============================================================
;;; 0. 开关
;;; ============================================================

(defvar my/theme 'vscode-dark-plus
  "主主题。vscode-dark-plus 是 VSCode 原配色；装不上会自动回退。
（包名是 vscode-dark-plus-theme，主题符号是 vscode-dark-plus，别写成 vscode-dark+。）")

(defvar my/theme-fallback 'modus-vivendi-tinted
  "主主题不可用时的回退主题（你原来用的就是这个）。")

(defvar my/offline (getenv "MY_EMACS_OFFLINE")
  "非 nil 时跳过联网刷新和安装包。
临时离线启动：MY_EMACS_OFFLINE=1 emacs。")

(defvar my/eglot-auto-start t
  "非 nil 时，打开 my/eglot-modes 里的文件会自动尝试启动 LSP。")

(defvar my/enable-dashboard t
  "非 nil 时启动显示欢迎页（logo + 最近文件 + 项目）。")

(defvar my/icons-p
  (and (display-graphic-p)
       (not (null (find-font (font-spec :family "Symbols Nerd Font Mono")))))
  "是否装了 Nerd 图标字体。没装就自动退化为纯文字，不会出现方块。")

;;; ============================================================
;;; 1. 包管理
;;; ============================================================

(require 'package)
(require 'seq)

;; evil / markdown-mode 以及 dashboard 等来自 MELPA。
;; 官方 MELPA 在国内经常拉不动，默认走清华镜像；镜像不可用时换回：
;;   ("melpa" . "https://melpa.org/packages/")
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://mirrors.tuna.tsinghua.edu.cn/elpa/melpa/")))

(setq package-native-compile t
      native-comp-async-report-warnings-errors 'silent)
(package-initialize)

(defvar my/packages
  '(vertico consult marginalia orderless
    corfu cape
    nerd-icons nerd-icons-completion nerd-icons-corfu nerd-icons-dired
    doom-modeline
    dashboard vscode-dark-plus-theme
    rainbow-delimiters indent-bars hl-todo
    eldoc-box diredfl
    magit diff-hl)
  "新增功能所需的第三方包。evil / markdown-mode 由各自的 use-package 负责。")

(defvar my/failed-packages nil
  "安装失败的包，启动结束时会提示。")

(defun my/index-has-p (pkg)
  "当前归档索引里是否有 PKG。"
  (and package-archive-contents (assq pkg package-archive-contents)))

(defun my/install-packages ()
  "安装 my/packages 中缺少的包。失败只记录，不阻断启动。"
  (let ((missing (seq-remove #'package-installed-p my/packages)))
    (when missing
      (if my/offline
          (message "离线模式：跳过安装 %s" (mapconcat #'symbol-name missing ", "))
        ;; 索引里缺任何一个包就刷新一次：本地缓存可能来自旧的归档列表（比如还没有
        ;; MELPA），不刷新就会一直报 "Package ... is unavailable"。
        (when (seq-some (lambda (pkg) (not (my/index-has-p pkg))) missing)
          (condition-case err
              (package-refresh-contents)
            (error
             (message "刷新软件包索引失败：%s" (error-message-string err)))))
        (if (null package-archive-contents)
            (progn
              (setq my/failed-packages missing)
              (message "软件包索引不可用，本次跳过安装（检查网络，或换镜像源）"))
          (dolist (pkg missing)
            (condition-case err
                (progn
                  (package-install pkg)
                  (message "已安装 %s" pkg))
              (error
               (push pkg my/failed-packages)
               (message "安装 %s 失败：%s" pkg (error-message-string err))))))))))

(my/install-packages)

(require 'use-package)
(require 'bind-key nil t)
;; 不要打开 use-package-expand-minimally：那会关掉 :catch，让 :init/:config
;; 里的错误直接抛到启动流程。
(setq use-package-always-ensure nil)

(defmacro my/use (package &rest args)
  "仅当 PACKAGE 已安装时才展开 use-package 配置，缺包不影响启动。"
  (declare (indent 1))
  `(when (package-installed-p ',package)
     (use-package ,package ,@args)))

(defun my/load-theme ()
  "加载 my/theme；不可用时逐个回退，并说明每个主题失败的原因。"
  (catch 'ok
    (dolist (theme (list my/theme my/theme-fallback 'modus-vivendi))
      (when theme
        (let ((err (condition-case e
                       (progn (load-theme theme t) nil)
                     (error e))))
          (if err
              (message "主题 %s 不可用：%s" theme (error-message-string err))
            (message "主题：%s" theme)
            (throw 'ok theme)))))
    (message "没有可用主题，使用默认配色")))

;;; ============================================================
;;; 2. 基础设置（补在你原有设置之外）
;;; ============================================================

(prefer-coding-system 'utf-8)

;; 无参启动时把默认目录落在 HOME；Windows 上没有真的 HOME 时用 USERPROFILE。
;; 注意：Windows 版 Emacs 在 HOME 未设置时会把它自己填成 %APPDATA%，所以要先识别
;; 这种"合成值"，否则会掉进 AppData\Roaming。
(defun my/home-directory ()
  "返回默认工作目录：显式设置的 HOME，否则 Windows 的 USERPROFILE，再否则 `~'。"
  (let* ((home (getenv "HOME"))
         (profile (getenv "USERPROFILE"))
         (appdata (getenv "APPDATA"))
         (norm (lambda (dir)
                 (and dir
                      (condition-case nil
                          (downcase (directory-file-name (file-truename dir)))
                        (error nil)))))
         (synthetic (and home appdata
                         (equal (funcall norm home) (funcall norm appdata)))))
    (cond
     ((and home (not synthetic) (file-directory-p home)) home)
     ((and profile (file-directory-p profile)) profile)
     ((and home (file-directory-p home)) home)
     (t (expand-file-name "~")))))

;; 先记下启动时的工作目录（下面会被 HOME 规则覆盖），供「在此处打开」使用。
(defvar my/launch-directory
  (file-name-as-directory (expand-file-name default-directory))
  "Emacs 启动时的工作目录。资源管理器 Ctrl+L 启动时就是当前文件夹。")

(let ((home (file-name-as-directory (my/home-directory))))
  (setq-default default-directory home)
  (when (get-buffer "*scratch*")
    (with-current-buffer "*scratch*"
      (setq default-directory home))))

(defvar my/open-cwd-on-startup t
  "非 nil 时：无参数启动，且启动目录是一个普通目录，就直接打开该目录的 dired。
用于「在资源管理器里 Ctrl+L 输 emacs」这种在此处打开的用法。
系统目录（System32、Windows、Emacs 的 bin、盘符根、家目录）不打开，走欢迎页。")

(defun my/user-directory-p (dir)
  "判断 DIR 是否是一个有意义的工作目录（不是系统目录、不是盘符根）。"
  (let* ((dir (file-name-as-directory (expand-file-name dir)))
         (trim (directory-file-name dir))
         (root (getenv "SystemRoot"))
         (bad (delq nil
                    (list root
                          (and root (expand-file-name "System32/" root))
                          (and root (expand-file-name "SysWOW64/" root))
                          invocation-directory
                          (my/home-directory)))))
    (and (file-directory-p dir)
         ;; 盘符根，例如 c:/（directory-file-name 不会去掉这里的斜杠）
         (not (and (= (length dir) 3)
                   (string-match-p "\\`[A-Za-z]:/" dir)))
         (not (member (downcase trim)
                      (mapcar (lambda (d) (downcase (directory-file-name d)))
                              bad))))))

(defun my/maybe-open-launch-directory ()
  "无参数启动且启动目录有意义时，直接打开它。"
  (when (and my/open-cwd-on-startup
             (display-graphic-p)
             (null command-line-args)
             (my/user-directory-p my/launch-directory))
    (dired my/launch-directory)))

(add-hook 'emacs-startup-hook #'my/maybe-open-launch-directory)

;; 备份 / 自动保存 / 历史集中存放，不污染配置目录
(defvar my/var-dir (expand-file-name "var/" user-emacs-directory))
(unless (file-directory-p my/var-dir)
  (condition-case err
      (make-directory my/var-dir t)
    (error
     (display-warning
      'my/init
      (format "创建 %s 失败（%s）：备份、自动保存和历史将无处可写。"
              my/var-dir (error-message-string err))
      :warning))))

(setq backup-directory-alist
      `(("." . ,(expand-file-name "backups/" my/var-dir)))
      auto-save-file-name-transforms
      `((".*" ,(expand-file-name "autosaves/" my/var-dir) t))
      auto-save-list-file-prefix
      (expand-file-name "autosaves/.saves-" my/var-dir)
      recentf-save-file (expand-file-name "recentf" my/var-dir)
      savehist-file (expand-file-name "history" my/var-dir)
      save-place-file (expand-file-name "places" my/var-dir)
      bookmark-default-file (expand-file-name "bookmarks" my/var-dir)
      custom-file (expand-file-name "custom.el" user-emacs-directory))
(when (file-exists-p custom-file)
  (load custom-file nil t))

;; 手感
(setq scroll-conservatively 101
      scroll-margin 2
      scroll-preserve-screen-position 'always
      scroll-error-top-bottom t
      mouse-yank-at-point t
      select-enable-clipboard t
      save-interprogram-paste-before-kill t
      kill-ring-max 200
      undo-limit 800000
      undo-strong-limit 1200000
      undo-outer-limit 48000000
      inhibit-compacting-font-caches t   ; Windows 下中文字体渲染更快
      read-process-output-max (* 1024 1024) ; LSP 输出大时更顺
      tab-always-indent 'complete
      use-short-answers t
      confirm-kill-processes nil
      sentence-end-double-space nil)

(setq-default indent-tabs-mode nil
              tab-width 4
              fill-column 100
              require-final-newline t
              truncate-lines nil
              word-wrap t)

;; 中英混排不被 bidi 拖慢；要显示阿拉伯语/希伯来语就删掉这两行
(setq-default bidi-paragraph-direction 'left-to-right)
(setq bidi-inhibit-bpa t)

;; 不加 delete-selection-mode：evil 的 visual 替换已经处理选中替换
(electric-pair-mode 1)
(show-paren-mode 1)
(setq show-paren-delay 0.05
      show-paren-style 'parenthesis)

(global-auto-revert-mode 1)
(setq auto-revert-verbose nil
      global-auto-revert-non-file-buffers t
      auto-revert-interval 2)

(global-so-long-mode 1)
(savehist-mode 1)
(setq savehist-additional-variables '(search-ring regexp-search-ring))

(when (eq system-type 'windows-nt)
  (setq browse-url-browser-function #'browse-url-default-windows-browser)
  (setq explicit-shell-file-name
        (or (executable-find "pwsh")
            (executable-find "powershell.exe")
            (executable-find "powershell")
            "cmd.exe")))

;; 这里不再替 Emacs 猜 git / grep / rg 的安装位置：找不到就应该直接报错，
;; 由你把 MinGit 的 cmd（和 usr\bin）加进用户 PATH。做法见 README「环境准备」。

;;; ============================================================
;;; 3. 外观（类 VSCode）
;;; ============================================================

(global-hl-line-mode 1)
(setq hl-line-sticky-flag nil)

;; 标签页（VSCode 的 tab）
(tab-bar-mode 1)
(setq tab-bar-show t
      tab-bar-new-tab-choice "*scratch*"
      tab-bar-close-button-show 'selected)
;; 不启用 tab-bar-history-mode：它占用 C-c <left>/<right>，会和 winner-mode 抢键。

;; 窗口之间的细缝，鼠标可拖动改变宽度
(setq window-divider-default-right-width 4
      window-divider-default-bottom-width 4)
(window-divider-mode 1)
(setq frame-resize-pixelwise t)

;; 缩进参考线 / 彩色括号 / TODO 高亮 / dired 配色
(my/use indent-bars
  :hook (prog-mode . indent-bars-mode))

(my/use rainbow-delimiters
  :hook (prog-mode . rainbow-delimiters-mode))

(my/use hl-todo
  :hook (after-init . global-hl-todo-mode))

(my/use diredfl
  :hook (dired-mode . diredfl-mode))

;; 状态栏（保留 evil 状态、Git 分支、LSP、行列号）
(my/use doom-modeline
  :hook (after-init . doom-modeline-mode)
  :init
  (setq doom-modeline-height 26
        doom-modeline-bar-width 4
        doom-modeline-buffer-file-name-style 'relative-from-project
        doom-modeline-buffer-state-icon t
        doom-modeline-buffer-modification-icon t
        doom-modeline-minor-modes nil
        doom-modeline-enable-word-count nil
        doom-modeline-project-detection 'auto)
  :config
  (setq doom-modeline-icon my/icons-p))

;; 图标（装了 Nerd 字体才开）
(when my/icons-p
  (my/use nerd-icons-completion
    :hook (after-init . nerd-icons-completion-mode))
  (my/use nerd-icons-corfu
    :after corfu
    :config
    (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))
  (my/use nerd-icons-dired
    :hook (dired-mode . nerd-icons-dired-mode)))

;;; ============================================================
;;; 4. 鼠标层
;;; ============================================================

;; 右键上下文菜单（Emacs 29+ 内置）
(context-menu-mode 1)

;; 平滑滚动
(pixel-scroll-precision-mode 1)
(setq pixel-scroll-precision-use-momentum t
      mouse-wheel-progressive-speed t
      mouse-wheel-follow-mouse t
      mouse-wheel-scroll-amount '(1 ((shift) . 5)))

;; Ctrl + 滚轮缩放
(defun my/zoom-in (event)
  (interactive "e")
  (text-scale-increase 1))

(defun my/zoom-out (event)
  (interactive "e")
  (text-scale-decrease 1))

(keymap-global-set "C-<wheel-up>" #'my/zoom-in)
(keymap-global-set "C-<wheel-down>" #'my/zoom-out)

;; 键盘缩放：C-= 放大（C-- 是 negative-argument，不抢），缩小用 C-x C--，C-x C-0 复位
(keymap-global-set "C-=" #'text-scale-increase)

;; 拖拽选区（可拖到别的 buffer 或别的应用）
(setq mouse-drag-and-drop-region t
      mouse-drag-and-drop-region-cut-when-buffers-differ t)

;; dired 里可以把文件拖出去（Emacs 29+）
(when (fboundp 'dired-mouse-drag-files-mode)
  (add-hook 'dired-mode-hook #'dired-mouse-drag-files-mode))

;;; ============================================================
;;; 5. 补全层：命令面板 / 快速打开 / 全局搜索
;;; ============================================================

(setq completion-styles '(orderless basic)
      completion-category-defaults nil
      completion-category-overrides '((file (styles basic partial-completion))
                                      (eglot (styles orderless basic)))
      completion-auto-help 'always
      completion-ignore-case t
      read-file-name-completion-ignore-case t
      read-buffer-completion-ignore-case t
      enable-recursive-minibuffers t)

(my/use vertico
  :hook (after-init . vertico-mode)
  :init
  (setq vertico-cycle t
        vertico-count 15
        vertico-resize t))

(my/use marginalia
  :hook (after-init . marginalia-mode)
  :init
  (setq marginalia-annotators
        '(marginalia-annotators-heavy marginalia-annotators-light nil)))

(defun my/search-project ()
  "在项目里搜索：优先 ripgrep，没有就用 grep。"
  (interactive)
  (if (executable-find "rg")
      (consult-ripgrep)
    (consult-grep)))

(my/use consult
  :bind (("C-x b"   . consult-buffer)
         ("C-x C-b" . consult-buffer)
         ("C-x C-r" . consult-recent-file)
         ("C-S-f"   . my/search-project)
         ("M-g g"   . consult-goto-line)
         ("M-g i"   . consult-imenu)
         ("M-g o"   . consult-outline)
         ("M-s l"   . consult-line))
  :init
  (setq consult-narrow-key "<"
        consult-async-min-input 2
        consult-async-input-debounce 0.2
        consult-async-input-throttle 0.4
        consult-line-numbers-widen t))

(when (executable-find "rg")
  (setq xref-search-program 'ripgrep))

;; 自动补全弹窗
(my/use corfu
  :hook (after-init . global-corfu-mode)
  :init
  (setq corfu-auto t
        corfu-auto-prefix 2
        corfu-auto-delay 0.15
        corfu-count 12
        corfu-cycle t
        corfu-preselect 'prompt
        corfu-popupinfo-delay '(0.4 . 0.2))
  :config
  (corfu-popupinfo-mode 1))

(defun my/cape-setup ()
  (add-hook 'completion-at-point-functions #'cape-dabbrev nil t)
  (add-hook 'completion-at-point-functions #'cape-keyword nil t))

(my/use cape
  :hook (prog-mode . my/cape-setup))

;;; ============================================================
;;; 6. 代码阅读：定义 / 引用 / 文档 / 结构
;;; ============================================================

;; 你原有的 gd / gr 和 SPC m 菜单继续有效（见下面的 eglot 配置）。
;; 这里补：悬浮文档、符号列表、大纲、tree-sitter 自动切换。

(when (display-graphic-p)
  (my/use eldoc-box
    ;; 这个模式是 buffer-local 的，所以在 eglot 接管缓冲区时按 buffer 打开
    :hook (eglot-managed-mode . eldoc-box-hover-at-point-mode)
    :init
    (setq eldoc-box-max-pixel-width 820
          eldoc-box-max-pixel-height 620)
    :config
    (keymap-global-set "C-c d" #'eldoc-box-help-at-point)))

(defun my/eglot-maybe-start ()
  "尝试启动 eglot；找不到语言服务器时只提示，不中断打开文件。"
  (when my/eglot-auto-start
    (condition-case err
        (eglot-ensure)
      (error
       (message "LSP 未启动（%s）：%s" major-mode (error-message-string err))))))

;; tree-sitter：只对"语法已装好"的语言切换，避免一打开就报错
(defun my/ts-remap (mode ts-mode lang)
  (when (and (fboundp 'treesit-language-available-p)
             (treesit-language-available-p lang))
    (add-to-list 'major-mode-remap-alist (cons mode ts-mode))))

(when (and (fboundp 'treesit-available-p) (treesit-available-p))
  (dolist (spec '((python-mode python-ts-mode python)
                  (js-mode     js-ts-mode     javascript)
                  (css-mode    css-ts-mode    css)
                  (json-mode   json-ts-mode   json)
                  (yaml-mode   yaml-ts-mode   yaml)
                  (sh-mode     bash-ts-mode   bash)))
    (apply #'my/ts-remap spec))
  (when (treesit-language-available-p 'typescript)
    (add-to-list 'auto-mode-alist '("\\.ts\\'" . typescript-ts-mode)))
  (when (treesit-language-available-p 'tsx)
    (add-to-list 'auto-mode-alist '("\\.tsx\\'" . tsx-ts-mode))))

;;; ============================================================
;;; 7. 项目 / Git / dired
;;; ============================================================

(setq project-vc-extra-root-markers '("package.json" "pyproject.toml"
                                      "Cargo.toml" "go.mod"
                                      "Makefile" "CMakeLists.txt"))
(setq project-list-file (expand-file-name "projects" my/var-dir))

(setq project-switch-commands
      '((project-find-file "打开项目文件" ?f)
        (project-find-regexp "项目内搜索" ?g)
        (project-dired "Dired" ?d)
        (magit-project-status "Git" ?m)
        (project-eshell "Eshell" ?e)))

(setq dired-dwim-target t
      dired-recursive-copies 'always
      dired-recursive-deletes 'always
      dired-listing-switches (if (eq system-type 'windows-nt) "-al" "-alh"))
(when (boundp 'dired-kill-when-opening-new-dired-buffer)
  (setq dired-kill-when-opening-new-dired-buffer t))

(my/use magit
  :bind ("C-x g" . magit-status)
  :init
  (setq magit-display-buffer-function
        #'magit-display-buffer-same-window-except-diff-v1
        magit-save-repository-buffers 'dontask))

(my/use diff-hl
  :hook (after-init . global-diff-hl-mode)
  :init
  (setq diff-hl-update-async t)
  :config
  (when (fboundp 'diff-hl-magit-post-refresh)
    (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh)))

;;; ============================================================
;;; 8. 外观增强：顶栏面包屑 / 定点补色
;;; ============================================================

(defvar my/header-line-enabled t
  "非 nil 时在窗口顶部显示「项目 ▸ 文件」面包屑。")

(defvar my/face-tuning-enabled t
  "非 nil 时给标签栏、顶栏、行号等补 VSCode 风格的层次。")

(defvar my/use-solaire nil
  "非 nil 且装了 solaire-mode 时，让非活动窗口变暗。
需要先 M-x package-install RET solaire-mode。")

(require 'project)

(defvar-local my/header-line--cache nil
  "当前 buffer 的面包屑缓存，元素是 (KEY . TEXT)。")

(defun my/header-line--compute ()
  "计算当前 buffer 的顶栏文本。"
  (let ((name (buffer-name))
        (file (buffer-file-name)))
    (cond
     ((or (minibufferp) (string-prefix-p " " name)) "")
     ((derived-mode-p 'dired-mode)
      (concat (propertize " " 'display '(space :width 1))
              (propertize "目录" 'face 'shadow)
              "  "
              (propertize (abbreviate-file-name default-directory) 'face 'bold)))
     (t
      (let* ((proj (ignore-errors (project-current)))
             (pname (and proj (ignore-errors (project-name proj))))
             (rel (and proj file
                       (ignore-errors
                         (file-relative-name file (project-root proj))))))
        (concat
         (propertize " " 'display '(space :width 1))
         (if pname (concat (propertize pname 'face 'bold) "  ▸  ") "")
         (propertize (or rel file "") 'face 'shadow)))))))

(defun my/header-line--string ()
  "返回顶栏文本；按 buffer 缓存，避免每次重绘都去算项目根目录。"
  (let ((key (list (buffer-file-name) default-directory)))
    (unless (and my/header-line--cache
                 (equal (car my/header-line--cache) key))
      (setq my/header-line--cache
            (cons key (my/header-line--compute))))
    (cdr my/header-line--cache)))

(defun my/header-line--enable ()
  "只在文件 / 目录 buffer 上挂面包屑。
其它 buffer（dashboard、scratch 等）不挂，避免和标签页标题重复。"
  (when my/header-line-enabled
    (setq-local header-line-format '(:eval (my/header-line--string)))))

(add-hook 'find-file-hook #'my/header-line--enable)
(add-hook 'dired-mode-hook #'my/header-line--enable)

(defun my/apply-faces ()
  "在主题之上补几处层次感；换主题后会被重新调用。
不存在的 face 直接跳过并提示，绝不因为一个配色把整个启动搞挂。"
  (when (and my/face-tuning-enabled (display-graphic-p))
    (let (missing)
      (dolist (spec
               '((tab-bar :background "#252526" :foreground "#9d9d9d")
                 (tab-bar-tab :background "#1e1e1e" :foreground "#ffffff"
                              :overline "#007acc" :weight bold)
                 (tab-bar-tab-inactive :background "#252526" :foreground "#9d9d9d"
                                       :overline "#252526" :weight normal)
                 (header-line :background "#252526" :foreground "#9d9d9d"
                              :box (:line-width 1 :color "#333333"))
                 (hl-line :background "#2a2d2e")
                 (window-divider :foreground "#3c3c3c")
                 (vertical-border :foreground "#3c3c3c")
                 (line-number :background "#1e1e1e" :foreground "#858585")
                 (line-number-current-line :background "#1e1e1e" :foreground "#c6c6c6")))
        (if (facep (car spec))
            (apply #'set-face-attribute (car spec) nil (cdr spec))
          (push (car spec) missing)))
      (when missing
        (message "这些 face 在当前 Emacs 里不存在，已跳过：%S" (nreverse missing))))))

(my/apply-faces)
(when (boundp 'enable-theme-functions)
  (add-hook 'enable-theme-functions #'my/apply-faces))

(when (and my/use-solaire (package-installed-p 'solaire-mode))
  (my/use solaire-mode
    :hook (after-init . solaire-global-mode)))

;;; ============================================================
;;; 9. 右键菜单：换成 Emacs 自己画的列表
;;; ============================================================
;;
;; Windows 的原生弹出菜单由系统绘制（白底、系统字体），主题改不了它。
;; 这里把 mouse-3 换成 vertico 列表：深色、可搜索、带键位提示、按上下文生成。
;; 想回到系统菜单：(setq my/context-menu-style 'native)

(defvar my/context-menu-style 'themed
  "右键菜单样式。themed 用 vertico 列表；native 用系统原生菜单。")

(defun my/context-menu--parse (val)
  "把 keymap 里的一个值解析成 (LABEL CMD PROPS)，不是菜单项时返回 nil。"
  (when (and (consp val) (eq (car val) 'menu-item))
    (list (nth 1 val) (nth 2 val) (nthcdr 3 val))))

(defun my/context-menu--enabled-p (props)
  "菜单项的 :enable 条件是否成立。"
  (let ((form (plist-get props :enable)))
    (or (null form)
        (condition-case nil (eval form) (error nil)))))

(defun my/context-menu--needs-event-p (cmd)
  "命令是否要求真实的鼠标事件（interactive \"e\"），这种在列表里跑不了。"
  (let ((form (and (commandp cmd) (interactive-form cmd))))
    (and form (equal (nth 1 form) "e"))))


(defun my/context-menu--items (map &optional prefix depth)
  "把 MAP 展开成 ((LABEL CMD KEYS) ...)，子菜单用「父 ▸ 子」摊平。"
  (let (items)
    (map-keymap
     (lambda (_key val)
       (let* ((parsed (my/context-menu--parse val))
              (label (nth 0 parsed))
              (cmd (nth 1 parsed))
              (props (nth 2 parsed)))
         (when (and parsed (stringp label) (not (string= label "--")))
           (cond
            ((keymapp cmd)
             (when (< (or depth 0) 2)
               (setq items
                     (append items
                             (my/context-menu--items
                              cmd
                              (concat (or prefix "") label "  ▸  ")
                              (1+ (or depth 0)))))))
            ((and (commandp cmd)
                  (my/context-menu--enabled-p props)
                  (not (my/context-menu--needs-event-p cmd)))
             (setq items
                   (append items
                           (list (list (concat (or prefix "") label)
                                       cmd
                                       (plist-get props :keys))))))))))
     map)
    items))

(defun my/context-menu--present (items)
  "用 vertico 显示 ITEMS，选中后执行命令或进入子菜单。"
  (let ((table (make-hash-table :test #'equal))
        (cands nil))
    (dolist (item items)
      (let* ((label (nth 0 item))
             (keys (nth 2 item))
             (icon (if (and my/icons-p (fboundp 'nerd-icons-faicon))
                       (nerd-icons-faicon "nf-fa-angle_right" :face 'shadow)
                     ""))
             (suffix (if (and keys (stringp keys) (not (string-empty-p keys)))
                         (concat "  " (propertize keys 'face 'shadow))
                       ""))
             (disp (concat icon label suffix)))
        (puthash disp (cons (nth 1 item) label) table)
        (push disp cands)))
    (let ((choice (completing-read "操作: " (nreverse cands) nil t)))
      (when choice
        (let* ((entry (gethash choice table))
               (cmd (car entry))
               (label (cdr entry)))
          (if (keymapp cmd)
              (my/context-menu--present
               (my/context-menu--items cmd (concat label "  ▸  ") 1))
            (condition-case err
                (call-interactively cmd)
              (error
               (message "菜单项执行失败：%s"
                        (error-message-string err))))))))))

(defun my/context-menu (event)
  "在点击位置弹出操作列表。EVENT 是 mouse-3 事件。"
  (interactive "e")
  (let* ((start (event-start event))
         (window (posn-window start))
         (pos (posn-point start)))
    (unless (windowp window)
      (user-error "没有可用的窗口"))
    (with-selected-window window
      (when (and pos (integer-or-marker-p pos))
        (goto-char pos))
      (let ((items (my/context-menu--items (context-menu-map))))
        (if (or (null items) (eq my/context-menu-style 'native))
            (context-menu-open event)
          (my/context-menu--present items))))))

;; 保留 context-menu-mode（终端和 M-x context-menu-open 还要用），只换鼠标那条
(with-eval-after-load 'mouse
  (keymap-set context-menu-mode-map "<mouse-3>" #'my/context-menu))

;; 精简条目：去掉 prog/elisp 那两棵巨型子菜单
(setq context-menu-functions
      '(t context-menu-region context-menu-project context-menu-vc context-menu-undo))

;;; ============================================================
;;; 以下是你原来的配置（原样保留，仅个别行按新需求调整）
;;; ============================================================

;; Windows native compilation uses the assembler and linker beside emacs.exe.
(when (eq system-type 'windows-nt)
  (setenv "PATH" (concat invocation-directory path-separator (getenv "PATH"))))

(setq inhibit-startup-screen t)
(menu-bar-mode 1)   ; 鼠标用户需要菜单栏；纯键盘可改回 -1
(tool-bar-mode -1)
(scroll-bar-mode 1)
(my/load-theme)

(use-package display-line-numbers
  :hook ((prog-mode text-mode) . display-line-numbers-mode))

(when (display-graphic-p)
  (set-face-attribute 'default nil :family "Consolas" :height 120)
  (dolist (script '(han (#x3000 . #x303f) (#xff01 . #xff60)))
    (set-fontset-font t script (font-spec :family "Microsoft YaHei"))))

(use-package which-key
  :init (setq which-key-idle-delay 0.5)
  :config
  (which-key-setup-side-window-bottom)
  (which-key-mode 1))

(recentf-mode 1)
(save-place-mode 1)
(savehist-mode 1)

;; A label and its command live together so which-key can read the map.
(defun my-display-toggle-opacity ()
  "Toggle opacity on the selected Windows GUI frame."
  (interactive)
  (unless (eq (window-system) 'w32)
    (user-error "终端透明度由终端宿主管理"))
  (set-frame-parameter nil 'alpha
                       (if (equal (car-safe (frame-parameter nil 'alpha)) 95) 100
                         (if (equal (frame-parameter nil 'alpha) 95) 100 95))))

(defun my-display-reset-text-scale ()
  "Reset the text scale in the current buffer."
  (interactive)
  (text-scale-set 0))

(defvar my-leader-map
  (define-keymap
    "SPC" '("执行命令" . execute-extended-command)
    "f" (cons "文件" (define-keymap
                      "f" '("打开文件" . find-file)
                      "s" '("保存" . save-buffer)
                      "j" '("在目录中定位" . dired-jump)
                      "t" '("开关目录侧栏" . my-dired-sidebar-toggle)
                      "r" '("最近文件" . recentf-open)))
    "p" (cons "项目" (define-keymap "f" '("查找项目文件" . project-find-file)
                       "g" '("搜索项目正文" . project-find-regexp)))
    "b" (cons "缓冲区" (define-keymap "b" '("切换缓冲区" . switch-to-buffer)))
    "t" (cons "显示"
              (define-keymap
                "+" '("放大字号" . text-scale-increase)
                "-" '("缩小字号" . text-scale-decrease)
                "0" '("恢复字号" . my-display-reset-text-scale)
                "a" '("切换窗口透明度" . my-display-toggle-opacity)))
    "j" (cons "跳转" (define-keymap "i" '("标题或符号" . imenu)))))

(defun my-evil-normal-close-ime ()
  "Close the Windows IME when the selected buffer enters Normal state."
  (when (and (eq (window-system) 'w32)
             (eq (current-buffer) (window-buffer (selected-window))))
    (w32-set-ime-open-status nil)))

(use-package evil
  :ensure t
  :init
  ;; Evil 1.15.0 expects this list on Emacs 31 (emacs-evil/evil#1983).
  (defvar evil-mode-buffers nil)
  (setq evil-undo-system 'undo-redo
        evil-respect-visual-line-mode t)
  :config
  (add-hook 'evil-normal-state-entry-hook #'my-evil-normal-close-ime)
  (evil-mode 1)
  (evil-define-key '(normal visual) 'global (kbd "SPC") my-leader-map))

(defun my-bind-mode-menu (mode-map label commands)
  "Put COMMANDS under SPC m in MODE-MAP, with LABEL shown by which-key."
  (evil-define-key* '(normal visual) mode-map (kbd "SPC")
    (define-keymap :parent my-leader-map "m" (cons label commands))))

(require 'dired)
(add-hook 'dired-mode-hook #'dired-hide-details-mode)

(define-derived-mode my-dired-sidebar-mode dired-mode "目录栏"
  "Browse one directory in the left window.")

(defun my-dired-sidebar-show (directory &optional file)
  "Show DIRECTORY in this frame's sidebar and, if present, select FILE."
  (let ((buffer (dired-internal-noselect
                 (file-name-as-directory (expand-file-name directory))
                 nil #'my-dired-sidebar-mode)))
    (select-window
     (display-buffer-in-side-window
      buffer '((side . left) (slot . -1) (window-width . 28)
               (window-parameters . ((my-dired-sidebar . t))))))
    (when file (dired-goto-file file))))

(defun my-dired-sidebar-toggle ()
  "Show the current file's directory or close the visible sidebar."
  (interactive)
  (let ((window (window-with-parameter 'my-dired-sidebar)))
    (if window (delete-window window)
      (my-dired-sidebar-show (if buffer-file-name (file-name-directory buffer-file-name)
                               default-directory)
                             buffer-file-name)
      (message "按 ? 查看目录快捷键"))))

(defun my-dired-sidebar-up ()
  "Show the parent directory with point on the directory just left."
  (interactive)
  (let* ((directory (dired-current-directory))
         (parent (file-name-parent-directory directory)))
    ;; A Windows share itself is the root of its filesystem.
    (when (and parent (not (string-equal-ignore-case parent directory))
               (not (string-match-p "\\`//[^/]+/[^/]+/\\'" directory)))
      (my-dired-sidebar-show parent (directory-file-name directory)))))

(defun my-dired-sidebar-open (&optional preview)
  "Enter a directory, or open its file in the editing window.
With PREVIEW, keep focus in the sidebar."
  (interactive)
  (let ((file (dired-get-file-for-visit)))
    (if (and (not preview) (file-directory-p file))
        (my-dired-sidebar-show file)
      (let ((target (or (get-mru-window nil nil t)
                        (user-error "没有可用的正文窗口"))))
        (with-selected-window target (find-file file))
        (unless preview (select-window target))))))

(defun my-dired-help ()
  "Show the navigation keys shared by Dired and its sidebar."
  (interactive)
  (which-key-show-keymap 'my-dired-keys t))

(defvar my-dired-keys
  (let ((open '("进入目录或打开文件" . dired-find-file)))
    (define-keymap
      "h"   '("返回上级" . dired-up-directory)
      "j"   '("下一项" . dired-next-line)
      "k"   '("上一项" . dired-previous-line)
      "l"   open
      "RET" open
      "C-o" '("预览文件，焦点留在目录" . dired-display-file)
      "C-c" (cons "目录操作" (define-keymap "r" '("预览正则替换差异" . dired-do-replace-regexp-as-diff)))
      "("   '("显示或隐藏详情" . dired-hide-details-mode)
      "q"   '("退出目录" . quit-window)
      "?"   '("目录快捷键" . my-dired-help)
      "SPC" (cons "主菜单" my-leader-map))))

(map-keymap
 (lambda (event binding)
   (evil-define-key* '(normal visual) dired-mode-map (vector event) binding))
 my-dired-keys)

;; The sidebar inherits the same keys and only changes window handling.
(define-keymap :keymap my-dired-sidebar-mode-map
  "<remap> <dired-up-directory>" #'my-dired-sidebar-up
  "<remap> <dired-find-file>"    #'my-dired-sidebar-open
  "<remap> <dired-display-file>" (lambda () (interactive) (my-dired-sidebar-open t))
  "<remap> <quit-window>"        #'my-dired-sidebar-toggle
  "^"                            #'undefined)

(use-package markdown-mode
  :ensure t
  :mode ("\\.md\\'" "\\.markdown\\'")
  :hook (markdown-mode . visual-line-mode)
  :config
  (my-bind-mode-menu
   markdown-mode-map "Markdown"
   (define-keymap "T" (cons "显示" (define-keymap
                                   "m" '("显示或隐藏标记" . markdown-toggle-markup-hiding)))))
  (evil-define-key 'normal markdown-mode-map
    (kbd "TAB") #'markdown-cycle
    (kbd "<tab>") #'markdown-cycle))

(use-package eglot
  :hook (((c-mode c++-mode c-ts-mode c++-ts-mode
           python-mode python-ts-mode
           js-ts-mode typescript-ts-mode tsx-ts-mode
           rust-ts-mode go-ts-mode java-ts-mode) . my/eglot-maybe-start)
         (eglot-managed-mode . evil-normalize-keymaps))
  :init (setq eglot-autoshutdown t)
  :config
  (evil-define-key 'normal eglot-mode-map
    (kbd "g d") '("跳到定义" . xref-find-definitions)
    (kbd "g r") '("查找引用" . xref-find-references))
  (my-bind-mode-menu
   eglot-mode-map "读代码"
   (define-keymap
     "c" '("函数调用关系" . eglot-show-call-hierarchy)
     "k" '("符号类型与文档" . eldoc)
     "e" '("本文件诊断" . flymake-show-buffer-diagnostics)
     "n" '("下一处诊断" . flymake-goto-next-error)
     "p" '("上一处诊断" . flymake-goto-prev-error))))

;; A TTY client cannot use the GUI frame's IME. Keep one inbox PowerShell
;; process attached to this Emacs console, so each Escape needs only one request.
(defconst portable-tty-ime-script "$ErrorActionPreference = 'Stop'
$inputPipe = [Console]::In
$outputPipe = [Console]::Out
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes,WindowsBase
Add-Type -ReferencedAssemblies UIAutomationClient,UIAutomationTypes,WindowsBase -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Automation;

public static class TerminalIme {
    [DllImport(\"kernel32\")] static extern bool FreeConsole();
    [DllImport(\"kernel32\")] static extern bool AttachConsole(uint pid);
    [DllImport(\"kernel32\")] static extern IntPtr GetConsoleWindow();
    [DllImport(\"user32\")] static extern IntPtr GetForegroundWindow();
    [DllImport(\"user32\")] static extern IntPtr GetAncestor(IntPtr win, uint kind);
    [DllImport(\"user32\")] static extern uint GetWindowThreadProcessId(IntPtr win, out uint pid);
    [DllImport(\"user32\", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr win, StringBuilder name, int n);
    [StructLayout(LayoutKind.Sequential)] struct Gui {
        public int size, flags; public IntPtr active, focus, capture, menu, move, caret; public int left,top,right,bottom;
    }
    [DllImport(\"user32\")] static extern bool GetGUIThreadInfo(uint id, ref Gui gui);
    [DllImport(\"imm32\")] static extern IntPtr ImmGetDefaultIMEWnd(IntPtr window);
    [DllImport(\"user32\", CharSet=CharSet.Unicode)] static extern IntPtr SendMessageTimeout(
        IntPtr win, uint msg, IntPtr command, IntPtr val, uint flags, uint timeout, out IntPtr result);
    static IntPtr console;
    static uint Owner(IntPtr window) { uint pid; GetWindowThreadProcessId(window,out pid); return pid; }
    public static bool Attach(uint pid) {
        FreeConsole(); if (!AttachConsole(pid)) return false;
        console=GetConsoleWindow(); return console!=IntPtr.Zero;
    }
    static IntPtr Window() {
        var top=GetAncestor(console,3);
        var name=new StringBuilder(80);
        if(top==IntPtr.Zero || top!=GetForegroundWindow() || GetClassName(top,name,name.Capacity)==0 ||
           name.ToString()!=\"CASCADIA_HOSTING_WINDOW_CLASS\") return IntPtr.Zero;
        using(var p=Process.GetProcessById((int)Owner(top)))
            return String.Equals(p.ProcessName,\"WindowsTerminal\",StringComparison.OrdinalIgnoreCase) ? top : IntPtr.Zero;
    }
    static IntPtr Focus(IntPtr top) {
        var g=new Gui(); g.size=Marshal.SizeOf(typeof(Gui));
        if(top==IntPtr.Zero || GetForegroundWindow()!=top || !GetGUIThreadInfo(0,ref g) ||
           g.active!=top || g.menu!=IntPtr.Zero || g.move!=IntPtr.Zero || g.focus==IntPtr.Zero ||
           GetAncestor(g.focus,2)!=top || Owner(g.focus)!=Owner(top)) return IntPtr.Zero;
        return g.focus;
    }
    static bool OwnPane(IntPtr top) {
        var root=AutomationElement.FromHandle(top);
        var focus=AutomationElement.FocusedElement;
        if(focus==null || focus.Current.ClassName!=\"TermControl\") return false;
        var panes=root.FindAll(TreeScope.Descendants,new PropertyCondition(AutomationElement.ClassNameProperty,\"TermControl\"));
        var tabs=root.FindAll(TreeScope.Descendants,new PropertyCondition(AutomationElement.ControlTypeProperty,ControlType.TabItem));
        // Several tabs or splits share one HWND and cannot be identified by the console owner.
        return tabs.Count==1 && panes.Count==1 && Automation.Compare(focus,panes[0]);
    }
    static long Control(IntPtr ime,int cmd,long arg) {
        IntPtr result;
        if(SendMessageTimeout(ime,0x0283,(IntPtr)cmd,(IntPtr)arg,0x23,60,out result)==IntPtr.Zero)
            throw new TimeoutException();
        return result.ToInt64();
    }
    public static string Close(long expiry) {
        var top=Window(); var focus=Focus(top);
        if(focus==IntPtr.Zero || !OwnPane(top)) return \"unmatched-pane\";
        var ime=ImmGetDefaultIMEWnd(focus);
        if(ime==IntPtr.Zero || Owner(ime)!=Owner(top)) return \"no-ime\";
        long mode=Control(ime,1,0);
        if(DateTime.UtcNow.Ticks>expiry || Focus(top)!=focus) return \"focus-changed\";
        // Clear the native-character flag, preserving all other conversion flags.
        if(mode>=0 && mode<=65535 && (mode&1)!=0) Control(ime,2,mode & ~1L);
        if(DateTime.UtcNow.Ticks>expiry || Focus(top)!=focus) return \"focus-changed\";
        Control(ime,6,0);
        return \"closed\";
    }
}
'@
$ownerId=$inputPipe.ReadLine()
if (-not [TerminalIme]::Attach([uint32]$ownerId)) { throw 'No Emacs console' }
$outputPipe.WriteLine('ready')
$outputPipe.Flush()
while ($null -ne ($expiry=$inputPipe.ReadLine())) {
    try { $result=[TerminalIme]::Close([long]$expiry) } catch { $result='unavailable' }
    $outputPipe.WriteLine('ime '+$result)
    $outputPipe.Flush()
}")

(defvar portable-tty-ime-process nil)
(defvar portable-tty-ime-status nil)

(defun portable-tty-ime-read (_process output)
  (when (string-match "\\(?:ready\\|ime [a-z-]+\\)" output)
    (setq portable-tty-ime-status (match-string 0 output))))

(defun portable-tty-ime-start ()
  (when (and (eq system-type 'windows-nt) (not noninteractive)
             (not (display-graphic-p)) (getenv "WT_SESSION"))
    (setq portable-tty-ime-process
          (make-process
           :name "terminal-ime" :connection-type 'pipe :noquery t :buffer nil
           :filter #'portable-tty-ime-read :sentinel #'ignore :coding 'utf-8-unix
           :command
           (list (expand-file-name "System32/WindowsPowerShell/v1.0/powershell.exe" (getenv "SystemRoot"))
                 "-NoLogo" "-NoProfile" "-NonInteractive" "-EncodedCommand"
                 (base64-encode-string (encode-coding-string portable-tty-ime-script 'utf-16le) t))))
    (process-send-string portable-tty-ime-process (format "%d\n" (emacs-pid)))))

(defun portable-tty-ime-normal ()
  (when (and (eq this-command 'evil-normal-state)
             (memq last-command-event '(escape 27))
             (eq (current-buffer) (window-buffer (selected-window)))
             (not (display-graphic-p)) (process-live-p portable-tty-ime-process))
    (let ((until (+ (float-time) 0.45)))
      (setq portable-tty-ime-status nil)
      (process-send-string portable-tty-ime-process
                           (format "%d\n" (+ (* 62135596800 10000000)
                                              (car (time-convert (current-time) 10000000)) 3500000)))
      (while (and (not portable-tty-ime-status) (process-live-p portable-tty-ime-process)
                  (< (float-time) until))
        (accept-process-output portable-tty-ime-process 0.01)))))

(add-hook 'after-init-hook #'portable-tty-ime-start)
(add-hook 'evil-normal-state-entry-hook #'portable-tty-ime-normal)

;;; ============================================================
;;; 收尾
;;; ============================================================

;; F8 = VSCode 的资源管理器（直接复用你的 dired 侧栏）
(keymap-global-set "<f8>" #'my-dired-sidebar-toggle)

;; 启动欢迎页：logo + 最近文件 + 项目。没打开文件时出现，打开文件自动消失。
(when my/enable-dashboard
  (my/use dashboard
    :demand t
    :init
    (setq dashboard-startup-banner 'logo
          dashboard-banner-logo-title "Emacs · evil + VSCode"
          dashboard-center-content t
          dashboard-vertically-center-content t
          dashboard-navigation-cycle t
          dashboard-items '((recents . 8)
                            (projects . 4)
                            (bookmarks . 3))
          dashboard-set-heading-icons my/icons-p
          dashboard-set-file-icons my/icons-p
          dashboard-display-icons-p my/icons-p
          dashboard-icon-type 'nerd-icons
          dashboard-projects-backend 'project-el
          dashboard-footer-messages
          '("SPC 打开菜单 · C-x g Git · C-x b 快速打开 · C-S-f 项目搜索"))
    :config
    (dashboard-setup-startup-hook)))

;; 启动耗时（回显区 / *Messages*）
(add-hook 'emacs-startup-hook
          (lambda ()
            (message "Emacs 就绪：%.2f 秒"
                     (float-time (time-subtract (current-time)
                                                before-init-time)))))

;; 有包装失败时明确提示，而不是静默少功能
(when my/failed-packages
  (display-warning
   'my/init
   (format "这些包没装上：%s。检查网络后重启 Emacs，或 M-x package-install 手动安装。"
           (mapconcat #'symbol-name my/failed-packages ", "))
   :warning))

(provide 'init)
;;; init.el ends here
