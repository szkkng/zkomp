const std = @import("std");
const Build = std.Build;
const json = @import("src/json.zig");

pub const definition = @import("src/definition.zig");
pub const ProductDefinition = definition.ProductDefinition;
pub const ProductInfo = definition.ProductInfo;
pub const MediaInfo = definition.MediaInfo;
pub const DirectorySpec = definition.DirectorySpec;
pub const DirectoryImport = definition.DirectoryImport;
pub const FeatureSpec = definition.FeatureSpec;
pub const ComponentSpec = definition.ComponentSpec;
pub const FileSpec = definition.FileSpec;
pub const win_dir = definition.win_dir;
pub const mac_dir = definition.mac_dir;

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

/// Generates `installer.json` without running Kompou.
pub fn defineProduct(b: *Build, product: ProductDefinition) Build.LazyPath {
    var paths: std.ArrayList(Build.LazyPath) = .empty;
    const template = json.encodeWithPaths(b.allocator, &product, &paths) catch |err|
        std.debug.panic("invalid Kompou definition: {t}", .{err});

    const files = b.addWriteFiles();
    if (paths.items.len == 0 and product.imports.len == 0) return files.add("installer.json", template);

    // b.path() would look for the renderer in the caller's package.
    const sources = b.addWriteFiles();
    const source = sources.add("render.zig", @embedFile("src/render.zig"));
    _ = sources.add("directory.zig", @embedFile("src/directory.zig"));
    _ = sources.add("Filter.zig", @embedFile("src/Filter.zig"));

    const renderer = b.addExecutable(.{
        .name = "zkomp-render",
        .root_module = b.createModule(.{
            .root_source_file = source,
            .target = b.graph.host,
        }),
    });

    const run = b.addRunArtifact(renderer);
    run.addFileArg2(files.add("installer.json.in", template), .{});
    const output = addTempOutputFileArg(b, run, "installer.json");
    for (paths.items) |path| run.addFileArg2(path, .{ .make_absolute = true });

    if (product.imports.len != 0) {
        run.addArg("--imports");
        for (product.imports) |item| run.addDirectoryArg2(item.source, .{ .make_absolute = true });
    }

    run.setName("write Kompou installer.json");
    return output;
}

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

    const output = addTempOutputFileArg(b, run, filename);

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

    const dir = output.dirname();
    const install = b.addInstallDirectory(.{
        .source_dir = dir,
        .install_dir = options.install_dir,
        .install_subdir = options.install_subdir,
    });

    return .{
        .build_step = &run.step,
        .install_step = &install.step,
        .directory = dir,
        .output = output,
    };
}

/// Steps that use the returned path depend on `run`.
fn addTempOutputFileArg(b: *Build, run: *Build.Step.Run, filename: []const u8) Build.LazyPath {
    const tmp = b.tmpPath();
    run.addDirectoryArg2(tmp, .{
        .make_absolute = true,
        .suffix = b.fmt("{c}{s}", .{ std.fs.path.sep, filename }),
    });
    const result = b.addMutateFiles(tmp);
    result.step.dependOn(&run.step);
    return result.getDirectory().path(b, filename);
}

pub fn build(b: *Build) void {
    if (!b.package.isRoot()) return;

    const fetch = b.addRunArtifact(b.addExecutable(.{
        .name = "fetch-kompou",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/fetch.zig"),
            .target = b.graph.host,
        }),
    }));

    fetch.addFileArg2(b.path("kompou.json"), .{});
    const cli = if (b.graph.host.result.os.tag == .windows) "kompou.exe" else "kompou";
    const binary = fetch.addOutputFileArg2(cli, .{ .make_absolute = true });

    b.step("fetch", "Fetch the pinned Kompou CLI into the bin directory")
        .dependOn(&b.addInstallBinFile(binary, cli).step);

    const test_step = b.step("test", "Run unit tests and check the example installers");
    const package_step = b.step("package", "Copy the example installers to the install prefix");

    const definition_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/definition.zig"),
            .target = b.graph.host,
        }),
    });
    test_step.dependOn(&b.addRunArtifact(definition_tests).step);

    const name = "zkomp Example";
    const message = b.addWriteFiles().add("message.txt", "Hello from zkomp!\n");

    const assets = b.addWriteFiles();
    _ = assets.add("docs/help.txt", "Example documentation.\n");

    // Use a non-default culture to catch a missing --culture.
    const culture = "ja-JP";
    const strings = b.addWriteFiles();
    _ = strings.add(culture ++ ".json",
        \\{"strings":{"MainFeature":"zkomp サンプル"}}
    );

    for (std.meta.tags(InstallerTarget)) |target| {
        const installer_json = defineProduct(b, .{
            .product = .{
                .name = name,
                .manufacturer = "Example",
                .version = "1.0.0",
                .upgrade_code = "{13E65304-AC69-4C09-A3CF-4C5F4A899E10}",
            },
            .directories = &.{.{
                .id = "App",
                .parent = if (target == .msi)
                    win_dir.program_files_64
                else
                    mac_dir.application_support,
                .name = name,
            }},
            .features = &.{.{ .id = "Main", .title = "!(loc.MainFeature)" }},
            .components = &.{.{
                .id = "Message",
                .directory = "App",
                .feature = "Main",
                .file = message,
            }},
            .imports = &.{.{
                .source = assets.getDirectory(),
                .directory = "App",
                .feature = "Main",
                .include_symlinks = target != .msi,
            }},
            .media = if (target == .msi) .{
                .layout = .external,
                .cabinet = "example.cab",
            } else null,
            .macos = if (target != .msi) .{ .pkg = .{ .identifier = "example.zkomp" } } else null,
        });

        const installer = addInstaller(b, .{
            .definition = installer_json,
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
