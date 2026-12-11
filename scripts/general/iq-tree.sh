#!/bin/bash
#SBATCH --job-name=iq-tree
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --output=%x_%j.out
#SBATCH --error=%x_%j.err

# =============================================================================
# iq-tree.sh — IQ-TREE with ModelFinder + user-defined bootstrap
#
# Usage:
#   sbatch run_iqtree.sh -i ALIGNMENT -n REPS [options]
#
# Required:
#   -i FILE    Alignment (FASTA, PHYLIP, NEXUS)
#   -n INT     Number of bootstrap replicates
#
# Options:
#   -t TYPE    Bootstrap type: 'ufboot' (-B, default) or 'standard' (-b)
#   -m MODEL   Model string (default: MFP = ModelFinder Plus, then tree search)
#   -a INT     SH-aLRT replicates (>=1000; default = off)
#   -o TAXA    Outgroup taxon/taxa for rooting the output tree (comma-separated)
#   -d DIR     Output directory (default: iqtree_<alignment basename>)
#   -p PREFIX  Output prefix inside DIR (default: <alignment basename>)
#   -r INT     Random seed (default: 12345)
#   -f         Force overwrite of a previous run (--redo); otherwise IQ-TREE
#              resumes from its checkpoint if one exists
#   -x         Dry run: print the IQ-TREE command and exit
#   -h         Show this help
#
# Examples:
#   sbatch iq-tree.sh -i coi_aligned.fasta -n 1000
#   sbatch iq-tree.sh -i coi_aligned.fasta -n 100 -t standard -o "Taxon_A,Taxon_B"
#   sbatch --cpus-per-task=16 --mem=32G run_iqtree.sh -i mitogenomes.fasta -n 5000
# =============================================================================

set -eo pipefail

usage() { sed -n '/^# Usage:/,/^# =====/p' "$0" | sed 's/^# \{0,1\}//; /^=====/d'; }

# Defaults
ALN=""
BOOT=""
BOOT_TYPE="ufboot"
MODEL="MFP"
ALRT=""
OUTGROUP=""
OUTDIR=""
PREFIX=""
SEED=12345
REDO=false
DRY_RUN=false

# Parse arguments
while getopts ":i:n:t:m:a:o:e:d:p:r:fxh" opt; do
    case "$opt" in
        i) ALN="$OPTARG" ;;
        n) BOOT="$OPTARG" ;;
        t) BOOT_TYPE="$OPTARG" ;;
        m) MODEL="$OPTARG" ;;
        a) ALRT="$OPTARG" ;;
        o) OUTGROUP="$OPTARG" ;;
        d) OUTDIR="$OPTARG" ;;
        p) PREFIX="$OPTARG" ;;
        r) SEED="$OPTARG" ;;
        f) REDO=true ;;
        x) DRY_RUN=true ;;
        h) usage; exit 0 ;;
        :) echo "ERROR: -$OPTARG needs a value" >&2; usage >&2; exit 1 ;;
        \?) echo "ERROR: unknown option -$OPTARG" >&2; usage >&2; exit 1 ;;
    esac
done

# Validate
is_int() { [[ "$1" =~ ^[0-9]+$ ]]; }

[[ -n "$ALN" ]]  || { echo "ERROR: alignment (-i) is required" >&2; usage >&2; exit 1; }
[[ -f "$ALN" ]]  || { echo "ERROR: alignment not found: $ALN" >&2; exit 1; }
[[ -n "$BOOT" ]] || { echo "ERROR: bootstrap replicates (-n) are required" >&2; usage >&2; exit 1; }
is_int "$BOOT"   || { echo "ERROR: -n must be a positive integer (got '$BOOT')" >&2; exit 1; }
is_int "$SEED"   || { echo "ERROR: -r must be an integer (got '$SEED')" >&2; exit 1; }

