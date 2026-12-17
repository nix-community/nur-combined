from pathlib import Path


def replace(path, old, new, count=1):
    p = Path(path)
    text = p.read_text()
    found = text.count(old)
    if found < count:
        raise SystemExit(
            f"patch target count mismatch in {path}: expected at least {count}, found {found}: {old[:80]!r}"
        )
    p.write_text(text.replace(old, new, count))


def replace_exact(path, old, new, expected):
    p = Path(path)
    text = p.read_text()
    found = text.count(old)
    if found != expected:
        raise SystemExit(
            f"patch target count mismatch in {path}: expected {expected}, found {found}: {old[:80]!r}"
        )
    p.write_text(text.replace(old, new))


def swap(text, old, new, label):
    if old not in text:
        raise SystemExit(f"{label} patch target missing: {old[:80]!r}")
    return text.replace(old, new, 1)


def drop(text, old, label):
    return swap(text, old, "", label)


def add_cstdlib(path, anchor):
    p = Path(path)
    text = p.read_text()
    if "#include <cstdlib>" not in text:
        if anchor not in text:
            raise SystemExit(f"include anchor missing in {path}: {anchor}")
        p.write_text(text.replace(anchor, anchor + "\n#include <cstdlib>", 1))


add_cstdlib("runtime/src/game_folder.cpp", "#include <cstring>")
add_cstdlib("runtime/src/hle_fs.cpp", "#include <cstdio>")
add_cstdlib("runtime/src/nvn/nvn_shaders.cpp", "#include <cstdio>")


# Keep the launcher's mutable files in the user's data directory, while the
# game code and immutable assets stay directly in the prepared Nix derivation.
replace(
    "launcher/launcher.h",
    "    std::string data;  // its data root (NX_DATA_ROOT): analysis/, extract/romfs, config.ini, user/",
    "    std::string data;  // writable data root (NX_DATA_ROOT): config.ini, user/, mods/\n    std::string game_root;  // immutable prepared game files (NX_GAME_ROOT)",
)

pages = Path("launcher/pages.cpp")
source = pages.read_text()
old = """void set_build(const std::string& folder, bool remember) {
    g_build = Build();
    g_build_problem = find_build(folder, g_build);"""
new = """void set_build(const std::string& folder, bool remember) {
    const char* fixed = std::getenv("PROJECTDODO_PREPARED_GAME");
    const char* writable = std::getenv("PROJECTDODO_STATE_ROOT");
    const std::string selected = fixed ? fixed : folder;
    g_build = Build();
    g_build_problem = find_build(selected, g_build);
    if (*g_build_problem == 0) {
        g_build.game_root = g_build.data;
        if (fixed && writable) g_build.data = writable;
    }"""
if old not in source:
    raise SystemExit("set_build patch target missing")
source = source.replace(old, new, 1)
old = "prepare_library_stale(g_build.data)"
if old not in source:
    raise SystemExit("prepared library check target missing")
source = source.replace(old, "prepare_library_stale(g_build.game_root)", 1)
source = swap(
    source,
    "    if (refresh || for_data != g_build.data) for_data = g_build.data, c = build_contents(g_build.data);",
    "    const std::string& content_root = g_build.game_root.empty() ? g_build.data : g_build.game_root;\n"
    "    if (refresh || for_data != content_root) for_data = content_root, c = build_contents(content_root);",
    "build contents root",
)
old = 'settings().set("launcher.build", folder);'
if old not in source:
    raise SystemExit("launcher.build patch target missing")
source = source.replace(old, 'settings().set("launcher.build", selected);', 1)
old = """    single("##game", kSlotGame, nx::ui::kIconLeaf, tr("launcher.item.game"), tr("launcher.item.game.desc"), true,
           tr("launcher.status.game_missing"), g_game);"""
if old not in source:
    raise SystemExit("game picker patch target missing")
source = source.replace(old, "    // The Nix package supplies the prepared game folder; its path is fixed by the wrapper.", 1)

