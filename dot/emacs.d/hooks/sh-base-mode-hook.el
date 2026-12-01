;; -*- lexical-binding: t -*-

;; Shell-specific configuration, for both `sh-mode' and `bash-ts-mode'.
;; Inherits from prog-mode-hook.

;; Shell scripts are edited through Eglot (bash-language-server), for the
;; dialects that ShellCheck understands, when it is installed.
(when (and (executable-find "bash-language-server")
           (memq sh-shell '(sh bash dash ksh)))
  (eglot-ensure))
