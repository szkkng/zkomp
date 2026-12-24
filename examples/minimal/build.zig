const std = @import("std");
const zkomp = @import("zkomp");

pub fn build(b: *std.Build) void {
    const exe = b.addExecutable(.{
        .name = "hello",
        .root_module = b.createModule(.{
            .root_source_file = b.path("main.zig"),
            .target = b.resolveTargetQuery(.{ .cpu_arch = .x86_64, .os_tag = .windows }),
            .optimize = .ReleaseSmall,
        }),
    });
    b.installArtifact(exe);

    const definition = zkomp.defineProduct(b, .{
        .product = .{
            .name = exe.name,
            .manufacturer = "Example",
            .version = "1.0.0",
            // Generate once per product with `kompou guid`.
            .upgrade_code = "{0A548C92-DC39-48C1-86F2-8B2F6A510712}",
        },
        .directories = &.{.{
            .id = "App",
            .parent = zkomp.win_dir.program_files_64,
            .name = exe.name,
        }},
        .features = &.{.{ .id = "Main" }},
        .components = &.{.{
            .id = "Exe",
            .directory = "App",
            .feature = "Main",
            .file = exe.getEmittedBin(),
        }},
        .ui = .{ .dialogs = .simple },
    });

    const installer = zkomp.addInstaller(b, .{ .definition = definition });
    const package_step = b.step("package", "Build the installer");
    package_step.dependOn(installer.install_step);
}
