const std = @import("std");
const Writer = std.Io.Writer;
const Buffer = @This();

pub const black: u4 = 0;
pub const red: u4 = 1;
pub const green: u4 = 2;
pub const brown: u4 = 3;
pub const blue: u4 = 4;
pub const magenta: u4 = 5;
pub const cyan: u4 = 6;
pub const white: u4 = 7;
pub const gray: u4 = 8;
pub const bred: u4 = 9;
pub const bgreen: u4 = 10;
pub const yellow: u4 = 11;
pub const bblue: u4 = 12;
pub const bmagenta: u4 = 13;
pub const bcyan: u4 = 14;
pub const bwhite: u4 = 15;

pub const Cell = packed struct(u32) {
    ch: u21 = ' ',
    fg: u4 = white,
    bg: u3 = 0,
    _: u4 = 0,

    pub const stale: Cell = .{ .ch = 0 };
};

pub const Color = struct { index: u4, rgb: u24 };

cells: []Cell,
w: i32,
h: i32,

pub fn init(cells: []Cell, w: i32, h: i32) Buffer {
    return .{ .cells = cells[0..@intCast(w * h)], .w = w, .h = h };
}

pub fn clear(b: Buffer) void {
    @memset(b.cells, .{});
}

pub fn row(b: Buffer, y: i32) []Cell {
    return b.cells[@intCast(y * b.w)..][0..@intCast(b.w)];
}

fn at(b: Buffer, x: i32, y: i32) ?*Cell {
    if (x < 0 or y < 0 or x >= b.w or y >= b.h) return null;
    return &b.cells[@intCast(y * b.w + x)];
}

pub fn put(b: Buffer, x: i32, y: i32, ch: u21, fg: u4) void {
    if (b.at(x, y)) |c| {
        c.ch = ch;
        c.fg = fg;
    }
}

pub fn paint(b: Buffer, x: i32, y: i32, ch: u21, fg: u4, bg: u3) void {
    if (b.at(x, y)) |c| c.* = .{ .ch = ch, .fg = fg, .bg = bg };
}

pub fn rect(b: Buffer, x: i32, y: i32, w: i32, h: i32, ch: u21, fg: u4, bg: u3) void {
    var j = y;
    while (j < y + h) : (j += 1) {
        var i = x;
        while (i < x + w) : (i += 1) b.paint(i, j, ch, fg, bg);
    }
}

pub fn text(b: Buffer, x: i32, y: i32, s: []const u8, fg: u4) i32 {
    var it = (std.unicode.Utf8View.init(s) catch return x).iterator();
    var i = x;
    while (it.nextCodepoint()) |cp| : (i += 1) b.put(i, y, cp, fg);
    return i;
}

pub fn flush(b: Buffer, out: *Writer, shown: []Cell, rgb: []const Color) Writer.Error!void {
    var last: ?Cell = null;
    var cx: i32 = -1;
    var cy: i32 = -1;
    var y: i32 = 0;
    while (y < b.h) : (y += 1) {
        for (b.row(y), shown[@intCast(y * b.w)..][0..@intCast(b.w)], 0..) |c, *old, i| {
            if (c == old.*) continue;
            const x: i32 = @intCast(i);
            if (cx != x or cy != y) try out.print("\x1b[{d};{d}H", .{ y + 1, x + 1 });
            try writeCell(out, c, &last, rgb);
            old.* = c;
            cx = x + 1;
            cy = y;
        }
    }
    try out.flush();
}

pub fn print(b: Buffer, out: *Writer, rgb: []const Color) Writer.Error!void {
    var y: i32 = 0;
    while (y < b.h) : (y += 1) {
        var last: ?Cell = null;
        for (b.row(y)) |c| try writeCell(out, c, &last, rgb);
        try out.writeAll("\x1b[0m\n");
    }
    try out.flush();
}

pub fn setConsolePalette(out: *Writer, colors: []const Color) Writer.Error!void {
    try out.writeAll("\x1b]R");
    for (colors) |c| try out.print("\x1b]P{x}{x:0>6}", .{ c.index, c.rgb });
}

fn writeCell(out: *Writer, c: Cell, last: *?Cell, rgb: []const Color) Writer.Error!void {
    if (last.* == null or last.*.?.fg != c.fg or last.*.?.bg != c.bg) {
        try out.print("\x1b[{d};{d}m", .{ if (c.fg < 8) 30 + @as(u8, c.fg) else 82 + @as(u8, c.fg), 40 + @as(u8, c.bg) });
        for (rgb) |p| {
            if (p.index == c.fg) try out.print("\x1b[38;2;{d};{d};{d}m", .{ p.rgb >> 16, p.rgb >> 8 & 255, p.rgb & 255 });
            if (p.index == c.bg) try out.print("\x1b[48;2;{d};{d};{d}m", .{ p.rgb >> 16, p.rgb >> 8 & 255, p.rgb & 255 });
        }
    }
    last.* = c;
    // Error messages reach the grid as they came: no control byte may get to the terminal.
    const ch = if (c.ch < 0x20 or (c.ch >= 0x7f and c.ch < 0xa0)) ' ' else c.ch;
    var u: [4]u8 = undefined;
    try out.writeAll(u[0 .. std.unicode.utf8Encode(ch, &u) catch return]);
}

test "flush writes only what changed and never a control byte" {
    var cells: [6]Cell = undefined;
    var shown: [6]Cell = @splat(.stale);
    const b: Buffer = .init(&cells, 3, 2);
    b.clear();
    var mem: [256]u8 = undefined;
    var out: Writer = .fixed(&mem);
    try b.flush(&out, &shown, &.{});
    try std.testing.expectEqualStrings("\x1b[1;1H\x1b[37;40m   \x1b[2;1H   ", out.buffered());

    out.end = 0;
    try b.flush(&out, &shown, &.{});
    try std.testing.expectEqualStrings("", out.buffered());

    _ = b.text(1, 1, "\x1b\xc2\x9bx", red);
    try b.flush(&out, &shown, &.{.{ .index = red, .rgb = 0x010203 }});
    try std.testing.expectEqualStrings("\x1b[2;2H\x1b[31;40m\x1b[38;2;1;2;3m  ", out.buffered());
}
