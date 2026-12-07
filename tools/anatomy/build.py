"""BodyParts3D-STLs -> kompaktes Anatomie-Modell für die App (Anatomy.bin, zlib/raw deflate).
Format (little endian): 'ANAT' u16 version u16 groupCount, je Gruppe:
  u8 nameLen, name, u32 vertexCount, u32 triangleCount, f32[3*v] Position (Meter, y oben, +z vorne),
  i8[4*v] Normale (x,y,z,0 *127), u16|u32 Indizes (u16 wenn v < 65536)."""
import sys, glob, struct, zlib, collections, numpy as np, trimesh, fast_simplification
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from classify import classify, norm

HIDDEN = ['rotator','interspinales','intertransversari','levatores costarum','innermost intercostal','internal intercostal',
  'transversus thoracis','longus colli','longus capitis','rectus capitis','obliquus capitis','pterygoid','transversus abdominis',
  'internal oblique','gemellus','obturator','quadratus femoris','piriformis','gluteus minimus','vastus intermedius',
  'pectoralis minor','subclavius','iliacus','psoas','tibialis posterior','flexor digitorum profundus','pronator quadratus',
  'supinator','multifidus','semispinalis','spinalis cervicis','longissimus capitis','longissimus cervicis','iliocostalis cervicis',
  'serratus posterior','quadratus lumborum','subscapularis','coracobrachialis','adductor brevis','adductor minimus','brachialis',
  'popliteus','flexor hallucis longus','flexor digitorum longus','plantar interosseous','lumbrical','flexor accessorius',
  'deep head','deep part of masseter','geniohyoid','mylohyoid','stylohyoid','thyrohyoid','sternothyroid','digastric','intervertebral disk',
  'intermediate tendon','calcaneal tendon']
DENSITY = {'muscle': 0.018, 'bone': 0.010}  # Dreiecke pro mm² Oberfläche
MINF = 60

stl_dir, names_file, out = sys.argv[1], sys.argv[2], sys.argv[3]
names = {l.split('\t')[0]: l.rstrip('\n').split('\t')[1] for l in open(names_file)}
groups = collections.defaultdict(list)
stats = collections.Counter()
for f in sorted(glob.glob(f'{stl_dir}/*.stl')):
    pid = f.split('/')[-1][:-4]; name = names[pid]; c = classify(name)
    if c in (None, '?'): continue
    n = norm(name)
    if c != 'bone' and c != 'skin' and any(k in n for k in HIDDEN) and c not in ('lowerBack',): continue
    if c == 'lowerBack' and any(k in n for k in ['multifidus','rotator','quadratus lumborum','semispinalis']): continue
    m = trimesh.load(f, process=True)
    m.merge_vertices()
    kind = 'skin' if c == 'skin' else 'bone' if c == 'bone' else 'muscle'
    target = 26000 if kind == 'skin' else max(MINF, int(m.area * DENSITY[kind]))
    if len(m.faces) > target:
        v, fa = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), 1 - target / len(m.faces))
        m = trimesh.Trimesh(v, fa, process=True)
    groups[c].append(m); stats[c] += len(m.faces)

def pack(c, meshes):
    m = trimesh.util.concatenate(meshes)
    m.merge_vertices(merge_tex=True, merge_norm=True)
    v = m.vertices / 1000.0
    v = np.stack([v[:, 0], v[:, 2] - 0.82, -v[:, 1] + 0.10], axis=1).astype('<f4')
    fa = m.faces  # (x, z, -y) ist eine Drehung, keine Spiegelung -> Wicklung bleibt
    mm = trimesh.Trimesh(v, fa, process=False)
    nrm = np.clip(np.round(mm.vertex_normals * 127), -127, 127).astype('i1')
    nrm = np.concatenate([nrm, np.zeros((len(nrm), 1), 'i1')], axis=1)
    idx = fa.astype('<u2' if len(v) < 65536 else '<u4')
    nb = c.encode()
    return struct.pack('<B', len(nb)) + nb + struct.pack('<II', len(v), len(fa)) + v.tobytes() + nrm.tobytes() + idx.tobytes()

order = ['skin', 'bone', 'muscle'] + [k for k in groups if k not in ('skin', 'bone', 'muscle')]
body = b''.join(pack(c, groups[c]) for c in order if c in groups)
raw = b'ANAT' + struct.pack('<HH', 1, sum(1 for c in order if c in groups)) + body
co = zlib.compressobj(9, zlib.DEFLATED, -15)
data = co.compress(raw) + co.flush()
open(out, 'wb').write(data)
for k, v in stats.most_common(): print(f'{k:12s} {v:7d}')
print('Dreiecke', sum(stats.values()), 'roh', len(raw) // 1024, 'KB, gepackt', len(data) // 1024, 'KB')
