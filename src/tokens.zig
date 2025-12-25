
const std = @import("std");

const TokenType = enum {
    // Literal character to match exactly
    LITERAL,
    // Pattern token [type:condition:lenght]
    PATTERN,
};

const CharType = enum {
    // Character class types with their default ranges."""
    // Alphabetic: a-zA-Z
    STR,
    // Alphanumeric: a-zA-Z0-9
    ANUM,
    // Hexadecimal: 0-9a-fA-F
    HEX,
    // Octal: 0-7
    OCT,
    // Decimal: 0-9
    DEC,
    // Binary: 01
    BIN,
    // X: custom characters
    X,
};

/// Default character sets for each CharType
const DEFAULT_CHAR_SETS = std.EnumMap(CharType, []const u8).init(.{
    .STR  = std.ascii.letters,                      // a-zA-Z
    .ANUM = std.ascii.letters ++ std.ascii.digits,  // a-zA-Z0-9
    .HEX  = std.ascii.hexdigits,                    // 0-9a-fA-F
    .OCT  = "01234567",                             // 0-7
    .DEC  = std.ascii.digits,                       // 0-9
    .BIN  = "01",                                   // 0-1
    // .X intentionally omitted (Custom characters)
});

const LengthConstraint = struct {

    /// Minimum length (null = no minimum)
    min_len : ?usize = 1,

    /// Maximum length (null = no maximum)
    max_len : ?usize = null,

    /// Exact length (override min/max if set)
    exact_len : ?usize = null,

    /// Check if a length satisfies this constraint
    pub fn matches(self: LengthConstraint, length: usize) bool {
        if (self.exact_len) |exact| {
            return length == exact;
        }

        if (self.min_len) |min| {
            if (length < min) return false;
        }

        if (self.max_len) |max| {
            if (length > max) return false;
        }

        return true;
    }

    /// Get minimum allowed length.
    pub fn get_min(self: LengthConstraint) usize {
        if (self.exact_len) |exact| {
            return exact;
        }
        return self.min_len orelse 1;
    }

    /// Get minimum allowed length.
    pub fn get_max(self: LengthConstraint) ?usize {
        if (self.exact_len) |exact| {
            return exact;
        }
        return self.max_len;
    }
};

const Token = struct {

    /// A token in the pattern.
    token_type: TokenType,

    /// For LITERAL: the character; For PATTERN: the raw [type:condition:length]
    value: []const u8,

    /// Only for PATTERN tokens
    char_type: ?CharType = null,

    /// Resolved character set to match against
    char_set: ?[]const u8 = null,
    length: ?LengthConstraint = null,

    /// If True, match characters NOT in char_set
    negated: bool = false,

    /// Literal strings to match (e.g., [`black`|`WHITE`])
    literals: ?[]const []const u8 = null,

    pub fn format(
        self: Token,
        comptime fmt: [] const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;

        switch (self.token_type) {
            .literal => {
                try writer.print("LITERAL({s})", .{self.value});
            },
            .pattern => {
                const neg = if (self.negated) "!" else "";

                if (self.literals) |literals| {
                    try writer.print(
                        "PATTERN(type={s}, literals={any}, len{any})",
                        .{ @tagName(self.char_type.?), literals, self.length }
                    );
                } else {
                    try writer.print(
                        "PATTERN(type={s}, chars={s}{s}, len{any})",
                        .{ @tagName(self.char_type.?), neg, self.char_set.?, self.length }
                    );
                }
            },
        }
    }
};
