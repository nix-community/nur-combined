"""Check DevEco plugin archives without loading any plugin code."""

from io import BytesIO
import json
from pathlib import PurePosixPath
import re
import stat
import sys
from xml.etree import ElementTree
from zipfile import ZipFile

ASCF = "deveco-ascf-plugin"
CODE = "deveco-code-plugin"
LANCEDB = "@lancedb/lancedb-linux-x64-gnu"
PLUGINS = {
    ASCF: ("ascf-support-plugin", "ASCF-Support-Plugin", "com.huawei.ascf-devtools"),
    CODE: ("deveco-code-plugin", "CodeElfPlugin", "com.huawei.deveco.intelligent-assistant"),
}


def read_member(archive, path, limit=256 * 1024):
    if archive.namelist().count(path) != 1 or archive.getinfo(path).file_size > limit:
        raise SystemExit(f"missing, duplicate or oversized plugin file: {path}")
    return archive.read(path)


def verify_plugin(archive, name, version):
    root, jar, plugin_id = PLUGINS[name]
    seen = set()
    for entry in archive.infolist():
        path = PurePosixPath(entry.filename)
        if (not path.parts or path.parts[0] != root or ".." in path.parts
                or "\\" in entry.filename or path in seen or stat.S_ISLNK(entry.external_attr >> 16)):
            raise SystemExit(f"{name}: unexpected plugin archive path {entry.filename!r}")
        seen.add(path)

    data = read_member(archive, f"{root}/lib/{jar}-{version}.jar", 64 * 1024**2)
    with ZipFile(BytesIO(data)) as plugin:
        descriptor = ElementTree.fromstring(read_member(plugin, "META-INF/plugin.xml"))
    fields = {"id": plugin_id, "version": version, "vendor": "Huawei"}
    if descriptor.tag != "idea-plugin" or any(
        len(descriptor.findall(k)) != 1 or descriptor.findtext(k) != v for k, v in fields.items()
    ):
        raise SystemExit(f"{name}: unexpected plugin identity or version")

    if name == CODE:
        modules = f"{root}/lancedb_server/node_modules"
        package = json.loads(read_member(archive, f"{modules}/@lancedb/lancedb/package.json"))
        native = package.get("optionalDependencies", {}).get(LANCEDB, "")
        if (package.get("name") != "@lancedb/lancedb" or not re.fullmatch(r"\d+\.\d+\.\d+", native)
                or package.get("version") != native or any(
                    x.startswith(f"{modules}/{LANCEDB}/") for x in archive.namelist()
                )):
            raise SystemExit(f"{name}: review the bundled LanceDB dependencies")
        return native
    return None


if __name__ == "__main__":
    name, version, src = sys.argv[1:]
    with ZipFile(src) as archive:
        print(verify_plugin(archive, name, version) or "")
