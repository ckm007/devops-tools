#!/bin/bash

set -euo pipefail
trap 'echo "❌ ERROR: Script failed at line $LINENO"; exit 1' ERR

# =========================================================
# INTRO
# =========================================================

echo "=============================================="
echo " GitHub Access Clone Tool (v5 - FINAL)"
echo "=============================================="
echo ""
echo "Steps:"
echo "1. Clone visible team memberships"
echo "2. Enforce repo-level permission parity"
echo "3. Fix mismatched permissions"
echo "4. Run final parity check"
echo ""

# =========================================================
# INPUT
# =========================================================

read -p "Enter GitHub Org: " ORG
read -p "Enter OLD username: " OLD_USER
read -p "Enter NEW username: " NEW_USER

read -p "Dry run? (true/false) [true]: " DRY_RUN
DRY_RUN=${DRY_RUN:-true}

PARALLELISM=10

# =========================================================
# VALIDATION
# =========================================================

echo ""
echo "🔍 Validating..."

gh auth status >/dev/null || { echo "❌ gh not authenticated"; exit 1; }
gh api /orgs/$ORG >/dev/null || { echo "❌ Org invalid"; exit 1; }
gh api /orgs/$ORG/members/$OLD_USER >/dev/null || { echo "❌ OLD user not in org"; exit 1; }

echo "⚠️ Ensure NEW user accepted invite + SSO"
echo "✅ Validation OK"

read -p "Proceed? (yes/no): " CONFIRM
[[ "$CONFIRM" == "yes" ]] || exit 1

# =========================================================
# SETUP
# =========================================================

ERROR_COUNT=0
MISMATCH=0

retry() {
  local n=0
  until "$@"; do
    ((n++))
    ((n>=3)) && return 1
    sleep 2
  done
}

safe_run() {
  if [ "$DRY_RUN" = "true" ]; then
    echo "[DRY-RUN] $1"
    return 0
  fi

  if ! retry eval "$1"; then
    echo "❌ FAILED: $1"
    ERROR_COUNT=$((ERROR_COUNT+1))
  fi
}

# =========================================================
# STEP 1: TEAM CLONE
# =========================================================

echo ""
echo "🔹 STEP 1: Cloning team memberships..."

teams=$(gh api /orgs/$ORG/teams --jq '.[].slug')

for team in $teams; do
  members=$(gh api /orgs/$ORG/teams/$team/members --jq '.[].login' 2>/dev/null || true)

  if echo "$members" | grep -wq "$OLD_USER"; then
    role=$(gh api /orgs/$ORG/teams/$team/memberships/$OLD_USER --jq '.role' 2>/dev/null || echo "member")

    echo "✔ TEAM: $team ($role)"

    safe_run "gh api --method PUT /orgs/$ORG/teams/$team/memberships/$NEW_USER -f role=$role"
  fi
done

# =========================================================
# STEP 2: REPO PARITY FIX (CRITICAL)
# =========================================================

echo ""
echo "🔹 STEP 2: Fixing repo permissions..."

repos=$(gh api /orgs/$ORG/repos --jq '.[].name')

for repo in $repos; do
  old_role=$(gh api /repos/$ORG/$repo/collaborators/$OLD_USER/permission \
    --jq '.role_name' 2>/dev/null || echo "none")

  new_role=$(gh api /repos/$ORG/$repo/collaborators/$NEW_USER/permission \
    --jq '.role_name' 2>/dev/null || echo "none")

  if [ "$old_role" != "none" ]; then
    echo "✔ REPO: $repo OLD=$old_role NEW=$new_role"

    if [ "$old_role" != "$new_role" ]; then
      echo "⚡ Fixing → $repo ($old_role)"
      safe_run "gh api --method PUT /repos/$ORG/$repo/collaborators/$NEW_USER -f permission=$old_role"
    fi
  fi
done

# =========================================================
# STEP 3: PARITY CHECK
# =========================================================

echo ""
echo "🔍 STEP 3: Final parity check..."

for repo in $repos; do
  old_role=$(gh api /repos/$ORG/$repo/collaborators/$OLD_USER/permission \
    --jq '.role_name' 2>/dev/null || echo "none")

  new_role=$(gh api /repos/$ORG/$repo/collaborators/$NEW_USER/permission \
    --jq '.role_name' 2>/dev/null || echo "none")

  if [ "$old_role" != "$new_role" ]; then
    echo "❌ MISMATCH: $repo OLD=$old_role NEW=$new_role"
    MISMATCH=1
  fi
done

# =========================================================
# RESULT
# =========================================================

echo ""
echo "=============================================="

if [ "$MISMATCH" -eq 0 ] && [ "$ERROR_COUNT" -eq 0 ]; then
  echo "✅ SUCCESS: Access fully matched"
  exit 0
else
  echo "❌ FAILURE:"
  echo "- Parity mismatches: $MISMATCH"
  echo "- Errors: $ERROR_COUNT"
  echo ""
  echo "👉 Likely cause: team permission overriding repo"
  exit 1
fi
