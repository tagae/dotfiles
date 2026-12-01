TODO
====

Work through the sections in order, one item at a time. `~/.settle` provisions the hosts, so
changes to what they get installed, or to their settings, belong there.

File names are relative to `dot/emacs.d`, unless they start with `dot/` or `.github/`, or with
`bin/` or `roles/`, which are in `~/.settle`.

The Emacs findings were checked against Emacs 31.1. A number in brackets is the first Emacs
version that has the feature. Debian ships older versions (30.1 in trixie, 28.2 in bookworm), so
guard whatever needs a newer Emacs than a host has.

Emacs runs only in terminals: in Terminal.app on the Mac, possibly inside tmux, and on Linux over
SSH or a serial console. A key binding is of use only if these can send it.

Close security gaps
-------------------

- [x] Remove `export PATH="node_modules/.bin:$PATH"` from `dot/sh.d/interactive.sh`: commands
  are then searched under the current directory first, so in Zsh or Bash, a
  `node_modules/.bin/git` in a cloned repository runs in place of Git. Confirmed in Zsh.
- [x] Remove the AWS block from the same file: it exports the keys of `~/.aws/credentials` to
  every process started from the shell, including sandboxed ones that may not read that file.
- [ ] Remove the key files in `dot/ssh` that are no longer used, starting with
  `yubikey-5-nfc-no-touch`: the ones without `.pub` are private key stubs tracked in Git, and
  only `yubikey-5c-nano` is referred to. As history keeps them, also withdraw their public keys
  wherever those are authorised.
- [ ] Add `~/.config/fish/secrets.fish` and `~/.gitconfig.d/secrets` to `sandbox_deny_read` in
  `roles/sandbox/defaults/main.yaml`: they are meant for secrets, and agents may read them. This
  Mac has neither, and variables that `secrets.fish` exports would still reach agents.

Fix Emacs bugs
--------------

- [x] First, add a CI test that loads the configuration in batch Emacs and opens a file of each
  type, so that the following items can be checked. Errors in mode hooks only show as messages
  (`File mode specification error`), so fail on those too.
- [x] Load `sg/treesit` in `init.el` only where Emacs has tree-sitter (29): on 28.2 (bookworm),
  `init.el` would stop there, and the grammar task of `~/.settle` would fail. Not tried on 28.2.
- [x] Save cursor positions again: `(setq-default save-place t)` in `init.el` no longer turns the
  feature on. Set `save-place-file`, then call `(save-place-mode 1)`, and drop
  `(require 'saveplace)`.
- [x] Delete `hooks/java-mode-hook.el`: `smartparens` is not installed, so opening a Java file
  signals an error.
- [x] Remove the `M-t` bindings from `keys.el`: `M-t p` calls `transpose-params`, which does not
  exist. The others repeat `M-t` (words), `C-x C-t` (lines) and `C-M-t` (sexps).
- [x] Move `org-startup-indented` from `hooks/org-mode-hook.el` to `init.el`: the hook sets it too
  late for the first Org buffer.
- [x] Load `git-commit` at startup, and check what that costs: until Magit is loaded, `git commit`
  opens the message in `fundamental-mode`.
- [x] Edit `.ts` files in `typescript-ts-mode` (29) rather than `fundamental-mode`: add it to
  `treesit-enabled-modes` (31), and its grammar to `sg:treesit-builtin-grammars`, from which
  `~/.settle` installs it.
- [x] Use `setq-local` in `hooks/sh-base-mode-hook.el`, or delete the ebuild settings if no host
  needs them: with `setq-default`, one ebuild changes the indentation of every buffer.
- [x] Move backups and auto-save files from `emacs-tmp-dir` to the `state` directory, as the system
  cleans up temporary files.
- [x] Correct `README.md`: the constant is `emacs-state-dir`, not `package-state-dir`.

Provision hosts through `~/.settle`
-----------------------------------

- [x] Install Skim on the Mac, with the `skim` cask in `roles/emacs/tasks/MacOSX.yaml`:
  `hooks/TeX-mode-hook.el` selects it to view PDFs, and it is missing. Then drop the Preview
  settings there, which Skim overrides, and the `kpdf` one.
- [x] Install the `texlive` formula in the same file: it is on this Mac, but a new one would get
  AUCTeX without TeX.
- [x] Install `aspell` and `aspell-en` in `roles/emacs/tasks/Debian.yaml`: `~/.settle` installs
  Aspell on macOS only, and without it Flyspell fails in text and code files.
