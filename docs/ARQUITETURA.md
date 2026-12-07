# Arquitetura técnica

[Voltar ao README](../README.md)

![Componentes](assets/arquitetura.svg)

## Componentes

| Arquivo | Responsabilidade |
|---|---|
| `Instalar_TROCA_LOJAS.ps1` | Provisionamento, validação AFM, distribuição e atalho |
| `CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1` | Interface, cadastro, pré-validação, troca e diagnóstico |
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
      instalacao_pendente.txt     (quando pendente)
    LOGS\
      Instalacao_<id>.log
      Troca_Lojas_<yyyy-MM-dd>.log
      Cadastro_Automatico_<yyyy-MM-dd>.log
C:\TOOLSCCP\TROCA_LOJAS\
  CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1
  CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1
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

Não é sincronizador FTP, não baixa backups, não é motor COBOL e não administra sessões remotas. O SyncBack, descompactador, allowlist e USER_ARQ pertencem ao histórico e não são dependências do pacote v2.1. A troca usa duas renomeações; não é transação atômica única do sistema de arquivos. Existe intervalo em que ARQ pode estar ausente. O journal e o rollback tratado reduzem o risco, mas não garantem recuperação de toda interrupção.
