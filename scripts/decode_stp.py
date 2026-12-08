"""
decode_stp.py - read a Signal Tap capture exported as VCD and decode the watermark dump.

Usage:  python scripts/decode_stp.py results/signaltap_capture.vcd

It looks for three signals in the VCD (by the last part of their name, so the full Signal Tap
hierarchy path does not matter):  state (4 bits), dump_cnt (4 bits), ALUOp (2 bits).
Buses may be stored as one vector or as separate bits (state[3] ... state[0]).
For every sample where state == F (DUMP) it records ALUOp for that dump_cnt value, then
prints the state sequence and the 16 pairs, and checks them with signature.py.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import signature  # same folder: SIG and decode()

WANTED = {"state": 4, "dump_cnt": 4, "ALUOp": 2}


def short_name(ref):
    """'TOP|MIPS_CONTROLLER_WM:g_ctrl.myMIPS_CONTROLLER|state[2]' -> ('state', 2)."""
    m = re.match(r"^(.*?)(?:\[(\d+)\])?$", ref.strip())
    base, bit = m.group(1), m.group(2)
    base = re.split(r"[|./\\]", base)[-1]
    return base, (int(bit) if bit is not None else None)


def read_vcd(path):
    """Return a list of (time, {signal: value}) after each time step, for the WANTED signals."""
    ids = {}            # vcd id -> (signal, bit index or None for a whole vector)
    values = {s: [0] * w for s, w in WANTED.items()}   # bit lists, index = bit number
    samples = []
    time = None
    with open(path, errors="replace") as f:
        tokens = f.read().split()
    i = 0
    while i < len(tokens):
        t = tokens[i]
        if t == "$var":
            # $var <type> <width> <id> <reference> [<range>] $end
            width, vid, ref = int(tokens[i + 2]), tokens[i + 3], tokens[i + 4]
            j = i + 5
            if tokens[j] != "$end" and tokens[j].startswith("["):
                ref += tokens[j] if ":" not in tokens[j] else ""   # keep [n] of a single bit
                j += 1
            name, bit = short_name(ref)
            if name in WANTED:
                ids[vid] = (name, None if width > 1 else bit)
            while tokens[j] != "$end":
                j += 1
            i = j + 1
            continue
        if t.startswith("#"):
            if time is not None and time > 0:   # skip the #0 initial (X) values
                samples.append((time, {s: bits_to_int(v) for s, v in values.items()}))
            time = int(t[1:])
        elif t[0] in "bB":                      # vector:  b1010 <id>
            vid = tokens[i + 1]
            if vid in ids:
                name, _ = ids[vid]
                bits = t[1:].replace("x", "0").replace("z", "0").zfill(WANTED[name])
                values[name] = [int(c) for c in reversed(bits[-WANTED[name]:])]
            i += 2
            continue
        elif t[0] in "01xzXZ" and len(t) > 1:   # scalar:  1<id>
            vid = t[1:]
            if vid in ids:
                name, bit = ids[vid]
                v = 1 if t[0] == "1" else 0
                if bit is None:
                    values[name] = [v] + [0] * (WANTED[name] - 1)
                else:
                    values[name][bit] = v
        i += 1
    if time is not None:
        samples.append((time, {s: bits_to_int(v) for s, v in values.items()}))
    missing = [s for s in WANTED if s not in {n for n, _ in ids.values()}]
    return samples, missing


def bits_to_int(bits):
    return sum(b << k for k, b in enumerate(bits))


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    samples, missing = read_vcd(sys.argv[1])
    if missing:
        print(f"ERROR: signals not found in the VCD: {missing}. Tap state, dump_cnt and ALUOp.")
        return 2

    # State sequence (each change once), in hex like the 7-segment display
    seq = []
    for _, v in samples:
        s = f"{v['state']:X}"
        if not seq or seq[-1] != s:
            seq.append(s)
    print("State sequence in the capture:", " ".join(seq))

    # ALUOp for each dump_cnt while in DUMP (state F)
    pairs = {}
    for _, v in samples:
        if v["state"] == 0xF:
            pairs[v["dump_cnt"]] = v["ALUOp"]
    if len(pairs) != 16:
        print(f"ERROR: the capture holds {len(pairs)} of the 16 dump clocks (dump_cnt seen: "
              f"{sorted(pairs)}). Make the capture longer or trigger later.")
        return 1
    text = [f"{pairs[k]:02b}" for k in range(16)]
    print("Dump pairs (LED1 LED0), dump_cnt 0..15:", " ".join(text))
    return signature.decode(text)


if __name__ == "__main__":
    sys.exit(main())