- [x] Always install `emacs-nox` in that file, and drop `is_headless`: only `bin/settle` sets it,
  so `pi4` and `pi5` get graphical Emacs.
- [x] Install `bash-language-server` on Debian and `gopls` on `pi4`, or call `eglot-ensure` only
  where `executable-find` finds the server, in `hooks/sh-base-mode-hook.el` and the Go hooks.
  `~/.settle` installs neither there, and without them these files open with a warning.
- [x] Turn off the Mission Control shortcuts on `Ctrl`+arrows in `roles/macos/tasks/keyboard.yaml`:
  they are off on this Mac, but on a new one they would take Paredit's slurp and barf keys.
- [x] Link `dot/config/rumdl/rumdl.toml` into `~/.config/rumdl` in
  `roles/emacs/tasks/main.yaml`: nothing links it, so rumdl, which also formats Markdown in
  Emacs, uses its default style.
- [x] Link what is only linked by hand on this Mac: the Fish functions `pi4`, `pi5` and `unesc`,
  and `dot/ssh/config.d/pi4` and `pi5`. The `unesc` link is broken, as it points to the old
  `share` directory.

Resolve Emacs shortcut conflicts
--------------------------------

- [x] Remove `shift-left`, `shift-right` and `shift-region` from `hooks/text-mode-hook.el`: they
  take `M-.` and `M-,` (Xref) in text, Org, YAML, XML, LaTeX and Markdown buffers. `C-x TAB`, then
  the arrows, shifts a region. Remove the `keymap-local-unset` lines of
  `hooks/markdown-ts-mode-hook.el` too, which stop working once a plain text buffer has been
  opened.
- [x] Set `flyspell-use-meta-tab` to nil before Flyspell loads: Flyspell takes `C-M-i`
  (completion) in code and prose. Its `C-;`, `C-,` and `C-.` cannot be typed in a terminal, so
  correct words with `M-$`.
- [ ] In `hooks/paredit-mode-hook.el`, unbind `M-?` and `M-s`, and bind `paredit-splice-sexp` to
  `M-s s`: Paredit takes `xref-find-references` and the search keys, such as `M-s o`.
- [ ] In the same file, drop the `C-M-<arrow>` and `C-S-<arrow>` bindings: Terminal.app does not
  send the latter. By default, backward slurp and barf are on `C-M-<left>` and `C-M-<right>`
  (typed as `ESC`, then `C-<left>` or `C-<right>`), and `C-M-f` and `C-M-b` move by sexp anyway.
- [ ] Move `windmove` off `M-<arrows>`, for example to `M-o` for `other-window`, which is unbound.
  Terminal.app sends `M-b` and `M-f` for Option with Left and Right, so these move by word, and
  changing windows takes `ESC`, then an arrow. (Option with Up and Down is unchecked: try `C-h k`.)
  Org then gets back its `M-<arrow>` commands, and the workarounds for `windmove` can go from the
  Markdown setup in `init.el` and from `hooks/paredit-mode-hook.el`. The alternative is to change
  the key mappings of the Terminal profile, in `roles/macos/files/Snazzy.terminal`.
- [ ] Remove `C-<f10>` from `keys.el`: Terminal.app does not send it. `M-x menu-bar-mode` remains.
- [ ] Try the bindings over a serial console (untested): `TERM` decides which arrow and function
  keys Emacs decodes, flow control may take `C-s` and `C-q`, and the serial client may take a key
  (`screen` takes `C-a`).

Remove dead Emacs configuration
-------------------------------

- [ ] Delete `company` and `company-elisp` from `init.el`: with `:defer t`, nothing loads Company,
  so it is never enabled. It no longer ships `company-elisp` either. For suggestions as you type,
  there is `global-completion-preview-mode` (30).
- [ ] Delete `ido-completing-read+`, `ido-at-point` and `flx-ido`, which never load for the same
  reason.
- [ ] Delete `xclip`: `xclip-mode` is never enabled. To copy to the Mac clipboard, if wanted, have
  `interprogram-cut-function` call `pbcopy`. Terminal.app reportedly ignores OSC 52, so the
  terminal clipboard support of Emacs does not help.
- [ ] Remove `C-c j b` and `C-c j W` from `keys.el`: `ace-jump-buffer` and `ace-window` are not
  installed.
