module Day06

import ..AoC2026: parse_error, no_solution, ByteView, numbered_lines, capture, @unreachable

# Optimization opportunities:
# Translate node names to contiguous ones, then operate on Vector, not Dict.
#    keep a mapping back only for 1, 2, 3 and 2026.
# Neighbors could be packed as e.g. NTuple{4, UInt16}
# Regex allocates; optimize parsing

function solve(data::ByteView)::Tuple{String, String}
    connections = parsedata(data)
    p1 = part1(connections)
    p2 = part2(connections)
    return (string(p1), string(p2[1]) * ',' * string(p2[2]))
end

swap(x::Tuple) = (x[2], x[1])
flip1(x::Tuple) = (-x[1], x[2])
flip2(x::Tuple) = (x[1], -x[2])

# Depth first search from a corner
function part2(connections::Dict{Int, Vector{Int}})
    # Pick an arbitrary corner (corners has two neighbors), and arbitrarily
    # decide this has coordinate (1, 1), thus settling on an arbitrary rotation.
    origin = first((k for (k, v) in connections if length(v) == 2))
    (a, b) = connections[origin]
    # Arbitrarily assign its two neighbors (1, 2) and (2, 1), thus settling on
    # an arbitrary flipping
    coordinates = Dict(origin => (1, 1), a => (1, 2), b => (2, 1))
    has_gotten_coordinates = BitSet((origin, a, b))
    last_diagonal = BitSet((a, b))
    next_diagonal = BitSet()
    while true
        for i in last_diagonal, j in connections[i]
            in(j, has_gotten_coordinates) || push!(next_diagonal, j)
        end
        union!(has_gotten_coordinates, next_diagonal)
        isempty(next_diagonal) && break
        for i in next_diagonal
            # Find the neighbors of this diagonal in the previous diagonal
            # (which has already been assigned coordinates).
            neighbors = connections[i]
            n1pos = findfirst(in(last_diagonal), neighbors)
            c1 = coordinates[neighbors[n1pos]]
            n2pos = findnext(in(last_diagonal), neighbors, n1pos + 1)
            new_coord = if n2pos === nothing
                # If it has 1 neighbor, this new point is along the edge,
                # and so its coordinate is 1 higher in either X or Y axis,
                # along the same edge
                if c1[1] == 1
                    (1, c1[2] + 1)
                else
                    (c1[1] + 1, 1)
                end
            else
                # Else, its two neighbors are straight up and to the left,
                # so this new point's coordinates is the max of neighbor's coordinates
                c2 = coordinates[neighbors[n2pos]]
                (max(c1[1], c2[1]), max(c1[2], c2[2]))
            end
            coordinates[i] = new_coord
        end
        (last_diagonal, next_diagonal) = (next_diagonal, last_diagonal)
        empty!(next_diagonal)
    end

    # Now find the right coordinates. We are given true coordinates
    # of 1=47,30, 2=29,59, 3=56,35. These may be rotated, flipped and
    # translated - now we need to find the rotation, mirror and translation.

    # First find true delta: 2 minus 1 and 3 minus 1.
    (true_delta2, true_delta3) = ((-18, 29), (9, 5))
    (c1, c2, c3) = (coordinates[1], coordinates[2], coordinates[3])

    # The combination of three transforms get all possibilities of rotation
    # and mirroring: Transposing and flipping on x and y axis together provide
    # all 8 possibilities. We find the one possibility that makes the observed
    # delta equal to the actual delta
    for r1 in (false, true), r2 in (false, true), r3 in (false, true)
        (cc1, cc2, cc3, c2026) = (c1, c2, c3, coordinates[2026])
        r1 && ((cc1, cc2, cc3, c2026) = swap.((cc1, cc2, cc3, c2026)))
        r2 && ((cc1, cc2, cc3, c2026) = flip1.((cc1, cc2, cc3, c2026)))
        r3 && ((cc1, cc2, cc3, c2026) = flip2.((cc1, cc2, cc3, c2026)))
        (cc2 .- cc1 == true_delta2 && cc3 .- cc1 == true_delta3) || continue
        # Now, we have the rotation and mirroring. Now, we use a point (point 1)
        # to determine the translation.
        translation = (47, 30) .- cc1
        return c2026 .+ translation
    end
    return no_solution("No rotation matches known coordinates")
end

function part1(connections::Dict{Int, Vector{Int}})
    this_layer = BitSet(k for (k, v) in connections if length(v) < 4)
    remaining = setdiff!(BitSet(keys(connections)), this_layer)
    next = BitSet()
    while true
        union!(next, i for t in this_layer for i in connections[t] if i in remaining)
        isempty(next) && no_solution("Graph has no single innermost node")
        length(next) == 1 && return first(next)
        setdiff!(remaining, next)
        (next, this_layer) = (this_layer, next)
        empty!(next)
    end
    return
end

function parsedata(data::ByteView)
    connections = Dict{Int, Vector{Int}}()
    for (line_number, line) in numbered_lines(data)
        line = StringView(line)
        m = match(r"^([0-9]+)-([0-9]+(?:,[0-9]+)*)$", line)
        isnothing(m) && parse_error("Invalid line ", line_number, ": ", repr(line))
        a = capture(Int, m, 1, line_number)
        for i in split(capture(m, 2), ',')
            b = @something tryparse(Int, i) parse_error(
                "Cannot parse integer ", repr(i), " on line ", line_number
            )
            push!(get!(valtype(connections), connections, a), b)
            push!(get!(valtype(connections), connections, b), a)
        end
    end
    for i in [1, 2, 3, 2026]
        haskey(connections, i) || parse_error("Missing required node ", string(i))
    end
    return connections
end


end # module Day06
