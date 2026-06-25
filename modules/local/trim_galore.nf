process TRIM_GALORE {
    tag "$meta.id"
    label 'process_high'

    publishDir (
        path: "${params.outdir}/trimgalore",
        mode: params.publish_dir_mode,
        saveAs: { fn ->
            if (fn.endsWith('.html'))                    return "fastqc/${fn}"
            if (fn.endsWith('_trimming_report.txt'))     return "logs/${fn}"
            if (params.save_trimmed && fn.endsWith('.gz')) return fn
            return null
        }
    )

    conda "bioconda::trim-galore=0.6.10"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/trim-galore:0.6.10--hdfd78af_0' :
        'biocontainers/trim-galore:0.6.10--hdfd78af_0' }"

    input:
    tuple val(meta), path(reads)

    output:
    tuple val(meta), path("*{_trimmed,_val_*}.fq.gz"),  emit: reads
    tuple val(meta), path("*_trimming_report.txt"),      emit: log
    tuple val(meta), path("*.html"),                     emit: html,  optional: true
    tuple val(meta), path("*.zip"),                      emit: zip,   optional: true
    path  "versions.yml",                                emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args       = task.ext.args    ?: ''
    def paired     = meta.single_end  ? '' : '--paired'
    def clip_r1    = params.clip_r1   > 0 ? "--clip_R1 ${params.clip_r1}"   : ''
    def clip_r2    = params.clip_r2   > 0 ? "--clip_R2 ${params.clip_r2}"   : ''
    def tpc_r1     = params.three_prime_clip_r1 > 0 ? "--three_prime_clip_R1 ${params.three_prime_clip_r1}" : ''
    def tpc_r2     = params.three_prime_clip_r2 > 0 ? "--three_prime_clip_R2 ${params.three_prime_clip_r2}" : ''
    def nextseq    = params.trim_nextseq > 0 ? "--nextseq ${params.trim_nextseq}" : ''
    """
    trim_galore \\
        ${paired} \\
        ${clip_r1} \\
        ${clip_r2} \\
        ${tpc_r1} \\
        ${tpc_r2} \\
        ${nextseq} \\
        --cores ${task.cpus} \\
        --gzip \\
        --fastqc \\
        ${args} \\
        ${reads}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        trimgalore: \$(trim_galore --version | grep 'version' | sed -e 's/.*version //g')
        cutadapt: \$(cutadapt --version)
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}_trimmed.fq.gz ${prefix}_trimming_report.txt
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        trimgalore: "0.6.10"
        cutadapt: "4.4"
    END_VERSIONS
    """
}
