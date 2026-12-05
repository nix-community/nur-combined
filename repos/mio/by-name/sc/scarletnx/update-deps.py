import base64
import json
import pathlib
import sys

# Dependencies of the Linux desktop build. SDL3 and shader tools come from Nixpkgs.
keys = """
azahar-bad-word-list azahar-country-list azahar-shared-font
cacert cgltf curl dav1d enet ffmpeg fidelityfx-fsr2 jemalloc libdeflate
lunasvg lz4 miniz noto-sans-jp-subset noto-sans-kr-subset noto-sans-sc-subset
noto-sans-tc-subset openssl plutovg renderdoc_app rnnoise
smaa-area-tex smaa-search-tex smaa-shader unifont volk vulkan-headers xxhash
yuzu-oss-extension yyjson zstd
""".split()

manifest = json.loads(pathlib.Path(sys.argv[1]).read_text())
deps = {}
for key in sorted(keys):
    entry = manifest[key]
    numeric_version = entry.get("numeric_version", "")
    version = entry["version"].replace("%NUMERIC_VERSION%", numeric_version)
    if "url" in entry:
        url = entry["url"]
    else:
        repo = entry["repo"]
        if "artifact" in entry:
            artifact = entry["artifact"].replace("%NUMERIC_VERSION%", numeric_version)
            artifact = artifact.replace("%VERSION%", version)
            url = f"https://github.com/{repo}/releases/download/{version}/{artifact}"
        else:
            url = f"https://codeload.github.com/{repo}/tar.gz/{version}"
    digest = base64.b64encode(bytes.fromhex(entry["hash"])).decode()
    deps[key] = {"url": url, "hash": f"sha512-{digest}"}

print(json.dumps(deps, indent=2))
