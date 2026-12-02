# Verified mod archives — November 7, 2026

[Русский](../ModCompatibility.md)

These are the results for three specific archives supplied by the user, not
a promise that arbitrary ASI or CLEO mods are compatible. The original game
installation and its IMG files were not modified. The mods are kept only
in local, Git-ignored directories under `build/`.

| Mod | Implementation | Verification |
| --- | --- | --- |
| [Remastered Interface](https://libertycity.ru/files/gta-vice-city/246613-uluchshenie-interfejjsa.html) | 130 TXD files and 39 DFF files through the resource Mod Loader; the money format and selection of 14 loading screens are implemented natively | The new menu, HUD/radar, and `$0` were observed in a loaded D3D9/x86 scene |
| [VC Weapon Wheel](https://libertycity.ru/files/gta-vice-city/243120-vc-krugovoe-menyu-oruzhiya.html) | Original, unmodified ASI; extended object, RW, sprite/font, and input ABI | The game loaded, and the user confirmed that Tab opens the wheel. Weapon selection and switching, gamepad input, and restarting still need testing |
| [Ferrari 458 Italia Undercover Cop](https://libertycity.ru/files/gta-vice-city/246200-ferrari-458-italia-undercover-cop.html) | Banshee resource replacement with correctly renamed DFF/TXD files and a complete merged handling file | File formats, texture references, and handling were checked. A scene loaded with the package installed, but the car itself has not yet been shown on screen |

Control of the test window stopped when Esc was pressed on the physical
keyboard. Visual and interactive checks that were not performed do not
count as passing.

## Prepared test copy

`build/three-mods-test/reVC.exe` is the launcher. Keep `reVC-game.exe`,
`reVC-core.dll`, the x86 audio libraries, and our x86 Mod Loader alongside it.
Do not start the bootstrap directly or replace system DLLs with old
`d3d8.dll` or `dinput8.dll` files from packages intended for the original EXE.

```text
three-mods-test/
  reVC.exe
  reVC-game.exe
  reVC-core.dll
  modloader.asi
  modloader/
    .data/                         # our matching set of plugins
    Remastered Interface/          # TXD/DFF only
    Ferrari458Italia/
      banshee.dff
      banshee.txd
      handling.cfg                 # complete file; only BANSHEE was changed
  legacy-asi/
    enabled.ini
    LSDCXX_WeaponWheelVC.asi
    LSDCXX_WeaponWheelVC.ini
    weapvww/
```

The test copy links to an existing working copy of the game resources in
`build/`; it is not a standalone distribution with game files. Do not
manually change the contents of linked directories such as `models` and
`data`.

## Remastered Interface

The test copy's `reVC.ini` has these settings enabled:

```ini
[Interface]
MoneyLeadingZeros=0
[Loading]
ScreenCount=14
```

The defaults, `MoneyLeadingZeros=1` and `ScreenCount=0`, preserve the old
behavior. An explicit screen count is capped at 64; a missing screen does
not cause an endless file-open loop. The resource names are `loadsc0`
through `loadsc13`.

The archive's `loadsc.asi` patches instructions in the original EXE and
reads GTA III addresses before detecting Vice City. It cannot run as an
ordinary ABI function. This specific binary is rejected before execution,
with a message explaining the replacement. The 19-byte `d_moneyHUD.cs`
changes one width digit in the money display format. Our code implements
both functions, so neither the CLEO script nor this ASI is installed.

The package contains an English `fonts.txd`, not a complete HD Cyrillic
font set. Languages that use `fonts_r.txd` or other dictionaries keep their
original font unless the user installs compatible resources separately.

These native changes and resource loading do not need the Windows x86 ABI,
so both normal Windows and Linux builds support them. The Linux build was
not run for this test.

## Original Weapon Wheel

The binary and PNG files are neither rewritten nor recompiled. The
compatibility layer adds 29 adapters, `drawHud`, and nine mouse/look
CALL sites. Checked shadow structures represent the original
CPed/CPlayerPed/CWeapon objects. Native input handling accounts for the
direct patches to two weapon-switching functions. Native librw and game
object pointers are not passed off as original game objects.

**Hold Tab**, rather than just pressing it. Move the mouse to select a
sector, then release Tab to close the wheel. The mod's original INI
disables the vanilla weapon switch; you can change this with
`DisableVanillaWeaponSwitch` while the game is closed.

This requires a separate Windows x86 D3D9/GL3 build. The x64/WGPU and native
Linux builds do not support Windows ASIs. See [Legacy ASI](LegacyASI.md)
for the additional fixed-bootstrap and ASLR limitations.

## Ferrari

`utils/modloader/prepare-resource-mod.ps1` takes the specific archive
that was tested and creates a **new** directory under `build/`. It does
not execute the mod or change the IMG or original handling file.
It renames `Ferrari_458_UC.*` to `banshee.*` and inserts the 33-field
BANSHEE row into the full file. This is also safe for the Linux backend,
which replaces the entire handling file.

The model has 20 geometries, and all 14 texture references were found in
the archive's TXD. It is a generic RenderWare 3.3 DFF and PC D3D8 TXD,
not a San Andreas native or skin model. The extra set of shared HD wheels
is kept in `optional-mods/` and **is not enabled**: it affects other cars
as well as the Ferrari.

The mod files are not included in the repository or CI artifacts. To use
them on another machine, you need your own archive and a legal copy of the
game data.

## File identity

| File | SHA-256 |
| --- | --- |
| Remastered Interface archive | `6665C62B6A0D456D2A1796499CF1BD2CBF91448D916168BC8C7A30A7EE336E74` |
| Ferrari archive | `4A633DDDBFD44DC11B5B381A6AE932B9415A5D4A99EBADCA6F0F79F9F228D584` |
| Weapon Wheel archive | `73B1238C82713B1A9C3F5DED4CDA4C0729F8FCD1C6082E87D3C4259DDC6C689B` |
| Weapon Wheel ASI | `F219B9C43D7C07CEE7C78E677E2864A76753456F4E97902864878897E88F6C92` |

A matching hash identifies the version; it does not prove that the file
is safe. The static analysis of the wheel's requirements and the asset
inventory are in `build/mod-compat-{wheel,ui,ferrari}/`.

## Tests for our code

`utils/modloader/test-resource-parsers.cmd` builds and runs our tests for
bounded reading, handling parsing, and native UI settings. Locally, the
parser passed 563 checks on each of x86 and x64, and the UI tests completed
without errors. Portable helper checks were added for Windows and Linux CI
without the game files or downloaded ASIs. No native Linux compiler was
installed locally.
