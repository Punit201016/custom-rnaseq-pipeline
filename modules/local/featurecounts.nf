process FEATURECOUNTS {
    tag "$meta.id"
    label 'process_medium'

    publishDir (
        path: "${params.outdir}/featurecounts",
        mode: params.publish_dir_mode,
        saveAs: { fn -> fn.equals('versions.yml') ? null : fn }
    )

    conda "bioconda::subread=2.0.6"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/subread:2.0.6--he4a0461_0' :
        'biocontainers/subread:2.0.6--he4a0461_0' }"

    input:
    tuple val(meta), path(bam)
    path  gtf

    output:
    tuple val(meta), path("*.featureCounts.txt"),          emit: counts
    tuple val(meta), path("*.featureCounts.txt.summary"),  emit: summary
    path  "versions.yml",                                  emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args        = task.ext.args ?: ''
    def prefix      = task.ext.prefix ?: "${meta.id}"
    def paired_flag = meta.single_end ? '' : '-p --countReadPairs'
    def strand      = "-s ${params.fc_strand_usage}"
    def extra_attr  = params.fc_extra_attributes ? "-g ${params.fc_extra_attributes}" : ''
    """
    featureCounts \\
        -T ${task.cpus} \\
        -a ${gtf} \\
        -t ${params.fc_count_type} \\
        -g ${params.fc_group_features} \\
        ${strand} \\
        ${paired_flag} \\
        -o ${prefix}.featureCounts.txt \\
        ${args} \\
        ${bam}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        subread: \$(featureCounts -v 2>&1 | grep -oP '(?<=v)\\S+')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.featureCounts.txt ${prefix}.featureCounts.txt.summary
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        subread: "2.0.6"
    END_VERSIONS
    """
}
