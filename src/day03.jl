module Day03

import ..AoC2026: parse_error, ByteView, as_char, rtrim, numbered_lines

hastree(bitmap, i, j) = get(bitmap, CartesianIndex(i, j), false)

function solve(data::ByteView)::Tuple{String, String}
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

# Separate function so `repr` and `as_char` stay out of the hot loop
@noinline function bad_byte(line::Integer, col::Integer, byte::UInt8)
    return parse_error(
        "Invalid byte on line ", line, ", col ", col,
        ": Expected '.' or '#', got ", repr(as_char(byte))
    )
end

function parse(data::ByteView)
    lines = numbered_lines(data)
    n_lines = count(==(0x0a), rtrim(data)) + 1
    first_line = iterate(lines)
    per_line = first_line === nothing ? 0 : length(last(first(first_line)))
    bitmap = falses(n_lines, per_line)
    positions = CartesianIndex{2}[]
    for (line_number, line) in lines
        length(line) == per_line || parse_error("Differing line lengths at line ", line_number)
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
