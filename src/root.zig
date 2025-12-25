//! libmatcha - A fast, human-readable pattern matching library
//!
//! Pattern syntax: [type:range:length]
//!
//! Types: str, anum, dec, hex, oct, bin, x
//! Range operators: A-Z, S|s, !A-Z, `literal`
//! Length: 5, >=5, <=5, >1<5, >=0<=1

const std = @import("std");

pub const tokens = @import("tokens.zig");
pub const lexer = @import("lexer.zig");
pub const parser = @import("parser.zig");
pub const matcher = @import("matcher.zig");

// TODO: Add public API functions here
pub fn match(pattern: []const u8, text: []const u8) !bool {
    _ = pattern;
    _ = text;
    // TODO: Implement
    return false;
}


