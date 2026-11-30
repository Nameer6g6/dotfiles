# Known issues

Open problems found but not fixed yet. Each entry says which machine it was
found on, so the other one knows what was and wasn't checked there.

## `.local/bin/dmenuscripts/dmenubind`: `$cheat` is always empty

- Logged from: Mac (2026-11-30), by reading the script and shellcheck (SC2328); not run, dmenu is Linux-only
- Line 5 redirects dmenu's output to `/dev/null` inside `$( … )`, so the
  variable never gets anything and `echo "$cheat"` prints an empty line.
- The cheat sheet still shows; either drop the variable and `echo`, or drop
  `>/dev/null 2>&1` if the picked line is meant to be used.

## `.local/bin/afterwork`: only works by luck on Arch

- Logged from: Mac (2026-11-30), by reading the script and shellcheck; not run
- Shebang is `#!/bin/env sh`. Arch has `/bin/env`, macOS doesn't (only
  `/usr/bin/env`), so it won't start on the Mac.
- Uses bash-only `[[ … ]]` and `==` under `sh` (fine where sh is bash, breaks
  with dash).
- `for dir in $DIR*` with `DIR=~/workspace` loops over `~/workspace` itself,
  not the projects inside it (needs `$DIR/*`).
- `cd $dir` has no `|| continue`, and `cd ..` assumes the previous `cd` worked.
