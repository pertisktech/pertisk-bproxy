/* Numeric peer IP for a connected TCP socket.
 *
 * Blood RequestMeta has no client address. HTTPS accept still owns the fd, so
 * this helper turns getpeername into an IPv4 or IPv6 text address for
 * X-Real-IP / X-Forwarded-For. IPv4-mapped IPv6 peers collapse to IPv4.
 */
#include <arpa/inet.h>
#include <netinet/in.h>
#include <stdint.h>
#include <string.h>
#include <sys/socket.h>

int32_t bp_h2_peer_ip(int32_t fd, uint8_t *out, size_t cap) {
    if (out == 0 || cap < 16) {
        return 0;
    }
    struct sockaddr_storage ss;
    socklen_t len = (socklen_t)sizeof(ss);
    memset(&ss, 0, sizeof(ss));
    if (getpeername((int)fd, (struct sockaddr *)&ss, &len) != 0) {
        return 0;
    }
    char buf[INET6_ADDRSTRLEN];
    const char *ok = 0;
    if (ss.ss_family == AF_INET) {
        struct sockaddr_in *in = (struct sockaddr_in *)&ss;
        ok = inet_ntop(AF_INET, &in->sin_addr, buf, sizeof(buf));
    } else if (ss.ss_family == AF_INET6) {
        struct sockaddr_in6 *in6 = (struct sockaddr_in6 *)&ss;
        if (IN6_IS_ADDR_V4MAPPED(&in6->sin6_addr)) {
            struct in_addr v4;
            memcpy(&v4, ((const uint8_t *)&in6->sin6_addr) + 12, 4);
            ok = inet_ntop(AF_INET, &v4, buf, sizeof(buf));
        } else {
            ok = inet_ntop(AF_INET6, &in6->sin6_addr, buf, sizeof(buf));
        }
    }
    if (ok == 0) {
        return 0;
    }
    size_t n = strlen(buf);
    if (n == 0 || n >= cap) {
        return 0;
    }
    memcpy(out, buf, n);
    return (int32_t)n;
}
