"""Pack the Apple II binary and emulator into a standalone local player."""
import base64
import os
from pathlib import Path

license_path = Path(os.environ.get('APPLE2JS', 'build/apple2js')) / 'LICENSE'
program = base64.b64encode(Path('build/afterglow.bin').read_bytes()).decode()
js = Path('build/player.js').read_text().replace('</script', '<\\/script')
page = Path('player/index.html').read_text()
page = page.replace('__PROGRAM__', program).replace('__LICENSE__', license_path.read_text())
Path('dist/Afterglow.html').write_text(page.replace('__PLAYER__', js))
