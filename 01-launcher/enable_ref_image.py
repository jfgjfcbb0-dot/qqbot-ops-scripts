#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
为角色「许念安」启用身份参考图一致性
- 指定参考图: photo_reference_images/xun_nianan_ref_01.png
- 打开 enable_photo_reference_image
- 写入 photo_persona_reference_image_path
- 幂等：可重复执行
执行前建议先备份配置。
"""
import json, os, shutil, time, sys

CFG = '/opt/astrbot/data/config/astrbot_plugin_image_companion_config.json'
PLUGIN_DIR = '/opt/astrbot/data/plugin_data/astrbot_plugin_private_companion'
REF_REL = 'photo_reference_images/xun_nianan_ref_01.png'
REF_ABS = os.path.join(PLUGIN_DIR, REF_REL)

def log(m):
    print(m, flush=True)

# 0) 前置检查
if not os.path.isfile(REF_ABS):
    log('[ERR] 参考图不存在: %s' % REF_ABS)
    sys.exit(1)
log('[OK] 参考图存在: %s (%d bytes)' % (REF_ABS, os.path.getsize(REF_ABS)))

# 1) 备份
bak = CFG + '.bak_enable_ref_%s' % time.strftime('%Y%m%d_%H%M%S')
shutil.copy2(CFG, bak)
log('[OK] 已备份配置 -> %s' % bak)

# 2) 读（带 BOM 兼容）
with open(CFG, 'r', encoding='utf-8-sig') as f:
    d = json.load(f)

img = d.setdefault('image', {})
before = {
    'enable_photo_reference_image': img.get('enable_photo_reference_image'),
    'photo_persona_reference_image_path': img.get('photo_persona_reference_image_path'),
}

# 3) 写入
img['enable_photo_reference_image'] = True
img['photo_persona_reference_image_path'] = REF_ABS

# 4) 参考图库/目录登记（若插件用得到）
for key in ('photo_reference_library', 'photo_reference_catalog'):
    if isinstance(img.get(key), list):
        if REF_ABS not in img[key]:
            img[key].append(REF_ABS)

# 5) 写回（不带 BOM）
with open(CFG, 'w', encoding='utf-8') as f:
    json.dump(d, f, ensure_ascii=False, indent=2)

after = {
    'enable_photo_reference_image': img.get('enable_photo_reference_image'),
    'photo_persona_reference_image_path': img.get('photo_persona_reference_image_path'),
}
log('[BEFORE] %s' % before)
log('[AFTER ] %s' % after)

# 6) 回读校验
with open(CFG, 'r', encoding='utf-8-sig') as f:
    chk = json.load(f)
assert chk['image']['enable_photo_reference_image'] is True
assert chk['image']['photo_persona_reference_image_path'] == REF_ABS
log('[DONE] 配置已生效（回读校验通过）')
