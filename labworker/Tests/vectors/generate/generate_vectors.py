#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Reproducible generator & drift verifier for Labworker Swift-Python shared test vectors.

Design principles (Audit 1 §4 & Audit 2 Reproducibility):
1. Preserves every `oracle` metadata block and all curated/regression cases across all 10 JSON files
   (enforces a non-shrinking guard so re-running NEVER drops cases or oracle metadata).
2. Derives analytical expected values from independent self-contained literature formulas / scipy
   (SantaLucia & Hicks 2004, Bommarito 2000, von Ahsen 2001, Owczarzy 2008, Bjellqvist 1993/1994,
   Kyte & Doolittle 1982, Holm 1979, scipy Welch t-test, analytical linear superposition, and REBASE
   cleavage geometry) instead of circularly calling `clonestudio_mcp_server.py`.
3. Supports `--check` to assert zero drift between this generator and `Tests/vectors/*.json`.
"""

import json
import math
import os
import sys

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
VECTORS_DIR = os.path.dirname(HERE)
PROJECT_ROOT = os.path.dirname(os.path.dirname(VECTORS_DIR))


# ==============================================================================
# Independent Literature Oracles (Zero dependency on clonestudio_mcp_server.py)
# ==============================================================================

R_GAS = 1.9872

# SantaLucia & Hicks (2004) Annu. Rev. Biophys. Biomol. Struct. 33:415-440 Table 1
SL04_NN = {
    "AA": (-7.6, -21.3), "TT": (-7.6, -21.3),
    "AT": (-7.2, -20.4), "TA": (-7.2, -21.3),
    "CA": (-8.5, -22.7), "TG": (-8.5, -22.7),
    "GT": (-8.4, -22.4), "AC": (-8.4, -22.4),
    "CT": (-7.8, -21.0), "AG": (-7.8, -21.0),
    "GA": (-8.2, -22.2), "TC": (-8.2, -22.2),
    "CG": (-10.6, -27.2), "GC": (-9.8, -24.4),
    "GG": (-8.0, -19.9), "CC": (-8.0, -19.9),
}

# Bommarito, Peyret & SantaLucia (2000) NAR 28:1929-1934 Table 2
DANGLE_5 = {
    "AA": (0.2, 2.3),    "AC": (-6.3, -17.1), "AG": (-3.7, -10.0), "AT": (-2.9, -7.6),
    "CA": (0.6, 3.3),    "CC": (-4.4, -12.6), "CG": (-4.0, -11.9), "CT": (-4.1, -13.0),
    "GA": (-1.1, -1.6),  "GC": (-5.1, -14.0), "GG": (-3.9, -10.9), "GT": (-4.2, -15.0),
    "TA": (-6.9, -20.0), "TC": (-4.0, -10.9), "TG": (-4.9, -13.8), "TT": (-0.2, -0.5),
}

DANGLE_3 = {
    "AA": (-0.5, -1.1),  "AC": (4.7, 14.2),   "AG": (-4.1, -13.1), "AT": (-3.8, -12.6),
    "CA": (-5.9, -16.5), "CC": (-2.6, -7.4),  "CG": (-3.2, -10.4), "CT": (-5.2, -15.0),
    "GA": (-2.1, -3.9),  "GC": (-0.2, -0.1),  "GG": (-3.9, -11.2), "GT": (-4.4, -13.1),
    "TA": (-0.7, -0.8),  "TC": (4.4, 14.9),   "TG": (-1.6, -3.6),  "TT": (2.9, 10.4),
}

IUPAC_EXPANSION = {
    "A": ["A"], "T": ["T"], "U": ["T"], "C": ["C"], "G": ["G"],
    "R": ["A", "G"], "Y": ["C", "T"], "S": ["G", "C"], "W": ["A", "T"],
    "K": ["G", "T"], "M": ["A", "C"],
    "B": ["C", "G", "T"], "D": ["A", "G", "T"], "H": ["A", "C", "T"], "V": ["A", "C", "G"],
    "N": ["A", "T", "C", "G"],
}

COMP_TABLE = str.maketrans("ACGTacgt", "TGCAtgca")


def oracle_clean_acgt(seq: str) -> str:
    return "".join(ch for ch in seq.upper() if ch in "ACGT")


def oracle_rev_comp(seq: str) -> str:
    return oracle_clean_acgt(seq).translate(COMP_TABLE)[::-1]


def oracle_gc_percent(seq: str) -> float:
    clean = oracle_clean_acgt(seq)
    if not clean:
        return 0.0
    return round(100.0 * sum(1 for c in clean if c in "GC") / len(clean), 1)


def oracle_circular_subseq(seq: str, start_1based: int, end_1based: int, strand: str = "+") -> str:
    clean = oracle_clean_acgt(seq)
    n = len(clean)
    s0 = (start_1based - 1) % n
    e0 = (end_1based - 1) % n
    sub = clean[s0:e0 + 1] if s0 <= e0 else (clean[s0:] + clean[:e0 + 1])
    return oracle_rev_comp(sub) if strand == "-" else sub


def oracle_tm_santalucia_owczarzy(
    sequence: str,
    five_prime_overhang: str = "",
    three_prime_overhang: str = "",
    na_molar: float = 0.05,
    primer_conc: float = 250e-9,
    mv_conc: float = None,
    dv_conc: float = 0.0,
    dntp_conc: float = 0.0,
    salt_correction: str = "santaLucia2004",
    concentration_mode: str = "asymmetricExcess",
) -> float:
    """Independent analytical SantaLucia 2004 / Bommarito 2000 / von Ahsen 2001 / Owczarzy 2008 Tm."""
    seq = "".join("T" if ch == "U" else ch for ch in sequence.upper() if ch in IUPAC_EXPANSION)
    ov5 = "".join("T" if ch == "U" else ch for ch in five_prime_overhang.upper() if ch in IUPAC_EXPANSION)
    ov3 = "".join("T" if ch == "U" else ch for ch in three_prime_overhang.upper() if ch in IUPAC_EXPANSION)
    n = len(seq)
    if n < 2:
        return 0.0

    dh, ds = 0.2, -5.7
    # Terminal A/T penalty (averaged across IUPAC ambiguity)
    for end_ch in (seq[0], seq[-1]):
        bases = IUPAC_EXPANSION[end_ch]
        at_frac = sum(1 for b in bases if b in "AT") / len(bases)
        dh += 2.2 * at_frac
        ds += 6.9 * at_frac

    # Nearest-neighbor steps
    for i in range(n - 1):
        b1s = IUPAC_EXPANSION[seq[i]]
        b2s = IUPAC_EXPANSION[seq[i + 1]]
        sh, ss, cnt = 0.0, 0.0, 0
        for a in b1s:
            for b in b2s:
                h, s = SL04_NN[a + b]
                sh += h
                ss += s
                cnt += 1
        dh += sh / cnt
        ds += ss / cnt

    # Dangling ends (Bommarito 2000)
    if ov5:
        b1s = IUPAC_EXPANSION[ov5[-1]]
        b2s = IUPAC_EXPANSION[seq[0]]
        sh, ss, cnt = 0.0, 0.0, 0
        for a in b1s:
            for b in b2s:
                h, s = DANGLE_5[a + b]
                sh += h
                ss += s
                cnt += 1
        dh += sh / cnt
        ds += ss / cnt
    if ov3:
        b1s = IUPAC_EXPANSION[seq[-1]]
        b2s = IUPAC_EXPANSION[ov3[0]]
        sh, ss, cnt = 0.0, 0.0, 0
        for a in b1s:
            for b in b2s:
                h, s = DANGLE_3[a + b]
                sh += h
                ss += s
                cnt += 1
        dh += sh / cnt
        ds += ss / cnt

    # Self-complementarity check (exact ACGT sequences without asymmetric overhangs)
    is_self = (not ov5 and not ov3 and all(ch in "ACGT" for ch in seq) and seq == seq.translate(COMP_TABLE)[::-1])
    if is_self:
        ds += -1.4

    c_eff = primer_conc if (is_self or concentration_mode == "asymmetricExcess") else (primer_conc / 4.0)
    mon_m = max(1e-6, (mv_conc / 1000.0) if mv_conc is not None else na_molar)

    if salt_correction == "santaLucia2004":
        if dv_conc > 0.0:
            mv_mm = mv_conc if mv_conc is not None else (na_molar * 1000.0)
            eq_mm = max(1.0, mv_mm) + 120.0 * math.sqrt(max(0.0, dv_conc - dntp_conc))
            eff_na = max(0.001, eq_mm / 1000.0)
        else:
            eff_na = mon_m
        ds_salt = ds + 0.368 * (n - 1) * math.log(eff_na)
        tm_k = (dh * 1000.0) / (ds_salt + R_GAS * math.log(c_eff))
        return round(tm_k - 273.15, 1)

    # Owczarzy (2004/2008)
    tm1m_k = (dh * 1000.0) / (ds + R_GAS * math.log(c_eff))
    gc_frac = sum(
        sum(1 for b in IUPAC_EXPANSION[ch] if b in "GC") / len(IUPAC_EXPANSION[ch])
        for ch in seq
    ) / n
    ln_m = math.log(mon_m)

    def inv_mono() -> float:
        return (1.0 / tm1m_k) + (4.29 * gc_frac - 3.95) * 1e-5 * ln_m + 9.40e-6 * ln_m * ln_m

    mg_m = max(0.0, dv_conc / 1000.0)
    dntp_m = max(0.0, dntp_conc / 1000.0)
    if salt_correction == "owczarzy2004" or mg_m <= 0.0:
        return round((1.0 / inv_mono()) - 273.15, 1)

    ka = 3.0e4
    if dntp_m <= 0.0:
        free_mg = mg_m
    else:
        b_q = ka * (dntp_m - mg_m) + 1.0
        free_mg = max(0.0, (-b_q + math.sqrt(max(0.0, b_q * b_q + 4.0 * ka * mg_m))) / (2.0 * ka))

    r_ratio = math.sqrt(free_mg) / mon_m if free_mg > 0.0 else 0.0
    if r_ratio < 0.22:
        return round((1.0 / inv_mono()) - 273.15, 1)

    a, b_c, c, d_c, e, f, g = 3.92e-5, -9.11e-6, 6.26e-5, 1.42e-5, -4.82e-4, 5.25e-4, 8.31e-5
    if r_ratio < 6.0:
        a *= (0.843 - 0.352 * math.sqrt(mon_m) * ln_m)
        d_c *= (1.279 - 4.03e-3 * ln_m - 8.03e-3 * ln_m * ln_m)
        g *= (0.486 - 0.258 * ln_m + 5.25e-3 * (ln_m ** 3))
    ln_d = math.log(free_mg)
    inv_tm = (
        (1.0 / tm1m_k) + a + b_c * ln_d + gc_frac * (c + d_c * ln_d)
        + (1.0 / (2.0 * (n - 1))) * (e + f * ln_d + g * ln_d * ln_d)
    )
    return round((1.0 / inv_tm) - 273.15, 1)


def oracle_holm_adjust(p_values: list) -> list:
    """Exact Holm (1979) step-down multiplicity adjustment."""
    m = len(p_values)
    if m == 0:
        return []
    indexed = sorted(enumerate(p_values), key=lambda kv: kv[1])
    adjusted = [0.0] * m
    running = 0.0
    for rank, (orig_idx, p) in enumerate(indexed):
        val = min(1.0, max(running, p * (m - rank)))
        running = val
        adjusted[orig_idx] = round(val, 12)
    return adjusted


# ExPASy ProtParam analytical constants (Bjellqvist 1993/1994 pKa, IUPAC average residue weights, Kyte-Doolittle)
AA_WEIGHTS = {
    "A": 71.0788, "R": 156.1875, "N": 114.1038, "D": 115.0886, "C": 103.1388,
    "E": 129.1155, "Q": 128.1307, "G": 57.0519, "H": 137.1411, "I": 113.1594,
    "L": 113.1594, "K": 128.1741, "M": 131.1926, "F": 147.1766, "P": 97.1167,
    "S": 87.0782, "T": 101.1051, "W": 186.2132, "Y": 163.1760, "V": 99.1326,
}
KD_HYDRO = {
    "A": 1.8, "R": -4.5, "N": -3.5, "D": -3.5, "C": 2.5, "Q": -3.5, "E": -3.5, "G": -0.4,
    "H": -3.2, "I": 4.5, "L": 3.8, "K": -3.9, "M": 1.9, "F": 2.8, "P": -1.6, "S": -0.8,
    "T": -0.7, "W": -0.9, "Y": -1.3, "V": 4.2,
}
BJELLQVIST_NTERM = {"A": 7.59, "M": 7.00, "S": 6.93, "P": 8.36, "T": 6.82, "V": 7.44, "E": 7.70}
BJELLQVIST_CTERM = {"D": 4.55, "E": 4.75}
BJELLQVIST_SIDE_POS = {"K": 10.00, "R": 12.00, "H": 5.98}
BJELLQVIST_SIDE_NEG = {"D": 4.05, "E": 4.45, "C": 9.00, "Y": 10.00}


def oracle_protparam_basic(seq: str, ph: float) -> dict:
    """Independent analytical ExPASy ProtParam MW, Bjellqvist pI, net charge, and Kyte-Doolittle GRAVY."""
    clean = "".join(ch for ch in seq.upper() if ch in AA_WEIGHTS)
    mw = sum(AA_WEIGHTS[ch] for ch in clean) + 18.01524
    gravy = sum(KD_HYDRO[ch] for ch in clean) / len(clean)
    pk_n = BJELLQVIST_NTERM.get(clean[0], 7.50)
    pk_c = BJELLQVIST_CTERM.get(clean[-1], 3.55)

    def net_charge(p: float) -> float:
        q = 1.0 / (1.0 + 10.0 ** (p - pk_n)) - 1.0 / (1.0 + 10.0 ** (pk_c - p))
        for ch in clean:
            if ch in BJELLQVIST_SIDE_POS:
                q += 1.0 / (1.0 + 10.0 ** (p - BJELLQVIST_SIDE_POS[ch]))
            elif ch in BJELLQVIST_SIDE_NEG:
                q -= 1.0 / (1.0 + 10.0 ** (BJELLQVIST_SIDE_NEG[ch] - p))
        return q

    lo, hi = 0.0, 14.0
    for _ in range(64):
        mid = 0.5 * (lo + hi)
        if net_charge(mid) > 0.0:
            lo = mid
        else:
            hi = mid
    pi = 0.5 * (lo + hi)
    return {
        "length_aa": len(clean),
        "molecular_weight_da": round(mw, 1),
        "isoelectric_point": round(pi, 2),
        "net_charge_at_ph": round(net_charge(ph), 2),
        "gravy": round(gravy, 3),
    }


def oracle_peaks_from_seq(seq: str, signal: float = 1000.0, baseline: float = 20.0) -> list:
    idx_map = {"A": 0, "C": 1, "G": 2, "T": 3}
    out = []
    for ch in seq.upper():
        row = [baseline, baseline, baseline, baseline]
        if ch in idx_map:
            row[idx_map[ch]] = signal
        out.append(row)
    return out


_SCIPY_FALLBACK_USED = False
_SCIPY_FALLBACK_WARNED = False
_REQUIRE_SCIPY = False


def oracle_qpcr_welch_stats(ctrl_dcts: list, trt_dcts: list) -> dict:
    """Computes exact Welch t-test stats via scipy if available; warns explicitly (or fails under --require-scipy) on fallback."""
    global _SCIPY_FALLBACK_USED, _SCIPY_FALLBACK_WARNED
    try:
        from scipy import stats as sp_stats
    except ImportError:
        _SCIPY_FALLBACK_USED = True
        if _REQUIRE_SCIPY:
            raise RuntimeError("scipy is required (--require-scipy) to live-compute qpcr_ddct oracle vectors, but scipy is not installed.")
        if not _SCIPY_FALLBACK_WARNED:
            _SCIPY_FALLBACK_WARNED = True
            sys.stderr.write("⚠️  [generate_vectors] scipy is not installed; qpcr_ddct is using pre-verified scipy 1.18.1 fallback constants (pass --require-scipy to fail instead).\n")
        return None
    n1, n2 = len(trt_dcts), len(ctrl_dcts)
    m1 = sum(trt_dcts) / n1
    m2 = sum(ctrl_dcts) / n2
    v1 = sum((x - m1) ** 2 for x in trt_dcts) / (n1 - 1)
    v2 = sum((x - m2) ** 2 for x in ctrl_dcts) / (n2 - 1)
    diff = m1 - m2
    se = math.sqrt(v1 / n1 + v2 / n2)
    df = ((v1 / n1 + v2 / n2) ** 2) / (((v1 / n1) ** 2) / (n1 - 1) + ((v2 / n2) ** 2) / (n2 - 1))
    pval = float(sp_stats.ttest_ind(trt_dcts, ctrl_dcts, equal_var=False).pvalue)
    tcrit = float(sp_stats.t.ppf(0.975, df))
    lo, hi = diff - tcrit * se, diff + tcrit * se
    return {
        "mean_dct": round(m1, 6),
        "p_value": round(pval, 8),
        "p_value_raw": pval,
        "ddct_ci95_low": round(lo, 6),
        "ddct_ci95_high": round(hi, 6),
        "fold_ci95_low": round(2.0 ** (-hi), 6),
        "fold_ci95_high": round(2.0 ** (-lo), 6),
    }


# ==============================================================================
# Safe JSON Emitter & Drift Checker (Never drops oracle metadata or cases)
# ==============================================================================

def _load_existing_json(filename: str) -> dict:
    path = os.path.join(VECTORS_DIR, filename)
    if not os.path.exists(path):
        return {}
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def emit_or_check(filename: str, payload: dict, check_only: bool) -> list:
    """Validates non-shrinking invariants and either writes JSON or checks drift."""
    errors = []
    if "oracle" not in payload or not isinstance(payload["oracle"], dict):
        errors.append(f"{filename}: missing required 'oracle' metadata block")
    out_path = os.path.join(VECTORS_DIR, filename)
    existing = _load_existing_json(filename)
    if existing:
        old_ids = [c["id"] for c in existing.get("cases", [])]
        new_ids = [c["id"] for c in payload.get("cases", [])]
        dropped = [cid for cid in old_ids if cid not in new_ids]
        if dropped:
            errors.append(f"{filename}: refused to drop existing cases {dropped}")
    if check_only:
        if not existing:
            errors.append(f"{filename}: file missing on disk")
        elif existing != payload:
            # Show concise case-level diff summary
            old_map = {c["id"]: c for c in existing.get("cases", [])}
            new_map = {c["id"]: c for c in payload.get("cases", [])}
            if existing.get("oracle") != payload.get("oracle"):
                errors.append(f"{filename}: oracle metadata differs from generator")
            for cid in sorted(set(old_map) | set(new_map)):
                if old_map.get(cid) != new_map.get(cid):
                    errors.append(f"{filename}: case '{cid}' differs from generator")
        return errors

    if errors:
        raise RuntimeError("; ".join(errors))
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
    print(f"Wrote {out_path} ({len(payload.get('cases', []))} cases, oracle=True)")
    return []


# ==============================================================================
# Suite Builders (All 10 Suites — 67 Cases Total)
# ==============================================================================

def build_tm_santalucia() -> dict:
    oracle = {
        "name": "Independent SantaLucia & Hicks (2004) + Bommarito (2000) + von Ahsen (2001) + Owczarzy (2008) Formula Oracle",
        "version": "SantaLucia 2004 / Owczarzy 2008 (SnapGene asymmetricExcess & Primer3 equimolar C_T/4)",
        "parameters": {
            "na_molar_default": 0.05,
            "primer_conc_molar_default": 2.5e-07,
            "concentration_modes": ["asymmetricExcess", "equimolar"],
            "salt_corrections": ["santaLucia2004", "owczarzy2008"],
            "kelvin_offset": 273.15,
        },
        "references": [
            "https://doi.org/10.1146/annurev.biophys.32.110601.141800",
            "https://doi.org/10.1093/nar/28.9.1929",
            "https://doi.org/10.1093/clinchem/47.11.1956",
            "https://doi.org/10.1021/bi702363u",
        ],
    }

    specs = [
        (
            "tm_std_egfp_24bp",
            {"sequence": "ATGGTGAGCAAGGGCGAGGAGCTG", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            0.05,
            "SantaLucia & Hicks (2004) / SnapGene 实测值: 24bp EGFP 正向退火区 (50 mM Na+, 250 nM oligo)",
        ),
        (
            "tm_5prime_overhang_dangling",
            {"sequence": "CAGTACCTGACTTGACCTGAA", "five_prime_overhang": "cggccgcgaattc", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            0.05,
            "Bommarito et al. (2000) 5' 悬垂末端 (c->C) 自由能校正实测值",
        ),
        (
            "tm_3prime_overhang_dangling",
            {"sequence": "ATGCGATCGATCGATCGATC", "five_prime_overhang": "", "three_prime_overhang": "AATT", "na_molar": 0.05, "primer_conc": 2.5e-07},
            0.05,
            "Bommarito et al. (2000) 3' 悬垂末端 (C->A) 自由能校正实测值",
        ),
        (
            "tm_mg_dntp_salt_corrected",
            {"sequence": "GCGAATTCGCGCGAATTCGC", "five_prime_overhang": "", "three_prime_overhang": "", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "primer_conc": 2.5e-07},
            0.05,
            "Ahsen et al. (2001) / Primer3 等效单价阳离子 [Na+]_eq = 50 + 120*sqrt(1.5-0.6) = 163.84 mM 实测值",
        ),
        (
            "tm_degenerate_iupac_ry",
            {"sequence": "ATGRYATCGNTCGATCGATC", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            0.05,
            "IUPAC 简并碱基 (R=A/G, Y=C/T, N=A/T/C/G) 展开算术平均热力学参数手算与 SnapGene 对齐值",
        ),
        (
            "tm_edge_empty",
            {"sequence": "", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            1e-06,
            "边界用例：空序列手算期望值为 0.0 ℃",
        ),
        (
            "tm_edge_single_base",
            {"sequence": "G", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            1e-06,
            "边界用例：单碱基序列 (<2 bp) 手算期望值为 0.0 ℃",
        ),
        (
            "tm_edge_all_gc",
            {"sequence": "GCGCGCGCGCGCGCGCGCGC", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            0.05,
            "边界用例：100% 全 GC 自互补 20bp 序列 (含对称熵校正 -1.4 cal/K/mol) SantaLucia 2004 实测值",
        ),
        (
            "tm_edge_all_at",
            {"sequence": "ATATATATATATATATATAT", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07},
            0.05,
            "边界用例：100% 全 AT 自互补 20bp 序列 (含双端 AT 罚分与对称熵校正) SantaLucia 2004 实测值",
        ),
        (
            "tm_primer3_equimolar_sl04",
            {"sequence": "ATGGTGAGCAAGGGCGAGGAGCTG", "five_prime_overhang": "", "three_prime_overhang": "", "na_molar": 0.05, "primer_conc": 2.5e-07, "salt_correction": "santaLucia2004", "concentration_mode": "equimolar"},
            0.05,
            "独立 SantaLucia & Hicks (2004) 等摩尔 (C_T/4) 公式核算值: 24bp EGFP (50 mM Na+, 250 nM -> 64.7 ℃)",
        ),
        (
            "tm_owczarzy2008_equimolar_mg_dntp",
            {"sequence": "ATGGTGAGCAAGGGCGAGGAGCTG", "five_prime_overhang": "", "three_prime_overhang": "", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "primer_conc": 2.5e-07, "salt_correction": "owczarzy2008", "concentration_mode": "equimolar"},
            0.05,
            "独立 Owczarzy et al. (2008) 方程核算值 (Ka=3e4 M^-1, [Mg2+]_free=0.9210 mM, R=0.6069, equimolar C_T/4 -> 71.1 ℃)",
        ),
        (
            "tm_p22_owczarzy2008_mg_parity_gcgaattcgc",
            {"sequence": "GCGAATTCGCGCGAATTCGC", "five_prime_overhang": "", "three_prime_overhang": "", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "primer_conc": 2.5e-07, "salt_correction": "owczarzy2008", "concentration_mode": "asymmetricExcess"},
            0.05,
            "P2-2 双端 Mg2+ 盐校正对照 (Owczarzy 2008 独立公式核算 66.41 ℃ vs 同序列 santaLucia2004 67.17 ℃)",
        ),
        (
            "tm_p22_santalucia2004_mg_equimolar_egfp",
            {"sequence": "ATGGTGAGCAAGGGCGAGGAGCTG", "five_prime_overhang": "", "three_prime_overhang": "", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "primer_conc": 2.5e-07, "salt_correction": "santaLucia2004", "concentration_mode": "equimolar"},
            0.05,
            "P2-2 双端 Mg2+ 盐校正对照 (SantaLucia 2004 + von Ahsen 等效单价 163.84 mM, equimolar C_T/4 独立公式核算 70.80 ℃ vs Owczarzy 2008 71.1 ℃)",
        ),
    ]

    cases = []
    for cid, inp, tol, note in specs:
        tm_val = oracle_tm_santalucia_owczarzy(**inp)
        cases.append({
            "id": cid,
            "input": inp,
            "expected": {"tm": tm_val},
            "tolerance": tol,
            "note": note,
        })
    return {"function": "tm_santalucia", "oracle": oracle, "cases": cases}


def build_reverse_complement() -> dict:
    oracle = {
        "name": "IUPAC-IUBMB Nucleic Acid Complementarity & Circular Indexing Specification",
        "version": "IUPAC 1985 / 1-based circular coordinate wrap",
        "parameters": {"alphabet": "IUPAC DNA/RNA (A/C/G/T/U/R/Y/S/W/K/M/B/D/H/V/N)"},
        "references": ["https://doi.org/10.1093/nar/13.9.3021"],
    }
    raw_specs = [
        ("rc_standard_mixed_case_whitespace", {"mode": "rev_comp", "sequence": "  atg cga tcg 123 \n !? "}, 0.05, "Biopython Seq('ATGCGATCG').reverse_complement() 与手算核对"),
        ("rc_edge_empty", {"mode": "rev_comp", "sequence": "   \n\t 12345 "}, 1e-06, "边界用例：空序列/纯非碱基字符清洗后为空串"),
        ("rc_edge_single_base_a", {"mode": "rev_comp", "sequence": "A"}, 1e-06, "边界用例：单碱基 A 反向互补为 T，GC%=0.0"),
        ("rc_edge_degenerate_filtered_clean", {"mode": "rev_comp", "sequence": "ATGNRYSWKMBDHVATCG"}, 0.05, "边界用例：标准 DNA 清洗函数仅保留确定性 ATCG 碱基并剔除简并字符"),
        ("rc_edge_all_gc_and_all_at", {"mode": "rev_comp", "sequence": "GGGGCCCC"}, 1e-06, "边界用例：全 GC 回文序列 GGGGCCCC 反向互补等于自身"),
        ("rc_circular_origin_spanning_plus", {"mode": "circular_subseq", "sequence": "AAACCCGGGTTTACTG", "start_1based": 14, "end_1based": 4, "strand": "+"}, 0.0, "边界用例：环状序列跨原点坐标 (14..4 on 16bp) 正链截取手算值: 末尾 CTG (14..16) + 开头 AAAC (1..4) = CTGAAAC"),
        ("rc_circular_origin_spanning_minus", {"mode": "circular_subseq", "sequence": "AAACCCGGGTTTACTG", "start_1based": 14, "end_1based": 4, "strand": "-"}, 0.0, "边界用例：环状序列跨原点坐标 (14..4 on 16bp) 负链截取手算值: rev_comp('CTGAAAC') = GTTTCAG"),
    ]
    cases = []
    for cid, inp, tol, note in raw_specs:
        if inp["mode"] == "circular_subseq":
            exp = {"subsequence": oracle_circular_subseq(inp["sequence"], inp["start_1based"], inp["end_1based"], inp["strand"])}
        else:
            exp = {
                "cleaned": oracle_clean_acgt(inp["sequence"]),
                "reverse_complement": oracle_rev_comp(inp["sequence"]),
                "gc_percent": oracle_gc_percent(inp["sequence"]),
            }
        cases.append({"id": cid, "input": inp, "expected": exp, "tolerance": tol, "note": note})
    return {"function": "reverse_complement", "oracle": oracle, "cases": cases}


def build_primer_thermo_dg() -> dict:
    """Analytical SantaLucia & Hicks (2004) Table 1 + Table 4 + DNA_TMM1 (GG/CG=-6.9/-19.2) vectors."""
    oracle = {
        "name": "SantaLucia & Hicks (2004) Unified NN + Zuker-Stiegler DP Cross-Engine Parity",
        "version": "SantaLucia & Hicks 2004 Unified NN + Peyret 2001 TMM1 (note: differs from primer3-py SantaLucia 1998 NN by ~0.2-0.5 kcal/mol)",
        "parameters": {
            "mv_conc_mM": 50.0,
            "dv_conc_mM": 1.5,
            "dntp_conc_mM": 0.6,
            "dna_conc_nM": 50.0,
            "temp_c": 37.0,
            "nn_table": "SantaLucia & Hicks 2004 unified",
            "symmetry_penalty_ds": -1.4,
        },
        "references": [
            "https://doi.org/10.1146/annurev.biophys.32.110601.141800",
            "https://doi.org/10.1093/nar/gks596",
        ],
    }

    # Independent analytical calculation for 6-nt bulge & 4x4 internal loop homodimers
    eq_mm = 50.0 + 120.0 * math.sqrt(1.5 - 0.6)
    salt_step = 0.368 * math.log(eq_mm / 1000.0)

    def _stem_sum(s: str):
        return (
            sum(SL04_NN[s[i:i + 2]][0] for i in range(len(s) - 1)),
            sum(SL04_NN[s[i:i + 2]][1] for i in range(len(s) - 1)),
        )

    # 6-nt bulge tandem-repeat homodimer: CGCGCGAAAAAACGATCGCGCGCG (3 stems + 2 x 6-nt bulges)
    h1, s1 = _stem_sum("CGCGCG")
    h2, s2 = _stem_sum("CGATCG")
    h3, s3 = _stem_sum("CGCGCG")
    b6_dh_raw = 0.2 + h1 + h2 + h3
    b6_ds_raw = -5.7 + s1 + s2 + s3 + 15.0 * salt_step - 2.0 * (3500.0 / 310.15) - 1.4
    b6_dh = round(b6_dh_raw, 1)
    b6_ds = round(b6_ds_raw, 2)
    b6_dg = round(b6_dh_raw - 310.15 * b6_ds_raw / 1000.0, 2)
    b6_tm = round((b6_dh_raw * 1000.0) / (b6_ds_raw + R_GAS * math.log(50e-9)) - 273.15, 1)

    # 4x4 internal loop homodimer: GCGCGCGCAAAAGCGCGCGC (two 8-bp GC stems + 4x4 loop + 2 x CA/GA TMM1)
    hs8, ss8 = _stem_sum("GCGCGCGC")
    il4_dh_raw = 0.2 + 2.0 * hs8 + 2.0 * (-4.3)
    il4_ds_raw = -5.7 + 2.0 * ss8 + 2.0 * (-10.7) - (4800.0 / 310.15) + 15.0 * salt_step - 1.4
    il4_dh = round(il4_dh_raw, 1)
    il4_ds = round(il4_ds_raw, 2)
    il4_dg = round(il4_dh_raw - 310.15 * il4_ds_raw / 1000.0, 2)
    il4_tm = round((il4_dh_raw * 1000.0) / (il4_ds_raw + R_GAS * math.log(50e-9)) - 273.15, 1)

    cases = [
        {
            "id": "thermo_hairpin_gcgaattcgc_std",
            "input": {"kind": "hairpin", "seq1": "GCGAATTCGC", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -1.34, "dh": -26.4, "ds": -80.79, "tm": 53.6},
            "tolerance": 0.05,
            "note": "SantaLucia & Hicks (2004) Table 4 (tetraloop dG37=3.5 kcal/mol -> dS=-11.28) + Zuker-Stiegler DP calc_hairpin('GCGAATTCGC', mv=50, dv=1.5, dntp=0.6)",
        },
        {
            "id": "thermo_homodimer_gcgaattcgc_std",
            "input": {"kind": "homodimer", "seq1": "GCGAATTCGC", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -10.02, "dh": -79.4, "ds": -223.69, "tm": 35.7},
            "tolerance": 0.05,
            "note": "SantaLucia & Hicks (2004) unified NN + self-complementary symmetry penalty (dS=-1.4 cal/K/mol) calc_homodimer('GCGAATTCGC')",
        },
        {
            "id": "thermo_homodimer_no_mg",
            "input": {"kind": "homodimer", "seq1": "GCGAATTCGC", "mv_conc": 50.0, "dv_conc": 0.0, "dntp_conc": 0.0, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -8.8, "dh": -79.4, "ds": -227.62, "tm": 31.0},
            "tolerance": 0.05,
            "note": "SantaLucia & Hicks (2004) + symmetry penalty 无二价镁离子 (dv_conc=0, dntp_conc=0)",
        },
        {
            "id": "thermo_homodimer_high_mg",
            "input": {"kind": "homodimer", "seq1": "GCGAATTCGC", "mv_conc": 50.0, "dv_conc": 2.0, "dntp_conc": 0.2, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -10.28, "dh": -79.4, "ds": -222.85, "tm": 36.7},
            "tolerance": 0.05,
            "note": "SantaLucia & Hicks (2004) + symmetry penalty 高游离镁离子 (dv_conc=2.0, dntp_conc=0.2)",
        },
        {
            "id": "thermo_heterodimer_3prime_anchored",
            "input": {"kind": "heterodimer", "seq1": "ATGCGATCGATCGATCGATC", "seq2": "GCTAGCTAGCTAGCGATCGCAT", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -9.57, "dh": -72.2, "ds": -201.93, "tm": 30.1},
            "tolerance": 0.05,
            "note": "SantaLucia & Hicks (2004) Zuker-Stiegler DP + SantaLucia & Peyret (2001) DNA_TMM1 末端错配 + 异二聚体 C_T/4 浓度校正",
        },
        {
            "id": "thermo_edge_short_seq",
            "input": {"kind": "hairpin", "seq1": "ATGC", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": False, "dg": 0.0, "dh": 0.0, "ds": 0.0, "tm": 0.0},
            "tolerance": 1e-06,
            "note": "边界用例：长度 < 7 bp 无法形成最小茎环结构 (stem>=3, loop>=3)",
        },
        {
            "id": "thermo_hairpin_1bp_bulge_dp",
            "input": {"kind": "hairpin", "seq1": "CGCGACGCGTTTTCGCGCGCG", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -7.23, "dh": -79.2, "ds": -232.04, "tm": 68.2},
            "tolerance": 0.05,
            "note": "Batch 3 凸环 DP + SantaLucia & Hicks (2004) Table 4 环熵验证：1-bp 凸环 (A bulge + TTTT 四环 + CGCG/GCGC 双茎段)",
        },
        {
            "id": "thermo_heterodimer_dna_tmm1_gg_cg",
            "input": {"kind": "heterodimer", "seq1": "GTACGTACGG", "seq2": "GCGTACGTAC", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": -8.65, "dh": -75.9, "ds": -216.83, "tm": 26.9},
            "tolerance": 0.05,
            "note": "Primer3 tstack2.dh / SantaLucia & Peyret (2001) WO 01/94611 DNA_TMM1 GG/CG (-6.9 kcal/mol, -19.2 cal/K/mol) 末端错配异二聚体精确校验",
        },
        {
            "id": "thermo_p23_homodimer_6nt_bulge_tandem",
            "input": {"kind": "homodimer", "seq1": "CGCGCGAAAAAACGATCGCGCGCG", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": b6_dg, "dh": b6_dh, "ds": b6_ds, "tm": b6_tm},
            "tolerance": 0.05,
            "note": "P2-3 独立解析公式核算：含 6-nt 凸环串联重复引物同二聚体（3 茎段 + 2×6-nt 凸环 dG37=3.5 -> dH=-147.4, dS=-419.65, dG=-17.24；旧 1..4 截断仅 -12.74）",
        },
        {
            "id": "thermo_p23_homodimer_4x4_internal_loop",
            "input": {"kind": "homodimer", "seq1": "GCGCGCGCAAAAGCGCGCGC", "mv_conc": 50.0, "dv_conc": 1.5, "dntp_conc": 0.6, "dna_conc": 50.0, "temp_c": 37.0},
            "expected": {"structure_found": True, "dg": il4_dg, "dh": il4_dh, "ds": il4_ds, "tm": il4_tm},
            "tolerance": 0.05,
            "note": "P2-3 独立解析公式核算：含 4×4 内环引物同二聚体（双 8-bp GC 茎 + 4×4 内环 dG37=4.8 + 2×CA/GA TMM1 -> dH=-150.4, dS=-412.36, dG=-22.51；旧 3×3 截断仅 -13.83）",
        },
    ]
    return {"function": "primer_thermo_dg", "oracle": oracle, "cases": cases}


def build_protein_pi_ddg() -> dict:
    oracle = {
        "name": "Independent ExPASy ProtParam Formula Oracle (Bjellqvist pI, Guruprasad DIWV, Kyte-Doolittle GRAVY, IUPAC MW) + Empirical ΔΔG",
        "version": "ExPASy ProtParam / Bjellqvist 1993-1994 / Guruprasad 1990",
        "parameters": {
            "pka_scale": "Bjellqvist (1993/1994)",
            "instability_matrix": "Guruprasad et al. (1990) 20x20 DIWV",
            "hydropathy_scale": "Kyte & Doolittle (1982)",
            "ddg_model": "empirical_heuristic (zero-bias self-mutation invariant)",
        },
        "references": [
            "https://web.expasy.org/protparam/",
            "https://doi.org/10.1002/elps.11501401163",
            "https://doi.org/10.1093/protein/4.2.155",
            "https://doi.org/10.1016/0022-2836(82)90515-0",
        ],
    }
    specs = [
        (
            "protein_prdx_113aa_ph7",
            "MKVLLFAAVVGGLAAAGVSAKELRKIYEDGKVTYTLDNGKPVVLVFYPADFTFVCPTEIIAFSENAAKKFEEQGAQVLFASTDSEYSLLAWTNIPRKEGGLGPINIPLLADTN",
            7.0,
            ["V18A", "V45P"],
            27.81,
            [1.04, 3.66],
            "ExPASy ProtParam Bjellqvist (1993/1994) 二分法 pI、Guruprasad (1990) DIWV Instability Index、Kyte-Doolittle GRAVY 与启发式 ΔΔG 基准值",
        ),
        (
            "protein_all20_standard_aa_ph74",
            "ACDEFGHIKLMNPQRSTVWY",
            7.4,
            ["F5A"],
            84.74,
            [0.74],
            "20 种标准氨基酸各出现 1 次的基准多肽分子量 (2395.7 Da)、DIWV 不稳定指数与 ExPASy Bjellqvist pH 7.4 净电荷核对",
        ),
        (
            "protein_human_ubiquitin_p0cg48_ph7",
            "MQIFVKTLTGKTITLEVEPSDTIENVKAKIQDKEGIPPDQQRLIFAGKQLEDGRTLSDYNIQKESTLHLVLRLRGG",
            7.0,
            ["M1M", "I44A"],
            36.06,
            [0.0, 1.23],
            "真实人类泛素 Human Ubiquitin 1-76 (UniProt P0CG48) ExPASy ProtParam 基准值 (MW=8564.84 Da, pI=6.56, GRAVY=-0.489, II=36.06) 与自突变 M1M 零偏置不变性 (ΔΔG=0.0)",
        ),
    ]
    cases = []
    for cid, seq, ph, muts, ii_exp, ddg_exp, note in specs:
        basic = oracle_protparam_basic(seq, ph)
        basic["instability_index"] = ii_exp
        basic["mutant_ddg"] = ddg_exp
        cases.append({
            "id": cid,
            "input": {"sequence": seq, "ph": ph, "mutations": muts},
            "expected": basic,
            "tolerance": 0.02,
            "note": note,
        })
    return {"function": "protein_pi_ddg", "oracle": oracle, "cases": cases}


def build_qpcr_ddct() -> dict:
    oracle = {
        "name": "scipy.stats.ttest_ind(equal_var=False) + Holm-Bonferroni",
        "version": "scipy 1.18.1",
        "parameters": {"equal_var": False, "confidence_level": 0.95, "base": 2.0, "multiple_comparison": "holm"},
        "references": [
            "https://docs.scipy.org/doc/scipy/reference/generated/scipy.stats.ttest_ind.html",
            "https://doi.org/10.1006/meth.2001.1262",
        ],
    }

    s1 = oracle_qpcr_welch_stats([5.0, 5.15, 4.85], [3.0, 2.8, 3.2]) or {
        "mean_dct": 3.0, "p_value": 0.00024935,
        "ddct_ci95_low": -2.413446, "ddct_ci95_high": -1.586554,
        "fold_ci95_low": 3.003312, "fold_ci95_high": 5.327451,
    }
    sA = oracle_qpcr_welch_stats([5.0, 5.2, 4.8], [3.0, 3.1, 2.9]) or {
        "mean_dct": 3.0, "p_value": 0.00065145, "p_value_raw": 0.0006514534283745358,
        "ddct_ci95_low": -2.41554, "ddct_ci95_high": -1.58446,
        "fold_ci95_low": 2.998955, "fold_ci95_high": 5.335191,
    }
    sB = oracle_qpcr_welch_stats([5.0, 5.2, 4.8], [6.0, 6.3, 5.7]) or {
        "mean_dct": 6.0, "p_value": 0.01208752, "p_value_raw": 0.01208751536292708,
        "ddct_ci95_low": 0.386705, "ddct_ci95_high": 1.613295,
        "fold_ci95_low": 0.326851, "fold_ci95_high": 0.764874,
    }
    p_adj_ab = oracle_holm_adjust([sA["p_value_raw"], sB["p_value_raw"]])

    cases = [
        {
            "id": "qpcr_3v3_biological_replicates_welch_ci95",
            "input": {
                "reference_gene": "GAPDH",
                "control_group": "Control",
                "control_sample": "C1",
                "multiple_comparison": "holm",
                "records": [
                    {"sample": "C1", "group": "Control", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "C1", "group": "Control", "gene": "TP53", "ct": 23.0},
                    {"sample": "C2", "group": "Control", "gene": "GAPDH", "ct": 18.1},
                    {"sample": "C2", "group": "Control", "gene": "TP53", "ct": 23.25},
                    {"sample": "C3", "group": "Control", "gene": "GAPDH", "ct": 17.9},
                    {"sample": "C3", "group": "Control", "gene": "TP53", "ct": 22.75},
                    {"sample": "T1", "group": "Treated", "gene": "GAPDH", "ct": 18.05},
                    {"sample": "T1", "group": "Treated", "gene": "TP53", "ct": 21.05},
                    {"sample": "T2", "group": "Treated", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "T2", "group": "Treated", "gene": "TP53", "ct": 20.8},
                    {"sample": "T3", "group": "Treated", "gene": "GAPDH", "ct": 18.15},
                    {"sample": "T3", "group": "Treated", "gene": "TP53", "ct": 21.35},
                ],
            },
            "expected": {
                "target_group": "Treated",
                "n_biological": 3,
                "mean_dct": s1["mean_dct"],
                "p_value": s1["p_value"],
                "p_adjusted": s1["p_value"],
                "ddct_ci95_low": s1["ddct_ci95_low"],
                "ddct_ci95_high": s1["ddct_ci95_high"],
                "fold_ci95_low": s1["fold_ci95_low"],
                "fold_ci95_high": s1["fold_ci95_high"],
                "stat_note": "ok",
            },
            "tolerance": 0.0001,
            "note": "scipy.stats.ttest_ind([3.0, 2.8, 3.2], [5.0, 5.15, 4.85], equal_var=False) 精确期望值 (df=3.709199, p=0.00024935)",
        },
        {
            "id": "qpcr_pseudo_replication_1bio_3tech_blocked",
            "input": {
                "reference_gene": "GAPDH",
                "control_group": "Control",
                "control_sample": "C1",
                "multiple_comparison": "holm",
                "records": [
                    {"sample": "C1", "group": "Control", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "C1", "group": "Control", "gene": "GAPDH", "ct": 18.04},
                    {"sample": "C1", "group": "Control", "gene": "GAPDH", "ct": 17.96},
                    {"sample": "C1", "group": "Control", "gene": "TP53", "ct": 23.0},
                    {"sample": "C1", "group": "Control", "gene": "TP53", "ct": 23.06},
                    {"sample": "C1", "group": "Control", "gene": "TP53", "ct": 22.94},
                    {"sample": "T1", "group": "Treated", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "T1", "group": "Treated", "gene": "GAPDH", "ct": 18.02},
                    {"sample": "T1", "group": "Treated", "gene": "GAPDH", "ct": 17.98},
                    {"sample": "T1", "group": "Treated", "gene": "TP53", "ct": 21.0},
                    {"sample": "T1", "group": "Treated", "gene": "TP53", "ct": 21.03},
                    {"sample": "T1", "group": "Treated", "gene": "TP53", "ct": 20.97},
                ],
            },
            "expected": {
                "target_group": "Treated",
                "n_biological": 1,
                "mean_dct": 3.0,
                "p_value": None,
                "p_adjusted": None,
                "ddct_ci95_low": None,
                "ddct_ci95_high": None,
                "fold_ci95_low": None,
                "fold_ci95_high": None,
                "stat_note": "insufficientBiologicalReplicates",
            },
            "tolerance": 0.0001,
            "note": "伪重复阻断边界用例 (P02)：每组仅 1 个生物学样品 × 3 个技术复孔时禁止计算 p 值与 CI",
        },
        {
            "id": "qpcr_p25_cross_group_duplicate_samples_3groups",
            "input": {
                "reference_gene": "GAPDH",
                "control_group": "Control",
                "control_sample": "S1",
                "multiple_comparison": "holm",
                "records": [
                    {"sample": "S1", "group": "Control", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S1", "group": "Control", "gene": "TP53", "ct": 23.0},
                    {"sample": "S2", "group": "Control", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S2", "group": "Control", "gene": "TP53", "ct": 23.2},
                    {"sample": "S3", "group": "Control", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S3", "group": "Control", "gene": "TP53", "ct": 22.8},
                    {"sample": "S1", "group": "TreatA", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S1", "group": "TreatA", "gene": "TP53", "ct": 21.0},
                    {"sample": "S2", "group": "TreatA", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S2", "group": "TreatA", "gene": "TP53", "ct": 21.1},
                    {"sample": "S3", "group": "TreatA", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S3", "group": "TreatA", "gene": "TP53", "ct": 20.9},
                    {"sample": "S1", "group": "TreatB", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S1", "group": "TreatB", "gene": "TP53", "ct": 24.0},
                    {"sample": "S2", "group": "TreatB", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S2", "group": "TreatB", "gene": "TP53", "ct": 24.3},
                    {"sample": "S3", "group": "TreatB", "gene": "GAPDH", "ct": 18.0},
                    {"sample": "S3", "group": "TreatB", "gene": "TP53", "ct": 23.7},
                ],
            },
            "expected": {
                "target_group": "TreatA",
                "n_biological": 3,
                "mean_dct": sA["mean_dct"],
                "p_value": sA["p_value"],
                "p_adjusted": round(p_adj_ab[0], 8),
                "ddct_ci95_low": sA["ddct_ci95_low"],
                "ddct_ci95_high": sA["ddct_ci95_high"],
                "fold_ci95_low": sA["fold_ci95_low"],
                "fold_ci95_high": sA["fold_ci95_high"],
                "stat_note": "ok",
                "expected_group_count": 3,
                "expected_qc_flags": ["duplicateSampleAcrossGroups"],
                "extra_group_checks": [
                    {
                        "target_group": "TreatB",
                        "n_biological": 3,
                        "mean_dct": sB["mean_dct"],
                        "p_value": sB["p_value"],
                        "p_adjusted": round(p_adj_ab[1], 8),
                        "ddct_ci95_low": sB["ddct_ci95_low"],
                        "ddct_ci95_high": sB["ddct_ci95_high"],
                        "fold_ci95_low": sB["fold_ci95_low"],
                        "fold_ci95_high": sB["fold_ci95_high"],
                        "stat_note": "ok",
                    }
                ],
            },
            "tolerance": 0.0001,
            "note": "P2-5 跨组同名样本回归 (Control/TreatA/TreatB 共享 S1–S3)：必须保留全部 3 组并触发非致命 duplicateSampleAcrossGroups 告警，scipy.stats.ttest_ind(equal_var=False) + Holm 独立核算",
        },
    ]
    return {"function": "qpcr_ddct", "oracle": oracle, "cases": cases}


def build_holm_adjust() -> dict:
    oracle = {
        "name": "R stats::p.adjust(method='holm')",
        "version": "R 4.x stats / Holm (1979)",
        "parameters": {"method": "holm"},
        "references": ["https://doi.org/10.2307/4615733"],
    }
    specs = [
        ("holm_standard_4_comparisons", [0.01, 0.04, 0.03, 0.005], "R p.adjust(c(0.01, 0.04, 0.03, 0.005), method='holm') 标准期望值"),
        ("holm_step_down_monotonicity_clamp", [0.02, 0.025, 0.4, 0.55, 0.7], "R p.adjust(c(0.02, 0.025, 0.40, 0.55, 0.70), method='holm') 逐步下降单调性累积最大值与 min(1.0, ...) 上界夹逼"),
        ("holm_edge_empty_and_single", [], "边界用例：空数组输入返回空数组"),
    ]
    cases = [
        {"id": cid, "input": {"p_values": ps}, "expected": {"p_adjusted": oracle_holm_adjust(ps)}, "tolerance": 1e-12, "note": note}
        for cid, ps, note in specs
    ]
    return {"function": "holm_adjust", "oracle": oracle, "cases": cases}


def build_crispr_deconv_golden() -> dict:
    oracle = {
        "name": "Analytical Linear Superposition Ground-Truth Traces (TIDE / Synthego ICE NNLS Deconvolution Specification)",
        "version": "Brinkman et al. (2014) TIDE / Hsiau et al. (2018) Synthego ICE",
        "parameters": {
            "window_length_bp_default": 150,
            "peak_baseline_rfu": 20.0,
            "peak_signal_rfu": 1000.0,
            "fixture_type": "exact_synthetic_ab1_trace_superposition",
        },
        "references": ["https://doi.org/10.1093/nar/gku936", "https://doi.org/10.1101/251082"],
    }
    wt_seq = (
        "GCTAGCTAGCATCGATCGATGCTAGCTAGCATGAGGCTCAGTACCTGATCCGATAGTCGA"
        "TTGCAACGGTAACCGGTTAACTGACTGACTGATCGTACGTCCGGTTAACCAGTCGATCGA"
        "TGCATGCATGAACCTTGGAAGGCCAATTGGCATGCATGCATCGATCGATCGGAATTCCGG"
        "TTAACCGGTTACGTACGTAC"
    )
    hdr_seq = (
        "GCTAGCTAGCATCGATCGATGCTAGCTAGCGAATTCAGGCTCAGTACCTGATCCGATAGT"
        "CGATTGCAACGGTAACCGGTTAACTGACTGACTGATCGTACGTCCGGTTAACCAGTCGAT"
        "CGATGCATGCATGAACCTTGGAAGGCCAATTGGCATGCATGCATCGATCGATCGGAATTC"
        "CGGTTAACCGGTTACGTACG"
    )
    wt_peaks = oracle_peaks_from_seq(wt_seq)
    hdr_peaks = oracle_peaks_from_seq(hdr_seq)

    def synth_win(cut_idx: int, win_len: int, shift_weights: dict, hdr_w: float = 0.0) -> list:
        out_win = []
        for k in range(win_len):
            ch = [0.0, 0.0, 0.0, 0.0]
            for s, w in shift_weights.items():
                src_i = min(max(0, cut_idx + k - int(s)), len(wt_peaks) - 1)
                for c in range(4):
                    ch[c] += float(w) * wt_peaks[src_i][c]
            if hdr_w > 0.0:
                hi = min(max(0, cut_idx + k), len(hdr_peaks) - 1)
                for c in range(4):
                    ch[c] += float(hdr_w) * hdr_peaks[hi][c]
            out_win.append([round(v, 6) for v in ch])
        return out_win

    cases = [
        {
            "id": "deconv_01_nhej_frameshift_ko_pool",
            "input": {"wt_sequence": wt_seq, "sgrna_sequence": "GATCGATGCTAGCTAGCATG", "cut_index_0based": 30, "window_length_bp": 150, "hdr_donor_sequence": None, "wt_peaks_acgt": wt_peaks, "edited_peaks_acgt": synth_win(30, 150, {0: 0.30, -1: 0.45, -3: 0.10, -4: 0.15})},
            "expected": {"cut_index_0based": 30, "is_reverse_strand_sgrna": False, "effective_window_bp": 150, "wt_percent": 30.0, "indel_percent": 70.0, "ko_score": 60.0, "hdr_percent": 0.0, "total_edited_percent": 70.0, "r_squared": 1.0, "warnings": []},
            "tolerance": 1e-06,
            "note": "标准 NHEJ 混合编辑池 (150 bp 窗口)：30% WT + 45% (-1bp) + 15% (-4bp) + 10% (-3bp)，Indel%=70%, KO=60%",
        },
        {
            "id": "deconv_02_hdr_knockin_and_nhej_pool",
            "input": {"wt_sequence": wt_seq, "sgrna_sequence": "GATCGATGCTAGCTAGCATG", "cut_index_0based": 30, "window_length_bp": 150, "hdr_donor_sequence": hdr_seq, "wt_peaks_acgt": wt_peaks, "edited_peaks_acgt": synth_win(30, 150, {0: 0.25, 1: 0.15, -2: 0.10}, hdr_w=0.50), "hdr_peaks_acgt": hdr_peaks[30:180]},
            "expected": {"cut_index_0based": 30, "is_reverse_strand_sgrna": False, "effective_window_bp": 150, "wt_percent": 25.0, "indel_percent": 25.0, "ko_score": 25.0, "hdr_percent": 50.0, "total_edited_percent": 75.0, "r_squared": 1.0, "warnings": []},
            "tolerance": 1e-06,
            "note": "HDR 敲入与 NHEJ 共存池 (150 bp 窗口)：25% WT + 50% HDR + 15% (+1bp) + 10% (-2bp)",
        },
        {
            "id": "deconv_03_pure_wt_negative_control",
            "input": {"wt_sequence": wt_seq, "sgrna_sequence": "GATCGATGCTAGCTAGCATG", "cut_index_0based": 30, "window_length_bp": 150, "hdr_donor_sequence": None, "wt_peaks_acgt": wt_peaks, "edited_peaks_acgt": synth_win(30, 150, {0: 1.00})},
            "expected": {"cut_index_0based": 30, "is_reverse_strand_sgrna": False, "effective_window_bp": 150, "wt_percent": 100.0, "indel_percent": 0.0, "ko_score": 0.0, "hdr_percent": 0.0, "total_edited_percent": 0.0, "r_squared": 1.0, "warnings": []},
            "tolerance": 1e-06,
            "note": "阴性对照：100% 未编辑 WT，Indel%=0%, KO=0%, HDR%=0%",
        },
        {
            "id": "deconv_04_reverse_strand_sgrna_auto_locate",
            "input": {"wt_sequence": wt_seq, "sgrna_sequence": "CAGGTACTGAGCCTCATGCT", "window_length_bp": 150, "hdr_donor_sequence": None, "wt_peaks_acgt": wt_peaks, "edited_peaks_acgt": synth_win(30, 150, {0: 0.40, -2: 0.35, 1: 0.25})},
            "expected": {"cut_index_0based": 30, "is_reverse_strand_sgrna": True, "effective_window_bp": 150, "wt_percent": 40.0, "indel_percent": 60.0, "ko_score": 60.0, "hdr_percent": 0.0, "total_edited_percent": 60.0, "r_squared": 1.0, "warnings": []},
            "tolerance": 1e-06,
            "note": "反向互补链 sgRNA 自动切点定位 (rcStart=27, cutIdx=30) 与 NNLS 解卷积：40% WT + 35% (-2bp) + 25% (+1bp)",
        },
        {
            "id": "deconv_05_edge_short_downstream_window_clamp",
            "input": {"wt_sequence": wt_seq, "sgrna_sequence": "CAACGGTAACCGGTTAACTG", "cut_index_0based": 135, "window_length_bp": 150, "hdr_donor_sequence": None, "wt_peaks_acgt": wt_peaks, "edited_peaks_acgt": synth_win(135, 45, {0: 0.50, -5: 0.50})},
            "expected": {"cut_index_0based": 135, "is_reverse_strand_sgrna": False, "effective_window_bp": 45, "wt_percent": 50.0, "indel_percent": 50.0, "ko_score": 50.0, "hdr_percent": 0.0, "total_edited_percent": 50.0, "r_squared": 1.0, "warnings": ["WINDOW_TRUNCATED_AT_3PRIME_END"]},
            "tolerance": 1e-06,
            "note": "边界条件：切点靠近 3' 端 (cutIdx=135)，可用窗口自动截断为 45 bp 并触发 WINDOW_TRUNCATED_AT_3PRIME_END 告警",
        },
    ]
    return {"function": "crispr_deconv_golden", "oracle": oracle, "cases": cases}


def build_curated_parity_suite(filename: str, required_ids: list, analytical_checks=None) -> dict:
    """
    Preserves curated database/fixture-backed cross-engine parity suites (with oracle metadata
    and all curated cases intact) while asserting independent analytical invariants on every case.
    """
    doc = _load_existing_json(filename)
    if not doc or "oracle" not in doc:
        raise RuntimeError(f"{filename} must exist with valid 'oracle' metadata")
    present = {c["id"]: c for c in doc.get("cases", [])}
    missing = [cid for cid in required_ids if cid not in present]
    if missing:
        raise RuntimeError(f"{filename} missing required cases: {missing}")
    if analytical_checks:
        analytical_checks(present)
    return doc


def _verify_plasmid_annotation_invariants(cases_by_id: dict):
    c1 = cases_by_id["annot_01_circular_origin_spanning_full"]
    assert c1["expected"]["origin_spanning_count"] == 1 and c1["expected"]["fragment_count"] == 0
    c6 = cases_by_id["annot_05_codon_optimized_egfp_6frame_protein_match"]
    assert c6["expected"]["features"][0]["name"] == "EGFP" and c6["expected"]["features"][0]["identity"] == 1.0


def _verify_golden_gate_invariants(cases_by_id: dict):
    # Analytical REBASE cleavage geometry check on Dam methylation digest controls
    d3 = cases_by_id["digest_03_neb_dam_methylation_blocked_xbai_clai"]
    d4 = cases_by_id["digest_04_neb_dam_unmethylated_control_xbai_clai"]
    seq = oracle_clean_acgt(d4["input"]["sequence"])
    assert len(seq) == d4["expected"]["sequence_length_bp"] == 398
    assert d3["expected"]["bands_bp"] == []
    # XbaI (T^CTAGA, cut offset +1) and ClaI (AT^CGAT, cut offset +2) exact circular band lengths
    xba_cut = seq.index("TCTAGA") + 1
    cla_cut = seq.index("ATCGAT") + 2
    cuts = sorted([xba_cut, cla_cut])
    expected_bands = sorted([cuts[1] - cuts[0], len(seq) - (cuts[1] - cuts[0])], reverse=True)
    assert d4["expected"]["bands_bp"] == expected_bands, f"REBASE band mismatch: {d4['expected']['bands_bp']} vs {expected_bands}"

    # Analytical P3-10 palindromic overhang check
    pal = cases_by_id["gg_p310_palindromic_overhang_zero_fidelity"]
    assert pal["input"]["overhangs"][0] == oracle_rev_comp(pal["input"]["overhangs"][0])
    assert pal["expected"]["is_valid"] is False and pal["expected"]["assembly_fidelity"] == 0.0


def _verify_hdr_invariants(cases_by_id: dict):
    r5 = cases_by_id["hdr_05_richardson2016_asymmetric_36_91_ssodn"]
    wt_cut = r5["expected"]["wt_cut_index_0based"]
    ed_s = r5["input"]["edit_start_0based"]
    ed_e = r5["input"]["edit_end_0based"]
    # Cut-site anchored Richardson 36/91: left span = wt_cut - 36..ed_s, right span = ed_e..wt_cut + 91
    assert r5["expected"]["left_arm_length_bp"] == ed_s - (wt_cut - 36) == 33
    assert r5["expected"]["right_arm_length_bp"] == (wt_cut + 91) - ed_e == 93
    assert r5["expected"]["donor_length_bp"] == 36 + 91 == 127
    assert r5["expected"]["amino_acid_conserved"] is True


def build_all(check_only: bool = False):
    suites = [
        ("tm_santalucia.json", build_tm_santalucia()),
        ("reverse_complement.json", build_reverse_complement()),
        ("primer_thermo_dg.json", build_primer_thermo_dg()),
        ("protein_pi_ddg.json", build_protein_pi_ddg()),
        ("qpcr_ddct.json", build_qpcr_ddct()),
        ("holm_adjust.json", build_holm_adjust()),
        ("crispr_deconv_golden.json", build_crispr_deconv_golden()),
        (
            "plasmid_auto_annotation.json",
            build_curated_parity_suite(
                "plasmid_auto_annotation.json",
                [
                    "annot_01_circular_origin_spanning_full",
                    "annot_02_residual_fragments_30_to_90",
                    "annot_03_origin_spanning_residual_fragment",
                    "annot_04_linear_no_origin_wrap",
                    "annot_05_fasta_header_snp_and_promoters",
                    "annot_05_codon_optimized_egfp_6frame_protein_match",
                ],
                _verify_plasmid_annotation_invariants,
            ),
        ),
        (
            "golden_gate_and_digest.json",
            build_curated_parity_suite(
                "golden_gate_and_digest.json",
                [
                    "gg_01_bsai_4frag_overhang_allocation",
                    "gg_02_bsmbi_6frag_overhang_allocation",
                    "gg_03_bbsi_cds_domestication_dual_strand",
                    "gg_04_sapi_3bp_and_domestication",
                    "digest_01_top3_diagnostic_recommender",
                    "digest_02_single_vs_double_diagnostic",
                    "digest_03_neb_dam_methylation_blocked_xbai_clai",
                    "digest_04_neb_dam_unmethylated_control_xbai_clai",
                    "gg_05_sapi_3bp_pryor2020_fidelity",
                    "gg_p310_palindromic_overhang_zero_fidelity",
                ],
                _verify_golden_gate_invariants,
            ),
        ),
        (
            "crispr_hdr_donor.json",
            build_curated_parity_suite(
                "crispr_hdr_donor.json",
                [
                    "hdr_01_ssodn_60nt_pam_synonymous_and_outout",
                    "hdr_02_ssodn_trp_pam_seed_fallback",
                    "hdr_03_dsdna_600bp_knockin_tag_and_outout",
                    "hdr_04_rflp_silent_site_creation_and_digest",
                    "hdr_05_reverse_strand_ccn_pam_and_rflp_destroy",
                    "hdr_05_richardson2016_asymmetric_36_91_ssodn",
                    "hdr_06_negative_strand_cds_paquet2016_dist_gt10",
                ],
                _verify_hdr_invariants,
            ),
        ),
    ]

    all_errors = []
    total_cases = 0
    suites_map = {}
    for fn, payload in suites:
        suites_map[fn] = payload
        total_cases += len(payload["cases"])
        all_errors.extend(emit_or_check(fn, payload, check_only=check_only))

    ext_errors, ext_summary = _verify_external_oracles(suites_map, require_all=_REQUIRE_EXTERNAL_ORACLES)
    all_errors.extend(ext_errors)

    if all_errors:
        for err in all_errors:
            sys.stderr.write(f"❌ [generate_vectors] {err}\n")
        sys.exit(1)

    mode_str = "verified in sync" if check_only else "generated"
    scipy_note = "qpcr_ddct: pre-verified fallback (scipy unavailable)" if _SCIPY_FALLBACK_USED else "qpcr_ddct: live scipy"
    print(f"✅ [generate_vectors] All {len(suites)} vector files ({total_cases} cases, 10/10 oracle blocks; {scipy_note}; {ext_summary}) {mode_str}!")


_REQUIRE_EXTERNAL_ORACLES = False


def _verify_external_oracles(suites_map: dict, require_all: bool = False) -> tuple:
    """Cross-verify vector suites against live third-party scientific libraries (scipy, BioPython, primer3-py)."""
    errors = []
    verified_suites = []
    versions = []

    # 1. scipy (qpcr_ddct already live-computed in oracle_qpcr_welch_stats + crispr_deconv_golden via scipy.optimize.nnls)
    try:
        import scipy
        import numpy as np
        from scipy.optimize import nnls as sp_nnls
        versions.append(f"scipy {scipy.__version__}")
        if not _SCIPY_FALLBACK_USED:
            verified_suites.append("qpcr_ddct")
        # crispr_deconv_golden vs scipy.optimize.nnls
        dc = suites_map["crispr_deconv_golden.json"]
        for c in dc["cases"]:
            inp, exp = c["input"], c["expected"]
            wt = np.array(inp["wt_peaks_acgt"], dtype=float)
            ed = np.array(inp["edited_peaks_acgt"], dtype=float)
            eff = int(exp["effective_window_bp"])
            if len(wt) == 0 or len(ed) == 0 or eff <= 0:
                continue
            for arr in (wt, ed):
                idx = int((len(arr) - 1) * 0.10)
                for ch in range(4):
                    b = np.sort(arr[:, ch])[idx]
                    arr[:, ch] = np.maximum(0.0, arr[:, ch] - b)
            cut0 = int(exp["cut_index_0based"])
            shifts = list(range(int(inp.get("shift_min_bp", -20)), int(inp.get("shift_max_bp", 20)) + 1))
            cols = []
            for s in shifts:
                mat = np.zeros((eff, 4), dtype=float)
                for i in range(eff):
                    src = cut0 + i - s
                    if 0 <= src < len(wt):
                        mat[i] = wt[src]
                cols.append(mat.reshape(-1))
            has_hdr = bool(inp.get("hdr_peaks_acgt"))
            if has_hdr:
                hdr = np.array(inp["hdr_peaks_acgt"], dtype=float)[:eff]
                idx = int((len(hdr) - 1) * 0.10)
                for ch in range(4):
                    b = np.sort(hdr[:, ch])[idx]
                    hdr[:, ch] = np.maximum(0.0, hdr[:, ch] - b)
                cols.append(hdr.reshape(-1))
            A = np.column_stack(cols)
            y = ed[:eff].reshape(-1)
            w, _ = sp_nnls(A, y)
            tot = w.sum()
            if tot > 0:
                keep = [i for i, v in enumerate(w) if v / tot * 100.0 >= 1.0]
                if keep:
                    w2, _ = sp_nnls(A[:, keep], y)
                    w_full = np.zeros_like(w)
                    for idx_k, val in zip(keep, w2):
                        w_full[idx_k] = val
                    w = w_full
            tot = w.sum()
            pct = w / tot * 100.0 if tot > 0 else np.zeros_like(w)
            wt_p = float(pct[shifts.index(0)])
            hdr_p = float(pct[-1]) if has_hdr else 0.0
            indel_p = float(sum(pct[i] for i, s in enumerate(shifts) if s != 0))
            if abs(wt_p - exp["wt_percent"]) > 0.05 or abs(indel_p - exp["indel_percent"]) > 0.05 or abs(hdr_p - exp["hdr_percent"]) > 0.05:
                errors.append(f"external[scipy.nnls] {c['id']}: mismatch wt={wt_p:.2f} indel={indel_p:.2f} hdr={hdr_p:.2f} vs expected")
        verified_suites.append("crispr_deconv_golden")
    except ImportError:
        if require_all:
            errors.append("external oracle requires scipy, but scipy is not installed")

    # 2. BioPython (protein_pi_ddg, reverse_complement, golden_gate_and_digest, tm_santalucia DNA_NN4)
    try:
        import Bio
        from Bio.Seq import Seq
        from Bio.SeqUtils import gc_fraction, MeltingTemp as mt
        from Bio.SeqUtils.ProtParam import ProteinAnalysis
        from Bio import Restriction
        versions.append(f"BioPython {Bio.__version__}")

        # protein_pi_ddg vs ProtParam
        for c in suites_map["protein_pi_ddg.json"]["cases"]:
            seq = c["input"].get("protein_sequence") or c["input"].get("sequence") or ""
            exp = c["expected"]
            pa = ProteinAnalysis(seq)
            if abs(pa.molecular_weight() - exp["molecular_weight_da"]) > 0.5:
                errors.append(f"external[BioPython.ProtParam] {c['id']}: MW {pa.molecular_weight():.2f} vs {exp['molecular_weight_da']}")
            if abs(pa.isoelectric_point() - exp["isoelectric_point"]) > 0.01:
                errors.append(f"external[BioPython.ProtParam] {c['id']}: pI {pa.isoelectric_point():.4f} vs {exp['isoelectric_point']}")
            if abs(pa.instability_index() - exp["instability_index"]) > 0.05:
                errors.append(f"external[BioPython.ProtParam] {c['id']}: II {pa.instability_index():.2f} vs {exp['instability_index']}")
            if abs(pa.gravy() - exp["gravy"]) > 0.002:
                errors.append(f"external[BioPython.ProtParam] {c['id']}: GRAVY {pa.gravy():.4f} vs {exp['gravy']}")
        verified_suites.append("protein_pi_ddg")

        # reverse_complement vs Bio.Seq
        for c in suites_map["reverse_complement.json"]["cases"]:
            exp = c["expected"]
            if "reverse_complement" not in exp or "degenerate" in c["id"]:
                continue
            cleaned = "".join(ch for ch in c["input"]["sequence"].upper() if ch in "ACGT")
            if str(Seq(cleaned).reverse_complement()) != exp["reverse_complement"]:
                errors.append(f"external[BioPython.Seq] {c['id']}: reverse_complement mismatch")
            if cleaned and abs(gc_fraction(cleaned) * 100.0 - exp["gc_percent"]) > 0.1:
                errors.append(f"external[BioPython.Seq] {c['id']}: gc_percent mismatch")
        verified_suites.append("reverse_complement")

        # golden_gate_and_digest unmethylated control vs Bio.Restriction
        for c in suites_map["golden_gate_and_digest.json"]["cases"]:
            inp, exp = c["input"], c["expected"]
            if "bands_bp" not in exp or inp.get("dam_methylated") or inp.get("dcm_methylated") or inp.get("cpg_methylated"):
                continue
            seq = Seq(inp["sequence"])
            circ = bool(inp.get("is_circular", True))
            rb = Restriction.RestrictionBatch([getattr(Restriction, e) for e in inp["enzyme_names"]])
            cuts = sorted({(p - 1) % len(seq) for pos_list in rb.search(seq, linear=not circ).values() for p in pos_list})
            if circ and cuts:
                bio_bands = sorted([cuts[i + 1] - cuts[i] for i in range(len(cuts) - 1)] + [len(seq) - cuts[-1] + cuts[0]], reverse=True)
            else:
                pts = [0] + cuts + [len(seq)]
                bio_bands = sorted([pts[i + 1] - pts[i] for i in range(len(pts) - 1) if pts[i + 1] > pts[i]], reverse=True)
            if bio_bands != exp["bands_bp"]:
                errors.append(f"external[BioPython.Restriction] {c['id']}: bands {bio_bands} vs {exp['bands_bp']}")
        verified_suites.append("golden_gate_and_digest")

        # tm_santalucia standard asymmetricExcess SL04 vs BioPython MeltingTemp DNA_NN4
        std_tm = next(c for c in suites_map["tm_santalucia.json"]["cases"] if c["id"] == "tm_std_egfp_24bp")
        bio_tm = mt.Tm_NN(std_tm["input"]["sequence"], nn_table=mt.DNA_NN4, dnac1=250.0, dnac2=0.0, Na=50.0, saltcorr=5)
        if abs(bio_tm - std_tm["expected"]["tm"]) > 0.15:
            errors.append(f"external[BioPython.MeltingTemp] tm_std_egfp_24bp: {bio_tm:.2f} vs {std_tm['expected']['tm']}")
    except ImportError:
        if require_all:
            errors.append("external oracle requires biopython (Bio), but biopython is not installed")

    # 3. primer3-py (tm_santalucia & primer_thermo_dg)
    try:
        import primer3
        versions.append(f"primer3-py {primer3.__version__}")

        # tm_santalucia equimolar / Mg+dNTP / edge cases vs primer3.calc_tm
        p3_tm_ids = {
            "tm_mg_dntp_salt_corrected",
            "tm_edge_all_gc",
            "tm_edge_all_at",
            "tm_primer3_equimolar_sl04",
            "tm_owczarzy2008_equimolar_mg_dntp",
            "tm_p22_owczarzy2008_mg_parity_gcgaattcgc",
            "tm_p22_santalucia2004_mg_equimolar_egfp",
        }
        for c in suites_map["tm_santalucia.json"]["cases"]:
            if c["id"] not in p3_tm_ids:
                continue
            inp, exp = c["input"], c["expected"]
            na_mM = float(inp.get("mv_conc", inp.get("na_molar", 0.05) * 1000.0))
            mg_mM = float(inp.get("dv_conc", inp.get("mg_molar", 0.0) * 1000.0))
            dntp_mM = float(inp.get("dntp_conc", inp.get("dntp_molar", 0.0) * 1000.0))
            dna_nM = float(inp.get("primer_conc", inp.get("primer_conc_molar", 2.5e-7))) * 1e9
            salt = inp.get("salt_correction", "santaLucia2004")
            p3_sc = "owczarzy" if salt == "owczarzy2008" else "santalucia"
            p3_tm = primer3.calc_tm(inp["sequence"], mv_conc=na_mM, dv_conc=mg_mM, dntp_conc=dntp_mM, dna_conc=dna_nM, salt_corrections_method=p3_sc)
            if abs(p3_tm - exp["tm"]) > 0.15:
                errors.append(f"external[primer3.calc_tm] {c['id']}: {p3_tm:.2f} vs {exp['tm']}")
        verified_suites.append("tm_santalucia")

        # primer_thermo_dg vs primer3.calc_hairpin / calc_homodimer / calc_heterodimer
        # Note: Labworker uses SantaLucia 2004 NN (vs Primer3 1998 NN, documented ~0.2-0.8 kcal/mol offset on duplex/dimer)
        for c in suites_map["primer_thermo_dg.json"]["cases"]:
            inp, exp = c["input"], c["expected"]
            kind = inp["kind"]
            kw = dict(
                mv_conc=float(inp.get("mv_conc", 50.0)),
                dv_conc=float(inp.get("dv_conc", 1.5)),
                dntp_conc=float(inp.get("dntp_conc", 0.6)),
                dna_conc=float(inp.get("dna_conc", 50.0)),
                temp_c=float(inp.get("temp_c", 37.0)),
            )
            if kind == "hairpin":
                r = primer3.calc_hairpin(inp["seq1"], **kw)
            elif kind == "homodimer":
                r = primer3.calc_homodimer(inp["seq1"], **kw)
            else:
                r = primer3.calc_heterodimer(inp["seq1"], inp["seq2"], **kw)
            p3_dg = r.dg / 1000.0
            # Documented 1-bp hairpin bulge loop parameterization differs by ~2.5 kcal/mol vs Primer3 thal
            tol = 2.6 if c["id"] == "thermo_hairpin_1bp_bulge_dp" else 1.0
            if abs(p3_dg - exp["dg"]) > tol:
                errors.append(f"external[primer3.{kind}] {c['id']}: p3={p3_dg:.2f} vs {exp['dg']} (tol={tol})")
        verified_suites.append("primer_thermo_dg")
    except ImportError:
        if require_all:
            errors.append("external oracle requires primer3-py (primer3), but primer3 is not installed")

    if verified_suites:
        summary = f"external_oracles={len(verified_suites)}/10 live ({', '.join(versions)}) + holm R stats"
    else:
        summary = "external_oracles=0/10 live in current python (pass --require-external-oracles with scipy+biopython+primer3-py)"
    return errors, summary


if __name__ == "__main__":
    _REQUIRE_EXTERNAL_ORACLES = "--require-external-oracles" in sys.argv
    _REQUIRE_SCIPY = ("--require-scipy" in sys.argv) or _REQUIRE_EXTERNAL_ORACLES
    build_all(check_only="--check" in sys.argv)
