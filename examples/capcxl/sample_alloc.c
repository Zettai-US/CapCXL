/* SPDX-License-Identifier: MIT */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(void)
{
    size_t n = 8192;
    uint8_t *buf = malloc(n);
    if (!buf)
        return 1;

    memset(buf, 0x5a, n);
    printf("buf=%p first=0x%02x last=0x%02x\n", (void *)buf, buf[0], buf[n - 1]);

    free(buf);
    return 0;
}
