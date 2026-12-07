# 70 — Troca de Lojas AFM-3000

**Projeto:** Troca de Lojas AFM-3000  
**Responsável técnico:** Leandro Vilela  
**Estado atual:** `FREEZE`  
**Motivo registrado:** caso de uso original descontinuado pelo cliente  
**Pendências ativas:** nenhuma  
**Próximo passo:** nenhum enquanto congelado  

---

## 1. Objetivo

A ferramenta foi criada para permitir alternar rapidamente entre bases de diferentes filiais dentro do AFM-3000.

O ambiente da matriz/consulta recebia periodicamente dados das filiais e permitia ao usuário selecionar qual loja seria considerada ativa.

---

## 2. Arquitetura histórica inicial

Fluxo:

```text
Filiais
   ↓
ZIPs via SyncBack
   ↓
Descompacta_Lojas.bat
   ↓
C:\AFM-3000\TROCA_ARQ\LOJAS\<CNPJ>\ARQ
   ↓
Troca_Lojas_AFM3000.ps1
   ↓
C:\AFM-3000\ARQ
```

---

## 3. Estrutura

Estrutura histórica:

```text
C:\AFM-3000\
├── ARQ\
└── TROCA_ARQ\
    ├── LOJAS\
    │   ├── <CNPJ>\
    │   │   └── ARQ\
    │   └── PROCESSADOS\
    ├── LOGS\
    ├── USER_ARQ\
    ├── CONFIG\
    ├── lojas_map.csv
    ├── allowlist.txt
    └── scripts
```

Cada pasta de filial deve utilizar CNPJ com 14 dígitos.

---

## 4. SyncBack

Versão usada na solução original:

```text
SyncBack 11
```

Perfis de filial seguiam conceito semelhante a:

```text
CCPINFO – FTP FILIAL LJXX CNPJ
```

Na matriz/consulta, a rotina foi programada para rodar periodicamente em janela noturna.

Configuração documentada:

```text
a cada 1 hora
entre 00:00 e 06:00
```

Após o download, o script de descompactação poderia ser executado como programa posterior do perfil.

---

## 5. lojas_map.csv

Formato:

```text
LOJA,CNPJ,NOME
01,11111111000111,Loja Centro
02,22222222000122,Loja Norte
```

Campos:

```text
LOJA = identificação interna
CNPJ = filial
NOME = nome amigável
```

A ferramenta passou a permitir também:

- atualização automática da lista;
- preservação dos nomes existentes;
- renomear loja pelo usuário.

---

## 6. Regra de segurança de operação

Antes de trocar uma loja:

- AFM-3000 deve estar fechado;
- usuários não devem estar utilizando a base;
- preferencialmente usar máquina dedicada à consulta das filiais.

A troca nunca deve ocorrer com arquivos do AFM em uso.

---

## 7. Modelo antigo por cópia

Nas primeiras versões, o processo utilizava cópia controlada de arquivos.

O arquivo:

```text
allowlist.txt
```

permitia restringir arquivos.

Exemplo histórico:

```text
AF*.DAT
```

Esse mecanismo evitava copiar arquivos fora do conjunto permitido.

---

## 8. Descompacta_Lojas

Versão documental mais recente recuperada:

```text
v3.2
```

Responsabilidade:

- percorrer pastas das filiais;
- aceitar apenas nomes com 14 dígitos;
- localizar `<CNPJ>.zip`;
- extrair para `LOJAS\<CNPJ>\ARQ`;
- criar arquivo marcador;
- mover ZIP processado;
- registrar log diário.

---

## 9. Arquivo marcador

Após a extração:

```text
ARQ\FILIAL.<CNPJ>
```

Exemplo:

```text
FILIAL.11111111000111
```

Utilizado para identificação da filial processada.

---

## 10. ZIP processado

Após extração bem-sucedida:

```text
LOJAS\PROCESSADOS\<CNPJ>.zip
```

A rotina histórica utilizava sobrescrita do ZIP anterior nessa pasta.

---

## 11. Logs de descompactação

Diretório:

```text
C:\AFM-3000\TROCA_ARQ\LOGS\
```

Formato:

```text
Descompacta_Lojas_AAAA-MM-DD.log
```

