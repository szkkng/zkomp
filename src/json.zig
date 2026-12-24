//! Encode Zig installer definitions using Kompou's JSON keys and values.
const std = @import("std");
const Allocator = std.mem.Allocator;
const renderer = @import("render.zig");
const Paths = std.ArrayList(std.Build.LazyPath);

pub const Error = std.json.Stringify.Error || error{
    OutOfMemory,
    InvalidUtf8,
    InvalidNumber,
    DuplicateKey,
    EmptyId,
    UnresolvedPath,
};

/// The caller owns the returned slice.
pub fn encode(allocator: Allocator, value: anytype) ![]u8 {
    return encodeWithPaths(allocator, value, null);
}

/// If provided, `paths` collects unresolved paths in template order. The paths
/// reference the original input strings. The caller owns the returned slice.
pub fn encodeWithPaths(allocator: Allocator, value: anytype, paths: ?*Paths) ![]u8 {
    var out: std.Io.Writer.Allocating = .init(allocator);
    defer out.deinit();
    var jw: std.json.Stringify = .{ .writer = &out.writer };
    var e: Emitter = .{
        .allocator = allocator,
        .jw = &jw,
        .paths = paths,
    };
    e.value(value) catch |err| switch (err) {
        error.WriteFailed => return error.OutOfMemory,
        else => return err,
    };
    return out.toOwnedSlice();
}

