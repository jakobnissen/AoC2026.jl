module Day03

import ..AoC2026: ParseError, Day, as_char, rtrim
using MemoryViews: ImmutableMemoryView
using BufferIO: line_views

hastree(bitmap, i, j) = get(bitmap, CartesianIndex(i, j), false)

function solve(data::ImmutableMemoryView{UInt8})::Tuple{String, String}
    n_right = n_rotated = 0
    (bitmap, positions) = parse(data)
    for i in 1:(length(positions) - 1)
        (y1, x1) = Tuple(positions[i])
        for j in (i + 1):length(positions)
            (y2, x2) = Tuple(positions[j])
            (y1 < y2) & (x1 < x2) || continue
            (dy, dx) = (y2 - y1, x2 - x1)

            # Given these two points (A, B), where By > Ay and Bx > Ax,
            # for an upright square, we define these two points as the opposite
            # corners of the square.
            # We just need to check if the two other corners exist, and it is
            # indeed a square (dy == dx)
            if dy == dx && hastree(bitmap, y1, x2) && hastree(bitmap, y2, x1)
                n_right += 1
            end

            # For the rotated one, we define B as the next corner clockwise
            # from A. Since it's a square, we know where the next two corners must be
            if hastree(bitmap, y2 + dx, x2 - dy) && hastree(bitmap, y1 + dx, x1 - dy)
                n_rotated += 1
            end
        end
    end
    return (string(n_right), string(n_right + n_rotated))
end

@noinline function bad_byte(line::Integer, col::Integer, byte::UInt8)
    msg = "Invalid byte on line $(line), col $(col): " *
        "Expected '.' or '#', got '$(repr(as_char(byte)))'"
    throw(ParseError(Day(3), msg))
end

function parse(data::ImmutableMemoryView{UInt8})
    data = rtrim(data)
    n_lines = count(==(0x0a), data) + 1
    per_line = div(length(data), n_lines)
    bitmap = falses(n_lines, per_line)
    positions = CartesianIndex{2}[]
    for (line_number, line) in enumerate(line_views(data))
        # TODO: Handle whitespace per line?
        length(line) == per_line || throw(ParseError(Day(3), "Differing line lengths"))
        for (col, byte) in enumerate(line)
            if byte == UInt8('#')
                push!(positions, CartesianIndex(line_number, col))
                bitmap[line_number, col] = true
            elseif byte == UInt8('.')
                nothing
            else
                bad_byte(line_number, col, byte)
            end
        end
    end
    return (bitmap, positions)
end

end # module Day03
