# Segurança vigente — v2.3.0

O isolamento é por raiz, com verificação de caminhos físicos e lock exclusivo para mutações locais. Aliases e reparse points fora do contrato bloqueiam. Processos relevantes são identificados por caminho físico via CIM. Caminho não verificável, origem desconhecida ou falha na consulta bloqueiam. O acesso exclusivo é momentâneo e a exceção ABCFARMA.DAT vale apenas na troca por Junction.

A distribuição usa lock exclusivo compartilhado com as sessões dos gerenciadores e valida os ambientes configurados. Para versões legadas, reserva scripts e verifica linhas de comando. Feche todas as sessões antes de atualizar, pois chamadas indiretas ou comandos não identificáveis limitam a detecção. Preserve backups e estados pendentes. Use somente cópias secundárias e encaminhe incidentes sem expor dados de clientes.

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

# Segurança operacional

[Voltar ao README](../README.md)

## Controles por operação

| Controle | Instalação | Cadastro A | Troca |
|---|---|---|---|
| Backup externo e janela de manutenção | Obrigatórios | Recomendados para preservar a origem | Recomendados |
| Processo | GERENCIA.EXE e BOCA.EXE por caminho via CIM | Fechamento exigido do operador; sem consulta nominal própria | Lista histórica do gerenciador |
| Acesso exclusivo | Todos os arquivos | Todos os arquivos | Todos, exceto ABCFARMA.DAT |
| Confirmação | INSTALAR | ORGANIZAR | TROCAR NN |
| Lock compartilhado | Sim, mais mutex global do instalador | Sim | Sim |
| Alteração física | Move ARQ inteira | Move ARQ inteira | Somente Junction |

O gerenciador usa os nomes históricos `GER-AFM`, `BOCA_CXA`, `GERENCIA`, `AFM`, `AFM3000` na pré-validação. **Não é a mesma lista do instalador:** BOCA.EXE é verificado pelo instalador por caminho, mas BOCA não consta na lista histórica da troca. A verificação de arquivos complementa o controle; não assumir que todo processo é detectado. Não se encerra automaticamente processo durante instalação/troca. Fechar todas as sessões é responsabilidade do operador.

`ABCFARMA.DAT` é a única exceção nominal na verificação de acesso exclusivo da troca, na origem e destino. Não dispensa a verificação de reparse points. Não estender a instalação/cadastro A. Foi aprovada a partir de comportamento operacional informado e validada no fluxo de troca.

## Proteções estruturais

- Não escolher entre pastas físicas ambíguas; validar destino do Junction.
- Não seguir reparse points inesperados na varredura física.
- Revalidar condições críticas após confirmação; locks coordenam operações da ferramenta.
- Em instalação parcial, preservar evidências e interromper. Não apagar bases ou mesclar dados.
- A remoção de Junction prevista no motor é não recursiva e condicionada ao destino esperado.

## Riscos residuais

Locks da ferramenta não bloqueiam todos os programas externos. A abertura exclusiva é instantânea, não uma reserva permanente dos arquivos. Não executar em base compartilhada com usuários ativos. Energia, falha do processo, permissões ou alterações concorrentes podem deixar pendência; não confundir tentativa de rollback com garantia. O registro de instalação não equivale ao registro de troca de seis linhas. Não restaurar automaticamente com base somente na classificação V.

## Privacidade e publicação

Não versionar DAT, INIs reais, CSV operacional, logs, backups, credenciais, caminhos de clientes ou prints com informações internas. Os diagramas deste repositório são exemplos sintéticos. Nenhuma licença pública foi aprovada na documentação disponível. Revisar autorização corporativa antes de tornar o repositório público.

## Exclusão v2.2 e distribuição v1.2

Exclusão cadastral e física exigem seleção explícita, confirmação exata pelo CNPJ, loja ativa comprovada e ausência de pendências. M/I/E compartilham o lock com A/X/instalador. Falhas de lock ou pendência em M/I retornam ao menu e liberam o handle no finally.

A exclusão física valida contenção na ARQ-CLIENTES da BasePath, correspondência de CNPJ, nomes legados, ancestrais e árvore sem reparse points. Todos os arquivos, inclusive ABCFARMA.DAT, passam por acesso exclusivo; processos da lista histórica e BOCA bloqueiam. Nenhum processo é encerrado. A remoção percorre a árvore manualmente, sem Delete recursivo de links, verificando Junction e CSV durante a operação.

O journal e temporários de exclusão bloqueiam os fluxos de gravação e o instalador v1.2. Versões antigas não conhecem todos esses estados; não abrir scripts arquivados diretamente para contornar um bloqueio. O backup do CSV não é backup da base fisicamente excluída.

A atualização aceita somente os hashes conhecidos, arquiva scripts/atalho antes de publicar, mantém o lock e preserva configuração reconhecida. A detecção de gerenciadores por CommandLine é complementar: a ausência de um processo identificado não prova ausência de sessões, comandos indiretos ou executáveis externos. Fechamento de todas as instâncias e janela de manutenção continuam obrigatórios. Scripts modificados e atalhos fora do contrato exigem intervenção, sem sobrescrita automática.

Falhas de energia/processo reais, corridas com programas externos e recuperação manual de toda combinação parcial não estão cobertas por uma garantia transacional. SHA-256 detecta divergência perante uma referência confiável; não substitui assinatura digital ou procedência do pacote.

## Adendo dos atalhos v1.2.1

A atualização reconhece somente os hashes homologados de v2.1 e v2.2. ARQ CLIENTES.lnk divergente é bloqueado no preflight, antes da migração. A publicação usa temporário no diretório da área de trabalho e não sobrescreve um arquivo surgido concorrentemente. Atalho compatível mantém seus bytes; o backup é verificado antes da publicação. Os dois atalhos compartilham lock, contingência e journal, com preservação de evidências em falha. Essas proteções não constituem transação atômica entre scripts e atalhos.
