process STAR_ALIGN {
    tag "$meta.id"
    label 'process_high'

    publishDir (
        path: "${params.outdir}/star",
        mode: params.publish_dir_mode,
        saveAs: { fn ->
            if (fn.endsWith('.bam'))                 return "bam/${fn}"
            if (fn.endsWith('.bai'))                 return "bam/${fn}"
            if (fn.endsWith('Log.final.out'))        return "logs/${fn}"
            if (fn.endsWith('Log.out'))              return params.save_align_intermeds ? "logs/${fn}" : null
            if (fn.endsWith('SJ.out.tab'))           return "sj/${fn}"
            if (fn.endsWith('.gz') && params.save_unaligned) return "unmapped/${fn}"
            return null
        }
    )

    conda "bioconda::star=2.7.11b bioconda::samtools=1.18"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/mulled-v2-1fa26d1ce03c295fe2fdcf85831a92fbcbd7e8c2:ded3841da0194af2701c780e9b3d653a85d27489-0' :
        'biocontainers/mulled-v2-1fa26d1ce03c295fe2fdcf85831a92fbcbd7e8c2:ded3841da0194af2701c780e9b3d653a85d27489-0' }"

    input:
    tuple val(meta), path(reads)
    path  index
    path  gtf

    output:
    tuple val(meta), path("*Aligned.sortedByCoord.out.bam"),     emit: bam
    tuple val(meta), path("*Aligned.sortedByCoord.out.bam.bai"), emit: bai
    tuple val(meta), path("*Log.final.out"),                      emit: log_final
    tuple val(meta), path("*Log.out"),                            emit: log_out
    tuple val(meta), path("*SJ.out.tab"),                         emit: sj
    tuple val(meta), path("*Unmapped*"),                          emit: fastq_unmapped, optional: true
    path  "versions.yml",                                         emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args        = task.ext.args ?: ''
    def prefix      = task.ext.prefix ?: "${meta.id}"
    def reads_input = meta.single_end ? reads : reads.join(' ')
    def rg_line     = params.seq_center
        ? "--outSAMattrRGline ID:${prefix} SM:${prefix} CN:${params.seq_center} PL:ILLUMINA"
        : "--outSAMattrRGline ID:${prefix} SM:${prefix} PL:ILLUMINA"
    def unaligned   = params.save_unaligned ? '--outReadsUnmapped Fastx' : ''
    def extra       = params.star_extra_args ?: ''
    """
    STAR \\
        --runMode alignReads \\
        --genomeDir ${index} \\
        --sjdbGTFfile ${gtf} \\
        --readFilesIn ${reads_input} \\
        --readFilesCommand zcat \\
        --runThreadN ${task.cpus} \\
        --outFileNamePrefix ${prefix}. \\
        --outSAMtype BAM SortedByCoordinate \\
        --outSAMattributes NH HI AS NM MD \\
        --outSAMunmapped Within \\
        --outFilterMultimapNmax 20 \\
        --alignSJoverhangMin 8 \\
        --alignSJDBoverhangMin 1 \\
        --outFilterMismatchNmax 999 \\
        --outFilterMismatchNoverReadLmax 0.04 \\
        --alignIntronMin 20 \\
        --alignIntronMax 1000000 \\
        --alignMatesGapMax 1000000 \\
        --quantMode TranscriptomeSAM GeneCounts \\
        ${rg_line} \\
        ${unaligned} \\
        ${extra} \\
        ${args}

    samtools index -@ ${task.cpus} ${prefix}.Aligned.sortedByCoord.out.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        star: \$(STAR --version | sed -e "s/STAR_//g")
        samtools: \$(samtools --version | head -1 | sed 's/samtools //')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.Aligned.sortedByCoord.out.bam
    touch ${prefix}.Aligned.sortedByCoord.out.bam.bai
    touch ${prefix}.Log.final.out ${prefix}.Log.out
    touch ${prefix}.SJ.out.tab
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        star: "2.7.11b"
        samtools: "1.18"
    END_VERSIONS
    """
}
