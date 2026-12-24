import os, re, sys

src = sys.argv[1]

def patch(path, pattern, replacement, count):
    full = os.path.join(src, path)
    with open(full, 'rb') as handle:
        text = handle.read()
    text, found = re.subn(pattern, replacement, text)
    if count is not None and found != count:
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
patch('Base/rbx/Android/SystemUtil.cpp', rb'#ifdef __arm__', b'#if defined(__arm__) || defined(__aarch64__)', 1)
patch('App/util/NamedMutex.cpp', rb'(?s)(ScopedNamedMutex::ScopedNamedMutex.*)', rb'#ifdef _WIN32\n\1\n#endif\n', 1)
patch('App/util/Profiling.cpp', rb'static bool profilingEnabled = false;', b'#if !defined(_WIN32)\nstatic long markTlsIndex = 0;\n#endif\nstatic bool profilingEnabled = false;', 1)
patch('App/include/v8tree/Instance.h', rb'(inline Instance\* getParentDangerous\(\) const[^\n]*)', rb'public:\n\t\1\nprivate:', 1)
patch('App/include/v8datamodel/PathfindingService.h', rb',\s*std::less<float>\s*,\s*boost::fast_pool_allocator<float[^>]*>', b', std::less<float>', None)
patch('App/v8datamodel/Stats.cpp', rb'(template<>\s*void Item::formatValue\(const unsigned long& value\) \{\s*formatValue\(value, "%d", value\);\s*\})', rb'\n#if !defined(__ANDROID__)\n\1\n#endif\n', 1)
patch('Network/Replicator.RockyItem.cpp', rb'bitStream << correct;', b'bitStream << static_cast<unsigned long long>(correct);', 1)
patch('Network/DirectPhysicsReceiver.cpp', rb'RakNet::Time& partTime', b'auto& partTime', 1)
patch('App/v8datamodel/GuiBuilder.cpp', rb'Network/\.\./\.\./NetworkSettings\.h', b'NetworkSettings.h', 1)
patch('App/v8datamodel/Test.cpp', rb'Network/\.\./\.\./NetworkSettings\.h', b'NetworkSettings.h', 1)
patch('Network/CrashReporter.cpp', rb'\.\./Raknet/Source/EmailSender\.h', b'EmailSender.h', 1)

for base, _, names in os.walk(os.path.join(src, 'CSG')):
    for name in names:
        if name.endswith(('.cpp', '.h')):
            patch(os.path.relpath(os.path.join(base, name), src), rb'\.\./+CORE/+sg\.h', b'../Core/sg.h', None)
patch('CSG/sgCore/ExtendedClasses/3DObject.cpp', rb'"[^"]*BREPTriangulator\.h"', b'"BREPTriangulator.h"', 1)
patch('Network/GameConfigurer.cpp', rb'"\.\./win/sharedlauncher\.h"', b'"SharedLauncher.h"', 1)
patch('ClientBase/ReflectionMetadata.cpp', rb'(GetModuleFileNameW\(NULL, buf, MAX_PATH\);)', rb'\n#ifdef _WIN32\n\1\n#endif\n', 1)
patch('Network/include/network/RakNetFast.h', rb'(\n\s*inline void readVectorFast\(RakNet::BitStream& bitStream, float& x)', rb"""
#if defined(__ANDROID__)
		template <>
		inline void readFastT(RakNet::BitStream& bitStream, unsigned long long& result) {
			ReadFastBytes<0>::readFast<64, uint64_t>(bitStream, reinterpret_cast<uint64_t&>(result));
		}

		template <>
		inline void readFastT(RakNet::BitStream& bitStream, long long& result) {
			ReadFastBytes<0>::readFast<64, uint64_t>(bitStream, reinterpret_cast<uint64_t&>(result));
		}
#endif
\1""", 1)
patch('App/v8datamodel/factoryregistration.cpp', rb'#if defined\(RBX_PLATFORM_DURANGO\) \|\| defined\(RBX_PLATFORM_XBOX360\)', b'#if defined(__ANDROID__) || defined(RBX_PLATFORM_DURANGO) || defined(RBX_PLATFORM_XBOX360)', 2)
patch('App/v8datamodel/Stats.cpp', rb'(\n\s*template<>\s*void Item::formatValue\(const unsigned int& value\))', rb"""
#if defined(__ANDROID__)
		template<>
		void Item::formatValue(const unsigned long long& value) {
			formatValue(double(value), "%llu", value);
		}
#endif
\1""", 1)
patch('Network/Streaming.cpp', rb'(\nRakNet::BitStream& operator << \(RakNet::BitStream& stream, char value\))', rb"""
#if defined(__ANDROID__)
template<>
RakNet::BitStream& operator >> (RakNet::BitStream& stream, unsigned long& value)
{
	unsigned long long wide = 0;
	Network::readFastT( stream, wide );
	value = static_cast<unsigned long>(wide);
	return stream;
}
#endif
\1""", 1)
