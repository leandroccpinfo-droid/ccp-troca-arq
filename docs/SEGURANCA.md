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
