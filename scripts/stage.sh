#!/bin/env bash
set -xeuo pipefail

SOFTWARE_PATH="./software"
CWL_PATH="./application-packages"
INPUTS_PATH="./inputs"
GIT_REF=${1:-main}

mkdir -p $SOFTWARE_PATH
mkdir -p $INPUTS_PATH
mkdir -p $CWL_PATH


stage_aquaphyto() {
    local VERSION=${1:-latest}
    local ID=aquaphyto
    local REPO_BASE=$SOFTWARE_PATH/$ID
    local REMOTE_BASE=https://github.com/ESA-Heatwise/heatwise-interoperability-demonstration
    if [[ $VERSION = "latest" ]] then
        local DOWNLOAD_BASE="$REMOTE_BASE/releases/latest/download"
    else
        local DOWNLOAD_BASE="$REMOTE_BASE/releases/download/${VERSION}"
    fi
    # TODO for testing, set download base to a raw link on main (while there is no release)
    DOWNLOAD_BASE=https://raw.githubusercontent.com/ESA-Aquatime/aquaphyto/refs/heads/main/eoap

    mkdir -p $INPUTS_PATH/$ID

    # fetch inputs from repo
    sparse_checkout "$REMOTE_BASE.git" "$GIT_REF" "$REPO_BASE" eoap/input/
    cp -r "$REPO_BASE/eoap/input/"* "$INPUTS_PATH/$ID"

    # cwl
    (cd $CWL_PATH && fetch "$DOWNLOAD_BASE/aquaphyto-detect.cwl")
}

stage_pftnc() {
    local VERSION=${1:-latest}
    local REPO_BASE=$SOFTWARE_PATH/aquatime-pftnc
    local REMOTE_BASE=https://github.com/ESA-Aquatime/aquatime-pftnc
    if [[ $VERSION = "latest" ]] then
        local DOWNLOAD_BASE="$REMOTE_BASE/releases/latest/download"
    else
        local DOWNLOAD_BASE="$REMOTE_BASE/releases/download/${VERSION}"
    fi
    sparse_checkout "$REMOTE_BASE.git" "$GIT_REF" "$REPO_BASE" input eoap

    (cd "$CWL_PATH" && fetch "${DOWNLOAD_BASE}/pftnc.cwl")

    mkdir -p $INPUTS_PATH/pftnc
    cp -r "$REPO_BASE/input/berlin_muggelsee" "$INPUTS_PATH/pftnc/"
}

# Pre-download all docker images referenced in CWL. Must run after the repo/product-specific tasks
stage_docker_images() {
    XCENGINE_GRAPH_ID="#xce_script"

    for f in "$CWL_PATH"/*.cwl; do
        cwl-docker-extract "$f" || cwl-docker-extract "${f}${XCENGINE_GRAPH_ID}" || cwl-docker-extract "${f}#main"
    done
}

clean() {
    rm -rfI "$SOFTWARE_PATH"
    rm -rI "$CWL_PATH"
    rm -rI "$INPUTS_PATH"
}

# Sparse checkout a git repository ($1) at a specified branch/tag ($2) to target directory ($3)
# Only the specified files/directories (additional args) are downloaded
#
sparse_checkout() {
    local url=$1 ref=$2 dir=$3; shift 3
    git clone -q --depth 1 --filter=blob:none --no-checkout --branch "$ref" "$url" "$dir"
    git -C "$dir" sparse-checkout set "$@"
    git -C "$dir" checkout -q
}

fetch() {
    curl -O -L -f $@
}

if [[ ${1:-" "} == "clean" ]]; then
    clean
else
    stage_aquaphyto latest #v1.0.0
    #stage_pftnc latest # v1.0.0
fi

