#pragma once
#ifdef __cplusplus
#include <new>
#include <stdexcept>

namespace std
{
    template <class T, class V> inline void _Construct(T* ptr, const V& value) { new (static_cast<void*>(ptr)) T(value); }
    template <class T> inline void _Destroy(T* ptr) { ptr->~T(); }
}

template <class C, class S, class V> inline void rbxSet(C* object, S set, const V& value) { (object->*set)(value); }
template <class C, class V> inline void rbxSet(C*, long, const V&) { throw std::runtime_error("can't set value"); }

template <class V, class C, class G> inline V rbxGet(C* object, G get) { return (object->*get)(); }
template <class V, class C> inline V rbxGet(C*, long) { throw std::runtime_error("can't get value"); }

#ifdef __ANDROID__
#define WINAPI_FAMILY_PARTITION(partition) 0
#define MAX_PATH 4096
inline long InterlockedCompareExchange(volatile long* target, long value, long expected) { return __sync_val_compare_and_swap(target, expected, value); }
inline long InterlockedExchange(volatile long* target, long value) { return __sync_lock_test_and_set(target, value); }
inline unsigned int _rotl(unsigned int value, int shift) { return (value << (shift & 31)) | (value >> ((32 - shift) & 31)); }
inline unsigned int _byteswap_ulong(unsigned int value) { return __builtin_bswap32(value); }
#endif
#endif
