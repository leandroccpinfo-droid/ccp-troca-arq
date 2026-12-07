# 70 — Troca de Lojas AFM-3000 — baseline vigente

**Responsável:** Leandro Vilela · **Estado:** CONCLUÍDO / OPERACIONAL (com ressalvas) · **Data:** 07/12/2026

Gerenciador v2.1, instalador v1.1, resolvedor INI-F v0.1. Pacote oficial: `CCP_TROCA_ARQ_AFM3000_v2.1_Instalador_v1.1.zip`. A versão anterior FREEZE é apenas histórica. Não reutilizar USER_ARQ, allowlist ou LOJAS como modelo vigente. A base física fica em `C:\AFM-3000\ARQ-CLIENTES`, o cadastro em `TROCA_ARQ\lojas_map.csv`, e ARQ é Junction. A instalação em `C:\TOOLSCCP\TROCA_LOJAS` cria atalho Shell32.dll,46. Instalação inicial identifica cliente, move ARQ inteira, cadastra LOJA 01 e cria marcador somente após validação. M/I atualizam CSV; A organiza ARQ solta, mediante confirmação. Troca por Junction preserva os arquivos de usuário de cada base. ABCFARMA.DAT é exceção exclusiva na troca. V somente diagnóstico. Teclas ciano, descrições brancas, loja ativa verde, seleção azul, foco ciano.

## Documentação canônica complementar

- [Arquitetura e contratos](ARQUITETURA.md)
- [Instalação](INSTALACAO.md)
- [Operação](OPERACAO.md)
- [Segurança](SEGURANCA.md)
- [Contingência](CONTINGENCIA.md)
- [Homologação e ressalvas](HOMOLOGACAO.md)
- [Histórico de versões](../CHANGELOG.md)

## Checkpoint de encerramento

Instalação nova final comprovada. Aceite operacional concedido pelo responsável. Rollback automático sob falha induzida dispensado; recuperação manual limitada ao 05-C; demais limitações em HOMOLOGACAO.md. Reinstalação aceita no encerramento geral, sem registro individual. Nenhum desenvolvimento adicional autorizado nesta baseline. Próximo passo: manutenção sob demanda, sem refazer a homologação integral. Fonte histórica preservada em `historico/`.