- [ ] Remove `deft`: its directory, `~/Projects/notes`, does not exist on the Mac.
- [ ] Remove the Clojure block, `slime` and `password-store` from `init.el`, or install their
  tools through `~/.settle`: they need `clojure`, `sbcl` and `pass`, which the Mac lacks and
  `~/.settle` does not install.
- [ ] Delete `hooks/after-init-hook.el`, which is empty, and the hooks of modes that are not
  installed: `haskell-mode-hook.el`, `js2-mode-hook.el` and `typescript-mode-hook.el`.
- [ ] Remove the uses of other packages that are not installed: `smartparens`
  (`hooks/TeX-mode-hook.el`), `move-text` (`hooks/text-mode-hook.el`), `idle-highlight-mode`
  (`hooks/prog-mode-hook.el`) and `exec-path-from-shell` (`site-lisp/system-type/darwin.el`).
- [ ] Remove the MacPorts load paths from `darwin.el`: `/opt/local/share/emacs/site-lisp` does not
  exist.
- [ ] Delete `site-lisp/window-system`, the code in `init.el` that loads it, and
  `site-lisp/system-type/cygwin.el`.
- [ ] Remove `blink-cursor-mode`, `tool-bar-mode`, `scroll-bar-mode` and `indicate-empty-lines`
  from `init.el`: they only affect graphical frames.
- [ ] Delete the unused packages `format-all` (with `inheritenv` and `language-id`),
  `xterm-color`, `catppuccin-theme`, `spinner`, `s`, `f`, `ht` and `lv`.
- [ ] Delete the `markdown-mode` package where Emacs has `markdown-ts-mode` (31).

Do not run `M-x package-autoremove` as things stand: it would also remove `snazzy-theme` and
`base16-theme`, as `package-selected-packages` does not list the theme.

Drop Emacs settings that repeat built-ins
-----------------------------------------

- [ ] Delete `hooks/before-save-hook.el`: the `auto-cleanup` action of Whitespace mode already
  removes trailing blanks on save.
- [ ] Remove `C-c j d`, `C-c j 4 d` and their autoloads from `keys.el`: use `C-x C-j` and
  `C-x 4 C-j` (28).
- [ ] Remove the `zap-up-to-char` autoload from `keys.el`: Emacs provides it.
- [ ] Remove the `F6` bindings from `keys.el`: `M-$` checks a word or the region, and
  `M-x ispell-buffer` the buffer. Terminal.app sends `M-<f6>` as `<f11>`, and does not send
  `C-<f6>`.
- [ ] Remove the `C-x g` binding from `init.el`: Magit binds it by default. Keep `C-x G`.
- [ ] Remove `show-paren-mode` and `line-number-mode` from `init.el`, and `eldoc-mode` from
  `hooks/emacs-lisp-mode-hook.el`: they are on by default.
- [ ] Replace the `yes-or-no-p` alias with `use-short-answers` (28).
- [ ] Remove the global `M-RET` binding from `hooks/prog-mode-hook.el`: `M-j` does the same.
- [ ] Leave to AUCTeX what it does by itself, in `hooks/TeX-mode-hook.el`: `TeX-PDF-mode` is on
  by default, and the added `TeX` command is never used, as the stock one comes first and already
  passes `--synctex`. In place of the `XeLaTeX` command of `hooks/LaTeX-mode-hook.el`, there is
  `TeX-engine`.
- [ ] Replace the seven `(put ... 'disabled nil)` forms of `init.el` with
  `(setq disabled-command-function nil)`, which enables every disabled command.

Replace external Emacs packages with built-in features
------------------------------------------------------

### Replacements

- [ ] `smex` and Ido: use `fido-vertical-mode` (28), which matches in the `flex` style, and
  `M-S-x` for the commands of the major mode. Remove the Ido settings from `init.el` and
  `darwin.el`. Lost: the ranking of commands by use.
- [ ] `rg` and `wgrep`: use `project-find-regexp` (`C-x p g`) with `xref-search-program` set to
  `ripgrep` (28), and `e` to edit the results (31). Lost: the menus of `rg`.
- [ ] `elisp-slime-nav`, which takes `M-.` and `M-,` from Xref: use Xref and `describe-symbol`
  (`C-h o`), and remove it from `hooks/emacs-lisp-mode-hook.el` too. Lost: little.
- [ ] `diminish`: use `mode-line-collapse-minor-modes` (31) and drop the `:diminish` keywords.
  Lost: custom short names, such as `ped`.
