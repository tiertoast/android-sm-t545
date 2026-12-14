// SPDX-License-Identifier: GPL-2.0-only
// VM host adapter for the freestanding stage-1 parser and patcher.
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>

typedef unsigned char u8;
typedef unsigned int u32;
typedef unsigned long u64;
#include "groups.h"
#define DSZ (1 << 20)
static int sane(u64 a) { return a >= 0x80000000UL && a < 0x200000000UL; }
static u32 be32(const u8 *p) { return (u32)p[0] << 24 | (u32)p[1] << 16 | (u32)p[2] << 8 | p[3]; }
static void tr(const char *s) { fputs(s, stderr); }
#include "serial.h"

int main(void)
{
	static u8 board[DSZ];
	FILE *file = fopen("board.dtb", "rb");
	assert(file);
	size_t n = fread(board, 1, DSZ, file);
	assert(n && n < DSZ);
	fclose(file);
	// ABL addresses must fall within the tablet's RAM range.
	void *fdt = mmap((void *)0x90000000UL, DSZ, PROT_READ | PROT_WRITE,
			 MAP_ANONYMOUS | MAP_PRIVATE | MAP_FIXED_NOREPLACE, -1, 0);
	assert(fdt != MAP_FAILED && sane((u64)fdt));
	assert(fread(fdt, 1, DSZ, stdin) >= 40);
#if DERIVE_RADIO
	u8 hash[32] = {0}, out[6];
	memset(hash + 6, 0xff, 6);
	hash[12] = 1;
	store_bt(out, hash);
	assert(!memcmp(out, (u8[]){0, 0, 0, 0, 0, 1}, 6));
	patch_identity(board, (u64)fdt);
#else
	patch_serial(board, (u64)fdt);
#endif
	assert(fwrite(board, 1, n, stdout) == n);
	return 0;
}
