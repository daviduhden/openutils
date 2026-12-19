# openutils

A collection of small Unix utilities for OpenBSD, built from
BSD-origin implementations and adapted so that their user-visible
functionality is comparable to the corresponding utilities in common
use today.

| Utility   | Origin       | Purpose                                   |
|-----------|--------------|-------------------------------------------|
| doasedit  | doasedit     | secure privileged file editing via doas(1) |
| tree      | pyr's tree   | directory tree display                     |
| ee        | FreeBSD      | Easy Editor                               |
| truncate  | DragonFlyBSD | file size manipulation                    |

Everything is implemented for OpenBSD first: native libc interfaces,
`pledge(2)` where it fits, no GNU dependencies, no shell wrappers
around C functionality, no large portability layers.  The repository
builds with OpenBSD `make` (GNU make also works for testing on other
systems).

## Documentation

Each utility directory documents its contents, requirements and usage.
Automated test suites exist for compat, tree, truncate and ee;
doasedit has no automated suite.

- [compat](compat/README.md)
- [doasedit](doasedit/README.md)
- [tree](tree/README.md)
- [ee](ee/README.md) and its [spell engine](ee/spell/README.md)
- [truncate](truncate/README.md)

## Language standard

All C code is C23 (`-std=c23`, strict ISO mode).  C23 features are
used where they express a property the code relies on: `static_assert`
for compile-time invariants, `[[noreturn]]`/`[[nodiscard]]` for
function contracts, `nullptr` for null pointers, `auto` for a few
type-preserving inferred locals, an explicit `int` underlying type for
the one enum whose representation matters, and `<stdckdint.h>` for
checked integer arithmetic.  No compiler-specific attribute shim is
needed for those; the only deliberate GNU extensions are confined to
`compat/stdckdint.h` (its `#include_next` fallback) and the
printf-format attribute on tree's bounded formatter, which GCC and
Clang both accept.  Every component builds warning-free with `-Wall
-Wextra -Wpedantic` under both GCC and Clang.  `ee` and its UTF-8 and
help units were additionally audited with `-Wconversion
-Wsign-conversion`; those warnings were fixed rather than suppressed.
OpenBSD interfaces (`strlcpy`, `strlcat`, `strtonum`, `reallocarray`,
`pledge`, `unveil`, `err(3)`, `getprogname`) are used deliberately on
top of that baseline.

Feature-test macros are deliberately NOT defined in production
sources: on OpenBSD, defining `_XOPEN_SOURCE` would hide the
BSD-visible interfaces (`__BSD_VISIBLE` becomes 0) that this project
relies on, and the OpenBSD headers expose everything by default.  A
host-only `_XOPEN_SOURCE 700` lives inside `compat/bsdcompat.h` (its
non-OpenBSD branch), which every translation unit includes first, so
glibc in strict ISO mode sees the POSIX/XSI interfaces during
Linux-host testing.  `make check` guards against the macro leaking
back into production sources, and fails if any production source does
not include `compat/bsdcompat.h` first (the feature-test macros must be
seen before the first system header).

## The utilities

### doasedit

Edit files with root privileges using your own, unprivileged editor.
A security-hardened fork of doasedit 1.0.9, rewritten in C from the
original shell script: the shell version validated paths, copied
content and wrote results back all through pathnames, which is a
TOCTOU/symlink race at every step, and the final `doas dd` write
followed symlinks (writing an attacker-chosen destination as root).
The fork uses file-descriptor based validation (`open(2)` with
`O_NOFOLLOW`, `fstat(2)` identity snapshots), an atomic, rename-based
write-back through `install(1)` for stable regular destinations,
a private `mkdtemp(3)` directory and fixed argument vectors for privileged commands.
It stays unpledged because it must execute the editor and doas.

### tree

Recursive directory listing in tree form.  A fork of Pierre-Yves
Ritschard's tree 0.62 (the historical OpenBSD ports implementation),
extended with the option set of the tree utility in common use today:
`-a -d -f -F -i -l -L -r -t -x -s -h -p -u -g -D -C -n -N -Q -q -J
-U -P -I -o --si --dirsfirst --filelimit --inodes --noreport --prune
--sort --timefmt --help`, UTF-8 line
drawing, symlink following with loop detection and JSON output.
Patterns use `fnmatch(3)`; the `|`/`^` extensions of the original
matcher are deliberately not reproduced.  XML/HTML output, `--du`,
`--charset`, `-R`, `-A` and `-S` are not implemented (see
`tree/tree.1`).

### ee (Easy Editor)

