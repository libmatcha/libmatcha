# libmatcha

Human-readable pattern matching. Alternative to regex.

## Syntax

```
[type:range:length]
```

### Types

| Type | Default | Description |
|------|---------|-------------|
| `str` | `a-zA-Z` | Letters |
| `anum` | `a-zA-Z0-9` | Alphanumeric |
| `dec` | `0-9` | Digits |
| `hex` | `0-9a-fA-F` | Hex |
| `oct` | `0-7` | Octal |
| `bin` | `01` | Binary |
| `x` | any | Wildcard |

### Range

- `A-Z` — character range
- `S|s` — alternatives (OR)
- `!A-Z` — negation (NOT)
- `` `lit` `` — literal string

### Length

- `5` — exactly 5
- `>=5` — 5 or more
- `<=5` — 5 or less
- `>=0<=1` — optional

## Examples

```
Email:  [anum:a-zA-Z0-9._+:]@[anum:a-zA-Z0-9.:]
URL:    http[str:s:>=0<=1]://[anum:a-zA-Z0-9.-:]
Phone:  [dec::3]-[dec::3]-[dec::4]
Hex:    #[hex::6]
```