# The fixed-game package has no folder selection or local preparation flow: the
# wrapper pins the prepared folder (PROJECTDODO_PREPARED_GAME), so Home keeps
# only the actions that still apply. The standalone launcher keeps its setup,
# recovery and folder-picking UI untouched.
source = swap(
    source,
    '    // Settings, Online, Rebuild (or Prepare again), Desktop, Change build folder, Credits.\n',
    '    // Settings, Online, Desktop, Credits.\n',
    "home actions comment",
)
source = swap(
    source,
    '//   home      later starts, with a valid build remembered: Play, Settings, Rebuild, Change build folder\n',
    '//   home      later starts, with a valid build remembered: Play, Settings, Desktop, Credits\n',
    "home page map comment",
)
# Rebuild, Prepare again, Change build folder, Rebuild game and Start over,
# plus the rebuild_from_home helper that drives the rebuild notice/popup.
source = swap(
    source,
    """bool rebuild_from_home(bool start) {
    const std::string folder = settings().get("launcher.build");
    if (!player_beside().empty()) {
        if (!prepare_built() || !is_prepared_folder(folder)) return false;
        if (start) g_prep_back = Page::Home, prep_open({folder}, folder, false), prep_start();
        return true;
    }
    if (*g_build_problem != 0 || !setup_supported() || g_build.exe.rfind(g_build.data, 0) != 0 ||
        g_build.exe.find("build") == std::string::npos)
        return false;
    if (start) start_setup(true);
    return true;
}""",
    "bool rebuild_from_home(bool) { return false; }",
    "rebuild_from_home helper",
)
source = drop(
    source,
    """    const bool player = !player_beside().empty();  // a release: the folder is played as it is, nothing to rebuild
    if (setup_supported() && !player)
        acts.push_back({"##rebuild", kIconHammer, kOrange, tr("launcher.home.rebuild"),
                        tr(can_rebuild ? "launcher.home.rebuild.desc" : "launcher.home.rebuild.unavailable"),
                        can_rebuild && !update_pending(), 1});
    // The game folder's code built for another ACNHRecomp, or not for this computer: prepared again here, keeping the
    // rest (prepare/README.md: run again on the same folder).
    const std::string folder = settings().get("launcher.build");
    const bool again = player && prepare_built() && is_prepared_folder(folder) &&
                       ((valid && g_build_stale) || std::strcmp(g_build_problem, "launcher.reason.no_game_lib") == 0 ||
                        std::strcmp(g_build_problem, "launcher.reason.cpu_game_lib") == 0);
    if (again)
        acts.push_back({"##again", kIconRefresh, kGreen, tr("launcher.home.prepare_again"),
                        tr(valid ? "launcher.home.prepare_again.stale" : "launcher.home.prepare_again.desc"),
                        !update_pending(), 5});
""",
    "home rebuild and prepare-again actions",
)
source = drop(
    source,
    """    acts.push_back({"##change", nx::ui::kIconFolder, kBlue, tr(player ? "launcher.home.change_game" : "launcher.home.change"),
                    tr(player ? "launcher.home.change_game.desc" : "launcher.home.change.desc"), true, 2});
    // The folder prepared again by this launcher's version, without the preparation's pages: what it brings (new game
    // code, shader lists) is made, the rest kept. The stale folder's own row above says the same.
    if (player && !again && prepare_built() && is_prepared_folder(folder))
        acts.push_back({"##rebuild_game", kIconRefresh, kBlue, tr("launcher.home.rebuild_game"),
                        tr("launcher.home.rebuild_game.desc"), !update_pending(), 9});
""",
    "home change-folder and rebuild-game actions",
)
source = drop(
    source,
    """    if (player_beside().empty())  // a release has no setup to start over
        acts.push_back({"##start_over", nx::ui::kIconFolder, kBrown, tr("launcher.home.start_over"),
                        tr("launcher.home.start_over.desc"), true, 7});
""",
    "home start-over action",
)
source = drop(source, '    const bool can_rebuild = valid && setup_supported() &&\n'
                      '                             g_build.exe.rfind(g_build.data, 0) == 0 && g_build.exe.find("build") != std::string::npos;\n',
              "home can_rebuild flag")
source = drop(source, "            if (a.action == 1) start_setup(true);\n", "home rebuild dispatch")
source = drop(source, "            if (a.action == 2) pick(kPickBuild);\n", "home change-folder dispatch")
source = drop(source, "            if (a.action == 5) g_prep_back = Page::Home, prep_open({folder}, folder, false);\n",
              "home prepare-again dispatch")
source = drop(source, "            if (a.action == 9) g_prep_back = Page::Home, prep_open({folder}, folder, false), prep_start();\n",
              "home rebuild-game dispatch")
source = drop(source, "            if (a.action == 7) g_banner.clear(), g_page = Page::Welcome;\n",
              "home start-over dispatch")
