# Audio plug-in example

This Zig port of [Kompou's audio plug-in example](https://github.com/cocotone/kompou/tree/v1.3.2/examples/audio-plugin)
packages a fictional synth. The files in `payload/` are placeholders for testing
the installer layout. They cannot be loaded in a DAW.

With Zig and Kompou on your `PATH`, run `zig build` in this directory to write
all three formats to `zig-out/`. To build just one format, use the corresponding
step.

| Command | Output | Installation choices |
| --- | --- | --- |
| `zig build msi` | Windows installer | VST3, CLAP |
| `zig build pkg` | macOS installer and uninstaller | VST3, Audio Unit, CLAP |
| `zig build dmg` | Disk image containing both macOS packages | VST3, Audio Unit, CLAP |

