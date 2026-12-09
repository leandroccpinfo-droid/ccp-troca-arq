# CCP_TROCA_ARQ - contexto de sistema compartilhado. Windows PowerShell 5.1.
# Sem I/O: resolve a identidade uma unica vez, antes de carregar o motor.
function Resolve-SistemaContexto {
    [CmdletBinding()]
    param(
        [ValidateSet('AFM','SGL')][string]$Sistema,
        [string]$BasePath
    )
    $oficiais=@{ AFM='C:\AFM-3000'; SGL='C:\SGL-3000' }
    $informado=$PSBoundParameters.ContainsKey('Sistema')
    $baseInformada=$PSBoundParameters.ContainsKey('BasePath')
    $codigo=if($informado){$Sistema.ToUpperInvariant()}else{'AFM'}
    if($baseInformada){
        if([string]::IsNullOrWhiteSpace($BasePath)){throw 'BasePath informado nao pode ser vazio.'}
        if($BasePath -match '^[A-Za-z]:(?![\\/])'){throw 'BasePath relativo a unidade e ambiguo.'}
        $raiz=[IO.Path]::GetFullPath($BasePath).TrimEnd('\')
        if($raiz -match '^[A-Za-z]:$'){throw 'A raiz da unidade nao pode ser usada como BasePath.'}
        foreach($key in $oficiais.Keys){
            if($raiz -ieq $oficiais[$key] -or $raiz.StartsWith($oficiais[$key]+'\',[StringComparison]::OrdinalIgnoreCase)){
                if($informado -and $codigo -cne $key){throw ('Conflito entre Sistema '+$codigo+' e BasePath '+$raiz+'.')}
                $codigo=$key
            }
        }
    }else{$raiz=$oficiais[$codigo]}
    # Raizes personalizadas sem Sistema mantem o contexto AFM das chamadas legadas.
    # Um Sistema explicito define inequivocamente a identidade de uma fixture.
    $valores=New-Object 'Collections.Generic.Dictionary[string,string]'
    $valores.Add('Sistema',$codigo)
    $valores.Add('NomeSistema',($codigo+'-3000'))
    $valores.Add('RaizOficial',$oficiais[$codigo])
    $valores.Add('BasePath',$raiz)
    $valores.Add('Origem',$(if($baseInformada -and $raiz -ine $oficiais[$codigo]){'BasePath personalizado'}else{'Raiz oficial'}))
    return ,([Collections.ObjectModel.ReadOnlyDictionary[string,string]]::new($valores))
}

function Assert-SistemaContexto {
    param([Parameter(Mandatory=$true)][string]$Base)
    $variavel=Get-Variable -Name ContextoSistema -Scope Script -ErrorAction SilentlyContinue
    if($null -ne $variavel -and ([IO.Path]::GetFullPath($Base).TrimEnd('\')) -ine $variavel.Value['BasePath']){
        throw 'Operacao solicitada fora do contexto fixo da sessao.'
    }
}

function Get-SistemaRotulo {
    param([Parameter(Mandatory=$true)][string]$Base)
    Assert-SistemaContexto -Base $Base
    $variavel=Get-Variable -Name ContextoSistema -Scope Script -ErrorAction SilentlyContinue
    if($null -ne $variavel){
        $contexto=$variavel.Value
    }else{
        # Compatibilidade com consumidores/testes que carregam somente funcoes por AST.
        $contexto=Resolve-SistemaContexto -BasePath $Base
    }
    return $contexto['NomeSistema']
}

function Write-SistemaContexto {
    param([Parameter(Mandatory=$true)][string]$Base)
    Write-Host ('  CONTEXTO: '+(Get-SistemaRotulo -Base $Base)+' | Raiz: '+$Base) -ForegroundColor Cyan
}

# Resolve aliases Win32 (inclusive SUBST e nomes 8.3) sem seguir reparse points
# aceitos como parte da arvore operacional.
function Get-CaminhoFisicoContexto {
    param([Parameter(Mandatory=$true)][string]$Path)
    $full=[IO.Path]::GetFullPath($Path)
    if($full -notmatch '^[A-Za-z]:\\' -or $full.Substring(2).Contains(':')){
        throw "Caminho local de unidade esperado: $Path"
    }
    $cursor=$full
    while($null -ne $cursor){
        $item=Get-Item -LiteralPath $cursor -Force -ErrorAction Stop
        if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){
            throw "Reparse point fora do contrato de contexto: $cursor"
        }
        $cursor=[IO.Path]::GetDirectoryName($cursor)
    }
    if(-not ('CcpTrocaArq.CaminhoFisico' -as [type])){
        Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;
namespace CcpTrocaArq {
    public static class CaminhoFisico {
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern SafeFileHandle CreateFile(string path, uint access, uint share,
            IntPtr security, uint disposition, uint flags, IntPtr template);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern uint GetFinalPathNameByHandle(SafeFileHandle handle, StringBuilder path,
            uint length, uint flags);
        [StructLayout(LayoutKind.Sequential)]
        struct FileInformation {
            public uint Attributes, CreationLow, CreationHigh, AccessLow, AccessHigh,
                WriteLow, WriteHigh, Volume, SizeHigh, SizeLow, Links, IndexHigh, IndexLow;
        }
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool GetFileInformationByHandle(SafeFileHandle handle, out FileInformation info);
        public static string Obter(string path) {
            using (var handle=CreateFile(path,0,7,IntPtr.Zero,3,0x02200000,IntPtr.Zero)) {
                if(handle.IsInvalid) throw new Win32Exception();
                FileInformation info;
                if(!GetFileInformationByHandle(handle,out info)) throw new Win32Exception();
                if((info.Attributes & 0x400)!=0)
                    throw new InvalidOperationException("Reparse point detectado no handle.");
                if((info.Attributes & 0x10)==0 && info.Links!=1)
                    throw new InvalidOperationException("Hard link de arquivo bloqueado.");
                var buffer=new StringBuilder(32768);
                uint size=GetFinalPathNameByHandle(handle,buffer,(uint)buffer.Capacity,0);
                if(size==0) throw new Win32Exception();
                if(size>=buffer.Capacity) throw new InvalidOperationException("Caminho final excede o limite.");
                return buffer.ToString();
            }
        }
    }
}
"@ -ErrorAction Stop
    }
    $final=[CcpTrocaArq.CaminhoFisico]::Obter($full)
    if($final -notmatch '^\\\\\?\\[A-Za-z]:\\'){throw "Caminho fisico local nao comprovado: $Path"}
    $final=$final.Substring(4)
    if($final.TrimEnd('\') -ine $full.TrimEnd('\')){throw "Alias de caminho fisico bloqueado: $Path"}
    return $final
}

function Assert-ArvoreOperacionalContexto {
    param([string]$Base)
    Assert-SistemaContexto -Base $Base
    foreach($relative in @('','ARQ-CLIENTES','TROCA_ARQ','TROCA_ARQ\CONFIG','TROCA_ARQ\LOGS')){
        $path=if($relative -eq ''){$Base}else{Join-Path $Base $relative}
        # CONFIG/LOGS podem estar ausentes em consultas legadas.
        if($relative -in @('TROCA_ARQ\CONFIG','TROCA_ARQ\LOGS')){
            $parent=Split-Path -Parent $path
            $name=Split-Path -Leaf $path
            $entry=Get-ChildItem -LiteralPath $parent -Force -ErrorAction Stop | Where-Object {$_.Name -ieq $name}
            if($null -eq $entry){continue}
        }
        if(-not (Test-Path -LiteralPath $path -PathType Container)){throw "Diretorio operacional ausente ou invalido: $path"}
        $null=Get-CaminhoFisicoContexto -Path $path
    }
}

function Get-ProcessosOperacionais {
    # Uniao das listas homologadas de troca e exclusao. CIM permite detectar
    # registros cujo caminho nao esta disponivel, sem ignorar erros de consulta.
    $nomes=@('GER-AFM.EXE','BOCA_CXA.EXE','GERENCIA.EXE','AFM.EXE','AFM3000.EXE','BOCA.EXE')
    $filter=($nomes | ForEach-Object {"Name='$_'"}) -join ' OR '
    Get-CimInstance -ClassName Win32_Process -Filter $filter -ErrorAction Stop
}

function Assert-ProcessosSistemaFechados {
    param([string]$Base)
    Assert-SistemaContexto -Base $Base
    $contexto=Get-Variable -Name ContextoSistema -Scope Script -ValueOnly -ErrorAction SilentlyContinue
    if($null -eq $contexto){$contexto=Resolve-SistemaContexto -BasePath $Base}
    $outro=if($contexto['Sistema'] -eq 'AFM'){'SGL'}else{'AFM'}
    $raizOutro=(Resolve-SistemaContexto -Sistema $outro)['BasePath']
    foreach($processo in @(Get-ProcessosOperacionais)){
        $caminho=[string]$processo.ExecutablePath
        if([string]::IsNullOrWhiteSpace($caminho)){
            throw "Caminho de processo relevante nao identificavel: $($processo.Name) (PID $($processo.ProcessId))."
        }
        $fisico=Get-CaminhoFisicoContexto -Path $caminho
        if($fisico.StartsWith($raizOutro+'\',[StringComparison]::OrdinalIgnoreCase)){
            continue
        }
        throw "Processo relevante em execucao ou fora da raiz conhecida do outro sistema: $fisico (PID $($processo.ProcessId))."
    }
}