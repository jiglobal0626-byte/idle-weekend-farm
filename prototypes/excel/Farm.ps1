param([switch]$Test)
$ErrorActionPreference = 'Stop'
$duration = 15
$plots = @(1..4 | ForEach-Object { @{ Planted = $null; Harvested = 0 } })

function Invoke-FarmAction($plot, [string]$action, [datetime]$now) {
    if ($action -eq 'P' -and $null -eq $plot.Planted) {
        $plot.Planted = $now
    } elseif ($action -eq 'H' -and $null -ne $plot.Planted -and
        ($now - $plot.Planted).TotalSeconds -ge $duration) {
        $plot.Planted = $null
        $plot.Harvested += 4
    }
}

$route = @()
foreach ($row in 5..15) { $route += "Q$row" }
foreach ($row in 14..6) { $route += "Q$row" }

if ($Test) {
    $now = [datetime]::UtcNow
    Invoke-FarmAction $plots[1] P $now
    Invoke-FarmAction $plots[1] P ($now.AddSeconds(3))
    if ($plots[1].Planted -ne $now) { throw 'Planting reset the clock.' }
    Invoke-FarmAction $plots[1] H ($now.AddSeconds(14))
    if ($plots[1].Harvested -ne 0) { throw 'Early harvest.' }
    Invoke-FarmAction $plots[1] H ($now.AddSeconds(15))
    Invoke-FarmAction $plots[1] H ($now.AddSeconds(16))
    if ($plots[1].Harvested -ne 4 -or $null -ne $plots[1].Planted) { throw 'Harvest was not atomic.' }
    if ($null -ne $plots[0].Planted -or $route.Count -ne 20) { throw 'Field isolation or route failed.' }
    'Farm model checks passed.'
    exit
}

function Color([int]$r, [int]$g, [int]$b) { return $r + 256*$g + 65536*$b }

$excel = $null
$book = $null
try {
    $excel = New-Object -ComObject Excel.Application
    $book = $excel.Workbooks.Add()
    $sheet = $book.Worksheets.Item(1)
    $sheet.Name = 'Weekly Operations'
    $sheet.Range('B:AF').ColumnWidth = 3
    $sheet.Range('4:16').RowHeight = 17
    $sheet.Range('B2').Value2 = 'Weekly Operations'
    $sheet.Range('B2').Font.Bold = $true
    $sheet.Range('B4:AF16').Interior.Color = (Color 226 239 218)
    $sheet.Range('P4:R16').Interior.Color = (Color 255 242 204)
    $beds = @('D5:N9', 'T5:AD9', 'D11:N15', 'T11:AD15')
    $labels = @('D5', 'T5', 'D11', 'T11')

    $sheet.Range('B18').Value2 = 'Type P to plant or H to harvest in the blue cells, then press Enter.'
    $columns = @('B','F','L','R','V','AA')
    $headers = @('Field','Crop','Status','Seconds','Harvested','Action')
    $ends = @('E','K','Q','U','Z','AF')
    for ($index = 0; $index -lt $columns.Length; $index++) {
        for ($row = 20; $row -le 24; $row++) {
            $first = $columns[$index] + $row
            $last = $ends[$index] + $row
            $sheet.Range("${first}:${last}").Merge()
        }
        $sheet.Range($columns[$index] + '20').Value2 = $headers[$index]
    }
    $sheet.Range('B20:AF20').Interior.Color = (Color 217 225 242)
    $sheet.Range('B20:AF20').Font.Bold = $true
    $sheet.Range('AA21:AF24').Interior.Color = (Color 221 235 247)
    $excel.ActiveWindow.Zoom = 90
    $excel.Visible = $true

    $previous = $null
    $step = 0
    $painted = @{}
    while ($true) {
        try {
            if ($excel.Workbooks.Count -eq 0) { break }
            if ($excel.ActiveWorkbook.Name -ne $book.Name) { Start-Sleep -Milliseconds 350; continue }
            $now = [datetime]::UtcNow
            for ($i = 0; $i -lt 4; $i++) {
                $row = 21 + $i
                $plot = $plots[$i]
                $action = $sheet.Range("AA$row")
                # Clear an accepted input before updating the in-memory farm.
                $key = ([string]$action.Value2).Trim().ToUpperInvariant()
                if ($key -in @('P','H')) {
                    $action.ClearContents() | Out-Null
                    Invoke-FarmAction $plot $key $now
                }
                $remaining = 0
                $state = 'Vacant'
                $fill = Color 221 217 196
                $crop = '-'
                if ($null -ne $plot.Planted) {
                    $crop = 'Lettuce'
                    $remaining = [int][math]::Max(0, [math]::Ceiling($duration - ($now - $plot.Planted).TotalSeconds))
                    if ($remaining -gt 0) { $state = 'Growing'; $fill = Color 198 224 180 }
                    else { $state = 'Ready'; $fill = Color 169 208 142 }
                }
                $key = "$state/$remaining/$($plot.Harvested)"
                if ($painted[$i] -ne $key) {
                    $sheet.Range($beds[$i]).Interior.Color = $fill
                    $sheet.Range($labels[$i]).Value2 = [string]($i + 1)
                    $sheet.Range("B$row").Value2 = [string]($i + 1)
                    $sheet.Range("F$row").Value2 = $crop
                    $sheet.Range("L$row").Value2 = $state
                    $sheet.Range("R$row").Value2 = [string]$remaining
                    $sheet.Range("V$row").Value2 = [string]$plot.Harvested
                    $painted[$i] = $key
                }
            }
            if ($previous) {
                $sheet.Range($previous).ClearContents() | Out-Null
                $sheet.Range($previous).Interior.Color = (Color 255 242 204)
            }
            $current = $route[$step % $route.Count]
            $sheet.Range($current).Interior.Color = (Color 112 173 71)
            $sheet.Range($current).Value2 = 'o'
            $previous = $current
            $step++
        } catch [System.Runtime.InteropServices.COMException] {
            # Excel temporarily rejects automation when a cell or dialog is being edited.
            if ($_.Exception.HResult -notin @(-2147418111, -2147417846, -2146777998)) { throw }
        }
        Start-Sleep -Milliseconds 400
    }
} finally {
    # Leave any other workbook opened in this Excel instance available to its owner.
    if ($null -ne $excel) {
        try { if ($excel.Workbooks.Count -eq 0) { $excel.Quit() } } catch {}
    }
}
