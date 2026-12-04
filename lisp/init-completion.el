;;; init-completion.el --- Minibuffer 与补全 -*- lexical-binding: t; -*-

;;; Commentary:
;; Minibuffer 是最核心的交互层：vertico（纵向列表）+ orderless（顺序无关匹配）
;; + marginalia（注解）+ consult（buffer/搜索/行号/大纲）+ corfu（仅代码区弹窗）。

;;; Code:

(eval-when-compile (require 'use-package))

(declare-function project-root "project" (project))

;; 核心交互，随启动加载（每个都很轻）。
(use-package vertico
  :ensure t
  :init (vertico-mode 1)
  :config (setq vertico-cycle t
                vertico-count 12))

(use-package orderless
  :ensure t
  :init (setq completion-styles '(orderless basic)
              completion-category-overrides '((file (styles basic partial-completion)))))

(use-package marginalia
  :ensure t
  :init (marginalia-mode 1)
  :config (setq marginalia-annotators
                '(marginalia-annotators-heavy marginalia-annotators-light nil)))

;; consult 命令全部是 autoload，平时不加载，用到才进来。
(use-package consult
  :ensure t
  :defer t
  :init (setq consult-preview-key 'any
              consult-async-min-input 2
              consult-async-input-debounce 0.2
              consult-async-input-throttle 0.3))

(keymap-global-set "M-g i" #'consult-imenu)

(defun my/search-project ()
  "项目内全局搜索（ripgrep）；没有 rg 时明确报错而不是静默降级。"
  (interactive)
  (unless (executable-find "rg")
    (user-error "没有找到 ripgrep：先 `winget install BurntSushi.ripgrep.MSVC` 再重开 Emacs"))
  (consult-ripgrep (or (ignore-errors (project-root (project-current t)))
                       default-directory)))

;; 补全只在代码缓冲区里出现，其他模式保持安静。
(use-package corfu
  :ensure t
  :defer t
  :hook (prog-mode . corfu-mode)
  :init (with-no-warnings
          (setq corfu-auto t
                corfu-auto-delay 0.25
                corfu-auto-prefix 2
                corfu-cycle t
                corfu-quit-no-match 'separator))
  :config (corfu-popupinfo-mode 1))

;;; init-completion.el ends here
