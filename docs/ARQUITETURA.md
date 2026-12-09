# Arquitetura vigente — v2.3.0 multissistema

| Componente | Contrato |
|---|---|
| CCP_TROCA_LOJAS.ps1 | Interface e operações de cadastro, troca, exclusão e diagnóstico |
| CCP_TROCA_ARQ_Contexto.ps1 | Identidade AFM/SGL, raízes oficiais, validação física de caminhos, classificação de processos |
| CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1 | INI-F v0.1. Mesmo conteúdo da versão anterior, sob nome definitivo |
| Instalar_TROCA_LOJAS.ps1 | Detecção, provisionamento, migração de scripts e atalhos por COM, com contingência |

Cada raiz oficial C:\AFM-3000 ou C:\SGL-3000 contém seu Junction ARQ, ARQ-CLIENTES, CSV, backups, logs, temporários e journals. Identificadores iguais podem coexistir. O lock troca_execucao.lock é exclusivo por raiz. A distribuição de código em C:\TOOLSCCP\TROCA_LOJAS é compartilhada.

-Sistema AFM ou SGL seleciona a raiz oficial se -BasePath for omitido. Sem parâmetros o padrão é AFM. BasePath sozinho identifica uma raiz oficial ou usa AFM como contexto legado fora dela. Uma raiz personalizada física pode usar contexto explícito. Combinações conflitantes, aliases ambíguos e reparse points fora do contrato bloqueiam. O contexto permanece fixo até a saída. O gerenciador também aceita -SemMenu, -Demo, -Ascii, -Pagina, -HabilitarTroca e -HabilitarCadastroAutomatico.

Processos relevantes são consultados por CIM e classificados por caminho físico. Apenas um processo comprovadamente sob a outra raiz oficial é dispensado. Caminho incerto ou consulta que falha bloqueiam. ABCFARMA.DAT conserva a exceção somente na troca por Junction.

A distribuição adquire o mutex global, depois o lock exclusivo ccp_troca_arq_distribuicao.lock, as reservas dos scripts legados e os locks das raízes configuradas, seguidos pelos das novas raízes a provisionar. Os recursos são liberados em ordem inversa. Gerenciadores mantêm reserva compartilhada desde a abertura até a saída. Consulte [Segurança](SEGURANCA.md) e [Contingência](CONTINGENCIA.md).

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

# Arquitetura técnica

[Voltar ao README](../README.md)

![Componentes](assets/arquitetura.svg)

## Componentes

| Arquivo | Responsabilidade |
|---|---|
| `Instalar_TROCA_LOJAS.ps1` | Provisionamento, validação AFM, distribuição e atalho |
| `CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1` | Interface, cadastro, exclusão, renumeração, troca e diagnóstico |
| `CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1` | Resolver pasta física única por identificador lógico, somente leitura |
| `SHA256_PS1.txt` | Integridade dos três scripts |

## Estrutura vigente

```text
C:\AFM-3000\
  GERENCIA.EXE
  BOCA.EXE
  ARQ                     (Junction)
  ARQ-CLIENTES\
    <CNPJ ou nome legado>\ARQ\
      CCPinfo.ini
      CCPinfo-ORG.ini
      AFM7000.DAT
      ...
    ARQ\                  (entrada temporária para cadastro A)
  TROCA_ARQ\
    lojas_map.csv
    lojas_map.csv.bak_<data>_<id>  (quando criado)
    CONFIG\
      initialized.flag
      troca_execucao.lock
      troca_pendente.txt          (quando pendente)
      instalacao_pendente.txt     (migração ou distribuição pendente)
      exclusao_pendente.txt       (JSON de exclusão física)
    LOGS\
      Instalacao_<id>.log
      Troca_Lojas_<yyyy-MM-dd>.log
      Cadastro_Automatico_<yyyy-MM-dd>.log
      Exclusao_Lojas_<yyyy-MM-dd>.log
C:\TOOLSCCP\TROCA_LOJAS\
  CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1
  CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1
  CONTINGENCIA\v1.2.1_<data>_<GUID>\ (scripts, atalho anterior e distribuicao.json)
```

