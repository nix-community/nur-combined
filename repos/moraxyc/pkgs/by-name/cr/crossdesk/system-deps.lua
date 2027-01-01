-- Resolve dependencies from the build environment instead of xrepo.
local system_links = {
    atspi = {"atspi"},
    dav1d = {"dav1d"},
    kcp = {"kcp"},
    kvazaar = {"kvazaar"},
    libcurl = {"curl"},
    libdatachannel = {"datachannel"},
    libnice = {"nice", "gio-2.0", "gobject-2.0", "glib-2.0"},
    libopus = {"opus"},
    libsdl3 = {"SDL3"},
    libsrtp = {"srtp2"},
    libyuv = {"yuv"},
    openfec = {"openfec"},
    openh264 = {"openh264"},
    openssl3 = {"ssl", "crypto"},
    slint = {"slint_cpp"},
    spdlog = {"spdlog", "fmt"},
    ["svt-av1"] = {"SvtAv1Enc"},
}

function add_requires(...) end
function add_requireconfs(...) end

-- Header-only packages fetched by Nix, keyed by xmake package name.
local header_dirs = {
    concurrentqueue = "CONCURRENTQUEUE_DIR",
    ["cpp-httplib"] = "HTTPLIB_DIR",
}

-- Defines the xmake package recipes or on_load hooks would add.
local package_defines = {
    atspi = {"CROSSDESK_HAS_ATSPI=1"},
    ["cpp-httplib"] = {"CPPHTTPLIB_OPENSSL_SUPPORT"},
}

function add_packages(...)
    for _, name in ipairs({...}) do
        if name == "tinyfiledialogs" then
            local dir = os.getenv("TINYFILEDIALOGS_DIR")
            add_files(path.join(dir, "tinyfiledialogs.c"))
            add_includedirs(dir)
        elseif type(name) == "string" then
            if system_links[name] then
                add_links(system_links[name])
            end
            if header_dirs[name] then
                add_sysincludedirs(os.getenv(header_dirs[name]))
            end
            if package_defines[name] then
                add_defines(package_defines[name])
            end
        end
    end
end
