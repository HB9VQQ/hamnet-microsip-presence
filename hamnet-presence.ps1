# hamnet-presence.ps1
# Online/Offline-Status von HAMNET-SIP-Teilnehmern in MicroSIP
# Online/offline status of HAMNET SIP users in MicroSIP
#
# HB9VQQ  -  MIT License
#
# Stellt unter http://localhost:8088/ ein Telefonbuch im MicroSIP-JSON-Format bereit
# (Kontakte + Presence). In MicroSIP: Settings > Directory of Users = http://localhost:8088/
#
# Serves a MicroSIP JSON directory (contacts + presence) at http://localhost:8088/
# In MicroSIP: Settings > Directory of Users = http://localhost:8088/
#
# Windows PowerShell 5.1, keine Zusatzsoftware / no extra software required.

# ---------------------------------------------------------------- Einstellungen / settings

$Port          = 8088
$CacheSeconds  = 300    # Quellen hoechstens alle 5 min abrufen / fetch sources at most every 5 min
$Refresh       = 120    # so oft fragt MicroSIP nach / MicroSIP polling interval (s)
$TimeoutMs     = 15000 # Timeout pro Quelle / timeout per source (ms)
$SeenFile      = Join-Path $PSScriptRoot 'hamnet-seen.json'   # lokales Gedaechtnis / local memory

# Waehlpraefix vor jeder Nummer / dial prefix in front of every number
#   ''   = DUNDi-Verbund (z.B. DB0HTV, DB0FS, DB0SDA, CQ0ELX): Nummer ohne 00, z.B. 312200337440
#   '00' = HAMSIP (OE-Registrare 44.143.x.x): Nummer mit 00, z.B. 00633220925231
$NumberPrefix  = ''

# Wer ist gerade angemeldet? (alle PBX im HAMNET-DUNDi-Verbund, bereitgestellt von CQ0ELX / CT7AFY)
# Who is registered right now? (all PBX in the HAMNET DUNDi network, provided by CQ0ELX / CT7AFY)
$StatusUrl     = 'http://44.146.0.195:82/status/global_peers_status.html'

# Vollstaendige Teilnehmerlisten (auch nicht angemeldete) / full member lists (incl. offline)
# Formate / formats: HTML <td>Name</td><td>Nummer</td> | Snom <Name>/<Telephone> | Grandstream <LastName>/<phonenumber>
$MemberLists   = @(
    'https://pbx.db0htv.de/pbx_db0htv.php',            # DB0HTV Frankfurt
    'http://44.143.70.8/phonebook/grandstream/',       # OE-Telefonbuch / Austrian phonebook
    'http://44.146.0.195:82/status/phonebook.xml'      # CQ0ELX Lisboa
)

# ---------------------------------------------------------------- ab hier nichts aendern / no changes below

$MemberRegex = '<tr>\s*<td>(?<n>[^<]*)</td>\s*<td>\s*(?<t>\d+)\s*</td>' +
               '|<Name>(?<n>[^<]*)</Name>\s*<Telephone>\s*(?<t>\d+)\s*</Telephone>' +
               '|<LastName>(?<n>[^<]*)</LastName>\s*(?:<FirstName>[^<]*</FirstName>\s*)?<Phone>\s*<phonenumber>\s*(?<t>\d+)\s*</phonenumber>'
$StatusRegex = '<tr>\s*<td>(.*?)</td>\s*<td>\s*(\d+)\s*</td>\s*<td>(.*?)</td>'

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$script:cacheJson = $null
$script:cacheTime = [datetime]::MinValue

function Get-Text([string]$url) {
    # Mit Timeout, damit eine haengende Quelle die Antwort nicht blockiert
    # With timeout, so a hanging source cannot stall the response
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.UserAgent        = 'hamnet-microsip-presence'
    $req.Timeout          = $TimeoutMs
    $req.ReadWriteTimeout = $TimeoutMs
    $resp = $req.GetResponse()
    try {
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        return $sr.ReadToEnd()
    } finally { $resp.Close() }
}

function ConvertTo-Number([string]$digits) { $NumberPrefix + ($digits -replace '^00', '') }

