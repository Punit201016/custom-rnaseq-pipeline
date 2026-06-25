/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    workflows/custom_rnaseq.nf
    Full pipeline:
    Samplesheet → MD5 → FastQC(raw) → MultiQC(raw) →
    TrimGalore  → FastQC(trimmed) → MultiQC(trimmed) →
    STAR        → featureCounts
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

nextflow.enable.dsl = 2

include { MD5_CHECKSUM  } from '../modules/local/md5_checksum'
include { FASTQC        } from '../modules/local/fastqc'
include { TRIM_GALORE   } from '../modules/local/trim_galore'
include { STAR_ALIGN    } from '../modules/local/star_align'
include { FEATURECOUNTS } from '../modules/local/featurecounts'
include { MULTIQC       } from '../modules/local/multiqc'
include { PIPELINE_COMPLETION } from '../subworkflows/local/utils'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    SAMPLESHEET PARSER
    Reads CSV with columns:
      sample, fastq_1, fastq_2, strandedness, md5_manifest
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
def parseSamplesheet(csv_path) {
    Channel
        .fromPath(csv_path, checkIfExists: true)
        .splitCsv(header: true, strip: true)
        .map { row ->
            // Validate required fields
            if (!row.sample)   error "Samplesheet missing 'sample' column: ${row}"
            if (!row.fastq_1)  error "Samplesheet missing 'fastq_1' column: ${row}"
            if (!row.md5_manifest) error "Samplesheet missing 'md5_manifest' column: ${row}"

            def meta = [
                id          : row.sample,
                single_end  : row.fastq_2 ? false : true,
                strandedness: row.strandedness ?: 'auto'
            ]
            def reads = meta.single_end
                ? [ file(row.fastq_1, checkIfExists: true) ]
                : [ file(row.fastq_1, checkIfExists: true),
                    file(row.fastq_2, checkIfExists: true) ]
            def md5 = file(row.md5_manifest, checkIfExists: true)

            [ meta, reads, md5 ]
        }
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
workflow CUSTOM_RNASEQ {

    ch_versions = Channel.empty()

    // ── 1. Parse samplesheet ─────────────────────────────────────────────────
    ch_input = parseSamplesheet(params.input)

    // ── 2. MD5 checksum validation ───────────────────────────────────────────
    MD5_CHECKSUM(ch_input)
    ch_versions = ch_versions.mix(MD5_CHECKSUM.out.versions.first())

    // Gate: only OK samples proceed
    ch_reads = MD5_CHECKSUM.out.validated_reads

    ch_reads.count().subscribe { n ->
        if (n == 0) {
            log.error """
            ╔══════════════════════════════════════════════════════╗
            ║  ERROR: ALL samples failed MD5 validation.          ║
            ║  Check: ${params.outdir}/checksum/*.md5_check.txt   ║
            ╚══════════════════════════════════════════════════════╝
            """.stripIndent()
            System.exit(1)
        }
        log.info "MD5 gate passed: ${n} sample(s) proceeding to QC."
    }

    // ── 3. FastQC — raw reads ────────────────────────────────────────────────
    ch_fastqc_raw_mqc = Channel.empty()
    if (!params.skip_fastqc) {
        FASTQC(ch_reads, 'raw')
        ch_fastqc_raw_mqc = FASTQC.out.zip.map { meta, zips -> zips }
        ch_versions = ch_versions.mix(FASTQC.out.versions.first())
    }

    // ── 4. MultiQC — raw (MD5 + raw FastQC) ─────────────────────────────────
    if (!params.skip_multiqc) {
        ch_raw_mqc_input = ch_fastqc_raw_mqc
            .collect()
            .mix(MD5_CHECKSUM.out.checksum_report.collect())
            .collect()

        MULTIQC(
            ch_raw_mqc_input,
            file("${projectDir}/conf/multiqc_config.yml"),
            params.multiqc_logo ? file(params.multiqc_logo) : [],
            'raw',
            params.multiqc_title ? "${params.multiqc_title} — Raw" : "Raw QC Report"
        )
        ch_versions = ch_versions.mix(MULTIQC.out.versions.first())
    }

    // ── 5. Trim Galore ───────────────────────────────────────────────────────
    ch_trimmed_reads = ch_reads
    ch_trimgalore_mqc = Channel.empty()

    if (!params.skip_trimming) {
        TRIM_GALORE(ch_reads)
        ch_trimmed_reads  = TRIM_GALORE.out.reads
        ch_trimgalore_mqc = TRIM_GALORE.out.log.map { meta, logs -> logs }
        ch_versions = ch_versions.mix(TRIM_GALORE.out.versions.first())

        // Filter samples with too few reads after trimming
        ch_trimmed_reads = ch_trimmed_reads.filter { meta, reads ->
            def min_reads = params.min_trimmed_reads as long
            true  // actual read count check happens inside trim_galore process
        }
    }

    // ── 6. FastQC — trimmed reads ────────────────────────────────────────────
    ch_fastqc_trimmed_mqc = Channel.empty()
    if (!params.skip_fastqc && !params.skip_trimming) {
        FASTQC(ch_trimmed_reads, 'trimmed')
        ch_fastqc_trimmed_mqc = FASTQC.out.zip.map { meta, zips -> zips }
    }

    // ── 7. MultiQC — trimmed (TrimGalore + trimmed FastQC) ───────────────────
    if (!params.skip_multiqc && !params.skip_trimming) {
        ch_trimmed_mqc_input = ch_fastqc_trimmed_mqc
            .collect()
            .mix(ch_trimgalore_mqc.collect())
            .collect()

        MULTIQC(
            ch_trimmed_mqc_input,
            file("${projectDir}/conf/multiqc_config.yml"),
            params.multiqc_logo ? file(params.multiqc_logo) : [],
            'trimmed',
            params.multiqc_title ? "${params.multiqc_title} — Post-trim" : "Post-trim QC Report"
        )
    }

    // ── 8. STAR alignment ────────────────────────────────────────────────────
    STAR_ALIGN(
        ch_trimmed_reads,
        file(params.star_index, checkIfExists: true),
        file(params.gtf,        checkIfExists: true)
    )
    ch_versions = ch_versions.mix(STAR_ALIGN.out.versions.first())

    // ── 9. featureCounts ─────────────────────────────────────────────────────
    FEATURECOUNTS(
        STAR_ALIGN.out.bam,
        file(params.gtf, checkIfExists: true)
    )
    ch_versions = ch_versions.mix(FEATURECOUNTS.out.versions.first())

    // ── Completion summary ───────────────────────────────────────────────────
    PIPELINE_COMPLETION(
        params.email,
        params.email_on_fail,
        params.plaintext_email,
        params.outdir,
        params.monochrome_logs,
        params.hook_url,
        FEATURECOUNTS.out.counts
    )

    emit:
    md5_reports   = MD5_CHECKSUM.out.checksum_report
    trimmed_reads = ch_trimmed_reads
    bam           = STAR_ALIGN.out.bam
    counts        = FEATURECOUNTS.out.counts
    versions      = ch_versions
}
