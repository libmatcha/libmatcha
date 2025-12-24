//! Test suite for libmatcha
//!
//! Converted from Python regex test suite - patterns applicable to Matcha syntax
//! Original: 565 lines of regex tests
//! Matcha equivalent: Tests for [type:range:length] syntax

const std = @import("std");
const matcha = @import("../src/root.zig");

// ============================================================================
// LITERAL MATCHING (from Python tests lines 114-120, 231-232)
// ============================================================================

test "literal: exact match 'abc'" {
    try std.testing.expect(try matcha.match("abc", "abc"));
}

test "literal: 'abc' vs 'xbc' - no match" {
    try std.testing.expect(!try matcha.match("abc", "xbc"));
}

test "literal: 'abc' vs 'axc' - no match" {
    try std.testing.expect(!try matcha.match("abc", "axc"));
}

test "literal: 'abc' vs 'abx' - no match" {
    try std.testing.expect(!try matcha.match("abc", "abx"));
}

test "literal: empty pattern matches empty string" {
    try std.testing.expect(try matcha.match("", ""));
}

test "literal: 'abc' vs empty - no match" {
    try std.testing.expect(!try matcha.match("abc", ""));
}

test "literal: 'multiple words of text' vs 'uh-uh' - no match" {
    try std.testing.expect(!try matcha.match("multiple words of text", "uh-uh"));
}

test "literal: 'multiple words' exact match" {
    try std.testing.expect(try matcha.match("multiple words", "multiple words"));
}

// ============================================================================
// CHARACTER CLASSES - from regex [abc], [a-z], [^abc] (lines 144-166, 201, 223)
// Converted to Matcha [type:range:]
// ============================================================================

test "class: [str:a-z:1] matches 'a'" {
    try std.testing.expect(try matcha.match("[str:a-z:1]", "a"));
}

test "class: [str:a-z:1] matches 'c'" {
    try std.testing.expect(try matcha.match("[str:a-z:1]", "c"));
}

test "class: [str:a-z:1] doesn't match 'A'" {
    try std.testing.expect(!try matcha.match("[str:a-z:1]", "A"));
}

test "class: [str:A-Z:1] matches 'A'" {
    try std.testing.expect(try matcha.match("[str:A-Z:1]", "A"));
}

test "class: [str:A-Z:1] matches 'Z'" {
    try std.testing.expect(try matcha.match("[str:A-Z:1]", "Z"));
}

test "class: [str:A-Z:1] doesn't match 'a'" {
    try std.testing.expect(!try matcha.match("[str:A-Z:1]", "a"));
}

// Range tests - [a-z], [A-Z], [0-9] (line 223: [a-zA-Z_][a-zA-Z0-9_]*)
test "class: identifier pattern [str:a-zA-Z_:1][anum:a-zA-Z0-9_:]" {
    const pattern = "[str:a-zA-Z_:1][anum:a-zA-Z0-9_:]";
    try std.testing.expect(try matcha.match(pattern, "alpha"));
    try std.testing.expect(try matcha.match(pattern, "Alpha123"));
    try std.testing.expect(try matcha.match(pattern, "_private"));
}

// Negated class [^ab] -> [str:!ab:]
test "class: negated [str:!ab:] matches 'c'" {
    try std.testing.expect(try matcha.match("[str:!a-b:1]", "c"));
}

test "class: negated [str:!ab:] doesn't match 'a'" {
    try std.testing.expect(!try matcha.match("[str:!a-b:1]", "a"));
}

test "class: negated [str:!ab:] doesn't match 'b'" {
    try std.testing.expect(!try matcha.match("[str:!a-b:1]", "b"));
}

// [^ab]* -> [str:!ab:] (line 201: [^ab]* matches cde)
test "class: negated [str:!a-b:] matches 'cde'" {
    try std.testing.expect(try matcha.match("[str:!a-b:]", "cde"));
}

// ============================================================================
// REPETITION/LENGTH from {n,m} syntax (lines 278-285, 121-132)
// Converted to Matcha length constraints
// ============================================================================

// ab{0,}bc -> a[str:b:>=0]bc (line 278)
test "length: a[str:b:>=0]bc matches 'abc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0]bc", "abc"));
}

test "length: a[str:b:>=0]bc matches 'abbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0]bc", "abbc"));
}

test "length: a[str:b:>=0]bc matches 'abbbbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0]bc", "abbbbc"));
}

// ab{1,}bc (line 279-280)
test "length: a[str:b:>=1]bc matches 'abbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=1]bc", "abbc"));
}

