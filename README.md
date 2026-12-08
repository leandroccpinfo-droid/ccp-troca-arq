# CCP — Troca de Lojas AFM-3000

**Gerenciador v2.2.1 · Instalador v1.2.1 · Resolvedor INI-F v0.1**
**Estado: CONCLUÍDA, HOMOLOGADA, OPERACIONAL E PUBLICADA em 08/12/2026.** O operador confirmou atualização v2.1 → v2.2, reinstalação v2.2, atualização v2.2 → v2.2.1, criação de ARQ CLIENTES com ícone 194, abertura do diretório correto e reinstalação v2.2.1, preservando o ambiente.

Evidências: confirmação operacional do operador; **59 cenários automatizados aprovados nas respectivas etapas** (21 + 10 + 17 + 11), sem nova execução funcional neste encerramento. Não foram anexadas novas capturas para inspeção visual independente; as figuras abaixo são ilustrativas. Detalhes e ressalvas em [Homologação](docs/HOMOLOGACAO.md).

Ferramenta Windows para alternar cópias secundárias de bases do AFM-3000 por Junction NTFS. O caminho `C:\AFM-3000\ARQ` aponta para uma base física em `ARQ-CLIENTES`; a troca não copia DATs.

![Arquitetura](docs/assets/arquitetura.svg)
![Interface ilustrativa, dados fictícios](docs/assets/interface.svg)

## Recursos

- Cadastro manual, importação de INI preservado e organização de ARQ recebida.
- Pré-validação, troca real mediante confirmação e resolução de pastas legadas.
- **E — Excluir:** somente cadastro ou cadastro e ARQ física; confirmação pelo CNPJ exato de 14 dígitos. Loja ativa protegida; renumeração pela ordem numérica anterior.
- Exclusão cadastral permitida com pasta ausente; CNPJs, nomes e bases sobreviventes preservados.
- CSV validado, backup, lock compartilhado, logs e diagnóstico de pendências somente leitura.
- Atualização da v2.1 ou v2.2 com integridade verificada e scripts/atalhos anteriores em contingência.
- Atalho **ARQ CLIENTES** na área de trabalho, para `C:\AFM-3000\ARQ-CLIENTES\`, ícone Shell32.dll,194; existente compatível preservado, divergente bloqueado.

## Instalação e atualização

### Download oficial

[Baixar CCP Troca de Lojas AFM-3000 v2.2.1 FINAL](https://github.com/leandroccpinfo-droid/ccp-troca-arq-afm3000/releases/download/v2.2.1/CCP_TROCA_ARQ_AFM3000_v2.2.1_Instalador_v1.2.1.zip)

[Consultar a Release v2.2.1](https://github.com/leandroccpinfo-droid/ccp-troca-arq-afm3000/releases/tag/v2.2.1)

Windows PowerShell 5.1, C: NTFS, AFM instalado em `C:\AFM-3000`, GERENCIA.EXE e BOCA.EXE, permissões e backup externo recuperável. Feche AFM, gerenciador e todos os acessos às bases.

Pacote local: **CCP_TROCA_ARQ_AFM3000_v2.2.1_Instalador_v1.2.1.zip**. Extraia todo o conteúdo para uma pasta local e confira `SHA256_PS1.txt` antes de executar:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Instalar_TROCA_LOJAS.ps1"
```

- Instalação nova: confirme `INSTALAR`; a ARQ original é preservada por movimentação integral e cadastro inicial.
- Atualização v2.1 ou v2.2: confirme `ATUALIZAR`. São aceitos apenas os scripts anteriores com hashes homologados. O instalador preserva dados e configuração do atalho, publica v2.2.1 e arquiva os scripts anteriores.
- Reinstalação v2.2.1: verifica integridade e mantém dados/configurações; não repete a migração.

A publicação dos scripts e dos dois atalhos ocorre sob lock, com cópia de contingência e registro persistente. Falhas deixam bloqueio para análise; não apague pendências para repetir a instalação. Veja [Instalação](docs/INSTALACAO.md).

## Documentação

| Documento | Conteúdo |
|---|---|
| [Instalação](docs/INSTALACAO.md) | Instalação nova, atualização, reinstalação e contingência de scripts |
| [Operação](docs/OPERACAO.md) | Cadastro, exclusão, renumeração e troca |
| [Arquitetura](docs/ARQUITETURA.md) | Componentes, contratos, journals e caminhos |
| [Segurança](docs/SEGURANCA.md) | Bloqueios, exceções e riscos residuais |
| [Contingência](docs/CONTINGENCIA.md) | Diagnóstico somente leitura e estados parciais |
| [Homologação](docs/HOMOLOGACAO.md) | Execuções, confirmação do operador e limites |
| [Manutenção](docs/MANUTENCAO.md) | Integridade, pacote e publicação autorizada |
| [Fonte técnica 70](docs/70_TROCA_LOJAS_AFM3000.md) | Referência vigente para continuidade |
| [Histórico](CHANGELOG.md) | Evolução; documentação original preservada em `docs/historico/` |

## Limitações e direitos

Locks e acesso exclusivo momentâneo não impedem novas aberturas por programas externos. Não existe transação única entre CSV, diretórios, scripts e atalho. V não recupera automaticamente. Falhas reais de processo/energia não foram induzidas. A homologação operacional informada pelo operador abrange os cenários confirmados; não certifica todas as versões Windows, permissões, processos ou falhas de disco. O agente não executou instalação real neste encerramento.

ABCFARMA.DAT é exceção exclusivamente na troca por Junction; exclusão física, instalação e cadastro A exigem acesso exclusivo também a esse arquivo. Não há multissistema nem distribuição EXE.

Não há licença pública de redistribuição definida. Não incluir bases, DATs, INIs, logs ou cadastros reais no repositório ou pacote. 
docs: registrar publicacao oficial da release v2.2.1
