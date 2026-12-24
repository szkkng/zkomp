# Audio plug-in example

This Zig port of [Kompou's audio plug-in example](https://github.com/cocotone/kompou/tree/v1.3.2/examples/audio-plugin)
packages a fictional synth. The files in `payload/` are placeholders for testing
the installer layout. They cannot be loaded in a DAW.

With Zig and Kompou on your `PATH`, run one of these commands in this directory
to generate installers in `zig-out/`.

```bash
# Build all installers
zig build package

# Build a specific installer
zig build msi
zig build pkg
zig build dmg
```
