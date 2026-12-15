#!/usr/bin/env python3
"""Gera a EFI do notebook NHJ-W11H-CE2 (Celeron N4020) a partir da EFI do Unowhy Y13.

    python3 scripts/build-efi.py <debug|release> <dir-OpenCore-1.0.8-{DEBUG,RELEASE}-extraido>

Base: upstream/mojave-unowhy-y13 (EFI + config/config-template.plist).
Aplica apenas as diferenças validadas para este hardware (ver docs/diferencas-y13.md).
SMBIOS: gerado uma vez com macserial e guardado em backups/smbios.local.plist (fora do git).
Saída: EFI/<perfil>/EFI (fora do git) + EFI/<perfil>/config.sanitized.plist (no git, sem seriais).
"""
import os, plistlib, shutil, subprocess, sys, uuid

SUF = '.linux' if sys.platform.startswith('linux') else ''   # macOS: binários sem sufixo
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
# SSDT-BATFIX (sessão 4, acpi/custom/): protege o _BST contra capacidade 0 transitória do EC (aviso "Final" falso).
# Reaproveita o renome _BST -> XBST do Y13 (TableSignature DSDT, 1 ocorrência); _BIF continua o do firmware.
shutil.copy(os.path.join(ROOT, 'acpi', 'custom', 'SSDT-BATFIX.aml'), os.path.join(out, 'OC', 'ACPI'))
cfg['ACPI']['Add'].append({'Comment': 'Bateria: _BST sem capacidade 0 transitoria (N4020)', 'Enabled': True,
                           'Path': 'SSDT-BATFIX.aml'})
for p in cfg['ACPI']['Patch']:
    if p.get('Comment', '').startswith('_BST to XBST'):
        p['Enabled'] = True
        p['Comment'] = '_BST to XBST (SSDT-BATFIX)'
# Brilho (sessão 4): SSDT-PNLF ligado + WhateverGreen BLR (-igfxblr) + max-backlight-freq = 96000.
# Causa do pisca-pisca: o FB Kaby Lake grava BXT_BLC_PWM_FREQ1 no formato KBL (freq<<16|duty) -> PWM de ~4,7 s.
# O BLR troca a frequência pela de max-backlight-freq (96000 = 200 Hz, a mesma do i915 no Linux) e reescala o duty.
cfg['DeviceProperties']['Add']['PciRoot(0x0)/Pci(0x2,0x0)']['max-backlight-freq'] = (96000).to_bytes(4, 'little')

# Comentário do Y13 com acento ("sélecteur") reprovado pelo ocvalidate 1.0.8 (só ASCII).
for d in cfg['UEFI']['Drivers']:
    d['Comment'] = d.get('Comment', '').encode('ascii', 'replace').decode().replace('?', 'e')

# ---------- 3. Kexts ----------
cfg['Kernel']['Add'] = [k for k in cfg['Kernel']['Add'] if k['BundlePath'] != 'UTBDefault.kext']

# Mapa USB desta placa (sessão 2, testado no Linux; ver docs/mapa-usb.md). xHCI 8086:31a8.
# Portas físicas: duas USB-A (HS02+SS05; HS06, com HS01/SS01 como possíveis pares) — incluídas todas as
# candidatas. Internas: HS07 câmera, HS08 leitor SD, HS09 Bluetooth. HS03-05/SS02: sem uso visto, mantidas (255).
# 12 portas, maior número 14 (<= 15): XhciPortLimit desnecessário. Teste sem o mapa: boot-arg -utbmapoff.
USB_PORTS = {'HS01': (1, 3), 'HS02': (2, 3), 'HS03': (3, 255), 'HS04': (4, 255), 'HS05': (5, 255),
             'HS06': (6, 3), 'HS07': (7, 255), 'HS08': (8, 255), 'HS09': (9, 255),
             'SS01': (10, 3), 'SS02': (11, 255), 'SS05': (14, 3)}
utbmap = {
    'CFBundleDevelopmentRegion': 'English', 'CFBundleIdentifier': 'local.glk-n4020.UTBMap',
    'CFBundleInfoDictionaryVersion': '6.0', 'CFBundleName': 'UTBMap', 'CFBundlePackageType': 'KEXT',
    'CFBundleShortVersionString': '1.0', 'CFBundleSignature': '????', 'CFBundleVersion': '1.0',
    'IOKitPersonalities': {'XHC': {
        'CFBundleIdentifier': 'com.dhinakg.USBToolBox.kext', 'IOClass': 'USBToolBox',
        'IOMatchCategory': 'USBToolBox', 'IOProviderClass': 'IOPCIDevice', 'IOPCIPrimaryMatch': '0x31a88086',
        'IOProviderMergeProperties': {
            'port-count': max(n for n, _ in USB_PORTS.values()).to_bytes(4, 'little'),
            'ports': {k: {'port': n.to_bytes(4, 'little'), 'UsbConnector': c} for k, (n, c) in USB_PORTS.items()}},
        'model': cfg['PlatformInfo']['Generic']['SystemProductName']}},
    'OSBundleLibraries': {'com.dhinakg.USBToolBox.kext': '1.0.0'}, 'OSBundleRequired': 'Root'}
