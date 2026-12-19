#!/usr/bin/env python3
"""
Assembler for the 6-stage pipelined processor (Team 6).

Converts an assembly text file into memory files for the 4K x 32-bit RAM:
  <out>.mem  one 32-bit hex word per line, 4096 lines (ModelSim:
             mem load -format hex -infile <out>.mem /tb_processor/dut/mem_u/ram/mem)
  <out>.mif  Quartus memory initialization file (mem.vhd uses "program.mif")
  <out>.lst  listing: address, machine word(s), source line

Usage:
  python assembler.py program.asm                 -> program.mem / .mif / .lst
  python assembler.py program.asm -o program      -> program.mem / .mif / .lst
  python assembler.py program.asm --dec           numbers are decimal by default

Source format
  * Numbers are HEX by default (as in the course test files); 0x / h forms
    are accepted. Use --dec to make plain numbers decimal. 0b... is binary.
  * Comments start with '#' or ';'. Blank lines are ignored. Case-insensitive.
  * .ORG addr      next word goes to address addr
  * a bare number  stores that 32-bit data word (e.g. reset/interrupt vectors)
  * .WORD value    same as a bare number (value may be a label)
  * label:         defines a label (optional; usable as Imm / .WORD value)

Instruction encoding ("Instruction Bit Details"), every word is 32 bits:
  31:27 opcode | 26:24 Rdst | 23:21 Rsrc1 | 20:18 Rsrc2 | 17 unused
  16 index (INT) | 15:0 unused
  Imm / offset instructions take a SECOND word holding the value in 15:0.
"""

import argparse
import re
import sys

MEM_DEPTH = 4096

# mnemonic -> (opcode, operand format, has second word)
#   formats: ''        no operands
#            'd'       Rdst                   (IN, POP)
#            'dd'      Rdst (also in Rsrc1)   (NOT, INC)
#            's'       Rsrc -> Rsrc1          (OUT, PUSH)
#            'dss'     Rdst, Rsrc1, Rsrc2     (ADD, SUB, AND)
#            'dsi'     Rdst, Rsrc1, Imm       (IADD)
#            'ss'      Rsrc1, Rsrc2           (CMP)
#            'di'      Rdst, Imm              (LDM)
#            'ddi'     Rdst (also Rsrc1), Imm (SHR, SHL)
#            'ds'      Rdst, Rsrc -> Rsrc1    (MOV, SWAP)
#            'ldd'     Rdst, offset(Rsrc)     Rsrc -> Rsrc2
#            'std'     Rsrc1, offset(Rsrc2)
#            'i'       Imm                    (JZ, JN, JC, JMP, CALL)
#            'x'       index (0 or 1)         (INT)
ISA = {
    'NOP':  (0b00000, '',    False),
    'HLT':  (0b00001, '',    False),
    'SETC': (0b00010, '',    False),
    'NOT':  (0b00011, 'dd',  False),
    'INC':  (0b00100, 'dd',  False),
    'OUT':  (0b00101, 's',   False),
    'IN':   (0b00110, 'd',   False),
    'ADD':  (0b01000, 'dss', False),
    'SUB':  (0b01001, 'dss', False),
    'AND':  (0b01010, 'dss', False),
    'IADD': (0b01011, 'dsi', True),
    'CMP':  (0b01100, 'ss',  False),
    'LDM':  (0b01101, 'di',  True),
    'SHR':  (0b01110, 'ddi', True),
    'SHL':  (0b01111, 'ddi', True),
    'MOV':  (0b10000, 'ds',  False),
    'SWAP': (0b10001, 'ds',  False),
    'PUSH': (0b10100, 's',   False),
    'POP':  (0b10101, 'd',   False),
    'LDD':  (0b10110, 'ldd', True),
    'STD':  (0b10111, 'std', True),
    'JZ':   (0b11000, 'i',   True),
    'JN':   (0b11001, 'i',   True),
    'JC':   (0b11010, 'i',   True),
    'JMP':  (0b11011, 'i',   True),
    'CALL': (0b11100, 'i',   True),
    'RET':  (0b11101, '',    False),
    'INT':  (0b11110, 'x',   False),
    'RTI':  (0b11111, '',    False),
}

EXPECTED_OPERANDS = {
    '': 0, 'd': 1, 'dd': 1, 's': 1, 'dss': 3, 'dsi': 3, 'ss': 2, 'di': 2,
    'ddi': 2, 'ds': 2, 'ldd': 2, 'std': 2, 'i': 1, 'x': 1,
}

LABEL_RE = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*$')
REG_RE = re.compile(r'^R([0-7])$', re.I)


class AsmError(Exception):
    def __init__(self, lineno, msg):
        super().__init__(f'line {lineno}: {msg}')


def encode(op, rdst=0, rsrc1=0, rsrc2=0, index=0):
    return (op << 27) | (rdst << 24) | (rsrc1 << 21) | (rsrc2 << 18) | (index << 16)


