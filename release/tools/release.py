"""Local release preparation; explicit owner-approved GitHub upload adapter. Standard library only."""
from __future__ import annotations
from contextlib import contextmanager
import argparse
import configparser
import hashlib
import http.server
import json
import os
import platform
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import threading
import xml.etree.ElementTree as ET
import zipfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / 'release/catalog/game.json'
REGISTRY = ROOT / 'release/distribution/platforms.json'
TEXT = {'.gd', '.tres', '.tscn', '.godot', '.cfg', '.json', '.md', '.txt', '.import', '.uid'}
TARGETS = {
    'windows': ('Windows', 'windows_release_x86_64.exe', 'DontTouchMe.exe', False),
    'web': ('Web', 'web_nothreads_release.zip', 'index.html', False),
    'android-apk': ('Android', 'android_debug.apk', 'dont-touch-me-debug.apk', True),
    'android-aab': ('Android AAB Unsigned', 'android_source.zip', 'dont-touch-me-unsigned.aab', False),
    'linux': ('Linux', 'linux_release.x86_64', 'DontTouchMe.x86_64', False),
    'macos': ('macOS', 'macos.zip', 'DontTouchMe.zip', False),
    'ios': ('iOS', 'ios.zip', 'DontTouchMe.pck', False),
}
FORMATS = {'windows': ['windows-zip','windows-directory'], 'web': ['web-zip','web-directory'],
           'android-apk': ['android-debug-apk'], 'android-aab': [], 'linux': ['linux-zip','linux-directory'], 'macos': ['macos-zip','macos-app'], 'ios': []}
MACOS_RECIPE = 'sealed-adhoc-v1'
AUDIO_MANIFEST = 'release/audio-manifest.json'
AUDIO_MAP = 'audio/blob_events.json'
# Game data read at runtime with FileAccess. Godot 4.7.2 already exports .json under all_resources;
# listing it keeps every preset explicit, like the audio map, and the pack check proves it shipped.
RUNTIME_DATA = ['assets/customization/*.json', 'assets/customization/player/MICROSOFT-LICENSE.txt']
NOTICES = 'THIRD_PARTY_NOTICES.txt'
AUDIO_SOURCE_EXTENSIONS = {'.wav', '.ogg', '.mp3', '.flac', '.aif', '.aiff', '.opus', '.m4a'}
AUDIO_IMPORT_EXTENSIONS = {'.sample', '.oggvorbisstr', '.mp3str', '.wavstr'}
PLAY_ANDROID_ID = 'com.wandiel.donttouchme'
LAST_VERIFIED_PLAY_ARTIFACT_CODE = 5
PLAY_MIN_TARGET_SDK = 36
ANDROID_NS = '{http://schemas.android.com/apk/res/android}'

def macos_signing_defaults(text):
    """Migrate disabled macOS signing without changing other targets or custom signers."""
    for match in list(re.finditer(r'(?m)^\[preset\.(\d+)\]\s*$', text)):
        index = match[1]
        section = re.search(r'(?ms)^\[preset\.'+index+r'\]\n(.*?)(?=^\[|\Z)', text)
        if not section or not re.search(r'(?m)^platform="macOS"$', section[1]):
            continue
        pattern = r'(?ms)(^\[preset\.'+index+r'\.options\]\n)(.*?)(?=^\[|\Z)'
        def migrate(options):
            body = options[2]
            if not re.search(r'(?m)^codesign/codesign=', body):
                body += '\ncodesign/codesign=1\n'
            else:
                body = re.sub(r'(?m)^codesign/codesign=0$', 'codesign/codesign=1', body)
            return options[1] + body
        text, count = re.subn(pattern, migrate, text)
        if not count:
            text += f'\n[preset.{index}.options]\ncodesign/codesign=1\n'
    return text

def inspect_macos_zip(path, player_smoke=None):
    """Check bundle structure everywhere, and verify native signatures on macOS."""
    with zipfile.ZipFile(path) as archive:
        if archive.testzip():
            raise RuntimeError('Corrupt macOS ZIP')
        names = archive.namelist()
        if any(n.startswith('/') or '..' in Path(n).parts or '\\' in n for n in names):
            raise RuntimeError('Unsafe macOS ZIP path')
        if len(names) != len(set(names)) or any((i.external_attr >> 16) & 0o170000 == 0o120000 for i in archive.infolist()):
            raise RuntimeError('Duplicate or symlink macOS ZIP entry')
        executables = [n for n in names if '.app/Contents/MacOS/' in n and not n.endswith('/')]
        if len(executables) != 1:
            raise RuntimeError('Expected one macOS app executable')
        executable = executables[0]
        if not ((archive.getinfo(executable).external_attr >> 16) & 0o111):
            raise RuntimeError('macOS executable permission missing')
        bundle = executable.split('.app/Contents/')[0] + '.app'
        seal = bundle + '/Contents/_CodeSignature/CodeResources'
        if seal not in names or not archive.read(seal):
            raise RuntimeError('macOS app resource seal missing; enable ad-hoc or stronger signing')
    result = {'signing':'resource seal present; native signature verification requires macOS',
              'runtime':'not run: signature validation is not a native gameplay test',
              'gatekeeper':'not established; ad-hoc signing is not Developer ID/notarization'}
    if platform.system() == 'Darwin':
        with tempfile.TemporaryDirectory(prefix='dont-touch-me-signature-') as folder:
            subprocess.run(['/usr/bin/ditto','-x','-k',str(Path(path).resolve()),folder], check=True, capture_output=True)
            checked = subprocess.run(['/usr/bin/codesign','--verify','--all-architectures','--deep','--strict',str(Path(folder)/bundle)], capture_output=True, text=True)
            if checked.returncode:
                raise RuntimeError('macOS app signature verification failed: '+checked.stderr.strip())
            if player_smoke:
                app = Path(folder) / bundle
                check_mac_lock(app / 'Contents/Frameworks/profile_lock.dylib')
                result['runtime'] = player_smoke(Path(folder) / executable, 'macos')
        result['signing'] = 'codesign strict verification passed for all architectures; notarization not checked'
    return result

def load(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))

