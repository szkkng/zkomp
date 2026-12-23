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
pub const StandardDirectory = definition.StandardDirectory;
pub const MacFolder = definition.MacFolder;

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
    _ = sources.add("glob.zig", @embedFile("src/glob.zig"));

    const renderer = b.addExecutable(.{
        .name = "kompouz-render",
        .root_module = b.createModule(.{
            .root_source_file = source,
            .target = b.graph.host,
        }),
    });

    const run = b.addRunArtifact(renderer);
    run.addFileArg2(files.add("installer.json.in", template), .{});
    const output = run.addOutputFileArg2("installer.json", .{});
    for (paths.items) |path| run.addFileArg2(path, .{ .make_absolute = true });

    if (product.imports.len != 0) {
        // Rescan on each build because files can change while the directory path stays the same.
        run.has_side_effects = true;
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

    const test_step = b.step("test", "Run unit tests and check the example installers");
    const package_step = b.step("package", "Copy the example installers to the install prefix");

    const definition_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/definition.zig"),
            .target = b.graph.host,
        }),
    });
    test_step.dependOn(&b.addRunArtifact(definition_tests).step);

    const name = "Kompouz Example";
    const message = b.addWriteFiles().add("message.txt", "Hello from Kompouz!\n");

    const assets = b.addWriteFiles();
    _ = assets.add("docs/help.txt", "Example documentation.\n");

    // Use a non-default culture to catch a missing --culture.
    const culture = "ja-JP";
    const strings = b.addWriteFiles();
    _ = strings.add(culture ++ ".json",
        \\{"strings":{"MainFeature":"Kompouz サンプル"}}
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
                .parent = if (target == .msi) StandardDirectory.ProgramFiles64Folder else MacFolder.MacApplicationSupportFolder,
                .name = name,
            }},
            .features = &.{.{ .id = "Main", .title = "!(loc.MainFeature)" }},
            .components = &.{.{
                .id = "Message",
                .directory = "App",
                .feature = "Main",
                .files = &.{.{ .source = message }},
            }},
            .imports = &.{.{
                .source = assets.getDirectory(),
                .directory = "App",
                .feature = "Main",
                .include_symlinks = target != .msi,
            }},
            .media = if (target == .msi) .{ .layout = .external, .cabinet = "example.cab" } else null,
            .macos = if (target != .msi) .{ .pkg = .{ .identifier = "example.kompouz" } } else null,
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
