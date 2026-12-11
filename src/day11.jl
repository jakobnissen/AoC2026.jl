module Day11

import ..AoC2026: parse_error, ByteView, rtrim, numbered_lines, capture, @unreachable
using Base.Checked: add_with_overflow, sub_with_overflow

function saturate(x::Integer, overflowed::Bool, upward::Bool)
    return overflowed ? (upward ? typemax(typeof(x)) : typemin(typeof(x))) : x
end

sat_add(a::T, b::T) where {T <: Integer} = saturate(add_with_overflow(a, b)..., b > 0)
sat_sub(a::T, b::T) where {T <: Integer} = saturate(sub_with_overflow(a, b)..., b < 0)

struct Condition
    less_than::Bool
    value::Int
end

const PLUS_REGEX = r"^acc = acc \+ (\-?[0-9]+)(?: if acc ([<>]) (\-?[0-9]+))?$"
const MINUS_REGEX = r"^acc = (\-?[0-9]+) \- acc(?: if acc ([<>]) (\-?[0-9]+))?$"

struct Plus
    value::Int
    condition::Union{Condition, Nothing}
end

struct Minus
    value::Int
    condition::Union{Condition, Nothing}
end

const Op = Union{Plus, Minus}

struct Range
    # Always from <= to, and count > 0
    from::Int
    to::Int
    count::Int

    global unsafe_range(from::Int, to::Int, count::Int) = new(from, to, count)
end

function Range(from::Int, to::Int, count::Int)
    from <= to || @unreachable
    return unsafe_range(from, to, count)
end

struct Event
    pos::Int
    delta::Int
end

try_range(from::Int, to::Int, count::Int) = to < from ? nothing : unsafe_range(from, to, count)

# Safety: Since r.from <= r.to, saturating add / sub with same value can never change that
apply(op::Plus, r::Range) = unsafe_range(sat_add(r.from, op.value), sat_add(r.to, op.value), r.count)
apply(op::Minus, r::Range) = unsafe_range(sat_sub(op.value, r.to), sat_sub(op.value, r.from), r.count)

const ITEM = 2026
const P1_RANGE = Range(ITEM, ITEM, 1)
const P2_RANGE = Range(typemin(Int), typemax(Int), 1)

const Bisected = @NamedTuple{taken::Union{Range, Nothing}, not_taken::Union{Range, Nothing}}

function bisect(range::Range, condition::Condition)::Bisected
    if condition.less_than
        taken = try_range(range.from, min(range.to, condition.value - 1), range.count)
        not_taken = try_range(max(range.from, condition.value), range.to, range.count)
    else
        taken = try_range(max(range.from, condition.value + 1), range.to, range.count)
        not_taken = try_range(range.from, min(range.to, condition.value), range.count)
    end
    return Bisected((taken, not_taken))
end

bisect(range::Range, ::Nothing)::Bisected = Bisected((range, nothing))

struct RangeCollection
    # Sorted by `from`, always non-overlapping.
    x::Vector{Range}

    global new_range_collection(x::Vector{Range}) = new(x)
end

function collapse_into!(c::RangeCollection, ranges::Vector{Range}, events::Vector{Event})
    empty!(c.x)
    empty!(events)
    # Begin by breaking the ranges into events (range starts, range stops), where the
    # count changes.
    for range in ranges
        push!(events, Event(range.from, range.count))
        range.to == typemax(Int) || push!(events, Event(range.to + 1, -range.count))
    end
    sort!(events; by = i -> i.pos, alg = QuickSort)
    count = 0

    for (i, event) in enumerate(events)
        count += event.delta
        i < length(events) && events[i + 1].pos == event.pos && continue
        stop = i < length(events) ? events[i + 1].pos - 1 : typemax(Int)
        # On count == 0, there is no range that covers this position.
        # If stop < event.pos, the range would be empty. In either case, skip it
        (count > 0) & (stop >= event.pos) || continue

        # If the previous range stops before event.pos - 1, it does not overlap with
        # this range. It can't be larger, because the last entry's .to is events[j+1].pos-1,
        # for some previous event events[j]. Since events are sorted, events[j+1].pos can be
        # at most event.pos.
        # Anyway, if they overlap and have the same count, merge them.
        if !isempty(c.x) && c.x[end].count == count && c.x[end].to == event.pos - 1
            c.x[end] = Range(c.x[end].from, stop, count)
        else
            push!(c.x, Range(event.pos, stop, count))
        end
    end
    return c
end

function expand_into!(v::Vector{Range}, c::RangeCollection, op::Op)
    empty!(v)
    for range in c.x
        (; taken, not_taken) = bisect(range, op.condition)
        taken === nothing || push!(v, apply(op, taken))
        not_taken === nothing || push!(v, not_taken)
    end
    return
end

function process!(c::RangeCollection, v::Vector{Range}, events::Vector{Event}, op::Op)
    expand_into!(v, c, op)
    return collapse_into!(c, v, events)
end

function solve(data::ByteView)::Tuple{String, String}
    scratch = Range[]
    events = Event[]
    (r1, r2) = (new_range_collection([P1_RANGE]), new_range_collection([P2_RANGE]))
    for (line_number, line) in numbered_lines(data)
        line = rstrip(StringView(line))
        op = if (m = match(PLUS_REGEX, line); m !== nothing)
            parse_match(Plus, m, line_number)
        elseif (m = match(MINUS_REGEX, line); m !== nothing)
            parse_match(Minus, m, line_number)
        else
            parse_error("Invalid line on line ", string(line_number))
        end
        process!(r1, scratch, events, op)
        process!(r2, scratch, events, op)
    end
    p1 = string(only(r1.x).from)
    ip2 = searchsortedfirst(r2.x, P1_RANGE; by = i -> i.to)
    p2 = if ip2 > length(r2.x) || r2.x[ip2].from > ITEM
        "0"
    else
        string(r2.x[ip2].count)
    end
    return (p1, p2)
end

function parse_match(::Type{Condition}, m::RegexMatch, line_number::Integer)
    m.captures[2] === nothing && return nothing
    n = capture(Int, m, 3, line_number)
    return Condition(m.captures[2][1] == '<', n)
end

function parse_match(::Type{Plus}, m::RegexMatch, line_number::Int)
    condition = parse_match(Condition, m, line_number)
    return Plus(capture(Int, m, 1, line_number), condition)
end

function parse_match(::Type{Minus}, m::RegexMatch, line_number::Int)
    condition = parse_match(Condition, m, line_number)
    return Minus(capture(Int, m, 1, line_number), condition)
end

end # module Day11
