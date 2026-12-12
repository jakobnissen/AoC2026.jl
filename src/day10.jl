module Day10

import ..AoC2026: parse_error,
    no_solution,
    as_char,
    ByteView,
    rtrim,
    numbered_lines,
    split_blocks

module Fields
    @enum Field::UInt8 path robot crystal shelter
end

import .Fields: Field

# We assign a robot a number from 1 upwards.
# In each compartment with a robot and a shelter, each walkable field is
# assigned a nonzero index.
struct Parsed
    # Bitpacked start indices of robots. The i'th robot starts at the field
    # with index given by the bits_per_robot lowest bits of
    # start_position >> ((i - 1) * bits_per_robot)
    start_positions::UInt64

    # We precompute which field a robot moves to from any other field
    # here. The four direcitons are arbitrarily named 1:4.
    # To move robot R a direction from field F in direction D, it moves
    # to field transition_table[R][F][D]
    transition_table::Vector{Vector{NTuple{4, UInt16}}}

    # Cost is optimal distance to shelter, from any given field.
    # Computed with breadth first search for every field upon parsing.
    # For robot R, field F, the cost if costs[R][F].
    costs::Vector{Vector{UInt16}}

    # ndigits(n_fields_in_compartment, 2) for the largest compartment
    # in the region
    bits_per_robot::UInt8
end

# Move all robots in direction (directions arbitrarily mapped to 1:4)
# See Parsed.start_position for what the state is.
function move(parsed::Parsed, state::UInt64, direction::Int)
    u = UInt64(0)
    mask = lsh(UInt64(1), parsed.bits_per_robot) - 1
    shift = 0x00
    for table in parsed.transition_table
        idx = (state & mask) % Int
        u |= lsh(table[idx][direction] % UInt64, shift)
        shift += parsed.bits_per_robot
        state = rsh(state, parsed.bits_per_robot)
    end
    return u
end

function part_mul(a, b)
    (x, f) = Base.Checked.mul_with_overflow(a, b)
    f && parse_error("Int64 Overflow when computing p1 or p2 product")
    return x
end

function solve(data::ByteView)::Tuple{String, String}
    p1 = p2 = 1
    for (line_index, block) in split_blocks(rtrim(data))
        parsed = parse_map(block, line_index)
        p1 = part_mul(p1, part1(parsed))
        p2 = part_mul(p2, part2(parsed))
    end
    return (string(p1), string(p2))
end

# Parsing already computed distance to shelter for every field
# in the region, and start_positions has position of every robot.
# We just need to bit-unpack it and look up into .costs field.
function part1(parsed::Parsed)
    u = parsed.start_positions
    instructions = 0
    mask = UInt64(1) << parsed.bits_per_robot - 1
    for costs in parsed.costs
        robot_index = u & mask
        instructions += costs[robot_index]
        u >>= parsed.bits_per_robot
    end
    return instructions
end

# By masking, we produce better codegen on arm64 and x86
rsh(u::UInt64, i) = u >>> (i & 63)
lsh(u::UInt64, i) = u << (i & 63)

# For part2, we use A*, which needs a distance hint. We use the distance
# to shelter for the furthest robot. This is admissable.
function hint(state::UInt64, parsed::Parsed)
    result = 0x0000
    u = state
    mask = lsh(UInt64(1), parsed.bits_per_robot) - 1
    for cost in parsed.costs
        result = max(result, cost[(u & mask) % Int])
        u = rsh(u, parsed.bits_per_robot)
    end
    return result
end

# Since we start search from the shelters, which we assign field index
# 1, the end state are just 1's bitpacked into a UInt64.
function get_end_state(parsed::Parsed)
    u = UInt64(0)
    for _ in 1:length(parsed.costs)
        u = lsh(u, parsed.bits_per_robot)
        u |= 1
    end
    return u
end

# This is the A* algorithm, where the hint is the maximum distance
# of any one robot from its shelter
function part2(parsed::Parsed)
    hstart = hint(parsed.start_positions, parsed)

    # We take entries by f = steps + hint from lowest to highest,
    # and since steps can at most increase by one, and hint can
    # at most increase or decrease by one, we can only add new entries
    # to the queue we take from, or the next, or the next after that.
    # Hence, only three buckets are in use at all time, namely,
    # f, f + 1 and f + 2. We index by mod1(f + 1, 3).
    queue = [Tuple{Int, UInt}[] for _ in 1:3]
    push!(queue[mod1(hstart + 1, 3)], (0, parsed.start_positions))
    min_bucket = hstart + 1
    best = Dict(parsed.start_positions => 0)
    end_state = get_end_state(parsed)

    while true
        if isempty(queue[mod1(min_bucket, 3)])
            all(isempty, queue) && break
            min_bucket += 1
            continue
        end

        (steps, state) = pop!(queue[mod1(min_bucket, 3)])
        state == end_state && return steps
        steps > best[state] && continue

        for direction in 1:4
            next_state = move(parsed, state, direction)
            next_state == state && continue
            new_steps = steps + 1
            if new_steps < get(best, next_state, typemax(Int))
                best[next_state] = new_steps
                h = hint(next_state, parsed)
                bucket = h + new_steps + 1
                push!(queue[mod1(bucket, 3)], (new_steps, next_state))
            end
        end
    end
    return no_solution("Block has no solution for part 2")
end

