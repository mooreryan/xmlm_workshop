erlgrind fprof_file_basename:
    #!/usr/bin/env bash
    set -euxo pipefail

    OUTPUT_DIR=_profile

    TIMESTAMP=$(date +%Y_%m_%d_%H_%M_%S)

    erlgrind {{ fprof_file_basename }}.fprof $OUTPUT_DIR/{{ fprof_file_basename }}."${TIMESTAMP}".cgrind
    mv {{ fprof_file_basename }}.fprof $OUTPUT_DIR/{{ fprof_file_basename }}."${TIMESTAMP}".fprof
    qcachegrind $OUTPUT_DIR/{{ fprof_file_basename }}."${TIMESTAMP}".cgrind &