pub const Emitter = struct {
    allocator: Allocator,
    jw: *std.json.Stringify,
    paths: ?*Paths,

    pub fn key(e: *Emitter, name: []const u8) Error!void {
        if (!std.unicode.utf8ValidateSlice(name)) return error.InvalidUtf8;
        try e.jw.objectField(name);
    }

    pub fn string(e: *Emitter, text: []const u8) Error!void {
        if (!std.unicode.utf8ValidateSlice(text)) return error.InvalidUtf8;
        try e.jw.write(text);
    }

    pub fn value(e: *Emitter, v: anytype) Error!void {
        const T = @TypeOf(v);
        if (T == std.Build.LazyPath) {
            if (v == .relative and v.relative.base == .cwd and
                std.fs.path.isAbsolute(v.relative.sub_path))
            {
                return e.string(v.relative.sub_path);
            }

            const paths = e.paths orelse return error.UnresolvedPath;
            try paths.append(e.allocator, v);
            try e.jw.beginWriteRaw();
            try e.jw.writer.writeByte(renderer.path_marker);
            e.jw.endWriteRaw();
            return;
        }
        switch (@typeInfo(T)) {
            .bool, .int, .comptime_int => try e.jw.write(v),
            .float, .comptime_float => {
                if (!std.math.isFinite(@as(f64, v))) return error.InvalidNumber;
                try e.jw.write(v);
            },
            .optional => if (v) |some| try e.value(some) else try e.jw.write(null),
            .@"enum" => try e.string(tagName(v)),
            .pointer => |pointer| switch (pointer.size) {
                .slice => if (pointer.child == u8)
                    try e.string(v)
                else if (comptime isKeyed(pointer.child))
                    try e.keyed(pointer.child, v)
                else {
                    try e.jw.beginArray();
                    for (v) |item| try e.value(item);
                    try e.jw.endArray();
                },
                .one => switch (@typeInfo(pointer.child)) {
                    .array => try e.value(@as([]const std.meta.Elem(pointer.child), v)),
                    else => try e.value(v.*),
                },
                else => @compileError("cannot write " ++ @typeName(T) ++ " as JSON"),
            },
            .array => try e.value(@as([]const std.meta.Elem(T), &v)),
            .@"struct" => |info| {
                if (@hasDecl(T, "jsonWrite")) return v.jsonWrite(e);
                if (info.is_tuple) {
                    try e.jw.beginArray();
                    inline for (info.field_names) |name| try e.value(@field(v, name));
                    try e.jw.endArray();
                    return;
                }
                try e.jw.beginObject();
                try e.fields(v, null);
                try e.jw.endObject();
            },
            .@"union" => {
                if (@hasDecl(T, "jsonWrite")) return v.jsonWrite(e);
                try e.jw.beginObject();
                if (@hasDecl(T, "json_tag")) {
                    try e.key(T.json_tag);
                    try e.string(tagName(std.meta.activeTag(v)));
                    switch (v) {
                        inline else => |payload| switch (@typeInfo(@TypeOf(payload))) {
                            .void => {},
                            .@"struct" => try e.fields(payload, null),
                            else => @compileError(@typeName(T) ++
                                ": a variant of a union with json_tag is a struct or void"),
                        },
                    }
                } else {
                    try e.member(v);
                }
                try e.jw.endObject();
            },
            else => @compileError("cannot write " ++ @typeName(T) ++ " as JSON"),
        }
    }

    /// Writes the fields of a struct into the open object, without `skip`.
    pub fn fields(e: *Emitter, v: anytype, comptime skip: ?[]const u8) Error!void {
        const T = @TypeOf(v);
        const info = @typeInfo(T).@"struct";
        inline for (info.field_names, info.field_types, info.field_attrs) |name, Field, attrs| {
            const skipped = comptime if (skip) |skipped_name|
                std.mem.eql(u8, skipped_name, name)
            else
                false;
            if (!skipped) {
                const field_value = @field(v, name);
                const required = comptime attrs.defaultValue(Field) == null;
                if (required or !isAbsent(field_value)) {
                    if (comptime isInlineUnion(@FieldType(T, name))) {
                        try e.member(field_value);
                    } else {
                        try e.key(comptime camelCase(name));
                        try e.value(field_value);
                    }
                }
            }
        }
    }

    /// Writes `"<tag>": payload` of a union into the open object.
    fn member(e: *Emitter, v: anytype) Error!void {
        if (@typeInfo(@TypeOf(v)) == .optional) return e.member(v.?);
        switch (v) {
            inline else => |payload, tag| {
                try e.key(comptime camelCase(@tagName(tag)));
                if (@TypeOf(payload) == void) try e.jw.write(true) else try e.value(payload);
            },
        }
    }

    fn keyed(e: *Emitter, comptime T: type, items: []const T) Error!void {
        var seen: std.StringHashMapUnmanaged(void) = .empty;
        defer seen.deinit(e.allocator);
        try e.jw.beginObject();
        for (items) |item| {
            const id = @field(item, T.json_key);
            const name: []const u8 = switch (@typeInfo(@TypeOf(id))) {
                .@"enum" => tagName(id),
                else => id,
            };
            if (name.len == 0) return error.EmptyId;
            if (try seen.fetchPut(e.allocator, name, {}) != null) return error.DuplicateKey;
            try e.key(name);
            try e.keyedValue(item);
        }
        try e.jw.endObject();
    }

    fn keyedValue(e: *Emitter, item: anytype) Error!void {
        const T = @TypeOf(item);
        if (@hasDecl(T, "json_value")) {
            try e.value(@field(item, T.json_value));
        } else {
            try e.jw.beginObject();
            try e.fields(item, T.json_key);
            try e.jw.endObject();
        }
    }
};

fn isAbsent(v: anytype) bool {
    const T = @TypeOf(v);
    if (T == std.Build.LazyPath) return false;
    return switch (@typeInfo(T)) {
        .optional => v == null,
        .pointer => |pointer| pointer.size == .slice and pointer.child != u8 and v.len == 0,
        .@"struct" => |info| inline for (info.field_names) |name| {
            if (!isAbsent(@field(v, name))) break false;
        } else !info.is_tuple,
        else => false,
    };
}

fn isKeyed(comptime T: type) bool {
    return switch (@typeInfo(T)) {
        .@"struct" => @hasDecl(T, "json_key"),
        else => false,
    };
}

fn isInlineUnion(comptime T: type) bool {
    return switch (@typeInfo(T)) {
        .@"union" => @hasDecl(T, "json_inline"),
        .optional => |optional| isInlineUnion(optional.child),
        else => false,
    };
}

