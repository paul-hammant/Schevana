// A Vulkan image another program part draws from where it lies, with no copy:
// GTK4, which has no window to give an engine (ae3d.vkpass's shared_new,
// aether-ui's frame_view). The image's memory is exported as a Linux dmabuf,
// laid out in one of the ways ("DRM format modifiers") the toolkit said it
// takes.
//
// Who waits for whom is on the dmabuf itself: the kernel keeps the fences of
// what still writes and reads it. ae3d_shared_after puts the draw's own there,
// so the toolkit's draw waits on the GPU and nobody waits on the CPU;
// ae3d_shared_before takes what still reads it, for the next draw to wait on.
// Those two ioctls are Linux 6.0's: before it, each is waited for here.
//
// On AMD's Mesa driver (RADV) memory a toolkit has had is never freed, only
// used again: with GTK drawing in OpenGL in the same process, freeing it leaves
// two owners for its GPU addresses, and a later allocation fails or crashes
// inside the driver (Mesa 26.2.4; neither ae3d nor GTK's Vulkan is needed to
// see it, and Intel's does not have it). Vulkan's validation says two things of
// that there, both so: the memory is not dedicated to the image, as RADV asks
// (vkBindImageMemory-image-01445), for then no other could use it again; and it
// outlives the device (vkDestroyDevice-device-05137).
//
// Linux only; elsewhere every function says no.

#include <stdint.h>
#include <stddef.h>

#if defined(__linux__)

#include <vulkan/vulkan.h>
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

// linux/dma-buf.h's, spelled out: Ubuntu 22.04's has neither of the first two.
struct ae3d_sync_file {
    uint32_t flags;
    int32_t fd;
};
struct ae3d_sync {
    uint64_t flags;
};
#define AE3D_EXPORT_SYNC_FILE _IOWR('b', 2, struct ae3d_sync_file)
#define AE3D_IMPORT_SYNC_FILE _IOW('b', 3, struct ae3d_sync_file)
#define AE3D_SYNC _IOW('b', 0, struct ae3d_sync)
#define AE3D_SYNC_READ 1u
#define AE3D_SYNC_WRITE 2u
#define AE3D_SYNC_END 4u

#define PLANES 4
#define LAYOUTS 256
#define WAIT_MS 1000

// Vulkan's own, handed in: this file is in the engine's library, which programs
// that draw with OpenGL alone link too, with nothing of Vulkan's to find.
static PFN_vkGetInstanceProcAddr g_instance_proc;
static PFN_vkGetDeviceProcAddr g_device_proc;

typedef struct Shared {
    struct Shared *next;  // every one there is
    VkDevice device;      // NULL once it is closed
    VkImage image;
    VkDeviceMemory memory;
    VkDeviceSize size;
    uint32_t type;
    int kept;             // its memory is one to use again, never to free
    int given;            // a toolkit has had it
    VkSemaphore after;   // signalled by its draw, for the dmabuf
    VkSemaphore before;  // whatever still reads it, for its next draw
    int fences;          // the two are of use
    int w, h;
    uint64_t layout;
    int planes, fd;
    int stride[PLANES], offset[PLANES];
    int held;            // the toolkit has it
    int dropped;         // and ae3d no longer does
} Shared;

// Memory to use again, and the dmabuf it is known by.
typedef struct Spare {
    struct Spare *next;
    VkDeviceMemory memory;
    VkDeviceSize size;
    uint32_t type;
    int fd;
} Spare;

static Shared *g_all = NULL;
static Spare *g_spare = NULL;  // of the one device there is

static char g_why[200] = "";

const char *ae3d_shared_error(void) { return g_why; }

#define DEVICE_FN(name) PFN_##name name = (PFN_##name)g_device_proc(device, #name)
#define INSTANCE_FN(name) PFN_##name name = (PFN_##name)g_instance_proc(instance, #name)

