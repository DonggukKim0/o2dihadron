# How to install?

## 1. Build sandbox container from base image
```bash
cd /scratch/project_2003154/containers
apptainer build --fakeroot --sandbox O2Physics_DJ Ubuntu2204_O2Physics.sif
```

## 2. Build O2Physics inside container (one-time setup, takes 4-8 hours)
```bash
# Enter writable container
apptainer shell --fakeroot --writable O2Physics_DJ

# Inside container:
export ALIBUILD_WORK_DIR=/users/dojkim/alice/sw

# Clone alidist (build recipes)
cd /root  # or another writable location
git clone https://github.com/alisw/alidist

# Initialize git in alidist (required!)
# to cure the error:Cannot find SCM directory in alidist.
cd alidist
git rev-parse --git-dir
git log -1 --oneline
cd ..

# Configure git (required by aliBuild)
git config --global user.email "djkim@jyu.fi"
git config --global user.name "DJ Kim"

# Build O2Physics (takes 4-8 hours, use screen/tmux recommended)
ulimit -v 4194304  # in KB (4GB) 
aliBuild build O2Physics --defaults o2 -j 2

# After build completes, test it
alienv q | grep O2Physics
alienv enter O2Physics/latest

exit
```

Reference: https://aliceo2group.github.io/analysis-framework/docs/gettingstarted/installing.html


## 3. Use the container for analysis (after O2Physics is built)

### Interactive mode
```bash
cd /scratch/project_2003154/DJWork/pythia_iaa/o2dihadron

# Enter the container with bind mount
apptainer shell \
  --bind /scratch/project_2003154:/scratch/project_2003154 \
  --pwd /scratch/project_2003154/DJWork/pythia_iaa/o2dihadron \
  /scratch/project_2003154/containers/O2Physics_DJ

# Inside container: Load O2Physics environment
alienv enter O2Physics/latest

# Now you have access to ROOT with O2Physics libraries
root --version

# Run correlation analysis
./run_correlation.sh \
  --filelist ../output/input_trees_all_hadrons_1440000000evt.txt \
  --output output_corr_all_hadrons.root \
  --centrality 5 \
  --mixed 100

# Or run the full workflow for all modes
./z02.run_all_correlations.sh

# Exit
exit
```

### Batch mode (SLURM)
```bash
#!/bin/bash
#SBATCH --job-name=corr-analysis
#SBATCH --account=project_2003112
#SBATCH --partition=medium
#SBATCH --time=12:00:00
#SBATCH --mem=16G

cd /scratch/project_2003154/DJWork/pythia_iaa/o2dihadron

apptainer exec \
  --bind /scratch/project_2003154:/scratch/project_2003154 \
  /scratch/project_2003154/containers/O2Physics_DJ \
  bash -c "alienv setenv O2Physics/latest -c bash -c 'cd $(pwd) && ./z02.run_all_correlations.sh'"
```