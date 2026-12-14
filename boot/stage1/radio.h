// SPDX-License-Identifier: GPL-2.0-only
// One SHA-256 block suffices for domain, NUL and the validated ABL token.
_Static_assert(sizeof("t545-wifi-v1") + SERIAL_MAX <= 55, "SHA-256 input too long");
_Static_assert(BDADDR_OFF && BDADDR_OFF + 6 <= DSZ, "invalid Bluetooth slot");
_Static_assert(WMAC_OFF && WMAC_OFF + 6 <= DSZ, "invalid Wi-Fi slot");

static u32 ror32(u32 x, unsigned n)
{
	return (x >> n) | (x << (32 - n));
}

static void radio_hash(const char *domain, const u8 *serial, u32 len, u8 digest[32])
{
	static const u32 k[64] = {
		0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
		0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
		0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
		0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
		0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
		0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
		0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
		0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
		0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
		0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
		0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
		0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
		0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
		0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
		0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
		0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
	};
	static const u32 iv[8] = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	};
	u8 block[64];
	u32 w[64], n = 0;
	while (*domain)
		block[n++] = *domain++;
	block[n++] = 0;
	for (u32 i = 0; i < len; i++)
		block[n++] = serial[i];
	u32 bits = n * 8;
	block[n++] = 0x80;
	while (n < 62)
		block[n++] = 0;
	block[62] = bits >> 8;
	block[63] = bits;

	for (u32 i = 0; i < 16; i++)
		w[i] = be32(block + 4 * i);
	for (u32 i = 16; i < 64; i++) {
		u32 x = w[i - 15], y = w[i - 2];
		u32 s0 = ror32(x, 7) ^ ror32(x, 18) ^ (x >> 3);
		u32 s1 = ror32(y, 17) ^ ror32(y, 19) ^ (y >> 10);
		w[i] = w[i - 16] + s0 + w[i - 7] + s1;
	}

	u32 a = iv[0], b = iv[1], c = iv[2], d = iv[3];
	u32 e = iv[4], f = iv[5], g = iv[6], h = iv[7];
	for (u32 i = 0; i < 64; i++) {
		u32 s1 = ror32(e, 6) ^ ror32(e, 11) ^ ror32(e, 25);
		u32 t1 = h + s1 + ((e & f) ^ (~e & g)) + k[i] + w[i];
		u32 s0 = ror32(a, 2) ^ ror32(a, 13) ^ ror32(a, 22);
		u32 t2 = s0 + ((a & b) ^ (a & c) ^ (b & c));
		h = g; g = f; f = e; e = d + t1;
		d = c; c = b; b = a; a = t1 + t2;
	}
	u32 state[] = {a, b, c, d, e, f, g, h};
	for (u32 i = 0; i < 8; i++) {
		u32 v = state[i] + iv[i];
		for (u32 j = 0; j < 4; j++)
			digest[4 * i + j] = v >> (24 - 8 * j);
	}
}

static void store_bt(u8 *out, const u8 digest[32])
{
	for (u32 pos = 0; pos + 6 <= 32; pos += 6) {
		u8 any = 0, all = 0xff;
		for (u32 i = 0; i < 6; i++) {
			any |= digest[pos + i];
			all &= digest[pos + i];
		}
		if (any && all != 0xff) {
			for (u32 i = 0; i < 6; i++)
				out[5 - i] = digest[pos + i];
			return;
		}
	}
}

static void patch_radio(u8 *dtb, u32 len)
{
	u8 digest[32];
	radio_hash("t545-bt-v1", dtb + SERIAL_OFF, len, digest);
	store_bt(dtb + BDADDR_OFF, digest);
	radio_hash("t545-wifi-v1", dtb + SERIAL_OFF, len, digest);
	digest[0] = (digest[0] & 0xfc) | 2;
	for (u32 i = 0; i < 6; i++)
		dtb[WMAC_OFF + i] = digest[i];
	tr("stub: bt/wifi address derived\n");
}
