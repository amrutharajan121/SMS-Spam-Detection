@echo off
echo Initializing Flutter App...
call flutter create . --org com.spamfinder --project-name sms_spam_detector
if %errorlevel% neq 0 (
    echo Failed to create flutter project. Please ensure flutter is in your PATH.
    pause
    exit /b %errorlevel%
)

echo Adding dependencies...
call flutter pub add onnxruntime telephony_plus sqflite path_provider shared_preferences permission_handler http
call flutter pub add -d flutter_launcher_icons

echo Creating assets directory...
mkdir assets
mkdir assets\models

echo Copying assets...
copy ..\assets\model_assets.json assets\
copy ..\assets\models\*.onnx assets\models\

echo Enabling assets in pubspec...
powershell -Command "(Get-Content pubspec.yaml) -replace '# assets:', 'assets:' -replace '#   - images/a_dot_burr.jpeg', '  - assets/model_assets.json' + [Environment]::NewLine + '  - assets/models/' | Set-Content pubspec.yaml"

echo Done! Run 'flutter run' to start the app.
pause
