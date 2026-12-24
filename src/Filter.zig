//! Kompou's directory filters operate on JavaScript UTF-16 code units.
const std = @import("std");
const Allocator = std.mem.Allocator;
const Filter = @This();
const Pattern = []const u16;

include: ?[]const Pattern,
exclude: []const Pattern,

units: std.ArrayList(u16) = .empty,
matched: std.ArrayList(bool) = .empty,

pub fn init(arena: Allocator, options: std.json.ObjectMap) !Filter {
    return .{
        .include = if (options.get("include")) |list| try compile(arena, list) else null,
        .exclude = if (options.get("exclude")) |list| try compile(arena, list) else &.{},
    };
}

fn compile(arena: Allocator, list: std.json.Value) ![]const Pattern {
    const result = try arena.alloc(Pattern, list.array.items.len);
    for (result, list.array.items) |*pattern, item| {
        const text = item.string;
        if (text.len == 0) return error.EmptyPattern;

        // A bare name matches at every depth. An initial slash anchors it.
        const rooted = if (text[0] == '/')
            text[1..]
        else if (std.mem.findScalar(u8, text, '/') == null)
            try std.mem.concat(arena, u8, &.{ "**/", text })
        else
            text;
        pattern.* = try std.unicode.utf8ToUtf16LeAlloc(arena, rooted);
    }
    return result;
}

pub fn accepts(self: *Filter, arena: Allocator, path: []const u8, directory: bool) !bool {
    if (self.exclude.len == 0 and (directory or self.include == null)) return true;

    self.units.clearRetainingCapacity();
    try std.unicode.utf8ToUtf16LeArrayList(arena, &self.units, path);
    try self.matched.resize(arena, self.units.items.len + 1);

    for (self.exclude) |pattern| if (self.matches(pattern)) return false;
    if (directory) return true;

    const include = self.include orelse return true;
    for (include) |pattern| if (self.matches(pattern)) return true;
    return false;
}

fn lower(unit: u16) u16 {
    return if (unit < 128) std.ascii.toLower(@intCast(unit)) else unit;
}

fn matches(self: *Filter, pattern: Pattern) bool {
    const path = self.units.items;
    // Each flag records whether the pattern so far matches path[0..i].
    // Keeping these prefixes avoids recursive backtracking with repeated stars.
    const matched = self.matched.items;
    @memset(matched, false);
    matched[0] = true;

    var rest = pattern;
    while (rest.len != 0) {
        const c = rest[0];
        rest = rest[1..];

        if (c != '*') {
            var i = path.len;
            while (i > 0) : (i -= 1) {
                const unit = path[i - 1];
                matched[i] = matched[i - 1] and
                    (if (c == '?') unit != '/' else lower(c) == lower(unit));
            }
            matched[0] = false;
            continue;
        }

        const deep = rest.len != 0 and rest[0] == '*';
        if (deep) rest = rest[1..];
        const folders = deep and rest.len != 0 and rest[0] == '/';
        if (folders) rest = rest[1..];

        var active = false;
        for (path, 0..) |unit, i| {
            // Upstream uses .* for ** and [^/]* for a single star.
            const allowed = if (deep) switch (unit) {
                '\r', '\n', 0x2028, 0x2029 => false,
                else => true,
            } else unit != '/';
            active = (active or matched[i]) and allowed;
            if (active and (!folders or unit == '/')) matched[i + 1] = true;
        }
    }

    return matched[path.len];
}

test "directory filters match Kompou's glob expressions" {
    var mem = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer mem.deinit();
    const a = mem.allocator();

    for ([_]struct { []const u8, []const u8, bool }{
        .{ "**/a?.TXT", "lib/ab.txt", true },
        .{ "**/a?.TXT", "ab.txt", true },
        .{ "lib/*.txt", "lib/sub/ab.txt", false },
        .{ "/app", "bin/app", false },
        .{ "app", "bin/app", true },

        .{ "a/**/z", "a/z", true },
        .{ "a/**/z", "a/b/c/z", true },
        .{ "a**/b", "axb", false },

        .{ "?.txt", "雪.txt", true },
        .{ "?.txt", "🎹.txt", false },
        .{ "??.txt", "🎹.txt", true },

        .{ "a*b", "a\nb", true },
        .{ "a**b", "a\nb", false },
        .{ "x", "a\n/x", false },

        .{ "*.pdb", "DIR/File.PDB", true },
    }) |case| {
        const json = try std.json.Stringify.valueAlloc(a, .{ .include = .{case[0]} }, .{});
        const options = try std.json.parseFromSliceLeaky(std.json.Value, a, json, .{});
        var filter = try init(a, options.object);
        try std.testing.expectEqual(case[2], try filter.accepts(a, case[1], false));
    }
}
