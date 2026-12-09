# Operação vigente — AFM-3000 e SGL-3000

Abra o atalho do sistema e confira a raiz no cabeçalho. O contexto não muda ao longo da sessão. O [manual de suporte](../README.txt) descreve comandos e parâmetros. As regras de cadastro, simulação, troca, exclusão, renumeração e diagnóstico permanecem as da v2.2.1 para cada raiz. Feche o sistema que usa a base antes das operações que exigem seu fechamento. Um processo do outro sistema comprovado pelo caminho oficial não bloqueia por si só.

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

# Manual de operação

[Voltar ao README](../README.md)

![Interface ilustrativa](assets/interface.svg)

## Navegação

| Tecla | Função |
|---|---|
| Setas / WASD | Mover foco (ciano) |
| ENTER | Selecionar loja (azul), sem trocar |
| C | Cadastro |
| E | Excluir cadastro ou cadastro e ARQ física |
| T | Simular troca sem gravação |
| X | Troca real, se habilitada |
| V | Consultar pendência, somente leitura |
| R | Atualizar visão |
| P / PageUp e N / PageDown | Paginação |
| Q / Esc | Sair |

Verde identifica base efetivamente ativa pelo Junction, não a seleção. Azul é seleção operacional; ciano é foco. Após simulação bem-sucedida a seleção é limpa e o foco mantido. Em falha a seleção permanece. Após troca bem-sucedida a nova loja fica verde.

## Cadastro de lojas

Pressione C. O submenu oferece M, I e A. Q cancela nos campos de cadastro.

| Modo | Origem | Efeito |
|---|---|---|
| M — Manual | Dados informados pelo operador | Cadastro no CSV e backup; não move a ARQ |
| I — Importar | CCPinfo-ORG.ini de uma pasta física não cadastrada | Cadastro no CSV e backup; não cria o INI preservado |
| A — Automático | ARQ solta em `C:\AFM-3000\ARQ-CLIENTES\ARQ` | Preserva INI, move pasta inteira, cadastra e gera backup |

No modo A, coloque uma cópia completa da base recebida na ARQ solta. Nunca copie para o Junction ativo. Confirme que o INI corresponde ao cliente e que não existe pasta equivalente cadastrada. A prévia apresenta identidade, origem, destino e número sugerido (01–99). Em execução habilitada, confirme com `ORGANIZAR`. Em M/I, confirme com `CADASTRAR`. A operação automática não muda a loja ativa; a troca é posterior e independente. Não mescla diretórios nem move DAT individualmente. O acesso exclusivo é exigido também para ABCFARMA.DAT quando houver movimentação física.

![Fluxo de cadastro](assets/cadastro.svg)

## Trocar base

1. Feche GERENCIA, BOCA e qualquer processo que utilize as bases. Certifique-se de que os usuários não acessarão o AFM durante a operação.
2. Selecione a loja com ENTER. Use T para verificar as condições sem alteração, se desejar.
3. Para troca real, selecione novamente se necessário, pressione X, confira origem e destino.
4. Digite `TROCAR NN`, substituindo NN pelo número mostrado. A validação é repetida antes de efetivar a troca.
5. Confira `JUNCTION OK`, a nova loja verde e a ausência de pendências. Abra o AFM apenas após a confirmação e valide a base. Feche o AFM novamente antes de qualquer nova troca.

![Fluxo da troca](assets/troca.svg)

A troca altera o Junction; não copia os arquivos de usuário entre bases. `AFM7000.DAT` permanece associado à sua própria base. Não use a regra histórica USER_ARQ como regra vigente da v2.2.

## Diagnóstico

Se aparecer TROCA PENDENTE, pressione V, registre o resultado e acione suporte. V não limpa nem recupera a pendência. Não abra o AFM se a estrutura estiver indefinida. Consulte [Contingência](CONTINGENCIA.md).

## Excluir e renumerar

1. Feche o AFM e todos os acessos às bases. Selecione explicitamente a loja com ENTER e pressione E. Foco sozinho não autoriza exclusão.
2. Escolha **1/C — somente cadastro** ou **2 — cadastro e ARQ física**. Q cancela. A loja ativa é bloqueada em ambas.
3. Confira modalidade, CNPJ e lista de renumeração. Na modalidade física, confira o caminho e o aviso de exclusão definitiva. Esta opção elimina a cópia secundária e não dispõe de desfazer automático.
4. Digite somente o **CNPJ exato de 14 dígitos**, sem prefixos, pontuação ou espaços. Q cancela. Não é validação de dígitos verificadores; é comparação com o cadastro selecionado.
5. Confira resultado, backup e ausência de pendências. As lojas restantes recebem 01..NN pela ordem numérica anterior; CNPJs e nomes são preservados. A ativa pode mudar de número, mantendo o mesmo destino físico.

Somente cadastro preserva pastas e INIs e funciona quando a pasta já está ausente. Uma base preservada pode ser recadastrada conforme o fluxo apropriado M/I; A não mescla uma pasta já existente. A exclusão física resolve nomes legados e remove somente a ARQ autorizada, incluindo seus arquivos de usuário. Arquivos irmãos são preservados; o pai só é removido se vazio.

Após sucesso, seleção é limpa e foco/página são reconciliados. Em falha física, preserve journal, temporário, backup e logs; use V e acione suporte. Não restaure CSV antigo sobre uma base parcialmente removida e não remova pendência como tentativa de desbloqueio. Demo não permite exclusão real; SemMenu não inicia operações interativas.
