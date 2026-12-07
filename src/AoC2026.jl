module AoC2026

using OptParse: runparse,
    @parser,
    arg,
    many,
    str,
    u8,
    option,
    or,
    lift,
    command,
    help

using MemoryViews: ImmutableMemoryView, MemoryView

const ByteView = ImmutableMemoryView{UInt8}

using Printf: @sprintf

using Dates: Dates

include("curl.jl")

function print(arg, args...)
    return Base.print(Core.stdout, arg, args...)
end

println(args...) = print(args..., '\n')

eprint(arg, args...) = Base.print(Core.stderr, arg, args...)
eprintln(args...) = eprint(args..., '\n')


struct Day
    x::Int # 1 - 12 accepted

    function Day(x::Integer)
        if (x < 1 || x > 12)
            msg = "Invalid day. Need to be in 1:12, got " * string(x)
            throw(AoCError(msg))
        end
        return new((x % Int)::Int)
    end
end

# Puzzles unlock at 5:00 UTC
unlock_time(x::Day) = Dates.DateTime(2026, 12, x.x, 5)

Base.print(io::IO, x::Day) = Base.print(io, "day " * string(x.x))

filename(day::Day) = "day" * lpad(day.x, 2, '0') * ".txt"

as_char(byte::UInt8) = reinterpret(Char, UInt32(byte) << 24)

rtrim(v::MemoryView{UInt8}) = codeunits(rstrip(StringView(v)))

abstract type AbstractAoCError <: Exception end

struct AoCError <: AbstractAoCError
    msg::String
end

struct ParseError <: AbstractAoCError
    day::Day
    msg::String
end

@noinline function throw_unreachable(file::String, line::Int)
    msg = "Unreachable reached at " * file * ':' * string(line) *
        ".\nThis indicates a bug in AoC2026. Please file an issue with this message."
    throw(AoCError(msg))
end

macro unreachable()
    return :($(throw_unreachable)($(string(__source__.file)), $(__source__.line)))
end

function Base.showerror(io::IO, e::AoCError)
    Base.print(io, "Error: ", e.msg)
    return nothing
end

function Base.showerror(io::IO, e::ParseError)
    Base.print(io, "Error when parsing input for day ", string(e.day.x), ":\n", e.msg)
    return nothing
end


