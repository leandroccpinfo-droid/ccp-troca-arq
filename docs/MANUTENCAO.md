# Manutenção, integridade e distribuição

[Voltar ao README](../README.md)

## Componentes da v2.2.1

Gerenciador v2.2.1, instalador v1.2.1 e resolvedor INI-F v0.1. Os três PS1 ficam na raiz; a dependência usa PSScriptRoot. Gerenciador, instalador e testes usam UTF-8 com BOM e CRLF. O resolvedor mantém seu formato original UTF-8 sem BOM e LF; `.gitattributes` preserva os bytes dos PS1. A baseline v2.1 permanece no histórico Git; `docs/historico/` não deve ser reescrito como especificação atual.

Pacote local: `dist/CCP_TROCA_ARQ_AFM3000_v2.2.1_Instalador_v1.2.1.zip`. Contém somente os três scripts, SHA256_PS1.txt, README, CHANGELOG, CONTRIBUTING, SECURITY e docs. Não contém bases, estado operacional ou scripts antigos de cliente. A criação do ZIP não constitui publicação.

## Ordem obrigatória dos hashes

1. Finalizar o gerenciador v2.2.1 e conferir que o resolvedor v0.1 permanece inalterado.
2. Calcular SHA-256 desses dois arquivos e atualizar o mapa `$hashes` do instalador.
3. Preservar `$hashesAnteriores` com os hashes homologados da v2.1 e v2.2, sem recalculá-los a partir de arquivos divergentes.
4. Finalizar o instalador e calcular seu SHA-256.
5. Gerar SHA256_PS1.txt com os três scripts; não há hash autorreferente embutido no instalador.
6. Criar o ZIP e verificar os hashes dos bytes arquivados contra o manifesto.

```powershell
Get-ChildItem -LiteralPath . -Filter '*.ps1' -File | Get-FileHash -Algorithm SHA256
```

Hash não substitui assinatura digital nem comprova procedência. Nunca alterar hashes para aceitar um arquivo anterior modificado.

## Testes e revisão

O repositório contém `tests/Test-ExclusaoFisica.ps1`, `tests/Test-AjustesCadastroSelecao.ps1`, `tests/Test-InstaladorV12.ps1` e `tests/Test-Integridade.ps1`. Executar em Windows PowerShell 5.1. O teste do instalador requer WScript.Shell/COM, volume local NTFS para fixtures e checkout Git contendo a baseline v2.1. A fixture v2.2 reverte somente nome/rótulo da v2.2.1 e só é aceita se reproduzir exatamente o hash v2.2 homologado. Esses testes não acompanham o ZIP operacional.

Testes do instalador extraem funções por AST e usam TEMP; a entrada do instalador mantém caminhos fixos de produção. Não usar o instalador como ferramenta genérica para criar ambientes de teste. Não repetir bateria funcional já homologada sem alteração de risco; documentar separadamente execução automatizada, revisão estática, confirmação do operador e limitações.

## Contingência e publicação futura

O instalador arquiva os scripts instalados e o atalho antes de publicar a atualização, sob lock e journal. Não apagar CONTINGENCIA nem pendências para desbloquear uma atualização incompleta. Suporte deve analisar e preservar evidências; restauração de scripts não reverte exclusão física de bases.

Nenhuma publicação foi autorizada/executada neste bloco. Para release futura, revisar autorização corporativa, privacidade, licença, evidências, hashes e conteúdo do pacote antes de criar tag/release ou enviar arquivos. Não gerar distribuição a partir de diretórios de dados de clientes. O pacote pretendido não é EXE nem multissistema.

Não há licença pública definida. Materiais do AFM e dados de clientes não fazem parte da distribuição.

Para validar somente o adendo, use powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-InstaladorV12.ps1 -Only '^ADENDO'. O filtro executa 11 cenários próprios e não repete os 48 anteriores. Test-Integridade.ps1 valida manifesto, hashes internos, os dois hashes anteriores e sintaxe. A homologação operacional das entregas v2.2/v1.2 e v2.2.1/v1.2.1 foi confirmada pelo operador em 08/12/2026. Total acumulado de 59 cenários aprovados nas respectivas etapas, sem nova execução funcional neste encerramento. Estado concluído, homologado e operacional; publicação pendente. Evidência visual, confirmação do operador e execução automatizada permanecem diferenciadas em HOMOLOGACAO.md.
