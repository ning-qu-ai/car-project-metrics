#!/bin/bash
# Run this script once from your terminal to push to GitHub.
# Usage: bash push-to-github.sh <your-github-token>

GITHUB_TOKEN="${1:-$GITHUB_TOKEN}"

if [ -z "$GITHUB_TOKEN" ]; then
  echo "Usage: bash push-to-github.sh <your-github-token>"
  exit 1
fi

REPO_NAME="car-project-metrics"

# Get your GitHub username
echo "Fetching GitHub username..."
GITHUB_USER=$(curl -s -H "Authorization: token $GITHUB_TOKEN" https://api.github.com/user | python3 -c "import json,sys; print(json.load(sys.stdin)['login'])")
echo "Logged in as: $GITHUB_USER"

# Create the GitHub repo
echo "Creating repo $REPO_NAME..."
curl -s -X POST \
  -H "Authorization: token $GITHUB_TOKEN" \
  -H "Content-Type: application/json" \
  https://api.github.com/user/repos \
  -d "{\"name\": \"$REPO_NAME\", \"description\": \"Reliability and performance metric tools for the Applied Car dogfood program\", \"private\": false}" \
  | python3 -c "import json,sys; r=json.load(sys.stdin); print('Repo:', r.get('html_url', r.get('message','')))"

# Push
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

git init
git add .
git commit -m "Initial commit: MTBF stranding metric planner"
git branch -M main
git remote remove origin 2>/dev/null || true
git remote add origin "https://$GITHUB_USER:$GITHUB_TOKEN@github.com/$GITHUB_USER/$REPO_NAME.git"
git push -u origin main

echo ""
echo "Done! https://github.com/$GITHUB_USER/$REPO_NAME"
