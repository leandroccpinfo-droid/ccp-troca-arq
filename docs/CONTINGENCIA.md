# Contingência vigente — v2.3.0

Identifique sistema e raiz antes de coletar evidências. Preserve CONFIG, LOGS, CSV e backups, Junctions e diretórios temporários da raiz. V consulta o estado sem executar recuperação. Nunca restaure cadastro para uma base parcialmente removida.

Distribuição incompleta pode impedir a abertura pelo ccp_troca_arq_distribuicao_pendente.txt na pasta compartilhada. Preserve esse journal, as pendências das raízes e C:\TOOLSCCP\TROCA_LOJAS\CONTINGENCIA\distribuicao_<data>_<GUID>, incluindo distribuicao.json. Não apague journals ou locks para desbloquear. O responsável técnico deve verificar quais scripts e atalhos foram publicados e conferir ambos os ambientes. Não há rollback automático da distribuição nem transação única entre raízes, código e atalhos.

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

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

## Exclusão física v2.2

V despacha o JSON `CONFIG\exclusao_pendente.txt` antes do diagnóstico legado. Valida campos/caminhos, Junction, CSV e backup quando aplicável. Não modifica arquivos nem retoma a remoção.

| Estado apresentado | Significado observado |
|---|---|
| EXCLUSAO NAO EFETIVADA / REVERTIDA | CSV original, ARQ original presente e sem temporário; registro ainda bloqueia |
| EXCLUSAO ANTES DO CSV | CSV original, ARQ no temporário e origem ausente |
| EXCLUSAO COM LIMPEZA PENDENTE | CSV novo e temporário ainda presente, possivelmente parcial |
| EXCLUSAO COM REGISTRO RESIDUAL | CSV novo e sem ARQ/temporário, mas journal mantido |
| EXCLUSAO INCONSISTENTE | Registro inválido ou combinação não confirmada |
| EXCLUSAO SEM JOURNAL | Temporário encontrado sem journal correspondente |

Preserve registros e resíduos. Antes de iniciar a remoção irreversível, o código pode tentar devolver a ARQ completa somente com CSV original comprovado. Depois de remoção iniciada, não há restauração automática de base ou cadastro. A recuperação exige conferir conteúdo restante e evidências; nunca reintroduzir cadastro apontando para base incompleta. Mesmo uma reversão tratada mantém journal para análise.

## Distribuição v1.2.1 interrompida (base v1.2 preservada)

O instalador preserva scripts anteriores e atalho em `C:\TOOLSCCP\TROCA_LOJAS\CONTINGENCIA\v1.2.1_<data>_<GUID>`. O arquivo distribuicao.json identifica modo, atalho e argumentos. instalacao_pendente.txt referencia essa pasta; troca_pendente.txt também bloqueia por compatibilidade e pode ser classificado como inconsistente pelo diagnóstico legado.

Falha antes de publicar o atalho preserva o anterior; falha depois da publicação pode deixar o atalho novo com scripts novos válidos e versões anteriores ainda na raiz. Não é uma autorização de uso: os registros continuam bloqueando. Não há rollback automático da distribuição. O suporte deve validar hashes, atalho, pasta de contingência, registros e estado do AFM antes de decidir restaurar scripts ou concluir a atualização. Não renomear bases nem restaurar CSV para resolver um problema de distribuição.

V não é um reparador do instalador. Não apagar arquivos pendentes nem executar instalador antigo para contornar a proteção. Consulte INSTALACAO.md e HOMOLOGACAO.md.

Adendo ARQ CLIENTES: distribuicao.json e instalacao_pendente.txt identificam também ATALHO_CLIENTES e DESTINO_CLIENTES. O atalho anterior compatível, quando existia, é preservado como ARQ_CLIENTES_anterior.lnk. Falha durante sua criação mantém os bloqueios; pode haver atalho do gerenciador atualizado e ARQ CLIENTES ausente, ou ambos criados com pendência residual. Não excluir atalhos ou registros automaticamente para liberar uso. Atalho divergente no preflight impede mudanças; deve ser tratado pelo suporte sem sobrescrita automática.
