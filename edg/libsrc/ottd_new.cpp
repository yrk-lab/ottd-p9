// libc++'s src/new_helpers.cpp
#include <cstdlib>
#include <new>

namespace std {

const nothrow_t nothrow{};

void __throw_bad_alloc() {
  throw bad_alloc();
}

} // namespace std
