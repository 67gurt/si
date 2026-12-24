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
#endif
