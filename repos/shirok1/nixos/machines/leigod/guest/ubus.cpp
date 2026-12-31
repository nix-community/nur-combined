// Read-only OpenWrt RPC subset used by the router UI.
#include "rtnetlink.hpp"

#include <fstream>
#include <iostream>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>

#include <nlohmann/json.hpp>
#include <uci.h>

using json = nlohmann::json;

static json section_values(uci_section *section, int index) {
    json values = {{".type", section->type},
                   {".name", section->e.name},
                   {".anonymous", section->anonymous},
                   {".index", index}};
    uci_element *entry;
    uci_foreach_element(&section->options, entry) {
        auto *option = uci_to_option(entry);
        auto &value = values[entry->name];
        if (option->type == UCI_TYPE_STRING) {
            value = option->v.string;
        } else if (option->type == UCI_TYPE_LIST) {
            value = json::array();
            uci_element *item;
            uci_foreach_element(&option->v.list, item) { value.push_back(item->name); }
        }
    }
    return values;
}

static json uci_get(const json &request) {
    const auto config = request.at("config").get<std::string>();
    if (config != "network" && config != "dhcp" && config != "system" && config != "wireless")
        throw std::runtime_error("unsupported UCI config");

    std::unique_ptr<uci_context, decltype(&uci_free_context)> ctx(uci_alloc_context(),
                                                                  uci_free_context);
    uci_package *package = nullptr;
    if (!ctx || uci_load(ctx.get(), config.c_str(), &package) != UCI_OK)
        throw std::runtime_error("cannot load UCI config");

    // Preserve libuci's anonymous names and the unfiltered section indices.
    json sections = json::object();
    int index = 0;
    uci_element *entry;
    uci_foreach_element(&package->sections, entry) {
        auto *section = uci_to_section(entry);
        if (request.contains("section")) {
            if (request.at("section") == entry->name) {
                auto values = section_values(section, index);
                if (request.contains("option"))
                    return {{"value", values.at(request.at("option").get<std::string>())}};
                return {{"values", values}};
            }
        } else if (!request.contains("type") || request.at("type") == section->type) {
            sections[entry->name] = section_values(section, index);
        }
        ++index;
    }
    if (request.contains("section"))
        throw std::runtime_error("unknown UCI section");
    return {{"values", sections}};
}

static json interface_status() {
    const unsigned index = if_nametoindex("br-lan");
    if (!index)
        throw std::runtime_error("cannot find br-lan");

    auto ipv4 = json::array(), routes = json::array(), dns = json::array();
    rtnetlink::Socket socket;
    ifaddrmsg address_filter{};
    address_filter.ifa_family = AF_INET;
    socket.dump(RTM_GETADDR, RTM_NEWADDR, address_filter, [&](ifaddrmsg *msg, int length) {
        if (msg->ifa_family != AF_INET || msg->ifa_index != index)
            return;
        if (auto local = rtnetlink::attribute(IFA_RTA(msg), length, IFA_LOCAL))
            ipv4.push_back({{"address", rtnetlink::ipv4(*local)}, {"mask", msg->ifa_prefixlen}});
    });

    rtmsg route_filter{};
    route_filter.rtm_family = AF_INET;
    socket.dump(RTM_GETROUTE, RTM_NEWROUTE, route_filter, [&](rtmsg *msg, int length) {
        // The accelerator installs a separate policy table. Only report the
        // main table's default gateways on br-lan, as ip -4 route show did.
        if (msg->rtm_family != AF_INET || msg->rtm_dst_len || msg->rtm_type != RTN_UNICAST)
            return;
        auto *attrs = RTM_RTA(msg);
        auto table = rtnetlink::attribute(attrs, length, RTA_TABLE).value_or(msg->rtm_table);
        if (table != RT_TABLE_MAIN || rtnetlink::attribute(attrs, length, RTA_OIF) != index)
            return;
        if (auto gateway = rtnetlink::attribute(attrs, length, RTA_GATEWAY))
            routes.push_back({{"target", "0.0.0.0"}, {"mask", 0},
                              {"nexthop", rtnetlink::ipv4(*gateway)}});
    });

    std::ifstream resolv("/etc/resolv.conf");
    if (!resolv)
        throw std::runtime_error("cannot open resolv.conf");
    std::string line, key, address;
    while (std::getline(resolv, line)) {
        std::istringstream fields(line);
        if (fields >> key >> address && key == "nameserver")
            dns.push_back(address);
    }

    return {{"up", !ipv4.empty()},   {"pending", false},     {"available", true},
            {"autostart", true},     {"proto", "dhcp"},      {"device", "br-lan"},
            {"l3_device", "br-lan"}, {"ipv4-address", ipv4}, {"ipv6-address", json::array()},
            {"dns-server", dns},     {"route", routes}};
}

static json dispatch(std::string_view object, std::string_view method, const json &request) {
    if (!request.is_object())
        throw std::runtime_error("expected a JSON object");
    if (object == "network.wireless" && method == "status")
        return json::object(); // The VM has no radios.
    if (object == "iwinfo" && method == "assoclist")
        return {{"results", json::array()}};
    if ((object == "network.interface.wan" || object == "network.interface.lan") &&
        method == "status")
        return interface_status();
    if (object == "uci" && method == "get")
        return uci_get(request);
    throw std::runtime_error("unsupported RPC");
}

int main(int argc, char **argv) {
    try {
        if ((argc != 4 && argc != 5) || std::string_view(argv[1]) != "call")
            throw std::runtime_error("expected ubus call OBJECT METHOD [JSON]");
        const auto request = argc == 5 ? json::parse(argv[4]) : json::object();
        std::cout << dispatch(argv[2], argv[3], request).dump() << '\n';
    } catch (const json::exception &) {
        // Parser diagnostics may contain fragments of a private request.
        std::cerr << "ubus compatibility: invalid JSON or missing field\n";
        return 1;
    } catch (const std::runtime_error &error) {
        std::cerr << "ubus compatibility: " << error.what() << '\n';
        return 1;
    }
}
