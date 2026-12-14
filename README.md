# GeminiLake-Hackintosh

macOS Mojave no notebook NHJ-W11H-CE2 (Intel Celeron N4020 / UHD Graphics 600, Gemini Lake),
baseado no [GLKFBPatch](https://github.com/3CatSpam/macOS-Mojave-Gemini-Lake-Kext) e no
[mojave-unowhy-y13](https://github.com/3CatSpam/mojave-unowhy-y13) de **3CatSpam** (BSD-3-Clause).

- Estado atual e próximos passos: [PROJECT_STATE.md](PROJECT_STATE.md)
- Histórico de sessões/decisões: [docs/SESSOES.md](docs/SESSOES.md)
- Roteiro do primeiro boot: [docs/primeiro-boot.md](docs/primeiro-boot.md)

## Trabalhar de outro computador (Linux)
O projeto também fica no pendrive `GLKMOJAVE`, pasta `GeminiLake-Hackintosh/`.
```bash
cp -r /media/$USER/GLKMOJAVE/GeminiLake-Hackintosh ~/   # ou trabalhe direto no pendrive
cd ~/GeminiLake-Hackintosh && git config core.filemode false && chmod +x scripts/*
bash scripts/sync-pendrive.sh push    # ao terminar, devolve ao pendrive
```
`upstream/` (repos de terceiros + OpenCore 1.0.8) já vai junto; versões em `upstream/VERSIONS.txt`.
