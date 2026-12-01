;; -*- lexical-binding: t -*-

;; Go module configuration (go.mod files).
;; Inherits from prog-mode-hook.

;; Go modules are edited through Eglot (gopls), when it is installed.
(when (executable-find "gopls")
  (eglot-ensure))
