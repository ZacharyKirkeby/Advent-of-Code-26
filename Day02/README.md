# State machines and NFTables

This idea is slightly less straightforward than "use XOR" and write assembly. So some context will be provided. 

The problem is essentially a finite state machine in which the provided instructions tell us how many transformations to do. We have a robot iterating over the infinite set of `roygbvroygbvroygbvroygbv...`. The "robot" starts at red and moves forward until it reaches the next letter in it's instructions. Each color has a set distance between each other, at least in part 1. This can probably be trivially solved with lookup tables or something.

So instead im not doing that. 

So, with nftables and my bad idea, each instruction is transmitted as a UDP packet containing a single character. All packets belong to the same connection, allowing the firewall to maintain state using `conntrack` marks.

`conntrack` will keep track of the color, packet payloads will specify the next color to navigate to, and general counters will do the rest.

The packet count in the distance field is the answer. 

## Part 2

Now there's a greedy rearrangement rule. This means that visiting the same color always costs six steps, which is the maximum possible distance. Once those instructions are exhausted, the robot chooses the nearest available color in the backward direction around the color cycle. So, the firewall will brute force my way to victory via a second byte. 

