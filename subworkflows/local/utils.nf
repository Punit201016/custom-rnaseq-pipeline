/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    subworkflows/local/utils.nf  —  Pipeline utility functions
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

nextflow.enable.dsl = 2

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    PIPELINE COMPLETION HANDLER
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
workflow PIPELINE_COMPLETION {
    take:
    email
    email_on_fail
    plaintext_email
    outdir
    monochrome_logs
    hook_url
    counts          // final featureCounts output channel

    main:
    counts.collect().subscribe { files ->
        log.info """
        ┌─────────────────────────────────────────────────┐
        │  Pipeline complete!                             │
        │  Count matrices : ${outdir}/featurecounts/      │
        │  Raw QC report  : ${outdir}/multiqc_raw/        │
        │  Trim QC report : ${outdir}/multiqc_trimmed/    │
        │  STAR BAMs      : ${outdir}/star/bam/           │
        │  Checksums      : ${outdir}/checksum/           │
        └─────────────────────────────────────────────────┘
        """.stripIndent()

        if (email) {
            log.info "Email notification: ${email} (configure sendmail in nextflow.config)"
        }
    }
}
