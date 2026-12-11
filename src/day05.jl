module Day05

import ..AoC2026: parse_error, ByteView, @unreachable

function solve(data::ByteView)::Tuple{String, String}
    ops = top_parse(StringView(data))
    last_round = BitSet([0])
    all_rounds = BitSet([0])
    this_round = BitSet()
    p1 = p2 = UInt32(0)
    for round in 1:10_000_000_000_000
        empty!(this_round)
        for i in last_round, op in ops
            n = apply(op, i % UInt32)
            n < 10_000 && !in(n, all_rounds) && push!(this_round, n)
        end
        union!(all_rounds, this_round)
        round == 3 && (p1 = UInt32(sum(all_rounds)))
        if round > 2 && isempty(this_round)
            p2 = UInt32(sum(all_rounds))
            break
        end
        (last_round, this_round) = (this_round, last_round)
    end
    return (string(p1), string(p2))
end

@enum Kind OCT APPEND DIV MUL REPLACE

struct Operation
    kind::Kind
    n1::UInt8
    n2::UInt8
end

# [9] [*9] [/2] [1->9] [oct] [bksp]
function top_parse(data::AbstractString)
    return map(split(data)) do field
        cus = codeunits(field)
        if (m = match(r"^\[oct\]$", field); m !== nothing)
            Operation(OCT, 0, 0)
        elseif (m = match(r"^\[bksp\]$", field); m !== nothing)
            Operation(DIV, 10, 0)
        elseif (m = match(r"^\[[0-9]\]$", field); m !== nothing)
            Operation(APPEND, cus[2] - 0x30, 0)
        elseif (m = match(r"^\[/[0-9]\]$", field); m !== nothing)
            if cus[3] == 0x30
                parse_error("[/0] as part of input: Cannot divide by zero")
            end
            Operation(DIV, cus[3] - 0x30, 0)
        elseif (m = match(r"^\[\*[0-9]\]$", field); m !== nothing)
            Operation(MUL, cus[3] - 0x30, 0)
        elseif (m = match(r"^\[[0-9]\->[0-9]\]$", field); m !== nothing)
            Operation(REPLACE, cus[2] - 0x30, cus[5] - 0x30)
        else
            parse_error("Failure to parse field: ", repr(field))
        end
    end
end

function apply(op::Operation, to::UInt32)
    if op.kind == OCT
        return octify(to)
    elseif op.kind == DIV
        return div(to, op.n1)
    elseif op.kind == APPEND
        return 0x0a * to + op.n1
    elseif op.kind == MUL
        return to * op.n1
    elseif op.kind == REPLACE
        replace(to, op.n1, op.n2)
    else
        @unreachable()
    end
end

function octify(n::UInt32)
    result = UInt32(0)
    factor = UInt32(1)
    while !iszero(n)
        (n, r) = divrem(n, 0x08)
        result += r * factor
        factor *= 0x0a
    end
    return result
end

function replace(n::UInt32, from::UInt8, to::UInt8)
    # Code below stops when n is zero, so we handle that here
    iszero(n) && return iszero(from) ? UInt32(to) : n
    result = n
    # Counterintuitively, the below loop works correctly when delta overflows,
    # (i.e. from > to), so we can do the operations on UInt32
    delta = UInt32(to) - UInt32(from)
    pw = UInt32(1)
    while !iszero(n)
        (n, r) = divrem(n, UInt32(10))
        r == from && (result += delta * pw)
        pw *= UInt32(10)
    end
    return result
end

end # module Day05
