;; -*- lexical-binding: t -*-

;; Generic config for programming language text.

;; Spell check my comments pleaze.
(flyspell-prog-mode)

;; Follow tail of *compilation* buffer.
(setq compilation-scroll-output t
      compilation-auto-jump-to-first-error t)

;; --- Key bindings

(global-set-key (kbd "M-RET") 'indent-new-comment-line)

(local-set-key (kbd "M-C") 'compile)