Junctions temporários de troca são irmãos de ARQ, não subdiretórios das bases: `_CCP_TROCA_ANTERIOR_<GUID>` e `_CCP_TROCA_PREPARADO_<GUID>`. O identificador tem 32 dígitos hexadecimais minúsculos. Não confundir esses links com diretórios físicos.

## Contratos

CSV UTF-8, cabeçalho literal `LOJA,CNPJ,NOME`. LOJA tem dois dígitos (cadastro interativo 01–99), CNPJ 14 dígitos, ambos únicos; nome não vazio. O cadastro usa arquivo temporário validado, backup e verificação de mudança concorrente antes da substituição. Exemplo exclusivamente ilustrativo:

```csv
LOJA,CNPJ,NOME
01,00000000000001,LOJA EXEMPLO A
02,00000000000002,LOJA EXEMPLO B
```

INI: seção `[Empresa]`, chaves `NomeLoja` e `CNPJ`. O resolvedor compara nomes de diretórios de 11 a 14 dígitos, preenchendo zeros à esquerda; não valida dígito verificador, não consulta conteúdo de DAT ou INI para resolver o caminho. Rejeita ausência, duplicidade lógica e links inesperados. Nomes legados não são renomeados. O INI-F não oferece suporte a identificadores alfanuméricos nesta versão.

## Parâmetros

| Gerenciador | Efeito |
|---|---|
| `-BasePath` | Raiz AFM; padrão C:\AFM-3000; explicitamente repassada ao resolvedor desde RC3.3 |
| `-HabilitarTroca` | Disponibiliza troca X |
| `-HabilitarCadastroAutomatico` | Autoriza gravação do cadastro A; sem ele, apenas prévia |
| `-SemMenu` | Exibição sem loop interativo |
| `-Ascii` | Bordas ASCII |
| `-Demo` | Demonstração com cadastros em memória; troca real desabilitada |
| `-Pagina` | Página solicitada (1–9999) |

Resolvedor: `-BasePath`, `-CNPJ` obrigatório, `-SomenteFuncoes` para carregamento sem consulta. Instalador: dois switches de habilitação do atalho, ambos verdadeiros por padrão; raiz fixa.

## Funções de referência

| Função | Componente / papel |
|---|---|
| `Read-LojaMap`, `Save-LojaCadastro` | Leitura e atualização validada do CSV |
| `Read-INI-Empresa`, `Get-AutoCadastroPlan`, `Invoke-CadastroAutomatico` | Identidade, plano e execução do cadastro A |
| `Resolve-PastaFisicaINI-F` | Resolução única de pasta |
| `Get-CurrentArq`, `Get-LojaStatus` | Identificação da base ativa e estados |
| `Test-ExclusiveAccess`, `Invoke-PreValidarTroca` | Verificação de arquivos e condições |
| `Invoke-TrocaReal` | Lock, confirmação, troca, tratamento de falhas |
| `Get-DiagnosticoPendencia`, `Invoke-DiagnosticoPendencia` | Classificação e apresentação somente leitura |
| `Read-UICommand`, `Show-Overview`, `Write-MenuKeys` | Interface de console |
| `Initialize-Afm`, `Assert-AfmClosed` | Instalador: provisionamento e processo por caminho |

## Limites de arquitetura

Não é sincronizador FTP, não baixa backups, não é motor COBOL e não administra sessões remotas. O SyncBack, descompactador, allowlist e USER_ARQ pertencem ao histórico e não são dependências do pacote v2.2. A troca usa duas renomeações; não é transação atômica única do sistema de arquivos. Existe intervalo em que ARQ pode estar ausente. O journal e o rollback tratado reduzem o risco, mas não garantem recuperação de toda interrupção.

## Exclusão e identidade na v2.2

