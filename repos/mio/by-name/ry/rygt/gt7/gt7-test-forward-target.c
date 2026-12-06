#if defined(__APPLE__)
#define GT7_ASM_NAME(name) "\"_" name "\""
#else
#define GT7_ASM_NAME(name) "\"" name "\""
#endif

#define GT7_TARGET(c_name, nid, value)                                                \
    int c_name(void) __asm__(GT7_ASM_NAME(nid));                                      \
    int c_name(void) { return value; }

GT7_TARGET(target_ssl_get_alpn_selected, "4O7+bRkRUe8", 41)
GT7_TARGET(target_video_recording_set_info, "Fc8qxlKINYQ", 42)
GT7_TARGET(target_ssl_delete_connection, "HJ1n138CQ2g", 43)
GT7_TARGET(target_ssl_disable_verify_option, "PwsHbErG+e8", 44)
GT7_TARGET(target_ssl_set_min_ssl_version, "QWSxBzf6lAg", 45)
GT7_TARGET(target_ssl_set_alpn, "TL86glUrmUw", 46)
GT7_TARGET(target_ssl_write, "iNjkt9Poblw", 47)
GT7_TARGET(target_ssl_read, "jltWpVKtetg", 48)
GT7_TARGET(target_ssl_enable_verify_option, "po1X86mgHDU", 49)
GT7_TARGET(target_ssl_create_connection, "tuscfitnhEo", 50)
GT7_TARGET(target_ssl_connect, "zXvd6iNyfgc", 51)
