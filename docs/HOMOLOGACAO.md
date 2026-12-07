# Registro de homologação — 07/12/2026

[Voltar ao README](../README.md)

Evidências: testes e confirmações do responsável na conversa de desenvolvimento; código e checkpoint do pacote oficial. Não foram reproduzidos neste ambiente Linux. A tabela diferencia evidência explícita e aceite geral.

| Etapa | Versão | Resultado / evidência |
|---|---|---|
| 01 | RC3 | Prévia A e bloqueio de gravação demonstrados; cancelamento Q não mostrado isoladamente |
| 02 | RC3 | Cadastro automático real confirmado pelo operador (checklist) |
| 03 | RC3 | Simulação aprovada; seleção azul persistente motivou revisão visual |
| 03.1 | RC3.1 | Limpeza de seleção e mensagem aprovadas pelo operador |
| 04 | RC3.1 | Instalação, ícone e abertura comprovados por prints |
| 05.1 | RC3.1 | Bloqueio por processo confirmado pelo operador |
| 05.2 | RC3.2 | ABCFARMA dispensado; ABCPROD bloqueado durante X, sem renomear Junction (print) |
| 06/07 | RC3.2 | Troca real e retorno, AFM e arquivos de usuário confirmados pelo operador |
| 08.1 | RC3.3 | BasePath corrigido; duas lojas isoladas e Junction OK (print) |
| 08.2 | RC3.3 | Pré-validação isolada, exceção nas duas bases (print) |
| 08.3–08.5 | RC3.3 | Diagnósticos 05-A/B/C demonstrados |
| 08.6 | RC3.3 | Registro inconsistente reconhecido (print) |
| 08.7 | RC3.3 | Restauração do registro, conferência física, arquivamento e retorno normal confirmados |
| 08.8 | RC3.3 | Rollback automático sob falha induzida dispensado por decisão explícita |
| Distribuição | v2.1 / instalador anterior | Falhou em ambiente novo por ausência de ARQ-CLIENTES |
| Instalação nova | v2.1 / instalador v1.1 | Migração, LOJA 01, atalho, parâmetros habilitados, JUNCTION OK e menu principal colorido demonstrados em prints finais |
| Reinstalação | instalador v1.1 | Aceita no encerramento geral; sem saída específica de segunda execução |

## Limites do aceite

A campanha demonstrou uso operacional da v2.1 com instalação inicial. As trocas bidirecionais foram testadas na RC3.2; RC3.3 corrige BasePath e recebeu testes isolados. A consolidação visual preservou o motor. Não declarar troca real executada na RC3.3 isolada nem na final sem evidência específica. Nos testes de V a troca real estava desabilitada; o aviso foi observado, mas não se tentou X com pendência nesses cenários. O submenu de cadastro colorido consta no código, sem captura final específica. Falha de instalação com rollback não foi induzida. Não foi demonstrada compatibilidade com todas as versões Windows.

## Critério de manutenção

Não reabrir bateria de testes já aprovada sem mudança de risco. Para alterações futuras, revisar somente fluxos afetados e registrar cenário, versão, entrada, resultado e evidência. O aceite de 07/12/2026 encerra esta etapa com ressalvas, não certifica ausência de defeitos.
