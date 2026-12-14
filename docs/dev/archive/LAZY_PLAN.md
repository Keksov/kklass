# Lazy kklass classes for the image start — probe and plan

Status: CLOSED 2026-12-14. L0 (kklass 4d3f7c7), L1 (kkore 83dc6c0), L2 (kcl a628ec5), L3 bench,
default on 2026-12-12 (kbool fc202d0), L4a (kbool e55a939), option (c) (kbool f390e8d); all in
main (kbool d9c3bc3). Not planned: nt, option E, decision 3(b) (kklass image_ledger.json, open).
Decided 2026-12-10 (section 5, "Taken").
Started 2026-12-10 (owner request of 2026-12-05: "check lazy kklass classes
for the image start"; image_ledger.json, first open entry; kcl/docs/dev/fv PLAN D41).

Probe scripts and raw outputs (not in the repo): the session scratchpad `lazy/` folder
(`inv.py`, `suffix.py`, `touch.sh` + `runall.sh`, `touched.py`, `fncov.py`, `split.py`,
`compose.py`, `timeit.sh` + `matrix.sh`, `lazyrun.sh` + `lazycmp.sh`, `e2e.sh`).
Inputs: the user's cached images `fv.dlg-c014c514.img` (1 869 257 bytes, 42 632 lines) and
`fv.serve-b6157c4a.img` (1 972 980 bytes), both written 2026-12-10 by Git-bash 5.3.15.

All times are from this laptop on battery (Git-bash 5.3.15). They are used ONLY as ratios
inside one run. Every absolute figure for the ubuntu host is a projection and must be
confirmed by a CI bench row (section 6, stage L3).

## 1. The numbers

### 1.1 What the fv.dlg image body holds

| part | bytes | share of file | count |
|---|---:|---:|---|
| whole image | 1 869 257 | 100% | 42 632 lines |
| function texts | 922 169 | 49.3% | 1 361 functions |
| - of them class functions (`C.new`, `C.constructor`, `C.__decl_new_impl`, `__kkm.C.*`, `__kkc.C`) | 71 657 | 3.8% | 313 |
| - of them unit functions (fv.*, kklass, kkore) | 850 512 | 45.5% | 1 048 |
| variables | 819 712 | 43.9% | 3 087 names |
| - of them class tables (`C_*`) | 755 988 | 40.4% | 2 635 names, 13 699 lines |
| - kklass globals (`_KKLASS_*`, `KK_DECL_*`, …) | 13 761 | 0.7% | 8 429 bytes are keyed by a class |
| - unit variables (`__FV_*`, `FV_*`, …) | 49 963 | 2.7% | |
| header + kkore registration tail | rest | | |

Class tables are large because each class holds a flattened copy of everything it inherits.
Per class there are about 80 table names and 300 to 540 element lines. By table:
`instance_template` 14%, `method_body_*` 12.5% (853 scalars), then about 4-5% each for
`class_method_owner`, `method_visibility`, `method_cache`, `method_owner`, `method_abstract`,
`method_override`, `method_virtual`, `class_binds` and `class_methods`, and 7% for the
`decl_*` snapshots of the declarative DSL.

There are 33 classes. Each costs 17-30 KB of tables plus 1.5-3.5 KB of functions:

| class | functions B | tables B | table lines | class | functions B | tables B | table lines |
|---|---:|---:|---:|---|---:|---:|---:|
| TView | 3 547 | 24 204 | 511 | TDialog | 1 877 | 24 690 | 466 |
| TGroup | 2 956 | 25 497 | 508 | TButton | 2 126 | 20 508 | 393 |
| TProgram | 2 991 | 29 506 | 539 | TStaticText | 1 923 | 19 696 | 349 |
| TApplication | 2 213 | 30 142 | 511 | TFrame | 1 717 | 17 036 | 332 |
| TDlgApp | 2 037 | 26 828 | 505 | TWindow | 2 445 | 27 335 | 524 |
| TDesktop | 1 931 | 24 829 | 460 | TListViewer | 2 454 | 25 969 | 454 |
| TBackground | 1 667 | 18 268 | 322 | TListBox | 2 065 | 24 224 | 440 |
| TDlgList | 1 711 | 22 846 | 415 | TInputLine | 2 648 | 26 007 | 469 |
| TDlgGauge | 1 978 | 17 893 | 312 | other 18 classes | | | |

By unit, the function texts are: fv.views 228 KB, fv.video 116 KB, kklass.sh 83 KB,
fv.dialogs 110 KB, fv.dlg 93 KB, class functions 72 KB, fv.menus 64 KB, kklass_decl 61 KB,
fv.keyboard 37 KB, fv.app 27 KB, kklass_pascal 10 KB, fv.drivers 10 KB, others under 6 KB.
The fv.serve image adds TServeApp and 63 KB of fv.serve functions. Its structure is the same.

**Correction to the ledger.** The ledger expected lazy classes to act on both the class
tables (53% of the body time) and the function texts (37%). They act on the tables only.
Class functions are 7.8% of the function bytes. The function-text time is unit code.

### 1.2 Which classes a call touches (probe step 2)

How it was measured: a plain load (KBOOL_IMAGE=off, `kk.uses fv.dlg` or `fv.serve`) in a
probe process, then a DEBUG trap under `set -T`. The trap recorded every function that ran
(`FUNCNAME[0]`) and the class arguments of kklass's dispatchers: `kk._exec` OWNER,
`kk._invoke`, `kk._constructor_exec`, `kk._invoke_constructor`, `kk._prop_plain`,
`kk._find_method`. Then `fv.dlg.main` / `fv.serve.main` ran headless (`--fv-headless`,
`--fv-keys FILE`). No product file was edited. The needed set is the classes used plus their
ancestors.

| call | needed / 33 | instantiated | methods ran (owner) beyond those | tables only (constructor chain, method lookup) | parents only | class bytes | functions that ran (bytes) |
|---|---:|---|---|---|---|---:|---:|
| fvdlg --msgbox | 12 | TDlgApp TDesktop TBackground TDialog TFrame TStaticText TButton | TApplication TProgram TView | TGroup TWindow | none | 38% | 23% |
| fvdlg --inputbox | 13 | msgbox's + TInputLine | same | TGroup TWindow | none | 42% | 26% |
| fvdlg --menu | 15 | msgbox's + TDlgList | + TListBox | TGroup TWindow TListViewer | none | 48% | 27% |
| fvdlg --gauge | 12 | as msgbox, TDlgGauge instead of TButton | same | TGroup TWindow | none | 38% | 20% |
| fvdlg --checklist | 15 | as menu | as menu | as menu | none | 48% | 28% |
| fvserve hello | 7 / 34 | TServeApp TDesktop TBackground | TApplication TProgram TView | TGroup | none | 23% | 10% |
| fvserve hello + dlg msgbox | 12 / 34 | + TDialog TFrame TStaticText TButton | same | TGroup TWindow | none | 37% | 23% |

Never touched by these calls (21 of 33): the menus (TMenuView/Bar/Box/Popup, TStatusLine),
TScrollBar, TCluster/TCheckBoxes/TRadioButtons, TLabel, TParamText, the history classes,
TDlgText/TDlgTitle and TListBox/TListViewer (outside menu/checklist). The fvdlg checklist
uses TDlgList, not TCheckBoxes.

Per source file, the share of function bytes that ran in msgbox:
fv.views 32%, fv.video 26%, fv.dialogs 19%, fv.dlg 47%, fv.app 38%, kklass.sh 11%, and 0%
for kklass_decl, kklass_pascal, fv.menus, fv.histlist, fv.mouse and fv.unicode (side note,
section 3 E).

### 1.3 What a first-use load costs (probe step 3)

The image was split into per-class chunks: the class's functions, its tables and its keys in
kklass's global tables. The rest is everything else. Each mode is timed as the in-process
`source` time in a fresh bash after `source kbool.sh`, interleaved, as a median of 5-11
processes. The laptop is noisy (±10%).

| what | ms (laptop) | vs whole |
|---|---:|---:|
| whole image body (today's start, without hooks) | 98-108 (median of 11: 102.8) | 100% |
| rest = the image without any class chunk | 48-54 | ~50% |
| 1 class (TView), from its own file / eval of a string | 2.2-2.7 / 1.8-2.3 | |
| 5 classes (TButton TStaticText TFrame TDialog TWindow) file / eval | 8.8-9.7 / 8.1-9.9 | |
| 12 classes (msgbox's set) file / eval | 25-31 / 20-25 | |
| all 33 classes file / eval | 60-80 / 46-66 | |
| carrying all 33 chunks as string variables (assign only, no eval) | 23-25 | |
| 33 separate class files after rest (eager, file per class) | 116-126 | ~117% (about 0.3-0.6 ms per extra `source` of a file on Git-bash) |

Composite starts for msgbox, median of 11:

| start (body only) | ms | vs whole |
|---|---:|---:|
| A today: whole image | 102.8 | 100% |
| B compound arrays (classes eager, every class array as one assignment) | 92.8 | 90% |
| floor: rest + only the 12 needed classes inline (the best any lazy form can do) | 67.8-69.2 | 66-67% |
| C lazy, side files: rest + 7 app classes inline; then 5 class files at first use | 69.0-71.0 (start alone 57.6) | 67-69% |
| D lazy, strings in the image: rest + 7 app classes inline + 26 classes carried as strings; then 5 evals | 76.7-78.3 (start alone 65.3) | 75-76% |
| D' chunks after a `return` in the image, read by `mapfile -s` at first use | 9 000+ | rejected: bash has no seek, and `mapfile -s` over ~27k lines takes ~1.8 s per class on Git-bash |

The compound form inside the lazy chunks made no measurable difference here (within the
noise). The form matters: `declare -gA N=([k]=v …)` was SLOWER than element lines (77.9 vs
69.4 ms for all classes). The bench's form, `declare -gA N=()` followed by `N=(…)`, was
faster (60.0 ms). Use the bench's form.

**End-to-end prototype (D).** `lazyrun.sh` sources the image text without the 26 classes,
with those classes carried as strings, and defines three stubs per lazy class (`C.new`,
`C.constructor`, `C.__decl_new_impl`). A stub evaluates the class, ancestors first, and calls
the real function again. Seven fvdlg calls were run under plain / whole / lazy: msgbox,
inputbox, menu, gauge, checklist, yesno, radiolist. All three loads gave **byte-identical**
rc, stdout, stderr and frames (`--fv-out`). The lazy runs loaded exactly the classes in
table 1.2 that are not part of the app set. Wall time of a whole headless msgbox process,
lower mode of 11 runs: whole ~295-312 ms, lazy ~263-282 ms, so about 30 ms saved on the
laptop.

### 1.4 Projection to the ubuntu host (CI to confirm)

Today on the ubuntu host (run 47495716020): hit 117.7 ms, of which the body is 84.3 ms. The
laptop ratios above are applied to the body:

| call | A today | B compound | D lazy strings | C lazy files |
|---|---:|---:|---:|---:|
| fvdlg --msgbox | 117.7 | ~110 (ledger, measured: −7.8 ms) | ~97 (−21) | ~91 (−27) |
| fvdlg --menu / --checklist (+3 classes) | 117.7 | ~110 | ~101 | ~95 |
| fvserve hello (7 classes) | (fvserve hit) | −8 | −30 | −37 |

Per-file overhead is smaller on Linux than on Git-bash, which favours C there. The CI rows
must say how large that effect is. C and D can be combined with B for the classes that are
loaded.

## 2. Correctness hazards (probe step 4)

Line numbers are from the working tree of 2026-12-10. Another worker is editing kklass/
(R2-K), so the lines may shift. **kklass_autoload.sh is not a lazy mechanism.**
`autoloadClasses` compiles a .kk/.kkp file into a .ckk cache when it is stale and sources the
cache whole. Nothing happens on first use. kklass's "lazy" means lazy property init per
instance (`kk._prop_lazy`, kklass.sh:1560). The .ckk per-class block is a ready unit of
per-class text that could be reused: `kk._ckk_class CLASS SITE; then <dump>; kk._ckk_built`
(kklass.sh:730-751).

The main danger is that most readers default silently when a class's tables are missing.

| # | hazard | where | effect if the class is not loaded | needed |
|---|---|---|---|---|
| H1 | the constructor chain reads the parent's body by name | `kk._invoke_constructor` kklass.sh:1483 (`${!C_constructor_body:-}`); `kk._constructor_exec` 2082 | the parent constructor is SILENTLY skipped | ancestors load with the class (prototype does) |
| H2 | method dispatch by OWNER | `kk._exec` 1938 (`$3_method_body_$2`), `kk._find_method` 1963 (parent walk), `kk._call` 1989, `kk._parent` 2033 / `kk._parent_find` | "Method not found" or a wrong parent | OWNER is always the instance class or an ancestor: loading ancestors first covers it |
| H3 | visibility gate defaults | `kk._prop_plain` 1516, `kk._exec`, `kk._warn_visibility` 1405 (`${C}_has_nonpublic:-1`, missing table = allowed) | silent full check, then allowed | covered by H1/H2 (an instance means its class is loaded) |
| H4 | a subclass built at run time copies the parent's tables | `kk._build_class_runtime` 2431-2512 (`declare -p` guarded: a missing parent table is SKIPPED); rebuild test 2686; kklass_decl.sh `declareClass` 1152, `kk.decl._parent_of` 744, the inherited rewrite at 805-825; kklass_pascal.sh 299-306 (inherited constructor), 330-336 (destructor), 364-375 (`_ancestor_has_method`) | a subclass of a lazy TDialog would be built SILENTLY without inherited methods or constructor | one hook: load the parent chain at `declareClass` / `kk._build_class_runtime` entry |
| H5 | type checks without an instance | `kk.isAbstract` 1383 (`declare -p C_class_methods`, otherwise rc 2 "not a class"); `kk.derivesFrom` / `kk._class_derives_from` 1331 (walks `C_parent_class`); the generated `.new` abstract test kklass_decl.sh:1027 (`:-0`) | wrong answers | keep `C_parent_class` scalars eager (33 lines), add a load hook in `kk.isAbstract`; `.new` is a stub, so the class loads before the test |
| H6 | defineMethod on a lazy class | `_defineMethodType` 2990-3090: tables of C; the warning loop over `_KKLASS_CLASS_SOURCE` 3080 reads `${sub}_parent_class` | the method is added to tables that a later load overwrites | load C first; lazy descendants keep their image copy, which is kklass's documented "built earlier" rule (decision 5) |
| H7 | registries that must stay eager | `_KKLASS_TAKEN` (taken names: `T.new TButton` must stay refused), `_KKLASS_CLASS_SITE` / `_SOURCE` (duplicate-class guard, kk.class, defineMethod's walk), `_KKLASS_GEN` | an imposter could re-declare a lazy class, or an instance could take a class name | keep every kklass global eager (they are 14 KB) |
| H8 | forget, then rebuild | `kk._unit_forget_class` 543, `kk.class --forget` 559; kimage.sh:3066 (undo forgets `__kk_img_classes`) | the pending lazy text of the OLD class could be evaluated over a rebuilt class | drop the lazy entry in `kk._unit_forget_class` |
| H9 | serialization by class name | kklass_serializable.sh:581 (`declare -F C.new`), 622 (`C.new`) | none: the stub exists and triggers the load | — |
| H10 | fv by-name tables | fv reads `${!inst_class}_class_method_owner[...]` (fv.views.sh:826-828, 3595, 3712, …; fv.dialogs 609, 2812; fv.menus; fv.app); `__FV_VW_IMPL` / `__FV_VW_QGRP` are unit variables filled by `_register` at load (eager) | none: always through an instance | — (the prototype proves it for 7 widgets) |
| H11 | `declare -F` / `compgen` lookups | `kk._body_fns_for … missing` 1738 (via `kk._binds_repair` 1902 when `C_class_binds[0]` is empty) | runs only for a loaded instance class | — |
| H12 | the image writer: the simulated start compares the full state with the load | kimage.sh step 4 (`kk._img__chainsim`, the dump) | lazy stubs and string variables are not the load's state | the simulation force-loads every lazy class before the compare and skips the lazy registry |
| H13 | chained images on top of a P with lazy classes | kimage.sh steps 3-4: the base list, the delta | the writer's load may lazy-load P's TDialog, which then lands in the delta. An eager subclass in the chained image whose ancestor is lazy hits H2 | the writer force-loads P's lazy classes before its snapshot; rule: an eager class has eager ancestors, and a lazy class loads its ancestors |
| H14 | the clash check (`#V` names) | kimghit.sh `kk._image__clash` 1150 | names of a lazy class could be checked at start (as today) or at load | decision 3 |
| H15 | subshells | any `$( )` that triggers a load | the load is lost on return, and the parent's string or file is still there, so it loads again | idempotent loader keyed by a done-flag; with C the file may be pruned or replaced by then (H16) |
| H16 | C only: side files | prune, `--forget`, a newer image written over the same name during a long fvserve session, trust checks (owner, symlink, permissions as for the image) | a missing or foreign chunk mid-run cannot fall back to a plain load | nonce-named chunk files, prune keeps them as long as the image, refuse on a mismatch (the run fails at that `.new`) |
| H17 | caller options | `set -e`, `set -u`, nocasematch, a readonly LC_ALL in the caller | a failing line kills the run; name compares fold case | loader: `local -; set +e`, an end mark per chunk, `[ = ]` compares or `kk.decl._ncm_off` |
| H18 | settings hooks | every `*._settings` of the closure | — | checked: no hook reads class tables |

## 3. Options

All options keep today's behaviour: same classes, same instances, same rc and output. Each
example is msgbox on the ubuntu host, projected (CI to confirm).

**A. Do nothing.** Example: `fvdlg --msgbox` loads all 33 classes at every start, hit about
118 ms. No risk, no work.

**B. Compound arrays (the ledger's alternative).** The image writer folds every class array
into `declare -gA N=()` plus `N=(…)`. Per-element lines are kept for CR values and non-plain
keys, as tools/bench/imgbody.sh already does. Example: msgbox still loads 33 classes,
118 → ~110 ms (the ledger measured −7.8 ms for the classes on the ubuntu host). Image format:
the variables part only. Risk: low (the bench already proves equality of the dump on 11
rows). Size: kimage.sh `kk._img__vals` plus kkore tests, about 100-200 lines.

**C. Lazy classes, chunks in side files.** The writer puts each class's functions and tables
(except `C_parent_class` and the kklass globals) into its own file next to the image,
nonce-named. The image keeps stubs `C.new` / `C.constructor` / `C.__decl_new_impl`, the
parent scalars and the registry. A stub loads the class, ancestors first. Hooks are added in
`declareClass` / `kk._build_class_runtime`, `kk.isAbstract`, `_defineMethodType` and
`kk._unit_forget_class`. Example: msgbox loads 12 of 33 classes, 118 → ~91 ms. fvserve hello
loads 7. Format: v2 (image plus a chunk folder). Risk: H1-H17, especially H16 (file
management, a long fvserve session that outlives its image, about 0.5 ms per file open on
the Windows runtimes). Size: about 600-1000 lines over kimage.sh, kimghit.sh, kklass.sh and
kklass_decl.sh, plus tests.

**D. Lazy classes, chunks carried in the image as strings (recommended).** As C, but each
lazy class rides inside the image as one string variable `__kk_lz_C`. Its eval happens at the
first stub call, then the string is unset. Nothing else is read later, so H16 disappears: a
replaced or pruned image cannot break a running process. Carrying the text costs about a
third of loading it. Example: msgbox loads 12 of 33 classes (the other 21 are only scanned
as strings), 118 → ~97 ms; menu ~101 ms; fvserve hello about −30 ms. Format: v2 in one file.
Risk: H1-H15 and H17 (H16 is gone). The prototype passed 7 widgets byte for byte. Size:
about 300-500 lines plus tests.

**B+D (later stage).** Compound form inside the chunks and the eager rest. The extra gain is
small (0-3 ms) and not shown above the noise on the laptop.

**E (side note, not a class option).** Function texts are 37% of the body. Only 20-28% of
their bytes run in a call, and 0% of kklass_decl, kklass_pascal and fv.menus. The 14% of the
function bytes that only build classes (kklass_decl, kklass_pascal, most of kklass.sh) could
ride as strings too and load when a class is built at run time. This is a separate probe if
wanted. After D, it is the largest remaining piece of the body.

## 4. Stages of option D (if chosen)

Every stage follows the usual flow: worker, then review, critic where marked, targeted tests
locally, the full gate on CI (16 rows), then commit. Timings come only from the perf branch
bench.

- **L0 kklass loader (critic).** `kk._lazy_reg CLASS PARENT` and `kk._lazy_need CLASS`
  (ancestors first, `local -; set +e`, eval, end-mark check, unset the string, done-flag),
  plus the stub text. Hooks: H4 (`declareClass`, `kk._build_class_runtime`), H5
  (`kk.isAbstract`), H6 (`_defineMethodType`), H8 (`kk._unit_forget_class`). No image change
  yet. Tests (kklass/tests): stub trigger and re-call with args and rc; ancestors first;
  `set -e` / `set -u` / nocasematch callers; a load in a subshell and again in the parent;
  forget then rebuild; isAbstract and derivesFrom on a lazy class; a subclass of a lazy
  parent (pascal and defineClass); defineMethod on a lazy class; loadObjects of a lazy class.
- **L1 image writer and start (critic).** Format v2 behind `KBOOL_IMAGE_LAZY=on|off`
  (decision 4). Lazy chunks, stubs, the eager set (decision 2), parent scalars and kklass
  globals eager. The simulated start force-loads before the compare (H12). Chained rules
  (H13). Undo lists. The clash check as decided (H14). Tests (kkore): start / undo / damaged
  image / chain with lazy classes; a v1 image pruned or ignored after the upgrade.
- **L2 kcl.** The prototype's compare as a test: every fv.dlg widget and the fv.serve dlg
  under lazy on / off, with byte-identical frames, rc and output. fv.dlg 013_Image and
  fv.serve tests under both settings. The eager hints if decision 2 asks for them.
- **L3 bench (perf branch).** New img-body rows `image.body.lazy` (the start alone) and
  `image.body.lazy.msgbox` (the start plus the 5 msgbox classes), next to
  `image.body.whole`. The image suite rows `image.hit.fvdlg` and `image.check` with
  KBOOL_IMAGE_LAZY on and off interleaved; the fvdlg suite `dlg1.proc.msgbox.image`; ci.conf
  `SUITES="image fvdlg"`. Targets as ratios in one run: hit(lazy) / hit(eager) ≤ 0.85 on the
  ubuntu host row (the projection is about 0.82), and no Windows row slower than eager.
- **L4 (optional).** B inside the chunks and the eager part (the bench's compound form, not
  `declare -gA N=(…)`). Then E as its own probe.

## 5. Decisions for the owner

**Taken 2026-12-10 (owner: "Да, D по рекомендациям"):** 1 option D (B inside it later, L4);
2 (c) eager classes declared per unit (`kk.lazy --eager …`); 3 (a) the clash check at the start,
as today ((b) a later question); 4 `KBOOL_IMAGE_LAZY=on|off`, default on once CI is green;
5 accept: lazy descendants count as built earlier; 6 a v2 image format (v1 ignored, pruned).

1. **Option.** A / B / C / D / B then D. Example: "fvdlg --msgbox, today 33 classes loaded,
   ~118 ms; D: 12 classes loaded, ~97 ms; C: 12, ~91 ms but with chunk files that a long
   fvserve session can lose; B: 33, ~110 ms" (CI to confirm). Recommended: D, and B later
   inside it.
2. **Which classes stay eager.** (a) none: every class is lazy (simplest, about +1/3 of the
   carry cost for the always-used 5-7 classes, ~3-5 ms on the laptop); (b) the app base by a
   rule: the request's ancestors of its application class (TView, TGroup, TProgram,
   TApplication, TDlgApp / TServeApp); (c) declared per unit, for example a line
   `kk.lazy --eager TDlgApp TDesktop TBackground` in fv.dlg.sh. Example: with (b), fvdlg
   --msgbox evaluates 5 classes after the start and fvserve hello evaluates 2 (TDesktop,
   TBackground). Recommended: (c), which is explicit and testable, or (b).
3. **The clash check for lazy names.** (a) at the start, as today: no change, no saving
   there; (b) at the first load: image.check gets ~2/3 fewer names (an open ledger item, maybe
   3-5 ms laptop), but a clash then fails at the first `.new` instead of falling back to a
   plain load. Recommended: (a) now, (b) as a later question.
4. **The switch.** `KBOOL_IMAGE_LAZY=on|off`, with the default on once CI is green (an
   invalid value means the default plus a debug line, like the other image flags). Example:
   `KBOOL_IMAGE_LAZY=off fvdlg …` gives today's eager image under another file name.
5. **defineMethod and lazy descendants.** kklass's documented rule is that subclasses built
   earlier keep their copy. Lazy descendants count as built earlier (they are in the image),
   so a later load does not see the new method, and the existing warning still names them.
   Accept, or load the whole subtree at defineMethod (rare path, ~2 ms per class).
6. **Format version.** A v2 image (v1 images ignored and pruned), or v1 plus an optional
   section. Recommended: v2, which is clearer for the undo and the base check.

## 6. What needs a CI bench

All ms values in sections 1.3, 1.4 and 3: the ubuntu-host hit with lazy on/off, the body
parts (`image.body.lazy`, `.lazy.msgbox`), image.check (decision 3), per-file overhead on
Linux / macOS / FreeBSD (only for C), and the Windows rows as ratios. The structural numbers
(bytes, lines, classes, touched sets, identical frames) are exact and need no bench.

## 7. Results

### 7.1 L0 — the kklass loader (worker 2026-12-10; critic fixes done, not committed)

Worked in a private worktree (scratchpad `lz/`: kklass, ktests, kkore worktrees at HEAD, a
copy of kbool.sh). Patch: scratchpad `lz/l0.patch` (staged in `lz/kklass`), 6 files,
+1330 / -8: kklass.sh +336/-5, kklass_decl.sh +17, kklass_serializable.sh +6/-3,
CHANGELOG.md +38, CONTRIBUTING.md +7, tests/157_LazyClasses.sh (new, 926 lines, mode 755).

**Where.** In kklass.sh, a section "Lazy classes" after the class registry (kk.class /
kk._class_instances), not a new file: the registries it extends live there, the hooks are in
kklass.sh and kklass_decl.sh, and a separately sourced file would need its own unit / image
file plumbing (the image key's file list, the stale check) for ~250 lines.

**API** (all fork-free; kklass.sh line numbers of the worktree):
- `kk._lazy_reg CLASS PARENT TEXT_VAR [STUB...]` (721): validates (rc 2 + kk.debug), refuses
  a built or already lazy class (rc 1), sets `${CLASS}_parent_class` (H5), records extglob /
  expand_aliases, defines the stubs `CLASS.NAME() { kk._lazy_load CLASS || return;
  CLASS.NAME "$@"; }` (default NAMEs: new constructor __decl_new_impl).
- `kk._lazy_need CLASS` (782): `local -; set +euaxv`, nocasematch off, the recorded parse
  options; the parent first (a loop fails; an eager parent, rc 2, must have its method
  table); the end mark `__kk_lz_end=CLASS` checked in the text (a cut text is never
  evaluated), the stubs removed, one eval, the mark checked as executed; then the text
  variable and the entry unset, `_KKLASS_LAZY_DONE[CLASS]=1`. rc 0 / 1 (failed: stubs back,
  `${CLASS}_class_methods` unset, every later use fails the same way; a failed ancestor leaves
  the class registered) / 2 (not lazy).
- `kk._lazy_load` (862, the stubs: one stderr line with the reason on a failure; a stub called
  for a class loaded already fails instead of recursing), `kk._lazy_pre CLASS...` (881, the
  hooks), `kk._lazy_drop` (891), `kk._lazy_stubs` / `kk._lazy_unstub`.
- State: `_KKLASS_LAZY[CLASS]` = `p|l|f<US>PARENT<US>OPTS<US>TEXT_VAR<US>STUBS` while not
  loaded; `_KKLASS_LAZY_DONE[CLASS]=1` once loaded; both created with the other kklass tables
  in `kk._class_tables` (105). Once every lazy class is loaded `_KKLASS_LAZY` is empty and the
  hooks' guard goes quiet.
- The text format (what L1 emits; kklass.sh "Lazy classes" states it): every variable through
  `declare -g` (a caller's `local` of a table's name is skipped) — a scalar `declare
  -g<attrs> N=%q`, an array one statement `declare -g<attrs> N=([%q]=%q ...)`, an unset one
  `declare -g<attrs> N`; only an array with a CR in a key or value as `declare -g<attrs> N=()`
  + `N[%q]=%q` lines (Git-bash 5.3 drops the CR in a compound assignment; probed: an expanded
  variable's CR too; Cygwin 5.2 keeps it), the one case a caller's local can still take. The
  class's functions in the `declare -f` form, no `local` / `return`, last line the end mark;
  no parent scalar, no kklass registry. The test helper `lz_make` writes exactly this, with
  kk._fn_text + kk._fn_text_cr.

**Hooks.** declareClass (kklass_decl.sh 1167: the class itself, before the sink / verdict;
1213: the parent chain after the verdict — one that cannot be loaded refuses the class like a
Duplicate identifier: poisoned, block swallowed, unit tainted); kk._build_class_runtime
(kklass.sh 2699-2700: the class and the parent, rc 1 + message when the parent fails);
kk.isAbstract (1702, silent); _defineMethodType (3342, inside the "does not exist" miss);
addSerializable (kklass_serializable.sh 85, likewise); kk.class --forget (588: loads a class
not loaded yet, state p, then forgets; a failed one is dropped as it is); kk._unit_forget_class
(552: drops, the done-flag too); kk._ckk_class (1046: drops before a cache's dump);
kk._ckk_built (1060: loads the lazy parent chain of a dumped class; when it cannot, the class's
method table and `.new` are unset and it is not registered). All on the miss path or the build
path; one `[[ -z ${_KKLASS_LAZY[*]+x} ]]` test when no lazy class is pending.

**Call path unchanged.** None of kk._exec, kk._invoke, kk._call, kk._find_method, kk._parent,
kk._parent_find, kk._constructor_exec, kk._invoke_constructor, the kk._prop_* accessors,
kk._new_define (the CLASS.new template), kk._delete, kk._method_wrapper_text, kk._body_fn,
kk._binds_repair, kk._class_static_api, kk._warn_visibility is in the diff; their `declare -f`
texts and a generated CLASS.new / .constructor are byte-identical before and after (23
functions compared). No fork added; test 145 (fork-free build) passes.

**Hazards.** H1, H2, H3: no hook needed, confirmed — the ancestors load with the class, and
`P.constructor` inside a constructor chain is real once the child is loaded (157 §1). H4: done
(Pascal, defineClass, raw; §7). H5: kk.isAbstract hooked; kk.derivesFrom needs nothing (§6).
H6: done; lazy descendants keep their copy and the warning names them (§8). H7: unchanged.
H8: done (§5). H9: confirmed, no hook (loadObjects via the stub, §9). H10: not testable in
kklass (L2). H11: confirmed (only for a loaded instance class). H15: §4. H17: done, plus two
cases the plan did not list (below).

**Plan corrections (found in L0).**
- H19 (new) addSerializable reads `${C}_class_properties` without an instance: hooked (§9).
- H20 (new) static members: the three stubs do not cover a static method or a static property
  accessor (`C.M`, `C.P`) as the first use ("command not found"). `kk._lazy_reg` takes the stub
  NAMEs; L1 must pass every public `C.*` function of the class (157 §1 starts with `TLeaf.sm`).
- H21 (new) a re-declaration of a lazy class itself (a re-sourced unit: the same-site WARNING,
  the Pascal sink restoring the static API from the tables, the redefinition snapshot, the
  `X_decl_refused` poison that a later load would overwrite): declareClass /
  kk._build_class_runtime load the class itself first, not only its parent.
- H22 (new) a compiled cache's dump over a lazy class: kk._ckk_class drops the lazy state
  first (the dump is a whole class; a stale `__decl_new_impl` stub would remain otherwise).
- H17 additions: `set -a` (a load would export every table: the loader runs `set +a`), and the
  parse options — a body with extglob syntax does not parse when the caller turned extglob off
  after the start (the loader restores the registration's extglob / expand_aliases, §11).
- H8 nuance: `kk.class --forget` (the public verb, "the class keeps working until its rebuild")
  loads a lazy class first; `kk.unit --forget` / the image undo drop it without a load (the
  class is gone until its rebuild, unlike an eager forgotten class: cheaper, and the undo
  unsets everything anyway).
- Not detected: a command of the text that fails WITHOUT stopping the eval (`declare -g` or an
  element line on a readonly variable of the class's name: probed on 5.2 / 5.3, the eval goes
  on). The start-time clash check (decision 3a) must cover the lazy classes' names.

**Tests.** kklass/tests/157_LazyClasses.sh, 28 checks: §0 byte-compare of every class
variable (`declare -p`), class function (`declare -f`) and the registries after
kk._lazy_need vs the eager build (5 classes + one with a CR in a body); §1 stubs (static
first use, rc 6 / 5 / 3 / 4 passed through, constructor chain, default stubs, TPt); §2
ancestors first; §3 set -eua + nocasematch + readonly LC_ALL; §4 subshell then parent; §5
kk.class --forget, kk.unit --forget + rebuild; §6 isAbstract / derivesFrom; §7 subclasses via
Pascal, raw, defineClass (state cksum equal); §8 defineMethod; §9 loadObjects, addSerializable;
§10 damaged texts (no end mark, a syntax error inside, a parent loop); §11 extglob; §12
kk._lazy_reg; §13-§19 the critic's cases (below). The pair scenarios run eager and lazy in
fresh bashes and must give the same stdout, stderr and rc; the failure cases run lazy only.

**Suite** (after the critic fixes). Git-bash 5.3: kklass 1-157 in five parts, all pass (1083
checks). Cygwin 5.2.21: four parts, all pass (1083 checks). ShellCheck 0.11.0 with the guard's BASE list (4 files) and
STRICT list (kklass*.sh): clean. 156_ReadLocale passes (no read added). kkore and kcl suites
not run (L0 touches kklass only; `_KKLASS_LAZY` is one more kklass global in an image's
dump: the CI gate covers it).

**Critic fixes (2026-12-10, after the L0 critic review).**
- F1 (important) an eager parent that is no class (a lazy TMid dropped by `kk.unit --forget`,
  then `TLeaf.new`): kk._lazy_need took the parent's rc 2 as success and built a half class.
  Now rc 2 needs `${P}_class_methods`, else the load fails with "its parent P is not a class
  (forgotten?)" and the class stays registered (p). kk._lazy_load prints the reason the load
  gave (kk._lazy_need writes it into kk._lazy_load's local `__kk_lz_msg`), not a generic
  "damaged". 157 §13.
- F2 (important) a compiled cache's class with a lazy parent (TP lazy, TC from a cache):
  kk._ckk_built loads the parent chain; when it cannot be loaded, TC's method table and
  `TC.new` are unset (no subclass takes it: endImplementation checks `P.new`) and TC is not
  registered. 157 §14.1, §14.2. Note: a cache that dumps both a lazy-without-site TP and its
  child TC, child first (the compiler's order), loads TP's old text at TC's kk._ckk_built and
  then replaces it by TP's dump (H22 drop): the dump wins, residue of the old text (names the
  dump does not define) may stay. Not reachable from an image start as planned (a class comes
  from the image or from a cache); recorded for L1.
- M3 tests that kill the critic's surviving mutants: m01 (declareClass self-load) by §15.1 (a
  lazy Pascal + defineClass file sourced again: static `TQ.Inc` state as eagerly); m09
  (kk._ckk_class drop) by §14.3 (a TP-only cache over a lazy TP without a site, then a
  subclass: the old text is never evaluated); m15 (failed load unsets the method table) by
  §16.1 (damage after the tables: isAbstract rc 2, defineMethod refused, forget + rebuild);
  m10b (`set +e` in the loader) by §17.1 (direct kk._lazy_need under set -e, eager parent).
  Each case fails on its mutant (critic_l0/mut2.sh, mut2.log), and also on a revert of F1
  (§13.1), F2 (§14.1, §14.2), M4 (§18.1) and the forget nit (§16.1); the `declare -g` text
  format by §19.1 (element lines for every array fail it).
- M4 a stub that outlives the load (a text that defines its own stub again, e.g. a dump of a
  class not loaded) recursed to FUNCNEST: kk._lazy_load now fails ("it is loaded already, yet
  one of its stubs was called") when the class is in `_KKLASS_LAZY_DONE`. 157 §18.1.
- M5 dynamic scope: element lines assigned to a caller's `local -A TBase_method_owner`; the
  text format is now `declare -g` statements (above), the helper emits them. 157 §19.1. Cost
  for L3: plan §1.3 measured, for all 33 fv classes on the laptop, the one-statement `declare
  -gA N=([k]=v ...)` form at 77.9 ms, element lines at 69.4 ms and the bench's `declare -gA
  N=()` + `N=(...)` at 60.0 ms. The bench's form (the plan's pick) and element lines both
  assign through the caller's scope (§19.1 fails with them); the shadow-proof form costs about
  +0.26 ms per class load vs element lines and +0.54 ms vs the bench's form (a msgbox start
  loads 5 classes: about +1.3 / +2.7 ms). L3 measures it on CI (perf branch) and decides; L0's
  contract is the `declare -g` form.
- Nits: `set +euaxv` (a caller's xtrace / verbose would trace the whole text); kk.class
  --forget loads only a class in state p; the defineMethod / addSerializable hooks inside one
  `if ! declare -p` miss; a loaded class's entry is unset and `_KKLASS_LAZY_DONE` marks it
  (rc 2 stays "not lazy"; the drop clears both); kklass.sh documents the residue of a failed
  eval (cleared by forget + rebuild) and the `kk.unit --forget` difference (supervisor: keep
  the drop); the CHANGELOG no longer claims "never a half-built class".

**L1 answers (decided 2026-12-10, no code yet).**
1. Stubs: every `C.*` function the text defines except the `C.__static_*` bodies — new,
   constructor, `__decl_new_impl` when present, and every static dispatcher / accessor,
   inherited ones included. The writer asserts that each stub name is defined by its text and
   that no text contains a stub (`kk._lazy_load` in a body: M4's case).
2. Emit the registration directly in the image (stub lines, the `_KKLASS_LAZY` entry, the
   parent scalar), generated by one kklass function so the entry format lives in one place; a
   kkore test checks that the emitted state equals what kk._lazy_reg makes.
3. Agreed: the writer's dump skips `_KKLASS_LAZY` / `_KKLASS_LAZY_DONE`, the simulated start
   force-loads (H12).
4. No `_KKLASS_GEN` bump on a load. A chained writer (an image built over a parent image)
   force-loads P's lazy classes first.
5. The start-time clash check covers the lazy table names, the `__kk_lz_*` variables and the
   stub names.
6. `declare -g` forms in the lazy chunks (the format above).
7. Keep the drop in `kk.unit --forget` and the image undo.

### 7.2 L1 — the image writer and start (worker 2026-12-11; not reviewed, not committed)

Worked in private worktrees (scratchpad `l1/`: kkore, kklass, ktests, kcl at HEAD, copies of
kbool.sh and bin/). Patches (staged in the worktrees): scratchpad `l1/l1_kkore.patch`, 9 files,
+960 / -53 (kimage.sh +440, kimghit.sh +75, kuse.sh +86, README +41, CHANGELOG +34,
tests/image_fixture.sh +114, unit_fixture.sh +1, new tests 032 (107 lines) and 033 (114),
mode 755); `l1/l1_kklass.patch`, 2 files, +68 / -6 (kklass.sh +65: kk._lazy_entry,
kk._lazy_stubtext, kk._lazy_regtext; kk._lazy_reg uses the first two; CHANGELOG +9).

**Format v2** (kimage.sh doc block after v1's). v1 plus: line 1 `# kbool image v2 N P V`; the
key starts `kbool image v2` (another file than v1, both valid side by side); l3 gains
`__kk_img_lzf=…` (the stub names, US-joined, for the clash check); `#V` also names the text
variables; after the readonly flags, per lazy class:
`declare -g __kk_lz_C='<declare -g forms of C's variables; C's functions; __kk_lz_end=C>'`,
then what kk._lazy_regtext emits: `declare -g C_parent_class=P`, one stub per `C.*` function
but the `C.__static_*` bodies, `_KKLASS_LAZY[C]=$'p\037P\037\037__kk_lz_C\037STUBS'`. A new
base entry kind `l<US>C<US><US>=<US>` (chained): load P's lazy class C at the start.

**Writer** (kimage.sh `kk._img__lazy` 2852): candidates are this call's classes with a method
table; variables go to the longest class-name prefix; eager seeds: a live instance, n/r/x
attributes or -R, a non-plain assoc key, a redefined function (chained), no stub, a name in
`__KK_UNIT_EAGER`; then the ancestor closure (Q1); the text is asserted (no `kk._lazy_load`
inside, every stub defined, no raw CR on a CR-dropping parser). Q2: the registration comes
from kk._lazy_regtext, and 032 compares it with what kk._lazy_reg makes. Q3/H12: the simulated
start (`kk._img__sim` 2537) and the kid simulation (`kk._img__kidsim` 1253) load every lazy
class before the compare; `_KKLASS_LAZY`, `_KKLASS_LAZY_DONE`, `__kk_lz_*` are not compared.
Q4/H13: a chained writer loads P's lazy classes first (`kk._img__before2` 1976); an eager
class over a lazy class of P gets an `l` base entry. Q7: the undo drops lazy classes through
L0's kk._unit_forget_class, nothing is loaded (032 checks with a kk._lazy_need wrapper).

**Start** (kimghit.sh): `KBOOL_IMAGE_LAZY` read in kk._image_prep (213; invalid = off + a
debug line); off over P with pending lazy classes is a plain kk.uses (232, inside the chained
branch, no cost unchained); the `l` arm in the base check (kk._image__fits 1170); the clash
check (Q5, kk._image__clash 1213) runs `declare -F -- $__kk_img_lzf "#F"` in the same group,
plus the fallback loop. The off hit path pays the setting case and that one `declare -F`.

**Eager directive** (kuse.sh `kk.lazy` 1105): `kk.lazy --eager CLASS...`, only inside a unit's
load, recorded in `__KK_UNIT_EAGER[UNIT]` (no repeats), dropped with the unit; rc 2 printed
outside a load or in a subshell, a usage error taints the unit.

**Off = unchanged.** With the old kklass, kkore's new code writes byte-identical v1 images
for the probe units (unchained and chained; nonce, wtime and stime normalized); with the new
kklass the only diff is kklass's three new function texts.

**Tests.** kkore 032 (13) and 033 (14), both pass on Git-bash 5.3 and Cygwin 5.2. Full
kkore suite on both: all pass except 015/020 in the worktree layout (no root README /
CHANGELOG there; they pass with copies) and one 029 timing flake on Git-bash under load
(passes on rerun). kklass 157 and the full kklass suite pass on both. ShellCheck (CI lists,
STRICT + BASE) clean on the changed files. 030's read lint caught one plain `read` in
kk._img__kidsim (now `read -N 32`).

**Sanity ratio** (laptop, Git-bash, 15 rounds interleaved, medians, not a gate): fv.dlg image
start off 145 ms, on 104 ms (0.71); start plus the msgbox classes (5 + 2 ancestors loaded)
off 147, on 126 (0.86). fv.dlg: 33 of 33 classes lazy (no eager hints yet); the v2 image is
1.64 MB vs 1.90 MB; writer +~3 s (the simulation loads all 33).

**Open for L2 and later.**
1. Pre-existing (v1 too): kklass's `__KK_SITE_Z0` / `__KK_SITE_Z0P` live in kkore's `__KK_*`
   namespace; a chained write after a start whose writer had another `$0` is refused ("the
   load changed a kkore table other than the unit registry").
2. Pre-existing: after an image start kklass's functions have BASH_SOURCE = the image file, so
   kk._class_site records image positions for a class built plainly later; a later chained
   writer over that P fails ("simulated image start differs: V:_KKLASS_CLASS_SITE[...]").
3. Pre-existing: a start leaves `RESULT` unset (`__KK_IMG_SKIP`); kk._invoke reads `$RESULT`, so
   the first call under `set -u` fails.
4. The clash check costs one `declare -F` over all stub names (fv.dlg: hundreds) — decision 3(b)
   would move it to the first load.
5. The `declare -g` one-statement forms cost more per load than the bench's form (§7.1, L3).
6. Limit: a unit variable `C_*` rides with class C's text; a read of a lazy table before any
   call finds nothing (documented; `kk.lazy --eager`).
7. fv.dlg eager hints (decision 2(c)) and the L2 frame compare are not done. **Closed by L2
   (§7.3).**

**Critic fixes (2026-12-11; the critic: off byte-identical, fv.dlg eager state and 7 headless
widgets identical, two important bugs).**
- I1 (a chained v2 image with a live instance of a lazy class of P: `gm.mid` "not found" after
  the start): kk._img__lazy emits `l` entries for the class of every live instance the load made
  that is not this image's, plus its ancestors (mine: eager as before); both simulations check,
  after the start and before any force-load, that every live instance's class has its method
  table (kk._img__instchk). 033 row (lzi over lzb).
- I2 (kk._img__sim loaded the lazy classes before the hooks): the force-load moved after
  kk._img_hooks, before the state dump; and a text holds only kklass's own per-class tables —
  `kk._lazy_classvar SUFFIX` in kklass.sh, the one list (157 §20 builds defineClass / declareClass
  / serializable classes with every member kind and checks each variable is on it). Other
  `CLASS_*` unit variables stay eager: the documented limit is gone. A hook that reads a class
  table now makes the writer refuse (its simulated start sees the class lazy); `kk.lazy --eager`
  fixes it. 033 rows (lzp: TV_cache / TV_map eager, the hook sees them; lzq refused, lzq2 eager
  hits).
- M1: the four text rules (kk._lazy_load inside, a missing stub, a raw CR where the parser drops
  it, kk._lazy_regtext refusing) make that class eager with a debug line (`kbool: image: lazy:
  the class C stays eager: WHY`); texts are built first, then the ancestor rule again, then the
  `l` entries and the parts. Only kk._img__fnchk / kk._img__fnt failures still refuse. 033 row
  (lzw, writer functions wrapped; the CR case only where the parser drops CR).
- M2 (`l` loads under `--path` and before a later base entry fails): kept and documented
  (kimghit.sh base kinds, README): later entries may read the class's tables, and the plain
  kk.uses that follows a failed check loads the same classes.
- Nits: empty-subscript guards; `__kk_img_lzf` local in kk._imgbg_write; README: `kk.lazy
  --eager` cannot make P's class eager, the folder keeps `…/image/v1`.
- Pre-existing v1 bugs, separate patches (each with a row that fails on HEAD; applied in this
  order, L1 on top): `l1/l1_pre_result.patch` (kk._image__apply sets an unset RESULT to "";
  kkore 022; 032's `RESULT=` workaround removed), `l1/l1_pre_sitez.patch` (`__KK_SITE_Z0`,
  `__KK_SITE_Z0P` in `__KK_IMG_NEVER` and the kid simulation's skip list — not moved under
  `_KKLASS_*`, where images would carry and chained base checks compare a per-$0 memo; kkore
  028), `l1/l1_pre_site.patch` + `l1/l1_pre_site_kklass.patch` (kkore records sourced images in
  `__KK_IMG_LOADED`; kk._class_site skips their frames while it has not started, as it skips
  kklass's own files; the duplicate-class guard compares sites made the same way; limit: a class
  built at run time by an image-defined unit function records that function's caller; kkore 028).
- After the fixes: kkore 021-033 Git-bash 441 checks, Cygwin 443, all pass; kklass full suite
  Git-bash 1084, Cygwin 1062, all pass (157: 29); ShellCheck CI lists clean. fv.dlg state with
  on (all lazy classes forced) vs plain: only RESULT, the pid-valued `__FV_VW_OWNER` and the new
  `__KK_IMG_LOADED` differ; function texts on == off (vs plain the known CR round-trip form);
  7 headless widgets (msgbox, inputbox, menu, gauge, checklist, yesno, radiolist): rc, stdout,
  stderr and frames identical plain / off / on.

### 7.3 L2 — kcl under lazy images (worker 2026-12-11; not reviewed, not committed)

Worked in private worktrees (scratchpad `l2/`: kcl, kkore, kklass and ktests at HEAD, so with
L1 committed: kkore 83dc6c0, kklass f865941; copies of kbool.sh and bin/). Patch: scratchpad
`l2/l2_kcl.patch`, staged in `l2/kcl`. It changes kcl only, 9 files, +536 / -76: fv.dlg.sh +2,
fv.serve.sh +2, fv.dlg/tests/013_Image.sh (+86 / -72, mostly re-indent), new
fv.dlg/tests/021_LazyImage.sh (105 lines), new fv.dlg/tests/lazyimg_lib.sh (189), new
fv.serve/tests/016_LazyImage.sh (94), both READMEs, CHANGELOG. The new files are mode 755. The
probes are in scratchpad `l2/probe/` (`lzneed.sh`, `table.sh`, `stable.sh`) and the bench in
`l2/bench/`.

**Premise check.**
- The directive covers the whole image. kk._img__lazy reads every unit's
  `__KK_UNIT_EAGER`, and fv.serve's image holds fv.dlg's load. So a line in fv.dlg.sh also
  applies to fv.serve's image. The plan's example line, `kk.lazy --eager TDlgApp TDesktop
  TBackground` in fv.dlg.sh, would make TDlgApp eager in fv.serve's image, and no fv.serve
  session loads TDlgApp. The card's rule (no class eager that some request does not load)
  settles it: fv.dlg names only the app base the two share. See "Open for L3" 1 for the
  other option.
- "Every request" is read as every request that shows a dialog. A no-terminal answer
  (`--no-tty=default`) and a usage error load no class at all (measured). For those two the
  eager classes cost time and save none.
- No fv.serve test starts from an image. `fvserve_testlib.sh` and 001 export
  `KBOOL_IMAGE=off`, so item 3 has nothing to convert in fv.serve. fv.serve's image coverage
  is the new 016, which runs both settings.
- The trace is the `_KKLASS_LAZY_DONE` registry, compared before and after the call. This is
  the same data as a kk._lazy_need trace, and no function is wrapped. Headless fv.dlg/fv.serve
  driving works as in the existing tests: bin/fvdlg / bin/fvserve with `--fv-headless`, keys
  from files, `--fv-out` frames.

**Classes loaded per request** (Git-bash 5.3; the lazy classes each call evaluated, from an
`on` image). Before the hints, every class of the image is lazy (33 in fv.dlg, 34 in fv.serve).
After the hints, fv.dlg's start loads TApplication TBackground TDesktop TGroup TProgram TView
(27 of 33 lazy). fv.serve's start loads those and TServeApp (27 of 34 lazy).

| request | before the hints | after the hints |
|---|---|---|
| fvdlg msgbox, yesno | TApplication TBackground TButton TDesktop TDialog TDlgApp TFrame TGroup TProgram TStaticText TView TWindow (12) | TButton TDialog TDlgApp TFrame TStaticText TWindow (6) |
| fvdlg msgbox --title --backtitle | msgbox's + TDlgTitle | + TDlgTitle (7) |
| fvdlg msgbox --scrolltext (text over the box) | as msgbox, TDlgText TListViewer TScrollBar instead of TStaticText | TButton TDialog TDlgApp TDlgText TFrame TListViewer TScrollBar TWindow (8) |
| fvdlg infobox | msgbox's without TButton (11) | TDialog TDlgApp TFrame TStaticText TWindow (5) |
| fvdlg inputbox, passwordbox | msgbox's + TInputLine | + TInputLine (7) |
| fvdlg menu, checklist, radiolist | msgbox's + TDlgList TListBox TListViewer (15) | + TDlgList TListBox TListViewer (9) |
| fvdlg gauge | infobox's + TDlgGauge (12) | TDialog TDlgApp TDlgGauge TFrame TStaticText TWindow (6) |
| fvdlg textbox | msgbox's with TDlgText TListViewer instead of TStaticText | TButton TDialog TDlgApp TDlgText TFrame TListViewer TWindow (7) |
| fvdlg --no-tty=default, a usage error | none | none |
| fvserve hello + quit | TApplication TBackground TDesktop TGroup TProgram TServeApp TView (7) | none |
| fvserve dlg msgbox, yesno | hello's + TButton TDialog TFrame TStaticText TWindow | TButton TDialog TFrame TStaticText TWindow (5) |
| fvserve dlg infobox | hello's + TDialog TFrame TStaticText TWindow | 4 |
| fvserve dlg inputbox, passwordbox | + TInputLine | 6 |
| fvserve dlg menu, checklist, radiolist | + TDlgList TListBox TListViewer | 8 |
| fvserve dlg textbox | + TButton TDialog TDlgText TFrame TListViewer TWindow | 6 |
| fvserve dialog / window / menubar | + TDialog TFrame TWindow / TFrame TWindow / TMenuBar TMenuView | 3 / 2 / 2 |

The classes every fvdlg dialog loads are TApplication TBackground TDesktop TDialog TDlgApp
TFrame TGroup TProgram TView TWindow. Every fvserve session loads TApplication TBackground
TDesktop TGroup TProgram TServeApp TView. No fvserve request loads TDlgApp, and hello loads
none of TDialog / TFrame / TWindow.

**Hint lines.** Each sits right after the unit's kk.uses line:
- fv.dlg.sh: `kk.lazy --eager TApplication TDesktop TBackground || return`, with the comment
  "lazy image: the app base every dialog and every fv.serve session loads (kklass LAZY_PLAN
  §7.3)". The ancestors TProgram, TGroup and TView follow from the ancestor rule.
- fv.serve.sh: `kk.lazy --eager TServeApp TDesktop TBackground || return`, with the comment
  "lazy image: the classes every session loads, hello and quit alone too". TDesktop and
  TBackground repeat fv.dlg's line, so fv.serve's set does not depend on it.
- With off, and with no image, the hints only add the `__KK_UNIT_EAGER` entry, the same in a
  plain load and in an off image. The off/plain rows of 013, 021 and 016 and the whole fv
  suites are unchanged.

**Tests** (laptop, Git-bash, `tests.sh -n`):
- fv.dlg 021_LazyImage, 25 checks, ~40 s (Cygwin ~40 s). It writes both images once, in the
  foreground, from a script beside the test, which gives the same key bin/fvdlg uses. Twelve
  headless rows cover the widget kinds: msgbox, msgbox with title + backtitle, msgbox
  --scrolltext, yesno, infobox, inputbox, passwordbox, menu, checklist, radiolist, gauge,
  textbox. Each row must give byte-identical rc, stdout, stderr and frames (`cmp`) from on
  and from off. Two more rows use the plain load as reference (msgbox, menu), and one runs
  `--no-tty=default` (no frames). The hint row requires that the on start loads exactly the
  6, that the image has no `__kk_lz_` text for them, that pending equals the number of lazy
  texts (27), and that msgbox loads its 6. Then come set -e / set -u / readonly LC_ALL=C
  callers of the sourced face (inputbox). Each must hit with classes pending, load
  TInputLine at first use, and give output identical to off. The last check: both images
  unchanged (nonce), no writer marker, no hold, two images.
- fv.serve 016_LazyImage, 25 checks, ~55 s (Cygwin ~50 s within 9-16). Same harness. The
  sessions are hello, dlg of 9 kinds (all but the refused gauge), dialog, window and menubar.
  Plain reference: hello and dlg msgbox. The hint row checks exactly the 7, TDlgApp lazy,
  and that hello loads none. The three caller rows use dlg inputbox. The harness is one file,
  `fv.dlg/tests/lazyimg_lib.sh`, which fv.serve's test sources as fvserve_testlib sources
  fv.app's. One shared harness keeps a single image writer, runner and compare, while each
  suite keeps its own file and its own image folder.
- fv.dlg 013_Image: every row after the first (the KBOOL_IMAGE=off export check) runs in
  `img_rows off` and `img_rows on`, with folders `$TMP/img/off|on`. The writer guard matches
  `$TMP/img/` and sweeps both folders. The "writer ended" row also checks the format line
  (v1 / v2). 35 checks (1 + 2 x 17), ~67 s laptop (was 18 checks, ~35 s); Cygwin ~62 s.
- How every bin/fvdlg / bin/fvserve start is shown to be a hit: the nonces are unchanged
  and there is no marker or hold. A miss writes, and a refused start leaves a hold. The
  sourced rows read `__KK_IMG_LOADED` and `_KKLASS_LAZY` directly, for the same key.

**Suites** (in the worktrees). Git-bash 5.3: fv.dlg 1-12 673 + 13-21 198, fv.serve 489,
fv.msgbox 186, fv.dialogs 388, kcl/tests 1-8 234 + 9-16 137 (016_ReadLocale included) + 101-305
62 + 401-613 103. All pass. Cygwin 5.2.21: fv.dlg 1-6 452 + 7-12 221 + 13 35 + 14-20 136 + 21 25,
fv.serve 1-8 335 + 9-16 141, fv.msgbox 186, fv.dialogs 235 + 153, kcl/tests 1-8 234 + 9-12 82 +
13-16 55 + 101-305 62 + 401-613 103. All pass. ShellCheck 0.11.0, guard lists (BASE on the 6
changed .sh, STRICT on the two units): clean.

**Sanity ratio** (laptop, Git-bash 5.3.15, 30 rounds in two interleaved orders, medians; not
a gate, CI L3 decides). In-process `kk.image fv.dlg` time, then the same plus kk._lazy_need
of msgbox's classes. N is on without hints, A is on with the L2 hints, B is on with the
alternative full fv.dlg set (`TDlgApp TDesktop TBackground TDialog TFrame TWindow`), off is v1:

| | start | ratio to off | start + msgbox classes | ratio to off |
|---|---:|---:|---:|---:|
| off | 136.2 ms | 1 | 136.2 ms | 1 |
| on, no hints (N) | 90.3 | 0.66 | 122.6 | 0.90 |
| on, L2 hints (A) | 100.2 | 0.74 | 119.0 | 0.87 |
| on, full fv.dlg set (B) | 106.5 | 0.78 | 112.2 | 0.82 |

**Open for L3 and the owner.**
1. Decision (not in the plan): `kk.lazy --eager` holds for every image that loads the unit.
   For example, with B fvdlg msgbox is ~6 ms faster on the laptop (112 vs 119 ms), but
   fv.serve's image then loads TDlgApp, which no session uses, and TDialog / TFrame / TWindow,
   which hello does not use, at every start (not measured; plan §1.3 suggests ~1.5 ms per
   class on the laptop, ~6 ms for fvserve hello). Options: (a) as now;
   (b) the full set in fv.dlg.sh and accept the fv.serve cost; (c) a kkore extension, an
   eager hint that applies only when the unit is the image's own request (e.g. `kk.lazy
   --eager --request CLASS...`), then the full set for fvdlg and fv.serve's own for fvserve.
   **Owner 2026-12-11: (a).** (c) stays a candidate if L3 shows the gain on CI.
   **Owner 2026-12-14: (c); done in §7.9 (`kk.lazy --eager --own`).**
2. The no-UI requests (`--no-tty=default`, usage errors) pay for the
   eager classes and use none. On the laptop that is ~10 ms of the start (N 90 vs A 100).
3. L3 rows: `image.hit.fvdlg` with on vs off. A row per hint set (N / A / B) would settle 1;
   it needs three kbool trees or a hint seam, because a unit file edit makes the image stale.
4. The foreground on-writer takes ~9 s on the laptop (the simulation loads every lazy class).
   021 and 016 each write two images (~15-20 s of their time). On CI Windows rows, expect
   013 + 021 + 016 at ~2-3 min together.
5. The v2 writer's cost on the Windows runtimes, measured by the critic on Cygwin: 72 s, of
   which the simulation is 48 s. kimgbg's default limit is 120 s. Under load (the critic's
   run, with `__KK_IMG_BGPAUSE=10`) the writer ran 125 s and was killed, so every later
   start missed. 013's on pass now sets `__KK_IMG_BGLIMIT=600` and drops the pause (critic
   fix I1, below). The real question is for L3 / kkore: with `KBOOL_IMAGE_LAZY=on` as the
   default, a Cygwin user may never get an image written. Options: a cheaper simulation (a
   sample of classes, or the eager part only), a higher limit for v2, or no simulation.

**Critic fixes (2026-12-11, after the L2 critic review; owner: hint scope (a), kept).**
- I1: 013's on pass sets `__KK_IMG_BGLIMIT=600` in IENV, waits up to 180 s for the writer
  and starts it without `__KK_IMG_BGPAUSE`. The off pass keeps the paused-writer rows
  unchanged. The first-call title says "while its writer runs" in the on pass.
- I2 (the critic's F4: bin/fvdlg with images disabled still passed 25/25): each file ends
  with a negative control. `lzi_damage TDialog` turns the first `declare` of TDialog's lazy
  text into `decl(re`, the same length, mtime kept. It is done in bash: awk for the byte
  offset in the C locale, then `dd conv=notrunc`, then `touch -r`. Then 021's on msgbox
  must fail (rc 255), and 016's dlg msgbox must answer `answer m 255`. In both, stderr must
  name the v2 image path and "class TDialog cannot be loaded".
- M1: lazyimg_lib.sh has a writer guard, as in 013. At EXIT it kills the writers named in
  `$LZI_D/*.bg` and, where /proc exists, any `kimgbg.sh --kbool-image-writer` whose command
  line names `$LZI_D/`. A leftover writer fails one test.
- Nits: 021's widget rows are arrays (no blank splitting of `$K` paths); the header split
  runs under `local -; set -f` (lzi_nonce); src.sh sorts with `env LC_ALL=C sort` (a
  readonly `LC_ALL` refuses a prefix assignment, not env's argument).

### 7.4 L3 — the CI bench (worker 2026-12-11; not reviewed, not committed)

Worked in a private worktree (scratchpad `l3/kbool`, submodules as worktrees at their
pointers). Patch: scratchpad `l3/l3.patch` (staged there), tools/bench only: bench.sh,
imgcases.sh, imgbody.sh, fvdlgcases.sh, fvservecases.sh, ci.conf, README.md and two new
variant files. No change in kkore, kklass, kcl or ktests.

**Rows added.** Every row of the image, fvdlg and fvserve suites now runs with
`KBOOL_IMAGE_LAZY=off` (v1), so the old rows keep their meaning after the default flips.
Each `.lazy` row runs with `on` (v2, its own key, so its own file in the same folder) in
the same loop as its eager row, one fresh process per start:
- image suite: `image.hit.fvdlg.lazy`, `image.check.lazy` (the check rows are now
  interleaved, old rows unchanged in meaning), `image.miss.fvdlg.lazy` with the v2
  writer's parts (`.lazy` = kk._img__lazy; the profile's "lazy N of M classes T" is
  parsed into that part and a note), `image.body.lazy` (the v2 image sourced whole, no
  hooks, as `.whole`), `image.body.lazy.msgbox` (the same plus kk._lazy_need of `TDlgApp
  TDesktop TBackground TDialog TFrame TStaticText TButton` in fvdlg's order; rc 2 =
  eager, skipped), `image.body.lazy.perclass` = (lazy.msgbox − lazy) / L and
  `image.body.eager.perclass` = the same L classes cut from the v1 image (exactly the
  names their lazy texts define: the variable blocks as written, element lines, and the
  function texts) sourced alone, / L. L = the lazy classes the msgbox calls loaded (a
  note names it: 12 with no hints, 6 with L2's hints, 2 with the full set). The cut is
  checked like the split (`declare -p` / `declare -f` of those names after the cut and
  after the whole v1 image, compared as text).
- fvdlg suite: `dlg1.proc.msgbox.image.lazy` (+ `.frame`, `.loaded`). The v2 image is
  warmed by a first call whose background writer gets `__KK_IMG_BGLIMIT=600` and is
  waited for up to 620 s (two tries).
- fvserve suite: `srv.start.hello.lazy` (fvserve's one image row), warmed the same way.
- How a lazy row proves a v2 hit: its image's line 1 is `# kbool image v2` (else a note,
  no row: a kbool without lazy images writes v1 for both settings); the image's nonce is
  the same after the timing (else a note, as for the eager hit rows); the image hit row
  also runs one start that prints `image` (no unit pid: a hit) and the number of classes
  still lazy (note: 33 / 27 / 23 for the three hint sets).
- Derived rows (bench.sh): each lazy row over its eager row
  (`image.hit.fvdlg.lazy / image.hit.fvdlg`, `image.check.lazy / image.check`,
  `image.body.lazy / image.body.whole`, `image.body.lazy.msgbox / image.body.whole`,
  `image.body.lazy.perclass / image.body.eager.perclass`, `image.miss.fvdlg.lazy /
  image.miss.fvdlg`, `dlg1.proc.msgbox.image.lazy[.frame|.loaded] /
  dlg1.proc.msgbox.image[...]`, `srv.start.hello.lazy / srv.start.hello`), and
  `image.miss.fvdlg.total / 120 s`, `image.miss.fvdlg.lazy.total / 120 s` (the writer
  against kimgbg's background limit; the foreground writer does the same work).

**Hint sets as sides.** `tools/bench/variants/lazy_nohints.patch` (N: both `kk.lazy
--eager` lines and their comments removed) and `lazy_fullhints.patch` (B: fv.dlg.sh names
`TDlgApp TDesktop TBackground TDialog TFrame TWindow`, §7.3's measured set; fv.serve.sh
unchanged, so fv.serve's image makes them eager too, and `srv.start.hello.lazy` on that
side shows the cost the owner's question 1 was about). prepare.sh applies them with
`patch -p1` in the side's kcl (tested locally with the three specs below).

**ci.conf.** `SIDES="nohints=kcl@pointer+lazy_nohints.patch cur=pointer
full=kcl@pointer+lazy_fullhints.patch"`, `SUITES="image fvdlg fvserve"`, `ROUNDS=4` (3 after the critic fixes).
Estimate from run 48317717561 (one side, 5 rounds, Cygwin: fvdlg 7.1 min, image 7.1 min;
fvserve ~3 min from run 48351180548): about 3.4 min per side and round before L3, ~4 min
with the lazy rows (the v2 foreground write is about 2x the v1 one: Cygwin 5.2 locally
9.7 s vs 4.9 s, so ~15 s on the CI Cygwin row, not the 72 s the L2 critic saw under
load). 3 sides x 4 rounds ~50 min + warm-ups and setup ~5 min: ~55 min of the Windows
jobs' 90. Linux and macOS ran these suites at about 2.1-2.2 min per side and round:
~30-35 min of their 60. If the Windows jobs come close to 90, drop to ROUNDS=3 (or drop
the `full` side) rather than raise the timeout.

**Fixed on the way (pre-existing).** fvdlgcases.sh `nonce` globbed `fv.dlg-*.img` after
its own `set -f`, so it never found the image: the "written again during the timing"
note could never fire. The glob now runs before `set -f` (the same helper in
fvservecases.sh, which had none).

**Reading the report (what decides "flip the default").**
1. ubuntu host, side `cur`: `image.hit.fvdlg.lazy.msgbox / image.hit.fvdlg.msgbox` ≤ 0.85
   (projection ~0.82, §1.4, which counts the msgbox class loads; the start-only
   `image.hit.fvdlg.lazy / image.hit.fvdlg` is information). The fvdlg row `dlg1.proc.msgbox.image.lazy.frame /
   dlg1.proc.msgbox.image.frame` shows what a user sees (bash start and the frame
   included, so the ratio is closer to 1).
2. Windows (git-bash, msys2, cygwin), side `cur`: at most 1.00 for these ratios: the
   msgbox hit (item 1's ratio), `dlg1.proc.msgbox.image.lazy.frame / .image.frame`,
   `dlg1.proc.msgbox.image.lazy / .image` (exit) and `srv.start.hello.lazy /
   srv.start.hello`. image.check.lazy may be a little
   above (the clash check covers the stub names: §7.2 open item 4); it is part of the
   hit row, which is the one that counts.
3. `image.miss.fvdlg.lazy.total / 120 s` per OS: the v2 writer's share of the
   background limit (§7.3 open item 5). The row times an idle foreground writer; the
   real background writer runs under nice and the user's load (the L2 critic: 72 s grew
   to 125 s and was killed), so ~0.5 is the warning level: above it on a row, kkore
   needs a higher v2 limit or a cheaper simulation before the flip.
4. §7.1: `image.body.lazy.perclass / image.body.eager.perclass` — what the shadow-proof
   `declare -g` one-statement text plus the loader costs per class over the same class's
   eager share (laptop smoke, not evidence: ~1.6-1.8). Times L (6 for msgbox with the
   hints) gives the ms a msgbox start pays for it; compare with
   `image.body.whole - image.body.lazy` (what the start saves).
5. Hint sets (owner's question 1, option (c)): the lazy rows' `cur/nohints` and
   `full/nohints` columns. `full` should win on `dlg1.proc.msgbox.image.lazy*` and lose on
   `srv.start.hello.lazy`; the eager rows must stay ~1.00 across the sides.

**Local smoke** (laptop Git-bash 5.3.15, `--rounds 1 --n 2`, 3 sides; not timing
evidence): the image suite ran in 4 min 43 s, every lazy row printed on all three sides,
the notes as above (eager cut == whole on each side); the fvdlg suite (2 min 39 s) and the
fvserve suite (2 min 33 s) printed `dlg1.proc.msgbox.image.lazy*` and
`srv.start.hello.lazy` with their ratio rows on all three sides; Cygwin 5.2.21: img-hit,
img-check, img-body, img-miss, dlg-proc, srv-start with N=1 all print their lazy rows.
The three case scripts also `export KBOOL_IMAGE_LAZY=off`, so a start the bench makes
without its own setting (the forks trace, img-alt's probes) stays on v1 after the flip. ShellCheck 0.11.0 with the guard's BASE list: clean on the five
changed scripts; `-S warning` shows only findings that were there before (or the same
idiom, `a=($l2)` under `set -f`, in the helper copied into fvservecases.sh).

**Critic fixes (2026-12-11, on top of kbool 64b774e; patch scratchpad `l3/l3fix.patch`).**
- 1 The flip rule now reads `image.hit.fvdlg.lazy.msgbox / image.hit.fvdlg.msgbox`: a new
  pair in img-hit, interleaved — the hit, then kk._lazy_need of the msgbox classes still
  lazy (none through the v1 image, the eager twin). §1.4's 0.85 projection includes those
  loads; the start-only ratio stays as information. ci.conf and item 1 above point at it.
- 2 fvdlg dlg-proc and fvserve srv-start: after the timing a writer's marker in the image
  folder is a note ("a start missed"), then the writer is waited for (150 s), then the
  nonces are compared (a late miss changes the nonce only when its writer ends).
- 3 The fvdlg ratio loop no longer divides `.loaded` (the lazy loads happen after that
  mark); the row itself stays.
- 4 ci.conf names the Windows rows of the rule (item 2 above).
- 5 README / ci.conf / item 3: the `.total / 120 s` rows time an idle foreground writer;
  ~0.5 is the warning level.
- 6 bench.sh writes `--out` before each suite and at the end: a job cut by its timeout
  still uploads the finished suites (the artifact; the step summary only when the step
  ends). 8 ROUNDS=3 (a true median): ~40-45 min on the Windows rows.
- 7 imgbody.sh: the dump process writes `lazy.need` with only the msgbox classes still
  lazy after the source, so `@ need` / L times lazy loads only.
- 9 ci.conf's cost text: img-miss makes three writes (v1, chained, v2), img-body three
  dump processes per round.
- Smoke (laptop, one side, `--rounds 1`): image suite with the new pair and its ratio
  line, img-body L=6; a direct probe shows the eager twin is a hit with no lazy class and
  the lazy one goes from 27 to 21 lazy classes; fvdlg (no `.loaded` ratio) and fvserve
  (srv-start with the after-timing check) print their rows. ShellCheck BASE clean.

### 7.5 L3 results (CI 48867212259 at 64b774e, 48876477852 at 2e51e2b; both all 11 rows green)

Ratios lazy / eager, side `cur` (the committed hints, scope (a)), run 2 (run 1 agrees within
±0.03). The flip rule's row is the msgbox hit (start plus the msgbox classes still lazy).

| row | ubuntu host | ubuntu 22.04 / debian / fedora | alpine 5.1-5.3 | macOS | git-bash / msys2 / cygwin |
|---|---|---|---|---|---|
| image.hit.fvdlg.lazy.msgbox / .msgbox (rule, target ≤ 0.85) | 0.89 | 0.88 / 0.87 / 0.90 | 0.94 | 0.90 | 0.94 / 0.90 / 0.91 |
| image.hit.fvdlg.lazy (start only) | 0.79 | 0.74-0.75 | 0.81 | 0.80 | 0.80-0.82 |
| dlg1.proc.msgbox.image.lazy.frame | 0.92 | 0.92-0.93 | 0.94-0.96 | 0.91 | 0.93-0.97 |
| srv.start.hello.lazy | 0.80 | 0.78-0.79 | 0.83-0.84 | 0.82 | 0.81-0.82 |
| image.body.lazy.perclass / eager.perclass | 1.60 | 1.43-1.49 | 1.63-1.72 | 1.67 | 1.54-1.79 |
| image.miss.fvdlg.lazy.total / 120 s | 0.04 | 0.04 | 0.05-0.07 | 0.05 | 0.07-0.11 |

- No `cur` row is slower than eager on any row (the highest: git-bash msgbox exit 0.99).
- The rule's target 0.85 is missed with scope (a): 0.89 on the ubuntu host. Side `full`
  (option (b)) reaches 0.85 there (0.83-0.86 elsewhere) and costs fvserve hello 0.83 vs 0.80.
  Side `nohints`: msgbox ≈ 1.0 (some rows 1.01-1.04): the hints are what make msgbox gain.
- Why: a lazy class costs 1.4-1.8× its eager share (the `declare -g` text form, §7.1, item 5
  of §7.2's open list). L4 (the compound form inside the chunks) targets exactly this.
- The v2 writer is ~1.7× the v1 writer; idle it uses ≤ 0.11 of kimgbg's 120 s limit (Cygwin),
  far from the 0.5 warning level. No miss / rewrite notes in either run.

Owner 2026-12-12: option 1, the default flipped. `KBOOL_IMAGE_LAZY` unset (or an invalid
value, with its debug line) now means `on`: format v2; `KBOOL_IMAGE_LAZY=off` keeps v1. The
switch is `kk._image_prep` in kkore/kimghit.sh; the docs (kkore README / kuse.sh / kimage.sh,
fv.dlg / fv.serve READMEs, the bench comments) and the tests that relied on an unset variable
meaning v1 (kkore 022 / 024 / 031 / 032 / 033, the image fixture's `if_age`) were updated; the
bench rows keep `off` for their eager side. Changelogs: kkore, kcl, the root (Unreleased).


### 7.6 L4 probe — the per-class cost of a lazy load (worker 2026-12-12; probe only, no code)

Scratch `l4p/` (README.md: how to rerun). The fv.dlg v1 / v2 images of kbool fc202d0 (27 lazy
classes with the committed hints; msgbox's requests load L=6: TDlgApp TWindow TDialog TFrame
TStaticText TButton). Each text variant was made from the live classes and loaded through the
loader: the state (every class variable, element, attribute, declared-only name, function) equals
today's form on Git-bash 5.3.15 and Cygwin 5.2.21. Laptop, ratios only: medians of 15 fresh
processes, interleaved; per class = the loads' time / L; "eager" = the same classes' v1 form
(element lines) sourced from a file in a function (CI's image.body.eager.perclass method).

**Q1 — where the 1.6-1.7x goes** (Git-bash msgbox: lazy 2.86 ms/class, eager 1.69; Cygwin 2.99 / 1.82):
- the loader, ~0.55 ms/class (~45% of the excess): 0.40 with end-mark-only texts (the parent call
  even for a loaded or eager parent ~0.12, the stub loop ~0.05, `local -`, shopt tests, the
  entry), plus the end-mark pre-check on the real text: two `*`-glob scans and two `${!v}`
  copies of 13-20 KB, 130-160 us per class (any locale);
- the form, ~0.25-0.3 ms (~25%): a compound assignment as an argument of `declare -g` is parsed
  and expanded twice (in-process, vars only: `declare -g N=(…)` 2.07 ms/class, element lines
  1.83, `declare -g N=()` + `N=(…)` 1.53, batched creation + `N=(…)` 1.33); 38 arrays and ~38
  scalars per class, ~20 arrays non-empty; scalars batched in one `declare -g` gain nothing;
- eval of a string vs source of a file, ~0.2-0.3 ms (~25%): the eager text itself evaluated
  costs 1.18-1.25x its source (fresh processes); `source /dev/stdin <<<` is no cheaper;
- the function texts, 0.11-0.25 ms/class, the same in every form: not a factor.

**Q2 — candidates** (per-class ratio vs eager, msgbox L=6 / all 27):

| candidate | Git-bash | Cygwin | shadow-proof | image strings |
|---|---|---|---|---|
| today | 1.70 / 1.61 (rerun 1.59 / 1.72) | 1.64 / 1.60 | yes | — |
| loader fixes only (parent skip, one `unset -f`, no pre-check) | 1.55 / 1.39 | 1.55 / 1.44 | yes | 0 |
| same with today's pre-check | 1.69 | 1.63 | yes | 0 |
| ga: loader fixes + scalars in one `declare -g`, every array of a kind in one `declare -gA/-ga` | 1.38 / 1.30 | 1.37 / 1.26 | yes | -23 KB (-5%) |
| nt: loader fixes + guarded fast form (below) | 1.12 / 1.08 (rerun 1.06 / 1.17) | 1.11 / 1.11 | yes | +45 KB (+10%) |
| nt with today's pre-check | 1.22 | 1.32 | yes | +45 KB |
| batched creation + `N=(…)`, no guard | 1.04 | 1.03 | NO | -3 KB |

nt's text: the non-empty arrays created as globals with the trace attribute (`declare -gAt
N1=() …`, `declare -gat …`; empty ones `declare -gA E=() …`), the scalars in one `declare -g`,
then `if [[ -n ${__kk_lz_rw-} || ${N1@a}${N2@a}… == AtAt… ]]; then` the fast lines
`__kk_lz_A=1 N1=(…)` / `__kk_lz_a=1 M1=(…)` `else __kk_lz_sh=1; fi`, `declare -g +t N1 …`, the
functions, the end mark. Only our global shows `At` / `at`: a caller's `local -A N=()` shows `A`,
an unset `local -A N` `A`, a plain `local N` (set or not) nothing, a nameref its target's
attributes, so any shadow fails the test whatever `@a` prints for unset variables (5.0 / 5.1:
CI). Then the loader (it holds `__kk_lz_sh / _rw / _A / _a` as locals) runs the text again with
every `\n__kk_lz_A=1 ` turned into `\ndeclare -gA ` (and `_a` into `-ga`): the typed
`declare -g`. The type matters: on 5.2 an untyped `declare -g N=(…)` over a caller's
`local -A N` fails ("operand expected"); the untyped control (nu) broke the globals there.
Shadow test (TFrame, TDialog under `local -A …=()`, `local -A …`, `local …`, `local …=1`, a
nameref; set -eu + nocasematch): globals equal to today's, the locals untouched, both runtimes.
Probed and rejected: `${!C_@}` misses declared-unset locals; `${N@a}` alone misses plain
locals; `declare -gp N` prints the caller's local (5.2, 5.3); `declare -g 'N[k]=v'` writes INTO
the caller's local (5.2, 5.3) — element lines through `declare -g` are not shadow-proof, nor a
marker element; no way to run the eval at global scope (traps and `source` run in the caller's
context). The CR exception (`declare -g N=()` + element lines) cannot be guarded either: with
nt a class with a CR in a table stays eager (no fv class has one), which closes §7.1's one gap.
Risks: the slow path evaluates the text twice (rare: a shadow); the writer must assert that no
function text holds a line starting `__kk_lz_A=1 ` / `__kk_lz_a=1 ` (else eager); the start
carries 45 KB more (Git-bash +1.70 ms, Cygwin +1.30 ms on the whole v2 body of 54 / 66 ms, ~1.6
KB per lazy class): net gain from the second lazy load on (msgbox: about -4 ms on the laptop).
Moving the pre-check: the image path's texts are asserted by the writer and covered by the
image's own end mark and byte header; kk._lazy_reg (the API) would check once at registration
(157 §10 then tests kk._lazy_reg's refusal; a cut text loaded after registration would leave
residue and be marked failed by the executed-mark check, as a syntax error does today).

Size: kklass.sh kk._lazy_need ~40-60 lines (parent skip, one `unset -f`, pre-check to
kk._lazy_reg, the slow path, the text format comment); kkore kimage.sh kk._img__lazy ~60-90
(the nt text; the assertions; CR → eager) or ~30 for ga; tests: 157 lz_make emits the form, new
§19 cases (each shadow kind incl. plain and nameref, the 5.2 typed rewrite, the slow path's
state = the fast path's, a function text with a `__kk_lz_A=1 ` line → eager in kkore), §10
adjusted; kcl 008-015 (v1 / v2 state) and kkore 032 unchanged; tools/bench/imgbody.sh's
dump-lazy must learn batched `declare -g` lines and the `__kk_lz_[aA]=1 N=(` lines (it takes one
name per `declare -g` line today), else the eager row is not printed.

**Q3 — B for the eager part.** The image is sourced inside kk._image__apply, but the clash check
refuses any image name visible in the caller's view first, so `declare -g<a|A> N=()` + `N=(…)`
is safe there (CR values and non-plain keys stay per element). The v2 eager rest has 183 arrays
with 3375 element lines (139 arrays / 2354 lines of the 6 eager classes, 39 / 846 of other units,
5 / 175 of kklass's globals); 3341 fold. Whole v2 body: Git-bash 54.8 → 52.9 ms (-2.0, -3.6%),
Cygwin 67.8 → 64.3 (-3.5, -5.2%); the one-statement `declare -g N=(…)` is slower (+2.9 / +3.8).
`declare -p` / `declare -f` of every #V name equal (text) on both. Size: kk._img__vals
(~20-40 lines; the bench's body_fold is the model) + kkore tests.

**Q4 — function texts (report only).** The v2 image's eager function texts are 888 KB of 1.69 MB
(52%) and ~28 of ~53 ms of the body (Git-bash; Cygwin ~40 of ~66). Inside a lazy text they are
~2 KB and 0.1-0.25 ms per class, the same in every form. Nothing cheap in the form (`declare -f`
text is already the parse's canonical form); the lever is E (the build-only units as strings).

**Recommendation.** L4a: the loader fixes (kklass only) + ga (kkore writer) + the bench's
imgbody parse: shadow-proof by construction, smaller image, 1.70 → ~1.38 per class. L4b, only if
CI's msgbox rule still misses 0.85: nt on top (→ ~1.1), with the trace-marker guard and its
tests. Independently: B for the eager part (-4-5% of the body on every start). CI rows that
accept L4a: `image.body.lazy.perclass / eager.perclass` ≤ ~1.35 on every row (today 1.43-1.79),
`image.body.lazy / image.body.whole` not above today's, the msgbox rule row improved; for nt
also ≤ ~1.15 and `image.hit.fvdlg.lazy` / `srv.start.hello.lazy` (start only) at most +0.01
over L4a (the carried bytes); for B `image.body.whole` (v1) and `image.body.lazy` lower.

### 7.7 L4a — loader fixes, the "ga" text form, B for the eager part (worker 2026-12-12; not reviewed, not committed)

Recommendations 1 and 3 of §7.6 in the live trees (no nt). Changes:
- **kklass.sh** (loader): `kk._lazy_need` calls itself only for a parent still in
  `_KKLASS_LAZY` (p / l / f); a loaded parent (`_KKLASS_LAZY_DONE`) costs no call; an eager
  parent is checked by `${!P_class_methods[@]@a}` first and `declare -p` only when that is
  empty (an empty table shows no attributes on 5.2 / 5.3), so the old rc-2 semantics stay
  exact. `kk._lazy_unstub` is one `unset -f` (a local IFS=' ' in the helper, not in the
  loader: the text's eval keeps the caller's IFS). The end mark is checked in the text by
  `kk._lazy_reg` (rc 2 + a debug line, after the built / lazy checks, so §12's rc 1 rows
  stay), no longer at every load; the executed-mark check stays. An image's registrations
  never pass through `kk._lazy_reg`: its texts are the writer's (it appends the mark) and sit
  inside the image's own end mark. A text cut after its registration is evaluated up to the
  cut and fails at the executed-mark check (residue, as a syntax error inside leaves).
- **The "ga" text form** (kklass.sh "Lazy classes" contract; kkore `kk._img__lazy`; 157
  `lz_make`): the variables of one attribute set in ONE `declare -g<ATTRS> N1=… N2 …`
  statement (scalars with values, arrays `N=([k]=v …)` / `N=()`, declared-only names bare),
  sets in first-seen order; an array with a CR on its own as before (`declare -g N=()` +
  element lines). fv.dlg: 81 statements for the 27 lazy classes (three per class).
- **B** (kkore `kk._img__vals`): after `declare -g<a|A> X=()`, runs of elements as `X=(…)`,
  an element line for a value whose %q form holds `\r` and for an associative key with a
  control byte, the rest after it as `X+=(…)` (the table's order kept), the loop form for
  the other non-plain keys last — the order the old element lines had. The comment states
  why it is safe (kimghit.sh `kk._image__clash`, called from `kk._image__fits`). The chained
  deltas (`kk._img__eset`) and the kkore registration (tail) keep element lines (they write
  into tables that exist before the image). **Format / key: unchanged** (`# kbool image v1` /
  `v2`, no key row): a start sources the body and never parses it (only line 1, the header
  lines and #V), so both forms read back to one state; an old writer's image is stale anyway
  (kimage.sh is a checked kkore file: a normal load and a rewrite under the same name), and
  release archives differ in KBOOL_VERSION. Documented in kimage.sh's format comment and
  kkore README §1 ("What an image holds").
- **tools/bench/imgbody.sh**: the split accepts `X=(` / `X+=(` lines in an array block,
  body_fold passes them through (counted: "compound assignments the image holds already");
  dump-lazy reads the names of a batched `declare -g` statement through bash's own parse
  (the statement made `local` in a throwaway function, `local -p`). Smoke (`imgcases.sh ROOT
  img-body 1`): every row prints, split / compound / eager cut == whole; the eager names
  equal each class's kklass tables (3 per class more than `${!C_@}`: the declared-only
  computed_getters / computed_setters / lazy_inits, which the text declares).

**State** (scratch `l4a/srcdump.sh`: the image sourced as a start does, `declare -p` of every
#V name, `declare -f` of every image function; the v2 image also with every lazy class
loaded): HEAD's fv.dlg images (the §7.6 probe's, fc202d0) against the new writer's — equal
text for text on Git-bash 5.3.15 and Cygwin 5.2.21, v1, v2 and v2 with all 27 loaded, but
the three changed kklass functions (kk._lazy_need, kk._lazy_reg, kk._lazy_unstub).
Size: Git-bash v1 1 891 851 → 1 624 883 bytes (-14.1%), v2 1 690 028 → 1 601 750 (-5.2%);
Cygwin v1 1 892 817 → 1 625 849, v2 1 690 994 → 1 602 716.

**Laptop ratios** (scratch `l4a/bench.sh`, 15 interleaved rounds of fresh processes, medians;
per class = the loads / L; "old" = HEAD's loader (`l4a/old_loader.sh`) with HEAD's texts, "new"
= the live loader and texts; eager el = the classes' old v1 form (element lines), bf = B):

| | Git-bash msgbox L=6 / all 27 | Cygwin msgbox / all |
|---|---|---|
| lazy ms per class, old → new | 2.94 → 2.20 (0.75) / 2.74 → 2.18 (0.79) | 2.99 → 2.44 (0.82) / 2.93 → 2.34 (0.80) |
| eager ms per class, el → bf | 1.62 → 1.52 (0.94) / 1.61 → 1.53 (0.95) | 1.82 → 1.65 (0.91) / 1.76 → 1.64 (0.93) |
| lazy / eager before (old / el) | 1.81 / 1.70 | 1.65 / 1.66 |
| lazy / eager after, vs the old eager (new / el) | 1.35 / 1.35 | 1.35 / 1.33 |
| lazy / eager after, vs the new eager (new / bf) | 1.44 / 1.42 | 1.48 / 1.43 |
| whole body v1 (ms) | 82.3 → 76.9 (-6.7%) | 98.1 → 90.7 (-7.6%) |
| whole body v2 (ms) | 54.4 → 51.9 (-4.7%) | 65.5 → 64.1 (-2.2%) |

For CI: `image.body.eager.perclass` cuts the v1 image as written, so after L4a it measures
the B form — the row's ratio is "new / bf" (≈ 1.42-1.48 here), not §7.6's "≤ ~1.35"
against the old element lines (new / el ≈ 1.33-1.35 here). The absolute rows tell both:
`image.body.lazy.perclass` and `image.body.whole` / `image.body.lazy` lower than at
2e51e2b.

**Tests.** kklass 157: §10.1 now `kk._lazy_reg`'s refusal of a text without its end mark
(rc 2, the debug line, nothing registered; the whole text then registers and loads), new
§10.1b the cut after registration (the old 10.1 scenario: the executed-mark message, f,
method table unset, stubs back); `lz_make` emits the ga form; §19 unchanged; 30 checks.
kkore 032: the damaged-text row expects the executed-mark message for TPt; new section "B
(L4a)" for v1 and v2 (lzt: plain keys, a control-byte key, a blank key, a CR value): the
written forms, a hit equal to the plain load's elements, and a caller's `local -A LZT_M`: the
start refuses (the clash named), a plain kk.uses, the local untouched, as a plain load in
that caller (6 checks).

**Suites (laptop).** Git-bash 5.3 and Cygwin 5.2.21: kklass whole suite (1-157), kkore
whole suite (1-33), kcl fv.dlg 013/021, fv.serve 016, kcl/tests 008-016 — all pass, split
into runs under 5 minutes. One Git-bash kcl/tests 010 failure while ShellCheck ran beside
it; 010 alone then passed 60/60 (a load flake, details not kept). ShellCheck 0.11.0 guard
lists (BASE on the five changed .sh files, STRICT on kklass.sh and kimage.sh) clean after
one SC2125 fix in kk._lazy_need; lints kklass 156 and kkore 030 pass.

**Critic fixes (2026-12-12).** M1, documented (no contract change; kklass.sh text
contract, the `kk._lazy_need` paragraph): a name made readonly after the start, before the
first use, is not refused by the start's clash check; since one `declare -g` statement holds
all the arrays of one kind, on bash 5.2 a readonly one (on 5.3 a bad subscript) aborts the
whole statement — the other arrays of that statement are lost as well, and the class is still
marked loaded (before L4a only the readonly table was). N1: a text that stops before its end
mark with rc 0 reads "the eval of its text stopped before the end mark" (157 §10.1b, kkore
032 updated); a failed eval keeps "failed (rc N) or stopped before the end mark". Gap: kkore
032 has a row for caller locals (`local`, `local -a`, `local -A`) of every class table name
of TBase and TMid around the FIRST use (TMid.new) of a writer-made v2 lazy text: the locals
untouched, the globals equal a plain load's (st.sh / lcmp.sh). N2: `tools/bench/imgbody.sh`
dump-lazy takes a name from a `local -p` line only when `local -p NAME` finds a local of
that name (a value's continuation line that looks like a declaration adds nothing).

### 7.8 L4a on CI (kbool e55a939; CI 48988624467 green; bench 48988601591 hint sides, 48994977032 pre vs cur)

cur/pre (pre = kklass f865941 + kkore 2a21154, interleaved in one run; < 1 = L4a faster):
image.hit.fvdlg (v1) 0.86-0.96; image.hit.fvdlg.lazy.msgbox 0.90-0.98 (macOS 0.73, noisy);
dlg1.proc.msgbox.image.lazy.frame 0.95-0.98 (macOS 1.07, noisy); srv.start.hello.lazy
0.95-1.01; image.body.whole 0.88-0.98; image.body.lazy 0.91-0.99. Hint-side run: per-class
lazy/eager-B 1.31-1.58; the msgbox rule (cur) 0.89-0.95 against the faster eager image, so
still above 0.85. Absolute ms across CI runs are not comparable (git-bash +50 %, msys2 -24 %
with no code change): compare sides inside one run only.

### 7.9 (c) — the own-image eager hint (worker 2026-12-14; not reviewed, not committed)

Owner 2026-12-14: implement option (c) of §7.3 "Open for L3" 1. Live trees (kkore, kcl, kbool
tools/bench). kklass unchanged.

**The directive** (kkore/kuse.sh `kk.lazy`): `kk.lazy --eager --own CLASS...`. The name: `--own`
(the card's default) — it says where the hint holds from the unit author's side (the unit's
own image); `--request` (L2's working name) is the writer's term and reads as if the caller
passed something. `--own` only right after `--eager` (`--own --eager` is a usage error).
Recorded in `__KK_UNIT_EAGER_OWN[UNIT]` (no repeats), apart from `__KK_UNIT_EAGER`; the table
is made by kk._unit_tables, emptied by kk._unit_reset, dropped by kk._unit_drop, and held by the
image like `__KK_UNIT_EAGER` (kimage.sh `__KK_IMG_REGA` / `__KK_IMG_REG`: element deltas, the
undo's base entries). The same checks as `--eager`: rc 2 printed outside a load and in a
subshell of it; a usage error (no class, a bad name) taints the unit. The usage message now
reads `kk.lazy --eager [--own] CLASS...` (033's row updated).

**The writer** (kimage.sh `kk._img__lazy`, after the `--eager` loop): the eager seeds are every
loaded unit's `--eager` hints plus the `--own` hints of the request's units; then the ancestor
rule (kk._img__lzanc) as before.

**Decisions (item 2 of the card).**
1. *The request* is the set of units the kk.image call names: for each argument, the stem of
   the file it resolved to (`__kk_im_reqf`, filled by kimghit.sh kk._image_prep; a unit's
   name is its file stem, U33), so a name and a path argument count alike. `kk.image A B`:
   both A and B are requests (each one's `--own` holds), also when A loads B (B is named).
   `kk.image --optional A` with A missing writes no image (kk._image_prep refuses it). Not a request:
   the units the named units load (dependencies), the units loaded before (P).
   Example: `kk.image fv.serve` — fv.dlg's `--own` line does not hold; `kk.image fv.serve
   fv.dlg` — it does (034 rows with lzr / lzo).
2. *Fallbacks.* Every path where kk.image is a plain kk.uses (KBOOL_IMAGE=off, not applicable,
   a hold, inside a load, a failed or undone start, kkore/kimage.sh missing) writes no image:
   the hint is only recorded, as `--eager` is. KBOOL_IMAGE_LAZY=off writes v1: every class
   eager anyway, the registry entry rides in the v1 image (034).
3. *The background writer* (kimgbg.sh) runs kk.image in its own process with the caller's
   arguments and caller file, so `__kk_im_reqf` is the same request. *The simulations* (the
   subshell kk._img__sim, the fresh-process kk._img__kidsim / chainsim, the m1 kid) apply the
   written image and compare state; they decide no lazy set, and the registry table they
   compare is restored by the image as the writer had it. Nothing to pass.
4. *Chained* (P loaded before, maybe from a v2 image): the request is this call's units only.
   P's classes are no candidates, so an `--own` name of a P class is ignored, exactly as an
   `--eager` name of one (§7.2 / README: "cannot make a class of P eager"); P's lazy/eager
   split is not touched. An eager class of the request (by either hint) that derives from a
   lazy class of P gets the `l` entries for that class and its ancestors as before (034 lzs:
   `--own TS2 TPt`, TS2 : lzb's TMid → `l` TMid, TBase; TPt stays lazy).

**Byte-identical without `--own`** (before the kcl line was added). The live tree copied to
scratch `p5/bi/kb`; with kkore HEAD 07c8d14 (`old`) and with the change (`new`), the same
nine images written in fresh processes (Git-bash 5.3.15, dates mode, every file's mtime
fixed): fv.dlg v2 and v1, fv.serve v2, tstringlist v2 and v1, chained fv.serve v1 over
fv.dlg, chained fv.dlg v2 and v1 over tstringlist, chained thashset v2 over tstringlist.
`cmp` after replacing the nonce and the write time: all nine identical (39 KB to 1.7 MB).
(Chained fv.serve v2 over fv.dlg is refused on both sides, pre-existing:
`V:__FV_VW_OWNER differs`, a pid-valued variable.)

**Classes per request** (Git-bash 5.3, lazy classes each call evaluated from a v2 image hit;
scratch `p5/probe`, L2's harness; "before" = the change in kkore, kcl at HEAD):

| request | before (c) | after (c) |
|---|---|---|
| fvdlg start | eager 6 (TApplication TBackground TDesktop TGroup TProgram TView), 27 of 33 lazy | eager 10 (+ TDialog TDlgApp TFrame TWindow), 23 of 33 lazy |
| fvdlg msgbox, yesno | TButton TDialog TDlgApp TFrame TStaticText TWindow (6) | TButton TStaticText (2) |
| fvdlg msgbox --title --backtitle | + TDlgTitle (7) | + TDlgTitle (3) |
| fvdlg msgbox --scrolltext | TButton TDialog TDlgApp TDlgText TFrame TListViewer TScrollBar TWindow (8) | TButton TDlgText TListViewer TScrollBar (4) |
| fvdlg infobox | TDialog TDlgApp TFrame TStaticText TWindow (5) | TStaticText (1) |
| fvdlg inputbox, passwordbox | msgbox's + TInputLine (7) | + TInputLine (3) |
| fvdlg menu, checklist, radiolist | msgbox's + TDlgList TListBox TListViewer (9) | + TDlgList TListBox TListViewer (5) |
| fvdlg gauge | TDialog TDlgApp TDlgGauge TFrame TStaticText TWindow (6) | TDlgGauge TStaticText (2) |
| fvdlg textbox | TButton TDialog TDlgApp TDlgText TFrame TListViewer TWindow (7) | TButton TDlgText TListViewer (3) |
| fvdlg usage error | none | none |
| fvserve start | eager 7 (TApplication TBackground TDesktop TGroup TProgram TServeApp TView), 27 of 34 lazy | the same |
| fvserve hello, every dlg kind, dialog, window, menubar | as §7.3 | the same, class for class |

Every fvdlg request that shows a dialog loaded all four `--own` classes before (c): none
loads fewer. The usage error loads none (known, accepted). The harness's `--no-tty=default`
row runs with `--fv-headless`, which shows the dialog (rc 255, no keys) and so loads them too
(before: TButton TDialog TDlgApp TFrame TStaticText TWindow; after: TButton TStaticText); a
real no-terminal answer loads none (§7.3, accepted). fv.serve: its start set and every session's
loads are unchanged; TDlgApp, TDialog, TFrame, TWindow stay lazy in its image.

**kcl.** fv.dlg.sh: `kk.lazy --eager --own TDlgApp TDialog TFrame TWindow || return` after the
plain line (which keeps the shared base TApplication TDesktop TBackground); fv.serve.sh
unchanged. fv.dlg 021: the hint row expects the ten eager classes (the plain three, the
`--own` four, the ancestors TProgram TGroup TView) and msgbox's loads `TButton TStaticText`;
the negative control damages TButton's text (TDialog is eager now; a damaged TStaticText does
not fail the msgbox: fv ignores the failed `.new`, rc 0 — so TButton, whose failure gives
rc 255). fv.serve 016: the hint row also requires lazy texts for all four `--own` classes.
READMEs (fv.dlg image section, fv.serve item 5's test note), CHANGELOG.

**Bench.** tools/bench/ci.conf: `SIDES="pre=kkore@07c8d14…,kcl@feccb7f… cur=pointer"` (both
pins: the new kcl line is refused by the old kkore), SUITES image fvdlg fvserve, ROUNDS 3,
the comment says what cur/pre shows. variants/lazy_fullhints.patch (option (b): the two
fv.dlg lines become one plain line with the full set) and lazy_nohints.patch (every hint
line removed) regenerated for the new fv.dlg.sh; `git -C kcl apply --check` passes for both.

**Tests.** kkore new 034_ImageLazyOwn (10 checks, ~1 min; 032 / 033 were left as they are,
033's usage-message row updated): `--own TO2` in lzo's own image (TO2 and its ancestor TO1
eager, the subclass TO3 and TO4 lazy, the hint in the registry); lzr loading lzo (every class
lazy, the registry still holds the hint); `kk.image lzr lzo` (lzo named: its hint holds);
`--eager` and `--own` side by side (a repeat counted once); `KBOOL_IMAGE_LAZY=off` (v1, the
registry entry held); a plain kk.uses only records, `kk.unit --forget` drops it; the errors
(outside a load, no class, a bad name — the unit fails —, a subshell of a load); chained lzs
over lzb (above); lzo from its image then lzt chained on top (written, then a hit: both
entries, each held in its own image); the undo of lzt (its hook fails): lzt's entry gone
before the fallback kk.uses, lzo's kept. kcl fv.dlg 021 (26) and fv.serve 016 (26): the hint
rows above.

**Suites.** Git-bash 5.3.15: kkore 1-20 822, 21-27 265, 28-34 194; kklass 157 30; kcl/tests
8-12 174, 13-16 104; fv.dlg 1-4 328, 5-9 288, 10-12 57, 13 35, 14-20 138, 21 26; fv.serve 1-8
348, 9-16 142. All pass. (A first fv.dlg 1-12 run as a background task with an inherited
stdin printed nothing and its group outlived `timeout 295` by ~28 min; with `< /dev/null`
the same files pass in three runs; no strays left.) Cygwin 5.2.21: kkore 1-14 680, 15-24
318, 25-29 212 of 215 — the three failures are 029's watch-mode / leftover-writer timing rows
under the threaded run; 029 alone then 43/43 —, 30-34 70; kklass 157 30; fv.dlg 13 35, 21 26;
fv.serve 1-8 335, 9-16 142; kcl/tests 8-9 28, 10-11 98, 12-13 82, 14-16 70 (16_ReadLocale
included). ShellCheck 0.11.0 guard lists: BASE on the seven changed .sh files, STRICT on
kuse.sh, kimage.sh, fv.dlg.sh: clean. The read lints kkore 030 and kcl 016 pass (in the
runs above).

**Open.**
1. CI bench (ci.conf above) for the timing: the laptop table says what loads, not what it
   costs; §7.5's rule row (msgbox hit ≤ 0.85 on the ubuntu host) is the one to read on cur.
2. The no-UI requests (a usage error, `--no-tty=default` without a terminal) now pay for
   ten eager classes instead of six.

### 7.10 (c) on CI (kbool f390e8d; CI 49279228904 green; bench 49279201610, pre = kkore 07c8d14 + kcl feccb7f vs cur)

cur/pre, one run, interleaved: image.hit.fvdlg.lazy.msgbox 0.94-0.97; dlg1.proc.msgbox.image.lazy
.frame 0.95-0.97, exit 0.95-0.98; srv.start.hello.lazy 1.00 on every Linux/Windows row (fvserve
untouched, as designed); image.hit.fvdlg.lazy (the start alone, 4 more eager classes) 1.02-1.05;
v1 hit 1.00. macOS rows noisy (0.79-0.96), not used.
