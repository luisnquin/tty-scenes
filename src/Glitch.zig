const std = @import("std");
const root = @import("root.zig");
const hash = root.hash;
const Buffer = root.Buffer;
const Cell = root.Cell;
const FPS = root.FPS;
const Input = root.Input;
const red = Buffer.red;
const brown = Buffer.brown;
const bred = Buffer.bred;
const magenta = Buffer.magenta;
const bmagenta = Buffer.bmagenta;
const bwhite = Buffer.bwhite;
const Glitch = @This();

surge: u32 = 0,
dark: bool = false,
seen: usize = 0,
pop_wait: u32 = FPS * 10,
pop_left: u32 = 0,
pop_seed: u32 = 0,

pub const Body = *const fn (b: Buffer, in: *const Input, t: f32, f: u32) void;

pub fn draw(g: *Glitch, b: Buffer, in: *const Input, body: Body) void {
    if (b.w < 40 or b.h < 13) return;
    const f: u32 = @truncate(in.frame);
    const t = @as(f32, @floatFromInt(in.frame)) / FPS;

    if (g.surge == 0) {
        const odds: u32 = 5 + @as(u32, @intFromFloat(std.math.clamp(in.busy, 0, 100) / 5));
        if (in.error_count != g.seen or hash(@bitCast(f), 0, 41) % 1000 < odds) {
            g.seen = in.error_count;
            g.surge = 3 + hash(@bitCast(f), 1, 41) % 4;
            g.dark = true;
        }
    }
    if (g.dark) {
        g.dark = false;
        return;
    }
    if (g.surge > 0) {
        g.surge -= 1;
        static(b, f, true);
        lastError(b, in, f +% g.surge, 0);
    } else {
        static(b, f, false);
        body(b, in, t, f);
        g.popup(b, in, f);
    }

    const kb = in.net / 1024;
    const tears: u32 = 1 + (if (kb >= 2) @as(u32, @intFromFloat(@min(8, @log2(kb) / 2))) else 0);
    for (0..tears) |i| {
        const hy = hash(@intCast(i), @bitCast(f), 21);
        const y: i32 = @intCast(hy % @as(u32, @intCast(b.h)));
        const row = b.row(y);
        std.mem.rotate(Cell, row, (hy >> 8) % 7 + 1);
        if (hy % 2 == 0) for (row) |*c| if (c.ch != ' ') {
            c.fg = bmagenta;
        };
    }

    log(b, in);
}

fn static(b: Buffer, f: u32, flood: bool) void {
    var x: i32 = 0;
    while (x < b.w) : (x += 1) {
        const life = 2 + hash(x, 0, 47) % 5;
        const h = hash(x, @bitCast(f / (if (flood) 1 else life)), 45);
        if (!flood and h % 31 != 0) continue;
        if (flood and h % 5 == 0) continue;
        const y0: i32 = if (flood and h % 3 == 0) 0 else @intCast((h >> 8) % @as(u32, @intCast(b.h)));
        const len: i32 = @intCast(1 + (h >> 16) % @as(u32, @intCast(b.h)));
        const glyphs = if (flood) [_]u21{ '█', '▓', '▒', '░', '│', '▌' } else [_]u21{ '│', '│', '│', '▌', ':', '│' };
        const tones = if (flood) [_]u4{ bred, red, red, brown } else [_]u4{ red, red, brown, bred };
        var y = y0;
        while (y < @min(b.h, y0 + len)) : (y += 1) {
            const c = hash(x, y, f);
            if (c % 4 == 0) continue;
            b.put(x, y, glyphs[(h >> 4) % glyphs.len], tones[(c >> 3) % tones.len]);
        }
    }
}

fn popup(g: *Glitch, b: Buffer, in: *const Input, f: u32) void {
    if (g.pop_left == 0) {
        if (g.pop_wait > 0) {
            g.pop_wait -= 1;
            return;
        }
        // The frame count restarts on every show; the clock keeps the sequence from repeating.
        g.pop_seed = hash(@bitCast(f), @truncate(in.now), 67);
        g.pop_left = FPS + g.pop_seed % (FPS + 1);
        g.pop_wait = FPS * 10 + (g.pop_seed >> 8) % (FPS * 10 + 1);
    }
    g.pop_left -= 1;
    const h = hash(@bitCast(f), @bitCast(g.pop_seed), 73);
    if (h % 4 != 0) lastError(b, in, g.pop_seed, h);
}

