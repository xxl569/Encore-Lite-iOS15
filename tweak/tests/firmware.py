#!/usr/bin/env python3
"""Exercise the Sileo dependencies and install-time OS checks without a phone."""
import io
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import build  # noqa: E402
import repo  # noqa: E402


def check(architecture):
    deb = build.package(architecture, {})
    depends = next(line for line in repo.control(deb).splitlines() if line.startswith('Depends: '))
    deps = depends.removeprefix('Depends: ').split(', ')
    assert [dep for dep in deps if dep.startswith('firmware')] == ['firmware (>= 16.0)'], (architecture, deps)

    data = subprocess.check_output(['ar', '-p', deb, 'control.tar.xz'])
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        script = archive.extractfile('./preinst').read().decode()
        assert archive.getmember('./preinst').mode == 0o755
    # Shell functions take precedence over commands in the jailbreak's PATH.
    script = 'uname() { printf "%s\\n" "$RELEASE"; return "$STATUS"; }\n' + script
    supported = ['22.0.0', '22.3.0', '22.6.0'] + (['23.0.0', '23.1.0', '23.2.0', '23.3.0'] if build.JAILBREAKS[architecture][2] else [])
    for release in ['', '21.6.0', '22.0.0', '22.3.0', '22.6.0', '23.0.0', '23.1.0', '23.2.0', '23.3.0', '23.4.0', '23.6.0', '23.30.0', '24.1.0', '25.0.0', '26.0.0', '23.x']:
        for status in (0, 1):
            result = subprocess.run(['/bin/sh', '-c', script, 'preinst', 'install'],
                                    env={'RELEASE': release, 'STATUS': str(status)}, capture_output=True, text=True)
            accepted = status == 0 and release in supported
            assert result.returncode == (0 if accepted else 1), (architecture, release, status, result.stderr)
            if not accepted:
                assert 'iOS 16' in result.stderr, result.stderr
                assert (release if release and not status else 'Could not determine') in result.stderr, result.stderr
    print(deb.name, 'firmware dependency and Darwin release checks passed')


def main():
    with tempfile.TemporaryDirectory() as folder:
        build.OUT = Path(folder)
        for architecture in build.JAILBREAKS:
            check(architecture)


if __name__ == '__main__':
    main()
