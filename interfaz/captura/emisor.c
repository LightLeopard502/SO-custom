/*
    aurora-emisor: pide a KWin la imagen en directo de una zona de la pantalla y la deja en PipeWire.

        aurora-emisor X Y ANCHO ALTO      (en píxeles lógicos, como los ve KWin)

    Escribe en la salida el número del nodo de PipeWire y sigue abierto mientras se graba: cuando se
    cierra su entrada (o KWin corta), termina. Es un programa aparte porque KWin solo da permiso para
    ver la pantalla a los programas con su propio acceso (aurora-emisor.desktop); así no hay que dárselo
    a todos los programas de Python. Lo usa aurora-grabar.
*/
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "screencast.h"

static struct zkde_screencast_unstable_v1 *pantalla;
static unsigned version_pantalla;
static int fin = 0, fallo = 0;

static void creado(void *d, struct zkde_screencast_stream_unstable_v1 *s, uint32_t nodo)
{
    printf("%u\n", nodo);
    fflush(stdout);
}
static void cerrado(void *d, struct zkde_screencast_stream_unstable_v1 *s) { fin = 1; }
static void mal(void *d, struct zkde_screencast_stream_unstable_v1 *s, const char *error)
{
    fprintf(stderr, "%s\n", error);
    fin = fallo = 1;
}
static const struct zkde_screencast_stream_unstable_v1_listener oyente = {
    .closed = cerrado, .created = creado, .failed = mal,
};

static void hay(void *d, struct wl_registry *r, uint32_t id, const char *que, uint32_t version)
{
    if (!strcmp(que, zkde_screencast_unstable_v1_interface.name)) {
        version_pantalla = version < 5 ? version : 5;
        pantalla = wl_registry_bind(r, id, &zkde_screencast_unstable_v1_interface, version_pantalla);
    }
}
static void ya_no(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener registro = { hay, ya_no };

int main(int n, char **a)
{
    if (n != 5) {
        fprintf(stderr, "aurora-emisor X Y ANCHO ALTO\n");
        return 2;
    }
    struct wl_display *w = wl_display_connect(NULL);
    if (!w) {
        fprintf(stderr, "No hay sesión de Wayland\n");
        return 1;
    }
    wl_registry_add_listener(wl_display_get_registry(w), &registro, NULL);
    wl_display_roundtrip(w);
    if (!pantalla || version_pantalla < 3) {
        fprintf(stderr, "KWin no deja ver la pantalla\n");
        return 1;
    }
    /* escala 0: la de la pantalla, para que se vea igual de nítido */
    struct zkde_screencast_stream_unstable_v1 *s = zkde_screencast_unstable_v1_stream_region(
        pantalla, atoi(a[1]), atoi(a[2]), atoi(a[3]), atoi(a[4]),
        wl_fixed_from_int(version_pantalla >= 5 ? 0 : 1), ZKDE_SCREENCAST_UNSTABLE_V1_POINTER_EMBEDDED);
    zkde_screencast_stream_unstable_v1_add_listener(s, &oyente, NULL);

    struct pollfd mira[2] = { { wl_display_get_fd(w), POLLIN, 0 }, { STDIN_FILENO, POLLIN, 0 } };
    while (!fin) {
        while (wl_display_prepare_read(w) != 0)
            wl_display_dispatch_pending(w);
        wl_display_flush(w);
        if (poll(mira, 2, -1) < 0) {
            wl_display_cancel_read(w);
            break;
        }
        if (mira[0].revents & POLLIN)
            wl_display_read_events(w);
        else
            wl_display_cancel_read(w);
        if (wl_display_dispatch_pending(w) < 0 || (mira[0].revents & (POLLHUP | POLLERR)))
            break;
        char c;
        if ((mira[1].revents & (POLLIN | POLLHUP)) && read(STDIN_FILENO, &c, 1) <= 0)
            break;
    }
    zkde_screencast_stream_unstable_v1_close(s);
    wl_display_flush(w);
    wl_display_disconnect(w);
    return fallo;
}
