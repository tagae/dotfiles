;; -*- lexical-binding: t -*-

(outline-minor-mode 1)
(visual-line-mode 1)
(flyspell-mode 1)

;; For case-sensitive file systems, all AUCTeX-specific code could go in
;; TeX-mode-hook.el instead of here.
(when (load "auctex" 'noerror 'nomessage)

  (setq TeX-parse-self t
        TeX-save-query nil) ; autosave before compiling

  (add-to-list 'TeX-command-list
               '("Make" "make %s.pdf" TeX-run-command t t
                 :help "Run make") t)

  ;; === PDF-TeX Sync support

  (require 'server) ; no autoloads provided
  (unless (server-running-p)
    (server-start))

  (setq TeX-source-correlate-method 'synctex
        TeX-source-correlate-start-server nil)

  (TeX-source-correlate-mode 1)

  ;; View PDFs in Skim, which `~/.settle' installs, and follow the source in it.
  (when (eq system-type 'darwin)
    (add-to-list 'TeX-view-program-list
                 '("Skim"
                   "/Applications/Skim.app/Contents/SharedSupport/displayline %n %o %b"))
    (add-to-list 'TeX-view-program-selection '(output-pdf "Skim")))

  ;; === end of PDF-TeX Sync support

  (turn-on-reftex))