if [[ -n "$ALRT" ]]; then
    is_int "$ALRT" && (( 10#$ALRT >= 1000 )) || { echo "ERROR: -a must be an integer >= 1000 (got '$ALRT')" >&2; exit 1; }
fi

case "$BOOT_TYPE" in
    ufboot|UFBoot|uf|B)
        BOOT_TYPE="ufboot"
        if (( BOOT < 1000 )); then
            echo "ERROR: ultrafast bootstrap needs >= 1000 replicates (got $BOOT)." >&2
            echo "       Use '-t standard' for fewer replicates." >&2
            exit 1
        fi
        ;;
    standard|std|b)
        BOOT_TYPE="standard"
        (( BOOT >= 1 )) || { echo "ERROR: -n must be >= 1" >&2; exit 1; }
        ;;
    *)
        echo "ERROR: -t must be 'ufboot' or 'standard' (got '$BOOT_TYPE')" >&2; exit 1 ;;
esac

# Paths
ALN=$(readlink -f "$ALN")
BASENAME=$(basename "$ALN")
BASENAME=${BASENAME%.*}
OUTDIR=${OUTDIR:-"iqtree_${BASENAME}"}
PREFIX=${PREFIX:-"$BASENAME"}
THREADS=${SLURM_CPUS_PER_TASK:-1}

# Build IQ-TREE arguments
IQ_ARGS=(
    -s "$ALN"
    -m "$MODEL"
    -T "$THREADS"
    --seed "$SEED"
    --prefix "${OUTDIR}/${PREFIX}"
)

if [[ "$BOOT_TYPE" == "ufboot" ]]; then
    IQ_ARGS+=( -B "$BOOT" -bnni )
else
    IQ_ARGS+=( -b "$BOOT" )
    echo "NOTE: -bnni only applies to ultrafast bootstrap; not used with standard bootstrap."
fi

[[ -n "$ALRT" ]] && IQ_ARGS+=( -alrt "$ALRT" )
[[ -n "$OUTGROUP" ]] && IQ_ARGS+=( -o "$OUTGROUP" )
$REDO                && IQ_ARGS+=( --redo )

# Dry run
if $DRY_RUN; then
    echo "Dry run — would execute:"
    printf '  iqtree'; printf ' %q' "${IQ_ARGS[@]}"; echo
    exit 0
fi


# Create output dir
mkdir -p "$OUTDIR"

# Log run info
echo "=============================================="
echo " IQ-TREE run"
echo "=============================================="
echo "Job ID:        ${SLURM_JOB_ID:-NA}"
echo "Node:          $(hostname)"
echo "Start:         $(date)"
echo "Conda env:     $CONDA_ENV"
echo "Binary:        $(command -v iqtree3)"
echo "Version:       $(iqtree3 --version 2>/dev/null | grep -m1 -i 'version' || echo unknown)"
echo "Alignment:     $ALN"
echo "Model:         $MODEL"
echo "Bootstrap:     $BOOT_TYPE x $BOOT"
echo "SH-aLRT:       ${ALRT:-off}"
echo "Outgroup:      ${OUTGROUP:-none}"
echo "Threads:       $THREADS"
echo "Output:        ${OUTDIR}/${PREFIX}.*"
echo "----------------------------------------------"
printf 'Command: %s' iqtree3; printf ' %q' "${IQ_ARGS[@]}"; echo
echo "=============================================="

# Run
iqtree3 "${IQ_ARGS[@]}"

echo "=============================================="
echo "Finished:      $(date)"
echo "Best model:    $(grep -m1 'Best-fit model' "${OUTDIR}/${PREFIX}.iqtree" 2>/dev/null | sed 's/.*: //' || echo 'see .iqtree')"
echo "ML tree:       ${OUTDIR}/${PREFIX}.treefile"
[[ "$BOOT_TYPE" == "ufboot" ]] && echo "UFBoot trees:  ${OUTDIR}/${PREFIX}.contree (consensus)"
[[ "$BOOT_TYPE" == "standard" ]] && echo "Boot trees:    ${OUTDIR}/${PREFIX}.boottrees / .contree"
echo "=============================================="
