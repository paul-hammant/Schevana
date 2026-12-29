/* DLSS for a program built without the Streamline SDK. On Windows the shim
   (streamline.cpp, built once with the SDK by scripts/dlss_shim.sh) is a
   library of its own, ae3d_dlss.dll, looked for where Streamline's runtime
   is: in AE3D_STREAMLINE, or beside the program. There, every call goes to
   it, so a game `ae build` makes ships DLSS by shipping the file (#1646).
   Without it, or on Linux or a Mac, every call says so. */
#include "streamline.h"

#include <stdlib.h>
#include <string.h>

#define NOT_BUILT "DLSS is not here: ae3d_dlss.dll (scripts/dlss_shim.sh) is neither in AE3D_STREAMLINE nor beside the program"

typedef struct {
    int (*built)(void);
    int (*installed)(const char *);
    int (*load)(const char *);
    void *(*instance_proc_addr)(void);
    int (*supported)(void *);
    int (*optimal)(int, unsigned, unsigned, unsigned *, unsigned *);
    int (*set_options)(int, unsigned, unsigned);
    int (*begin_frame)(unsigned);
    int (*set_constants)(const ae3d_dlss_camera *);
    int (*tag)(const ae3d_dlss_image *, const ae3d_dlss_image *, const ae3d_dlss_image *, const ae3d_dlss_image *, void *);
    int (*evaluate)(void *);
    int (*denoiser_installed)(const char *);
    int (*denoiser_supported)(void *);
    int (*denoiser_optimal)(int, unsigned, unsigned, unsigned *, unsigned *);
    int (*denoiser_options)(int, unsigned, unsigned, const float *, const float *);
    int (*denoiser_tag)(const ae3d_dlss_image *, void *);
    int (*denoiser_evaluate)(void *);
    void (*denoiser_release)(void);
    void (*want)(int);
    int (*latency_installed)(const char *);
    int (*latency_supported)(void *);
    int (*latency_options)(int, unsigned);
    int (*latency_sleep)(void);
    int (*latency_mark)(int);
    double (*latency_ms)(void);
    const char *(*last_error)(void);
    void (*shutdown)(void);
} shim_calls;

static shim_calls g_shim;
static int g_here;                 /* the shim is loaded and whole */
static const char *g_why = NOT_BUILT;

#if defined(_WIN32)
#include <windows.h>

/* Its calls, in shim_calls' order. */
static const char *const NAMES[] = {
    "ae3d_dlss_built", "ae3d_dlss_installed", "ae3d_dlss_load", "ae3d_dlss_instance_proc_addr",
    "ae3d_dlss_supported", "ae3d_dlss_optimal", "ae3d_dlss_set_options", "ae3d_dlss_begin_frame",
    "ae3d_dlss_set_constants", "ae3d_dlss_tag", "ae3d_dlss_evaluate",
    "ae3d_dlss_denoiser_installed", "ae3d_dlss_denoiser_supported", "ae3d_dlss_denoiser_optimal",
    "ae3d_dlss_denoiser_options", "ae3d_dlss_denoiser_tag", "ae3d_dlss_denoiser_evaluate",
    "ae3d_dlss_denoiser_release", "ae3d_dlss_want", "ae3d_dlss_latency_installed",
    "ae3d_dlss_latency_supported", "ae3d_dlss_latency_options", "ae3d_dlss_latency_sleep",
    "ae3d_dlss_latency_mark", "ae3d_dlss_latency_ms", "ae3d_dlss_last_error", "ae3d_dlss_shutdown"
};
enum { CALLS = sizeof(NAMES) / sizeof(NAMES[0]) };
typedef char calls_match[sizeof(shim_calls) == CALLS * sizeof(FARPROC) ? 1 : -1];

/* ae3d_dlss.dll in `directory`, by its whole path alone: a bare name would be
   looked for along PATH and in the current directory. */
static HMODULE shim_in(const char *directory) {
    static const char file[] = "\\ae3d_dlss.dll";
    char path[1100];
    size_t n = strlen(directory);
    if (n == 0 || n + sizeof(file) > sizeof(path)) return NULL;
    memcpy(path, directory, n);
    memcpy(path + n, file, sizeof(file));
    if (GetFileAttributesA(path) == INVALID_FILE_ATTRIBUTES) return NULL;
    return LoadLibraryA(path);
}

/* The shim, looked for until it is found: a game may name AE3D_STREAMLINE
   after its first question. */
