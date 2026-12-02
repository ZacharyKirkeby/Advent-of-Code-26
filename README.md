# Advent-of-Code-26
Solving things in stupid ways


I haven't done advent of code in a hot minute but felt some shitposting was in order

## Day 1 - XOR only

Well. It isn't XOR only since that would be tragically impossible. But its pretty close. 

```
xor
jmp
jz
jnz
js
jns
call
ret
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

