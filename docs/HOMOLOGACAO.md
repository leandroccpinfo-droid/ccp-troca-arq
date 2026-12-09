# Homologação da v2.3.0 — 09/12/2026

O responsável técnico confirmou a aprovação operacional da Issue #3:

- Bloqueio da instalação com gerenciador legado aberto, atualização da v2.2.1, instalação inicial do SGL e preservação do ambiente AFM.
- Abertura simultânea dos dois gerenciadores, cadastro, troca e exclusão de lojas, com cadastro e exclusão nos dois sistemas.
- Funcionamento dos quatro atalhos.
- Troca no SGL com GERENCIA.EXE do AFM aberto e troca no AFM com GERENCIA.EXE do SGL aberto.
- Reinstalação sem duplicidades.

| Etapa | Resultados aprovados |
|---|---:|
| A — contexto | 35 |
| B — processos, isolamento e concorrência | 35 |
| C — instalador, distribuição, atalhos e nomenclatura | 14 |
| Total acumulado | 84 |

Os resultados são das respectivas etapas e podem repetir cenários. A confirmação operacional foi informada pelo responsável. O Bloco E tratou da apresentação, documentação e integridade do pacote, sem nova campanha funcional. A publicação está pendente.

O aceite cobre o ambiente e os cenários reportados. Acesso a arquivos e consultas de processo são verificações momentâneas. Falhas abruptas ou concorrência externa ainda exigem preservação das evidências e análise. A distribuição não é uma transação única. Atalhos sem os nomes oficiais e usos indiretos de scripts legados não substituem a conferência manual de sessões abertas.

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

# Encerramento operacional — 08/12/2026

**Gerenciador v2.2.1 · Instalador v1.2.1 · Resolvedor INI-F v0.1**
**Estado: CONCLUÍDA, HOMOLOGADA E OPERACIONAL. Publicação pendente.**

## Confirmação do operador

O operador declarou a homologação operacional dos seguintes cenários, com preservação do ambiente:

- Atualização v2.1 → v2.2 e reinstalação v2.2.
- Atualização v2.2 → v2.2.1.
- Criação do atalho ARQ CLIENTES com ícone 194 e abertura do diretório correto pelo atalho.
- Reinstalação v2.2.1 e preservação do ambiente.

Essa confirmação complementa o aceite funcional dos Blocos A/B/C já registrado. Não equivale a instalação executada pelo agente.

## Natureza das evidências

| Tipo | Evidência e limite |
|---|---|
| Confirmação do operador | Execução/aceite operacional informado em 08/12/2026 para os cenários acima |
| Evidência visual atual | Não foram anexadas novas capturas para inspeção independente neste encerramento; ícone 194 e abertura do destino são confirmações do operador, sem atribuir observação visual direta ao agente |
| Evidência visual histórica | Prints das campanhas anteriores permanecem descritos nos registros históricos, com seus próprios escopos; as figuras SVG em docs/assets são ilustrações, não capturas de homologação |
| Testes automatizados acumulados | **59 cenários aprovados nas respectivas etapas**, conforme tabela abaixo; não constituem uma nova execução conjunta neste encerramento |
| Conferência deste encerramento | Somente documentação e integridade do ZIP definitivo, preservando bytes e hashes dos scripts; sem novos testes funcionais |

| Etapa | Cenários aprovados |
|---|---:|
| Exclusão e renumeração | 21 |
| Ajustes de cadastro/seleção | 10 |
| Instalador v1.2 | 17 |
| Adendo de atalhos/versões v1.2.1 | 11 |
| **Total acumulado** | **59** |

## Ressalvas preservadas

A homologação é limitada aos cenários confirmados. Não certifica todas as versões Windows, políticas, permissões, falhas de disco ou processos externos. Os testes automatizados usam fixtures e simulação dos controles de processos; não são prova de detecção CIM real. Queda real de energia/processo não foi induzida. Locks e acesso exclusivo momentâneo não reservam a base contra todos os programas externos. Não existe transação única entre CSV, diretórios, scripts e atalhos; falhas parciais exigem preservar journals/contingência e análise manual. V continua somente leitura, sem recuperação automática; contingência de scripts não restaura bases fisicamente excluídas.

O pacote definitivo é local e a publicação permanece pendente. Não houve novos testes funcionais, instalação real pelo agente, commit, push ou publicação neste encerramento. Os registros abaixo preservam a sequência das evidências e as limitações existentes no momento de cada entrega; não representam pendências operacionais ainda abertas quando já superadas pela confirmação acima.

---

# Registro do desenvolvimento do adendo v2.2.1 / v1.2.1 — 08/12/2026

## Confirmação posterior do operador