The small, friendly screen editor.  Imported from the FreeBSD source
tree (Hugh Mahon's ee 1.5.2) and modernized: terminal handling now uses
`ncursesw`, the editor's historical bundled mini-curses library
(`new_curse`) has been removed entirely.  The editing model, commands,
buffer semantics and configuration file format are unchanged; the
presentation is new, with a monochrome title/status bar, a contextual
shortcut bar, unambiguous prompts and a paged help screen.  The editor
is UTF-8 only and its interface is U.S. English only; text is validated
before it is loaded, so a file containing a NUL byte or malformed UTF-8
is rejected instead of being silently accepted.  The settings menu can
select the traditional, Emacs or vi key bindings; menus are drawn with a
Unicode box frame (ASCII fallback), prose is reflowed to 72 columns while
patches and code are left untouched, and spelling is checked by a small
affix checker written for ee (`ee/spell/`) with no external spell
program; a U.S. English dictionary compiled from public-domain word
lists is bundled under CC0-1.0.  Also installed as `ree` (restricted
mode) and `edit`, as upstream does.

### truncate

Shrink or extend the size of files.  Imported from the DragonFlyBSD
source tree (originally by Sheldon Hearn) and extended for command
line compatibility with the truncate utility in common use today:
`-c/--no-create`, `-o/--io-blocks`, `-r/--reference`, `-s/--size`,
`--help`, the `+ - < > / %` size modifiers and the
K/KB/KiB ... suffix set.  The extended behaviour was reimplemented
from the documented semantics of that utility; no GNU code was
copied.

## Locale and encoding

The user interface of every utility is U.S. English only: there is no
translation infrastructure, no message catalogs, and no support for
alternative human languages.  UTF-8 is the only supported text
encoding.

`LANG`, `LANGUAGE`, `LC_ALL`, `LC_MESSAGES` and the other locale
environment variables never change the interface language, the
numeric syntax (the decimal separator is always `.`), the sorting
order or the date format.

- `tree` selects `en_US.UTF-8` itself and ignores the environment;
  on a host without that locale data it degrades (with a warning) to
  byte-oriented output rather than adopting an unknown encoding.
- `ee` requires a UTF-8 `LC_CTYPE`.  If the environment names a
  locale, that choice is honoured and a non-UTF-8 codeset makes `ee`
  refuse to start; if no locale is configured, a well-known UTF-8
  locale is selected automatically.  There is no byte-oriented mode,
  so the editor never operates with a text semantics that contradicts
  its UTF-8 buffer.
- the other utilities never call `setlocale(3)` and always run in the
  deterministic "C" locale.

Legacy encodings (ISO-8859-*, Windows-1252, Shift-JIS, EUC-JP,
KOI8-R, Big-5, ...) are not supported.  User data (file names,
edited text, ...) may contain arbitrary valid Unicode encoded as
UTF-8; only the interface language is restricted to English.

## Security

Report vulnerabilities privately through GitHub Private Vulnerability
Reporting. See [the security policy](.github/SECURITY.md) for supported
versions, scope, coordinated disclosure, and advisory procedures. Do not
open public issues for security reports. Maintainer configuration details
are in [docs/github-security.md](docs/github-security.md).

## Building

```
make             # or: make doasedit tree ee truncate
make test
make check       # strict developer build (extra warnings)
make debug PROG=doasedit   # -O0 -g build run under $(DEBUGGER)
make rebuild     # clean, then build everything again
make install      # honours PREFIX (default /usr/local) and DESTDIR
make uninstall
```

The build uses `CC`, `CFLAGS`, `CPPFLAGS` and `LDFLAGS`.  `CC`
defaults to `clang` and `CFLAGS` to `-O2 -pipe`; override them on the
make command line (`make CC=gcc`).  `-std=c23` is carried separately
in `CSTD` so a `CFLAGS` override cannot drop it.  `make test` runs the
compat, tree, truncate and ee suites; doasedit has no automated suite.  `make install` installs the four binaries, their
manual pages, the `ree`/`edit` links for ee, and the `en_US.aff` /
`en_US.dic` dictionary files under `DICTDIR` (default
`$(PREFIX)/share/openutils/ee`).  `PREFIX` and `DESTDIR` are honoured
throughout the install and uninstall targets.  On non-OpenBSD systems
the shims in `compat/` are linked in automatically; `bsdcompat.h` is
used everywhere and `stdckdint.h` supplies `<stdckdint.h>` wherever the
libc lacks it, including OpenBSD.  This exists so the code can be built
and tested elsewhere.

### pledge profiles

- `doasedit`: unpledged because it executes the editor and doas.
  There is no compatible syscall ceiling without the execution promise.
- `tree`: `stdio rpath`, plus `wpath cpath` only with `-o` and
  `getpw` only with `-u`/`-g` — the promises are chosen from the
  parsed options.
- `truncate`: `stdio wpath`, plus `cpath` unless `-c` and `rpath`
  only with `-r` — likewise chosen from the parsed options.
- `ee`: restricted mode uses `stdio rpath wpath cpath fattr flock tty getpw`;
  normal mode stays unpledged because it executes shell commands.
  `unveil(2)` is not used where an editor must reach arbitrary files.

Note: on non-OpenBSD hosts GNU make 4.0 or later is known to work
(`ee/Makefile` uses the `!=` shell-assignment operator).  Some
third-party BSD make ports come with embedded toolchain defaults for
other operating systems and may need `make CC=cc CFLAGS="-O2 -pipe"
CPPFLAGS="-I$(pwd)/compat"` or equivalent.  On OpenBSD itself a plain
`make` works as expected.

## Requirements

- OpenBSD base system (`doas(1)`, `install(1)`, libc).  All components
  need a C23 compiler: `-std=c23` and standard attributes (GCC 15+ or a
  recent Clang, including the Clang in current OpenBSD).  The libc may
  lack `<stdckdint.h>`; the shim in `compat/` supplies it from the
  compiler's overflow builtins.  `ee` needs the wide-character ncurses
  library (`ncursesw`); on OpenBSD it comes from the `ncurses` package
  (devel/ncurses).  `pkg-config` is used when available to locate it,
  otherwise the build falls back to `-lncursesw`.
- For doasedit, a `doas.conf` that permits `dd`, `cat` and `install`
  for an account already trusted to administer the machine. See the
  [authorization and write-back notes](doasedit/README.md).
- Perl 5 with the IO::Pty module for the ee behavioural test suite
  (`make test`); install it on OpenBSD with `doas pkg_add p5-IO-Tty`
  (devel/p5-IO-TTY).  The compat, tree and truncate suites are POSIX
  shell scripts and need `mktemp(1)` plus `stat(1)` in either its GNU
  (`-c`) or BSD (`-f`) option form; they need no extra packages.

OpenBSD and Linux with glibc are the CI targets. Other libcs and BSDs
need separate validation. The checked-arithmetic test oracle requires compiler
and target support for `__int128`.

## Manual continuous integration

Dispatch **Agent Knowledge Validation** on the branch under review and
provide its comparison base. The workflow validates the committed range
and runs the validator contract suite on Linux. Dispatch **OpenUtils
Tests** separately to compile and run the utility suites. Its Linux build matrix
uses Clang and GCC in Ubuntu 26.04, and the OpenBSD 8.0 VM runs the base
Clang toolchain and the runtime suites with native pledge. The jobs log
their compiler versions. Enable the `profile` input to log timing and
peak resident memory for a wide tree with links and a multi-megabyte
editor input. Compare runs with the same image and compiler. PTY timing
includes the fixed startup and drain periods. The VM job compiles doasedit. Real privileged
write-back validation requires the disposable setup in
[doasedit/README.md](doasedit/README.md).


## Known differences from the reference utilities

- `tree`: pattern matcher differences, unimplemented output formats
  (documented in `tree/tree.1`); `-s` prints sizes (use
  `--noreport` for the historical "no report" behaviour).
- `truncate`: error messages are similar but not identical; usage
  text differs. Options must precede the operands (the command line is
  not permuted), `--version`/`-V` are not supported, and the `D` suffix
  is rejected.
- `ee`: the message-catalog (localization) infrastructure of the
  original is removed; the interface is hard-coded U.S. English and
  text is always UTF-8.  Terminal handling is provided by `ncursesw`;
  the bundled `new_curse` library has been deleted.  The window chrome
  is new (title/status bar, shortcut bar, structured help), and the
  save/quit confirmations are explicit, but the editing commands and
  their semantics are preserved.  `-i` now hides the shortcut bar only
  (the status bar is always shown).  Files that are not valid UTF-8, or
  that contain a NUL byte, are rejected rather than edited.  A
  configured non-UTF-8 locale makes `ee` refuse to start (there is no
  byte-oriented mode).  The historical `eightbit`/`noeightbit` settings
  are not recognized; unknown initialization lines are ignored, and text
  is always UTF-8.  `spell` and
  `ispell` integration has been removed and replaced by ee's own small
  affix checker (`ee/spell/`), which ships a public-domain U.S. English
  dictionary under CC0-1.0 and needs no external program;
  `EMACS`/`NOEMACS` init lines are
  joined by `VI`, `SPELL` and `NOSPELL`.  The paragraph formatter now
  targets 72 columns for prose and refuses to reflow diffs, patches and
  code-like text; a whole-document command reflows every paragraph
  independently while preserving blank lines and paragraph boundaries.
- `doasedit`: when the invoking user can write the target, the edited
  content is written into the existing inode in place, so the inode and
  hard links are preserved and the write is not atomic.  Otherwise —
  the privileged path, which also covers creating a new file — the
  write-back goes through `doas install` (temporary file in the
  destination directory plus `rename(2)` for a stable regular target).
  Publication replaces the inode, breaks
  hard links and does not carry over file flags; for an existing target
  owner/group/mode are preserved.  The install path's trade-off is the
  one `sudoedit` makes.

## Licensing

Each component keeps the licence of its origin; the full texts are in
[LICENSES/](LICENSES/):

- [compat](LICENSES/compat)
- [doasedit](LICENSES/doasedit)
- [ee](LICENSES/ee)
- [spell](LICENSES/spell) (the dictionary data, dedicated to the public
  domain under CC0-1.0)
- [tree](LICENSES/tree)
- [truncate](LICENSES/truncate)

There is no single top-level licence file: the per-component files
above govern the corresponding sources.
