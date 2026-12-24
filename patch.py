import os, re, sys

src = sys.argv[1]

def patch(path, pattern, replacement, count):
    full = os.path.join(src, path)
    with open(full, 'rb') as handle:
        text = handle.read()
    text, found = re.subn(pattern, replacement, text)
    if found != count:
        sys.exit('patch mismatch in %s: %d' % (path, found))
    with open(full, 'wb') as handle:
        handle.write(text)

patch('CSG/sgCore/sgDefs.h', rb'(SG_CURRENT_PLATFORM\s+)SG_PLATFORM_WINDOWS', rb'\1SG_PLATFORM_IOS', 1)
patch('App/include/reflection/reflection.h', rb'\(c->\*set\)\(value\);', b'rbxSet(c, set, value);', 2)
patch('Network/include/network/RakNetFast.h',
      rb'(?s)(template <>\s*inline void readFastT\(RakNet::BitStream& bitStream, long& result\).*?)(\s*template <>\s*inline void readFastT\(RakNet::BitStream& bitStream, uint32_t& result\))',
      rb'\n#if !defined(__ANDROID__)\n\1\n#endif\n\2', 1)
patch('App/include/reflection/reflection.h', rb'return \(c->\*get\)\(\);', b'return rbxGet<V>(c, get);', 2)
patch('CSG/sgCore/Core/common_hdr.h', rb'typedef\s+int\s+SG_PTR_TO_DIGIT', b'typedef long SG_PTR_TO_DIGIT', 1)
