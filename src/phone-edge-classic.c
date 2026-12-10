/* SPDX-License-Identifier: Apache-2.0 */
#include "bridge.h"
#include "deskflow_client.h"
#include "keymap.h"

#include <errno.h>
#include <stdint.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <systemd/sd-daemon.h>
#include <time.h>
#include <unistd.h>

struct app {
    struct otg_bridge bridge;
    int socket;
    int gesture_socket;
    struct sockaddr_un gesture_address;
    bool failed;
    bool entering;
    struct timespec last_check;
};

static volatile sig_atomic_t stopping;

static void stop_handler(int sig) {
    (void)sig;
    stopping = 1;
}

static bool register_report(void *data, uint16_t id, const uint8_t *descriptor, uint16_t size) {
    (void)data; (void)descriptor; (void)size;
    return id == 1 || id == 2;
}

static bool ready(void *data) {
    return !((struct app *)data)->failed;
}

static bool send_report(void *data, uint16_t id, const uint8_t *report, uint16_t size) {
    struct app *app = data;
    uint8_t packet[9];
    if (app->failed || size >= sizeof packet) return false;
    // Android applies mouse acceleration, so a burst of relative reports
    // cannot place its pointer precisely. Let it stay at its last position.
    if (app->entering && id == 2) return true;
    packet[0] = (uint8_t)id;
    memcpy(packet + 1, report, size);
    if (send(app->socket, packet, size + 1, MSG_DONTWAIT | MSG_NOSIGNAL) == size + 1) return true;
    app->failed = true;
    return false;
}

static bool check_hid(struct app *app) {
    struct pollfd status = {.fd = app->socket, .events = POLLIN};
    char state = 0;
    return send(app->socket, "?", 1, MSG_DONTWAIT | MSG_NOSIGNAL) == 1 &&
           poll(&status, 1, 120) > 0 && recv(app->socket, &state, 1, MSG_DONTWAIT) == 1 && state == '1';
}

static void close_gestures(struct app *app) {
    if (app->gesture_socket < 0) return;
    close(app->gesture_socket);
    app->gesture_socket = -1;
    unlink(app->gesture_address.sun_path);
}