class Assembler:
    def __init__(self, default_hex=True):
        self.default_hex = default_hex
        self.labels = {}

    # ------------------------------------------------------------ parsing
    def strip_comment(self, line):
        return re.split(r'[#;]', line, maxsplit=1)[0].strip()

    def number(self, tok, lineno, allow_label=True):
        t = tok.strip()
        if not t:
            raise AsmError(lineno, 'missing number')
        if allow_label and t.upper() in self.labels:
            return self.labels[t.upper()]
        neg = t.startswith('-')
        if neg or t.startswith('+'):
            t = t[1:]
        try:
            low = t.lower()
            if low.startswith('0x'):
                v = int(t[2:], 16)
            elif low.startswith('0b') and not self.default_hex:
                v = int(t[2:], 2)
            elif low.endswith('h') and re.fullmatch(r'[0-9a-f]+h', low):
                v = int(t[:-1], 16)
            elif self.default_hex:
                v = int(t, 16)
            else:
                v = int(t, 10)
        except ValueError:
            raise AsmError(lineno, f"bad number or unknown label '{tok.strip()}'")
        return -v if neg else v

    def reg(self, tok, lineno):
        m = REG_RE.match(tok.strip())
        if not m:
            raise AsmError(lineno, f"expected register R0-R7, got '{tok.strip()}'")
        return int(m.group(1))

    def imm16(self, tok, lineno, what='immediate'):
        v = self.number(tok, lineno)
        if not -0x8000 <= v <= 0xFFFF:
            raise AsmError(lineno, f'{what} {tok.strip()} does not fit in 16 bits')
        return v & 0xFFFF

    def split_line(self, text):
        """Return (labels, mnemonic, operand list) for one comment-free line."""
        labels = []
        while True:
            m = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$', text)
            if not m:
                break
            labels.append(m.group(1))
            text = m.group(2)
        if not text:
            return labels, None, []
        parts = text.split(None, 1)
        mnem = parts[0].upper()
        ops = [o.strip() for o in parts[1].split(',')] if len(parts) > 1 else []
        if ops == ['']:
            ops = []
        return labels, mnem, ops

    def size_of(self, mnem, ops, lineno):
        if mnem in ISA:
            return 2 if ISA[mnem][2] else 1
        if mnem in ('.WORD', '.ORG'):
            return 1
        return 1  # bare data word (validated in pass 2)

    # ------------------------------------------------------------ passes
    def assemble(self, lines):
        # pass 1: label addresses
        addr = 0
        for lineno, raw in enumerate(lines, 1):
            text = self.strip_comment(raw)
            if not text:
                continue
            labels, mnem, ops = self.split_line(text)
            for lab in labels:
                key = lab.upper()
                if REG_RE.match(lab) or key in ISA:
                    raise AsmError(lineno, f"'{lab}' cannot be used as a label")
                if key in self.labels:
                    raise AsmError(lineno, f"label '{lab}' defined twice")
                self.labels[key] = addr
            if mnem is None:
                continue
            if mnem == '.ORG':
                addr = self.number(ops[0] if ops else '', lineno, allow_label=False)
                continue
            addr += self.size_of(mnem, ops, lineno)

        # pass 2: encode
        mem = {}
        listing = []
        addr = 0
        for lineno, raw in enumerate(lines, 1):
            text = self.strip_comment(raw)
            if not text:
                continue
            _, mnem, ops = self.split_line(text)
            if mnem is None:
                continue
            if mnem == '.ORG':
                addr = self.number(ops[0], lineno, allow_label=False)
                if not 0 <= addr < MEM_DEPTH:
                    raise AsmError(lineno, f'.ORG address {ops[0]} outside 0..FFF')
                continue
            words = self.encode_line(mnem, ops, lineno, text)
            for i, w in enumerate(words):
                a = addr + i
                if not 0 <= a < MEM_DEPTH:
                    raise AsmError(lineno, f'address {a:X} outside memory')
                if a in mem:
                    raise AsmError(lineno, f'address {a:03X} is written twice '
                                           f'(overlapping .ORG regions)')
                mem[a] = w
            listing.append((addr, words, lineno, raw.rstrip('\n')))
            addr += len(words)
        return mem, listing

    def encode_line(self, mnem, ops, lineno, text):
        if mnem == '.WORD':
            if len(ops) != 1:
                raise AsmError(lineno, '.WORD takes one value')
            return [self.number(ops[0], lineno) & 0xFFFFFFFF]

        if mnem not in ISA:
            # bare data word, e.g. a reset / interrupt vector
            if len(ops) == 0 and len(text.split()) == 1:
                try:
                    return [self.number(text, lineno) & 0xFFFFFFFF]
                except AsmError:
                    pass
            raise AsmError(lineno, f"unknown instruction '{mnem}'")

        op, fmt, has_imm = ISA[mnem]
        if len(ops) != EXPECTED_OPERANDS[fmt]:
            raise AsmError(lineno, f'{mnem} expects {EXPECTED_OPERANDS[fmt]} '
                                   f'operand(s), got {len(ops)}')
        rd = r1 = r2 = ix = 0
        imm = None
        if fmt == 'd':
            rd = self.reg(ops[0], lineno)
        elif fmt == 'dd':
            rd = r1 = self.reg(ops[0], lineno)
        elif fmt == 's':
            r1 = self.reg(ops[0], lineno)
        elif fmt == 'dss':
            rd, r1, r2 = (self.reg(o, lineno) for o in ops)
        elif fmt == 'dsi':
            rd, r1 = self.reg(ops[0], lineno), self.reg(ops[1], lineno)
            imm = self.imm16(ops[2], lineno)
        elif fmt == 'ss':
            r1, r2 = self.reg(ops[0], lineno), self.reg(ops[1], lineno)
        elif fmt == 'di':
            rd = self.reg(ops[0], lineno)
            imm = self.imm16(ops[1], lineno)
        elif fmt == 'ddi':
            rd = r1 = self.reg(ops[0], lineno)
            imm = self.imm16(ops[1], lineno)
        elif fmt == 'ds':
            rd, r1 = self.reg(ops[0], lineno), self.reg(ops[1], lineno)
        elif fmt in ('ldd', 'std'):
            m = re.match(r'^(.*)\(\s*(R[0-7])\s*\)$', ops[1].strip(), re.I)
            if not m:
                raise AsmError(lineno, f"{mnem} expects 'offset(Rx)', got '{ops[1]}'")
            imm = self.imm16(m.group(1) or '0', lineno, 'offset')
            base = self.reg(m.group(2), lineno)
            if fmt == 'ldd':
                rd, r2 = self.reg(ops[0], lineno), base
            else:
                r1, r2 = self.reg(ops[0], lineno), base
        elif fmt == 'i':
            imm = self.imm16(ops[0], lineno, 'address')
            if imm >= MEM_DEPTH:
                print(f'warning: line {lineno}: jump target {imm:X} is beyond '
                      f'the 12-bit address space', file=sys.stderr)
        elif fmt == 'x':
            ix = self.number(ops[0], lineno, allow_label=False)
            if ix not in (0, 1):
                raise AsmError(lineno, 'INT index must be 0 or 1')

        words = [encode(op, rd, r1, r2, ix)]
        if has_imm:
            words.append(imm)
        return words


