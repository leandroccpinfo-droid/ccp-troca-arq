# ============================================================================
# Projeto : CCP_TROCA_ARQ
# Arquivo : CCP_TROCA_LOJAS.ps1
# Versao  : v2.3.0 FINAL - Issue #3
# Autor   : Leandro Vilela / CCP
# Ambiente: Windows PowerShell 5.1 (PowerShell 7 compativel)
# ============================================================================
# Leitura do Junction e das bases; opcao C registra somente no lojas_map.csv
# depois de validar os dados e pedir confirmacao explicita.
# -Demo: cadastro em memoria, sem gravar o CSV ou alterar bases.
# Uma gravacao real gera backup do CSV e substitui o mapa de forma atomica.
# A opcao X autorizada troca somente Junction; nao altera arquivos DAT ou bases.
# Cor vermelha indica falha estrutural, NAO corrupcao comprovada de DAT.
# v1.5.1: aceita 2 e 02, gravando sempre 02; demais comportamentos preservados.
# v1.6: tecla T pre-valida uma troca sem alterar Junction ou arquivos DAT.
# v1.6.1: remove a dependencia de USER_ARQ/AFM7000.DAT na pre-validacao.
# v1.7: opcao X permite troca real apenas com -HabilitarTroca e confirmacao.
# v1.7.1: borda da loja ATIVA segue verde mesmo sob foco ou selecao.
# v1.7.2: borda da loja SELECIONADA segue azul quando recebe foco.
# v1.9: tecla V consulta pendencia e cenarios 05-A/B/C sem efetuar recuperacao.
# INI-H v0.3: cadastro opcional para pastas fisicas de 11-14 digitos.
# INI-I v0.4: status de loja usa resolvedor fisico INI-F (funcao aprovada INI-G).
# INI-J v0.5: pre-validacao resolve origem/destino fisicos (11-14 digitos).
# v2.1 RC1: candidata apos bateria INI-K v0.6.2 validada no Windows.
# v2.1 RC2: ajuste de rotulos no cadastro; cliente / opcao / numero da loja.
# v2.1 RC3: opcao A organiza ARQ solta sob CNPJ e cadastra com confirmacao.
# v2.1 RC3.1: limpa selecao apos sucesso e informa a loja ativa.
# v2.1 RC3.2: excecao nominal ABCFARMA.DAT somente na troca.
# v2.1 RC3.3: preserva BasePath explicito ao carregar INI-F.
# v2.2: exclusao cadastral/fisica e renumeracao; motor homologado em 08/12/2026.
# Nao cria/edita arquivo INI e preserva caminho manual existente.
# A troca modifica somente o Junction, arquivo de contingencia, lock e logs.
# Nao altera CSV, AFM7000.DAT nem o conteudo fisico das bases.
# ============================================================================

[CmdletBinding()]
param(
    [string]$BasePath = 'C:\AFM-3000',
    [switch]$SemMenu,
    [switch]$Ascii,
    [switch]$Demo,
    [switch]$HabilitarTroca,
    [switch]$HabilitarCadastroAutomatico,
    [ValidateRange(1,9999)][int]$Pagina = 1,
    [ValidateSet('AFM','SGL')][string]$Sistema
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# Issue #3 / Bloco A: contexto imutavel durante a sessao. Nao alternar pelo menu.
if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) { throw 'Pasta do script nao identificada.' }
# Contrato para o Bloco C: o atualizador abre este mesmo arquivo com
# FileShare.None antes de substituir scripts e mantem o handle ate concluir.
# A sessao abre antes de carregar dependencias e mantem o handle ate sair.
$sessionPath=Join-Path $PSScriptRoot 'ccp_troca_arq_distribuicao.lock'
$sessionEntry=Get-ChildItem -LiteralPath $PSScriptRoot -Force -ErrorAction Stop |
    Where-Object { $_.Name -ieq 'ccp_troca_arq_distribuicao.lock' }
