# Mod Loader and Legacy ASI in one archive

[Русский](../BundledMods.md)

Extract the build archive into a folder with the full Vice City game data.
There is no need to download the loaders separately or copy the game data
for the second mode. The build does not include Vice City or third-party mods.
In GitHub Actions, download the main build artifact named `reVC_…`.
The `reVC-runtime-…` artifacts are intermediate packaging files; you do not
need to download them.

- **Normal mode:** run `reVC.exe` on Windows or `reVC` on Linux. Put each
  extracted resource mod in its own folder under `modloader/`, for example
  `modloader/My Mod/`. Quick installation instructions are in
  `modloader/README.txt`. On Windows, the bundled `modloader.asi` and its x64
  plugins load automatically. On Linux, the resource loader is built in.
  If the GitHub ZIP did not preserve the executable permission on Linux,
  run `chmod +x reVC` once.
- **Legacy ASI:** on Windows, run `reVC.exe --legacy-asi` (or use
  `Launch-Legacy-ASI.cmd`, which passes that option). On Linux, run
  `python3 ./reVC-legacy-asi`; you need Python 3 and Wine with support for
  32-bit Windows applications. This is a separate Windows x86 D3D9 build,
  not a way to load old ASIs into the WGPU/x64 or native Linux ELF builds.
  The Windows archive has only one `.exe`: `reVC.exe`. The internal
  files `reVC-legacy-runner.bin`, `reVC-legacy-bootstrap.bin`, and
  `reVC-core.dll` sit alongside it; do not launch them directly. Both
  modes use the same game data without copying it or creating links.

Both modes read resource mods from the shared `modloader/` folder in the
game directory:

- `legacy-asi/` in the game directory is for verified 32-bit ASIs and their
  companion files. The bundled `enabled.ini` does not enable any ASIs. Add
  only ASIs you explicitly want to allow, with their SHA-256 hashes. See
  [Legacy ASI](LegacyASI.md).
- `modloader/.data/x86/` contains the internal Legacy plugins. Do not put
  mods there. The names `*-x86.dll` and `modloader-x86.asi` distinguish
  PE32 files from the Windows x64 dependencies in the same directory.

Do not rename or mix DLLs of different architectures. Legacy mode keeps
its settings and saves separate, in `reVC-legacy.ini` and `userfiles-legacy/`.
When updating from an older archive, your ASIs and their allowlist remain
in the old folder. Move your mods to the shared `legacy-asi/` manually and
review the allowlist. The old `legacy-runtime/` folder is no longer needed
to launch the game. The experimental ABI does not guarantee compatibility
with every ASI; these modules run with your user permissions.
