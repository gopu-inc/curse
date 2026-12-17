# Performance notes for Goscript programs

Measured on the interpreter built from `gopu-inc/goscript` (Linux x86-64). These findings
shaped Curse's engine; they apply to any Goscript program.

## Arrays are copied by value
- `lt tree = [leaf]` stores a copy of `leaf`; later changes to `leaf` do not reach `tree`.
- `lt part = tree[1]` is a copy too, and `f(tree[1])` passes a copy: writes inside `f` are lost.
- Passing a **plain variable** to a function shares it, and a full path write from the owner
  (`tree[1][0] = x`, also inside a function that received `tree`) works.
- Assigning or pushing an **array as an element at run time** (`a[i] = [..]`, `a.push([..])`)
  stores `0`. Only array literals can nest arrays.

Consequence: keep live state in flat arrays of numbers and strings, and refer to things by
index or id. Curse compiles its widget description into such flat arrays.

## Access cost
| operation | cost |
|---|---|
| `a[i]` / `a[i] = v` on a flat array | ~0.5 µs |
| `b[2][i]` on an array of arrays | ~200–300 µs (the inner array is copied) |
| `text.len()` | ~200 µs on a long string: compute it once |
| host call (`curse_host_utf8_length`, `cell_width`) | ~12–25 µs |
| `gs_string_slice`, string concatenation | ~5–12 µs |

The original cell-buffer API (`curse::screen_*`) writes `buffer[2][i]`, so one 80-character
`put_text` took about 120 ms. The new engine avoids it: only widgets whose signature changed
repaint, each as a few strings, and idle frames emit nothing.

## Name scope
A function parameter with the same name as a function of the module (or an import alias)
replaces that function after the call. Use a `p_` prefix for parameters and avoid local
variables named like functions.

## String slicing
`gs_string_slice(text, from, to)` is 1-based and inclusive, and an empty `to` means 0 (empty
result), not "to the end": pass `"" + text.len()` or a large number.
