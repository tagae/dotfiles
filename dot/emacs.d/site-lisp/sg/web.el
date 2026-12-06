;; -*- lexical-binding: t -*-

;; Support for web projects: TypeScript, JavaScript, React, CSS, HTML and JSON.
;;
;; Each buffer gets the tools that its project declares: language servers (through Eglot, with
;; `rass' running several of them at once) and a formatter on save (through Apheleia).  Tools
;; installed in `node_modules', and tools that run configuration written in JavaScript, are code
;; that comes with the project, so they only run in the projects that `trusted-content' lists.

(require 'project)
(require 'seq)
(require 'subr-x)

(declare-function compile "compile")
(declare-function eglot-code-actions "eglot")
(declare-function eglot-current-server "eglot")
(declare-function eglot-shutdown "eglot")
(declare-function emmet-mode "emmet-mode")
(declare-function sgml-electric-tag-pair-mode "sgml-mode")

(defvar apheleia-formatter)
(defvar apheleia-inhibit)
(defvar compilation-error-regexp-alist)
(defvar compilation-error-regexp-alist-alist)
(defvar corfu-auto)
(defvar eglot-server-programs)
(defvar eglot-workspace-configuration)
(defvar emmet-expand-jsx-className?)
(defvar flyspell-prog-text-faces)
(defvar sg:web-mode)
(defvar trusted-content)

;; --- Projects

(defun sg:web-root ()
  "Return the root directory of the current project, or nil."
  (when-let* ((project (project-current)))
    (expand-file-name (project-root project))))

(defun sg:web-directories ()
  "Return `default-directory' and those above it, up to the project root."
  (let ((root (sg:web-root))
        (dir (file-name-as-directory (expand-file-name default-directory)))
        directories)
    (while dir
      (push dir directories)
      (let ((parent (file-name-directory (directory-file-name dir))))
        (setq dir (and parent
                       (not (equal parent dir))
                       (not (and root (file-equal-p dir root)))
                       parent))))
    (nreverse directories)))

(defun sg:web-locate (names)
  "Return the nearest of the files NAMES in the current project, or nil."
  (seq-some (lambda (dir)
              (seq-some (lambda (name)
                          (let ((file (expand-file-name name dir)))
                            (and (file-exists-p file) file)))
                        names))
            (sg:web-directories)))

(defun sg:web-read-json (file)
  "Return the object in the JSON FILE as a hash table, or nil if it cannot be read."
  (when (and file (file-readable-p file))
    (with-temp-buffer
      (insert-file-contents file)
      (let ((object (ignore-errors (json-parse-buffer))))
        (and (hash-table-p object) object)))))

(defun sg:web-manifests ()
  "Return the contents of the `package.json' files of the current project, nearest first."
  (delq nil (mapcar (lambda (dir)
                      (sg:web-read-json (expand-file-name "package.json" dir)))
                    (sg:web-directories))))

