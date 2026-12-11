module Day08

import ..AoC2026: parse_error, ByteView, as_char, rtrim, no_solution
using BufferIO: line_views

# Largest number which does not overflow
const MAX_TRIANGLE_ARG = (typemax(UInt64) - 1) ÷ 8
const OFFSET = 100_000_000_000_000

triangle(n::UInt64) = (n * (n + one(n))) >> 1

function smallest_triangle_number_at(n::UInt64)
    # Derived from the closed form of triangle numbers.
    # Candidate may be one too low since isqrt rounds down.
    candidate = (isqrt(8 * n + 1) - 1) >> 1
    is_short = triangle(candidate) < n
    return candidate + is_short
end

# Given a position, compute the position it was copied from.
# Do this in a loop until the position is one inside the seed.
function letter_at(seed::ByteView, pos::UInt64)
    while pos > length(seed)
        n = pos - length(seed)
        step = smallest_triangle_number_at(n)
        pos = step + triangle(step) + length(seed) - pos
    end
    return seed[pos]
end

function solve(data::ByteView)::Tuple{String, String}
    (seed, password_start, len) = parse(data)
    return map((0, OFFSET)) do offset
        span = (password_start + offset):(password_start + offset + len - 1)
        String([letter_at(seed, i) for i in span])
    end
end

function split_prefix(mem::ByteView, start::String)::StringView
    startswith(StringView(mem), start) || parse_error("Expected line starting with: " * repr(start))
    return StringView(mem[(ncodeunits(start) + 1):end])
end

function parse(data::ByteView)
    lines = collect(line_views(rtrim(data)))
    length(lines) == 3 || parse_error("Expected exactly three lines")
    sort!(lines) # Make independent of line order
    len_str = split_prefix(lines[1], "Password length: ")
    len = @something tryparse(UInt, len_str) parse_error("Cannot parse password length as UInt64")
    start_str = split_prefix(rtrim(lines[2]), "Password start: ")
    start = @something tryparse(UInt, start_str) parse_error("Cannot parse password start as UInt64")
    seed = split_prefix(lines[3], "Seed: ")
    length(seed) < 2 && parse_error("Seed must be at least 2 characters")

    # Check each value in case the sum overflows
    if min(len, start, len + start - 1 + OFFSET) > MAX_TRIANGLE_ARG
        no_solution("Numbers are too large to solve in 64 bits")
    end

    return (codeunits(seed), start, len)
end

end # module Day08
