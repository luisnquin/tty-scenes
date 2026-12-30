const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lib = b.addModule("tty_scenes", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    b.installArtifact(b.addExecutable(.{ .name = "tty-scenes", .root_module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "tty_scenes", .module = lib }},
    }) }));

    const tests = b.addRunArtifact(b.addTest(.{ .root_module = lib }));
    b.step("test", "Run unit tests").dependOn(&tests.step);
}
