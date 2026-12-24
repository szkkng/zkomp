//! Expand directory imports using Kompou's importDirectory conventions.
const std = @import("std");
const Filter = @import("Filter.zig");
const Dir = std.Io.Dir;
const Allocator = std.mem.Allocator;
const Value = std.json.Value;
const Object = std.json.ObjectMap;
const String = []const u8;

pub fn expand(arena: Allocator, io: std.Io, data: String, sources: []const String) !String {
    var product = try std.json.parseFromSliceLeaky(Value, arena, data, .{ .parse_numbers = false });
    const imports = product.object.fetchOrderedRemove("imports") orelse return error.MissingImports;
    const options = imports.value.array.items;
    if (sources.len != options.len) return error.WrongDirectoryCount;

    var dirs = product.object.get("directories") orelse Value{ .object = .empty };
    var components = product.object.get("components") orelse Value{ .object = .empty };

    for (sources, options) |source, opt| {
        addDirectory(arena, io, source, opt.object, &dirs.object, &components.object) catch |err| {
            std.log.err("cannot import directory '{s}': {t}", .{ source, err });
            return err;
        };
    }

    if (dirs.object.count() != 0) try product.object.put(arena, "directories", dirs);
    if (components.object.count() != 0) try product.object.put(arena, "components", components);
    return std.json.Stringify.valueAlloc(arena, product, .{});
}

fn addDirectory(
    arena: Allocator,
    io: std.Io,
    source: String,
    options: Object,
    dirs: *Object,
    components: *Object,
) !void {
    if (!std.unicode.utf8ValidateSlice(source)) return error.InvalidUtf8;

    const name = Dir.path.basename(std.mem.trimEnd(u8, source, "/\\"));
    const prefix = if (options.get("prefix")) |p|
        p.string
    else
        try toId(arena, if (name.len == 0) "files" else name, false);

    const root = try Dir.cwd().openDir(io, source, .{ .iterate = true });
    defer root.close(io);
    var walker = try root.walkSelectively(arena);
    defer walker.deinit(io);

    var files: std.ArrayList(String) = .empty;
    var links: std.ArrayList(String) = .empty;
    var folders: std.array_hash_map.String(String) = .empty;

    const include_symlinks = options.get("includeSymlinks").?.bool;
    var filter = try Filter.init(arena, options);

    while (try walker.next(io)) |entry| {
        const rel = try arena.dupe(u8, entry.path);
        if (Dir.path.sep == '\\') std.mem.replaceScalar(u8, rel, '\\', '/');
        if (!try filter.accepts(arena, rel, entry.kind == .directory)) continue;

        switch (entry.kind) {
            .directory => {
                try walker.enter(io, entry);
                continue;
            },
            .file => try files.append(arena, rel),
            .sym_link => if (include_symlinks) try links.append(arena, rel) else continue,
            else => continue,
        }

        // Only create folders that contain an imported file or link.
        var path: String = rel;
        while (Dir.path.dirnamePosix(path)) |parent| : (path = parent) {
            const result = try folders.getOrPutValue(arena, parent, "");
            if (result.found_existing) break;
        }
    }

    // Kompou sorts files and links separately, with links last.
    std.mem.sort(String, files.items, {}, less);
    std.mem.sort(String, links.items, {}, less);
    try files.appendSlice(arena, links.items);

    const paths = try arena.dupe(String, folders.keys());
    std.mem.sort(String, paths, {}, less);

    const root_id = options.get("directory").?.string;
    const dir_ids = try importIds(arena, try arena.print("{s}_dir_", .{prefix}), paths);
    for (paths, dir_ids) |path, id| {
        folders.getPtr(path).?.* = id;
        const parent = if (Dir.path.dirnamePosix(path)) |p| folders.get(p).? else root_id;

        var dir: Object = .empty;
        try dir.put(arena, "parent", .{ .string = parent });
        try dir.put(arena, "name", .{ .string = Dir.path.basenamePosix(path) });

        const entry = try dirs.getOrPutValue(arena, id, .{ .object = dir });
        if (entry.found_existing) return error.DuplicateDirectoryId;
    }

    const ids = try importIds(arena, try arena.print("{s}_", .{prefix}), files.items);
    for (files.items, ids) |path, id| {
        const parent = if (Dir.path.dirnamePosix(path)) |p| folders.get(p).? else root_id;

        // Filters and IDs use '/', but Windows extended-length paths require '\'.
        const file_path = try Dir.path.join(arena, &.{ source, path });
        if (Dir.path.sep == '\\') std.mem.replaceScalar(u8, file_path, '/', '\\');

        var file = try defaults(arena, options.get("file"));
        try file.put(arena, "source", .{ .string = file_path });
        var array: std.json.Array = .empty;
        try array.append(arena, .{ .object = file });

        var component = try defaults(arena, options.get("component"));
        try component.put(arena, "directory", .{ .string = parent });
        try component.put(arena, "feature", options.get("feature").?);
        try component.put(arena, "files", .{ .array = array });
        if (options.get("win64")) |flag| try component.put(arena, "win64", flag);

        const entry = try components.getOrPutValue(arena, id, .{ .object = component });
        if (entry.found_existing) return error.DuplicateComponentId;
    }
}

fn defaults(arena: Allocator, value: ?Value) !Object {
    return if (value) |v| v.object.clone(arena) else .empty;
}

