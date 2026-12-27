// Zynq FIR accelerator test (bare metal, Vitis 2024.2)
//  1. ARM writes the 8 coefficients over AXI4-Lite and reads them back
//  2. DMA sends the input to the filter and stores the result in memory
//  3. ARM calculates the same filter, then results and times are compared
#include <stdint.h>
#include "xil_io.h"
#include "xil_cache.h"
#include "xil_printf.h"

// Compile this file with optimization, so that the ARM side is a fair rival
#pragma GCC optimize ("O2")

// Cortex-A9 global timer: runs at half of the CPU clock
#define GT_LOW     0xF8F00200u
#define GT_HIGH    0xF8F00204u
#define GT_CTRL    0xF8F00208u

// The CPU clock is read from the clock registers:  33.333 MHz * FDIV / DIVISOR
#define PS_CLK_HZ  33333333u
#define ARM_PLL    0xF8000100u
#define ARM_CLK    0xF8000120u
static uint32_t cpu_hz;

#define FIR_BASE   0x40000000u      // Vivado address map
#define DMA_BASE   0x40400000u

// AXI DMA registers (simple mode)
#define MM2S_CR    (DMA_BASE + 0x00)    // memory -> filter
#define MM2S_SR    (DMA_BASE + 0x04)
#define MM2S_ADDR  (DMA_BASE + 0x18)
#define MM2S_LEN   (DMA_BASE + 0x28)
#define S2MM_CR    (DMA_BASE + 0x30)    // filter -> memory
#define S2MM_SR    (DMA_BASE + 0x34)
#define S2MM_ADDR  (DMA_BASE + 0x48)
#define S2MM_LEN   (DMA_BASE + 0x58)

#define CR_RUN     0x00000001u
#define CR_RESET   0x00000004u
#define SR_IDLE    0x00000002u
#define SR_ERROR   0x00000070u

#define TAPS       8
#define MAX_N      1000000

static const int32_t coef[TAPS] = {287, 1571, 5375, 9151, 9151, 5375, 1571, 287};

// Aligned to the 32-byte cache line
static int32_t input [MAX_N] __attribute__((aligned(64)));
static int32_t hw_out[MAX_N] __attribute__((aligned(64)));
static int32_t sw_out[MAX_N] __attribute__((aligned(64)));

static uint64_t now(void)
{
    uint32_t high, low;
    do {
        high = Xil_In32(GT_HIGH);
        low  = Xil_In32(GT_LOW);
    } while (Xil_In32(GT_HIGH) != high);
    return ((uint64_t)high << 32) | low;
}

static uint32_t read_cpu_hz(void)
{
    uint32_t fdiv = (Xil_In32(ARM_PLL) >> 12) & 0x7F;
    uint32_t div  = (Xil_In32(ARM_CLK) >> 8) & 0x3F;
    return (uint32_t)((uint64_t)PS_CLK_HZ * fdiv / (div ? div : 1));
}

static int write_coef(void)
{
    for (int i = 0; i < TAPS; i++)
        Xil_Out32(FIR_BASE + i * 4, (uint32_t)coef[i]);

    for (int i = 0; i < TAPS; i++) {
        int32_t back = (int32_t)Xil_In32(FIR_BASE + i * 4);
        if (back != coef[i]) {
            xil_printf("coef %d: wrote %d, read %d\r\n", i, (int)coef[i], (int)back);
            return -1;
        }
    }
    return 0;
}

static int dma_reset(void)
{
    Xil_Out32(MM2S_CR, CR_RESET);       // resets both directions
    for (int i = 0; i < 1000000; i++)
        if (!(Xil_In32(MM2S_CR) & CR_RESET) && !(Xil_In32(S2MM_CR) & CR_RESET))
            return 0;
    return -1;
}

static uint64_t dma_ticks;               // time of DMA + filter only, without the cache work

// Filter n samples with the hardware. Returns 0 when finished.
// whole = 0: clean the cache line by line, only the lines of the buffers
// whole = 1: clean the whole cache at once. The cache holds only 512 KB, so
//            this takes about the same time for any n.
static int fir_hw(int n, int whole)
{
    uint32_t bytes = (uint32_t)n * 4;

    if (whole) {
        Xil_DCacheFlush();                            // cache -> memory, then empty
    } else {
        Xil_DCacheFlushRange((INTPTR)input, bytes);
        Xil_DCacheInvalidateRange((INTPTR)hw_out, bytes);
    }

    uint64_t start = now();
    Xil_Out32(S2MM_CR, CR_RUN);                       // receiver first
    Xil_Out32(S2MM_ADDR, (uint32_t)(UINTPTR)hw_out);
    Xil_Out32(S2MM_LEN, bytes);

    Xil_Out32(MM2S_CR, CR_RUN);
    Xil_Out32(MM2S_ADDR, (uint32_t)(UINTPTR)input);
    Xil_Out32(MM2S_LEN, bytes);

    for (int i = 0; i < 100000000; i++) {
        uint32_t tx = Xil_In32(MM2S_SR);
        uint32_t rx = Xil_In32(S2MM_SR);
        if ((tx | rx) & SR_ERROR)
            break;
        if ((tx & SR_IDLE) && (rx & SR_IDLE)) {       // both must finish
            dma_ticks = now() - start;
            // The CPU may have read ahead old data during the transfer.
            // Nothing in hw_out is modified, so a flush only drops it.
            if (whole)
                Xil_DCacheFlush();
            else
                Xil_DCacheInvalidateRange((INTPTR)hw_out, bytes);
            return 0;
        }
    }
    xil_printf("DMA failed: MM2S_SR = 0x%08x, S2MM_SR = 0x%08x\r\n",
               (unsigned)Xil_In32(MM2S_SR), (unsigned)Xil_In32(S2MM_SR));
    return -1;
}