if($null -ne $sessionEntry -and ($sessionEntry.PSIsContainer -or
    ($sessionEntry.Attributes -band [IO.FileAttributes]::ReparsePoint))){
    throw 'Lock de distribuicao deve ser arquivo fisico comum.'
}
try {
    $sessionLease=[IO.File]::Open($sessionPath,[IO.FileMode]::OpenOrCreate,
        [IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite)
}
catch { throw ('Nao foi possivel reservar a sessao. Confira atualizacao ou permissoes: '+$_.Exception.Message) }
try {
    # Evita iniciar codigo carregado antes de uma atualizacao ja concluida.
    if (@(Get-ChildItem -LiteralPath $PSScriptRoot -Force -ErrorAction Stop |
        Where-Object { $_.Name -ieq 'ccp_troca_arq_distribuicao_pendente.txt' }).Count -gt 0) {
        throw 'Distribuicao compartilhada pendente. Preserve a contingencia e acione suporte.'
    }
    $origemCarregada=$MyInvocation.MyCommand.ScriptBlock.Ast.Extent.Text
    if([IO.File]::ReadAllText($PSCommandPath) -cne $origemCarregada){
        throw 'O gerenciador mudou durante a abertura. Abra novamente pelo atalho.'
    }
    $contextoPath=Join-Path $PSScriptRoot 'CCP_TROCA_ARQ_Contexto.ps1'
    $contextoItem=Get-Item -LiteralPath $contextoPath -Force -ErrorAction Stop
    if($contextoItem.PSIsContainer -or ($contextoItem.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Definicao de contexto deve ser arquivo fisico comum.'
    }
    . $contextoPath
    $contextoParametros=@{}
    foreach($nomeParametro in @('Sistema','BasePath')){
        if($PSBoundParameters.ContainsKey($nomeParametro)){$contextoParametros[$nomeParametro]=$PSBoundParameters[$nomeParametro]}
    }
    Set-Variable -Name ContextoSistema -Scope Script -Option ReadOnly -Value (Resolve-SistemaContexto @contextoParametros)
    $BasePath=$script:ContextoSistema['BasePath']
    Assert-ArvoreOperacionalContexto -Base $BasePath
    # Dependencia INI-F aprovada. Nenhuma consulta real ocorre no carregamento.
    $resolverINI = Join-Path $PSScriptRoot 'CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1'
    $resolverItem = Get-Item -LiteralPath $resolverINI -Force -ErrorAction Stop
    if ($resolverItem.PSIsContainer -or (Test-Path -LiteralPath $resolverINI -PathType Container) -or
        (($resolverItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
        throw 'Resolvedor INI-F deve ser arquivo fisico comum.'
    }
    . $resolverINI -BasePath $BasePath -CNPJ '00000000000000' -SomenteFuncoes
}
catch {
    $sessionLease.Dispose()
    throw
}


$script:DemoCadastros = @()
$script:LastMessage = ''

function ConvertTo-NormalizedPath {
    param([Parameter(Mandatory=$true)][string]$Path)
    return [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
}

function Test-ReparsePoint {
    param([Parameter(Mandatory=$true)][System.IO.FileSystemInfo]$Item)
    return (($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
}

function Read-LojaMap {
    param([Parameter(Mandatory=$true)][string]$MapPath)

    if (-not (Test-Path -LiteralPath $MapPath -PathType Leaf)) {
        throw "Mapa de lojas nao encontrado: $MapPath"
    }
    $null=Get-CaminhoFisicoContexto -Path $MapPath
    $lines = [System.IO.File]::ReadAllLines($MapPath)
    if ($lines.Count -lt 1) { throw 'lojas_map.csv esta vazio.' }
    $header = $lines[0].TrimStart([char]0xFEFF).Trim()
    if ($header -cne 'LOJA,CNPJ,NOME') {
        throw 'Cabecalho inesperado em lojas_map.csv. Esperado: LOJA,CNPJ,NOME.'
    }

    $records = @(Import-Csv -LiteralPath $MapPath -Encoding UTF8 -Delimiter ',')
    $seenLoja = @{}
    $seenCnpj = @{}
    $result = @()
    foreach ($r in $records) {
        $numero = ([string]$r.LOJA).Trim()
        $cnpj = ([string]$r.CNPJ).Trim()
        $nome = ([string]$r.NOME).Trim()

        if ($numero -notmatch '^[0-9]{2}$') {
            throw "Numero LOJA invalido no mapa: '$numero' (esperado: 2 digitos)."
        }
        if ($cnpj -notmatch '^[0-9]{14}$') {
            throw "CNPJ invalido no mapa: '$cnpj' (esperado: 14 digitos)."
        }
        if ([string]::IsNullOrWhiteSpace($nome)) {
            throw "Nome vazio para a loja $numero."
        }
        if ($seenLoja.ContainsKey($numero)) {
            throw "Numero LOJA duplicado no mapa: $numero."
        }
        if ($seenCnpj.ContainsKey($cnpj)) {
            throw "CNPJ duplicado no mapa: $cnpj."
        }
        $seenLoja[$numero] = $true
        $seenCnpj[$cnpj] = $true
        $result += [PSCustomObject]@{ LOJA=$numero; CNPJ=$cnpj; NOME=$nome }
    }
    return @($result)
}

function Save-LojaCadastro {
    param(
        [Parameter(Mandatory=$true)][string]$MapPath,
        [Parameter(Mandatory=$true)][string]$Numero,
        [Parameter(Mandatory=$true)][string]$Cnpj,
        [Parameter(Mandatory=$true)][string]$Nome
    )
    # Nao reescreve as linhas originais: preserva todos os bytes do CSV.
    # Gera arquivo temporario validado e usa substituicao atomica NTFS.
    $item = Get-Item -LiteralPath $MapPath -Force -ErrorAction Stop
    if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Cadastro recusado: lojas_map.csv e um link/reparse point.'
    }
    $original = [System.IO.File]::ReadAllBytes($MapPath)
    $cadastros = @(Read-LojaMap -MapPath $MapPath)
    foreach ($existente in $cadastros) {
        if ($existente.LOJA -eq $Numero) { throw "Loja $Numero ja cadastrada." }
        if ($existente.CNPJ -eq $Cnpj) { throw "CNPJ $Cnpj ja cadastrado." }
    }

    $quebra = ''
    if ($original.Length -gt 0 -and $original[$original.Length - 1] -ne 10 -and
        $original[$original.Length - 1] -ne 13) { $quebra = "`r`n" }
    $linha = $quebra + $Numero + ',' + $Cnpj + ',' + $Nome + "`r`n"
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $adicao = $utf8.GetBytes($linha)
    $novo = New-Object byte[] ($original.Length + $adicao.Length)
    [System.Array]::Copy($original, 0, $novo, 0, $original.Length)
    [System.Array]::Copy($adicao, 0, $novo, $original.Length, $adicao.Length)

    $dir = [System.IO.Path]::GetDirectoryName($MapPath)
    $tag = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $temp = Join-Path $dir ('lojas_map.csv.tmp_' + $tag)
    $backup = Join-Path $dir ('lojas_map.csv.bak_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + $tag)
    try {
        [System.IO.File]::WriteAllBytes($temp, $novo)
        $conferidos = @(Read-LojaMap -MapPath $temp)
        if ($conferidos.Count -ne ($cadastros.Count + 1)) {
            throw 'Falha na validacao do mapa temporario: quantidade inesperada.'
        }
        $ultima = $conferidos[$conferidos.Count - 1]
        if ($ultima.LOJA -ne $Numero -or $ultima.CNPJ -ne $Cnpj -or $ultima.NOME -ne $Nome) {
            throw 'Falha na validacao do registro temporario.'
        }
        # Confere novamente se outro processo alterou o mapa durante a preparacao.
        $agora = [System.IO.File]::ReadAllBytes($MapPath)
        if ([Convert]::ToBase64String($agora) -cne [Convert]::ToBase64String($original)) {
            throw 'O mapa foi alterado por outro processo. Cadastro cancelado.'
        }
        [System.IO.File]::Replace($temp, $MapPath, $backup)
        return $backup
    }
    finally {
        if ([System.IO.File]::Exists($temp)) {
            [System.IO.File]::Delete($temp)
        }
    }
}

# Bloco A: somente CSV; nao modifica pastas, INIs ou Junction.
function Assert-NoCadastroPending {
    param([string]$Base)
    Assert-ArvoreOperacionalContexto -Base $Base
    $config = Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG'
    foreach ($entry in @(Get-ChildItem -LiteralPath $config -Force -ErrorAction Stop)) {
        if ($entry.Name -in @('troca_pendente.txt','instalacao_pendente.txt','exclusao_pendente.txt')) {
            throw ('Pendencia existente: ' + $entry.FullName)
        }
    }
    if (@(Get-ChildItem -LiteralPath $Base -Force -ErrorAction Stop |
        Where-Object { $_.Name -like '_CCP_TROCA_*' }).Count -gt 0) {
        throw 'Auxiliares de troca existentes. Conferencia manual necessaria.'
    }
    $clientes = Join-Path $Base 'ARQ-CLIENTES'
    Assert-PhysicalSwitchPath -Path $clientes
    if (@(Get-ChildItem -LiteralPath $clientes -Force -ErrorAction Stop |
        Where-Object { $_.Name -like '_CCP_EXCLUSAO_*' }).Count -gt 0) {
        throw 'Temporario de exclusao existente. Use V e preserve as evidencias.'
    }
}

function Enter-CadastroLock {
    param([string]$Base)
    Assert-SistemaContexto -Base $Base
    $troca = Join-Path $Base 'TROCA_ARQ'
    $config = Join-Path $troca 'CONFIG'
    Assert-ArvoreOperacionalContexto -Base $Base
    Assert-PhysicalSwitchPath -Path $config
    $entries = @(Get-ChildItem -LiteralPath $config -Force -ErrorAction Stop |
        Where-Object { $_.Name -ieq 'troca_execucao.lock' })
    if ($entries.Count -gt 0 -and ($entries[0].PSIsContainer -or (Test-ReparsePoint -Item $entries[0]))) {
        throw 'Lock deve ser arquivo fisico comum.'
    }
    if ($entries.Count -gt 0) { $null=Get-CaminhoFisicoContexto -Path $entries[0].FullName }
    return [IO.File]::Open((Join-Path $config 'troca_execucao.lock'),
        [IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
}

function Get-ExclusaoCadastroPlan {
    param([string]$Base,[string]$Cnpj)
    Assert-NoCadastroPending -Base $Base
    $map = Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv'
    $item = Get-Item -LiteralPath $map -Force -ErrorAction Stop
    if ($item.PSIsContainer -or (Test-ReparsePoint -Item $item)) { throw 'CSV deve ser arquivo fisico comum.' }
    $original = [IO.File]::ReadAllBytes($map)
    $lojas = @(Read-LojaMap -MapPath $map)
    if ([Convert]::ToBase64String($original) -cne [Convert]::ToBase64String([IO.File]::ReadAllBytes($map))) {
        throw 'CSV mudou durante a leitura.'
    }
    $alvo = @($lojas | Where-Object { $_.CNPJ -ceq $Cnpj })
    if ($alvo.Count -ne 1) { throw 'CNPJ selecionado nao consta de forma unica no CSV atual.' }
    $current = Get-CurrentArq -ArqPath (Join-Path $Base 'ARQ')
    if ($current.Tipo -cne 'JUNCTION') { throw 'ARQ nao e Junction valido.' }
    $status = @(Get-LojaStatus -Lojas $lojas -ClientsPath (Join-Path $Base 'ARQ-CLIENTES') -Current $current)
    $ativas = @($status | Where-Object { $_.STATUS -ceq 'ATIVA' })
    if ($ativas.Count -ne 1) { throw 'Nao foi possivel comprovar uma unica loja ativa.' }
    if ($ativas[0].CNPJ -ceq $Cnpj) { throw 'Exclusao da loja ativa bloqueada.' }
    $null = Assert-INI-PastaFisica -Path $current.Destino
    $restantes = @($lojas | Where-Object { $_.CNPJ -cne $Cnpj } | Sort-Object { [int]$_.LOJA })
    if ($restantes.Count -lt 1 -or $restantes.Count -gt 99) { throw 'Quantidade invalida para renumeracao.' }
    $novo = @()
    for ($i=0; $i -lt $restantes.Count; $i++) {
        $novo += [PSCustomObject]@{ LOJA=('{0:D2}' -f ($i+1)); CNPJ=$restantes[$i].CNPJ; NOME=$restantes[$i].NOME }
    }
    return [PSCustomObject]@{ MapPath=$map; Original=$original; Loja=$alvo[0]; NovasLojas=$novo; DestinoAtivo=$current.Destino }
}

function Save-LojaMapReorganizado {
    param([string]$MapPath,[byte[]]$Original,[object[]]$Lojas,[string]$BackupPath)
    $temp = $MapPath + '.tmp_' + [Guid]::NewGuid().ToString('N')
    $bytes = ConvertTo-LojaMapBytes -Lojas $Lojas
    try {
        [IO.File]::WriteAllBytes($temp,$bytes)
        $conferidos = @(Read-LojaMap -MapPath $temp)
        if ($conferidos.Count -ne $Lojas.Count) { throw 'Quantidade inesperada no CSV temporario.' }
        for ($i=0; $i -lt $Lojas.Count; $i++) {
            if ($conferidos[$i].LOJA -cne ('{0:D2}' -f ($i+1)) -or
                $conferidos[$i].CNPJ -cne $Lojas[$i].CNPJ -or $conferidos[$i].NOME -cne $Lojas[$i].NOME) {
                throw 'Conteudo inesperado no CSV temporario.'
            }
        }
        $item = Get-Item -LiteralPath $MapPath -Force -ErrorAction Stop
        if ($item.PSIsContainer -or (Test-ReparsePoint -Item $item)) { throw 'CSV deixou de ser arquivo fisico comum.' }
        if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($MapPath)) -cne [Convert]::ToBase64String($Original)) {
            throw 'CSV alterado por outra operacao. Exclusao cancelada.'
        }
        [IO.File]::Replace($temp,$MapPath,$BackupPath)
    }
    finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}

# Bloco B: journal proprio; V nunca retoma a remocao automaticamente.
function Get-ExclusaoEntry {
    param([string]$Path)
    $parent = [IO.Path]::GetDirectoryName($Path)
    if (-not [IO.Directory]::Exists($parent)) { return $null }
    return Get-ChildItem -LiteralPath $parent -Force -ErrorAction Stop |
        Where-Object { $_.Name -ieq [IO.Path]::GetFileName($Path) }
}

function Get-ExclusaoHash {
    param([byte[]]$Bytes)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-','') }
    finally { $sha.Dispose() }
}

function ConvertTo-LojaMapBytes {
    param([object[]]$Lojas)
    $linhas = @('LOJA,CNPJ,NOME') + @($Lojas | Select-Object LOJA,CNPJ,NOME |
        ConvertTo-Csv -NoTypeInformation -Delimiter ',' | Select-Object -Skip 1)
    return ,((New-Object Text.UTF8Encoding($false)).GetBytes(($linhas -join "`r`n") + "`r`n"))
}

function Get-ExclusaoFisicaPlan {
    param([string]$Base,[object]$CadastroPlan)
    $res = Resolve-PastaFisicaINI-F -Base $Base -Identificador $CadastroPlan.Loja.CNPJ
    $fisica = Assert-INI-PastaFisica -Path $res.PastaArq
    $clientes = ConvertTo-NormalizedPath -Path (Join-Path $Base 'ARQ-CLIENTES')
    if ((ConvertTo-NormalizedPath -Path (Split-Path -Parent (Split-Path -Parent $fisica.Caminho))) -ine $clientes -or
        $fisica.CNPJLogico -cne $CadastroPlan.Loja.CNPJ) { throw 'Alvo fora da ARQ-CLIENTES esperada.' }
    Assert-ExpectedJunction -Path (Join-Path $Base 'ARQ') -ExpectedTarget $CadastroPlan.DestinoAtivo
    if ($fisica.Caminho -ieq $CadastroPlan.DestinoAtivo) { throw 'Base ativa nao pode ser excluida.' }
    Assert-ProcessosSistemaFechados -Base $Base
    # Sem excecao ABCFARMA.DAT. Recusa tambem links internos.
    $null = Test-ExclusiveAccess -DirectoryPath $fisica.Caminho
    return $fisica.Caminho
}

function Write-ExclusaoJournal {
    param([string]$Path,[object]$Record,[switch]$Create)
    $bytes = (New-Object Text.UTF8Encoding($false)).GetBytes(($Record | ConvertTo-Json -Compress) + "`r`n")
    $temp = $Path + '.tmp_' + [Guid]::NewGuid().ToString('N')
    $stream = $null
    try {
        $stream = [IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush($true)
        $stream.Dispose(); $stream=$null
        if ($Create) { [IO.File]::Move($temp,$Path) }
        else {
            $item = Get-ExclusaoEntry -Path $Path
            if ($null -eq $item -or $item.PSIsContainer -or (Test-ReparsePoint -Item $item)) { throw 'Journal ausente ou invalido.' }
            $old = [IO.File]::ReadAllText($Path) | ConvertFrom-Json
            if ($old.ID -cne $Record.ID) { throw 'Journal pertence a outra operacao.' }
            # PS 5.1 converte null em string vazia neste overload; usar backup explicito.
            $previous = $Path + '.prev_' + [Guid]::NewGuid().ToString('N')
            [IO.File]::Replace($temp,$Path,$previous)
            [IO.File]::Delete($previous)
        }
    }
    finally {
        if ($null -ne $stream) { $stream.Dispose() }
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

function Assert-ExclusaoTemporary {
    param([string]$Base,[object]$Record)
    $clientes = Join-Path $Base 'ARQ-CLIENTES'
    if ($Record.ID -cnotmatch '^[0-9a-f]{32}$' -or
        $Record.TEMPORARIO -ine (ConvertTo-NormalizedPath -Path (Join-Path $clientes ('_CCP_EXCLUSAO_' + $Record.ID)))) {
        throw 'Temporario fora do caminho autorizado.'
    }
    foreach ($path in @($Base,$clientes,$Record.TEMPORARIO)) { Assert-PhysicalSwitchPath -Path $path }
    Assert-ExpectedJunction -Path (Join-Path $Base 'ARQ') -ExpectedTarget $Record.ATIVA
    if ($Record.ATIVA -ieq $Record.TEMPORARIO -or $Record.ATIVA.StartsWith($Record.TEMPORARIO + '\',[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Temporario contem a base ativa.'
    }
}

function Move-ExclusaoDirectory {
    param([string]$Source,[string]$Destination)
    [IO.Directory]::Move($Source,$Destination)
}

function Remove-ExclusaoTemporary {
    param([string]$Base,[object]$Record)
    Assert-ExclusaoTemporary -Base $Base -Record $Record
    if ((Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($Record.MAPA))) -cne $Record.HASH_DEPOIS) {
        throw 'CSV mudou antes da remocao irreversivel.'
    }
    $null = Test-ExclusiveAccess -DirectoryPath $Record.TEMPORARIO
    # Enumeracao manual: nenhum Delete recursivo e nenhum seguimento de links.
    $folders = New-Object 'Collections.Generic.List[string]'
    $folders.Add($Record.TEMPORARIO)
    for ($i=0; $i -lt $folders.Count; $i++) {
        foreach ($entry in @(Get-ChildItem -LiteralPath $folders[$i] -Force -ErrorAction Stop)) {
            if (Test-ReparsePoint -Item $entry) { throw 'Reparse point encontrado durante remocao.' }
            if ($entry.PSIsContainer) { $folders.Add($entry.FullName); continue }
            Assert-ExclusaoTemporary -Base $Base -Record $Record
            $cursor = [IO.DirectoryInfo]::new($entry.DirectoryName)
            while ($null -ne $cursor) {
                Assert-PhysicalSwitchPath -Path $cursor.FullName
                $cursor = $cursor.Parent
            }
            $fresh = Get-Item -LiteralPath $entry.FullName -Force -ErrorAction Stop
            if ($fresh.PSIsContainer -or (Test-ReparsePoint -Item $fresh)) { throw 'Arquivo mudou durante remocao.' }
            if ((Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($Record.MAPA))) -cne $Record.HASH_DEPOIS) {
                throw 'CSV mudou durante remocao irreversivel.'
            }
            [IO.File]::Delete($entry.FullName)
        }
    }
    for ($i=$folders.Count-1; $i -ge 0; $i--) {
        Assert-ExclusaoTemporary -Base $Base -Record $Record
        $cursor = [IO.DirectoryInfo]::new($folders[$i])
        while ($null -ne $cursor) {
            Assert-PhysicalSwitchPath -Path $cursor.FullName
            $cursor = $cursor.Parent
        }
        [IO.Directory]::Delete($folders[$i],$false)
    }
}

function Invoke-ExclusaoFisica {
    param([string]$Base,[object]$Plan,[string]$Source,[string]$BackupPath,[string]$LogPath)
    $journal = Join-Path (Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG') 'exclusao_pendente.txt'
    $id = [Guid]::NewGuid().ToString('N')
    $record = [PSCustomObject]@{
        VERSAO=1; ID=$id; INICIO=(Get-Date -Format s); FASE='PREPARADA'; CNPJ=$Plan.Loja.CNPJ;
        ORIGEM=$Source; TEMPORARIO=(Join-Path (Join-Path $Base 'ARQ-CLIENTES') ('_CCP_EXCLUSAO_' + $id));
        ATIVA=$Plan.DestinoAtivo; MAPA=$Plan.MapPath; BACKUP=$BackupPath;
        HASH_ANTES=(Get-ExclusaoHash -Bytes $Plan.Original);
        HASH_DEPOIS=(Get-ExclusaoHash -Bytes (ConvertTo-LojaMapBytes -Lojas $Plan.NovasLojas))
    }
    $journalCreated=$false; $purgeStarted=$false; $changed=$false
    try {
        Assert-NoCadastroPending -Base $Base
        $confirmed = Get-ExclusaoFisicaPlan -Base $Base -CadastroPlan $Plan
        if ($confirmed -ine $Source -or $null -ne (Get-ExclusaoEntry -Path $record.TEMPORARIO)) { throw 'Alvo ou temporario mudou.' }
        Write-ExclusaoJournal -Path $journal -Record $record -Create
        $journalCreated=$true
        Move-ExclusaoDirectory -Source $Source -Destination $record.TEMPORARIO
        Assert-ExclusaoTemporary -Base $Base -Record $record
        $record.FASE='MOVIDA'; Write-ExclusaoJournal -Path $journal -Record $record
        Save-LojaMapReorganizado -MapPath $Plan.MapPath -Original $Plan.Original -Lojas $Plan.NovasLojas -BackupPath $BackupPath
        $changed=$true
        if ((Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($Plan.MapPath))) -cne $record.HASH_DEPOIS -or
            (Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($BackupPath))) -cne $record.HASH_ANTES) { throw 'CSV/backup nao confirmado.' }
        $null = Read-LojaMap -MapPath $Plan.MapPath
        $record.FASE='CSV_CONFIRMADO'; Write-ExclusaoJournal -Path $journal -Record $record
        Assert-ExclusaoTemporary -Base $Base -Record $record
        Assert-ProcessosSistemaFechados -Base $Base
        $record.FASE='REMOVENDO'; Write-ExclusaoJournal -Path $journal -Record $record
        $purgeStarted=$true
        Remove-ExclusaoTemporary -Base $Base -Record $record
        $parent = Split-Path -Parent $Source
        Assert-PhysicalSwitchPath -Path $parent
        if (@(Get-ChildItem -LiteralPath $parent -Force -ErrorAction Stop).Count -eq 0) {
            [IO.Directory]::Delete($parent,$false)
        }
        Assert-ExpectedJunction -Path (Join-Path $Base 'ARQ') -ExpectedTarget $Plan.DestinoAtivo
        Write-SwitchLog -LogPath $LogPath -Message ('SUCESSO FISICO | CNPJ=' + $record.CNPJ + ' | BACKUP=' + $BackupPath)
        $record.FASE='CONCLUIDA'; Write-ExclusaoJournal -Path $journal -Record $record
        [IO.File]::Delete($journal)
        return [PSCustomObject]@{ Changed=$true; Message=('Cadastro e ARQ excluidos. Backup: ' + $BackupPath) }
    }
    catch {
        $falha=$_.Exception.Message
        # Mesmo com erro em Replace, o CSV pode ter sido substituido.
        # Jamais restaurar cadastro/base depois do inicio de remocao irreversivel.
        try {
            $hash = Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($Plan.MapPath))
            $changed = ($hash -cne $record.HASH_ANTES)
            if ($journalCreated -and -not $purgeStarted -and $hash -ceq $record.HASH_ANTES -and
                $null -eq (Get-ExclusaoEntry -Path $Source) -and $null -ne (Get-ExclusaoEntry -Path $record.TEMPORARIO)) {
                Assert-ExclusaoTemporary -Base $Base -Record $record
                $null = Test-ExclusiveAccess -DirectoryPath $record.TEMPORARIO
                $parent = Split-Path -Parent $Source
                $null = Assert-INI-PastaFisica -Path $Plan.DestinoAtivo
                Assert-PhysicalSwitchPath -Path $parent
                Move-ExclusaoDirectory -Source $record.TEMPORARIO -Destination $Source
                $record.FASE='REVERTIDA'; Write-ExclusaoJournal -Path $journal -Record $record
            }
        }
        catch { $changed=$true; $falha += ' | Estado/reversao nao confirmado: ' + $_.Exception.Message }
        try { Write-SwitchLog -LogPath $LogPath -Message ('ERRO FISICO | ID=' + $id + ' | FASE=' + $record.FASE + ' | ' + $falha) } catch { }
        return [PSCustomObject]@{ Changed=$changed; Message=('Exclusao fisica nao concluida. Preserve journal, backup e bases; use V. ' + $falha) }
    }
}

function Get-DiagnosticoExclusao {
    param([string]$Base)
    $path = Join-Path (Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG') 'exclusao_pendente.txt'
    $result = [PSCustomObject]@{ Estado='EXCLUSAO INCONSISTENTE'; Detalhe=''; Bloqueado=$true; Encontrado=$true }
    try {
        foreach ($dir in @($Base,(Join-Path $Base 'TROCA_ARQ'),(Split-Path -Parent $path),(Join-Path $Base 'ARQ-CLIENTES'))) {
            Assert-PhysicalSwitchPath -Path $dir
        }
        $item=Get-ExclusaoEntry -Path $path
        if ($null -eq $item -or $item.PSIsContainer -or (Test-ReparsePoint -Item $item) -or $item.Length -gt 65536) { throw 'Journal ausente/invalido.' }
        $r=[IO.File]::ReadAllText($path) | ConvertFrom-Json
        if ($r.VERSAO -ne 1 -or $r.ID -cnotmatch '^[0-9a-f]{32}$' -or $r.CNPJ -cnotmatch '^[0-9]{14}$' -or
            $r.HASH_ANTES -cnotmatch '^[0-9A-F]{64}$' -or $r.HASH_DEPOIS -cnotmatch '^[0-9A-F]{64}$' -or
            $r.FASE -notin @('PREPARADA','MOVIDA','CSV_CONFIRMADO','REMOVENDO','REVERTIDA','CONCLUIDA')) { throw 'Campos invalidos.' }
        $clients=ConvertTo-NormalizedPath -Path (Join-Path $Base 'ARQ-CLIENTES')
        $parent=Split-Path -Parent $r.ORIGEM
        $leaf=Split-Path -Leaf $parent
        if ($leaf -cnotmatch '^[0-9]{11,14}$' -or $leaf.PadLeft(14,'0') -cne $r.CNPJ -or
            $r.ORIGEM -ine (Join-Path (Join-Path $clients $leaf) 'ARQ') -or
            $r.TEMPORARIO -ine (Join-Path $clients ('_CCP_EXCLUSAO_' + $r.ID)) -or
            $r.MAPA -ine (Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv') -or
            $r.BACKUP -cnotmatch ('^' + [regex]::Escape($r.MAPA) + '\.bak_[0-9]{8}_[0-9]{6}_[0-9a-f]{32}$')) { throw 'Caminhos do journal invalidos.' }
        Assert-ExpectedJunction -Path (Join-Path $Base 'ARQ') -ExpectedTarget $r.ATIVA
        $null=Assert-INI-PastaFisica -Path $r.ATIVA
        if ($r.ATIVA -ieq $r.ORIGEM) { throw 'Journal indica loja ativa como alvo.' }
        foreach($p in @($r.ORIGEM,$r.TEMPORARIO)) {
            $e=Get-ExclusaoEntry -Path $p
            if ($null -ne $e) { Assert-PhysicalSwitchPath -Path $p }
        }
        $mapItem=Get-ExclusaoEntry -Path $r.MAPA
        if ($null -eq $mapItem -or $mapItem.PSIsContainer -or (Test-ReparsePoint -Item $mapItem)) { throw 'CSV invalido.' }
        $hash=Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($r.MAPA))
        $lojas=@(Read-LojaMap -MapPath $r.MAPA)
        $current=Get-CurrentArq -ArqPath (Join-Path $Base 'ARQ')
        $ativas=@(Get-LojaStatus -Lojas $lojas -ClientsPath $clients -Current $current | Where-Object { $_.STATUS -ceq 'ATIVA' })
        if ($ativas.Count -ne 1 -or $ativas[0].CNPJ -ceq $r.CNPJ) { throw 'Loja ativa nao confirmada pelo CSV.' }
        if ($hash -ceq $r.HASH_DEPOIS) {
            $backup=Get-ExclusaoEntry -Path $r.BACKUP
            if ($null -eq $backup -or $backup.PSIsContainer -or (Test-ReparsePoint -Item $backup) -or
                (Get-ExclusaoHash -Bytes ([IO.File]::ReadAllBytes($r.BACKUP))) -cne $r.HASH_ANTES) { throw 'Backup do CSV ausente ou divergente.' }
        }
        $origem=$null -ne (Get-ExclusaoEntry -Path $r.ORIGEM)
        $temp=$null -ne (Get-ExclusaoEntry -Path $r.TEMPORARIO)
        if ($hash -ceq $r.HASH_ANTES -and $origem -and -not $temp -and $r.FASE -in @('PREPARADA','REVERTIDA')) { $result.Estado='EXCLUSAO NAO EFETIVADA / REVERTIDA' }
        elseif ($hash -ceq $r.HASH_ANTES -and -not $origem -and $temp -and $r.FASE -in @('PREPARADA','MOVIDA')) { $result.Estado='EXCLUSAO ANTES DO CSV' }
        elseif ($hash -ceq $r.HASH_DEPOIS -and -not $origem -and $temp) { $result.Estado='EXCLUSAO COM LIMPEZA PENDENTE' }
        elseif ($hash -ceq $r.HASH_DEPOIS -and -not $origem -and -not $temp -and $r.FASE -in @('CSV_CONFIRMADO','REMOVENDO','CONCLUIDA')) { $result.Estado='EXCLUSAO COM REGISTRO RESIDUAL' }
        $result.Detalhe='Fase registrada: ' + $r.FASE + '. Conferir CSV, backup e estado fisico; sem recuperacao automatica.'
    }
    catch { $result.Detalhe='Validacao bloqueada: ' + $_.Exception.Message }
    return $result
}

function Invoke-ExclusaoCadastro {
    param([string]$Base,[string]$SelectedKey)
    if ($Demo -or $SemMenu) {
        return [PSCustomObject]@{ Changed=$false; Message='Exclusao desabilitada em Demo/SemMenu.' }
    }
    $lock = $null
    $plan = $null
    $backup = ''
    $attempted = $false
    $changed = $false
    $logPath = ''
    try {
        if ($SelectedKey -cnotmatch '^[0-9]{2}\|([0-9]{14})$') { throw 'Selecione uma loja real com ENTER antes de usar E.' }
        $cnpj = $matches[1]
        $lock = Enter-CadastroLock -Base $Base
        $plan = Get-ExclusaoCadastroPlan -Base $Base -Cnpj $cnpj
        if (($plan.Loja.LOJA + '|' + $plan.Loja.CNPJ) -cne $SelectedKey) { throw 'Selecao desatualizada. Selecione novamente.' }
        Write-Host ''
        Write-SistemaContexto -Base $Base
        Write-Host ('  EXCLUIR: LOJA ' + $plan.Loja.LOJA + ' | ' + $cnpj + ' | ' + $plan.Loja.NOME) -ForegroundColor Yellow
        Write-MenuKeys '  [1/C] Excluir somente cadastro  [2] Excluir cadastro e ARQ fisica  [Q] Cancelar'
        $modo = (Read-Host '  Opcao').Trim().ToUpperInvariant()
        if ($modo -notin @('1','C','2')) {
            return [PSCustomObject]@{ Changed=$false; Message='Exclusao cancelada.' }
        }
        $fisica = ($modo -ceq '2')
        $source = ''
        if ($fisica) {
            Write-Host '  MODALIDADE: EXCLUIR CADASTRO E BASE FISICA' -ForegroundColor Yellow
            $source = Get-ExclusaoFisicaPlan -Base $Base -CadastroPlan $plan
            Write-Host ('  ARQ A EXCLUIR DEFINITIVAMENTE: ' + $source) -ForegroundColor Yellow
        }
        else {
            Write-Host '  MODALIDADE: EXCLUIR SOMENTE CADASTRO'
            Write-Host '  Pastas e INIs serao preservados.'
        }
        Write-Host '  Lojas restantes serao renumeradas:'
        foreach ($loja in $plan.NovasLojas) { Write-Host ('  ' + $loja.LOJA + ' | ' + $loja.CNPJ + ' | ' + $loja.NOME) }
        $confirmacao = Read-Host ('  Digite somente o CNPJ completo (14 digitos): ' + $cnpj + ' (Q cancela)')
        if ($confirmacao -cne $cnpj) {
            return [PSCustomObject]@{ Changed=$false; Message='Exclusao cancelada.' }
        }
        $recheck = Get-ExclusaoCadastroPlan -Base $Base -Cnpj $cnpj
        if ([Convert]::ToBase64String($plan.Original) -cne [Convert]::ToBase64String($recheck.Original) -or
            $plan.DestinoAtivo -ine $recheck.DestinoAtivo) { throw 'CSV ou Junction mudou apos a previa. Selecione novamente.' }
        $logs = Join-Path (Join-Path $Base 'TROCA_ARQ') 'LOGS'
        Assert-PhysicalSwitchPath -Path $logs
        $logCandidate = Join-Path $logs ('Exclusao_Lojas_' + (Get-Date -Format 'yyyy-MM-dd') + '.log')
        $logEntries = @(Get-ChildItem -LiteralPath $logs -Force -ErrorAction Stop |
            Where-Object { $_.Name -ieq [IO.Path]::GetFileName($logCandidate) })
        if ($logEntries.Count -gt 0 -and ($logEntries[0].PSIsContainer -or (Test-ReparsePoint -Item $logEntries[0]))) {
            throw 'Log deve ser arquivo fisico comum.'
        }
        $logPath = $logCandidate
        $backup = $plan.MapPath + '.bak_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [Guid]::NewGuid().ToString('N')
        $renumeracao = @($plan.NovasLojas | ForEach-Object { $_.CNPJ + '=' + $_.LOJA }) -join ';'
        Write-SwitchLog -LogPath $logPath -Message ('INICIO | MODALIDADE=' + $modo + ' | LOJA=' + $plan.Loja.LOJA + ' CNPJ=' + $cnpj + ' | BACKUP=' + $backup + ' | NOVA_NUMERACAO=' + $renumeracao)
        Assert-NoCadastroPending -Base $Base
        Assert-ExpectedJunction -Path (Join-Path $Base 'ARQ') -ExpectedTarget $plan.DestinoAtivo
        if ($fisica) {
            return (Invoke-ExclusaoFisica -Base $Base -Plan $plan -Source $source -BackupPath $backup -LogPath $logPath)
        }
        $attempted = $true
        Save-LojaMapReorganizado -MapPath $plan.MapPath -Original $plan.Original -Lojas $plan.NovasLojas -BackupPath $backup
        $changed = $true
        $apos = @(Read-LojaMap -MapPath $plan.MapPath)
        if (($apos | ConvertTo-Csv -NoTypeInformation | Out-String) -cne
            ($plan.NovasLojas | ConvertTo-Csv -NoTypeInformation | Out-String)) { throw 'Verificacao posterior do CSV falhou.' }
        if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($backup)) -cne [Convert]::ToBase64String($plan.Original)) {
            throw 'Verificacao posterior do backup falhou.'
        }
        Assert-ExpectedJunction -Path (Join-Path $Base 'ARQ') -ExpectedTarget $plan.DestinoAtivo
        Write-SwitchLog -LogPath $logPath -Message ('SUCESSO | CNPJ=' + $cnpj + ' | BACKUP=' + $backup)
        return [PSCustomObject]@{ Changed=$true; Message=('Cadastro excluido e lojas renumeradas. Base preservada. Backup: ' + $backup) }
    }
    catch {
        $falha = $_.Exception.Message
        if ($attempted -and -not $changed) {
            try { $changed = ([Convert]::ToBase64String([IO.File]::ReadAllBytes($plan.MapPath)) -cne [Convert]::ToBase64String($plan.Original)) }
            catch { $changed = $true }
        }
        if ($logPath -ne '') {
            try { Write-SwitchLog -LogPath $logPath -Message ('ERRO | CSV_ALTERADO_OU_INCERTO=' + $changed + ' | BACKUP=' + $backup + ' | ' + $falha) } catch { }
        }
        $message = if ($changed) { 'CSV alterado ou resultado incerto; confira cadastro, backup e log. ' + $falha }
                   else { 'Exclusao bloqueada: ' + $falha }
        return [PSCustomObject]@{ Changed=$changed; Message=$message }
    }
    finally { if ($null -ne $lock) { $lock.Dispose() } }
}

function Assert-INI-PastaFisica {
    param([Parameter(Mandatory = $true)][string]$Path)

    $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    if (-not [System.IO.Directory]::Exists($full)) {
        throw "Pasta ARQ fisica nao encontrada: $full"
    }
    $arq = [System.IO.DirectoryInfo]::new($full)
    $cnpjDir = $arq.Parent
    if ($null -eq $cnpjDir) { throw 'Pasta ARQ sem diretorio CNPJ.' }
    $clientesDir = $cnpjDir.Parent
    if ($null -eq $clientesDir) { throw 'Pasta ARQ sem ARQ-CLIENTES.' }
    if ($arq.Name -ine 'ARQ' -or $clientesDir.Name -ine 'ARQ-CLIENTES' -or
        $cnpjDir.Name -cnotmatch '^[0-9]{11,14}$') {
        throw 'Esperado caminho fisico ARQ-CLIENTES\<identificador de 11 a 14 digitos>\ARQ.'
    }
    # Nunca aceita Junctions nem links nos ancestrais do INI.
    $cursor = $arq
    while ($null -ne $cursor) {
        if (($cursor.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Operacao bloqueada: diretorio e link/reparse point: $($cursor.FullName)"
        }
        $cursor = $cursor.Parent
    }
    return [PSCustomObject]@{
        Caminho=$full; CnpjPasta=$cnpjDir.Name;
        CNPJLogico=$cnpjDir.Name.PadLeft(14, [char]'0')
    }
}

function Assert-INI-ArquivoNormal {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not [System.IO.File]::Exists($Path)) { throw "Arquivo nao encontrado: $Path" }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Arquivo link/reparse point bloqueado: $Path"
    }
    if ($item.Length -gt 2097152) {
        throw "INI maior que 2 MiB; verificacao manual necessaria: $Path"
    }
}

function Read-INI-Bytes {
    param([Parameter(Mandatory = $true)][string]$Path)
    Assert-INI-ArquivoNormal -Path $Path
    $bytes = [System.IO.File]::ReadAllBytes($Path)

    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $utf8 = [System.Text.UTF8Encoding]::new($false, $true)
        return $utf8.GetString($bytes, 3, $bytes.Length - 3)
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        return [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
        return [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    if ($bytes.Length -ge 4 -and $bytes[0] -eq 0x00 -and $bytes[1] -eq 0x00 -and
        $bytes[2] -eq 0xFE -and $bytes[3] -eq 0xFF) {
        throw 'Codificacao UTF-32 nao suportada neste teste.'
    }

    $strictUtf8 = [System.Text.UTF8Encoding]::new($false, $true)
    try { return $strictUtf8.GetString($bytes) }
    catch [System.Text.DecoderFallbackException] {
        # Windows PowerShell 5.1: usa a pagina de codigo ANSI do Windows.
        return [System.Text.Encoding]::Default.GetString($bytes)
    }
}

function Read-INI-Empresa {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$CnpjPasta = ''
    )
    $texto = Read-INI-Bytes -Path $Path
    $secao = ''
    $valores = @{}
    foreach ($linha in ($texto -split '\r\n|\n|\r')) {
        if ($linha -match '^\s*\[([^\]]+)\]\s*$') {
            $secao = $matches[1].Trim()
            continue
        }
        if ($secao -ine 'Empresa') { continue }
        if ($linha -match '^\s*([^=;#\s]+)\s*=(.*)$') {
            $chave = $matches[1].Trim()
            $valorLido = $matches[2].Trim()
        }
        else { continue }
        if ($chave -ine 'NomeLoja' -and $chave -ine 'CNPJ') { continue }
        if ($valores.ContainsKey($chave)) { throw "Campo duplicado em [Empresa]: $chave" }
        $valores[$chave] = $valorLido
    }
    if (-not $valores.ContainsKey('NomeLoja') -or -not $valores.ContainsKey('CNPJ')) {
        throw 'INI nao contem NomeLoja e CNPJ na secao [Empresa].'
    }
    $nome = [string]$valores['NomeLoja']
    $cnpjInformado = ([string]$valores['CNPJ']) -replace '[\.\-/\s]', ''
    if ($nome.Length -lt 2 -or $nome.Length -gt 80 -or
        $nome -match '[,\r\n"\x00-\x1F]' -or $nome -match '^[=+@-]') {
        throw 'NomeLoja nao atende ao formato aceito pelo cadastro atual.'
    }
    $cnpj = ConvertTo-CNPJLogicoINI-F -Valor $cnpjInformado
    # A importacao I passa o nome da pasta para validar a correspondencia.
    # A opcao A le um ARQ solto, que ainda nao possui pasta CNPJ.
    if (-not [string]::IsNullOrWhiteSpace($CnpjPasta)) {
        $pastaLogica = ConvertTo-CNPJLogicoINI-F -Valor $CnpjPasta
        if ($cnpj -cne $pastaLogica) {
            throw "CNPJ do INI nao corresponde a pasta fisica ($CnpjPasta). Cadastro bloqueado."
        }
    }
    return [PSCustomObject]@{
        NomeLoja=$nome; CNPJ=$cnpj; CNPJInformado=$cnpjInformado
    }
}

function Get-INI-CandidatosCadastro {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [Parameter(Mandatory=$true)][AllowEmptyCollection()][object[]]$Existentes
    )
    $clientes = Join-Path $Base 'ARQ-CLIENTES'
    Assert-DiretorioFisicoINI-F -Path $clientes -Descricao 'ARQ-CLIENTES'
    $cadCnpj = @{}
    foreach ($l in $Existentes) { $cadCnpj[[string]$l.CNPJ] = $true }
    $candidatos = @()
    $vistos = @{}
    foreach ($pastaCnpj in @(Get-ChildItem -LiteralPath $clientes -Directory -Force -ErrorAction Stop)) {
        if ($pastaCnpj.Name -cnotmatch '^[0-9]{11,14}$') { continue }
        $cnpjLogico = ConvertTo-CNPJLogicoINI-F -Valor $pastaCnpj.Name
        if ($cadCnpj.ContainsKey($cnpjLogico)) { continue }
        $pastaArq = Join-Path $pastaCnpj.FullName 'ARQ'
        $iniOriginal = Join-Path $pastaArq 'CCPinfo-ORG.ini'
        if (-not [System.IO.File]::Exists($iniOriginal)) { continue }
        # Resolver TODOS os equivalentes antes de propor uma importacao.
        # Ambiguidades bloqueiam a lista; nenhuma pasta e escolhida por ordem.
        $res = Resolve-PastaFisicaINI-F -Base $Base -Identificador $cnpjLogico
        if ($res.PastaArq -ine (ConvertTo-NormalizedPath -Path $pastaArq)) {
            throw 'Resolvedor retornou pasta diferente da candidata. Cadastro bloqueado.'
        }
        if ($vistos.ContainsKey($cnpjLogico)) {
            throw "Identificador duplicado entre candidatas: $cnpjLogico"
        }
        $vistos[$cnpjLogico] = $true
        $candidatos += [PSCustomObject]@{
            CNPJ=$cnpjLogico; PastaArq=$res.PastaArq;
            NomePastaFisica=$res.NomePastaFisica
        }
    }
    return @($candidatos | Sort-Object CNPJ)
}

function Read-INI-CadastroPreservado {
    param(
        [Parameter(Mandatory=$true)][string]$PastaArq,
        [Parameter(Mandatory=$true)][string]$CnpjEsperado
    )
    $fisica = Assert-INI-PastaFisica -Path $PastaArq
    $logico = ConvertTo-CNPJLogicoINI-F -Valor $CnpjEsperado
    if ($fisica.CNPJLogico -cne $logico) {
        throw 'Identificador da pasta selecionada nao corresponde ao CNPJ esperado.'
    }
    $base = $null
    $arqDir = [System.IO.DirectoryInfo]::new($fisica.Caminho)
    $base = $arqDir.Parent.Parent.Parent.FullName
    $res = Resolve-PastaFisicaINI-F -Base $base -Identificador $logico
    if ($res.PastaArq -ine $fisica.Caminho) {
        throw 'A pasta fisica resolvida mudou. Cadastro bloqueado.'
    }
    $original = Join-Path $fisica.Caminho 'CCPinfo-ORG.ini'
    Assert-INI-ArquivoNormal -Path $original
    $hashAntes = (Get-FileHash -LiteralPath $original -Algorithm SHA256).Hash
    $empresa = Read-INI-Empresa -Path $original -CnpjPasta $fisica.CnpjPasta
    $hashDepois = (Get-FileHash -LiteralPath $original -Algorithm SHA256).Hash
    if ($hashAntes -cne $hashDepois) {
        throw 'CCPinfo-ORG.ini foi modificado durante a leitura.'
    }
    return [PSCustomObject]@{
        CNPJ=$empresa.CNPJ; CNPJInformado=$empresa.CNPJInformado;
        NomeLoja=$empresa.NomeLoja; NomePastaFisica=$res.NomePastaFisica;
        Fonte=$original; HashSHA256=$hashAntes
    }
}

# RC3 - Plano somente de leitura para uma ARQ solta diretamente em ARQ-CLIENTES.
# Nao examina subpastas arbitrarias, nao aceita links e nao escolhe destino existente.
function Get-AutoCadastroPlan {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [Parameter(Mandatory=$true)][AllowEmptyCollection()][object[]]$Existentes
    )
    Assert-SistemaContexto -Base $Base
    $clientes = Join-Path $Base 'ARQ-CLIENTES'
    Assert-PhysicalSwitchPath -Path $Base -Description 'Pasta base'
    Assert-PhysicalSwitchPath -Path $clientes -Description 'ARQ-CLIENTES'
    $origem = Join-Path $clientes 'ARQ'
    Assert-PhysicalSwitchPath -Path $origem -Description 'ARQ solta do novo cliente'
    $junction = Get-CurrentArq -ArqPath (Join-Path $Base 'ARQ')
    if ($junction.Tipo -cne 'JUNCTION') {
        throw 'Junction atual nao foi identificado como integro. Operacao bloqueada.'
    }
    if ($junction.Destino -ieq (ConvertTo-NormalizedPath -Path $origem)) {
        throw 'A pasta ARQ solta esta em uso pelo Junction. Operacao bloqueada.'
    }

    $ini = Join-Path $origem 'CCPinfo.ini'
    Assert-INI-ArquivoNormal -Path $ini
    $hashIni = (Get-FileHash -LiteralPath $ini -Algorithm SHA256).Hash
    $empresa = Read-INI-Empresa -Path $ini
    $hashIniDepois = (Get-FileHash -LiteralPath $ini -Algorithm SHA256).Hash
    if ($hashIni -cne $hashIniDepois) { throw 'CCPinfo.ini foi alterado durante a leitura.' }
    $org = Join-Path $origem 'CCPinfo-ORG.ini'
    $hashOrg = ''
    if (Test-Path -LiteralPath $org) {
        Assert-INI-ArquivoNormal -Path $org
        $hashOrg = (Get-FileHash -LiteralPath $org -Algorithm SHA256).Hash
        $preservado = Read-INI-Empresa -Path $org
        if ($preservado.CNPJ -cne $empresa.CNPJ -or $preservado.NomeLoja -cne $empresa.NomeLoja) {
            throw 'CCPinfo.ini e CCPinfo-ORG.ini identificam clientes diferentes. Conferencia manual necessaria.'
        }
        if ((Get-FileHash -LiteralPath $org -Algorithm SHA256).Hash -cne $hashOrg) {
            throw 'CCPinfo-ORG.ini mudou durante a consulta.'
        }
    }
    $cnpj = $empresa.CNPJ
    foreach ($loja in $Existentes) {
        if ([string]$loja.CNPJ -ceq $cnpj) {
            throw ('Cliente ja cadastrado no CSV: loja ' + [string]$loja.LOJA)
        }
    }
    # Considera tambem nomes fisicos de 11 a 14 digitos com zeros omitidos.
    # Nao renomeia nem mescla qualquer pasta existente.
    foreach ($item in @(Get-ChildItem -LiteralPath $clientes -Directory -Force -ErrorAction Stop)) {
        if ($item.Name -cmatch '^[0-9]{11,14}$' -and
            $item.Name.PadLeft(14, [char]'0') -ceq $cnpj) {
            throw ('Ja existe pasta fisica equivalente: ' + $item.FullName)
        }
    }
    $pastaCnpj = Join-Path $clientes $cnpj
    if (Test-Path -LiteralPath $pastaCnpj) {
        throw ('Destino ja existe. Nao mesclar: ' + $pastaCnpj)
    }
    # Uma nova pasta usa CNPJ logico de 14 digitos; pastas legadas nao mudam.
    return [PSCustomObject]@{
        Origem=$origem; PastaCnpj=$pastaCnpj;
        DestinoArq=(Join-Path $pastaCnpj 'ARQ');
        CNPJ=$cnpj; CNPJInformado=$empresa.CNPJInformado;
        NomeLoja=$empresa.NomeLoja; INI=$ini; ORG=$org;
        HashINI=$hashIni; HashORG=$hashOrg
    }
}

function Invoke-CadastroAutomatico {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [Parameter(Mandatory=$true)][AllowEmptyCollection()][object[]]$Existentes
    )
    if ($Demo) {
        Write-Host '  Opcao A desabilitada no modo DEMO.' -ForegroundColor Yellow
        return $null
    }
    $map = Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv'
    try {
        $plano = Get-AutoCadastroPlan -Base $Base -Existentes $Existentes
    }
    catch {
        Write-Host ('  AUTOMATICO BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
        [void](Read-Host '  Pressione ENTER para retornar')
        return $null
    }

    $sugestao = ''
    for ($n=1; $n -le 99; $n++) {
        $num = '{0:D2}' -f $n
        if (@($Existentes | Where-Object { $_.LOJA -eq $num }).Count -eq 0) {
            $sugestao=$num
            break
        }
    }
    if ($sugestao -eq '') {
        Write-Host '  Nenhum numero de loja disponivel (01-99).' -ForegroundColor Red
        [void](Read-Host '  Pressione ENTER para retornar')
        return $null
    }
    Write-Host ''
    Write-Host '  CADASTRO AUTOMATICO - PREVIA SEM ALTERACOES' -ForegroundColor Cyan
    Write-Host ('  CLIENTE : ' + $plano.NomeLoja)
    Write-Host ('  CNPJ    : ' + (Format-CNPJ -Cnpj $plano.CNPJ))
    Write-Host ('  ORIGEM  : ' + $plano.Origem)
    Write-Host ('  DESTINO : ' + $plano.DestinoArq)
    Write-Host ('  INI     : ' + $plano.INI)
    Write-Host '  A operacao preservara o INI, movera a pasta ARQ inteira e gravara o CSV.' -ForegroundColor Yellow
    Write-Host '  Nao substitui pastas, nao move DAT individualmente e nao troca o Junction.' -ForegroundColor Yellow
    Write-Host ('  Feche ' + (Get-SistemaRotulo -Base $Base) + ' e qualquer programa que utilize esta base antes de confirmar.') -ForegroundColor Yellow
    $numero = (Read-Host ('  Numero da LOJA no gerenciador (01-99) [' + $sugestao + ']')).Trim()
    if ($numero.ToUpperInvariant() -eq 'Q') { return $null }
    if ($numero -eq '') { $numero = $sugestao }
    if ($numero -notmatch '^([1-9]|0[1-9]|[1-9][0-9])$') {
        Write-Host '  Numero de loja invalido (01-99).' -ForegroundColor Red
        [void](Read-Host '  Pressione ENTER para retornar')
        return $null
    }
    $numero = '{0:D2}' -f [int]::Parse($numero, [System.Globalization.CultureInfo]::InvariantCulture)
    if (@($Existentes | Where-Object { $_.LOJA -eq $numero }).Count -gt 0) {
        Write-Host ('  Loja ' + $numero + ' ja cadastrada.') -ForegroundColor Red
        [void](Read-Host '  Pressione ENTER para retornar')
        return $null
    }
    Write-Host ('  LOJA ' + $numero + ' | ' + $plano.NomeLoja) -ForegroundColor White
    if (-not $HabilitarCadastroAutomatico) {
        Write-Host '  PREVIA APENAS: gravacao do automatico desabilitada nesta execucao.' -ForegroundColor Yellow
        Write-Host '  Para teste de gravacao, sera necessario -HabilitarCadastroAutomatico.' -ForegroundColor Yellow
        [void](Read-Host '  Pressione ENTER para retornar (nenhuma alteracao)')
        return $null
    }
    $confirma = (Read-Host '  Digite ORGANIZAR para mover ARQ e cadastrar (Q cancela)').Trim().ToUpperInvariant()
    if ($confirma -cne 'ORGANIZAR') {
        Write-Host '  Operacao cancelada, sem alteracoes.' -ForegroundColor Yellow
        return $null
    }

    $lockStream = $null
    $movida = $false
    $pastaCriada = $false
    $csvGravado = $false
    try {
        $config = Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG'
        $lockStream = Enter-CadastroLock -Base $Base
        Assert-NoCadastroPending -Base $Base
        if ([System.IO.File]::Exists((Join-Path $config 'troca_pendente.txt'))) {
            throw 'Existe troca pendente. Resolva antes de cadastrar automaticamente.'
        }
        # Revalidar sob lock, pois a previa nao garante estado atual.
        $atuais = @(Read-LojaMap -MapPath $map)
        if (@($atuais | Where-Object { $_.LOJA -eq $numero }).Count -gt 0) {
            throw ('Loja ' + $numero + ' foi cadastrada por outra operacao.')
        }
        $novo = Get-AutoCadastroPlan -Base $Base -Existentes $atuais
        if ($novo.Origem -ine $plano.Origem -or
            $novo.DestinoArq -ine $plano.DestinoArq -or
            $novo.CNPJ -cne $plano.CNPJ -or
            $novo.NomeLoja -cne $plano.NomeLoja -or
            $novo.HashINI -cne $plano.HashINI -or
            $novo.HashORG -cne $plano.HashORG) {
            throw 'Dados da origem mudaram apos a previa. Operacao cancelada.'
        }
        $arquivos = Test-ExclusiveAccess -DirectoryPath $plano.Origem
        if ($arquivos -lt 2) {
            throw 'ARQ solta nao possui arquivos suficientes para cadastro; verifique a copia.'
        }
        # Preservacao byte a byte, criando somente se ainda nao houver copia.
        if (-not [System.IO.File]::Exists($plano.ORG)) {
            $bytes = [System.IO.File]::ReadAllBytes($plano.INI)
            $stream = $null
            try {
                $stream = [System.IO.File]::Open($plano.ORG,
                    [System.IO.FileMode]::CreateNew,
                    [System.IO.FileAccess]::Write,
                    [System.IO.FileShare]::None)
                $stream.Write($bytes, 0, $bytes.Length)
                $stream.Flush()
            }
            finally { if ($null -ne $stream) { $stream.Dispose() } }
            if ((Get-FileHash -LiteralPath $plano.ORG -Algorithm SHA256).Hash -cne $plano.HashINI) {
                throw 'Hash da copia CCPinfo-ORG.ini diferente da origem.'
            }
        }
        # Nenhuma limpeza recursiva; move somente a pasta completa no mesmo volume.
        if (Test-Path -LiteralPath $plano.PastaCnpj) {
            throw 'Pasta de destino passou a existir. Nao mesclar.'
        }
        [void][System.IO.Directory]::CreateDirectory($plano.PastaCnpj)
        $pastaCriada = $true
        [System.IO.Directory]::Move($plano.Origem, $plano.DestinoArq)
        $movida = $true
        $resolvido = Resolve-PastaFisicaINI-F -Base $Base -Identificador $plano.CNPJ
        if ($resolvido.PastaArq -ine (ConvertTo-NormalizedPath -Path $plano.DestinoArq)) {
            throw 'A pasta movida nao foi resolvida corretamente.'
        }
        $dados = Read-INI-CadastroPreservado -PastaArq $plano.DestinoArq -CnpjEsperado $plano.CNPJ
        if ($dados.NomeLoja -cne $plano.NomeLoja -or $dados.CNPJ -cne $plano.CNPJ) {
            throw 'INI preservado nao corresponde ao cadastro proposto.'
        }
        $backup = Save-LojaCadastro -MapPath $map -Numero $numero -Cnpj $plano.CNPJ -Nome $plano.NomeLoja
        $csvGravado = $true
        Write-Host '  CADASTRO AUTOMATICO CONCLUIDO.' -ForegroundColor Green
        Write-Host ('  PASTA : ' + $plano.DestinoArq)
        Write-Host ('  BACKUP DO CSV : ' + $backup)
        try {
            $logDir = Join-Path (Join-Path $Base 'TROCA_ARQ') 'LOGS'
            if ([System.IO.Directory]::Exists($logDir)) {
                Write-SwitchLog -LogPath (Join-Path $logDir ('Cadastro_Automatico_' + (Get-Date -Format 'yyyy-MM-dd') + '.log')) -Message `
                    ('LOJA=' + $numero + ' CNPJ=' + $plano.CNPJ + ' ORIGEM=' + $plano.Origem + ' DESTINO=' + $plano.DestinoArq)
            }
        }
        catch { Write-Host ('  AVISO: log nao registrado: ' + $_.Exception.Message) -ForegroundColor Yellow }
        return [PSCustomObject]@{ LOJA=$numero; CNPJ=$plano.CNPJ; NOME=$plano.NomeLoja }
    }
    catch {
        $falha = $_.Exception.Message
        if ($csvGravado) {
            Write-Host ('  CADASTRO GRAVADO; falha posterior: ' + $falha) -ForegroundColor Yellow
            Write-Host '  Nao reverter ARQ: CSV ja contem a loja.' -ForegroundColor Yellow
            [void](Read-Host '  Pressione ENTER para retornar')
            return [PSCustomObject]@{ LOJA=$numero; CNPJ=$plano.CNPJ; NOME=$plano.NomeLoja }
        }
        # A substituicao atomica do CSV pode ter ocorrido mesmo se o sistema
        # retornou erro em seguida. Nao desfazer ARQ sem conferir o mapa.
        if ($movida) {
            $mapaConfiavel = $false
            try {
                $apos = @(Read-LojaMap -MapPath $map)
                $mapaConfiavel = $true
                if (@($apos | Where-Object { $_.LOJA -eq $numero -or $_.CNPJ -eq $plano.CNPJ }).Count -gt 0) {
                    $mapaConfiavel = $false
                }
            }
            catch { $mapaConfiavel = $false }
            if (-not $mapaConfiavel) {
                Write-Host ('  FALHA APOS MOVER ARQ: ' + $falha) -ForegroundColor Red
                Write-Host ('  REVERSAO SUSPENSA: conferir CSV e pasta ' + $plano.DestinoArq) -ForegroundColor Yellow
                [void](Read-Host '  Pressione ENTER para retornar')
                return $null
            }
        }
        $retorno = 'Nenhuma pasta foi movida.'
        try {
            if ($movida) {
                if ([System.IO.Directory]::Exists($plano.Origem) -or
                    -not [System.IO.Directory]::Exists($plano.DestinoArq)) {
                    throw 'Caminhos inesperados durante reversao.'
                }
                [System.IO.Directory]::Move($plano.DestinoArq, $plano.Origem)
                $retorno = 'Pasta ARQ devolvida a origem.'
            }
            if ($pastaCriada -and [System.IO.Directory]::Exists($plano.PastaCnpj)) {
                # Delete sem -Recurse; somente pasta criada e vazia.
                [System.IO.Directory]::Delete($plano.PastaCnpj)
            }
        }
        catch {
            $retorno = ('REVERSAO INCOMPLETA: ' + $_.Exception.Message +
                        ' | conferir manualmente ' + $plano.Origem + ' e ' + $plano.DestinoArq)
        }
        Write-Host ('  AUTOMATICO NAO CONCLUIDO: ' + $falha) -ForegroundColor Red
        Write-Host ('  ' + $retorno) -ForegroundColor Yellow
        Write-Host '  A copia CCPinfo-ORG.ini criada, se existir, nao e excluida.' -ForegroundColor Yellow
        [void](Read-Host '  Pressione ENTER para retornar')
        return $null
    }
    finally { if ($null -ne $lockStream) { $lockStream.Dispose() } }
}

function Write-MenuKeys {
    param([string]$Text, [switch]$NoNewline)
    foreach ($part in [regex]::Split($Text, '(\[[A-Z0-9/]+\])')) {
        if ($part.Length -eq 0) { continue }
        $color = if ($part -match '^\[[A-Z0-9/]+\]$') { 'Cyan' } else { 'White' }
        Write-Host $part -NoNewline -ForegroundColor $color
    }
    if (-not $NoNewline) { Write-Host '' }
}

function Invoke-CadastroLoja {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [Parameter(Mandatory=$true)][AllowEmptyCollection()][object[]]$Existentes
    )
    Write-Host ''
    Write-Host '  NOVO CADASTRO DE LOJA' -ForegroundColor Cyan
    Write-SistemaContexto -Base $Base
    if ($Demo) {
        Write-Host '  MODO DEMO: o cadastro sera mantido somente em memoria.' -ForegroundColor Yellow
    }
    else {
        Write-MenuKeys '  [M]/[I]: somente CSV e seu backup. [A]: organiza ARQ e cadastra apos confirmar.'
    }
    Write-MenuKeys '  Digite [Q] para cancelar em qualquer campo.'

    $importado = $null
    if (-not $Demo) {
        Write-MenuKeys '  Cadastro: [M] Manual / [I] Importar INI preservado / [A] Automatico [M]: ' -NoNewline
        $modo = (Read-Host).Trim().ToUpperInvariant()
        if ($modo -eq 'Q') { return $null }
        if ($modo -eq '') { $modo = 'M' }
        if ($modo -ne 'M' -and $modo -ne 'I' -and $modo -ne 'A') {
            Write-Host '  Opcao invalida; cadastro cancelado.' -ForegroundColor Yellow
            return $null
        }
        if ($modo -eq 'A') {
            return (Invoke-CadastroAutomatico -Base $Base -Existentes $Existentes)
        }
        if ($modo -eq 'I') {
            try {
                $candidatos = @(Get-INI-CandidatosCadastro -Base $Base -Existentes $Existentes)
                if ($candidatos.Count -eq 0) {
                    Write-Host '  Nenhum cliente pendente de cadastro possui CCPinfo-ORG.ini preservado.' -ForegroundColor Yellow
                    Write-Host '  A copia nao sera criada automaticamente neste cadastro.' -ForegroundColor Yellow
                    return $null
                }
                Write-Host '  CLIENTES DISPONIVEIS PARA CADASTRO (INI PRESERVADO):' -ForegroundColor Cyan
                for ($i = 0; $i -lt $candidatos.Count; $i++) {
                    # Consulta apenas para exibir o nome. Nao grava nem altera os INIs.
                    # Se um candidato estiver invalido, preserva a lista e a validacao
                    # normal continua na selecao; nao escolhe outro cliente por engano.
                    $nomeNaLista = '(nome indisponivel - verifique o INI preservado)'
                    try {
                        $dadosNaLista = Read-INI-CadastroPreservado -PastaArq $candidatos[$i].PastaArq -CnpjEsperado $candidatos[$i].CNPJ
                        $nomeNaLista = $dadosNaLista.NomeLoja
                    }
                    catch {
                        Write-Host ('      AVISO: opcao ' + ($i + 1) + ' possui INI invalido: ' + $_.Exception.Message) -ForegroundColor Yellow
                    }
                    Write-MenuKeys ('  [{0}] {1}' -f ($i + 1), $nomeNaLista)
                    Write-Host ('      CNPJ: {0}' -f (Format-CNPJ -Cnpj $candidatos[$i].CNPJ)) -ForegroundColor DarkGray
                }
                $escolha = (Read-Host ('  Digite a OPCAO do cliente desejado (1 a ' + $candidatos.Count + '; Q cancela)')).Trim()
                if ($escolha.ToUpperInvariant() -eq 'Q') { return $null }
                if ($escolha -notmatch '^[1-9][0-9]*$') {
                    Write-Host ('  OPCAO INVALIDA: escolha um numero de 1 a ' + $candidatos.Count + '.') -ForegroundColor Red
                    return $null
                }
                $indice = 0
                if (-not [int]::TryParse($escolha, [ref]$indice) -or
                    $indice -lt 1 -or $indice -gt $candidatos.Count) {
                    Write-Host ('  OPCAO FORA DA LISTA: escolha um numero de 1 a ' + $candidatos.Count + '.') -ForegroundColor Red
                    return $null
                }
                $selecionado = $candidatos[$indice - 1]
                $importado = Read-INI-CadastroPreservado -PastaArq $selecionado.PastaArq -CnpjEsperado $selecionado.CNPJ
                Write-Host ('  CNPJ do cliente : ' + (Format-CNPJ -Cnpj $importado.CNPJ)) -ForegroundColor Green
                if ($importado.CNPJInformado -cne $importado.CNPJ) {
                    Write-Host ('  CNPJ no INI    : ' + $importado.CNPJInformado + ' (zero a esquerda usado somente para identificar a pasta)') -ForegroundColor Yellow
                }
                Write-Host ('  Cliente selecionado : ' + $importado.NomeLoja) -ForegroundColor Green
                Write-Host ('  Fonte          : ' + $importado.Fonte) -ForegroundColor DarkGray
                Write-Host '  ATENCAO: a existencia do backup nao comprova sua originalidade historica.' -ForegroundColor Yellow
            }
            catch {
                Write-Host ('  IMPORTACAO BLOQUEADA: ' + $_.Exception.Message) -ForegroundColor Red
                return $null
            }
        }
    }

    $sugestaoLoja = if ($Demo) { '13' } else { '' }
    if ($null -ne $importado) {
        for ($n = 1; $n -le 99; $n++) {
            $proposta = '{0:D2}' -f $n
            if (@($Existentes | Where-Object { $_.LOJA -eq $proposta }).Count -eq 0) {
                $sugestaoLoja = $proposta
                break
            }
        }
        if ($sugestaoLoja -eq '') {
            Write-Host '  Nenhum numero de loja disponivel (01-99).' -ForegroundColor Red
            return $null
        }
    }
    $textoNumero = if ($Demo) { '  Numero da LOJA no gerenciador (01-99; ex.: 2 ou 02) [13]' }
                   elseif ($null -ne $importado) { '  Numero da LOJA no gerenciador (01-99) [' + $sugestaoLoja + ']' }
                   else { '  Numero da LOJA no gerenciador (01-99; ex.: 2 ou 02)' }
    $numero = (Read-Host $textoNumero).Trim()
    if ($numero.ToUpperInvariant() -eq 'Q') { return $null }
    if ($numero -eq '' -and ($Demo -or $null -ne $importado)) { $numero = $sugestaoLoja }
    if ($numero -notmatch '^([1-9]|0[1-9]|[1-9][0-9])$') {
        Write-Host '  NUMERO DA LOJA INVALIDO: informe de 1 a 99 (ex.: 2 ou 02).' -ForegroundColor Red
        return $null
    }
    $numero = '{0:D2}' -f [int]::Parse($numero, [System.Globalization.CultureInfo]::InvariantCulture)

    if ($null -ne $importado) {
        $cnpj = $importado.CNPJ
        $nome = $importado.NomeLoja
    }
    else {
        $textoCnpj = if ($Demo) { '  CNPJ [11.222.333/0001-81]' } else { '  CNPJ do cliente' }
        $cnpj = (Read-Host $textoCnpj).Trim()
        if ($cnpj.ToUpperInvariant() -eq 'Q') { return $null }
        if ($Demo -and $cnpj -eq '') { $cnpj = '11222333000181' }
        $cnpj = $cnpj -replace '[\.\-/\s]', ''
        if ($cnpj -cnotmatch '^[0-9]{11,14}$') {
            Write-Host '  INVALIDO: informe 11 a 14 digitos numericos.' -ForegroundColor Red
            return $null
        }
        $cnpj = $cnpj.PadLeft(14, [char]'0')
        $textoNome = if ($Demo) { '  Nome [LOJA TESTE DEMO 13]' } else { '  Nome da empresa' }
        $nome = (Read-Host $textoNome).Trim()
        if ($nome.ToUpperInvariant() -eq 'Q') { return $null }
        if ($Demo -and $nome -eq '') { $nome = 'LOJA TESTE DEMO 13' }
    }

    if ($nome.Length -lt 2 -or $nome.Length -gt 80 -or $nome -match '[,\r\n"\x00-\x1F]' -or
        $nome -match '^[=+@-]') {
        Write-Host '  INVALIDO: nome de 2 a 80 caracteres, sem virgula, aspas ou caracteres de controle.' -ForegroundColor Red
        return $null
    }
    foreach ($loja in $Existentes) {
        if ($loja.LOJA -eq $numero) {
            Write-Host ("  DUPLICIDADE: loja $numero ja existe.") -ForegroundColor Red
            return $null
        }
        if ($loja.CNPJ -eq $cnpj) {
            Write-Host ("  DUPLICIDADE: CNPJ $cnpj ja existe.") -ForegroundColor Red
            return $null
        }
    }

    # Sempre usa pasta fisica resolvida, nunca o CNPJ logico como nome de diretorio.
    $destino = ''
    $existeBase = $false
    try {
        $resDestino = Resolve-PastaFisicaINI-F -Base $Base -Identificador $cnpj
        $destino = $resDestino.PastaArq
        $existeBase = $true
    }
    catch {
        if ($_.Exception.Message -notmatch '^PASTA NAO ENCONTRADA:' -or $null -ne $importado) {
            Write-Host ('  CADASTRO BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
            return $null
        }
        # Mantem comportamento manual antigo: aceita cadastro com base ausente,
        # mas nunca cria pasta e deixa o registro com alerta estrutural.
        $destino = '(nao encontrada; identificador logico ' + $cnpj + ')'
    }
    Write-Host ''
    Write-Host ('  LOJA    : ' + $numero) -ForegroundColor White
    Write-Host ('  CNPJ    : ' + (Format-CNPJ -Cnpj $cnpj)) -ForegroundColor White
    Write-Host ('  EMPRESA : ' + $nome) -ForegroundColor White
    Write-Host ('  PASTA   : ' + $destino) -ForegroundColor DarkGray
    if (-not $existeBase) {
        Write-Host '  ATENCAO: pasta da base nao encontrada. A loja aparecera com alerta estrutural.' -ForegroundColor Yellow
        Write-Host '  O cadastro NAO cria pasta, NAO copia arquivos e NAO troca o Junction.' -ForegroundColor Yellow
    }
    else {
        $pasta = Get-Item -LiteralPath $destino -Force -ErrorAction Stop
        if (Test-ReparsePoint -Item $pasta) {
            Write-Host '  BLOQUEADO: a pasta da base e um link inesperado.' -ForegroundColor Red
            return $null
        }
    }

    $cadastroLock = $null
    try {
        if (-not $Demo) {
            try {
                $cadastroLock = Enter-CadastroLock -Base $Base
                Assert-NoCadastroPending -Base $Base
            }
            catch {
                Write-Host ('  CADASTRO BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
                return $null
            }
        }
        Write-Host ''
        $confirma = (Read-Host '  Digite CADASTRAR para confirmar').Trim().ToUpperInvariant()
        if ($confirma -ne 'CADASTRAR') {
            Write-Host '  Cadastro cancelado, sem alteracoes.' -ForegroundColor Yellow
            return $null
        }

        if (-not $Demo) {
            try { Assert-NoCadastroPending -Base $Base }
            catch {
                Write-Host ('  CADASTRO BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
                return $null
            }
        }

        # Nao grava cadastro se a resolucao se tornar ausente/ambigua/mudar
        # entre a exibicao da previa e a confirmacao.
        if ($existeBase) {
            try {
                $destinoRevalidado = Resolve-PastaFisicaINI-F -Base $Base -Identificador $cnpj
                if ($destinoRevalidado.PastaArq -ine $destino) {
                    throw 'Destino fisico mudou antes da confirmacao.'
                }
            }
            catch {
                Write-Host ('  CADASTRO BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
                return $null
            }
        }
        if ($null -ne $importado) {
            try {
                $recheck = Read-INI-CadastroPreservado -PastaArq (Split-Path -Parent $importado.Fonte) -CnpjEsperado $importado.CNPJ
                if ($recheck.HashSHA256 -cne $importado.HashSHA256 -or
                    $recheck.NomeLoja -cne $importado.NomeLoja -or
                    $recheck.CNPJ -cne $importado.CNPJ -or
                    $recheck.NomePastaFisica -cne $importado.NomePastaFisica) {
                    throw 'Dados do INI preservado mudaram antes da confirmacao.'
                }
            }
            catch {
                Write-Host ('  CADASTRO BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
                return $null
            }
        }
        if ($Demo) {
            $script:DemoCadastros += [PSCustomObject]@{
                LOJA=$numero; CNPJ=$cnpj; NOME=$nome; STATUS='DEMO_CADASTRADA'; CAMINHO=''
            }
            Write-Host '  DEMO: loja acrescentada somente na memoria.' -ForegroundColor Green
        }
        else {
            $map = Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv'
            $backup = Save-LojaCadastro -MapPath $map -Numero $numero -Cnpj $cnpj -Nome $nome
            Write-Host '  CADASTRO GRAVADO. Backup do mapa:' -ForegroundColor Green
            Write-Host ('  ' + $backup) -ForegroundColor DarkGray
        }
        return [PSCustomObject]@{ LOJA=$numero; CNPJ=$cnpj; NOME=$nome }
    }
    finally { if ($null -ne $cadastroLock) { $cadastroLock.Dispose() } }
}

function Get-CurrentArq {
    param([Parameter(Mandatory=$true)][string]$ArqPath)

    if (-not (Test-Path -LiteralPath $ArqPath)) {
        return [PSCustomObject]@{ Tipo='AUSENTE'; Destino=''; Mensagem='ARQ nao encontrado.' }
    }
    $item = Get-Item -LiteralPath $ArqPath -Force -ErrorAction Stop
    if (-not $item.PSIsContainer) {
        return [PSCustomObject]@{ Tipo='INVALIDO'; Destino=''; Mensagem='ARQ existe, mas nao e diretorio.' }
    }
    if (-not (Test-ReparsePoint -Item $item)) {
        return [PSCustomObject]@{ Tipo='FISICO'; Destino=''; Mensagem='ARQ e um diretorio fisico, nao um Junction.' }
    }
    if ($item.LinkType -ne 'Junction') {
        return [PSCustomObject]@{ Tipo='OUTRO_LINK'; Destino=''; Mensagem=('ARQ e link do tipo: ' + [string]$item.LinkType) }
    }
    $targets = @($item.Target)
    if ($targets.Count -ne 1 -or [string]::IsNullOrWhiteSpace([string]$targets[0])) {
        return [PSCustomObject]@{ Tipo='INVALIDO'; Destino=''; Mensagem='Junction sem destino unico identificavel.' }
    }
    try {
        $destino = ConvertTo-NormalizedPath -Path ([string]$targets[0])
    }
    catch {
        return [PSCustomObject]@{ Tipo='INVALIDO'; Destino=''; Mensagem=('Destino Junction invalido: ' + $_.Exception.Message) }
    }
    return [PSCustomObject]@{ Tipo='JUNCTION'; Destino=$destino; Mensagem='Junction NTFS identificado.' }
}

function Get-LojaStatus {
    param(
        [Parameter(Mandatory=$true)][object[]]$Lojas,
        [Parameter(Mandatory=$true)][string]$ClientsPath,
        [Parameter(Mandatory=$true)][object]$Current
    )

    $clientesFull = [System.IO.Path]::GetFullPath($ClientsPath).TrimEnd('\')
    if ([System.IO.Path]::GetFileName($clientesFull) -ine 'ARQ-CLIENTES') {
        throw 'ClientsPath deve terminar em ARQ-CLIENTES.'
    }
    $base = [System.IO.Path]::GetDirectoryName($clientesFull)
    $saida = @()
    foreach ($loja in $Lojas) {
        $status = 'ERRO ESTRUTURAL'
        $caminho = ''
        $nomeFisico = ''
        $detalhe = ''
        try {
            $resolucao = Resolve-PastaFisicaINI-F -Base $base -Identificador ([string]$loja.CNPJ)
            $caminho = [string]$resolucao.PastaArq
            $nomeFisico = [string]$resolucao.NomePastaFisica
            $status = 'DISPONIVEL'
            if ($Current.Tipo -eq 'JUNCTION' -and
                $Current.Destino -ieq (ConvertTo-NormalizedPath -Path $caminho)) {
                $status = 'ATIVA'
            }
        }
        catch {
            $detalhe = $_.Exception.Message
            if ($detalhe -match '^PASTA NAO ENCONTRADA:') {
                $status = 'PASTA AUSENTE'
            }
            elseif ($detalhe -match '^PASTAS AMBIGUAS:') {
                $status = 'PASTAS AMBIGUAS'
            }
            elseif ($detalhe -match 'link/reparse point') {
                $status = 'LINK INESPERADO'
            }
            else {
                $status = 'ERRO ESTRUTURAL'
            }
        }

        $saida += [PSCustomObject]@{
            LOJA=$loja.LOJA
            CNPJ=$loja.CNPJ
            NOME=$loja.NOME
            STATUS=$status
            CAMINHO=$caminho
            NOME_PASTA_FISICA=$nomeFisico
            DETALHE_ESTRUTURAL=$detalhe
        }
    }
    return @($saida)
}

function Get-UIWidth {
    # Mantem margem lateral e limita largura da interface.
    $windowWidth = 114
    try { $windowWidth = [int]$Host.UI.RawUI.WindowSize.Width } catch { }
    if ($windowWidth -lt 52) { return 46 }
    return [Math]::Max(46, [Math]::Min(110, ($windowWidth - 4)))
}

function Limit-Text {
    param([AllowEmptyString()][string]$Text, [int]$Max)
    if ($Max -le 0) { return '' }
    if ($null -eq $Text) { $Text = '' }
    if ($Text.Length -le $Max) { return $Text }
    if ($Max -le 3) { return $Text.Substring(0, $Max) }
    return ($Text.Substring(0, $Max - 3) + '...')
}

function Format-CNPJ {
    param([string]$Cnpj)
    if ($Cnpj -notmatch '^[0-9]{14}$') { return $Cnpj }
    return ($Cnpj.Substring(0, 2) + '.' + $Cnpj.Substring(2, 3) + '.' +
        $Cnpj.Substring(5, 3) + '/' + $Cnpj.Substring(8, 4) + '-' + $Cnpj.Substring(12, 2))
}

function Set-UIChars {
    if ($Ascii) {
        $script:Ui = @{ TL='+'; TR='+'; BL='+'; BR='+'; H='-'; V='|'; Dot='*' }
    }
    else {
        $script:Ui = @{ TL='╭'; TR='╮'; BL='╰'; BR='╯'; H='─'; V='│'; Dot='●' }
    }
}

function Write-PanelTop {
    param([string]$Title = '', [ConsoleColor]$Color = [ConsoleColor]::DarkMagenta)
    $inside = $script:UiWidth - 2
    $label = ''
    if (-not [string]::IsNullOrWhiteSpace($Title)) {
        $label = ' ' + (Limit-Text -Text $Title.ToUpperInvariant() -Max ($inside - 5)) + ' '
    }
    $line = $script:Ui.TL + ($script:Ui.H * 2) + $label +
            ($script:Ui.H * ($inside - 2 - $label.Length)) + $script:Ui.TR
    Write-Host ('  ' + $line) -ForegroundColor $Color
}

function Write-PanelBottom {
    param([ConsoleColor]$Color = [ConsoleColor]::DarkMagenta)
    $line = $script:Ui.BL + ($script:Ui.H * ($script:UiWidth - 2)) + $script:Ui.BR
    Write-Host ('  ' + $line) -ForegroundColor $Color
}

function Write-PanelRow {
    param(
        [string]$Left = '',
        [string]$Right = '',
        [ConsoleColor]$LeftColor = [ConsoleColor]::White,
        [ConsoleColor]$RightColor = [ConsoleColor]::DarkGray,
        [ConsoleColor]$BorderColor = [ConsoleColor]::DarkMagenta
    )
    $inner = $script:UiWidth - 6
    $rightValue = Limit-Text -Text $Right -Max ([Math]::Max(0, [int]($inner / 3)))
    $spaceForLeft = $inner
    if ($rightValue.Length -gt 0) { $spaceForLeft = $inner - $rightValue.Length - 1 }
    $leftValue = Limit-Text -Text $Left -Max $spaceForLeft
    $spaces = [Math]::Max(0, $inner - $leftValue.Length - $rightValue.Length)

    Write-Host ('  ' + $script:Ui.V + '  ') -NoNewline -ForegroundColor $BorderColor
    Write-Host $leftValue -NoNewline -ForegroundColor $LeftColor
    if ($spaces -gt 0) { Write-Host (' ' * $spaces) -NoNewline }
    if ($rightValue.Length -gt 0) { Write-Host $rightValue -NoNewline -ForegroundColor $RightColor }
    Write-Host ('  ' + $script:Ui.V) -ForegroundColor $BorderColor
}

function Add-DemoStores {
    param([Parameter(Mandatory=$true)][object[]]$Registered)
    # Nao altera o CSV: apenas objetos ficticios para renderizacao e paginacao.
    $items = @($Registered)
    $used = @{}
    foreach ($item in $items) { $used[[string]$item.LOJA] = $true }
    for ($n = 1; $items.Count -lt 12 -and $n -le 99; $n++) {
        $code = '{0:D2}' -f $n
        if ($used.ContainsKey($code)) { continue }
        $items += [PSCustomObject]@{
            LOJA = $code
            CNPJ = 'FICTICIO'
            NOME = 'LOJA DE EXEMPLO ' + $code
            STATUS = 'SIMULADA'
            CAMINHO = ''
        }
    }
    foreach ($cadastrado in $script:DemoCadastros) {
        $items += $cadastrado
    }
    return @($items)
}

function Get-StatusColor {
    param([string]$Status)
    # A cor identifica apenas a situacao tecnica comprovavel nesta consulta:
    # Verde: base ativa; Cinza: outra base cadastrada (ou card de demonstracao);
    # Vermelho: pasta ausente ou link inesperado. Nao diagnostica corrupcao DAT.
    switch ($Status) {
        'ATIVA'            { return [ConsoleColor]::Green }
        'DISPONIVEL'       { return [ConsoleColor]::Gray }
        'SIMULADA'         { return [ConsoleColor]::Gray }
        'DEMO_CADASTRADA'  { return [ConsoleColor]::Gray }
        'PASTA AUSENTE'    { return [ConsoleColor]::Red }
        'LINK INESPERADO'  { return [ConsoleColor]::Red }
        default            { return [ConsoleColor]::Red }
    }
}

function Get-CardLines {
    param(
        [Parameter(Mandatory=$true)][object]$Loja,
        [int]$Width,
        [bool]$Focused = $false,
        [bool]$Selected = $false
    )
    $inner = $Width - 2
    $statusColor = Get-StatusColor -Status ([string]$Loja.STATUS)
    # A loja ativa mantem sempre a moldura verde. A loja selecionada
    # mantem a borda azul mesmo com foco. Outras lojas focadas ficam ciano.
    # O foco aparece em ciano somente no titulo de ativa/selecionada.
    $accent = if ($Loja.STATUS -eq 'ATIVA') { $statusColor }
              elseif ($Selected) { [ConsoleColor]::Blue }
              elseif ($Focused) { [ConsoleColor]::Cyan }
              else { $statusColor }
    $titleColor = if ($Focused) { [ConsoleColor]::Cyan } else { $accent }

    # O asterisco preserva a indicacao de selecao mesmo quando o foco e ciano.
    $title = if ($Focused -and $Selected) { ' >* LOJA ' + [string]$Loja.LOJA + ' ' }
             elseif ($Focused) { ' > LOJA ' + [string]$Loja.LOJA + ' ' }
             elseif ($Selected) { ' * LOJA ' + [string]$Loja.LOJA + ' ' }
             else { ' LOJA ' + [string]$Loja.LOJA + ' ' }
    $title = Limit-Text -Text $title -Max ($inner - 2)
    $side = $script:Ui.TL + ($script:Ui.H * 2)
    $tail = ($script:Ui.H * ($inner - 2 - $title.Length)) + $script:Ui.TR
    $bottom = $script:Ui.BL + ($script:Ui.H * $inner) + $script:Ui.BR

    $name = (Limit-Text -Text ([string]$Loja.NOME) -Max ($Width - 4)).PadRight($Width - 4)
    $details = if ($Loja.STATUS -eq 'SIMULADA') { 'CNPJ: (exemplo)' }
               else { Format-CNPJ -Cnpj ([string]$Loja.CNPJ) }
    $details = (Limit-Text -Text $details -Max ($Width - 4)).PadRight($Width - 4)

    return @(
        [PSCustomObject]@{ Segments = @(
            [PSCustomObject]@{ Text=$side; Color=$accent },
            [PSCustomObject]@{ Text=$title; Color=$titleColor },
            [PSCustomObject]@{ Text=$tail; Color=$accent }
        ) },
        [PSCustomObject]@{ Segments = @(
            [PSCustomObject]@{ Text=($script:Ui.V + ' '); Color=$accent },
            [PSCustomObject]@{ Text=$name; Color=[ConsoleColor]::White },
            [PSCustomObject]@{ Text=(' ' + $script:Ui.V); Color=$accent }
        ) },
        [PSCustomObject]@{ Segments = @(
            [PSCustomObject]@{ Text=($script:Ui.V + ' '); Color=$accent },
            [PSCustomObject]@{ Text=$details; Color=$accent },
            [PSCustomObject]@{ Text=(' ' + $script:Ui.V); Color=$accent }
        ) },
        [PSCustomObject]@{ Segments = @(
            [PSCustomObject]@{ Text=$bottom; Color=$accent }
        ) }
    )
}

function Write-RenderedCardLine {
    param([Parameter(Mandatory=$true)][object]$Line)
    foreach ($segment in $Line.Segments) {
        Write-Host $segment.Text -NoNewline -ForegroundColor $segment.Color
    }
}

function Write-CardPair {
    param(
        [Parameter(Mandatory=$true)][object]$Left,
        [object]$Right = $null,
        [bool]$LeftFocused = $false,
        [bool]$RightFocused = $false,
        [bool]$LeftSelected = $false,
        [bool]$RightSelected = $false
    )
    $gap = 2
    $leftWidth = [int][Math]::Floor(($script:UiWidth - $gap) / 2)
    $rightWidth = $script:UiWidth - $gap - $leftWidth
    $a = @(Get-CardLines -Loja $Left -Width $leftWidth -Focused $LeftFocused -Selected $LeftSelected)
    $b = @()
    if ($null -ne $Right) { $b = @(Get-CardLines -Loja $Right -Width $rightWidth -Focused $RightFocused -Selected $RightSelected) }
    for ($i = 0; $i -lt 4; $i++) {
        Write-Host '  ' -NoNewline
        Write-RenderedCardLine -Line $a[$i]
        if ($b.Count -gt 0) {
            Write-Host (' ' * $gap) -NoNewline
            Write-RenderedCardLine -Line $b[$i]
        }
        Write-Host ''
    }
}

function Write-CardSingle {
    param(
        [Parameter(Mandatory=$true)][object]$Loja,
        [bool]$Focused = $false,
        [bool]$Selected = $false
    )
    $lines = @(Get-CardLines -Loja $Loja -Width $script:UiWidth -Focused $Focused -Selected $Selected)
    foreach ($line in $lines) {
        Write-Host '  ' -NoNewline
        Write-RenderedCardLine -Line $line
        Write-Host ''
    }
}

function Test-ExclusiveAccess {
    param([Parameter(Mandatory=$true)][string]$DirectoryPath, [switch]$IgnorarABCFarma)
    # Leitura exclusiva de todos os arquivos, sem escrever bytes.
    # Evita percorrer links internos e diretórios inesperados.
    $queue = New-Object 'System.Collections.Generic.Queue[string]'
    $queue.Enqueue($DirectoryPath)
    $total = 0
    while ($queue.Count -gt 0) {
        $folderPath = $queue.Dequeue()
        foreach ($entry in @(Get-ChildItem -LiteralPath $folderPath -Force -ErrorAction Stop)) {
            if (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw ('Link/reparse point encontrado na base: ' + $entry.FullName)
            }
            if ($entry.PSIsContainer) {
                $queue.Enqueue($entry.FullName)
                continue
            }
            if ($IgnorarABCFarma -and $entry.Name -ieq "ABCFARMA.DAT") {
                Write-Host ("  EXCECAO : acesso exclusivo dispensado: " + $entry.FullName) -ForegroundColor Yellow
                continue
            }
            $stream = $null
            try {
                $stream = [System.IO.File]::Open($entry.FullName,
                    [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read,
                    [System.IO.FileShare]::None)
                $total++
            }
            catch {
                throw ('Arquivo indisponivel para leitura exclusiva: ' + $entry.FullName +
                    ' | ' + $_.Exception.Message)
            }
            finally { if ($null -ne $stream) { $stream.Dispose() } }
        }
    }
    return $total
}

function Invoke-PreValidarTroca {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [Parameter(Mandatory=$true)][string]$SelectedKey,
        [switch]$ReturnResult
    )

    Write-Host ''
    Write-Host '  ETAPA 04-E/1 | PRE-VALIDACAO DE TROCA (SEM GRAVACAO)' -ForegroundColor Cyan
    Write-SistemaContexto -Base $Base
    Write-Host '  Nenhum Junction, cadastro ou DAT sera modificado.' -ForegroundColor DarkGray
    $ok = $true
    $loja = $null
    $ativa = $null
    $destino = $null
    $current = $null
    try {
        Assert-NoCadastroPending -Base $Base
        # O cadastro deve existir no CSV fisico atual. Objetos DEMO nao servem.
        $pending = Join-Path (Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG') 'troca_pendente.txt'
        if ([System.IO.File]::Exists($pending)) {
            throw 'Existe troca pendente. Use V para diagnosticar antes de nova troca.'
        }
        $mapPath = Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv'
        $registradas = @(Read-LojaMap -MapPath $mapPath)
        $escolhidas = @($registradas | Where-Object {
            (([string]$_.LOJA + '|' + [string]$_.CNPJ) -ceq $SelectedKey)
        })
        if ($escolhidas.Count -ne 1) {
            throw 'Loja selecionada nao consta no CSV real (ou e apenas demonstracao).'
        }
        $loja = $escolhidas[0]
        $arqPath = Join-Path $Base 'ARQ'
        $current = Get-CurrentArq -ArqPath $arqPath
        if ($current.Tipo -ne 'JUNCTION') {
            throw ('ARQ nao e Junction valido. Situacao: ' + $current.Tipo)
        }
        $clientes = Join-Path $Base 'ARQ-CLIENTES'
        $situacoes = @(Get-LojaStatus -Lojas $registradas -ClientsPath $clientes -Current $current)
        $ativas = @($situacoes | Where-Object { $_.STATUS -eq 'ATIVA' })
        if ($ativas.Count -ne 1) {
            throw 'Nao foi possivel identificar exatamente uma base ativa registrada.'
        }
        $ativa = $ativas[0]

        # INI-J: revalida as bases fisicas pelo resolvedor aprovado INI-F.
        # Nao presume que o CNPJ logico de 14 digitos seja o nome da pasta.
        # Se a origem ou o destino forem ausentes, links ou ambiguos,
        # a resolucao bloqueia a operacao ANTES de qualquer troca.
        $origemResolvida = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$ativa.CNPJ)
        $origemNormal = ConvertTo-NormalizedPath -Path ([string]$origemResolvida.PastaArq)
        if ($origemNormal -ine $current.Destino -or
            $ativa.CAMINHO -ine $origemNormal) {
            throw 'Origem fisica nao corresponde ao Junction ativo e ao cadastro.'
        }

        $candidatas = @($situacoes | Where-Object {
            ($_.LOJA -ceq $loja.LOJA) -and ($_.CNPJ -ceq $loja.CNPJ)
        })
        if ($candidatas.Count -ne 1) {
            throw 'Destino nao identificado de forma unica no status das lojas.'
        }
        if ($candidatas[0].STATUS -cne 'DISPONIVEL') {
            $motivo = [string]$candidatas[0].STATUS
            if (-not [string]::IsNullOrWhiteSpace([string]$candidatas[0].DETALHE_ESTRUTURAL)) {
                $motivo += ' | ' + [string]$candidatas[0].DETALHE_ESTRUTURAL
            }
            throw ('Destino nao disponivel: ' + $motivo)
        }
        $destinoResolvido = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$loja.CNPJ)
        $destino = [string]$destinoResolvido.PastaArq
        $destinoNormal = ConvertTo-NormalizedPath -Path $destino
        if ($destinoNormal -ine [string]$candidatas[0].CAMINHO) {
            throw 'Caminho fisico do destino mudou durante a pre-validacao.'
        }
        if ($current.Destino -ieq $destinoNormal) {
            throw ('Loja ' + $loja.LOJA + ' ja esta ativa; nenhuma troca necessaria.')
        }
        if (-not (Test-Path -LiteralPath $destino -PathType Container)) {
            throw ('Pasta da loja destino nao encontrada: ' + $destino)
        }
        $destFolder = Get-Item -LiteralPath $destino -Force -ErrorAction Stop
        if (Test-ReparsePoint -Item $destFolder) {
            throw 'Pasta de destino e um link ou reparse point; troca bloqueada.'
        }
        $origFolder = Get-Item -LiteralPath $current.Destino -Force -ErrorAction Stop
        if (-not $origFolder.PSIsContainer -or (Test-ReparsePoint -Item $origFolder)) {
            throw 'Destino fisico do Junction atual e invalido.'
        }
        Write-Host ('  ORIGEM   : LOJA ' + $ativa.LOJA + ' - ' + $ativa.NOME) -ForegroundColor White
        Write-Host ('  DESTINO  : LOJA ' + $loja.LOJA + ' - ' + $loja.NOME) -ForegroundColor White
        Write-Host ('  CNPJ     : ' + (Format-CNPJ -Cnpj $loja.CNPJ)) -ForegroundColor Gray
        Write-Host ('  PASTA    : ' + $destino) -ForegroundColor DarkGray

        $flag = Join-Path (Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG') 'initialized.flag'
        if (-not (Test-Path -LiteralPath $flag -PathType Leaf)) {
            Write-Host '  BLOQUEIO : initialized.flag nao encontrado.' -ForegroundColor Red
            $ok = $false
        }
        else { Write-Host '  MARCADOR : initialized.flag encontrado.' -ForegroundColor Green }

        $processosLiberados = $false
        try {
            Assert-ProcessosSistemaFechados -Base $Base
            $processosLiberados = $true
        }
        catch {
            Write-Host ('  BLOQUEIO : ' + $_.Exception.Message) -ForegroundColor Red
            $ok = $false
        }
        if ($processosLiberados) {
            try {
                $nOrigem = Test-ExclusiveAccess -DirectoryPath $current.Destino -IgnorarABCFarma
                $nDestino = Test-ExclusiveAccess -DirectoryPath $destino -IgnorarABCFarma
                Write-Host ('  ARQUIVOS : acesso exclusivo momentaneo OK (origem: ' +
                    $nOrigem + '; destino: ' + $nDestino + ').') -ForegroundColor Green
                if ($nDestino -le 0) {
                    Write-Host '  BLOQUEIO : pasta de destino nao possui arquivos.' -ForegroundColor Red
                    $ok = $false
                }
            }
            catch {
                Write-Host ('  BLOQUEIO : ' + $_.Exception.Message) -ForegroundColor Red
                $ok = $false
            }
        }

        # Decisao aprovada para esta nova ferramenta:
        # cada base utiliza seus proprios arquivos de usuarios.
        # Nenhum AFM7000.DAT e comparado, copiado ou substituido.
        Write-Host '  USUARIOS : arquivos originais de cada base serao preservados.' -ForegroundColor Green

    }
    catch {
        Write-Host ('  BLOQUEIO : ' + $_.Exception.Message) -ForegroundColor Red
        $ok = $false
    }

    Write-Host ''
    if ($ok) {
        Write-Host '  RESULTADO: PRE-CONDICOES VERIFICADAS. NENHUMA TROCA EXECUTADA.' -ForegroundColor Green
    }
    else {
        Write-Host '  RESULTADO: TROCA NAO LIBERADA. VERIFICAR BLOQUEIOS/PENDENCIAS.' -ForegroundColor Yellow
    }
    Write-Host '  Verificacoes instantaneas nao garantem ausencia futura de arquivos em uso.' -ForegroundColor DarkGray
    if ($ReturnResult) {
        if (-not $ok) { return [PSCustomObject]@{ Ok=$false } }
        return [PSCustomObject]@{
            Ok=$true
            LojaOrigem=$ativa
            LojaDestino=$loja
            LinkAtual=(Join-Path $Base 'ARQ')
            OrigemFisica=$current.Destino
            DestinoFisico=(ConvertTo-NormalizedPath -Path $destino)
        }
    }
    Write-Host '  Pressione ENTER para voltar ao gerenciador.' -ForegroundColor Cyan
    [void](Read-Host)
}

function Assert-PhysicalSwitchPath {
    param([Parameter(Mandatory=$true)][string]$Path, [string]$Description = 'Diretorio')
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (-not $item.PSIsContainer -or (Test-ReparsePoint -Item $item)) {
        throw ($Description + ' deve ser um diretorio fisico: ' + $Path)
    }
}

function Assert-ExpectedJunction {
    param([string]$Path, [string]$ExpectedTarget)
    $actual = Get-CurrentArq -ArqPath $Path
    if ($actual.Tipo -ne 'JUNCTION' -or
        $actual.Destino -ine (ConvertTo-NormalizedPath -Path $ExpectedTarget)) {
        throw ('Junction inesperado: ' + $Path + ' | tipo=' + $actual.Tipo +
               ' | destino=' + $actual.Destino)
    }
}

function Write-SwitchLog {
    param([string]$LogPath, [string]$Message)
    $row = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' | ' + $Message + "`r`n"
    $null=Get-CaminhoFisicoContexto -Path ([IO.Path]::GetDirectoryName($LogPath))
    $entry=Get-ExclusaoEntry -Path $LogPath
    if($null -ne $entry){
        if($entry.PSIsContainer){throw "Log nao e arquivo: $LogPath"}
        $null=Get-CaminhoFisicoContexto -Path $LogPath
    }
    [System.IO.File]::AppendAllText($LogPath, $row, (New-Object System.Text.UTF8Encoding($false)))
}

function Invoke-TrocaReal {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [Parameter(Mandatory=$true)][string]$SelectedKey
    )
    Write-Host ''
    Write-Host '  ETAPA 04-E/2 | TROCA REAL DO JUNCTION' -ForegroundColor Cyan
    Write-SistemaContexto -Base $Base
    if (-not $HabilitarTroca -or $Demo) {
        Write-Host '  BLOQUEADO: execute sem -Demo e com -HabilitarTroca.' -ForegroundColor Yellow
        [void](Read-Host '  Pressione ENTER para voltar')
        return $false
    }

    $config = Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG'
    $logs = Join-Path (Join-Path $Base 'TROCA_ARQ') 'LOGS'
    $clientes = Join-Path $Base 'ARQ-CLIENTES'
    $journal = Join-Path $config 'troca_pendente.txt'

    $logPath = Join-Path $logs ('Troca_Lojas_' + (Get-Date -Format 'yyyy-MM-dd') + '.log')
    $lockStream = $null
    $stage = ''
    $previous = ''
    $plan = $null
    $committed = $false
    $journalWritten = $false
    $swapped = $false
    $oldRenamed = $false

    try {
        $lockStream = Enter-CadastroLock -Base $Base
        Assert-NoCadastroPending -Base $Base
        if ([System.IO.File]::Exists($journal)) {
            throw ('Troca pendente encontrada. Nao executar nova troca. Verifique: ' + $journal)
        }

        Assert-PhysicalSwitchPath -Path $logs -Description 'LOGS'

        # Primeira validacao antes de pedir confirmacao ao operador.
        $plan = Invoke-PreValidarTroca -Base $Base -SelectedKey $SelectedKey -ReturnResult
        if (-not $plan.Ok) { throw 'Pre-validacao nao aprovada. Junction inalterado.' }
        # Conferir caminho fisico REAL (nao concatenar o CNPJ logico do CSV).
        $destinoResolvido = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$plan.LojaDestino.CNPJ)
        $origemResolvida = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$plan.LojaOrigem.CNPJ)
        if ((ConvertTo-NormalizedPath -Path $destinoResolvido.PastaArq) -ine $plan.DestinoFisico -or
            (ConvertTo-NormalizedPath -Path $origemResolvida.PastaArq) -ine $plan.OrigemFisica) {
            throw 'Resolucao fisica mudou apos a pre-validacao.'
        }
        Assert-PhysicalSwitchPath -Path (Split-Path -Parent $plan.DestinoFisico) -Description 'Pasta fisica do destino'
        Assert-PhysicalSwitchPath -Path $plan.DestinoFisico -Description 'ARQ fisico do destino'
        Assert-ExpectedJunction -Path $plan.LinkAtual -ExpectedTarget $plan.OrigemFisica

        Write-Host ''
        Write-Host ('  TROCAR: LOJA ' + $plan.LojaOrigem.LOJA + ' -> LOJA ' + $plan.LojaDestino.LOJA) -ForegroundColor Yellow
        Write-Host ('  DESTINO: ' + $plan.LojaDestino.NOME) -ForegroundColor White
        Write-Host ('  CNPJ: ' + (Format-CNPJ -Cnpj $plan.LojaDestino.CNPJ)) -ForegroundColor White
        Write-Host '  A operacao altera SOMENTE o Junction ARQ, sem copiar DATs.' -ForegroundColor Yellow
        Write-Host ('  ' + (Get-SistemaRotulo -Base $Base) + ' e qualquer acesso as bases devem estar fechados.') -ForegroundColor Yellow
        $expectedText = 'TROCAR ' + $plan.LojaDestino.LOJA
        $typed = (Read-Host ('  Digite ' + $expectedText + ' para autorizar')).Trim().ToUpperInvariant()
        if ($typed -cne $expectedText) {
            Write-Host '  TROCA CANCELADA. Nenhuma alteracao realizada.' -ForegroundColor Yellow
            return $false
        }

        # Revalida depois da confirmacao; nao confia no estado anterior do menu.
        $plan = Invoke-PreValidarTroca -Base $Base -SelectedKey $SelectedKey -ReturnResult
        if (-not $plan.Ok) { throw 'Condicoes mudaram apos a confirmacao.' }
        # Revalidar a resolucao de ambas as pastas antes de criar Junction temporario.
        $origemConfirmada = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$plan.LojaOrigem.CNPJ)
        $destinoConfirmado = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$plan.LojaDestino.CNPJ)
        if ((ConvertTo-NormalizedPath -Path $origemConfirmada.PastaArq) -ine $plan.OrigemFisica -or
            (ConvertTo-NormalizedPath -Path $destinoConfirmado.PastaArq) -ine $plan.DestinoFisico) {
            throw 'Caminho fisico mudou apos a confirmacao. Troca bloqueada.'
        }
        Assert-PhysicalSwitchPath -Path (Split-Path -Parent $plan.DestinoFisico) -Description 'Pasta fisica do destino'
        Assert-PhysicalSwitchPath -Path $plan.DestinoFisico -Description 'ARQ fisico do destino'
        Assert-ExpectedJunction -Path $plan.LinkAtual -ExpectedTarget $plan.OrigemFisica
        Assert-NoCadastroPending -Base $Base
        if ([System.IO.File]::Exists($journal)) { throw 'Outra troca pendente foi detectada.' }

        $id = [Guid]::NewGuid().ToString('N')
        $stage = Join-Path $Base ('_CCP_TROCA_PREPARADO_' + $id)
        $previous = Join-Path $Base ('_CCP_TROCA_ANTERIOR_' + $id)
        if ((Test-Path -LiteralPath $stage) -or (Test-Path -LiteralPath $previous)) {
            throw 'Caminho auxiliar inesperadamente ocupado. Nao prosseguir.'
        }
        $null = New-Item -ItemType Junction -Path $stage -Target $plan.DestinoFisico -ErrorAction Stop
        Assert-ExpectedJunction -Path $stage -ExpectedTarget $plan.DestinoFisico

        # Estado persistente de contingencia; futuras trocas sao bloqueadas
        # se houver interrupcao de energia/processo.
        $journalText = @(
            'INICIO=' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'),
            'JUNCTION=' + $plan.LinkAtual,
            'ORIGEM=' + $plan.OrigemFisica,
            'DESTINO=' + $plan.DestinoFisico,
            'LINK_ANTERIOR=' + $previous,
            'LINK_PREPARADO=' + $stage
        ) -join "`r`n"
        [System.IO.File]::WriteAllText($journal, ($journalText + "`r`n"),
            (New-Object System.Text.UTF8Encoding($false)))
        $journalWritten = $true
        Write-SwitchLog -LogPath $logPath -Message ('INICIO | LOJA ' + $plan.LojaOrigem.LOJA + ' -> ' + $plan.LojaDestino.LOJA)

        # Renomeia somente os objetos Junction no mesmo volume NTFS.
        # Nao utiliza Remove-Item -Recurse nem move a base fisica.
        [System.IO.Directory]::Move($plan.LinkAtual, $previous)
        $oldRenamed = $true
        Assert-ExpectedJunction -Path $previous -ExpectedTarget $plan.OrigemFisica
        [System.IO.Directory]::Move($stage, $plan.LinkAtual)
        $swapped = $true
        Assert-ExpectedJunction -Path $plan.LinkAtual -ExpectedTarget $plan.DestinoFisico
        $committed = $true
        Write-Host '  TROCA EFETUADA: Junction aponta para a nova loja.' -ForegroundColor Green

        # O Junction anterior e removido so depois de validar o novo.
        # Falha na limpeza gera pendencia manual, nunca apaga uma base fisica.
        try {
            Assert-ExpectedJunction -Path $previous -ExpectedTarget $plan.OrigemFisica
            [System.IO.Directory]::Delete($previous, $false)
            [System.IO.File]::Delete($journal)
            $journalWritten = $false
            Write-SwitchLog -LogPath $logPath -Message ('SUCESSO | LOJA ATIVA=' + $plan.LojaDestino.LOJA)
            Write-Host '  LOG registrado. Junction anterior temporario removido.' -ForegroundColor Green
        }
        catch {
            Write-Host ('  ATENCAO: troca concluida, mas limpeza/registro pendente: ' +
                $_.Exception.Message) -ForegroundColor Yellow
            Write-Host ('  Confira o registro de contingencia: ' + $journal) -ForegroundColor Yellow
        }
        return $true
    }
    catch {
        $message = $_.Exception.Message
        Write-Host ('  ERRO: ' + $message) -ForegroundColor Red
        if ($committed) {
            Write-Host '  Novo Junction ja validado. Nao reverter automaticamente.' -ForegroundColor Yellow
            return $true
        }
        # Rollback: somente Junctions com destino esperado podem ser removidos.
        # Se o estado for desconhecido, preservar tudo e solicitar recuperacao manual.
        $restored = $false
        try {
            if ($null -ne $plan -and $plan.Ok) {
                $arqItem = Get-Item -LiteralPath $plan.LinkAtual -Force -ErrorAction SilentlyContinue
                if ($null -ne $arqItem) {
                    $now = Get-CurrentArq -ArqPath $plan.LinkAtual
                    if ($now.Tipo -ne 'JUNCTION') { throw 'ARQ nao e Junction. Nenhuma remocao permitida.' }
                    if ($now.Destino -ieq $plan.DestinoFisico) {
                        [System.IO.Directory]::Delete($plan.LinkAtual, $false)
                    }
                    elseif ($now.Destino -ine $plan.OrigemFisica) {
                        throw 'ARQ aponta para destino desconhecido. Intervencao manual necessaria.'
                    }
                }
                $arqItem = Get-Item -LiteralPath $plan.LinkAtual -Force -ErrorAction SilentlyContinue
                if ($null -eq $arqItem -and $previous -ne '') {
                    $prevItem = Get-Item -LiteralPath $previous -Force -ErrorAction SilentlyContinue
                    if ($null -ne $prevItem) {
                        Assert-ExpectedJunction -Path $previous -ExpectedTarget $plan.OrigemFisica
                        [System.IO.Directory]::Move($previous, $plan.LinkAtual)
                    }
                }
                Assert-ExpectedJunction -Path $plan.LinkAtual -ExpectedTarget $plan.OrigemFisica
                $restored = $true
            }
        }
        catch {
            Write-Host ('  ROLLBACK INCOMPLETO: ' + $_.Exception.Message) -ForegroundColor Red
        }
        try {
            if ($stage -ne '' -and (Test-Path -LiteralPath $stage)) {
                if ($null -ne $plan -and $plan.Ok) {
                    Assert-ExpectedJunction -Path $stage -ExpectedTarget $plan.DestinoFisico
                    [System.IO.Directory]::Delete($stage, $false)
                }
            }
            if ($restored -and $journalWritten -and [System.IO.File]::Exists($journal)) {
                [System.IO.File]::Delete($journal)
                $journalWritten = $false
            }
            if ($null -ne $lockStream) {
                Write-SwitchLog -LogPath $logPath -Message ('ERRO | ' + $message +
                    ' | RESTAURADO=' + $restored)
            }
        }
        catch {
            Write-Host ('  Contingencia/limpeza pendente: ' + $_.Exception.Message) -ForegroundColor Yellow
        }
        if ($restored) {
            if ($oldRenamed -or $swapped) {
                Write-Host '  Junction anterior restaurado. Troca nao concluida.' -ForegroundColor Yellow
            }
            else {
                Write-Host '  Junction original mantido. Nenhuma troca concluida.' -ForegroundColor Yellow
            }
        }
        elseif (-not $oldRenamed -and -not $swapped) {
            Write-Host '  Nenhuma renomeacao de Junction iniciada.' -ForegroundColor Yellow
        }
        else {
            Write-Host ('  BLOQUEADO: estado nao confirmado. Nao usar ' + (Get-SistemaRotulo -Base $Base) + ' ate verificar ARQ.') -ForegroundColor Red
        }
        return $false
    }
    finally {
        if ($null -ne $lockStream) { $lockStream.Dispose() }
    }
}

function Get-DiagnosticoPendencia {
    param([Parameter(Mandatory=$true)][string]$Base)
    Assert-ArvoreOperacionalContexto -Base $Base

    $exclusao = Join-Path (Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG') 'exclusao_pendente.txt'
    if ($null -ne (Get-ExclusaoEntry -Path $exclusao)) { return (Get-DiagnosticoExclusao -Base $Base) }
    $clientes = Join-Path $Base 'ARQ-CLIENTES'
    if ([IO.Directory]::Exists($clientes) -and @(Get-ChildItem -LiteralPath $clientes -Force -ErrorAction Stop |
        Where-Object { $_.Name -like '_CCP_EXCLUSAO_*' }).Count -gt 0) {
        return [PSCustomObject]@{ Estado='EXCLUSAO SEM JOURNAL'; Detalhe='Temporario de exclusao encontrado. Preservar e acionar suporte.'; Bloqueado=$true; Encontrado=$true }
    }
    # Consulta somente leitura. Nenhum caminho e removido, renomeado ou criado.
    $config = Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG'
    $journal = Join-Path $config 'troca_pendente.txt'
    if (-not [System.IO.File]::Exists($journal)) {
        return [PSCustomObject]@{
            Estado='SEM PENDENCIA'
            Detalhe='Nao existe registro de troca pendente.'
            Bloqueado=$false
            Encontrado=$false
        }
    }

    $estado = 'INCONSISTENTE'
    $detalhe = 'Registro pendente encontrado. Nenhuma recuperacao automatica sera executada.'
    try {
        Assert-PhysicalSwitchPath -Path $Base -Description 'Pasta base'
        Assert-PhysicalSwitchPath -Path (Join-Path $Base 'TROCA_ARQ') -Description 'TROCA_ARQ'
        Assert-PhysicalSwitchPath -Path $config -Description 'CONFIG'
        if ((Get-Item -LiteralPath $journal -Force).Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw 'Registro de pendencia e um link inesperado.'
        }

        $lines = [System.IO.File]::ReadAllLines($journal)
        if ($lines.Count -lt 6 -or $lines.Count -gt 8) {
            throw 'Quantidade de linhas inesperada no registro.'
        }
        $fields = @{}
        foreach ($line in $lines) {
            if (-not ($line -cmatch '^([A-Z_]+)=(.*)$')) { throw 'Formato de linha invalido no registro.' }
            $key = $matches[1]
            $value = $matches[2].Trim()
            if ($fields.ContainsKey($key)) { throw ('Campo duplicado: ' + $key) }
            if ($key -notin @('INICIO','JUNCTION','ORIGEM','DESTINO','LINK_ANTERIOR','LINK_PREPARADO')) {
                throw ('Campo inesperado: ' + $key)
            }
            $fields[$key] = $value
        }
        foreach ($key in @('JUNCTION','ORIGEM','DESTINO','LINK_ANTERIOR','LINK_PREPARADO')) {
            if (-not $fields.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($fields[$key])) {
                throw ('Campo obrigatorio ausente: ' + $key)
            }
        }

        $active = ConvertTo-NormalizedPath -Path (Join-Path $Base 'ARQ')
        $origin = ConvertTo-NormalizedPath -Path $fields.ORIGEM
        $target = ConvertTo-NormalizedPath -Path $fields.DESTINO
        $previous = ConvertTo-NormalizedPath -Path $fields.LINK_ANTERIOR
        $prepared = ConvertTo-NormalizedPath -Path $fields.LINK_PREPARADO
        if ((ConvertTo-NormalizedPath -Path $fields.JUNCTION) -ine $active) {
            throw 'Caminho JUNCTION diverge do ARQ esperado.'
        }
        if ($origin -ieq $target) { throw 'Origem e destino sao iguais.' }

        # Validar identificadores de Junction auxiliares, sem confiar cegamente
        # nos caminhos contidos em troca_pendente.txt.
        $previousLeaf = [System.IO.Path]::GetFileName($previous)
        $preparedLeaf = [System.IO.Path]::GetFileName($prepared)
        if (-not ($previousLeaf -cmatch '^_CCP_TROCA_ANTERIOR_([0-9a-f]{32})$')) {
            throw 'Identificador LINK_ANTERIOR invalido.'
        }
        $previousId = $matches[1]
        if (-not ($preparedLeaf -cmatch '^_CCP_TROCA_PREPARADO_([0-9a-f]{32})$')) {
            throw 'Identificador LINK_PREPARADO invalido.'
        }
        if ($matches[1] -cne $previousId -or
            $previous -ine (ConvertTo-NormalizedPath -Path (Join-Path $Base $previousLeaf)) -or
            $prepared -ine (ConvertTo-NormalizedPath -Path (Join-Path $Base $preparedLeaf))) {
            throw 'Caminhos auxiliares divergem da pasta base ou do identificador.'
        }

        # Os dois destinos devem pertencer a lojas reais cadastradas no CSV.
        $registros = @(Read-LojaMap -MapPath (Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv'))
        $clientes = Join-Path $Base 'ARQ-CLIENTES'
        Assert-PhysicalSwitchPath -Path $clientes -Description 'ARQ-CLIENTES'
        $validOrigins = 0
        $validTargets = 0
        foreach ($loja in $registros) {
            # Ignorar somente pasta AUSENTE de loja nao envolvida, como v1.9.
            # Qualquer ambiguidade/link inesperado bloqueia a classificacao.
            try {
                $resolved = Resolve-PastaFisicaINI-F -Base $Base -Identificador ([string]$loja.CNPJ)
            }
            catch {
                if ($_.Exception.Message -like 'PASTA NAO ENCONTRADA:*') { continue }
                throw
            }
            $dir = ConvertTo-NormalizedPath -Path ([string]$resolved.PastaArq)
            if ($dir -ieq $origin) { $validOrigins++ }
            if ($dir -ieq $target) { $validTargets++ }
        }
        if ($validOrigins -ne 1 -or $validTargets -ne 1) {
            throw 'Origem ou destino nao corresponde a uma loja cadastrada.'
        }
        Assert-PhysicalSwitchPath -Path $origin -Description 'Base fisica de origem'
        Assert-PhysicalSwitchPath -Path $target -Description 'Base fisica de destino'

        $activeInfo = Get-CurrentArq -ArqPath $active
        $previousInfo = Get-CurrentArq -ArqPath $previous
        $preparedInfo = Get-CurrentArq -ArqPath $prepared

        if ($activeInfo.Tipo -eq 'AUSENTE' -and
            $previousInfo.Tipo -eq 'JUNCTION' -and $previousInfo.Destino -ieq $origin -and
            $preparedInfo.Tipo -eq 'JUNCTION' -and $preparedInfo.Destino -ieq $target) {
            $estado = '05-A - ANTES DA ATIVACAO'
            $detalhe = 'ARQ ausente; Junction anterior e novo preparado encontrados.'
        }
        elseif ($activeInfo.Tipo -eq 'JUNCTION' -and $activeInfo.Destino -ieq $target -and
            $previousInfo.Tipo -eq 'JUNCTION' -and $previousInfo.Destino -ieq $origin -and
            $preparedInfo.Tipo -eq 'AUSENTE') {
            $estado = '05-B - APOS ATIVACAO'
            $detalhe = 'Novo Junction ativo e anterior temporario ainda presente.'
        }
        elseif ($activeInfo.Tipo -eq 'JUNCTION' -and $activeInfo.Destino -ieq $target -and
            $previousInfo.Tipo -eq 'AUSENTE' -and $preparedInfo.Tipo -eq 'AUSENTE') {
            $estado = '05-C - PENDENCIA RESIDUAL'
            $detalhe = 'Novo Junction ativo; sem links temporarios; registro residual presente.'
        }
        else {
            $detalhe = ('Estado nao previsto. ARQ=' + $activeInfo.Tipo +
                '; ANTERIOR=' + $previousInfo.Tipo + '; PREPARADO=' + $preparedInfo.Tipo)
        }
    }
    catch {
        $detalhe = 'Validacao bloqueada: ' + $_.Exception.Message
    }
    return [PSCustomObject]@{
        Estado=$estado
        Detalhe=$detalhe
        Bloqueado=$true
        Encontrado=$true
    }
}

function Invoke-DiagnosticoPendencia {
    param([Parameter(Mandatory=$true)][string]$Base)
    Write-Host ''
    Write-Host '  ETAPA 05-D | DIAGNOSTICO DE PENDENCIA (SOMENTE LEITURA)' -ForegroundColor Cyan
    Write-SistemaContexto -Base $Base
    $result = Get-DiagnosticoPendencia -Base $Base
    if (-not $result.Encontrado) {
        Write-Host ('  RESULTADO: ' + $result.Estado) -ForegroundColor Green
    }
    else {
        Write-Host ('  RESULTADO: ' + $result.Estado) -ForegroundColor Yellow
    }
    Write-Host ('  DETALHE  : ' + $result.Detalhe) -ForegroundColor Gray
    if ($result.Bloqueado) {
        Write-Host '  OPERACOES BLOQUEADAS enquanto existir pendencia.' -ForegroundColor Red
        Write-Host '  Nao corrigir Junctions manualmente com base apenas nesta classificacao.' -ForegroundColor Yellow
    }
    Write-Host '  Nenhum arquivo, registro ou Junction foi alterado.' -ForegroundColor DarkGray
    Write-Host '  Pressione ENTER para voltar ao gerenciador.' -ForegroundColor Cyan
    [void](Read-Host)
}

function Read-UICommand {
    # Windows Terminal/ConsoleHost: teclas imediatas, sem necessidade de Enter.
    # Fallback para hosts que nao oferecem ReadKey.
    try {
        $key = [Console]::ReadKey($true)
        switch ($key.Key.ToString()) {
            'LeftArrow'  { return 'LEFT' }
            'RightArrow' { return 'RIGHT' }
            'UpArrow'    { return 'UP' }
            'DownArrow'  { return 'DOWN' }
            'PageUp'     { return 'P' }
            'PageDown'   { return 'N' }
            'Enter'      { return 'SELECT' }
            'Escape'     { return 'Q' }
            'A'          { return 'LEFT' }
            'D'          { return 'RIGHT' }
            'W'          { return 'UP' }
            'S'          { return 'DOWN' }
            'P'          { return 'P' }
            'N'          { return 'N' }
            'R'          { return 'R' }
            'E'          { return 'EXCLUIR' }
            'C'          { return 'CADASTRAR' }
            'T'          { return 'PREVALIDAR' }
            'V'          { return 'DIAGNOSTICO' }
            'X'          { return 'TROCAR' }
            'Q'          { return 'Q' }
            default      { return '' }
        }
    }
    catch {
        $choice = (Read-Host '  Opcao').Trim().ToUpperInvariant()
        switch ($choice) {
            'A' { return 'LEFT' }
            'D' { return 'RIGHT' }
            'W' { return 'UP' }
            'S' { return 'DOWN' }
            'P' { return 'P' }
            'N' { return 'N' }
            'R' { return 'R' }
            'E' { return 'EXCLUIR' }
            'C' { return 'CADASTRAR' }
            'T' { return 'PREVALIDAR' }
            'V' { return 'DIAGNOSTICO' }
            'X' { return 'TROCAR' }
            'Q' { return 'Q' }
            default { if ($choice -eq '') { return 'SELECT' } else { return '' } }
        }
    }
}

function Show-Overview {
    param(
        [Parameter(Mandatory=$true)][string]$Base,
        [int]$RequestedPage = 1,
        [int]$FocusIndex = 0,
        [string]$SelectedKey = ''
    )
    Assert-SistemaContexto -Base $Base

    $arqPath = Join-Path $Base 'ARQ'
    $clientsPath = Join-Path $Base 'ARQ-CLIENTES'
    $mapPath = Join-Path (Join-Path $Base 'TROCA_ARQ') 'lojas_map.csv'

    if (-not (Test-Path -LiteralPath $Base -PathType Container)) {
        throw "Pasta base nao encontrada: $Base"
    }
    if (-not (Test-Path -LiteralPath $clientsPath -PathType Container)) {
        throw "Pasta ARQ-CLIENTES nao encontrada: $clientsPath"
    }

    # Nucleo de leitura preservado da v0.9.
    $lojas = @(Read-LojaMap -MapPath $mapPath)
    $current = Get-CurrentArq -ArqPath $arqPath
    $linhas = @(Get-LojaStatus -Lojas $lojas -ClientsPath $clientsPath -Current $current)
    $ativas = @($linhas | Where-Object { $_.STATUS -eq 'ATIVA' })
    $countReal = $linhas.Count
    if ($Demo) { $linhas = @(Add-DemoStores -Registered $linhas) }

    $script:UiWidth = Get-UIWidth
    Set-UIChars
    $twoColumns = ($script:UiWidth -ge 82)
    $pageSize = if ($twoColumns) { 10 } else { 5 }
    $pageCount = [Math]::Max(1, [int][Math]::Ceiling($linhas.Count / [double]$pageSize))
    $page = [Math]::Min($pageCount, [Math]::Max(1, $RequestedPage))
    $offset = ($page - 1) * $pageSize
    $take = [Math]::Min($pageSize, $linhas.Count - $offset)
    $pageItems = @()
    for ($k = 0; $k -lt $take; $k++) { $pageItems += $linhas[$offset + $k] }
    if ($take -gt 0 -and ($FocusIndex -lt $offset -or $FocusIndex -ge ($offset + $take))) {
        $FocusIndex = $offset
    }

    # O cabecalho concentra a informacao do Junction, sem exibir caminhos.
    # Nao mostrar 'JUNCTION OK' quando a loja ativa nao for identificada.
    $junctionText = 'JUNCTION ERRO'
    $junctionColor = [ConsoleColor]::Red
    if ($current.Tipo -eq 'JUNCTION' -and $ativas.Count -eq 1) {
        $junctionText = 'JUNCTION OK'
        $junctionColor = [ConsoleColor]::Green
    }
    elseif ($current.Tipo -eq 'JUNCTION') {
        $junctionText = 'JUNCTION ALERTA'
        $junctionColor = [ConsoleColor]::Yellow
    }
    $pendingPath = Join-Path (Join-Path (Join-Path $Base 'TROCA_ARQ') 'CONFIG') 'troca_pendente.txt'
    $exclusaoPath = Join-Path (Split-Path -Parent $pendingPath) 'exclusao_pendente.txt'
    $exclusaoResiduo = @(Get-ChildItem -LiteralPath $clientsPath -Force -ErrorAction Stop |
        Where-Object { $_.Name -like '_CCP_EXCLUSAO_*' }).Count -gt 0
    if ($null -ne (Get-ExclusaoEntry -Path $exclusaoPath) -or $exclusaoResiduo) {
        $junctionText = 'EXCLUSAO PENDENTE'
        $junctionColor = [ConsoleColor]::Red
    }
    if (Test-Path -LiteralPath $pendingPath) {
        $junctionText = 'TROCA PENDENTE'
        $junctionColor = [ConsoleColor]::Red
    }

    Clear-Host
    Write-Host ''
    Write-PanelTop
    Write-PanelRow -Left 'CCP info  /  CCP_TROCA_ARQ' -Right 'GERENCIADOR  v2.3.0 FINAL' -LeftColor Magenta -RightColor Cyan
    Write-PanelRow -Left ('Sistema: ' + (Get-SistemaRotulo -Base $Base)) -Right $junctionText -LeftColor White -RightColor $junctionColor
    Write-PanelRow -Left ('Raiz: ' + $Base)
    Write-PanelBottom

    Write-Host ''
    Write-Host '  LOJAS' -ForegroundColor Cyan
    Write-Host ''

    if ($linhas.Count -eq 0) {
        Write-Host '  Nenhuma loja cadastrada.' -ForegroundColor Yellow
    }
    elseif ($twoColumns) {
        for ($i = 0; $i -lt $pageItems.Count; $i += 2) {
            $right = $null
            if (($i + 1) -lt $pageItems.Count) { $right = $pageItems[$i + 1] }
            $leftKey = ([string]$pageItems[$i].LOJA + '|' + [string]$pageItems[$i].CNPJ)
            $rightKey = ''
            if ($null -ne $right) {
                $rightKey = ([string]$right.LOJA + '|' + [string]$right.CNPJ)
            }
            Write-CardPair -Left $pageItems[$i] -Right $right `
                -LeftFocused (($offset + $i) -eq $FocusIndex) `
                -RightFocused (($offset + $i + 1) -eq $FocusIndex -and $null -ne $right) `
                -LeftSelected ($SelectedKey -ne '' -and $leftKey -eq $SelectedKey) `
                -RightSelected ($SelectedKey -ne '' -and $null -ne $right -and $rightKey -eq $SelectedKey)
        }
    }
    else {
        Write-Host '  Terminal estreito: exibindo 1 coluna para preservar legibilidade.' -ForegroundColor Yellow
        for ($i = 0; $i -lt $pageItems.Count; $i++) {
            $itemKey = ([string]$pageItems[$i].LOJA + '|' + [string]$pageItems[$i].CNPJ)
            Write-CardSingle -Loja $pageItems[$i] `
                -Focused (($offset + $i) -eq $FocusIndex) `
                -Selected ($SelectedKey -ne '' -and $itemKey -eq $SelectedKey)
        }
    }

    Write-Host ''
    Write-Host ('  ' + ($script:Ui.H * $script:UiWidth)) -ForegroundColor DarkGray
    $summary = '  Lojas cadastradas: ' + $countReal +
               '   |   Pagina ' + $page + ' de ' + $pageCount
    if ($Demo) { $summary += '   |   Exibidas na demo: ' + $linhas.Count }
    Write-Host $summary -ForegroundColor DarkGray
    if ($Demo) {
        Write-Host '  DEMO: exemplos somente na memoria. Nenhum CSV foi alterado.' -ForegroundColor Yellow
    }
    $opTroca = if ($HabilitarTroca -and -not $Demo) { '  [X] Trocar base' } else { '' }
    if ($pageCount -gt 1) {
        Write-MenuKeys ('  [P] Anterior  [N] Proxima  [C] Cadastrar  [E] Excluir  [T] Simular troca  [V] Pendencia' + $opTroca +
            '  [R] Atualizar  [Q] Sair')
    }
    else {
        Write-MenuKeys ('  [C] Cadastrar  [E] Excluir  [T] Simular troca  [V] Pendencia' + $opTroca +
            '  [R] Atualizar  [Q] Sair')
    }
    if (-not [string]::IsNullOrWhiteSpace($SelectedKey)) {
        $match = @($linhas | Where-Object { (($_.LOJA + '|' + $_.CNPJ) -eq $SelectedKey) })
        if ($match.Count -eq 1) {
            Write-Host ('  SELECAO VISUAL: LOJA ' + $match[0].LOJA + ' - ' + $match[0].NOME) -ForegroundColor Cyan
        }
    }
    Write-MenuKeys '  [SETAS/WASD] Foco ciano   [ENTER] Selecionar (azul, sem trocar)'
    if (-not [string]::IsNullOrWhiteSpace($script:LastMessage)) {
        Write-Host ('  ' + $script:LastMessage) -ForegroundColor Yellow
    }
    if ($Demo) {
        Write-Host '  DEMO: cadastrar em memoria. T consulta apenas lojas reais. Junction intocado.' -ForegroundColor DarkGray
    }
    else {
        if ($HabilitarTroca) {
            Write-Host '  C cadastra. T consulta. X troca Junction apos confirmacao digitada.' -ForegroundColor DarkGray
        }
        else {
            Write-Host '  C cadastra. T somente verifica. Troca real desabilitada nesta execucao.' -ForegroundColor DarkGray
        }
    }

    return [PSCustomObject]@{
        Page=$page
        PageCount=$pageCount
        PageSize=$pageSize
        TwoColumns=$twoColumns
        FocusIndex=$FocusIndex
        Stores=@($linhas)
        RealCount=$countReal
        Total=$linhas.Count
    }
}

# v2.2: preservar motor homologado dos Blocos A, B e C.
# Sem -HabilitarTroca, a troca efetiva continua desabilitada.

try {
    $base = $script:ContextoSistema['BasePath']
    $currentPage = $Pagina
    $focusIndex = [Math]::Max(0, (($Pagina - 1) * 10))
    $selectedKey = ''
    $explicitSelection = $false

    while ($true) {
        $overview = Show-Overview -Base $base -RequestedPage $currentPage `
            -FocusIndex $focusIndex -SelectedKey $selectedKey
        $currentPage = $overview.Page
        $focusIndex = $overview.FocusIndex
        if ($SemMenu) { break }

        if ($overview.Total -eq 0) {
            Write-Host ''
            Write-Host '  Nenhuma loja disponivel para selecionar.' -ForegroundColor Yellow
        }
        $choice = Read-UICommand
        if ($choice -eq 'Q') { break }
        if ($choice -eq 'R') { continue }
        if ($choice -eq 'DIAGNOSTICO') {
            Invoke-DiagnosticoPendencia -Base $base
            $script:LastMessage = 'Diagnostico de pendencia consultado. Nenhum arquivo alterado.'
            continue
        }
        if ($choice -eq 'PREVALIDAR') {
            if ([string]::IsNullOrWhiteSpace($selectedKey)) {
                $script:LastMessage = 'Selecione uma loja com ENTER antes de usar T.'
            }
            else {
                $simulation = Invoke-PreValidarTroca -Base $base -SelectedKey $selectedKey -ReturnResult
                if ($simulation.Ok) {
                    # Mantem o foco na loja simulada, mesmo se o foco havia mudado.
                    for ($i = 0; $i -lt $overview.Total; $i++) {
                        $store = $overview.Stores[$i]
                        if (([string]$store.LOJA + '|' + [string]$store.CNPJ) -ceq $selectedKey) {
                            $focusIndex = $i
                            $currentPage = [int][Math]::Floor($focusIndex / [double]$overview.PageSize) + 1
                            break
                        }
                    }
                    $selectedKey = ''
                    $explicitSelection = $false
                    $script:LastMessage = ('Simulacao concluida. LOJA ' + $simulation.LojaOrigem.LOJA + ' permanece ativa. Junction nao alterado.')
                }
                else {
                    $script:LastMessage = 'Simulacao bloqueada. Verifique as pendencias. Junction nao alterado.'
                }
                Write-Host '  Pressione ENTER para voltar ao gerenciador.' -ForegroundColor Cyan
                [void](Read-Host)
            }
            continue
        }
        if ($choice -eq 'TROCAR') {
            if ([string]::IsNullOrWhiteSpace($selectedKey)) {
                $script:LastMessage = 'Selecione uma loja com ENTER antes de usar X.'
            }
            elseif (-not $HabilitarTroca -or $Demo) {
                $script:LastMessage = 'Troca desabilitada: inicie com -HabilitarTroca, sem -Demo.'
            }
            else {
                $result = Invoke-TrocaReal -Base $base -SelectedKey $selectedKey
                if ($result) {
                    $selectedKey = ''
                    $explicitSelection = $false
                }
                $script:LastMessage = if ($result) { 'Troca executada. Valide abertura de ' + (Get-SistemaRotulo -Base $base) + ' na nova base.' }
                                      else { 'Troca nao concluida. Verifique as mensagens da operacao.' }
                Write-Host ''
                [void](Read-Host '  Pressione ENTER para voltar ao gerenciador')
            }
            continue
        }
        if ($choice -eq 'EXCLUIR') {
            if (-not $explicitSelection) {
                $script:LastMessage = 'Selecione explicitamente uma loja com ENTER antes de usar E.'
                continue
            }
            $focusedCnpj = ''
            if ($overview.Total -gt 0) { $focusedCnpj = [string]$overview.Stores[$focusIndex].CNPJ }
            $exclusao = Invoke-ExclusaoCadastro -Base $base -SelectedKey $selectedKey
            $script:LastMessage = $exclusao.Message
            if ($exclusao.Changed) {
                $selectedKey = ''
                $explicitSelection = $false
                $restantes = @(Read-LojaMap -MapPath (Join-Path (Join-Path $base 'TROCA_ARQ') 'lojas_map.csv'))
                $focusIndex = [Math]::Max(0, [Math]::Min($focusIndex, $restantes.Count - 1))
                for ($i=0; $i -lt $restantes.Count; $i++) {
                    if ($restantes[$i].CNPJ -ceq $focusedCnpj) { $focusIndex=$i; break }
                }
                $currentPage = [int][Math]::Floor($focusIndex / [double]$overview.PageSize) + 1
            }
            continue
        }
        if ($choice -eq 'CADASTRAR') {
            $novoCadastro = Invoke-CadastroLoja -Base $base -Existentes $overview.Stores
            if ($null -ne $novoCadastro) {
                $focusIndex = $overview.Total
                $currentPage = [int][Math]::Floor($focusIndex / [double]$overview.PageSize) + 1
                $selectedKey = ([string]$novoCadastro.LOJA + '|' + [string]$novoCadastro.CNPJ)
                $explicitSelection = $false
                $script:LastMessage = if ($Demo) { 'Cadastro de demonstracao incluido em memoria.' }
                                      else { 'Cadastro de loja incluido no CSV.' }
            }
            else { $script:LastMessage = 'Cadastro cancelado ou nao validado.' }
            continue
        }
        if ($choice -eq 'N') {
            if ($currentPage -lt $overview.PageCount) {
                $currentPage++
                $focusIndex = ($currentPage - 1) * $overview.PageSize
            }
            continue
        }
        if ($choice -eq 'P') {
            if ($currentPage -gt 1) {
                $currentPage--
                $focusIndex = ($currentPage - 1) * $overview.PageSize
            }
            continue
        }
        if ($overview.Total -eq 0) { continue }
        if ($choice -eq 'SELECT') {
            $focused = $overview.Stores[$focusIndex]
            # A identificacao e mantida somente na memoria desta execucao.
            $selectedKey = ([string]$focused.LOJA + '|' + [string]$focused.CNPJ)
            $explicitSelection = $true
            continue
        }
        $step = if ($overview.TwoColumns) { 2 } else { 1 }
        $nextIndex = $focusIndex
        switch ($choice) {
            'UP'    { $nextIndex = $focusIndex - $step }
            'DOWN'  { $nextIndex = $focusIndex + $step }
            'LEFT'  { if ($overview.TwoColumns -and (($focusIndex % 2) -eq 1)) { $nextIndex-- } }
            'RIGHT' { if ($overview.TwoColumns -and (($focusIndex % 2) -eq 0)) { $nextIndex++ } }
        }
        if ($nextIndex -ge 0 -and $nextIndex -lt $overview.Total) {
            $focusIndex = $nextIndex
            $currentPage = [int][Math]::Floor($focusIndex / [double]$overview.PageSize) + 1
        }
    }
}
catch {
    Write-Host ''
    Write-Host ('  ERRO: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host '  RESULTADO: operacao interrompida. Verifique o Junction e o log antes de nova tentativa.' -ForegroundColor Yellow
    Write-Host '  Se o erro ocorreu ao cadastrar, confira lojas_map.csv e seu backup.' -ForegroundColor Yellow
    Write-Host '  Se ocorreu em troca, confira CONFIG\troca_pendente.txt.' -ForegroundColor Yellow
    exit 1
}
finally {
    if ($null -ne (Get-Variable -Name sessionLease -ErrorAction SilentlyContinue)) {
        $sessionLease.Dispose()
    }
}
