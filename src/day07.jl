module Day07

import ..AoC2026: ParseError, Day, rtrim
using MemoryViews: ImmutableMemoryView
using BufferIO: line_views

function solve(data::ImmutableMemoryView{UInt8})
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

const SView = StringView{ImmutableMemoryView{UInt8}}

struct InstAt
    name::SView
    y::Int
    x::Int
end

struct InstRel
    name::SView
    from::SView
    y::Int
    x::Int
end

struct InstBw
    name::SView
    a::SView
    b::SView
end

struct Parsed
    A::Matrix{Int}
    b::Matrix{Int}
    shovel::Int
    x::Int
end

function deview(s::SubString{StringView{V}})::StringView{V} where {V}
    idx = only(parentindices(s))
    return StringView(view(codeunits(parent(s)), idx))
end

function add_name!(d::Dict{SView, Int}, m::RegexMatch{<:StringView}, i::Int)
    name = deview(something(m.captures[i]))
    get!(() -> length(d) + 1, d, name)
    return name
end

function parseint(m::RegexMatch, index::Int, line_number::Int)
    result = tryparse(Int, something(m.captures[index]))
    if result === nothing
        msg = "Cannot parse integer at line " * string(line_number)
        throw(ParseError(Day(7), msg))
    end
    return result
end

function parse(data::ImmutableMemoryView{UInt8})::Parsed
    data = rtrim(data)
    index_of_name = Dict{SView, Int}()
    instructions = Union{InstAt, InstRel, InstBw}[]
    for (line_number, line) in enumerate(line_views(data))
        s = StringView(line)
        instruction = if (m = match(AT_REGEX, s); m !== nothing)
            name = add_name!(index_of_name, m, 1)
            InstAt(
                name,
                parseint(m, 2, line_number),
                parseint(m, 3, line_number),
            )
        elseif (m = match(RELATIVE_REGEX, s); m !== nothing)
            name = add_name!(index_of_name, m, 1)
            to = add_name!(index_of_name, m, 4)
            InstRel(
                name,
                to,
                parseint(m, 2, line_number),
                parseint(m, 3, line_number),
            )
        elseif (m = match(BETWEEN_REGEX, s); m !== nothing)
            name = add_name!(index_of_name, m, 1)
            a = add_name!(index_of_name, m, 2)
            b = add_name!(index_of_name, m, 3)
            InstBw(name, a, b)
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

    A = zeros(Int, length(instructions), length(index_of_name))
    b = zeros(Int, length(instructions), 2)

    for (row, inst) in enumerate(instructions)
        if inst isa InstAt
            A[row, index_of_name[inst.name]] = 1
            b[row, 1] = inst.y
            b[row, 2] = inst.x
        elseif inst isa InstRel
            A[row, index_of_name[inst.name]] = 1
            A[row, index_of_name[inst.from]] = -1
            b[row, 1] = inst.y
            b[row, 2] = inst.x
        else
            A[row, index_of_name[inst.name]] = -2
            A[row, index_of_name[inst.a]] = 1
            A[row, index_of_name[inst.b]] = 1
        end
    end

    return Parsed(A, b, index_of_name["SHOVEL"], index_of_name["X"])
end

end # module Day07
