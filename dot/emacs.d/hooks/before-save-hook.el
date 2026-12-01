;; -*- lexical-binding: t -*-

;; Markdown is exempt: two trailing spaces make a hard line break.
(unless (derived-mode-p 'markdown-ts-mode)
  (delete-trailing-whitespace))
