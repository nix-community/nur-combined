-- Resolve dependencies from the build environment instead of xrepo.
local system_links = {
    openssl3 = {"ssl", "crypto"},
    spdlog = {"spdlog", "fmt"},
    sqlite3 = {"sqlite3"},
}

-- Defines the xmake package recipes would add.
local package_defines = {
    ["crossdesk-websocketpp"] = {"_WEBSOCKETPP_CPP11_STL_"},
}

function add_requires(...) end

function add_packages(...)
    for _, name in ipairs({...}) do
        if system_links[name] then
            add_links(system_links[name])
        end
        if package_defines[name] then
            add_defines(package_defines[name])
        end
    end
end
