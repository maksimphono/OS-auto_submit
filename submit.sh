#!/bin/bash

# --- Configuration ---
TOKEN="your_github_pat_here"
OWNER="maksimphono"
RESULTS_REPO="OS-auto_submit"
BRANCH="main"

# List of repositories to pull from
REPOS=("OS-Labs-lab1" "OS-Labs-lab3" "OS-Labs-lab5")

# Files to store results
declare -A RESULT_FILES

echo "Starting automation sequence..."

for REPO in "${REPOS[@]}"; do
    echo "--- Processing $REPO ---"
    
    # 1. Pull the repository
    if [ -d "$REPO" ]; then
        cd "$REPO"
        
        # Capture the SHA before pulling
        OLD_HEAD=$(git rev-parse HEAD)
        
        echo "Updating $REPO..."
        git pull origin "$BRANCH"
        
        # Count the difference
        # HEAD@{1} is a special notation for "where I was before the pull"
        NEW_COMMITS_COUNT=$(git rev-list --count $OLD_HEAD..HEAD)
        
        echo "Pulled $NEW_COMMITS_COUNT new commits."
        cd ..
    else
        echo "Cloning $REPO for the first time..."
        git clone "https://$TOKEN@github.com/$OWNER/$REPO.git"
        NEW_COMMITS_COUNT=1
    fi

    # 2. Run first command

    if [[ $NEW_COMMITS_COUNT -gt 0 ]]; then
        echo "Running 'make submit' in $REPO..."
    fi
done

echo "All commands finished. Preparing multi-file upload..."
