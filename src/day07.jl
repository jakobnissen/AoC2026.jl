module Day07

import ..AoC2026: ParseError, Day, ByteView, rtrim
using BufferIO: line_views
using SparseArrays: sparse

function solve(data::ByteView)
    parsed = parse(data)
    v = parsed.A \ parsed.b
    (y1, x1) = view(v, parsed.shovel, :)
    p1 = string(toint(y1)) * ',' * string(toint(x1))
    (y2, x2) = view(v, parsed.x, :)
    p2 = string(toint(y2)) * ',' * string(toint(x2))
    return (p1, p2)
end

function toint(f::Float64)
    int = Base.round(Int, f)
    if !isapprox(f, int; atol = 1.0e-6)
        throw(ParseError(Day(7), "Could not reach integer solution"))
    end
    return int
end

const AT_REGEX = r"^(\S+) is at ([0-9]+),([0-9]+)$"
const RELATIVE_REGEX = r"^(\S+) is ([+-][0-9]+),([+-][0-9]+) from (\S+)$"
const BETWEEN_REGEX = r"^(\S+) is between (\S+) and (\S+)$"

const SView = StringView{ByteView}

# The coordinate `name` is at (y, x)
struct Coordinate
    name::SView
    y::Int
    x::Int
end

# The coordinate `name` is (y, x) relative to `from`
struct Relative
    name::SView
    from::SView
    y::Int
    x::Int
end

# The coordinate `name` is in the middle of `a` and `b`
struct Between
    name::SView
    a::SView
    b::SView
end

struct Parsed{M <: AbstractMatrix{<:Real}}
    # A and b is a set of linear equations
    A::M
    b::Matrix{Float64}
    shovel::Int
    x::Int
end

# Transpose a substring of a stringview into a narrower stringview
function desub(s::SubString{SView})::SView
    idx = only(parentindices(s))
    return StringView(codeunits(parent(s))[idx])
end

function assign_index!(d::Dict{SView, Int}, m::RegexMatch{<:StringView}, i::Int)
    name = desub(something(m.captures[i]))
    get!(() -> length(d) + 1, d, name)
    return name
end

# Parse an int from a RegexMatch
function parseint(m::RegexMatch, index::Int, line_number::Int)
    result = tryparse(Int, something(m.captures[index]))
    if result === nothing
        msg = "Cannot parse integer at line " * string(line_number)
        throw(ParseError(Day(7), msg))
    end
    return result
end

function parse(data::ByteView)::Parsed
    data = rtrim(data)
    # Assign each name a contiguous index as the names appear
    index_of_name = Dict{SView, Int}()
    instructions = Union{Coordinate, Relative, Between}[]

    # Parse each line into data first - we can't put it linear equations
    # in one pass because we need to assign an index to each name first,
    # which we do here in the first pass.
    for (line_number, line) in enumerate(line_views(data))
        s = rstrip(StringView(line))
        instruction = if (m = match(AT_REGEX, s); m !== nothing)
            name = assign_index!(index_of_name, m, 1)
            Coordinate(
                name,
                parseint(m, 2, line_number),
                parseint(m, 3, line_number),
            )
        elseif (m = match(RELATIVE_REGEX, s); m !== nothing)
            name = assign_index!(index_of_name, m, 1)
            to = assign_index!(index_of_name, m, 4)
            Relative(
                name,
                to,
                parseint(m, 2, line_number),
                parseint(m, 3, line_number),
            )
        elseif (m = match(BETWEEN_REGEX, s); m !== nothing)
            name = assign_index!(index_of_name, m, 1)
            a = assign_index!(index_of_name, m, 2)
            b = assign_index!(index_of_name, m, 3)
            Between(name, a, b)
        else
            throw(ParseError(Day(7), "Malformed line on line " * string(line_number)))
        end
        push!(instructions, instruction)
    end

    for name in ["SHOVEL", "X"]
        if !haskey(index_of_name, name)
            throw(ParseError(Day(7), "point " * name * "not found"))
        end
    end

    # Each line is a linear equation:
    # * A is at (Y,X) -> A - (Y,X) == 0
    # * A is (Y,X) from B -> A - B - (X,Y) == 0
    # * A is between B and C -> 2A - B - C == 0
    # Structure it as matrices A and b, A with the equations
    # and B with coords

    # Nonzero rows, columns and values used for sparse matrix
    (R, C, V) = (Int[], Int[], Float64[])
    b = zeros(Float64, length(instructions), 2)

    for (row, inst) in enumerate(instructions)
        if inst isa Coordinate
            push!(R, row)
            push!(C, index_of_name[inst.name])
            push!(V, 1.0)

            b[row, 1] = inst.y
            b[row, 2] = inst.x
        elseif inst isa Relative
            push!(R, row)
            push!(C, index_of_name[inst.name])
            push!(V, 1.0)

            push!(R, row)
            push!(C, index_of_name[inst.from])
            push!(V, -1.0)

            b[row, 1] = inst.y
            b[row, 2] = inst.x
        else
            push!(R, row)
            push!(C, index_of_name[inst.name])
            push!(V, -2.0)

            push!(R, row)
            push!(C, index_of_name[inst.a])
            push!(V, 1.0)

            push!(R, row)
            push!(C, index_of_name[inst.b])
            push!(V, 1.0)
        end
    end

    A = sparse(R, C, V, length(instructions), length(index_of_name))
    return Parsed(A, b, index_of_name["SHOVEL"], index_of_name["X"])
end

end # module Day07
