"""Desktop release gates. No Godot installation or licensed audio required."""
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

from release.tools import release


class DesktopExports(unittest.TestCase):
    def test_duel_entry_alone_is_not_a_playable_pack(self):
        with ZipFile(io.BytesIO(), 'w') as pack:
            pack.writestr('rivalry/app.tscn', b'scene')
            pack.writestr('rivalry/app.gd', b'entry')
            with self.assertRaisesRegex(RuntimeError, 'three/duel'):
                release.check_duel_resources(pack)
            for name in ('duel', 'exchange', 'tempo'):
                path = 'rivalry/three/' + name + '.gd'
                pack.writestr(path + '.remap', f'[remap]\npath="res://{path}c"')
            with self.assertRaisesRegex(RuntimeError, 'three/duel'):
                release.check_duel_resources(pack)
            for name in ('duel', 'exchange', 'tempo'):
                pack.writestr('rivalry/three/' + name + '.gdc', b'compiled')
            release.check_duel_resources(pack)

    def test_filters_keep_desktop_adapter_out_of_mobile_and_web(self):
        presets = (release.ROOT / 'export_presets.cfg').read_text()
        with patch.object(release, 'private_alpha', return_value=True), patch.object(
                release, 'licensed_streams', return_value={}):
            for platform in ['Windows Desktop', 'Linux', 'Android', 'iOS', 'Web', 'macOS']:
                with self.subTest(platform=platform):
                    sample = f'[preset.0]\nplatform="{platform}"\ncustom_features=""\nexclude_filter="tests/*"\n'
                    result = release.release_filters(sample)
                    self.assertEqual('native/*' in result, platform not in ('Windows Desktop', 'Linux', 'macOS'))
                    self.assertEqual(result, release.release_filters(result))
                    self.assertIn('tests/*', result)
            self.assertEqual(release.release_filters(presets), release.release_filters(release.release_filters(presets)))

    def test_desktop_requires_feature_and_registered_extension(self):
        with ZipFile(io.BytesIO(), 'w') as pack:
            pack.writestr('project.binary', b'dtm_alpha')
            pack.writestr(release.DESCRIPTOR, b'config')
            with self.assertRaisesRegex(RuntimeError, 'not registered'):
                release.check_player_pack(pack, 'windows')
            pack.writestr('.godot/extension_list.cfg', 'res://' + release.DESCRIPTOR + '\n')
            release.check_player_pack(pack, 'windows')
            release.check_player_pack(pack, 'linux')
            release.check_player_pack(pack, 'macos')
            with self.assertRaisesRegex(RuntimeError, 'non-desktop'):
                release.check_player_pack(pack, 'ios')
        with ZipFile(io.BytesIO(), 'w') as pack:
            pack.writestr('project.binary', b'ordinary')
            with self.assertRaisesRegex(RuntimeError, 'feature'):
                release.check_player_pack(pack, 'linux')

    def test_reject_missing_or_wrong_lock(self):
        with tempfile.TemporaryDirectory() as tmp:
            for key, name in release.DESKTOP_LIBS.items():
                if key == 'macos':
                    continue  # Signed inside the bundle.
                for state in ('missing', 'wrong'):
                    with self.subTest(key=key, state=state):
                        if state == 'wrong':
                            (Path(tmp) / name).write_bytes(b'wrong')
                        with self.assertRaisesRegex(RuntimeError, 'save lock'):
                            release.check_library(Path(tmp), key)

    def test_android_excludes_even_nested_desktop_files(self):
        for path in ('base/lib/arm64-v8a/profile_lock.so', 'assets/profile_lock.dll',
                     'assetPackInstallTime/assets/.godot/extension_list.cfg'):
            with ZipFile(io.BytesIO(), 'w') as pack:
                pack.writestr('base/manifest/AndroidManifest.xml', b'android')
                release.reject_desktop_lock(pack)
                pack.writestr(path, b'res://native/profile_lock.gdextension')
                with self.assertRaisesRegex(RuntimeError, 'non-desktop'):
                    release.reject_desktop_lock(pack)

    def test_clean_exit_in_limited_room_is_a_failure(self):
        runner = object.__new__(release.Release)
        with patch.object(runner, 'run') as run:
            for log in ('Godot Engine\n', 'DTM_PLAYER_READY\n', 'DTM_DUEL_READY\n',
                        'DTM_PLAYER_READY\nDTM_DUEL_READY\nSCRIPT ERROR: failed'):
                run.return_value = (0, log)
                with self.assertRaisesRegex(RuntimeError, 'full player'):
                    runner.player_smoke(Path('game.exe'), 'windows')
            run.return_value = (0, 'DTM_DUEL_READY\nDTM_PLAYER_READY\n')
            runner.player_smoke(Path('game.exe'), 'windows')
            self.assertIn('--verify-player', run.call_args.args[0])
            self.assertFalse(Path(run.call_args.kwargs['profile']).exists())
            with patch.object(release, 'private_alpha', return_value=True):
                with self.assertRaisesRegex(RuntimeError, 'duel sound actions'):
                    runner.player_smoke(Path('game.exe'), 'windows')
                run.return_value = (0, 'DTM_DUEL_READY\nDTM_PLAYER_READY\nDTM_DUEL_AUDIO_READY 21\n')
                runner.player_smoke(Path('game.exe'), 'windows')

    def test_universal_mac_lock_must_match_the_local_build(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'profile_lock.dylib'
            with self.assertRaisesRegex(RuntimeError, 'Missing macOS'):
                release.check_mac_lock(path)
            path.touch()
            universal = 'UUID: ABCD (arm64)\nUUID: 1234 (x86_64)\n'
            with patch.object(release, 'ROOT', Path(tmp)), patch.object(
                    release, 'LOCK_DIR', '.'), patch.object(release.subprocess, 'check_output') as read:
                read.return_value = universal
                release.check_mac_lock(path)
                read.return_value = 'UUID: ABCD (arm64)'
                with self.assertRaisesRegex(RuntimeError, 'architecture'):
                    release.check_mac_lock(path)
                read.side_effect = [universal, universal, b'wrong code', b'expected code']
                with self.assertRaisesRegex(RuntimeError, 'Wrong macOS'):
                    release.check_mac_lock(path)
                read.side_effect = [universal, universal.replace('1234', '5678')]
                with self.assertRaisesRegex(RuntimeError, 'Wrong macOS'):
                    release.check_mac_lock(path)

    def test_ios_requires_alpha_without_desktop_adapter(self):
        with ZipFile(io.BytesIO(), 'w') as pack:
            pack.writestr('project.binary', b'ordinary')
            with self.assertRaisesRegex(RuntimeError, 'feature'):
                release.check_player_pack(pack, 'ios')
        with ZipFile(io.BytesIO(), 'w') as pack:
            pack.writestr('project.binary', b'dtm_alpha')
            release.check_player_pack(pack, 'ios')
            pack.writestr('Frameworks/profile_lock.dylib', b'not allowed')
            with self.assertRaisesRegex(RuntimeError, 'non-desktop'):
                release.check_player_pack(pack, 'ios')

    def test_ios_local_configuration_only_updates_production_project(self):
        presets = (release.ROOT / 'export_presets.cfg').read_text()
        catalog = dict(version='0.1.2', native_version='0.1.2', ios_build_version=3)
        configured = release.ios_presets(presets, catalog, 'TESTTEAM00')
        self.assertEqual(configured.split('name="iOS"')[0], presets.split('name="iOS"')[0])
        self.assertEqual(configured.count('TESTTEAM00'), 1)
        self.assertIn('application/version="3"', configured)
        self.assertIn('application/short_version="0.1.2"', configured)
        self.assertEqual(release.ios_presets(configured, catalog, 'TESTTEAM00'), configured)
        with self.assertRaisesRegex(RuntimeError, 'identity'):
            release.ios_presets(presets.replace('project_only=true', 'project_only=false'), catalog, 'TESTTEAM00')
        with self.assertRaisesRegex(RuntimeError, 'build'):
            release.ios_presets(presets, dict(catalog, ios_build_version=2), 'TESTTEAM00')