- [ ] `yaml-mode`: use `yaml-ts-mode` (29). Lost: smarter indentation.
- [ ] `dockerfile-mode`: use `dockerfile-ts-mode` (29), adding its grammar to
  `sg:treesit-builtin-grammars`. Lost: the commands that build images.
- [ ] `auto-package-update`: run `M-x package-upgrade-all` (29). Lost: the schedule.
- [ ] `undo-tree`: use `undo-redo` (28), on `C-M-_`. Lost: the tree view, and history kept across
  sessions.
- [ ] Once the package items are done, uninstall the leftovers on each host: make
  `package-selected-packages` in `custom.el` list what `init.el` installs (it lacks
  `snazzy-theme`, and has `docker-compose-mode`, which is not installed), then run
  `M-x package-autoremove`.

### Already built in

- [ ] Drop `:ensure t` from `editorconfig` (30), once no host runs an older Emacs.
- [ ] Drop the installation of `use-package` (29), under the same condition.

### Keep

No built-in feature compares with `magit`, `paredit`, `auctex`, `slime`, `fish-mode`,
`hcl-mode`, `expand-region`, `ace-jump-mode`, `golden-ratio` or `password-store`. Keep
`snazzy-theme` too, unless a built-in theme will do.

Restructure the Emacs hooks
---------------------------

- [ ] Replace the `hooks` directory and `site-lisp/sg/elisp-files.el` with `use-package` `:hook`
  and `with-eval-after-load` forms: the loader in `init.el` reads a file anew each time its hook
  runs.
- [ ] In the process, set global variables outside hooks (such as `js-indent-level` and
  `nxml-child-indent`), and drop the obsolete `recentf-load-hook`.
- [ ] If `hooks` or `keys.el` go away, update the links that `roles/emacs/tasks/main.yaml` makes
  in `~/.emacs.d`, and have it remove the stale ones.

Improve the tmux setup
----------------------

Checked against the manual and changelog of tmux 3.8, as on the Mac, but not tried in a running
server. Changes go in `dot/tmux.conf`, unless another file is named.

- [ ] Move the prefix from `C-b`, which is `backward-char` in Emacs and fish: from a local tmux,
  it takes four presses to reach Emacs in the tmux of a Pi. `C-^` is unbound in Emacs and fish.
  Check that Terminal.app sends it for `Ctrl-6`, then `set -g prefix C-^`, `unbind C-b` and
  `bind C-^ send-prefix`.
- [ ] Copy from copy mode to the Mac clipboard: tmux relies on OSC 52, which Terminal.app
  reportedly ignores. With `if-shell 'command -v pbcopy' 'set -s copy-command pbcopy'`, `M-w` and
  `C-w` use `pbcopy`.
- [ ] Set `escape-time` to 10 ms (`set -s escape-time 10`): before tmux 3.5, as in Debian
  bookworm, it is 500 ms, which delays `Esc` in Emacs.
- [ ] Keep the forwarded SSH agent usable after reattaching on `pi4` and `pi5` (untested): shells
  in tmux keep the socket of the connection they started under, so signing and pushing may fail.
  Point `SSH_AUTH_SOCK` at a stable symlink that each login refreshes, in
  `dot/config/fish/conf.d/40-ssh.fish`.
- [ ] Show the host name in the status bar over SSH: `pi4` and `pi5` start a tmux inside the local
  one, and both bars look alike. For example,
  `if-shell '[ -n "$SSH_CONNECTION" ]' 'set -g status-left " #h "'`.
- [ ] Reload the configuration with `R`, which is free, instead of `r`, which redraws the screen
  by default. Redrawing helps when a serial console garbles it.
- [ ] Open new windows and panes in the current directory, if wanted: bind `c`, `"` and `%` with
  `-c "#{pane_current_path}"`.
- [ ] Set `xterm-set-window-title` to t in `dot/emacs.d/init.el`, so that the tmux tab follows the
  Emacs buffer: Emacs sets no title by default.
- [ ] Remove `allow-rename off` and `automatic-rename on`, which are defaults, and
  `window-status-activity-style`, which has no effect while `monitor-activity` is off. Reword the
  comment on titles: the tabs show them through `window-status-format`. Keep `mouse off`, as
  tmux 3.8 turns the mouse on by default.
- [ ] Replace the `if-shell` that loads the local configuration with
  `source-file -q ~/.tmux-local.conf`.

