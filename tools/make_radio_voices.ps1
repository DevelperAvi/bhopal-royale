Add-Type -AssemblyName System.Speech
$rawDir = Join-Path $env:TEMP "bhopal_voices_raw"
New-Item -ItemType Directory -Force -Path $rawDir | Out-Null

$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
try {
    $synth.SelectVoice("Microsoft Zira Desktop")
} catch {
    # Fallback to default installed voice if Zira is unavailable
}
$synth.Rate = 1
$synth.Volume = 100

$fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(
    22050,
    [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen,
    [System.Speech.AudioFormat.AudioChannel]::Mono
)

$lines = @{
    "msg_enemies_ahead" = "Enemies ahead!"
    "msg_help"          = "Help! Need backup!"
    "msg_follow_me"     = "Follow me!"
    "msg_get_in"        = "Get in the vehicle!"
    "msg_stay_alert"    = "Stay alert!"
    "msg_cover_me"      = "Cover me!"
    "msg_need_weapon"   = "I need a weapon!"
    "msg_need_meds"     = "I need medicine!"
    "msg_zone"          = "Get to the safe zone!"
    "msg_fall_back"     = "Fall back!"
    "msg_nice_shot"     = "Nice shot! Impressive!"
    "msg_lets_go"       = "Let's go!"
}

foreach ($k in $lines.Keys) {
    $outPath = Join-Path $rawDir "$k.wav"
    $synth.SetOutputToWaveFile($outPath, $fmt)
    $synth.Speak($lines[$k])
    $synth.SetOutputToNull()
    Write-Host "Synthesized $k -> $outPath"
}
$synth.Dispose()