source = swap(
    source,
    """    std::string build = s.get("launcher.build");
    // A version other than the last one that ran: updated, here or by hand. Without one stored, a launcher from before
    // this check ran if a game folder is set.
    if (const std::string last = s.get("launcher.last_version"); last != current_version()) {
        if (!last.empty() || !build.empty()) s.set("launcher.rebuild_notice", "1");
        s.set("launcher.last_version", current_version());
        s.save();
        g_rebuild_popup = s.get("launcher.rebuild_notice") == "1";
    }
    g_rebuild_notice = s.get("launcher.rebuild_notice") == "1";""",
    """    std::string build = s.get("launcher.build");
    if (const char* fixed = std::getenv("PROJECTDODO_PREPARED_GAME"); fixed && *fixed) {
        build = fixed;
        if (s.get("launcher.build") != build || s.get("launcher.rebuild_notice") != "0" ||
            s.get("launcher.last_version") != current_version()) {
            s.set("launcher.build", build);
            s.set("launcher.rebuild_notice", "0");
            s.set("launcher.last_version", current_version());
            s.save();
        }
        g_rebuild_popup = g_rebuild_notice = false;
    } else {
        // A version other than the last one that ran: updated, here or by hand. Without one stored, a launcher from before
        // this check ran if a game folder is set.
        if (const std::string last = s.get("launcher.last_version"); last != current_version()) {
            if (!last.empty() || !build.empty()) s.set("launcher.rebuild_notice", "1");
            s.set("launcher.last_version", current_version());
            s.save();
            g_rebuild_popup = s.get("launcher.rebuild_notice") == "1";
        }
        g_rebuild_notice = s.get("launcher.rebuild_notice") == "1";
    }""",
    "pages_init fixed prepared game",
)
source = swap(
    source,
    """void pages_drop(const std::string& path, float x, float y) {
    g_dragging = false;
    if (g_page == Page::Build || g_page == Page::Preparing) return;""",
    """void pages_drop(const std::string& path, float x, float y) {
    g_dragging = false;
    if (std::getenv("PROJECTDODO_PREPARED_GAME")) return;
    if (g_page == Page::Build || g_page == Page::Preparing) return;""",
    "pages_drop fixed prepared game",
)
pages.write_text(source)

# Pass the distinct roots to the player in BOTH launch_game() and
# shader_build_start(). Keep normal non-Nix launcher behavior unchanged:
# NX_GAME_ROOT falls back to NX_DATA_ROOT when it is unset.
replace_exact(
    "launcher/pipeline.cpp",
    '    SDL_SetEnvironmentVariable(env, "NX_DATA_ROOT", b.data.c_str(), true);',
    '    SDL_SetEnvironmentVariable(env, "NX_DATA_ROOT", b.data.c_str(), true);\n    if (!b.game_root.empty()) SDL_SetEnvironmentVariable(env, "NX_GAME_ROOT", b.game_root.c_str(), true);',
    2,
)
replace(
    "runtime/src/game_folder.cpp",
    '    std::string why = load_game(data_root());',
    '    const char* root = std::getenv("NX_GAME_ROOT");\n    std::string why = load_game(root ? root : data_root());',
)
replace(
    "runtime/src/main.cpp",
    '    load_modules(mods.data(), mods.size(), plat::data_root() + "/analysis");',
    '    const char* root = std::getenv("NX_GAME_ROOT");\n    load_modules(mods.data(), mods.size(), (root ? std::string(root) : plat::data_root()) + "/analysis");',
)
replace(
    "runtime/src/main.cpp",
    '    load_modules(mods, sizeof(mods) / sizeof(mods[0]), plat::data_root() + "/analysis");',
    '    const char* root = std::getenv("NX_GAME_ROOT");\n    load_modules(mods, sizeof(mods) / sizeof(mods[0]), (root ? std::string(root) : plat::data_root()) + "/analysis");',
)

hle = Path("runtime/src/hle_fs.cpp")
s = hle.read_text()
old = """        fs::path r = data_root() / "romfs";
        return fs::is_directory(r, ec) ? r : data_root() / "extract" / "romfs";"""
if old not in s:
    raise SystemExit("RomFS root patch target missing")
s = s.replace(
    old,
    """        const char* game_root = std::getenv("NX_GAME_ROOT");
        if (game_root) {
            fs::path prepared = fs::u8path(game_root);
            if (fs::is_regular_file(prepared / "romfs.pak", ec)) return data_root() / "romfs";
            fs::path r = prepared / "romfs";
            return fs::is_directory(r, ec) ? r : prepared / "extract" / "romfs";
        }
        fs::path r = data_root() / "romfs";
        return fs::is_directory(r, ec) ? r : data_root() / "extract" / "romfs";""",
    1,
)
old = 'plat::fopen_utf8(plat::data_root() + "/romfs.pak", "rb")'
if old not in s:
    raise SystemExit("RomFS archive path patch target missing")
s = s.replace(old, 'plat::fopen_utf8((std::getenv("NX_GAME_ROOT") ? std::string(std::getenv("NX_GAME_ROOT")) : plat::data_root()) + "/romfs.pak", "rb")', 1)
old = 'plat::fopen_utf8(plat::data_root() + "/.import/index.tsv", "rb")'
new = 'plat::fopen_utf8((std::getenv("NX_GAME_ROOT") ? std::string(std::getenv("NX_GAME_ROOT")) : plat::data_root()) + "/.import/index.tsv", "rb")'
if old not in s:
    raise SystemExit("import index path patch target missing")
