const std = @import("std");
const zkomp = @import("zkomp");
const StandardDirectory = zkomp.StandardDirectory;
const MacFolder = zkomp.MacFolder;

const name = "Example Synth";
const vendor = "Kompou examples";

pub fn build(b: *std.Build) void {
    const package_step = b.step("package", "Build all installers");
    const windows = definePlugin(b, .windows);
    const macos = definePlugin(b, .macos);

    for (std.meta.tags(zkomp.InstallerTarget)) |target| {
        const installer = zkomp.addInstaller(b, .{
            .definition = switch (target) {
                .msi => windows,
                .pkg, .dmg => macos,
            },
            .name = name,
            .target = target,
        });

        const format = @tagName(target);
        const step = b.step(format, b.fmt("Build {s}.{s}", .{ name, format }));
        step.dependOn(installer.install_step);
        package_step.dependOn(step);
    }
}

fn definePlugin(b: *std.Build, platform: enum { windows, macos }) std.Build.LazyPath {
    const mac = platform == .macos;
    const payload = b.path(if (mac) "payload/macos" else "payload/windows");

    // Each format is a separate choice in the installer.
    const vst3: zkomp.FeatureSpec = .{
        .id = "VST3",
        .description = "The VST3 plug-in and its factory presets",
    };
    const au: zkomp.FeatureSpec = .{
        .id = "AU",
        .title = "Audio Unit",
        .description = "The Audio Unit plug-in",
    };
    const clap: zkomp.FeatureSpec = .{
        .id = "CLAP",
        .description = "The CLAP plug-in",
    };

    const vst3_bundle: zkomp.DirectoryImport = .{
        .source = payload.path(b, name ++ ".vst3"),
        .directory = "VST3BUNDLE",
        .feature = vst3.id,
        .prefix = "Vst3",
        .include_symlinks = mac,
    };
    const presets: zkomp.DirectoryImport = .{
        .source = b.path("payload/presets"),
        .directory = "PRESETS",
        .feature = vst3.id,
        .prefix = "Presets",
        .include_symlinks = mac,
    };

    return zkomp.defineProduct(b, .{
        .product = .{
            .name = name,
            .manufacturer = vendor,
            .version = "1.0.0",
            .upgrade_code = "{8E2B5C71-4A3D-4F09-B6E8-1D7C9A0F3B52}",
            .scope = .per_machine,
        },
        .directories = if (mac) &.{
            .{
                .id = "VST3BUNDLE",
                .parent = MacFolder.MacVST3Folder,
                .name = name ++ ".vst3",
            },
            .{
                .id = "AUBUNDLE",
                .parent = MacFolder.MacComponentsFolder,
                .name = name ++ ".component",
            },
            .{
                .id = "CLAPBUNDLE",
                .parent = MacFolder.MacCLAPFolder,
                .name = name ++ ".clap",
            },
            .{
                .id = "PRESETSVENDOR",
                .parent = MacFolder.MacAudioPresetsFolder,
                .name = vendor,
            },
            .{
                .id = "PRESETS",
                .parent = "PRESETSVENDOR",
                .name = name,
            },
        } else &.{
            .{
                .id = "VST3FOLDER",
                .parent = StandardDirectory.CommonFiles64Folder,
                .name = "VST3",
            },
            .{
                .id = "VST3BUNDLE",
                .parent = "VST3FOLDER",
                .name = name ++ ".vst3",
            },
            .{
                .id = "CLAPFOLDER",
                .parent = StandardDirectory.CommonFiles64Folder,
                .name = "CLAP",
            },
            .{
                .id = "PRESETSROOT",
                .parent = StandardDirectory.CommonAppDataFolder,
                .name = "VST3 Presets",
            },
            .{
                .id = "PRESETSVENDOR",
                .parent = "PRESETSROOT",
                .name = vendor,
            },
            .{
                .id = "PRESETS",
                .parent = "PRESETSVENDOR",
                .name = name,
            },
        },
        .features = if (mac) &.{ vst3, au, clap } else &.{ vst3, clap },

        // CLAP is a bundle on macOS and a single file on Windows.
        .imports = if (mac) &.{
            vst3_bundle,
            .{
                .source = payload.path(b, name ++ ".component"),
                .directory = "AUBUNDLE",
                .feature = au.id,
                .prefix = "Au",
            },
            .{
                .source = payload.path(b, name ++ ".clap"),
                .directory = "CLAPBUNDLE",
                .feature = clap.id,
                .prefix = "Clap",
            },
            presets,
        } else &.{ vst3_bundle, presets },

        .components = if (mac) &.{} else &.{.{
            .id = "Clap",
            .directory = "CLAPFOLDER",
            .feature = clap.id,
            .files = &.{.{ .source = payload.path(b, name ++ ".clap") }},
        }},

        .macos = if (mac) .{
            .pkg = .{
                .identifier = "com.example.kompou.examplesynth",
                .minimum_system_version = "13.0",
            },
            .dmg = .{ .volume_name = name },
        } else null,
    });
}
