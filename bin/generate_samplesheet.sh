#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# bin/generate_samplesheet.sh
# Generates all_samplesheet.csv AND per-sample MD5 manifests
#
# Usage:
#   bash bin/generate_samplesheet.sh \
#       --fastq_dir /mnt/synology/pdac/fastq/PRJEB25595_RNA_seq \
#       --out_dir   assets \
#       --strand    auto
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

FASTQ_DIR=""
OUT_DIR="assets"
STRAND="auto"

# ── Argument parser ───────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
    case "$1" in
        --fastq_dir) FASTQ_DIR="$2"; shift 2 ;;
        --out_dir)   OUT_DIR="$2";   shift 2 ;;
        --strand)    STRAND="$2";    shift 2 ;;
        *) echo "Unknown arg: $1"; exit 1 ;;
    esac
done

[[ -z "$FASTQ_DIR" ]] && { echo "ERROR: --fastq_dir required"; exit 1; }
[[ -d "$FASTQ_DIR" ]] || { echo "ERROR: $FASTQ_DIR not found"; exit 1; }

MANIFEST_DIR="${OUT_DIR}/manifests"
SAMPLESHEET="${OUT_DIR}/samplesheet.csv"
mkdir -p "${MANIFEST_DIR}"

echo "sample,fastq_1,fastq_2,strandedness,md5_manifest" > "${SAMPLESHEET}"

COUNT=0
MISSING=0

for s1 in "${FASTQ_DIR}"/*_1.fastq.gz; do
    [[ -f "$s1" ]] || continue
    sample=$(basename "$s1" _1.fastq.gz)
    s2="${s1/_1.fastq.gz/_2.fastq.gz}"
    manifest="${MANIFEST_DIR}/${sample}.md5"

    if [[ -f "$s2" ]]; then
        # Generate manifest — basename only (no full path)
        md5sum "$s1" "$s2" \
            | awk '{n=split($2,a,"/"); print $1, a[n]}' \
            > "${manifest}"

        echo "${sample},${s1},${s2},${STRAND},$(realpath "${manifest}")" \
            >> "${SAMPLESHEET}"

        COUNT=$((COUNT + 1))
    else
        echo "WARNING: R2 missing for ${sample} — skipping" >&2
        MISSING=$((MISSING + 1))
    fi
done

echo ""
echo "✔  Samplesheet written : ${SAMPLESHEET}"
echo "✔  Manifests written   : ${MANIFEST_DIR}/"
echo "✔  Paired samples      : ${COUNT}"
[[ $MISSING -gt 0 ]] && echo "⚠  Samples skipped (no R2): ${MISSING}"
