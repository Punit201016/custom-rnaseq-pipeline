process MULTIQC {
    label 'process_single'

    publishDir (
        path: "${params.outdir}/multiqc_${stage}",
        mode: params.publish_dir_mode
    )

    conda "bioconda::multiqc=1.21"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/multiqc:1.21--pyhdfd78af_0' :
        'biocontainers/multiqc:1.21--pyhdfd78af_0' }"

    input:
    path  mqc_files, stageAs: "?/*"
    path  multiqc_config
    path  multiqc_logo
    val   stage
    val   title

    output:
    path "*multiqc_report.html", emit: report
    path "*_data/",              emit: data
    path "*_plots/",             emit: plots,    optional: true
    path "versions.yml",         emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args       = task.ext.args   ?: ''
    def cfg        = multiqc_config  ? "--config ${multiqc_config}"  : ''
    def logo_cmd   = multiqc_logo    ? "--cl-config 'custom_logo: \"${multiqc_logo}\"'" : ''
    def title_cmd  = title           ? "--title \"${title}\""        : ''
    """
    multiqc \\
        --force \\
        ${cfg} \\
        ${logo_cmd} \\
        ${title_cmd} \\
        ${args} \\
        .

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        multiqc: \$( multiqc --version | sed -e "s/multiqc, version //g" )
    END_VERSIONS
    """

    stub:
    """
    mkdir multiqc_data
    touch multiqc_report.html
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        multiqc: "1.21"
    END_VERSIONS
    """
}
