;; -*- lexical-binding: t -*-

;; Give back `M-?' to Xref (`xref-find-references') and `M-s' to the search commands (`M-s o' and
;; the like). Splice with `M-s s' instead of `M-s'.
(define-key paredit-mode-map (kbd "M-?") nil)
(define-key paredit-mode-map (kbd "M-s") nil)
(define-key paredit-mode-map (kbd "M-s s") 'paredit-splice-sexp)
