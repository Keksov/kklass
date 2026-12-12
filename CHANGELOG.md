# Changelog — kklass

kklass is the object system of kbool: classes, instances with dot notation,
inheritance, properties, static members, serialization and a Pascal-style
syntax, all in bash. This file groups the whole
history by phase, newest first. The user guide is
[docs/kklass_book.md](docs/kklass_book.md). Commit hashes in parentheses point
at the change for readers who want the diff.

## Unreleased

### Lazy classes: a cheaper load (2026-12-12, LAZY_PLAN L4a)

A lazy class's first use costs about a fifth less (laptop, the `fvdlg
--msgbox` classes: 2.9 → 2.2 ms per class on Git-bash, 3.0 → 2.4 on Cygwin;
LAZY_PLAN §7.7). The loader (`kk._lazy_need`) no longer calls itself for a
parent that is loaded already (and checks an eager parent's method table
without a `declare -p` when the table has elements), removes the stubs with one
`unset -f` (`kk._lazy_unstub`), and no longer scans the whole text for its end
mark on every load: `kk._lazy_reg` checks the end mark once, at registration
(rc 2 and a debug line for a text without it); an image's texts are its
writer's, inside the image's own end mark. A text cut after its registration
is now evaluated up to the cut and fails at the executed-mark check ("the eval
of its text stopped before the end mark", the class marked failed,
its method table unset, its stubs back — with residue, as a syntax error inside
leaves), where before it was refused unread. The text contract ("Lazy
classes" in `kklass.sh`) now has the variables of one attribute set in one
`declare -g` statement (the "ga" form kkore's writer emits), still
`declare -g` throughout, so a caller's local of a table's name stays
untouched. Test 157: §10.1 is `kk._lazy_reg`'s refusal, the new §10.1b the cut
after registration; `lz_make` emits the ga form; §19 unchanged.

### Lazy classes: text helpers for the image writer (2026-12-11, LAZY_PLAN stage L1)

Internal helpers for kkore's v2 image writer, so an image registers a lazy
class exactly as `kk._lazy_reg` does: `kk._lazy_entry CLASS PARENT TEXT_VAR
"STUBS"` builds the `_KKLASS_LAZY` entry, `kk._lazy_stubtext CLASS "STUBS"`
the stub definitions, and `kk._lazy_regtext OUTVAR CLASS PARENT TEXT_VAR
[STUB...]` the whole registration as code (parent scalar, stubs, entry);
`kk._lazy_reg` now uses the first two. `kk._lazy_classvar SUFFIX` is the one
list of kklass's per-class table names (`class_*`, `method_*`, `decl_*`,
`static_*`, `property_*`, the template, the bodies …) the writer may put into
a class's text; test 157 §20 checks that every variable a class build makes
is on it. No change on the eager call path.

### Site records after an image start (2026-12-11, LAZY_PLAN L1 critic, pre-existing)

`kk._class_site` skips the frames of a load image kkore sourced (kkore's
`__KK_IMG_LOADED`), as it skips kklass's own files: after an image start
kklass's functions are defined by the image, and a class built plainly
afterwards recorded positions in it as its site, which broke a chained image
written on top (kkore 028). The duplicate-class guard compares sites made the
same way, so a re-source of the same file is still the same site. Limit: a
class built at run time by a unit function that came from an image records
that function's caller, not the unit file, as its innermost position.

### Lazy classes: the loader (2026-12-10, LAZY_PLAN option D, stage L0)

Groundwork for the image start (L1, kkore): a class can be registered
**lazy** — its eval text held in a string variable, only its stubs and its
parent scalar `${CLASS}_parent_class` defined — and is built from that text at
its first use. Internal, nothing changes for a script until an image start
registers such classes:

* `kk._lazy_reg CLASS PARENT TEXT_VAR [STUB...]` registers; `kk._lazy_need
  CLASS` loads (ancestors first, an eager parent must be built; an end mark
  `__kk_lz_end=CLASS` checked in the text and as executed, under `local -;
  set +euaxv`, nocasematch off and the registration's extglob /
  expand_aliases; idempotent, a load in a subshell runs again in the parent).
  The text writes its variables with `declare -g` (a caller's `local` of a
  table's name is skipped). A stub `CLASS.NAME` loads and calls the real
  function again with every argument, passing its rc through; a stub that
  outlives the load fails instead of recursing. A damaged text fails every use
  with `kklass: class CLASS cannot be loaded: WHY` (rc 1) and leaves no method
  table (the class is "not a class" to every hook and subclass); the
  variables and functions a failed eval defined before it stopped stay until
  `kk.class --forget` and a rebuild. State: the new registries `_KKLASS_LAZY`
  (classes not loaded yet) and `_KKLASS_LAZY_DONE` (loaded ones).
* Hooks, on the build and lookup paths only: `declareClass` and
  `kk._build_class_runtime` load a lazy class of the declared name and its
  parent chain (a subclass of a lazy parent inherits normally; a parent that
  cannot be loaded refuses the subclass); `kk.isAbstract`, `defineMethod` and
  friends, and `addSerializable` load a lazy class when its tables are missing
  (`kk.derivesFrom` needs no load); `kk.class --forget` loads it first;
  `kk.unit --forget` and a compiled cache's dump drop it; a compiled cache's
  class loads its lazy parent chain (or is not built). One difference from
  an eager class: after `kk.unit --forget` a lazy class not loaded yet is
  gone until its rebuild (`CLASS.new` rc 127, a lazy subclass cannot load),
  where an eager one keeps working. The call path (dispatch, `.new`,
  properties) is unchanged.
* `tests/157_LazyClasses.sh` (28 checks): every scenario eager vs lazy with the
  same output, and the state after a load byte for byte equal to the eager
  build's.

### Latin-1 bytes in user text on bash 5.1 / 5.2 (2026-12-10, core read audit R2-K)

bash 5.1 / 5.2 in a UTF-8 locale read a lone UTF-8 lead byte (a Latin-1 `é`,
0xE9) and the newline after it as one character. kklass no longer reads user
text with such a `read`:

* **`.kkp` translation** (`kklass_kkp.sh`): a line ending in such a byte (a
  Latin-1 comment) swallowed the next line — a statement silently vanished
  from its method, or a comment before `unit X;` hid the unit header. The file
  is now read with `mapfile`.
* **`loadObjects`**: a string-format record ending in such a byte swallowed
  the next record (2 objects of 3). The file is now read with `mapfile`; the
  class's `.new` / `fromString` / `fromJSON` run with the caller's stdin (no
  longer the file); an unreadable FILE is rc 1, `RESULT=''`.
* **`fromString`** (string format): a record whose last field ends in such a
  byte kept a newline in that field, and the read's rc 1 aborted a caller
  under `set -e`. The generated body strips one trailing newline from every
  field and ignores that rc (one expansion per property; a multibyte
  separator still works).
* **Compiler and messages:** a source file name ending in such a byte gave
  the cache a site path with a newline (and the duplicate-class message
  showed one); a function name ending in one could hide the next name from
  the compiler (a class or its `.new` missing from the cache). The path
  splits are word splits under `set -f`, the name lists are `mapfile`s.
* Behaviour change of the `mapfile` reads (`.kkp`, `loadObjects`): a NUL byte
  ends its line (the rest of the line is dropped; a `read` dropped only the
  NUL). Under Cygwin / MSYS2's `set -o igncr`, `read` dropped a line's CR and
  `mapfile` keeps it: `loadObjects` now hands a CRLF file's lines to
  `fromString` / `fromJSON` with the CR (the `.kkp` translator strips it as
  before).
* Contributors: `tests/156_ReadLocale.sh` checks every `read` in kklass (see
  CONTRIBUTING.md); `tests/155_ReadLocaleFixes.sh` pins the fixes.

### Field-free bodies: `nofields` (2026-11-19, fv ledger K-8)

* **New method modifier `nofields`:** the body is built without the field
  binds (every field, static property and `state` of the class as a local
  nameref, ~2.8 µs per name on every call), for thin wrappers that hand
  `$this` to a plain function. Spellings: Pascal `nofields proc X` /
  `nofields override proc X` (any order) / `nofields destructor D`;
  declarative `nofields` on its own line before `procedure` / `func`; `.kkp`
  `procedure X; nofields;`; the token `nofields` before `method` /
  `procedure` / `function` in `defineClass` and `kk._build_class_runtime`;
  a 4th argument `nofields` to `defineMethod` / `defineProcedure` /
  `defineFunction`. Book: "Field-free bodies: nofields".
* **Checked at build:** a `nofields` body whose text uses a bound name as a
  whole word (`Name`, `$Name`, `${Name…}`, `Name=`, `Name[`, `local Name` …;
  not after a `.`) fails the build with one `Error:` line naming class,
  method and name; a refused rebuild leaves the built class as it was. A
  name in a comment or a string refuses too; a helper that reads a field
  through dynamic scope is not seen (documented).
* Instance methods only: refused on a static or abstract method, a
  constructor, a field or a property. `nofields` is a DSL verb (a refused
  class name).
* The stored text starts with the marker line `# kk.nofields`: subclasses and
  compiled caches carry it; the cache format stays 7 (an older kklass reads
  the marker as a comment and binds as before).
* Measured (laptop, interleaved A/B, ratios): `obj.M` of a one-line body
  nofields / normal 0.91 at 1 field, 0.75 at 15, 0.64 at 25; a normal
  override's `inherited` into it 0.97 / 0.86 / 0.81.

### What a func answers (2026-11-17, round 7, fv ledger K-2)

* **One rule for every `func`:** a func answers with what `RESULT` holds when
  its body ends, however it ends — falling off the end, `return`, `return 0`,
  a last `inherited …` — printed once inside `$( )`; its rc is its body's rc,
  exactly like a `proc`'s; a func that fails without `kk._return` leaves the
  caller's `RESULT` and prints nothing; `kk._return V; return N` still answers
  V with the failure N. The same holds for `static func` (which, as before,
  also prints its answer on a direct call). Book: "What a func answers".
* **Fixed** (all were the func trailer `kk._return "$RESULT"`, which ran as the
  body's last command):
  * `RESULT=x; return 0` (and an early `return 0` on any path) lost the
    answer: the caller got its own `RESULT` back, `$( )` printed nothing;
  * a failing last command was masked: `RESULT=9; false` answered rc 0, and
    a bare last `inherited Valid "$@"` agreed when the parent refused;
  * a body ending with `kk._return V` (or a helper that calls it) printed V
    twice inside `$( )`: kcl `$(q.Count)` printed `33` for 3 elements;
  * a computed property over a predicate func (`(( n > 3 ))` as the last
    command) always read rc 0.
* **What code can notice:**
  * A body ending in `cond && action` now fails when `cond` is false (the proc
    rule); under `set -e` that stops the caller. Write `if …` or
    `[[ … ]] || return 1`.
  * More bodies print inside `$( )`: a func that calls another func directly
    while it is itself captured lets the inner one print too (as the
    fall-through form always did) — use `kk.call_silent`.
  * `kk._return a; …; RESULT=b` answers `a` (an explicit `kk._return` is
    final); before it answered `b` and printed `ab`.
  * A body that declares `local RESULT` answers the caller's value.
  * A `method`/`procedure` body text that ends with the literal line
    `kk._return "$RESULT"` is a func (the line is now the func marker).
  * The compiled-cache format is 7 (the `static func` dispatchers and their
    bodies changed): older caches are rebuilt by `autoloadClasses`; sourced
    directly they load no class and say why.
* Cost (interleaved A/B in fresh processes, Git-bash / MSYS2 / Cygwin, ratio
  new/before): a func call 0.89–0.93, with 15 fields 0.90–0.92, `inherited` of a
  func 0.88–0.90, `.call` 0.90–0.92, a func inside a subshell 0.87–0.90, a thin
  `static func` 0.77–0.83; procs within the noise floor (0.96–1.03). A func that
  ends with `return 0` costs 1.03–1.10 of before: before, the answer step was
  skipped there (and the answer lost).

## 0.1.1 — 2026-11-08

### Faster method calls (2026-11-08, round K)

* **A method call is about 1.8 times faster and `inherited` about 2.2 times**, on
  every platform CI covers. Time relative to 0.1.0, measured on 11 rows (Linux
  bash 5.1 to 5.3, macOS, Git-bash, MSYS2, Cygwin): a call with one field
  0.56–0.60, a class with 14 fields 0.46–0.51, a long body 0.33–0.50, `inherited`
  0.44–0.48, a nested call 0.53–0.58; property reads and `new`/`delete` are
  unchanged. A call takes 61 µs instead of 103 on Debian (bash 5.2) and 105 µs
  instead of 183 on Git-bash.
* How: method and constructor bodies are real functions defined once, when the
  class is built (`__kkm.OWNER.METHOD`, `__kkc.CLASS`), instead of texts run by
  `eval` on every call; all fields are bound by one `local -n` from a per-class
  template; one dispatcher runs between the wrapper and the body instead of
  three functions; `inherited` reads the frame arrays directly (2c3cdfb, cc05eb4,
  04bb9e6, 870b92a, 16c5f44, 4bb2f9c).
* **What code can notice:**
  * Inside a body `FUNCNAME[0]` is the body function `__kkm.OWNER.METHOD` and
    `FUNCNAME[1]` the dispatcher (`kk._exec`, `kk._parent` or `kk._invoke`);
    code that walks `FUNCNAME` or `caller` sees different frames.
  * A body is parsed when the class is built, not when it first runs: the
    aliases and the `extglob` setting in effect at build time apply to it. A body
    that does not parse falls back to the old `eval` on every call.
  * Under `set -T` a RETURN trap fires 3 times per call instead of 5; under
    `set -E` an ERR trap fires a different number of times on a call of a missing
    method and on `return N`.
  * `__kkm` and `__kkc` are reserved namespaces.
  * The compiled-cache format is 6: older caches are rebuilt.
* **Fixed:** after `inherited X` a body saw its class name in `RESULT`; it now
  keeps the value it had. `return N` from a body could give the wrong status
  when `IFS` contained digits.

### Maintenance (2026-11-01)

* `autoload` and `kkp` declare and assign separately, so the core passes the
  strict checks of kbool's CI ShellCheck guard (7691162).

## 0.1.0 — 2026-11-01

### Control bytes in method bodies on MSYS2 and Git-bash (2026-10-31, launch L7.2)

* **A `$'\r'` in a Pascal-DSL method body is a carriage return again** on MSYS2 and
  Git-bash. Their bash drops every raw CR when it parses text, and `declare -f`
  prints `$'\r'` as a raw CR, so every path that rebuilds a function from its text
  (the Pascal DSL `build`, static method registration, namespace snapshots, compiled
  caches) turned it into an empty string — `[[ $x == *$'\r'* ]]` then matched every
  string. Such texts are now rewritten with `$'\r'` words before they are parsed
  again; Linux, macOS and BSD are untouched. Test 149 pins all control bytes on
  every path. The compiled-cache format is 4: older caches are rebuilt.

### Launch: CI and the bash 5.1 floor (2026-10-27 .. 2026-10-30, launch L3.5, L4.5, L5.4, L5.6, L5.7)

* **Minimum bash is 5.1**: unquoted file-descriptor targets in the function-text
  capture (`kk._fn_text`, `_open`) no longer break 5.1; the book states the floor
  and a static check (test 148) keeps 5.1 hazards out (498bdd5, bd45591).
* **FreeBSD and busybox**: the function-text capture is turned off where the
  descriptor directory is `/dev/fd`; class sites ignore a sourced FIFO
  process-substitution pseudo file (`sh-np.*`) (b245f66, 0626d32).
* **macOS**: sourcing through a FIFO survives `Interrupted system call`; the
  writer retries its own open, the reader re-sources while its writer lives, and
  a read-write-open watchdog bounds every wait, so a block is a test failure and
  not a hang (test 139).
* Test 140 takes the best of up to three timing runs on slow CI runners and
  compares against an A-B-A baseline.
* Tests call `"$KT_TIMEOUT"` and SKIP when neither `timeout` nor `gtimeout` exists.
* CI workflow that runs the 13-row kbool matrix with this commit as kklass
  (a8e74b6); `CONTRIBUTING.md` (bd45591).

### Linux first: line endings, shebangs, locales (2026-10-20 .. 2026-10-22, launch L0, L2)

* All text files are LF; every script starts with `#!/usr/bin/env bash` and has its
  exec bit (a0421b4, c79f61c).
* Comma-locale-safe `EPOCHREALTIME` in the bench and test 120.
* Tests 027, 032 and 033 no longer inherit a caller's `KKLASS_CKK_DIR`.
* Internal plans, ledgers and notes moved to `docs/dev/` (0cace33); the book links
  the unit header shapes in the kbool reference.

### Rounds 5 and 6 (2026-10-16 .. 2026-10-19)

* **Class building forks nothing** (P14): a unit with many classes loads 17 to 32
  times faster (for example `dateutils` 10.8 s to 0.42 s, `math` 7.9 s to 0.25 s); a
  Pascal-DSL class costs about 16 ms to build instead of about 486 ms.
* **Scope isolation** (P15): a method body no longer sees or clobbers the
  properties of its caller; a callee's `unset NAME` can no longer reveal or destroy the caller's
  variable. The cost is about 1.4 microseconds per caller property name (stated
  in the book).
* A `nocasematch` guard and strict token checking at declaration time; a class
  named like a live instance is refused; the `KKLASS_EXPORT_FUNCTIONS` mode was
  **removed** (**Breaking** for scripts that set it).
* Export-safe property binding, more reserved names, `frameReset` and `set -u`
  safety (P16); a cheaper class build (P17); the compiler's temp directory is named,
  cleaned on signals and swept for dead pids.
* All 49 examples run via `kbool.sh` and `kk.uses`.

### Units and `uses` (2026-10-05 .. 2026-10-15, uses U2-U5)

* The design is [docs/dev/archive/USES_PLAN.md](docs/dev/archive/USES_PLAN.md): a Pascal-like
  `uses` directive for kbool, with its decisions and reasons.
* Declaration sites are recorded, a second declaration of a name reports
  `Duplicate identifier` and a re-sourced file is a clean replacement, not a
  collision (ba9c51d).
* Taken names, `.ckk` cache registration, `uses` as a synonym in declarative files
  and `.kkp` `unit`/`uses` (8011ca5); kklass modules are themselves units (1ba0ea5).
* A new book chapter "Units and uses"; examples load through `kbool.sh`.

### Round 4 (2026-10-05)

* An instance property and a static property of one name are refused at
  declaration time (the static used to shadow the instance silently).
* The compiler no longer prints a stray `source: filename argument required`, no
  longer dumps kkore's `kv` as a class, and recompiles a cache when
  `kklass_compiler.sh` or `kklass.sh` is newer.
* One shared, locale-exact identifier check (moved to kkore) with no locale
  switch: under a UTF-8 locale `kk.derivesFrom` went from 217 to 64 microseconds.

### Round 3 (2026-10-02)

* Serialization: one generator per format, separator validation, and a defined
  `loadObjects` / `fromX` contract.
* **Breaking** for saved data and serializer callers: `defineSerializableClass`
  writes the full property list (inherited first, lazy and computed included), so
  strings saved for a class with a parent or a lazy property must be re-saved;
  `saveObjects` prefers `toJSON`; a direct `fromJSON` call sets `RESULT` to the
  instance name instead of printing it; `fromString` refuses input that does not
  start with the class prefix (round 2 already made `fromJSON` refuse a foreign
  `__class__`).
* **A refused member fails its class**: a bad member in an open class poisons it,
  `endClass` / `endImplementation` / Pascal `build` answer rc 1 naming class and
  member, and a refused redefinition keeps the old class intact.
* Reserved static names (`new`, `constructor`, `__static_*`, ...) and a method and
  property of one name are refused on every declaration path; constructor and
  destructor names are validated before any `eval`; a locale-exact identifier
  guard replaces the `=~` check, which aborted under `nocasematch`.

### Round 2 (2026-10-01 .. 2026-10-02)

* **Serializable**: JSON escaping fixed and a string-aware `fromJSON` scanner (R2_P7).
* **The `$this.NAME` text rewrite is removed** (R2_P8). `$this.Method` is now the
  instance wrapper, virtual as of `.new`; an empty method body is a silent
  success; the names `call delete property parent new` are refused as instance
  members. **Breaking** for code that relied on the old prefix rewrite. Internal
  calls are about 11 percent faster.
* Public `kk.isAbstract` and `kk.derivesFrom`; the bash 5.2 nameref traps are
  documented (R2_P9).

### Review and performance round (2026-09-05 .. 2026-09-08)

* A review closed 12 findings. Class templates share one runtime; measured
  against the starting point: `.new` 4.8 times faster, a method call 1.9 times,
  a property read 2.9 times, a computed property read 25 times; `.delete` went
  from 0.4-1.5 s with 1000 live instances to about 0.2 ms.
* Value fidelity (values that look like `echo` options, newlines, backslashes
  round-trip), the `set -u` contract for a stored property read, the builder's
  locals (kcl review P0, P4).
* A computed property keeps its getter's exit status (kcl review P6).
* The book and `docs/dev/OPTIMIZATION.md` describe the runtime as it behaves.

### Pascal DSL and class safety (2026-07-08 .. 2026-07-12)

* Pascal front-end with real function bodies: `class ... end` blocks with methods,
  properties, constructors and `inherited`.
* A class name already defined in a **different** file is refused (the error names
  the owner file); re-sourcing the same file is allowed.
* Hardening and speed-up of the runtime; JSON escaping and a visibility example
  fixed; `kklass_book.md` corrected and extended with access control and method
  modifiers.

### Pascal-style API, static members and early design (2025-10-30 .. 2026-06-01)

* First version: `defineClass`, properties with change detection, methods,
  inheritance with parent constructor calls, `kk.result` / `kk.var` helpers,
  `defineProcedure` / `defineFunction`, dynamic method definition.
* `kk._return` detects subshells and prints only there; methods may call each
  other in constructor bodies.
* The Pascal-style `declare` / `implement` API and `.kkp` unit files (2026-05-24);
  static methods and properties with conditional exporting; `kk.call_silent`;
  identifier validation and faster method resolution.
* The tests were split into one file per case, got verbosity, range selection and a
  parallel worker pool, then moved onto the ktests framework.
* Function prefixes and library dependencies were reorganised several times during
  the first month before the current `kk.*` naming settled.
