//! Resolve paths and expand directory imports once Zig has built the inputs.
const std = @import("std");
const directory = @import("directory.zig");

/// Marks where to insert the next file path from the command line.
/// A NUL byte cannot appear in valid UTF-8 JSON.
pub const path_marker = 0;

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len < 3) return error.MissingArguments;

    const cwd = std.Io.Dir.cwd();
    const template = try cwd.readFileAlloc(init.io, args[1], arena, .unlimited);
    var out: std.Io.Writer.Allocating = .init(arena);
    defer out.deinit();

    const end = for (args[3..], 3..) |arg, i| {
        if (std.mem.eql(u8, arg, "--imports")) break i;
    } else args.len;

    try render(&out.writer, template, args[3..end]);
    const data = if (end == args.len)
        out.written()
    else
        try directory.expand(arena, init.io, out.written(), args[end + 1 ..]);

    try cwd.writeFile(init.io, .{ .sub_path = args[2], .data = data });
}

pub fn render(w: *std.Io.Writer, template: []const u8, paths: []const []const u8) !void {
    var parts = std.mem.splitScalar(u8, template, path_marker);
    try w.writeAll(parts.first());
    for (paths) |path| {
        const part = parts.next() orelse return error.ExtraPath;
        if (!std.unicode.utf8ValidateSlice(path)) return error.InvalidUtf8;
        try std.json.Stringify.value(path, .{}, w);
        try w.writeAll(part);
    }
    if (parts.next() != null) return error.MissingPath;
}

test "each marker needs one UTF-8 path" {
    var buffer: [32]u8 = undefined;
    var writer: std.Io.Writer = .fixed(&buffer);
    try std.testing.expectError(error.MissingPath, render(&writer, "\x00", &.{}));
    try std.testing.expectError(error.ExtraPath, render(&writer, "{}", &.{"extra"}));
    try std.testing.expectError(error.InvalidUtf8, render(&writer, "\x00", &.{"\xff"}));
}
