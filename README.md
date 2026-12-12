# Advent of Code 2026 in trimmed Julia
Downloads and runs Advent of Code 2026 in pure Julia.
Compilable to a trimmed binary.

Currently solves days 1-8 and day 11 in ~20 ms when benchmarked from command line via `hyperfine`.

## Installation
This package requires Julia 1.14+. Tested on Julia 1.14.0-beta2.

To compile it with JuliaC, install the JuliaC app (`pkg> app add JuliaC`), then compile with `juliac --output-exe aoc2026 --bundle build --trim=safe --experimental .`

## Usage
### Download data
* Create a directory `data` to download into
* Find your AOC session cookie. You can find it by logging into AoC, then in your browser right click, choose Inspect, in the request header find the value for "Cookie". This might be e.g. `session=2652f8b7f36ab5140f0b67628b514b33e0ce6695f90d1832fb5a2d0fdd6a4e8bb1100acbf9fde58ea57f1c35c444ec5611aa448d79eaf936d438191eaf842e55`. Use the hexadecimal part in the commands below.

Download all released days:
```bash
AOC_SESSION=<cookie> aoc2026 download data
```

Download explicit days:
```bash
AOC_SESSION=<cookie> aoc2026 download data --day 5 --day 6
```

### Solve days
Make sure your input files are downloaded into some "DATA" directory with names like `day05.txt`, `day11.txt` etc.

Run all implemented days:
```bash
aoc2026 solve DATA
```

Run explicit days:
```bash
aoc2026 solve DATA --day 5 --day 6
```
