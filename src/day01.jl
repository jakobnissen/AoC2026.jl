module Day01

import ..AoC2026: parse_error, ByteView, numbered_lines

function solve(data::ByteView)::Tuple{String, String}
    counts = Dict{Int, Int}()
    for (line_number, line) in numbered_lines(data)
        s = strip(StringView(line))
        n = @something tryparse(UInt32, s) parse_error(
            "Cannot parse as UInt32 on line ", line_number, ": ", repr(s)
        )
        counts[n] = get(counts, n, 0) + 1
    end
    length(counts) < 3 && parse_error("Less than 3 distinct elements")
    v = sort!(collect(counts); by = last)
    L = length(counts)
    p1 = prod(v[i][1] for i in (L - 2):L)
    p2 = prod(v[i][1] for i in 1:3)
    return (string(p1), string(p2))
end

end # module Day01
