#include "shared.h"

void call8(int n)
{
	try {
		take8(Id<uint8_t>{ (uint8_t)(0x40 + n) }, n);
	} catch (int e) {
		printf("8: caught %d\n", e);
	}
}