const IS_IMPLEMENTED = (
    true,  # Day  1
    true,  # Day  2
    true,  # Day  3
    true,  # Day  4
    true,  # Day  5
    true,  # Day  6
    true, # Day  7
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

function require_implemented(raw_days::Vector{<:Integer})::Days
    if isempty(raw_days)
        return Days([Day(i) for i in 1:12 if IS_IMPLEMENTED[i]], false)
    end
    days = map(unique!(sort(raw_days))) do i
        day = Day(i)
        if !IS_IMPLEMENTED[i]
            throw(AoCError("Day $(i) explicitly chosen, but not implemented"))
        end
        day
    end
    return Days(days, true)
end

function days_to_download(raw_days::Vector{<:Integer})::Days
    if isempty(raw_days)
        return Days([Day(i) for i in 1:12], false)
    end
    v = map(Day, unique!(sort(raw_days)))
    return Days(v, true)
end

function fetch_data(from::String, days::Days)
    result = Union{Vector{UInt8}, Nothing}[]
    for day in days.days
        path = joinpath(from, filename(day))
        if !isfile(path)
            days.explicit && throw(AoCError("Input file for day $(day.x) not found: " * path))
            push!(result, nothing)
        else
            push!(result, open(read, path))
        end
    end
    return result
end

struct Solution
    p1::String
    p2::String
    ns::UInt64
end

function solve_day(day::Day, data::ByteView)::Solution
    start = time_ns()
    day = day.x
    (p1, p2) = if day == 1
        Day01.solve(data)
    elseif day == 2
        Day02.solve(data)
    elseif day == 3
        Day03.solve(data)
    elseif day == 4
        Day04.solve(data)
    elseif day == 5
        Day05.solve(data)
    elseif day == 6
        Day06.solve(data)
    elseif day == 7
        Day07.solve(data)
    else
        # We already either errored on unsolved days, or filtered them away
        @unreachable
    end
    elapsed = time_ns() - start
    return Solution(p1, p2, elapsed)
end

@parser struct RawSolveOptions
    "Directory of input files named e.g. day03.txt"
    data = arg(str("DATA"))

    "Which days to solve, e.g. --day 3 --day 9. Default: All implemented"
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
    "Directory of input files to download to"
    data = arg(str("DATA"))

    "Which days to download, e.g. --day 3 --day 9. Default: All available"
    days = many(option("--day", u8("DAY")))
end

struct DownloadOptions
    data::String
    days::Days
    session_key::String
end

function DownloadOptions(x::RawDownloadOptions)
    key = get(ENV, "AOC_SESSION", nothing)
    if key === nothing
        throw(AoCError("Environment variable AOC_SESSION not set"))
    end
    key = lowercase(key)
    if ncodeunits(key) != 128 || !is_all_hex(key)
        throw(AoCError("AOC_SESSION key must be 128 hex characters"))
    end
    return DownloadOptions(x.data, days_to_download(x.days), key)
end

function is_all_hex(lowercased::String)
    return all(codeunits(lowercased)) do i
        in(i, UInt8('0'):UInt8('9')) || in(i, UInt8('a'):UInt8('f'))
    end
end

const parser = or(
    help(command("solve", lift(RawSolveOptions)), "Solve puzzles"),
    help(command("download", lift(RawDownloadOptions)), "Download input data")
)

function @main(ARGS)
    try
        raw = runparse(parser, ARGS; progname = "aoc2026")
        if raw === nothing
            # Parser error, already printed by optparse
            return 1
        elseif raw isa RawSolveOptions
            main(SolveOptions(raw))
        else
            main(DownloadOptions(raw))
        end
    catch e
        # Branch on concrete types so the compiler (and juliac's trim verifier)
        # can statically resolve each `showerror` call.
        if e isa AoCError
            showerror(Core.stderr, e)
        elseif e isa ParseError
            showerror(Core.stderr, e)
        else
            rethrow()
        end
        eprintln()
        return 1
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
        print("Day ", lpad(day.x, 2, ' '))
        if solution === nothing
            println(": Data file not found")
        else
            println(" [", show_time(solution.ns), "]:")
            println("    Part 1: ", solution.p1)
            println("    Part 2: ", solution.p2)
        end
        day == last(options.days.days) || println()
    end
    return
end

function show_time(ns::Unsigned)
    iszero(ns) && return "0 ns"
    for (factor, unit) in [
            (1, "ns"),
            (1_000, "μs"),
            (1_000_000, "ms"),
        ]
        count = round(ns / factor; sigdigits = 3)
        count < 1000 && return lpad(@sprintf("%.3g", count), 4) * ' ' * unit
    end
    return lpad(@sprintf("%.3g", ns / 1.0e9), 4) * " s"
end

function main(options::DownloadOptions)
    if !isdir(options.data)
        throw(AoCError("Data directory not a directory: " * options.data))
    end
    time = Dates.now(Dates.UTC)
    for day in options.days.days
        if unlock_time(day) > time
            options.days.explicit || break
            throw(AoCError("Day $(day.x) is not released yet."))
        end

        path = joinpath(options.data, filename(day))
        print("Day ", lpad(day.x, 2, ' '), ": ")
        if ispath(path)
            println("Already downloaded.")
            continue
        end
        print("Downloading...")
        data = try
            download_day_data(options.session_key, day)
        catch
            # End the "Downloading..." line so the error starts on its own line
            println()
            rethrow()
        end
        open(path, "w") do io
            write(io, data)
        end
        println(" Done.")
    end
    return 0
end

const USER_AGENT = let
    v = @something pkgversion(AoC2026) @unreachable
    "AoC2026.jl/" * string(v) * " (by Jakob Nybo Andersen <jnandersen@proton.me>)"
end

function download_day_data(session_key::String, day::Day)::Vector{UInt8}
    url = "https://adventofcode.com/2026/day/$(day.x)/input"
    headers = ["Cookie" => "session=" * session_key, "User-Agent" => USER_AGENT]
    response = Curl.get(url, headers)
    if response isa Curl.RequestError
        # Happens on network error
        throw(AoCError("Network error downloading $day: $(response.message)"))
    end
    # On success, return
    response.status == 200 && return response.body

    # Else, server returned, but not with success
    body = strip(String(response.body))
    hint = if response.status == 400 || response.status == 500
        " Session key may be invalid or expired, get a new one from your browser cookies"
    elseif response.status == 404
        " Puzzle is not unlocked yet. Check your system clock"
    else
        ""
    end
    throw(AoCError("HTTP $(response.status) when downloading $(day).$(hint)\nServer said:$(body)"))
end

include("day01.jl")
include("day02.jl")
include("day03.jl")
include("day04.jl")
include("day05.jl")
include("day06.jl")
include("day07.jl")

end # module AoC2026
