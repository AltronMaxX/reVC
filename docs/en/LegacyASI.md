# Experimental ABI for original ASI plugins

[Русский](../LegacyASI.md)

November 7 update: added a profile for the unmodified VC Weapon Wheel from the
specific archive supplied by the user. The user confirmed that the wheel opens.
For further checks and limitations, see [ModCompatibility.md](ModCompatibility.md).
In particular, this does not add support for arbitrary ASIs on x64/WGPU or
inside a native Linux ELF process.

Status: the limited Vice City 1.0 EN ABI has been extended for the unmodified
Amazing Snapshot VC v1.1. **Testing this mod in the actual game is not yet
complete.** Compilation, static auditing, and project-owned fixtures are no
substitute for that test. This is not general compatibility with all ASIs for
the original game.

This is a separate Windows MSVC x86 build for D3D9/OpenGL. An experimental
package runs this Windows x86 build on Linux through Wine; it does not load
PE32 DLLs into an ELF process. Regular x64/WGPU and native Linux builds do not
include the ABI code. A Windows x86 DLL cannot run inside a native x64 process;
the resource Mod Loader remains independent.

## How it works

ASI code is not rewritten or recompiled for reVC. The compatibility layer
provides a small common subset of the Vice City 1.0 EN address ABI: original
addresses, patchable `CALL` sites, and call adapters. Support should grow
through the shared ABI table, but each binary still needs compatibility testing.

| Supported part of the profile | Implementation |
| --- | --- |
| Four events | Init RW `0x4A5B6B`, Shutdown RW `0x4A5B8E`, Game Process `0x4A5DA0`, Drawing `0x4A61D6`; `CALL rel32` + `RET`, with support for hook chains |
| 17 functions | Timer Suspend/Resume/Stop, user pause, cycles, and slow motion; setting, saving, restoring, and querying the clock; ForceWeather/ForceWeatherNow/ReleaseWeather; SetFOV |
| 43 scalar fields | A subset of CTimer, CClock, CWeather, CDraw, and CHud flags; see `globals` in `src/extras/legacy_asi.cpp` for the exact list |
| VC 1.0 detection by older SDKs | Four-byte marker `0x53E58955` at `0x667BF0`, not original executable code |
| Objects | Required original CCamera/CCam, CPad, mouse, and menu fields; six camera methods and GetPad; a position proxy for FindPlayerEntity |
| RenderWare/UI/audio | Framebuffer, raster, and image representations; four RwImage APIs with real pixel data; the CFont APIs the mod uses and PlayFrontEndSound |

