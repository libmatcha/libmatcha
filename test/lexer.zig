//! Unit tests for the lexer module
//!
//! Tests cover all aspects of lexing including:
//! - Literal parsing
//! - Escape sequences
//! - Pattern tokens (types, ranges, lengths)
//! - Error handling

const std = @import("std");
const matcha = @import("libmatcha");
const Lexer = matcha.lexer.Lexer;
const deinitToken = matcha.lexer.deinitToken;
const TokenType = matcha.tokens.TokenType;
const CharType = matcha.tokens.CharType;

test "Lexer: parse simple literal" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "a");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(TokenType.LITERAL, token.?.token_type);
    try std.testing.expectEqualStrings("a", token.?.value);

    deinitToken(allocator, token.?);

    const end_token = try lex.next();
    try std.testing.expect(end_token == null);
}

test "Lexer: parse multiple literals" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "abc");

    const token1 = try lex.next();
    try std.testing.expect(token1 != null);
    try std.testing.expectEqualStrings("a", token1.?.value);
    deinitToken(allocator, token1.?);

    const token2 = try lex.next();
    try std.testing.expect(token2 != null);
    try std.testing.expectEqualStrings("b", token2.?.value);
    deinitToken(allocator, token2.?);

    const token3 = try lex.next();
    try std.testing.expect(token3 != null);
    try std.testing.expectEqualStrings("c", token3.?.value);
    deinitToken(allocator, token3.?);

    const end_token = try lex.next();
    try std.testing.expect(end_token == null);
}

test "Lexer: parse escaped bracket" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "\\[");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(TokenType.LITERAL, token.?.token_type);
    try std.testing.expectEqualStrings("[", token.?.value);

    deinitToken(allocator, token.?);
}

test "Lexer: parse escaped backslash" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "\\\\");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(TokenType.LITERAL, token.?.token_type);
    try std.testing.expectEqualStrings("\\", token.?.value);

    deinitToken(allocator, token.?);
}

test "Lexer: escape at end returns error" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "abc\\");

    deinitToken(allocator, (try lex.next()).?); // 'a'
    deinitToken(allocator, (try lex.next()).?); // 'b'
    deinitToken(allocator, (try lex.next()).?); // 'c'

    const result = lex.next();
    try std.testing.expectError(error.EscapeAtEnd, result);
}

test "Lexer: parse simple pattern [str::]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(TokenType.PATTERN, token.?.token_type);
    try std.testing.expectEqualStrings("[str::]", token.?.value);
    try std.testing.expectEqual(CharType.STR, token.?.char_type.?);
    try std.testing.expect(token.?.char_set != null);
    try std.testing.expect(token.?.negated == false);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with exact length [dec::5]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[dec::5]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(CharType.DEC, token.?.char_type.?);
    try std.testing.expect(token.?.length != null);
    try std.testing.expectEqual(@as(?usize, 5), token.?.length.?.exact_len);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with min length [str::>=5]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::>=5]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.length != null);
    try std.testing.expectEqual(@as(?usize, 5), token.?.length.?.min_len);
    try std.testing.expectEqual(@as(?usize, null), token.?.length.?.max_len);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with max length [str::<=10]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::<=10]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.length != null);
    try std.testing.expectEqual(@as(?usize, 1), token.?.length.?.min_len);
    try std.testing.expectEqual(@as(?usize, 10), token.?.length.?.max_len);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with range [str::>=2<=5]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::>=2<=5]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.length != null);
    try std.testing.expectEqual(@as(?usize, 2), token.?.length.?.min_len);
    try std.testing.expectEqual(@as(?usize, 5), token.?.length.?.max_len);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with greater than [str::>3]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::>3]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.length != null);
    try std.testing.expectEqual(@as(?usize, 4), token.?.length.?.min_len); // >3 means >=4

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with less than [str::<5]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::<5]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.length != null);
    try std.testing.expectEqual(@as(?usize, 4), token.?.length.?.max_len); // <5 means <=4

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with custom range [str:a-z:]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:a-z:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.char_set != null);
    try std.testing.expectEqualStrings("abcdefghijklmnopqrstuvwxyz", token.?.char_set.?);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with multiple ranges [str:a-zA-Z:]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:a-zA-Z:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.char_set != null);

    const char_set = token.?.char_set.?;
    // Should contain both lowercase and uppercase
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'a') != null);
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'z') != null);
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'A') != null);
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'Z') != null);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with alternatives [str:a|b|c:]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:a|b|c:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.char_set != null);

    const char_set = token.?.char_set.?;
    // Should contain a, b, c (sorted and deduplicated)
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'a') != null);
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'b') != null);
    try std.testing.expect(std.mem.indexOfScalar(u8, char_set, 'c') != null);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with negation [str:!A-Z:]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:!A-Z:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.negated == true);
    try std.testing.expect(token.?.char_set != null);
    try std.testing.expectEqualStrings("ABCDEFGHIJKLMNOPQRSTUVWXYZ", token.?.char_set.?);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with literal string [str:`hello`:]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:`hello`:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.literals != null);
    try std.testing.expectEqual(@as(usize, 1), token.?.literals.?.len);
    try std.testing.expectEqualStrings("hello", token.?.literals.?[0]);

    deinitToken(allocator, token.?);
}

