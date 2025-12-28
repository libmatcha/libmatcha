//! Lexer - Tokenizes pattern strings into tokens
//!
//! This module provides a lexer that converts libmatcha pattern strings into
//! a stream of tokens. The lexer handles literal characters, escape sequences,
//! and pattern tokens with type, range, and length specifications.
//!
//! Example:
//!     Input:  "[str:A-Z:>=5]@[anum::]"
//!     Output: Stream of Token structs

const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;

const tokens = @import("tokens.zig");
const Token = tokens.Token;
const TokenType = tokens.TokenType;
const CharType = tokens.CharType;
const LengthConstraint = tokens.LengthConstraint;

/// Errors that can occur during lexing
pub const LexerError = error{
    /// Invalid syntax in pattern string
    InvalidSyntax,
    /// Opening bracket '[' without matching closing bracket ']'
    UnclosedBracket,
    /// Pattern token has incorrect format (wrong number of colons)
    InvalidFormat,
    /// Unknown character type specified
    InvalidType,
    /// Invalid length specification
    InvalidLength,
    /// Escape sequence '\' at end of pattern
    EscapeAtEnd,
} || Allocator.Error;

/// Lexer tokenizes libmatcha pattern strings
///
/// The lexer maintains state as it parses the pattern string character by character,
/// producing tokens on demand via the next() method.
///
/// Example usage:
///     var lexer = Lexer.init(allocator, "[anum::]@[str::>=2]");
///     while (try lexer.next()) |token| {
///         defer token.deinit(allocator);
///         // process token
///     }
pub const Lexer = struct {
    /// The pattern string being lexed
    pattern: []const u8,

    /// Current position in the pattern string
    pos: usize,

    /// Allocator for token memory
    allocator: Allocator,

    /// Initialize a new Lexer
    ///
    /// The lexer does not take ownership of the pattern string.
    /// Caller must ensure pattern remains valid for the lexer's lifetime.
    pub fn init(allocator: Allocator, pattern: []const u8) Lexer {
        return .{
            .pattern = pattern,
            .pos = 0,
            .allocator = allocator,
        };
    }

    /// Generate tokens from the pattern string.
    /// Returns null when finished.
    /// Caller owns the memory inside the returned Token (value, char_set, literals).
    pub fn next(self: *Lexer) !?Token {
        if (self.pos >= self.pattern.len) return null;

        const char = self.pattern[self.pos];

        if (char == '[') {
            return try self.parsePatternToken();
        } else if (char == '\\') {
            return try self.parseEscape();
        } else {
            return try self.parseLiteral();
        }
    }

    fn parseLiteral(self: *Lexer) !Token {
        const char = self.pattern[self.pos];
        self.pos += 1;

        // Allocate string for value
        const val = try self.allocator.alloc(u8, 1);
        val[0] = char;

        return Token{
            .token_type = .LITERAL,
            .value = val,
        };
    }

    fn parseEscape(self: *Lexer) !Token {
        if (self.pos + 1 >= self.pattern.len) {
            return error.EscapeAtEnd;
        }

        self.pos += 1; // Skip backslash
        const char = self.pattern[self.pos];
        self.pos += 1;

        const val = try self.allocator.alloc(u8, 1);
        val[0] = char;

        return Token{
            .token_type = .LITERAL,
            .value = val,
        };
    }

    fn parsePatternToken(self: *Lexer) LexerError!Token {
        const start_pos = self.pos;
        self.pos += 1; // Skip opening bracket

        // Find closing bracket
        const end = std.mem.indexOfPos(u8, self.pattern, self.pos, "]") orelse
            return error.UnclosedBracket;

        const content = self.pattern[self.pos..end];
        self.pos = end + 1; // Move past closing bracket

        // Parse type:range:length format
        var split_iter = std.mem.splitSequence(u8, content, ":");
        const type_str = split_iter.next() orelse return error.InvalidFormat;
        const range_str = split_iter.next() orelse return error.InvalidFormat;
        const length_str = split_iter.next() orelse return error.InvalidFormat;

        // Ensure exactly 3 parts (no trailing colons)
        if (split_iter.next() != null) return error.InvalidFormat;

        // 1. Parse character type
        const char_type = try self.parseCharType(type_str);

        // 2. Parse range (with errdefer for cleanup)
        const range_res = try self.parseRange(range_str, char_type);
        errdefer {
            if (range_res.char_set) |cs| self.allocator.free(cs);
            if (range_res.literals) |lits| {
                for (lits) |lit| self.allocator.free(lit);
                self.allocator.free(lits);
            }
        }

        // 3. Parse length constraint
        const length_constraint = try self.parseLength(length_str);

        // Capture the raw value "[...]"
        const value_str = try self.allocator.dupe(u8, self.pattern[start_pos..(end + 1)]);
        errdefer self.allocator.free(value_str);

        return .{
            .token_type = .PATTERN,
            .value = value_str,
            .char_type = char_type,
            .char_set = range_res.char_set,
            .length = length_constraint,
            .negated = range_res.negated,
            .literals = range_res.literals,
        };
    }

    /// Parse character type from string (case-insensitive)
    fn parseCharType(self: *Lexer, type_str: []const u8) LexerError!CharType {
        _ = self;
        const trimmed = std.mem.trim(u8, type_str, " \t");

        // Case-insensitive matching to CharType enum
        inline for (comptime std.enums.values(CharType)) |char_type| {
            if (std.ascii.eqlIgnoreCase(trimmed, @tagName(char_type))) {
                return char_type;
            }
        }

        return error.InvalidType;
    }

    /// Result from parsing the range component of a pattern
    const RangeResult = struct {
        char_set: ?[]const u8,
        negated: bool,
        literals: ?[]const []const u8,
    };

    /// Parse the range component of a pattern token
    ///
    /// Handles:
    /// - Empty range (uses default for char_type)
    /// - Negation with ! prefix
    /// - Literal strings in backticks
    /// - Character ranges like A-Z
    /// - Alternatives with |
    fn parseRange(self: *Lexer, range_str_in: []const u8, char_type: CharType) LexerError!RangeResult {
        var range_str = std.mem.trim(u8, range_str_in, " \t");

        // X type (wildcard) matches any character
        if (char_type == .X) {
            return .{ .char_set = null, .negated = false, .literals = null };
        }

        // Empty range: use default character set for this type
        if (range_str.len == 0) {
            if (char_type.defaultCharSet()) |default_set| {
                const copy = try self.allocator.dupe(u8, default_set);
                return .{ .char_set = copy, .negated = false, .literals = null };
            }
            return .{ .char_set = null, .negated = false, .literals = null };
        }

        var negated = false;
        if (std.mem.startsWith(u8, range_str, "!")) {
            negated = true;
            range_str = range_str[1..];
        }

        // Check for literals (backticks)
        if (std.mem.indexOfScalar(u8, range_str, '`') != null) {
            const literals = try self.parseLiterals(range_str);
            return RangeResult{ .char_set = null, .negated = negated, .literals = literals };
        }

        // Parse and expand character set (e.g., "A-Z" -> "ABCD...XYZ")
        var set_builder: ArrayList(u8) = .{
            .items = &[_]u8{},
            .capacity = 0,
        };
        errdefer set_builder.deinit(self.allocator);

        var i: usize = 0;
        while (i < range_str.len) {
            const char = range_str[i];

            // Skip pipe separators
            if (char == '|') {
                i += 1;
                continue;
            }

            // Check for character range like A-Z
            if (i + 2 < range_str.len and range_str[i + 1] == '-') {
                const start_char = char;
                const end_char = range_str[i + 2];

                // Expand range: A-Z becomes ABCDEFG...XYZ
                var code = start_char;
                while (code <= end_char) : (code += 1) {
                    try set_builder.append(self.allocator, code);
                }
                i += 3;
            } else {
                // Single character
                try set_builder.append(self.allocator, char);
                i += 1;
            }
        }

        // Sort and deduplicate character set for efficient matching
        const raw_slice = try set_builder.toOwnedSlice(self.allocator);
        errdefer self.allocator.free(raw_slice);

        std.mem.sort(u8, raw_slice, {}, comptime std.sort.asc(u8));

        // In-place deduplication
        var unique_count: usize = 0;
        if (raw_slice.len > 0) {
            unique_count = 1;
            for (raw_slice[1..], 1..) |char, idx| {
                if (char != raw_slice[unique_count - 1]) {
                    raw_slice[unique_count] = char;
                    unique_count += 1;
                }
                _ = idx; // suppress unused var warning
            }
        }

        // Resize to final deduplicated size
        const final_set = try self.allocator.realloc(raw_slice, unique_count);

        return .{ .char_set = final_set, .negated = negated, .literals = null };
    }

    /// Parse literal strings from range (e.g., `black`|`white`)
    fn parseLiterals(self: *Lexer, range_str: []const u8) LexerError![]const []const u8 {
        var literals: ArrayList([]const u8) = .{
            .items = &[_][]const u8{},
            .capacity = 0,
        };
        errdefer {
            for (literals.items) |item| self.allocator.free(item);
            literals.deinit(self.allocator);
        }

        var i: usize = 0;
        while (i < range_str.len) {
            if (range_str[i] == '`') {
                const start_idx = i + 1;
                const end_opt = std.mem.indexOfScalarPos(u8, range_str, start_idx, '`');

                if (end_opt) |end| {
                    const lit_val = try self.allocator.dupe(u8, range_str[start_idx..end]);
                    errdefer self.allocator.free(lit_val);
                    try literals.append(self.allocator, lit_val);
                    i = end + 1;
                } else {
                    // Unclosed backtick - take remainder as literal
                    const lit_val = try self.allocator.dupe(u8, range_str[start_idx..]);
                    errdefer self.allocator.free(lit_val);
                    try literals.append(self.allocator, lit_val);
                    break;
                }
            } else {
                // Skip pipes and other separator characters
                i += 1;
            }
        }

        if (literals.items.len > 0) {
            return try literals.toOwnedSlice(self.allocator);
        }

        literals.deinit(self.allocator);
        return error.InvalidSyntax;
    }

    /// Parse length constraint from string
    ///
    /// Formats:
    /// - "" (empty) -> min=1, no max
    /// - "5" -> exact length 5
    /// - ">=5" -> minimum 5
    /// - "<=10" -> maximum 10
    /// - ">3" -> minimum 4
    /// - "<5" -> maximum 4
    /// - ">=2<=5" -> between 2 and 5
    fn parseLength(self: *Lexer, length_str_in: []const u8) LexerError!LengthConstraint {
        const length_str = std.mem.trim(u8, length_str_in, " \t");

        // Empty string: default constraint
        if (length_str.len == 0) {
            return .{ .min_len = 1, .max_len = null };
        }

        // Check for exact length (pure digits)
        if (std.mem.indexOfAny(u8, length_str, "<>=") == null) {
            const val = std.fmt.parseInt(usize, length_str, 10) catch
                return error.InvalidLength;
            return LengthConstraint.exact(val);
        }

        // Parse complex length constraint (e.g., ">=2<=5")
        var min_len: ?usize = null;
        var max_len: ?usize = null;
        var i: usize = 0;

        while (i < length_str.len) {
            if (i + 1 < length_str.len and length_str[i] == '>' and length_str[i + 1] == '=') {
                // >= operator
                i += 2;
                const res = try self.extractNumber(length_str, i);
                min_len = res.num;
                i = res.new_pos;
            } else if (i + 1 < length_str.len and length_str[i] == '<' and length_str[i + 1] == '=') {
                // <= operator
                i += 2;
                const res = try self.extractNumber(length_str, i);
                max_len = res.num;
                i = res.new_pos;
            } else if (length_str[i] == '>') {
                // > operator (converted to >=n+1)
                i += 1;
                const res = try self.extractNumber(length_str, i);
                min_len = res.num + 1;
                i = res.new_pos;
            } else if (length_str[i] == '<') {
                // < operator (converted to <=n-1)
                i += 1;
                const res = try self.extractNumber(length_str, i);
                if (res.num == 0) return error.InvalidLength;
                max_len = res.num - 1;
                i = res.new_pos;
            } else {
                // Invalid character in length specification
                return error.InvalidLength;
            }
        }

        return .{
            .min_len = min_len orelse 1,
            .max_len = max_len,
        };
    }

    /// Result from extracting a number from a string
    const NumberResult = struct {
        num: usize,
        new_pos: usize,
    };

    /// Extract a decimal number from string starting at given position
    fn extractNumber(self: *Lexer, s: []const u8, start: usize) LexerError!NumberResult {
        _ = self;

        var end = start;
        while (end < s.len and std.ascii.isDigit(s[end])) {
            end += 1;
        }

        if (end == start) return error.InvalidLength;

        const num = std.fmt.parseInt(usize, s[start..end], 10) catch
            return error.InvalidLength;

        return .{ .num = num, .new_pos = end };
    }
};

// ============================================================================
// MEMORY MANAGEMENT
// ============================================================================

/// Free all memory owned by a token
///
/// This is a convenience wrapper around Token.deinit for backward compatibility.
/// Prefer using token.deinit(allocator) directly.
pub fn deinitToken(allocator: Allocator, token: Token) void {
    token.deinit(allocator);
}
