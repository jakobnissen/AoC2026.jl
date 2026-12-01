module AoC2026

using OptParse: optparse,
    @parser,
    arg,
    many,
    str,
    u8,
    option,
    or,
    lift,
    command

using MemoryViews: ImmutableMemoryView

using Printf: @sprintf

# Parse as Day, or nothing if not parsed
# Error if explicit and not implemented
# Load data, error if explicit and data missing

struct ParseError <: Exception
    s::String
end

struct Day
    x::Int # 1 - 12 only

    function Day(x::Integer)
        if (x < 1 || x > 12)
            msg = "Invalid day. Need to be in 1:12, got " * string(x)
            throw(ParseError(msg))
        end
        return new((x % Int)::Int)
    end
end

const IS_IMPLEMENTED = (
    true, # Day  1
    false, # Day  2
    false, # Day  3
    false, # Day  4
    false, # Day  5
    false, # Day  6
    false, # Day  7
    false, # Day  8
    false, # Day  9
    false, # Day 10
    false, # Day 11
    false, # Day 12
)

struct Days
    days::Vector{Day}
    explicit::Bool
end

struct Solution
    p1::String
    p2::String
    ns::UInt64
end

function solve_day(day::Day, data::ImmutableMemoryView{UInt8})::Solution
    start = time_ns()
    (p1, p2) = if day.x == 1
        Day01.solve(data)
    else
        error() # unreachable
    end
    elapsed = time_ns() - start
    return Solution(p1, p2, elapsed)
end

function require_implemented(raw_days::Vector{<:Integer})::Days
    if isempty(raw_days)
        return Days([Day(i) for i in 1:12 if IS_IMPLEMENTED[i]], false)
    end
    days = map(unique!(sort(raw_days))) do i
        day = Day(i)
        if !IS_IMPLEMENTED[i]
            error("Day $(i) not implemented") # TODO
        end
        day
    end
    return Days(days, true)
end

function fetch_data(from::String, days::Days)
    result = Union{Vector{UInt8}, Nothing}[]
    for day in days.days
        path = joinpath(from, "day" * lpad(day.x, 2, '0') * ".txt")
        if !isfile(path)
            days.explicit && error("Chosen a day whose input does not exist") # TODO
            push!(result, nothing)
        else
            push!(result, open(read, path))
        end
    end
    return result
end

@parser struct RawSolveOptions
    data = arg(str("DATA"))
    days = many(option("--day", u8("DAY")))
end

struct SolveOptions
    data::String
    days::Days
end

function SolveOptions(x::RawSolveOptions)
    return SolveOptions(x.data, require_implemented(x.days))
end

@parser struct RawDownloadOptions
    data = arg(str("DATA"))
    days = many(option("--day", u8("DAY")))
end

struct DownloadOptions
    data::String
    days::Days
end

function DownloadOptions(x::RawDownloadOptions)
    return DownloadOptions(x.data, require_implemented(x.days))
end

const parser = or(
    command("solve", lift(RawSolveOptions)),
    command("download", lift(RawDownloadOptions))
)

function @main(ARGS)
    raw = optparse(parser, ARGS)
    if raw === nothing
        # Parser error
        return 1
    elseif raw isa RawSolveOptions
        main(SolveOptions(raw))
    else
        main(DownloadOptions(raw))
    end
    return 0
end

function main(options::SolveOptions)
    data = fetch_data(options.data, options.days)
    solutions = Union{Solution, Nothing}[]
    for (day, maybe_data) in zip(options.days.days, data)
        data = @something maybe_data begin
            push!(solutions, nothing)
            continue
        end
        solution = solve_day(day, ImmutableMemoryView(data))
        push!(solutions, solution)
    end
    for (solution, day) in zip(solutions, options.days.days)
        print(Core.stdout, "Day ", lpad(day.x, 2, ' '))
        if solution === nothing
            println(Core.stdout, ": Data file not found")
        else
            println(Core.stdout, " [", show_time(solution.ns), "]:")
            println(Core.stdout, "    Part 1: ", solution.p1)
            println(Core.stdout, "    Part 2: ", solution.p2)
        end
    end
    return
end

function show_time(ns::Unsigned)
    iszero(ns) && return "0 ns"
    for (factor, unit) in [
            (1_000_000_000, "s"),
            (1_000_000, "ms"),
            (1_000, "μs"),
            (1, "ns"),
        ]
        ns >= factor || continue
        count = ns / factor
        s = @sprintf "%.3g" count
        return s * " " * unit
    end
    return
end

function main(options::DownloadOptions)
end

include("day01.jl")

end # module AoC2026
