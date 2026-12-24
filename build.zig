const std = @import("std");
const root = @import("src/root.zig");

pub const definition = root.definition;
pub const ProductDefinition = root.ProductDefinition;
pub const ProductInfo = root.ProductInfo;
pub const MediaInfo = root.MediaInfo;
pub const DirectorySpec = root.DirectorySpec;
pub const DirectoryImport = root.DirectoryImport;
pub const FeatureSpec = root.FeatureSpec;
pub const ComponentSpec = root.ComponentSpec;
pub const FileSpec = root.FileSpec;
pub const win_dir = root.win_dir;
pub const mac_dir = root.mac_dir;
pub const InstallerTarget = root.InstallerTarget;
pub const InstallerOptions = root.InstallerOptions;
pub const Installer = root.Installer;
pub const defineProduct = root.defineProduct;
pub const addInstaller = root.addInstaller;

pub fn build(b: *std.Build) void {
    if (!b.package.isRoot()) return;

    const docs = b.addObject(.{
        .name = "zkomp",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = b.graph.host,
        }),
    });
    const docs_install = b.addInstallDirectory(.{
        .source_dir = docs.getEmittedDocs(),
        .install_dir = .prefix,
        .install_subdir = "docs",
    });
    b.step("docs", "Generate API documentation").dependOn(&docs_install.step);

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