E exige seleção explícita por ENTER. CNPJ identifica a loja; LOJA é número de apresentação reorganizado por ordem numérica anterior, de 01 a NN. A chave de seleção LOJA|CNPJ é limpa após sucesso e o foco é reconciliado pelo CNPJ. T e X também limpam explicitSelection quando limpam selectedKey.

Somente cadastro: reescrita integral validada, comparação concorrente, File.Replace com backup e conferência posterior. Aceita pasta ausente sem criar diretórios. Save-LojaCadastro continua exclusivo para inclusão; M/I coordenam sua gravação com o lock e tratam bloqueios localmente.

Cadastro e base física: resolve CNPJ pelo INI-F, valida ancestrais, árvore física, processo e acesso exclusivo sem exceção ABCFARMA.DAT. Move somente a ARQ autorizada para `ARQ-CLIENTES\_CCP_EXCLUSAO_<GUID>` no mesmo volume; confirma CSV e backup antes da remoção manual sem seguir links. Remove o pai original somente se vazio. O Junction ativo e bases sobreviventes não são movimentados.

Journal JSON `exclusao_pendente.txt`: VERSAO, ID, INICIO, FASE, CNPJ, ORIGEM, TEMPORARIO, ATIVA, MAPA, BACKUP, HASH_ANTES e HASH_DEPOIS. Fases: PREPARADA, MOVIDA, CSV_CONFIRMADO, REMOVENDO, REVERTIDA e CONCLUIDA. A gravação usa temporário, flush e substituição; não constitui transação única com diretórios. Falha anterior à remoção e com CSV original comprovado permite tentar devolver a ARQ completa. Após remoção iniciada, não se restaura cadastro para base incompleta. V somente consulta.

## Distribuição v1.2

A configuração de produção continua fixa. Get-DistributionPlan reconhece somente hashes homologados v2.1/v2.2 e atalhos padronizados. Initialize-Afm mantém o lock através do callback Install-Distribution, inclusive após validação de instalação existente. Os scripts e o atalho anteriores são copiados/verificados em CONTINGENCIA antes da publicação. A distribuição registra instalacao_pendente.txt e o bloqueio compatível troca_pendente.txt; o formato de instalação não é o journal de troca.

Atalho é preparado no próprio diretório da área de trabalho e substituído atomicamente; switches e propriedades existentes reconhecidas são preservados. A v2.1 da raiz de scripts só é removida após distribuição validada e cópia de contingência verificada. Nenhuma rotina de atualização regrava CSV, INIs, bases ou o Junction. Logs anteriores são mantidos, com novo log da instalação. Uma falha parcial exige análise manual; não há rollback automático da distribuição.

## Adendo v2.2.1 / instalador v1.2.1

O gerenciador muda somente nome do arquivo e rótulo visual; funções e motor homologado permanecem idênticos. O mapa hashesAnteriores do instalador reconhece separadamente v2.1 FINAL e v2.2 pelos respectivos hashes homologados, validando e arquivando todas as versões anteriores presentes antes de removê-las da raiz.

Get-ClientsShortcutPlan valida ARQ CLIENTES.lnk junto ao preflight do atalho do gerenciador. Seu alvo é a ARQ-CLIENTES da raiz AFM, sem argumentos, com ícone Shell32.dll,194. IconLocation é definido como `%SystemRoot%\System32\shell32.dll,194`; comparações aceitam expansão equivalente. Atalhos compatíveis são preservados byte a byte e copiados à contingência quando já existentes.

Publish-ClientsShortcut usa o mesmo WScript.Shell, prepara o .lnk na área de trabalho e publica por movimentação sem sobrescrita. Instalação nova, atualização e reinstalação passam pela mesma rotina. O plano é revalidado sob lock; o journal de distribuição registra ATALHO_CLIENTES e DESTINO_CLIENTES. Falhas na publicação de qualquer atalho mantêm a contingência e as pendências, sem desfazer a migração de base já validada. A limpeza das versões antigas só ocorre depois dos dois atalhos.
