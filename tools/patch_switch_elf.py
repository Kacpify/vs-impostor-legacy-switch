#!/usr/bin/env python3
"""
Patch dead-code ARMv9.2/9.4 instructions emitted by GCC 16 libgcc (GCS & SME)
and user-inaccessible PMCCNTR_EL0 reads in FFmpeg so Nintendo Switch NRO builds
run cleanly on both real Cortex-A57 (ARMv8.0) hardware AND Switch emulators
(Ryujinx/ARMeilleure, Eden/Yuzu/Sudachi/Dynarmic).

On real Switch hardware (ARMv8.0 Cortex-A57):
  - FEAT_GCS is absent (`chkfeat x16` is a HINT NOP, so `cbnz x16` always skips GCS).
  - FEAT_SME is absent (`__aarch64_have_sme == 0`, so `__arm_za_disable` / `__arm_tpidr2_save`
    always return immediately).
However, emulator JITs statically translate all basic blocks in a function CFG and crash
with `Unknown MRS 0xD53B2521` (gcspr_el0) / `tpidr2_el0` / `gcspopm` / `smstop` when any
C++ exception unwinds through `_Unwind_RaiseException_Phase2` or related libgcc routines.
"""

import struct
import sys

NOP = 0xD503201F
RET = 0xD65F03C0


def parse_elf64_sections(data: bytearray):
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        raise ValueError("Not a 64-bit little-endian ELF file")

    e_shoff = struct.unpack_from("<Q", data, 40)[0]
    e_shentsize, e_shnum, e_shstrndx = struct.unpack_from("<HHH", data, 58)

    shstr_off = e_shoff + e_shstrndx * e_shentsize
    shstr_file_off, shstr_size = struct.unpack_from("<QQ", data, shstr_off + 24)
    shstr = bytes(data[shstr_file_off : shstr_file_off + shstr_size])

    sections = {}
    for idx in range(e_shnum):
        off = e_shoff + idx * e_shentsize
        sh_name, sh_type, sh_flags, sh_addr, sh_offset, sh_size, sh_link, sh_info, sh_addralign, sh_entsize = (
            struct.unpack_from("<IIQQQQIIQQ", data, off)
        )
        end = shstr.find(b"\x00", sh_name)
        name = shstr[sh_name:end].decode("ascii", errors="replace")
        sections[name] = {
            "type": sh_type,
            "flags": sh_flags,
            "addr": sh_addr,
            "offset": sh_offset,
            "size": sh_size,
            "link": sh_link,
            "entsize": sh_entsize,
        }
    return sections


def find_symbols(data: bytearray, sections: dict, target_names: set):
    found = {}
    if ".symtab" not in sections or ".strtab" not in sections:
        return found
    symtab = sections[".symtab"]
    strtab = sections[".strtab"]
    str_bytes = bytes(data[strtab["offset"] : strtab["offset"] + strtab["size"]])
    entsize = symtab["entsize"] or 24
    count = symtab["size"] // entsize
    for i in range(count):
        off = symtab["offset"] + i * entsize
        st_name, st_info, st_other, st_shndx, st_value, st_size = struct.unpack_from("<IBBHQQ", data, off)
        end = str_bytes.find(b"\x00", st_name)
        name = str_bytes[st_name:end].decode("ascii", errors="replace")
        if name in target_names:
            found[name] = (st_value, st_size)
    return found