function Build-Directory {
    # 1) Angemeldete Telefone / registered phones
    $online = @{}
    $html = Get-Text $StatusUrl
    foreach ($m in [regex]::Matches($html, $StatusRegex, 'IgnoreCase,Singleline')) {
        $num = ConvertTo-Number $m.Groups[2].Value
        $pbx = $m.Groups[3].Value.Trim()
        if ($online.ContainsKey($num)) { $online[$num].pbx += ", $pbx" }
        else { $online[$num] = @{ name = [System.Net.WebUtility]::HtmlDecode($m.Groups[1].Value.Trim()); pbx = $pbx } }
    }
    if ($online.Count -eq 0) { throw 'Statusliste leer oder Format geaendert / status list empty or format changed' }

    # 2) Gedaechtnis laden / load memory
    $seen = @{}
    if (Test-Path $SeenFile) {
        try {
            $old = Get-Content $SeenFile -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $old.PSObject.Properties) { $seen[(ConvertTo-Number $p.Name)] = $p.Value }
        } catch { Write-Warning "Gedaechtnisdatei unlesbar / memory file unreadable: $SeenFile" }
    }
    function Add-Seen($num, $name) {
        if (-not $seen.ContainsKey($num) -or $seen[$num].Length -lt $name.Length) { $seen[$num] = $name }
    }

    # 3) Teilnehmerlisten / member lists
    foreach ($url in $MemberLists) {
        try {
            $mh = Get-Text $url
            foreach ($m in [regex]::Matches($mh, $MemberRegex, 'IgnoreCase,Singleline')) {
                Add-Seen (ConvertTo-Number $m.Groups['t'].Value) ([System.Net.WebUtility]::HtmlDecode($m.Groups['n'].Value.Trim()))
            }
        } catch { Write-Warning "Teilnehmerliste nicht erreichbar / member list unreachable: $url" }
    }
    foreach ($num in $online.Keys) { Add-Seen $num $online[$num].name }
    ($seen | ConvertTo-Json -Compress) | Set-Content $SeenFile -Encoding UTF8

    # 4) MicroSIP-JSON
    $items    = New-Object System.Collections.ArrayList
    $presence = New-Object System.Collections.ArrayList
    foreach ($num in ($seen.Keys | Sort-Object { $seen[$_] })) {
        $isOn = $online.ContainsKey($num)
        [void]$items.Add([ordered]@{
            number = $num; name = $seen[$num]
            info = $(if ($isOn) { $online[$num].name } else { '' }); presence = 0 })
        [void]$presence.Add([ordered]@{
            number = $num
            status = $(if ($isOn) { 'online' } else { 'offline' })
            info   = $(if ($isOn) { 'Online @ ' + $online[$num].pbx } else { 'Offline' }) })
    }
    $doc = [ordered]@{ refresh = $Refresh; silent = 1; items = $items; presence = $presence }
    return ($doc | ConvertTo-Json -Depth 5 -Compress)
}

# ---------------------------------------------------------------- HTTP-Server (nur localhost / localhost only)

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "HAMNET-Presence laeuft / running: http://localhost:$Port/  (Ctrl+C)"

try {
    while ($listener.IsListening) {
        $task = $listener.GetContextAsync()
        while (-not $task.AsyncWaitHandle.WaitOne(500)) { }   # Ctrl+C moeglich / allows Ctrl+C
        try { $ctx = $task.GetAwaiter().GetResult() }
        catch {
            Write-Warning ("{0} Verbindung fehlgeschlagen / connection failed: {1}" -f (Get-Date -f 'HH:mm:ss'), $_.Exception.Message)
            continue
        }
        $res = $ctx.Response
        try {
            if (-not $script:cacheJson -or ((Get-Date) - $script:cacheTime).TotalSeconds -ge $CacheSeconds) {
                try {
                    $script:cacheJson = Build-Directory
                    $script:cacheTime = Get-Date
                } catch {
                    Write-Warning ("{0}  {1}" -f (Get-Date -f 'HH:mm:ss'), $_.Exception.Message)
                }
            }
            if ($script:cacheJson) {
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($script:cacheJson)
                $res.ContentType = 'application/json; charset=utf-8'
                $res.StatusCode  = 200
            } else {
                $bytes = [System.Text.Encoding]::UTF8.GetBytes('{"error":"no data yet"}')
                $res.StatusCode  = 503
            }
            $res.ContentLength64 = $bytes.Length
            $res.OutputStream.Write($bytes, 0, $bytes.Length)
        } catch {
            # Client hat aufgegeben (z.B. MicroSIP-Timeout): Server laeuft weiter
            # Client gave up (e.g. MicroSIP timeout): keep serving
            Write-Warning ("{0} Anfrage abgebrochen / request aborted: {1}" -f (Get-Date -f 'HH:mm:ss'), $_.Exception.Message)
        } finally {
            try { $res.Close() } catch { }
        }
    }
} finally { $listener.Stop() }
