#!/usr/bin/env bash
# CLO-6295: time e2fsck -fn on the sticky disk mounted at a path, with and without node-agent's 256 MiB memory cap.
# The filesystem is frozen first so the journal is written back and e2fsck sees what node-agent will see.
# Usage: clo6295-fsck-probe.sh <label> <path>
set -u
label=$1
target=$2
dev=$(findmnt -no SOURCE -T "$target")
mnt=$(findmnt -no TARGET -T "$target")
echo "PROBE|label=$label|target=$target|mount=$mnt|dev=$dev"
if [ "$mnt" = "/" ]; then
  echo "PROBE|label=$label|skipped=not a sticky disk"
  exit 0
fi
df -h "$mnt"
df -i "$mnt"
if [ "$mnt" = "/var/lib/docker" ]; then
  sudo systemctl stop docker.socket docker containerd 2>/dev/null
fi
sudo sync
sudo fsfreeze -f "$mnt"
sudo dumpe2fs -h "$dev" 2>/dev/null | grep -E '^(Filesystem features|Inode count|Free inodes|Block count|Free blocks|Flex block group size):'

run() {
  local name=$1
  shift
  echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null
  local start end rc
  start=$(date +%s%N)
  sudo timeout 600 "$@" /sbin/e2fsck -fn -tt "$dev" >"/tmp/fsck-$label-$name.log" 2>&1
  rc=$?
  end=$(date +%s%N)
  echo "PROBE|label=$label|run=$name|rc=$rc|seconds=$(( (end - start) / 1000000000 ))"
  grep -E '^Pass [0-9]+: (Memory used|I/O read)|^Peak memory|^Memory used|files \(' "/tmp/fsck-$label-$name.log" | tail -14
}

run plain env
run mem256 systemd-run --quiet --pipe --wait --collect -p MemoryMax=256M
sudo fsfreeze -u "$mnt"
if [ "$mnt" = "/var/lib/docker" ]; then
  sudo systemctl start docker
fi
exit 0