// The layouts of `format` this device both blits into and exports, among the
// `count` at `asked` (a toolkit's), into `out`.
static uint32_t layouts_in_common(VkInstance instance, VkPhysicalDevice physical, VkFormat format, int w, int h, const uint64_t *asked, int count,
                                  int alone, uint64_t *out, uint32_t *planes) {
    INSTANCE_FN(vkGetPhysicalDeviceFormatProperties2);
    INSTANCE_FN(vkGetPhysicalDeviceImageFormatProperties2);
    if (!vkGetPhysicalDeviceFormatProperties2 || !vkGetPhysicalDeviceImageFormatProperties2) return 0;
    VkDrmFormatModifierPropertiesEXT *each = calloc(LAYOUTS, sizeof *each);
    if (!each) return 0;
    VkDrmFormatModifierPropertiesListEXT list = {.sType = VK_STRUCTURE_TYPE_DRM_FORMAT_MODIFIER_PROPERTIES_LIST_EXT};
    list.drmFormatModifierCount = LAYOUTS;
    list.pDrmFormatModifierProperties = each;
    VkFormatProperties2 of = {.sType = VK_STRUCTURE_TYPE_FORMAT_PROPERTIES_2, .pNext = &list};
    vkGetPhysicalDeviceFormatProperties2(physical, format, &of);
    uint32_t found = 0;
    for (uint32_t i = 0; i < list.drmFormatModifierCount && i < LAYOUTS; i++) {
        uint64_t layout = each[i].drmFormatModifier;
        if (!(each[i].drmFormatModifierTilingFeatures & VK_FORMAT_FEATURE_BLIT_DST_BIT)) continue;
        if (each[i].drmFormatModifierPlaneCount > PLANES) continue;
        int wanted = 0;
        for (int k = 0; k < count && !wanted; k++) wanted = asked[k] == layout;
        if (!wanted) continue;
        VkPhysicalDeviceImageDrmFormatModifierInfoEXT laid = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_DRM_FORMAT_MODIFIER_INFO_EXT};
        laid.drmFormatModifier = layout;
        laid.sharingMode = VK_SHARING_MODE_EXCLUSIVE;
        VkPhysicalDeviceExternalImageFormatInfo shared = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_IMAGE_FORMAT_INFO, .pNext = &laid};
        shared.handleType = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
        VkPhysicalDeviceImageFormatInfo2 info = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_FORMAT_INFO_2, .pNext = &shared};
        info.format = format;
        info.type = VK_IMAGE_TYPE_2D;
        info.tiling = VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT;
        info.usage = VK_IMAGE_USAGE_TRANSFER_DST_BIT;
        VkExternalImageFormatProperties ways = {.sType = VK_STRUCTURE_TYPE_EXTERNAL_IMAGE_FORMAT_PROPERTIES};
        VkImageFormatProperties2 can = {.sType = VK_STRUCTURE_TYPE_IMAGE_FORMAT_PROPERTIES_2, .pNext = &ways};
        if (vkGetPhysicalDeviceImageFormatProperties2(physical, &info, &can) != VK_SUCCESS) continue;
        if (!(ways.externalMemoryProperties.externalMemoryFeatures & VK_EXTERNAL_MEMORY_FEATURE_EXPORTABLE_BIT)) continue;
        // Memory for one image alone could not be used again.
        if (!alone && (ways.externalMemoryProperties.externalMemoryFeatures & VK_EXTERNAL_MEMORY_FEATURE_DEDICATED_ONLY_BIT)) continue;
        if (can.imageFormatProperties.maxExtent.width < (uint32_t)w || can.imageFormatProperties.maxExtent.height < (uint32_t)h) continue;
        out[found] = layout;
        planes[found] = each[i].drmFormatModifierPlaneCount;
        found++;
    }
    free(each);
    return found;
}

static int fences_exported(VkInstance instance, VkPhysicalDevice physical) {
    INSTANCE_FN(vkGetPhysicalDeviceExternalSemaphoreProperties);
    if (!vkGetPhysicalDeviceExternalSemaphoreProperties) return 0;
    VkPhysicalDeviceExternalSemaphoreInfo of = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_SEMAPHORE_INFO};
    of.handleType = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT;
    VkExternalSemaphoreProperties can = {.sType = VK_STRUCTURE_TYPE_EXTERNAL_SEMAPHORE_PROPERTIES};
    vkGetPhysicalDeviceExternalSemaphoreProperties(physical, &of, &can);
    VkExternalSemaphoreFeatureFlags both = VK_EXTERNAL_SEMAPHORE_FEATURE_EXPORTABLE_BIT | VK_EXTERNAL_SEMAPHORE_FEATURE_IMPORTABLE_BIT;
    return (can.externalSemaphoreFeatures & both) == both;
}

