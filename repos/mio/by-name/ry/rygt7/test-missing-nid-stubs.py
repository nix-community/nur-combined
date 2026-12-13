"""Checks that missing-nid-stubs.py makes a game start that would otherwise fail.

The fixture copies the real failure: an executable imports NIDs, one library
provides one of them, and the loader stops with "undefined symbol" on the first
NID nothing provides. The test runs the real dynamic linker with the generated
stubs, so it exercises symbol resolution, not just the generator's output.
"""

import os
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
CC = shlex.split(os.environ.get('CC', 'cc'))
PROVIDED = 'aabccddeeff'  # 11 characters, like every PS4 NID
MISSING = ['b0xyllnVY-I', 'PVT+fuoS9gU']


def cc(*arguments):
    subprocess.run(CC + list(arguments), check=True)


def main():
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        libs = work / 'libs'
        libs.mkdir()

        (work / 'provided.c').write_text(
            'long provided(void) __asm__("\\"' + PROVIDED + '\\"");\n'
            'long provided(void) { return 7; }\n'
        )
        cc('-shared', '-fPIC', '-Wl,-soname,libProvided.prx',
           '-o', str(libs / 'libProvided.prx'), str(work / 'provided.c'))

        # The game is a shared object, as it is for the runtime that loads the
        # ported image; the launcher resolves every import at load time.
        game = libs / 'game.prx'
        source = ['#include <stdio.h>',
                  'extern long provided(void) __asm__("\\"' + PROVIDED + '\\"");']
        source += ['extern long missing' + str(i) + '(void) __asm__("\\"' + nid + '\\"");'
                   for i, nid in enumerate(MISSING)]
        source += ['int run(void) {',
                   '  if (provided() != 7) return 1;']
        source += ['  fprintf(stderr, "called ' + nid + '\\n"); if (missing' + str(i) +
                   '() != 0) return 2;' for i, nid in enumerate(MISSING)]
        source += ['  return 0;', '}']
        (work / 'game.c').write_text('\n'.join(source) + '\n')
        cc('-shared', '-fPIC', '-o', str(game), str(work / 'game.c'),
           '-L' + str(libs), '-l:libProvided.prx', '-Wl,-rpath,$ORIGIN')

        launcher = work / 'launch'
        (work / 'launch.c').write_text(
            '#include <dlfcn.h>\n#include <stdio.h>\n'
            'int main(int argc, char** argv) {\n'
            '  void* game = dlopen(argv[1], RTLD_NOW);\n'
            '  if (!game) { fprintf(stderr, "%s\\n", dlerror()); return 1; }\n'
            '  int (*run)(void) = (int (*)(void))dlsym(game, "run");\n'
            '  return run();\n'
            '}\n')
        cc('-o', str(launcher), str(work / 'launch.c'), '-ldl')

        # Without the stubs this is the error the game build reports.
        broken = subprocess.run([str(launcher), str(game)], capture_output=True, text=True)
        assert broken.returncode != 0, broken
        assert any('undefined symbol: ' + nid in broken.stderr for nid in MISSING), broken.stderr

        stub_source = work / 'missing-nids.c'
        subprocess.run([sys.executable, str(HERE / 'missing-nid-stubs.py'),
                        str(game), str(libs), str(stub_source)],
                       check=True, capture_output=True, text=True)
        generated = stub_source.read_text()
        for nid in MISSING:
            assert '"' + nid + '"' in generated, nid
        assert PROVIDED not in generated, 'a provided NID was stubbed'

        stubs = libs / 'libMissingNids.prx'
        cc('-shared', '-fPIC', '-Wl,-soname,libMissingNids.prx',
           '-o', str(stubs), str(stub_source))

        fixed = subprocess.run([str(launcher), str(game)], capture_output=True, text=True,
                               env=os.environ | {'LD_PRELOAD': str(stubs)})
        assert fixed.returncode == 0, (fixed.returncode, fixed.stderr)
        for i, nid in enumerate(MISSING):
            assert 'called ' + nid in fixed.stderr, fixed.stderr
            assert '[stub] ' + nid in fixed.stderr, fixed.stderr


if __name__ == '__main__':
    main()
