;; -*- lexical-binding: t -*-

;; Tree-sitter grammar management.
;;
;; Grammars are compiled from source, so installing them is done once by the
;; provisioning (see `sg:treesit-install-missing-grammars'), not at startup.
;;
;; Emacs gained tree-sitter in version 29.  Before that, this library loads and does nothing.

(require 'treesit nil t)

(defconst sg:treesit-language-sources
  (append
   '((bash   "https://github.com/tree-sitter/tree-sitter-bash" "v0.23.3")
     (go     "https://github.com/tree-sitter/tree-sitter-go" "v0.23.4")
     (gomod  "https://github.com/camdencheek/tree-sitter-go-mod" "v1.1.0"))
   ;; Before Emacs 31, the built-in modes do not tell which revisions they need.
   (unless (boundp 'treesit-enabled-modes)
     (let ((typescript "https://github.com/tree-sitter/tree-sitter-typescript"))
       `((css        "https://github.com/tree-sitter/tree-sitter-css" "v0.23.2")
         (html       "https://github.com/tree-sitter/tree-sitter-html" "v0.23.2")
         (javascript "https://github.com/tree-sitter/tree-sitter-javascript" "v0.23.1")
         (jsdoc      "https://github.com/tree-sitter/tree-sitter-jsdoc" "v0.23.2")
         (json       "https://github.com/tree-sitter/tree-sitter-json" "v0.24.8")
         (tsx        ,typescript "v0.23.2" "tsx/src")
         (typescript ,typescript "v0.23.2" "typescript/src")))))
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
    (css-mode css)
    (html-ts-mode html)
    (mhtml-ts-mode html css javascript jsdoc)
    (js javascript jsdoc)
    (json-ts-mode json)
    (typescript-ts-mode typescript tsx)
    (dockerfile-ts-mode dockerfile))
  "Grammars to install at the revision pinned by the built-in library using them.
Each element has the form (LIBRARY LANGUAGE...).  Libraries that this Emacs lacks
are skipped.  They pin revisions as of Emacs 31.")

(defun sg:treesit-wanted-languages ()
  "Return the languages whose grammars should be installed."
  (let ((languages (mapcar #'car sg:treesit-language-sources)))
    (when (boundp 'treesit-enabled-modes)
      (pcase-dolist (`(,library . ,grammars) sg:treesit-builtin-grammars)
        ;; Loading a library adds its revisions to `treesit-language-source-alist'.
        (when (require library nil t)
          (dolist (language grammars)
            (when (assq language treesit-language-source-alist)
              (setq languages (append languages (list language))))))))
    (delete-dups languages)))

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