static int is_radv(VkInstance instance, VkPhysicalDevice physical) {
    INSTANCE_FN(vkGetPhysicalDeviceProperties2);
    if (!vkGetPhysicalDeviceProperties2) return 0;
    VkPhysicalDeviceDriverProperties driver = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRIVER_PROPERTIES};
    VkPhysicalDeviceProperties2 of = {.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2, .pNext = &driver};
    vkGetPhysicalDeviceProperties2(physical, &of);
    return driver.driverID == VK_DRIVER_ID_MESA_RADV;
}

// Its Vulkan image, which nobody else has a hand on, and its memory where that
// may be freed: whoever holds the dmabuf goes on holding what is in it.
static void vulkan_drop(Shared *s) {
    VkDevice device = s->device;
    if (!device) return;
    DEVICE_FN(vkDestroySemaphore);
    DEVICE_FN(vkDestroyImage);
    DEVICE_FN(vkFreeMemory);
    if (s->after) vkDestroySemaphore(device, s->after, NULL);
    if (s->before) vkDestroySemaphore(device, s->before, NULL);
    if (s->image) vkDestroyImage(device, s->image, NULL);
    s->after = s->before = VK_NULL_HANDLE;
    s->image = VK_NULL_HANDLE;
    if (s->memory && !(s->kept && s->given)) {
        vkFreeMemory(device, s->memory, NULL);
        s->memory = VK_NULL_HANDLE;
    }
}

// Nobody has it: its memory is a spare, or its dmabuf is closed.
static void gone(Shared *s) {
    for (Shared **at = &g_all; *at; at = &(*at)->next) {
        if (*at == s) {
            *at = s->next;
            break;
        }
    }
    Spare *spare = s->device && s->memory && s->fd >= 0 ? calloc(1, sizeof *spare) : NULL;
    if (spare) {
        spare->memory = s->memory;
        spare->size = s->size;
        spare->type = s->type;
        spare->fd = s->fd;
        spare->next = g_spare;
        g_spare = spare;
    } else if (s->fd >= 0) {
        close(s->fd);
    }
    free(s);
}

// Drops it, its draws finished. Its dmabuf goes at once, or when a toolkit that
// holds it has done with it.
void ae3d_shared_drop(void *shared) {
    Shared *s = shared;
    if (!s || s->dropped) return;
    vulkan_drop(s);
    s->dropped = 1;
    if (!s->held) gone(s);
}

// The device is about to close, every image of its dropped. What memory was
// kept goes with the process.
void ae3d_shared_close(void) {
    for (Shared *s = g_all; s; s = s->next) {
        s->device = NULL;
        s->memory = VK_NULL_HANDLE;
    }
    while (g_spare) {
        Spare *next = g_spare->next;
        close(g_spare->fd);
        free(g_spare);
        g_spare = next;
    }
}

// The smallest spare that takes `needs`, given to `s`.
static int spare_taken(Shared *s, const VkMemoryRequirements *needs) {
    Spare **best = NULL;
    for (Spare **at = &g_spare; *at; at = &(*at)->next) {
        if ((*at)->size < needs->size || !(needs->memoryTypeBits >> (*at)->type & 1u)) continue;
        if (!best || (*at)->size < (*best)->size) best = at;
    }
    if (!best) return 0;
    Spare *it = *best;
    *best = it->next;
    s->memory = it->memory;
    s->size = it->size;
    s->type = it->type;
    s->fd = it->fd;
    s->given = 1;
    free(it);
    return 1;
}

static void *failed(Shared *s, const char *what, int r) {
    snprintf(g_why, sizeof g_why, "%s failed (VkResult %d)", what, r);
    ae3d_shared_drop(s);
    return NULL;
}

