module Day02

import ..AoC2026: ParseError, Day, as_char, rtrim
using MemoryViews: ImmutableMemoryView

@noinline function invalid_byte(byte::UInt8)
    throw(ParseError(Day(2), "Invalid input byte " * repr(as_char(byte))))
end

const LUT = let
    v = zeros(UInt8, 32)
    for (i, b) in enumerate(b"roygbv")
        v[b - UInt8('a')] = i
    end
    Tuple(v)
end

# Map roygbv to 1:6, or error if none of these bytes
function get_value(x::UInt8)
    i = x - UInt8('b')
    v = i < 0x20 ? LUT[i + 1] : 0x00
    iszero(v) && invalid_byte(x)
    return v % Int
end

# Algorithm: For p1, after translating via get_value, when moving from a to b, you always move
# (b - a) > 0 : (b - a) : (b + 6 - a). This is mod1(b - a, 6) just manually implemented for speed.
# For p2, almost every move will be from one color to the same, which adds a distance of 6.
# E.g. when beginning at pos 1, you move the all the position 1 (reds) at the beginning.
# Then, you need to move to a new color, which is v (position 6), that means you lose out of
# 1 distance.
# As it turns out, you lose out exactly (6 - minimum_distance_from_1): For every color present,
# you have 1 move that loses a distance of 1. For every missing color, the next move will lose
# a distance of 1 more. Only at the final color (minimum distance from 1) you no longer lose anything.
function solve(data::ImmutableMemoryView{UInt8})::Tuple{String, String}
    position = 1
    distance = 0
    minimum = 6
    bytes = rtrim(data)
    for i in bytes
        new_position = get_value(i)
        minimum = min(minimum, new_position == 1 ? 6 : new_position - 1)
        d = new_position - position
        distance += d > 0 ? d : d + 6
        position = new_position
    end
    p2 = isempty(bytes) ? 0 : 6 * (length(bytes) - 1) + minimum
    return (string(distance), string(p2))
end

end # module Day02
