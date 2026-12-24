//! Download and verify the Kompou CLI for the build host.
const std = @import("std");
const builtin = @import("builtin");

const Dir = std.Io.Dir;
const String = []const u8;

const Release = struct {
    version: String,
    sha256: std.json.ArrayHashMap(String),
};

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 3) return error.MissingArguments;

    const output = args[2];
    const dir = Dir.path.dirname(output) orelse return error.InvalidOutputPath;

    const cwd = Dir.cwd();
    const manifest = try cwd.readFileAlloc(io, args[1], arena, .unlimited);
    const release = try std.json.parseFromSliceLeaky(Release, arena, manifest, .{});

    const platform: String, const extension: String = switch (builtin.os.tag) {
        .linux => switch (builtin.cpu.arch) {
            .x86_64 => .{ "linux-x64", "tar.gz" },
            .aarch64 => .{ "linux-arm64", "tar.gz" },
            else => return error.UnsupportedHost,
        },
        .macos => .{ "macos-universal", "dmg" },
        .windows => if (builtin.cpu.arch == .x86_64) .{ "win-x64", "zip" } else return error.UnsupportedHost,
        else => return error.UnsupportedHost,
    };

    const expected = release.sha256.map.get(platform) orelse return error.MissingChecksum;
    const name = try arena.print("kompou-{s}-{s}", .{ release.version, platform });
    const url = try arena.print(
        "https://github.com/cocotone/kompou/releases/download/v{s}/{s}.{s}",
        .{ release.version, name, extension },
    );

    const archive = try Dir.path.join(arena, &.{ dir, "download." ++ extension });
    defer cwd.deleteFile(io, archive) catch {};

    try run(io, &.{ "curl", "-fsSL", "--retry", "3", url, "-o", archive });
    try verify(io, archive, expected);

    switch (builtin.os.tag) {
        .linux => {
            const path = try arena.print("{s}/bin/kompou", .{name});
            try run(io, &.{ "tar", "-xzf", archive, "-C", dir, "--strip-components=2", path });
        },
        .windows => try extractWindowsCli(io, archive, output),
        .macos => {
            const mount = try Dir.path.join(arena, &.{ dir, "volume" });
            try cwd.createDirPath(io, mount);
            defer cwd.deleteDir(io, mount) catch {};

            try run(io, &.{ "hdiutil", "attach", "-quiet", "-readonly", "-nobrowse", "-mountpoint", mount, archive });
            defer run(io, &.{ "hdiutil", "detach", "-quiet", mount }) catch |err|
                std.log.warn("failed to detach {s}: {t}", .{ mount, err });

            const path = try Dir.path.join(arena, &.{ mount, name, "bin", "kompou" });
            try cwd.copyFile(path, cwd, output, io, .{});
        },
        else => unreachable,
    }
}

// Windows tar can fail on unrelated UTF-8 filenames even when extracting a single file.
fn extractWindowsCli(io: std.Io, archive: String, output: String) !void {
    const file = try Dir.cwd().openFile(io, archive, .{});
    defer file.close(io);

    var read_buffer: [16 * 1024]u8 = undefined;
    var reader = file.reader(io, &read_buffer);
    var entries = try std.zip.Iterator.init(&reader);

    const cli = "kompou.exe";
    var name_buffer: [cli.len]u8 = undefined;
    while (try entries.next()) |entry| {
        if (entry.filename_len != cli.len) continue;
        const name = try entry.getFilename(&reader, &name_buffer, .{});
        if (!std.mem.eql(u8, name, cli)) continue;

        var exe = try Dir.cwd().createFileAtomic(io, output, .{ .replace = true });
        defer exe.deinit(io);

        var write_buffer: [16 * 1024]u8 = undefined;
        var writer = exe.file.writer(io, &write_buffer);
        try entry.extractTo(&reader, &writer.interface);
        try writer.flush();
        return exe.replace(io);
    }

    return error.KompouExeNotFound;
}

fn verify(io: std.Io, path: String, expected: String) !void {
    const file = try Dir.cwd().openFile(io, path, .{});
    defer file.close(io);

    var hash = std.crypto.hash.sha2.Sha256.init(.{});
    var buffer: [64 * 1024]u8 = undefined;
    while (file.readStreaming(io, &.{&buffer})) |n| {
        hash.update(buffer[0..n]);
    } else |err| if (err != error.EndOfStream) return err;

    const actual = std.fmt.bytesToHex(hash.finalResult(), .lower);
    if (!std.mem.eql(u8, &actual, expected)) {
        std.log.err("SHA-256 mismatch for {s}: expected {s}, got {s}", .{ path, expected, actual });
        return error.ChecksumMismatch;
    }
}

fn run(io: std.Io, argv: []const String) !void {
    var child = try std.process.spawn(io, .{ .argv = argv });
    const result = try child.wait(io);

    if (!result.eql(.success)) {
        std.log.err("{s} failed ({f})", .{ argv[0], result });
        return error.CommandFailed;
    }
}
