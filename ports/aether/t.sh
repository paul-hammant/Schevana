S=/tmp/claude-0/s/726087059202/scratchpad
cd /home/user/Schevana; scheme --script tools/aether.ss $1 || exit
ae build $2 --lib ports/aether/lib --lib vendor/aether-ui -o $S/t > $S/b.log 2>&1 || { grep -A5 error $S/b.log | head -${3:-40}; exit 1; }

