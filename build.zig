const std = @import("std");
const Build = std.Build;

pub const InstallerTarget = enum {
    msi,
    pkg,
    dmg,
};

pub const InstallerOptions = struct {
    /// Path to the JSON installer definition.
    definition: Build.LazyPath,
    /// Base filename without the target extension.
    name: []const u8 = "installer",
    target: InstallerTarget = .msi,
    /// A single culture, such as "ja-JP".
    /// For multiple languages, call `addInstaller` once per culture and use
    /// `.install_subdir = culture` to keep companion files separate.
    culture: ?[]const u8 = null,
    /// Directory containing <culture>.json files.
    strings: ?Build.LazyPath = null,
    /// Path to the signing configuration file.
    signing: ?Build.LazyPath = null,
    install_dir: Build.InstallDir = .prefix,
    install_subdir: []const u8 = "",
};

pub const Installer = struct {
    /// Runs Kompou to build the installer.
    build_step: *Build.Step,
    /// Copies the installer and its companion files to the install directory.
    install_step: *Build.Step,
    /// Temporary directory containing all files produced by Kompou.
    directory: Build.LazyPath,
    /// The installer file in `directory`.
    output: Build.LazyPath,
};

pub fn addInstaller(b: *Build, options: InstallerOptions) Installer {
    const name = options.name;
    if (name.len == 0 or std.mem.eql(u8, name, ".") or std.mem.eql(u8, name, "..") or
        std.mem.findAny(u8, name, "/\\:\x00") != null)
        @panic("expected an installer name without directory components");
    if (std.mem.find(u8, name, "{culture}") != null)
        @panic("expected a literal installer name without {culture}");

    const target = @tagName(options.target);
    const filename = b.fmt("{s}.{s}", .{ name, target });
    const run = b.addSystemCommand(&.{ "kompou", "build" });
    run.addFileArg2(options.definition, .{ .make_absolute = true });
    run.addArgs(&.{ "--target", target, "--out" });
    run.setName(b.fmt("build {s}", .{filename}));

    // Keep companion files from previous builds out of the package.
    const tmp = b.tmpPath();
    run.addDirectoryArg2(tmp, .{
        .make_absolute = true,
        .suffix = b.fmt("{c}{s}", .{ std.fs.path.sep, filename }),
    });

    if (options.culture) |culture| {
        if (culture.len == 0 or std.mem.findScalar(u8, culture, ',') != null)
            @panic("expected a single Kompou culture");
        run.addArgs(&.{ "--culture", culture });
    }
    if (options.strings) |strings| {
        run.addArg("--strings");
        run.addDirectoryArg2(strings, .{ .make_absolute = true });
    }
    if (options.signing) |signing| {
        run.addArg("--signing");
        run.addFileArg2(signing, .{ .make_absolute = true });
    }

    // tmp only tracks directory creation.
    // Make consumers wait for Kompou to finish writing the files.
    const package = b.addMutateFiles(tmp);
    package.step.dependOn(&run.step);

    const dir = package.getDirectory();
    const install = b.addInstallDirectory(.{
        .source_dir = dir,
        .install_dir = options.install_dir,
        .install_subdir = options.install_subdir,
    });

    return .{
        .build_step = &run.step,
        .install_step = &install.step,
        .directory = dir,
        .output = dir.path(b, filename),
    };
}

pub fn build(b: *Build) void {
    if (!b.package.isRoot()) return;

    const test_step = b.step("test", "Check that Kompou produces the example installers");
    const package_step = b.step("package", "Copy the example installers to the install prefix");
    const name = "Kompouz Example";

    // Use a non-default culture to catch a missing --culture.
    const culture = "ja-JP";
    const strings = b.addWriteFiles();
    _ = strings.add(culture ++ ".json",
        \\{"strings":{"MainFeature":"Kompouz サンプル"}}
    );

    for (std.meta.tags(InstallerTarget)) |target| {
        const json = std.json.Stringify.valueAlloc(b.allocator, .{
            .product = .{
                .name = name,
                .manufacturer = "Example",
                .version = "1.0.0",
                .upgradeCode = "{13E65304-AC69-4C09-A3CF-4C5F4A899E10}",
            },
            .directories = .{
                .App = .{
                    .parent = if (target == .msi) "ProgramFiles64Folder" else "MacApplicationSupportFolder",
                    .name = name,
                },
            },
            .features = .{ .Main = .{ .title = "!(loc.MainFeature)" } },
            .components = .{
                .Message = .{
                    .directory = "App",
                    .feature = "Main",
                    .file = "message.txt",
                },
            },
            .media = if (target == .msi) .{ .layout = "external", .cabinet = "example.cab" } else null,
            .macos = if (target != .msi) .{ .pkg = .{ .identifier = "example.kompouz" } } else null,
        }, .{ .emit_null_optional_fields = false }) catch @panic("OOM");

        const files = b.addWriteFiles();
        _ = files.add("message.txt", "Hello from Kompouz!\n");
        const installer = addInstaller(b, .{
            .definition = files.add("installer.json", json),
            .name = name,
            .target = target,
            .culture = culture,
            .strings = strings.getDirectory(),
        });
        package_step.dependOn(installer.install_step);
        test_step.dependOn(&b.addCheckFile(installer.output, .{}).step);
        const companion = switch (target) {
            .msi => "example.cab",
            .pkg => "Uninstall " ++ name ++ ".pkg",
            .dmg => continue,
        };
        test_step.dependOn(&b.addCheckFile(installer.directory.path(b, companion), .{}).step);
    }
}
