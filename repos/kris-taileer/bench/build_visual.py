import argparse
import hashlib
import importlib.metadata
import pathlib
import os
import shutil
import subprocess
import sys
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
DATA_URL = "https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/65727574dfcd264acbb0c3e07860e4e9e9b22185/"
FONT_URL = "https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_2_37/dejavu-fonts-ttf-2.37.zip"


def fetch(url, destination, digest):
    if not destination.exists():
        with urllib.request.urlopen(url, timeout=90) as response:
            destination.write_bytes(response.read())
    if hashlib.sha256(destination.read_bytes()).hexdigest() != digest:
        raise ValueError(f"asset digest mismatch: {destination}")


def assets(destination):
    destination.mkdir(parents=True, exist_ok=True)
    fetch(DATA_URL + "eng.traineddata", destination / "eng.traineddata",
          "7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2")
    fetch(DATA_URL + "LICENSE", destination / "tessdata-LICENSE",
          "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30")
    archive = destination.parent / "dejavu-fonts.zip"
    fetch(FONT_URL, archive, "7576310b219e04159d35ff61dd4a4ec4cdba4f35c00e002a136f00e96a908b0a")
    with zipfile.ZipFile(archive) as source:
        for name, output in [("ttf/DejaVuSansMono-Bold.ttf", "DejaVuSansMono-Bold.ttf"),
                             ("LICENSE", "font-LICENSE")]:
            (destination / output).write_bytes(source.read("dejavu-fonts-ttf-2.37/" + name))


def notices(destination):
    destination.mkdir(parents=True, exist_ok=True)
    for name in ("numpy", "Pillow", "tesserocr", "pyinstaller"):
        dist = importlib.metadata.distribution(name)
        directory = destination / name
        directory.mkdir(exist_ok=True)
        for file in dist.files or []:
            if any(part.lower().startswith(("license", "copying", "notice", "sboms")) for part in file.parts):
                source = dist.locate_file(file)
                if source.is_file():
                    target = directory / pathlib.Path(*file.parts)
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(source, target)
        (directory / "METADATA").write_text(dist.read_text("METADATA"), encoding="utf-8")
    python_license = pathlib.Path(sys.base_prefix) / "LICENSE.txt"
    if not python_license.is_file():
        python_license = pathlib.Path(sys.base_prefix) / "lib" / f"python{sys.version_info.major}.{sys.version_info.minor}" / "LICENSE.txt"
    if not python_license.is_file():
        raise FileNotFoundError("Python runtime license required")
    shutil.copyfile(python_license, destination / "python-LICENSE")


def build(output):
    output = output.resolve()
    data = output / "visual-assets"
    assets(data)
    env = dict(os.environ, UNPAXER_OCR_FONT=str(data / "DejaVuSansMono-Bold.ttf"), TESSDATA_PREFIX=str(data))
    subprocess.run([sys.executable, "-B", str(ROOT / "tests/visual_test.py")], env=env, check=True)
    subprocess.run([sys.executable, "-m", "PyInstaller", "--noconfirm", "--clean",
                    "--onedir", "--name", "visual", "--distpath", str(output),
                    "--workpath", str(output / "work"), "--specpath", str(output),
                    "--collect-all", "tesserocr", "--add-data", f"{data}:visual-assets",
                    str(ROOT / "src/visual.py")], check=True)
    notices(output / "visual" / "licenses")
    worker = output / "visual" / ("visual.exe" if sys.platform == "win32" else "visual")
    subprocess.run([worker, "check"], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=pathlib.Path)
    build(parser.parse_args().output)
