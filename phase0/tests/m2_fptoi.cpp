// Float to int truncates, negative values included, also where the int is
// used as unsigned: Plan 9 8c folds that into its float-to-unsigned
// conversion, which rounds to nearest and gives 0 for negative values
// (OpenTTD's tree groves, tree_cmd.cpp, came out otherwise on 386).
// llvm-cbe's -cbe-fptoi-via-i64.
#include <cstdint>
#include <cstdio>

static volatile float fs[8] = { 3.5f, -2.25f, 0.5f, -7.75f, 5.1f, -1.9f, 2.6f, -0.4f };
static volatile double ds[8] = { 1e9, -3.99, 0.999, -1e9, 2.5, -2.5, 7.49, -7.51 };

int main()
{
	uint64_t h = 0;
	for (int i = 0; i < 8; i++) {
		int a = fs[i], b = fs[7 - i];
		uint32_t u = (uint32_t)(a * 64 + b);
		int c = ds[i];
		uint32_t w = c;
		h = h * 1000003 + u;
		printf("%d %d %u %d %u\n", a, b, u, c, w);
	}
	printf("%016llx\n", (unsigned long long)h);
	return 0;
}
