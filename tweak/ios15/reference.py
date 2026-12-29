#!/usr/bin/env python3
"""从目标 iOS 固件的 dyld_shared_cache 提取真实符号导出表与 .tbd 存根。

用法:
  python3 tweak/ios15/reference.py 15.6 <包含 dyld_shared_cache_arm64 或 arm64e 的目录>
  python3 tweak/ios15/reference.py 18.6 <包含 dyld_shared_cache_arm64e 的目录>

输出:
  build/ios15/ref/<version>/{tbds, have.txt}
  build/ios15/sdk.txt
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
import build_ios16_tbds as stubs  # noqa: E402


def names(path: Path) -> set[str]:
    text, out = path.read_text(errors='ignore'), set()
    for kind, body in re.findall(r"(symbols|weak-symbols|thread-local-symbols|objc-classes|objc-eh-types|objc-ivars):\s*\[(.*?)\]", text, re.S):
        for a, b in re.findall(r"'([^']+)'|([^\s,']+)", body):
            name = a or b
            if kind == 'objc-classes':
                out |= {'_OBJC_CLASS_$_' + name, '_OBJC_METACLASS_$_' + name}
            elif not name.startswith('$ld$'):
                out.add(name)
    return out


def every(files) -> set[str]:
    out = set()
    with ThreadPoolExecutor(6) as pool:
        for found in pool.map(names, files):
            out |= found
    return out


def public(path, wanted=stubs.wanted):
    """包含 /usr/lib/lib*.dylib 与全部公开框架、Swift overlay。"""
    return wanted(path) or re.fullmatch(r'/usr/lib/lib[^/]+\.dylib', path) is not None


def find_cache(folder: Path) -> Path:
    """自动探测 arm64 或 arm64e 主缓存文件（兼容 A11 arm64 与 A12+ arm64e）。"""
    for candidate in ('dyld_shared_cache_arm64', 'dyld_shared_cache_arm64e'):
        direct = folder / candidate
        if direct.is_file():
            return direct
    for candidate in ('dyld_shared_cache_arm64', 'dyld_shared_cache_arm64e'):
        found = sorted(folder.rglob(candidate))
        if found:
            return found[0]
    raise FileNotFoundError(f'No dyld_shared_cache_arm64(e) found under {folder}')


def main():
    version, folder = sys.argv[1], Path(sys.argv[2]).resolve()
    here = ROOT / 'build/ios15/ref' / version
    here.mkdir(parents=True, exist_ok=True)
    cache = find_cache(folder)
    stubs.OUT, stubs.wanted = here / 'tbds', public
    sys.argv = ['reference.py', '--cache', str(cache)]
    stubs.main()
    images = sorted(stubs.dsc.Cache(str(cache)).by_path)
    (here / 'tbds/_cache_images.txt').write_text('\n'.join(images) + '\n')
    have = every((here / 'tbds').glob('*.tbd'))
    (here / 'have.txt').write_text('\n'.join(sorted(have)))
    sdk = ROOT / 'build/ios15/sdk.txt'
    if not sdk.exists():
        base = Path(subprocess.check_output(['xcrun', '--show-sdk-path'], text=True).strip())
        sdk.write_text('\n'.join(sorted(every(
            p for d in ('System/iOSSupport', 'System/Library/Frameworks', 'System/Library/SubFrameworks', 'usr/lib')
            for p in (base / d).rglob('*.tbd') if not p.is_symlink()
        ))))
    print(f'[ios15/reference] {version}: cache={cache.name}, images={len(images)}, symbols={len(have)}')


if __name__ == '__main__':
    main()
