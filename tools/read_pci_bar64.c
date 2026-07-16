#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    unsigned long long offset;
    unsigned long page_size;
    unsigned long long page_offset;
    unsigned long long map_offset;
    void *mapping;
    volatile uint64_t *address;
    struct stat st;
    char *end;
    int fd;

    if (argc != 3) {
        fprintf(stderr, "usage: %s /sys/bus/pci/devices/BDF/resourceN OFFSET\n", argv[0]);
        return 2;
    }

    errno = 0;
    offset = strtoull(argv[2], &end, 0);
    if (errno || *end != '\0' || (offset & 7)) {
        fprintf(stderr, "invalid 64-bit aligned offset: %s\n", argv[2]);
        return 2;
    }

    fd = open(argv[1], O_RDONLY | O_SYNC);
    if (fd < 0) {
        fprintf(stderr, "open %s: %s\n", argv[1], strerror(errno));
        return 1;
    }
    if (fstat(fd, &st) < 0 || offset + sizeof(*address) > (unsigned long long)st.st_size) {
        fprintf(stderr, "offset 0x%llx is outside %s\n", offset, argv[1]);
        close(fd);
        return 1;
    }

    page_size = (unsigned long)sysconf(_SC_PAGESIZE);
    map_offset = offset & ~((unsigned long long)page_size - 1);
    page_offset = offset - map_offset;
    mapping = mmap(NULL, page_size, PROT_READ, MAP_SHARED, fd, (off_t)map_offset);
    if (mapping == MAP_FAILED) {
        fprintf(stderr, "mmap %s+0x%llx: %s\n", argv[1], offset, strerror(errno));
        close(fd);
        return 1;
    }

    address = (volatile uint64_t *)((char *)mapping + page_offset);
    printf("0x%016" PRIx64 "\n", *address);

    munmap(mapping, page_size);
    close(fd);
    return 0;
}
