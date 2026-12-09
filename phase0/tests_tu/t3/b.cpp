#include "shared.h"

void call16(int n)
{
	try {
		take16(Id<uint16_t>{ (uint16_t)(0x1200 + n) }, n);
	} catch (int e) {
		printf("16: caught %d\n", e);
	}
}
