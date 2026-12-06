;; -*- lexical-binding: t -*-

;; Tests of the web support in `sg/web', run by `spec/emacs.sh' once the configuration is loaded
;; and the tree-sitter grammars are installed.

(require 'ert)

(defvar spec:fixtures-dir
  (expand-file-name "fixtures/" (file-name-directory load-file-name)))

(defmacro spec:with-file (file &rest body)
  "Run BODY in a buffer visiting FILE, and kill the buffer afterwards."
  (declare (indent 1))
  `(let ((buffer (find-file-noselect ,file)))
     (unwind-protect
         (with-current-buffer buffer ,@body)
       (with-current-buffer buffer (set-buffer-modified-p nil))
       (kill-buffer buffer))))

(defun spec:write (file content)
  "Write CONTENT to FILE, creating its directory, and make it executable if it is a script."
  (make-directory (file-name-directory file) t)
  (write-region content nil file nil 'silent)
  (when (string-prefix-p "#!" content)
    (set-file-modes file #o755)))

(defmacro spec:with-project (files &rest body)
  "Run BODY in a new project holding FILES, an alist of names and contents.
The files under `global/' are the only programs on the `exec-path', along with a `git' that
knows nothing. `root' is bound to the directory of the project."
  (declare (indent 1))
  `(let* ((temp (file-name-as-directory (file-truename (make-temp-file "emacs-web-" t))))
          (root (file-name-as-directory (expand-file-name "project" temp)))
          (default-directory root)
          (exec-path (list (expand-file-name "global" temp)))
          (trusted-content nil))
     (unwind-protect
         (progn
           (make-directory (expand-file-name ".git" root) t)
           (spec:write (expand-file-name "global/git" temp) "#!/bin/sh\nexit 1\n")
           (pcase-dolist (`(,name . ,content) ,files)
             (spec:write (expand-file-name name (if (string-prefix-p "global/" name) temp root))
                         content))
           ,@body)
       (delete-directory temp t))))

(defconst spec:script "#!/bin/sh\n")

(defun spec:names (command)
  "Return COMMAND with its programs and presets reduced to their file names."
  (mapcar (lambda (word)
            (if (file-name-absolute-p word) (file-name-nondirectory word) word))
          command))

;; --- Modes

