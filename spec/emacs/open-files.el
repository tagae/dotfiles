;; -*- lexical-binding: t -*-

;; Open each file of `spec/emacs/fixtures' and report the errors and warnings that it raises.
;; Emacs only shows most of them as messages (`File mode specification error'), so they would go
;; unnoticed otherwise.  `spec/emacs.sh' loads this file before the configuration, so that it
;; reports the problems of loading it too, and then calls `spec:open-fixtures'.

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
