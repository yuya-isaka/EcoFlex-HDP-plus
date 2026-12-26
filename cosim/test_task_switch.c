// Run with bash cosim/test_task_switch.sh. Both tasks use one sample, so
// the sample count alone cannot tell us which program is in the shared HPU.
#include "hdc_v05.h"

static void check(v5_t *v)
{
    uint8_t x[21];
    uint32_t expected[V5_W];
    for (int i = 0; i < v->F; ++i)
        x[i] = i % v->L;
    v5_sw_encode(v, x, expected);
    v5_im_load(v);
    v5_prog_for(v, 1);
    v5_put_sample(v, 0, x);
    if (v5_encode_run(v, 1, 0) != V5_BYTES)
        v5_fail("short transfer");
    if (v5_differ(v5_results(1), expected))
        v5_fail("task switch changed the encoded vector");
}

int main(void)
{
    v5_t a, b;
    hdc_setup();
    hdc_init(0);
    v5_init(&a, 1024, 21, 0, 16, 11);
    v5_init(&b, 1024, 20, 0, 16, 11);
    check(&a);
    check(&b);
    check(&a);
    puts("PASS: A -> B -> A");
    return 0;
}
