const std = @import("std");
const scenes = @import("tty_scenes");
const linux = std.os.linux;

const usage =
    \\usage: tty-scenes [blackwall|lava]
    \\
    \\  Plays a scene in this terminal until a key is pressed.
    \\
;

var cells: [320 * 120]scenes.Cell = undefined;
var shown: [cells.len]scenes.Cell = undefined;
var out_buf: [1 << 16]u8 = undefined;

pub fn main(init: std.process.Init) !void {
    var blackwall: scenes.Blackwall = .{};
    var lava: scenes.Lava = .{};
    var args = std.process.Args.Iterator.init(init.minimal.args);
    _ = args.skip();
    const name = args.next() orelse "blackwall";
    const scene = if (std.mem.eql(u8, name, "blackwall")) blackwall.scene() else if (std.mem.eql(u8, name, "lava")) lava.scene() else {
        std.debug.print(usage, .{});
        std.process.exit(2);
    };

    const old = std.posix.tcgetattr(0) catch {
        std.debug.print("tty-scenes: stdin is not a terminal\n", .{});
        std.process.exit(1);
    };
    var raw = old;
    raw.lflag.ICANON = false;
    raw.lflag.ECHO = false;
    raw.lflag.ISIG = false;
    try std.posix.tcsetattr(0, .NOW, raw);
    defer std.posix.tcsetattr(0, .FLUSH, old) catch {};

    var file = std.Io.File.stdout().writerStreaming(init.io, &out_buf);
    const out = &file.interface;
    const console = std.mem.eql(u8, init.environ_map.get("TERM") orelse "", "linux");
    try out.writeAll("\x1b[?1049h\x1b[?25l\x1b[?7l");
    if (console) try scenes.Buffer.setConsolePalette(out, scene.palette);
    defer {
        if (console) out.writeAll("\x1b]R") catch {};
        out.writeAll("\x1b[0m\x1b[2J\x1b[H\x1b[?7h\x1b[?25h\x1b[?1049l") catch {};
        out.flush() catch {};
    }

    var ts: linux.timespec = undefined;
    _ = linux.clock_gettime(.REALTIME, &ts);
    var screen: scenes.Buffer = .init(&cells, 0, 0);
    var frame: u64 = 0;
    while (true) : (frame += 1) {
        var ws: std.posix.winsize = .{ .row = 24, .col = 80, .xpixel = 0, .ypixel = 0 };
        _ = linux.ioctl(1, linux.T.IOCGWINSZ, @intFromPtr(&ws));
        const w = @min(ws.col, 320);
        const h = @min(ws.row, 120);
        if (w != screen.w or h != screen.h) {
            screen = .init(&cells, w, h);
            @memset(&shown, .stale);
            try out.writeAll("\x1b[0m\x1b[2J");
        }
        screen.clear();
        scene.draw(screen, .{ .frame = frame, .now = ts.sec + @as(i64, @intCast(frame / scenes.FPS)), .busy = 30 });
        try screen.flush(out, &shown, if (console) &.{} else scene.palette);
        var key = [1]std.posix.pollfd{.{ .fd = 0, .events = std.posix.POLL.IN, .revents = 0 }};
        if (try std.posix.poll(&key, 1000 / scenes.FPS) > 0) return;
    }
}
