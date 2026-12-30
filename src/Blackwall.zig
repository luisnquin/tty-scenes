const std = @import("std");
const root = @import("root.zig");
const hash = root.hash;
const noise = root.noise;
const Buffer = root.Buffer;
const FPS = root.FPS;
const Input = root.Input;
const black = Buffer.black;
const red = Buffer.red;
const magenta = Buffer.magenta;
const bred = Buffer.bred;
const bmagenta = Buffer.bmagenta;
const bwhite = Buffer.bwhite;
const Blackwall = @This();

glitch: root.Glitch = .{},

pub fn scene(s: *Blackwall) root.Scene {
    return .{ .ptr = s, .drawFn = draw };
}

fn draw(ptr: *anyopaque, b: Buffer, in: *const Input) void {
    const s: *Blackwall = @ptrCast(@alignCast(ptr));
    s.glitch.draw(b, in, strings);
}

fn strings(b: Buffer, in: *const Input, t: f32, f: u32) void {
    wall(b, in, t, f);
    presence(b, f);
}

fn heat(loads: []const f32, k: i32) f32 {
    if (loads.len == 0) return 0;
    return @min(0.35, loads[@intCast(@mod(k, @as(i32, @intCast(loads.len))))] / 200);
}

fn wall(b: Buffer, in: *const Input, t: f32, f: u32) void {
    const fw: f32 = @floatFromInt(b.w);
    const fh: f32 = @floatFromInt(b.h + 1);
    const vx = fw * 0.74;
    const vy = fh - 3;
    const busy = std.math.clamp(in.busy / 100, 0, 1);
    const reach = @sqrt(fw * fw + 4 * fh * fh) * (0.62 + 0.25 * busy);
    const breathe = 0.6 + 0.4 * @sin(t * 0.13);
    const sway = 0.3 * @sin(t * 0.21);
    const count = fw / 3;
    const kb: f32 = @floatCast(in.net / 1024);
    const spray: u32 = @intFromFloat(@max(2, 10 - @log2(1 + kb)));
    var y: i32 = 0;
    while (y < b.h) : (y += 1) {
        var x: i32 = 0;
        while (x < b.w) : (x += 1) {
            const dx = vx - @as(f32, @floatFromInt(x));
            const dy = (vy - @as(f32, @floatFromInt(y))) * 2;
            const d = @sqrt(dx * dx + dy * dy);
            if (d < 1) continue;
            const a = std.math.atan2(dy, dx);
            if (a < 0.03 or a > 2.6) continue;
            const edge = reach * (0.7 + 0.3 * noise(a * 3 + t * 0.15, t * 0.35));
            const r = d / edge;
            const bend = a + sway * r * r + 0.06 * @sin(r * 6 - t * 1.3);
            const u = bend * count;
            const k: i32 = @intFromFloat(@floor(u));
            const frac = u - @floor(u);
            if (r > 1 or a > 1.75) {
                if (r > 1.7 or frac > 0.3) continue;
                const p = hash(k, @intFromFloat(@floor(d * 0.5 - t * 4)), 53);
                if (p % (spray + @as(u32, @intFromFloat(@max(0, r - 1) * 60))) != 0) continue;
                b.put(x, y, if (p & 16 != 0) '·' else if (p & 32 != 0) '.' else '*', if (p & 64 != 0) bwhite else bmagenta);
                continue;
            }
            const mass = noise(d * 0.05 - t * 0.5, a * 2.5 + t * 0.1) * breathe + (if (in.temp >= 80) @as(f32, 0.15) else 0);
            const bg: u3 = if (mass > 0.72) (if (r > 0.55) magenta else red) else 0;
            const g = noise(d * 0.09 - t * 0.9, bend * 5) * breathe + heat(in.loads, k) + r * r * r * r * 0.35;
            if (frac > 0.55 or g < 0.3) {
                const haze = mass + @as(f32, @floatFromInt(hash(x, y, f) % 16)) / 160;
                if (bg != 0) b.paint(x, y, ' ', red, bg) else if (haze > 0.5) b.put(x, y, if (haze > 0.64) '▓' else if (haze > 0.57) '▒' else '░', if (r > 0.6 and haze > 0.6) magenta else red);
                continue;
            }
            const ch: u21 = if (g < 0.4) '.' else if (bend < 0.35) '─' else if (bend < 1.3) '\\' else '│';
            const tone = if (g > 0.95) bwhite else if (g > 0.75) (if (r > 0.6) bmagenta else bred) else if (g > 0.5) (if (@mod(k, 3) == 0) magenta else bred) else if (bg == red) black else red;
            b.paint(x, y, ch, tone, bg);
        }
    }
}

fn presence(b: Buffer, f: u32) void {
    const slot = f / (FPS * 45);
    const h = hash(@bitCast(slot), 0, 61);
    const at = f % (FPS * 45);
    if (h % 3 != 0 or at < FPS * 20 or at >= FPS * 24 or at / 3 == (FPS * 22) / 3) return;
    const x: i32 = @intCast((h >> 4) % @as(u32, @intCast(@divTrunc(b.w, 2))) + 2);
    const y: i32 = @intCast((h >> 12) % @as(u32, @intCast(@max(1, b.h - 7))) + 3);
    for ([_]i32{ 0, 4 }) |o| {
        b.paint(x + o - 1, y, ' ', black, 0);
        b.paint(x + o, y, '▄', bwhite, 0);
        b.paint(x + o + 1, y, ' ', black, 0);
    }
}

test "eyes open only inside their window" {
    var cells: [80 * 23]root.Cell = undefined;
    const b: Buffer = .init(&cells, 80, 23);
    var open: u32 = 0;
    var f: u32 = 0;
    while (f < FPS * 45 * 8) : (f += 1) {
        b.clear();
        presence(b, f);
        const seen = for (b.cells) |c| {
            if (c.ch == '▄') break true;
        } else false;
        if (seen) {
            open += 1;
            try std.testing.expect(f % (FPS * 45) >= FPS * 20 and f % (FPS * 45) < FPS * 24);
        }
    }
    try std.testing.expect(open > 0);
}
