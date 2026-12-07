# CCP TROCA ARQ AFM-3000 — v2.1 FINAL
Data: 07/12/2026. Base: RC3.3. Consolidação aprovada pelo responsável.

Validações informadas: cadastro automático, simulação, estado visual, instalação RC3.1, bloqueios, exceção ABCFARMA.DAT somente na troca, troca real bidirecional RC3.2, isolamento BasePath RC3.3, diagnósticos 05-A/B/C e registro inconsistente, recuperação manual 05-C em ambiente isolado.

Limitação aceita: rollback automático sob falha induzida não homologado; opção V somente diagnóstico. Bloqueio efetivo com pendência e troca real na RC3.3 não foram demonstrados pelos prints de diagnóstico (troca real desabilitada nesses testes). Não afirmar recuperação automática homologada.

Final: teclas em ciano, descrições em branco nos menus; cores de status preservadas. Instalador habilita troca e cadastro automático no atalho por padrão; confirmações permanecem. Motor e resolvedor preservados. Revisão estática; falta teste rápido de instalação/abertura final no Windows, incluindo menu de cadastro.

## Instalador v1.1 — 07/12/2026
A primeira distribuição falhou em ambiente novo por ausência de ARQ-CLIENTES. Revisão implementada somente no instalador; gerenciador v2.1 e resolvedor permanecem idênticos.
- Exige AFM físico em C:\AFM-3000, volume NTFS, GERENCIA.EXE e BOCA.EXE presentes. Consulta processos Win32_Process e confere ExecutablePath; falha de identificação bloqueia. Não encerra processos.
- Instalação nova: exige ARQ física existente, lê [Empresa] do INI, normaliza CNPJ, exige confirmação INSTALAR e backup externo, verifica acesso exclusivo sem exceção ABCFARMA.DAT, preserva INI, move ARQ inteira para ARQ-CLIENTES, cria Junction e CSV LOJA 01, valida e cria initialized.flag.
- Reinstalação: valida estrutura e mapa, resolve destinos e verifica loja ativa, não movimenta bases. Ambientes parciais com dados ou pendências bloqueados; diretórios vazios compatíveis são aceitos.
- Registro novo CONFIG/instalacao_pendente.txt e registro padrão troca_pendente.txt antes da migração; lock de execução compartilhado e mutex do instalador. Em falha tratada tenta restaurar ARQ física; se incompleto preserva evidências, sem recuperação automática na próxima instalação. LOGS/Instalacao_<id>.log.
- Instalação dos scripts e atalho após validação do ambiente; falha na distribuição após migração válida permite repetir instalador. Mantém bloqueio de sobrescrita de scripts/atalhos diferentes.
- Limitações: acesso exclusivo é instantâneo, não impede abertura posterior por outro processo; backup externo e janela de manutenção obrigatórios. Revisão estática apenas, Windows PowerShell 5.1/NTFS não executados neste ambiente. Homologação de instalação nova e reinstalação pendente. Rollback automático de troca sob falha induzida permanece não homologado.
