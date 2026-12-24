import os, re, sys

src = sys.argv[1]
roots = [os.path.join(src, r) for r in ('Base/include', 'App/include', 'Log/include', 'Rendering/GfxCore',
         'App.BulletPhysics', 'ClientShared', 'Network', 'Network/raknet/Source', 'App/Lua-5.1.4/src',
         'CSG/sgCore', 'CSG/sgCore/Core', 'CSG/sgCore/Core/APLICAT/Delone', 'ThirdParty/libwebm', 'ThirdParty', 'ThirdParty/opus/include', 'App/include/v8datamodel', 'App/include/v8xml', 'App/include/v8world', 'App/include/lua',
         'Rendering/g3d/ijg', 'ThirdParty/libvpx', 'Rendering/GfxCore/include/GfxCore', 'Win',
         'App.BulletPhysics/BulletCollision/NarrowPhaseCollision', 'Rendering/g3d/include/png', 'ClientBase',
         'App.BulletPhysics/BulletCollision/Gimpact', 'fmod/include', 'CSG/sgCore', 'CSG/sgCore/Core', 'CSG/sgCore/Core/APLICAT/Delone', 'ThirdParty/libwebm', 'ThirdParty', 'ThirdParty/opus/include', 'App/include/v8datamodel', 'App/include/v8xml', 'App/include/v8world', 'App/include/lua',
         'Rendering/g3d/ijg', 'ThirdParty/libvpx', 'Rendering/GfxCore/include/GfxCore', 'Win',
         'App.BulletPhysics/BulletCollision/NarrowPhaseCollision', 'Network/include/network')]
for top in ('Rendering', 'Network', 'CSG', 'ClientBase', 'App', 'ThirdParty'):
    for base, dirs, _ in os.walk(os.path.join(src, top)):
        if 'include' in dirs:
            roots.append(os.path.join(base, 'include'))
with open('includes.txt', 'w') as out:
    out.writelines('-I%s\n' % os.path.abspath(r) for r in roots if os.path.isdir(r))
known = {}
for root in roots:
    for base, _, names in os.walk(root):
        for name in names:
            path = os.path.abspath(os.path.join(base, name))
            known.setdefault(os.path.relpath(path, os.path.abspath(root)).lower(), path)

pattern = re.compile(rb'^\s*#\s*include\s*["<]([^">]+)[">]', re.M)
for base, _, names in os.walk(src):
    for name in names:
        if not name.lower().endswith(('.h', '.hpp', '.cpp', '.inl')):
            continue
        with open(os.path.join(base, name), 'rb') as handle:
            for found in pattern.findall(handle.read()):
                wanted = found.decode('latin-1').replace('\\', '/')
                wanted = re.sub('/+', '/', wanted)
                real = known.get(wanted.lower())
                if not real or '..' in wanted or any(os.path.isfile(os.path.join(r, wanted)) for r in roots):
                    continue
                link = os.path.join('shim', wanted)
                os.makedirs(os.path.dirname(link), exist_ok=True)
                if not os.path.lexists(link):
                    os.symlink(real, link)
                for sibling in os.listdir(os.path.dirname(real)):
                    other = os.path.join(os.path.dirname(link), sibling)
                    if sibling.lower().endswith('.inl') and not os.path.lexists(other):
                        os.symlink(os.path.join(os.path.dirname(real), sibling), other)
