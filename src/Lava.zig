const std = @import("std");
const root = @import("root.zig");
const hash = root.hash;
const noise = root.noise;
const Buffer = root.Buffer;
const Input = root.Input;
const red = Buffer.red;
const bred = Buffer.bred;
const bwhite = Buffer.bwhite;
const orange = Buffer.magenta;
const amber = Buffer.bmagenta;
const Lava = @This();

glitch: root.Glitch = .{},

pub fn scene(s: *Lava) root.Scene {
    return .{
        .ptr = s,
        .palette = &.{
            .{ .index = orange, .rgb = 0xe04000 },
            .{ .index = amber, .rgb = 0xffa020 },
        },
        .drawFn = draw,
    };
}

fn draw(ptr: *anyopaque, b: Buffer, in: *const Input) void {
    const s: *Lava = @ptrCast(@alignCast(ptr));
    s.glitch.draw(b, in, eruption);
}

fn stroke(dx: f32, dy: f32) u21 {
    if (@abs(dy) < 0.4 * @abs(dx)) return '─';
    if (@abs(dy) > 3 * @abs(dx)) return '│';
    return if (dx * dy > 0) '/' else '\\';
}

fn eruption(b: Buffer, in: *const Input, t: f32, f: u32) void {
    const fw: f32 = @floatFromInt(b.w);
    const fh: f32 = @floatFromInt(b.h + 1);
    const vent = fw * (0.44 + 0.1 * @sin(t * 0.11));
    const squeeze = 5 * fh / fw;
    const blast = noise(t * 0.7, 3);
    const count = fw / 8;
    var y: i32 = 0;
    while (y < b.h) : (y += 1) {
        const up = (fh * 1.4 - @as(f32, @floatFromInt(y))) * 2;
        var x: i32 = 0;
        while (x < b.w) : (x += 1) {
            const cx = @as(f32, @floatFromInt(x));
            const out = (cx - vent) * squeeze;
            const top = fh * (1.35 + 1.1 * blast + 1.5 * noise(cx / fw * 6, t * 1.1));
            const room = 4 * top * top - out * out - 4 * top * up;
            const rest = @sqrt(@max(0, room));
            const r = 1 - rest / (2 * top);
            const torn = noise(cx * 0.22, up * 0.035 - t * 2.2) * 0.65 + noise(cx * 0.6, up * 0.09 - t * 3) * 0.35;
            if (room <= 0 or r + (torn - 0.5) * 0.9 > 0.85) {
                const row: i32 = @intFromFloat(@floor(@as(f32, @floatFromInt(y)) - t * @as(f32, @floatFromInt(14 + hash(x, 0, 52) % 20))));
                const p = hash(x, row, 53);
                const far: u32 = @intFromFloat(std.math.clamp(-room / (top * top) * 60, 0, 400));
                if (p % (12 + far) == 0) b.put(x, y, if (p & 0x1000 != 0) '·' else if (p & 0x2000 != 0) '.' else '*', if (p & 0x4000 != 0) bwhite else amber);
                continue;
            }
            const a = std.math.atan2(2 * top - rest, out);
            const d = @sqrt(out * out + up * up);
            const bend = a + 0.1 * @sin(r * 7 - t * 2.6) * r;
            const u = bend * count;
            const k: i32 = @intFromFloat(@floor(u));
            const mass = noise(d * 0.022 - t * 1.9, a * 11 + t * 0.2);
            const bg: u3 = if (mass > 0.8 and y >= in.errors.len) (if (r > 0.45) orange else red) else 0;
            const g = noise(d * 0.05 - t * 3.2, bend * 8) + r * r * r * 0.35;
            if (u - @floor(u) > 0.55 or g < 0.3) {
                const haze = mass + @as(f32, @floatFromInt(hash(x, y, f) % 16)) / 160;
                if (bg != 0) b.paint(x, y, ' ', red, bg) else if (haze > 0.58) b.put(x, y, if (haze > 0.72) '▓' else if (haze > 0.65) '▒' else '░', if (r > 0.5 and haze > 0.68) orange else red);
                continue;
            }
            const slope = @tan(a);
            const ch: u21 = if (g < 0.4) '.' else stroke(std.math.sign(out), std.math.sign(out) * (slope - out * (1 + slope * slope) / (2 * top)) * squeeze);
            const tone = if (g > 0.95) bwhite else if (g > 0.75) (if (r > 0.45) amber else bred) else if (g > 0.5) (if (@mod(k, 3) == 0) orange else bred) else if (bg == red) Buffer.black else red;
            b.paint(x, y, ch, tone, bg);
        }
    }
}

test "the lava never holds still" {
    var cells: [120 * 39]root.Cell = undefined;
    const b: Buffer = .init(&cells, 120, 39);
    var before: [120 * 39]root.Cell = undefined;
    for (0..root.FPS * 60) |i| {
        b.clear();
        eruption(b, &.{ .frame = i }, @as(f32, @floatFromInt(i)) / root.FPS, @intCast(i));
        var moved: usize = 0;
        for (cells, &before) |a, *last| {
            moved += @intFromBool(a != last.*);
            last.* = a;
        }
        try std.testing.expect(i == 0 or moved > cells.len / 20);
    }
}