/// Returns the JSON spelling of an enum tag in static storage.
pub fn tagName(tag: anytype) []const u8 {
    @setEvalBranchQuota(100_000);
    return switch (tag) {
        inline else => |t| comptime camelCase(@tagName(t)),
    };
}

/// Removes each `_` that precedes a lowercase letter and capitalizes the
/// letter. Everything else is kept.
inline fn camelCase(comptime name: []const u8) []const u8 {
    return comptime converted: {
        @setEvalBranchQuota(100_000);
        var buffer: [name.len]u8 = undefined;
        var len: usize = 0;
        var i: usize = 0;
        while (i < name.len) : (i += 1) {
            if (name[i] == '_' and i + 1 < name.len and std.ascii.isLower(name[i + 1])) {
                buffer[len] = std.ascii.toUpper(name[i + 1]);
                i += 1;
            } else {
                buffer[len] = name[i];
            }
            len += 1;
        }
        const result = buffer[0..len].*;
        break :converted &result;
    };
}

const testing = std.testing;

fn expectEncoded(expected: []const u8, value: anytype) !void {
    const actual = try encode(testing.allocator, value);
    defer testing.allocator.free(actual);
    try testing.expectEqualStrings(expected, actual);
}

test "camelCase only removes underscores before lowercase letters" {
    try testing.expectEqualStrings("perUserOrMachine", camelCase("per_user_or_machine"));
    try testing.expectEqualStrings("x86_64", camelCase("x86_64"));
    try testing.expectEqualStrings("MY_ID", camelCase("MY_ID"));
    try testing.expectEqualStrings("Component_", camelCase("Component_"));
}

test "unset options are omitted and explicit false, zero and empty strings are preserved" {
    const Options = struct {
        enabled: ?bool = null,
        count: ?u16 = null,
        label: ?[]const u8 = null,
    };
    try expectEncoded("{}", Options{});
    try expectEncoded(
        \\{"enabled":false,"count":0,"label":""}
    , Options{
        .enabled = false,
        .count = 0,
        .label = "",
    });
}

test "a nested group is omitted when all its fields are absent" {
    const Options = struct {
        group: struct { enabled: ?bool = null } = .{},
    };
    try expectEncoded("{}", Options{});
    try expectEncoded(
        \\{"group":{"enabled":false}}
    , Options{ .group = .{ .enabled = false } });
}

test "empty lists are kept for required fields and non-null optionals" {
    const Lists = struct {
        required: []const u16,
        defaulted: []const u16 = &.{},
        optional: ?[]const u16 = null,
    };
    try expectEncoded(
        \\{"required":[]}
    , Lists{ .required = &.{}, .defaulted = &.{} });
    try expectEncoded(
        \\{"required":[],"optional":[]}
    , Lists{ .required = &.{}, .optional = &.{} });
}

test "json_key preserves IDs while field names and enum tags use camelCase" {
    const Entry = struct {
        id: []const u8,
        install_scope: enum { per_user, per_machine },

        pub const json_key = "id";
    };
    const entries: []const Entry = &.{
        .{ .id = "my_app", .install_scope = .per_user },
        .{ .id = "MyTool", .install_scope = .per_machine },
    };
    try expectEncoded(
        \\{"my_app":{"installScope":"perUser"},"MyTool":{"installScope":"perMachine"}}
    , entries);
}

const TestProperty = struct {
    name: []const u8,
    value: []const u8,

    pub const json_key = "name";
    pub const json_value = "value";
};

test "json_value writes the selected field directly under its key" {
    const properties: []const TestProperty = &.{.{ .name = "APP_NAME", .value = "my_app" }};
    try expectEncoded(
        \\{"APP_NAME":"my_app"}
    , properties);
}

test "keyed entries require unique, nonempty IDs" {
    const empty: []const TestProperty = &.{.{ .name = "", .value = "a" }};
    const duplicate: []const TestProperty = &.{
        .{ .name = "KEY", .value = "a" },
        .{ .name = "KEY", .value = "b" },
    };
    try testing.expectError(error.EmptyId, encode(testing.allocator, empty));
    try testing.expectError(error.DuplicateKey, encode(testing.allocator, duplicate));
}