test "Lexer: parse pattern with multiple literals [str:`red`|`green`|`blue`:]" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:`red`|`green`|`blue`:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.literals != null);
    try std.testing.expectEqual(@as(usize, 3), token.?.literals.?.len);
    try std.testing.expectEqualStrings("red", token.?.literals.?[0]);
    try std.testing.expectEqualStrings("green", token.?.literals.?[1]);
    try std.testing.expectEqualStrings("blue", token.?.literals.?[2]);

    deinitToken(allocator, token.?);
}

test "Lexer: parse all char types" {
    const allocator = std.testing.allocator;

    const patterns = [_]struct { pattern: []const u8, expected: CharType }{
        .{ .pattern = "[str::]", .expected = .STR },
        .{ .pattern = "[anum::]", .expected = .ANUM },
        .{ .pattern = "[dec::]", .expected = .DEC },
        .{ .pattern = "[hex::]", .expected = .HEX },
        .{ .pattern = "[oct::]", .expected = .OCT },
        .{ .pattern = "[bin::]", .expected = .BIN },
        .{ .pattern = "[x::]", .expected = .X },
    };

    for (patterns) |p| {
        var lex = Lexer.init(allocator, p.pattern);
        const token = try lex.next();
        try std.testing.expect(token != null);
        try std.testing.expectEqual(p.expected, token.?.char_type.?);
        deinitToken(allocator, token.?);
    }
}

test "Lexer: case insensitive char types" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[STR::]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(CharType.STR, token.?.char_type.?);

    deinitToken(allocator, token.?);
}

test "Lexer: wildcard type [x::] has no char_set" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[x::]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expectEqual(CharType.X, token.?.char_type.?);
    try std.testing.expect(token.?.char_set == null); // Wildcard has no char set

    deinitToken(allocator, token.?);
}

test "Lexer: mixed literals and patterns" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "hello[dec::3]world");

    // "h"
    const t1 = try lex.next();
    try std.testing.expectEqual(TokenType.LITERAL, t1.?.token_type);
    deinitToken(allocator, t1.?);

    // "e"
    const t2 = try lex.next();
    deinitToken(allocator, t2.?);

    // "l"
    const t3 = try lex.next();
    deinitToken(allocator, t3.?);

    // "l"
    const t4 = try lex.next();
    deinitToken(allocator, t4.?);

    // "o"
    const t5 = try lex.next();
    deinitToken(allocator, t5.?);

    // [dec::3]
    const t6 = try lex.next();
    try std.testing.expectEqual(TokenType.PATTERN, t6.?.token_type);
    try std.testing.expectEqual(CharType.DEC, t6.?.char_type.?);
    deinitToken(allocator, t6.?);

    // "w", "o", "r", "l", "d"
    deinitToken(allocator, (try lex.next()).?);
    deinitToken(allocator, (try lex.next()).?);
    deinitToken(allocator, (try lex.next()).?);
    deinitToken(allocator, (try lex.next()).?);
    deinitToken(allocator, (try lex.next()).?);

    const end = try lex.next();
    try std.testing.expect(end == null);
}

test "Lexer: empty pattern" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "");

    const token = try lex.next();
    try std.testing.expect(token == null);
}

test "Lexer: unclosed bracket error" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str::");

    const result = lex.next();
    try std.testing.expectError(error.UnclosedBracket, result);
}

test "Lexer: invalid format - missing colons" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str]");

    const result = lex.next();
    try std.testing.expectError(error.InvalidFormat, result);
}

test "Lexer: invalid format - too many colons" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:a:b:c:d]");

    const result = lex.next();
    try std.testing.expectError(error.InvalidFormat, result);
}

test "Lexer: invalid type" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[invalid::]");

    const result = lex.next();
    try std.testing.expectError(error.InvalidType, result);
}

test "Lexer: deduplicate character set" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[str:aabbcc:]");

    const token = try lex.next();
    try std.testing.expect(token != null);
    try std.testing.expect(token.?.char_set != null);

    // Should be sorted and deduplicated to "abc"
    try std.testing.expectEqualStrings("abc", token.?.char_set.?);

    deinitToken(allocator, token.?);
}

test "Lexer: complex real-world pattern" {
    const allocator = std.testing.allocator;
    var lex = Lexer.init(allocator, "[anum::]@[anum::].[str::>=2<=4]");

    // First pattern [anum::]
    const t1 = try lex.next();
    try std.testing.expectEqual(TokenType.PATTERN, t1.?.token_type);
    try std.testing.expectEqual(CharType.ANUM, t1.?.char_type.?);
    deinitToken(allocator, t1.?);

    // Literal "@"
    const t2 = try lex.next();
    try std.testing.expectEqual(TokenType.LITERAL, t2.?.token_type);
    try std.testing.expectEqualStrings("@", t2.?.value);
    deinitToken(allocator, t2.?);

    // Second pattern [anum::]
    const t3 = try lex.next();
    try std.testing.expectEqual(TokenType.PATTERN, t3.?.token_type);
    deinitToken(allocator, t3.?);

    // Literal "."
    const t4 = try lex.next();
    try std.testing.expectEqualStrings(".", t4.?.value);
    deinitToken(allocator, t4.?);

    // Third pattern [str::>=2<=4]
    const t5 = try lex.next();
    try std.testing.expectEqual(TokenType.PATTERN, t5.?.token_type);
    try std.testing.expectEqual(CharType.STR, t5.?.char_type.?);
    try std.testing.expectEqual(@as(?usize, 2), t5.?.length.?.min_len);
    try std.testing.expectEqual(@as(?usize, 4), t5.?.length.?.max_len);
    deinitToken(allocator, t5.?);

    const end = try lex.next();
    try std.testing.expect(end == null);
}
