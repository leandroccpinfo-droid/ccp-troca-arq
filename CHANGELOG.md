# Histórico de versões

## v2.1 + instalador v1.1 — 07/12/2026

- Provisionamento de instalação nova, validação NTFS, executáveis e processos por caminho; migração ARQ e cadastro LOJA 01.
- Validação de ambiente existente e bloqueio de instalação parcial; locks, journal e log de instalação.
- Instalação nova demonstrada pelo responsável. Reinstalação aceita no encerramento geral, sem evidência individual.

## v2.1 FINAL — 07/12/2026

- Consolidação RC3.3; teclas em ciano e descrições em branco.
- Atalho habilita troca real e cadastro automático por padrão.
- Primeiro instalador distribuía scripts, mas não provisionava instalação nova; corrigido no instalador v1.1.

## RC3.3 — 07/12/2026

- Repasse explícito de BasePath no dot-sourcing do INI-F. Isolamento e classificação de contingências validados.

## RC3.2 — 07/12/2026

- Exceção nominal ABCFARMA.DAT na troca, não na migração física. Troca bidirecional e bloqueio de outro DAT validados.

## RC3.1 — 07/12/2026

- Limpeza da seleção visual após sucesso, preservação do foco e mensagens coerentes; correção do cabeçalho.
- Instalação padronizada em C:\TOOLSCCP\TROCA_LOJAS e atalho Shell32.dll,46.

## RC3 — 30/11/2026 (checkpoint registrado)

- Cadastro automático A, prévia, organização da ARQ solta, backup CSV e preservação de INI.

## Histórico anterior

RC1: cadastro via I e trocas reais registradas; RC2: identificação e textos, validação parcial. v1.9: referência operacional anterior. Gerações v1.x por cópia e v2.0 por Junction constam no [histórico legado](docs/historico/70_TROCA_LOJAS_AFM3000_LEGADO.md). O FREEZE histórico foi superado pela retomada explícita. Não aplicar caminhos e regras de usuário do legado à v2.1.
