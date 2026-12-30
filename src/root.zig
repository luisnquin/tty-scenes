pub const Buffer = @import("Buffer.zig");
pub const Cell = Buffer.Cell;
pub const Color = Buffer.Color;
pub const Glitch = @import("Glitch.zig");
pub const Blackwall = @import("Blackwall.zig");
pub const Lava = @import("Lava.zig");
pub const hash = @import("noise.zig").hash;
pub const noise = @import("noise.zig").noise;

pub const FPS = 8;

pub const Input = struct {
    frame: u64,
    now: i64 = 0,
    busy: f32 = 0,
    temp: i32 = 0,
    net: f64 = 0,
    loads: []const f32 = &.{},
    errors: []const Error = &.{},
    error_count: usize = 0,

    pub const Error = struct { at: i64, text: []const u8 };
};

pub const Scene = struct {
    ptr: *anyopaque,
    palette: []const Color = &.{},
    drawFn: *const fn (ptr: *anyopaque, b: Buffer, in: *const Input) void,

    pub fn draw(s: Scene, b: Buffer, in: Input) void {
        s.drawFn(s.ptr, b, &in);
    }
};

test {
    _ = Buffer;
    _ = Glitch;
    _ = Blackwall;
    _ = Lava;
    _ = noise;
}

test "scenes draw at any size" {
    const std = @import("std");
    var cells: [320 * 120]Cell = undefined;
    var blackwall: Blackwall = .{};
    var lava: Lava = .{};
    const long: [400]u8 = @splat('E');
    const errors: [5]Input.Error = @splat(.{ .at = -1, .text = &long });
    for ([_][2]i32{ .{ 0, 0 }, .{ 1, 1 }, .{ 10, 5 }, .{ 40, 13 }, .{ 80, 24 }, .{ 240, 75 }, .{ 320, 120 } }) |size| {
        const b: Buffer = .init(&cells, size[0], size[1]);
        for ([_]Scene{ blackwall.scene(), lava.scene() }) |scene| for (0..40) |i| {
            b.clear();
            scene.draw(b, .{ .frame = i * 997, .now = @intCast(i * 7000), .busy = 100, .temp = 80, .net = 1e9, .loads = &.{ 250, 0, 3 }, .errors = errors[0 .. i % 6], .error_count = i / 9 });
            if (size[0] < 40) for (b.cells) |c| try std.testing.expectEqual(Cell{}, c);
        };
    }
}
