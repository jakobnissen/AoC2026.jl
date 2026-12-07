module Day01

using MemoryViews: ImmutableMemoryView
using BufferIO: line_views
import ..AoC2026: ParseError, Day

function solve(data::ImmutableMemoryView{UInt8})::Tuple{String, String}
    counts = Dict{Int, Int}()
    for line in line_views(data)
        s = strip(StringView(line))
        isempty(s) && continue
        n = parse(UInt, s)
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

end # module Day01
