#include <dlfcn.h>
#include <stdatomic.h>
#include <stdio.h>

#if defined(__APPLE__)
#define GT7_ASM_NAME(name) "\"_" name "\""
#else
#define GT7_ASM_NAME(name) "\"" name "\""
#endif

#define GT7_STUB(c_name, nid)                                                         \
    int c_name(void) __asm__(GT7_ASM_NAME(nid));                                      \
    int c_name(void) {                                                                \
        static atomic_uint called;                                                    \
        if (!atomic_exchange_explicit(&called, 1, memory_order_relaxed))              \
            fprintf(stderr, "[gt7-stubs] %s called (stub)\n", nid);                  \
        return 0;                                                                     \
    }

GT7_STUB(stub_share_play_current_connection_info, "+MCXJlWdi+s")
GT7_STUB(stub_remoteplay_prohibit_streaming, "7QLrixwVHcU")
GT7_STUB(stub_np_session_signaling_activate_user, "9r7dM3puxMk")
GT7_STUB(stub_player_invitation_dialog_get_result, "AhqlQ8cngrk")
GT7_STUB(stub_np_session_signaling_get_connection_from_peer_address2, "DicBhsm2iR4")
GT7_STUB(stub_text_to_speech_cancel, "Fz+01Q4GjpM")
GT7_STUB(stub_text_to_speech_open, "HFM-KkVMVps")
GT7_STUB(stub_text_to_speech_init, "KXBnxqAeTuo")
GT7_STUB(stub_web_browser_dialog_open_for_predetermined_content, "O7dIZQrwVFY")
GT7_STUB(stub_np_session_signaling_get_local_net_info, "OTilStjd9L8")
GT7_STUB(stub_razor_cpu_pop_marker, "YpkGsMXP3ew")
GT7_STUB(stub_share_play_set_prohibition, "co2NCj--pnc")
GT7_STUB(stub_system_service_get_platform_privacy_setting, "hvoLYhc4cq0")
GT7_STUB(stub_np_session_signaling_get_connection_status, "n1fn2KFeLDA")
GT7_STUB(stub_np_session_signaling_request_prepare, "r8mVMwlafF8")
GT7_STUB(stub_text_to_speech_term, "rjU70FGcXDw")
GT7_STUB(stub_text_to_speech_speak, "wapB9dMovnk")
GT7_STUB(stub_text_to_speech_close, "yn2loAZJRfk")
GT7_STUB(stub_net_resolver_start_ntoa6, "zl35YNs9jnI")
GT7_STUB(stub_razor_cpu_push_marker, "zw+celG7zSI")

void *gt7_forward_ssl_get_alpn_selected = NULL;
void *gt7_forward_video_recording_set_info = NULL;
void *gt7_forward_ssl_delete_connection = NULL;
void *gt7_forward_ssl_disable_verify_option = NULL;
void *gt7_forward_ssl_set_min_ssl_version = NULL;
void *gt7_forward_ssl_set_alpn = NULL;
void *gt7_forward_ssl_write = NULL;
void *gt7_forward_ssl_read = NULL;
void *gt7_forward_ssl_enable_verify_option = NULL;
void *gt7_forward_ssl_create_connection = NULL;
void *gt7_forward_ssl_connect = NULL;

int gt7_missing_forward(void) {
    fprintf(stderr, "[gt7-stubs] forwarding target not loaded\n");
    return -1;
}

static void *missing_target(void) {
    union {
        int (*function)(void);
        void *object;
    } missing = { .function = gt7_missing_forward };
    return missing.object;
}

static void *lookup(void *module, const char *nid) {
    if (module == NULL) return missing_target();
    void *result = dlsym(module, nid);
    return result != NULL ? result : missing_target();
}

__attribute__((constructor)) static void resolve_forwarders(void) {
    static void *ssl_module;
    static void *video_recording_module;
    ssl_module = dlopen("libSceSsl.prx", RTLD_NOW | RTLD_GLOBAL);
    video_recording_module = dlopen("libSceVideoRecordingP.prx", RTLD_NOW | RTLD_GLOBAL);
    gt7_forward_ssl_get_alpn_selected = lookup(ssl_module, "4O7+bRkRUe8");
    gt7_forward_video_recording_set_info =
        lookup(video_recording_module, "Fc8qxlKINYQ");
    gt7_forward_ssl_delete_connection = lookup(ssl_module, "HJ1n138CQ2g");
    gt7_forward_ssl_disable_verify_option = lookup(ssl_module, "PwsHbErG+e8");
    gt7_forward_ssl_set_min_ssl_version = lookup(ssl_module, "QWSxBzf6lAg");
    gt7_forward_ssl_set_alpn = lookup(ssl_module, "TL86glUrmUw");
    gt7_forward_ssl_write = lookup(ssl_module, "iNjkt9Poblw");
    gt7_forward_ssl_read = lookup(ssl_module, "jltWpVKtetg");
    gt7_forward_ssl_enable_verify_option = lookup(ssl_module, "po1X86mgHDU");
    gt7_forward_ssl_create_connection = lookup(ssl_module, "tuscfitnhEo");
    gt7_forward_ssl_connect = lookup(ssl_module, "zXvd6iNyfgc");
}
