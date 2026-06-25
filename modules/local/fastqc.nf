process FASTQC {
    tag "${meta.id} [${stage}]"
    label 'process_medium'

    publishDir (
        path: "${params.outdir}/fastqc_${stage}",
        mode: params.publish_dir_mode,
        saveAs: { fn -> fn.equals('versions.yml') ? null : fn }
    )

    conda "bioconda::fastqc=0.12.1"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/fastqc:0.12.1--hdfd78af_0' :
        'biocontainers/fastqc:0.12.1--hdfd78af_0' }"

    input:
    tuple val(meta), path(reads)
    val   stage

    output:
    tuple val(meta), path("*.zip"),   emit: zip
    tuple val(meta), path("*.html"),  emit: html
    path  "versions.yml",             emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args        = task.ext.args ?: ''
    def read_input  = reads instanceof List ? reads.join(' ') : reads
    """
    fastqc \\
        --outdir . \\
        --threads ${task.cpus} \\
        --format fastq \\
        ${args} \\
        ${read_input}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        fastqc: \$( fastqc --version | sed -e "s/FastQC v//g" )
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}_fastqc.html ${prefix}_fastqc.zip
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        fastqc: "0.12.1"
    END_VERSIONS
    """
}
