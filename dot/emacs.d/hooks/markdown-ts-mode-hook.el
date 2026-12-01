;; -*- lexical-binding: t -*-

;; Markdown-specific configuration.
;; Inherits from text-mode-hook.

(require 'sg/markdown)

(sg:markdown-setext-headings)

;; Spell check prose only.
(setq-local flyspell-generic-check-word-predicate #'sg:markdown-prose-p)

;; Keep trailing spaces: two of them make a hard line break.
(setq-local whitespace-action nil)

;; Wrap long lines on screen, indenting wrapped list items.
(visual-line-mode 1)
(visual-wrap-prefix-mode 1)

;; Lint, format, complete and follow links through Eglot (rumdl).
(when (executable-find "rumdl")
  (eglot-ensure))
