#!/bin/bash

# --- Configuration ---
TOKEN="your_github_pat_here"
OWNER="your_username"
RESULTS_REPO="automation-results"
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
        # 4. Run second command
        echo "Running 'make score' in $REPO..."

        # Cleanup local repo copy
        cd ..
        rm -rf "tmp_$REPO"
    fi
done

echo "All commands finished. Preparing multi-file upload..."

# 5. Build the GitHub Tree for the single commit
# We use 'jq' here to build the complex JSON structure safely
TREE_JSON="[]"

for REPO in "${REPOS[@]}"; do
    FILE="${REPO}_results.txt"
    CONTENT=$(base64 -w 0 "$FILE")
    
    # Create a blob and get SHA
    BLOB_SHA=$(curl -s -H "Authorization: token $TOKEN" \
      -d "{\"content\":\"$CONTENT\",\"encoding\":\"base64\"}" \
      "https://api.github.com/repos/$OWNER/$RESULTS_REPO/git/blobs" | jq -r '.sha')

    # Add to our Tree array
    TREE_JSON=$(echo $TREE_JSON | jq ". += [{\"path\": \"$FILE\", \"mode\": \"100644\", \"type\": \"blob\", \"sha\": \"$BLOB_SHA\"}]")
done

# 6. Finalize: Get latest commit -> Create Tree -> Create Commit -> Update Ref
BASE_SHA=$(curl -s -H "Authorization: token $TOKEN" "https://api.github.com/repos/$OWNER/$RESULTS_REPO/git/refs/heads/$BRANCH" | jq -r '.object.sha')

NEW_TREE_SHA=$(curl -s -H "Authorization: token $TOKEN" \
  -d "{\"base_tree\": \"$BASE_SHA\", \"tree\": $TREE_JSON}" \
  "https://api.github.com/repos/$OWNER/$RESULTS_REPO/git/trees" | jq -r '.sha')

NEW_COMMIT_SHA=$(curl -s -H "Authorization: token $TOKEN" \
  -d "{\"message\": \"Consolidated results $(date)\", \"tree\": \"$NEW_TREE_SHA\", \"parents\": [\"$BASE_SHA\"]}" \
  "https://api.github.com/repos/$OWNER/$RESULTS_REPO/git/commits" | jq -r '.sha')

curl -s -X PATCH -H "Authorization: token $TOKEN" \
  -d "{\"sha\": \"$NEW_COMMIT_SHA\"}" \
  "https://api.github.com/repos/$OWNER/$RESULTS_REPO/git/refs/heads/$BRANCH"

echo "Success! All results pushed in one commit."