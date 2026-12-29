"""Local package integrity and startup checks; never certifies product acceptance."""
from pathlib import Path
import argparse
import os
import tempfile
import zipfile
from .core import ROOT, digest, execute, now, source_digest, write_json
from .release import pck_files


def files(directory):
    directory=Path(directory)
    return {p.relative_to(directory).as_posix():digest(p.read_bytes())
            for p in sorted(directory.rglob('*')) if p.is_file()}


def verify_zip(archive, expected):
    """Extract to a new temporary directory, reject traversal/duplicates, compare all bytes."""
    with tempfile.TemporaryDirectory() as temp:
        root=Path(temp).resolve()
        with zipfile.ZipFile(archive) as z:
            names=z.namelist()
            if len(names)!=len(set(names)): raise ValueError('Duplicate ZIP members')
            for name in names:
                if '\\' in name or not (root/name).resolve().is_relative_to(root):
                    raise ValueError('Unsafe ZIP member')
            if z.testzip() is not None: raise ValueError('ZIP CRC failure')
            z.extractall(root)
        if files(root)!=expected: raise ValueError('Extracted ZIP hashes differ')
    return True


def package_directory(directory, archive):
    directory,archive=Path(directory),Path(archive)
    if archive.resolve().is_relative_to(directory.resolve()): raise ValueError('Archive must be outside source directory')
    expected=files(directory)
    if not expected: raise ValueError('Cannot package empty artifact directory')
    archive.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED) as z:
        for name in expected: z.write(directory/name,name)
    verify_zip(archive,expected)
    return dict(path=str(archive),sha256=digest(archive.read_bytes()),files=expected,extraction_verified=True)


# AUD-12, #45: the packaged game must work from a folder and a save location with spaces and non-English letters.
SESSION_FOLDER='Under New Management – Épreuve ñ'
SESSION_RUNS=(('save',[],'Packaged play and save'),('resume',['--smoke-resume'],'Packaged restart and resume'),
              ('damage',['--smoke-recovery'],'Packaged play and save'),('recover',['--smoke-resume'],'Packaged restart and resume'))


def packaged_session(archive,evidence,run=execute):
    """Unzip the Windows package as a player would, then save, restart and resume, damage the save and recover."""
    gates=[]
    runtime=ROOT/'harness/runtime'
    if runtime.resolve()!=runtime:
        raise ValueError('Packaged smoke profile must not use a redirected runtime directory')
    runtime.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=runtime) as temp:
        folder=Path(temp)/SESSION_FOLDER
        with zipfile.ZipFile(archive) as z: z.extractall(folder)
        env=os.environ.copy()
        for key in ('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME'):
            (folder/'profile'/key).mkdir(parents=True,exist_ok=True); env[key]=str(folder/'profile'/key)
        for name,flags,line in SESSION_RUNS:
            if name=='recover':
                # The primary save must really be damaged, or resuming would prove nothing about the backup.
                damaged=[p for p in (folder/'profile').rglob('smoke.json') if p.read_bytes()==b'{']
                if not damaged:
                    gates.append(dict(name='packaged-recover',passed=False,reason='no damaged save to recover from'))
                    break
            result=run([str(folder/'UnderNewManagement.exe'),'--headless','--','--smoke-session',*flags],folder,env,60,
                       Path(evidence)/f'windows-session-{name}.log',{'pattern':line+': PASS','count':1})
            gates.append(dict(name='packaged-'+name,**result))
            if not result['passed']: break
    return gates


def network_off(archive,evidence,run=execute):
    """#1554: with no-network.txt beside the packaged game, each host refuses to start and says why."""
    gates=[]
    with tempfile.TemporaryDirectory(dir=ROOT/'harness/runtime') as temp:
        folder=Path(temp)/'game'
        with zipfile.ZipFile(archive) as z: z.extractall(folder)
        (folder/'no-network.txt').write_bytes(b'')
        env=os.environ.copy()
        for key in ('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME'):
            (folder/'profile'/key).mkdir(parents=True,exist_ok=True); env[key]=str(folder/'profile'/key)
        for host in ('market','coop','save'):
            log=Path(evidence)/f'windows-no-network-{host}.log'
            result=run([str(folder/'UnderNewManagement.exe'),'--headless','--',f'--{host}-host'],folder,env,60,log)
            said=log.read_text(encoding='utf-8')
            result['passed']=result['exit_code']==1 and 'no-network.txt' in said and 'ERROR:' not in said
            gates.append(dict(name='packaged-no-network-'+host,**result))
    return gates


