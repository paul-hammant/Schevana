/* DLSS through NVIDIA Streamline, on Vulkan: the interposer loaded in place
   of the Vulkan loader before the instance exists, DLSS asked for, each
   frame the scene's colour, depth and motion vectors at the render size
   tagged and evaluated into the frame-size output. See docs/rendering.md,
   "DLSS".

   Built two ways: streamline.cpp, against the Streamline SDK's C++ headers,
   into the engine when AE3D_STREAMLINE_ROOT names the SDK at build time or
   into a library of its own, ae3d_dlss.dll (scripts/dlss_shim.sh); and
   stub.c, which hands every call to that library where it is found and says
   the feature is absent otherwise. The Vulkan backend only ever calls this C
   surface, so it builds the
   same either way. The Streamline runtime (sl.interposer.dll, sl.common.dll,
   sl.dlss.dll, nvngx_dlss.dll) is loaded at run time from AE3D_STREAMLINE or
   beside the program; it is NVIDIA's and not shipped here. */
#ifndef AE3D_DLSS_H
#define AE3D_DLSS_H

#ifdef __cplusplus
extern "C" {
#endif

/* The camera a frame was drawn with, what DLSS reprojects by. Matrices are
   column-major in the Vulkan clip convention (y down, depth 0..1), as the
   scene's own block carries them, unjittered; the jitter is given apart, in
   pixels of the render size. The motion-vector scale turns the vectors'
   texture-space units into what DLSS reads. */
typedef struct {
    float view_to_clip[16];       /* the projection */
    float clip_to_view[16];       /* its inverse */
    float clip_to_prev_clip[16];  /* this frame's clip to last frame's */
    float prev_clip_to_clip[16];  /* and back */
    float jitter_x, jitter_y;
    float mvec_scale_x, mvec_scale_y;
    float position[3], up[3], right[3], forward[3];
    float near_plane, far_plane, fov, aspect;
    int depth_inverted;
    int reset;                    /* no history: a resize, a cut */
} ae3d_dlss_camera;

/* A Vulkan image DLSS is handed: its handle, memory and view, the layout it
   is in when DLSS runs (a VkImageLayout), size, VkFormat and usage flags. */
typedef struct {
    void *image;
    void *memory;
    void *view;
    unsigned layout;
    unsigned width, height;
    unsigned format;
    unsigned usage;
} ae3d_dlss_image;

/* What each tagged image is. */
enum {
    AE3D_DLSS_DEPTH = 0,
    AE3D_DLSS_MOTION = 1,
    AE3D_DLSS_COLOUR_IN = 2,
    AE3D_DLSS_COLOUR_OUT = 3
};

/* The DLSS modes, sl::DLSSMode's order. */
enum {
    AE3D_DLSS_OFF = 0,
    AE3D_DLSS_PERFORMANCE = 1,
    AE3D_DLSS_BALANCED = 2,
    AE3D_DLSS_QUALITY = 3,
    AE3D_DLSS_ULTRA_PERFORMANCE = 4,
    AE3D_DLSS_ULTRA_QUALITY = 5,
    AE3D_DLSS_DLAA = 6
};

/* 1 when the shim is here: built in, or found as ae3d_dlss.dll. */
int ae3d_dlss_built(void);

/* 1 when the Streamline runtime is in `directory` too (NULL or empty:
   AE3D_STREAMLINE, or beside the program). Loads nothing of it, so a menu
   can ask before Vulkan starts; the card is asked after (supported). */
int ae3d_dlss_installed(const char *directory);

/* Loads the Streamline runtime from `directory` (NULL: AE3D_STREAMLINE, or
   beside the program) and initialises it for Vulkan with DLSS. Before any
   Vulkan call. 1 on success; ae3d_dlss_last_error says otherwise. */
int ae3d_dlss_load(const char *directory);

/* The interposer's vkGetInstanceProcAddr, to load Vulkan through, so its
   vkCreateInstance and vkCreateDevice add what DLSS needs; NULL when not
   loaded. */
void *ae3d_dlss_instance_proc_addr(void);

/* Whether DLSS runs on this VkPhysicalDevice: after the instance exists. */
int ae3d_dlss_supported(void *vk_physical_device);

/* The render size DLSS wants for `mode` at an output size. */
int ae3d_dlss_optimal(int mode, unsigned out_w, unsigned out_h, unsigned *render_w, unsigned *render_h);

/* The mode and the output size the evaluations that follow use. */
int ae3d_dlss_set_options(int mode, unsigned out_w, unsigned out_h);

/* A frame begins: the token the frame's constants, tags and evaluation share. */
int ae3d_dlss_begin_frame(unsigned frame_index);
int ae3d_dlss_set_constants(const ae3d_dlss_camera *camera);
/* The four images of the frame, tagged at once, recorded into `command_buffer`. */
int ae3d_dlss_tag(const ae3d_dlss_image *depth, const ae3d_dlss_image *motion,
                  const ae3d_dlss_image *colour_in, const ae3d_dlss_image *colour_out,
                  void *command_buffer);
/* The upscale, recorded into `command_buffer` (a VkCommandBuffer outside any
   render pass). The caller rebinds its own state afterwards. */
int ae3d_dlss_evaluate(void *command_buffer);

/* --- Ray Reconstruction: a denoiser that is the upscale too -----------------

   DLSS-D, which takes the four pictures below with DLSS's own and writes the
   output in DLSS's place: a frame is evaluated by the one or the other, never
   both. It needs two files more (sl.dlss_d.dll, nvngx_dlssd.dll) and is asked
   for with the runtime where they are there. See docs/rendering.md, "The
   denoiser". */

/* What each guide is, in the order ae3d_dlss_denoiser_tag takes them: all at
   the render size, all linear. */
enum {
    AE3D_DLSS_GUIDE_DIFFUSE = 0,    /* the diffuse albedo */
    AE3D_DLSS_GUIDE_MIRROR = 1,     /* the specular albedo, the split sum's */
    AE3D_DLSS_GUIDE_FACING = 2,     /* the normal in the world, the linear roughness in alpha */
    AE3D_DLSS_GUIDE_REACH = 3,      /* how far the mirror's ray went, metres */
    AE3D_DLSS_GUIDES = 4
};

/* 1 when the denoiser's two files are beside the runtime's (the directory as
   ae3d_dlss_installed's). Loads nothing. */
int ae3d_dlss_denoiser_installed(const char *directory);

/* Whether it runs on this VkPhysicalDevice: after the instance exists, by the
   runtime's own answer. ae3d_dlss_last_error says why not. */
int ae3d_dlss_denoiser_supported(void *vk_physical_device);

/* The render size it wants for `mode` at an output size. */
int ae3d_dlss_denoiser_optimal(int mode, unsigned out_w, unsigned out_h, unsigned *render_w, unsigned *render_h);

/* The mode, the output size and the camera the evaluation that follows uses:
   the world to the view and back, column-major as ae3d_dlss_camera's, or both
   NULL before there is a camera. DLSS's own options (ae3d_dlss_set_options)
   are set beside these at the same mode. */
int ae3d_dlss_denoiser_options(int mode, unsigned out_w, unsigned out_h,
                               const float *world_to_view, const float *view_to_world);

/* The frame's guides, AE3D_DLSS_GUIDES of them, after ae3d_dlss_tag's four. */
int ae3d_dlss_denoiser_tag(const ae3d_dlss_image *guides, void *command_buffer);

/* The denoise and the upscale, in ae3d_dlss_evaluate's place. */
int ae3d_dlss_denoiser_evaluate(void *command_buffer);

/* Turned off, and its memory given back; the device idle. */
void ae3d_dlss_denoiser_release(void);

/* --- Reflex: the frame's start held back until the device wants it ---------

   What the processor queues ahead of the device is time between a hand and
   the screen. Reflex holds a frame's start, before its input is read, so that
   its commands come to the device as it is done with the last frame's; it
   goes by where in its frame a program is, which the markers say. Three files
   more (sl.reflex.dll, sl.pcl.dll, NvLowLatencyVk.dll), and a part of the
   runtime that is loaded only for a program that wants it. See
   docs/rendering.md, "Low latency". */

/* Before ae3d_dlss_load: the parts wanted beside DLSS. */
enum { AE3D_DLSS_WANT_LATENCY = 1, AE3D_DLSS_WANT_DENOISER = 2 };
void ae3d_dlss_want(int parts);

/* Where in its frame a program is: sl::PCLMarker's own numbers. */
enum {
    AE3D_DLSS_MARK_SIMULATION_START = 0,
    AE3D_DLSS_MARK_SIMULATION_END = 1,
    AE3D_DLSS_MARK_SUBMIT_START = 2,
    AE3D_DLSS_MARK_SUBMIT_END = 3,
    AE3D_DLSS_MARK_PRESENT_START = 4,
    AE3D_DLSS_MARK_PRESENT_END = 5
};

/* 1 when its files are beside the runtime's. Loads nothing. */
int ae3d_dlss_latency_installed(const char *directory);

/* Whether the device's driver holds frames back: after the device exists, by
   the runtime's own answer. ae3d_dlss_last_error says why not. */
int ae3d_dlss_latency_supported(void *vk_physical_device);

/* How: 0 not at all, 1 held back, 2 held back and the device's clocks kept up
   where the processor is what a frame waits for. `limit_us`: a frame each so
   many microseconds at most, 0 for as many as come. */
int ae3d_dlss_latency_options(int level, unsigned limit_us);

/* The wait at a frame's start, and its marks: on the token of
   ae3d_dlss_begin_frame, each frame, at level 0 too. */
int ae3d_dlss_latency_sleep(void);
int ae3d_dlss_latency_mark(int marker);

/* The last frames' mean from the start of their simulation to the end of the
   device's work on them, in milliseconds; 0 where there is none to tell. */
double ae3d_dlss_latency_ms(void);

const char *ae3d_dlss_last_error(void);
void ae3d_dlss_shutdown(void);

#ifdef __cplusplus
}
#endif

#endif