os.makedirs(os.path.join(out, 'OC', 'Kexts', 'UTBMap.kext', 'Contents'))
plistlib.dump(utbmap, open(os.path.join(out, 'OC', 'Kexts', 'UTBMap.kext', 'Contents', 'Info.plist'), 'wb'))
i = next(n for n, k in enumerate(cfg['Kernel']['Add']) if k['BundlePath'] == 'USBToolBox.kext')
cfg['Kernel']['Add'].insert(i + 1, dict(cfg['Kernel']['Add'][i], BundlePath='UTBMap.kext', Comment='Mapa USB N4020',
                                        ExecutablePath='', PlistPath='Contents/Info.plist', Enabled=True))
cfg['Kernel']['Quirks']['XhciPortLimit'] = False
# Sessão 4: patches "crumb" do Y13 nunca casam com o kernel 18A391 instalado aqui (Not Found em todos os boots;
# offsets RIP-relativos diferentes: _interrupt+0x146 tem ff15 4c7e9400, o Find espera ff15 e59a9400). Desligados
# para não poluir o log; comportamento idêntico ao atual. Como portar: docs/verificacao-efi.md.
for p in cfg['Kernel']['Patch']:
    if p.get('Comment', '').startswith('crumb'):
        p['Enabled'] = False

# ---------- 4. Áudio: ALC269VC (Y13 era ALC671, layout 15) ----------
# Candidato inicial (AppleALC 1.9.8: 6 = 'Mirone Laptop patch ALC269-VC v1'); próximos: 7, 8, 66, 24.
# Testar outros via boot-arg alcid=<n> sem regerar a EFI.
cfg['DeviceProperties']['Add']['PciRoot(0x0)/Pci(0xE,0x0)']['layout-id'] = (6).to_bytes(4, 'little')
# Sessão 4: o daemon do Y13 que recarrega o AppleHDA continua FORA (2 de 2 boots com panic "freed zone element
# modified" 6-11 s após a recarga). AppleALC + GLKHdaMatch ligados, SEM recarga: o AppleALC só entrega o layout se
# o Lilu estiver ativo antes do IOHDAFamily carregar (senão o 1º kext visto é o AppleHDA, ele só faz grabControllers
# e nunca grabCodecs). Com Lilu/AppleALC DEBUG + -liludbg -alcdbg o boot atrasa o suficiente: 3 de 3 boots com som
# (alto-falante, fone e microfone). Contorno de tempo, não correção definitiva.
KX = os.path.join(ROOT, 'upstream', 'kexts-oficiais', 'x')
for name, src in (('AppleALC', 'AppleALC-1.9.8-DEBUG'), ('Lilu', 'Lilu-1.7.2-DEBUG')):
    dst = os.path.join(out, 'OC', 'Kexts', name + '.kext')
    shutil.rmtree(dst)
    shutil.copytree(os.path.join(KX, src, name + '.kext'), dst)
for k in cfg['Kernel']['Add']:
    if k['BundlePath'] in ('AppleALC.kext', 'GLKHdaMatch.kext'):
        k['Enabled'] = True

# ---------- 5. Boot-args / Debug / Picker ----------
nv = cfg['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']
args = nv['boot-args'].split()
if profile == 'debug':
    args = ['-v', 'debug=0x100'] + [a for a in args if a not in ('-v', 'debug=0x100')]
    cfg['Misc']['Debug'].update(AppleDebug=True, ApplePanic=True, DisableWatchDog=True,
                                Target=67, DisplayLevel=2147483714)   # 67 = console+arquivo
    cfg['Misc']['Boot'].update(ShowPicker=True, Timeout=5, HideAuxiliary=False, PollAppleHotKeys=True)  # sessão 4: boot automático em 5 s
else:
    cfg['Misc']['Debug'].update(AppleDebug=False, Target=3)
    cfg['Misc']['Boot'].update(ShowPicker=True, Timeout=5, HideAuxiliary=True)
args += [a for a in ('-igfxblr', '-liludbg', '-alcdbg') if a not in args]   # -liludbg/-alcdbg: som (ver seção 4)
nv['boot-args'] = ' '.join(args)
cfg['Misc']['Boot'].update(LauncherOption='Disabled', LauncherPath='Default')

# ---------- 6. SMBIOS (local, fora do git) ----------
model = cfg['PlatformInfo']['Generic']['SystemProductName']
smb_path = os.path.join(ROOT, 'backups', 'smbios.local.plist')
if not os.path.exists(smb_path):
    ms = os.path.join(UTIL, 'macserial', 'macserial' + SUF)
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
ocv = os.path.join(UTIL, 'ocvalidate', 'ocvalidate' + SUF)
os.chmod(ocv, 0o755)
r = subprocess.run([ocv, os.path.join(out, 'OC', 'config.plist')], capture_output=True, text=True)
print(r.stdout.strip() or r.stderr.strip())
print(f'EFI {profile} gerada em {out} ({model})')
sys.exit(r.returncode)
