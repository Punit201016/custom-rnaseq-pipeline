# custom-rnaseq-pipeline

A fully deployable custom RNA-seq pipeline built with Nextflow DSL2.

```
Samplesheet
    │
    ▼
MD5 Checksum Validation      ← FAIL samples excluded here
    │ (OK only)
    ▼
FastQC (raw reads)
    │
    ▼
MultiQC (raw report)
    │
    ▼
Trim Galore
    │
    ▼
FastQC (trimmed reads)
    │
    ▼
MultiQC (trimmed report)
    │
    ▼
STAR Aligner
    │
    ▼
featureCounts
    │
    ▼
Count matrix (.featureCounts.txt)
```

---

## Quick start

### 1. Clone the repo

```bash
git clone https://github.com/<your-org>/custom-rnaseq-pipeline
cd custom-rnaseq-pipeline
```

### 2. Install Nextflow

```bash
curl -s https://get.nextflow.io | bash
mv nextflow ~/bin/
nextflow -version   # must be ≥ 23.04
```

### 3. Generate samplesheet and MD5 manifests

```bash
bash bin/generate_samplesheet.sh \
    --fastq_dir /mnt/synology/pdac/fastq/PRJEB25595_RNA_seq \
    --out_dir   assets \
    --strand    auto
```

This produces:
- `assets/samplesheet.csv` — pipeline input
- `assets/manifests/*.md5` — one manifest per sample

### 4. Build STAR index (once per genome)

```bash
STAR \
  --runMode genomeGenerate \
  --genomeDir /path/to/star_index \
  --genomeFastaFiles /path/to/genome.fa \
  --sjdbGTFfile /path/to/genome.gtf \
  --runThreadN 12
```

### 5. Run the pipeline

```bash
nextflow run main.nf \
    -profile docker \
    --input assets/samplesheet.csv \
    --star_index /path/to/star_index \
    --gtf /path/to/genome.gtf \
    --outdir results \
    -resume
```

---

## Profiles

| Profile | Description |
|---|---|
| `docker` | Run all containers with Docker |
| `singularity` | Run all containers with Singularity (HPC) |
| `conda` | Use Conda environments |
| `slurm` | Submit jobs to SLURM scheduler |
| `test` | Minimal test run with stub data |

Example for HPC with SLURM + Singularity:

```bash
nextflow run main.nf \
    -profile slurm,singularity \
    --input assets/samplesheet.csv \
    --star_index /path/to/star_index \
    --gtf /path/to/genome.gtf \
    --outdir results \
    --max_cpus 32 \
    --max_memory 256.GB \
    -resume
```

---

## Parameters

| Parameter | Default | Description |
|---|---|---|
| `--input` | required | Path to samplesheet CSV |
| `--outdir` | `./results` | Output directory |
| `--star_index` | required | Path to STAR genome index |
| `--gtf` | required | Path to GTF annotation file |
| `--skip_trimming` | false | Skip Trim Galore step |
| `--skip_fastqc` | false | Skip FastQC steps |
| `--skip_multiqc` | false | Skip MultiQC steps |
| `--fc_strand_usage` | `0` | featureCounts strand (0=unstranded, 1=forward, 2=reverse) |
| `--save_trimmed` | true | Save trimmed FASTQ files |
| `--max_cpus` | 16 | Max CPUs per process |
| `--max_memory` | 128.GB | Max memory per process |

---

## Output structure

```
results/
├── checksum/                    # MD5 validation reports (*.md5_check.txt)
├── fastqc_raw/                  # FastQC on raw reads
├── multiqc_raw/                 # MultiQC raw report + MD5 table
├── trimgalore/
│   ├── logs/                    # Trim Galore reports
│   └── fastqc/                  # FastQC on trimmed reads
├── multiqc_trimmed/             # MultiQC post-trim report
├── star/
│   ├── bam/                     # Sorted BAM + BAI
│   ├── logs/                    # STAR alignment logs
│   └── sj/                      # Splice junction tables
├── featurecounts/               # *.featureCounts.txt count matrices
└── pipeline_info/               # Execution timeline, trace, DAG
```

---

## Samplesheet format

```csv
sample,fastq_1,fastq_2,strandedness,md5_manifest
CTRL_1,/abs/path/CTRL_1_R1.fastq.gz,/abs/path/CTRL_1_R2.fastq.gz,auto,/abs/path/manifests/CTRL_1.md5
```

Each `.md5` manifest contains one line per FASTQ:
```
a3f5b8c2d1e4f67890abcdef12345678  CTRL_1_R1.fastq.gz
d9e2c1f4a8b3e56701abcdef87654321  CTRL_1_R2.fastq.gz
```

---

## Citation

If you use this pipeline, please cite the tools it depends on:
- **Nextflow**: Di Tommaso et al., Nature Biotechnology 2017
- **FastQC**: Andrews et al., Babraham Bioinformatics
- **Trim Galore**: Krueger, Babraham Bioinformatics
- **STAR**: Dobin et al., Bioinformatics 2013
- **featureCounts**: Liao et al., Bioinformatics 2014
- **MultiQC**: Ewels et al., Bioinformatics 2016
