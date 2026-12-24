import os, re, sys

src = sys.argv[1]
roots = [os.path.join(src, r) for r in ('Base/include', 'App/include', 'Log/include', 'Rendering/RbxG3D/include',
         'Rendering/GfxCore/include', 'Rendering/g3d/include', 'Rendering/GfxCore')]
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
