;; -*- lexical-binding: t -*-

;; Additions to `markdown-ts-mode'.
;;
;; As of Emacs 31.1, the mode highlights setext headings (underlined by `===' or
;; `---'), but leaves them out of outline and Imenu. It also aligns table cells
;; flush against the pipes.

(require 'treesit)

;; --- Tables

(defvar sg:markdown-aligning nil
  "Non-nil while a table is being aligned.")

(defun sg:markdown-align-padded (align &rest args)
  "Call ALIGN with ARGS, padding the cells of the table."
  (let ((sg:markdown-aligning t))
    (apply align args)))

(defun sg:markdown-pad-cell (cell)
  "While aligning, surround the table CELL with a space on each side."
  (if sg:markdown-aligning (concat " " cell " ") cell))

(defun sg:markdown-pad-delimiter (args)
  "While aligning, widen the delimiter cell described by ARGS to match."
  (if sg:markdown-aligning (cons (+ (car args) 2) (cdr args)) args))

(advice-add 'markdown-ts-table-align-table
            :around #'sg:markdown-align-padded)
(advice-add 'markdown-ts--table-align-cell
            :filter-return #'sg:markdown-pad-cell)
(advice-add 'markdown-ts--table-make-aligner
            :filter-args #'sg:markdown-pad-delimiter)

;; --- Headings

(defun sg:markdown-heading-p (node)
  "Non-nil if NODE is an ATX or a setext heading."
  (member (treesit-node-type node) '("atx_heading" "setext_heading")))

(defun sg:markdown-heading-level (node)
  "Return the level of the heading NODE."
  (pcase (treesit-node-type node)
    ("atx_heading"
     (length (treesit-node-text (treesit-node-child node 0) t)))
    ("setext_heading"
     (if (equal (treesit-node-type (treesit-node-child node -1))
                "setext_h1_underline")
         1
       2))))

(defun sg:markdown-heading-name (node)
  "Return the Imenu entry of the heading NODE, in ATX notation."
  (let ((title (treesit-node-child-by-field-name node "heading_content")))
    (concat (make-string (sg:markdown-heading-level node) ?#)
            " "
            (if title
                (string-join (split-string (treesit-node-text title t)) " ")
              ""))))

(defun sg:markdown-line-heading ()
  "Return the heading that starts on the current line, or nil."
  ;; Look from the end of the line, as a list that precedes a heading reaches its start.
  (when-let* ((node (treesit-parent-until (treesit-node-at (pos-eol) 'markdown)
                                          #'sg:markdown-heading-p t))
              ((<= (pos-bol) (treesit-node-start node) (pos-eol))))
    node))

(defun sg:markdown-outline-search (&optional bound move backward looking-at)
  "Like `treesit-outline-search', but also recognise a heading that follows a list.
For BOUND, MOVE, BACKWARD and LOOKING-AT, see `outline-search-function'."
  (if looking-at
      (and (sg:markdown-line-heading) (pos-bol))
    (treesit-outline-search bound move backward)))

(defun sg:markdown-outline-level ()
  "Return the level of the heading on the current line."
  (sg:markdown-heading-level (sg:markdown-line-heading)))

(defun sg:markdown-setext-headings ()
  "Include setext headings in the outline and Imenu of the current buffer."
  (setq-local treesit-outline-predicate #'sg:markdown-heading-p
              outline-search-function #'sg:markdown-outline-search
              outline-level #'sg:markdown-outline-level
              treesit-simple-imenu-settings
              (cons '("Headings" sg:markdown-heading-p nil sg:markdown-heading-name)
                    (assoc-delete-all
                     "Headings" (copy-sequence treesit-simple-imenu-settings)))))

;; --- Spelling

(defconst sg:markdown-verbatim-blocks
  (rx bos (or "fenced_code_block" "indented_code_block" "html_block"
              "minus_metadata" "plus_metadata" "link_reference_definition")
      eos)
  "Regexp matching the block nodes whose text is not prose.")

(defconst sg:markdown-verbatim-spans
  (rx bos (or "code_span" "link_destination" "uri_autolink" "email_autolink")
      eos)
  "Regexp matching the inline nodes whose text is not prose.")

(defun sg:markdown-covered-p (pos language types)
  "Non-nil if a node of LANGUAGE with a type matching TYPES covers POS."
  (when-let* ((leaf (treesit-node-at pos language))
              (node (treesit-parent-until leaf types t)))
    ;; The leaf can start after POS, as plain text has no node of its own.
    (and (<= (treesit-node-start node) pos)
         (< pos (treesit-node-end node)))))

(defun sg:markdown-prose-p ()
  "Non-nil if the word before point is prose, rather than code or a URL."
  (let ((pos (max (point-min) (1- (point)))))
    (not (or (sg:markdown-covered-p pos 'markdown sg:markdown-verbatim-blocks)
             (sg:markdown-covered-p pos 'markdown-inline
                                    sg:markdown-verbatim-spans)))))

(provide 'sg/markdown)