static int shim(void) {
    const char *named;
    char beside[1024];
    HMODULE found = NULL;
    FARPROC calls[CALLS];
    int i;
    if (g_here) return 1;
    named = getenv("AE3D_STREAMLINE");
    if (named && *named) found = shim_in(named);
    if (!found) {
        DWORD n = GetModuleFileNameA(NULL, beside, sizeof(beside));
        char *slash = n > 0 && n < sizeof(beside) ? strrchr(beside, '\\') : NULL;
        if (slash) {
            *slash = 0;
            found = shim_in(beside);
        }
    }
    if (!found) return 0;
    for (i = 0; i < CALLS; i++) {
        calls[i] = GetProcAddress(found, NAMES[i]);
        if (!calls[i]) {
            g_why = "ae3d_dlss.dll is not this engine's: build it again with scripts/dlss_shim.sh";
            FreeLibrary(found);
            return 0;
        }
    }
    memcpy(&g_shim, calls, sizeof(g_shim));
    g_here = 1;
    return 1;
}
#else
static int shim(void) { return 0; }
#endif

int ae3d_dlss_built(void) { return shim() ? g_shim.built() : 0; }
int ae3d_dlss_installed(const char *directory) { return shim() ? g_shim.installed(directory) : 0; }
int ae3d_dlss_load(const char *directory) { return shim() ? g_shim.load(directory) : 0; }
void *ae3d_dlss_instance_proc_addr(void) { return g_here ? g_shim.instance_proc_addr() : NULL; }
int ae3d_dlss_supported(void *vk_physical_device) { return g_here ? g_shim.supported(vk_physical_device) : 0; }
int ae3d_dlss_optimal(int mode, unsigned out_w, unsigned out_h, unsigned *render_w, unsigned *render_h) {
    return g_here ? g_shim.optimal(mode, out_w, out_h, render_w, render_h) : 0;
}
int ae3d_dlss_set_options(int mode, unsigned out_w, unsigned out_h) { return g_here ? g_shim.set_options(mode, out_w, out_h) : 0; }
int ae3d_dlss_begin_frame(unsigned frame_index) { return g_here ? g_shim.begin_frame(frame_index) : 0; }
int ae3d_dlss_set_constants(const ae3d_dlss_camera *camera) { return g_here ? g_shim.set_constants(camera) : 0; }
int ae3d_dlss_tag(const ae3d_dlss_image *depth, const ae3d_dlss_image *motion,
                  const ae3d_dlss_image *colour_in, const ae3d_dlss_image *colour_out,
                  void *command_buffer) {
    return g_here ? g_shim.tag(depth, motion, colour_in, colour_out, command_buffer) : 0;
}
int ae3d_dlss_evaluate(void *command_buffer) { return g_here ? g_shim.evaluate(command_buffer) : 0; }
int ae3d_dlss_denoiser_installed(const char *directory) { return shim() ? g_shim.denoiser_installed(directory) : 0; }
int ae3d_dlss_denoiser_supported(void *vk_physical_device) { return g_here ? g_shim.denoiser_supported(vk_physical_device) : 0; }
int ae3d_dlss_denoiser_optimal(int mode, unsigned out_w, unsigned out_h, unsigned *render_w, unsigned *render_h) {
    return g_here ? g_shim.denoiser_optimal(mode, out_w, out_h, render_w, render_h) : 0;
}
int ae3d_dlss_denoiser_options(int mode, unsigned out_w, unsigned out_h,
                               const float *world_to_view, const float *view_to_world) {
    return g_here ? g_shim.denoiser_options(mode, out_w, out_h, world_to_view, view_to_world) : 0;
}
int ae3d_dlss_denoiser_tag(const ae3d_dlss_image *guides, void *command_buffer) {
    return g_here ? g_shim.denoiser_tag(guides, command_buffer) : 0;
}
int ae3d_dlss_denoiser_evaluate(void *command_buffer) { return g_here ? g_shim.denoiser_evaluate(command_buffer) : 0; }
void ae3d_dlss_denoiser_release(void) { if (g_here) g_shim.denoiser_release(); }
void ae3d_dlss_want(int parts) { if (shim()) g_shim.want(parts); }
int ae3d_dlss_latency_installed(const char *directory) { return shim() ? g_shim.latency_installed(directory) : 0; }
int ae3d_dlss_latency_supported(void *vk_physical_device) { return g_here ? g_shim.latency_supported(vk_physical_device) : 0; }
int ae3d_dlss_latency_options(int level, unsigned limit_us) { return g_here ? g_shim.latency_options(level, limit_us) : 0; }
int ae3d_dlss_latency_sleep(void) { return g_here ? g_shim.latency_sleep() : 0; }
int ae3d_dlss_latency_mark(int marker) { return g_here ? g_shim.latency_mark(marker) : 0; }
double ae3d_dlss_latency_ms(void) { return g_here ? g_shim.latency_ms() : 0.0; }
const char *ae3d_dlss_last_error(void) { return g_here ? g_shim.last_error() : g_why; }
void ae3d_dlss_shutdown(void) { if (g_here) g_shim.shutdown(); }