test "length: a[str:b:>=1]bc matches 'abbbbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=1]bc", "abbbbc"));
}

test "length: a[str:b:>=1]bc doesn't match 'abc' (no b)" {
    try std.testing.expect(!try matcha.match("a[str:b:>=1]bc", "abc"));
}

// ab{1,3}bc (line 281)
test "length: a[str:b:>=1<=3]bc matches 'abbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=1<=3]bc", "abbc"));
}

test "length: a[str:b:>=1<=3]bc matches 'abbbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=1<=3]bc", "abbbc"));
}

test "length: a[str:b:>=1<=3]bc matches 'abbbbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=1<=3]bc", "abbbbc"));
}

// ab{3,4}bc (line 282)
test "length: a[str:b:>=3<=4]bc matches 'abbbbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=3<=4]bc", "abbbbc"));
}

// ab{4,5}bc (line 283) - should fail for 4 b's
test "length: a[str:b:>=4<=5]bc doesn't match 'abbbbc' (only 4 b's)" {
    try std.testing.expect(!try matcha.match("a[str:b:>=4<=5]bc", "abbbbc"));
}

// ab{0,1}bc -> ab?bc (line 284)
test "length: a[str:b:>=0<=1]bc matches 'abc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0<=1]bc", "abc"));
}

test "length: a[str:b:>=0<=1]bc matches 'abbc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0<=1]bc", "abbc"));
}

test "length: a[str:b:>=0<=1]bc doesn't match 'abbbc'" {
    try std.testing.expect(!try matcha.match("a[str:b:>=0<=1]bc", "abbbc"));
}

// ab{0,1}c (line 285)
test "length: a[str:b:>=0<=1]c matches 'abc'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0<=1]c", "abc"));
}

test "length: a[str:b:>=0<=1]c matches 'ac'" {
    try std.testing.expect(try matcha.match("a[str:b:>=0<=1]c", "ac"));
}

// Exact length
test "length: [str::5] matches 'hello'" {
    try std.testing.expect(try matcha.match("[str::5]", "hello"));
}

test "length: [str::5] doesn't match 'hi'" {
    try std.testing.expect(!try matcha.match("[str::5]", "hi"));
}

test "length: [str::5] doesn't match 'toolong'" {
    try std.testing.expect(!try matcha.match("[str::5]", "toolong"));
}

// ============================================================================
// DOT/WILDCARD . -> [x::] (lines 103, 140-143)
// ============================================================================

// a.c matches abc (line 140)
test "wildcard: a[x::1]c matches 'abc'" {
    try std.testing.expect(try matcha.match("a[x::1]c", "abc"));
}

// a.c matches axc (line 141)
test "wildcard: a[x::1]c matches 'axc'" {
    try std.testing.expect(try matcha.match("a[x::1]c", "axc"));
}

// a.*c matches axyzc (line 142)
test "wildcard: a[x::]c matches 'axyzc'" {
    try std.testing.expect(try matcha.match("a[x::]c", "axyzc"));
}

// a.*c doesn't match axyzd (line 143)
test "wildcard: a[x::]c doesn't match 'axyzd'" {
    try std.testing.expect(!try matcha.match("a[x::]c", "axyzd"));
}

// a.b matches acb (line 103)
test "wildcard: a[x::1]b matches 'acb'" {
    try std.testing.expect(try matcha.match("a[x::1]b", "acb"));
}

// ============================================================================
// ESCAPE SEQUENCES (lines 190, 193)
// ============================================================================

// a\(b matches a(b (line 190)
test "escape: a\\(b matches 'a(b'" {
    try std.testing.expect(try matcha.match("a\\(b", "a(b"));
}

// a\\b matches a\b (line 193)
test "escape: a\\\\b matches 'a\\b'" {
    try std.testing.expect(try matcha.match("a\\\\b", "a\\b"));
}

// escaped brackets
test "escape: \\[test\\] matches '[test]'" {
    try std.testing.expect(try matcha.match("\\[test\\]", "[test]"));
}

// ============================================================================
// DIGIT PATTERNS - \d -> [dec::] (lines 490-494)
// ============================================================================

// [\da-fA-F]+ matches hex (line 494)
test "hex: [hex::] matches '123abc'" {
    try std.testing.expect(try matcha.match("[hex::]", "123abc"));
}

test "hex: [hex::] matches 'DEADBEEF'" {
    try std.testing.expect(try matcha.match("[hex::]", "DEADBEEF"));
}

// Digits only
test "dec: [dec::] matches '12345'" {
    try std.testing.expect(try matcha.match("[dec::]", "12345"));
}

