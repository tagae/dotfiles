;; -*- lexical-binding: t -*-

(flyspell-mode 1)

;; --- Editing aids

(when (require 'move-text nil 'recommended)
  (move-text-default-bindings))
