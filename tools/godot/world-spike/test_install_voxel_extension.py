import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import install_voxel_extension as installer


class VoxelInstallerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.project = self.root / "project"
        self.project.mkdir()
        (self.project / "project.godot").write_text("config_version=5")
        self.archive = self.root / "voxel.zip"

    def make_archive(self, *names):
        with zipfile.ZipFile(self.archive, "w") as archive:
            for name in names:
                archive.writestr(name, "fixture")
        return hashlib.sha256(self.archive.read_bytes()).hexdigest()

    def test_install_and_refuse_overwrite(self):
        digest = self.make_archive("addons/zylann.voxel/voxel.gdextension")
        with patch.object(installer, "SHA256", digest):
            dest = installer.install(self.project, self.archive)
            self.assertTrue((dest / "voxel.gdextension").is_file())
            with self.assertRaises(FileExistsError):
                installer.install(self.project, self.archive)

    def test_wrong_digest_leaves_no_addon(self):
        self.make_archive("addons/zylann.voxel/voxel.gdextension")
        with self.assertRaises(ValueError):
            installer.install(self.project, self.archive)
        self.assertFalse((self.project / "addons").exists())

    def test_traversal_and_missing_descriptor_fail_closed(self):
        for names in (("addons/zylann.voxel/../../escape",), ("addons/zylann.voxel/LICENSE.md",)):
            digest = self.make_archive(*names)
            with patch.object(installer, "SHA256", digest):
                with self.assertRaises(ValueError):
                    installer.install(self.project, self.archive)
            self.assertFalse((self.project / "addons").exists())
            self.assertFalse((self.project / "escape").exists())


if __name__ == "__main__":
    unittest.main()
