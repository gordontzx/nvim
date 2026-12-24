#!/bin/bash
# Used by <leader>r in C++ files: runs the given program with the clipboard as input,
# showing the first lines of that input, then the output and the exit code.
name=$(basename "$1")
echo "── $name: input (clipboard) ──"
wl-paste | awk 'NR <= 5; END { if (NR > 5) print "... (" NR " lines)" }'
echo "── output ──"
wl-paste | "$1"
echo "── exit code $? ──"
