Git Usage
---------

Adjust remote names according to this table:

| Remote         | Name     |
|----------------|----------|
| github.com     | `github` |
| /mnt/store/... | `store`  |
| pi5:...        | `pi5`    |

Upon a name mismatch, propose to rename the remote.

I need to touch my YubiKey for commits to be signed, and for pushes to succeed.
If a commit or push fails, present a dialog asking to retry.
Avoid reporting on the failed attempts and retries. I know they happened.

Do not add `Co-Authored-By` commit message trailers.

Tool Use
--------

If you need to create temp files, use `$TMPDIR/claude/` as base.

Documentation
-------------

Keep documentation of every kind (READMEs, contributor guides, design documents, manual pages) to
the important information. Leave out the tiniest details, above all those that tooling enforces
(formatters, linters, hooks, scripts, CI checks). Remove such noise where you find it.

Markdown
--------

Prefer ASCII art:
* H1 and H2 titles must be underlined with `=` and `-` (avoid `#` and `##`).
* Format tables so that column markers align across rows.
