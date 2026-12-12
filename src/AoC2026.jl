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

using BufferIO: line_views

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

@noinline function throw_unreachable(file::String, line::Int)
    msg = "Unreachable reached at " * file * ':' * string(line) *
        ".\nThis indicates a bug in AoC2026. Please file an issue with this message."
    throw(AoCError(msg))
end

macro unreachable()
    return :($(throw_unreachable)($(string(__source__.file)), $(__source__.line)))
end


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

numbered_lines(data::ByteView) = enumerate(Iterators.map(rtrim, line_views(rtrim(data))))

function split_blocks(data::ByteView)::Vector{Tuple{Int, ByteView}}
    v = Tuple{Int, ByteView}[]
    line_index = 1
    block_start = 1
    for m in eachmatch(r"\r?\n\s*\r?\n", StringView(data))
        block = data[block_start:(m.offset - 1)]
        push!(v, (line_index, block))
        line_index += count(==(UInt8('\n')), block)
        line_index += count(==(UInt8('\n')), m.match)
        block_start = m.offset + ncodeunits(m.match)
    end
    block_start <= length(data) && push!(v, (line_index, data[block_start:end]))
    return v
end

const SView = StringView{ByteView}

function desub(s::SubString{SView})::SView
    idx = only(parentindices(s))
    return StringView(codeunits(parent(s))[idx])
end

function capture(m::RegexMatch{SView}, i::Int)::SView
    return desub(@something m.captures[i] @unreachable)
end

function capture(::Type{T}, m::RegexMatch{SView}, i::Int, line_number::Int)::T where {T <: Integer}
    s = capture(m, i)
    return @something tryparse(T, s) parse_error(
        "Cannot parse integer ", repr(s), " on line ", line_number
    )
end

# main catches and prints these exceptions. Days throw DayError, which
# are caught and turned into AoCError. This keeps error handling simple in main
struct AoCError <: Exception
    msg::String
end

@enum DayErrorKind::UInt8 begin
    # The input is malformed
    PARSE_ERROR
    # The input parsed, but no solution exists for it
    NO_SOLUTION
end

# Thrown by individual days. The caller knows what day it is an will turn it
# into an AoCError with a prefix like "Error on day 2: <message>"
struct DayError <: Exception
    kind::DayErrorKind
    msg::String
end

# These are `@noinline` so the message is built out of line, keeping it out of
# the caller's code, which may be a hot loop.

@noinline parse_error(args::Vararg{Any, N}) where {N} = throw(DayError(PARSE_ERROR, string(args...)))

@noinline no_solution(args::Vararg{Any, N}) where {N} = throw(DayError(NO_SOLUTION, string(args...)))

function describe(kind::DayErrorKind)::String
    return if kind == PARSE_ERROR
        "Invalid input"
    elseif kind == NO_SOLUTION
        "No solution"
    else
        @unreachable
    end
end

function AoCError(day::Day, e::DayError)
    return AoCError(describe(e.kind) * " for " * string(day) * ":\n" * e.msg)
end

function Base.showerror(io::IO, e::AoCError)
    Base.print(io, "Error: ", e.msg)
    return nothing
end

function Base.showerror(io::IO, e::DayError)
    Base.print(io, describe(e.kind), ":\n", e.msg)
    return nothing
end

const IS_IMPLEMENTED = (
    true,  # Day  1
    true,  # Day  2
    true,  # Day  3
    true,  # Day  4
    true,  # Day  5
    true,  # Day  6
    true,  # Day  7
    true,  # Day  8
    false, # Day  9
    true, # Day 10
    true,  # Day 11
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
    n = day.x
    (p1, p2) = try
        if n == 1
            Day01.solve(data)
        elseif n == 2
            Day02.solve(data)
        elseif n == 3
            Day03.solve(data)
        elseif n == 4
            Day04.solve(data)
        elseif n == 5
            Day05.solve(data)
        elseif n == 6
            Day06.solve(data)
        elseif n == 7
            Day07.solve(data)
        elseif n == 8
            Day08.solve(data)
        elseif n == 10
            Day10.solve(data)
        elseif n == 11
            Day11.solve(data)
        else
            # We already either errored on unsolved days, or filtered them away
            @unreachable
        end
    catch e
        e isa DayError && throw(AoCError(day, e))
        rethrow()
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
        # Only catch the single concrete type `AoCError`, so the compiler
        # (and juliac's trim verifier) can statically resolve `showerror`.
        e isa AoCError || rethrow()
        showerror(Core.stderr, e)
        eprintln()
        return 1
    end
    return 0
end

function main(options::SolveOptions)
    all_data = fetch_data(options.data, options.days)
    solutions = Union{Solution, Nothing}[]
    for (day, maybe_data) in zip(options.days.days, all_data)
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
    throw(AoCError("HTTP $(response.status) when downloading $(day).$(hint)\nServer said: $(body)"))
end

include("day01.jl")
include("day02.jl")
include("day03.jl")
include("day04.jl")
include("day05.jl")
include("day06.jl")
include("day07.jl")
include("day08.jl")

include("day10.jl")
include("day11.jl")

end # module AoC2026