fn less(_: void, a: String, b: String) bool {
    return std.mem.lessThan(u8, a, b);
}

// Match the UTF-16 code units and FNV-1a hash used by Kompou's JavaScript helper.
fn toId(arena: Allocator, text: String, disambiguate: bool) !String {
    const words = try std.unicode.utf8ToUtf16LeAlloc(arena, text);
    var hash: u32 = 0x811c9dc5;
    var id: std.ArrayList(u8) = .empty;

    for (words) |le| {
        const word = std.mem.littleToNative(u16, le);
        const c: u8 = if (word < 128) @intCast(word) else '_';
        if (id.items.len == 0 and (std.ascii.isDigit(c) or c == '.')) try id.append(arena, '_');
        try id.append(arena, if (std.ascii.isAlphanumeric(c) or c == '.') c else '_');
        hash = (hash ^ word) *% 0x01000193;
    }

    if (id.items.len == 0) return "_";
    if (disambiguate or id.items.len > 72)
        return arena.print("{s}_{x:0>8}", .{ id.items[0..@min(id.items.len, 63)], hash });
    return id.items;
}

fn importIds(arena: Allocator, prefix: String, paths: []const String) ![]const String {
    const ids = try arena.alloc(String, paths.len);
    var duplicates: std.StringHashMapUnmanaged(bool) = .empty;

    for (paths, ids) |path, *id| {
        id.* = try toId(arena, try std.mem.concat(arena, u8, &.{ prefix, path }), false);
        const entry = try duplicates.getOrPut(arena, id.*);
        entry.value_ptr.* = entry.found_existing;
    }

    // Hash every member of a collision so ordering cannot reassign an ID.
    for (paths, ids) |path, *id| {
        if (duplicates.get(id.*).?)
            id.* = try toId(arena, try std.mem.concat(arena, u8, &.{ prefix, path }), true);
    }

    return ids;
}

test "Kompou identifiers" {
    var mem = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer mem.deinit();

    try std.testing.expectEqualStrings("_9_a_b.c", try toId(mem.allocator(), "9/a b.c", false));
    try std.testing.expectEqual(
        72,
        (try toId(mem.allocator(), &@as([100]u8, @splat('z')), false)).len,
    );
    try std.testing.expectEqualStrings("x__y", try toId(mem.allocator(), "x🎹y", false));

    const paths = [_]String{
        "ピアノ.preset",
        "ギター.preset",
        "Bass.preset",
    };
    const ids = try importIds(mem.allocator(), "Presets_", &paths);
    try std.testing.expectEqualStrings("Presets____.preset_365fa57d", ids[0]);
    try std.testing.expectEqualStrings("Presets____.preset_1f592576", ids[1]);
    try std.testing.expectEqualStrings("Presets_Bass.preset", ids[2]);

    const reordered = try importIds(mem.allocator(), "Presets_", &.{
        "ベース.preset",
        paths[1],
        paths[0],
    });
    try std.testing.expectEqualStrings(ids[0], reordered[2]);
    try std.testing.expectEqualStrings(ids[1], reordered[1]);
}

test "a link to a directory is a single entry and can be skipped" {
    if (@import("builtin").os.tag == .windows) return error.SkipZigTest;

    var mem = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer mem.deinit();
    const arena = mem.allocator();

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const io = std.testing.io;

    try tmp.dir.createDirPath(io, "Versions/A");
    try tmp.dir.writeFile(io, .{ .sub_path = "Versions/A/Core", .data = "" });
    try tmp.dir.symLink(io, "A", "Versions/Current", .{ .is_directory = true });
    const source = try tmp.dir.realPathFileAlloc(io, ".", arena);

    const data =
        \\{"imports":[
        \\  {"directory":"Framework","feature":"Main","prefix":"Mac","includeSymlinks":true},
        \\  {"directory":"Other","feature":"Main","prefix":"Win","includeSymlinks":false}
        \\]}
    ;

    const result = try expand(arena, io, data, &.{ source, source });
    const doc = try std.json.parseFromSliceLeaky(Value, arena, result, .{});
    const components = doc.object.get("components").?.object;

    try std.testing.expectEqual(3, components.count());
    try std.testing.expect(components.contains("Mac_Versions_A_Core"));
    try std.testing.expect(components.contains("Mac_Versions_Current"));
    try std.testing.expect(components.contains("Win_Versions_A_Core"));
}

test "repeated imports reject duplicate IDs and an empty include list selects nothing" {
    var mem = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer mem.deinit();
    const arena = mem.allocator();

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const io = std.testing.io;
    try tmp.dir.writeFile(io, .{ .sub_path = "file.txt", .data = "" });
    const source = try tmp.dir.realPathFileAlloc(io, ".", arena);

    var options = try std.json.parseFromSliceLeaky(Value, arena,
        \\{"directory":"App","feature":"Main","includeSymlinks":false,"include":[]}
    , .{});
    var dirs: Object = .empty;
    var components: Object = .empty;

    try addDirectory(arena, io, source, options.object, &dirs, &components);
    try std.testing.expectEqual(0, components.count());

    _ = options.object.orderedRemove("include");
    try addDirectory(arena, io, source, options.object, &dirs, &components);
    try std.testing.expectEqual(1, components.count());
    try std.testing.expectError(
        error.DuplicateComponentId,
        addDirectory(arena, io, source, options.object, &dirs, &components),
    );
}