(ert-deftest spec:web-modes ()
  (pcase-dolist (`(,file . ,mode)
                 `(("sample.ts" . typescript-ts-mode)
                   ("sample.tsx" . tsx-ts-mode)
                   ("sample.js" . js-ts-mode)
                   ("sample.jsx" . js-ts-mode)
                   ("sample.mjs" . js-ts-mode)
                   ("sample.css" . css-ts-mode)
                   ("sample.scss" . scss-mode)
                   ("sample.json" . json-ts-mode)
                   ("tsconfig.json" . json-ts-mode)
                   ("sample.html" . ,(if (boundp 'treesit-enabled-modes)
                                         'mhtml-ts-mode
                                       'mhtml-mode))))
    (ert-info (file)
      ;; Run every highlighting query, to check that the grammars suit this Emacs.
      (let ((treesit-font-lock-level 4))
        (spec:with-file (expand-file-name file spec:fixtures-dir)
          (should (eq major-mode mode))
          (font-lock-ensure)
          (should sg:web-mode)
          (should (bound-and-true-p corfu-mode)))))))

(ert-deftest spec:web-eglot-entries ()
  (require 'eglot)
  (pcase-dolist (`(,file ,language ,kind)
                 '(("sample.ts" "typescript" script)
                   ("sample.tsx" "typescriptreact" script)
                   ("sample.js" "javascript" script)
                   ("sample.css" "css" style)
                   ("sample.scss" "scss" style)
                   ("sample.html" "html" markup)
                   ("sample.json" "json" json)))
    (ert-info (file)
      (spec:with-file (expand-file-name file spec:fixtures-dir)
        (should (eq (sg:web-kind) kind))
        (let* ((entry (eglot--lookup-mode major-mode))
               (languages (car entry))
               (contact (cdr entry)))
          ;; As Eglot finds the language of a buffer.
          (should (equal (cdr (seq-find (lambda (spec) (provided-mode-derived-p major-mode (car spec)))
                                        languages))
                         language))
          (should (functionp contact)))))))

;; --- Language servers

(ert-deftest spec:web-typescript ()
  (spec:with-project `(("node_modules/.bin/tsc" . ,spec:script)
                       ("global/tsc" . ,spec:script)
                       ("a.ts" . ""))
    (spec:with-file (expand-file-name "a.ts" root)
      ;; The TypeScript of an untrusted project is not run.
      (should (equal (sg:web-command 'script)
                     (list (executable-find "tsc") "--lsp" "--stdio")))
      (let ((trusted-content (list root)))
        (should (equal (sg:web-command 'script)
                       (list (expand-file-name "node_modules/.bin/tsc" root)
                             "--lsp" "--stdio")))))))

(ert-deftest spec:web-typescript-missing ()
  (spec:with-project '(("a.ts" . ""))
    (spec:with-file (expand-file-name "a.ts" root)
      (should-not (sg:web-command 'script)))))

(ert-deftest spec:web-linters ()
  (spec:with-project `(("package.json" . "{\"devDependencies\": {\"tailwindcss\": \"4\"}}")
                       ("eslint.config.js" . "")
                       ("biome.json" . "{}")
                       ("global/tsc" . ,spec:script)
                       ("global/vscode-eslint-language-server" . ,spec:script)
                       ("global/tailwindcss-language-server" . ,spec:script)
                       ("global/biome" . ,spec:script)
                       ("global/rass" . ,spec:script)
                       ("src/a.ts" . ""))
    (spec:with-file (expand-file-name "src/a.ts" root)
      ;; ESLint and Tailwind run the configuration of the project.
      (should (equal (spec:names (sg:web-command 'script))
                     '("rass" "web-rass.py"
                       "--" "tsc" "--lsp" "--stdio"
                       "--" "biome" "lsp-proxy")))
      (let ((trusted-content (list root)))
        (should (equal (spec:names (sg:web-command 'script))
                       '("rass" "web-rass.py"
                         "--" "tsc" "--lsp" "--stdio"
                         "--" "vscode-eslint-language-server" "--stdio"
                         "--" "biome" "lsp-proxy"
                         "--" "tailwindcss-language-server" "--stdio")))
        (delete-file (executable-find "rass"))
        (should (equal (spec:names (sg:web-command 'script))
                       '("tsc" "--lsp" "--stdio")))))))

(ert-deftest spec:web-local-programs ()
  (spec:with-project `(("node_modules/.bin/vscode-css-language-server" . ,spec:script)
                       ("src/a.css" . ""))
    (spec:with-file (expand-file-name "src/a.css" root)
      (should-not (sg:web-command 'style))
      (let ((trusted-content (list root)))
        (should (equal (car (sg:web-command 'style))
                       (expand-file-name "node_modules/.bin/vscode-css-language-server"
                                         root)))))))

;; --- Formatting

(ert-deftest spec:web-formatters ()
  (pcase-dolist (`(,files . ,formatter)
                 '(((("biome.json" . "{}")) . biome)
                   (((".prettierrc" . "{}")) . prettier)
                   ((("package.json" . "{\"devDependencies\": {\"prettier\": \"3\"}}")) . prettier)
                   ((("package.json" . "{\"prettier\": {}}")) . prettier)
                   ((("package.json" . "{}")) . nil)))
    (spec:with-project (cons '("a.ts" . "") files)
      (spec:with-file (expand-file-name "a.ts" root)
        (should (eq (sg:web-formatter) formatter))))))

(ert-deftest spec:web-format-on-save-needs-trust ()
  (spec:with-project '((".prettierrc" . "{}") ("a.ts" . ""))
    (spec:with-file (expand-file-name "a.ts" root)
      (should-not (bound-and-true-p apheleia-mode)))
    (let ((trusted-content (list root)))
      (spec:with-file (expand-file-name "a.ts" root)
        (should apheleia-mode)
        (should (eq apheleia-formatter 'prettier))))))

(ert-deftest spec:web-format-on-save-can-be-turned-off ()
  (spec:with-project '((".prettierrc" . "{}")
                       (".dir-locals.el" . "((nil . ((apheleia-inhibit . t))))")
                       ("a.ts" . ""))
    (let ((trusted-content (list root)))
      (spec:with-file (expand-file-name "a.ts" root)
        (should-not (bound-and-true-p apheleia-mode))))))

;; --- Scripts and compilation

(ert-deftest spec:web-package-manager ()
  (spec:with-project '(("pnpm-lock.yaml" . "") ("packages/a/package.json" . "{}"))
    (let ((default-directory (expand-file-name "packages/a/" root)))
      (should (equal (sg:web-package-manager) "pnpm"))))
  (spec:with-project nil
    (should (equal (sg:web-package-manager) "npm"))))

(ert-deftest spec:web-compilation-errors ()
  (require 'compile)
  (pcase-dolist (`(,output ,file ,line ,column)
                 '(("src/a.ts(3,5): error TS2322: no" "src/a.ts" 3 5)
                   ("src/a.ts:3:5 - error TS2322: no" "src/a.ts" 3 5)
                   ("/p/src/a.ts\n  3:5  error  no  rule" "/p/src/a.ts" 3 5)
                   ("src/App.tsx:3:5 lint/suspicious/noExplicitAny" "src/App.tsx" 3 5)
                   (" ❯ src/a.test.ts:5:13" "src/a.test.ts" 5 13)
                   ("    at Object.<anonymous> (src/a.test.ts:5:13)" "src/a.test.ts" 5 13)
                   ("    at async file:///p/src/b.mjs:7:2" "/p/src/b.mjs" 7 2)))
    (ert-info (output)
      (with-temp-buffer
        (compilation-mode)
        (let ((inhibit-read-only t))
          (insert "\n" output "\n"))
        (compilation--ensure-parse (point-max))
        (goto-char (point-max))
        (forward-line -1)
        (let* ((position (next-single-property-change (pos-bol) 'compilation-message nil
                                                      (pos-eol)))
               (message (or (get-text-property (pos-bol) 'compilation-message)
                            (get-text-property position 'compilation-message)))
               (location (compilation--message->loc message)))
          (should (equal (car (compilation--file-struct->file-spec
                               (compilation--loc->file-struct location)))
                         file))
          (should (equal (compilation--loc->line location) line))
          (should (equal (compilation--loc->col location) column)))))))
