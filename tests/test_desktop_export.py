"""Desktop release gates. No Godot installation or licensed audio required."""
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

from release.tools import release


class DesktopExports(unittest.TestCase):
    def test_filters_keep_desktop_adapter_out_of_mobile_and_web(self):
        presets = (release.ROOT / 'export_presets.cfg').read_text()
        with patch.object(release, 'private_alpha', return_value=True), patch.object(
                release, 'licensed_streams', return_value={}):
            for platform in ['Windows Desktop', 'Linux', 'Android', 'iOS', 'Web', 'macOS']:
                with self.subTest(platform=platform):
                    sample = f'[preset.0]\nplatform="{platform}"\ncustom_features=""\nexclude_filter="tests/*"\n'
                    result = release.release_filters(sample)
                    self.assertEqual('native/*' in result, platform not in ('Windows Desktop', 'Linux'))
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
        with ZipFile(io.BytesIO(), 'w') as pack:
            pack.writestr('project.binary', b'ordinary')
            with self.assertRaisesRegex(RuntimeError, 'feature'):
                release.check_player_pack(pack, 'linux')

    def test_reject_missing_or_wrong_lock(self):
        with tempfile.TemporaryDirectory() as tmp:
            for key, name in release.DESKTOP_LIBS.items():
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
            for log in ('Godot Engine\n', 'DTM_PLAYER_READY\nSCRIPT ERROR: failed'):
                run.return_value = (0, log)
                with self.assertRaisesRegex(RuntimeError, 'full player'):
                    runner.player_smoke(Path('game.exe'), 'windows')
            run.return_value = (0, 'DTM_PLAYER_READY\n')
            runner.player_smoke(Path('game.exe'), 'windows')
            self.assertIn('--verify-player', run.call_args.args[0])
            self.assertFalse(Path(run.call_args.kwargs['profile']).exists())
