#!/usr/bin/env python3
"""Gera a EFI do notebook NHJ-W11H-CE2 (Celeron N4020) a partir da EFI do Unowhy Y13.

    python3 scripts/build-efi.py <debug|release> <dir-OpenCore-1.0.8-{DEBUG,RELEASE}-extraido>

Base: upstream/mojave-unowhy-y13 (EFI + config/config-template.plist).
Aplica apenas as diferenças validadas para este hardware (ver docs/diferencas-y13.md).
SMBIOS: gerado uma vez com macserial e guardado em backups/smbios.local.plist (fora do git).
Saída: EFI/<perfil>/EFI (fora do git) + EFI/<perfil>/config.sanitized.plist (no git, sem seriais).
"""
import os, plistlib, shutil, subprocess, sys, uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
Y13 = os.path.join(ROOT, 'upstream', 'mojave-unowhy-y13')
profile, ocdir = sys.argv[1], sys.argv[2]
assert profile in ('debug', 'release')
UTIL = os.path.join(ocdir, 'Utilities')

# ---------- 1. Copia a EFI base do Y13 ----------
out = os.path.join(ROOT, 'EFI', profile, 'EFI')
shutil.rmtree(out, ignore_errors=True)
shutil.copytree(os.path.join(Y13, 'EFI'), out)
# GLKBoot (lançador do Y13) não é usado: BOOTx64.efi volta a ser o do OpenCore.
os.remove(os.path.join(out, 'BOOT', 'BOOTx64.oc'))
# Binários do OpenCore (BOOTx64, OpenCore.efi, Drivers, Tools) vêm do pacote oficial do perfil
# (os do Y13 são idênticos ao DEBUG 1.0.8). release exige o diretório RELEASE e vice-versa.
if os.path.basename(os.path.normpath(ocdir)).upper() != profile.upper():
    sys.exit(f'ERRO: perfil {profile} exige o diretório OpenCore {profile.upper()} (recebido: {ocdir})')
ocx64 = os.path.join(ocdir, 'X64', 'EFI')
for dp, _, fs in os.walk(out):
    for f in fs:
        if f.endswith('.efi'):
            rel = os.path.relpath(os.path.join(dp, f), out)
            shutil.copy(os.path.join(ocx64, rel), os.path.join(out, rel))
# SSDT-BATT do Y13 não se aplica: o firmware daqui já reporta mAh/mV (_BIF[0]=1, B1FV preenchido).
os.remove(os.path.join(out, 'OC', 'ACPI', 'SSDT-BATT.aml'))
# Mapa USB do Y13 não se aplica a esta placa.
shutil.rmtree(os.path.join(out, 'OC', 'Kexts', 'UTBDefault.kext'))

cfg = plistlib.load(open(os.path.join(Y13, 'config', 'config-template.plist'), 'rb'))

# ---------- 2. ACPI ----------
cfg['ACPI']['Add'] = [a for a in cfg['ACPI']['Add'] if a['Path'] != 'SSDT-BATT.aml']
for p in cfg['ACPI']['Patch']:
    if 'SSDT-BATT' in p.get('Comment', ''):
        p['Enabled'] = False

# Comentário do Y13 com acento ("sélecteur") reprovado pelo ocvalidate 1.0.8 (só ASCII).
for d in cfg['UEFI']['Drivers']:
    d['Comment'] = d.get('Comment', '').encode('ascii', 'replace').decode().replace('?', 'e')

# ---------- 3. Kexts ----------
cfg['Kernel']['Add'] = [k for k in cfg['Kernel']['Add'] if k['BundlePath'] != 'UTBDefault.kext']

# ---------- 4. Áudio: ALC269VC (Y13 era ALC671, layout 15) ----------
# Candidato inicial (AppleALC 1.9.8: 6 = 'Mirone Laptop patch ALC269-VC v1'); próximos: 7, 8, 66, 24.
# Testar outros via boot-arg alcid=<n> sem regerar a EFI.
cfg['DeviceProperties']['Add']['PciRoot(0x0)/Pci(0xE,0x0)']['layout-id'] = (6).to_bytes(4, 'little')

# ---------- 5. Boot-args / Debug / Picker ----------
nv = cfg['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']
args = nv['boot-args'].split()
if profile == 'debug':
    args = ['-v', 'debug=0x100'] + [a for a in args if a not in ('-v', 'debug=0x100')]
    cfg['Misc']['Debug'].update(AppleDebug=True, ApplePanic=True, DisableWatchDog=True,
                                Target=67, DisplayLevel=2147483714)   # 67 = console+arquivo
    cfg['Misc']['Boot'].update(ShowPicker=True, Timeout=0, HideAuxiliary=False, PollAppleHotKeys=True)
else:
    cfg['Misc']['Debug'].update(AppleDebug=False, Target=3)
    cfg['Misc']['Boot'].update(ShowPicker=True, Timeout=5, HideAuxiliary=True)
nv['boot-args'] = ' '.join(args)
cfg['Misc']['Boot'].update(LauncherOption='Disabled', LauncherPath='Default')

# ---------- 6. SMBIOS (local, fora do git) ----------
model = cfg['PlatformInfo']['Generic']['SystemProductName']
smb_path = os.path.join(ROOT, 'backups', 'smbios.local.plist')
if not os.path.exists(smb_path):
    ms = os.path.join(UTIL, 'macserial', 'macserial.linux')
    os.chmod(ms, 0o755)
    line = subprocess.run([ms, '-m', model, '-g', '-n', '1'], capture_output=True, text=True, check=True).stdout
    serial, mlb = [s.strip() for s in line.strip().split('|')]
    rom = bytearray(os.urandom(6)); rom[0] = (rom[0] & 0xFC) | 0x02
    os.makedirs(os.path.dirname(smb_path), exist_ok=True)
    plistlib.dump({'SystemSerialNumber': serial, 'MLB': mlb, 'SystemUUID': str(uuid.uuid4()).upper(),
                   'ROM': bytes(rom)}, open(smb_path, 'wb'))
smb = plistlib.load(open(smb_path, 'rb'))

sanitized = plistlib.loads(plistlib.dumps(cfg))
cfg['PlatformInfo']['Generic'].update(smb)
plistlib.dump(cfg, open(os.path.join(out, 'OC', 'config.plist'), 'wb'), sort_keys=False)
plistlib.dump(sanitized, open(os.path.join(ROOT, 'EFI', profile, 'config.sanitized.plist'), 'wb'), sort_keys=False)

# ---------- 7. ocvalidate da mesma versão ----------
ocv = os.path.join(UTIL, 'ocvalidate', 'ocvalidate.linux')
os.chmod(ocv, 0o755)
r = subprocess.run([ocv, os.path.join(out, 'OC', 'config.plist')], capture_output=True, text=True)
print(r.stdout.strip() or r.stderr.strip())
print(f'EFI {profile} gerada em {out} ({model})')
sys.exit(r.returncode)
