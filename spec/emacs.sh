#!/usr/bin/env bash

#
# Loads the Emacs configuration in batch mode and opens a file of each type, failing if any of
# them raises an error or a warning. The CI runs this script, and so can you.
#
# The configuration installs its packages from the network. To avoid doing so on each run, set
# EMACS_TEST_HOME to a directory where they are kept between runs.
#

set -o errexit -o nounset -o pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

if [ -n "${EMACS_TEST_HOME:-}" ]; then
    home="$EMACS_TEST_HOME"
    mkdir -p "$home"
else
    base="${TMPDIR:-/tmp}/claude"
    mkdir -p "$base"
    home="$(mktemp -d "$base/emacs-spec-XXXXXX")"
    trap 'rm -rf "$home"' EXIT
fi

# Link the configuration into a fresh `~/.emacs.d', as `~/.settle' does, so that the packages and
# the state of Emacs stay out of the repository.
mkdir -p "$home/.emacs.d"
for entry in "$repo"/dot/emacs.d/*; do
    case "$(basename "$entry")" in
        README.md) ;;
        *) ln -sfn "$entry" "$home/.emacs.d/" ;;
    esac
done

# Emacs skips `early-init.el` with `--no-init-file`, so load it. A fresh home lacks the package
# index, which the configuration only fetches when `use-package' is missing, and the tree-sitter
# grammars, which `~/.settle' installs.
env HOME="$home" emacs --batch --no-init-file \
    --load "$home/.emacs.d/early-init.el" \
    --eval "(progn (require 'package)
                   (add-to-list 'package-archives '(\"melpa\" . \"https://melpa.org/packages/\") t)
                   (package-refresh-contents)
                   (package-activate-all))" \
    --load "$repo/spec/emacs/open-files.el" \
    --load "$home/.emacs.d/init.el" \
    --eval "(sg:treesit-install-missing-grammars)" \
    --eval "(spec:open-fixtures)"
