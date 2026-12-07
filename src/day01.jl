module Day01

using BufferIO: line_views
import ..AoC2026: ParseError, Day, ByteView

function solve(data::ByteView)::Tuple{String, String}
    counts = Dict{Int, Int}()
    for (line_number, line) in enumerate(line_views(data))
        s = strip(StringView(line))
        n = @somthing tryparse(UInt, s) bad_number(line_number, s)
        counts[n] = get(counts, n, 0) + 1
    end
    if length(counts) < 3
        throw(ParseError(Day(1), "Less than 3 distinct elements"))
    end
    v = sort!(collect(counts); by = last)
    L = length(counts)
    p1 = prod(v[i][1] for i in (L - 2):L)
    p2 = prod(v[i][1] for i in 1:3)
    return (string(p1), string(p2))
end

@noinline function bad_number(line_number::Integer, s::AbstractString)
    msg = "Cannot parse as UInt: " * repr(s)
    throw(ParseError(Day(1), msg))
end

end # module Day01
