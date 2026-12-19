#include <setjmp.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <jpeglib.h>

struct decoder {
    struct jpeg_decompress_struct jpeg;
    struct jpeg_error_mgr errors;
    jmp_buf recovery;
};

static void reject_jpeg(j_common_ptr common) {
    struct decoder *decoder = common->client_data;
    longjmp(decoder->recovery, 1);
}

static void reject_jpeg_warning(j_common_ptr common, int level) {
    if (level < 0) {
        reject_jpeg(common);
    }
}

int unpaxer_jpeg_coefficients(const unsigned char *bytes, size_t size,
                               unsigned char *output, size_t capacity,
                               size_t *ends, size_t *components) {
    static const int zigzag[64] = {
         0,  1,  8, 16,  9,  2,  3, 10, 17, 24, 32, 25, 18, 11,  4,  5,
        12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13,  6,  7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63
    };
    struct decoder *decoder = calloc(1, sizeof(*decoder));
    if (!decoder) {
        return 2;
    }
    struct jpeg_decompress_struct *jpeg = &decoder->jpeg;
    jpeg->err = jpeg_std_error(&decoder->errors);
    jpeg->client_data = decoder;
    decoder->errors.error_exit = reject_jpeg;
    decoder->errors.emit_message = reject_jpeg_warning;
    if (setjmp(decoder->recovery)) {
        jpeg_destroy_decompress(jpeg);
        free(decoder);
        return 1;
    }
    jpeg_create_decompress(jpeg);
    jpeg->mem->max_memory_to_use = 64L * 1024L * 1024L;
    jpeg_mem_src(jpeg, bytes, size);
    jpeg_read_header(jpeg, TRUE);
    if (jpeg->num_components < 1 || jpeg->num_components > 4 ||
        (uint64_t)jpeg->image_width * jpeg->image_height > 4000000) {
        jpeg_destroy_decompress(jpeg);
        free(decoder);
        return 2;
    }
    uint64_t slots = 0;
    for (int i = 0; i < jpeg->num_components; i++) {
        const jpeg_component_info *component = &jpeg->comp_info[i];
        slots += (uint64_t)component->width_in_blocks * component->height_in_blocks * 64;
    }
    if (slots > capacity) {
        jpeg_destroy_decompress(jpeg);
        free(decoder);
        return 2;
    }
    jvirt_barray_ptr *arrays = jpeg_read_coefficients(jpeg);
    if (!arrays) {
        jpeg_destroy_decompress(jpeg);
        free(decoder);
        return 1;
    }
    size_t position = 0;
    *components = jpeg->num_components;
    for (int i = 0; i < jpeg->num_components; i++) {
        const jpeg_component_info *component = &jpeg->comp_info[i];
        for (JDIMENSION y = 0; y < component->height_in_blocks; y++) {
            JBLOCKARRAY row = (*jpeg->mem->access_virt_barray)
                ((j_common_ptr)jpeg, arrays[i], y, 1, FALSE);
            for (JDIMENSION x = 0; x < component->width_in_blocks; x++) {
                for (size_t k = 1; k < 64; k++) {
                    int coefficient = row[0][x][zigzag[k]];
                    if (coefficient != 0) {
                        if (position == capacity) {
                            jpeg_destroy_decompress(jpeg);
                            free(decoder);
                            return 2;
                        }
                        int magnitude = coefficient < 0 ? -coefficient : coefficient;
                        output[position++] = (magnitude & 3) | (magnitude > 1 ? 0x40 : 0) |
                                             (coefficient < 0 ? 0x80 : 0);
                    }
                }
            }
        }
        ends[i] = position;
    }
    jpeg_destroy_decompress(jpeg);
    free(decoder);
    return 0;
}