// An image w by h of `format`, blitted into and laid out in one of the `count`
// layouts at `asked`. NULL, with ae3d_shared_error's reason, where there is
// none.
void *ae3d_shared_new(void *instance_proc, void *device_proc, void *instance_, void *physical_, void *device_, int format, int w, int h, const void *asked, int count) {
    g_instance_proc = (PFN_vkGetInstanceProcAddr)instance_proc;
    g_device_proc = (PFN_vkGetDeviceProcAddr)device_proc;
    VkInstance instance = instance_;
    VkPhysicalDevice physical = physical_;
    VkDevice device = device_;
    uint64_t in_common[LAYOUTS];
    uint32_t planes[LAYOUTS];
    g_why[0] = '\0';
    int kept = is_radv(instance, physical);
    uint32_t n = count > 0 && asked ? layouts_in_common(instance, physical, (VkFormat)format, w, h, asked, count, !kept, in_common, planes) : 0;
    if (n == 0) {
        snprintf(g_why, sizeof g_why, "the device lays out no image of %d by %d as any of the toolkit's %d layouts", w, h, count);
        return NULL;
    }
    DEVICE_FN(vkCreateImage);
    DEVICE_FN(vkGetImageMemoryRequirements);
    DEVICE_FN(vkAllocateMemory);
    DEVICE_FN(vkBindImageMemory);
    DEVICE_FN(vkGetMemoryFdKHR);
    DEVICE_FN(vkGetImageDrmFormatModifierPropertiesEXT);
    DEVICE_FN(vkGetImageSubresourceLayout);
    DEVICE_FN(vkCreateSemaphore);
    INSTANCE_FN(vkGetPhysicalDeviceMemoryProperties);
    if (!vkGetMemoryFdKHR || !vkGetImageDrmFormatModifierPropertiesEXT || !vkGetPhysicalDeviceMemoryProperties) {
        snprintf(g_why, sizeof g_why, "the device exports no memory");
        return NULL;
    }
    Shared *s = calloc(1, sizeof *s);
    if (!s) {
        snprintf(g_why, sizeof g_why, "no memory");
        return NULL;
    }
    s->next = g_all;
    g_all = s;
    s->device = device;
    s->kept = kept;
    s->w = w;
    s->h = h;
    s->fd = -1;
    VkExternalMemoryImageCreateInfo external = {.sType = VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO};
    external.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
    VkImageDrmFormatModifierListCreateInfoEXT any = {.sType = VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_LIST_CREATE_INFO_EXT, .pNext = &external};
    any.drmFormatModifierCount = n;
    any.pDrmFormatModifiers = in_common;
    VkImageCreateInfo info = {.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO, .pNext = &any};
    info.imageType = VK_IMAGE_TYPE_2D;
    info.format = (VkFormat)format;
    info.extent.width = (uint32_t)w;
    info.extent.height = (uint32_t)h;
    info.extent.depth = 1;
    info.mipLevels = 1;
    info.arrayLayers = 1;
    info.samples = VK_SAMPLE_COUNT_1_BIT;
    info.tiling = VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT;
    info.usage = VK_IMAGE_USAGE_TRANSFER_DST_BIT;
    VkResult r = vkCreateImage(device, &info, NULL, &s->image);
    if (r != VK_SUCCESS) return failed(s, "vkCreateImage of an image to share", r);

    VkMemoryRequirements needs;
    vkGetImageMemoryRequirements(device, s->image, &needs);
    VkPhysicalDeviceMemoryProperties has;
    vkGetPhysicalDeviceMemoryProperties(physical, &has);
    uint32_t type = has.memoryTypeCount;
    for (uint32_t i = has.memoryTypeCount; i-- > 0;) {
        if (!(needs.memoryTypeBits >> i & 1u)) continue;
        int local = (has.memoryTypes[i].propertyFlags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT) != 0;
        if (local || type == has.memoryTypeCount) type = i;
    }
    if (type == has.memoryTypeCount) return failed(s, "finding memory for an image to share", 0);
    VkMemoryDedicatedAllocateInfo alone = {.sType = VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO, .image = s->image};
    VkExportMemoryAllocateInfo exported = {.sType = VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO, .pNext = kept ? NULL : &alone};
    exported.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
    VkMemoryAllocateInfo take = {.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .pNext = &exported};
    take.allocationSize = needs.size;
    if (kept) {
        // In steps of a half, so that a window drawn out to its largest leaves
        // few sizes behind.
        take.allocationSize = 1u << 20;
        while (take.allocationSize < needs.size) take.allocationSize += take.allocationSize / 2 & ~(VkDeviceSize)0xFFFF;
    }
    take.memoryTypeIndex = type;
    s->size = take.allocationSize;
    s->type = type;
    int again = kept && spare_taken(s, &needs);
    if (!again) {
        r = vkAllocateMemory(device, &take, NULL, &s->memory);
        if (r != VK_SUCCESS) return failed(s, "vkAllocateMemory for an image to share", r);
    }
    r = vkBindImageMemory(device, s->image, s->memory, 0);
    if (r != VK_SUCCESS) return failed(s, "vkBindImageMemory of an image to share", r);
    VkMemoryGetFdInfoKHR as_fd = {.sType = VK_STRUCTURE_TYPE_MEMORY_GET_FD_INFO_KHR, .memory = s->memory};
    as_fd.handleType = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
    if (!again) r = vkGetMemoryFdKHR(device, &as_fd, &s->fd);
    if (r != VK_SUCCESS) {
        s->fd = -1;
        return failed(s, "vkGetMemoryFdKHR", r);
    }

    VkImageDrmFormatModifierPropertiesEXT chosen = {.sType = VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_PROPERTIES_EXT};
    r = vkGetImageDrmFormatModifierPropertiesEXT(device, s->image, &chosen);
    if (r != VK_SUCCESS) return failed(s, "vkGetImageDrmFormatModifierPropertiesEXT", r);
    s->layout = chosen.drmFormatModifier;
    for (uint32_t i = 0; i < n; i++)
        if (in_common[i] == s->layout) s->planes = (int)planes[i];
    if (s->planes < 1) return failed(s, "finding the planes of an image to share", 0);
    static const VkImageAspectFlagBits plane[PLANES] = {VK_IMAGE_ASPECT_MEMORY_PLANE_0_BIT_EXT, VK_IMAGE_ASPECT_MEMORY_PLANE_1_BIT_EXT,
                                                        VK_IMAGE_ASPECT_MEMORY_PLANE_2_BIT_EXT, VK_IMAGE_ASPECT_MEMORY_PLANE_3_BIT_EXT};
    for (int i = 0; i < s->planes; i++) {
        VkImageSubresource of = {.aspectMask = plane[i]};
        VkSubresourceLayout at;
        vkGetImageSubresourceLayout(device, s->image, &of, &at);
        s->stride[i] = (int)at.rowPitch;
        s->offset[i] = (int)at.offset;
    }

    if (fences_exported(instance, physical)) {
        VkExportSemaphoreCreateInfo to_fd = {.sType = VK_STRUCTURE_TYPE_EXPORT_SEMAPHORE_CREATE_INFO};
        to_fd.handleTypes = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT;
        VkSemaphoreCreateInfo semaphore = {.sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO, .pNext = &to_fd};
        r = vkCreateSemaphore(device, &semaphore, NULL, &s->after);
        if (r != VK_SUCCESS) return failed(s, "vkCreateSemaphore for an image to share", r);
        semaphore.pNext = NULL;
        r = vkCreateSemaphore(device, &semaphore, NULL, &s->before);
        if (r != VK_SUCCESS) return failed(s, "vkCreateSemaphore for an image to share", r);
        s->fences = 1;
    }
    return s;
}

