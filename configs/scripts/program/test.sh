#!/bin/bash

set -e -o pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)
OUTPUT="./programs/.bin"
# saves external programs binaries to the output directory
source ${SCRIPT_DIR}/dump.sh ${OUTPUT}
# go to parent folder
cd "$(dirname "$(dirname "$(dirname "${SCRIPT_DIR}")")")" || exit 1

if [ ! -z "$PROGRAM" ]; then
    PROGRAMS='["'${PROGRAM}'"]'
fi

if [ -z "$PROGRAMS" ]; then
    PROGRAMS="$(cat .github/.env | grep "PROGRAMS" | cut -d '=' -f 2)"
fi

# default to input from the command-line
ARGS=$*

# command-line arguments override env variable
if [ ! -z "$ARGS" ]; then
    PROGRAMS="[\"${1}\"]"
    shift
    ARGS=$*
fi

PROGRAMS=$(echo $PROGRAMS | jq -c '.[]' | sed 's/"//g')

WORKING_DIR=$(pwd)
SOLFMT="solfmt"
export SBF_OUT_DIR="${WORKING_DIR}/${OUTPUT}"
# cargo-build-sbf 4.3+ builds SBPF v3 with its default platform tools;
# pass --tools-version only when SBF_TOOLS_VERSION is set.
TOOLS_ARGS=()
if [ -n "${SBF_TOOLS_VERSION:-}" ]; then
    TOOLS_ARGS=(--tools-version "${SBF_TOOLS_VERSION}")
fi

for p in ${PROGRAMS[@]}; do
    cd "${WORKING_DIR}/programs/${p}" || exit 1

    if [ ! "$(command -v $SOLFMT)" = "" ]; then
        CARGO_TERM_COLOR=always cargo test-sbf "${TOOLS_ARGS[@]}" --sbf-out-dir ${WORKING_DIR}/${OUTPUT} ${ARGS} 2>&1 | ${SOLFMT}
    else
        RUST_LOG=error cargo test-sbf "${TOOLS_ARGS[@]}" --sbf-out-dir ${WORKING_DIR}/${OUTPUT} ${ARGS}
    fi

    if [ $? -ne 0 ]; then
        echo "Tests failed for programs/${p}"
        exit 1
    fi
done
