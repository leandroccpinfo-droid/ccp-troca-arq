# Issue #3 Bloco A. Somente contexto e fixtures em TEMP, sem instalador.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
$repo=Split-Path -Parent $PSScriptRoot
$manager=Join-Path $repo 'CCP_TROCA_LOJAS.ps1'
foreach($file in @('CCP_TROCA_ARQ_Contexto.ps1','CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1','CCP_TROCA_LOJAS.ps1')){
    $tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo $file),[ref]$tokens,[ref]$errors)
    if(@($errors).Count){throw ($errors|Out-String)}
    foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){. ([scriptblock]::Create($fn.Extent.Text))}
}
$script:passed=0
function Check([bool]$Ok,[string]$Why){if(-not $Ok){throw $Why}}
function Pass([string]$Name){$script:passed++;Write-Output ('PASS CONTEXTO: '+$Name)}
function Blocked([scriptblock]$Action,[string]$Pattern='*'){$ok=$false;try{& $Action|Out-Null}catch{$ok=$_.Exception.Message -like $Pattern};Check $ok ('Bloqueio esperado: '+$Pattern)}
$custom=Join-Path ([IO.Path]::GetTempPath()) 'contexto-fixture-sem-acesso'
$cases=@(
    @{Name='padrao legado';Args=@{};System='AFM';Root='C:\AFM-3000'},
    @{Name='AFM explicito';Args=@{Sistema='AFM'};System='AFM';Root='C:\AFM-3000'},
    @{Name='SGL explicito';Args=@{Sistema='SGL'};System='SGL';Root='C:\SGL-3000'},
    @{Name='BasePath oficial AFM';Args=@{BasePath='c:\afm-3000\'};System='AFM';Root='c:\afm-3000'},
    @{Name='BasePath oficial SGL';Args=@{BasePath='C:\SGL-3000'};System='SGL';Root='C:\SGL-3000'},
    @{Name='parametros concordantes normalizados';Args=@{Sistema='sgl';BasePath='C:\AFM-3000\..\SGL-3000\'};System='SGL';Root='C:\SGL-3000'},
    @{Name='fixture legada';Args=@{BasePath=$custom};System='AFM';Root=$custom},
    @{Name='fixture SGL explicita';Args=@{Sistema='SGL';BasePath=$custom};System='SGL';Root=$custom},
    @{Name='prefixo semelhante nao conflita';Args=@{Sistema='AFM';BasePath='C:\SGL-3000_TESTE'};System='AFM';Root='C:\SGL-3000_TESTE'},
    @{Name='subdiretorio oficial identifica SGL';Args=@{BasePath='C:\SGL-3000\fixture'};System='SGL';Root='C:\SGL-3000\fixture'}
)
foreach($case in $cases){$argsMap=$case.Args;$ctx=Resolve-SistemaContexto @argsMap;Check ($ctx['Sistema'] -ceq $case.System -and $ctx['BasePath'] -ieq $case.Root) $case.Name;Pass $case.Name}
foreach($argsMap in @(@{Sistema='AFM';BasePath='C:\SGL-3000'},@{Sistema='SGL';BasePath='C:\AFM-3000'},@{Sistema='AFM';BasePath='C:\AFM-3000\..\SGL-3000'},@{Sistema='AFM';BasePath='C:\SGL-3000\fixture'})){Blocked {Resolve-SistemaContexto @argsMap} '*Conflito*';Pass ('conflito '+$argsMap.Sistema+' / '+$argsMap.BasePath)}
Blocked {Resolve-SistemaContexto -BasePath ' '} '*vazio*';Pass 'BasePath vazio rejeitado'
Blocked {Resolve-SistemaContexto -Sistema 'OUTRO'};Pass 'Sistema invalido rejeitado'
$ctx=Resolve-SistemaContexto -Sistema SGL -BasePath $custom
Blocked {$ctx['Sistema']='AFM'};Check ($ctx['Sistema'] -ceq 'SGL') 'Contexto alterado';Pass 'valores imutaveis'
function Snapshot-Context([string]$Path){
    $map=@{}
    foreach($e in @(Get-ChildItem -LiteralPath $Path -Force)){
        if($e.Attributes -band [IO.FileAttributes]::ReparsePoint){$map[$e.FullName]='LINK:'+([string]$e.Target)}
        elseif($e.PSIsContainer){$child=Snapshot-Context $e.FullName;foreach($k in $child.Keys){$map[$k]=$child[$k]}}
        else{$map[$e.FullName]=(Get-FileHash -LiteralPath $e.FullName).Hash}
    };return $map
}
function Same-ContextSnapshot($Before,[string]$Path){$after=Snapshot-Context $Path;Check ($Before.Count -eq $after.Count) 'Quantidade de artefatos mudou';foreach($key in $Before.Keys){Check ($Before[$key] -ceq $after[$key]) ('Arquivo/link alterado: '+$key)}}
function Remove-ContextFixture([string]$Path,[string]$AllowedRoot){
    $full=[IO.Path]::GetFullPath($Path);$allowed=[IO.Path]::GetFullPath($AllowedRoot).TrimEnd('\')
    if($full -ine $allowed -and -not $full.StartsWith($allowed+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Limpeza fora da fixture'}
    foreach($e in @(Get-ChildItem -LiteralPath $full -Force)){
        if($e.Attributes -band [IO.FileAttributes]::ReparsePoint){[IO.Directory]::Delete($e.FullName,$false)}
        elseif($e.PSIsContainer){Remove-ContextFixture $e.FullName $AllowedRoot}else{[IO.File]::Delete($e.FullName)}
    };[IO.Directory]::Delete($full,$false)
}
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('ccp-contexto-'+[Guid]::NewGuid().ToString('N'))
$roots=@{AFM=(Join-Path $fixture 'AFM');SGL=(Join-Path $fixture 'SGL')}
$wrapper=Join-Path $fixture 'sessao.ps1'
try{
    foreach($system in @('AFM','SGL')){
        $root=$roots[$system];$active=Join-Path $root 'ARQ-CLIENTES\00000000000001\ARQ'
        foreach($dir in @($active,(Join-Path $root 'TROCA_ARQ\CONFIG'),(Join-Path $root 'TROCA_ARQ\LOGS'))){[void][IO.Directory]::CreateDirectory($dir)}
        [IO.File]::WriteAllText((Join-Path $active 'OUTRO.DAT'),('BASE SINTETICA '+$system))
        [void](New-Item -ItemType Junction -Path (Join-Path $root 'ARQ') -Target $active)
        [IO.File]::WriteAllText((Join-Path $root 'TROCA_ARQ\lojas_map.csv'),("LOJA,CNPJ,NOME`r`n01,00000000000001,ATIVA "+$system+"`r`n02,00000000000002,AUSENTE "+$system+"`r`n"),(New-Object Text.UTF8Encoding($true)))
    }
    $package=Join-Path $fixture 'scripts'
    [void][IO.Directory]::CreateDirectory($package)
    foreach($name in @('CCP_TROCA_ARQ_Contexto.ps1','CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1',[IO.Path]::GetFileName($manager))){
        [IO.File]::Copy((Join-Path $repo $name),(Join-Path $package $name))
    }
    $manager=Join-Path $package ([IO.Path]::GetFileName($manager))
    [IO.File]::WriteAllBytes((Join-Path $package 'ccp_troca_arq_distribuicao.lock'),[byte[]]@())
    $wrapperText=@'
param($Gerenciador,$BaseFixture,$Escolha,[switch]$Legado,[switch]$ComDemo)
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
$script:captured=New-Object 'Collections.Generic.List[string]'
function Write-Host {param([Parameter(ValueFromRemainingArguments=$true)]$Values) $script:captured.Add(($Values -join ' '))}
function Check-Lease {
    $path=Join-Path (Split-Path -Parent $Gerenciador) 'ccp_troca_arq_distribuicao.lock'
    $blocked=$false
    try {
        $exclusive=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        $exclusive.Dispose()
    } catch [IO.IOException] {$blocked=$true}
    if(-not $blocked){throw 'Atualizador entrou com sessao ativa'}
    $parallel=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite)
    $parallel.Dispose()
}
function Clear-Host { Check-Lease }
$argsMap=@{BasePath=$BaseFixture;SemMenu=$true}
if(-not $Legado){$argsMap.Sistema=$Escolha};if($ComDemo){$argsMap.Demo=$true;$argsMap.Ascii=$true}
. $Gerenciador @argsMap
if($script:ContextoSistema['Sistema'] -cne $Escolha -or $script:ContextoSistema['BasePath'] -ine $BaseFixture){throw 'Sessao abriu contexto incorreto'}
if(-not ((Get-Variable ContextoSistema -Scope Script).Options -band [Management.Automation.ScopedItemOptions]::ReadOnly)){throw 'Referencia da sessao mutavel'}
$blocked=$false;try{Set-Variable ContextoSistema -Scope Script -Value $null -ErrorAction Stop}catch{$blocked=$true};if(-not $blocked){throw 'Alternou referencia do contexto'}
$blocked=$false;try{$script:ContextoSistema['Sistema']='OUTRO'}catch{$blocked=$true};if(-not $blocked){throw 'Alternou sistema'}
$captured=$script:captured -join ' '
if($captured -notlike ('*Sistema: '+$Escolha+'-3000*') -or $captured -notlike ('*Raiz: '+$BaseFixture+'*')){throw 'Cabecalho nao identifica contexto'}
if(@($overview.Stores|Where-Object {$_.STATUS -ceq 'ATIVA'}).Count -ne 1){throw 'Junction/CSV nao resolvidos na fixture'}
'CTX_SESSION_OK'
'@
    [IO.File]::WriteAllText($wrapper,$wrapperText,(New-Object Text.UTF8Encoding($true)))
    foreach($mode in @('AFM','SGL','LEGADO','DEMO_SGL')){
        $system=if($mode -in @('SGL','DEMO_SGL')){'SGL'}else{'AFM'};$before=Snapshot-Context $fixture
        $code="& '"+$wrapper.Replace("'","''")+"' -Gerenciador '"+$manager.Replace("'","''")+"' -BaseFixture '"+$roots[$system].Replace("'","''")+"' -Escolha '"+$system+"'"
        if($mode -ceq 'LEGADO'){$code+=' -Legado'};if($mode -ceq 'DEMO_SGL'){$code+=' -ComDemo'}
        $output=& powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))) 2>&1
        Check ($LASTEXITCODE -eq 0 -and ($output|Out-String) -like '*CTX_SESSION_OK*') ('Falha na sessao '+$mode+': '+($output|Out-String))
        Same-ContextSnapshot $before $fixture;Pass ('sessao '+$mode+' / SemMenu / contexto fixo / INI-F')
    }
    # Um atualizador ativo bloqueia a entrada antes de consultar qualquer base.
    $leasePath=Join-Path $package 'ccp_troca_arq_distribuicao.lock'
    $exclusive=[IO.File]::Open($leasePath,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{
        $code="& '"+$manager.Replace("'","''")+"' -Sistema SGL -BasePath '"+$roots.SGL.Replace("'","''")+"' -SemMenu"
        $errorBefore=$ErrorActionPreference
        try{
            $ErrorActionPreference='Continue'
            $output=& powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))) 2>&1
            $exitCode=$LASTEXITCODE
        }finally{$ErrorActionPreference=$errorBefore}
        Check ($exitCode -ne 0 -and ($output|Out-String) -like '*reservar a sessao*') 'Atualizacao nao bloqueou entrada'
    }finally{$exclusive.Dispose()}
    Pass 'coordenacao bilateral: sessao ativa e atualizador exclusivo'

    function Test-ProcessosDirecionados {
        function Get-CaminhoFisicoContexto {param($Path) return $Path}
        function Get-ProcessosOperacionais { $records }
        $items=@(
            @{Open=@('AFM');Blocked=@('AFM')},
            @{Open=@('SGL');Blocked=@('SGL')},
            @{Open=@('AFM','SGL');Blocked=@('AFM','SGL')},
            @{Open=@('INDEFINIDO');Blocked=@('AFM','SGL')},
            @{Open=@('OUTRA');Blocked=@('AFM','SGL')}
        )
        foreach($item in $items){
            $records=@(foreach($one in $item.Open){
                $path=switch($one){
                    'INDEFINIDO' { $null }
                    'OUTRA' { 'C:\SGL-3000_COPIA\BOCA.EXE' }
                    default { (Resolve-SistemaContexto -Sistema $one)['RaizOficial']+'\GERENCIA.EXE' }
                }
                [PSCustomObject]@{Name='GERENCIA.EXE';ProcessId=333;ExecutablePath=$path}
            })
            foreach($one in @('AFM','SGL')){
                $script:ContextoSistema=Resolve-SistemaContexto -Sistema $one -BasePath $roots[$one]
                if($one -in $item.Blocked){Blocked {Assert-ProcessosSistemaFechados -Base $roots[$one]}}
                else{Assert-ProcessosSistemaFechados -Base $roots[$one]}
            }
            Pass ('matriz de processos: '+($item.Open -join '+'))
        }
        function Get-ProcessosOperacionais {throw 'CIM indisponivel'}
        Blocked {Assert-ProcessosSistemaFechados -Base $roots.SGL} '*CIM indisponivel*'
        Pass 'falha de consulta de processos bloqueia'
        Remove-Variable ContextoSistema -Scope Script
    }
    Test-ProcessosDirecionados
    $alias=Join-Path $fixture 'ALIAS'
    [void](New-Item -ItemType Junction -Path $alias -Target $roots.SGL)
    Blocked {Get-CaminhoFisicoContexto -Path $alias} '*Reparse point*'
    Blocked {Get-CaminhoFisicoContexto -Path (Join-Path $alias 'ARQ-CLIENTES')} '*Reparse point*'
    Blocked {Resolve-SistemaContexto -BasePath 'C:relativo'} '*ambiguo*'
    Pass 'alias de raiz e ancestral, e caminho relativo a unidade bloqueados'
    $aliasMap=Join-Path $fixture 'mapa-alias.csv'
    [void](New-Item -ItemType HardLink -Path $aliasMap -Target (Join-Path $roots.SGL 'TROCA_ARQ\lojas_map.csv'))
    Blocked {Read-LojaMap -MapPath $aliasMap} '*Hard link*'
    [IO.File]::Delete($aliasMap)
    $externalLogs=Join-Path $fixture 'logs-alias'
    [void](New-Item -ItemType Junction -Path $externalLogs -Target (Join-Path $roots.SGL 'TROCA_ARQ\LOGS'))
    Blocked {Write-SwitchLog -LogPath (Join-Path $externalLogs 'fora.log') -Message 'TESTE'} '*Reparse point*'
    Check (-not [IO.File]::Exists((Join-Path $roots.SGL 'TROCA_ARQ\LOGS\fora.log'))) 'Log vazou para outra raiz'
    Pass 'hard link de CSV e log por reparse point bloqueados'
    $Demo=$false;$SemMenu=$false
    function Write-Host {param([Parameter(ValueFromRemainingArguments=$true)]$Values)}
    function Read-Host {param($Prompt) return $script:answers.Dequeue()}
    $script:ContextoSistema=Resolve-SistemaContexto -Sistema AFM -BasePath $roots.AFM
    $beforeB=Snapshot-Context $roots.SGL
    Blocked {Enter-CadastroLock -Base $roots.SGL} '*contexto fixo*';Blocked {Get-DiagnosticoPendencia -Base $roots.SGL} '*contexto fixo*'
    Same-ContextSnapshot $beforeB $roots.SGL;Pass 'outra raiz bloqueada antes de lock e diagnostico'
    $script:answers=New-Object 'Collections.Generic.Queue[string]';$script:answers.Enqueue('1');$script:answers.Enqueue('00000000000002')
    $r=Invoke-ExclusaoCadastro -Base $roots.AFM -SelectedKey '02|00000000000002'
    Check ($r.Changed -and @(Read-LojaMap (Join-Path $roots.AFM 'TROCA_ARQ\lojas_map.csv')).Count -eq 1) $r.Message
    Same-ContextSnapshot $beforeB $roots.SGL;Pass 'CSV/log/backup isolados com CNPJs iguais nos dois sistemas'
    [IO.File]::WriteAllText((Join-Path $roots.AFM 'TROCA_ARQ\CONFIG\exclusao_pendente.txt'),'PENDENCIA SINTETICA INVALIDA')
    Blocked {Assert-NoCadastroPending -Base $roots.AFM} '*Pendencia existente*'
    # Simula outro consumidor AST; sessoes reais foram verificadas acima em processos independentes.
    $script:ContextoSistema=Resolve-SistemaContexto -Sistema SGL -BasePath $roots.SGL
    $plan=Get-ExclusaoCadastroPlan -Base $roots.SGL -Cnpj '00000000000002'
    Check ($plan.MapPath.StartsWith($roots.SGL,[StringComparison]::OrdinalIgnoreCase)) 'Plano aponta para outra raiz'
    Check ((Get-DiagnosticoPendencia -Base $roots.SGL).Estado -ceq 'SEM PENDENCIA') 'Pendencia AFM vazou para SGL';Pass 'planejamento e journals por contexto'
    $lockA=[IO.File]::Open((Join-Path $roots.AFM 'TROCA_ARQ\CONFIG\troca_execucao.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{$lockB=Enter-CadastroLock -Base $roots.SGL;try{Blocked {Enter-CadastroLock -Base $roots.SGL}}finally{$lockB.Dispose()}}finally{$lockA.Dispose()}
    Pass 'lock exclusivo no mesmo sistema e independente entre sistemas'
    # A capa de processos e a excecao DAT sao exercitadas pelo motor real.
    function Get-ProcessosOperacionais {}
    $target=Join-Path $roots.SGL 'ARQ-CLIENTES\00000000000002\ARQ'
    [void][IO.Directory]::CreateDirectory($target)
    [IO.File]::WriteAllText((Join-Path $target 'OUTRO.DAT'),'SINTETICO')
    $abc=Join-Path $target 'ABCFARMA.DAT'
    [IO.File]::WriteAllText($abc,'SINTETICO')
    [IO.File]::WriteAllBytes((Join-Path $roots.SGL 'TROCA_ARQ\CONFIG\initialized.flag'),[byte[]]@())
    $handle=[IO.File]::Open($abc,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
    try{
        $pre=Invoke-PreValidarTroca -Base $roots.SGL -SelectedKey '02|00000000000002' -ReturnResult
        Check $pre.Ok 'Troca deixou de aceitar a excecao ABCFARMA'
        Blocked {Get-ExclusaoFisicaPlan -Base $roots.SGL -CadastroPlan $plan} '*leitura exclusiva*'
    }finally{$handle.Dispose()}
    $HabilitarTroca=$true
    $script:answers.Enqueue('TROCAR 02')
    Check (Invoke-TrocaReal -Base $roots.SGL -SelectedKey '02|00000000000002') 'Troca real sintetica falhou'
    Check ((Get-CurrentArq -ArqPath (Join-Path $roots.SGL 'ARQ')).Destino -ieq $target) 'Destino da troca divergente'
    $script:answers.Enqueue('2')
    $script:answers.Enqueue('00000000000001')
    $r=Invoke-ExclusaoCadastro -Base $roots.SGL -SelectedKey '01|00000000000001'
    Check ($r.Changed -and $r.Message -like 'Cadastro e ARQ excluidos*' -and [IO.Directory]::Exists($target)) $r.Message
    Pass 'troca e exclusao fisica em SGL, com excecao ABCFARMA somente na troca'
}finally{Remove-Variable -Name ContextoSistema -Scope Script -ErrorAction SilentlyContinue;if([IO.Directory]::Exists($fixture)){Remove-ContextFixture $fixture $fixture}}
Write-Output ('OK: '+$script:passed+' cenarios pertinentes; nenhuma operacao em raizes oficiais.')
