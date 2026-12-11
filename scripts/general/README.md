# General bioinformatics scripts

Scripts for miscellaneous bioinformatics tasks, such as compression and decompression of data.

### compress.sh
```
Archive and compress a directory on the HPC into a single .tar.gz using
multi-threaded pigz. The original directory is left in place.

  1. Check the input directory exists
  2. Create a .tar.gz of the directory with tar + pigz
     (threads taken from --cpus-per-task)
  3. Report success and the output archive size, or exit with an error

Requirements:
  - Conda environment with pigz (archive)
  - Free disk space for the compressed archive alongside the original data

Input:
  - Path to the directory to compress, with no trailing slash (INPUT_DIR)

Main outputs (in the parent directory of INPUT_DIR):
  - <INPUT_DIR name>.tar.gz, containing the directory itself as its top level
    e.g. /path/to/data/folder -> /path/to/data/folder.tar.gz
  - SLURM logs (in the submission directory):
    compress_<jobid>.out, compress_<jobid>.err

Usage:
  Set INPUT_DIR to the directory to compress, then:
  sbatch compress.sh

version: 1.0
```


### decompress.sh
```
Decompress and extract a .tar.gz archive on the HPC using multi-threaded
pigz, keeping the original archive.

  1. Decompress the .tar.gz to an intermediate .tar (pigz, 8 threads)
  2. Extract the .tar into the same directory as the input archive
  3. Remove the intermediate .tar after decompression

Requirements:
  - Conda environment with pigz (archive)
  - Free disk space for both the intermediate .tar and the extracted
    contents alongside the original archive

Input:
  - Absolute path to a .tar.gz archive (INPUT_ARCHIVE)

Main outputs (in the input archive's directory):
  - Extracted archive contents
  - Original .tar.gz is kept (pigz -k)
  - SLURM logs: decompress_<jobid>.out, decompress_<jobid>.err

Usage:
  Set INPUT_ARCHIVE to the absolute path of the archive, then:
  sbatch decompress.sh

version: 1.0
```



### iq-tree.sh
```
Infer a maximum-likelihood phylogeny from a single multiple sequence
alignment with IQ-TREE 3, using ModelFinder to select the best-fit
substitution model and a user-defined number of bootstrap replicates.
 
  1. Checks the arguments (alignment exists, replicate counts are valid, etc.)
  2. Run ModelFinder Plus (-m MFP) and the ML tree search, with:
     - ultrafast (-B, >= 1000 replicates, plus -bnni) OR standard (-b)
       bootstrap
     - optional SH-aLRT test (-alrt, >= 1000 replicates)
     - optional outgroup rooting (-o)
     (threads taken from --cpus-per-task)
  3. Report the best-fit model and output tree paths
 
Requirements:
  - IQ-TREE 3 (iqtree3) on PATH: activate the conda environment
    containing it before submitting (e.g. conda activate phylogenetics)
  - Aligned sequences (FASTA, PHYLIP or NEXUS)
 
Input:
  -i  Alignment file (required)
  -n  Number of bootstrap replicates (required)
  -t  Bootstrap type: 'ufboot' (default; needs -n >= 1000) OR 'standard'
  -m  Model (default: MFP)
  -a  SH-aLRT replicates, >= 1000 (default: off)
  -o  Outgroup taxon/taxa, comma-separated (optional)
  -d  Output directory (default: iqtree_<alignment name>)
  -p  Output prefix (default: <alignment name>)
  -r  Random seed (default: 12345)
  -f  Overwrite a previous run (--redo); otherwise IQ-TREE resumes
      from its checkpoint
  -x  Dry run: print the IQ-TREE command and exit
  -h  Show help
 
Main outputs (in iqtree_<alignment name>/ unless -d is set):
  - <prefix>.treefile   ML tree with bootstrap (and SH-aLRT, if run)
                        support values
  - <prefix>.contree    Bootstrap consensus tree
  - <prefix>.iqtree     Run report, including the best-fit model
  - <prefix>.log        Full IQ-TREE log
  - <prefix>.boottrees  Bootstrap trees (standard bootstrap only)
  - SLURM logs (in the submission directory):
    iq-tree_<jobid>.out, iq-tree_<jobid>.err
 
Usage:
  conda activate phylogenetics
  sbatch iq-tree.sh -i aln.fasta -n 1000
  sbatch iq-tree.sh -i aln.fasta -n 10000 -a 1000 -o "TaxonA,TaxonB"
  sbatch iq-tree.sh -i aln.fasta -n 100 -t standard
  sbatch --cpus-per-task=16 --mem=32G iq-tree.sh -i aln.fasta -n 5000
 
version: 1.0
```
