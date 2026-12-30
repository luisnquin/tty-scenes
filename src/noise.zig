const std = @import("std");

pub fn hash(a: i32, b: i32, c: u32) u32 {
    var h = @as(u32, @bitCast(a)) *% 0x9E3779B1 ^ @as(u32, @bitCast(b)) *% 0x85EBCA77 ^ c *% 0xC2B2AE3D;
    h ^= h >> 15;
    h *%= 0x2C1B3C6D;
    h ^= h >> 12;
    return h;
}

fn lattice(x: i32, y: i32) f32 {
    return @as(f32, @floatFromInt(hash(x, y, 31) & 1023)) / 1023;
}

pub fn noise(x: f32, y: f32) f32 {
    const x0 = @floor(x);
    const y0 = @floor(y);
    const ix: i32 = @intFromFloat(x0);
    const iy: i32 = @intFromFloat(y0);
    const u = (x - x0) * (x - x0) * (3 - 2 * (x - x0));
    const v = (y - y0) * (y - y0) * (3 - 2 * (y - y0));
    const top = std.math.lerp(lattice(ix, iy), lattice(ix + 1, iy), u);
    const bot = std.math.lerp(lattice(ix, iy + 1), lattice(ix + 1, iy + 1), u);
    return std.math.lerp(top, bot, v);
}

test "noise stays in range and is smooth" {
    var x: f32 = -3;
    var last = noise(x, 0.5);
    while (x < 40) : (x += 0.05) {
        const v = noise(x, 0.5);
        try std.testing.expect(v >= 0 and v <= 1 and @abs(v - last) < 0.2);
        last = v;
    }
}
