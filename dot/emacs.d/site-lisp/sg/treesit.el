;; -*- lexical-binding: t -*-

;; Tree-sitter grammar management.
;;
;; Grammars are compiled from source, so installing them is done once by the
;; provisioning (see `sg:treesit-install-missing-grammars'), not at startup.
;;
;; Emacs gained tree-sitter in version 29.  Before that, this library loads and does nothing.

(require 'treesit nil t)

(defconst sg:treesit-language-sources
  '((bash   "https://github.com/tree-sitter/tree-sitter-bash" "v0.23.3")
    (go     "https://github.com/tree-sitter/tree-sitter-go" "v0.23.4")
    (gomod  "https://github.com/camdencheek/tree-sitter-go-mod" "v1.1.0"))
  "Grammars to install, in the format of `treesit-language-source-alist'.
Revisions are pinned because newer grammars are built against a tree-sitter
ABI that the tree-sitter library shipped with Emacs may not support.")

;; Keep the sources that already loaded modes have registered.
(when (featurep 'treesit)
  (dolist (source sg:treesit-language-sources)
    (setf (alist-get (car source) treesit-language-source-alist) (cdr source))))

(defconst sg:treesit-builtin-grammars
  '((markdown-ts-mode markdown markdown-inline)
    (yaml-ts-mode yaml)
    (toml-ts-mode toml)
    (html-ts-mode html)
    (typescript-ts-mode typescript)
    (dockerfile-ts-mode dockerfile))
  "Grammars to install at the revision pinned by the built-in mode using them.
Each element has the form (MODE LANGUAGE...).  Modes that this Emacs lacks are
skipped.")

(defun sg:treesit-wanted-languages ()
  "Return the languages whose grammars should be installed."
  (let ((languages (mapcar #'car sg:treesit-language-sources)))
    (pcase-dolist (`(,mode . ,grammars) sg:treesit-builtin-grammars)
      ;; Loading a mode adds its revisions to `treesit-language-source-alist'.
      (when (require mode nil t)
        (dolist (language grammars)
          (when (assq language treesit-language-source-alist)
            (setq languages (append languages (list language)))))))
    languages))

(defun sg:treesit-install-missing-grammars ()
  "Install the grammars of `sg:treesit-wanted-languages' that are missing.
Print the installed languages, if any."
  (when (featurep 'treesit)
    (let (installed)
      (dolist (language (sg:treesit-wanted-languages))
        (unless (treesit-language-available-p language)
          (treesit-install-language-grammar language)
          (push language installed)))
      (when installed
        (princ (format "installed: %s\n" (nreverse installed)))))))

(provide 'sg/treesit)
