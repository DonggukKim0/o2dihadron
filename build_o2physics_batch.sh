#!/bin/bash
#SBATCH --job-name=build-o2physics
#SBATCH --account=project_2003112
#SBATCH --partition=medium
#SBATCH --time=24:00:00
#SBATCH --mem=128G
#SBATCH --cpus-per-task=4
#SBATCH --output=build_o2physics_%j.log
#SBATCH --error=build_o2physics_%j.err

# Build O2Physics on host system using SLURM batch job
# This provides much more memory than interactive sessions

echo "Starting O2Physics build at $(date)"
echo "Allocated memory: 128G"
echo "CPUs: 4"
echo "Job ID: $SLURM_JOB_ID"

# Enter container with enough resources
cd /scratch/project_2003154/containers

# Use shell mode instead of exec to get writable access
apptainer shell --fakeroot --writable O2Physics_DJ <<'EOF'
    export CXXFLAGS='-O2 -g0 -fno-var-tracking-assignments -pipe'
    export CFLAGS='-O2 -g0 -pipe'
    export LDFLAGS='-Wl,--no-keep-memory -Wl,--reduce-memory-overheads'

    # Go to alice build directory (inside container it's in home dir)
    cd /users/dojkim/alice
    BUILD_DIR="/users/dojkim/alice"

    echo "Build directory: $BUILD_DIR"
    echo "Directory contents:"
    ls -la

    echo "Checking alidist..."
    ls -la alidist/ | head -10

    # Verify alidist is a git repo (required by aliBuild)
    if [ -d "alidist/.git" ]; then
        echo "alidist is a valid git repository"
        cd alidist
        git rev-parse --git-dir
        git log -1 --oneline
        cd ..
    else
        echo "WARNING: alidist is not a git repository, initializing..."
        cd alidist
        git init
        git add .
        git commit -m "Initial commit for aliBuild"
        cd ..
    fi

    # Build with limited parallelism to control memory
    echo "Starting aliBuild at $(date)"
    aliBuild build O2Physics --defaults o2 -j 2 --debug 2>&1 | tee build.log

    # Check if build succeeded
    if [ $? -eq 0 ]; then
        echo 'O2Physics build completed successfully'
        export ALIBUILD_WORK_DIR=$BUILD_DIR/sw
        alienv q | grep O2Physics
    else
        echo 'O2Physics build FAILED'
        tail -50 build.log
        exit 1
    fi

    exit
EOF

echo "Build job finished at $(date)"