// The same filter on the ARM. 32 bits are enough: 32768 * 32768 = 2^30
__attribute__((noinline))
static void fir_sw(const int32_t *x, int32_t *y, int n)
{
    for (int i = 0; i < TAPS - 1; i++) {              // not enough history yet
        int32_t sum = 0;
        for (int k = 0; k <= i; k++)
            sum += coef[k] * x[i - k];
        y[i] = sum >> 15;
    }
    for (int i = TAPS - 1; i < n; i++) {
        int32_t sum = 0;
        for (int k = 0; k < TAPS; k++)
            sum += coef[k] * x[i - k];
        y[i] = sum >> 15;
    }
}

static void make_input(int n)
{
    uint32_t r = 1;
    for (int i = 0; i < n; i++) {
        r = r * 1664525u + 1013904223u;
        input[i] = (int16_t)(r >> 16);                // -32768 ~ 32767
    }
    input[0] = -32768;
    input[1] = 32767;
    // The filter remembers its last inputs. End with zeros so that the
    // next run starts clean.
    for (int k = 1; k <= TAPS; k++)
        input[n - k] = 0;
}

static uint64_t to_ns(uint64_t ticks)
{
    return ticks * 1000000000ull / (cpu_hz / 2);
}

// One hardware run: measure, compare with sw_out and print
static void run_hw(int n, int whole, uint64_t sw_ns)
{
    int errors = 0;

    for (int i = 0; i < n; i++)
        hw_out[i] = 0x5A5A5A5A;                       // must be overwritten

    uint64_t start = now();
    if (fir_hw(n, whole) != 0)
        return;
    uint64_t hw_ns  = to_ns(now() - start);
    uint64_t dma_ns = to_ns(dma_ticks);

    for (int i = 0; i < n; i++)
        if (hw_out[i] != sw_out[i]) {
            if (errors < 5)
                xil_printf("  n = %d: hw = %d, sw = %d\r\n", i, (int)hw_out[i], (int)sw_out[i]);
            errors++;
        }

    if (hw_ns == 0)
        hw_ns = 1;
    uint32_t x100 = (uint32_t)(sw_ns * 100 / hw_ns);
    xil_printf("  %s  %s: errors = %d, FPGA = %d us (filter %d + cache %d), speed = %d.%02d x\r\n",
               errors ? "FAIL" : "PASS", whole ? "whole cache " : "line by line", errors,
               (int)(hw_ns / 1000), (int)(dma_ns / 1000), (int)((hw_ns - dma_ns) / 1000),
               (int)(x100 / 100), (int)(x100 % 100));
}

static void run(int n)
{
    make_input(n);
    Xil_DCacheFlushRange((INTPTR)input, (uint32_t)n * 4);   // same start as before

    uint64_t start = now();
    fir_sw(input, sw_out, n);
    uint64_t sw_ns = to_ns(now() - start);

    xil_printf("n = %d, ARM = %d us\r\n", n, (int)(sw_ns / 1000));
    run_hw(n, 0, sw_ns);
    run_hw(n, 1, sw_ns);
}

int main(void)
{
    static const int sizes[] = {100, 1000, 10000, 100000, MAX_N};

    xil_printf("\r\n==== Zynq FIR accelerator ====\r\n");
    cpu_hz = read_cpu_hz();
    if (cpu_hz == 0) {
        xil_printf("FAIL: CPU clock\r\n");
        return -1;
    }
    xil_printf("ARM %d MHz, FPGA 100 MHz\r\n", (int)(cpu_hz / 1000000));
    Xil_Out32(GT_CTRL, Xil_In32(GT_CTRL) | 1);        // timer on

    if (write_coef() != 0) {
        xil_printf("FAIL: coefficients\r\n");
        return -1;
    }
    xil_printf("PASS  8 coefficients written and read back\r\n");

    if (dma_reset() != 0) {
        xil_printf("FAIL: DMA reset\r\n");
        return -1;
    }

    for (unsigned i = 0; i < sizeof(sizes) / sizeof(sizes[0]); i++)
        run(sizes[i]);

    xil_printf("==== done ====\r\n");
    return 0;
}
