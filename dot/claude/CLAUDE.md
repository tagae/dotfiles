Git Usage
---------

Adjust remote names according to this table:

| Remote         | Name     |
|----------------|----------|
| github.com     | `github` |
| /mnt/store/... | `store`  |
| pi5:...        | `pi5`    |

Upon a name mismatch, propose to rename the remote.

Do not add any commit message trailer.

I need to touch my YubiKey to sign commits, and to push to GitHub.
If a commit or push fails, ask to retry with a dialog.
Avoid reporting on failed attempts and retries. I know they happened.

Create worktrees as siblings of the project, with the same name but adding a suffix that reveals
the intent of the worktree.

While the work stays on one topic, do not add commits for follow-up requests: amend the last commit
and reword its message for the final state. A new topic gets a new commit.

Tool Use
--------

If you need to create temp files, use `$TMPDIR/claude/` as base.


Documentation
-------------

Keep documentation of every kind (READMEs, contributor guides, design documents, manual pages) to
the important information. Leave out the tiniest details, including those that tooling enforces
(formatters, linters, hooks, scripts, CI checks). Remove such noise where you find it.


Markdown
--------

Prefer ASCII art:

* H1 and H2 titles must be underlined with `=` and `-` (avoid `#` and `##`).
* Format tables so that column markers align across rows.
