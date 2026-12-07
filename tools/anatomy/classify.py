import re
REGIONS = {
 'chest': ['pectoralis major','pectoralis minor','subclavius'],
 'frontDelts': ['clavicular part of deltoid'],
 'sideDelts': ['acromial part of deltoid'],
 'rearDelts': ['spinal part of deltoid','infraspinatus','teres minor'],
 'biceps': ['biceps brachii','brachialis','coracobrachialis'],
 'triceps': ['triceps brachii','anconeus'],
 'forearms': ['brachioradialis','extensor carpi','flexor carpi','flexor digitorum superficialis','flexor digitorum profundus',
              'palmaris longus','pronator','supinator','flexor pollicis longus','extensor pollicis','abductor pollicis longus',
              'extensor indicis','extensor digiti minimi'],
 'abs': ['rectus abdominis','pyramidalis','transversus abdominis','linea alba'],
 'obliques': ['external oblique','internal oblique','serratus anterior'],
 'traps': ['trapezius','levator scapulae','rhomboid','supraspinatus'],
 'lats': ['latissimus dorsi','teres major'],
 'lowerBack': ['iliocostalis','longissimus thoracis','spinalis thoracis','multifidus','quadratus lumborum','lumbar rotator'],
 'glutes': ['gluteus','tensor fasciae latae','piriformis','gemellus','obturator','quadratus femoris'],
 'quads': ['rectus femoris','vastus','sartorius'],
 'hamstrings': ['biceps femoris','semitendinosus','semimembranosus'],
 'adductors': ['adductor longus','adductor brevis','adductor minimus','adductor magnus','gracilis','pectineus'],
 'calves': ['gastrocnemius','soleus','plantaris','calcaneal tendon'],
}
SPECIAL_EXACT = {'extensor digitorum': 'forearms'}  # Unterarm (am Bein heißt er ...longus/brevis)
BONE = ['bone','vertebra','rib','phalanx','femur','tibia','fibula','humerus','radius','ulna','scapula','clavicle',
        'manubrium','xiphoid','sternum','body of sternum','sacrum','coccyx','patella','mandible','maxilla','scaphoid','lunate',
        'triquetral','pisiform','trapezium','trapezoid','capitate','hamate','metacarpal','metatarsal','talus','calcaneus',
        'cuboid','cuneiform','navicular','costal cartilage','hip bone','atlas','axis','ethmoid','vomer','intervertebral disk',
        'thyroid cartilage','hyoid bone','sesamoid','nasal concha','set of nasal cartilages','ear']
OTHER_MUSCLE = ['muscle','digastric','masseter','temporalis','frontalis','occipitalis','orbicularis','zygomaticus','buccinator',
  'risorius','mentalis','procerus','nasalis','depressor','levator labii','levator anguli','corrugator','platysma','sternocleidomastoid',
  'geniohyoid','mylohyoid','stylohyoid','thyrohyoid','sternohyoid','omohyoid','sternothyroid','scalenus','splenius','semispinalis','longissimus','spinalis cervicis','iliocostalis','longus colli','longus capitis','rectus capitis',
  'obliquus capitis','serratus posterior','levatores costarum','intercostal','tibialis','fibularis','extensor digitorum longus',
  'extensor digitorum brevis','extensor hallucis','flexor digitorum longus','flexor digitorum brevis','flexor hallucis','popliteus',
  'lumbrical','inteross','abductor','adductor hallucis','adductor pollicis','opponens','flexor digiti minimi','flexor pollicis brevis',
  'flexor accessorius','palmaris brevis','iliacus','psoas','pterygoid','epicranius','temporoparietalis','rotator','interspinales',
  'intertransversari','subscapularis','retinaculum','aponeurosis','pronator','flexor retinaculum','quadratus plantae','transversus thoracis']
EXCLUDE = ['papillary','heart','ventric','atri','valve','artery','vein','aorta','vena','gyrus','lobe','brain','cerebr','thalam','nucleus',
  'colliculus','commissure','fornix','pons','medulla','midbrain','tooth','gingiva','hair','eyebrow','eyeball','lung','liver','kidney',
  'spleen','stomach','colon','ileum','jejunum','duodenum','rectum','bladder','ureter','urethra','prostate','testis','penis','epididymis',
  'seminal','pancreas','gallbladder','esophagus','trachea','bronchus','thymus','pituitary','pineal','hypothal','optic','nerve','spinal cord',
  'mammillary','habenula','putamen','pallidus','insula','amygdala','hippocamp','septum pellucidum','lamina terminalis','tuber cinereum',
  'stria','choroid','foramen','fossa','central canal','geniculate','sphincter','coccygeus','iliococcygeus','pubococcygeus','puborectalis',
  'levator ani','taenia','appendix','corpus','glans','diaphragm','interosseous membrane','labial part of mouth','cerebellum','white matter',
  'tendinous arch','internal capsule','corpus callosum','peduncle','precuneus','ligament','caudate','intermediate tendon']
def norm(n):
  n = n.lower().replace(', nsn','')
  n = re.sub(r'\b(left|right)\b ?','',n).replace(' of  ',' of ').strip()
  n = re.sub(r'\s+',' ',n)
  return n
def classify(name):
  n = norm(name)
  if n == 'skin': return 'skin'
  if 'iliotibial' in n: return 'muscle'
  if any(k in n for k in EXCLUDE): return None
  if n in SPECIAL_EXACT: return SPECIAL_EXACT[n]
  for r, keys in REGIONS.items():
    if any(k in n for k in keys):
      if r=='adductors' and ('hallucis' in n or 'pollicis' in n): continue
      if r=='forearms' and n.startswith('extensor pollicis') is False and 'longus' in n and 'digitorum' in n: continue
      return r
  if any(k in n for k in OTHER_MUSCLE): return 'muscle'
  if any(k in n for k in BONE): return 'bone'
  return '?'
if __name__ == '__main__':
  import sys, collections
  rows = [l.rstrip('\n').split('\t') for l in open(sys.argv[1])]
  by = collections.defaultdict(set)
  for i,n in rows: by[classify(n)].add(norm(n))
  for k,v in by.items(): print(f'== {k} ({len(v)}):', '; '.join(sorted(v)) if k not in ('bone',None) else len(v))
