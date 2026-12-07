;; -*- lexical-binding: t -*-

;; Open each file of `spec/emacs/fixtures' and report the errors and warnings that it raises, as
;; well as an unexpected major mode.  Emacs only shows most errors as messages (`File mode
;; specification error'), so they would go unnoticed otherwise.  `spec/emacs.sh' loads this file
;; before the configuration, so that it reports the problems of loading it too, and then calls
;; `spec:open-fixtures'.

(defvar spec:fixtures-dir
  (expand-file-name "fixtures/" (file-name-directory load-file-name)))

(defvar spec:problems nil
  "Problems found while opening the current file, most recent first.")

(defun spec:problem-message-p (text)
  (string-match-p "error\\|warning\\|failed\\|not found" text))

(advice-add 'message :before
            (lambda (format-string &rest args)
              (when format-string
                (let ((text (apply #'format-message format-string args)))
                  (when (spec:problem-message-p text)
                    (push text spec:problems))))))

(advice-add 'display-warning :before
            (lambda (type message &optional level &rest _)
              (when (memq (or level :warning) '(:warning :error :emergency))
                (push (format "(%s) %s" type message) spec:problems))))

(defun spec:expected-mode (name)
  "Return the major mode in which the fixture NAME should open, or nil if none is listed."
  ;; As in the configuration, which relies on tree-sitter more as of Emacs 31.
  (let ((emacs-31 (boundp 'treesit-enabled-modes)))
    (alist-get
     name
     `(("COMMIT_EDITMSG" . text-mode)
       ("Dockerfile" . ,(if emacs-31 'dockerfile-ts-mode 'dockerfile-mode))
       ("Sample.java" . java-mode)
       ("go.mod" . go-mod-ts-mode)
       ("sample.css" . css-ts-mode)
       ("sample.el" . emacs-lisp-mode)
       ("sample.fish" . fish-mode)
       ("sample.go" . go-ts-mode)
       ("sample.hcl" . hcl-mode)
       ("sample.hs" . fundamental-mode) ; no support for Haskell
       ("sample.html" . ,(if emacs-31 'mhtml-ts-mode 'mhtml-mode))
       ("sample.js" . js-ts-mode)
       ("sample.json" . json-ts-mode)
       ("sample.jsx" . js-ts-mode)
       ("sample.md" . ,(if (locate-library "markdown-ts-mode") 'markdown-ts-mode 'markdown-mode))
       ("sample.mjs" . js-ts-mode)
       ("sample.org" . org-mode)
       ("sample.scss" . scss-mode)
       ("sample.sh" . ,(if emacs-31 'bash-ts-mode 'sh-mode))
       ("sample.tcl" . tcl-mode)
       ("sample.tex" . LaTeX-mode)
       ("sample.ts" . typescript-ts-mode)
       ("sample.tsx" . tsx-ts-mode)
       ("sample.txt" . text-mode)
       ("sample.xml" . nxml-mode)
       ("sample.yaml" . ,(if emacs-31 'yaml-ts-mode 'yaml-mode))
       ("tsconfig.json" . json-ts-mode))
     nil nil #'equal)))

(defun spec:report (name mode)
  "Print the outcome for NAME, a file name, in MODE, and count a failure if need be."
  (princ (format "%s %-16s %s\n" (if spec:problems "[Fail]" "[Pass]") name mode))
  (dolist (problem (reverse spec:problems))
    (princ (format "       %s\n" (replace-regexp-in-string "\n" " " problem)))))

(defun spec:open-fixtures ()
  "Open each fixture, report the outcome, and exit with a status that tells whether all passed."
  (let ((failures 0))
    ;; What the configuration raised while loading.
    (when spec:problems
      (setq failures 1)
      (spec:report "init.el" "loading"))
    (dolist (file (sort (directory-files spec:fixtures-dir t "\\`[^.]") #'string<))
      (setq spec:problems nil)
      (condition-case err
          (with-current-buffer (find-file-noselect file)
            ;; Mode hooks may start servers and timers; give them a chance to complain.
            (accept-process-output nil 0.2)
            (let ((expected (spec:expected-mode (file-name-nondirectory file))))
              (unless (eq major-mode expected)
                (push (format "expected mode: %s" expected) spec:problems)))
            (spec:report (file-name-nondirectory file) major-mode)
            ;; Some modes, such as that of commit messages, ask not to be killed.
            (let ((kill-buffer-query-functions nil))
              (set-buffer-modified-p nil)
              (kill-buffer)))
        (error (push (error-message-string err) spec:problems)
               (spec:report (file-name-nondirectory file) "could not open")))
      (when spec:problems
        (setq failures (1+ failures))))
    (princ (format "\n%d failed\n" failures))
    (kill-emacs (if (zerop failures) 0 1))))