Após o Bloco D, o operador confirmou homologação da atualização v2.1 → v2.2 e da reinstalação, com preservação do ambiente. É evidência de execução/aceite informada pelo operador, distinta dos testes sintéticos anteriores do agente. Os limites históricos de implantação descritos abaixo pertencem ao momento da entrega v2.2/v1.2.

## Execução e revisão deste adendo

- Executados **somente 11 cenários direcionados** em TEMP por funções extraídas por AST e COM WScript.Shell real: criação dos dois atalhos em instalação nova; atualização v2.1; atualização v2.2; reinstalação com criação de ausente e preservação byte a byte; atualização com atalho compatível; bloqueio de destino/ícone/argumentos divergentes antes da migração; hash adulterado v2.1 e v2.2; falha ao criar e após criar ARQ CLIENTES; mudança concorrente detectada sob lock.
- Fixtures conferem hashes dos dados/configurações/logs originais do AFM sintético e preservação do destino do Junction. Processos são simulados; não é teste de detecção CIM real. A fixture v2.2 é reconstruída por inversão somente de nome/rótulo e aceita exclusivamente após corresponder ao SHA-256 homologado `AB53261E4539A7E3C1EB99591B4ABE547D49D755B2FDF340DF7A807FCD8DD9FA`.
- Os 48 cenários anteriores (21 de exclusão, 10 de cadastro/seleção e 17 de instalação) não foram repetidos.
- Sintaxe Windows PowerShell 5.1, hashes do pacote/manifesto/hashes internos e referências revisados. BOM/CRLF dos scripts alterados preservados; resolvedor v0.1 permanece byte a byte no formato original.
- Comparação estática comprova que o gerenciador mudou somente nome/identificação visual. O motor funcional homologado não foi alterado.

## Limitações registradas antes do aceite operacional

O agente não executou instalação real do adendo v1.2.1 nem alterou C:\AFM-3000 ou a instalação existente. Queda real de energia/processo não foi induzida. Falha parcial mantém journal e contingência; não há transação única ou rollback automático de distribuição. O pacote é local, sem commit, push ou publicação. Naquele momento, faltava confirmação operacional do novo atalho/adendo; ela foi posteriormente concluída pelo operador, conforme encerramento acima. As demais ressalvas técnicas permanecem.

---

# Registro de homologação e validação — 08/12/2026

[Voltar ao README](../README.md)

## Confirmação do operador — gerenciador v2.2

O operador informou em 08/12/2026: Blocos A, B e C aprovados e homologação funcional concluída, incluindo exclusão cadastral, física, pasta ausente, proteção da ativa, renumeração, recadastro, confirmação apenas pelo CNPJ completo e troca real após renumeração. Esta evidência é declaração de execução/aceite do operador; o agente não executou esses fluxos em bases reais.

No Bloco D, o motor foi preservado por comparação estática das funções antes/depois da renomeação; somente nome do arquivo, comentários de identificação e texto visual de versão mudaram. O resolvedor v0.1 permanece idêntico ao hash homologado.

## Execução automatizada em Windows PowerShell 5.1

| Evidência | Escopo e resultado |
|---|---|
| Etapas A/B/C, antes do versionamento | Suíte consolidada executada: 21 cenários de exclusão e 10 de cadastro/seleção aprovados, com fixtures em TEMP; confirmação exata, cancelamento, bloqueios, renumeração, journals e falhas induzidas |
| Bloco D — sintaxe | Parser do Windows PowerShell 5.1 para scripts operacionais e testes; sem executar a entrada do instalador |
| Bloco D — instalador v1.2 | 17 cenários direcionados aprovados em TEMP: instalação nova; atualização v2.1; reinstalação repetida; adulteração da v2.1, v2.2, resolvedor, pacote e atalho; journal de exclusão; temporário órfão; exclusividade do lock; falha antes/depois do atalho; falha de distribuição após migração nova; loja não ativa ausente; destino reparse point; bloqueio de gerenciador aberto |
| Dados existentes nos testes D | Hashes dos arquivos originais do AFM sintético, CSV, INIs, configurações e logs anteriores conferidos; alvo do Junction preservado. Novos logs são acrescentados |
| Atalhos nos testes D | WScript.Shell/COM real em área de trabalho sintética em TEMP: preservação de switches, descrição e estilo; reinstalação mantém bytes do atalho correto |
| Processos nos testes D | Assert-AfmClosed/Assert-ManagerClosed substituídos por funções de teste; o cenário de gerenciador aberto injeta uma falha. Não comprova detecção CIM de processos reais |
| Integridade e pacote | SHA-256 dos três PS1, hashes internos e resolvedor conferidos; ZIP local conferido contra o manifesto. Não é assinatura digital nem publicação |

