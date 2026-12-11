/* t3: structs of the same IR name but different layouts, passed by value
 * through an exception wrapper (an invoke) in different units.  clang names
 * Id<uint8_t> and Id<uint16_t> alike (%struct.Id), each in its own unit; on
 * 386 every struct argument is byval, and the wrappers are merged by name
 * (../../../tr/mergeinvoke.py), so their names must say the layout. */
#include <cstdint>
#include <cstdio>

template <class T> struct Id {
	T v;
};

void take8(Id<uint8_t> id, int n);	/* main.cpp; throws for n < 0 */
void take16(Id<uint16_t> id, int n);
void call8(int n);			/* a.cpp */
void call16(int n);			/* b.cpp */
