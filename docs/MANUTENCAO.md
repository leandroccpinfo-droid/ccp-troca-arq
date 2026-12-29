# Manutenção e empacotamento

Issue #5, branch `fix/5-instalador-onedrive-v1.3.1`. Gerenciador v2.3.0 FINAL, instalador v1.3.1, resolvedor INI-F v0.1.

Para a revisão local, use `dist/issue-5/CCP_TROCA_ARQ_v2.3.0.zip`. O nome segue a versão do gerenciador. Preserve o ZIP original em `dist/CCP_TROCA_ARQ_v2.3.0.zip`, a tag e a release v2.3.0. Identifique o pacote corrigido pelo cabeçalho do instalador e pelo novo manifesto. A etapa emergencial limita a verificação à revisão estática do diff e à conferência SHA-256. A validação no cliente e a publicação permanecem pendentes.

A partir da v2.3.0, o padrão de distribuição é CCP_TROCA_ARQ_vX.Y.Z.zip, sem a versão do instalador no nome. Inclua exclusivamente, na raiz:

- Instalar_TROCA_LOJAS.ps1
- CCP_TROCA_LOJAS.ps1
- CCP_TROCA_ARQ_Contexto.ps1
- CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1
- SHA256_PS1.txt
- README.txt

Finalize os scripts antes de gerar o manifesto dos quatro PS1. Preserve os hashes históricos incorporados para migração. Gerenciador, contexto e instalador usam UTF-8 BOM e CRLF. O INI-F v0.1 mantém os bytes em UTF-8 sem BOM e LF. README.txt usa UTF-8 BOM e CRLF para leitura no Windows. No fluxo habitual, verifique sintaxe em PowerShell 5.1 e confira lista exata, CRC, conteúdo e SHA-256 do ZIP. SHA-256 não comprova procedência sem uma referência confiável.

Documentação técnica, testes, imagens, pacotes anteriores e dados operacionais ficam fora do ZIP. Preserve a distribuição publicada v2.2.1. Consulte [Homologação](HOMOLOGACAO.md) antes de publicar.
