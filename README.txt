CCP_TROCA_ARQ | Manual para o suporte técnico
CCP Informática. Autoria dos scripts e responsabilidade técnica: Leandro Vilela (CCP_info).
Gerenciador v2.3.0 FINAL, instalador v1.3.1, resolvedor INI-F v0.1.
Correção emergencial da Issue #5, sem testes prévios. Validação no cliente
pendente. A homologação de 09/12/2026 vale para o instalador v1.3.0.

1. FINALIDADE E REQUISITOS

A ferramenta alterna cópias secundárias de bases do AFM-3000 e SGL-3000.
A troca redireciona o Junction ARQ. Cada raiz tem cadastro, bases, backups
e registros próprios. Os scripts ficam em um diretório compartilhado.

- Windows PowerShell 5.1, unidade C: em NTFS, CIM Win32_Process e COM WScript.Shell.
- AFM em C:\AFM-3000 ou SGL em C:\SGL-3000, com GERENCIA.EXE e BOCA.EXE
  físicos em cada raiz a configurar. A ferramenta não instala AFM ou SGL.
- Conta que receberá os atalhos, com área de trabalho acessível e permissão
  para consultar processos, gravar arquivos, mover diretórios e criar Junctions.
- Instalação nova requer ARQ física e CCPinfo.ini com seção [Empresa] e
  chaves NomeLoja e CNPJ. Se CCPinfo-ORG.ini já existir, seu CNPJ deve corresponder.
- Feche os sistemas, todos os gerenciadores, inclusive legados e ociosos,
  e os acessos externos às bases. Confirme backup recuperável. Se houver
  pendência ou lock ocupado, preserve os registros e encaminhe para análise.

2. INSTALAÇÃO NOVA

1) Confira se o pacote inclui o instalador v1.3.1. O ZIP original da v2.3.0
   contém o instalador v1.3.0. Extraia o pacote corrigido em uma pasta
   local física, fora do OneDrive e da Área de Trabalho. Mantenha juntos os
   quatro scripts PS1, SHA256_PS1.txt e README.txt. Nessa pasta, confira:

   Get-ChildItem -File -Filter '*.ps1' | Get-FileHash -Algorithm SHA256

   Compare os quatro valores com SHA256_PS1.txt obtido de fonte confiável.
   Se houver divergência, obtenha uma cópia íntegra.
2) Na mesma pasta, abra Windows PowerShell e execute:

   & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File ".\Instalar_TROCA_LOJAS.ps1"

3) Um sistema válido é selecionado diretamente. Com dois, responda AFM,
   SGL ou AMBOS. Sem um sistema válido, o instalador bloqueia.
4) Confira cliente, origem e destino e digite INSTALAR para cada migração
   nova. O instalador preserva o INI, move a ARQ inteira para ARQ-CLIENTES,
   cria o Junction, cadastra a LOJA 01 e grava o marcador de inicialização
   após validar a estrutura. Depois distribui scripts e atalhos.
5) Aguarde a conclusão. Confira, no gerenciador de cada ambiente, sistema,
   raiz, estado do Junction e loja ativa. Verifique o destino de ARQ CLIENTES.

3. ATUALIZAÇÃO, REINSTALAÇÃO E ADIÇÃO DE SISTEMA

Atualização da v2.1 FINAL, v2.2 ou v2.2.1: repita a preparação e o comando
acima. Confira o modo e digite ATUALIZAR quando solicitado. O instalador
reconhece hashes oficiais e valida ambientes existentes, inclusive o que
não foi selecionado. Preserva bases, INIs, CSV e Junction. Arquiva scripts
e atalhos reconhecidos e só retira legados após validar os substitutos.

Reinstalação: use o mesmo pacote íntegro e repita o comando. O ambiente
precisa de Junction válido para uma única loja cadastrada, mapa, CONFIG,
LOGS e initialized.flag. A ARQ configurada não é migrada novamente.
Atalhos compatíveis são preservados. Os faltantes são criados.

Inclusão posterior: prepare a raiz e ARQ física do segundo sistema.
Feche ambos os ambientes e gerenciadores. Execute o instalador, selecione
o sistema novo ou AMBOS e confirme INSTALAR para a nova raiz. Confira os
quatro atalhos e os dois ambientes. Um atalho divergente ou um estado
desconhecido bloqueia a distribuição para análise.

4. DIRETÓRIOS E ATALHOS

C:\TOOLSCCP\TROCA_LOJAS contém CCP_TROCA_LOJAS.ps1, CCP_TROCA_ARQ_Contexto.ps1
e CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1. O instalador permanece no pacote.
CONTINGENCIA\distribuicao_<data>_<GUID> guarda cópias e distribuicao.json.
Por raiz: ARQ (Junction), ARQ-CLIENTES\<identificador>\ARQ (base física),
ARQ-CLIENTES\ARQ (entrada para cadastro A), TROCA_ARQ\lojas_map.csv e
backups, TROCA_ARQ\CONFIG e TROCA_ARQ\LOGS.

O instalador consulta a Área de Trabalho oficial da conta atual. Se houver
pastas de nuvem, a raiz do OneDrive precisa estar registrada para essa conta.
Junctions, links simbólicos e atalhos .lnk com atributo ReparsePoint bloqueiam
a instalação. Em caso de bloqueio, preserve os arquivos e informe o erro ao
responsável técnico. Não altere o OneDrive nem redirecione pastas.