// The semaphore its next draw waits for: whatever still reads the image. NULL
// where nothing does, or it was waited for here.
void *ae3d_shared_before(void *shared) {
    Shared *s = shared;
    VkDevice device = s->device;
    DEVICE_FN(vkImportSemaphoreFdKHR);
    if (s->fences && vkImportSemaphoreFdKHR) {
        struct ae3d_sync_file all = {.flags = AE3D_SYNC_WRITE, .fd = -1};
        if (ioctl(s->fd, AE3D_EXPORT_SYNC_FILE, &all) == 0 && all.fd >= 0) {
            VkImportSemaphoreFdInfoKHR in = {.sType = VK_STRUCTURE_TYPE_IMPORT_SEMAPHORE_FD_INFO_KHR, .semaphore = s->before};
            in.flags = VK_SEMAPHORE_IMPORT_TEMPORARY_BIT;
            in.handleType = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT;
            in.fd = all.fd;
            if (vkImportSemaphoreFdKHR(device, &in) == VK_SUCCESS) return s->before;
            close(all.fd);
        }
    }
    struct pollfd readers = {.fd = s->fd, .events = POLLOUT};
    int r;
    do r = poll(&readers, 1, WAIT_MS);
    while (r < 0 && errno == EINTR);
    return NULL;
}

// The semaphore its draw signals, NULL where the draw is waited for instead.
void *ae3d_shared_signal(void *shared) {
    Shared *s = shared;
    return s->fences ? s->after : NULL;
}

