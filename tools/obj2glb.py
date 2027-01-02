#!/usr/bin/env python3
"""obj2glb — محوّل OBJ+MTL إلى GLB بمكتبة Python القياسية فقط.
٢٩-١٢: محتاجينه لتحويل باكد Quaternius (OBJ/FBX) لـGLB من غير Blender
(البلندر على البوكس ده مش بيقوم: libblender_cpu_check.so).
بيدعم: v · vn · vt · f · usemtl · map_Kd. بيصدّر primitive لكل مادة.
"""
import json, os, struct, sys


def parse_mtl(path):
    out = {}
    cur = None
    if not os.path.exists(path):
        return out
    for line in open(path, encoding='utf-8', errors='ignore'):
        p = line.split()
        if not p:
            continue
        if p[0] == 'newmtl':
            cur = p[1]
            out[cur] = {'kd': [1.0, 1.0, 1.0], 'map': None}
        elif cur and p[0] == 'Kd' and len(p) >= 4:
            out[cur]['kd'] = [float(p[1]), float(p[2]), float(p[3])]
        elif cur and p[0] == 'map_Kd' and len(p) >= 2:
            out[cur]['map'] = p[-1].replace('\\', '/').split('/')[-1]
    return out


def parse_obj(path):
    vs, vns, vts = [], [], []
    groups = {}          # material -> list of (vi, ti, ni) triangles
    cur = '__none__'
    for line in open(path, encoding='utf-8', errors='ignore'):
        p = line.split()
        if not p:
            continue
        t = p[0]
        if t == 'v':
            vs.append((float(p[1]), float(p[2]), float(p[3])))
        elif t == 'vn':
            vns.append((float(p[1]), float(p[2]), float(p[3])))
        elif t == 'vt':
            vts.append((float(p[1]), float(p[2])))
        elif t == 'usemtl':
            cur = p[1] if len(p) > 1 else '__none__'
            groups.setdefault(cur, [])
        elif t == 'f':
            idx = []
            for tok in p[1:]:
                a = tok.split('/')
                vi = int(a[0]) - 1
                ti = int(a[1]) - 1 if len(a) > 1 and a[1] else -1
                ni = int(a[2]) - 1 if len(a) > 2 and a[2] else -1
                idx.append((vi, ti, ni))
            for k in range(1, len(idx) - 1):
                groups.setdefault(cur, []).append((idx[0], idx[k], idx[k + 1]))
    return vs, vns, vts, groups


def build_glb(obj_path, out_path, tex_dir_name='Textures'):
    base = os.path.splitext(obj_path)[0]
    mtl = parse_mtl(base + '.mtl')
    vs, vns, vts, groups = parse_obj(obj_path)
    bin_parts = []
    offset = 0
    accessors, buffer_views, meshes, materials, textures, images = [], [], [], [], [], []
    prims = []
    img_index = {}
    mat_index = {}

    def add_buf(data, target=None):
        nonlocal offset
        bv = {'buffer': 0, 'byteOffset': offset, 'byteLength': len(data)}
        if target:
            bv['target'] = target
        buffer_views.append(bv)
        bin_parts.append(data)
        pad = (4 - len(data) % 4) % 4
        if pad:
            bin_parts.append(b'\0' * pad)
            offset += pad
        offset += len(data)
        return len(buffer_views) - 1

    for mat_name, tris in groups.items():
        if not tris:
            continue
        pos, nor, uv, ind = [], [], [], []
        remap = {}
        for tri in tris:
            for (vi, ti, ni) in tri:
                key = (vi, ti, ni)
                if key not in remap:
                    remap[key] = len(pos)
                    pos.append(vs[vi])
                    nor.append(vns[ni] if 0 <= ni < len(vns) else (0.0, 1.0, 0.0))
                    uv.append(vts[ti] if 0 <= ti < len(vts) else (0.0, 0.0))
                ind.append(remap[key])
        if not pos:
            continue
        pmin = [min(v[i] for v in pos) for i in range(3)]
        pmax = [max(v[i] for v in pos) for i in range(3)]
        pb = b''.join(struct.pack('<3f', *v) for v in pos)
        nb = b''.join(struct.pack('<3f', *v) for v in nor)
        ub = b''.join(struct.pack('<2f', *v) for v in uv)
        ib = b''.join(struct.pack('<I', i) for i in ind)
        pv = add_buf(pb, 34962)
        nv = add_buf(nb, 34962)
        uv_v = add_buf(ub, 34962)
        iv = add_buf(ib, 34963)
        accessors.append({'bufferView': pv, 'componentType': 5126, 'count': len(pos),
                          'type': 'VEC3', 'min': pmin, 'max': pmax})
        a_pos = len(accessors) - 1
        accessors.append({'bufferView': nv, 'componentType': 5126, 'count': len(nor), 'type': 'VEC3'})
        a_nor = len(accessors) - 1
        accessors.append({'bufferView': uv_v, 'componentType': 5126, 'count': len(uv), 'type': 'VEC2'})
        a_uv = len(accessors) - 1
        accessors.append({'bufferView': iv, 'componentType': 5125, 'count': len(ind), 'type': 'SCALAR'})
        a_ind = len(accessors) - 1
        # مادة
        if mat_name not in mat_index:
            m = mtl.get(mat_name, {'kd': [1, 1, 1], 'map': None})
            pbr = {'baseColorFactor': [m['kd'][0], m['kd'][1], m['kd'][2], 1.0],
                   'metallicFactor': 0.0, 'roughnessFactor': 0.9}
            if m['map']:
                fn = m['map']
                if fn not in img_index:
                    images.append({'uri': tex_dir_name + '/' + fn})
                    textures.append({'source': len(images) - 1, 'sampler': 0})
                    img_index[fn] = len(textures) - 1
                pbr['baseColorTexture'] = {'index': img_index[fn]}
            materials.append({'name': mat_name, 'pbrMetallicRoughness': pbr, 'doubleSided': True})
            mat_index[mat_name] = len(materials) - 1
        prims.append({'attributes': {'POSITION': a_pos, 'NORMAL': a_nor, 'TEXCOORD_0': a_uv},
                      'indices': a_ind, 'material': mat_index[mat_name], 'mode': 4})
    if not prims:
        return None
    meshes.append({'name': os.path.basename(base), 'primitives': prims})
    bin_blob = b''.join(bin_parts)
    gltf = {'asset': {'version': '2.0', 'generator': 'obj2glb (awlami)'},
            'scene': 0, 'scenes': [{'nodes': [0]}],
            'nodes': [{'mesh': 0, 'name': os.path.basename(base)}],
            'meshes': meshes, 'accessors': accessors, 'bufferViews': buffer_views,
            'buffers': [{'byteLength': len(bin_blob)}], 'materials': materials}
    if images:
        gltf['images'] = images
        gltf['textures'] = textures
        gltf['samplers'] = [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}]
    js = json.dumps(gltf, separators=(',', ':')).encode('utf-8')
    js += b' ' * ((4 - len(js) % 4) % 4)
    bin_blob += b'\0' * ((4 - len(bin_blob) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(bin_blob)
    with open(out_path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack('<II', len(bin_blob), 0x004E4942))
        f.write(bin_blob)
    return len(prims), len(accessors)


if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    r = build_glb(src, dst)
    print(('OK ' + dst + ' prims=%d accessors=%d') % r if r else 'FAIL ' + src)
