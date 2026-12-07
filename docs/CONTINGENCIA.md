# Contingência e diagnóstico

[Voltar ao README](../README.md)

![Estados de contingência](assets/contingencia.svg)

## Resposta imediata

Feche AFM e gerenciador; impeça acessos externos. Não apagar registros ou links, não executar exclusão recursiva, não recriar ARQ às cegas. Preserve logs, CSV, registros e backup externo. Abra gerenciador sem habilitação de troca e use V para diagnóstico. Se ARQ não estiver confirmada, não abra o AFM.

## Estados de troca

| Estado | ARQ | Anterior | Preparado | Registro |
|---|---|---|---|---|
| Normal | Junction válido | Ausente | Ausente | Ausente |
| 05-A | Ausente | Origem | Destino | Presente |
| 05-B | Destino | Origem | Ausente | Presente |
| 05-C | Destino | Ausente | Ausente | Presente |
| INCONSISTENTE | Variável | Variável | Variável | Inválido ou estado não previsto |

A opção V classifica somente após verificar os caminhos, padrão dos auxiliares, correspondência com lojas cadastradas e destinos físicos. O diagnóstico mantém aviso de bloqueio enquanto houver registro. Não é um assistente de reparo.

Registro de troca: `TROCA_ARQ\CONFIG\troca_pendente.txt`, seis linhas de chave/valor: `INICIO`, `JUNCTION`, `ORIGEM`, `DESTINO`, `LINK_ANTERIOR`, `LINK_PREPARADO`. Os nomes auxiliares compartilham o mesmo GUID. Um registro inconsistente não autoriza operação.

## Coleta somente leitura (suporte)

```powershell
$base = 'C:\AFM-3000'
Get-Item -LiteralPath (Join-Path $base 'ARQ') -Force -ErrorAction SilentlyContinue | Format-List FullName,LinkType,Target
Get-ChildItem -LiteralPath $base -Force | Where-Object { $_.Name -like '_CCP_TROCA_*' } | Format-List FullName,LinkType,Target
Get-ChildItem -LiteralPath (Join-Path $base 'TROCA_ARQ\CONFIG') -Force
Get-ChildItem -LiteralPath (Join-Path $base 'TROCA_ARQ\LOGS') -File | Sort-Object LastWriteTime -Descending | Select-Object -First 5
```

Verifique registros e destinos reais, preserve as evidências e compare com a origem/destino informados. Em 05-C, a recuperação manual foi validada em ambiente isolado: confirmação física do novo Junction, ausência de auxiliares, conferência das bases e arquivamento do registro antes de retomar a operação. Em produção, não arquivar pendência sem análise técnica e backup. Não há procedimento automático homologado para 05-A ou 05-B. Não fornecer comando genérico de remoção de pendências como solução.

## Falha de instalação

`instalacao_pendente.txt` registra origem, destino e início. O instalador também escreve `troca_pendente.txt` com marcador de instalação inicial pendente para bloquear operações. Esse formato não é o journal de troca de seis linhas e pode aparecer como inconsistente em V. O instalador tenta restaurar a ARQ física em falha tratada, mas se não conseguir mantém evidências e solicita suporte. Não executar novamente sobre pendência sem análise.

## Limitações de teste

Classificação 05-A/B/C e registro inválido testados; recuperação manual 05-C testada. Rollback automático sob falha induzida não testado por decisão de encerramento. Não há prova de integridade binária de todos os DATs: conferências estruturais e contagens não equivalem a hash completo de bases.