static void open_gestures(struct app *app) {
    if (app->gesture_socket >= 0 || !app->gesture_address.sun_path[0]) return;

    // The HID service keeps this directory private. The path exists only while
    // the phone owns input, so a swipe on the laptop can keep its local action.
    int fd = socket(AF_UNIX, SOCK_DGRAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (fd < 0) {
        perror("Could not open phone gesture socket");
        return;
    }
    unlink(app->gesture_address.sun_path);
    if (bind(fd, (const struct sockaddr *)&app->gesture_address,
             sizeof app->gesture_address) < 0) {
        perror("Could not bind phone gesture socket");
        close(fd);
        return;
    }
    app->gesture_socket = fd;
}

static void handle_gesture(struct app *app) {
    if (app->gesture_socket < 0 || !app->bridge.active) return;

    char gesture[2];
    ssize_t size = recv(app->gesture_socket, gesture, sizeof gesture,
                        MSG_DONTWAIT | MSG_TRUNC);
    if (size < 1 || size > (ssize_t)sizeof gesture) return;
    if (app->bridge.hid_mods || app->bridge.unlock_pending) return;
    for (size_t i = 0; i < sizeof app->bridge.keys; ++i) {
        if (app->bridge.keys[i]) return;
    }

    if (size == 1 && gesture[0] == 'u') {
        otg_bridge_tap_shortcut(&app->bridge, HID_MOD_LGUI, HID_KEY_TAB, 1);
        puts("Phone gesture: open Recents");
        fflush(stdout);
    } else if (size == 2 && (gesture[0] == 'l' || gesture[0] == 'r') &&
               gesture[1] >= '1' && gesture[1] <= '5') {
        unsigned steps = (unsigned)(gesture[1] - '0');
        uint8_t mods = HID_MOD_LALT;
        if (gesture[0] == 'l') mods |= HID_MOD_LSHIFT;
        otg_bridge_tap_shortcut(&app->bridge, mods, HID_KEY_TAB, steps);
        printf("Phone gesture: cycle %s by %u\n",
               gesture[0] == 'l' ? "left" : "right", steps);
        fflush(stdout);
    }
}

static bool pump(void *data) {
    struct app *app = data;
    if (app->failed) return false;
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    const long elapsed_ms = (now.tv_sec - app->last_check.tv_sec) * 1000 +
                            (now.tv_nsec - app->last_check.tv_nsec) / 1000000;
    if (elapsed_ms >= 400) {
        app->last_check = now;
        app->failed = !check_hid(app);
    }
    return !app->failed;
}

static void close_hid(void *data) {
    struct app *app = data;
    if (app->socket != -1) {
        close(app->socket);
        app->socket = -1;
    }
}

static void connected(void *data) {
    (void)data;
    puts("Deskflow accepted the Classic Bluetooth keyboard and mouse");
    fflush(stdout);
    sd_notify(0, "READY=1");
}

static void enter(void *data, int16_t x, int16_t y, uint32_t sequence, uint16_t mask) {
    (void)sequence;
    struct app *app = data;
    app->entering = true;
    otg_bridge_enter(&app->bridge, x, y, mask);
    app->entering = false;
    if (!app->failed) open_gestures(app);
}

static void leave(void *data) {
    struct app *app = data;
    close_gestures(app);
    otg_bridge_release_keyboard(&app->bridge);
    otg_bridge_leave(&app->bridge);
}

static void key_down(void *data, uint32_t key, uint16_t mask, uint16_t button, const char *language) {
    otg_bridge_key_event(&((struct app *)data)->bridge, key, button, mask, language != NULL, true);
}
static void key_up(void *data, uint32_t key, uint16_t button) {
    otg_bridge_key_event(&((struct app *)data)->bridge, key, button, 0, false, false);
}
static void mouse_down(void *data, uint8_t button) {
    otg_bridge_mouse_button(&((struct app *)data)->bridge, button, true);
}
static void mouse_up(void *data, uint8_t button) {
    otg_bridge_mouse_button(&((struct app *)data)->bridge, button, false);
}
static void mouse_move(void *data, int16_t x, int16_t y) {
    otg_bridge_mouse_move(&((struct app *)data)->bridge, x, y);
}
static void relative_move(void *data, int16_t x, int16_t y) {
    otg_bridge_mouse_rel_move(&((struct app *)data)->bridge, x, y);
}
static void wheel(void *data, int16_t x, int16_t y) {
    otg_bridge_mouse_wheel(&((struct app *)data)->bridge, x, y);
}
static int tick(void *data) {
    if (stopping || !pump(data)) return 1;
    handle_gesture(data);
    return 0;
}
static int stop_check(void) { return stopping; }

static bool parse_number(const char *input, unsigned int maximum, unsigned int *result) {
    if (*input < '0' || *input > '9') return false;

    char *end;
    errno = 0;
    unsigned long number = strtoul(input, &end, 10);
    if (errno || *end || number == 0 || number > maximum) return false;
    *result = (unsigned int)number;
    return true;
}

int main(int argc, char **argv) {
    if (argc != 8) {
        fputs("Usage: phone-edge-classic IPC_SOCKET CLIENT_CERT SERVER_FINGERPRINT PORT SCREEN WIDTH HEIGHT\n",
              stderr);
        return 2;
    }
    unsigned int port, width, height;
    if (!parse_number(argv[4], UINT16_MAX, &port) || !argv[5][0] ||
        !parse_number(argv[6], INT16_MAX, &width) ||
        !parse_number(argv[7], INT16_MAX, &height)) {
        fputs("Expected a port from 1 to 65535, a screen name, and dimensions from 1 to 32767\n",
              stderr);
        return 2;
    }

    const struct otg_hid_transport_ops ops = {
        .register_report = register_report, .send = send_report,
        .poll = pump, .ready = ready, .close = close_hid,
    };
    const df_client_callbacks callbacks = {
        .on_connected = connected, .on_enter = enter, .on_leave = leave,
        .on_key_down = key_down, .on_key_up = key_up,
        .on_mouse_down = mouse_down, .on_mouse_up = mouse_up,
        .on_mouse_move = mouse_move, .on_mouse_rel_move = relative_move,
        .on_mouse_wheel = wheel, .on_disconnected = leave,
        .on_tick = tick, .tick_interval_ms = 30,
    };
    const df_client_tls_options tls = {
        .enabled = true, .certificate = argv[2], .fingerprint = argv[3],
    };
    struct app app = {
        .socket = socket(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0),
        .gesture_socket = -1,
        .gesture_address.sun_family = AF_UNIX,
    };
    struct sockaddr_un addr = {.sun_family = AF_UNIX};
    if (app.socket == -1) {
        perror("Could not open the Classic HID IPC socket");
        return 1;
    }
    if (strlen(argv[1]) >= sizeof addr.sun_path) {
        fputs("Classic HID IPC socket path is too long\n", stderr);
        close_hid(&app);
        return 2;
    }
    strcpy(addr.sun_path, argv[1]);
    const char *slash = strrchr(argv[1], '/');
    if (slash) {
        int n = snprintf(app.gesture_address.sun_path, sizeof app.gesture_address.sun_path,
                         "%.*s/gestures.sock", (int)(slash - argv[1]), argv[1]);
        if (n < 0 || n >= (int)sizeof app.gesture_address.sun_path)
            app.gesture_address.sun_path[0] = '\0';
    }
    if (connect(app.socket, (const struct sockaddr *)&addr, sizeof addr) != 0 || !check_hid(&app)) {
        fputs("The phone has not opened both Classic HID channels\n", stderr);
        close_hid(&app);
        return 1;
    }
    if (otg_bridge_open_transport(&app.bridge, &ops, &app, width, height, OTG_MOUSE_RELATIVE)) {
        close_hid(&app);
        return 1;
    }

    signal(SIGINT, stop_handler);
    signal(SIGTERM, stop_handler);
    signal(SIGPIPE, SIG_IGN);
    df_client_set_stop_check(stop_check);
    df_client *client = df_client_connect_ex("127.0.0.1", (uint16_t)port, argv[5], width, height,
                                             &callbacks, &app, &tls);
    int result = 1;
    if (client) {
        result = df_client_run(client, &stopping);
        df_client_disconnect(client);
    }
    if (app.failed) fputs("The phone's Bluetooth input channels disconnected\n", stderr);
    close_gestures(&app);
    otg_bridge_close(&app.bridge);
    return result != 0 || app.failed ? 1 : 0;
}
