Conventions
===========

File organisation
-----------------

Packages which save state information should be configured to store
their files under `emacs-state-dir` (by default, `~/.emacs.d/state`).

Inside the state directory, the name of the file should be that of the package
which owns the file, optionally followed by an informative suffix.

Coding conventions
------------------

The best way to avoid accidentally overriding another function with the same
name is to use a moniker or prefix. For example, `sg/` (file system like) or
`sg:` (Common Lisp like).

See https://github.com/bbatsov/emacs-lisp-style-guide


Web projects
============

`sg/web` gives each TypeScript, JavaScript, React, CSS, HTML and JSON buffer the tools that its
project declares:

| Key       | Does                               |
|-----------|------------------------------------|
| `C-c w t` | trust the project                  |
| `C-c w s` | run a script of `package.json`     |
| `C-c e n` | go to the next diagnostic          |
| `C-c e p` | go to the previous diagnostic      |
| `C-c e o` | organise the imports               |
| `C-c e x` | apply the fixes of the linters     |
| `C-j`     | expand an Emmet abbreviation       |
