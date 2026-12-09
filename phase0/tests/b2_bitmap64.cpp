// A pool's free-slot search, as OpenTTD's Pool does it (core/pool_func.hpp):
// a bitmap of 64-bit words, the first word with a free bit, the bit by
// counting trailing zeros.  On 386 every step is 64-bit arithmetic in
// 32-bit registers.
#include <bit>
#include <cstdint>
#include <cstdio>
#include <iterator>
#include <vector>

struct Pool {
	static constexpr size_t BITS = 64;
	std::vector<uint64_t> used;
	std::vector<int *> data;
	size_t first_free = 0, first_unused = 0, items = 0;

	size_t FindFirstFree()
	{
		for (auto it = std::next(std::begin(used), first_free / BITS); it != std::end(used); ++it) {
			uint64_t available = ~(*it);
			if (available == 0) continue;
			return std::distance(std::begin(used), it) * BITS + std::countr_zero(available);
		}
		size_t n = first_unused;
		data.resize((n + 64) & ~(size_t)63);
		used.resize(data.size() / BITS);
		return n;
	}

	size_t Get()
	{
		size_t i = FindFirstFree();
		first_free = i + 1;
		if (i >= first_unused) first_unused = i + 1;
		used[i / BITS] |= uint64_t(1) << (i % BITS);
		data[i] = new int((int)i);
		items++;
		return i;
	}

	void Free(size_t i)
	{
		delete data[i];
		data[i] = nullptr;
		used[i / BITS] &= ~(uint64_t(1) << (i % BITS));
		if (i < first_free) first_free = i;
		items--;
	}
};

int main()
{
	Pool p;
	size_t bad = 0;
	for (size_t i = 0; i < 300; i++)
		bad += p.Get() != i;
	printf("first 300: %zu out of place, size %zu, words %zu\n", bad, p.data.size(), p.used.size());
	for (size_t i = 3; i < 300; i += 7)
		p.Free(i);
	size_t again = p.Get();
	printf("after frees: %zu items, next %zu\n", p.items, again);
	unsigned h = 0;
	for (int k = 0; k < 64; k++)
		h = h * 31 + (unsigned)std::countr_zero(uint64_t(1) << k) + (unsigned)std::popcount(~(uint64_t(0)) >> k);
	printf("bits %u\n", h);
	return 0;
}
