# Fonte 70 — CCP_TROCA_ARQ

A Issue #5 atualiza o instalador para v1.3.1 e preserva o gerenciador v2.3.0 FINAL, o contexto e o resolvedor INI-F v0.1. Responsável técnico: Leandro Vilela (CCP_info), CCP Informática. A homologação de 09/12/2026 e os resultados abaixo referem-se à Issue #3 com instalador v1.3.0. A [correção para OneDrive](INSTALACAO.md) está em revisão sem testes prévios.

AFM-3000 e SGL-3000 têm contextos fixos por sessão, processos identificados pelo caminho físico e dados separados por raiz. A distribuição usa C:\TOOLSCCP\TROCA_LOJAS e coordena sessões e versões legadas. Instalação individual e conjunta, atualização, reinstalação e inclusão posterior seguem o [manual de suporte](../README.txt).

O [pacote de revisão](MANUTENCAO.md) contém somente Instalar_TROCA_LOJAS.ps1, CCP_TROCA_LOJAS.ps1, CCP_TROCA_ARQ_Contexto.ps1, CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1, SHA256_PS1.txt e README.txt. O instalador fica no pacote. Os demais scripts formam a distribuição compartilhada.

Foram acumulados 84 resultados aprovados nas respectivas etapas, com A 35, B 35 e C 14. O [registro de homologação](HOMOLOGACAO.md) detalha o aceite operacional informado e as limitações. Os 84 resultados não representam uma execução consolidada da versão final.

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

# 70 — Troca de Lojas AFM-3000 — baseline vigente

**Responsável:** Leandro Vilela — CCP_info
**Data:** 08/12/2026
**Versões:** gerenciador v2.2.1; instalador v1.2.1; resolvedor INI-F v0.1 inalterado.

**Estado: CONCLUÍDA, HOMOLOGADA E OPERACIONAL — publicação pendente.**

## Estado e escopo

Blocos A/B/C aprovados e homologação funcional concluída pelo operador: exclusão cadastral, física, pasta ausente, proteção da ativa, renumeração, recadastro, confirmação apenas por CNPJ e troca real após renumeração. Essa é confirmação do operador, não execução desses fluxos pelo agente em bases reais.

Bloco D e adendo concluídos. Pacote definitivo local: `CCP_TROCA_ARQ_AFM3000_v2.2.1_Instalador_v1.2.1.zip`. Em 08/12/2026, o operador confirmou atualização v2.1 → v2.2, reinstalação v2.2, atualização v2.2 → v2.2.1, criação de ARQ CLIENTES com ícone 194, abertura do diretório correto e reinstalação v2.2.1, preservando o ambiente. Publicação pendente; sem commit, push ou publicação neste encerramento.

## Contratos preservados

- Windows PowerShell 5.1; troca por Junction NTFS; bases são cópias secundárias.
- Bases em `C:\AFM-3000\ARQ-CLIENTES`; cadastro em `TROCA_ARQ\lojas_map.csv`; ARQ é Junction.
- INI-F resolve nomes físicos de 11–14 dígitos sem renomear pastas legadas. CSV LOJA,CNPJ,NOME, CNPJ de 14 dígitos; LOJA e CNPJ únicos e nome não vazio conforme validação existente.
- M/I registram CSV; A organiza ARQ solta com confirmação e preservação do INI. Arquivos de usuário permanecem em suas bases. ABCFARMA.DAT é exceção exclusiva na troca por Junction.
- E exige ENTER e oferece 1/C cadastral, 2 cadastral/física e Q. Confirmação: somente CNPJ exato de 14 dígitos. Renumeração 01..NN na ordem numérica anterior, sem renomear pastas/INIs; ativa protegida.
- Exclusão física usa temporário no mesmo volume, journal e remoção sem seguir links. Falha parcial nunca restaura cadastro para base incompleta. V somente leitura.
- Scripts em `C:\TOOLSCCP\TROCA_LOJAS`; atualização de v2.1 ou v2.2 exige o respectivo hash homologado, preserva scripts e atalho em CONTINGENCIA, mantém configurações reconhecidas e bloqueia falhas de distribuição por journal.

## Adendo de distribuição v2.2.1 / v1.2.1

Atalho ARQ CLIENTES.lnk na área de trabalho, destino C:\AFM-3000\ARQ-CLIENTES\ e ícone `%SystemRoot%\System32\shell32.dll,194`, por COM WScript.Shell. Criado em instalação, atualização e reinstalação; compatível preservado e divergente bloqueado. Integra preflight, lock, contingência e journal. Somente nome/identificação do gerenciador mudaram; o motor homologado foi preservado.

## Evidências e limites

Acumulado de 59 cenários automatizados aprovados nas respectivas etapas (21 + 10 + 17 + 11), com sintaxe PowerShell 5.1, fixtures e atalhos sintéticos em TEMP. Não houve nova execução funcional neste encerramento. A evidência operacional atual é confirmação do operador; não foram anexadas novas capturas para inspeção visual independente. Evidências visuais históricas mantêm seu escopo; SVGs são ilustrações. Motor do gerenciador preservado no Bloco D, exceto identificação visual/nome. Não repetir a homologação funcional já aceita sem novo risco.

Acesso exclusivo é momentâneo; locks coordenam a ferramenta, não todos os programas externos. Não há transação única entre CSV, pastas, scripts e atalho. Queda real de energia/processo não foi induzida e o agente não executou instalação real; a implantação/reinstalação operacional foi confirmada pelo operador. Não inferir testes novos a partir dos registros antigos de 07/12/2026.

Documentação canônica: [Arquitetura](ARQUITETURA.md), [Instalação](INSTALACAO.md), [Operação](OPERACAO.md), [Segurança](SEGURANCA.md), [Contingência](CONTINGENCIA.md), [Homologação](HOMOLOGACAO.md), [Manutenção](MANUTENCAO.md) e [Histórico](../CHANGELOG.md). O material em historico/ permanece arquivado; FREEZE, USER_ARQ e allowlist não definem a baseline vigente. Multissistema e EXE não foram implementados.
