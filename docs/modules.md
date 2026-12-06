# Scaffolding and maintaining modules

[Back to the README](../README.md)

## `ngen.newmodule()` - graphical new-module wizard

`ngen.newmodule()` opens a graphical wizard (a `uifigure` form) that collects
the manifest fields, previews the `module.json` with the Preview button and,
on Create, scaffolds a complete module (the full tree plus an nmm-complete
`module.json`). It uses the same scaffolding as `ngen.module` +
`nmm('init')`, so the same core works headless for scripts and machines with no
display:

```nelson
result = ngen.newmodule('Gui', false, 'Destination', tempdir(), 'Name', 'mytoolbox', ...
  'Title', 'My Toolbox', 'Version', '1.0.0', 'License', 'MIT', 'Kind', 'macro', 'Force', true);
```

`result` carries `.created`, `.path`, `.manifest` and `.warnings`. The wizard
path requires a display; without one, pass `'Gui', false` with the options.

The wizard remembers the last destination and pre-fills it on the next run. An
inline status line shows the first validation problem on Preview/Create
(instead of only a modal). A Localizable (i18n) checkbox scaffolds the module
localization-ready (the `'I18n'` option, see `ngen.module`). After a successful
Create, an Open folder button reveals the new module in the OS file browser. The
headless core (`'Gui', false`) accepts the same `'I18n'` option.

## `created = ngen.module(NAME, DESTINATION)`
## `created = ngen.module(NAME, DESTINATION, 'Kind', 'macro' | 'builtin')`

Scaffold a new Nelson module named `NAME` under the existing directory
`DESTINATION`, from an embedded template. `NAME` must be a valid identifier
(`[A-Za-z_][A-Za-z0-9_]*`); `DESTINATION` must be an existing directory;
`DESTINATION/NAME` must not already exist (ngen never overwrites). The created
path is returned as an optional output.

`'Kind'` selects the profile (default `'macro'`). The following name-values
apply to `ngen.module`, `ngen.blocklib` and `ngen.coremodule`:

- `'Force'` (default `false`): when the target already exists, remove and
  regenerate it instead of raising `ngen:targetAlreadyExists`.
- `'DryRun'` (default `false`): write nothing and return a cellstr of the paths
  that would be created.