test "json_inline places the selected union field in the parent object" {
    const Placement = union(enum) {
        before: []const u8,
        after: []const u8,

        pub const json_inline = true;
    };
    const Action = struct { name: []const u8, at: Placement };
    try expectEncoded(
        \\{"name":"Check","after":"InstallFiles"}
    , Action{ .name = "Check", .at = .{ .after = "InstallFiles" } });
}

test "json_tag writes the union tag alongside the payload fields" {
    const Control = union(enum) {
        check_box: struct { checked: bool },
        separator,

        pub const json_tag = "type";
    };
    try expectEncoded(
        \\{"type":"checkBox","checked":true}
    , Control{ .check_box = .{ .checked = true } });
    try expectEncoded(
        \\{"type":"separator"}
    , @as(Control, .separator));
}

test "cwdRelativePath only encodes absolute paths without a build step" {
    // cwdRelativePath only uses the graph's arena.
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var graph: std.Build.Graph = undefined;
    graph.arena = arena.allocator();

    const absolute = if (@import("builtin").os.tag == .windows) "C:\\app.exe" else "/app.exe";
    const expected = try std.json.Stringify.valueAlloc(testing.allocator, absolute, .{});
    defer testing.allocator.free(expected);
    try expectEncoded(expected, graph.cwdRelativePath(absolute));
    try testing.expectError(
        error.UnresolvedPath,
        encode(testing.allocator, graph.cwdRelativePath("app.exe")),
    );
}

test "deferred paths keep their order and are escaped independently of literal text" {
    const LazyPath = std.Build.LazyPath;
    const input = .{
        .label = "a\x00b",
        .files = [_]LazyPath{ LazyPath.zig_exe, LazyPath.cache_root },
    };
    var paths: Paths = .empty;
    defer paths.deinit(testing.allocator);
    const template = try encodeWithPaths(testing.allocator, input, &paths);
    defer testing.allocator.free(template);
    try testing.expectEqual(2, paths.items.len);
    try testing.expectEqual(.zig_exe, paths.items[0].relative.base);
    try testing.expectEqual(.local_cache, paths.items[1].relative.base);

    var out: std.Io.Writer.Allocating = .init(testing.allocator);
    defer out.deinit();
    try renderer.render(&out.writer, template, &.{ "C:\\My App\\zig.exe", "/tmp/\"cache\"" });
    try testing.expectEqualStrings(
        \\{"label":"a\u0000b","files":["C:\\My App\\zig.exe","/tmp/\"cache\""]}
    , out.written());
}

test "invalid UTF-8 is rejected in both keys and string values" {
    const invalid_key: []const TestProperty = &.{.{ .name = "\xff", .value = "ok" }};
    try testing.expectError(error.InvalidUtf8, encode(testing.allocator, invalid_key));
    try testing.expectError(error.InvalidUtf8, encode(testing.allocator, "\xff"));
}

test "NaN and both infinities are rejected" {
    try testing.expectError(error.InvalidNumber, encode(testing.allocator, std.math.nan(f64)));
    try testing.expectError(error.InvalidNumber, encode(testing.allocator, std.math.inf(f64)));
    try testing.expectError(error.InvalidNumber, encode(testing.allocator, -std.math.inf(f64)));
}

test "the caller owns the encoded bytes independently of the input" {
    var name = "Synth".*;
    const bytes = try encode(testing.allocator, &name);
    defer testing.allocator.free(bytes);

    @memset(&name, 'x');
    try testing.expectEqualStrings("\"Synth\"", bytes);
}

test "allocation failures release the output buffer and key tracking storage" {
    try testing.checkAllAllocationFailures(testing.allocator, struct {
        fn run(allocator: Allocator) !void {
            const properties: []const TestProperty = &.{.{ .name = "KEY", .value = "value" }};
            const bytes = try encode(allocator, properties);
            defer allocator.free(bytes);
        }
    }.run, .{});
}