Níveis:

```text
INFO
WARN
ERROR
```

Múltiplas execuções do mesmo dia permanecem no mesmo arquivo.

---

## 12. Evolução para Junction — v2.0

O último modelo técnico conhecido do script principal migrou para Junction NTFS.

Arquivo:

```text
Troca_Lojas_AFM3000_V2.ps1
```

Versão:

```text
2.0
```

Data registrada:

```text
23/03/2026
```

Requisitos declarados:

```text
PowerShell 5.1+
Windows 7/8/10/11
```

---

## 13. Novo modelo de troca

Na primeira inicialização:

1. o conteúdo existente de `C:\AFM-3000\ARQ` é preservado como matriz;
2. a estrutura da matriz passa a integrar `TROCA_ARQ`;
3. `C:\AFM-3000\ARQ` torna-se um Junction;
4. o Junction aponta para a loja ativa.

A troca passa a ser:

```text
remover Junction atual
→ criar Junction apontando para outra pasta
```

em vez de copiar toda a base a cada troca.

---

## 14. initialized.flag

Controle:

```text
C:\AFM-3000\TROCA_ARQ\CONFIG\initialized.flag
```

Finalidade:

- indicar que a migração inicial já ocorreu;
- impedir repetição acidental da movimentação inicial;
- diferenciar primeira execução de operações normais posteriores.

---

## 15. AFM7000.DAT

Regra confirmada no modelo v2:

```text
USER_ARQ\AFM7000.DAT
```

permanece como arquivo fixo de usuário/configuração.

Após trocar a loja, ele é copiado para a base ativa conforme a regra da ferramenta.

---

## 16. Processos do AFM

Processos monitorados/encerrados na solução:

```text
GER-AFM
BOCA_CXA
GERENCIA
AFM
AFM3000
```

A lista deve ser considerada histórica; não ampliar sem verificar executáveis reais.

---

## 17. allowlist no modelo v2

Com a adoção de Junction:

```text
allowlist.txt
```

deixou de participar diretamente da troca.

Ele pode permanecer na estrutura por compatibilidade/histórico.

---

## 18. Descompactador preservado

A migração para Junction não exigia alteração do:

```text
Descompacta_Lojas.bat
```

Essa separação foi deliberada:

- recebimento/descompactação = uma responsabilidade;
- ativação/troca de loja = outra responsabilidade.

---

## 19. Interface textual

A ferramenta possuía ações como:

```text
Selecionar loja
R = recarregar loja ativa
A = atualizar lista
N = renomear loja
Q / opção de saída
```

A interface exibia:

- loja ativa;
- CNPJ;
- status;
- nome.

---

## 20. Inconsistência corrigida nesta migração

A documentação histórica contém referências a:

```text
v1.6.4
v1.8.2
v2.0
```

Essas referências não representam a mesma etapa.

Interpretação consolidada:

```text
v1.x = modelo anterior baseado em cópia/allowlist e evolução da interface
v2.0 = evolução posterior baseada em Junction
```

Portanto, o estado técnico mais recente conhecido é o conceito v2.0.

Não usar o manual v1.6.4 como descrição da arquitetura final.

---

## 21. Estado de teste conhecido

Em teste posterior, houve confirmação de:

- `initialized.flag`;
- `ARQ` como Junction;
- loja ativa identificada por CNPJ;
- mapa CSV funcional.

Também foi observada possível diferença entre quantidade de diretórios de CNPJ e quantidade de linhas do `lojas_map.csv`.

Esse ponto era de consistência operacional, mas deixou de ser pendência ativa após o congelamento do projeto.

---

## 22. Estado atual

Registro consolidado:

```text
Status: Congelado
Fase: caso de uso original descontinuado pelo cliente
Horas semanais: 0
Pendências ativas: nenhuma
```

---

## 23. Regra de retomada

Caso reaproveitado em outro cliente:

1. não assumir que o cenário é idêntico;
2. validar estrutura AFM;
3. validar comportamento do Junction;
4. confirmar versões do Windows/PowerShell;
5. confirmar SyncBack;
6. revisar arquivos fixos de usuário;
7. validar processos em uso;
8. testar rollback antes de operação real.

---

**Fim do documento.**
