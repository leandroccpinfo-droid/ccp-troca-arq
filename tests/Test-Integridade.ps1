# Integridade somente leitura; nao executa instalador ou gerenciador.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$manifest=@{}
foreach($line in [IO.File]::ReadAllLines((Join-Path $root 'SHA256_PS1.txt'))){
    if($line -cnotmatch '^([^ ]+\.ps1)  ([0-9A-F]{64})$'){throw ('Linha invalida: '+$line)}
    if($manifest.ContainsKey($matches[1])){throw 'Arquivo repetido no manifesto'}
    $manifest[$matches[1]]=$matches[2]
}
if($manifest.Count -ne 3){throw 'Manifesto deve conter os tres scripts'}
foreach($name in @('CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1','CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1','Instalar_TROCA_LOJAS.ps1')){if(-not $manifest.ContainsKey($name)){throw ('Script ausente no manifesto: '+$name)}}
foreach($name in $manifest.Keys){
    if((Get-FileHash -LiteralPath (Join-Path $root $name) -Algorithm SHA256).Hash -cne $manifest[$name]){throw ('Hash divergente: '+$name)}
}
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'Instalar_TROCA_LOJAS.ps1'),[ref]$tokens,[ref]$errors)
if(@($errors).Count){throw ($errors|Out-String)}
foreach($statement in $ast.EndBlock.Statements){
    if($statement -is [Management.Automation.Language.AssignmentStatementAst] -and $statement.Left.Extent.Text -in @('$hashes','$hashAnterior','$hashesAnteriores')){
        . ([scriptblock]::Create($statement.Extent.Text))
    }
}
if($hashAnterior -cne 'E1FD951602D1EF862BAA1E35287E711E8A299547892182012315A6B74595FBD0'){throw 'Hash homologado da v2.1 alterado'}
foreach($name in $hashes.Keys){if($hashes[$name] -cne $manifest[$name]){throw ('Hash interno divergente: '+$name)}}
if($hashesAnteriores.Count -ne 2 -or $hashesAnteriores['CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1'] -cne $hashAnterior -or
    $hashesAnteriores['CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1'] -cne 'AB53261E4539A7E3C1EB99591B4ABE547D49D755B2FDF340DF7A807FCD8DD9FA'){throw 'Hashes homologados das versoes anteriores divergentes'}
if($manifest['CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1'] -cne '536FE5D4B1098450E5BBE99FE0D5F2DF10CB2673AE01413E0ECE38EED65EADFC'){throw 'Resolvedor v0.1 alterado'}
foreach($path in @(Get-ChildItem -LiteralPath $root -File -Filter '*.ps1')+@(Get-ChildItem -LiteralPath (Join-Path $root 'tests') -File -Filter '*.ps1')){
    $null=[Management.Automation.Language.Parser]::ParseFile($path.FullName,[ref]$tokens,[ref]$errors)
    if(@($errors).Count){throw ($errors|Out-String)}
    if($path.Name -ceq 'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1'){continue} # Preservar formato original LF sem BOM.
    $bytes=[IO.File]::ReadAllBytes($path.FullName)
    if($bytes[0] -ne 239 -or $bytes[1] -ne 187 -or $bytes[2] -ne 191 -or [IO.File]::ReadAllText($path.FullName) -match '(?<!\r)\n'){throw ('BOM/CRLF divergente: '+$path.Name)}
}
Write-Output ('PASS: manifesto, hashes internos, baseline v2.1, resolvedor e sintaxe/BOM/CRLF em PowerShell '+$PSVersionTable.PSVersion)