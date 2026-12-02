import socket
import sys
from pathlib import Path

ADDRESS = ("127.0.0.1", 5000)

path = Path(sys.argv[1] if len(sys.argv) > 1 else "input/input.txt")
program = path.read_bytes().strip()

if any(c not in b"roygbv" for c in program):
    raise ValueError("Invalid robot instruction")

with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as rx, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as tx:

    rx.bind(ADDRESS)
    rx.settimeout(5)
    tx.connect(ADDRESS)

    for instruction in program:
        tx.send(bytes([instruction]))
        rx.recv(1)