def save(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary=path.with_suffix(path.suffix+'.tmp')
    temporary.write_text(json.dumps(value, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    os.replace(temporary,path)

def sha(path, normalized=False):
    path = Path(path)
    if normalized and path.suffix.lower() in TEXT:
        return hashlib.sha256(path.read_bytes().replace(b'\r\n', b'\n')).hexdigest()
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()

def approved_audio():
    manifest = load(ROOT / AUDIO_MANIFEST)
    events = load(ROOT / AUDIO_MAP)['events']
    active = {cue['stream'].removeprefix('res://') for cue in events.values() if cue['enabled']}
    streams = manifest['streams']
    if manifest['version'] != 1 or active != streams.keys():
        raise RuntimeError(f'Audio approval mismatch: unapproved {sorted(active - streams.keys())}; inactive {sorted(streams.keys() - active)}')
    notice = (ROOT / NOTICES).read_text(encoding='utf-8')
    for path, record in streams.items():
        if not path.startswith('audio/') or Path(path).as_posix() != path or '..' in Path(path).parts:
            raise RuntimeError('Invalid approved audio path: ' + path)
        license_id = record['license']
        if license_id not in {'original', 'CC0-1.0', 'MIT'}:
            raise RuntimeError('Unapproved audio license: ' + path)
        if not (ROOT / record['provenance']).is_file() or (license_id != 'original' and not record.get('source')):
            raise RuntimeError('Missing audio provenance: ' + path)
        if sha(ROOT / path) != record['sha256']:
            raise RuntimeError('Approved audio checksum mismatch: ' + path)
        if license_id == 'MIT':
            required = (ROOT / record['notice']).read_text(encoding='utf-8').strip()
            if not required or notice.count(required) != 1:
                raise RuntimeError('Missing or repeated required audio notice: ' + path)
    return streams

ROOM_BANK = 'audio/room_sounds.json'
LICENSED_MANIFEST = 'tools/audio/licensed_audio.json'


def private_alpha():
    return os.environ.get('DTM_PRIVATE_ALPHA') == '1'


DUEL_AUDIO = 'release/duel-audio.json'


def licensed_streams():
    """Only the approved native duel takes. No room bank or unreviewed media."""
    bank = load(ROOT / DUEL_AUDIO)
    if (set(bank) != set('bait bat book cover drip duck equip glass jab mitt parry perfect prize slice stamp step thud toss touch water wind'.split())
            or any(not isinstance(v, list) or not 1 <= len(v) <= 9 for v in bank.values())):
        raise RuntimeError('Wrong duel action list')
    hashes = {f'duel_audio/{action}-{i}.wav': digest
              for action, takes in bank.items() for i, digest in enumerate(takes)}
    if len(hashes) != 43:
        raise RuntimeError('Wrong duel take count')
    folder = ROOT / 'duel_audio'
    # A Windows workstation may use a verified project-volume junction.
    approved = Path(os.environ.get('DTM_DUEL_AUDIO_ROOT', str(ROOT.resolve() / 'duel_audio')))
    if not approved.is_absolute() or folder.resolve() != approved:
        raise RuntimeError('Unverified duel audio directory')
    for name, digest in hashes.items():
        path = ROOT / name
        if path.resolve() != approved / path.name or not path.is_file() or sha(path) != digest:
            raise RuntimeError('Missing or invalid licensed take: ' + name)
    allowed = set(hashes) | {name + '.import' for name in hashes}
    for path in folder.iterdir():
        if path.is_symlink() or not path.is_file() or path.relative_to(ROOT).as_posix() not in allowed:
            raise RuntimeError('Unexpected file in duel audio directory.')
    return hashes


LOCK_DIR = 'native/save_lock'
DESCRIPTOR = 'native/profile_lock.gdextension'
DESKTOP_LIBS = {'windows': 'profile_lock.dll', 'linux': 'profile_lock.so', 'macos': 'profile_lock.dylib'}


def ios_presets(text, catalog, team):
    """Only for a disposable local copy. Never write team data into the checkout."""
    build = catalog.get('ios_build_version')
    version = catalog['native_version']
    if type(build) is not int or build <= 2 or version != catalog['version'].split('-')[0] or tuple(map(int, version.split('.'))) <= (0, 1, 1):
        raise RuntimeError('Set a new iOS release version and ios_build_version above build 2')
    if not re.fullmatch('[A-Z0-9]{10}', team):
        raise RuntimeError('Set DTM_IOS_TEAM_ID locally')
    sections = re.split(r'(?=^\[preset\.\d+\]$)', text, flags=re.M)
    selected = [s for s in sections if 'name="iOS"' in s.splitlines()]
    if len(selected) != 1:
        raise RuntimeError('Expected one production iOS preset')
    section = selected[0]
    required = {'platform="iOS"', 'application/export_project_only=true',
                'application/bundle_identifier="com.littlebutterflyproductions.donttouchme"',
                'application/targeted_device_family=0', 'application/min_ios_version="15.0"'}
    if not required.issubset(section.splitlines()):
        raise RuntimeError('Unexpected production iOS identity, family or export mode')
    options = re.sub(r'(?m)^application/(app_store_team_id|version|short_version)=.*\n?', '', section)
    sections[sections.index(section)] = (options.rstrip() + f'\napplication/app_store_team_id="{team}"\n'
        f'application/short_version="{version}"\napplication/version="{build}"\n\n')
    return ''.join(sections)


def check_mac_lock(library):
    # Godot signs the embedded copy, so compare linker identities for both slices.
    def identities(path):
        if not path.is_file():
            raise RuntimeError('Missing macOS save lock')
        output = subprocess.check_output(['xcrun', 'dwarfdump', '--uuid', path], text=True)
        return dict(re.findall(r'UUID: ([0-9A-Fa-f-]+) \(([^)]+)\)', output))
    def code(path):
        return subprocess.check_output(['xcrun', 'otool', '-arch', 'all', '-X', '-t', path])

    local = ROOT / LOCK_DIR / DESKTOP_LIBS['macos']
    shipped = identities(library)
    if (set(shipped.values()) != {'arm64', 'x86_64'} or shipped != identities(local)
            or code(library) != code(local)):
        raise RuntimeError('Wrong macOS save lock or missing architecture')


def release_filters(text):
    # Leave source runs and non-desktop packs independent of the release adapter.
    sections = re.split(r'(?=^\[preset\.\d+\]$)', audio_export_filters(text), flags=re.M)
    for i, section in enumerate(sections):
        desktop = re.search(r'^platform="(Windows Desktop|Linux|macOS)"$', section, re.M)
        prefix = '' if desktop and private_alpha() else 'native/*,'
        # Web uses the public bank even when native targets use purchased effects.
        if private_alpha() and re.search(r'^platform="Web"$', section, re.M):
            prefix += 'duel_audio/*,'
        sections[i] = re.sub(r'^exclude_filter="(?:native/\*,)?', 'exclude_filter="' + prefix, section, flags=re.M)
    return ''.join(sections)


@contextmanager
def staging_presets():
    """Keep the version tag reproducible without committing private export settings."""
    if not private_alpha():
        yield
        return
    path = ROOT / 'export_presets.cfg'
    original = path.read_bytes()
    effective = release_filters(path.read_text(encoding='utf-8')).encode('utf-8')
    if original == effective:
        yield
        return
    path.write_bytes(effective)
    try:
        yield
    finally:
        if path.read_bytes() != effective:
            raise RuntimeError('Presets changed during export. Preserve changes and review before continuing.')
        path.write_bytes(original)


def check_duel_resources(pack):
    # An editor preload can resolve a script from a .gdignore directory even
    # when the exporter silently omits the entire combat implementation.
    files = set(pack.namelist())
    for name in ('rivalry/app.tscn', 'rivalry/app.gd', 'rivalry/three/duel.gd',
                 'rivalry/three/exchange.gd', 'rivalry/three/tempo.gd'):
        if name in files:
            continue
        remap = name + '.remap'
        if remap in files:
            target = re.search(rb'path\s*=\s*"res://([^"]+)"', pack.read(remap))
            if target and target[1].decode() in files:
                continue
        raise RuntimeError('Missing duel resource: ' + name)


def check_player_pack(pack, key):
    desktop = key in DESKTOP_LIBS
    cfg = '.godot/extension_list.cfg'
    registered = pack.read(cfg).splitlines() if cfg in pack.namelist() else []
    if (private_alpha() or desktop or key == 'ios') and b'dtm_alpha' not in pack.read('project.binary'):
        raise RuntimeError('Missing full player feature: ' + key)
    if desktop:
        if ('res://' + DESCRIPTOR).encode() not in registered or DESCRIPTOR not in pack.namelist():
            raise RuntimeError('Desktop save lock is not registered: ' + key)
    else:
        reject_desktop_lock(pack)


def reject_desktop_lock(pack):
    for name in pack.namelist():
        if Path(name).name in (*DESKTOP_LIBS.values(), 'profile_lock.gdextension') or (
                name.endswith('.godot/extension_list.cfg') and b'profile_lock' in pack.read(name)):
            raise RuntimeError('Desktop save lock in non-desktop export')


def check_library(folder, key):
    library = DESKTOP_LIBS[key]
    path = folder / library
    if not path.is_file() or sha(path) != sha(ROOT / LOCK_DIR / library):
        raise RuntimeError('Missing or incorrect desktop save lock: ' + library)


def audio_export_filters(text):
    streams = approved_audio()
    excludes = {'audio/candidate_pack/*', 'audio/prototypes/*', LICENSED_MANIFEST,
                'audio/licensed/*', ROOM_BANK}
    if private_alpha():
        licensed_streams()
    else:
        excludes.add('duel_audio/*')
    def features(match):
        tags = [v for v in match[1].split(',') if v and v != 'dtm_alpha']
        if private_alpha():
            tags.append('dtm_alpha')
        return f'custom_features="{",".join(tags)}"'
    text = re.sub(r'(?m)^custom_features="([^"]*)"$', features, text)
    for path in (ROOT / 'audio').rglob('*'):
        relative = path.relative_to(ROOT).as_posix()
        if path.suffix.lower() in AUDIO_SOURCE_EXTENSIONS and relative not in streams:
            if not any(relative.startswith(folder[:-1]) for folder in excludes if folder.endswith('*')):
                excludes.update((relative, relative + '.import'))
    def update(match):
        existing = [path for path in match[2].split(',') if path and not path.startswith('audio/') and path not in RUNTIME_DATA and path not in (LICENSED_MANIFEST, 'duel_audio/*')]
        added = RUNTIME_DATA + [AUDIO_MAP] if match[1] == 'include' else sorted(excludes)
        return f'{match[1]}_filter="{",".join(existing + added)}"'
    return re.sub(r'(?m)^(include|exclude)_filter="([^"]*)"$', update, text)

def runtime_data_files():
    return sorted(path.relative_to(ROOT).as_posix() for pattern in RUNTIME_DATA for path in ROOT.glob(pattern) if path.is_file())

def inspect_audio_pack(path, key=None, source=None):
    streams = approved_audio()
    if private_alpha() and key != 'web':
        streams.update(licensed_streams())
    with zipfile.ZipFile(path) as pack:
        if key:
            check_player_pack(pack, key)
            check_duel_resources(pack)
        names = set(pack.namelist())
        if LICENSED_MANIFEST in names:
            raise RuntimeError('Unexpected packaged audio manifest')
        if len(names) != len(pack.namelist()):
            raise RuntimeError('Duplicate entries in resource pack.')
        for name in (AUDIO_MAP, NOTICES, *runtime_data_files()):
            if name not in names or pack.read(name).replace(b'\r\n', b'\n') != (ROOT / name).read_bytes().replace(b'\r\n', b'\n'):
                raise RuntimeError('Missing or stale packaged file: ' + name)
        expected = {AUDIO_MAP}
        payloads = {}
        for stream in streams:
            sidecar = stream + '.import'
            if sidecar not in names:
                raise RuntimeError('Missing packaged audio import: ' + sidecar)
            remap = re.search(rb'(?m)^path="res://([^"]+)"$', pack.read(sidecar))
            payload = remap[1].decode('utf-8') if remap else ''
            if (not payload.startswith('.godot/imported/') or payload not in names
                    or Path(payload).suffix not in AUDIO_IMPORT_EXTENSIONS or not pack.getinfo(payload).file_size):
                raise RuntimeError('Missing packaged audio payload: ' + stream)
            if stream.startswith('duel_audio/'):
                imported = (source or ROOT) / payload
                if (not payload.startswith('.godot/imported/' + Path(stream).name + '-')
                        or not imported.is_file() or pack.read(payload) != imported.read_bytes()):
                    raise RuntimeError('Wrong packaged duel cue: ' + stream)
            expected.update((sidecar, payload))
            payloads[stream] = hashlib.sha256(pack.read(payload)).hexdigest()
        actual = {name for name in names if name.startswith(('audio/', 'duel_audio/')) or Path(name).suffix.lower() in AUDIO_SOURCE_EXTENSIONS | AUDIO_IMPORT_EXTENSIONS}
        if actual - expected:
            raise RuntimeError('Unexpected packaged audio: ' + ', '.join(sorted(actual - expected)))
        return {'pack_sha256': sha(path), 'stream_payload_sha256': payloads, 'notices_sha256': sha(ROOT / NOTICES, normalized=True),
                'runtime_data_sha256': {name: sha(ROOT / name, normalized=True) for name in runtime_data_files()}}

def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT, text=True).strip()

def require_release():
    branch = git('branch', '--show-current')
    if not branch.startswith('release/'):
        raise RuntimeError('Use a release/<version> branch. main remains basic-font development.')
    if not (ROOT / 'scripts/typography.gd').is_file():
        raise RuntimeError('Apply the approved aesthetic layer following BRANCH_WORKFLOW.md first.')
    if CATALOG.is_file() and branch not in ['release/' + load(CATALOG)['version'], 'release/v' + load(CATALOG)['version']]:
        raise RuntimeError('Release branch name must match the canonical catalog version.')

def clean_tree():
    if subprocess.run(['git', 'diff', '--quiet', 'HEAD'], cwd=ROOT).returncode or git('ls-files', '--others', '--exclude-standard'):
        raise RuntimeError('Commit source/config/assets first; builds need an identifiable clean source commit.')

def stamp():
    return datetime.now(timezone.utc).isoformat()

def check_catalog(catalog=None, registry=None):
    c, r = catalog or load(CATALOG), registry or load(REGISTRY)
    if c.get('android_application_id') != PLAY_ANDROID_ID:
        raise ValueError('Android application ID must match the existing Google Play app')
    code = c.get('android_version_code')
    if type(code) is not int or code <= LAST_VERIFIED_PLAY_ARTIFACT_CODE:
        raise ValueError('Android version code must exceed the previous code-5 artifact')
    if not re.fullmatch(r'\d+\.\d+\.\d+(?:-[a-zA-Z0-9.-]+)?', c['version']):
        raise ValueError('Invalid release version')
    if c['pricing'] != {'model':'free','payments':False,'donations':False,'in_app_purchases':False,'currency_integration':False}:
        raise ValueError('This release system currently permits free, nonmonetized builds only')
    ids = [p['id'] for p in r['platforms']]
    if len(ids) != len(set(ids)):
        raise ValueError('Duplicate platform IDs')
    for p in r['platforms']:
        for field in ['id','name','submission_url','accepted_formats','shared_material','overrides','prerequisites','publication']:
            if field not in p:
                raise ValueError(f'{p.get("id")}: missing {field}')
        if any(ref not in c for ref in p['shared_material']):
            raise ValueError('Unknown shared-material reference')
        pub = p['publication']
        if pub['status'] == 'published' and (not pub['live_url'] or not pub['last_successfully_published_version']):
            raise ValueError('Published status requires a real URL and published version')
    for path in [*c['licenses'], c['release_notes'], c['privacy']['policy'], c['assets']['manifest'], c['assets']['inventory']]:
        # Basic-font main may hold the release plan without the aesthetic files.
        # Actual CLI preparation is release-only and requires typography first.
        if path.startswith('assets/fonts/') and not (ROOT/'scripts/typography.gd').exists():
            continue
        if not (ROOT / path).is_file():
            raise ValueError(f'Missing shared material: {path}')
    return c, r

def check_android_presets(text, catalog):
    presets = configparser.ConfigParser(interpolation=None)
    presets.read_string(text)
    android = [section for section in presets if presets[section].get('platform') == '"Android"']
    if not android:
        raise ValueError('Android export presets are missing')
    for section in android:
        options = section + '.options'
        package = presets.get(options, 'package/unique_name', fallback='')
        code = presets.get(options, 'version/code', fallback='')
        if package != f'"{catalog["android_application_id"]}"' or code != str(catalog['android_version_code']):
            raise ValueError(f'Android identity/version code mismatch in {section}; run release sync.')


def check_bundle_metadata(manifest, config, catalog):
    root = ET.fromstring(manifest)
    if root.get('package') != catalog['android_application_id']:
        raise RuntimeError('AAB package ID mismatch')
    if (root.get(ANDROID_NS + 'versionCode') != str(catalog['android_version_code'])
            or root.get(ANDROID_NS + 'versionName') != catalog['version']):
        raise RuntimeError('AAB version mismatch')
    permissions = {p.get(ANDROID_NS + 'name') for p in root.findall('uses-permission')}
    if 'android.permission.VIBRATE' not in permissions or 'android.permission.INTERNET' in permissions:
        raise RuntimeError('AAB expected offline play with haptics')
    sdk = root.find('uses-sdk')
    target = int(sdk.get(ANDROID_NS + 'targetSdkVersion', '0')) if sdk is not None else 0
    if target < PLAY_MIN_TARGET_SDK:
        raise RuntimeError('AAB target SDK below the Play requirement')
    native = json.loads(config).get('optimizations', {}).get('uncompressNativeLibraries', {})
    if native.get('alignment') != 'PAGE_ALIGNMENT_16K':
        raise RuntimeError('AAB does not request 16 KB APK alignment')
    return {'package_id': root.get('package'), 'version_code': catalog['android_version_code'],
            'target_sdk': target, 'bundle_alignment': 'PAGE_ALIGNMENT_16K'}


def sync():
    require_release()
    c, _ = check_catalog()
    # Compatibility files are generated views, not additional editable sources.
    save(ROOT / 'release/listing.json', c['store_text'])
    listing = '# Store listing — generated from release/catalog/game.json\n\n'
    listing += '\n\n'.join(f'## {k}\n\n{v}' for k, v in c['store_text'].items()) + '\n'
    (ROOT / 'release/STORE_LISTING.md').write_text(listing, encoding='utf-8')
    project = ROOT / 'project.godot'
    project.write_text(re.sub(r'(?m)^config/version="[^"]+"', f'config/version="{c["version"]}"', project.read_text()), encoding='utf-8')
    presets = ROOT / 'export_presets.cfg'
    text = presets.read_text()
    text = re.sub(r'(?m)^package/unique_name="[^"]+"$', f'package/unique_name="{c["android_application_id"]}"', text)
    text = re.sub(r'(?m)^version/name="[^"]+"', f'version/name="{c["version"]}"', text)
    text = re.sub(r'(?m)^version/code=\d+', f'version/code={c["android_version_code"]}', text)
    text = re.sub(r'(?m)^application/(file_version|product_version)="[^"]+"', lambda m: f'application/{m[1]}="{c["windows_version"]}"', text)
    common = '\nrunnable=false\nadvanced_options=false\ncustom_features=""\nexport_filter="all_resources"\ninclude_filter="THIRD_PARTY_NOTICES.txt,assets/fonts/OFL-Space-Grotesk.txt"\nexclude_filter="tests/*,test-output/*,builds/*,release/*,docs/*,*.md"\nexport_path=""\nscript_export_mode=2\n'
    additions = [
        ('Web','Web','variant/extensions_support=false\nvariant/thread_support=false\nvram_texture_compression/for_desktop=true\nvram_texture_compression/for_mobile=true\nhtml/canvas_resize_policy=2\nhtml/focus_canvas_on_start=true\nprogressive_web_app/enabled=false\n'),
        ('Linux','Linux','binary_format/architecture="x86_64"\nbinary_format/embed_pck=true\ndebug/export_console_wrapper=0\n'),
        ('macOS','macOS',f'application/bundle_identifier="{c["application_id"]}"\napplication/short_version="{c["native_version"]}"\napplication/version="{c["macos_build_version"]}"\napplication/icon="res://assets/icon_ios.png"\nbinary_format/architecture="universal"\ncodesign/codesign=1\nnotarization/notarization=0\n'),
    ]
    for name, target, options in additions:
        if f'name="{name}"' not in text:
            index = len(re.findall(r'(?m)^\[preset\.\d+\]$', text))
            text += f'\n[preset.{index}]\nname="{name}"\nplatform="{target}"\n' + common + f'\n[preset.{index}.options]\n' + options
    # Haptics are opt-in in the duel. The Android packages remain offline.
    text = re.sub(r'(?m)^permissions/internet=false(?:\npermissions/vibrate=(?:true|false))?$',
                  'permissions/internet=false\\npermissions/vibrate=true', text)
    # Ensure future syncs update existing macOS numeric versions too.
    text = re.sub(r'(?m)^application/short_version="[^"]+"', f'application/short_version="{c["native_version"]}"', text)
    text = re.sub(r'(?m)^application/version="[^"]+"', f'application/version="{c["macos_build_version"]}"', text)
    check_android_presets(text, c)
    if private_alpha():
        # Godot scans this descriptor but keeps the original .gdignore and binaries
        # out of the resource tree. Its res:// library paths remain canonical.
        shutil.copyfile(ROOT / LOCK_DIR / 'profile_lock.gdextension', ROOT / DESCRIPTOR)
    presets.write_text(release_filters(macos_signing_defaults(text)), encoding='utf-8')
    print('Synchronized alpha metadata and six native/Web export presets; no images generated.')

def inventory_refresh():
    path = ROOT / 'release/assets-inventory.json'
    data = load(path)
    archive = ROOT / f'release/history/assets-inventory-before-{load(CATALOG)["version"]}.json'
    if not archive.exists():
        archive.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, archive)
    data['files'] = [e for e in data['files'] if not e['file'].startswith('assets/screenshots/')]
    for item in load(ROOT / 'release/assets/manifest.json')['assets']:
        if item['kind'] == 'actual_gameplay_render':
            data['files'].append({'file': 'assets/' + item['file'], 'hash_mode': 'binary', 'sha256': ''})
    cover='catalog/branding/itch-cover-630x500.png'
    if not any(e['file']==cover for e in data['files']):
        data['files'].append({'file':cover,'hash_mode':'binary','sha256':''})
    for entry in data['files']:
        entry['sha256'] = sha(ROOT / 'release' / entry['file'], entry['hash_mode'] == 'utf8-lf')
    data['audited'] = datetime.now(timezone.utc).date().isoformat()
    save(path, data)

def asset_input():
    # Source-only invalidation: a docs change must not re-render screenshots.
    paths = ['scripts/blob.gd','scripts/typography.gd','release/tools/generate_assets.gd','release/tools/generate_branding.gd','release/tools/duel_capture.gd','icon.svg']
    paths += [p.relative_to(ROOT).as_posix() for p in (ROOT / 'rivalry').rglob('*') if p.suffix in ('.gd', '.tscn')]
    paths += [p.relative_to(ROOT).as_posix() for p in (ROOT / 'assets').rglob('*') if p.is_file() and p.suffix != '.uid']
    return {p: sha(ROOT / p, True) for p in sorted(set(paths))}

class Release:
    def __init__(self, godot):
        self.catalog, self.registry = check_catalog()
        self.out = ROOT / 'builds' / ('v' + self.catalog['version'])
        self.godot = str(Path(godot).resolve()) if godot else shutil.which('godot')
        self.receipts = load(self.out / 'manifest.json') if (self.out / 'manifest.json').exists() else {'schema_version':1,'version':self.catalog['version'],'artifacts':{}}
        self.settings = {}
        if os.name=='nt':
            settings_root=data_root=Path(os.environ['APPDATA'])/'Godot'
        elif platform.system()=='Darwin':
            settings_root=data_root=Path.home()/'Library/Application Support/Godot'
        else:
            settings_root=Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))/'godot'
            data_root=Path(os.environ.get('XDG_DATA_HOME',str(Path.home()/'.local/share')))/'godot'
        for settings in settings_root.glob('editor_settings-*.tres'):
            for match in re.finditer(r'^export/android/(android_sdk_path|java_sdk_path|debug_keystore) = (".*")$', settings.read_text(), re.M):
                self.settings[match[1]] = json.loads(match[2])
        self.sdk = Path(os.environ.get('ANDROID_HOME', self.settings.get('android_sdk_path','__missing_sdk__')))
        self.jdk = Path(os.environ.get('JAVA_HOME', self.settings.get('java_sdk_path','__missing_jdk__')))
        self.bundletool = Path(os.environ.get('BUNDLETOOL', '__missing_bundletool__'))
        self.templates = Path(os.environ.get('GODOT_TEMPLATES', str(data_root/'export_templates'/self.catalog['engine'])))
        if self.godot and Path(self.godot).is_file():
            version=subprocess.check_output([self.godot,'--version'],text=True).strip()
            if not version.startswith(self.catalog['engine']+'.'):
                raise RuntimeError('Godot version does not match the canonical release engine: '+version)
            self.receipts['engine']={'version':version,'executable_sha256':sha(self.godot)}
        for folder in ['shared','checklists','logs','windows','web','android','linux','macos','ios']:
            (self.out / folder).mkdir(parents=True, exist_ok=True)

    def run(self, command, label, timeout=600, allow_failure=False, cwd=None, profile=None):
        log = self.out / 'logs' / (label + '.log')
        with log.open('w', encoding='utf-8') as stream:
            env=dict(os.environ)
            if profile:
                if sys.platform == 'darwin':
                    env['HOME'] = str(profile)
                env.update(APPDATA=profile, LOCALAPPDATA=profile, XDG_DATA_HOME=profile,
                           XDG_CONFIG_HOME=profile, XDG_CACHE_HOME=profile)
            # A persistent Gradle child can keep Godot's Windows console launcher
            # alive after a completed export. Use a single-use build process.
            env['GRADLE_OPTS']=(env.get('GRADLE_OPTS','')+' -Dorg.gradle.daemon=false').strip()
            result = subprocess.run(list(map(str, command)), cwd=cwd or ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout)
        text = log.read_text(encoding='utf-8', errors='replace')
        if not allow_failure and (result.returncode or 'SCRIPT ERROR:' in text or re.search(r'(?m)^ERROR:', text)):
            raise RuntimeError(f'{label} failed; see {log}\n' + text[-2000:])
        return result.returncode, text

    def engine(self, *args, label='godot', timeout=600):
        if not self.godot or not Path(self.godot).is_file():
            raise RuntimeError('Supply --godot PATH or put godot on PATH.')
        return self.run([self.godot, '--headless', '--path', ROOT, *args], label, timeout)

    def doctor(self):
        result = {}
        for key, (preset, template, _, _) in TARGETS.items():
            missing = []
            if not self.godot or not Path(self.godot).is_file(): missing.append('Godot executable')
            if not (self.templates / template).is_file(): missing.append('matching export template: ' + template)
            if key.startswith('android'):
                if not (self.sdk / 'platform-tools').is_dir(): missing.append('Android SDK/platform-tools')
                if not (self.jdk / 'bin' / ('java.exe' if os.name == 'nt' else 'java')).is_file(): missing.append('JDK 17')
                if key == 'android-apk' and not Path(self.settings.get('debug_keystore','__missing__')).is_file(): missing.append('existing debug keystore')
                if key == 'android-aab' and not self.bundletool.is_file(): missing.append('Bundletool JAR (set BUNDLETOOL)')
            if key == 'ios':
                if sys.platform != 'darwin' or not shutil.which('xcodebuild'):
                    missing.append('Mac with Xcode')
                if not os.environ.get('DTM_IOS_TEAM_ID') or not self.catalog.get('ios_build_version'):
                    missing.append('local DTM_IOS_TEAM_ID and catalog ios_build_version')
            if key == 'macos':
                if sys.platform != 'darwin':
                    missing.append('Mac required for universal player verification')
                elif not (ROOT / LOCK_DIR / DESKTOP_LIBS[key]).is_file():
                    missing.append('run sh native/save_lock/build_macos.sh before private sync')
            result[key] = {'export_possible': not missing, 'missing':missing, 'preset':preset}
        save(self.out / 'prerequisites.json', result)
        return result

    def validate(self):
        with staging_presets():
            self._validate()

    def _validate(self):
        check_catalog()
        if load(ROOT / 'release/listing.json') != self.catalog['store_text']:
            raise RuntimeError('Generated listing is stale; run sync.')
        self.engine('--editor','--import','--quit', label='import')
        approved_audio()
        presets = (ROOT / 'export_presets.cfg').read_text(encoding='utf-8')
        check_android_presets(presets, self.catalog)
        if release_filters(presets) != presets:
            raise RuntimeError('Audio export filters are stale; run sync.')
        self.engine('--script', 'release/tools/generate_notices.gd', '--', '--check', label='test-notices')
        for suite in ['behavior','release','fingerprints','typography']:
            self.engine('--script', f'tests/{suite}.gd', label='test-' + suite)
        self.engine('--script','release/tools/validate_package.gd', label='test-package')
        inventory = load(ROOT / 'release/assets-inventory.json')
        for entry in inventory['files']:
            if sha(ROOT / 'release' / entry['file'], entry['hash_mode'] == 'utf8-lf') != entry['sha256']:
                raise RuntimeError('Release inventory mismatch: ' + entry['file'])
        save(self.out / 'validation.json', {'passed':True,'checked_at':stamp(),'source_commit':git('rev-parse','HEAD'),'runtime_fingerprint':self.runtime_hash(),'asset_input':asset_input(),'shared_fingerprints':self.shared_fingerprints()})
        print('Gameplay, typography, capture provenance, metadata and inventory validated.')

    def finalize_assets(self):
        receipt = ROOT / 'release/catalog/assets-finalized.json'
        inputs = asset_input()
        if receipt.exists() and load(receipt)['inputs'] == inputs:
            print('Reusing finalized captures and cached phrases; no regeneration.')
            return
        # Cached approved phrase images stay unchanged unless wording/fonts change.
        self.engine('--editor','--import','--quit', label='finalization-import')
        self.engine('--script','tests/typography.gd', label='pre-capture-typography')
        with tempfile.TemporaryDirectory(prefix='dtm-store-', dir=self.out) as profile:
            for script, label in [('generate_assets', 'finalize-assets'), ('generate_branding', 'finalize-branding')]:
                self.run([self.godot,'--path',ROOT,'--script',f'release/tools/{script}.gd','--','--finalize-release'],
                         label, profile=profile)
        if stage := os.environ.get('DTM_RENDER_ROOT'):
            # Render to the configured asset drive first, then pin the approved views in this branch.
            folder = Path(stage)
            manifest = load(folder / 'assets/manifest.json')
            if len(manifest['assets']) != 39:
                raise RuntimeError('Incomplete store graphics')
            files = ['assets/manifest.json', 'catalog/branding/itch-cover-630x500.png']
            files.extend('assets/' + item['file'] for item in manifest['assets'])
            files.extend(entry['file'] for entry in load(ROOT / 'release/assets-inventory.json')['files']
                         if entry['file'].startswith('assets/') and entry['file'].endswith(('.xml', '/Contents.json')))
            for name in files:
                source, target = folder / name, ROOT / 'release' / name
                if not source.resolve().is_relative_to(folder.resolve()) or not target.resolve().is_relative_to(ROOT / 'release'):
                    raise RuntimeError('Unexpected destination for store art')
                target.parent.mkdir(exist_ok=True, parents=True)
                shutil.copyfile(source, target)
                if sha(source) != sha(target):
                    raise RuntimeError('Store asset checksum mismatch')
        inventory_refresh()
        save(receipt, {'inputs':inputs,'generated_at':stamp(),'phrases':'Reused approved complete-phrase graphics; no phrase regeneration.'})
        print('Final store captures generated once; inventory refreshed.')

    def runtime_hash(self):
        inputs = {'main.tscn', 'project.godot', 'export_presets.cfg', 'icon.svg', NOTICES, AUDIO_MANIFEST, DUEL_AUDIO,
                  'release/tools/generate_notices.gd', 'release/tools/release.py', 'release/tools/web_profile.js'}
        if private_alpha():
            inputs.add(DESCRIPTOR)
            inputs.update(LOCK_DIR + '/' + name for name in DESKTOP_LIBS.values())
        paths = [p for p in git('ls-files').splitlines() if p in inputs or p.startswith(('assets/', 'scripts/', 'audio/', 'scenes/', 'rivalry/', 'release/licenses/'))]
        hashes = {p:sha(ROOT/p,True) for p in paths}
        if private_alpha():
            effective = release_filters((ROOT / 'export_presets.cfg').read_text(encoding='utf-8'))
            hashes['export_presets.cfg'] = hashlib.sha256(effective.encode('utf-8')).hexdigest()
            hashes.update(licensed_streams())
            mac_library = LOCK_DIR + '/' + DESKTOP_LIBS['macos']
            if (ROOT / mac_library).is_file():
                hashes[mac_library] = sha(ROOT / mac_library)
        return hashlib.sha256(json.dumps(hashes, sort_keys=True).encode()).hexdigest()

    def current_validation(self):
        path = self.out / 'validation.json'
        if not path.exists() or load(path)['runtime_fingerprint'] != self.runtime_hash() or load(path)['asset_input'] != asset_input() or load(path).get('shared_fingerprints') != self.shared_fingerprints():
            raise RuntimeError('Run validate on the finalized current source before exporting.')

    def shared_fingerprints(self):
        paths=['release/catalog/game.json','release/listing.json','release/assets-inventory.json',self.catalog['release_notes'],self.catalog['privacy']['policy'],*self.catalog['licenses']]
        paths += ['release/'+entry['file'] for entry in load(ROOT/'release/assets-inventory.json')['files']]
        return {p:sha(ROOT/p,True) for p in sorted(set(paths))}

    def ios_project(self, raw):
        # Keep both the local team identifier and generated Xcode files out of Git.
        with tempfile.TemporaryDirectory(prefix='ios-', dir=self.out) as temporary:
            stage = Path(temporary)
            files = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
            for name in [*files, *licensed_streams()]:
                if not name or name.startswith('native/'):
                    continue
                path = stage / name
                path.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, path)
            presets = stage / 'export_presets.cfg'
            presets.write_text(ios_presets(presets.read_text(), self.catalog, os.environ['DTM_IOS_TEAM_ID']))
            engine = [self.godot, '--headless', '--path', stage]
            self.run([*engine, '--import'], 'ios-import')
            pack = stage.parent / (stage.name + '.zip')
            try:
                self.run([*engine, '--export-pack', 'iOS', pack], 'audio-pack-ios')
                audit = inspect_audio_pack(pack, 'ios', stage)
            finally:
                pack.unlink(missing_ok=True)
            self.run([*engine, '--export-release', 'iOS', raw / 'DontTouchMe.ipa'], 'export-ios', timeout=1200)
        plist = raw / 'DontTouchMe/DontTouchMe-Info.plist'
        self.run([sys.executable, ROOT / 'release/tools/configure_ios_orientation_preview.py', plist], 'ios-orientation')
        project = (raw / 'DontTouchMe.xcodeproj/project.pbxproj').read_text()
        expected = {'PRODUCT_BUNDLE_IDENTIFIER': self.catalog['application_id'],
                    'MARKETING_VERSION': self.catalog['native_version'],
                    'CURRENT_PROJECT_VERSION': str(self.catalog['ios_build_version']),
                    'TARGETED_DEVICE_FAMILY': '1', 'IPHONEOS_DEPLOYMENT_TARGET': '15.0'}
        for key, value in expected.items():
            found = re.findall(r'(?m)^\s*' + key + r' = "?([^";]+)"?;', project)
            if set(found) != {value}:
                raise RuntimeError('Unexpected Xcode setting: ' + key)
        if (not (raw / 'DontTouchMe.pck').is_file()
                or not (raw / 'DontTouchMe.pck').stat().st_size or any(raw.rglob('profile_lock*'))
                or any(raw.glob('*.ipa'))):
            raise RuntimeError('Expected an iOS project only, without a desktop adapter or IPA')
        return audit

    def export(self, keys):
        clean_tree()
        with staging_presets():
            self._export(keys)

    def _export(self, keys):
        if private_alpha() and set(keys) - {'windows', 'linux', 'macos', 'ios', 'android-aab', 'android-apk', 'web'}:
            raise RuntimeError('Private Alpha target not qualified for licensed distribution.')
        if any(key.startswith('android-') for key in keys):
            frozen = load(ROOT / 'release/distribution/manifest-v0.1.0-alpha.json')['release_version']
            if self.catalog['version'] == frozen.removeprefix('v'):
                raise ValueError('Choose a new release version before exporting an Android update; the Alpha is frozen.')
            check_android_presets((ROOT / 'export_presets.cfg').read_text(encoding='utf-8'), self.catalog)
        if not private_alpha() and set(keys).intersection({*DESKTOP_LIBS, 'ios'}):
            raise RuntimeError('Desktop and iOS player exports require DTM_PRIVATE_ALPHA=1 and sync.')
        self.current_validation()
        runtime = self.runtime_hash()
        availability = self.doctor()
        for key in keys:
            target = TARGETS[key]
            old = self.receipts['artifacts'].get(key, {})
            if not availability[key]['export_possible']:
                self.receipts['artifacts'][key] = {'status':'unavailable','missing':availability[key]['missing']}
                print(key + ': unavailable — ' + '; '.join(availability[key]['missing']))
                continue
            folder = 'android' if key.startswith('android') else key
            raw = self.out / folder / ('raw-' + key)
            raw.mkdir(parents=True, exist_ok=True)
            destination = raw / target[2]
            fingerprint = hashlib.sha256((runtime+key+sha(self.godot)+sha(self.templates/target[1])+(MACOS_RECIPE if key=='macos' else '')).encode()).hexdigest()
            if key == 'ios':
                fingerprint = hashlib.sha256((fingerprint + str(self.catalog['ios_build_version']) +
                    self.catalog['native_version'] + os.environ['DTM_IOS_TEAM_ID'] +
                    sha(ROOT / 'release/tools/configure_ios_orientation_preview.py')).encode()).hexdigest()
            if old.get('export_fingerprint') == fingerprint and old.get('runtime_fingerprint') == runtime and old.get('audio_pack') and old.get('raw_files') and all((self.out/p).is_file() and sha(self.out/p)==h for p,h in old['raw_files'].items()):
                print(key + ': reusing validated existing export')
                continue
            try:
                if key == 'ios':
                    if any(raw.iterdir()):
                        raise RuntimeError('Preserve the previous iOS project outside raw-ios before a fresh export')
                    audio_audit = self.ios_project(raw)
                    validation = {'structure':'unsigned Xcode project only', 'runtime':'pending native verification'}
                else:
                    with tempfile.TemporaryDirectory(prefix='audio-pack-', dir=self.out) as temporary:
                        audio_pack = Path(temporary) / 'resources.zip'
                        self.engine('--export-pack', target[0], str(audio_pack), label='audio-pack-' + key)
                        audio_audit = inspect_audio_pack(audio_pack, key)
                    command = ['--export-debug' if target[3] else '--export-release', target[0], str(destination)]
                    if key == 'android-aab' and not (ROOT / 'android/build').is_dir():
                        command.insert(0, '--install-android-build-template')
                    self.engine(*command, label='export-' + key, timeout=1200)
                    if key in DESKTOP_LIBS and key != 'macos':
                        check_library(raw, key)
                    if key == 'web' and private_alpha():
                        html = destination.read_text(encoding='utf-8')
                        start = 'engine.startGame({'
                        if html.count(start) != 1:
                            raise RuntimeError('Unexpected Godot boot sequence. Check the profile lock before shipping.')
                        guard = (ROOT / 'release/tools/web_profile.js').read_text(encoding='utf-8')
                        destination.write_text(html.replace(start, guard + '\nstartWithProfile({'), encoding='utf-8')
                    validation = self.inspect(key, destination)
                self.receipts['artifacts'][key] = {'status':'built','source_commit':git('rev-parse','HEAD'),'built_at':stamp(),'export_fingerprint':fingerprint,'raw_files':{p.relative_to(self.out).as_posix():sha(p) for p in raw.rglob('*') if p.is_file()},'validation':validation,'signing': validation.get('signing','ad-hoc or stronger; verify on macOS') if key=='macos' else 'debug key only' if key=='android-apk' else 'unsigned' if key in ['windows','android-aab','ios'] else 'not applicable','formats':FORMATS[key]}
                print(key + ': exported and inspected')
                self.receipts['artifacts'][key].update(runtime_fingerprint=runtime, audio_pack=audio_audit)
            except (RuntimeError, subprocess.SubprocessError, OSError, zipfile.BadZipFile) as error:
                self.receipts['artifacts'][key] = {'status':'failed','error':str(error),'formats':[]}
                print(key + ': FAILED — see logs')
            self.write_manifest()
        self.write_manifest()

    def player_smoke(self, path, key):
        with tempfile.TemporaryDirectory(prefix='dtm-player-') as profile:
            _, log = self.run([path, '--headless', '--quit-after', '120', '--', '--verify-player'],
                              key + '-runtime-smoke', cwd=path.parent, profile=profile)
            if not {'DTM_PLAYER_READY', 'DTM_DUEL_READY'}.issubset(log.splitlines()) or 'ERROR:' in log:
                raise RuntimeError('Export did not start full player mode: ' + key)
            if private_alpha() and 'DTM_DUEL_AUDIO_READY 21' not in log.splitlines():
                raise RuntimeError('Export did not load all duel sound actions: ' + key)
            return 'passed: full player startup, fresh profile, 120 headless frames'

    def inspect(self, key, path):
        if not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError('Exporter produced no nonempty artifact')
        checks = {'structure':'passed','runtime':'unverified'}
        if key == 'windows':
            if path.read_bytes()[:2] != b'MZ': raise RuntimeError('Not a Windows PE executable')
            checks['runtime'] = self.player_smoke(path, key)
        elif key == 'linux':
            data = path.read_bytes()[:64]
            if data[:5] != b'\x7fELF\x02' or struct.unpack_from('<H',data,18)[0] != 62: raise RuntimeError('Not x86_64 ELF')
            checks['runtime'] = self.player_smoke(path, key) if platform.system() == 'Linux' else 'not run: Linux host unavailable in this preparation'
        elif key == 'web':
            for name in ['index.html','index.js','index.wasm','index.pck']:
                if not (path.parent/name).is_file(): raise RuntimeError('Missing Web export file: '+name)
            if (path.parent/'index.wasm').read_bytes()[:4] != b'\0asm': raise RuntimeError('Invalid Wasm header')
            checks['threading'] = 'single-thread export; no cross-origin-isolation requirement'
        elif key == 'macos':
            checks.update(inspect_macos_zip(path, self.player_smoke))
        else:
            with zipfile.ZipFile(path) as z:
                reject_desktop_lock(z)
                if z.testzip(): raise RuntimeError('Corrupt Android archive')
                manifest = 'AndroidManifest.xml' if key=='android-apk' else 'base/manifest/AndroidManifest.xml'
                if manifest not in z.namelist(): raise RuntimeError('Android manifest missing')
                libs = [n for n in z.namelist() if n.endswith('.so')]
                if not libs or any('/arm64-v8a/' not in n for n in libs): raise RuntimeError('Unexpected Android native architectures')
                for name in libs:
                    data = z.read(name)
                    offset = struct.unpack_from('<Q',data,32)[0]
                    size,count = struct.unpack_from('<HH',data,54)
                    for i in range(count):
                        at=offset+i*size
                        if struct.unpack_from('<I',data,at)[0]==1 and struct.unpack_from('<Q',data,at+48)[0]<16384: raise RuntimeError('Native ELF LOAD alignment below 16 KB')
                if key=='android-aab' and any(re.match(r'META-INF/.*\.(RSA|DSA|EC|SF)$',n) for n in z.namelist()): raise RuntimeError('Unexpected signature in unsigned AAB')
            checks['native_alignment'] = 'ELF LOAD segments >=16 KB; not 16 KB device execution'
            if key=='android-apk':
                tools = sorted((self.sdk/'build-tools').glob('*'), key=lambda p:tuple(int(n) for n in p.name.split('.') if n.isdigit()))[-1]
                java = self.jdk/'bin'/('java.exe' if os.name=='nt' else 'java')
                self.run([java,'-jar',tools/'lib/apksigner.jar','verify',path], 'apk-signature')
                self.run([tools/('zipalign.exe' if os.name=='nt' else 'zipalign'),'-c','-P','16','4',path], 'apk-alignment')
                _,badging=self.run([tools/('aapt2.exe' if os.name=='nt' else 'aapt2'),'dump','badging',path], 'apk-metadata')
                if f"versionName='{self.catalog['version']}'" not in badging or f"versionCode='{self.catalog['android_version_code']}'" not in badging: raise RuntimeError('APK version mismatch')
                if f"package: name='{self.catalog['android_application_id']}'" not in badging:
                    raise RuntimeError('APK package ID mismatch')
                checks['signing'] = 'debug APK signature verified; not production signing'
            else:
                java = self.jdk/'bin'/('java.exe' if os.name=='nt' else 'java')
                command = [java, '-jar', self.bundletool]
                bundle = '--bundle=' + str(path)
                self.run([*command, 'validate', bundle], 'aab-validation')
                _, manifest = self.run([*command, 'dump', 'manifest', bundle], 'aab-manifest')
                _, config = self.run([*command, 'dump', 'config', bundle], 'aab-config')
                checks.update(check_bundle_metadata(manifest, config, self.catalog))
                checks['signing'] = 'unsigned; upload certificate not checked'
            checks['runtime'] = 'not run on current Android device; static package checks only'
        return checks

    def package(self):
        self.current_validation()
        for key, record in self.receipts['artifacts'].items():
            if record['status'] != 'built': continue
            if record.get('runtime_fingerprint') != self.runtime_hash() or not record.get('audio_pack'):
                raise RuntimeError('Raw export receipt needs a current audio pack audit: ' + key)
            raw = self.out / ('android' if key.startswith('android') else key) / ('raw-' + key)
            if any(not (self.out/p).exists() or sha(self.out/p)!=h for p,h in record['raw_files'].items()):
                raise RuntimeError('Raw export changed: ' + key)
            if key == 'ios':
                continue  # Never package an Xcode project for distribution.
            if key.startswith('android'):
                file = next(raw.glob('*.apk' if key=='android-apk' else '*.aab'))
                record['package'] = file.relative_to(self.out).as_posix()
                record['package_sha256'] = sha(file)
                continue
            dest = self.out / key / f'DontTouchMe-v{self.catalog["version"]}-{key}.zip'
            if key == 'macos':
                inspect_macos_zip(raw/'DontTouchMe.zip')
            package_input=hashlib.sha256(json.dumps({'raw':record['raw_files'],'licenses':{p:sha(ROOT/p) for p in self.catalog['licenses']},'version':self.catalog['version'],'publisher':self.catalog['publisher'],'pricing':self.catalog['pricing'],'recipe':1},sort_keys=True).encode()).hexdigest()
            if key == 'macos':
                package_input = hashlib.sha256((package_input+MACOS_RECIPE).encode()).hexdigest()
            if record.get('package_input')==package_input and dest.exists() and sha(dest)==record.get('package_sha256'):
                print(key+': reusing package')
                continue
            with zipfile.ZipFile(dest,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
                if key=='macos':
                    with zipfile.ZipFile(raw/'DontTouchMe.zip') as source:
                        for info in source.infolist(): z.writestr(info,source.read(info.filename))
                else:
                    for file in sorted(raw.rglob('*')):
                        if not file.is_file(): continue
                        info=zipfile.ZipInfo(file.relative_to(raw).as_posix(), (2026,1,1,0,0,0))
                        info.create_system=3
                        info.external_attr=(0o100755 if key=='linux' and file.name.endswith('.x86_64') else 0o100644)<<16
                        info.compress_type=zipfile.ZIP_DEFLATED
                        z.writestr(info,file.read_bytes())
                for file in self.catalog['licenses']: z.write(ROOT/file,'LICENSES/'+Path(file).name)
                z.writestr('README.txt',f"Don't Touch Me — Public Alpha v{self.catalog['version']}\nFree: no payments, ads, accounts or in-app purchases.\nTap or click the blob to start. Swipe across his sword or tap a jab, then tap him when his guard drops. First to 10 wins. Earlier companion saves stay on this device. The old menus are unavailable in the duel.\nContact: {self.catalog['publisher']['email']}\n" + ('Serve this directory over HTTP(S); index.html is the entry point. WebGL2/Wasm required.\n' if key=='web' else 'Linux: run ./DontTouchMe.x86_64 (chmod +x if your extractor loses permissions).\n' if key=='linux' else 'macOS: sealed app signature required; default is ad-hoc, not Developer ID signed or notarized. Gatekeeper may report that Apple could not verify the app. Native gameplay testing is a separate gate.\n' if key=='macos' else 'Windows: unsigned executable; see release report for validation.\n'))
            with zipfile.ZipFile(dest) as z:
                if z.testzip(): raise RuntimeError('Package CRC check failed')
                if key=='web' and 'index.html' not in z.namelist(): raise RuntimeError('Web ZIP entry point is not at root')
            if key == 'macos':
                inspect_macos_zip(dest)
            record.update(package=dest.relative_to(self.out).as_posix(),package_sha256=sha(dest),package_input=package_input)
        self.write_manifest()

    def write_manifest(self):
        self.receipts.update(version=self.catalog['version'],phase=self.catalog['phase'],pricing=self.catalog['pricing'],updated_at=stamp(),repository_commit=git('rev-parse','HEAD'),published=False)
        save(self.out/'manifest.json',self.receipts)

    def web_test(self):
        record=self.receipts['artifacts'].get('web',{})
        if record.get('status')!='built': raise RuntimeError('Export Web first.')
        class Handler(http.server.SimpleHTTPRequestHandler):
            protocol_version = "HTTP/1.1"
            def __init__(handler,*args,**kwargs):
                super().__init__(*args,directory=str(self.out/'web/raw-web'),**kwargs)
            def log_message(handler,*args): pass
        server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler)
        thread=threading.Thread(target=server.serve_forever,daemon=True)
        thread.start()
        try:
            node=shutil.which('node')
            if not node: raise RuntimeError('Web runtime validation requires Node and an installed Playwright/browser; export remains structurally validated only.')
            self.run([node,ROOT/'tests/web_smoke.cjs',f'http://127.0.0.1:{server.server_port}/',self.out/'logs'], 'web-runtime-smoke', timeout=180)
            record['validation']['runtime']='passed: local HTTP, WebGL2, desktop click, mobile-sized touch and resize; automated browser smoke only'
            record['validation']['browser_evidence']='logs/web-smoke.json'
            self.write_manifest()
        except (RuntimeError,subprocess.SubprocessError) as error:
            record['validation']['runtime']='failed: '+str(error).splitlines()[0]
            self.write_manifest()
            raise
        finally:
            server.shutdown(); server.server_close(); thread.join()

    def report(self):
        self.write_manifest()
        # Copy a curated shared handoff once, not once per destination.
        files=['release/catalog/game.json','release/distribution/platforms.json',self.catalog['release_notes'],*self.catalog['licenses'],self.catalog['privacy']['policy'],'release/CONTENT_RATING.md','release/DATA_SAFETY.md','release/APP_STORE_PRIVACY.md','release/listing.json','release/STORE_LISTING.md',*self.catalog['assets']['branding']]
        for file in files:
            dest=self.out/'shared'/file
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/file,dest)
        shutil.copytree(ROOT/'release/assets',self.out/'shared/release/assets',dirs_exist_ok=True)
        available={fmt:key for key,entry in self.receipts['artifacts'].items() if entry['status']=='built' and entry.get('package') for fmt in entry.get('formats',[])}
        for p in self.registry['platforms']:
            if p['id'] == 'gamejolt':
                continue  # Retired as a destination. Preserve existing publication evidence.
            body=f'# {p["name"]} — v{self.catalog["version"]}\n\nSubmission: {p["submission_url"]}\n\nPublication: {p["publication"]["status"]}; live URL: {p["publication"]["live_url"]}; last published: {p["publication"]["last_successfully_published_version"]}.\n\nShared canonical material: ../shared/release/catalog/game.json (all referenced descriptions, identity, assets, ratings, notices and notes).\n\n## Reusable local artifacts\n\n'
            for fmt in p['accepted_formats']:
                if fmt in available:
                    entry=self.receipts['artifacts'][available[fmt]]
                    key=available[fmt]
                    location=f'{key}/raw-{key}/' if fmt.endswith('-directory') else entry['package']
                    if fmt=='macos-app': location+=' (ZIP input; extract .app preserving permissions, then verify on Mac)'
                    body+=f'- [ ] {fmt}: ../{location} — {entry["signing"]}; runtime: {entry["validation"]["runtime"]}\n'
                else: body+=f'- [ ] {fmt}: MISSING / requires a platform adapter or authorized release signing.\n'
            body+='\n## Before any upload\n\n- [ ] Owner explicitly authorizes this destination; this tool never uploads.\n- [ ] Confirm free/no payments/no donations/no currency integration.\n'
            body+=''.join('- [ ] '+x+'\n' for x in p['prerequisites'])
            body+='\nOverrides: '+json.dumps(p['overrides'],ensure_ascii=False)+'\n\nRequirements source: '+p['requirements_source']+'\n'
            (self.out/'checklists'/f'{p["id"]}.md').write_text(body,encoding='utf-8')
        report=f'# Public Alpha v{self.catalog["version"]} — local preparation\n\nNothing uploaded or published. Free, no payment/currency integration.\n\n| Format | Status | Signing/runtime | Package |\n|---|---|---|---|\n'
        for key,entry in self.receipts['artifacts'].items():
            report+=f'| {key} | {entry["status"]} | {entry.get("signing","")}; {entry.get("validation",{}).get("runtime", "; ".join(entry.get("missing",[])) or entry.get("error",""))} | {entry.get("package","—")} |\n'
            if entry['status']=='unavailable': save(self.out/key/'STATUS.json',entry)
        report+='\nSee manifest.json for source commits, validation and checksums; checklists/ for all planned destinations. Local artifact readiness does not certify account setup, platform compatibility or store approval.\n'
        (self.out/'REPORT.md').write_text(report,encoding='utf-8')
        checksums=[]
        for file in sorted(self.out.rglob('*')):
            if file.is_file() and file.name!='SHA256SUMS': checksums.append(f'{sha(file)}  {file.relative_to(self.out).as_posix()}')
        (self.out/'SHA256SUMS').write_text('\n'.join(checksums)+'\n',encoding='utf-8')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command',choices=['sync','doctor','finalize-assets','validate','export','package','report','prepare','verify','web-test','github-release'])
    parser.add_argument('--approval',default='')
    parser.add_argument('--expected-tag-commit',default='')
    parser.add_argument('--godot',default=os.environ.get('GODOT'))
    parser.add_argument('--targets',nargs='+',choices=list(TARGETS),default=list(TARGETS))
    args=parser.parse_args()
    require_release()
    if args.command=='github-release':
        from github_release import main as publish_github
        return publish_github(['publish','--approval',args.approval,'--expected-tag-commit',args.expected_tag_commit])
    if args.command=='sync': return sync()
    release=Release(args.godot)
    if args.command=='doctor': print(json.dumps(release.doctor(),indent=2))
    elif args.command=='finalize-assets': release.finalize_assets()
    elif args.command=='validate': release.validate()
    elif args.command=='export': release.export(args.targets)
    elif args.command=='package': release.package()
    elif args.command=='web-test': release.web_test()
    elif args.command=='report': release.report()
    elif args.command=='prepare':
        release.validate(); release.export(args.targets); release.package(); release.report()
    elif args.command=='verify':
        for line in (release.out/'SHA256SUMS').read_text().splitlines():
            digest,relative=line.split('  ',1)
            if sha(release.out/relative)!=digest: raise RuntimeError('Checksum mismatch: '+relative)
        print('Release checksums verified.')
    if args.command in ['prepare','export'] and any(entry['status']=='failed' for entry in release.receipts['artifacts'].values()):
        return 1
    return 0

if __name__=='__main__':
    try: sys.exit(main())
    except (RuntimeError,ValueError,OSError,subprocess.SubprocessError,KeyError) as error:
        print(str(error),file=sys.stderr); sys.exit(1)
