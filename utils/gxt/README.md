# Game text

The five Western translations live in this directory; Russian and Ukrainian
live in `rus_ukr/txt` and use their respective glyph encoding tables. The
Mod Loader menu uses `FML_*` entries in `MAIN` plus standard game labels.

On Windows, run `utils\gxt\build.bat` from the repository root to regenerate
all seven dictionaries in `res/TEXT`. Pass a directory as the first argument
to compile elsewhere. This leaves the `gamefiles` submodule unchanged.
Commit both translation sources and their generated dictionaries. The packaged
game installs the dictionaries into its normal `TEXT` folder.

Western languages expect a Latin `models/fonts.txd` with the original
accented glyphs. Some localized game distributions substitute a Cyrillic
atlas at that path. Use a Latin atlas with the Western GXT files and keep
the separate `fonts_r.txd` and `fonts_ukr.txd` for Russian and Ukrainian.

Run `node utils/gxt/test-localization.cjs` to verify the generated assets.
Pass the compiled directory and, optionally, a baseline dictionary directory
as positional arguments to verify another output and compare existing entries.

The packages overlay `models/fonts_r.txd` with a sharper Russian font atlas.
To regenerate it from the bundled stock atlas, run
`node utils/gxt/build-russian-font.cjs`. Add `--check` to verify the generated
asset without writing files. Glyph positions, text encodings and metrics do not
change; no other language's fonts are replaced.
