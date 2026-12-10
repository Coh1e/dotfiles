# dotfiles

My personal configuration files.

## Contents

| Path          | Description                                                    |
| ------------- | -------------------------------------------------------------- |
| `emacs.d/`    | Emacs configuration (`init.el` / `early-init.el`), Emacs 31 setup |
| `nvim/`       | Minimal read-only-oriented Neovim config (treesitter + fzf-lua) |

## Notes

- `emacs.d/` history was imported from the former standalone `Coh1e/emacs.d`
  repository via `git subtree`; that repository has since been deleted, so this
  is now the single source of truth for the Emacs configuration.
- Runtime state (`elpa/`, `eln-cache/`, `var/`, …) is ignored inside
  `emacs.d/` by its own `.gitignore`.