Atalhos na área de trabalho da conta que instalou:
- Troca de Lojas AFM-3000: gerenciador com -Sistema AFM, Shell32.dll,46.
- Troca de Lojas SGL-3000: gerenciador com -Sistema SGL, Shell32.dll,46.
- ARQ CLIENTES - AFM-3000: C:\AFM-3000\ARQ-CLIENTES\, Shell32.dll,120.
- ARQ CLIENTES - SGL-3000: C:\SGL-3000\ARQ-CLIENTES\, Shell32.dll,121.

Atalhos novos habilitam troca e cadastro automático por padrão conforme
as opções do instalador. As opções reconhecidas dos legados são preservadas.

5. OPERAÇÃO DO GERENCIADOR

Confira sistema e raiz antes de operar. Escolha outro sistema abrindo o
atalho correspondente. Sem parâmetro, o padrão é AFM. -Sistema AFM ou SGL
escolhe a raiz oficial. -BasePath reconhece as raízes oficiais e admite
raiz física local de laboratório. Caminho personalizado sem -Sistema
usa o contexto AFM legado. Conflito com a outra raiz oficial bloqueia.
-HabilitarTroca habilita X e -HabilitarCadastroAutomatico habilita A.
-SemMenu exibe o painel inicial, -Demo impede mutações em bases reais,
-Ascii ajusta bordas e -Pagina escolhe a página inicial.

- Setas ou WASD movem o foco, Enter seleciona. P/N ou PageUp/PageDown
  paginam, R atualiza e Q/Esc sai. A loja ativa fica verde.
- C, depois M ou I: cadastro manual ou importação de INI preservado.
  Confirme CADASTRAR. São gravados CSV e backup.
- C, depois A: confira a prévia da ARQ solta. Se habilitado, confirme
  ORGANIZAR para preservar o INI, mover a ARQ e cadastrar.
- T simula a troca. X, se habilitado, troca o Junction após confirmação
  no formato TROCAR 02, usando o número da loja selecionada.
- E exige seleção explícita por Enter. Use 1/C para excluir apenas o
  cadastro, inclusive com pasta ausente, ou 2 para excluir também a ARQ
  física. Digite o CNPJ exato de 14 dígitos. Q cancela. A ativa é protegida.
  Só a ARQ autorizada é removida. O diretório pai só é removido se vazio.
  Os cadastros restantes são renumerados na ordem anterior.
- V consulta pendências em modo somente leitura, sem retomar operações.

6. SEGURANÇA, DIAGNÓSTICO E CONTINGÊNCIA

O caminho físico dos executáveis identifica o sistema. Um processo
comprovadamente da outra raiz oficial não bloqueia por si só. Caminho
incerto, origem desconhecida ou falha na consulta bloqueia. Acesso
exclusivo é momentâneo. ABCFARMA.DAT tem exceção somente na troca por
Junction, nunca na instalação, cadastro automático ou exclusão física.

O arquivo troca_execucao.lock reserva mutações por raiz. Cada sessão
mantém reserva compartilhada em ccp_troca_arq_distribuicao.lock, inclusive
quando ociosa. O instalador exige exclusividade e coordena versões legadas.

Em falha, preserve logs, CSV, backup, temporários e troca_pendente.txt,
exclusao_pendente.txt ou instalacao_pendente.txt no CONFIG do sistema.
Consulte V se o gerenciador abrir. Se a distribuição estiver incompleta,
preserve ccp_troca_arq_distribuicao_pendente.txt junto aos scripts e o
distribuicao.json na CONTINGENCIA. Encaminhe ao responsável técnico sem
expor dados. Não apague locks ou journals para liberar uso. Não restaure
cadastro para base parcialmente removida. Backup do CSV e contingência
de scripts não recuperam DATs. Dados, scripts e atalhos não formam uma
transação única.

7. HISTÓRICO CONSOLIDADO

- v2.3.0 / instalador v1.3.1: validação da Área de Trabalho no OneDrive
  para criação, atualização e backup de atalhos.
- v2.3.0 / instalador v1.3.0: AFM e SGL, processos por caminho físico,
  isolamento por raiz, distribuição compartilhada e quatro atalhos.
- v2.2.1 / instalador v1.2.1: atalho ARQ CLIENTES com ícone 194,
  atualização de v2.1 e v2.2 com contingência.
- v2.2 / instalador v1.2: exclusão cadastral/física, proteção da ativa,
  renumeração, CNPJ na confirmação, diagnóstico e atualização da v2.1.
- v2.1 FINAL / instalador v1.1: instalação inicial com LOJA 01 e validação
  de ambiente existente. RC3 introduziu cadastro A. RC3.1 ajustou seleção.
  RC3.2 isolou a exceção ABCFARMA.DAT na troca. RC3.3 repassou BasePath ao INI-F.
- RC1 registrou importação I e troca real. RC2 ajustou identificação e
  texto. v1.9 foi referência anterior. Histórico v1.x por cópia e v2.0
  por Junction. O resolvedor INI-F permanece na v0.1.

Distribuição para a equipe de suporte técnico da CCP Informática.
