# Manutenção e empacotamento

Issue #3, branch feature/3-multissistema-v2.3. Gerenciador v2.3.0 FINAL, instalador v1.3.0, resolvedor INI-F v0.1. O nome do repositório permanece ccp-troca-arq-afm3000.

A partir da v2.3.0, o padrão de distribuição é CCP_TROCA_ARQ_vX.Y.Z.zip, sem a versão do instalador no nome. Inclua exclusivamente, na raiz:

- Instalar_TROCA_LOJAS.ps1
- CCP_TROCA_LOJAS.ps1
- CCP_TROCA_ARQ_Contexto.ps1
- CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1
- SHA256_PS1.txt
- README.txt

Finalize os scripts antes de gerar o manifesto dos quatro PS1. Preserve os hashes históricos incorporados para migração. Gerenciador, contexto e instalador usam UTF-8 BOM e CRLF. O INI-F v0.1 mantém os bytes em UTF-8 sem BOM e LF. README.txt usa UTF-8 BOM e CRLF para leitura no Windows. Verifique sintaxe em PowerShell 5.1 e confira lista exata, CRC, conteúdo e SHA-256 do ZIP. SHA-256 não comprova procedência sem uma referência confiável.

Documentação técnica, testes, imagens, pacotes anteriores e dados operacionais ficam fora do ZIP. Preserve a distribuição publicada v2.2.1. Consulte [Homologação](HOMOLOGACAO.md) antes de publicar. O ZIP local da v2.3.0 está pronto para revisão, com publicação pendente.
