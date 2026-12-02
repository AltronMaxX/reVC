# Mod Loader for reVC_test_fix

[Русский](../ModLoader.md)

See [ModCompatibility.md](ModCompatibility.md) for the results of testing
Remastered Interface, VC Weapon Wheel, and Ferrari from the supplied archives.
Resource mods and experimental support for original ASIs use different loaders.

The separate, experimental work on the ABI for unmodified original ASIs is
described in [LegacyASI.md](LegacyASI.md). It is not part of the resource Mod
Loader, and general compatibility with third-party ASIs is not implemented.

On Windows x86/x64, the resource loader works with D3D9, OpenGL, and WGPU. The
game loads `modloader.asi` directly, so no separate ASI Loader
(`dinput8.dll`, `d3d8.dll`, etc.) is required. On Linux, the resource loader is
built into the game and does not load Windows DLLs.

The loader uses
[Cowboy-69/modloader](https://github.com/Cowboy-69/modloader/tree/76c127e983069bcb1308b198c11ce8b81147b0bc)
at commit `76c127e983069bcb1308b198c11ce8b81147b0bc`, with the local
`utils/modloader/revc-compat.patch`. For an example of integration with reVC,
see [gta-extended-2025, commit 6152026](https://github.com/x87/gta-extended-2025/commit/615202600c578fa840d4779170f77aba1b0f2219).
The patch aligns the ABI, corrects the x64 streaming-info size, adds safe worker
startup and shutdown before unloading the DLL, and avoids accessing destroyed
profiles during shutdown. The build does not download prebuilt third-party ASIs.

## Installation

The GitHub Actions archives for Windows WGPU and Linux amd64/WGPU already
include a resource loader. For Legacy ASI mode, `modloader-x86.asi` is in the
game root, and its plugins are in `modloader/.data/x86/`. Both modes share the
same `modloader/` directory for resource mods. Separate Mod Loader archives are
no longer published. See the [combined archive guide](BundledMods.md).

If you build a different Windows version yourself, use the matching
architecture of Mod Loader. With the game closed, copy the contents of
`build/modloader-dist/<arch>/` next to that build's `reVC.exe`:

```text
reVC.exe
modloader.asi
modloader/
  .data/
    plugins/gta3/       # the seven DLLs from our package
    LICENSE
    licenses/
    reVC-build.json     # source, commit, patch, and binary SHA-256 hashes
  MyVehicle/
    infernus.dff
    infernus.txd
```

Extract each mod and put it in its own subfolder under `modloader/`. You do not
have to overwrite the game's original IMG/DIR archives or any other game files.
To disable a mod, close the game and move its folder out of `modloader/`. To
disable the Windows loader entirely, remove `modloader.asi` (or
`modloader-x86.asi` in the bundled Legacy ASI mode). User profiles and
priorities are configured in `modloader/modloader.ini`; documentation and
`*.ini.0` templates are included in the package. Keep your mods and active
`.ini` files when updating.

Do not mix x86 and x64 or replace a single DLL from an older installation. Use
the ASI and all seven plugins from the same package. The game disables older
builds without a compatible callback ABI and records the reason in the log.
The Mod Loader log is `modloader/modloader.log`.

## Building the package from source

You need Windows, Git, and Visual Studio 2022 or Build Tools with the C++
x86/x64 component and Windows SDK. Premake is already in this repository's
root, and the Mod Loader dependencies are included in the pinned source.
The initial clone needs an internet connection. Building `std.data` is
resource-intensive and can take several minutes; two parallel jobs are used
by default.

From the project root:

```powershell
# Build and package x64 Release; use -Architecture All for both architectures
powershell -NoProfile -ExecutionPolicy Bypass -File .\utils\modloader\build.ps1 -Architecture x64

# Package existing build outputs without recompiling
powershell -NoProfile -ExecutionPolicy Bypass -File .\utils\modloader\build.ps1 -Architecture x64 -PackageOnly

# Install the assembled package in a specific copy of the game
powershell -NoProfile -ExecutionPolicy Bypass -File .\utils\modloader\build.ps1 -Architecture x64 -PackageOnly -InstallDirectory 'D:\Games\Vice City'
```

The source checkout goes into the ignored `build/modloader-upstream/`
directory, and the package goes into `build/modloader-dist/<arch>/`. The
script verifies the commit and exact match with the local patch; it does not
reset other changes. To handle Cyrillic paths, it temporarily uses a free
drive letter from N: through Z: and releases it after the build. Existing
mappings, including M:, are left alone. You can specify `-SourceDirectory`,
`-OutputDirectory`, `-MSBuildPath`, and `-Jobs`.

You can check source preparation separately without a compiler or running a DLL:

```powershell
.\utils\modloader\build.ps1 -PrepareOnly
.\utils\modloader\test-source-patch.ps1
.\utils\modloader\test-solution-configuration.ps1
```

The first command downloads the pinned source if necessary and applies the
patch. The second uses only its local Git copy: it tests LF and CRLF patches
with both settings of `core.autocrlf`, repeat runs, and preservation of
unrelated changes. The test copies stay in `build/modloader-source-tests/`.
Before applying the patch, the build script normalizes only a temporary copy
of the `.patch` file to LF; it changes neither Git settings nor source file
line endings. This keeps hunks valid for files without a final newline.
These regression tests can run locally without building the plugins. GitHub
Actions builds and packages the loader alongside the game.

This is a repeatable build of pinned source, not a promise of byte-identical
DLLs: the result also depends on the MSVC/SDK version and the embedded upstream
version date. `-PackageOnly` checks the PE architecture and source patch, but
assumes the existing binaries were built from that source. The script does not
run the resulting ASIs or DLLs.

After generation, the build script reads the exact Release configuration from
the `.sln` and verifies the corresponding mappings for all C++ projects. It
does not assume that the `x86` architecture means a Visual Studio platform
named `x86`: the platform is usually `Win32`, and some generators also include
`x86` or `x64` in the configuration name. The verified properties are passed
to MSBuild through a temporary response file so PowerShell 5 and 7 handle
names with spaces the same way. A missing, ambiguous, or conflicting mapping
fails the build before compilation.

To disable the resource loader bridge when building the game itself:

```powershell
cmake -S . -B build/game-no-modloader -DREVC_WITH_MODLOADER=OFF
.\premake5.exe --no-modloader vs2022
```

## Mods menu

The counter at the lower left of the main menu shows the number of loaded mod
packages, not files. **Tab** opens the mod list. Use the arrow keys and Enter,
or the mouse, to change your selection. Tab and Esc return to the main menu.
While the game is running, the counter reflects what is currently loaded;
changes are marked as pending restart. Toggling a mod does not unload or run
anything immediately.

The selection is saved in a separate `modloader/.revc-disabled` file; mod
folders, `modloader.ini`, and `.profiles` are not rewritten. Restrictions in
the selected profile still apply. The resource-mod list on Windows requires
the updated `modloader.asi` package. An older compatible loader still works,
but cannot supply the list. If the local `build/modloader-upstream` directory
contains an older patch version, build with a different directory, for example
`-SourceDirectory build/modloader-upstream-menu`. Linux uses the built-in
resource loader. The separate Legacy ASI build also lists ASIs explicitly
allowed in `legacy-asi/enabled.ini`; disabling them is recorded separately in
`legacy-asi/.revc-disabled`. The menu does not add new ASIs to the allowlist.

## Resources and limitations

### Radio station replacements (.adf)

In builds with OpenAL and mpg123, put `wild.adf`, `flash.adf`, `kchat.adf`,
`fever.adf`, `vrock.adf`, `vcpr.adf`, `espant.adf`, `emotion.adf`, or
`wave.adf` directly in `modloader/<mod name>/` or in its `Audio` subfolder.
For example: `modloader/No radio/wave.adf`. This replaces the audio for an
existing station; it does not add a new station.

Selection follows the active Mod Loader profile and priorities. Changes made
through the **Tab** menu apply after restarting. Support is built into the
Windows and Linux versions of the game and does not require a new DLL plugin.
If the file is missing or cannot be opened as an ADF, the game uses the
original station. The original `Audio` files are not overwritten, and
replacement lengths are not saved in the stock `sound.cache`.

### Other formats

**Subtitles and labels (.fxt).** For simple text replacements, put an .fxt file
in the mod package's root, `text/`, `cleo_text/`, or `cleo/cleo_text/`.
Use one `KEY text` entry per line. UTF-8 and the legacy encodings CP1251 (for a
Cyrillic in-game language) and CP1252 are supported. Long replacements are
limited where older game code uses a fixed-size buffer. This is a text format;
it does not add support for running CLEO scripts.

**MP3 radio from a mod folder.** Put .mp3 files in `modloader/<mod>/MP3/`.
If more than one playlist is active, the highest-priority folder is selected.
If there are no suitable tracks, the game uses its normal `MP3` folder. For
example, one mod using the VCS Radio package can consist of `MP3/<track>.mp3`,
`fronten2.txd`, and an .fxt file. Enable only one variant of a station.
`FEA_MP3` sets its name in the menu and `FEA_FM9` sets its name in the car.
If there is no separate `FEA_FM9` entry, the game uses `FEA_MP3` for both.

**Voiceovers and sound effects.** In OpenAL builds, replacement
`Audio/sfx.sdt` and `Audio/sfx.raw` files must come from the same mod folder.
If the pair is incomplete or invalid, the game uses the originals. The mod's
`Audio/` folder can also replace stock streamed WAV and MP3 files by name and
extension. Changes to duration are not written to the original sound cache.
MP3 needs a build with mpg123. No change to the game's own `Audio` files is
needed.

**Maps.** If the map ships with `gta_vc.dat`, as Bizarre Island does, put it in
`data/` within the mod package. Keep the nested paths to the IDE, IPL, and COL
files as referenced from the DAT, and keep the DFF and TXD resources as
separate files inside the package. This neither removes limits nor guarantees
that multiple maps with overlapping IDs or full DAT replacements work together.

The package contains only `std.fx`, `std.stream`, `std.data`, `std.text`,
`std.scm`, `std.sprites`, and `std.movies`. It supports replacements for
streamed DFF/TXD/COL/IFP resources and IMG/DIR archives, IDE/IPL files, supported
DAT/CFG files (including handling, carcols, and timecycle), GXT, `main.scm`,
fonts, HUD, particles, and other resources supported by the fork. The formats
must be compatible with Vice City and the chosen renderer. Having a loading
point for a resource type does not guarantee compatibility with every mod;
check the mod's requirements.

This is not a loader for original GTA ASIs, CLEO, or scripts and patches tied
to addresses in the original `gta-vc.exe`. The package does not include
`std.asi`, or the San Andreas-specific plugins `std.bank` and `std.tracks`.
Do not add original DLL plugins to `.data/plugins`: they may use a different
ABI. Compatibility with arbitrary mods for the original game is not guaranteed.

The project does not increase model limits or texture, collision, and animation
slot limits; larger add-ons may need separate adaptation. Not every resource
can be hot-reloaded. For reliable results, install mods while the game is
closed and start a new game after changing `main.scm`. Test the specific
combination of mods you intend to use. The authors retain the rights to their
original resources and mods.