test "dec: [dec::] doesn't match 'abc'" {
    try std.testing.expect(!try matcha.match("[dec::]", "abc"));
}

test "dec: [dec::] doesn't match '123abc'" {
    try std.testing.expect(!try matcha.match("[dec::]", "123abc"));
}

// ============================================================================
// WORD CHARACTERS - \w -> [anum::] (line 490-491)
// ============================================================================

// \w+ matches ab_cd0123 (line 490)
test "anum: [anum:a-zA-Z0-9_:] matches 'ab_cd0123'" {
    try std.testing.expect(try matcha.match("[anum:a-zA-Z0-9_:]", "ab_cd0123"));
}

// ============================================================================
// CHARACTER TYPE TESTS
// ============================================================================

test "type str: [str::] matches 'hello'" {
    try std.testing.expect(try matcha.match("[str::]", "hello"));
}

test "type str: [str::] matches 'WORLD'" {
    try std.testing.expect(try matcha.match("[str::]", "WORLD"));
}

test "type str: [str::] doesn't match 'hello123'" {
    try std.testing.expect(!try matcha.match("[str::]", "hello123"));
}

test "type anum: [anum::] matches 'hello123'" {
    try std.testing.expect(try matcha.match("[anum::]", "hello123"));
}

test "type anum: [anum::] matches 'ABC'" {
    try std.testing.expect(try matcha.match("[anum::]", "ABC"));
}

test "type anum: [anum::] matches '123'" {
    try std.testing.expect(try matcha.match("[anum::]", "123"));
}

test "type anum: [anum::] doesn't match 'hello@world'" {
    try std.testing.expect(!try matcha.match("[anum::]", "hello@world"));
}

test "type oct: [oct::] matches '01234567'" {
    try std.testing.expect(try matcha.match("[oct::]", "01234567"));
}

test "type oct: [oct::] doesn't match '89'" {
    try std.testing.expect(!try matcha.match("[oct::]", "89"));
}

test "type bin: [bin::] matches '10101010'" {
    try std.testing.expect(try matcha.match("[bin::]", "10101010"));
}

test "type bin: [bin::] doesn't match '102'" {
    try std.testing.expect(!try matcha.match("[bin::]", "102"));
}

test "type x: [x::] matches anything" {
    try std.testing.expect(try matcha.match("[x::]", "hello"));
    try std.testing.expect(try matcha.match("[x::]", "12345"));
    try std.testing.expect(try matcha.match("[x::]", "!@#$%"));
}

// ============================================================================
// ALTERNATIVES - char|char (a|b -> [str:a|b:])
// ============================================================================

test "alternatives: [str:a|b:1] matches 'a'" {
    try std.testing.expect(try matcha.match("[str:a|b:1]", "a"));
}

test "alternatives: [str:a|b:1] matches 'b'" {
    try std.testing.expect(try matcha.match("[str:a|b:1]", "b"));
}

test "alternatives: [str:a|b:1] doesn't match 'c'" {
    try std.testing.expect(!try matcha.match("[str:a|b:1]", "c"));
}

test "alternatives: [str:S|s:1][str::] for names starting with S" {
    try std.testing.expect(try matcha.match("[str:S|s:1][str::]", "Sajjad"));
    try std.testing.expect(try matcha.match("[str:S|s:1][str::]", "sajjad"));
    try std.testing.expect(!try matcha.match("[str:S|s:1][str::]", "Mark"));
}

// ============================================================================
// LITERAL STRINGS IN RANGE - `literal`
// ============================================================================

test "literal range: [str:`black`:] matches 'black'" {
    try std.testing.expect(try matcha.match("[str:`black`:]", "black"));
}

test "literal range: [str:`BLACK`:] matches 'BLACK'" {
    try std.testing.expect(try matcha.match("[str:`BLACK`:]", "BLACK"));
}

test "literal range: [str:`black`:] doesn't match 'WHITE'" {
    try std.testing.expect(!try matcha.match("[str:`black`:]", "WHITE"));
}

test "literal range: [str:`red`|`green`|`blue`:] matches colors" {
    try std.testing.expect(try matcha.match("[str:`red`|`green`|`blue`:]", "red"));
    try std.testing.expect(try matcha.match("[str:`red`|`green`|`blue`:]", "green"));
    try std.testing.expect(try matcha.match("[str:`red`|`green`|`blue`:]", "blue"));
    try std.testing.expect(!try matcha.match("[str:`red`|`green`|`blue`:]", "yellow"));
}

// ============================================================================
// NEGATION - !
// ============================================================================

