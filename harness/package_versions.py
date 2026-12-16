"""Check that the Source, Windows and Web candidate packages name one version (#1018). Stdlib only; read-only."""
import argparse
import re
import sys
import zipfile

from harness import release


def _member(names, name):
    hits = [n for n in names if n == name or n.endswith('/' + name)]
    if len(hits) != 1: raise ValueError(f'expected one {name} in the package, found {len(hits)}')
    return hits[0]


def _names(text, version):
    # Same boundary rule as release.check_versions: 1.0.0 is not named by 1.0.01.
    return re.search(r'(?<![\w-])' + re.escape(version) + r'(?![\w-])', text) is not None


def check_packages(archives):
    """archives maps 'Source', 'Windows' and 'Web' to zip paths. The Source zip's project.godot gives the version;
    every package's player documents must name it. Returns the version or raises ValueError listing each mismatch."""
    missing = [k for k in ('Source', 'Windows', 'Web') if k not in archives]
    if missing: raise ValueError('Missing package: ' + ', '.join(missing))
    version, problems, docs = None, [], {}
    for kind in ('Source', 'Windows', 'Web'):
        with zipfile.ZipFile(archives[kind]) as z:
            names = [n for n in z.namelist() if not n.endswith('/')]
            if kind == 'Source':
                godot = z.read(_member(names, 'project.godot')).decode('utf-8')
                m = re.search(r'^config/version="([^"]+)"', godot, re.M)
                if not m: raise ValueError('Source package project.godot has no config/version')
                version = m.group(1)
            docs[kind] = {d: z.read(_member(names, d)).decode('utf-8') for d in release.VERSION_DOCS}
    for kind, found in docs.items():
        for doc, text in found.items():
            if not _names(text, version): problems.append(f'{kind}: {doc} does not name {version}')
    if problems: raise ValueError('; '.join(problems))
    return version


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    for kind in ('Source', 'Windows', 'Web'):
        parser.add_argument('--' + kind.lower(), required=True, help=f'{kind} package zip')
    args = parser.parse_args(argv)
    try:
        version = check_packages({k: getattr(args, k.lower()) for k in ('Source', 'Windows', 'Web')})
    except (ValueError, zipfile.BadZipFile, KeyError, OSError) as e:
        print(f'FAIL: {e}', file=sys.stderr)
        return 1
    print(f'OK: Source, Windows and Web packages name {version}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
