#pragma once

#include <cerrno>
#include <cstdint>
#include <cstring>
#include <optional>
#include <stdexcept>
#include <string>

#include <arpa/inet.h>
#include <net/if.h>
#include <sys/socket.h>
#include <unistd.h>
#include <linux/rtnetlink.h>

namespace rtnetlink {

// The IPv4 addresses, interface indices and table IDs we need are all 4 bytes.
// Keep addresses in network byte order for inet_ntop.
inline std::optional<uint32_t> attribute(rtattr *attr, int length, int type) {
    for (; RTA_OK(attr, length); attr = RTA_NEXT(attr, length)) {
        if (attr->rta_type != type)
            continue;
        uint32_t value;
        if (RTA_PAYLOAD(attr) != sizeof(value))
            throw std::runtime_error("invalid route attribute");
        std::memcpy(&value, RTA_DATA(attr), sizeof(value));
        return value;
    }
    return std::nullopt;
}

inline std::string ipv4(uint32_t address) {
    char text[INET_ADDRSTRLEN];
    if (!inet_ntop(AF_INET, &address, text, sizeof(text)))
        throw std::runtime_error("invalid IPv4 address");
    return text;
}

class Socket {
    int fd = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
    uint32_t sequence = 0;

public:
    Socket() {
        if (fd < 0)
            throw std::runtime_error("cannot open route socket");
    }
    ~Socket() { close(fd); }
    Socket(const Socket &) = delete;
    Socket &operator=(const Socket &) = delete;

    template <typename Message, typename Visit>
    void dump(uint16_t query, uint16_t reply, Message filter, Visit visit) {
        struct {
            nlmsghdr header;
            Message body;
        } request{{NLMSG_LENGTH(sizeof(Message)), query, NLM_F_REQUEST | NLM_F_DUMP,
                   ++sequence, 0}, filter};
        sockaddr_nl kernel{};
        kernel.nl_family = AF_NETLINK;
        if (sendto(fd, &request, sizeof(request), 0, reinterpret_cast<sockaddr *>(&kernel),
                   sizeof(kernel)) < 0)
            throw std::runtime_error("cannot request network state");

        // A dump may span multiple datagrams. Never return a partial snapshot.
        alignas(nlmsghdr) char buffer[32768];
        for (;;) {
            sockaddr_nl sender{};
            socklen_t size = sizeof(sender);
            auto length = recvfrom(fd, buffer, sizeof(buffer), MSG_TRUNC,
                                   reinterpret_cast<sockaddr *>(&sender), &size);
            if (length < 0 && errno == EINTR)
                continue;
            if (length <= 0 || static_cast<size_t>(length) > sizeof(buffer) || sender.nl_pid != 0)
                throw std::runtime_error("invalid route socket response");
            auto *msg = reinterpret_cast<nlmsghdr *>(buffer);
            for (; NLMSG_OK(msg, length); msg = NLMSG_NEXT(msg, length)) {
                if (msg->nlmsg_seq != sequence || (msg->nlmsg_flags & NLM_F_DUMP_INTR))
                    throw std::runtime_error("interrupted network dump");
                if (msg->nlmsg_type == NLMSG_DONE) {
                    int error = 0;
                    if (NLMSG_PAYLOAD(msg, 0) >= sizeof(error))
                        std::memcpy(&error, NLMSG_DATA(msg), sizeof(error));
                    if (error)
                        throw std::runtime_error("network dump failed");
                    return;
                }
                if (msg->nlmsg_type != reply || msg->nlmsg_len < NLMSG_LENGTH(sizeof(Message)))
                    throw std::runtime_error("unexpected network response");
                visit(static_cast<Message *>(NLMSG_DATA(msg)), NLMSG_PAYLOAD(msg, sizeof(Message)));
            }
            if (length != 0)
                throw std::runtime_error("truncated network dump");
        }
    }
};

} // namespace rtnetlink
