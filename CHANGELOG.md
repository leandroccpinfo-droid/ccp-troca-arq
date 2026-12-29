# Histórico de versões

## v2.3.0 FINAL + instalador v1.3.1 — em revisão

- Issue #5. A validação dos atalhos passa a reconhecer diretórios de nuvem na Área de Trabalho oficial vinculada ao OneDrive da conta atual. A verificação física dos arquivos de atalho e dos diretórios operacionais permanece em vigor.
- Manifesto SHA-256 atualizado. Gerenciador, contexto multissistema e resolvedor INI-F preservados byte a byte.
- Manutenção emergencial sem testes prévios. Validação operacional no cliente pendente. A distribuição original v2.3.0 permanece intacta.

## v2.3.0 FINAL + instalador v1.3.0 — 09/12/2026

- Issue #3, branch feature/3-multissistema-v2.3. AFM e SGL usam contexto fixo, processos por caminho físico e estado isolado por raiz.
- Instalação individual ou conjunta, atualização verificada dos legados, reinstalação, inclusão posterior e quatro atalhos.
- Homologação operacional aprovada pelo responsável técnico. Os blocos A, B e C registraram 35, 35 e 14 aprovações. Os 84 resultados podem incluir cenários repetidos.
- Resolvedor INI-F v0.1 preservado byte a byte. Pacote CCP_TROCA_ARQ_v2.3.0.zip preparado localmente, com publicação pendente.

## v2.2.1 + instalador v1.2.1 — 08/12/2026
- **Encerramento em 08/12/2026: concluída, homologada e operacional; publicação pendente.** Operador confirmou atualização v2.1 → v2.2, reinstalação v2.2, atualização v2.2 → v2.2.1, ARQ CLIENTES com ícone 194, abertura do diretório correto e reinstalação v2.2.1 com preservação do ambiente.
- Evidência atual: confirmação do operador, sem novas capturas fornecidas para inspeção visual independente. Figuras documentais são ilustrativas; evidências visuais históricas permanecem identificadas no registro de homologação.
- Acumulado: **59 cenários automatizados aprovados nas respectivas etapas** (21 exclusão + 10 cadastro/seleção + 17 instalador v1.2 + 11 adendo v1.2.1). Não houve nova execução funcional neste encerramento; somente documentação e integridade do ZIP, sem alterações nos scripts ou em seus hashes.

- Adendo de distribuição: atalho ARQ CLIENTES.lnk via WScript.Shell para C:\AFM-3000\ARQ-CLIENTES\, IconLocation `%SystemRoot%\System32\shell32.dll,194`.
- Atalho criado em instalação nova, atualização e reinstalação; existente compatível preservado byte a byte. Divergência bloqueia antes da migração; concorrência, contingência e falhas integram lock/journals do instalador.
- Atualização reconhece os hashes homologados dos gerenciadores v2.1 e v2.2; ambos são preservados em contingência antes da substituição. Gerenciador v2.2.1 muda somente nome e identificação visual; motor e resolvedor v0.1 inalterados.
- O aceite anterior da atualização v2.1 → v2.2 e reinstalação foi ampliado pela confirmação operacional acima. A execução real foi informada pelo operador; o agente não executou instalação real.
- Na etapa de desenvolvimento, o agente validou o adendo por sintaxe PowerShell 5.1, integridade e testes direcionados de atalhos/versões, sem repetir os 48 cenários anteriores. A homologação operacional posterior foi confirmada pelo operador. Sem commit, push ou publicação.

## v2.2 + instalador v1.2 — 08/12/2026

- E: exclusão cadastral ou cadastral/física por CNPJ, proteção da ativa, renumeração por ordem numérica e preservação de bases sobreviventes.
- Temporário no mesmo volume, journal de exclusão, diagnóstico V somente leitura e bloqueios compartilhados. ABCFARMA.DAT continua exceção exclusiva da troca.
- Confirmação exige apenas o CNPJ exato de 14 dígitos; Q cancela. M/I tratam lock/pendência localmente; T/X limpam seleção explícita após sucesso.
- Gerenciador renomeado para v2.2; resolvedor INI-F v0.1 preservado byte a byte.
- Instalador v1.2: instalação nova, atualização verificada da v2.1, contingência de scripts/atalho, preservação de configuração e reinstalação v2.2 sob lock.
- Homologação funcional informada pelo operador em 08/12/2026: exclusões, pasta ausente, proteção da ativa, renumeração, recadastro, confirmação por CNPJ e troca real após renumeração.
- Distribuição validada por testes sintéticos direcionados; entrada de produção, atualização da instalação existente e queda real de energia/processo não executadas. Evidências e limites em HOMOLOGACAO.md.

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
