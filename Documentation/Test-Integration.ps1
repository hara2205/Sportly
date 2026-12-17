# Run only against the local Sportly Compose demo. Creates and rejects one cash request.
param([switch]$ViaHttp)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$api = 'http://127.0.0.1:5000'
$mail = 'http://127.0.0.1:8025/api/v1'
$compose = Join-Path $root 'docker-compose.yml'
if (-not $ViaHttp) {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw 'Docker CLI nije dostupan.' }
    $running = docker compose -f $compose ps --services --status running
    if ($LASTEXITCODE -ne 0) { throw 'Docker Compose nije dostupan.' }
    foreach ($service in 'api','sql','worker','rabbit','mailpit') {
        if ($running -notcontains $service) { throw "Servis $service nije pokrenut." }
    }
} else {
    $password = $env:SPORTLY_MQ_PASSWORD
    if (-not $password) {
        $entry = Get-Content -LiteralPath (Join-Path $root '.env') | Where-Object { $_ -match '^SPORTLY_MQ_PASSWORD=' } | Select-Object -Last 1
        if (-not $entry) { throw 'Nedostaje SPORTLY_MQ_PASSWORD.' }
        $password = ($entry -split '=',2)[1]
    }
    $auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("sportly:$password"))
    $queue = Invoke-RestMethod 'http://127.0.0.1:15672/api/queues/%2F/sportly.notifications' -Headers @{ Authorization = "Basic $auth" } -MaximumRedirection 0 -TimeoutSec 10
    if ($queue.consumers -lt 1) { throw 'Nema aktivnog Workera na redu sportly.notifications.' }
    Write-Output 'RabbitMQ i aktivni potrosac su dostupni.'
}

function Get-SportlySession([string]$name) {
    $body = @{ username = $name; password = 'test' } | ConvertTo-Json
    $login = Invoke-RestMethod "$api/api/auth/login" -Method Post -Body $body -ContentType 'application/json'
    if (-not $login.token) { throw "Prijava nije uspjela za $name." }
    return @{ Authorization = "Bearer $($login.token)" }
}

$admin = Get-SportlySession 'desktop'
$mobile = Get-SportlySession 'mobile'
$null = Invoke-RestMethod "$api/health" -Headers $admin
$null = Invoke-RestMethod "$mail/messages?limit=1"
$today = [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId([DateTime]::UtcNow, 'Central European Standard Time')
$date = $today.AddDays(2).ToString('yyyy-MM-dd')
$period = 'from=' + $today.AddDays(-14).ToString('yyyy-MM-dd') + '&through=' + $date
$summary = Invoke-RestMethod "$api/api/Reports/dashboard?$period" -Headers $admin
if ($summary.offered -le 0 -or $summary.occupied -gt $summary.offered) { throw 'Provjeri demo termine i popunjenost.' }
foreach ($file in 'finance.pdf','capacity.pdf') {
    $pdf = Invoke-WebRequest "$api/api/Reports/${file}?$period" -Headers $admin -UseBasicParsing
    if ($pdf.Headers['Content-Type'] -notmatch 'application/pdf' -or $pdf.RawContentLength -lt 100) {
        throw "Neispravan PDF $file."
    }
}
Write-Output 'SQL, dashboard i PDF zahtjevi su prosli.'
$courts = Invoke-RestMethod "$api/api/Courts?pageSize=1" -Headers $mobile
$id = $courts.items[0].id
$day = Invoke-RestMethod "$api/api/Courts/$id/slots?date=$date&pageSize=100" -Headers $mobile
$free = $day.items | Where-Object { $_.status -eq 'Available' } | Select-Object -First 1
if (-not $free) { throw 'Nema slobodnog termina u demo rasporedu.' }
$body = @{ timeSlotId = $free.id; methodId = 2 } | ConvertTo-Json
$booking = Invoke-RestMethod "$api/api/Bookings" -Headers $mobile -Method Post -ContentType 'application/json' -Body $body
$reason = 'Sportly-test-' + [Guid]::NewGuid().ToString('N')
Write-Output "Testna rezervacija #$($booking.id)"
$body = @{ reason = $reason } | ConvertTo-Json
$rejected = Invoke-RestMethod "$api/api/Bookings/$($booking.id)/reject" -Headers $admin -Method Post -ContentType 'application/json' -Body $body
if ($rejected.statusId -ne 4 -or $rejected.isPaid) { throw 'Neispravno stanje nakon odbijanja.' }
$updated = Invoke-RestMethod "$api/api/Courts/$id/slots?date=$date&pageSize=100" -Headers $mobile
if (-not ($updated.items | Where-Object { $_.id -eq $free.id -and $_.status -eq 'Available' })) {
    throw 'Termin nije oslobodjen nakon odbijanja.'
}
$notes = Invoke-RestMethod "$api/api/Notifications?query=$reason" -Headers $mobile
if ($notes.items.bookingId -notcontains $booking.id) { throw 'Nedostaje obavijest o odbijanju.' }
for ($i = 0; $i -lt 30; $i++) {
    $inbox = Invoke-RestMethod "$mail/messages?limit=50"
    foreach ($msg in $inbox.messages) {
        if ($msg.Subject -ne "Rezervacija #$($booking.id)") { continue }
        $recipients = @($msg.To | ForEach-Object { $_.Address })
        if ($recipients -notcontains 'mobile@example.invalid') { continue }
        $detail = Invoke-RestMethod "$mail/message/$($msg.ID)"
        if ($detail.Text -like "*$reason*") {
            Write-Output 'Obavijest i e-mail sa razlogom odbijanja su potvrdjeni.'
            return
        }
    }
    Start-Sleep -Seconds 2
}
throw 'Mailpit nije primio e-mail u roku od 60 sekundi. Provjeri logove api, rabbit i worker.'