def pack_differences(windows,web):
    """Files that are not the same in both packs. Only the browser pack may lack something: the realistic floor pictures, for its download size."""
    windows,web=pck_files(windows),pck_files(web)
    pictures={Path(name).name.removesuffix('.import') for name in windows if name.startswith('Art/Real/')}
    left_out={name for name in windows.keys()-web.keys() if name.startswith('Art/Real/')
              or name.startswith('.godot/imported/') and name.split('/')[-1].rsplit('-',1)[0] in pictures}
    if left_out: left_out.add('.godot/uid_cache.bin')  # Godot's list of the files in the pack, so it differs with them
    return sorted(name for name in (windows.keys()|web.keys())-left_out if windows.get(name)!=web.get(name))


def inspect_build(windows,web,evidence,root=ROOT,build_source_sha256=None):
    windows,web,evidence=Path(windows).resolve(),Path(web).resolve(),Path(evidence).resolve()
    evidence.mkdir(parents=True,exist_ok=True)
    source=source_digest(root)
    report=dict(at=now(),observed_source_sha256=source,build_source_sha256=build_source_sha256,
                source_provenance_verified=build_source_sha256==source,
                release_verified=False,scope='package-integrity-and-headless-startup',gates=[])
    required=[windows/'UnderNewManagement.exe',windows/'UnderNewManagement.pck']+[web/('index.'+ext) for ext in ('html','js','wasm','pck')]
    missing=[str(p) for p in required if not p.is_file() or not p.stat().st_size]
    report['gates'].append(dict(name='required-assets',passed=not missing,missing=missing))
    if missing:
        report['passed']=False; write_json(evidence/'report.json',report); return report
    differences=pack_differences((windows/'UnderNewManagement.pck').read_bytes(),(web/'index.pck').read_bytes())
    report['gates'].append(dict(name='resource-pack-parity',passed=not differences,differences=differences[:20]))
    report['windows_files'],report['web_files']=files(windows),files(web)
    report['packages']=[package_directory(windows,evidence/'Windows.zip'),package_directory(web,evidence/'Web.zip')]
    env=os.environ.copy()
    for key in ('APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME'):
        path=root/'harness/runtime/artifact-startup'/key
        path.mkdir(parents=True,exist_ok=True); env[key]=str(path)
    result=execute([str(windows/'UnderNewManagement.exe'),'--headless','--quit-after','5'],windows,env,30,evidence/'windows-startup.log')
    report['gates'].append(dict(name='windows-headless-startup',**result))
    report['gates']+=packaged_session(evidence/'Windows.zip',evidence)
    report['gates']+=network_off(evidence/'Windows.zip',evidence)
    report['source_unchanged']=source==source_digest(root)
    report['passed']=report['source_unchanged'] and all(g['passed'] for g in report['gates'])
    report['limitations']=['Headless startup does not verify player journeys, audio or rendering.',
                            'The packaged save, resume and recover run is on the build machine, not a clean Windows install.',
                            'Web assets and resource parity do not verify browser execution.',
                            'Source provenance requires the source digest captured by the export caller.']
    write_json(evidence/'report.json',report)
    return report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--windows',type=Path,required=True)
    parser.add_argument('--web',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--build-source-sha256')
    args=parser.parse_args()
    result=inspect_build(args.windows,args.web,args.evidence,build_source_sha256=args.build_source_sha256)
    for gate in result['gates']:
        if not gate['passed']: print('FAILED GATE', gate)
    print('Artifact integrity/startup:', 'PASS' if result['passed'] else 'FAIL')
    return int(not result['passed'])


if __name__=='__main__': raise SystemExit(main())
