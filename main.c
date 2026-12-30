#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xil_types.h"

/* Stack AXI base address */
#define STACK_BASE      0x44A00000U

/* Register offsets */
#define REG_CTRL        0x00U
#define REG_DIN         0x04U
#define REG_DOUT        0x08U
#define REG_STATUS      0x0CU
#define REG_COUNT       0x10U
#define REG_DEPTH       0x14U

/* Control bits */
#define CMD_PUSH        0x01U
#define CMD_POP         0x02U
#define CMD_CLR_ERR     0x04U

/* Status bits */
#define ST_EMPTY        0x01U
#define ST_FULL         0x02U
#define ST_OVERFLOW     0x04U
#define ST_UNDERFLOW    0x08U
#define ST_DOUT_VALID   0x10U

/* Debug variables */
volatile u32 g_step = 0;
volatile u32 g_errors = 0;
volatile u32 g_first_bad = 0;
volatile u32 g_last_read = 0;

/* Write register */
static void stack_write(u32 offset, u32 value)
{
    Xil_Out32(STACK_BASE + offset, value);
}

/* Read register */
static u32 stack_read(u32 offset)
{
    return Xil_In32(STACK_BASE + offset);
}

/* Push one element */
static void stack_push(u8 data)
{
    stack_write(REG_DIN, data);
    stack_write(REG_CTRL, CMD_PUSH);
}

/* Pop one element */
static u8 stack_pop(void)
{
    stack_write(REG_CTRL, CMD_POP);
    return (u8)(stack_read(REG_DOUT) & 0xFFU);
}

/* Clear error flags */
static void stack_clear_error(void)
{
    stack_write(REG_CTRL, CMD_CLR_ERR);
}

/* Get stack count */
static u32 stack_count(void)
{
    return stack_read(REG_COUNT);
}

/* Get stack status */
static u32 stack_status(void)
{
    return stack_read(REG_STATUS);
}

/* Check test result */
static void check(const char *name,
                  u32 actual,
                  u32 expected)
{
    g_step++;
    g_last_read = actual;

    if (actual == expected)
    {
        xil_printf("[%d] %s: PASS\r\n",
                   g_step, name);
    }
    else
    {
        g_errors++;

        if (g_first_bad == 0)
        {
            g_first_bad = g_step;
        }

        xil_printf(
            "[%d] %s: FAIL, ACT=%d EXP=%d\r\n",
            g_step, name, actual, expected
        );
    }
}