s = s.replace(old, new, 1)
old = 'std::string full = utf8(p), root = utf8(data_root());'
if old not in s:
    raise SystemExit("lost-file root patch target missing")
s = s.replace(
    old,
    'const char* game_root = std::getenv("NX_GAME_ROOT");\n    std::string full = utf8(p), root = utf8(game_root ? fs::u8path(game_root) : data_root());',
    1,
)
s = swap(
    s,
    '    const fs::path aoc = data_root() / "aoc", p = aoc / std::to_string(index);',
    '    const char* game_root = std::getenv("NX_GAME_ROOT");\n    const fs::path aoc = (game_root ? fs::u8path(game_root) : data_root()) / "aoc", p = aoc / std::to_string(index);',
    "aoc_dir root",
)
s = swap(
    s,
    '    for (auto& e : fs::directory_iterator(data_root() / "aoc", ec)) {',
    '    const char* game_root = std::getenv("NX_GAME_ROOT");\n    for (auto& e : fs::directory_iterator((game_root ? fs::u8path(game_root) : data_root()) / "aoc", ec)) {',
    "aoc_indexes root",
)
hle.write_text(s)

replace(
    "runtime/src/rustendo_client.cpp",
    '    std::ifstream in(data_root() + "/game.ini");',
    '    const char* root = std::getenv("NX_GAME_ROOT");\n    std::ifstream in((root ? std::string(root) : data_root()) + "/game.ini");',
)

# Read packaged shader translations and shader metadata from the immutable
# derivation; diagnostic outputs, pipeline caches, and progress files continue
# to use NX_DATA_ROOT.
shaders = Path("runtime/src/nvn/nvn_shaders.cpp")
s = shaders.read_text()
old = 'const std::string path = plat::data_root() + "/spirv.pak";'
if old not in s:
    raise SystemExit("SPIR-V archive path patch target missing")
s = s.replace(old,
              'const char* root = std::getenv("NX_GAME_ROOT");\n        const std::string path = (root ? std::string(root) : plat::data_root()) + "/spirv.pak";', 1)
old = 'read_whole(plat::data_root() + "/spirv_hdr/" + hash + ".spv", out)'
if old not in s:
    raise SystemExit("header SPIR-V path patch target missing")
s = s.replace(old,
              'read_whole((std::getenv("NX_GAME_ROOT") ? std::string(std::getenv("NX_GAME_ROOT")) : plat::data_root()) + "/spirv_hdr/" + hash + ".spv", out)', 1)
old = 'read_whole(plat::data_root() + "/spirv/" + hash + ".spv", out)'
if old not in s:
    raise SystemExit("SPIR-V path patch target missing")
s = s.replace(old,
              'read_whole((std::getenv("NX_GAME_ROOT") ? std::string(std::getenv("NX_GAME_ROOT")) : plat::data_root()) + "/spirv/" + hash + ".spv", out)', 1)
s = swap(
    s,
    '    std::string dir = plat::data_root() + "/spirv/", text;',
    '    const char* root = std::getenv("NX_GAME_ROOT");\n    std::string dir = (root ? std::string(root) : plat::data_root()) + "/spirv/", text;',
    "SPIR-V results.tsv dir",
)
s = swap(
    s,
    '    std::string dir = plat::data_root() + "/spirv/";',
    '    const char* root = std::getenv("NX_GAME_ROOT");\n    std::string dir = (root ? std::string(root) : plat::data_root()) + "/spirv/";',
    "SPIR-V lookup dir",
)
shaders.write_text(s)

builder = Path("runtime/src/nvn/nvn_pipeline_builder.cpp")
s = builder.read_text()
s = swap(
    s,
    '    const std::string root = plat::data_root(), progress_path = root + "/pipelines_build.txt";',
    '    const std::string root = plat::data_root(), progress_path = root + "/pipelines_build.txt";\n'
    '    const char* env_game_root = std::getenv("NX_GAME_ROOT");\n'
    '    const std::string game_root = env_game_root ? std::string(env_game_root) : root;',
    "pipeline builder game_root",
)
s = swap(
    s,
    '    const std::string programs_path = root + "/spirv/programs.tsv", compute_path = root + "/spirv/compute.tsv";',
    '    const std::string programs_path = game_root + "/spirv/programs.tsv", compute_path = game_root + "/spirv/compute.tsv";',
    "pipeline builder programs/compute paths",
)
s = swap(
    s,
    '        for (const auto& r : read_tsv(root + "/spirv/results.tsv")) {',
    '        for (const auto& r : read_tsv(game_root + "/spirv/results.tsv")) {',
    "pipeline builder results.tsv path",
)
builder.write_text(s)
