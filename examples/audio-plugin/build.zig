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

    const vst3: zkomp.FeatureSpec = .{
        .id = "VST3",
        .description = "The VST3 plug-in and its factory presets",
    };
    const vst3_folder: zkomp.DirectorySpec = .{
        .id = "VST3FOLDER",
        .parent = StandardDirectory.CommonFiles64Folder,
        .name = "VST3",
    };
    const vst3_bundle: zkomp.DirectorySpec = .{
        .id = "VST3BUNDLE",
        .parent = if (mac) MacFolder.MacVST3Folder else vst3_folder.id,
        .name = name ++ ".vst3",
    };
    const vst3_files: zkomp.DirectoryImport = .{
        .source = payload.path(b, vst3_bundle.name),
        .directory = vst3_bundle.id,
        .feature = vst3.id,
        .prefix = "Vst3",
        .include_symlinks = mac,
    };

    const au: zkomp.FeatureSpec = .{
        .id = "AU",
        .title = "Audio Unit",
        .description = "The Audio Unit plug-in",
    };
    const au_bundle: zkomp.DirectorySpec = .{
        .id = "AUBUNDLE",
        .parent = MacFolder.MacComponentsFolder,
        .name = name ++ ".component",
    };
    const au_files: zkomp.DirectoryImport = .{
        .source = payload.path(b, au_bundle.name),
        .directory = au_bundle.id,
        .feature = au.id,
        .prefix = "Au",
    };

    const clap: zkomp.FeatureSpec = .{
        .id = "CLAP",
        .description = "The CLAP plug-in",
    };
    const clap_name = name ++ ".clap";
    const clap_source = payload.path(b, clap_name);
    const clap_dir: zkomp.DirectorySpec = if (mac) .{
        .id = "CLAPBUNDLE",
        .parent = MacFolder.MacCLAPFolder,
        .name = clap_name,
    } else .{
        .id = "CLAPFOLDER",
        .parent = StandardDirectory.CommonFiles64Folder,
        .name = "CLAP",
    };
    const clap_files: zkomp.DirectoryImport = .{
        .source = clap_source,
        .directory = clap_dir.id,
        .feature = clap.id,
        .prefix = "Clap",
    };
    const clap_file: zkomp.ComponentSpec = .{
        .id = "Clap",
        .directory = clap_dir.id,
        .feature = clap.id,
        .file = clap_source,
    };

    const presets_root: zkomp.DirectorySpec = .{
        .id = "PRESETSROOT",
        .parent = StandardDirectory.CommonAppDataFolder,
        .name = "VST3 Presets",
    };
    const presets_vendor: zkomp.DirectorySpec = .{
        .id = "PRESETSVENDOR",
        .parent = if (mac) MacFolder.MacAudioPresetsFolder else presets_root.id,
        .name = vendor,
    };
    const presets_dir: zkomp.DirectorySpec = .{
        .id = "PRESETS",
        .parent = presets_vendor.id,
        .name = name,
    };
    const presets: zkomp.DirectoryImport = .{
        .source = b.path("payload/presets"),
        .directory = presets_dir.id,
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
            vst3_bundle,
            au_bundle,
            clap_dir,
            presets_vendor,
            presets_dir,
        } else &.{
            vst3_folder,
            vst3_bundle,
            clap_dir,
            presets_root,
            presets_vendor,
            presets_dir,
        },
        .features = if (mac) &.{
            vst3,
            au,
            clap,
        } else &.{ vst3, clap },

        .imports = if (mac) &.{
            vst3_files,
            au_files,
            clap_files,
            presets,
        } else &.{ vst3_files, presets },

        // CLAP is a bundle on macOS and a single file on Windows.
        .components = if (mac) &.{} else &.{clap_file},

        .macos = if (mac) .{
            .pkg = .{
                .identifier = "com.example.kompou.examplesynth",
                .minimum_system_version = "13.0",
            },
            .dmg = .{ .volume_name = name },
        } else null,
    });
}