Addresses were checked against [Plugin-SDK commit
15f15b60bbf74c106e1b496ff92c98764abf4605](https://github.com/DK22Pac/plugin-sdk/tree/15f15b60bbf74c106e1b496ff92c98764abf4605):
`plugin_vc/game_vc/{CTimer,CClock,CWeather,CDraw,CHud}.cpp`,
`shared/Events.h`, and `shared/GameVersion.cpp`.

## Compatibility launcher

The standalone x86 build has three files side by side:

| File | Purpose |
| --- | --- |
| `reVC.exe` | Launcher for a single child process it owns |
| `reVC-game.exe` | Small, fixed-base bootstrap with its own `.compat` section |
| `reVC-core.dll` | Game code loaded by the regular Windows DLL loader |

In the bundled archive, `reVC.exe` is the main game and the only public
Windows executable. The explicit `--legacy-asi` argument hands off to the
internal `reVC-legacy-runner.bin`, which launches only the validated
`reVC-legacy-bootstrap.bin`. These internal files correspond to `reVC.exe`
and `reVC-game.exe` in the standalone x86 build. Do not start the bootstrap
directly. This small 32-bit image is built with
`/BASE:0x400000 /FIXED /DYNAMICBASE:NO`: the Windows loader maps it at the
canonical addresses before the first thread runs. The required original
addresses are inside its dedicated, zero-filled `.compat` section, initially
read/write and non-executable. There is no longer any need to reserve these
addresses with VirtualAlloc after the process has started loading.

The bootstrap gives the core permission to use its own section exactly once.
The core checks the actual base, MEM_IMAGE type, the bounds and attributes of
`.compat`, the absence of overlap with native sections, and the launcher
capabilities. Writes and protection changes are limited to `.compat`; the
real headers and native sections do not become part of the mutable ABI range.
Memory owned by others is not released or overwritten, and no reservations
are placed over it. The launcher does not accept an arbitrary EXE path or PID.

This is a deliberate trade-off for a separate, opt-in bootstrap: **ASLR is
disabled for its main image**. ASLR for `reVC-core.dll`, its dependencies,
and regular builds is unchanged; DEP remains on. System security settings
are not changed. If a mandatory ASLR policy or an occupied address prevents
the fixed image from loading, launch must fail. There is no policy bypass,
release of someone else's allocations, or retrying until the layout happens
to work.

In the game build with a canonical main image (capability 2), ASIs are loaded
with normal `LoadLibraryEx`: `GetModuleHandle(NULL)` already returns the
real base, `0x400000`. This path does **not attach a debugger, replace the
IAT, or install TLS callbacks**.

A separate infrastructure fixture built from source (capability 1) retains
an alternative for a private arena and a high-base test EXE. Its launcher
attaches only to its own child process and adds a native TLS callback before
the ASI constructors, preserving existing callbacks. It changes supported
module-identity imports for this ASI only. This tests a different loader
path; it does not describe how the current game build starts.

Windows still handles imports, static TLS, SEH, CRT, and DllMain. The actual
main module, its PE headers, AEP, PEB, and DLL list are not replaced. The SDK
reads the real bootstrap's canonical base and the version marker at
`0x667BF0` in `.compat`. The separate AEP detector in the audited v1.1 is
informational on the tested path: the address wrapper does not use its result.
This is not a reason to patch the real entry point, nor does it guarantee
compatibility with other injector versions. ASIs are not patched on disk or
recompiled.

Within the supported `.compat` ABI range, adapter pages finish as RX, data
as RW, the marker as R, and unused pages as NOACCESS. No permanent RWX pages
are needed. Gaps on a used page cannot be protected at individual-field
granularity. This is **not a sandbox**.

Objects are separate, synchronized copies, not pointers to native reVC/librw
classes posing as original structures. A framebuffer read failure, such as
when the device is lost, must return a screenshot error, not false success.

## Important limitations

- SDK identity preparation was implemented after auditing the exact Amazing
  Snapshot v1.1 binary and checked with a project-owned fixture, but testing
  in the actual game is still pending. No version of Plugin-SDK/injector is
  guaranteed to work; the bootstrap's real PE headers are not a substitute
  for the complete original EXE.
- Other object fields, pools, vtables, D3D interfaces, additional game
  functions, arbitrary code patches, and signature scanning of the original
  image are not implemented. The entity proxy exposes position, not the
  entire object.
- Scalars and objects are synchronized on the main thread around supported
  events and API calls. Asynchronous access from ASI threads is unsupported:
  writes may race or be lost. Comparison with the previous snapshot preserves
  changes made by native functions called from an ASI handler.
- Known unsafe values are rejected: NaN/Inf, invalid booleans, a zero clock
  divisor, invalid hours/minutes/seconds or weather indices, negative time
  scales, and invalid FOV/aspect/clip values. The prototype limits time scale
  to 0–100 and time step to 0–1000; this also limits compatibility.
- Successfully loading a DLL only means its DllMain ran, not that the mod
  works. An unsupported ASI can crash the game, corrupt its state, or run
  arbitrary code with the user's permissions. A hash checks the ASI's
  identity, not its safety or its DLL dependencies.

Broad compatibility requires more coverage of shared object and RenderWare
APIs and a testable matrix of specific, unmodified binaries. Loading one mod
successfully does not mean others are supported.

## Building the prototype

Use a separate project directory with an ASCII path (Premake does not handle
Cyrillic paths well):

```powershell
.\premake5.exe --with-librw --with-legacy-asi --no-git-hash vs2022
msbuild build/legacy-asi/reVC-legacy-asi.sln /m:1 /p:Configuration=Release /p:Platform=win-x86-librw_d3d9-oal
# Alternatively, Platform=win-x86-librw_gl3_glfw-oal
```

The output is three files in `bin/<platform>-legacy/Release/`. The object
files, librw, and solution do not overwrite regular builds. The install path
in `GTA_VC_RE_DIR` is deliberately ignored. The package does not install
mods or start the game automatically.

CMake has an opt-in `-DREVC_WITH_LEGACY_ASI=ON` option, off by default. It
requires a separate MSVC Win32 build directory, OAL, and either D3D9 or
GL3/GLFW. Unsupported platforms and architectures are rejected at configure
time. There is no x86 WGPU support in the current dependencies. CMake puts the
output in `bin/legacy-asi/` inside the build directory, with an additional
configuration subdirectory for multi-config generators.

The experimental x86 OpenGL/GLFW variant is not included in the bundled
archive; it is available only as a local build.

## Linux through Wine

The bundled Windows WGPU and Linux amd64/WGPU archives already contain this
runtime in the game root. Run `reVC.exe --legacy-asi` or
`Launch-Legacy-ASI.cmd` on Windows, or `python3 ./reVC-legacy-asi` on
Linux. See [BundledMods.md](BundledMods.md) in the repository. The ASI
allowlist rules and the Linux Wine requirement still apply.

Standalone D3D9 x86 and Linux/Wine archives are no longer published: the main
archives already include the Windows x86 D3D9 runtime, its Mod Loader, and an
empty ASI allowlist. They contain no proprietary game data or third-party
ASIs. Extract the archive into a directory containing the complete Vice City
game data. The `*-x86.dll` files and `modloader-x86.asi` are needed in
Legacy mode; do not use them to replace x64 dependencies.

You need x86/x86_64 Linux, Python 3, and Wine with PE32 support (32-bit
components or WoW64, depending on the Wine build). Wine and its dependencies
are not installed automatically.

```sh
# Check the package only, without starting Wine or ASIs or creating a prefix.
python3 ./reVC-legacy-asi --check

# Explicitly launch the game and mods listed in legacy-asi/enabled.ini.
python3 ./reVC-legacy-asi

# Optional: set your own absolute path to the Wine prefix.
WINEPREFIX=/absolute/path/to/prefix python3 ./reVC-legacy-asi
```

The launcher selects the colocated `reVC-legacy-runner.bin` (or the previous
launcher in compatible older packages), validates all three components as
PE32 x86, and checks the canonical bootstrap. It runs Wine without shell/eval,
uses the package directory as its working directory, and preserves the game
arguments and exit status. To select a custom Wine, set
`REVC_WINE=/absolute/path/to/wine`; this takes one executable path, not a
string of flags. Pass game arguments after `--`.

The default is a separate Wine prefix,
`${XDG_DATA_HOME:-$HOME/.local/share}/reVC/legacy-asi-wine`, not `~/.wine`.
On explicit launch, only the missing parent directory of the default prefix
is created; Wine initializes the prefix itself. Existing prefixes are not
cleared, and `WINEARCH=win32` is not forced. System protections, ASLR
policy, DLL search flags, and Windows loader checks are not weakened.

Wine runs the Windows x86 game and the original ASI in the same compatible
process. The Linux ELF build still **does not load Windows ASIs with
dlopen**. Mods already tested on Windows need separate in-game testing under
Wine. Wine support does not extend the implemented game ABI or guarantee
that arbitrary mods work. ARM and x86 emulation are not included.

GitHub Actions checks runtime packaging and translations for the bundled
archives but does not start Wine. For a manual Wine/Xvfb check, use the probe
built from source in [Regression tests](#regression-tests). It checks the
canonical bootstrap, loading of three test ASIs, TLS/CRT/DllMain, the hook
chain, writing at an original address, and page protections. Neither the
game nor third-party mods are launched.

The probe was compiled locally on Windows with `/W4 /WX`; it was not run
under Linux/Wine here. This compilation is not a completed Linux test. An
attempt to run the canonical probe locally stopped in `CreateProcessW` with
Windows error 623 (`ERROR_ILLEGAL_DLL_RELOCATION`), before the probe core
or ASIs could load. The cause of the Windows refusal was not determined.
Protections and address requirements were not relaxed, and no alternative
launch was attempted after the refusal.

## Page checks and Wine diagnostics

In Wine 9, `VirtualQuery` reports a `VirtualProtect(PAGE_READWRITE)`
request for `SEC_IMAGE` as `PAGE_WRITECOPY`: this is a writable,
non-executable image page. The old probe incorrectly required the exact
`PAGE_READWRITE` value and could exit before loading ASIs. This behavior
is confirmed by the [Wine 9 source](https://github.com/wine-mirror/wine/blob/wine-9.0/dlls/ntdll/unix/virtual.c#L1517-L1521).
The probe, project-owned ASI fixture, and memory host now accept
copy-on-write only for writable `MEM_IMAGE`; this is not allowed for
private pages. The ownership, `MEM_COMMIT`, guard, R/RX/NOACCESS, and no-RWX
checks remain in place. The protections requested by the game ABI facade
have not been weakened.

Separately, `CALL/JMP rel32` was fixed: x86 adds to EIP modulo 2^32, so
an adapter in a DLL above 2 GiB is not out of reach. This rule does not
apply to x64. Regression tests check the displacement bits and arithmetic
boundaries without executing code at synthetic addresses.

`run_probe.py` prints stdout/stderr and a bounded report even on a
nonzero exit, unlike the old shell step with an early `set -e`. The report
includes the failing stage and actual page protections, type, and owner.
Success requires exit code 0, a new valid report, and all success fields;
printing diagnostics does not turn a failure into success. On timeout, it
terminates only its own process group, without a global `wineserver -k`.
The report is written to the probe directory.

Local checks passed: 1,106 for page protections, 91 for rel32, 17 for
the probe driver, and 20 for the Linux launcher. A real Wine run after
these fixes was not performed here: this machine does not have Linux/Wine.

## Mod folder in builds

`legacy-asi/README.txt` and an empty `legacy-asi/enabled.ini` are placed
next to the local CMake/Premake build output and are included when installing
with CMake. In a bundled archive they are under `legacy-asi/` at the game
root. The existing list and user resources are **not overwritten** on
rebuild. The folder's presence in a standard x64/WGPU/native Linux package
is an instruction, not ABI activation. Only a separate compatible build
loads mods; nothing is enabled automatically, and no third-party mod
SHA-256 is added.

## Explicitly enabling a verified binary

Use a separate test copy with complete game data and x86 audio DLLs. Do not
copy the experimental EXE over your main installation. The loader does not
scan all `.asi` files next to the game or in the resource `modloader/` folder.

Example standalone x86 layout:

```text
reVC.exe
reVC-game.exe
reVC-core.dll
legacy-asi/
  enabled.ini
  AmazingSnapshot.VC.asi
  AmazingSnapshot.ini
```

In a bundled build, keep the same files inside `legacy-asi/` and start
Legacy mode through the launcher described above.

`enabled.ini` is UTF-8 and supports up to 32 entries. Example syntax:

```ini
[Modules]
AmazingSnapshot.VC.asi=1274308B5A1EE936E3EC68AF8FC91034D2BD6DA5A6BFB99A77DDA7FA30A11B03
```

Use `Get-FileHash -Algorithm SHA256` to obtain the hash. A matching hash
**does not prove ABI compatibility**. Do not add an unsupported mod simply
because its hash is known. A missing or empty list loads no ASIs.

This example applies only to the 345,600-byte `AmazingSnapshot.VC.asi`
from the [official v1.1 release](https://github.com/rockwave69/AmazingSnapshot/releases/tag/v1.1).
The author's later sources at commit
`540e14bc26903e6cf20006c8912d2e78a00ff16c` were used as reference, not as
the exact sources of this release binary. Another release needs a separate
audit. For the known v1.1 binary, the loader additionally requires pre-CRT
preparation capability from the launcher and confirmation of IAT preparation.

Keep the INI next to the ASI. The default controls after loading a scene are
**Alt+V** to enter or exit camera mode, **F12** to take a screenshot, and
F1 for help. Without PortableGTA, JPEGs are expected in `Gallery` under the
Vice City user files. This layer does not claim support for PortableGTA or
its patches.

Before any DLL runs, the loader checks the syntax of the entire list, flat
filenames without paths or duplicates, and each entry's PE32 x86 DLL format
and SHA-256. An error aborts launch without running any listed ASIs. Files
are held open without write or delete sharing. Dependencies are resolved with
safe Windows search flags, without globally changing search paths. Loaded
modules are not unloaded or reloaded on the fly: arbitrary hooks and threads
cannot be rolled back safely and automatically. An error after loading
begins also aborts launch, leaving already loaded modules and their addresses
intact until the process exits.

## Regression tests

After Windows error 487 in CI, the memory and loader tests use project-owned
fixed-base x86 EXEs with a non-executable `.compat` section instead of a
late `VirtualAlloc` from a private pre-CRT entry point. The image claims
the range before Windows makes its startup allocations. This follows the
same memory-ownership model as the game bootstrap; global ASLR/DEP policies
are unchanged. If system policy disallows a fixed image, the test fails
without retrying.

Checks for bounds, W^X, mapping conflicts, native headers, hook chains,
SHA-256/PE/manifest validation, and lifetime remain mandatory. The release
test now verifies that `MEM_IMAGE` remains mapped and mutable pages are
closed off: the test must not release its own EXE image in order to call
`VirtualAlloc` again. The full launcher and TLS/CRT/DllMain can be checked
manually with the canonical probe. The private-arena/debugger probe remains
a separate manual regression test; it does not replace runtime testing of
the game bootstrap.

The new memory and loader hosts were compiled locally with `/W4 /WX` in
separate output directories. Windows stopped the attempt to start the new
memory host with error 623 before entering `main`; a passing runtime check
is not confirmed here. Old output files locked against overwriting were
not removed or unlocked.

```powershell
cmd /c utils\legacy-asi\tests\build-and-test.cmd --run
./utils/legacy-asi/tests/loader_tests.ps1 -Run
cmd /c utils\legacy-asi\launcher\build-and-probe.cmd --run

# Compile only the canonical Linux/Wine probe, without executing PE files.
cmd /c utils\legacy-asi\linux\build-probe.cmd

# Linux launcher checks: project-owned byte-level PE fixtures and mock Wine.
python utils/legacy-asi/linux/test_launcher.py
cmake -P utils/legacy-asi/tests/package_defaults_tests.cmake
```

On Linux with Wine and Xvfb, run the prebuilt canonical probe:

```sh
xvfb-run -a python3 utils/legacy-asi/linux/run_probe.py --runtime build/legacy-asi-wine-probe
```

The tests build project-owned x86 ASIs without reVC headers or imports. They
use fixed VC addresses, install a two-hook chain, and update a scalar at its
original address. They check collisions, bounds, page protections, the native
call result, and restoring hooks. This checks infrastructure; it is **not
proof that third-party mods work**. All test results are in the ignored
`build/legacy-asi-tests/` directory.

Without the run flags, the build commands only compile the project-owned
fixtures. The launcher probe separately checks static TLS, a preserved TLS
callback, a static C++ constructor, and DllMain. All must see the canonical
identity in the right order, and the real main module must remain unchanged.
The expected mask is **63**. This probe passed on November 6, 2026 in an
explicitly authorized run outside the restricted tool runner; it did not
execute the downloaded Amazing Snapshot mod. Results are in
`build/legacy-asi-launcher-probe/`.

Previously, 82 address and hook checks passed. The November 7, 2026 loader
regression recompiled the sources with `/W4 /WX`, passed 25 preflight and
negative cases, and stopped before running the first valid fixture: the
runner had occupied the original range (Windows error 487). The remaining
positive cases do not count as passed. There are no retries for a lucky ASLR
layout, no disabling protections, and no releasing memory owned by others.
All seven Legacy ASI translation units separately compiled for x64 with
WGPU flags and without the legacy macro.

These results confirm parts of the infrastructure, but not the complete
new three-file game launch path or a third-party mod. In-game verification
of the unmodified Amazing Snapshot remains a separate unfinished task:
camera movement, JPEG capture, Alt+Tab, state restoration, and exiting.