test "negation: [str:!A-Z:] matches lowercase only" {
    try std.testing.expect(try matcha.match("[str:!A-Z:]", "hello"));
    try std.testing.expect(!try matcha.match("[str:!A-Z:]", "HELLO"));
    try std.testing.expect(!try matcha.match("[str:!A-Z:]", "Hello"));
}

test "negation: [dec:!0:] matches non-zero digits" {
    try std.testing.expect(try matcha.match("[dec:!0:]", "123456789"));
    try std.testing.expect(!try matcha.match("[dec:!0:]", "0"));
}

// ============================================================================
// PRACTICAL PATTERNS
// ============================================================================

test "pattern: email [anum::]@[anum::].[str::>=2<=4]" {
    const pattern = "[anum::]@[anum::].[str::>=2<=4]";
    try std.testing.expect(try matcha.match(pattern, "user@domain.com"));
    try std.testing.expect(try matcha.match(pattern, "test123@mail.co"));
    try std.testing.expect(try matcha.match(pattern, "a@b.info"));
    try std.testing.expect(!try matcha.match(pattern, "invalid@domain.x"));
    try std.testing.expect(!try matcha.match(pattern, "invalid@domain.toolong"));
}

test "pattern: phone [dec::3]-[dec::3]-[dec::4]" {
    const pattern = "[dec::3]-[dec::3]-[dec::4]";
    try std.testing.expect(try matcha.match(pattern, "123-456-7890"));
    try std.testing.expect(!try matcha.match(pattern, "12-456-7890"));
    try std.testing.expect(!try matcha.match(pattern, "123-45-7890"));
    try std.testing.expect(!try matcha.match(pattern, "123-456-789"));
}

test "pattern: hex color #[hex::6]" {
    const pattern = "#[hex::6]";
    try std.testing.expect(try matcha.match(pattern, "#ff0000"));
    try std.testing.expect(try matcha.match(pattern, "#DEADBE"));
    try std.testing.expect(try matcha.match(pattern, "#123ABC"));
    try std.testing.expect(!try matcha.match(pattern, "#123"));
    try std.testing.expect(!try matcha.match(pattern, "#gggggg"));
}

test "pattern: URL http[str:s:>=0<=1]://[anum:a-zA-Z0-9.-:]" {
    const pattern = "http[str:s:>=0<=1]://[anum:a-zA-Z0-9.-:]";
    try std.testing.expect(try matcha.match(pattern, "http://example.com"));
    try std.testing.expect(try matcha.match(pattern, "https://example.com"));
    try std.testing.expect(try matcha.match(pattern, "https://sub.domain.co.uk"));
}

test "pattern: binary byte [bin::8]" {
    const pattern = "[bin::8]";
    try std.testing.expect(try matcha.match(pattern, "10101010"));
    try std.testing.expect(try matcha.match(pattern, "11110000"));
    try std.testing.expect(try matcha.match(pattern, "00001111"));
    try std.testing.expect(!try matcha.match(pattern, "1010101"));
    try std.testing.expect(!try matcha.match(pattern, "101010102"));
}

test "pattern: capital names [str:A-Z:>=5]" {
    const pattern = "[str:A-Z:>=5]";
    try std.testing.expect(try matcha.match(pattern, "HELLO"));
    try std.testing.expect(try matcha.match(pattern, "SAJJAD"));
    try std.testing.expect(!try matcha.match(pattern, "MARK"));
    try std.testing.expect(!try matcha.match(pattern, "Hello"));
}

// ============================================================================
// EDGE CASES
// ============================================================================

test "edge: empty text with pattern doesn't match" {
    try std.testing.expect(!try matcha.match("[str::]", ""));
}

test "edge: pattern at boundaries" {
    try std.testing.expect(try matcha.match("[str::1]", "a"));
    try std.testing.expect(try matcha.match("[str::1][str::1]", "ab"));
}

test "edge: consecutive patterns" {
    try std.testing.expect(try matcha.match("[str::][dec::][str::]", "abc123def"));
    try std.testing.expect(!try matcha.match("[str::][dec::][str::]", "abcdef"));
}

test "edge: mixed literal and pattern" {
    try std.testing.expect(try matcha.match("hello[dec::]world", "hello123world"));
    try std.testing.expect(!try matcha.match("hello[dec::]world", "helloabcworld"));
}

test "edge: multiple wildcards" {
    try std.testing.expect(try matcha.match("[x::5]", "a1!@#"));
    try std.testing.expect(try matcha.match("[x::5]", "     "));
}
