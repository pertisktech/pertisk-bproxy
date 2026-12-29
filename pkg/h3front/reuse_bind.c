/* Tune UDP binds for HTTP/3 and optionally enable SO_REUSEPORT.
 *
 * pkg/quic calls libc bind() itself and does not set SO_REUSEPORT, UDP_GRO, or
 * SO_BUSY_POLL. This file overrides bind() and, for SOCK_DGRAM sockets, applies
 * those options before the real bind. TCP listeners stay exclusive.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <dlfcn.h>
#include <stdatomic.h>
#include <stdint.h>
#include <sys/socket.h>

#ifdef __linux__
#include <netinet/in.h>
#include <netinet/udp.h>
#ifndef IPPROTO_UDP
#define IPPROTO_UDP 17
#endif
#ifndef UDP_GRO
#define UDP_GRO 104
#endif
#ifndef SO_BUSY_POLL
#define SO_BUSY_POLL 46
#endif
#ifndef SO_PREFER_BUSY_POLL
#define SO_PREFER_BUSY_POLL 69
#endif
#ifndef SO_BUSY_POLL_BUDGET
#define SO_BUSY_POLL_BUDGET 70
#endif
#endif

static atomic_int g_udp_reuseport = 0;

void blood_h3_set_udp_reuseport(int32_t on) {
    /* Keep this override of bind() live under --gc-sections. */
    (void)&bind;
    atomic_store(&g_udp_reuseport, on != 0 ? 1 : 0);
}

static void tune_udp_socket(int fd) {
    int one = 1;
    (void)setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, (socklen_t)sizeof(one));
#ifdef __linux__
#ifdef SO_REUSEPORT
    if (atomic_load(&g_udp_reuseport) != 0) {
        (void)setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, (socklen_t)sizeof(one));
    }
#endif
    (void)setsockopt(fd, IPPROTO_UDP, UDP_GRO, &one, (socklen_t)sizeof(one));
    {
        int busy_us = 50;
        int budget = 64;
        (void)setsockopt(fd, SOL_SOCKET, SO_BUSY_POLL, &busy_us, (socklen_t)sizeof(busy_us));
        (void)setsockopt(fd, SOL_SOCKET, SO_PREFER_BUSY_POLL, &one, (socklen_t)sizeof(one));
        (void)setsockopt(fd, SOL_SOCKET, SO_BUSY_POLL_BUDGET, &budget, (socklen_t)sizeof(budget));
    }
#else
#ifdef SO_REUSEPORT
    if (atomic_load(&g_udp_reuseport) != 0) {
        (void)setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, (socklen_t)sizeof(one));
    }
#endif
#endif
}

int bind(int fd, const struct sockaddr *addr, socklen_t len) {
    static int (*real_bind)(int, const struct sockaddr *, socklen_t) = 0;
    if (real_bind == 0) {
        real_bind = (int (*)(int, const struct sockaddr *, socklen_t))dlsym(RTLD_NEXT, "bind");
    }
    {
        int type = 0;
        socklen_t type_len = (socklen_t)sizeof(type);
        if (getsockopt(fd, SOL_SOCKET, SO_TYPE, &type, &type_len) == 0 && type == SOCK_DGRAM) {
            tune_udp_socket(fd);
        }
    }
    if (real_bind == 0) {
        return -1;
    }
    return real_bind(fd, addr, len);
}
