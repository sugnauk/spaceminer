bump: minor
- Animated loading screen: the splash comes to life (pulsing mining beam, sparks, glinting star) with a real progress bar while the first planet's art loads and shaders warm up, so play starts smooth instead of freezing for a second.
- The browser version has a matching animated loading page that shows download progress in MB.
- No more freeze on the first zoom out to the orbital view (about 1.4 s before), or when arriving at a planet (about 0.55 s before): the next planet is prepared while the jump tunnel plays, and travelling within a system now uses the tunnel too.
- Mining with a big fleet costs less: asteroid carving shares a per-frame budget, and rock volume data loads from a small baked cache instead of being decoded at run time.
- The space simulation steps 10 times a second while you're inside the exchange or racing, leaving the frame to the scene on screen.
