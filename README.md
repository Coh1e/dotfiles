# dotfiles

My personal configuration files.

## Contents

| Path          | Description                                                    |
| ------------- | -------------------------------------------------------------- |
| `emacs.d/`    | Emacs configuration (`init.el` / `early-init.el`), Emacs 31 setup |

## Notes

- `emacs.d/` history was imported from the former standalone `Coh1e/emacs.d`
  repository via `git subtree`, so it can still be updated with
  `git subtree pull --prefix=emacs.d <url> main` if needed.
- Runtime state (`elpa/`, `eln-cache/`, `var/`, …) is ignored inside
  `emacs.d/` by its own `.gitignore`.
