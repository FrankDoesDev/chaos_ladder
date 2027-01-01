"""Builds the game's models.  blender -b --python art/pipeline/build.py -- [names]
Without names everything is built. The result lands in assets/models, one .glb each."""
import sys, os, importlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for module in ("enemies", "enemies2", "hero", "gear", "relics", "relics2", "deep", "roof"):
    if not os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), module + ".py")): continue
    m = importlib.import_module(module)
    for make in m.ALL:
        name = make.__name__
        if not want or module in want or name in want: make()