def patch_elf(path: str) -> int:
    with open(path, "rb") as f:
        data = bytearray(f.read())

    sections = parse_elf64_sections(data)
    if ".text" not in sections:
        raise ValueError("Missing .text section in ELF")

    text = sections[".text"]
    text_vaddr = text["addr"]
    text_off = text["offset"]
    text_size = text["size"]

    counts = {
        "gcspr_el0": 0,
        "gcs_sys": 0,
        "tpidr2_el0": 0,
        "smstop": 0,
        "pmccntr_el0": 0,
        "sme_body": 0,
    }

    # 1. Neutralize __arm_za_disable and __arm_tpidr2_save bodies completely
    #    (they are SME-only libgcc helpers that always return immediately on ARMv8.0).
    syms = find_symbols(data, sections, {"__arm_za_disable", "__arm_tpidr2_save", "__libgcc_arm_za_disable"})
    for sym_name, (vaddr, size) in syms.items():
        if size == 0 or vaddr < text_vaddr or vaddr + size > text_vaddr + text_size:
            continue
        file_start = text_off + (vaddr - text_vaddr)
        struct.pack_into("<I", data, file_start, RET)
        for rel in range(4, size, 4):
            struct.pack_into("<I", data, file_start + rel, NOP)
            counts["sme_body"] += 1
        print(f"  patched symbol {sym_name} @ 0x{vaddr:X} ({size} bytes) -> ret + nops")

    # 2. Scan entire .text for any remaining ARMv9 GCS/SME or PMCCNTR_EL0 instructions.
    for rel in range(0, text_size, 4):
        file_pos = text_off + rel
        insn = struct.unpack_from("<I", data, file_pos)[0]

        # MRS x<rt>, gcspr_el0 (S3_3_C2_C5_1 = 0xD53B2520 | rt)
        if (insn & 0xFFFFFFE0) == 0xD53B2520:
            rt = insn & 0x1F
            # mov x<rt>, #0 (safe even if somehow reached; unreachable behind chkfeat)
            struct.pack_into("<I", data, file_pos, 0xD2800000 | rt)
            counts["gcspr_el0"] += 1
            continue

        # GCS SYS/SYSL instructions (gcspopm, gcspushm, gcsss1, gcsss2): op1=3 CRn=7 CRm=7
        if ((insn & 0xFFFFF000) == 0xD50B7000 or (insn & 0xFFFFF000) == 0xD52B7000) and (insn & 0x00000F00) == 0x00000700:
            struct.pack_into("<I", data, file_pos, NOP)
            counts["gcs_sys"] += 1
            continue

        # MRS/MSR tpidr2_el0 (S3_3_C13_C0_5 = 0xD53BD0A0 / 0xD51BD0A0)
        if (insn & 0xFFFFFFE0) == 0xD53BD0A0:
            rt = insn & 0x1F
            struct.pack_into("<I", data, file_pos, 0xD2800000 | rt)
            counts["tpidr2_el0"] += 1
            continue
        if (insn & 0xFFFFFFE0) == 0xD51BD0A0:
            struct.pack_into("<I", data, file_pos, NOP)
            counts["tpidr2_el0"] += 1
            continue

        # SMSTART / SMSTOP (MSR SVCR, #imm: 0xD5034x7F)
        if (insn & 0xFFFFF8FF) == 0xD503407F and (insn & 0x00000700) != 0:
            struct.pack_into("<I", data, file_pos, NOP)
            counts["smstop"] += 1
            continue

        # MRS x<rt>, pmccntr_el0 (0xD53B9D00 | rt) -> MRS x<rt>, cntvct_el0 (0xD53BE040 | rt)
        # PMCCNTR_EL0 is EL0-trapped on Switch and unimplemented on some emulators;
        # CNTVCT_EL0 is standard ARMv8.0 user-accessible cycle/timer counter (used by FFmpeg random seed).
        if (insn & 0xFFFFFFE0) == 0xD53B9D00:
            rt = insn & 0x1F
            struct.pack_into("<I", data, file_pos, 0xD53BE040 | rt)
            counts["pmccntr_el0"] += 1
            continue

    total = sum(counts.values())
    with open(path, "wb") as f:
        f.write(data)

    print(f"Patched {path}: total={total} ({counts})")

    # Verification pass: ensure no unsupported MRS instructions remain
    allowed_mrs_sysregs = {
        0xB0020,  # ctr_el0
        0xB00E0,  # dczid_el0
        0xB4400,  # fpcr
        0xB4420,  # fpsr
        0xBD060,  # tpidrro_el0
        0xBD040,  # tpidr_el0
        0xBE000,  # cntfrq_el0
        0xBE020,  # cntpct_el0
        0xBE040,  # cntvct_el0
    }
    unknown = set()
    for rel in range(0, text_size, 4):
        insn = struct.unpack_from("<I", data, text_off + rel)[0]
        if (insn & 0xFFF00000) == 0xD5300000:
            sysreg = insn & 0x000FFFE0
            if sysreg not in allowed_mrs_sysregs:
                unknown.add((insn, text_vaddr + rel))

    if unknown:
        print("WARNING: Unknown MRS instructions remain:")
        for insn, vaddr in sorted(unknown):
            print(f"  0x{vaddr:X}: 0x{insn:08X}")
        return 1

    print("Verification OK: all remaining MRS instructions are standard ARMv8.0 EL0 registers.")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <path-to-elf>")
        sys.exit(2)
    sys.exit(patch_elf(sys.argv[1]))
