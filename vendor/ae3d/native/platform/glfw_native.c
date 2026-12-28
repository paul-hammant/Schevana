// The window system GLFW draws windows with on Linux and the BSDs, and a
// window's handles in it, for the Vulkan surface (src/ae3d/vkdevice).
//
// GLFW 3.4 is built for X11 and Wayland at once and chooses one when it
// starts (glfwGetPlatform). GLFW 3.3, which Debian 12 ships, is built for one:
// libglfw3 for X11, libglfw3-wayland for Wayland, each without the other's
// native functions. A program naming glfwGetX11Display outright does not link
// against the Wayland build at all, so the native functions are found in the
// running process by name. On Wayland a surface is made from the wl_display
// and wl_surface; ChromeOS's Venus GPU presents through nothing else (#1246).

#if defined(__linux__) || defined(__FreeBSD__) || defined(__OpenBSD__) || defined(__NetBSD__)

// RTLD_DEFAULT is POSIX only since 2024: glibc 2.44 declares it outright,
// but 2.35 (Ubuntu 22.04) only under _GNU_SOURCE, and without it this file
// did not compile there. Before any header, which is where glibc reads it.
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include <dlfcn.h>
#include <stddef.h>

// GLFW's platform numbers (glfw3.h, 3.4) and contrib.vulkan's window kinds.
#define GLFW_PLATFORM_WAYLAND 0x00060003
#define GLFW_PLATFORM_X11 0x00060004
#define KIND_X11 3
#define KIND_WAYLAND 4

typedef int (*platform_fn)(void);
typedef void *(*display_fn)(void);
typedef void *(*window_fn)(void *);
// X11's Window is an unsigned long, not a pointer.
typedef unsigned long (*x11_window_fn)(void *);

static void *found(const char *name) { return dlsym(RTLD_DEFAULT, name); }

// The window kind GLFW chose: Wayland or X11, 0 when this GLFW offers
// neither. Asked once GLFW is initialised.
int ae3d_glfw_window_kind(void) {
    platform_fn platform = (platform_fn)found("glfwGetPlatform");
    if (platform) {
        int p = platform();
        if (p == GLFW_PLATFORM_WAYLAND) return KIND_WAYLAND;
        if (p == GLFW_PLATFORM_X11) return KIND_X11;
        return 0;
    }
    // GLFW 3.3: built for one window system, its native functions say which.
    if (found("glfwGetX11Display")) return KIND_X11;
    if (found("glfwGetWaylandDisplay")) return KIND_WAYLAND;
    return 0;
}

// The display connection of the window kind: Display* or wl_display*.
void *ae3d_glfw_display(int kind) {
    display_fn get = (display_fn)found(kind == KIND_WAYLAND ? "glfwGetWaylandDisplay" : "glfwGetX11Display");
    return get ? get() : NULL;
}

// The window's own handle in it: its X11 Window id, or its wl_surface*.
void *ae3d_glfw_window(int kind, void *window) {
    if (kind == KIND_WAYLAND) {
        window_fn get = (window_fn)found("glfwGetWaylandWindow");
        return get ? get(window) : NULL;
    }
    x11_window_fn get = (x11_window_fn)found("glfwGetX11Window");
    return get ? (void *)get(window) : NULL;
}

#else

// Windows and macOS have one window system each, reached in vkdevice itself.
int ae3d_glfw_window_kind(void) { return 0; }
void *ae3d_glfw_display(int kind) { (void)kind; return 0; }
void *ae3d_glfw_window(int kind, void *window) { (void)kind; (void)window; return 0; }

#endif
