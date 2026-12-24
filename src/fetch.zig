//! Download and verify the Kompou CLI for the build host.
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
        .windows => {
            // Git Bash can put GNU tar ahead of the Windows tar that supports ZIP files.
            const system = try std.unicode.wtf16LeToWtf8Alloc(arena, std.os.windows.getSystemDirectoryWtf16Le());
            const tar = try Dir.path.join(arena, &.{ system, "tar.exe" });
            try run(io, &.{ tar, "-xf", archive, "-C", dir, "kompou.exe" });
        },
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