(defun sg:web-depends-p (package)
  "Non-nil if the current project depends on the npm PACKAGE."
  (seq-some (lambda (manifest)
              (seq-some (lambda (key)
                          (let ((dependencies (gethash key manifest)))
                            (and (hash-table-p dependencies)
                                 (gethash package dependencies))))
                        '("dependencies" "devDependencies")))
            (sg:web-manifests)))

;; --- Trust

(defun sg:web-trusted-p ()
  "Non-nil if the code that comes with the project of the current buffer may be run."
  (and (fboundp 'trusted-content-p) (trusted-content-p)))

(defun sg:web-trust-directory ()
  "Return the directory to trust for the current buffer, as `trusted-content' wants it."
  (abbreviate-file-name
   (file-name-as-directory (file-truename (or (sg:web-root) default-directory)))))

(defvar sg:web-untrusted-reported nil
  "Directories already reported as untrusted.")

(defun sg:web-report-untrusted ()
  "Say once per project that its own tools are not run."
  (when (and (fboundp 'trusted-content-p)
             (not (sg:web-trusted-p))
             (sg:web-locate '("package.json")))
    (let ((dir (sg:web-trust-directory)))
      (unless (member dir sg:web-untrusted-reported)
        (push dir sg:web-untrusted-reported)
        (message "%s is untrusted, so its own tools are not run (C-c w t trusts it)" dir)))))

(defun sg:web-restart (dir)
  "Set up anew the web buffers visiting files under DIR."
  (let ((buffers (seq-filter
                  (lambda (buffer)
                    (with-current-buffer buffer
                      (and sg:web-mode
                           buffer-file-truename
                           (string-prefix-p dir (abbreviate-file-name buffer-file-truename)))))
                  (buffer-list))))
    ;; Stop the servers first, as they were chosen when the project was not trusted.
    (dolist (buffer buffers)
      (with-current-buffer buffer
        (when-let* ((server (and (featurep 'eglot) (eglot-current-server))))
          (eglot-shutdown server))))
    (dolist (buffer buffers)
      (with-current-buffer buffer
        (sg:web-setup)
        (sg:web-format-on-save)))))

(defun sg:web-trust-project ()
  "Trust the current project, so that the code that comes with it is run.
The project is added to `trusted-content', which is saved in `custom-file'."
  (interactive)
  (unless (fboundp 'trusted-content-p)
    (user-error "Trusting projects takes Emacs 30"))
  (let ((dir (sg:web-trust-directory)))
    (when (yes-or-no-p (format "Trust %s, and run the code that comes with it? " dir))
      (customize-save-variable 'trusted-content
                               (seq-uniq (cons dir (and (listp trusted-content)
                                                        trusted-content))))
      (sg:web-restart dir))))

;; --- Programs

(defun sg:web-local-program (name)
  "Return the executable NAME that the current project installed, if it may be run."
  (when (sg:web-trusted-p)
    (when-let* ((file (sg:web-locate (list (concat "node_modules/.bin/" name)))))
      (and (file-executable-p file) (file-local-name file)))))

(defun sg:web-program (name)
  "Return the executable NAME, preferring that of the current project, or nil."
  (or (sg:web-local-program name) (executable-find name t)))

;; --- Language servers

(defconst sg:web-biome-configs '("biome.json" "biome.jsonc"))

(defconst sg:web-eslint-configs
  '("eslint.config.js" "eslint.config.mjs" "eslint.config.cjs"
    "eslint.config.ts" "eslint.config.mts" "eslint.config.cts"
    ".eslintrc" ".eslintrc.js" ".eslintrc.cjs" ".eslintrc.json" ".eslintrc.yml"
    ".eslintrc.yaml"))

(defconst sg:web-rass-preset
  (expand-file-name "web-rass.py" (file-name-directory (or load-file-name buffer-file-name)))
  "Preset with which `rass' runs several language servers.")

(defun sg:web-server (name &rest args)
  "Return the command running the program NAME with ARGS, or nil if there is none."
  (when-let* ((program (sg:web-program name)))
    (cons program args)))

(defun sg:web-typescript-server ()
  "Return the command of the language server for TypeScript and JavaScript, or nil.
This is TypeScript 7, which serves LSP itself: that of the project if it is trusted, and
otherwise the global one."
  (sg:web-server "tsc" "--lsp" "--stdio"))

(defun sg:web-eslint-server ()
  "Return the command of the ESLint server, if the current project is checked with ESLint."
  (and (sg:web-trusted-p)
       (sg:web-locate sg:web-eslint-configs)
       (sg:web-server "vscode-eslint-language-server" "--stdio")))

(defun sg:web-biome-server ()
  "Return the command of the Biome server, if the current project is checked with Biome."
  (and (sg:web-locate sg:web-biome-configs)
       (sg:web-server "biome" "lsp-proxy")))

(defun sg:web-tailwind-server ()
  "Return the command of the Tailwind CSS server, if the current project uses Tailwind."
  (and (sg:web-trusted-p)
       (sg:web-depends-p "tailwindcss")
       (sg:web-server "tailwindcss-language-server" "--stdio")))

(defun sg:web-servers (kind)
  "Return the commands of the language servers for a buffer of KIND, the main one first.
KIND is one of `script', `style', `markup' and `json'."
  (delq nil
        (pcase-exhaustive kind
          ('script (list (sg:web-typescript-server)
                         (sg:web-eslint-server)
                         (sg:web-biome-server)
                         (sg:web-tailwind-server)))
          ('style (list (sg:web-server "vscode-css-language-server" "--stdio")
                        (sg:web-biome-server)
                        (sg:web-tailwind-server)))
          ('markup (list (sg:web-server "vscode-html-language-server" "--stdio")
                         (sg:web-tailwind-server)))
          ('json (list (sg:web-server "vscode-json-language-server" "--stdio")
                       (sg:web-biome-server))))))

(defun sg:web-command (kind)
  "Return the command that serves a buffer of KIND over LSP, or nil.
Several servers run behind `rass'.  Without it, only the main one runs."
  (let ((servers (sg:web-servers kind)))
    (if-let* (((cdr servers))
              ((not (file-remote-p default-directory)))
              (rass (executable-find "rass")))
        (append (list rass sg:web-rass-preset)
                (mapcan (lambda (server) (cons "--" (copy-sequence server))) servers))
      (car servers))))

(defun sg:web-contact (kind)
  "Return an Eglot contact function for buffers of KIND."
  (lambda (&rest _)
    (when-let* ((command (sg:web-command kind)))
      (append command
              (when (eq kind 'markup)
                '(:initializationOptions
                  (:embeddedLanguages (:css t :javascript t))))))))

(defun sg:web-workspace-configuration (_server)
  "Return the settings of the web language servers, for the project in `default-directory'."
  (append
   '(:json (:validate (:enable t)
            :schemas [(:fileMatch ["tsconfig*.json" "jsconfig*.json" "*.jsonc"]
                       :schema (:allowComments t :allowTrailingCommas t))]))
   ;; The CSS server does not know the at-rules of Tailwind.
   (when (sg:web-depends-p "tailwindcss")
     '(:css (:lint (:unknownAtRules "ignore"))))))

(defun sg:web-register-servers ()
  "Have Eglot choose the servers of web buffers according to their project."
  ;; Each entry goes before the previous ones.  Markup goes last, to be tried first, as
  ;; `mhtml-ts-mode' counts as a CSS and JavaScript mode too.
  (pcase-dolist (`(,kind . ,modes)
                 '((json json-ts-mode js-json-mode)
                   (script (js-ts-mode :language-id "javascript")
                           (js-mode :language-id "javascript")
                           (tsx-ts-mode :language-id "typescriptreact")
                           (typescript-ts-mode :language-id "typescript"))
                   (style (css-ts-mode :language-id "css")
                          (scss-mode :language-id "scss")
                          (less-css-mode :language-id "less")
                          (css-mode :language-id "css"))
                   (markup (mhtml-ts-mode :language-id "html")
                           (html-mode :language-id "html"))))
    (add-to-list 'eglot-server-programs (cons modes (sg:web-contact kind))))
  (setq-default eglot-workspace-configuration #'sg:web-workspace-configuration)
  (add-hook 'eglot-managed-mode-hook #'sg:web-show-diagnostics-inline))

(defun sg:web-show-diagnostics-inline ()
  "Show the errors of a web buffer next to the lines that have them.
This runs once Flymake is loaded: setting its variables sooner would prevent a newer Flymake
from renaming them."
  (when sg:web-mode
    (setq-local flymake-show-diagnostics-at-end-of-line 'short)))

(defun sg:web-fix-all ()
  "Apply all the automatic fixes that the linters offer for the buffer."
  (interactive)
  (eglot-code-actions (point-min) (point-max) "source.fixAll" t))

;; --- Formatting

(defconst sg:web-prettier-configs
  '(".prettierrc" ".prettierrc.json" ".prettierrc.json5" ".prettierrc.yaml" ".prettierrc.yml"
    ".prettierrc.toml" ".prettierrc.js" ".prettierrc.cjs" ".prettierrc.mjs" ".prettierrc.ts"
    "prettier.config.js" "prettier.config.cjs" "prettier.config.mjs" "prettier.config.ts"))

(defun sg:web-formatter ()
  "Return the formatter that the current project declares: `biome', `prettier' or nil."
  (cond
   ;; Biome formats HTML only experimentally.
   ((and (not (derived-mode-p 'html-mode))
         (sg:web-locate sg:web-biome-configs))
    'biome)
   ((or (sg:web-locate sg:web-prettier-configs)
        (sg:web-depends-p "prettier")
        (seq-some (lambda (manifest) (gethash "prettier" manifest)) (sg:web-manifests)))
    'prettier)))

(defun sg:web-format-on-save ()
  "Format the current buffer on save, if its project declares a formatter and is trusted.
A directory can choose the formatter with `apheleia-formatter', or turn formatting off with
`apheleia-inhibit'."
  (when (and (fboundp 'apheleia-mode)
             (not (bound-and-true-p apheleia-inhibit))
             (sg:web-trusted-p))
    (when-let* ((formatter (or (bound-and-true-p apheleia-formatter) (sg:web-formatter))))
      (setq-local apheleia-formatter formatter)
      (apheleia-mode 1))))

;; --- Scripts

(defconst sg:web-lockfiles
  '(("pnpm-lock.yaml" . "pnpm")
    ("yarn.lock" . "yarn")
    ("bun.lock" . "bun")
    ("bun.lockb" . "bun")
    ("package-lock.json" . "npm"))
  "Package managers, by the name of the file in which each locks versions.")

(defun sg:web-package-manager ()
  "Return the package manager of the current project."
  (if-let* ((lockfile (sg:web-locate (mapcar #'car sg:web-lockfiles))))
      (cdr (assoc (file-name-nondirectory lockfile) sg:web-lockfiles))
    "npm"))

(defun sg:web-run-script (script)
  "Run SCRIPT of the nearest `package.json' in a compilation buffer."
  (interactive
   (let* ((manifest (or (sg:web-locate '("package.json"))
                        (user-error "No package.json in this project")))
          (scripts (gethash "scripts" (or (sg:web-read-json manifest)
                                          (user-error "Cannot read %s" manifest)))))
     (unless (and (hash-table-p scripts) (not (hash-table-empty-p scripts)))
       (user-error "No scripts in %s" manifest))
     (list (completing-read "Run script: " (hash-table-keys scripts) nil t))))
  (let* ((manager (sg:web-package-manager))
         (default-directory (file-name-directory (sg:web-locate '("package.json")))))
    (compile (format "%s run %s" manager (shell-quote-argument script)))))

;; --- Compilation output

(defconst sg:web-source-file
  "\\([^ \t\n():]+\\.\\(?:[cm]?[jt]sx?\\|jsonc?\\|s?css\\|html\\)\\)"
  "Regexp whose first group matches the name of a web source file.")

(defun sg:web-eslint-file ()
  "Return the file that heads the ESLint report which has just been matched."
  (save-excursion
    (goto-char (match-beginning 0))
    (save-match-data
      (when (re-search-backward "^\\([^ \t\n].*\\)$" nil t)
        (list (match-string-no-properties 1))))))

(defun sg:web-add-compilation-regexps ()
  "Let compilation buffers find the errors that web tools report."
  (pcase-dolist
      (`(,name . ,rule)
       `(;; ESLint names the file once, above its errors.
         (sg:web-eslint
          "^ +\\([0-9]+\\):\\([0-9]+\\) +\\(?:error\\|\\(warning\\)\\) "
          sg:web-eslint-file 1 2 (3))
         ;; `tsc --pretty' and Biome.
         (sg:web-diagnostic
          ,(concat "^" sg:web-source-file ":\\([0-9]+\\):\\([0-9]+\\) "
                   "\\(?:- \\(?:error\\|\\(warning\\)\\) TS\\|lint/\\|parse \\|assist/\\)")
          1 2 3 (4))
         ;; Stack traces of Node.js, Jest and Vitest.
         (sg:web-stack
          ,(concat "^[ \t]+\\(?:at\\|❯\\) \\(?:.*[ (]\\)?\\(?:file://\\)?"
                   sg:web-source-file ":\\([0-9]+\\):\\([0-9]+\\))?$")
          1 2 3)))
    (setf (alist-get name compilation-error-regexp-alist-alist) rule)
    (add-to-list 'compilation-error-regexp-alist name)))

;; --- Buffers

(defvar-keymap sg:web-mode-map
  :doc "Keys of web buffers."
  "C-c w s" #'sg:web-run-script
  "C-c w t" #'sg:web-trust-project)

(define-minor-mode sg:web-mode
  "Keys for working on web projects."
  :keymap sg:web-mode-map)

(defun sg:web-kind ()
  "Return the kind of web file that the current buffer edits.
See `sg:web-servers'."
  (cond
   ;; First, as `mhtml-ts-mode' counts as a CSS and JavaScript mode too.
   ((derived-mode-p 'html-mode) 'markup)
   ((or (derived-mode-p 'json-ts-mode) (derived-mode-p 'js-json-mode)) 'json)
   ((or (derived-mode-p 'css-mode) (derived-mode-p 'css-ts-mode)) 'style)
   (t 'script)))

(defun sg:web-setup ()
  "Equip the current buffer, which edits a web file, with the tools of its project."
  ;; Leave alone the buffers that only serve to fontify code, such as those of `mhtml-mode'.
  (when buffer-file-name
    (let* ((kind (sg:web-kind))
           (jsx (and (eq kind 'script) (not (derived-mode-p 'typescript-ts-mode)))))
      (sg:web-mode 1)
      (electric-pair-local-mode 1)
      ;; Suggest completions while typing.
      (when (fboundp 'corfu-mode)
        (setq-local corfu-auto t)
        (corfu-mode 1))
      ;; Expand abbreviations such as `ul>li*3' with `C-j'.
      (when (and (fboundp 'emmet-mode) (or jsx (memq kind '(markup style))))
        (when jsx
          (setq-local emmet-expand-jsx-className? t))
        (emmet-mode 1))
      (when (eq kind 'markup)
        (sgml-electric-tag-pair-mode 1))
      ;; Strings mostly hold identifiers, such as class names, so check comments only.
      (when (derived-mode-p 'prog-mode)
        (setq-local flyspell-prog-text-faces
                    '(font-lock-comment-face font-lock-comment-delimiter-face
                                             font-lock-doc-face)))
      (when (sg:web-command kind)
        (eglot-ensure))
      ;; Directory local variables, which may rule on formatting, apply after the mode hooks.
      (add-hook 'hack-local-variables-hook #'sg:web-format-on-save nil t)
      (sg:web-report-untrusted))))

;; --- Tree-sitter

(defun sg:web-use-tree-sitter ()
  "Associate web files with their modes, preferring those based on tree-sitter.
Emacs 31 chooses these through `treesit-enabled-modes'.  Before that, a tree-sitter mode is
only used where its grammar is installed."
  (add-to-list 'auto-mode-alist '("\\.[cm]js\\'" . javascript-mode))
  (add-to-list 'auto-mode-alist '("\\.jsonc\\'" . js-json-mode))
  (cond
   ((boundp 'treesit-enabled-modes)
    (add-to-list 'auto-mode-alist '("\\.[cm]ts\\'" . typescript-ts-mode-maybe)))
   ((fboundp 'treesit-ready-p)
    (pcase-dolist (`(,language ,mode . ,replaced)
                   '((javascript js-ts-mode js-mode javascript-mode)
                     (css css-ts-mode css-mode)
                     (json json-ts-mode js-json-mode)))
      (when (treesit-ready-p language t)
        (dolist (old replaced)
          (add-to-list 'major-mode-remap-alist (cons old mode)))))
    (pcase-dolist (`(,language ,pattern . ,mode)
                   '((typescript "\\.[cm]?ts\\'" . typescript-ts-mode)
                     (tsx "\\.tsx\\'" . tsx-ts-mode)))
      (when (treesit-ready-p language t)
        (add-to-list 'auto-mode-alist (cons pattern mode)))))))

(provide 'sg/web)