Improve the Fish setup
----------------------

File names in this section are relative to `dot/config/fish`, unless they start with `roles/`.

- [ ] Speed up startup in `conf.d/python.fish`: `pyenv init` takes about 0.3 s of 0.4 s, in
  scripts too (measured in a scratch home). With `pyenv init - --no-rehash fish`, startup takes
  0.2 s, but no longer rebuilds the pyenv shims.
- [ ] Pass `--path` to `fish_add_path` in `config.fish` and in the `kubernetes`, `macports` and
  `python` snippets: without it, entries are saved in `fish_user_paths` and outlive the
  configuration, as `~/.dotfiles/bin` has here. Then remove the stale entries.
- [ ] Delete `functions/fish_prompt.fish`: nothing links it, and Starship draws the prompt.
- [ ] Delete `conf.d/rancher.fish`, and the task of `roles/docker/tasks/MacOSX.yaml` that links
  it, unless a host runs Rancher Desktop. This Mac has no `~/.rd`.
- [ ] Delete `conf.d/macports.fish`, and its link in `roles/macos/tasks/tools.yaml`, if MacPorts
  is no longer needed: its `clear`, `tput`, `tic` and `infocmp` take precedence over those of
  macOS.
- [ ] Remove the `libiconv` and `bison` lines of `conf.d/20-homebrew.fish`: neither is installed,
  and `~/.settle` installs neither.
- [ ] Drop `GOROOT` from `conf.d/go.fish`: Go finds it by itself, and a fixed value is wrong for
  any other Go installation.
- [ ] In `conf.d/git.fish`, have `git rg` find the remote and its default branch as `git hm` does,
  instead of naming `github/main`. In the comment, the stem of `reset` is `rt`, not `rese`.

Retire the old Bash and Zsh setup
---------------------------------

- [ ] Replace `dot/sh.d`, `dot/bash.d`, `dot/zsh.d` and the startup files that load them with a
  minimal `dot/zshrc`, or none, and update the links in `roles/shell/tasks/main.yaml`. Fish is
  the login shell, yet an interactive Zsh reads this setup, which sets `LC_ALL`, `umask 077` and
  `EDITOR='emacsclient -c'`, puts MacPorts and `/usr/sbin` ahead of Homebrew, and still
  configures tools such as Fink, Heroku and the EC2 tools.

Tidy up Git, SSH and GnuPG
--------------------------

- [ ] Rewrite or remove `dot/gitconfig.d/commit-template`: it asks for a capitalised subject,
  while the commits follow Conventional Commits.
- [ ] Settle on one way to pull: `dot/gitconfig` rebases, while the `git pl` abbreviation of Fish
  passes `--ff-only`.
- [ ] Add `.DS_Store` to `dot/gitconfig.d/ignore`.
- [ ] Optionally, replace `dot/local/bin/git-repo-config` with `includeIf` sections in
  `dot/gitconfig`, which set the identity and signing by directory.
- [ ] Share the settings that `dot/ssh/config.d/pi4` and `pi5` repeat in one `Host` block, and set
  `ServerAliveInterval` there, so that SSH notices a dead connection.
- [ ] Delete `dot/ssh/config.d/private-ip`, which neither this Mac nor `~/.settle` links: it turns
  off host key checking for private addresses.
- [ ] In `dot/gnupg/gpg.conf`, remove `charset iso-8859-1` (by the manual, user IDs then get
  converted wrongly for a UTF-8 terminal) and `auto-key-retrieve` (it contacts key servers when
  verifying signatures). `use-agent`, `require-cross-certification` and `no-emit-version` change
  nothing.
- [ ] Remove `enable-ssh-support` and the `-ssh` lifetimes from `dot/gnupg/gpg-agent-macos.conf`,
  after checking that nothing uses the SSH socket of GnuPG: `SSH_AUTH_SOCK` points to the OpenSSH
  agent.

Apply or drop unused configuration
----------------------------------

- [ ] Link `dot/config/k9s/config.yaml` and `plugins.yaml` in
  `roles/kubernetes/tasks/MacOSX.yaml`, or delete them: only the skin is linked, and the Mac has
  a `config.yaml` of its own.
- [ ] Delete `dot/ansible`, if `~/.settle` has replaced it. It also holds a tracked `.DS_Store`
  and `.idea` files.
- [ ] Update `actions/checkout` from `v1` in `.github/workflows/test.yaml`.
