process MD5_CHECKSUM {
    tag "$meta.id"
    label 'process_low'

    publishDir (
        path: "${params.outdir}/checksum",
        mode: params.publish_dir_mode,
        saveAs: { fn -> fn.equals('versions.yml') ? null : fn }
    )

    input:
    tuple val(meta), path(reads), path(md5_manifest)

    output:
    tuple val(meta), path(reads), emit: validated_reads, optional: true
    path "*.md5_check.txt",       emit: checksum_report
    path "versions.yml",          emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def prefix    = task.ext.prefix ?: "${meta.id}"
    def read_list = reads instanceof List ? reads.join(' ') : reads
    """
    # Compute MD5 for all reads in this sample
    md5sum ${read_list} > computed.md5

    PASS=true
    REPORT="${prefix}.md5_check.txt"

    printf "# MD5 Checksum Report\\n"                    > "\$REPORT"
    printf "# Sample  : ${meta.id}\\n"                   >> "\$REPORT"
    printf "# Date    : \$(date -u '+%Y-%m-%dT%H:%M:%SZ')\\n" >> "\$REPORT"
    printf "# ────────────────────────────────────────────────\\n" >> "\$REPORT"
    printf "%-55s %-34s %-34s %s\\n" FILE EXPECTED COMPUTED STATUS >> "\$REPORT"

    while IFS= read -r line; do
        expected_md5=\$(echo "\$line" | awk '{print \$1}')
        filename=\$(echo "\$line"     | awk '{print \$2}')
        base=\$(basename "\$filename")

        computed_md5=\$(grep "\$base" computed.md5 | awk '{print \$1}')

        if [ -z "\$computed_md5" ]; then
            status="MISSING"; PASS=false
        elif [ "\$expected_md5" = "\$computed_md5" ]; then
            status="OK"
        else
            status="FAIL"; PASS=false
        fi

        printf "%-55s %-34s %-34s %s\\n" "\$base" "\$expected_md5" "\$computed_md5" "\$status" >> "\$REPORT"
    done < "${md5_manifest}"

    printf "\\nOVERALL: " >> "\$REPORT"

    if [ "\$PASS" = "true" ]; then
        printf "PASS\\n" >> "\$REPORT"
        echo "[MD5_CHECKSUM] ${meta.id}: PASS — all checksums verified." >&2
    else
        printf "FAIL\\n" >> "\$REPORT"
        echo "[MD5_CHECKSUM] ${meta.id}: FAIL — sample excluded from downstream analysis." >&2
        exit 0   # graceful exit; validated_reads not emitted for this sample
    fi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        md5sum: \$(md5sum --version | head -1 | awk '{print \$NF}')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    echo "OVERALL: PASS" > "${prefix}.md5_check.txt"
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        md5sum: "8.32"
    END_VERSIONS
    """
}
