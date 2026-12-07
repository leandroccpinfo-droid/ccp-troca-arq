# Instalação e atualização

[Voltar ao README](../README.md)

![Fluxo do instalador](assets/instalacao.svg)

## Pré-requisitos

| Requisito | Condição |
|---|---|
| Sistema | Windows com Windows PowerShell 5.1 e suporte a Junction NTFS |
| Volume | C: em NTFS |
| AFM | Diretório físico `C:\AFM-3000`; GERENCIA.EXE e BOCA.EXE como arquivos físicos |
| Base | ARQ física existente na implantação inicial; Junction válido na reinstalação |
| Identidade | `CCPinfo.ini`, seção `[Empresa]`, `NomeLoja` e `CNPJ` |
| Permissões | Leitura, gravação, movimentação de diretórios, criação de Junction e atalho |
| Segurança | Backup externo confirmado, AFM e outros acessos encerrados |

A ferramenta não fornece executáveis AFM. Execute com a conta de destino do atalho e privilégios necessários. A política Bypass vale para o processo invocado; não é alteração global da política Windows.

## Instalação nova

1. Extraia o pacote completo. Mantenha os três PS1 na mesma pasta.
2. Confirme backup externo e ausência de usuários. Feche o AFM e o gerenciador.
3. Execute `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Instalar_TROCA_LOJAS.ps1"` na pasta extraída.
4. Confira o cliente, CNPJ e destino. Digite exatamente `INSTALAR` para autorizar.
5. Aguarde a mensagem `Instalacao concluida. Ambiente AFM validado.`
6. Abra o atalho e confira LOJA 01 verde, JUNCTION OK e os comandos habilitados.

A ARQ inteira é movida para `ARQ-CLIENTES\<CNPJ>\ARQ`. O INI original é preservado; se já existir CCPinfo-ORG.ini, a identidade deve corresponder. O instalador cria o mapa, valida a nova estrutura e só então grava initialized.flag. Em seguida instala os scripts e cria o atalho.

## Reinstalação

O instalador identifica ARQ como Junction e exige diretórios, mapa e marcador existentes. Resolve todas as lojas cadastradas e exige uma única correspondência com a base ativa. Não move novamente a ARQ nem recria CSV. Scripts ou atalhos de conteúdo/configuração divergentes bloqueiam a instalação; preserve os anteriores e trate a atualização explicitamente. Diretórios vazios compatíveis podem ser aceitos em instalação nova, mas estruturas parciais com dados são bloqueadas.

Não apague ARQ, ARQ-CLIENTES ou TROCA_ARQ para reinstalar. Uma falha na distribuição depois de uma migração válida pode permitir repetir o instalador, desde que a estrutura e as pendências sejam verificadas.

## Conferência somente leitura

```powershell
Get-Item -LiteralPath 'C:\AFM-3000\ARQ' -Force | Format-List FullName,LinkType,Target
Import-Csv -LiteralPath 'C:\AFM-3000\TROCA_ARQ\lojas_map.csv' -Encoding UTF8
Test-Path -LiteralPath 'C:\AFM-3000\TROCA_ARQ\CONFIG\initialized.flag'
```

O destino deve corresponder a uma loja do mapa; tipo Junction; marcador presente. Não publique a saída sem anonimização.

## Atalho

- Nome: CCP - Troca de Lojas AFM-3000
- Pasta de trabalho: `C:\TOOLSCCP\TROCA_LOJAS`
- Executável: `%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe`
- Ícone: `%SystemRoot%\System32\shell32.dll,46`
- Argumentos padrão: `-NoProfile -ExecutionPolicy Bypass -File "C:\TOOLSCCP\TROCA_LOJAS\CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1" -HabilitarTroca -HabilitarCadastroAutomatico`

O instalador aceita switches `-HabilitarTroca:$false` e `-HabilitarCadastroAutomatico:$false` para desabilitar os respectivos recursos no atalho. Divergência de configuração de atalho existente é bloqueada. Não use esse instalador para provisionar uma pasta de teste: o caminho AFM é fixo.

## Erros

| Mensagem/situação | Ação |
|---|---|
| ARQ-CLIENTES não encontrada ao abrir gerenciador | Usar instalador v1.1, não criar pastas avulsas como solução |
| AFM em execução ou caminho do processo não verificável | Fechar AFM e validar permissões; não finalizar à força |
| Arquivo indisponível para acesso exclusivo | Identificar e encerrar legitimamente o acesso; não ignorar o bloqueio |
| Estrutura parcial ou pendência | Acionar suporte; preservar registro e bases |
| SHA256 divergente | Obter pacote íntegro; não contornar a verificação |
| Atalho/script divergente | Preservar versão anterior; tratar atualização controlada |

Ver [Contingência](CONTINGENCIA.md). Não há desinstalador automático homologado; remover scripts não restaura a ARQ física.