fn lastError(b: Buffer, in: *const Input, seed: u32, glitch: u32) void {
    if (in.errors.len == 0) return;
    const full = in.errors[in.errors.len - 1].text;
    const msg = full[0..@min(full.len, @as(usize, @intCast(b.w)))];
    const h = hash(@bitCast(seed), 0, 71);
    const room = b.w - @as(i32, @intCast(msg.len));
    var x: i32 = @intCast((h >> 16) % @as(u32, @intCast(room + 1)));
    var y: i32 = @intCast(3 + (h & 0xffff) % @as(u32, @intCast(b.h - 3)));
    var bg: u3 = red;
    if (glitch != 0) {
        x = std.math.clamp(x + @as(i32, @intCast((glitch >> 4) % 7)) - 3, 0, room);
        if ((glitch >> 8) % 3 == 0) y = std.math.clamp(y + @as(i32, @intCast((glitch >> 12) % 3)) - 1, 3, b.h - 1);
        if ((glitch >> 16) % 5 == 0) bg = magenta;
    }
    for (msg, 0..) |c, i| {
        const n = hash(@intCast(i), @bitCast(glitch), 79);
        const ch: u21 = if (glitch != 0 and n % 12 == 0) ([_]u21{ '█', '▓', '▒', '░' })[(n >> 8) % 4] else c;
        b.paint(x + @as(i32, @intCast(i)), y, ch, bwhite, bg);
    }
}

fn log(b: Buffer, in: *const Input) void {
    for (in.errors[in.errors.len -| 3..], 0..) |e, y| {
        const t: u64 = @intCast(@mod(e.at, 86400));
        var buf: [8]u8 = undefined;
        const x = b.text(1, @intCast(y), std.fmt.bufPrint(&buf, "{d:0>2}:{d:0>2} ", .{ t / 3600, t / 60 % 60 }) catch unreachable, Buffer.yellow);
        _ = b.text(x, @intCast(y), e.text, bred);
    }
}

test "last error flickers for 1-2 s every 10-20 s, clear of the log" {
    var cells: [240 * 74]Cell = undefined;
    for ([_][2]i32{ .{ 40, 13 }, .{ 240, 74 } }) |size| {
        const b: Buffer = .init(&cells, size[0], size[1]);
        for ([_]usize{ 0, 12, 200 }) |len| {
            const message: [200]u8 = @splat('E');
            const errors: []const Input.Error = if (len > 0) &.{.{ .at = 0, .text = message[0..len] }} else &.{};
            var g: Glitch = .{ .pop_wait = 0 };
            var on: u32 = 0;
            var off: u32 = 0;
            var pops: u32 = 0;
            var lit: u32 = 0;
            var hidden: u32 = 0;
            for (0..FPS * 3600) |i| {
                const f: u32 = @intCast(i);
                b.clear();
                const waiting = g.pop_left == 0 and g.pop_wait > 0;
                g.popup(b, &.{ .frame = f, .now = f / FPS, .errors = errors }, f);
                var n: usize = 0;
                for (b.cells, 0..) |c, j| if (c.bg != 0) {
                    const y = @divTrunc(@as(i32, @intCast(j)), b.w);
                    try std.testing.expect(y >= 3 and y < b.h);
                    n += 1;
                };
                if (waiting) {
                    try std.testing.expectEqual(@as(usize, 0), n);
                    off += 1;
                    continue;
                }
                if (off > 0) {
                    try std.testing.expect(off >= FPS * 10 and off <= FPS * 20);
                    off = 0;
                }
                on += 1;
                if (n == 0) hidden += 1 else {
                    lit += 1;
                    try std.testing.expectEqual(@min(len, @as(usize, @intCast(b.w))), n);
                }
                if (g.pop_left == 0) {
                    try std.testing.expect(on >= FPS and on <= FPS * 2);
                    on = 0;
                    pops += 1;
                }
            }
            try std.testing.expect(pops > 150 and pops < 330 and hidden > 0);
            try std.testing.expectEqual(len > 0, lit > 0);
        }
    }
}
