// Skip a header and 32 records before the first data-dependent instruction.
// The first byte beyond the skipped records selects item 2. Reading early
// can select item 1 from a previous turn of the circular buffer instead.
#include <stdio.h>
#include <string.h>
#include "hdc_processor.h"
#include "hdc_seq.h"

int main(void)
{
    const unsigned offset = 64 + 32 * 1024;
    const uint32_t program[] = {
        sq_adv(64, 0), sq_loop(32, 0, 0), sq_adv(1024, 0), sq_endl(),
        sq_mask(1), sq_step(0, OP_LOAD, SQ_DATA, 0, 0),
        sq_step(0, OP_STORE, SQ_IMM, 0, 0), sq_emit(1), sq_halt()
    };
    uint32_t items[3][HDC_WORDS] = {0};
    memset(items[1], 0x55, HDC_VBYTES);
    memset(items[2], 0xaa, HDC_VBYTES);
    hdc_setup();
    hdc_init(0);
    hdc_items_load(&items[0][0], 3);
    hdc_prog(program, sizeof program / sizeof *program);
    memset(hdc_seq_data(), 1, offset + 4);
    hdc_seq_data()[offset] = 2;
    if (hdc_stream_run(offset + 4, 1, 0, 0) != HDC_VBYTES)
        return 1;
    hdc_results_sync(0, 1);
    if (memcmp(hdc_results(), items[2], HDC_VBYTES)) {
        fprintf(stderr, "Expected item 2, first word was %08x\n", hdc_results()[0]);
        return 1;
    }
    puts("PASS: skipped 32832 bytes");
    return 0;
}