# ---------------------------------------------------------------- output
def write_mem(mem, path):
    with open(path, 'w') as f:
        for a in range(MEM_DEPTH):
            f.write(f'{mem.get(a, 0):08X}\n')


def write_mif(mem, path):
    with open(path, 'w') as f:
        f.write(f'WIDTH=32;\nDEPTH={MEM_DEPTH};\n\n'
                'ADDRESS_RADIX=HEX;\nDATA_RADIX=HEX;\n\nCONTENT BEGIN\n')
        a = 0
        while a < MEM_DEPTH:
            v = mem.get(a, 0)
            b = a
            while b + 1 < MEM_DEPTH and mem.get(b + 1, 0) == v and v == 0:
                b += 1
            if b > a:
                f.write(f'\t[{a:03X}..{b:03X}] : {v:08X};\n')
            else:
                f.write(f'\t{a:03X} : {v:08X};\n')
            a = b + 1
        f.write('END;\n')


def write_lst(listing, path):
    with open(path, 'w') as f:
        f.write('ADDR  WORD(S)            SOURCE\n')
        for addr, words, lineno, src in listing:
            w = ' '.join(f'{x:08X}' for x in words)
            f.write(f'{addr:03X}   {w:<18} {lineno:4}: {src.strip()}\n')


def main(argv=None):
    p = argparse.ArgumentParser(description='Assembler for the 6-stage pipelined processor')
    p.add_argument('source', help='assembly source file')
    p.add_argument('-o', '--out', help='output base name (default: source name)')
    p.add_argument('--dec', action='store_true',
                   help='plain numbers are decimal (default: hexadecimal)')
    args = p.parse_args(argv)

    with open(args.source) as f:
        lines = f.readlines()
    asm = Assembler(default_hex=not args.dec)
    try:
        mem, listing = asm.assemble(lines)
    except AsmError as e:
        print(f'{args.source}: error: {e}', file=sys.stderr)
        return 1

    base = args.out or re.sub(r'\.[^./\\]*$', '', args.source)
    write_mem(mem, base + '.mem')
    write_mif(mem, base + '.mif')
    write_lst(listing, base + '.lst')
    print(f'{len(mem)} words -> {base}.mem, {base}.mif, {base}.lst')
    return 0


if __name__ == '__main__':
    sys.exit(main())
