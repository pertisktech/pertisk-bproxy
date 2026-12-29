/* Enable SO_REUSEPORT on UDP binds so H3 can shard across worker threads.
 *
 * pkg/quic calls libc bind() itself and does not set SO_REUSEPORT. This file
 * overrides bind() and, when the flag is on, marks SOCK_DGRAM sockets before
 * the real bind. TCP listeners stay exclusive.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdatomic.h>
#include <stdint.h>
#include <sys/socket.h>

static atomic_int g_udp_reuseport = 0;

void blood_h3_set_udp_reuseport(int32_t on) {
    /* Keep this override of bind() live under --gc-sections. */
    (void)&bind;
    atomic_store(&g_udp_reuseport, on != 0 ? 1 : 0);
}

int bind(int fd, const struct sockaddr *addr, socklen_t len) {
    static int (*real_bind)(int, const struct sockaddr *, socklen_t) = 0;
    if (real_bind == 0) {
        real_bind = (int (*)(int, const struct sockaddr *, socklen_t))dlsym(RTLD_NEXT, "bind");
    }
    if (atomic_load(&g_udp_reuseport) != 0) {
        int type = 0;
        socklen_t type_len = (socklen_t)sizeof(type);
        if (getsockopt(fd, SOL_SOCKET, SO_TYPE, &type, &type_len) == 0 && type == SOCK_DGRAM) {
            int one = 1;
            (void)setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, (socklen_t)sizeof(one));
#ifdef SO_REUSEPORT
            (void)setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, (socklen_t)sizeof(one));
#endif
        }
    }
    if (real_bind == 0) {
        return -1;
    }
    return real_bind(fd, addr, len);
}
