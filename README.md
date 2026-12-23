<div align="center">

<img src="labworker/Sources/CloneStudioCore/Resources/AppIcon_1024.png" width="116" alt="Labworker App Icon" />

# Labworker

**Native macOS Full-Stack Workbench for Molecular Biology & Wet-Lab Research**  
*Homologous Cloning & Primer Design · Circular Plasmid & Dual-Strand Maps · Sanger Chromatograms · 16-bit WB / Gel / qPCR Quantification · 3D Protein Pockets & AI MCP Integration*

**English** (Current) &nbsp;|&nbsp; [**简体中文 (`README_ZH.md`)**](README_ZH.md)

[![Version](https://img.shields.io/badge/Release-v20261216-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/xin67/Labworker/releases/tag/v20261216)
[![macOS](https://img.shields.io/badge/macOS-26.0%2B%20Tahoe%20%7C%20Liquid%20Glass-1D1D1F?style=for-the-badge)](https://github.com/xin67/Labworker/releases/tag/v20261216)
[![Swift](https://img.shields.io/badge/Swift-6.2%2B%20%7C%20Zero%203rd--Party%20Deps-F05138?style=for-the-badge&logo=swift&logoColor=white)](#-architecture--collaborative-workflow)
[![MCP](https://img.shields.io/badge/MCP%20Tools-23%20Ready-30D158?style=for-the-badge)](#-ai-agent-integration-mcp)
[![License](https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-D93F0B?style=for-the-badge)](LICENSE)
[![Commercial Use](https://img.shields.io/badge/Commercial%20Use-Prohibited-E5484D?style=for-the-badge)](#-license--non-commercial-use-only)

[⬇️ Download Latest DMG (`v20261216`)](https://github.com/xin67/Labworker/releases/tag/v20261216) &nbsp;·&nbsp; [🆕 What's New in v20261216](#-whats-new-in-v20261216) &nbsp;·&nbsp; [📸 UI Gallery](#-live-ui--core-capabilities) &nbsp;·&nbsp; [🧩 18 Modules](#-18-full-stack-workbench-modules) &nbsp;·&nbsp; [🤖 MCP Integration](#-ai-agent-integration-mcp) &nbsp;·&nbsp; [🔧 Install & Build](#-installation--building-from-source) &nbsp;·&nbsp; [🙏 Acknowledgments](#-acknowledgments--references) &nbsp;·&nbsp; [📄 Non-Commercial License](#-license--non-commercial-use-only)

<br/>

<img src="docs/images/01-single-clone-map.png" width="100%" alt="Labworker Single-Fragment Seamless Cloning & Circular Plasmid Map" />

<sub>▲ Single-Fragment Seamless Cloning workbench with synchronized dual-view preview: 15–25 bp homologous recombination primer design &amp; live 3n reading-frame validation on the left, coupled with an OVE-inspired concentric circular plasmid map and dual-strand DNA/amino-acid sequence canvas on the right (built-in public demo data).</sub>

</div>

---

> [!WARNING]
> **Non-Commercial Only**: This project is licensed under the [**PolyForm Noncommercial License 1.0.0**](LICENSE) (SPDX: `PolyForm-Noncommercial-1.0.0`). **Personal study, academic research, and non-profit educational use are permitted; any commercial use is strictly prohibited.** For commercial licensing inquiries, please contact the maintainers via [GitHub Issues](https://github.com/xin67/Labworker/issues).

> [!NOTE]
> **Platform Support Policy**: **`v20261216` (commit `f0fdfc2`) is the final release supporting `macOS 14 (Sonoma)` and `macOS 15 (Sequoia)`.** All subsequent iterations on `main` target **`macOS 26.0 (Tahoe)` and later** exclusively with native Liquid Glass and Swift 6.2+.

## ✨ Why Labworker?

- **🎨 Native macOS 26.0+ (Tahoe) Experience with Pure Liquid Glass**: Built in pure SwiftUI + AppKit (Swift 6.2+) exclusively for `macOS 26.0 (Tahoe)` and later—delivering native Liquid Glass refraction, unified toolbar chrome, and Icon Composer dynamic icons without legacy fallback overhead. Drag-and-drop or double-click `.dna`, `.ab1`, `.tif`, or `.pdb` files directly from Finder to jump straight into the corresponding module.
- **⚡️ Zero 3rd-Party Swift Dependencies · Offline Hardware Acceleration**: Runs 100% locally atop Apple `Accelerate/vDSP`, `SQLite3`, and native computational engines—**your experimental sequences and raw images never leave your Mac**.
- **🔬 Transparent Wet-Lab Thermodynamics & Biostatistics**: Implements SantaLucia & Hicks (2004) nearest-neighbor $T_m$ (selectable `asymmetricExcess` SnapGene/PCR default vs `equimolar` $C_T/4$ Primer3 convention, and SantaLucia 2004 vs Owczarzy 2008 salt correction), self-contained SantaLucia 2004 Zuker–Stiegler secondary-structure $\Delta G$ DP, Rolling-Ball background subtraction, Welch's *t*-test, and Holm–Bonferroni multiple-comparison adjustment.
- **🤖 Built-In AI Agent MCP Co-Pilot**: Bundles `clonestudio_mcp_server.py` (**23** structured tools) for out-of-the-box integration with Claude Desktop, Cursor, Windsurf, Antigravity, and Codex CLI, complete with bidirectional GUI canvas synchronization.

---

## 🆕 What's New in v20261216 (Final macOS 14–15 Release)

- **🪟 Native macOS Shell, Apple HIG Controls & Native Liquid Glass**: Migrated the main window shell to native `NavigationSplitView` + `.windowToolbarStyle(.unified)` with a collapsible `List(selection:)` sidebar, native shortcuts (`⌃⌘S` toggle sidebar, `⌘F` focus module search), and macOS 26+ `scrollEdgeEffectStyle` blur; standardized destructive confirmation dialogs, `StudioEmptyStateView` placeholders, VoiceOver accessibility labels, unified `StudioRadius` corner tokens, and **2,640** academic bilingual terms in `en_translations.json`.
- **🎨 Native macOS 26+ Icon Composer (`Assets.car`) Light & Dark Dynamic App Icon**: Added a precompiled Icon Composer `.icon` Asset Catalog (`labworker/Resources/Precompiled/Assets.car`) compiled via GitHub Actions `macos-26` Xcode 26+ `actool` with native Light (`Aqua`) and Dark (`DarkAqua`) `IconImageStack` layers (`v20261216` / `f0fdfc2` was the final build retaining `macOS 14/15` compatibility; subsequent `main` builds are slimmed and target `macOS 26.0+` exclusively).
- **⚡️ SwiftUI Rendering & Lookup Performance Upgrades**: Replaced broad global `AppState` observation on base UI controls with a lightweight `StudioAppearanceSnapshot` Environment value to prevent redraw storms, and introduced thread-safe caches across `PrimerCardThermoCache`, `AnalysisRunIndexStore`, precompiled `L10n` dynamic localization rules, and `PlasmidPoolItem` resistance lookups.

<details>
<summary>📌 View Previous Release Highlights (v20261129 &amp; v20261120)</summary>

#### v20261129
- **Global macOS System Font & Live Bilingual UI (Simplified Chinese / Academic English)**: Unified 100% of UI controls, dual-strand sequence canvases, Sanger alignment grids, and offline HTML reports to the **macOS default system font (`SF Pro`)** and fixed-stride character grids, eliminating narrow-window split-layout overlaps and text clipping. Added live switching between **Simplified Chinese** and **Academic English** in *Settings → Interface Language*.
- **Core Cloning, Enzymatic Methylation & Thermodynamic Rigor (Batches 1–3)**: Pryor et al. (2020) empirical 4-bp/3-bp Golden Gate fidelity matrices (`BsaI-HFv2`/`BsmBI-v2`/`BbsI-HF`/`SapI`, with `Esp3I` approximated via `BsmBI-v2`) & greedy + 1-swap + deterministic simulated-annealing overhang heuristic inspired by NEB DAD; Dam/Dcm/CpG 3-tier methylation-aware diagnostic digests; SantaLucia & Peyret (2001) 48 `DNA_TMM1` terminal mismatches & Watkins & SantaLucia (2005) 36 inosine NN entries; Richardson (2016) 36/91 nt asymmetric ssODN HDR donors; 6-frame protein homology plasmid annotation; Kazusa + curated HEG codon optimization with Turner (2004) 5'-mRNA Zuker–Stiegler hairpin DP; Fritsch–Carlson PCHIP gel calibration.
- **Quantitative Assays, Protein Biophysics & Cross-Engine Validation Gates (Batches 2 & 4)**: 4PL/5PL/IC50/CCK-8 ANOVA bounds, 16-bit WB exposure linearity, qPCR 8-item automated MIQE compliance subset / multi-reference centering / Welch's *t*-test / Holm–Bonferroni, TIDE/ICE-inspired Lawson-Hanson NNLS + sparse-refit CRISPR deconvolution (reporting both raw and $R^2$-scaled editing metrics), IUPAC dihedral & DIWV fixes, `empirical_heuristic` point-mutation $\Delta\Delta G$ screening, and **10 cross-language vector suites (67 cases)** + **10/10 tamper checks** across Swift (**68 tests**) and Python MCP (**23 tools**).

#### v20261120
- **Five Advanced Engines Connected to Desktop GUI & MCP 23 Tools**: Type IIS Golden Gate assembly (`BsaI / BsmBI / BbsI / SapI`), diagnostic restriction digest recommendations, offline plasmid auto-annotation (`1,415` curated canonical features), CRISPR HDR knock-in donor design, and Sanger NNLS CRISPR pool deconvolution.
- **macOS 14.0+ Compatibility & Zero-Cost Distribution**: Lowered deployment target to `macOS 14.0 (Sonoma)`, added self-hosted Homebrew Cask, `install.sh` SHA-256 verification script, and in-DMG Gatekeeper helper.
- **Full-Stack Assays, Whole-Plasmid Verification, Offline Mol\* 3D & Global Order Templates**: 5-host Kazusa codon optimizer, circular Nanopore SV & multi-Sanger contig assembly, GenBank/OpenCloning/SBOL3/full `mmCIF` support, bundled offline Mol\* 3D + local `vina`/`smina`/`gnina`/`boltz` bridge, qPCR `.rdml` + 8-item automated MIQE compliance subset, microplate curve fitting, and IDT/Twist/GenScript/Eurofins/BGI bulk order exports.

</details>

---

## 🎬 Live Interactive Demos & Feature Tour Video

All animations and the walkthrough video below were recorded live on **`Labworker v20261120`** using built-in public demo datasets:

- 🎬 [**HD Feature Tour Video (~78s · 1920×1240 @ 30fps · Subtitled)**](docs/videos/Labworker-Feature-Tour.mp4)

<div align="center">
  <a href="docs/videos/Labworker-Feature-Tour.mp4">
    <img src="docs/images/demo-00-full-overview.gif" width="100%" alt="Labworker Full-Stack Workflow Overview GIF" />
  </a>
  <sub>▲ Live end-to-end Labworker walkthrough (Plasmid Pool → Single-Fragment Cloning → Sanger Verification → CRISPR sgRNA → Western Blot → Gel MW → qPCR → 3D Protein Workbench). Click the preview to watch the full subtitled HD video.</sub>
</div>

<br/>

<table>
  <tr>
    <td width="33.3%" valign="top">
      <a href="docs/images/demo-01-cloning-sanger.gif">
        <img src="docs/images/demo-01-cloning-sanger.gif" width="100%" alt="Plasmid Pool, Seamless Cloning & Sanger Verification GIF" />
      </a>
      <h4>🧬 Plasmid Pool · Cloning · Sanger</h4>
      <p><sub>Feature filtering, OVE circular &amp; dual-strand maps, simulated PCR gels, 4-dye traces &amp; batch boards.</sub></p>
    </td>
    <td width="33.3%" valign="top">
      <a href="docs/images/demo-02-crispr-wb-gel.gif">
        <img src="docs/images/demo-02-crispr-wb-gel.gif" width="100%" alt="CRISPR sgRNA Consensus, 16-bit WB & Virtual Gel GIF" />
      </a>
      <h4>🎯 sgRNA · WB · Virtual Gel</h4>
      <p><sub>VBC/CRISPOR/CHOPCHOP tri-source consensus, Rolling-Ball subtraction &amp; multi-lane virtual gels.</sub></p>
    </td>
    <td width="33.3%" valign="top">
      <a href="docs/images/demo-03-qpcr-protein3d.gif">
        <img src="docs/images/demo-03-qpcr-protein3d.gif" width="100%" alt="qPCR & 3D Protein Vina Docking Box GIF" />
      </a>
      <h4>🧊 qPCR · 3D Protein &amp; Vina Box</h4>
      <p><sub>ΔCt heatmaps, interactive 3D Cα rotation, LIGSITE pockets, Ramachandran plots &amp; empirical-heuristic ΔΔG screening.</sub></p>
    </td>
  </tr>
</table>

---

## 📸 Live UI & Core Capabilities

All screenshots below were captured from **`Labworker v20261120` (macOS light Liquid Glass theme)** running built-in public demonstration datasets:

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/images/02-sanger-verify.png">
        <img src="docs/images/02-sanger-verify.png" width="100%" alt="Sanger Sequencing 4-Dye Chromatogram & Plasmid Alignment" />
      </a>
      <h4>🧬 Sanger Sequencing (<code>.ab1</code>) Chromatograms &amp; Alignment</h4>
      <ul>
        <li>Native binary <code>ABIF</code> parser for 4-channel (<code>A/C/G/T</code>) capillary traces &amp; Phred scores</li>
        <li>Adjustable peak spacing, <code>5'/3'</code> Q20 Mott/window trimming &amp; circular bidirectional alignment</li>
        <li>Automatic SNP, InDel, and heterozygous double-peak alerts with batch clone verification</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <a href="docs/images/03-western-blot.png">
        <img src="docs/images/03-western-blot.png" width="100%" alt="16-bit Western Blot Quantification & Brightfield Overlay" />
      </a>
      <h4>📊 16-bit Western Blot Quantification &amp; Marker Overlay</h4>
      <ul>
        <li>Lossless <code>16-bit / 8-bit TIFF</code> chemiluminescence import with brightfield ladder overlay</li>
        <li>Tunable <code>Rolling-Ball</code> background subtraction, auto lane/band boxes &amp; saturation masking</li>
        <li>Real-time densitometry profiles, housekeeping-gene normalization &amp; statistical significance</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/images/04-protein-workbench.png">
        <img src="docs/images/04-protein-workbench.png" width="100%" alt="3D Protein Backbone Viewport & AutoDock Vina Docking Box" />
      </a>
      <h4>🧊 3D Protein Structure, LIGSITE Pockets &amp; Vina Box</h4>
      <ul>
        <li>Interactive 3D Cα viewer (plus offline Mol* all-atom mode) colored by <code>pLDDT</code>, secondary structure, or pocket</li>
        <li>Computes MW, theoretical $pI$, extinction coefficient $\varepsilon_{280}$, GRAVY &amp; instability index</li>
        <li>7-axis LIGSITE P-S-P geometric pocket scan with 1-click <code>vina_config.txt</code> export &amp; Ramachandran plot</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <a href="docs/images/05-gel-virtual-electrophoresis.png">
        <img src="docs/images/05-gel-virtual-electrophoresis.png" width="100%" alt="Gel MW Regression & Multi-Mode Virtual Electrophoresis" />
      </a>
      <h4>🧫 Gel MW Fitting &amp; Multi-Mode Virtual Electrophoresis</h4>
      <ul>
        <li>Automatic lane detection and monotone PCHIP / $\log_{10}(\text{MW})$ calibration for unknown band sizing</li>
        <li>Overlay simulated restriction digests, diagnostic digest picks, cloning PCR, deletion &amp; mutagenesis lanes (empirical logistic preview heuristic)</li>
        <li>Built-in DNA/protein ladder presets with gel percentage suitability &amp; band resolution scoring</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/images/06-qpcr-analysis.png">
        <img src="docs/images/06-qpcr-analysis.png" width="100%" alt="qPCR Quantification & ΔCt Heatmap Matrix" />
      </a>
      <h4>📈 qPCR Quantification, QC &amp; Welch's <i>t</i>-test Statistics</h4>
      <ul>
        <li><code>2^(-ΔΔCt)</code> relative &amp; standard-curve absolute quantification with geometric multi-reference normalization</li>
        <li>Automated QC flags for high Ct, NTC/no-RT contamination, melt-curve shift &amp; replicate SD &gt; 0.30</li>
        <li><code>ΔCt</code> heatmap matrix with biological-replicate Welch's <i>t</i>-test &amp; Holm–Bonferroni adjustment</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <a href="docs/images/07-sgrna-consensus.png">
        <img src="docs/images/07-sgrna-consensus.png" width="100%" alt="CRISPR sgRNA Design & Multi-Source Online Consensus" />
      </a>
      <h4>🎯 CRISPR sgRNA Design &amp; Multi-Source Online Consensus</h4>
      <ul>
        <li>Fast offline scanning &amp; local sequence-heuristic pre-screening backed by <code>Libraries.sqlite</code> (<code>hg38 / mm39</code>; excludes genome-wide off-target &amp; ML models)</li>
        <li>Embedded concurrent online <strong>VBC-Score + UCSC CRISPOR + CHOPCHOP</strong> lookup with 20-bp consensus boosting</li>
        <li>1-click annealed oligo generation for <code>lentiCRISPRv2</code> (BsmBI) / <code>pX459</code> (BbsI) with live map update</li>
      </ul>
    </td>
  </tr>
</table>

---

## 📐 Architecture & Collaborative Workflow

```mermaid
flowchart LR
    subgraph Input["📂 Multi-Format Data Input (Finder Drag-and-Drop / Open With)"]
        I1[".dna / .gb / .fasta\nPlasmids &amp; Sequences"]
        I2[".ab1 / .abi\nSanger Traces"]
        I3["16-bit .tif / .png\nWB / Gel Images"]
        I4[".pdb / .cif / .csv\nStructures / qPCR"]
    end

    subgraph Core["⚙️ Native Swift Engine Core (CloneStudioCore · Zero 3rd-Party Deps)"]
        C1["Cloning &amp; Primer Engine\nSantaLucia Tm · Hairpin/Dimer ΔG"]
        C2["BioImaging &amp; Trace Engine\nAccelerate/vDSP · Rolling-Ball · ABIF"]
        C3["Structure &amp; Biostats Engine\nLIGSITE Pockets · Welch t · Holm"]
        C4["Offline Libraries.sqlite\nhg38 / mm39 Targets &amp; Enzymes"]
    end

    subgraph Surfaces["🖥️ Dual Interactive &amp; Automation Surfaces"]
        S1["macOS 26+ Native Liquid Glass App\n5 Categories · 18 Modules · Bilingual"]
        S2["Python MCP Server\n23 Automation Tools · Live GUI Sync"]
    end

    subgraph Out["📤 Publication &amp; Wet-Lab Deliverables"]
        O1["Tsingke / Sangon / IDT / Twist Orders (.xlsx/.csv)"]
        O2["SnapGene .dna / GenBank / SBOL3 / Vina"]
        O3["Offline HTML Reports &amp; .rdml / CSV"]
    end

    Input --> Core
    Core --> S1
    Core <--> S2
    S1 --> Out
    S2 --> Out
```

> For engineering architecture details and the Single Source of Truth verification contract, see the internal docs: [`labworker/README.md`](labworker/README.md) · [`labworker/ARCHITECTURE.md`](labworker/ARCHITECTURE.md) · [`labworker/HANDOVER.md`](labworker/HANDOVER.md)

---

## 🧩 18 Full-Stack Workbench Modules

| Category | Modules | Key Capabilities & Supported Formats |
| :--- | :--- | :--- |
| **Molecular Cloning & Plasmids (7)** | `Plasmid Pool` / `Entry Clone` / `Single-Fragment` / `Multi-Fragment` / `Mutagenesis` / `Fragment Deletion` / `Sanger Verify` | `.dna` (SnapGene), `.gb`/`.gbk`, OpenCloning JSON, SBOL3 JSON-LD, `.fasta`/`.fastq`, `.ab1` I/O & **NCBI/Addgene online fetch**; circular OVE & dual-strand maps, **offline auto-annotation (`1,415` features)**, **diagnostic digest picker**, **Type IIS Golden Gate** (NEB DAD-inspired greedy + 1-swap + deterministic SA heuristic; `Esp3I` approximates via `BsmBI-v2`), **TIDE/ICE-inspired Lawson-Hanson NNLS + sparse-refit CRISPR deconvolution** (raw & $R^2$-scaled metrics), and **Nanopore circular SV + multi-Sanger contig assembly** |
| **Gene Editing & Targeting (2)** | `sgRNA Design` / `shRNA Design` | `Libraries.sqlite` (`hg38`/`mm39`) offline sequence-heuristic pre-screen + embedded online consensus (**VBC-Score + UCSC CRISPOR + CHOPCHOP** + **CRISPR HDR knock-in donor & Out-Out PCR**; **Broad GPP Public Portal** TRC shRNA verification) with sticky-end oligo generation |
| **Gel & BioImage Quantification (2)** | `WB Quantification` / `Gel MW Sizing` | Native 16-bit TIFF Rolling-Ball subtraction & statistical bar charts; PCHIP / $\log_{10}(\text{MW})$ sizing + empirical logistic preview virtual electrophoresis (digest, diagnostic digest, cloning, deletion, mutagenesis & custom bands) |
| **Assays & Protein Workbench (5)** | `Plate Designer` / `qPCR Analysis` / `Protein Workbench` / `Bio Calculator` / `Sequence & Tm` | 6–384 edge-avoiding layouts + **plate reader curve fitting (BCA / 4PL–5PL / IC50 / CCK-8 ANOVA)**; 4-instrument qPCR + **`.rdml`** + **8-item automated MIQE compliance subset**; Cα + **offline `Mol*` all-atom 3D + local `vina`/`smina`/`gnina`/`boltz` bridge** + **full `mmCIF`** + **RCSB/AlphaFold fetch** + `empirical_heuristic` $\Delta\Delta G$ screening (not FoldX/Rosetta); 4-in-1 bio calculator; **5-host Kazusa + curated HEG codon optimizer** & SantaLucia 2004 $T_m$ / Zuker–Stiegler $\Delta G$ DP |
| **Synthesis Orders & Settings (2)** | `Order Center` / `Settings` | Export `.xlsx`/`.csv` orders for Tsingke / Sangon / **IDT / Twist / GenScript / Eurofins / BGI** & **custom JSON column mapping**, write primers back to `.dna`, 1-click MCP client setup, live bilingual UI & macOS 26.0+ native Liquid Glass theming |

---

## 🤖 AI Agent Integration (MCP)

`Labworker.app` bundles a ready-to-run `clonestudio_mcp_server.py` (`labworker-mcp`, providing **23** structured wet-lab tools over standard `stdio` JSON-RPC 2.0), compatible with Claude Desktop, Cursor, Windsurf, Antigravity, and Codex CLI.

<details>
<summary><b>View MCP Client Configuration &amp; All 23 Built-In Tools</b></summary>

Add the following entry to your AI client's MCP configuration file (e.g., `mcp_config.json`) after installing `Labworker.app` to `/Applications` (no external Python packages required):

```json
{
  "mcpServers": {
    "labworker-mcp": {
      "command": "/usr/bin/python3",
      "args": [
        "/Applications/Labworker.app/Contents/Resources/clonestudio_mcp_server.py"
      ]
    }
  }
}
```

**23 End-to-End Tools**:
- **Plasmid Pool & Annotation**: `list_plasmid_pool`, `inspect_plasmid`, `add_plasmid_to_pool`, `auto_annotate_sequence`
- **Cloning & Gene Editing**: `design_single_clone_primers`, `design_multi_fragment_primers`, `design_golden_gate_assembly`, `design_mutagenesis_primers`, `design_fragment_deletion_primers`, `calculate_recombination_dosage`, `design_sgrna_primers`, `design_shrna_primers`, `design_hdr_donor`
- **Unit & Solution Calculators**: `convert_nucleic_acid_units`, `convert_protein_and_coding`, `calculate_solution_and_temperature`
- **Sequencing, Protein & Wet-Lab Assays**: `verify_sanger_sequencing`, `deconvolute_crispr_sanger`, `analyze_protein_and_docking_box`, `analyze_western_blot`, `analyze_qpcr_ddct`, `design_plate_layout`
- **Order Export**: `manage_primer_cart_and_export`

</details>

---

## 🔧 Installation & Building from Source

System requirements: **`macOS 26.0 (Tahoe)` or later** (Apple Silicon native, Swift 6.2+ & native Liquid Glass; users on `macOS 14 (Sonoma)` or `macOS 15 (Sequoia)` should install the final legacy release **`v20261216`** / commit `f0fdfc2`). Because this open-source project is ad-hoc signed without a paid Apple Developer ID notarization, four zero-cost installation options are provided to bypass Gatekeeper cleanly on first launch:

### Option A: Self-Hosted Homebrew Cask (Auto-Removes Quarantine)

```bash
brew tap xin67/tap https://github.com/xin67/Labworker.git
brew install --cask labworker
```
> Includes a `postflight` hook that strips `com.apple.quarantine` automatically so you can launch directly from `/Applications`.

### Option B: One-Line Terminal Installer (Verifies SHA-256 & Signature)

```bash
curl -fsSL https://raw.githubusercontent.com/xin67/Labworker/main/labworker/Scripts/install.sh | bash
```
> Offline verification from a local DMG is also supported: `bash labworker/Scripts/install.sh --local-dmg Labworker-20261216.dmg`.

### Option C: Direct DMG Install (Bundled One-Click Unblocker)

1. Download `Labworker-20261216.dmg` from [**GitHub Releases (`v20261216`)**](https://github.com/xin67/Labworker/releases/tag/v20261216).
2. Open the DMG and drag `Labworker.app` into the `Applications` folder.
3. **First-launch Gatekeeper clearance (choose any one)**:
   - Double-click **`一键修复首次无法打开.command`** inside the DMG (see **`首次打开说明.txt`** for bilingual instructions);
   - Or right-click `/Applications/Labworker.app` → **Open** → confirm (or click **Open Anyway** in *System Settings → Privacy & Security*);
   - Or run in Terminal: `xattr -dr com.apple.quarantine /Applications/Labworker.app`.

### Option D: Build, Package & Run Tests from Source

```bash
git clone https://github.com/xin67/Labworker.git
cd Labworker/labworker

# 1. Run all 68 core algorithm tests & cross-language vector/doc Single Source of Truth gates
bash Scripts/check_doc_counts.sh

# 2. Build Release Labworker.app bundle with Ad-hoc code signing
bash Scripts/build_app.sh

# 3. Package distributable DMG (.sha256 + first-launch helper + sync Casks/labworker.rb)
bash Scripts/package_dmg.sh --skip-build --update-cask
```

> **Privacy Note**: `.gitignore` strictly excludes all local `.dna` / `.ab1` files and personal plasmid pool databases (`.clonestudio_plasmid_pool.json`) so private lab sequences are never committed.

---

## 🙏 Acknowledgments & References

Labworker builds upon and aligns its scientific algorithms with the following open-source projects, peer-reviewed studies, and public bioinformatics resources:

### Open-Source Projects & Architectural References
- **[TeselaGen / OpenVectorEditor (`tg-oss`)](https://github.com/TeselaGen/tg-oss/tree/main/packages/ove)** ([original repo](https://github.com/TeselaGen/openVectorEditor)): Inspired Labworker's concentric multi-track circular plasmid map (OVE) and collision-free polar label layout.
- **[IBN-Spring / DockFlowLab](https://github.com/IBN-Spring/DockFlowLab)**: Reference architecture for multi-model conformation parsing, 7-axis LIGSITE P-S-P pocket detection, co-crystal consensus AutoDock Vina box recommendation, and self-contained offline HTML reports.
- **[libnano / primer3-py](https://github.com/libnano/primer3-py)**: Conceptual reference for primer secondary-structure DP folding (`calc_hairpin`, `calc_homodimer`, `calc_dimer`). Labworker implements a self-contained SantaLucia & Hicks (2004) Zuker–Stiegler DP engine (not a 1:1 numerical clone of `primer3-py`; note unified 2004 NN / loop-table parameters and selectable `asymmetricExcess` SnapGene/PCR vs `equimolar` $C_T/4$ Primer3 concentration conventions).
- **[mmcguffi / pLannotate](https://github.com/mmcguffi/pLannotate)**: Inspired offline unknown-plasmid annotation, origin-spanning matching, and residual fragment filtering.
- **[synthego-open / ice](https://github.com/synthego-open/ice)** & **Brinkman et al. (2014) TIDE**: Inspired Labworker's TIDE/ICE-style Lawson-Hanson NNLS + sparse-refit CRISPR Sanger deconvolution (`deconvolute_crispr_sanger`, reporting both raw and $R^2$-scaled editing metrics; not an exact ICE LASSO implementation).
- **[Edinburgh-Genome-Foundry / SnapGeneReader](https://github.com/Edinburgh-Genome-Foundry/SnapGeneReader)**: Community reference for SnapGene `.dna` binary TLV block parsing.
- **[molstar / Mol\* Viewer](https://github.com/molstar/molstar)** (`MIT License`): Bundled offline all-atom 3D molecular renderer (`v5.13.1` `molstar.js`/`molstar.css`) for zero-network structure, electrostatic surface, non-covalent interaction, and docking pose playback.

### Scientific Algorithms & Public Target Services
- **DNA Nearest-Neighbor Thermodynamics**: **SantaLucia & Hicks (2004)** unified NN parameters, **SantaLucia & Peyret (2001)** `DNA_TMM1` terminal mismatches, **Watkins & SantaLucia (2005)** inosine parameters, and **Bommarito et al. (2000)** dangling ends.
- **NEB T4 DNA Ligase Fidelity Matrices**: Golden Gate overhang selection backed by **Potapov et al. (2018)** and **Pryor et al. (2020)** PacBio SMRT ligation fidelity datasets (`BsaI-HFv2`, `BsmBI-v2`, `BbsI-HF`, `SapI`; `Esp3I` approximates via `BsmBI-v2`), optimized with a greedy + 1-swap + deterministic simulated-annealing heuristic inspired by NEB DAD.
- **Online CRISPR / RNAi Services**:
  - **[CHOPCHOP](https://chopchop.cbu.uib.no/)** ([JokingHero/chopchop](https://github.com/JokingHero/chopchop) · Labun et al., *Nucleic Acids Res* 2019)
  - **[VBC-Score](https://www.vbc-score.org/)** ([GMichlits/VBC-Score](https://github.com/GMichlits/VBC-Score) · Michlits et al., *Nature Methods* 2020)
  - **[UCSC CRISPOR](https://crispor.gi.ucsc.edu/)** ([maximilianh/crisporWebsite](https://github.com/maximilianh/crisporWebsite) · Concordet & Haeussler, *Nucleic Acids Res* 2018)
  - **[Broad Institute GPP Public Portal (TRC)](https://portals.broadinstitute.org/gpp/public)**: Official TRC shRNA clone lookup and Adjusted/Intrinsic efficacy scoring.

---

## 📄 License & Non-Commercial Use Only

Labworker source code and prebuilt binaries are distributed under the [**PolyForm Noncommercial License 1.0.0**](LICENSE) (SPDX: `PolyForm-Noncommercial-1.0.0`, [full text](https://polyformproject.org/licenses/noncommercial/1.0.0)) together with the [`NOTICE`](NOTICE) file. **This is NOT a permissive commercial open-source license; all commercial uses without separate written permission are strictly prohibited.**

```text
Required Notice: Copyright (c) 2026 Labworker Contributors (https://github.com/xin67/Labworker)
```

- **Permitted Uses**:
  - Personal study, research, experimentation, and non-profit personal projects;
  - Non-commercial scientific research and teaching at universities, research institutes, non-profits, public-health/environmental organizations, and government agencies;
  - Modifying, building derivative works, and non-commercial redistribution provided you include the full license text/link and preserve the `Required Notice:` above.
- **Prohibited Commercial Uses**:
  - Without prior written commercial authorization from the copyright holders, you may **NOT** use the source code, compiled binaries (`Labworker.app` / `.dmg`), derivatives, or bundled MCP tools for any direct or indirect commercial purpose;
  - This includes internal corporate R&D or production workflows, bundling into closed-source or paid software/hardware products, repackaging/reselling, offering paid SaaS/cloud hosting or paid technical services, or any commercial promotion/distribution.
- **Commercial Licensing & Community Contributions**:
  - Enterprises or commercial entities seeking a commercial license should contact the maintainers via [**GitHub Issues**](https://github.com/xin67/Labworker/issues);
  - Non-commercial Issues and Pull Requests are warmly welcome (third-party open-source dependencies and public scientific databases listed under [Acknowledgments](#-acknowledgments--references) retain their respective original licenses).
