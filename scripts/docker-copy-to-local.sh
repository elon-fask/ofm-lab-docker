#!/usr/bin/env bash
set -uo pipefail

# Colors
B=$'\033[1m' G=$'\033[32m' Y=$'\033[33m' R=$'\033[31m' C=$'\033[36m' N=$'\033[0m'

info() { printf "${C}[i INFO]${N} %s\n" "$*"; }
ok() { printf "${G}[✓ DONE]${N} %s\n" "$*"; }
fail() { printf "${R}[✗ FAIL]${N} %s\n" "$*"; }

# ─── Welcome ────────────────────────────────────────────────────────
echo ""
echo "${B}╔══════════════════════════════════════════════════════════════╗${N}"
echo "${B}║        Docker Container → Local Machine Copy Tool            ║${N}"
echo "${B}╚══════════════════════════════════════════════════════════════╝${N}"
echo ""

# ─── List running containers ────────────────────────────────────────
info "Running containers:"
docker ps --format "  • {{.Names}}"
echo ""

# ─── Ask for container name ─────────────────────────────────────────
read -p "Enter container name (e.g. lab-open-webui): " CONTAINER_NAME
if [[ -z "$CONTAINER_NAME" ]]; then
  fail "Container name is required"
  exit 1
fi

# Check if container exists/running
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  fail "Container '$CONTAINER_NAME' is not running or doesn't exist"
  exit 1
fi

# ─── Ask for source path inside container ───────────────────────────
echo ""
echo "Enter the FULL path to the folder/file INSIDE the container:"
echo "  Example: /home/user/my-project"
read -p "Source path: " SOURCE_PATH

if [[ -z "$SOURCE_PATH" ]]; then
  fail "Source path is required"
  exit 1
fi

# ─── Ask for destination path ────────────────────────────────────────
echo ""
echo "Enter destination folder on your local machine:"
echo "  Leave EMPTY to copy here → $(pwd)"
read -p "Destination: " DEST_PATH

# Default to current directory
if [[ -z "$DEST_PATH" ]]; then
  DEST_PATH="$(pwd)"
  info "Using current directory as destination: $DEST_PATH"
fi

# Ensure destination exists
mkdir -p "$DEST_PATH"

# ─── Preview what will happen ────────────────────────────────────────
echo ""
echo "${B}─────────────────── SUMMARY ──────────────────${N}"
echo "  From container:  $CONTAINER_NAME:$SOURCE_PATH"
echo "  To local:       $DEST_PATH"
echo "${B}──────────────────────────────────────────────${N}"
read -p "Proceed? [Y/n] " CONFIRM
CONFIRM=${CONFIRM:-Y}

if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
  info "Cancelled — no changes made"
  exit 0
fi

# ─── Perform the copy ───────────────────────────────────────────────
echo ""
info "Copying... this may take a moment depending on file size..."

docker cp "$CONTAINER_NAME:$SOURCE_PATH" "$DEST_PATH"

if [[ $? -eq 0 ]]; then
  ok "Copy completed successfully!"
  echo ""
  DEST_NAME=$(basename "$SOURCE_PATH")
  echo "📂 Location: $DEST_PATH/$DEST_NAME"
  echo ""
  info "Next steps:"
  echo "  cd $DEST_PATH/$DEST_NAME"
  echo "  git status"
  echo "  git add ."
  echo "  git commit -m 'Import project from container'"
else
  fail "Copy failed — check paths and permissions"
  exit 1
fi
