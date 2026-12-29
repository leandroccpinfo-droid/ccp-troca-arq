# CCP_TROCA_ARQ

Gerenciador **v2.3.0 FINAL**, instalador **v1.3.1** e resolvedor **INI-F v0.1**.
A homologação de **09/12/2026** cobre o instalador v1.3.0. A correção emergencial da [Issue #5](https://github.com/leandroccpinfo-droid/ccp-troca-arq/issues/5) segue para revisão sem testes prévios. A validação no cliente está pendente.

A ferramenta alterna cópias secundárias de bases do AFM-3000 e SGL-3000 por Junction NTFS. Cada sessão tem contexto fixo. As raízes mantêm bases, cadastro, backups, logs, locks e journals independentes. Os scripts são compartilhados em C:\TOOLSCCP\TROCA_LOJAS.

O instalador v1.3.1 reconhece a Área de Trabalho oficial em uma raiz OneDrive registrada para a conta atual. A exceção se limita às pastas de nuvem verificadas no caminho dos atalhos. Os arquivos `.lnk` precisam ser físicos.

O ZIP original da v2.3.0 contém o instalador v1.3.0. Mantenha o [pacote de revisão](docs/MANUTENCAO.md) separado e extraia-o fora de pastas sincronizadas. Para instalar, atualizar, reinstalar ou incluir o segundo sistema, confira o manifesto SHA-256 e siga o [manual de suporte](README.txt).

| Atalho | Alvo ou contexto | Shell32.dll |
|---|---|---:|
| Troca de Lojas AFM-3000 | CCP_TROCA_LOJAS.ps1 -Sistema AFM | 46 |
| Troca de Lojas SGL-3000 | CCP_TROCA_LOJAS.ps1 -Sistema SGL | 46 |
| ARQ CLIENTES - AFM-3000 | C:\AFM-3000\ARQ-CLIENTES | 120 |
| ARQ CLIENTES - SGL-3000 | C:\SGL-3000\ARQ-CLIENTES | 121 |

O [registro de homologação](docs/HOMOLOGACAO.md) distingue o aceite operacional dos 84 resultados automatizados acumulados nas respectivas etapas, que podem incluir cenários repetidos.

[Instalação](docs/INSTALACAO.md) · [Operação](docs/OPERACAO.md) · [Arquitetura](docs/ARQUITETURA.md) · [Segurança](docs/SEGURANCA.md) · [Contingência](docs/CONTINGENCIA.md) · [Manutenção](docs/MANUTENCAO.md) · [Fonte 70](docs/70_TROCA_LOJAS_AFM3000.md) · [Histórico](CHANGELOG.md).

A distribuição publicada anterior permanece na [Release v2.2.1](https://github.com/leandroccpinfo-droid/ccp-troca-arq-afm3000/releases/tag/v2.2.1).
