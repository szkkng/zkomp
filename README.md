# zkomp

Zig build integration for [Kompou](https://github.com/cocotone/kompou).

- Typed installer definitions in Zig
- Direct packaging of Zig build outputs via `std.Build.LazyPath`
- MSI, PKG, and DMG generation from a single `build.zig`

**Work in progress.** The code still needs more thorough testing and some cleanup.

## Requirements

- Zig 0.18.0-dev
- Kompou CLI on `PATH` (tested with 1.3.2)

If you use Nix, run `nix develop` to get both tools.

## Usage

Add zkomp as a build dependency.

```bash
zig fetch --save git+https://github.com/szkkng/zkomp
```

zkomp provides `defineProduct` and `addInstaller` for use in `build.zig`.

```zig
const zkomp = @import("zkomp");

const exe = b.addExecutable(.{ .name = "MyApp", .root_module = your_module });
b.installArtifact(exe);

const definition = zkomp.defineProduct(b, .{
    .product = .{
        .name = exe.name,
        .manufacturer = "Example",
        .version = "1.0.0",
        // Generate once per product with `kompou guid`.
        .upgrade_code = "{12C8D54C-89CA-4D87-AE57-3488399533FE}",
    },
    .directories = &.{.{
        .id = "App",
        .parent = zkomp.StandardDirectory.ProgramFiles64Folder,
        .name = exe.name,
    }},
    .features = &.{.{ .id = "Main" }},
    .components = &.{.{
        .id = "Exe",
        .directory = "App",
        .feature = "Main",
        .files = &.{.{ .source = exe.getEmittedBin() }},
    }},
});

const installer = zkomp.addInstaller(b, .{ .definition = definition });
const package_step = b.step("package", "Build the installer");
package_step.dependOn(installer.install_step);
```

Then run `zig build package`.

See the [audio plug-in example](examples/audio-plugin/build.zig) for a complete
`build.zig` that produces MSI, PKG, and DMG files.

## License

MIT.
