# Advent-of-Code-26
Solving things in stupid ways


I haven't done advent of code in a hot minute but felt some shitposting was in order

## Day 1 - XOR only

Well. It isn't XOR only since that would be tragically impossible. But its pretty close. 

```
xor
jnz
syscall
```

Xor, conditional jumps, and syscall nonsense because of pesky things like printing.

```
as --64 day01.asm -o day1.o
ld day1.o -o day1
./day1
```

Part 1 (Mult largest): 689672100
Part 2 (Mult smallest): 157068288

Now, to prove its literally just XOR and the 2 commands I kinda sorta dealt with, you can run this awful shell command: ` objdump -d --no-show-raw-insn day1 | awk '/^[[:space:]]*[0-9a-f]+:/ {print $2}' | sed -E 's/^xor[bwlq]$/xor/; s/^jne$/jnz/' | sort | uniq -c` which will tell you that it is in fact only 3 instructions. 

## Day 2 - NFTable

The firewall will compute things for me.
Part 1 is in robot.nft, a nftable config file. 

Part 1: 3585
Part 2: idk yet

## Day 3 - Segfault Oriented Programming

For those unaquainted, Segfault Oriented Programming is a real thing. Its like ROP (return oriented programming) but funnier. 

https://github.com/signal-sfop/sfop/
https://cispa.de/en/sfop

```
Part 1: 400
Part 2: 2228
Candidates: 32936190
SIGSEGVs: 32933962
Virtual memory: 81432576 bytes
```

Truly beautiful data

## Day 4 - Compiler

The compiler will solve things via trying to resolve an unresolvable program

## Day 5 - Angr

```
Steps: 25 | Active states: 52 | Completed paths: 1 | Distinct values: 1
Steps: 50 | Active states: 116 | Completed paths: 362 | Distinct values: 25
Buttons: 9
Symbolic paths: 493
Distinct values: 92
Part 1: 25445
```

```
Distinct values: 8332
Part 2: 38265882
```

## Day 6 - CFG analysis

idk its a graph theory question its kinda boring

## Day 7 - The gnu linker

## Day 8 - Debug breakpoints

## Day 9 - SPICE

## Day 10 - Hook Oriented Programing (HOP)

## Day 11 - Return Oriented Programming

## Day 12 - Macro Expansion Oriented Programming