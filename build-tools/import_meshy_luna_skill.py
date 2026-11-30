"""Import the supplied animation-only 60 fps Meshy Luna II ZIP in Blender.
Run Blender --background --python this_file -- path-to-zip.
The source ZIP stays external; no duplicate mesh or texture is imported.
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_meshy_combos_blender as retarget

archive = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
retarget.OUT = retarget.ROOT / 'design/animation-lab/monje-luna-skill'
retarget.VISUAL_BEATS['monje_luna_2'] = []
retarget.run('monje_luna_2', archive)