- `'TemplateDir'` (default `''`): a user template tree that overrides the
  embedded template of the matching kind. See
  [user-extensible templates](#user-extensible-templates).

The same three verbs also accept metadata name-values that populate the
generated manifest (`module.json`, or `library.json` for `ngen.blocklib`) and
the generated file-header SPDX line (`ngen.extension` passes them through to
`ngen.module`):

- `'Author'` (default `''`): when non-empty, add an `"author"` field to the
  manifest.
- `'License'` (default `'LGPL-3.0-or-later'`): an SPDX license identifier
  written to the manifest and to every generated file-header
  `SPDX-License-Identifier` line.
- `'Description'` (default the template text): the manifest `description`
  (the `comment` for an nflow `library.json`).
- `'Version'` (default `'1.0.0'`): the manifest `version` and the
  `<name>_version()` return value.

Invalid values are rejected
(`ngen:invalidLicense` / `:invalidVersion` / `:invalidText`).

`ngen.module` and `ngen.newmodule` also accept a localization flag:

- `'I18n'` (default `false`): scaffold the module localization-ready. It emits
  the `i18nHelpers('register', ...)` / `i18nHelpers('unregister', ...)` blocks
  into `etc/startup.m` / `etc/finish.m`. These blocks are guarded by
  `isdir(<module>/locale)`, so they do nothing until catalogs exist. It also
  seeds empty `locale/<name>-errors-en_US.json` and `locale/<name>-ui-en_US.json`
  stubs. The module's own `"<name>:*"` error/warning templates and `_()` /
  `_W()` strings can then be translated; fill and refresh the catalogs with
  `ngen.i18n`.

```
ngen.module('mymod', tempdir(), 'DryRun', true)   % preview, writes nothing
ngen.module('mymod', tempdir(), 'Force', true)    % overwrite if it exists
ngen.module('mymod', tempdir(), 'Author', 'Jane Doe', 'License', 'MIT', ...
  'Description', 'My module.', 'Version', '2.1.0')
ngen.module('mymod', tempdir(), 'I18n', true)     % localization-ready (see ngen.i18n)
```

Every generated `module.json` is nmm-ready. It carries the exact schema the
module manager validates (a top-level `"module"` short name, `"platforms"`, a
top-level `"nelson"` version range and a plain name-to-constraint
`"dependencies"` object), and the generated `builder.m` makes the directory an
nmm local module. A newly scaffolded module can be passed directly to
`nmm('install', ...)` / `nmm('package', ...)` / `nmm('publish', ...)` with no
post-processing. A macro module needs no toolchain; a builtin module needs its
native gateway compiled first.

- `'macro'`: a pure-`.m` Nelson module:

  ```
  NAME/
    module.json           ("builtin": false, nmm-ready)
    loader.m
    builder.m             (nmm local-module builder)
    etc/{startup,finish}.m
    functions/NAME_version.m
    tests/test_NAME.m
    help/{en_US,fr_FR}/xml/chapter.xml
    README.md
  ```

- `'builtin'`: a module with a C++ builtin layer (the empty container; fill it
  with `ngen.gateway`):

  ```
  NAME/
    module.json           ("builtin": true, nmm-ready)
    loader.m
    builder.m             (nmm local-module builder)
    etc/{startup,finish}.m (startup registers the gateway with addgateway once
                           it is built; until then it prints a one-line notice
                           and loads the macros, help and tests only)
    functions/NAME_version.m
    builtin/cpp/README.md         (populated by ngen.gateway)
    builtin/include/README.md     (populated by ngen.gateway)
    src/cpp/README.md             (your hand-written native sources)
    src/include/README.md         (your hand-written native headers)
    build_gateway.m       (example ngen.gateway driver)
    tests/test_NAME.m     (asserts NAME_version() equals the 'Version' option)
    help/{en_US,fr_FR}/xml/chapter.xml
    README.md
  ```

  ```
  ngen.module('mymod', tempdir(), 'Kind', 'builtin');
  % then edit build_gateway.m and run it to generate builtin/cpp + builtin/include
  ```

  The `CMakeLists.txt` is not shipped in the module: it is generated by the
  Nelson macro `dlgeneratemake` in `build/` each time `builder.m` (or
  `ngen.build`) runs, then `dlmake` compiles it, and `libnls<Name>_builtin` is
  copied into `builtin/`.

**Hygiene files.** Every module scaffolded by `ngen.module`, `ngen.coremodule`
and `ngen.newmodule` also gets the standard project files, filled in from the
manifest metadata:

- `LICENSE`: the full license text for the chosen SPDX id. ngen ships the
  canonical texts for `MIT`, `LGPL-3.0-or-later` (default), `BSD-3-Clause`,
  `Apache-2.0` and `GPL-3.0-or-later` under `templates/licenses/`. The year and
  author are filled in for the fill-in licenses (MIT / BSD / Apache), and an
  `Apache-2.0` module also gets a `NOTICE`.
- `CHANGELOG.md`: a [Keep a Changelog](https://keepachangelog.com) file with an
  initial `[<version>] - <date>` entry.
- `.gitignore`: build output (`bin/`, `x64/`, `*.obj`, `*.dll`, `*.lib`,
  `*.pdb`, CMake caches, MSBuild `*.tlog`, editor/OS noise, ...).
- `.editorconfig`: utf-8, lf, trim trailing whitespace, final newline, a
  2-space indent (`.m`/C/C++ at 4).
- `.github/workflows/tests.yml`: a minimal GitHub Actions workflow that loads
  Nelson and runs `test_run('tests')`. It is a starting point; adjust the
  "Set up Nelson" step to your environment.

An unknown SPDX id still gets a `LICENSE` naming it and pointing at the canonical
text. `DryRun` lists these files without writing anything.

## `created = ngen.coremodule(NAME, NELSON_ROOT)`
## `created = ngen.coremodule(NAME, NELSON_ROOT, 'Kind', 'macro' | 'builtin', 'Core', true | false)`

Scaffold a new internal Nelson module named `NAME` inside the Nelson source
tree rooted at `NELSON_ROOT` (a directory that contains `modules/CMakeLists.txt`)
and wire it into the Nelson build. This differs from `ngen.module`, which
produces a self-contained, relocatable external module: `ngen.coremodule`
generates a module that lives in `NELSON_ROOT/modules/NAME` and is part of
Nelson itself.

`NAME` must be a valid identifier; `NELSON_ROOT` must be an existing Nelson
tree (else `ngen:notANelsonTree`); `NELSON_ROOT/modules/NAME` must not
exist and `NAME` must not already be wired (else `ngen:targetAlreadyExists`
/ `ngen:alreadyWired`).

`'Kind'` selects the profile (default `'macro'`); `'Core'` (default `false`)
chooses whether the module is a core (always-built) or an optional
(`WITHOUT_<NAME>_MODULE` gated) module.

The internal boilerplate differs from the external templates. Where an external
module resolves its own location, an internal one uses `nelsonroot()` and the
two-argument `modulepath`:

| file | external (`ngen.module`) | internal (`ngen.coremodule`) |
| --- | --- | --- |
| `loader.m` | `addmodule(fileparts(nfilename('fullpath')), 'NAME')` | `addmodule([nelsonroot() '/modules/' 'NAME'], 'NAME')` |
| `etc/startup.m` | `addpath([modulepath('NAME'), '/functions'], '-frozen')` | `addpath(modulepath('NAME', 'functions'), '-frozen')` |
| `etc/finish.m` | `rmpath([modulepath('NAME'), '/functions'])` | `rmpath(modulepath('NAME', 'functions'))` |
| `CMakeLists.txt` | standalone parameterized build (`-DNELSON_ROOT`) | in-tree `nelson_install_module_data` (macro) / builtin library target (builtin) |

The builtin profile also emits a sample builtin (`NAME_sum`) generated with
`ngen.gateway` (modern `ArrayOf` API), a native `NAME_sum.c` stub so the module
links, and the hand-maintained Windows project
`builtin/c/nlsNAME_builtin.vcxproj` (+ `.filters`) that Nelson keeps separately
from CMake ("double wiring").

`ngen.coremodule` edits the four authoritative build files, idempotently and
anchor-verified:

1. `modules/CMakeLists.txt`: appends lowercase `NAME` to `_core_modules`
   (Core) or uppercase `NAME` to `_optional_modules_upper` (optional).
2. `CMake/OptionsConfig.cmake`: appends uppercase `NAME` to `_options_modules`
   (optional modules only; core modules are not listed there).
3. `modules/modules.m.in`: adds `{'NAME', true};` (Core) or
   `{'NAME', @WITH_NAME_MODULE@};` (optional).
4. `modules/modules.iss`: adds `#include "NAME/module.iss"`.

```
ngen.coremodule('mytoolbox', '/path/to/nelson', 'Kind', 'builtin', 'Core', false);
```

> **Windows `.sln` caveat.** The CMake wiring above is the authoritative,
> cross-platform build and is always applied. The hand-maintained
> `NelSon.sln` is not edited automatically, because editing the GUIDs in its
> BOM/CRLF text is fragile. The `nlsNAME_builtin.vcxproj` (+ `.filters`) are
> generated; adding the single `.sln` reference is a manual step
> (Visual Studio: File > Add > Existing Project). `ngen.coremodule` prints this
> step for the builtin profile when a `NelSon.sln` is present.


## `artifacts = ngen.build(MODULEDIR)`

Detect the toolchain and compile a generated module or plugin rooted at the
existing directory `MODULEDIR`, so that it can be loaded after generation.
The kind is auto-detected:

- a `library.json` with a non-empty `"native"` field: nflow plugin build
  (cmake configure + build + install; the plugin lands next to `library.json`);
- otherwise, a `module.json` with `"builtin": true`: builtin module build, done
  like the generated `builder.m`. Nelson's `dlgetnelsonincludes` /
  `dlgetnelsonlibraries` give the SDK, the Nelson macro `dlgeneratemake`
  generates the `CMakeLists.txt` in `build/` (none is shipped in the module) and
  `dlmake` compiles every `*.c` / `*.cpp` of `src/cpp` and `builtin/cpp`. An optional
  `external_libs.json` adds third-party includes and libraries. Unlike
  `builder.m`, `ngen.build` always rebuilds; the gateway library is copied to
  `builtin/` under the name `addgateway` resolves;
- otherwise `ngen:nothingToBuild` is raised.

`ngen.build` returns a cellstr of the built artifact path(s). It requires cmake
(on `PATH` or the standard Windows install location; `dlmake` drives it too), a
C/C++ compiler configured for Nelson (`havecompiler()`) and the Nelson SDK
libraries. When the toolchain is absent, it raises an error whose identifier
starts with `ngen:toolchainNotFound`. A builtin module with no native source
yet (a fresh scaffold) raises `ngen:nothingToBuildNoNativeSources`.

```
created = ngen.module('mymod', tempdir(), 'Kind', 'builtin');
% ... author native sources + ngen.gateway(FUNCTIONS, created) ...
artifacts = ngen.build(created);   % {'.../mymod/builtin/libnlsMymod_builtin.dll'}
```

## `removed = ngen.clean(MODULEDIR)`

Remove the build artifacts of a generated module and return a cellstr of the
paths removed. `ngen.clean` deletes only what a build produces, never sources or
the generated tracked files.

Removed: the cmake out-of-source build tree(s) and the MSBuild output trees
(`build/`, `builds/`, `bin/`, `x64/`, `Win32/`, `Debug/`, `Release/`,
`CMakeFiles/`, `CMakeScripts/`, `_deps/` and `.vs/`, removed whole); object /
linker / compiler byproducts by extension (`.o .obj .lo .slo .a .la .so`
and `.so.*`, `.dylib .dll .lib .exp .pdb .ilk .idb .gch .pch`, and the MSBuild /
VS noise `.tlog .log .lastbuildstate .user .suo .opendb` and `*.VC.db`; for
example the `builtin/c/*.obj` / `*.tlog` / `*.pdb` / `*.exp` / `*.lib`
byproducts and the compiled `builtin/libnls<Module>_builtin` gateway); and the
cmake caches `CMakeCache.txt`, `cmake_install.cmake`, `CTestTestfile.cmake` and
`install_manifest.txt`. These are exactly the categories the module's own
`.gitignore` marks as build output.

Never removed: the source and generated tracked files (`module.json`,
`library.json`, `loader.m`, `builder.m`, `CMakeLists.txt`, the generated
`Gateway.cpp`, and the whole `functions/`, `help/`, `tests/`, `etc/` and
`.github/` subtrees, which are never descended into). `'DryRun'` (default
`false`) returns the would-be-removed list without deleting anything.

```
planned = ngen.clean('/path/to/mymod', 'DryRun', true);   % list, delete nothing
removed = ngen.clean('/path/to/mymod');                    % remove build artifacts
```

## `report = ngen.publish(MODULEDIR)`

Validate a generated module, package it into a `.nmz` and publish it into a
local nmm registry, in one call.

1. `MODULEDIR` must be a module directory (a `module.json` is required; a block
   library is not publishable), else `ngen:moduleRequired`.
2. the module is validated with `ngen.doctor`; any doctor error aborts the publish
   with `ngen:doctorErrors` (fix the module first);
3. for a `"builtin": true` module, `ngen.build` is run first (unless `'Build'` is
   `false`) so the native gateway is compiled before packaging;
4. the module is packaged with `nmm('pack', ...)` into a `.nmz` and published into
   the local registry with `nmm('publish', ...)`.

Options: `'Registry'` (a local `registry.json` path, exported as
`NELSON_NMM_REGISTRY` for the publish and restored afterwards; a real publish
requires one, else `ngen:registryRequired`), `'Build'` (default `true`),
`'DryRun'` (default `false`: report what would be published, writing no `.nmz` and
touching no registry) and `'Dest'` (default: the parent of `MODULEDIR`, where the
`.nmz` is written). Returns a struct with `.module`, `.dir`, `.dry_run`, `.built`,
`.registry`, `.package` and `.publish`.

```
m = ngen.module('mymod', tempdir());
report = ngen.publish(m, 'Registry', '/path/to/registry.json');
% report.package -> '.../mymod-all-1.0.0.nmz', report.publish.published -> true
```

The full sequence is: generate a module (`ngen.module` / `ngen.wrap` / ...),
build it (`ngen.build`, for a builtin), then publish it (`ngen.publish`) into a
local registry others can install from.

## `created = ngen.addmacro(MODULEDIR, FUNCNAME)`

Add a new `.m` function skeleton named `FUNCNAME` to the existing generated
module `MODULEDIR`. The file is written under the module's `functions/`
directory, respecting a package layout: when the module uses a single
`functions/+PKG` package (a package named after the module is preferred), the
function joins that package; otherwise it is written flat under `functions/`.
Adding a function whose name already exists raises
`ngen:targetAlreadyExists`. Returns the created file path.

```
ngen.addmacro('/path/to/mymod', 'do_something');
% -> /path/to/mymod/functions/do_something.m
```

## `ngen.addbuiltin(MODULEDIR, FUNCTIONS)`

Add one or more builtins to an existing builtin module `MODULEDIR` (a module
layout with `builtin/cpp` and `builtin/include`). For every new function this
emits its `<name>Builtin.cpp` and `<name>Builtin.hpp`, then regenerates
`builtin/cpp/Gateway.cpp` for the union of the builtins already in the module
and the new ones, so the previously generated builtins are preserved. The
existing set (and the gateway/module name) is discovered by scanning
`builtin/include/*Builtin.hpp` and the current `Gateway.cpp` (the module name
falls back to `module.json`). `FUNCTIONS` accepts the same struct-array / `.json`
file / directory-of-`.json` forms as `ngen.gateway`. A `MODULEDIR` that is not a
builtin module raises `ngen:notABuiltinModule`; a new function whose name
clashes with an existing builtin raises `ngen:builtinAlreadyExists`.

```
ngen.addbuiltin('/path/to/mymod', NEW_FUNCTIONS);   % Gateway.cpp keeps the old builtins too
```

## `renamed = ngen.rename(MODULEDIR, NEWNAME)`

Rename the generated module `MODULEDIR` to `NEWNAME`: move the module directory
to `<parent>/NEWNAME` and update every internal reference so the module keeps
loading under the new name. Updated: `module.json` (title and matching
keywords); `loader.m` (both the external `addmodule(fileparts(...),'NAME')` and
the internal `addmodule([... '/modules/' 'NAME'],'NAME')` forms); `etc/startup.m`
/ `etc/finish.m`; `builder.m` (the module name and its `NAME_` local
functions); the `modulepath('NAME')` call of `functions/<old>_version.m` (the
file keeps its name); and, for a builtin module, the `Gateway.cpp` gateway name
plus the module name / `libnls<Cap>_builtin` naming in a hand-written
`CMakeLists.txt` when present and the hand-maintained
`builtin/c/nls<Cap>_builtin.vcxproj` (+ `.filters`, which are also renamed). The
generated builtin wrapper sources are not renamed: their names come from each
builtin's own `NELSON_NAME`, not from the module name. The operation is
anchor-checked and idempotent; renaming onto an existing target directory raises
`ngen:targetAlreadyExists`. Returns the new module path.

```
ngen.rename('/path/to/oldname', 'newname');   % -> /path/to/newname, all refs updated
```

## `report = ngen.doctor(MODULEDIR)`

Validate the structure and manifest of a generated module (or nflow block
library) and return a report struct with `.ok` (logical), `.errors` and
`.warnings` (both cellstr). The kind is auto-detected: a directory with a
`library.json` is validated against the nflow block-library schema (required
`id`, `title`, `version`, `format` and one of `native` | `builtin`, and each
`blocks[]` entry's `type`, `label`, non-empty `phases` and at least one port);
otherwise a `module.json` is expected and the module layout is checked
(`module.json` valid JSON with the required fields; `loader.m`, `etc/startup.m`
and `etc/finish.m` present and referencing the module name; `functions/` present;
a `"builtin": true` module also has `builtin/cpp`, `builtin/include`, a
`Gateway.cpp` and a `CMakeLists.txt`). Missing `tests/` and `help/` are warnings.

With `'Fix', true`, the module problems that can be repaired safely are repaired
before the report is produced, and each repair is listed in `.fixed`: regenerate
`loader.m`, add missing required `module.json` fields, create the `tests/` and
`help/` skeletons, and add the missing hygiene files (`LICENSE`, `.gitignore`,
`.editorconfig`, `CHANGELOG.md` and the `.github/workflows/tests.yml` CI
workflow) from the same templates the scaffolding uses. License and author are
taken from `module.json`, and a hygiene file that is already present is never
overwritten. Missing hygiene files are reported as warnings when not fixing, and
a second run reports the fixed items clean. Source that ngen cannot know (a
`Gateway.cpp`, a `CMakeLists.txt`, `functions/`) is never generated.

Called with no output, `ngen.doctor` prints a compact pass/fail summary (the
`OK`/`FAILED` status with the error, warning and fixed lines) instead of
returning the struct. Called with an output, it returns the report struct
described above.

```
r = ngen.doctor('/path/to/mymod');
if ~r.ok, disp(r.errors); end
ngen.doctor('/path/to/mymod', 'Fix', true);   % also backfills missing hygiene files
ngen.doctor('/path/to/mymod');   % prints the compact summary
```

## `report = ngen.lint(MODULEDIR)`

Run convention checks over the `.m` / C / C++ sources of a generated module
and return the same report shape (`.ok`, `.errors`, `.warnings`). Errors:
non-ASCII bytes, an unsubstituted `@NGEN_*@` template token, a reference to a
proprietary tool name, and a `.m` primary function name that does not match its
file name. A source file without an SPDX license header is a warning.

Called with no output, `ngen.lint` prints a compact pass/fail summary instead
of returning the struct. Called with an output, it returns the report struct.

```
r = ngen.lint('/path/to/mymod');
ngen.lint('/path/to/mymod');   % prints the compact summary
```

## `ngen.config(...)` - persistent preferences

Store persistent user preferences for ngen as a small JSON file under the Nelson
preferences directory (`prefdir()/ngen_config.json`). Every access is guarded, so
a missing or corrupt file is treated as empty and never throws.

```
ngen.config('set', 'Author', 'Jane Doe');   % store a value
v = ngen.config('get', 'Author');           % read one value ('' when unset)
s = ngen.config();                           % the whole struct
ngen.config('reset');                        % clear every value
```

Known keys: `Author` (default author line), `License` (SPDX id), `Nelson`
(required Nelson version range, e.g. `>=2.0.0`), `Kind` (`macro` / `builtin`) and
`Registry` (package registry URL). These preferences prefill the scaffolding
verbs (`ngen.module`, `ngen.coremodule`, `ngen.newmodule`, `ngen.extension`,
`ngen.wrap`, `ngen.addmacro`): a configured value fills an option the caller left
unset, and an explicit argument always wins. When a key is unset, the built-in
default applies. The environment variable `NGEN_CONFIG_FILE` overrides the file
location (used to isolate tests or force an empty configuration).

## `info = ngen.info(MODULEDIR)`

Read-only inspector. It returns (and, with no output, prints an aligned summary
of) the essentials of a module: `kind` (`macro` / `builtin`, from the
`module.json` `builtin` flag), `title`, `version`, `license`, the required
Nelson version range, the dependency names, the number of public functions (the
`.m` files under `functions/`, excluding any `private/` subtree), the number of
registered builtins, and the `ngen.doctor` error/warning counts. Nothing is
written or modified.

```
m = ngen.module('mymod', tempdir());
ngen.info(m)         % prints the summary
s = ngen.info(m);    % s.kind, s.functions, s.builtins, s.errors, ...
```

## `report = ngen.diff(MODULEDIR)`

Read-only regeneration preview. It re-derives the module's generated gateway
artifacts from the builtins currently on disk and diffs them against the on-disk
files without writing anything. It is the read-only complement of `DryRun` /
`Force`. Only the artifacts ngen can re-derive losslessly from the module's own
state are compared: `Gateway.cpp` (the builtin table) and each
`<name>Builtin.hpp` declaration header. The per-builtin `<name>Builtin.cpp`
bodies are not previewed (their type information is not recoverable from the
generated sources alone). A macro module yields an empty diff. Returns a struct
with `.path`, `.clean`, `.changed` (relative artifact paths) and `.files`
(`.name` / `.status` / `.diff`); with no output, a readable summary and unified
diffs are printed.

```
ngen.diff(b)         % "no changes: the generated artifacts are up to date."
r = ngen.diff(b);    % r.clean, r.changed, r.files(k).diff
```

## `report = ngen.status(MODULEDIR)`

Read-only freshness view. It lists the generated artifacts (`Gateway.cpp`, the
builtin project / `CMakeLists.txt`) and, from `ngen.info` plus file modification
times, reports whether each is `up-to-date`, `stale` (a source is newer than the
artifact) or `missing`. Sources are the module manifest, the `<name>Builtin.hpp`
headers and any `.json` descriptors. Returns a struct with `.path`, `.kind`,
`.ok` (true when nothing is stale or missing) and `.items` (`.name` / `.state` /
`.artifact` / `.newestSource`); with no output, a table is printed.

```
ngen.status(b)       % prints a table: Gateway.cpp   up-to-date   ...
s = ngen.status(b);  % s.ok, s.items(k).state
```

## Prompt completion

The ngen verbs are package-member functions (`functions/+ngen/<verb>.m`). Once
the module is loaded (its `functions/` directory on the path), Nelson's
`text_completion` module indexes them under their fully-qualified name and
completes them at the prompt: type `ngen.` and press <kbd>Tab</kbd> to list
`config`, `diff`, `status`, `module`, `wrap`, ... This works through the built-in
dynamic path indexing. There is no completion-registration API and ngen needs
no code for it; a new `+ngen/<verb>.m` verb completes automatically.
`test_ngen_completion` checks this behavior via the `completion` builtin.

## `ngen.help()`
## `list = ngen.help()`

List every ngen verb with a one-line description. With no output, an aligned
list is printed; with an output, a struct array (`.name`, `.summary`) is
returned. Each one-line description is taken from the verb's help page (the
`short_description` of its XML), so the list stays in sync with the docs.

```
ngen.help()          % prints: ngen.module - Scaffold a new Nelson module. ...
d = ngen.help();     % d(k).name, d(k).summary
```

## `names = ngen.templates()`
## `names = ngen.templates('TemplateDir', USERDIR)`

<a id="user-extensible-templates"></a>
List the scaffolding profiles. With no option, the embedded templates are
discovered by scanning `templates/` and returned as a sorted cellstr, e.g.
`{'builtin', 'coremodule/builtin', 'coremodule/macro', 'macro', 'nflow'}`.

**User-extensible templates.** `ngen.module`, `ngen.blocklib` and
`ngen.coremodule` accept a `'TemplateDir'` option pointing at a user template
tree. When it contains a subtree matching the requested kind (`macro`,
`builtin`, `nflow`, or `coremodule/macro` / `coremodule/builtin`), that user
template is rendered instead of the embedded one; a kind absent from the user
tree falls back to the embedded template. Without the option, the embedded
templates are used. `ngen.templates('TemplateDir', USERDIR)` lists both the
embedded and the user templates, each labeled with its source
(`'<id> [embedded]'` / `'<id> [user]'`).

```
% custom-template tree:  mytemplates/macro/{module.json.in, loader.m, functions/...}
ngen.module('mymod', dest, 'TemplateDir', 'mytemplates');   % uses mytemplates/macro
ngen.templates('TemplateDir', 'mytemplates')                % -> {..., 'macro [user]'}
```


## `v = ngen.version()`
## `v = ngen.version(MODULEDIR)`
## `v = ngen.version(MODULEDIR, 'bump', 'major' | 'minor' | 'patch')`

With no argument, return the `ngen` version string. With `MODULEDIR`, return
that module's `module.json` version (read-only). With `'bump'`, increment the
requested semver component of the module version (a `major`/`minor` bump zeroes
the lower components), write it back into `module.json` (preserving the file
formatting), and prepend a dated entry to the module's `CHANGELOG.md` (created
if missing). It returns the new version and raises `ngen:invalidVersion`
when the existing version is not semver.

```
m = ngen.module('mymod', tempdir());
ngen.version(m)                       % -> '1.0.0'
ngen.version(m, 'bump', 'patch')      % -> '1.0.1', module.json + CHANGELOG updated
```

## `report = ngen.watch(TARGET, ...)`

Watch the file `TARGET` and re-run a generator whenever its modification time
changes. It is a polling loop that sleeps `'Interval'` seconds between checks.
It stops when a run budget is reached (`'MaxRuns'` / `'Once'`), when a
wall-clock `'Timeout'` expires, or when the target is removed. At the prompt,
Ctrl-C also stops it. The default action re-runs `ngen.fromheader(TARGET)`
(toolchain-free); pass `'Action'` for `ngen.wrap`, `ngen.gateway` or any custom
step. `'RunOnStart'` regenerates once immediately. It returns `.target`,
`.runs`, `.stopped` and `.results`.

```
h = [tempdir(), 'lib.h'];
filewrite(h, {'int add(int a, int b);'});
ngen.watch(h, 'Once', true, 'RunOnStart', true);   % regenerate once, then stop
ngen.watch(h, 'Action', @() ngen.wrap(h), 'MaxRuns', 10);  % rebuild on each edit
```
