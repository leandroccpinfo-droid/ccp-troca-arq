# Manutenção e publicação no GitHub

[Voltar ao README](../README.md)

## Organização

Scripts na raiz para manter dependência por `$PSScriptRoot`, documentação em `docs/`, diagramas SVG e fontes DOT em `docs/assets/`. O histórico original é referência arquivada, não especificação vigente. `SHA256_PS1.txt` corresponde ao pacote homologado; preserve os bytes dos scripts (inclusive BOM e finais de linha). Não edite hashes para contornar falha de integridade. O instalador também contém hashes esperados dos dois scripts que distribui.

## Verificar integridade

```powershell
Get-ChildItem -LiteralPath . -Filter '*.ps1' -File | Get-FileHash -Algorithm SHA256 | Format-Table -AutoSize
```

Compare com SHA256_PS1.txt e com a release confiável. Hash não é assinatura digital nem prova de autoria.

## Publicar

1. Revisar autorização corporativa, licença e conteúdo. Criar repositório privado vazio, por exemplo `ccp-troca-arq-afm3000`.
2. Extrair o ZIP de documentação/repositório; entrar na pasta raiz.
3. Executar os comandos abaixo substituindo a URL pela URL real do repositório.

```bash
git init -b main
git add .
git status
git diff --cached --stat
git commit -m "chore: baseline CCP Troca ARQ v2.1"
git remote add origin <URL_DO_REPOSITORIO>
git push -u origin main
git tag -a v2.1 -m "Gerenciador v2.1 - Instalador v1.1"
git push origin v2.1
```

A URL acima é um placeholder, não executar literalmente. Na página Releases, criar release `v2.1` e anexar o **ZIP oficial de instalação** `CCP_TROCA_ARQ_AFM3000_v2.1_Instalador_v1.1.zip` (não o ZIP de documentação), com suas notas e SHA-256. O pacote oficial é fornecido separadamente no histórico de desenvolvimento. Não gerar instalador a partir de uma pasta de dados de cliente.

## Política de evolução

Manter versões homologadas imutáveis. Separar alterações do instalador, resolvedor e motor. Cada alteração deve descrever impacto, risco e teste. Atualizar CHANGELOG, documentação técnica e hashes (incluindo os embutidos no instalador, se os scripts distribuídos mudarem). Não há CI nem suíte automatizada homologada nesta entrega; não inventar status de testes automatizados. Em novas releases, validar sintaxe PowerShell 5.1 e executar testes Windows em ambiente isolado quando necessário.

## Licença

Não há licença confirmada. Nenhum arquivo LICENSE foi criado para evitar atribuição de direitos sem autorização. Antes de tornar público, decidir licença e revisão jurídica/corporativa. O AFM-3000 e os dados dos clientes não integram a distribuição.