// Its draw is submitted: 1 where the dmabuf now carries its fence, 0 where the
// caller must wait for the draw before anybody is given the image.
int ae3d_shared_after(void *shared) {
    Shared *s = shared;
    if (!s->fences) return 0;
    VkDevice device = s->device;
    DEVICE_FN(vkGetSemaphoreFdKHR);
    VkSemaphoreGetFdInfoKHR as_fd = {.sType = VK_STRUCTURE_TYPE_SEMAPHORE_GET_FD_INFO_KHR, .semaphore = s->after};
    as_fd.handleType = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT;
    int fence = -1;
    if (!vkGetSemaphoreFdKHR || vkGetSemaphoreFdKHR(device, &as_fd, &fence) != VK_SUCCESS) {
        // It stays signalled, and cannot be signalled again.
        s->fences = 0;
        return 0;
    }
    if (fence < 0) return 1;  // finished already
    struct ae3d_sync_file write = {.flags = AE3D_SYNC_WRITE, .fd = fence};
    int kept = ioctl(s->fd, AE3D_IMPORT_SYNC_FILE, &write) == 0;
    close(fence);
    return kept;
}

void *ae3d_shared_image(void *shared) { return ((Shared *)shared)->image; }
int ae3d_shared_width(void *shared) { return ((Shared *)shared)->w; }
int ae3d_shared_height(void *shared) { return ((Shared *)shared)->h; }
int64_t ae3d_shared_layout(void *shared) { return (int64_t)((Shared *)shared)->layout; }

// Its planes, an fd, a stride and an offset each, into `out` (12 ints).
int ae3d_shared_planes(void *shared, void *out) {
    Shared *s = shared;
    int *o = out;
    for (int i = 0; i < s->planes; i++) {
        o[i * 3] = s->fd;
        o[i * 3 + 1] = s->stride[i];
        o[i * 3 + 2] = s->offset[i];
    }
    return s->planes;
}

int ae3d_shared_held(void *shared) { return ((Shared *)shared)->held; }

// The toolkit is given it, or has done with it.
void ae3d_shared_hold(void *shared, int held) {
    Shared *s = shared;
    s->held = held;
    if (held) s->given = 1;
    if (!held && s->dropped) gone(s);
}

// Reads one laid out in rows (layout 0) through its dmabuf, as another program
// would, w * h * 4 bytes: what the tests look at. 0 where it cannot be read.
int ae3d_shared_read(void *shared, void *out) {
    Shared *s = shared;
    if (s->layout != 0 || s->planes != 1) return 0;
    size_t bytes = (size_t)s->offset[0] + (size_t)s->stride[0] * (size_t)s->h;
    unsigned char *at = mmap(NULL, bytes, PROT_READ, MAP_SHARED, s->fd, 0);
    if (at == MAP_FAILED) return 0;
    struct ae3d_sync turn = {.flags = AE3D_SYNC_READ};
    int read = ioctl(s->fd, AE3D_SYNC, &turn) == 0;
    size_t row = (size_t)s->w * 4;
    for (int y = 0; read && y < s->h; y++) memcpy((char *)out + (size_t)y * row, at + s->offset[0] + (size_t)y * (size_t)s->stride[0], row);
    turn.flags = AE3D_SYNC_READ | AE3D_SYNC_END;
    (void)ioctl(s->fd, AE3D_SYNC, &turn);
    munmap(at, bytes);
    return read;
}

#else

const char *ae3d_shared_error(void) { return "images are shared on Linux only"; }
void *ae3d_shared_new(void *instance_proc, void *device_proc, void *instance, void *physical, void *device, int format, int w, int h, const void *asked, int count) {
    (void)instance_proc, (void)device_proc, (void)instance, (void)physical, (void)device, (void)format, (void)w, (void)h, (void)asked, (void)count;
    return NULL;
}
void ae3d_shared_drop(void *shared) { (void)shared; }
void ae3d_shared_close(void) {}
void *ae3d_shared_before(void *shared) { (void)shared; return NULL; }
void *ae3d_shared_signal(void *shared) { (void)shared; return NULL; }
int ae3d_shared_after(void *shared) { (void)shared; return 0; }
void *ae3d_shared_image(void *shared) { (void)shared; return NULL; }
int ae3d_shared_width(void *shared) { (void)shared; return 0; }
int ae3d_shared_height(void *shared) { (void)shared; return 0; }
int64_t ae3d_shared_layout(void *shared) { (void)shared; return 0; }
int ae3d_shared_planes(void *shared, void *out) { (void)shared, (void)out; return 0; }
int ae3d_shared_held(void *shared) { (void)shared; return 0; }
void ae3d_shared_hold(void *shared, int held) { (void)shared, (void)held; }
int ae3d_shared_read(void *shared, void *out) { (void)shared, (void)out; return 0; }

#endif
