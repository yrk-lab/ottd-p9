#include "shared.h"

void take8(Id<uint8_t> id, int n)
{
	printf("8: %#x\n", (unsigned)id.v);
	if (n < 0)
		throw n;
}

void take16(Id<uint16_t> id, int n)
{
	printf("16: %#x\n", (unsigned)id.v);
	if (n < 0)
		throw n;
}

int main()
{
	/* garbage where a wider argument would read past a narrower one */
	volatile unsigned char junk[64];
	for (int i = 0; i < 64; i++)
		junk[i] = 0xa6;
	(void)junk;
	for (int n = 1; n <= 3; n++) {
		call8(n);
		call16(n);
	}
	call8(-1);
	call16(-2);
	return 0;
}
