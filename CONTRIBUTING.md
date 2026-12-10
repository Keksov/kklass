# Contributing to kklass

kklass is a submodule of [kbool](https://github.com/Keksov/kbool), and its
tests need the whole tree. The full guide — the one test command, what CI
checks, what the verdicts mean, the house rules — is
[kbool's CONTRIBUTING.md](https://github.com/Keksov/kbool/blob/main/CONTRIBUTING.md).

Work in the `kklass/` folder of a kbool checkout
(`git clone --recurse-submodules https://github.com/Keksov/kbool.git`) and send
the pull request here, against `main`.

* The suite is `tests/` — gate suite id `kklass`. Every kcl unit is built on
  kklass, so a kklass change is checked with every suite: from the kbool root,
  `bash ktests/tools/gate.sh all`.
* The documentation is [the kklass book](docs/kklass_book.md); its runnable
  examples are run by `tests/142_DocExamples.sh`. Plans and ledgers: `docs/dev/`, closed ones under `docs/dev/archive/`.
* Object creation, dispatch, property access, `.delete`, computed properties
  and class building fork nothing ([System Requirements](docs/kklass_book.md#system-requirements)) — keep it so.
* `tests/148_Bash51Hazards.sh` checks the bash 5.1 floor over the non-test code.
* Lazy classes (kklass.sh "Lazy classes"; an image start registers them): a
  class may have only its stubs and `${CLASS}_parent_class` until its first
  use. New code that reads or writes a class's tables WITHOUT an instance of
  it (a builder, a lookup by class name) must load it first —
  `[[ -z ${_KKLASS_LAZY[*]+x} ]] || kk._lazy_pre CLASS` — and gets a case in
  `tests/157_LazyClasses.sh`. The call path needs nothing: an instance exists
  only after its class and every ancestor are loaded.
* Reading text: in a UTF-8 locale bash 5.1 / 5.2's `read` takes a lone UTF-8
  lead byte (a Latin-1 `é`) and the delimiter after it as one character — the
  line runs on into the next, and a here-string's last field keeps its LF
  when IFS holds no LF. Read files and command output with `mapfile`, split
  paths with word splitting under `local -; set -f`, and give a `read` of
  arbitrary text an `LC_ALL=C` prefix — but under a readonly `LC_ALL` that
  prefix prints `LC_ALL: readonly variable` on every call (and the read runs
  in the readonly locale), so branch on `[[ ${LC_ALL[@]@a} == *r* ]]` first,
  as kcl does (kcl README §1.6, RA-1). `tests/156_ReadLocale.sh` flags every
  other `read` (and every here-string / printf-fed read whose IFS lacks an LF
  or whose rc is used) unless its function is on the test's ALLOW / EALLOW
  list with the reason.
* CI: `.github/workflows/ci.yml` runs kbool's 13 rows with your PR in place of
  kklass; the checks are named `kbool / linux (debian 13)` and so on.
