module Day04

import ..AoC2026: parse_error, ByteView, as_char, numbered_lines
using MemoryViews: ImmutableMemoryView

const LUT = let
    u = UInt64(0)
    for i in b"?roygbv"
        shift = i - UInt8('?')
        u |= UInt64(1) << shift
    end
    u
end

is_byte_ok(byte::UInt8) = isodd(LUT >>> (byte - UInt8('?')))

# Separate function so `repr` and `as_char` stay out of the hot loop
@noinline function throw_byte(line_number::Integer, col::Integer, byte::UInt8)
    return parse_error("Bad byte at line ", line_number, ", col ", col, ": ", repr(as_char(byte)))
end

function check_line(line_number::Int, line::ByteView)
    isempty(line) && parse_error("Empty line at line ", line_number)
    for (col, byte) in enumerate(line)
        is_byte_ok(byte) || throw_byte(line_number, col, byte)
    end
    return
end

function solve(data::ByteView)::Tuple{String, String}
    (big_line, lines) = parse(data)
    p1 = sum(cost, lines)
    p2 = cost(ImmutableMemoryView(big_line))
    return (string(p1), string(p2))
end

function parse(data::ByteView)
    vs = ByteView[]
    big_line = UInt8[]
    for (line_number, line) in numbered_lines(data)
        check_line(line_number, line)
        push!(vs, line)
        append!(big_line, line)
    end
    isempty(vs) && parse_error("Empty input")
    return (big_line, vs)
end

function cost(data::ByteView)
    return @label cycle for cycle_length in 1:length(data)
        for start in 1:cycle_length
            v = view(data, start:cycle_length:length(data))
            only = nothing
            for i in v
                i == UInt8('?') && continue
                if only === nothing
                    only = i
                elseif i != only
                    continue cycle
                end
            end
        end
        return cycle_length
    end
end

end # module Day04
