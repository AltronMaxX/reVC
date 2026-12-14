<img src="https://github.com/AltronMaxX/reVC/blob/miami/logo.png?raw=true" alt="reVC logo" width="200">

[![Build Status](https://img.shields.io/endpoint.svg?url=https%3A%2F%2Factions-badge.atrox.dev%2FAltronMaxX%2FreVC%2Fbadge%3Fref%3Dmiami&style=flat)](https://actions-badge.atrox.dev/AltronMaxX/reVC/goto?ref=miami)

English | [Русский](https://github.com/AltronMaxX/reVC/blob/miami/README-ru.md) 

## Intro 

In this repository you'll find the fully reversed source code for GTA VC.

It has been tested and works on Windows, Linux and FreeBSD (amd64).\
Rendering is handled either by original RenderWare (D3D8)
or the reimplementation [librw](https://github.com/aap/librw) (D3D9, OpenGL 2.1 or above, OpenGL ES 2.0 or above).\
Audio is done with MSS (using dlls from original GTA) or OpenAL.

We cannot build for PS2 or Xbox yet. If you're interested in doing so, get in touch with us.

## How can I try it?

- reVC requires game assets to work, so you **must** own [a copy of GTA Vice City](https://store.steampowered.com/app/12110/Grand_Theft_Auto_Vice_City/).
- Build reVC or download the latest build from repository [actions](https://github.com/AltronMaxX/reVC/actions). 
- Extract the downloaded zip over your GTA VC directory and run reVC.

## Screenshots

![screen_ 1613087332](https://user-images.githubusercontent.com/1521437/107714111-f84f3200-6ccc-11eb-902e-d757481d579a.png)
![screen_ 1613086852](https://user-images.githubusercontent.com/1521437/107714115-fa18f580-6ccc-11eb-9de5-eb4cd04865d3.png)
![screen_ 1613086989](https://user-images.githubusercontent.com/1521437/107714103-f38a7e00-6ccc-11eb-88a3-c8c2033c51d6.png)
![screen_ 1613087193](https://user-images.githubusercontent.com/1521437/107714106-f4bbab00-6ccc-11eb-96a9-13821d9b9684.png)

## Improvements

We have implemented a number of changes and improvements to the original game.
They can be configured in `core/config.h`.
Some of them can be toggled at runtime, some cannot.

* WebGPU rendering backend (via librw WGPU platform, powered by wgpu-native)
  - Cross-backend support: Vulkan, OpenGL, Direct3D 12 (auto-selected or user-picked)
  - Backend selector in the Display menu (persists to INI, applied on next launch)
* Features ported from [ViceExtended](https://github.com/x87/gta-extended-2025)
  - Firing and aiming like in San Andreas (free-aim with any weapon)
  - ~~Drive-by shooting (aim and shoot in any direction from vehicle)~~ TODO 
  - Improved menu and input
  - First person mode
  - Crouching like in San Andreas
  - Climbing like in San Andreas (`Climbing` in the `reVC.ini` config)
  - Swimming like in San Andreas (`Swimming` in the `reVC.ini` config)
* High-FPS physics fixes from https://github.com/Ogstra/reVC
* Ukrainian localisation by Andrulko
* Font spacing in the configuration file
* Skip phone calls by using Enter/Exit car button
* Autosaves after mission
* Fixed the game running on Linux with Wayland
* Fixed vigilante mission text for VCPD Cheetah
* Discord Rich Presence
* Resource Mod Loader on Windows and Linux; see [installation and compatibility](docs/en/ModLoader.md).
* Fixed a lot of smaller and bigger bugs
* User files (saves and settings) stored in GTA root directory
* Settings stored in reVC.ini file instead of gta_vc.set
* Debug menu to do and change various things (Ctrl-M to open)
* Debug camera (Ctrl-B to toggle)
* Rotatable camera
* XInput controller support (Windows)
* No loading screens between islands ("map memory usage" in menu)
* Rendering
  * Widescreen support (properly scaled HUD, Menu and FOV)
  * PS2 MatFX (vehicle reflections)
  * PS2 alpha test (better rendering of transparency)
  * Xbox vehicle rendering
  * Xbox world lightmap rendering (needs Xbox map)
  * Xbox ped rim light
  * Xbox screen rain droplets
  * More customizable colourfilter
* Menu
  * More options
  * Controller configuration menu
  * ...
* Can load DFFs and TXDs from other platforms, possibly with a performance penalty
* ...

## To-Do

The following things would be nice to have/do:

* Some additions to freeroam_main.scm
* Fix flying objects on game map
* Improve Russian text + add ability to switch audio from English to Russian

## Modding

To install a resource mod, extract the archive and place its folder inside
`modloader/` next to the game. Keep each mod in its own folder.

- [Quick start for bundled builds](docs/en/BundledMods.md)
- [Mod Loader: installation, supported formats, and build instructions](docs/en/ModLoader.md)
- [Experimental Legacy ASI: setup and limitations](docs/en/LegacyASI.md)
- [Results for tested mods](docs/en/ModCompatibility.md)

Asset modifications (models, texture, handling, script, ...) should work the same way as with the original game for the most part.

Code mods do not work in the normal build. The separate Legacy ASI mode
supports a limited set of reviewed 32-bit ASIs; it does not support CLEO.
Some things these mods do are already implemented in reVC (much of SkyGFX, GInput, SilentPatch, Widescreen fix),
others can easily be achieved (increasing limits, see `config.h`),
others will simply have to be rewritten and integrated into the code directly.
Sorry for the inconvenience.

## Building from Source  

When using premake, you may want to point GTA_VC_RE_DIR environment variable to GTA Vice City root folder if you want the executable to be moved there via post-build script.

Clone the repository with `git clone --recursive -b miami https://github.com/AltronMaxX/reVC.git`. Then `cd reVC` into the cloned repository.

<details><summary>Linux Premake</summary>

For Linux using premake, proceed: [Building on Linux](https://github.com/AltronMaxX/reVC/wiki/Building-on-Linux)

</details>

<details><summary>Windows</summary>

Assuming you have Visual Studio 2026:
- Run one of the `premake-vs2026.cmd` variants on root folder.
- Open build/reVC.sln with Visual Studio and compile the solution.
    
Microsoft recently discontinued its downloads of the DX9 SDK. You can download an archived version here: https://archive.org/details/dxsdk_jun10

**If you choose OpenAL on Windows** You must read [Running OpenAL build on Windows](https://github.com/AltronMaxX/reVC/wiki/Running-OpenAL-build-on-Windows).
</details>

<details><summary>macOS</summary>

Install the dependencies with [Homebrew](https://brew.sh). OpenAL Soft is required, Apple's OpenAL framework doesn't work:
```
brew install cmake ninja pkgconf openal-soft mpg123
```
Then build with CMake (OpenGL 3 + GLFW):
```
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DLIBRW_PLATFORM=GL3 -DLIBRW_GL3_GFXLIB=GLFW
cmake --build build --parallel
```
Copy `build/src/reVC` and the contents of `gamefiles/` into your GTA Vice City folder and start `reVC` from there.
</details>

> :information_source: premake has an `--lto` option if you want the project to be compiled with Link Time Optimization.

> :information_source: There are various settings in [config.h](https://github.com/AltronMaxX/reVC/tree/miami/src/core/config.h), you may want to take a look there.

> :information_source: reVC uses completely homebrew RenderWare-replacement rendering engine; [librw](https://github.com/aap/librw/). librw is included as a submodule, but you also can use LIBRW environment variable to specify path to your own librw.

If you feel the need, you can also use CodeWarrior 7 to compile reVC using the supplied codewarrior/reVC.mcp project - this requires the original RW34 libraries, and the DX8 SDK. The build is unstable compared to the MSVC builds though, and is mostly meant to serve as a reference.

## Contributing
As long as it's not linux/cross-platform skeleton/compatibility layer, all of the code on the repo that's not behind a preprocessor condition(like FIX_BUGS) are **completely** reversed code from original binaries.  

~~We **don't** accept custom codes, as long as it's not wrapped via preprocessor conditions, or it's linux/cross-platform skeleton/compatibility layer.~~

We accept only these kinds of PRs;

- A new feature ~~that exists in at least one Vice City release or supported platform variant~~
- Game, UI or UX bug fixes (if it's a fix to original code, it should be behind FIX_BUGS)
- Platform-specific and/or unused code that's not been reversed yet
- Makes reversed code more understandable/accurate, as in "which code would produce this assembly".
- A new cross-platform skeleton/compatibility layer, or improvements to them
- Translation fixes, for languages original game supported
- Code that increase maintainability  

We have a [Coding Style](https://github.com/AltronMaxX/reVC/blob/miami/CODING_STYLE.md) document that isn't followed or enforced very well.

## License

We don't feel like we're in a position to give this code a license.\
The code should only be used for educational, documentation and modding purposes.\
We do not encourage piracy or commercial use.\
Please keep derivative work open source and give proper credit.
