# CCP — Troca de Lojas AFM-3000

**Gerenciador v2.1 · Instalador v1.1 · Resolvedor INI-F v0.1**  
Estado: operacional no cenário homologado · 07/12/2026  
Responsável técnico: Leandro Vilela — CCP_info

Ferramenta Windows para alternar bases locais do AFM-3000 utilizando Junction NTFS. Mantém as bases físicas separadas e direciona o caminho `C:\AFM-3000\ARQ` para a loja escolhida, sem copiar os DATs a cada troca.

![Arquitetura do gerenciador](docs/assets/arquitetura.svg)

![Interface ilustrativa com dados fictícios](docs/assets/interface.svg)

## Recursos

- Instalação inicial com identificação pelo INI, preservação da ARQ e cadastro da LOJA 01.
- Cadastro manual, importação de INI preservado e organização automática de ARQ recebida.
- Pré-validação sem gravação e troca real mediante confirmação digitada.
- Resolução de diretórios legados com zeros à esquerda; rejeição de ambiguidades.
- Diagnóstico de contingência somente leitura, logs e backups do cadastro.
- Atalho na área de trabalho, teclas em ciano e indicação da base ativa em verde.

## Instalação rápida

Requer Windows PowerShell 5.1, unidade C: NTFS, AFM instalado em `C:\AFM-3000`, `GERENCIA.EXE`, `BOCA.EXE`, ARQ existente e permissões necessárias. O teste documentado foi em Windows 11; outras versões não foram homologadas nesta campanha.

**Antes de instalar:** feche AFM, gerenciador e acessos à base; confirme backup externo recuperável. Extraia todos os arquivos do pacote oficial para uma pasta local. Abra o PowerShell nessa pasta, na conta que utilizará o atalho:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Instalar_TROCA_LOJAS.ps1"
```

Confira origem, destino e cliente. Em instalação nova, digite `INSTALAR` somente após confirmar o backup. Em ambiente já preparado, o instalador valida a estrutura sem migrar novamente a base. O atalho **CCP - Troca de Lojas AFM-3000** é criado em sua área de trabalho.

> O instalador não instala o AFM-3000, não fornece bases de clientes e não substitui backup. Não use a ferramenta com o AFM em execução. Em caso de pendência, não abra o AFM até confirmar a estrutura física.

## Documentação

| Documento | Conteúdo |
|---|---|
| [Instalação](docs/INSTALACAO.md) | Requisitos, instalação nova, reinstalação e conferência |
| [Manual de operação](docs/OPERACAO.md) | Atalhos, cadastro e troca |
| [Arquitetura](docs/ARQUITETURA.md) | Componentes, caminhos, contratos e parâmetros |
| [Segurança](docs/SEGURANCA.md) | Bloqueios, exceções e limites |
| [Contingência](docs/CONTINGENCIA.md) | Estados 05-A/B/C, diagnóstico e suporte |
| [Homologação](docs/HOMOLOGACAO.md) | Evidências, versões e limitações |
| [Manutenção e publicação](docs/MANUTENCAO.md) | Releases, integridade e revisão |
| [Histórico](CHANGELOG.md) | Evolução até v2.1 |
| [Fonte técnica CCP](docs/70_TROCA_LOJAS_AFM3000.md) | Baseline atual para continuidade |

## Limitações conhecidas

O rollback automático sob falha induzida não foi homologado. A opção V não recupera automaticamente. O teste de recuperação manual foi restrito ao cenário residual 05-C. A execução de troca real com pendência presente não foi demonstrada diretamente na campanha isolada. Não confundir diagnóstico com recuperação. A instalação nova final foi comprovada em 07/12/2026; reinstalação foi aceita no encerramento geral, mas não há saída individual registrada.

## Distribuição e direitos

Os scripts deste repositório reproduzem a versão distribuída, sem alterações. Não foi definida licença de redistribuição; não presumir autorização de publicação pública. Não incluir arquivos proprietários do AFM nem informações de clientes. Recomenda-se repositório privado até aprovação da CCP.
