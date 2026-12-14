// SPDX-License-Identifier: GPL-2.0-only
// Bootloader token parser shared with the host test. See boot/NOTICE.
static int seq_b(const u8 *s, const u8 *lim, const char *lit)
{
	while (*lit) {
		if (s >= lim || *s != (u8)*lit)
			return 0;
		s++;
		lit++;
	}
	return s < lim && *s == 0;
}

static int is_serial_ch(u8 c)
{
	return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
	       (c >= '0' && c <= '9') || c == '_' || c == '-';
}

/*
 * Copy androidboot.serialno=<val> from ABL's FDT (/chosen/bootargs) at fdt_addr
 * into our DTB's pre-padded serial slot (SERIAL_OFF, SERIAL_MAX).
 * Keeps the compiled-in fallback ("1234567") if ABL's FDT or token is absent/invalid.
 */
static u32 patch_serial(u8 *dtb, u64 fdt_addr)
{
#if defined(SERIAL_OFF) && defined(SERIAL_MAX) && (SERIAL_MAX > 0)
	if ((u64)SERIAL_OFF + (u64)SERIAL_MAX > DSZ)
		return 0;
	if (!sane(fdt_addr) || fdt_addr > 0x1ff000000UL)
		return 0;
	const u8 *d = (const u8 *)fdt_addr;
	if (be32(d) != 0xd00dfeedu)
		return 0;
	u32 total = be32(d + 4);
	u32 so = be32(d + 8);
	u32 ss = be32(d + 12);
	u32 ver = be32(d + 20);
	u32 szs = be32(d + 32);
	u32 szdt = be32(d + 36);
	if (total < 40u || total > 0x400000u || ver < 16u)
		return 0;
	if (so < 40u || so >= total || (so & 3u))
		return 0;
	if (ss < 40u || ss >= total)
		return 0;
	u32 struct_end = (ver >= 17u && szdt && szdt <= total - so) ? (so + szdt) : total;
	u32 strs_end = (szs && szs <= total - ss) ? (ss + szs) : total;
	const u8 *p = d + so;
	const u8 *end = d + struct_end;
	const u8 *strs = d + ss;
	const u8 *slim = d + strs_end;
	int depth = 0;
	int in_chosen = 0;

	while (p + 4 <= end) {
		u32 t = be32(p);
		p += 4;
		if (t == 1u) {
			const u8 *name = p;
			while (p < end && *p)
				p++;
			if (p >= end)
				return 0;
			u32 nlen = (u32)(p - name);
			u32 adv = (nlen + 1u + 3u) & ~3u;
			if (adv < nlen + 1u || adv > (u32)(end - name))
				return 0;
			p = name + adv;
			depth++;
			if (depth == 2)
				in_chosen = seq_b(name, name + nlen + 1u, "chosen");
		} else if (t == 2u) {
			if (depth == 2)
				in_chosen = 0;
			if (depth <= 0)
				return 0;
			depth--;
		} else if (t == 3u) {
			if ((u32)(end - p) < 8u)
				return 0;
			u32 len = be32(p);
			u32 no = be32(p + 4);
			p += 8;
			u32 alen = (len + 3u) & ~3u;
			if (alen < len || alen > (u32)(end - p))
				return 0;
			const u8 *val = p;
			p += alen;
			if (depth != 2 || !in_chosen)
				continue;
			if (no >= strs_end - ss)
				continue;
			if (!seq_b(strs + no, slim, "bootargs"))
				continue;
			static const char key[] = "androidboot.serialno=";
			const u32 klen = 21u;
			const u8 *found = 0;
			u32 found_len = 0;
			u32 maxl = SERIAL_MAX < 24u ? SERIAL_MAX : 24u;
			for (u32 i = 0; i + klen < len; i++) {
				if (i > 0 && val[i - 1] != ' ' && val[i - 1] != '\t' && val[i - 1] != 0)
					continue;
				u32 j = 0;
				while (j < klen && val[i + j] == (u8)key[j])
					j++;
				if (j != klen)
					continue;
				u32 vs = i + klen;
				u32 ve = vs;
				while (ve < len && val[ve] != ' ' && val[ve] != '\t' &&
				       val[ve] != 0 && val[ve] != '\r' && val[ve] != '\n')
					ve++;
				u32 vlen = ve - vs;
				if (vlen < 4u || vlen > maxl)
					continue;
				int ok = 1;
				for (u32 k = 0; k < vlen; k++)
					if (!is_serial_ch(val[vs + k])) {
						ok = 0;
						break;
					}
				if (ok) {
					found = val + vs;
					found_len = vlen;
				}
			}
			if (found) {
				for (u32 k = 0; k < found_len; k++)
					dtb[SERIAL_OFF + k] = found[k];
				for (u32 k = found_len; k < SERIAL_MAX; k++)
					dtb[SERIAL_OFF + k] = ' ';
				tr("stub: serialno patched from ABL\n");
				return found_len;
			}
			return 0;
		} else if (t == 4u) {
			/* FDT_NOP */
		} else {
			break;
		}
	}
#else
	(void)dtb;
	(void)fdt_addr;
#endif
	return 0;
}

#if DERIVE_RADIO
#include "radio.h"

static void patch_identity(u8 *board, u64 fdt_addr)
{
	u32 serial_len = patch_serial(board, fdt_addr);
	if (serial_len)
		patch_radio(board, serial_len);
}
#endif
