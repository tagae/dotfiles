TODO
====

Replace external Emacs packages with built-in features
------------------------------------------------------

Checked against Emacs 31.1. A number in brackets is the first Emacs version that has the
replacement. Debian ships older versions (30.1 in trixie, 28.2 in bookworm), so guard whatever
needs a newer Emacs than a host has.

Start with the dead configuration, then the completion packages. File names are relative to
`dot/emacs.d`.

### Dead configuration

- [ ] Remove `company-elisp` from `init.el`: Company no longer ships that library.
- [ ] Remove `C-c j b` and `C-c j W` from `keys.el`: `ace-jump-buffer` and `ace-window` are not
  installed.
- [ ] Remove `deft`: its directory, `~/Projects/notes`, does not exist on the Mac.
- [ ] Delete the unused packages `format-all` (with `inheritenv` and `language-id`),
  `xterm-color`, `catppuccin-theme`, `spinner`, `s`, `f`, `ht` and `lv`.
- [ ] Delete the `markdown-mode` package where Emacs has `markdown-ts-mode` (31).

Do not run `M-x package-autoremove` as things stand: it would also remove `snazzy-theme` and
`base16-theme`, as `package-selected-packages` does not list the theme.

### Replacements

- [ ] `smex`, `ido-completing-read+`, `ido-at-point` and `flx-ido`: use `fido-vertical-mode` (28),
  which matches in the `flex` style, and `M-S-x` for the commands of the major mode. Lost: the
  ranking of commands by use.
- [ ] `rg` and `wgrep`: use `project-find-regexp` (`C-x p g`) with `xref-search-program` set to
  `ripgrep` (28), and `e` to edit the results (31). Lost: the menus of `rg`.
- [ ] `elisp-slime-nav`: use Xref (`M-.`) and `describe-symbol` (`C-h o`), and remove it from
  `hooks/emacs-lisp-mode-hook.el` too. Lost: little.
- [ ] `diminish`: use `mode-line-collapse-minor-modes` (31) and drop the `:diminish` keywords.
  Lost: custom short names, such as `ped`.
- [ ] `xclip`: use the OSC 52 terminal clipboard of Emacs. Nothing is lost, as `xclip-mode` is
  never enabled. Check copying in WezTerm; `xterm-extra-capabilities` may need `setSelection`.
- [ ] `yaml-mode`: use `yaml-ts-mode` (29). Lost: smarter indentation.
- [ ] `dockerfile-mode`: use `dockerfile-ts-mode` (29), adding its grammar to
  `sg:treesit-builtin-grammars`. Lost: the commands that build images.
- [ ] `company`: use `global-completion-preview-mode` (30), and update the TypeScript and
  JavaScript hooks, which refer to Company. Lost: the popup menu.
- [ ] `auto-package-update`: run `M-x package-upgrade-all` (29). Lost: the schedule.
- [ ] `undo-tree`: use `undo-redo` (28). Lost: the tree view, and history kept across sessions.

### Already built in

- [ ] Drop `:ensure t` from `editorconfig` (30), once no host runs an older Emacs.
- [ ] Drop the installation of `use-package` (29), under the same condition.

### Keep

No built-in feature compares with `magit`, `paredit`, `auctex`, `slime`, `fish-mode`,
`hcl-mode`, `expand-region`, `ace-jump-mode`, `golden-ratio` or `password-store`. Keep
`snazzy-theme` too, unless a built-in theme will do.
