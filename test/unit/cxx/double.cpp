// Doubles rounded as doubles: + - * / bit for bit.  386 Plan 9 runs the x87
// in double precision (amd64 uses SSE); in extended precision, as Linux
// starts a process (goken's), intermediate results round otherwise and
// map generation (tgp.cpp) makes another map.  cabi.h's p9archinit.
#include <cstdint>
#include <cstdio>
#include <cstring>

static uint64_t bits(double d)
{
	uint64_t u;
	memcpy(&u, &d, sizeof u);
	return u;
}

int main()
{
	uint64_t h[4] = {};
	const char *names[4] = { "mul-add", "div", "sum", "poly" };
	double sum = 0, p = 1;
	for (int i = 1; i <= 2000; i++) {
		volatile double x = i * 0.0137 - 9.5;
		volatile double y = i * 0.0021 + 0.25;
		sum += x / y;
		p = p * 0.999 + x * y * 1e-3;
		double r[4] = { x * y + 0.1 / y, (x + 1e-9) / (y * 3.0), sum, p };
		for (int k = 0; k < 4; k++)
			h[k] = h[k] * 1000003 + bits(r[k]);
	}
	for (int k = 0; k < 4; k++)
		printf("%s %016llx\n", names[k], (unsigned long long)h[k]);
	return 0;
}
