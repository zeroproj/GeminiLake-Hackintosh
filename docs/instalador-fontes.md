# Fontes do instalador Mojave (verificado em 2026-12-14)

Catálogo oficial Apple (o mesmo usado por gibMacOS):
`https://swscan.apple.com/content/catalogs/others/index-10.15-10.14-...-leopard.merged-1.sucatalog`

Instaladores completos (InstallESDDmg.pkg) de Mojave ainda disponíveis:

| Versão | Build | Produto |
|---|---|---|
| 10.14.4 | 18E2034 | 041-88800 |
| 10.14.5 | 18F2059 | 061-26578 |
| 10.14.6 | 18G103 | 061-26589 |

**10.14.0 (18A391) NÃO está mais no catálogo da Apple.**
O GLKFBPatch e os patches de kernel do Y13 (bytes exatos) foram feitos para 18A391.
`macrecovery.py` só entrega Recovery (BaseSystem), e o método de instalação do Y13 exige InstallESD completo.

Opções:
A. Cópia própria do "Install macOS Mojave.app" 10.14.0, validada pelos SHA256 de `upstream/mojave-unowhy-y13/tools/mojave-18A391.sha256` e pela assinatura Apple dos pacotes.
B. Baixar 10.14.6 da Apple e portar GLKFBPatch + patches de kernel (análise possível no Linux: extrair os kexts KBL e rodar preflight/check-syms).
C. Cópia do archive.org (origem não oficial) — só aceitável se bater com os hashes e assinaturas Apple; decisão do usuário.
