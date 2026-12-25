# name out w h zoom [at]
cd /tmp/lab/godot; [ -n "$6" ] && export AT=$6
DPLAN=$1 timeout 560 xvfb-run -a -s "-screen 0 2000x1300x24" godot --path . -s res://tools/sk_shot.gd -- /tmp/sk/r/$2.png $3 $4 $5 > /tmp/sk/$2.log 2>&1
grep -E "SCRIPT ERROR|MISSING|Parse Error" -A2 /tmp/sk/$2.log | head -12; ls -la /tmp/sk/r/$2.png
