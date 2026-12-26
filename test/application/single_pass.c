// Single-pass training for a 1024-entry item memory, 1024 bits, 26-bit counters.
// Run from test/application with argument "image" or "voice". The two-pass
// applications remain available for bitstreams with only 512 entries.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "hdc_processor.h"
#include "hdc_seq_progs.h"

#if HDC_DIM != 1024
#error "The recorded image and voice tasks use 1024-bit vectors"
#endif

static void load_items(int voice)
{
    // The original xor128 sequence starts with w. For voice, the first
    // vector is level zero and the following 617 vectors are features.
    static uint32_t items[784 * HDC_WORDS];
    uint32_t x = 123456789, y = 362436069, z = 521288629, w = 88675123;
    const int count = voice ? 618 : 784;
    for (int i = 0; i < count * HDC_WORDS; ++i) {
        items[i] = w;
        uint32_t t = x ^ (x << 11);
        x = y;
        y = z;
        z = w;
        w = (w ^ (w >> 19)) ^ (t ^ (t >> 8));
    }
    if (!voice) {
        hdc_items_load(items, 784);
        return;
    }

    // Preserve the original level masks, including exact word boundaries.
    uint32_t *levels = items + 617 * HDC_WORDS;
    uint32_t base[HDC_WORDS];
    memcpy(base, items, sizeof base);
    memmove(items, items + HDC_WORDS, 617 * HDC_VBYTES);
    memcpy(levels, base, sizeof base);
    for (int i = 1; i < 10; ++i) {
        const int bits = HDC_DIM / i;
        uint32_t *level = levels + i * HDC_WORDS;
        memcpy(level, base, sizeof base);
        for (int j = 0; j < bits / 32; ++j)
            level[j] = ~base[j];
        if (bits % 32)
            level[bits / 32] ^= 1u << (bits % 32 - 1);
    }
    hdc_items_load(items, 617 + 10);
}

static int program(uint32_t *p, int voice, unsigned samples)
{
    int n = 0;
    p[n++] = sq_loop(samples, 0, 0);
    p[n++] = sq_cntset(0);
    p[n++] = sq_mask(0x3ff);
    if (voice) {
        p[n++] = sq_loop(61, 10, 10);
        n = voice_body(p, n, SQ_E, 617);
        p[n++] = sq_mask(0x03f);
        n = voice_body(p, n, 0, 617);
        p[n++] = sq_adv(6, 6);
        p[n++] = sq_mask(0x001);
        n = voice_body(p, n, 0, 617);
        p[n++] = sq_adv(1, 0);
    } else {
        p[n++] = sq_loop(78, 10, 10);
        for (int tail = 0; tail < 2; ++tail) {
            if (tail) p[n++] = sq_mask(0x00f);
            p[n++] = sq_step(0, OP_LOAD, SQ_CNT, 0, 0);
            p[n++] = sq_step(0, OP_PERMUTE, SQ_DATA, 0, (-'0') & 0x3ff);
            p[n++] = sq_step(tail ? 0 : SQ_E, OP_PSTORE, SQ_IMM, 0, 0);
        }
        p[n++] = sq_adv(4, 0);
    }
    p[n++] = sq_endl();
    p[n++] = sq_last();
    p[n++] = sq_halt();
    return n;
}

int main(int argc, char **argv)
{
    if (argc != 2 || (strcmp(argv[1], "image") && strcmp(argv[1], "voice"))) {
        fprintf(stderr, "usage: single_pass image|voice\n");
        return 2;
    }
    const int voice = !strcmp(argv[1], "voice");
    const unsigned features = voice ? 617 : 784;
    hdc_setup();
    load_items(voice);
    for (int c = 0; c < (voice ? 26 : 10); ++c) {
        char path[64];
        snprintf(path, sizeof path, voice ? "Voice/label%d.txt" : "Image/image%d.txt", c);
        FILE *f = fopen(path, "rb");
        if (!f) {
            perror(path);
            return 1;
        }
        size_t bytes = fread(hdc_seq_data(), 1, hdc_seq_data_max(), f);
        int invalid = !bytes || bytes % features || fgetc(f) != EOF || ferror(f);
        fclose(f);
        if (invalid) {
            fprintf(stderr, "Invalid length or read error: %s\n", path);
            return 1;
        }
        uint32_t p[SQ_PROG_MAX];
        int n = program(p, voice, bytes / features);
        hdc_init(0);
        hdc_seq_start(p, n);
        hdc_seq_compute(bytes);
        hdc_finish();
    }
    return 0;
}
