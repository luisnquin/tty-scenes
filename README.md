# tty-scenes

Animated scenes drawn with text and 16 colors, for terminals and Linux virtual
consoles. A Zig library, plus a command to look at them:

    nix run github:luisnquin/tty-scenes -- lava

| Scene | |
| --- | --- |
| `blackwall` | red strings that glow and grow with the machine's load |
| `lava` | an eruption that never holds still |

## Library

The caller owns the memory, the clock and the output. A scene draws into a
`Buffer`, and the buffer writes what changed to any `std.Io.Writer`. Nothing
allocates and nothing reads the system.

```zig
const scenes = @import("tty_scenes");

var cells: [240 * 75]scenes.Cell = undefined;
var shown: [240 * 75]scenes.Cell = @splat(.stale);

var lava: scenes.Lava = .{};
const scene = lava.scene();
const screen: scenes.Buffer = .init(&cells, 240, 75);

// scenes.FPS times per second:
screen.clear();
scene.draw(screen, .{ .frame = frame, .busy = cpu_percent });
_ = screen.text(1, 74, "anything goes on top", scenes.Buffer.white);
try screen.flush(writer, &shown, scene.palette);
```

Fill `shown` with `.stale` again to repaint everything. On a Linux console, which
has no 24-bit colors, call `Buffer.setConsolePalette` once and pass `&.{}` to
`flush`. Under 40x13 cells the scenes draw nothing.

Every field of `Input` but `frame` is optional:

| Field | |
| --- | --- |
| `now` | local time in Unix seconds |
| `busy` | CPU use in percent |
| `temp` | °C |
| `net` | bytes per second |
| `loads` | CPU use in percent of each workload that owns strands |
| `errors` | messages, oldest first; the last three are listed, `at` is on the clock of `now` |
| `error_count` | errors since the start; a change sets off a flood of static |

A new scene is a struct with a `scene()` method that returns a `Scene`.

    zig fetch --save git+https://github.com/luisnquin/tty-scenes

```zig
exe.root_module.addImport("tty_scenes", b.dependency("tty_scenes", .{}).module("tty_scenes"));
```
