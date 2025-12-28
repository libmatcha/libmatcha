//! Token types and data structures for libmatcha pattern matching
//!
//! This module defines the token structures used by the lexer to represent
//! pattern components. Tokens can be either literals (exact character matches)
//! or patterns (flexible matching with type, range, and length constraints).

const std = @import("std");
const Allocator = std.mem.Allocator;

/// Token represents a single element in a pattern string
pub const Token = struct {
    /// Type of this token (LITERAL or PATTERN)
    token_type: TokenType,

    /// Raw value: for LITERAL, the character; for PATTERN, the full [type:range:length]
    value: []const u8,

    /// Character type (only for PATTERN tokens)
    char_type: ?CharType = null,

    /// Resolved character set to match against (owned memory)
    char_set: ?[]const u8 = null,

    /// Length constraint for this pattern
    length: ?LengthConstraint = null,

    /// If true, match characters NOT in char_set
    negated: bool = false,

    /// Literal strings to match (e.g., [`black`|`WHITE`])
    /// Each string is owned memory
    literals: ?[]const []const u8 = null,

    /// Free all memory owned by this token
    pub fn deinit(self: Token, allocator: Allocator) void {
        allocator.free(self.value);
        if (self.char_set) |cs| allocator.free(cs);
        if (self.literals) |lits| {
            for (lits) |lit| allocator.free(lit);
            allocator.free(lits);
        }
    }

    /// Create a literal token
    pub fn literal(allocator: Allocator, char: u8) !Token {
        const val = try allocator.alloc(u8, 1);
        val[0] = char;
        return .{
            .token_type = .LITERAL,
            .value = val,
        };
    }

    /// Check if this token is a literal
    pub inline fn isLiteral(self: Token) bool {
        return self.token_type == .LITERAL;
    }

    /// Check if this token is a pattern
    pub inline fn isPattern(self: Token) bool {
        return self.token_type == .PATTERN;
    }

    /// Format token for debugging
    pub fn format(
        self: Token,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;

        try writer.writeAll("Token{ ");
        try writer.print(".type = {s}, ", .{@tagName(self.token_type)});
        try writer.print(".value = \"{s}\"", .{self.value});

        if (self.char_type) |ct| {
            try writer.print(", .char_type = {s}", .{@tagName(ct)});
        }

        if (self.negated) {
            try writer.writeAll(", .negated = true");
        }

        try writer.writeAll(" }");
    }
};

pub const TokenType = enum {
    // Literal character to match exactly
    LITERAL,
    // Pattern token [type:condition:lenght]
    PATTERN,
};

/// Character class types with their semantic meaning
pub const CharType = enum {
    /// Alphabetic characters: a-zA-Z
    STR,
    /// Alphanumeric characters: a-zA-Z0-9
    ANUM,
    /// Hexadecimal digits: 0-9a-fA-F
    HEX,
    /// Octal digits: 0-7
    OCT,
    /// Decimal digits: 0-9
    DEC,
    /// Binary digits: 01
    BIN,
    /// Wildcard: matches any character
    X,

    /// Get the default character set for this type
    pub fn defaultCharSet(self: CharType) ?[]const u8 {
        return DEFAULT_CHAR_SETS.get(self);
    }

    /// Check if this type has a default character set
    pub fn hasDefaultCharSet(self: CharType) bool {
        return DEFAULT_CHAR_SETS.get(self) != null;
    }
};

/// Length constraint for pattern matching
pub const LengthConstraint = struct {
    /// Minimum length (null = no minimum, defaults to 1)
    min_len: ?usize = 1,

    /// Maximum length (null = unbounded)
    max_len: ?usize = null,

    /// Exact length (overrides min/max if set)
    exact_len: ?usize = null,

    /// Check if a length satisfies this constraint
    pub fn matches(self: LengthConstraint, length: usize) bool {
        // Exact length takes precedence
        if (self.exact_len) |exact_val| {
            return length == exact_val;
        }

        // Check minimum bound
        if (self.min_len) |min| {
            if (length < min) return false;
        }

        // Check maximum bound
        if (self.max_len) |max| {
            if (length > max) return false;
        }

        return true;
    }

    /// Get the minimum allowed length
    pub fn getMin(self: LengthConstraint) usize {
        if (self.exact_len) |exact_val| {
            return exact_val;
        }
        return self.min_len orelse 1;
    }

    /// Get the maximum allowed length (null if unbounded)
    pub fn getMax(self: LengthConstraint) ?usize {
        if (self.exact_len) |exact_val| {
            return exact_val;
        }
        return self.max_len;
    }

    // Backwards compatibility - keep old snake_case names
    pub const get_min = getMin;
    pub const get_max = getMax;

    /// Create a constraint for an exact length
    pub fn exact(length: usize) LengthConstraint {
        return .{ .exact_len = length };
    }

    /// Create a constraint with minimum length
    pub fn atLeast(min: usize) LengthConstraint {
        return .{ .min_len = min, .max_len = null };
    }

    /// Create a constraint with maximum length
    pub fn atMost(max: usize) LengthConstraint {
        return .{ .min_len = null, .max_len = max };
    }

    /// Create a constraint with both min and max
    pub fn between(min: usize, max: usize) LengthConstraint {
        return .{ .min_len = min, .max_len = max };
    }

    /// Create an optional constraint (0 or 1)
    pub fn optional() LengthConstraint {
        return .{ .min_len = 0, .max_len = 1 };
    }

    /// Format constraint for debugging
    pub fn format(
        self: LengthConstraint,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;

        if (self.exact_len) |exact_val| {
            try writer.print("{d}", .{exact_val});
        } else {
            const min = self.min_len orelse 0;
            const max = self.max_len;

            if (max) |m| {
                try writer.print(">={d}<={d}", .{ min, m });
            } else {
                try writer.print(">={d}", .{min});
            }
        }
    }
};

/// Default character sets for each CharType
/// Using comptime-known strings for better performance
pub const DEFAULT_CHAR_SETS = std.EnumMap(CharType, []const u8).init(.{
    .STR = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ",
    .ANUM = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789",
    .HEX = "0123456789abcdefABCDEF",
    .OCT = "01234567",
    .DEC = "0123456789",
    .BIN = "01",
    // .X intentionally omitted (wildcard matches anything)
});

