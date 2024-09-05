# Conventions

These OVERRIDE my defaults. Follow every one, every time.

## Tooling defaults

- **Parse JSON with `jq`** — always. Never reach for Python to parse, query, or transform JSON.
- **Locate a project/dir I mention with `zoxide query -ls` first** — fall back to `fd`/`find` only if it returns nothing.
- **Task runner is `just`** — when entering a project, if a `justfile` exists, inspect it with `just --list` before acting.
- **Force-push a local branch with `git-pushf`**, never by hand.

## Scratch files and logs

**All scratch activity lives in `./tmp/`** (git-ignored) — logs, coverage
artifacts, validation spikes, cloned reference repos, ad-hoc DBs, dumps. Never
write throwaway files to `/tmp` or the repo root.

**`tee` operation logs into `./tmp/`** — the output of things that *do* work
(builds, test runs, the gate, migrations, long commands), before any filter, so
the whole log survives even when you only skim a slice:

```sh
set -o pipefail; <cmd> 2>&1 | tee ./tmp/<name>.log | tail -50
```

I read `./tmp/<name>.log`. The `set -o pipefail` is mandatory — without it the
pipeline returns `tee`'s exit code (`0`) and a failing `<cmd>` is silently masked.
Give each command in a multi-command call its own `tee` — never one `tee` wrapping the whole block.

This is for operation logs only: plain **reads** (`cat`, `jq`, `grep`, `ls`,
reading a file or a value) are not `tee`'d — just read them directly.

## Searching

**`rg -n` and nothing else. `rg -r` is `--replace`, not "recursive".** `rg` is
already recursive, so the `-r` in `rg -rn 'foo' dir/` does nothing I wanted and
one thing I did not: it rewrites every match *in the output* to the next
argument — so that command prints every hit with `foo` swapped for `n`. Real
files, real line numbers, one token silently changed. The habit comes from
`grep -r`, which is why it keeps coming back.

**This is worse than a bad `sed`, and worse in kind.** `sed` damages a file —
`git diff` shows it, a test catches it, the harm is bounded and visible. `-r`
damages the *evidence*, and nothing downstream checks a conclusion drawn from
corrupted output. When the swapped token happens to read plausibly, nothing
announces it at all.

So: never abbreviate a flag I am not certain of. Spell it long (`--replace`,
`--fixed-strings`, `--files-with-matches`) so the intent is on the line and a
wrong guess reads as a visibly wrong word rather than a silent one.

## Editing text

**`Edit` by default, `gsed` for bulk, never trust a silent substitution.** The
Edit tool fails loudly when the old string is missing or ambiguous, and that is
worth more than speed for anything under a dozen sites. For genuine bulk work
use **`gsed`** (GNU sed, already installed) — BSD `/usr/bin/sed` ignores `\b`,
so `sed 's/\bFoo\b/Bar/'` silently changes nothing and reports success. Do not
reach for `perl`.

Four rules, each learned by shipping the mistake:

- **`Edit` for call sites. Never a computed-line-number loop.** A line number is
  an address with no content check: if the address is wrong the edit still
  happens, somewhere else. `Edit` matches on the text and refuses when the match
  is missing or ambiguous, which is the whole difference.

  What this cost: a shell loop where one variable came out empty turned
  `gsed -i "${n}d" file` into `gsed -i "d" file` — *delete every line*. The file
  went to zero, 432 deletions and no additions, and the only reason I noticed
  was a `git diff --stat` I ran for another purpose.

  Two corollaries. **Line numbers go stale inside the loop** — delete or insert
  one line and every number below it shifts, so a list computed before the first
  edit is wrong by the second. And when changing a signature, **let the compiler
  enumerate the call sites**: it is exhaustive, it cannot be fooled by
  formatting, and it re-checks after every fix. Grep finds what it was asked
  about; the compiler finds what is actually broken.
- **Single-quote the program.** A double-quoted shell string containing a regex
  lets the shell run backticks and expand `$`. One such call executed a
  backticked word, left an *empty* pattern — which both perl and sed read as
  "reuse the last match" — and rewrote a spec file into interleaved garbage.
- **Verify by grep, not by exit code.** A substitution matching nothing exits
  `0` and prints nothing, indistinguishable from one that matched everything.
  Count matches first, grep for the *old* name afterwards, then build and test.
  Every bad rename I have shipped was caught by that grep and by nothing else.
- **Word boundaries miss compounds and casing.** `\bFoo\b` does not match
  `FooBar`, and `\bfoo\b` leaves `Foo` and `FOO` behind. List the compound
  identifiers explicitly, then grep to prove none survived.

Prose is not mechanically renameable. Substitution produces "a referral or
sales iso" and wrong articles — read the diff of every comment and doc it
touched, and expect a second pass.
