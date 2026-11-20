param(
    [string]$ConfigFile = 'config/dev.json',
    [string]$GradleTempDirectory = (Join-Path $env:LOCALAPPDATA 'PortalesGymBuild'),
    [ValidateRange(0,2100000000)][int]$BuildNumber = 0,
    [switch]$DisableKotlinIncremental
)

# Un APK por arquitectura: no transportar motores para otros teléfonos.
$taskFlutterRoot = Join-Path $PSScriptRoot '../portales_gym'
$taskOldJava = $env:JAVA_TOOL_OPTIONS
$taskOldGradle = $env:GRADLE_OPTS
$taskOldPriority = (Get-Process -Id $PID).PriorityClass
$taskExitCode = 1
New-Item -ItemType Directory -Force -Path $GradleTempDirectory | Out-Null
$taskSocketPath = (Resolve-Path -LiteralPath $GradleTempDirectory).Path.Replace('\', '/')
Push-Location -LiteralPath $taskFlutterRoot
try {
    (Get-Process -Id $PID).PriorityClass = 'BelowNormal'
    $env:JAVA_TOOL_OPTIONS = "$taskOldJava -Djdk.net.unixdomain.tmpdir=`"$taskSocketPath`"".Trim()
    $env:GRADLE_OPTS = "$taskOldGradle -Dorg.gradle.workers.max=1 -Dorg.gradle.parallel=false -Dorg.gradle.jvmargs=-Xmx2g".Trim()
    $taskVersionArguments = @()
    if ($BuildNumber -gt 0) { $taskVersionArguments += "--build-number=$BuildNumber" }
    # Kotlin no puede relativizar algunas cachés si Pub está en C: y Gradle en D:.
    # La excepción se limita a esta ejecución; no cambia gradle.properties.
    if ($DisableKotlinIncremental) {
        $taskVersionArguments += '--android-project-arg=kotlin.incremental=false'
    }
    flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64 --target lib/main.dart "--dart-define-from-file=$ConfigFile" @taskVersionArguments
    $taskExitCode = $LASTEXITCODE
} finally {
    $env:JAVA_TOOL_OPTIONS = $taskOldJava
    $env:GRADLE_OPTS = $taskOldGradle
    (Get-Process -Id $PID).PriorityClass = $taskOldPriority
    Pop-Location
}
exit $taskExitCode
