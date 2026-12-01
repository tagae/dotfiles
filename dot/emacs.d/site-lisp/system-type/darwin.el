;; -*- lexical-binding: t -*-

(setq trash-directory "~/.Trash/emacs")

(if (executable-find "gls") ; GNU ls, from `coreutils'
    (setq insert-directory-program "gls")
  ;; Darwin's `ls` does not support `--dired` option.
  (setq dired-use-ls-dired nil))

; Go away, ugly (and ubiquitous) .DS_Store files.
(add-to-list 'ido-ignore-files "\\.DS_Store")
