<#
.SYNOPSIS
  Dump the visible document text and all radio-button option labels from a
  Chrome window via Windows UI Automation. Read-only; never clicks anything.

.PARAMETER Hwnd
  Native window handle (window_id from computer_use list_windows, or
  MainWindowHandle from Get-Process chrome).

.PARAMETER Out
  Optional file path to also write the document text to.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File read_ce_page.ps1 -Hwnd 461262 -Out "$env:LOCALAPPDATA\hermes\cache\scratch\ce_latest.txt"
#>
param(
  [Parameter(Mandatory = $true)][long]$Hwnd,
  [string]$Out
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

try {
  $win = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$Hwnd)
} catch {
  Write-Error "Window handle $Hwnd is stale or invalid. Re-run list_windows / Get-Process chrome and retry."
  exit 2
}

$docCond = New-Object System.Windows.Automation.PropertyCondition(
  [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
  [System.Windows.Automation.ControlType]::Document)
$doc = $win.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $docCond)
if (-not $doc) {
  Write-Error 'No Document element found in that window (is it a Chrome page?).'
  exit 3
}

$text = $doc.GetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern).DocumentRange.GetText(-1)
if ($Out) {
  $dir = Split-Path -Parent $Out
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  [IO.File]::WriteAllText($Out, $text)
}
Write-Output '===== DOCUMENT TEXT ====='
Write-Output $text

Write-Output ''
Write-Output '===== RADIO OPTIONS (page order) ====='
$radioCond = New-Object System.Windows.Automation.PropertyCondition(
  [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
  [System.Windows.Automation.ControlType]::RadioButton)
$i = 0
foreach ($r in $doc.FindAll([System.Windows.Automation.TreeScope]::Descendants, $radioCond)) {
  $i++
  Write-Output ("OPTION {0}: {1}" -f $i, $r.Current.Name)
}
if ($i -eq 0) { Write-Output '(none - not on an exam page, or options are checkboxes)' }

Write-Output ''
Write-Output '===== ADDRESS BAR ====='
$addrCond = New-Object System.Windows.Automation.PropertyCondition(
  [System.Windows.Automation.AutomationElement]::NameProperty, 'Address and search bar')
$addr = $win.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $addrCond)
if ($addr) {
  try { Write-Output $addr.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value } catch { Write-Output '(unreadable)' }
}
