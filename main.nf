#!/usr/bin/env nextflow
nextflow.enable.dsl = 2

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    custom-rnaseq-pipeline
    ----------------------
    A fully deployable custom RNA-seq pipeline:
    Samplesheet → MD5 Checksum → FastQC → MultiQC (raw) →
    Trim Galore → FastQC → MultiQC (trimmed) → STAR → featureCounts
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    GitHub : https://github.com/<your-org>/custom-rnaseq-pipeline
    Author : <your-name>
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { PIPELINE_INITIALISATION } from './subworkflows/local/utils'
include { CUSTOM_RNASEQ           } from './workflows/custom_rnaseq'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    VALIDATE & PRINT PARAMETER SUMMARY
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
workflow PIPELINE_INITIALISATION {
    main:
    if (!params.input)      error "ERROR: --input samplesheet not provided."
    if (!params.star_index) error "ERROR: --star_index path not provided."
    if (!params.gtf)        error "ERROR: --gtf annotation file not provided."

    log.info """
    ╔══════════════════════════════════════════════════════════════╗
    ║           custom-rnaseq-pipeline  v${workflow.manifest.version}              ║
    ╠══════════════════════════════════════════════════════════════╣
    ║  input        : ${params.input}
    ║  outdir       : ${params.outdir}
    ║  genome index : ${params.star_index}
    ║  gtf          : ${params.gtf}
    ║  trimming     : ${params.skip_trimming ? 'SKIPPED' : 'enabled'}
    ║  container    : ${workflow.containerEngine ?: 'none'}
    ╚══════════════════════════════════════════════════════════════╝
    """.stripIndent()
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
workflow {
    PIPELINE_INITIALISATION ()
    CUSTOM_RNASEQ ()
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    COMPLETION HANDLER
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
workflow.onComplete {
    def color = workflow.success ? "\033[0;32m" : "\033[0;31m"
    def status = workflow.success ? "COMPLETED SUCCESSFULLY" : "FAILED"
    log.info """
    ${color}
    ════════════════════════════════════════════════
     Pipeline ${status}
    ════════════════════════════════════════════════
     Run name   : ${workflow.runName}
     Duration   : ${workflow.duration}
     Exit status: ${workflow.exitStatus}
     Output dir : ${params.outdir}
    ════════════════════════════════════════════════
    \033[0m
    """.stripIndent()
}

workflow.onError {
    log.error "Pipeline failed. Check .nextflow.log for details."
}