int main(void)
{
    int i;
    u32 status;
    u8 data;

    xil_printf("\r\n");
    xil_printf("================================\r\n");
    xil_printf(" HARDWARE STACK 64 ELEMENTS\r\n");
    xil_printf(" BASE ADDRESS: 0x%08x\r\n",
               STACK_BASE);
    xil_printf("================================\r\n");

    /* Prepare stack */
    for (i = 0; i < 64; i++)
    {
        if (stack_status() & ST_EMPTY)
        {
            break;
        }

        stack_pop();
    }

    stack_clear_error();

    /* =================================
       TEST 1: INITIAL STATE
       ================================= */

    xil_printf("\r\nTEST 1: INITIAL STATE\r\n");

    check("DEPTH", stack_read(REG_DEPTH), 64);
    check("COUNT", stack_count(), 0);

    status = stack_status();

    check("EMPTY", !!(status & ST_EMPTY), 1);
    check("FULL", !!(status & ST_FULL), 0);
    check("OVERFLOW", !!(status & ST_OVERFLOW), 0);
    check("UNDERFLOW", !!(status & ST_UNDERFLOW), 0);

    /* =================================
       TEST 2: PUSH
       ================================= */

    xil_printf("\r\nTEST 2: PUSH\r\n");

    stack_push(0x11);
    check("PUSH 0x11 COUNT", stack_count(), 1);

    stack_push(0x22);
    check("PUSH 0x22 COUNT", stack_count(), 2);

    stack_push(0x33);
    check("PUSH 0x33 COUNT", stack_count(), 3);

    check("EMPTY AFTER PUSH",
          !!(stack_status() & ST_EMPTY), 0);

    /* =================================
       TEST 3: POP AND LIFO
       ================================= */

    xil_printf("\r\nTEST 3: POP AND LIFO\r\n");

    data = stack_pop();
    check("POP FIRST", data, 0x33);

    check("DOUT VALID",
          !!(stack_status() & ST_DOUT_VALID), 1);

    check("COUNT", stack_count(), 2);

    data = stack_pop();
    check("POP SECOND", data, 0x22);
    check("COUNT", stack_count(), 1);

    data = stack_pop();
    check("POP THIRD", data, 0x11);
    check("COUNT", stack_count(), 0);

    check("EMPTY",
          !!(stack_status() & ST_EMPTY), 1);

    /* =================================
       TEST 4: UNDERFLOW
       ================================= */

    xil_printf("\r\nTEST 4: UNDERFLOW\r\n");

    stack_pop();

    check("UNDERFLOW FLAG",
          !!(stack_status() & ST_UNDERFLOW), 1);

    check("COUNT AFTER UNDERFLOW",
          stack_count(), 0);

    check("INVALID POP",
          !!(stack_status() & ST_DOUT_VALID), 0);

    /* =================================
       TEST 5: CLEAR UNDERFLOW
       ================================= */

    xil_printf("\r\nTEST 5: CLEAR UNDERFLOW\r\n");

    stack_clear_error();

    check("CLEAR UNDERFLOW",
          !!(stack_status() & ST_UNDERFLOW), 0);

    /* =================================
       TEST 6: FILL 64 ELEMENTS
       ================================= */

    xil_printf("\r\nTEST 6: FILL STACK\r\n");

    for (i = 0; i < 64; i++)
    {
        stack_push((u8)i);

        check("PUSH COUNT",
              stack_count(), (u32)(i + 1));
    }

    check("COUNT FULL", stack_count(), 64);

    check("FULL FLAG",
          !!(stack_status() & ST_FULL), 1);

    check("EMPTY FLAG",
          !!(stack_status() & ST_EMPTY), 0);

    /* =================================
       TEST 7: OVERFLOW
       ================================= */

    xil_printf("\r\nTEST 7: OVERFLOW\r\n");

    stack_push(0xAA);

    check("OVERFLOW FLAG",
          !!(stack_status() & ST_OVERFLOW), 1);

    check("COUNT AFTER OVERFLOW",
          stack_count(), 64);

    check("FULL AFTER OVERFLOW",
          !!(stack_status() & ST_FULL), 1);

    /* =================================
       TEST 8: CLEAR OVERFLOW
       ================================= */

    xil_printf("\r\nTEST 8: CLEAR OVERFLOW\r\n");

    stack_clear_error();

    check("CLEAR OVERFLOW",
          !!(stack_status() & ST_OVERFLOW), 0);

    /* =================================
       TEST 9: POP ALL 64 ELEMENTS
       ================================= */

    xil_printf("\r\nTEST 9: POP ALL ELEMENTS\r\n");

    for (i = 63; i >= 0; i--)
    {
        data = stack_pop();

        check("LIFO DATA", data, (u32)i);

        check("POP COUNT",
              stack_count(), (u32)i);
    }

    /* =================================
       TEST 10: FINAL STATE
       ================================= */

    xil_printf("\r\nTEST 10: FINAL STATE\r\n");

    status = stack_status();

    check("FINAL COUNT", stack_count(), 0);
    check("FINAL EMPTY", !!(status & ST_EMPTY), 1);
    check("FINAL FULL", !!(status & ST_FULL), 0);
    check("FINAL OVERFLOW", !!(status & ST_OVERFLOW), 0);
    check("FINAL UNDERFLOW", !!(status & ST_UNDERFLOW), 0);

    /* =================================
       FINAL RESULT
       ================================= */

    xil_printf("\r\n");
    xil_printf("================================\r\n");
    xil_printf(" TOTAL CHECKS: %d\r\n", g_step);
    xil_printf(" TOTAL ERRORS: %d\r\n", g_errors);

    if (g_errors == 0)
    {
        xil_printf(" KET QUA: TAT CA TEST DEU PASS\r\n");
    }
    else
    {
        xil_printf(" KET QUA: %d LOI\r\n", g_errors);
        xil_printf(" FIRST BAD STEP: %d\r\n", g_first_bad);
    }

    xil_printf("================================\r\n");

    while (1)
    {
        /* Keep running for debugging */
    }

    return 0;
}