Os cenários D carregam funções e constantes por AST, com caminhos de fixture; não executam o corpo principal com os caminhos de produção. A baseline v2.1 usada para verificar atualização foi obtida em bytes do Git e conferida pelo hash homologado. Falhas são induzidas por substituição local de funções; não houve interrupção real de energia/processo.

## Revisão estática

Entrada fixa de produção, reconhecimento de versões, preservação antes da publicação, permanência do lock durante o callback, contratos de atalhos e guarda de pendências revisados. Testes de exclusão foram ajustados para o nome v2.2; não se repetiu a homologação funcional neste bloco.

## Limites residuais registrados na entrega do Bloco D

- A entrada completa do instalador v1.2 não foi executada sobre C:\AFM-3000 nem substituiu a instalação existente. Naquela entrega, atualização/reinstalação ainda dependiam de aceite operacional, posteriormente confirmado pelo operador; o agente não executou a implantação real.
- Os testes exercitam o provisionamento/distribuição em fixtures, mas não certificam todas as versões Windows, políticas, permissões ou falhas de disco.
- Não há transação única entre bases, CSV, scripts e atalho. Falha de distribuição mantém pendências/contingência para suporte; não há rollback automático dessa distribuição.
- Locks e acesso exclusivo momentâneo não reservam a base contra todos os programas externos; gerenciadores antigos e sessões indiretas precisam estar fechados.
- Contingência de scripts não recupera uma base fisicamente excluída. Não restaurar CSV antigo cegamente.
- Sem commit, push, merge, implantação ou publicação nesta etapa.

## Histórico preservado

Os limites da campanha anterior continuam abaixo com seu contexto original; não devem apagar nem ampliar as evidências de 08/12/2026.

# Registro histórico — 07/12/2026

[Voltar ao README](../README.md)

Evidências: testes e confirmações do responsável na conversa de desenvolvimento; código e checkpoint do pacote oficial. O registro original foi produzido em ambiente Linux; não representa execução Windows desta etapa histórica. A tabela diferencia evidência explícita e aceite geral.

| Etapa | Versão | Resultado / evidência |
|---|---|---|
| 01 | RC3 | Prévia A e bloqueio de gravação demonstrados; cancelamento Q não mostrado isoladamente |
| 02 | RC3 | Cadastro automático real confirmado pelo operador (checklist) |
| 03 | RC3 | Simulação aprovada; seleção azul persistente motivou revisão visual |
| 03.1 | RC3.1 | Limpeza de seleção e mensagem aprovadas pelo operador |
| 04 | RC3.1 | Instalação, ícone e abertura comprovados por prints |
| 05.1 | RC3.1 | Bloqueio por processo confirmado pelo operador |
| 05.2 | RC3.2 | ABCFARMA dispensado; ABCPROD bloqueado durante X, sem renomear Junction (print) |
| 06/07 | RC3.2 | Troca real e retorno, AFM e arquivos de usuário confirmados pelo operador |
| 08.1 | RC3.3 | BasePath corrigido; duas lojas isoladas e Junction OK (print) |
| 08.2 | RC3.3 | Pré-validação isolada, exceção nas duas bases (print) |
| 08.3–08.5 | RC3.3 | Diagnósticos 05-A/B/C demonstrados |
| 08.6 | RC3.3 | Registro inconsistente reconhecido (print) |
| 08.7 | RC3.3 | Restauração do registro, conferência física, arquivamento e retorno normal confirmados |
| 08.8 | RC3.3 | Rollback automático sob falha induzida dispensado por decisão explícita |
| Distribuição | v2.1 / instalador anterior | Falhou em ambiente novo por ausência de ARQ-CLIENTES |
| Instalação nova | v2.1 / instalador v1.1 | Migração, LOJA 01, atalho, parâmetros habilitados, JUNCTION OK e menu principal colorido demonstrados em prints finais |
| Reinstalação | instalador v1.1 | Aceita no encerramento geral; sem saída específica de segunda execução |

## Limites do aceite

A campanha demonstrou uso operacional da v2.1 com instalação inicial. As trocas bidirecionais foram testadas na RC3.2; RC3.3 corrige BasePath e recebeu testes isolados. A consolidação visual preservou o motor. Não declarar troca real executada na RC3.3 isolada nem na final sem evidência específica. Nos testes de V a troca real estava desabilitada; o aviso foi observado, mas não se tentou X com pendência nesses cenários. O submenu de cadastro colorido consta no código, sem captura final específica. Falha de instalação com rollback não foi induzida. Não foi demonstrada compatibilidade com todas as versões Windows.

## Critério de manutenção

Não reabrir bateria de testes já aprovada sem mudança de risco. Para alterações futuras, revisar somente fluxos afetados e registrar cenário, versão, entrada, resultado e evidência. O aceite de 07/12/2026 encerra esta etapa com ressalvas, não certifica ausência de defeitos.