function parse_map(block::ByteView, line_index::Int)::Parsed
    # Part 1: Parse Fields into a matrix, and store a list of shelter positions
    shelter_positions = CartesianIndex{2}[]
    n_robots_seen = 0
    fields = Field[]

    (n_lines, line_length) = (0, typemax(Int))
    for (ln, line) in numbered_lines(block)
        line_number = ln + line_index - 1
        n_lines += 1
        if line_length == typemax(Int)
            line_length = length(line)
        elseif line_length != length(line)
            parse_error(
                "Map is not rectangular: Line $(line_number) has length ",
                length(line), " previous line of same block has length ", line_length
            )
        end

        for (col, byte) in enumerate(line)
            field = if byte == UInt8('#')
                Fields.crystal
            elseif byte == UInt8('.')
                Fields.path
            elseif byte == UInt8('@')
                n_robots_seen += 1
                Fields.robot
            elseif byte == UInt8('S')
                push!(shelter_positions, CartesianIndex(ln, col))
                Fields.shelter
            else
                parse_error(
                    "On line ", line_number, " col ", col,
                    ": Got bad byte: ", repr(as_char(byte))
                )
            end
            push!(fields, field)
        end
    end

    map = permutedims(reshape(fields, (line_length, n_lines)))

    if isempty(shelter_positions)
        parse_error("Block on line ", line_index, " has no shelters")
    end

    # Part 2: Breadth first search from start to find each robot.
    # Assign an index from 1 to each walkable field within each enclosure

    # These are (index of robot, index in enclosure)
    indices = fill((0x0000, 0x0000), size(map))

    # BFS, so a list of positions this round, and next round
    (this_step, next_step) = (CartesianIndex{2}[], CartesianIndex{2}[])

    # Cost is distance from the shelter
    costs = [UInt16[] for _ in eachindex(shelter_positions)]

    # Keep track of whether a robot is reachable from a shelter
    robots_seen = falses(length(shelter_positions))
    robot_indices = UInt16[]

    # Loop over each shelter, which we assume are in their own enclosure
    # with exactly one robot
    for (robot, shelter_position) in enumerate(shelter_positions)
        # Fields in each enclosure are arbitrarily indexed where shelter = 1
        index = UInt16(1)
        push!(this_step, shelter_position)
        indices[shelter_position] = (robot, index)
        push!(costs[robot], 0)

        # Breadth first search from shelter, since cost is distance to shelter,
        # and we begin from neighbors of shelter we begin at cost = 1
        cost = 1
        while !isempty(this_step)
            for pos in this_step
                for next_pos in directions(pos)
                    field = get(map, next_pos, nothing)
                    # Problem description says robots are in an enclosure,
                    # so they should not be able to run off the edge
                    if isnothing(field)
                        parse_error("Robot can run off edge - they must be contained")
                    end
                    # Crystals are non-navigable, so stop search there
                    field == Fields.crystal && continue
                    (existing_robot, existing_index) = indices[next_pos]
                    # If we reach a field reached by a different robot,
                    # robots are not in distinct enclosures, and our approach does
                    # not work.
                    # The problem statement promises that is not the case
                    if existing_robot != 0 && existing_robot != robot
                        parse_error("Robots are not isolated in compartments")
                    end
                    # If we've already reached this field previously, skip it
                    iszero(existing_index) || continue
                    # We started at a shelter, so if we reach another shelter, there
                    # are multiple shelters per robot, which the problem description
                    # heavily implies is not the case.
                    # We assume it here, which simplifies our code sigificantly.
                    if field == Fields.shelter
                        parse_error("Compartment has more than one shelter")
                    end
                    if length(costs[robot]) + 1 > typemax(UInt16)
                        parse_error("Compartment has more than 65,535 fields")
                    end
                    index = (length(costs[robot]) + 1) % UInt16
                    indices[next_pos] = (robot, index)
                    push!(costs[robot], cost)
                    if field == Fields.robot
                        robots_seen[robot] = true
                        push!(robot_indices, index)
                    end
                    push!(next_step, next_pos)
                end
            end
            (next_step, this_step) = (this_step, next_step)
            empty!(next_step)
            cost += 1
        end
    end

    # Robots and shelters must match 1:1, and every shelter must be
    # reachable from a robot
    if !all(robots_seen) || n_robots_seen != length(shelter_positions)
        parse_error("Some shelters have no robots, or some robots no shelters")
    end

    # Pack starting state into 64 bits.
    bits_per_robot = ndigits(maximum(length, costs); base = 2)

    # Pack state of all robots into UInt64, which puts an upper limit on the
    # number of robots
    if n_robots_seen * bits_per_robot > 64
        parse_error("Cannot pack all robot state in 64 bits")
    end

    start_state = zero(UInt64)
    for (n_robot, pos) in enumerate(robot_indices)
        shift = ((n_robot - 1) * bits_per_robot) & 63
        start_state |= UInt64(pos) << shift
    end

    # Compute an index -> index transition table per robot and per direction.
    # This allows us to find the position of each robot when it moves a direction
    # without bounds checking, which makes future search faster.
    table = [Vector{NTuple{4, UInt16}}(undef, length(c)) for c in costs]
    (nrow, ncol) = size(indices)
    # No need to check edges since we already checked robots can't reach the edge
    for pos in CartesianIndices((2:(nrow - 1), 2:(ncol - 1)))
        (robot, index) = indices[pos]
        # Skip unreachable fields, such as crystals
        iszero(index) && continue
        for (direction_index, i) in enumerate(directions(pos))
            # If a robot is near a crystal and moves towards the crystal,
            # its position does not change (as robots cannot move into crystals)
            new_position = map[i] == Fields.crystal ? pos : i
            (_, new_index) = indices[new_position]
            existing = table[robot][index]
            table[robot][index] = Base.setindex(existing, new_index, direction_index)
        end
    end

    return Parsed(
        start_state,
        table,
        costs,
        bits_per_robot
    )
end

function directions(x::CartesianIndex{2})
    return (
        x + CartesianIndex(1, 0),
        x + CartesianIndex(-1, 0),
        x + CartesianIndex(0, 1),
        x + CartesianIndex(0, -1),
    )
end

end # module Day10
