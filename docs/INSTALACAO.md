# Instalação, atualização e reinstalação — v1.3.1

Use o [manual de suporte](../README.txt) com o [pacote de revisão da Issue #5](MANUTENCAO.md). Extraia-o em uma pasta física local fora do OneDrive, confira o manifesto e confirme a versão v1.3.1 do instalador. O instalador requer Windows PowerShell 5.1, C: em NTFS, CIM, COM WScript.Shell e acesso à área de trabalho. AFM ou SGL precisam estar instalados com GERENCIA.EXE e BOCA.EXE físicos. Feche todos os gerenciadores e prepare backup recuperável.

O instalador consulta `DesktopDirectory` e percorre as pastas da raiz até a Área de Trabalho. Se encontrar um ponto de nova análise, exige uma única raiz OneDrive em `SyncRootManager` para o identificador de segurança da conta e uma tag `IO_REPARSE_TAG_CLOUD` ou variante de 1 a F dentro dessa raiz. A consulta da tag usa `Add-Type` e `FindFirstFileW`. Registro ambíguo, falha de consulta, Junction, link simbólico ou outra tag interrompem o processo.

A regra acompanha o planejamento, a cópia dos atalhos existentes, a publicação dos temporários e a retirada dos legados. Os arquivos `.lnk` devem ser físicos, inclusive os temporários. A cópia em CONTINGENCIA mantém a validação física de toda a cadeia e do hash. A [restauração](CONTINGENCIA.md) continua manual. Antes de restaurar, confira a conta, a Área de Trabalho oficial, o hash do backup e o destino de cada atalho. Preserve atalhos divergentes para análise.

Um único sistema válido é selecionado diretamente. Se ambos estiverem válidos, escolha AFM, SGL ou AMBOS. Em instalação nova, confirme INSTALAR após conferir a origem, o destino e a identidade da ARQ física. A atualização das versões v2.1 FINAL, v2.2 e v2.2.1 reconhece hashes oficiais e pede ATUALIZAR. Reinstalação valida a estrutura e preserva os atalhos compatíveis. Para adicionar o segundo sistema, prepare sua raiz e confirme sua migração. A árvore existente é coordenada mesmo quando não selecionada.

Os scripts ficam em C:\TOOLSCCP\TROCA_LOJAS. Os atalhos Troca de Lojas AFM-3000 e Troca de Lojas SGL-3000 usam Shell32.dll,46 e passam -Sistema AFM e -Sistema SGL. ARQ CLIENTES - AFM-3000 e ARQ CLIENTES - SGL-3000 apontam às respectivas pastas ARQ-CLIENTES e usam Shell32.dll,120 e ,121. Legados oficiais vão à contingência antes da remoção, que só ocorre após validar os substitutos. Atalhos divergentes são preservados e bloqueiam a distribuição.

---

## Referência histórica da v2.2.1 e anteriores

O conteúdo abaixo registra o comportamento anterior. Para a v2.3.0, prevalece a seção vigente acima.

# Instalação e atualização — instalador v1.2.1

[Voltar ao README](../README.md)

![Fluxo geral de instalação](assets/instalacao.svg)

## Requisitos

Windows PowerShell 5.1, C: NTFS, `C:\AFM-3000` físico, GERENCIA.EXE e BOCA.EXE físicos e permissões de criação de Junction. Caminhos de produção permanecem fixos: AFM em `C:\AFM-3000`, scripts em `C:\TOOLSCCP\TROCA_LOJAS`. A entrada do instalador não oferece BasePath de teste.

Feche AFM, gerenciador e acessos externos. Confirme backup externo recuperável. Extraia o pacote completo em pasta local, verifique `SHA256_PS1.txt` e execute na conta de destino do atalho:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Instalar_TROCA_LOJAS.ps1"
```

Bypass vale apenas para esse processo. O instalador não instala o AFM nem fornece bases.

## Instalação nova

Exige ARQ física e ambiente sem migração parcial. Lê `[Empresa]` do CCPinfo.ini e pede `INSTALAR`. Preserva o INI original, move a ARQ inteira para `ARQ-CLIENTES\<CNPJ>\ARQ`, cria o Junction, CSV LOJA 01 e initialized.flag somente após validação. A exceção ABCFARMA.DAT não se aplica.

Depois da migração validada, distribui os dois scripts e os dois atalhos ainda sob o lock compartilhado. Uma falha nessa distribuição não desfaz a base já validada; os registros passam a exigir conferência manual antes de repetir.

## Atualização segura da v2.1 ou v2.2

1. O instalador valida os hashes do pacote, dos scripts instalados e o contrato do atalho antes de alterar a instalação.
2. As versões anteriores reconhecidas são: v2.1 FINAL, SHA-256 `E1FD951602D1EF862BAA1E35287E711E8A299547892182012315A6B74595FBD0`; e v2.2, SHA-256 `AB53261E4539A7E3C1EB99591B4ABE547D49D755B2FDF340DF7A807FCD8DD9FA`. O resolvedor v0.1 deve coincidir com seu hash homologado. Scripts diferentes, links e atalhos desconhecidos bloqueiam.
3. Confirme `ATUALIZAR`. Sob lock, o instalador revalida ambiente, pendências, integridade e atalho.
4. Cria `CONTINGENCIA\v1.2.1_<data>_<GUID>` dentro da pasta de scripts, copiando e verificando os scripts instalados e os atalhos anteriores existentes. O registro `distribuicao.json` identifica modo, destino e configuração.
5. Grava `CONFIG\instalacao_pendente.txt` com a referência da contingência e `troca_pendente.txt` como bloqueio de compatibilidade.
6. Publica o gerenciador v2.2.1 e valida os hashes; prepara o atalho temporário e substitui o anterior atomicamente no diretório da área de trabalho.
7. Após verificar a distribuição, remove da raiz de scripts somente as cópias v2.1/v2.2 previamente arquivadas e validadas. Registra o resultado e limpa os registros próprios de instalação.

Bases, CSV, Junction, INIs, initialized.flag, configurações e logs anteriores não são regravados pela atualização. O instalador acrescenta seu log. Não altera o resolvedor quando o conteúdo instalado já corresponde ao pacote. Cadastros não ativos com pasta genuinamente ausente são preservados; a loja ativa deve continuar física e única. Ambiguidades, links e estados parciais bloqueiam.

## Reinstalação v2.2.1 e configuração do atalho

Exige scripts v2.2.1/v0.1 íntegros e estrutura válida. Não migra novamente a ARQ nem recria CSV. Cada distribuição preserva uma contingência separada; se o atalho já está correto, mantém seus bytes.

Atalho: **CCP - Troca de Lojas AFM-3000**, na área de trabalho da conta atual; executável Windows PowerShell 5.1; ícone Shell32.dll,46; pasta de trabalho `C:\TOOLSCCP\TROCA_LOJAS`.

```text
-NoProfile -ExecutionPolicy Bypass -File "C:\TOOLSCCP\TROCA_LOJAS\CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1" -HabilitarTroca -HabilitarCadastroAutomatico
```

Em instalação sem atalho anterior, os switches do instalador definem essas duas habilitações, verdadeiras por padrão. Em atualização/reinstalação com atalho reconhecido, a configuração existente prevalece, inclusive habilitações desativadas; descrição e estilo de janela são preservados. Argumentos extras, ordem/configuração desconhecida, outro alvo ou outro diretório de trabalho bloqueiam; não são normalizados silenciosamente.

## Bloqueios e contingência

Pendências de troca, instalação ou exclusão, auxiliares `_CCP_TROCA_*`, temporários `_CCP_EXCLUSAO_*`, lock ocupado e AFM em execução impedem a distribuição. A detecção nominal de gerenciadores por CommandLine é complementar ao fechamento obrigatório de todas as instâncias.

Em falha, preserve registros, logs e toda a pasta CONTINGENCIA. Não execute novamente sobre pendência nem reabra o AFM sem confirmar o estado. Não existe rollback automático da distribuição: o suporte deve conferir hashes dos scripts, estado do atalho e integridade da estrutura, decidir qual versão usar e arquivar os registros após análise. Restaurar scripts não restaura bases fisicamente excluídas; não restaurar um CSV antigo cegamente.

Os testes v1.2.1 usam funções extraídas por AST, dados sintéticos, Junctions e atalhos COM em TEMP. O agente não executou a entrada de produção nem substituiu a instalação existente nesta etapa. Em 08/12/2026, o operador confirmou atualização v2.1 → v2.2, reinstalação v2.2, atualização v2.2 → v2.2.1, criação/ícone 194/abertura correta de ARQ CLIENTES e reinstalação v2.2.1, com preservação do ambiente. A entrega está concluída, homologada e operacional, com publicação pendente; as ressalvas técnicas permanecem. Consulte [Homologação](HOMOLOGACAO.md).

## Atalho ARQ CLIENTES — adendo v1.2.1

Na área de trabalho da conta atual, o instalador cria `ARQ CLIENTES.lnk` com destino `C:\AFM-3000\ARQ-CLIENTES\` e IconLocation `%SystemRoot%\System32\shell32.dll,194`, utilizando o mesmo WScript.Shell do atalho do gerenciador. O alvo de produção não foi alterado; nos testes usa-se o diretório correspondente da fixture em TEMP.

O preflight verifica ambos os atalhos antes de qualquer migração. ARQ CLIENTES existente é compatível quando aponta para a mesma pasta, não tem argumentos e usa Shell32.dll,194; caminhos de ícone com variável de ambiente ou já expandidos são equivalentes. A barra final e diferenças de caixa do caminho são normalizadas somente para comparação. Um atalho compatível mantém seus bytes/propriedades. Alvo, ícone ou argumentos divergentes, arquivo inválido ou link/reparse point bloqueiam sem sobrescrita automática.

O plano é revalidado sob lock. Se existente, o atalho é copiado/verificado como `ARQ_CLIENTES_anterior.lnk` na contingência. Se ausente, é preparado em temporário .lnk na própria área de trabalho, validado e publicado sem sobrescrever um arquivo surgido concorrentemente. Sua criação participa do mesmo journal de distribuição; falha depois da migração validada não desfaz bases e mantém pendências para suporte. As versões anteriores só saem da raiz de scripts após a publicação/verificação dos dois atalhos.
