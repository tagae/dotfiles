;; -*- lexical-binding: t -*-

;; Keep decrypted secrets off the disk.
;;
;; Ansible Vault files are decrypted on opening and encrypted on saving, through pipes. GnuPG files
;; and the temporary files of `ansible-vault edit' get no backups, auto-saves or saved undo history.

(defvar sg:secret-file-pattern "\\.gpg\\'\\|/ansible-local-[^/]*/"
  "Regexp matching the names of files that Emacs shows decrypted.")

(defun sg:protect-secrets ()
  "Stop Emacs from writing copies of the current buffer."
  (setq-local backup-inhibited t
              undo-tree-auto-save-history nil)
  (auto-save-mode -1))

(defun sg:protect-secret-file ()
  (when (and buffer-file-name (string-match-p sg:secret-file-pattern buffer-file-name))
    (sg:protect-secrets)))

;; --- Ansible Vault

(defun sg:vault-run (input &rest args)
  "Run ansible-vault with ARGS and INPUT on a pipe, and return what it prints."
  ;; Ansible reads `ansible.cfg' from the directory it runs in.
  (let* ((default-directory (or (locate-dominating-file buffer-file-name "ansible.cfg")
                                default-directory))
         (output (generate-new-buffer " *vault-output*" t))
         (errors (generate-new-buffer " *vault-errors*" t))
         (process (make-process :name "ansible-vault" :buffer output :stderr errors
                                :command (cons "ansible-vault" args)
                                :connection-type 'pipe :coding 'utf-8-unix
                                :noquery t :sentinel #'ignore)))
    (unwind-protect
        (progn
          ;; Not `call-process-region', which passes its input through a temporary file.
          (process-send-string process input)
          (process-send-eof process)
          (while (process-live-p process) (accept-process-output process 0.1))
          (while (accept-process-output process 0))
          (unless (zerop (process-exit-status process))
            (error "ansible-vault: %s" (with-current-buffer errors (buffer-string))))
          (with-current-buffer output (buffer-string)))
      (kill-buffer output)
      (kill-buffer errors))))

(defun sg:vault-buffer-p ()
  (save-excursion (goto-char (point-min)) (looking-at-p "\\$ANSIBLE_VAULT;")))

(defun sg:vault-decrypt ()
  (when (sg:vault-buffer-p)
    (let ((plain (sg:vault-run "" "decrypt" "--output" "-" buffer-file-name)))
      (buffer-disable-undo)
      (erase-buffer)
      (insert plain)
      (goto-char (point-min))
      (buffer-enable-undo)
      (set-buffer-modified-p nil))))

(defun sg:vault-save ()
  (save-restriction
    (widen)
    ;; A buffer that could not be decrypted is left to Emacs, to be written as it is.
    (unless (sg:vault-buffer-p)
      (let ((cipher (sg:vault-run (buffer-substring-no-properties (point-min) (point-max))
                                  "encrypt" "--output" "-" "-"))
            (coding-system-for-write 'utf-8-unix))
        (unless (string-prefix-p "$ANSIBLE_VAULT;" cipher)
          (error "ansible-vault returned no vault"))
        (write-region cipher nil buffer-file-name nil 'quiet))
      (set-visited-file-modtime)
      (set-buffer-modified-p nil)
      t)))

(defun sg:vault-open ()
  "Show a vault file decrypted, and encrypt it again on saving."
  (when (and buffer-file-name (sg:vault-buffer-p))
    (sg:protect-secrets)
    (setq-local global-auto-revert-ignore-buffer t)
    (add-hook 'write-file-functions #'sg:vault-save nil t)
    (add-hook 'after-revert-hook #'sg:vault-decrypt nil t)
    (sg:vault-decrypt)))

(add-hook 'find-file-hook #'sg:protect-secret-file)
(add-hook 'find-file-hook #'sg:vault-open)

(provide 'sg/secrets)
